extends Node3D
## 二人羽織のどてらの見た目（features/nininbaori.gd が、着ている間だけ1つ作る）。体には付けず、毎コマ、前の人の体に重ねる。
##   ・胴：1枚の布。前の人の背骨について動き、裾と背中は遅れてついて来る（assets/production/nini/dotera_body.gdshader）
##   ・袖：肩から手首までの曲線に沿う。後ろに人がいない間は、からっぽの袖がぶらぶらする
##   ・手：後ろの人の体から、手の先だけを抜いた物。前の人の顔と、手の持ち主が違う
##   ・目の前の布：後ろの人の自分の画面にだけ出る（dotera_inside.gdshader）
## 着ている2人の体は、どてらから出る所（前の人＝頭と足、後ろの人＝足）だけを残して描かない（cut()）
const CastVisual := preload("res://scripts/cast_visual.gd")
const FirstPersonArms := preload("res://scripts/first_person_arms.gd")
const MODEL := preload("res://assets/production/nini/dotera.glb")
const BODY := preload("res://assets/production/nini/dotera_body.gdshader")
const SLEEVE := preload("res://assets/production/nini/dotera_sleeve.gdshader")
const INSIDE := preload("res://assets/production/nini/dotera_inside.gdshader")

const COLLAR := 1.17             # どてらの襟の高さ（m）。前の人の頭の下に合わせて、縦に伸ばす
const HEM := 0.28
const HALF := 0.60               # 裾の、横の半分の幅
const SHOULDER := Vector3(0.36, 0.95, 0.02)     # 袖の付け根（着た人の左が ＋X）
const REST_ARM := 0.62           # からっぽの袖の長さ
const LONG := 1.35               # 手が届く、いちばん遠い所（肩から。m）
const SKIP := ["PROP", "CLAP"]   # 手の骨に付いている、キャラの元の小道具

static var _cuts: Dictionary = {}        # キャラ・部品・残す所 → 減らしたメッシュ
static var _hands: Dictionary = {}       # キャラ・左右 → [手のメッシュ, 手首から指先まで（m）]
static var _fits: Dictionary = {}        # キャラ → どてらの大きさ
static var _wides: Dictionary = {}       # キャラ → 裾の高さでの、体の半分の幅（m）

var body: MeshInstance3D
var sleeves: Array = []                  # [左, 右]
var hands: Array = [null, null]
var dome: MeshInstance3D                 # 目の前の布（後ろの人の自分の画面だけ）
var fit := Vector3.ONE
var frame := Transform3D.IDENTITY        # 前の人の足もと（向き・傾きつき）
var hand_at: Array = [Vector3.ZERO, Vector3.ZERO]        # 手首の場所（ワールド）

var _front_tag := ""
var _back_tag := ""
var _wide := 1.0
var _fill := 0.0
var _fill_v := 0.0
var _squash := 0.0
var _squash_v := 0.0
var _hem := Vector3.ZERO
var _hem_v := Vector3.ZERO
var _last := Vector3.INF
var _speed := Vector3.ZERO
var _swing: Array = [Vector3.ZERO, Vector3.ZERO]         # ぶらぶらの、振れている分
var _swing_v: Array = [Vector3.ZERO, Vector3.ZERO]
var _slip: Array = [Vector3.ZERO, Vector3.ZERO]          # 持ち替えた時に、前の場所から寄っていく分
var _mode := ""
var _turn: Array = [Basis.IDENTITY, Basis.IDENTITY]
var _t := 0.0
var _neck := Vector3.ZERO                # 首が、背骨の傾きよりも動いた分（ワールド。m）


func _init() -> void:
	top_level = true
	var model: Node3D = MODEL.instantiate()
	for row: Array in [["Body", BODY], ["Sleeve", SLEEVE], ["Sleeve", SLEEVE]]:
		var source := model.find_child(row[0], true, false) as MeshInstance3D
		var made := MeshInstance3D.new()
		made.mesh = source.mesh
		made.material_override = _material(source, row[1])
		made.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 5, 4))
		add_child(made)
		if row[0] == "Body":
			body = made
		else:
			sleeves.append(made)
	model.free()


static func _material(source: MeshInstance3D, shader: Shader) -> ShaderMaterial:
	var from := source.mesh.surface_get_material(0) as BaseMaterial3D
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("albedo_tex", from.albedo_texture)
	mat.set_shader_parameter("normal_tex", from.normal_texture)
	mat.set_shader_parameter("orm_tex", from.roughness_texture)
	return mat


# 畳んだどてら（置いてある時・持っている時の物）
static func folded() -> Node3D:
	var model: Node3D = MODEL.instantiate()
	var out := Node3D.new()
	var fold := model.find_child("Fold", true, false) as MeshInstance3D
	fold.get_parent().remove_child(fold)
	fold.owner = null
	fold.transform = Transform3D.IDENTITY
	out.add_child(fold)
	model.free()
	return out


# ---- 体のうち、どてらから出る所だけを残す ----

# 骨から、その骨の親をたどって、名前で探す
static func _under(skel: Skeleton3D, bone: int, starts: Array) -> bool:
	while bone >= 0:
		for s: String in starts:
			if skel.get_bone_name(bone).begins_with(s):
				return true
		bone = skel.get_bone_parent(bone)
	return false


# 頂点ごとの [いちばん強い骨, 立ち姿での場所（m）]
static func _read(mesh: Mesh, skin: Skin, skel: Skeleton3D, surface: int) -> Dictionary:
	var arrays := mesh.surface_get_arrays(surface)
	if arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_WEIGHTS] == null:
		return {}
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / maxi(1, points.size())
	var to_bone: Array = []
	var place: Array = []
	for b in skin.get_bind_count():
		var named := str(skin.get_bind_name(b))
		var bone: int = skel.find_bone(named) if named != "" else skin.get_bind_bone(b)
		to_bone.append(bone)
		place.append(skel.get_bone_global_rest(bone) * skin.get_bind_pose(b) if bone >= 0 else Transform3D.IDENTITY)
	var top := PackedInt32Array()
	var at := PackedVector3Array()
	top.resize(points.size())
	at.resize(points.size())
	for i in points.size():
		var most := -1.0
		var bind := 0
		for j in per:
			if weights[i * per + j] > most:
				most = weights[i * per + j]
				bind = bones[i * per + j]
		top[i] = to_bone[bind]
		at[i] = (place[bind] as Transform3D) * points[i] * CastVisual.SCALE
	return {"arrays": arrays, "bone": top, "at": at, "per": per}


static func _index(arrays: Array, count: int) -> PackedInt32Array:
	if arrays[Mesh.ARRAY_INDEX] != null:
		return arrays[Mesh.ARRAY_INDEX]
	var out := PackedInt32Array()
	out.resize(count)
	for i in count:
		out[i] = i
	return out


# role："front"（頭と、裾より下）・"back"（裾より下だけ）・"seen"（腕のほかは全部）
static func _part(tag: String, mesh: MeshInstance3D, full: Mesh, skel: Skeleton3D, role: String) -> ArrayMesh:
	var key := "%s/%s/%s" % [tag, mesh.name, role]
	if _cuts.has(key):
		return _cuts[key]
	var size := fit_of(tag, skel)
	var low := HEM * size.y + 0.14
	var high := COLLAR * size.y + 0.02
	var no_head := skel.find_bone("HEAD") < 0
	var inside: Dictionary = {}
	for b in skel.get_bone_count():
		inside[b] = 2 if _under(skel, b, ["HEAD"]) else (1 if _under(skel, b, ["UPPER_ARM"]) else 0)
	var out := ArrayMesh.new()
	for s in full.get_surface_count():
		var d := _read(full, mesh.skin, skel, s)
		if d.is_empty():
			continue
		var at: PackedVector3Array = d["at"]
		var bone: PackedInt32Array = d["bone"]
		var keep := PackedByteArray()
		keep.resize(at.size())
		for i in at.size():
			var kind: int = inside.get(bone[i], 0)
			var on := kind == 0 and at[i].y < low
			if role == "front":
				# 首も少し残す（あごを上げた時に、襟の中のからっぽが見えないように）
				var neck := at[i].y > high - 0.20 and Vector2(at[i].x, at[i].z).length() < 0.20
				on = on or kind == 2 or (kind == 0 and (neck or (no_head and at[i].y > high - 0.05)))
			elif role == "seen":
				on = kind != 1
			keep[i] = 1 if on else 0
		var arrays: Array = d["arrays"]
		var index := _index(arrays, at.size())
		var kept := PackedInt32Array()
		for t in range(0, index.size() - 2, 3):
			if keep[index[t]] == 1 and keep[index[t + 1]] == 1 and keep[index[t + 2]] == 1:
				kept.append(index[t])
				kept.append(index[t + 1])
				kept.append(index[t + 2])
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if int(d["per"]) == 8 else 0)
		out.surface_set_material(out.get_surface_count() - 1, full.surface_get_material(s))
	_cuts[key] = out if out.get_surface_count() > 0 else null
	return _cuts[key]


# どてらの大きさ：襟を頭の下に合わせ、裾から出る所が、裾より太ければ広げる
static func fit_of(tag: String, skel: Skeleton3D) -> Vector3:
	if _fits.has(tag):
		return _fits[tag]
	var chin := INF
	var wide := 0.0
	var ahead := 0.0
	var has_head := skel.find_bone("HEAD") >= 0
	for mesh: MeshInstance3D in skel.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null or mesh.mesh == null:
			continue
		var full: Mesh = mesh.get_meta("nini_full", mesh.mesh)
		for s in full.get_surface_count():
			var d := _read(full, mesh.skin, skel, s)
			if d.is_empty():
				continue
			var at: PackedVector3Array = d["at"]
			var bone: PackedInt32Array = d["bone"]
			for i in at.size():
				if _under(skel, bone[i], ["HEAD"]):
					chin = minf(chin, at[i].y)
				elif at[i].y > 0.18 and at[i].y < 0.50 and not _under(skel, bone[i], ["UPPER_ARM"]):
					wide = maxf(wide, absf(at[i].x))
					ahead = maxf(ahead, at[i].z)
	var tall := clampf((chin if has_head else 0.98) / COLLAR, 0.80, 1.25)
	_wides[tag] = wide
	_fits[tag] = Vector3(clampf((wide + 0.05) / HALF, 0.95, 1.4), tall, clampf((ahead + 0.05) / 0.46, 0.95, 1.4))
	return _fits[tag]


# 体を減らす。戻すのは uncut()
static func cut(vis: Node3D, role: String) -> void:
	uncut(vis)
	var skel: Skeleton3D = vis.skel
	fit_of(vis.tag, skel)
	vis.set_meta("nini", role)
	# 骨に付けた飾り・持ち物（帽子・背中の札など）：前の人の頭の物だけ残す
	for child: Node in skel.get_children():
		if child is BoneAttachment3D and child.visible and not (role == "front" and _under(skel, skel.find_bone((child as BoneAttachment3D).bone_name), ["HEAD"])):
			child.set_meta("nini_hidden", true)
			child.visible = false
	for mesh: MeshInstance3D in skel.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_parent().name == FirstPersonArms.NODE_NAME:
			continue
		if mesh.skin == null or mesh.mesh == null:
			continue
		# 一人称の腕の写しは、減らす前の体から作って覚えておく（減らした体から作ると、腕の無い写しが残る）
		for side: String in FirstPersonArms.SIDES:
			FirstPersonArms._arm_mesh(vis.tag, mesh, skel, side)
		mesh.set_meta("nini_full", mesh.mesh)
		var part := _part(vis.tag, mesh, mesh.mesh, skel, role)
		if part != null:
			mesh.mesh = part
		elif mesh.visible:
			mesh.set_meta("nini_hidden", true)
			mesh.visible = false


static func uncut(vis: Node3D) -> void:
	if not vis.has_meta("nini"):
		return
	vis.remove_meta("nini")
	for child: Node in (vis.skel as Node).get_children():
		if child.has_meta("nini_hidden") and not child is MeshInstance3D:
			child.visible = true
			child.remove_meta("nini_hidden")
	for mesh: MeshInstance3D in (vis.skel as Node).find_children("*", "MeshInstance3D", true, false):
		if mesh.has_meta("nini_full"):
			mesh.mesh = mesh.get_meta("nini_full")
			mesh.remove_meta("nini_full")
		if mesh.has_meta("nini_hidden"):
			mesh.visible = true
			mesh.remove_meta("nini_hidden")


# 手の先だけのメッシュ。原点は手首。左手は指が ＋X・手のひらが −Y（右手は指が −X）
static func hand_mesh(vis: Node3D, side: String) -> Array:
	var key := "%s/%s" % [vis.tag, side]
	if _hands.has(key):
		return _hands[key]
	var skel: Skeleton3D = vis.skel
	var wrist := skel.find_bone("HAND." + side)
	var knuckle := skel.find_bone("FINGERS." + side)
	var from := skel.get_bone_global_rest(wrist).origin * CastVisual.SCALE
	var joint := skel.get_bone_global_rest(knuckle).origin * CastVisual.SCALE - from if knuckle >= 0 else Vector3.INF
	var out_dir := 1.0 if side == "L" else -1.0
	var bend := Basis(Vector3.BACK, -0.45 * out_dir)           # 指を、少し握った形に
	var out := ArrayMesh.new()
	var fore := ArrayMesh.new()             # 手首から手前の腕。袖の中へ向けて、別に曲げる（手袋の口が、からっぽの穴に見えないように）
	var reach := 0.0
	for mesh: MeshInstance3D in skel.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null or mesh.mesh == null or mesh.get_parent().name == FirstPersonArms.NODE_NAME:
			continue
		var full: Mesh = mesh.get_meta("nini_full", mesh.mesh)
		for s in full.get_surface_count():
			var d := _read(full, mesh.skin, skel, s)
			if d.is_empty():
				continue
			var at: PackedVector3Array = d["at"]
			var bone: PackedInt32Array = d["bone"]
			var normals: PackedVector3Array = d["arrays"][Mesh.ARRAY_NORMAL]
			var keep := PackedByteArray()
			keep.resize(at.size())
			var points := PackedVector3Array()
			points.resize(at.size())
			var elbow := 0.0
			for i in at.size():
				var p := at[i] - from
				if _under(skel, bone[i], SKIP):
					continue
				if _under(skel, bone[i], ["HAND." + side]):
					keep[i] = 1
				elif _under(skel, bone[i], ["FOREARM." + side]) and p.x * out_dir > -0.30:
					keep[i] = 2
					elbow = maxf(elbow, -p.x * out_dir)
				else:
					continue
				if joint != Vector3.INF and _under(skel, bone[i], ["FINGERS." + side]):
					p = joint + bend * (p - joint)
					normals[i] = bend * normals[i]
				points[i] = p
				reach = maxf(reach, p.x * out_dir)
			var arrays: Array = []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = points
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TANGENT] = d["arrays"][Mesh.ARRAY_TANGENT]
			arrays[Mesh.ARRAY_TEX_UV] = d["arrays"][Mesh.ARRAY_TEX_UV]
			arrays[Mesh.ARRAY_COLOR] = d["arrays"][Mesh.ARRAY_COLOR]
			var index := _index(d["arrays"], at.size())
			var skin_mat: Material = mesh.material_override if mesh.material_override != null else mesh.get_active_material(s)
			for part in 2:
				var made: ArrayMesh = out if part == 0 else fore
				if part == 1:
					# 袖口は広いので、腕を奥へ伸ばして、先を閉じる（切り口を見せない）
					var arm := points.duplicate()
					var stretch := clampf(0.26 / maxf(elbow - 0.05, 0.01), 1.0, 1.8)      # 長すぎると、曲がった袖から先が出る
					for i in arm.size():
						var deep := -arm[i].x * out_dir - 0.05
						if keep[i] == 2 and deep > 0.0:
							var thin := lerpf(1.0, 0.04, smoothstep(0.35, 1.0, deep / maxf(elbow - 0.05, 0.01)))
							arm[i] = Vector3(-(0.05 + deep * stretch) * out_dir, arm[i].y * thin, arm[i].z * thin)
					arrays[Mesh.ARRAY_VERTEX] = arm
				var kept := PackedInt32Array()
				for t in range(0, index.size() - 2, 3):
					var a := keep[index[t]]
					var b := keep[index[t + 1]]
					var c := keep[index[t + 2]]
					# 手と腕の境目の三角は、手のほうに入れる
					if a > 0 and b > 0 and c > 0 and (mini(a, mini(b, c)) == 2) == (part == 1):
						kept.append_array([index[t], index[t + 1], index[t + 2]])
				if kept.is_empty():
					continue
				arrays[Mesh.ARRAY_INDEX] = kept
				made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				made.surface_set_material(made.get_surface_count() - 1, skin_mat)
	_hands[key] = [out, maxf(reach, 0.08), fore]
	return _hands[key]


# 顔のまん中・口（ワールド）。頭の骨について動く
static func face_at(vis: Node3D) -> Array:
	var skel: Skeleton3D = vis.skel
	var mouth := -1
	for named: String in ["MOUTH.C", "JAW", "FACE", "HEAD"]:
		mouth = skel.find_bone(named)
		if mouth >= 0:
			break
	var ahead: Vector3 = vis.global_basis.z.normalized()
	if mouth < 0:
		var at: Vector3 = vis.global_position + Vector3(0, 1.32, 0) + ahead * 0.30
		return [at, at]
	var lips: Vector3 = skel.global_transform * skel.get_bone_global_pose(mouth).origin
	var centre: Vector3 = vis.global_position
	var flat := Vector3(centre.x, lips.y, centre.z)
	# 口の骨は、キャラによって顔の中にある：顔の表まで出す
	lips = flat + ahead * maxf(0.30, (lips - flat).dot(ahead))
	return [lips, lips + Vector3(0, 0.12, 0)]


# ---- 毎コマ ----

# front：前の人の見た目（CastVisual）/ back：後ろの人の見た目（いなければ null）
# arm：{"eye": 後ろの人の頭, "aim": 向き（Basis）, "prop": 持っている物（無ければ null）, "one": 片手か, "lag": 後ろの人の遅れ}
func follow(front: Node3D, back: Node3D, arm: Dictionary, delta: float) -> void:
	_t += delta
	if str(front.tag) != _front_tag:
		_front_tag = str(front.tag)
		fit = fit_of(_front_tag, front.skel)
	var foot: Vector3 = front.global_position
	if _last == Vector3.INF or foot.distance_to(_last) > 1.5:
		_last = foot
	var speed := (foot - _last) / maxf(delta, 0.0001)
	_last = foot
	_speed = _speed.lerp(speed, 1.0 - exp(-18.0 * delta))
	_place(front, foot)
	_springs(back != null, delta)
	var turn := frame.basis
	var into := turn.inverse()
	var mat := body.material_override as ShaderMaterial
	body.global_transform = frame
	mat.set_shader_parameter("fit", fit)
	mat.set_shader_parameter("fill", _fill)
	var wide := 1.0
	if back != null:
		fit_of(str(back.tag), back.skel)
		wide = clampf((float(_wides[str(back.tag)]) + 0.06) / (HALF * fit.x), 1.0, 1.45)
	_wide = lerpf(_wide, wide, 1.0 - exp(-10.0 * delta))
	mat.set_shader_parameter("wide_back", _wide)
	mat.set_shader_parameter("squash", clampf(_squash, -0.12, 0.16))
	mat.set_shader_parameter("hem_off", into * _hem)
	mat.set_shader_parameter("neck_off", into * _neck)
	mat.set_shader_parameter("back_off", into * (arm.get("lag", Vector3.ZERO) as Vector3))
	var nod := Vector3.ZERO
	if back != null:
		# 中の人が見回すと、こぶも動く
		var look: Vector3 = into * -(arm["aim"] as Basis).z
		nod = Vector3(look.x * 0.07, clampf(look.y, -0.8, 0.5) * 0.06, clampf(look.z - 1.0, -1.0, 0.0) * 0.03)
		nod += Vector3(sin(_t * 1.9) * 0.006, sin(_t * 2.6) * 0.008, 0.0)
	mat.set_shader_parameter("hump_off", nod)
	_arms(back, arm, delta)


# 前の人の背骨（胴の骨）の、立ち姿からの傾きと上下を、どてらに写す
func _place(front: Node3D, foot: Vector3) -> void:
	var row := spine(front, foot)
	frame = row[0]
	_neck = row[1]


# [足もと（向き・背骨の傾きつき）, 首が、その傾きよりも動いた分]。恐竜の着ぐるみ（kyo_look.gd）も使う
static func spine(front: Node3D, foot: Vector3) -> Array:
	var yaw := Basis(Vector3.UP, front.global_rotation.y)
	var lean := Basis.IDENTITY
	var rise := 0.0
	var skel: Skeleton3D = front.skel
	var bone := skel.find_bone("BODY")
	if bone >= 0:
		var rest := skel.get_bone_global_rest(bone)
		var pose := skel.get_bone_global_pose(bone)
		var to_world := skel.global_basis.orthonormalized()
		var moved := to_world * (pose.basis.orthonormalized() * rest.basis.orthonormalized().inverse()) * to_world.inverse()
		lean = Basis(Quaternion.IDENTITY.slerp(moved.get_rotation_quaternion(), 0.85))
		rise = ((skel.global_transform * pose.origin) - foot).y - rest.origin.y * CastVisual.SCALE
	var pivot := Vector3(0, 0.40, 0)
	var out := Transform3D(Basis.IDENTITY, foot + Vector3(0, clampf(rise, -0.6, 0.3), 0) + pivot) * Transform3D(lean, Vector3.ZERO) * Transform3D(yaw, -pivot)
	# 走る時の前のめりは、背骨の骨だけでは決まらない（腰・首も動く）。首の骨の、本当の場所まで襟を寄せる
	var off := Vector3.ZERO
	var head := skel.find_bone("HEAD")
	if head >= 0:
		var at_rest: Vector3 = front.global_transform.affine_inverse() * (skel.global_transform * skel.get_bone_global_rest(head).origin)
		off = (skel.global_transform * skel.get_bone_global_pose(head).origin - out * at_rest).limit_length(0.6)
	return [out, off]


func _springs(filled: bool, delta: float) -> void:
	var steps := clampi(ceili(delta / 0.017), 1, 5)
	var dt := delta / float(steps)
	for i in steps:
		_fill_v += ((1.0 if filled else 0.0) - _fill) * 150.0 * dt - _fill_v * 11.0 * dt
		_fill += _fill_v * dt
		_squash_v += -_squash * 220.0 * dt - _squash_v * 13.0 * dt
		_squash += _squash_v * dt
		var lag := Vector3(_speed.x, 0.0, _speed.z).limit_length(6.0) * -0.040
		_hem_v += (lag - _hem) * 120.0 * dt - _hem_v * 9.0 * dt
		_hem = (_hem + _hem_v * dt).limit_length(0.26)


# ぽふっ（着た・入った・ぶつかった）
func bump(power: float) -> void:
	_squash_v += power


func _arms(back: Node3D, arm: Dictionary, delta: float) -> void:
	if back != null and str(back.tag) != _back_tag:
		_back_tag = str(back.tag)
		_make_hands(back)
	elif back == null and _back_tag != "":
		_back_tag = ""
		for k in 2:
			(hands[k] as Node).queue_free()
			hands[k] = null
	var prop: Node3D = arm.get("prop")
	var mode := "hang" if back == null else ("hold%d" % prop.get_instance_id() if prop != null else "free")
	var changed := mode != _mode
	_mode = mode
	for k in 2:
		var out := 1.0 if k == 0 else -1.0
		var root: Vector3 = frame * (Vector3(SHOULDER.x * out, SHOULDER.y, SHOULDER.z) * fit) + _neck * 0.80
		var side: Vector3 = frame.basis.x * out
		var goal: Vector3
		var turn := Basis.IDENTITY
		if back == null:
			goal = root + side * 0.10 - Vector3.UP * REST_ARM + frame.basis.z * 0.05
		else:
			var g := _goal(k, arm, prop)
			goal = g[0]
			turn = g[1]
			# 届かない所へは、いっぱいに伸ばす
			if goal.distance_to(root) > LONG:
				goal = root + (goal - root).normalized() * LONG
		if changed:
			_slip[k] = (hand_at[k] as Vector3) - goal if hand_at[k] != Vector3.ZERO else Vector3.ZERO
			_slip[k] = (_slip[k] as Vector3).limit_length(1.6)
		_slip[k] = (_slip[k] as Vector3) * exp(-10.0 * delta)
		# ぶらぶら：からっぽの袖は大きく、何も持っていない手は少し、遅れて振れる
		var loose := 1.0 if back == null else (0.35 if prop == null else 0.0)
		var steps := clampi(ceili(delta / 0.017), 1, 5)
		for i in steps:
			var dt := delta / float(steps)
			var pull := -Vector3(_speed.x, _speed.y * 0.5, _speed.z).limit_length(6.0) * 0.085 * loose
			_swing_v[k] += ((pull - _swing[k]) * (55.0 if back == null else 160.0) - _swing_v[k] * (3.0 if back == null else 12.0)) * dt
			_swing[k] = (_swing[k] + _swing_v[k] * dt as Vector3).limit_length(0.5)
		var at: Vector3 = goal + _slip[k] + _swing[k] * (1.0 if prop == null else 0.0)
		if back == null:
			at = root + (at - root).normalized() * REST_ARM
		hand_at[k] = at
		_turn[k] = turn if changed and back == null else Basis((_turn[k] as Basis).get_rotation_quaternion().slerp(turn.get_rotation_quaternion(), 1.0 - exp(-14.0 * delta)))
		if hands[k] != null:
			(hands[k] as Node3D).global_transform = Transform3D(_turn[k], at)
		_draw_sleeve(k, root, at, side, back == null)


# 手首の場所と、手の向き。k：0＝左・1＝右
func _goal(k: int, arm: Dictionary, prop: Node3D) -> Array:
	var aim: Basis = arm["aim"]
	var ahead := -aim.z
	var left := -aim.x
	var up := aim.y
	var out := left if k == 0 else -left
	var long: float = (hand_mesh_length[k] as float) * 0.62
	if prop != null and not (bool(arm.get("one", false)) and k == 0):
		var box := prop.global_basis.orthonormalized()
		var half: Vector3 = prop.half
		var centre: Vector3 = prop.global_transform * (prop.center as Vector3)
		var wide := absf(box.x.dot(left)) * half.x + absf(box.y.dot(left)) * half.y + absf(box.z.dot(left)) * half.z
		var deep := absf(box.x.dot(ahead)) * half.x + absf(box.y.dot(ahead)) * half.y + absf(box.z.dot(ahead)) * half.z
		if bool(arm.get("one", false)):
			wide = 0.0
		if wide > 0.44:
			# 大きな物：手前の面に、手のひらを当てる
			var at := centre - ahead * (deep + 0.02) + out * 0.26 - up * long
			return [at, _hand_basis(k, up, ahead)]
		# 両側からはさむ。指は前
		return [centre + out * (wide + 0.015) - ahead * long, _hand_basis(k, (ahead * 0.92 + up * 0.12).normalized(), -out)]
	# 何も持っていない：向いている先へ、手を伸ばして探る
	var eye: Vector3 = arm["eye"]
	var grope := Vector3(sin(_t * 2.3 + k * 2.0) * 0.03, sin(_t * 3.1 + k * 1.3) * 0.025, 0.0)
	var reach := 1.22 if prop == null else 0.85
	var free := eye + ahead * reach + out * (0.21 if prop == null else 0.30) - Vector3.UP * (0.50 if prop == null else 0.62) + aim * grope
	return [free, _hand_basis(k, (ahead + up * 0.10).normalized(), -up)]


# 指の向きと、手のひらの向きから
static func _hand_basis(k: int, fingers: Vector3, palm: Vector3) -> Basis:
	var x := fingers if k == 0 else -fingers
	var y := (-palm - x * (-palm).dot(x)).normalized()
	return Basis(x, y, x.cross(y))


var hand_mesh_length: Array = [0.15, 0.15]


func _make_hands(back: Node3D) -> void:
	for k in 2:
		if hands[k] != null:
			(hands[k] as Node).queue_free()
		var made := MeshInstance3D.new()
		var got := hand_mesh(back, "L" if k == 0 else "R")
		made.mesh = got[0]
		hand_mesh_length[k] = got[1]
		var arm := MeshInstance3D.new()
		arm.mesh = got[2]
		arm.name = "Fore"
		made.add_child(arm)
		add_child(made)
		hands[k] = made


func _draw_sleeve(k: int, root: Vector3, at: Vector3, side: Vector3, hanging: bool) -> void:
	var sleeve: MeshInstance3D = sleeves[k]
	sleeve.global_transform = Transform3D(Basis.IDENTITY, root)
	var tip := at - root
	var length := tip.length()
	# たるみ：近い所へ手を出すと、ひじが外と下へふくらむ
	var slack := clampf(0.95 - length, 0.0, 0.6)
	var bend := tip * 0.45 + side * (0.06 + slack * 0.50) - Vector3.UP * (0.04 + slack * 0.42)
	if hanging:
		bend = tip * 0.42 + side * 0.13
	# 手の根もとが、袖口に少しかくれる所まで
	var wrist: Vector3 = tip if hanging else tip - (_turn[k] as Basis).x * (0.025 if k == 0 else -0.025)
	var dir := (wrist - bend).normalized()
	if hands[k] != null:
		# 腕：手首から、袖の中（ひじの方）へ
		var x := dir if k == 0 else -dir
		var palm: Vector3 = (_turn[k] as Basis).y
		var y := palm - x * palm.dot(x)
		y = y.normalized() if y.length() > 0.05 else x.cross((_turn[k] as Basis).z).normalized()
		((hands[k] as Node3D).get_node("Fore") as Node3D).global_transform = Transform3D(Basis(x, y, x.cross(y)), at)
	var ref := (Vector3.UP * (1.0 - absf(dir.y)) + side * absf(dir.y) * 1.2).normalized()
	var mat := sleeve.material_override as ShaderMaterial
	mat.set_shader_parameter("p0", Vector3.ZERO)
	mat.set_shader_parameter("p1", bend)
	mat.set_shader_parameter("p2", wrist)
	mat.set_shader_parameter("up_ref", ref)
	mat.set_shader_parameter("thick", clampf(1.06 - 0.18 * maxf(0.0, length - 0.8), 0.86, 1.0) * lerpf(1.0, fit.x, 0.4))
	mat.set_shader_parameter("flat_out", 1.0 if hanging else 0.0)
	mat.set_shader_parameter("droop", (_hem * 1.3).limit_length(0.22))


# ---- 後ろの人の、自分の画面 ----

func inside(cam: Camera3D, step: float) -> void:
	if cam == null:
		if dome != null:
			dome.queue_free()
			dome = null
		return
	if dome == null:
		dome = MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.30
		ball.height = 0.60
		ball.radial_segments = 48
		ball.rings = 24
		dome.mesh = ball
		var mat := ShaderMaterial.new()
		mat.shader = INSIDE
		mat.render_priority = 100
		dome.material_override = mat
		dome.layers = FirstPersonArms.LAYER
		dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dome.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
		add_child(dome)
	# 布は前の人の背中に付いている：場所は目のまわり、向きは前の人の体
	dome.global_transform = Transform3D(Basis(Vector3.UP, frame.basis.get_euler().y), cam.global_position)
	(dome.material_override as ShaderMaterial).set_shader_parameter("sway", step)
