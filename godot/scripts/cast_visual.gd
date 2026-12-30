extends Node3D
# キャラの見た目とモーション再生。素材は+Z向き・大きめなので縮めて使う。
# 体の動きと表情は別々の再生機で重ねる（走りながら驚く、など）。

const SCALE := 0.62
const RUN_START_BASE_DURATION := 0.4
const RUN_START_ORIGINAL_ANTICIPATION := 0.08
const RUN_START_ANTICIPATION := 0.16
const RUN_START_ACCELERATION := 0.2
const LOOPS := ["idle", "walk", "run", "crouch_idle", "crouch_walk"]
const ONE_HAND_PROPS := ["clapper", "rose", "letter", "tape", "glue", "crown", "fish", "hair_cord"]
const GROUNDED := ["idle", "walk", "run", "run_start", "run_stop", "step_down", "crouch_idle", "crouch_walk"]
const SOLE_CLEARANCE := 0.002
static var _foot_support_cache: Dictionary = {}
const FACE_BONES := ["FACE", "EYE.", "LID.", "PUPIL.", "MOUTH.", "JAW"]

var tag := ""
var anim: AnimationPlayer
var face_anim: AnimationPlayer
var skel: Skeleton3D
var height := 1.6
var current := ""
var face := "neutral"
var grounding_enabled := bool(ProjectSettings.get_setting("animation/foot_grounding", true)):
	set(value):
		grounding_enabled = value
		if is_instance_valid(_model):
			_update_grounding()
var _model: Node3D
var _hand_props: SkeletonModifier3D        # 元から手に持っている小道具を外す（hand_props_hide.gd）
var _foot_points: Dictionary = {}
var _head := -1
var _body := -1
var _blink := 2.0
var _blinking := 0.0


# model_path：別の場所の同じ作りのモデル（紹介動画の依頼主たち。godot/trailer/）。空なら assets/cast の castNN_game.glb
func setup(cast_tag: String, model_path := "") -> void:
	tag = cast_tag
	var model: Node3D = (load(model_path if model_path != "" else "res://assets/cast/cast%s_game.glb" % tag) as PackedScene).instantiate()
	_model = model
	model.scale = Vector3.ONE * SCALE
	add_child(model)
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	_head = skel.find_bone("HEAD")
	_body = skel.find_bone("BODY")
	for a: String in anim.get_animation_list():
		if a.trim_prefix(tag + "_") in LOOPS:
			anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	if _head >= 0:
		height = (skel.get_bone_global_rest(_head).origin.y + 0.5) * SCALE
	_setup_face()
	_setup_transitions()
	_setup_carry()
	_hand_props = preload("res://scripts/hand_props_hide.gd").new()
	_hand_props.name = "HandPropsHide"
	skel.add_child(_hand_props)
	_hand_props.setup(skel)
	_setup_grounding()
	skel.skeleton_updated.connect(_update_grounding)
	if tag == "M02H":
		preload("res://scripts/chopper_rig.gd").attach(self)
	play("idle")
	_blink = randf_range(1.0, 4.0)


# 書き出された動きは全部の骨を含んでいるので、体の動きから顔の骨を、表情から体の骨を外して重ねられるようにする
func _setup_face() -> void:
	if tag in ["M02", "M02H"]:
		face_anim = preload("res://scripts/robot_screen_face.gd").new()
		add_child(face_anim)
		face_anim.setup(_model)
		return
	var prefix := tag + "_face_"
	var faces: Array = []
	for a: String in anim.get_animation_list():
		if a.begins_with(prefix):
			faces.append(a)
	if faces.is_empty():
		return
	for a: String in anim.get_animation_list():
		var an := anim.get_animation(a)
		if an.has_meta("split"):
			continue
		an.set_meta("split", true)
		var is_face := a.begins_with(prefix)
		for t in range(an.get_track_count() - 1, -1, -1):
			var bone := str(an.track_get_path(t)).get_slice(":", 1)
			var on_face := false
			for k: String in FACE_BONES:
				if bone.begins_with(k):
					on_face = true
			if on_face != is_face:
				an.remove_track(t)
	face_anim = AnimationPlayer.new()
	anim.get_parent().add_child(face_anim)
	face_anim.root_node = anim.root_node
	var lib := AnimationLibrary.new()
	for a: String in faces:
		lib.add_animation(a.trim_prefix(prefix), anim.get_animation(a))
	face_anim.add_animation_library("", lib)
	face_anim.play("neutral")


# 一瞬のリアクションは全編を短く再生する。途中で通常の移動に上書きしない。
func _setup_transitions() -> void:
	var lib := anim.get_animation_library("")
	var clips := {"run_start": ["dash", RUN_START_BASE_DURATION], "run_stop": ["brake", 0.32], "step_down": ["flinch", 0.28]}
	for name: String in clips:
		if has(name) or not has(clips[name][0]):
			continue
		var clip := anim.get_animation(tag + "_" + clips[name][0]).duplicate(true) as Animation
		var speed: float = float(clips[name][1]) / clip.length
		for t in clip.get_track_count():
			for k in clip.track_get_key_count(t):
				clip.track_set_key_time(t, k, clip.track_get_key_time(t, k) * speed)
		clip.length = float(clips[name][1])
		if name == "run_start":
			# ためだけを2倍に伸ばし、蹴り出し以降は元の速さで再生する。
			var extra := RUN_START_ANTICIPATION - RUN_START_ORIGINAL_ANTICIPATION
			for t in clip.get_track_count():
				# 後ろからずらすことで、キーの並び順を保つ。
				for k in range(clip.track_get_key_count(t) - 1, -1, -1):
					var time := clip.track_get_key_time(t, k)
					var stretched := time * RUN_START_ANTICIPATION / RUN_START_ORIGINAL_ANTICIPATION if time < RUN_START_ORIGINAL_ANTICIPATION else time + extra
					clip.track_set_key_time(t, k, stretched)
			clip.length += extra
		clip.loop_mode = Animation.LOOP_NONE
		lib.add_animation(tag + "_" + name, clip)


# 既存の「手を伸ばす」動きから腕だけを保持し、歩行・ジャンプの脚と体は残す。
# 生成したクリップ名をそのまま同期・録画できるので、別の状態同期は要らない。
func _setup_carry() -> void:
	if has("carry_idle") or not has("grab"):
		return
	var grab := anim.get_animation(tag + "_grab")
	var lib := anim.get_animation_library("")
	for base: String in ["idle", "walk", "run", "jump", "step_down", "run_stop", "crouch_idle", "crouch_walk"]:
		if not has(base):
			continue
		for mode: String in ["carry", "onehand"]:
			var clip := anim.get_animation(tag + "_" + base).duplicate(true) as Animation
			for t in range(clip.get_track_count()):
				var bone := str(clip.track_get_path(t)).get_slice(":", 1)
				var side := bone.right(1)
				var is_arm := bone.begins_with("UPPER_ARM.") or bone.begins_with("FOREARM.") or bone.begins_with("HAND.") or bone.begins_with("FINGERS.") or bone.begins_with("THUMB.") or bone.begins_with("JAW_UP.") or bone.begins_with("JAW_DOWN.")
				if not is_arm or (mode == "onehand" and side != "R") or clip.track_get_type(t) != Animation.TYPE_ROTATION_3D:
					continue
				var source_path := str(clip.track_get_path(t)).trim_suffix("L") + "R" if side == "L" else str(clip.track_get_path(t))
				var source := grab.find_track(NodePath(source_path), Animation.TYPE_ROTATION_3D)
				if source < 0:
					continue
				var q := grab.rotation_track_interpolate(source, grab.length * 0.45)
				if side == "L":
					q = Quaternion(q.x, -q.y, -q.z, q.w) # 左右対称の骨の構え
				while clip.track_get_key_count(t) > 0:
					clip.track_remove_key(t, 0)
				clip.rotation_track_insert_key(t, 0.0, q)
			lib.add_animation(tag + "_" + mode + "_" + base, clip)


# 元のアニメーションを編集せず、靴の外周が埋まる分だけ表示を上げる。
# 凸包は素材ごとに一度作る。接地判定・移動速度・骨の姿勢には触れない。
func _setup_grounding() -> void:
	if _foot_support_cache.has(tag):
		_foot_points = _foot_support_cache[tag]
		return
	var vertices_by_bone := {}
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var influences := bones.size() / vertices.size()
			for i in vertices.size():
				for j in influences:
					if weights[i * influences + j] < 0.999:
						continue
					var bind: int = bones[i * influences + j]
					var bone := skel.find_bone(mesh.skin.get_bind_name(bind)) if mesh.skin.get_bind_name(bind) != "" else mesh.skin.get_bind_bone(bind)
					if not skel.get_bone_name(bone).begins_with("FOOT."):
						continue
					if not vertices_by_bone.has(bone):
						vertices_by_bone[bone] = PackedVector3Array()
					vertices_by_bone[bone].append(mesh.skin.get_bind_pose(bind) * vertices[i])
	for bone in vertices_by_bone:
		var hull := ConvexPolygonShape3D.new()
		hull.points = vertices_by_bone[bone]
		var unique := {}
		for p: Vector3 in hull.get_debug_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			unique[p] = true
		_foot_points[bone] = PackedVector3Array(unique.keys())
	_foot_support_cache[tag] = _foot_points


func _update_grounding() -> void:
	if not is_inside_tree():
		return
	var base := current.trim_prefix("carry_").trim_prefix("onehand_")
	if not grounding_enabled or base not in GROUNDED or _foot_points.is_empty():
		_model.position.y = 0.0
		return
	# 前の補正を引き、アニメーション本来の足の高さから毎回計算する。
	var to_visual := global_transform.affine_inverse() * skel.global_transform
	to_visual.origin.y -= _model.position.y
	var bottom := INF
	for bone in _foot_points:
		var tr := to_visual * skel.get_bone_global_pose(bone)
		var y_axis := Vector3(tr.basis.x.y, tr.basis.y.y, tr.basis.z.y)
		for point: Vector3 in _foot_points[bone]:
			bottom = minf(bottom, y_axis.dot(point) + tr.origin.y)
	_model.position.y = maxf(0.0, SOLE_CLEARANCE - bottom)


# 元から手に持っている小道具（バラ・クリップボード・木づち・カチンコなど）を外す・戻す。物を持っている間は外す
func hide_hand_props(on: bool) -> void:
	if _hand_props != null and _hand_props.hidden != on:
		_hand_props.hidden = on


func has(a: String) -> bool:
	return anim.has_animation(tag + "_" + a)


func play(a: String, blend: float = 0.18, restart: bool = false) -> void:
	if a == current and not restart:
		return
	if not has(a):
		a = "idle"
	current = a
	_update_grounding()
	anim.play(tag + "_" + a, blend)
	if restart:
		anim.seek(0.0)


func length(a: String) -> float:
	return anim.get_animation(tag + "_" + a).length if has(a) else 1.0


# 表情：neutral / happy / angry / sad / surprised / shock
func set_face(f: String) -> void:
	if f == face or f == "":
		return
	face = f
	if face_anim and face_anim.has_animation(f):
		face_anim.play(f, 0.0 if tag in ["M02", "M02H"] else 0.12)
		if tag in ["M02", "M02H"]:
			face_anim.advance(0.0) # アトラスの状態間は混ぜず、先頭コマへ切り替える。
		_blinking = 0.0


func _process(delta: float) -> void:
	if face_anim == null:
		return
	if _blinking > 0.0:
		_blinking -= delta
		if _blinking <= 0.0:
			face_anim.play(face, 0.08)
		return
	_blink -= delta
	if _blink <= 0.0:
		_blink = randf_range(2.0, 5.5)
		if face in ["neutral", "happy", "sad", "angry"] and face_anim.has_animation("blink"):
			face_anim.play("blink", 0.04)
			_blinking = face_anim.get_animation("blink").length


func head_pos() -> Vector3:
	if _head < 0:
		return global_position + Vector3(0, height * 0.85, 0)
	return skel.global_transform * (skel.get_bone_global_pose(_head).origin + Vector3(0, 0.3, 0))


func chest_pos() -> Vector3:
	if _body < 0:
		return global_position + Vector3(0, height * 0.55, 0)
	return skel.global_transform * (skel.get_bone_global_pose(_body).origin + Vector3(0, 0.75, 0))


func grip_pos(one_hand: bool) -> Vector3:
	var right := skel.get_bone_global_pose(skel.find_bone("HAND.R")).origin
	if one_hand:
		return skel.global_transform * right
	var left := skel.get_bone_global_pose(skel.find_bone("HAND.L")).origin
	return skel.global_transform * ((left + right) * 0.5)


func foot_position(side: String) -> Vector3:
	var bone := skel.find_bone("FOOT." + side)
	if bone < 0 or not _foot_points.has(bone):
		return global_position + global_basis.x * (-0.15 if side == "L" else 0.15)
	var tr := skel.global_transform * skel.get_bone_global_pose(bone)
	var bottom := tr.origin
	bottom.y = INF
	for point: Vector3 in _foot_points[bone]:
		var world := tr * point
		if world.y < bottom.y:
			bottom = world
	return bottom
