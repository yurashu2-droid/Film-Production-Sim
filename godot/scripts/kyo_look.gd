extends Node3D
## 2人で入る恐竜の着ぐるみの見た目（features/nininbaori.gd が、着ている間だけ1つ作る）。体には付けず、毎コマ、2人の体に重ねる。
##   ・胴：前の人の背骨と、後ろの人の背骨の間に張った1枚の布。離れると伸びて細くなり、近づくとつぶれて太くなる
##   ・首と頭：前の人の頭の後ろから生えて、前の人の見ている方を見る。物を持つと、首を伸ばして口でくわえる
##   ・しっぽ：後ろの人の腰から。節ごとに、少しずつ遅れてついて来る（振ると、先がいちばん最後に来る）
##   ・後ろに人がいない間は、後ろ半分がしぼんで、床を引きずられる
## 前の人の顔は、首の付け根の穴から出ている。体を減らす計算と、キャラごとの大きさは、どてら（nini_look.gd）と同じ物を使う
const Nini := preload("res://scripts/nini_look.gd")
const FirstPersonArms := preload("res://scripts/first_person_arms.gd")
const MODEL := preload("res://assets/production/kyoryu/kyoryu.glb")
const CLOTH := preload("res://assets/production/kyoryu/kyoryu_cloth.gdshader")
const INSIDE := preload("res://assets/production/kyoryu/kyoryu_inside.gdshader")

const APART := 0.85              # 作った時の、2人の間（m）
const MIDS := [["MID1", 0.353], ["MID2", 0.671]]
const NECKS := ["NECK0", "NECK1", "NECK2", "NECK3", "NECK4"]
const TAILS := ["TAIL0", "TAIL1", "TAIL2", "TAIL3", "TAIL4", "TAIL5"]
const TAIL_TIP := Vector3(0, 0.68, -2.72)
const NECK_AT := [0.0, 0.20, 0.41, 0.62, 0.84]        # 首の節の、根もと（0）から頭（1）までの割合
const LONG := 2.95               # 首がのびる、いちばん遠く（根もとから口まで・m）
const SNOUT := 0.56              # 頭の付け根から、口の先まで（m）
const WIND := 0.20               # しっぽを振る：引く秒
const SWEEP := 0.17              # 　　　　　　：振り抜く秒
const ROAR_IN := 0.24            # がおー：首を引く秒
const ROAR := 1.25               # 　　　：終わるまでの秒

static var _tops: Dictionary = {}        # キャラ → 頭のてっぺん（m）

var skel: Skeleton3D
var body: MeshInstance3D
var dome: MeshInstance3D                 # 目の前の布（後ろの人の自分の画面だけ）
var frame := Transform3D.IDENTITY        # 前の人の足もと（向き・傾きつき）
var fit := Vector3.ONE
var _points := PackedVector3Array()      # くわえている物の形（物から見た点）
var _spot := Vector3.ZERO                # その中の、かんでいる所
var _over := Vector3.UP                  # かんだ時に上だった向き（物から見て）
var _grip := 0.0                         # くわえた口が、物にぴったり付いている度合い
var mouth_at := Vector3.ZERO             # 口の先（ワールド）
var tail_yaw := 0.0                      # しっぽの付け根の向き（ワールド）
var stretch := 1.0                       # 胴の長さ（作った時の何倍か）

var _rest: Dictionary = {}               # 骨 → [番号, 場所, 休みの向き, 骨の並び（横・上・先の向き）]
var _far := Vector3.ZERO                 # この節の場所（骨は、ここからの場所で置く）
var _front_tag := ""
var _top := 1.77
var _t := 0.0
var _last := Vector3.INF
var _speed := Vector3.ZERO
var _rear := Vector3.INF                 # 後ろ半分の足もと
var _rear_yaw := 0.0
var _rear_y := 0.0
var _fill := 0.0
var _fill_v := 0.0
var _squash := 0.0
var _squash_v := 0.0
var _hem := Vector3.ZERO
var _hem_v := Vector3.ZERO
var _head := Vector3.INF                 # 頭の付け根（ワールド）
var _head_v := Vector3.ZERO
var _face := Quaternion.IDENTITY         # 頭の向き
var _jaw := 0.0
var _jaw_v := 0.0
var _arm: Array = [0.0, 0.0]
var _arm_v: Array = [0.0, 0.0]
var _yaw: Array = []                     # しっぽの節の向き（ワールド）
var _yaw_v: Array = []
var _bob: Array = []                     # 　　　　　　上下
var _bob_v: Array = []
var _whip := -1.0                        # しっぽを振り始めてからの秒（−1＝振っていない）
var _side := 1.0
var _roar := -1.0
var _wide_eye := 0.0
var _blink := 2.0
var _bite := 0.0                         # くわえた瞬間に、口を大きくあける分
var _held: Node3D
var _root_y := 0.0
var _peek := 0.0                         # 後ろの人が、チャックから顔を出している割合（自分の画面だけ）


func _init() -> void:
	top_level = true
	var model: Node3D = MODEL.instantiate()
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	skel.get_parent().remove_child(skel)
	skel.owner = null
	skel.transform = Transform3D.IDENTITY
	add_child(skel)
	model.free()
	body = skel.find_children("*", "MeshInstance3D", true, false)[0]
	body.owner = null
	dress(body)
	body.custom_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 8, 12))
	_rest = rests(skel)
	for i in TAILS.size():
		_yaw.append(0.0)
		_yaw_v.append(0.0)
		_bob.append(0.0)
		_bob_v.append(0.0)


static func dress(mesh: MeshInstance3D) -> void:
	for s in mesh.mesh.get_surface_count():
		var from := mesh.mesh.surface_get_material(s) as BaseMaterial3D
		if from == null or from.albedo_texture == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = CLOTH
		mat.set_shader_parameter("albedo_tex", from.albedo_texture)
		mat.set_shader_parameter("normal_tex", from.normal_texture)
		mat.set_shader_parameter("orm_tex", from.roughness_texture)
		mesh.set_surface_override_material(s, mat)


static var _fold: ArrayMesh = null


# 骨の休みの場所と、並び。首としっぽは、次の節の向き。ほかは、前（＋Z）
static func rests(sk: Skeleton3D) -> Dictionary:
	var out := {}
	var at := {}
	for i in sk.get_bone_count():
		at[sk.get_bone_name(i)] = sk.get_bone_global_rest(i).origin
	for i in sk.get_bone_count():
		var named := sk.get_bone_name(i)
		var along := Vector3.BACK
		if named in NECKS:
			along = ((at["HEAD"] if named == "NECK4" else at["NECK%d" % (int(named.right(1)) + 1)]) - at[named]).normalized()
		elif named in TAILS:
			along = ((TAIL_TIP if named == "TAIL5" else at["TAIL%d" % (int(named.right(1)) + 1)]) - at[named]).normalized()
		out[named] = [i, at[named], sk.get_bone_global_rest(i).basis.orthonormalized(), Basis(Vector3.RIGHT, along.cross(Vector3.RIGHT), along)]
	return out


# 骨を1本置く。along：先の向き、side：着た人の左、grow：横・上・先の伸び縮み
static func put(sk: Skeleton3D, rest: Dictionary, named: String, pos: Vector3, side: Vector3, along: Vector3, grow: Vector3) -> void:
	var row: Array = rest[named]
	along = along.normalized()
	side = (side - along * side.dot(along)).normalized()
	var was: Basis = row[3]
	var turn := Basis(side, along.cross(side), along) * was.inverse()
	var local: Basis = was.inverse() * (row[2] as Basis)
	var size := Vector3.ONE
	for c in 3:
		size[c] = ((local[c] as Vector3) * grow).length()
	sk.set_bone_pose_position(row[0], pos)
	sk.set_bone_pose_rotation(row[0], (turn * (row[2] as Basis)).orthonormalized().get_rotation_quaternion())
	sk.set_bone_pose_scale(row[0], size)


# 並んだ点に沿って、節を置く。points は、節の数＋1
static func thread(sk: Skeleton3D, rest: Dictionary, names: Array, points: Array, side: Vector3, side_end: Vector3, thick: float, tail: bool) -> void:
	for i in names.size():
		var d: Vector3 = (points[i + 1] as Vector3) - (points[i] as Vector3)
		var from: Vector3 = rest[names[i]][1]
		var next: Vector3 = (TAIL_TIP if tail else rest["HEAD"][1]) if i == names.size() - 1 else rest[names[i + 1]][1]
		var long := clampf(d.length() / from.distance_to(next), 0.3, 3.2)
		var thin := clampf(pow(long, -0.42), 0.62, 1.25) * thick
		# 向きは、前の節との間を取る（折れ目を作らない）
		var way := d
		if i > 0:
			way = d.normalized() + ((points[i] as Vector3) - (points[i - 1] as Vector3)).normalized()
		var across := side.lerp(side_end, float(i) / float(names.size() - 1))
		if tail:
			across = way.cross(Vector3.UP)
		put(sk, rest, names[i], points[i], across, way, Vector3(thin, thin, long))


# 畳んだ恐竜（置いてある時・持っている時の物）。首としっぽを丸めて、目を閉じている。
# 骨で曲げたままだと、ほかの仕組み（超能力の光など）には、曲げる前の立った形に見える。曲げた姿を、1つの形に焼いておく
static func folded() -> Node3D:
	var model: Node3D = MODEL.instantiate()
	var out := Node3D.new()
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	sk.get_parent().remove_child(sk)
	sk.owner = null
	model.free()
	var from: MeshInstance3D = sk.find_children("*", "MeshInstance3D", true, false)[0]
	if _fold == null:
		curl(sk)
		_fold = _baked(sk, from)
	var mesh := MeshInstance3D.new()
	mesh.name = "Folded"
	mesh.mesh = _fold
	out.add_child(mesh)
	dress(mesh)
	sk.free()
	return out


# いまの骨の形で、点を動かした固いメッシュ
static func _baked(sk: Skeleton3D, from: MeshInstance3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	var move: Array[Transform3D] = []
	var turn: Array[Basis] = []
	for b in from.skin.get_bind_count():
		var named := str(from.skin.get_bind_name(b))
		var bone: int = sk.find_bone(named) if named != "" else from.skin.get_bind_bone(b)
		var to := sk.get_bone_pose(bone) * from.skin.get_bind_pose(b)          # 親の無い骨だけなので、これが置き場所
		move.append(to)
		turn.append(to.basis.inverse().transposed())
	for s in from.mesh.get_surface_count():
		var arrays := from.mesh.surface_get_arrays(s)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var up: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var tangents: Variant = arrays[Mesh.ARRAY_TANGENT]
		var per := bones.size() / maxi(1, at.size())
		for i in at.size():
			var p := Vector3.ZERO
			var n := Vector3.ZERO
			var t := Vector3.ZERO
			var old := Vector3.ZERO
			if tangents != null:
				old = Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
			for j in per:
				var w := weights[i * per + j]
				if w <= 0.0:
					continue
				var b := bones[i * per + j]
				p += move[b] * at[i] * w
				n += turn[b] * up[i] * w
				t += move[b].basis * old * w
			at[i] = p
			up[i] = n.normalized()
			if tangents != null:
				t = (t - t.dot(up[i]) * up[i]).normalized()
				tangents[i * 4] = t.x
				tangents[i * 4 + 1] = t.y
				tangents[i * 4 + 2] = t.z
		arrays[Mesh.ARRAY_VERTEX] = at
		arrays[Mesh.ARRAY_NORMAL] = up
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_BONES] = null
		arrays[Mesh.ARRAY_WEIGHTS] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, from.mesh.surface_get_material(s))
	return out


static func curl(sk: Skeleton3D) -> void:
	var rest := rests(sk)
	var x := Vector3.RIGHT
	var z := Vector3.BACK
	put(sk, rest, "CHEST", Vector3(0, 0.15, 0.16), x, z, Vector3(0.98, 0.26, 0.92))
	put(sk, rest, "MID1", Vector3(0, 0.14, 0.00), x, z, Vector3(0.96, 0.24, 0.6))
	put(sk, rest, "MID2", Vector3(0, 0.14, -0.10), x, z, Vector3(0.96, 0.24, 0.6))
	put(sk, rest, "HIP", Vector3(0, 0.15, -0.20), x, z, Vector3(0.94, 0.26, 0.86))
	put(sk, rest, "COLLAR", Vector3(0, 0.27, 0.16), x, z, Vector3(1, 0.5, 1))
	put(sk, rest, "HEM_F", Vector3(0, 0.05, 0.16), x, z, Vector3(1.0, 0.25, 0.95))
	put(sk, rest, "HEM_B", Vector3(0, 0.05, -0.20), x, z, Vector3(0.96, 0.25, 0.9))
	var neck: Array = [Vector3(0, 0.24, -0.26), Vector3(0.20, 0.36, -0.42), Vector3(0.44, 0.40, -0.34), Vector3(0.50, 0.40, -0.08), Vector3(0.36, 0.41, 0.12), Vector3(0.12, 0.42, 0.16)]
	thread(sk, rest, NECKS, neck, Vector3(0, 0, -1), Vector3(0, 0.3, 1), 0.92, false)
	var look := Vector3(-0.42, -0.10, 0.90).normalized()
	var side := Vector3.UP.cross(look).normalized()
	head(sk, rest, neck[5], Basis(side, look.cross(side), look), 0.0, 1.0)
	var tail: Array = [Vector3(0, 0.20, -0.42), Vector3(-0.28, 0.17, -0.55), Vector3(-0.52, 0.14, -0.38), Vector3(-0.58, 0.12, -0.10), Vector3(-0.54, 0.10, 0.18), Vector3(-0.40, 0.09, 0.42), Vector3(-0.18, 0.08, 0.58)]
	thread(sk, rest, TAILS, tail, x, x, 0.72, true)
	put(sk, rest, "ARM.L", Vector3(0.36, 0.16, 0.50), x, Vector3(0.3, -0.2, 1), Vector3.ONE * 0.95)
	put(sk, rest, "ARM.R", Vector3(-0.30, 0.16, 0.52), x, Vector3(-0.2, -0.25, 1), Vector3.ONE * 0.95)


# 頭・あご・まぶた。open：口のあき（ラジアン）、lid：まぶた（1＝閉じる、−1＝見開く）
static func head(sk: Skeleton3D, rest: Dictionary, pos: Vector3, turn: Basis, open: float, lid: float) -> void:
	var from: Vector3 = rest["HEAD"][1]
	put(sk, rest, "HEAD", pos, turn.x, turn.z, Vector3.ONE)
	var chew := turn * Basis(Vector3.RIGHT, open)
	put(sk, rest, "JAW", pos + turn * ((rest["JAW"][1] as Vector3) - from), chew.x, chew.z, Vector3.ONE)
	var shut := turn * Basis(Vector3.RIGHT, lid * (1.05 if lid > 0.0 else 0.62))
	for named: String in ["LID.L", "LID.R"]:
		put(sk, rest, named, pos + turn * ((rest[named][1] as Vector3) - from), shut.x, shut.z, Vector3.ONE)


# 頭のてっぺん（帽子・箱も入れて）。首の骨が無いキャラは、体のてっぺん
static func top_of(vis: Node3D) -> float:
	var tag := str(vis.tag)
	if _tops.has(tag):
		return _tops[tag]
	var sk: Skeleton3D = vis.skel
	var top := 1.4
	for mesh: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null or mesh.mesh == null:
			continue
		var full: Mesh = mesh.get_meta("nini_full", mesh.mesh)
		for s in full.get_surface_count():
			var d := Nini._read(full, mesh.skin, sk, s)
			if d.is_empty():
				continue
			for p: Vector3 in d["at"]:
				top = maxf(top, p.y)
	_tops[tag] = top
	return top


# ---- 合図 ----

func bump(power: float) -> void:
	_squash_v += power


func swing(side: float) -> void:
	_whip = 0.0
	_side = side


func roar() -> void:
	_roar = 0.0


func startle() -> void:
	_wide_eye = 1.2
	_bite = 0.5


# ---- 毎コマ ----

# front・back：2人の見た目（CastVisual。後ろは、いなければ null）
# arm：{"front_aim": 前の人の向き, "front_prop": くわえている物, "back_aim": 後ろの人の向き, "roof": 天井までの高さ（床から。無ければ INF）}
func follow(front: Node3D, back: Node3D, arm: Dictionary, delta: float) -> void:
	delta = clampf(delta, 0.0001, 0.1)
	_t += delta
	if str(front.tag) != _front_tag:
		_front_tag = str(front.tag)
		fit = Nini.fit_of(_front_tag, front.skel)
		_top = top_of(front)
	var foot: Vector3 = front.global_position
	var fresh := _last == Vector3.INF or foot.distance_to(_last) > 1.5
	if fresh:
		_last = foot
		_rear = Vector3.INF
		_head = Vector3.INF
	var speed := (foot - _last) / delta
	_last = foot
	var before := _speed
	_speed = _speed.lerp(speed, 1.0 - exp(-18.0 * delta))
	var push := (_speed - before) / delta          # 加速（m/秒²）
	_far = foot
	global_transform = Transform3D(Basis.IDENTITY, foot)
	var row := Nini.spine(front, foot)
	frame = row[0]
	var neck: Vector3 = row[1]
	_springs(back != null, delta)
	var tall := 1.0 - clampf(_squash, -0.16, 0.20)
	var wide := 1.0 + clampf(_squash, -0.16, 0.20) * 0.6
	var f := frame.basis.orthonormalized()

	# 後ろ半分：後ろの人の足もと。いなければ、引きずられる
	var hips := Basis.IDENTITY
	var hip_fit := Vector3.ONE
	var hip_foot := Transform3D.IDENTITY
	if back != null:
		var seat := Nini.spine(back, back.global_position)
		hip_foot = seat[0]
		_rear = back.global_position
		_rear_yaw = back.global_rotation.y
		var b := Nini.fit_of(str(back.tag), back.skel)
		hip_fit = Vector3(b.x, 1.0, b.z)
	else:
		if _rear == Vector3.INF:
			_rear = foot - front.global_basis.z * APART
		var d := _rear - foot
		d.y = 0.0
		if d.length() < 0.01:
			d = -front.global_basis.z
		var height := lerpf(_rear.y, foot.y, 1.0 - exp(-10.0 * delta))
		_rear = foot + d.normalized() * clampf(d.length(), 0.60, 0.96)
		_rear.y = height
		_rear_yaw = lerp_angle(_rear_yaw, atan2(-d.x, -d.z), 1.0 - exp(-8.0 * delta)) if not fresh else atan2(-d.x, -d.z)
		hip_foot = Transform3D(Basis(Vector3.UP, _rear_yaw), _rear)
	hips = hip_foot.basis.orthonormalized()
	var full := clampf(_fill, 0.24, 1.12)

	# 胴
	var chest := Vector3(fit.x * wide, fit.y * tall, fit.z * wide)
	var hip := Vector3(hip_fit.x * wide * lerpf(0.90, 1.0, clampf(_fill, 0.0, 1.0)), full * tall, hip_fit.z * wide)
	var a: Vector3 = frame * Vector3(0, 0.55 * chest.y, 0)
	var b_at: Vector3 = hip_foot * Vector3(0, 0.55 * hip.y, 0)
	var gap := a.distance_to(b_at)
	stretch = gap / APART
	var thin := clampf(pow(stretch, -0.5), 0.66, 1.20)
	var ta := -f.z * gap
	var tb := -hips.z * gap
	_bone("CHEST", a, f.x, f.z, chest)
	_bone("HIP", b_at, hips.x, hips.z, hip)
	for mid: Array in MIDS:
		var t: float = mid[1]
		var p := a * (1.0 + t * t * (2.0 * t - 3.0)) + ta * (t * (1.0 - t) * (1.0 - t)) + b_at * (t * t * (3.0 - 2.0 * t)) + tb * (t * t * (t - 1.0))
		var way := a * (6.0 * t * (t - 1.0)) + ta * ((1.0 - t) * (1.0 - 3.0 * t)) + b_at * (6.0 * t * (1.0 - t)) + tb * (t * (3.0 * t - 2.0))
		if way.length() < 0.05:
			way = b_at - a
		_bone(mid[0], p, f.x.lerp(hips.x, t), -way, Vector3(lerpf(chest.x, hip.x, t) * thin, lerpf(chest.y, hip.y, t) * thin, clampf(way.length() / APART, 0.4, 2.8)))
	_bone("COLLAR", frame * Vector3(0, 1.10 * chest.y, 0) + neck, f.x, f.z, Vector3(clampf(chest.x, 0.95, 1.15), 1.0, clampf(chest.z, 0.95, 1.15)))
	_bone("HEM_F", frame * Vector3(0, 0.30 * chest.y, 0) + _hem, f.x, f.z, chest)
	_bone("HEM_B", hip_foot * Vector3(0, 0.30 * hip.y, 0) + _hem * 0.7, hips.x, hips.z, hip)

	_neck_and_head(front, arm, chest, neck, push, delta)
	_arms(f, chest, push, delta)
	_tail(hips, hip_foot, hip, arm, back, delta)


func _bone(named: String, pos: Vector3, side: Vector3, along: Vector3, grow: Vector3) -> void:
	put(skel, _rest, named, pos - _far, side, along, grow)


func _springs(filled: bool, delta: float) -> void:
	var steps := clampi(ceili(delta / 0.017), 1, 6)
	var dt := delta / float(steps)
	for i in steps:
		_fill_v += ((1.0 if filled else 0.24) - _fill) * 130.0 * dt - _fill_v * 10.0 * dt
		_fill += _fill_v * dt
		_squash_v += -_squash * 210.0 * dt - _squash_v * 11.0 * dt
		_squash += _squash_v * dt
		var lag := Vector3(_speed.x, 0.0, _speed.z).limit_length(6.0) * -0.034
		_hem_v += (lag - _hem) * 120.0 * dt - _hem_v * 9.0 * dt
		_hem = (_hem + _hem_v * dt).limit_length(0.24)


func _neck_and_head(front: Node3D, arm: Dictionary, chest: Vector3, neck: Vector3, push: Vector3, delta: float) -> void:
	var yaw := frame.basis.get_euler().y
	var root: Vector3 = frame * Vector3(0, 1.06 * chest.y, -0.53 * chest.z) + neck * 0.5
	var crown: Vector3 = frame * Vector3(0, _top, 0) + neck
	var aim: Basis = arm.get("front_aim", Basis(Vector3.UP, yaw + PI))
	var ahead := -aim.z
	var turn := clampf(wrapf(atan2(ahead.x, ahead.z) - yaw, -PI, PI), -1.25, 1.25)
	var tilt := clampf(asin(clampf(ahead.y, -1.0, 1.0)), -0.85, 0.75)
	var prop: Node3D = arm.get("front_prop")
	if prop != _held:
		if prop != null:
			_bite = 0.9
		_held = prop
		_grip = 0.0
		_points = _shape(prop) if prop != null else PackedVector3Array()
		if prop != null:
			_gnaw(prop, root)
	# かぶりつくまでは、ばねで追う。くわえた後は、口は物から離れない（遅れてしなるのは、首）
	_grip = move_toward(_grip, 1.0 if prop != null else 0.0, delta * 3.6)
	var tight := smoothstep(0.35, 1.0, _grip) if prop != null else 0.0
	var goal := Vector3.ZERO
	var open := 0.05 + 0.03 * sin(_t * 1.7)
	var lift := crown + Vector3(0, 0.29, 0)
	if prop != null:
		# くわえている物：上のふちを、上からくわえる（着ている人の目から見て、物があごの陰に隠れない）
		var middle: Vector3 = prop.center_global() if prop.has_method("center_global") else prop.global_position
		var out := middle - root
		out.y = 0.0
		out = out.normalized() if out.length() > 0.1 else Vector3(sin(yaw), 0.0, cos(yaw))
		# 物を回して、かんでいる所が横や下へ来たら、かみ直す
		if (prop.global_basis.orthonormalized() * _over).y < 0.5 and _grip >= 1.0:
			_gnaw(prop, root)
			_grip = 0.0
			_bite = 0.6
		var near: Vector3 = prop.global_transform * _spot - Vector3(0, 0.05, 0)
		if near.distance_to(root) > LONG:
			near = root + (near - root).normalized() * LONG
		var to := (out + Vector3(0, clampf((near.y - lift.y) * 1.1 - 0.75, -1.8, -0.70), 0)).normalized()
		turn = wrapf(atan2(to.x, to.z) - yaw, -PI, PI)
		tilt = clampf(asin(clampf(to.y, -1.0, 1.0)), -1.1, 0.9)
		goal = near - to * (SNOUT - 0.10)
		open = 0.34
	else:
		var flat := Vector3(sin(yaw + turn), 0.0, cos(yaw + turn))
		goal = lift + flat * (0.02 + 0.26 * maxf(-tilt, 0.0)) - Vector3(sin(yaw), 0, cos(yaw)) * 0.12 - Vector3(0, 0.10 * maxf(-tilt, 0.0), 0)
		goal += Vector3(0, 0.018 * sin(_t * 1.7), 0)
	var roof: float = arm.get("roof", INF)
	if goal.y > roof - 0.34:
		goal.y = roof - 0.34
	var shiver := Vector3.ZERO
	var lid := 0.0
	if _roar >= 0.0:
		_roar += delta
		var fwd := Vector3(sin(yaw + turn), 0.0, cos(yaw + turn))
		if _roar < ROAR_IN:
			# 引く（予備動作）：首をちぢめて、口を閉じる
			var k := smoothstep(0.0, ROAR_IN, _roar)
			goal += (-fwd * 0.24 - Vector3(0, 0.15, 0)) * k
			tilt -= 0.30 * k
			open = 0.0
			lid = 0.55 * k
		else:
			var k := 1.0 - smoothstep(ROAR - 0.35, ROAR, _roar)
			goal += (fwd * 0.40 + Vector3(0, 0.12, 0)) * k
			tilt += 0.28 * k
			open = lerpf(open, 0.86 + 0.07 * sin(_t * 41.0), k)
			shiver = Vector3(sin(_t * 57.0), cos(_t * 49.0), sin(_t * 63.0)) * 0.014 * k
			lid = -1.0 * k
		if _roar >= ROAR:
			_roar = -1.0
	var fresh := _head == Vector3.INF
	if fresh:
		_head = goal
		_head_v = Vector3.ZERO
		_face = Quaternion(Basis(Vector3.UP, yaw + turn) * Basis(Vector3.RIGHT, -tilt))
	var steps := clampi(ceili(delta / 0.017), 1, 6)
	var dt := delta / float(steps)
	var stiff := 190.0 if prop != null else (260.0 if _roar >= 0.0 else 120.0)
	var soft := 22.0 if prop != null else (17.0 if _roar >= 0.0 else 10.5)
	var was := _head_v.y
	for i in steps:
		_head_v += ((goal - _head) * stiff - (_head_v - _speed) * soft) * dt
		_head += _head_v * dt
	if _head.distance_to(goal) > 0.75:
		_head = goal + (_head - goal).limit_length(0.75)
	_head = _head.lerp(goal, tight)
	var lurch := (_head_v.y - was) / delta
	# 頭の向き：遅れて振り向く。急に走ると、あごが上がる
	var nod := clampf((_head - goal).dot(Vector3(sin(yaw), 0, cos(yaw))) * 1.1, -0.5, 0.5)
	var facing := Quaternion(Basis(Vector3.UP, yaw + turn) * Basis(Vector3.RIGHT, -tilt + nod) * Basis(Vector3.BACK, clampf((_head - goal).dot(frame.basis.x) * -0.9, -0.4, 0.4)))
	_face = _face.slerp(facing, maxf(1.0 - exp(-(13.0 if prop == null else 20.0) * delta), tight)).normalized()
	_bite = move_toward(_bite, 0.0, delta * 3.2)
	open += _bite * 0.8
	for i in steps:
		_jaw_v += ((open - _jaw) * 340.0 - _jaw_v * 19.0 - clampf(lurch, -60.0, 60.0) * 0.55) * dt
		_jaw = clampf(_jaw + _jaw_v * dt, 0.0, 1.05)
	# まばたき・見開き
	_blink -= delta
	if _blink < 0.0:
		_blink = 2.2 + 3.0 * absf(sin(_t * 12.9))
	if _blink < 0.16:
		lid = maxf(lid, sin(_blink / 0.16 * PI))
	if _wide_eye > 0.0:
		_wide_eye -= delta
		lid = -1.0
	var pose := Basis(_face)
	var at := _head + shiver
	head(skel, _rest, at - _far, pose, _jaw, lid)
	mouth_at = at + pose * Vector3(0, -0.06, SNOUT)
	# 首：根もとから上へ出て、頭の後ろへ入る曲線
	var long := root.distance_to(at)
	var c1 := root + (frame.basis.y * 0.92 - frame.basis.z * 0.22) * long * 0.52 - ((_head_v - _speed) * 0.05).limit_length(0.20) * tight
	var c2 := at - pose.z * long * 0.24 + Vector3(0, -0.10, 0) * long
	var points: Array = []
	for i in 6:
		var t: float = NECK_AT[i] if i < 5 else 1.0
		var u := 1.0 - t
		points.append(root * (u * u * u) + c1 * (3.0 * u * u * t) + c2 * (3.0 * u * t * t) + at * (t * t * t) - _far)
	thread(skel, _rest, NECKS, points, frame.basis.x, pose.x, clampf((chest.x + 1.0) * 0.5, 0.95, 1.15), false)


# 物の形の点（多ければ間引く）。箱のまん中でなく、見えている形のふちをかむため
static func _shape(prop: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var home := prop.global_transform.affine_inverse()
	for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var to := home * mesh.global_transform
		for s in mesh.mesh.get_surface_count():
			var at: PackedVector3Array = mesh.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for i in range(0, at.size(), maxi(1, at.size() / 600)):
				out.append(to * at[i])
	if out.is_empty():
		out.append(prop.get("center") if prop.get("center") != null else Vector3.ZERO)
	return out


# かむ所を決める：上のふちの、まん中に近い所。同じくらいなら、着ている人に近い方
func _gnaw(prop: Node3D, from: Vector3) -> void:
	var middle: Vector3 = prop.center_global() if prop.has_method("center_global") else prop.global_position
	_over = prop.global_basis.orthonormalized().inverse() * Vector3.UP
	var score := -INF
	for p: Vector3 in _points:
		var at: Vector3 = prop.global_transform * p
		var side := Vector2(at.x - middle.x, at.z - middle.z).length()
		var mark := at.y - side * 0.55 - Vector2(at.x - from.x, at.z - from.z).length() * 0.10
		if mark > score:
			score = mark
			_spot = p


# 小さい手：ぶらぶら。がおーの間は、上げてばたばたする
func _arms(f: Basis, chest: Vector3, push: Vector3, delta: float) -> void:
	var jolt := clampf(push.dot(f.z) * 0.9 + push.y * 1.2, -30.0, 30.0)
	for k in 2:
		var s := 1.0 if k == 0 else -1.0
		var goal := 0.12 * sin(_t * 2.1 + s) + clampf(_speed.length() * 0.05, 0.0, 0.3) * sin(_t * 15.0 + s * 1.4)
		if _roar >= ROAR_IN:
			goal = -1.05 + 0.35 * sin(_t * 26.0 + s * 1.2)
		if _wide_eye > 0.0:
			goal = -1.3
		_arm_v[k] = float(_arm_v[k]) + ((goal - float(_arm[k])) * 160.0 - float(_arm_v[k]) * 9.0 + jolt * 1.6) * delta
		_arm[k] = clampf(float(_arm[k]) + float(_arm_v[k]) * delta, -1.7, 1.2)
		var turn := f * Basis(Vector3.RIGHT, float(_arm[k])) * Basis(Vector3.UP, s * 0.12)
		_bone("ARM.L" if k == 0 else "ARM.R", frame * Vector3(s * 0.33 * chest.x, 0.84 * chest.y, 0.36 * chest.z), turn.x, turn.z, Vector3.ONE)


# しっぽの向き（後ろの人の腰から見て。0＝まっすぐ後ろ）：前を向いている間は、腰の向きと一緒に振れる。
# チャックのすき間から後ろを見ている間は、見ている所へ向く
static func tail_turn(aim: Basis, yaw: float) -> float:
	var way := -aim.z
	var look := wrapf(atan2(way.x, way.z) - yaw, -PI, PI)
	if absf(look) > 1.9:
		return clampf(wrapf(look - PI, -PI, PI), -1.2, 1.2)
	return clampf(look, -0.9, 0.9) * 0.6


func _tail(hips: Basis, foot: Transform3D, hip: Vector3, arm: Dictionary, back: Node3D, delta: float) -> void:
	var yaw := atan2(hips.z.x, hips.z.z)
	var turn := tail_turn(arm["back_aim"], yaw) if back != null and arm.has("back_aim") else 0.0
	var lift := 0.0
	if _whip >= 0.0:
		_whip += delta
		if _whip < WIND:
			turn -= _side * 0.95 * smoothstep(0.0, WIND, _whip)        # 反対へ引く（予備動作）
		elif _whip < WIND + SWEEP:
			turn += _side * lerpf(-0.95, 1.30, (_whip - WIND) / SWEEP)
			lift = 0.10
		else:
			turn += _side * 1.30 * (1.0 - smoothstep(WIND + SWEEP + 0.06, WIND + SWEEP + 0.55, _whip))
		if _whip > WIND + SWEEP + 0.6:
			_whip = -1.0
	var root: Vector3 = foot * Vector3(0, 0.80 * hip.y, -0.43 * hip.z)
	var goal := yaw + PI + turn
	var fresh := absf(_root_y) < 0.0001 or absf(_root_y - root.y) > 1.0
	var rise := (root.y - _root_y) / delta if not fresh else 0.0
	_root_y = root.y
	var steps := clampi(ceili(delta / 0.012), 1, 8)
	var dt := delta / float(steps)
	for i in TAILS.size():
		if fresh:
			_yaw[i] = goal
			_yaw_v[i] = 0.0
			_bob[i] = 0.0
			_bob_v[i] = 0.0
	for n in steps:
		var lead := goal
		var up := clampf(-rise * 0.10, -0.5, 0.5) + lift
		for i in TAILS.size():
			var stiff: float = 620.0 if i == 0 else 430.0
			_yaw_v[i] = float(_yaw_v[i]) + (wrapf(lead - float(_yaw[i]), -PI, PI) * stiff - float(_yaw_v[i]) * (34.0 if i == 0 else 21.0)) * dt
			_yaw[i] = float(_yaw[i]) + float(_yaw_v[i]) * dt
			# 節どうしは、折れすぎない
			var bend := clampf(wrapf(float(_yaw[i]) - lead, -PI, PI), -0.62, 0.62)
			_yaw[i] = lead + bend
			lead = _yaw[i]
			_bob_v[i] = float(_bob_v[i]) + ((up - float(_bob[i])) * 150.0 - float(_bob_v[i]) * 11.0) * dt
			_bob[i] = float(_bob[i]) + float(_bob_v[i]) * dt
			up = float(_bob[i]) * 1.15
	tail_yaw = _yaw[0]
	var points: Array = [root - _far]
	var at := root
	var floor_ := foot.origin.y
	for i in TAILS.size():
		var from: Vector3 = _rest[TAILS[i]][1]
		var next: Vector3 = TAIL_TIP if i == TAILS.size() - 1 else _rest[TAILS[i + 1]][1]
		var d := next - from
		var pitch := asin(d.y / d.length()) + float(_bob[i])
		if back == null:
			pitch -= 0.55 * (1.0 - clampf(_fill, 0.0, 1.0))
		pitch = clampf(pitch, -1.2, 1.2)
		var y: float = _yaw[i]
		at += Vector3(sin(y) * cos(pitch), sin(pitch), cos(y) * cos(pitch)) * d.length()
		at.y = maxf(at.y, floor_ + 0.20 * (1.0 - float(i + 1) / 7.0) + 0.05)
		points.append(at - _far)
	thread(skel, _rest, TAILS, points, Vector3.RIGHT, Vector3.RIGHT, lerpf(0.86, 1.0, clampf(_fill, 0.0, 1.0)), true)


# ---- 後ろの人の、自分の画面 ----

func see_through(on: bool) -> void:
	for s in body.mesh.get_surface_count():
		var mat := body.get_surface_override_material(s) as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("inner", on)


# 後ろの人の目の場所（足もとから）。前を向いている間は、かがんで布の中。後ろを向くと、おしりのチャックから顔を出して、しっぽをのぞく
func eye(aim_yaw: float, height: float, delta: float) -> Vector3:
	var off := absf(wrapf(aim_yaw - _rear_yaw, -PI, PI))          # 視線の向きは −Z なので、0 が真後ろ
	_peek = move_toward(_peek, 1.0 if off < 1.05 else 0.0, delta * 5.0)
	var k := smoothstep(0.0, 1.0, _peek)
	return Vector3(0, height, 0) + Basis(Vector3.UP, _rear_yaw) * Vector3(-0.34, 0.10, -0.58) * k


func inside(cam: Camera3D, step: float) -> void:
	if cam == null:
		if dome != null:
			dome.queue_free()
			dome = null
		return
	if dome == null:
		dome = MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.20
		ball.height = 0.40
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
		dome.top_level = true
		add_child(dome)
	dome.global_transform = Transform3D(Basis(Vector3.UP, _rear_yaw), cam.global_position)
	var look := dome.material_override as ShaderMaterial
	look.set_shader_parameter("sway", step)
	look.set_shader_parameter("peek", smoothstep(0.0, 1.0, _peek))
	look.set_shader_parameter("pull", clampf((stretch - 1.0) * 1.3, 0.0, 1.0))
