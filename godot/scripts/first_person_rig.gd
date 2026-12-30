extends Skeleton3D
## 一人称の手の、骨組み（first_person_arms.gd が作る。手と腕の写しは、この骨で動く）。
##
## 前は、写しを本体と同じ骨で動かし、置き場所をずらして、走る・跳ぶ腕の振りを打ち消していた。
## 腕を大きく速く振る動きでは、打ち消しきれない分が画面を横切った（2026-12-30 ユーザー：走ったりジャンプした時に、
## 画面をしめすぎている・チラつくくらい高速に動く。測ると、走りで画面の36〜99%を一瞬ふさぎ、手首は1秒に画面28枚分も動いていた）。
## いまは、手ぶらの間は本体の動きを写さない。立ち姿の手を画面の下に置き、動きはここで付ける：
##   歩く・走る　：左右の手が、かわるがわる小さく前後する（速さで大きくなる。1秒に RATE 回まで）。走る間は、少し下がる
##   跳ぶ・降りる：手が体から少し遅れる（上がる時は下へ、落ちる時は上へ）。着地で沈んで、ばねで戻る
##   見回す　　　：手が少し遅れて付いてくる
## 見せ方（first_person_arms.gd の _mode）：
##   bare＝上のとおり / true・reach＝本体の、描かれる腕と同じ形（物を持つ・ロープ） / act＝身ぶり（本体の腕の動きを、控えめに）
##   move＝殺陣（本体の腕の動きを、そのまま。こぶしは前へ出る）

const Arms := preload("res://scripts/first_person_arms.gd")
const SIDES := ["L", "R"]
const FOLLOW := 6.0             # 見せ方を切り替える速さ（毎秒）
const TOP := 5.8                # 走る速さ（m/秒。player.gd の RUN）
const RATE := Vector2(1.15, 1.75)       # 手の行き来（1秒に何回。歩き・走り）
const SWAY := 0.075             # 走りの、手の上下（肩のまわり。ラジアン）
const PUSH := 0.03              # 走りの、手の前後（m）
const LOWER := 0.06             # 走る間、手を下げる角度（ラジアン）
const DRAG := 0.011             # 宙での遅れ（上下の速さ1m/秒あたり、m）
const UP := 0.035               # 手が、もとの場所より上がってよい高さ（m）。これより上へは行かない＝視界をふさがない
const DOWN := 0.12
const SPRING := TAU * 2.4       # 着地のばね
const DAMP := 0.5
const LAND := 0.24              # 着地の速さを、手の沈みの勢いにする割合
const TURN := 0.012             # 見回す速さ1ラジアン/秒あたりの遅れ（ラジアン）
const TURN_MOST := 0.05
# 太い腕のキャラは、立っているだけで画面を広くふさぐ。手の場所を下げて、写る広さをそろえる（m）
const LOW := {"01": 0.09, "02": 0.05, "M02": 0.0}

var vis: Node3D
var skel: Skeleton3D                    # 本体の骨組み
var pl: Node3D
var rows := {}                          # "L"・"R" → {arm, bones, root, hand, idle, last, mode, from, blend}
var _fixed := Transform3D.IDENTITY      # 骨組み → 体（vis）。伸び縮みを除いた、もとの大きさ
var _amount := 0.0
var _phase := 0.0
var _lift := 0.0
var _lift_v := 0.0
var _air := false
var _fall := 0.0
var _yaw := 0.0
var _yaw_has := false
var _lag := 0.0


func setup(owner_vis: Node3D) -> void:
	vis = owner_vis
	skel = vis.skel
	# 親子にしない（置く場所を、骨ごとに骨組みの向きで直に書く）。名前と番号は本体と同じ＝同じ皮（Skin）が使える
	for i in skel.get_bone_count():
		add_bone(skel.get_bone_name(i))
	var at: Node = skel
	while at != null and at != vis:
		if at is Node3D:
			_fixed = (at as Node3D).transform * _fixed
		at = at.get_parent()
	_fixed = Transform3D(_fixed.basis.orthonormalized().scaled(Vector3.ONE * float(vis.SCALE)), _fixed.origin)
	var stand := _standing()
	for side: String in SIDES:
		var root := skel.find_bone(Arms.ARM_ROOT + side)
		var hand := skel.find_bone("HAND." + side)
		var fore := skel.find_bone("FOREARM." + side)
		if root < 0 or hand < 0:
			continue
		var bones: Array[int] = []
		var idle := {}
		var last := {}
		for i in skel.get_bone_count():
			if Arms._is_arm(skel, i, side):
				bones.append(i)
				idle[i] = stand[i]
				last[i] = stand[i]
		rows[side] = {"bones": bones, "root": root, "hand": hand, "fore": fore if fore >= 0 else root, "idle": idle, "last": last, "mode": "", "from": "", "blend": 1.0, "hidden": {}, "grown": 1.0}
	skel.skeleton_updated.connect(_body_drawn)


# 立ち姿（待機の動きの頭）の、全部の骨の場所
func _standing() -> Array[Transform3D]:
	var local: Array[Transform3D] = []
	for i in skel.get_bone_count():
		local.append(skel.get_bone_rest(i))
	var clip := "%s_idle" % vis.tag
	if vis.anim != null and vis.anim.has_animation(clip):
		var a: Animation = vis.anim.get_animation(clip)
		for t in a.get_track_count():
			var b := skel.find_bone(str(a.track_get_path(t).get_concatenated_subnames()))
			if b < 0:
				continue
			var s := local[b].basis.get_scale()
			match a.track_get_type(t):
				Animation.TYPE_POSITION_3D:
					local[b].origin = a.position_track_interpolate(t, 0.0)
				Animation.TYPE_ROTATION_3D:
					local[b].basis = Basis(a.rotation_track_interpolate(t, 0.0)).scaled_local(s)
				Animation.TYPE_SCALE_3D:
					local[b].basis = local[b].basis.orthonormalized().scaled_local(a.scale_track_interpolate(t, 0.0))
	var out: Array[Transform3D] = []
	for i in skel.get_bone_count():
		var parent := skel.get_bone_parent(i)
		out.append(out[parent] * local[i] if parent >= 0 else local[i])
	return out


# 毎コマ（player.gd の _process から）：見せ方と、手の揺れを進める
func step_hands(player: Node3D, delta: float) -> void:
	pl = player
	_stir(delta)
	for side: String in rows:
		var row: Dictionary = rows[side]
		var mode: String = Arms._mode(side, pl)
		if str(row["mode"]) == "":
			row["from"] = mode
		elif mode != str(row["mode"]):
			row["from"] = row["mode"]
			row["blend"] = 0.0
		row["mode"] = mode
		row["blend"] = minf(1.0, float(row["blend"]) + delta * FOLLOW)
		var arm: MeshInstance3D = get_node_or_null(side)
		if arm != null:
			arm.visible = mode != "none"
	_pose()


# 本体の骨が、このコマの形に決まった（歩きの足・物に合わせた腕なども済んだ後）
func _body_drawn() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or pl == null or not is_instance_valid(pl) or not pl.is_inside_tree():
		return
	for side: String in rows:
		var last: Dictionary = rows[side]["last"]
		for b: int in rows[side]["bones"]:
			last[b] = skel.get_bone_global_pose(b)
		var hidden := {}
		for b: int in rows[side]["bones"]:
			if skel.get_bone_pose_scale(b).x < 0.1:
				hidden[b] = true                             # 外してある小道具（hand_props_hide.gd）
		rows[side]["hidden"] = hidden
		# はじけて太った手（star_wrap.gd）。骨そのものの大きさを読む（世界での大きさは、腕の伸び縮みで狂う）
		rows[side]["grown"] = clampf(skel.get_bone_pose_scale(rows[side]["hand"]).x / maxf(skel.get_bone_rest(rows[side]["hand"]).basis.get_scale().x, 0.001), 0.6, 1.8)
	_pose()


func _stir(delta: float) -> void:
	if delta <= 0.0:
		return
	var v: Vector3 = pl.velocity if "velocity" in pl else Vector3.ZERO
	var floor_now: bool = pl.is_on_floor() if pl.has_method("is_on_floor") else true
	var speed := Vector2(v.x, v.z).length()
	var most := clampf(speed / TOP, 0.0, 1.0) if floor_now else 0.0
	_amount = lerpf(_amount, most, 1.0 - exp(-7.0 * delta))
	if speed > 0.3 and floor_now:
		_phase = fposmod(_phase + TAU * lerpf(RATE.x, RATE.y, _amount) * delta, TAU)
	# 宙での遅れと、着地の沈み
	if _air and floor_now:
		_lift_v -= clampf(-_fall * LAND, 0.0, 1.9)
	if not floor_now:
		_fall = v.y
	_air = not floor_now
	var want := clampf(-v.y * DRAG, -0.05, UP) if not floor_now else 0.0
	var left := minf(delta, 0.1)
	while left > 0.0:
		var step := minf(left, 1.0 / 120.0)
		left -= step
		_lift_v += (SPRING * SPRING * (want - _lift) - 2.0 * DAMP * SPRING * _lift_v) * step
		_lift += _lift_v * step
	if _lift > UP or _lift < -DOWN:
		_lift = clampf(_lift, -DOWN, UP)
		_lift_v = 0.0
	# 見回す
	var yaw := Arms._view_yaw(pl)
	if _yaw_has:
		var rate := clampf(angle_difference(_yaw, yaw) / delta, -12.0, 12.0)
		_lag = lerpf(_lag, clampf(-rate * TURN, -TURN_MOST, TURN_MOST), 1.0 - exp(-9.0 * delta))
	_yaw = yaw
	_yaw_has = true


func _pose() -> void:
	if skel == null or not is_instance_valid(skel):
		return
	for side: String in rows:
		var row: Dictionary = rows[side]
		var mode: String = row["mode"]
		if mode == "none" or mode == "":
			continue
		var now := _shape(row, side, mode)
		var k := smoothstep(0.0, 1.0, float(row["blend"]))
		if k < 1.0 and str(row["from"]) != "none":
			var was := _shape(row, side, str(row["from"]))
			for b: int in row["bones"]:
				now[b] = (was[b] as Transform3D).interpolate_with(now[b], k)
		for b: int in row["bones"]:
			var x: Transform3D = now[b]
			set_bone_pose_position(b, x.origin)
			var s := x.basis.get_scale()
			set_bone_pose_scale(b, s)
			set_bone_pose_rotation(b, x.basis.orthonormalized().get_rotation_quaternion())


# その見せ方での、腕の骨の場所（骨 → 骨組みの向きでの場所）
func _shape(row: Dictionary, side: String, mode: String) -> Dictionary:
	var out := {}
	var last: Dictionary = row["last"]
	var home := skel.global_transform.affine_inverse()
	if mode == "bare":
		var mount := home * _mount(row, side, true) * _fixed
		var idle: Dictionary = row["idle"]
		var grown: float = row["grown"]
		var wrist: Vector3 = (idle[row["hand"]] as Transform3D).origin
		for b: int in row["bones"]:
			var x: Transform3D = idle[b]
			if b != int(row["root"]) and b != int(row["fore"]):
				x = Transform3D(Basis.from_scale(Vector3.ONE * grown), wrist - wrist * grown) * x
				if (row["hidden"] as Dictionary).has(b):
					x.basis = x.basis.scaled_local(Vector3.ONE * 0.001)
			out[b] = mount * x
		return out
	var shift := Transform3D.IDENTITY
	match mode:
		"reach":
			shift = home * Arms._shift_reach(pl, side) * skel.global_transform
		"act":
			shift = home * Arms._shift_act(pl, side, row, float(LOW.get(str(vis.tag), 0.0))) * skel.global_transform
		"move":
			# 肩は、いつも画面の外の同じ所に留める（体ごと踏み込む動きで、腕の付け根が画面に入らないように）
			var body := Transform3D(Basis(Vector3.UP, vis.global_rotation.y), pl.global_position).affine_inverse() * skel.global_transform
			var still: Vector3 = _fixed * (row["idle"][row["root"]] as Transform3D).origin
			var root: Vector3 = body * (last[row["root"]] as Transform3D).origin
			shift = home * _mount(row, side, false) * Transform3D(Basis.IDENTITY, still - root) * body
	for b: int in row["bones"]:
		out[b] = shift * (last[b] as Transform3D)
	return out


# 立ち姿の体（足元が原点、+Z が正面）→ 世界。stir＝手ぶらの時（腕を起こして、揺れも付ける）。肩を目の少し下に置き、腕を前へ起こして、手が画面の下に少し見えるようにする
func _mount(row: Dictionary, side: String, stir: bool) -> Transform3D:
	var idle: Dictionary = row["idle"]
	var shoulder: Vector3 = _fixed * (idle[row["root"]] as Transform3D).origin
	var hand: Vector3 = _fixed * (idle[row["hand"]] as Transform3D).origin
	var eye_y: float = pl.cam.global_position.y - pl.global_position.y
	var reach := Vector2(hand.z - shoulder.z, shoulder.y - hand.y)
	var tilt: float = reach.angle() - Arms._slope(maxf(reach.length(), 0.1))
	var left := side == "L"
	var ahead := 0.0
	var lift := -float(LOW.get(str(vis.tag), 0.0))
	var turn_by := 0.0
	if stir:
		var swing := sin(_phase + (0.0 if left else PI)) * _amount
		tilt += SWAY * swing - LOWER * _amount
		ahead = PUSH * swing
		lift += _lift - 0.008 * _amount * (1.0 - cos(_phase * 2.0))
		turn_by = _lag
	# 肩のまわりに起こしてから、手首が画面の角に来るように開く（右手は -X の側。肩は、手首の少し外）
	var lifted: Vector3 = Basis(Vector3.RIGHT, -tilt) * (hand - shoulder)
	var flat := maxf(Vector2(lifted.x, lifted.z).length(), 0.05)
	var open: float = -Arms.INWARD if left else Arms.INWARD
	var out: float = Arms._corner(pl, Arms.AHEAD + lifted.z) + Arms.INWARD
	var splay: float = asin(clampf(open / flat, -0.85, 0.85)) - atan2(lifted.x, lifted.z)
	var turn := Basis(Vector3.UP, splay) * Basis(Vector3.RIGHT, -tilt)
	if not stir:
		turn = Basis.IDENTITY                       # 殺陣：腕を起こさない（こぶしは、体の動きのとおり前へ出る）
		out = Arms.SHOULDER
	var place := Transform3D(Basis.IDENTITY, Vector3(out if left else -out, eye_y - Arms.DROP + lift, Arms.AHEAD + ahead))
	var frame := Transform3D(Basis(Vector3.UP, Arms._view_yaw(pl) + PI + turn_by), pl.global_position)
	var eye := Transform3D(Basis.IDENTITY, Vector3(0.0, eye_y, 0.0))
	var look := eye * Transform3D(Basis(Vector3.RIGHT, -Arms._view_pitch(pl) * Arms.LOOK), Vector3.ZERO) * eye.affine_inverse()
	return frame * look * place * Transform3D(turn, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -shoulder)


# いま描かれている、腕の付け根と手首（世界の座標）
func drawn(side: String) -> Array:
	var row: Dictionary = rows.get(side, {})
	if row.is_empty():
		return [global_position, global_position]
	return [global_transform * get_bone_pose_position(row["root"]), global_transform * get_bone_pose_position(row["hand"])]
