extends SkeletonModifier3D
## ハリウッドの姿は、小さい体を養生テープで無理やり引きしめて作ってある。その「テープと、はみ出す体」。
##   段（level）：0＝きっちり巻いてある（テープの間が、むにっとはみ出す）→ 1 左腕 → 2 右腕と右脚 → 3 腹 → 4 顔と左脚（ふるえる。残りは背中の×だけ）
##   段が進むと、その所のテープがはじけて、端がひらひらし、体が「ぼよん」とふくらむ（ばね。いったん縮んでから、行きすぎて戻る）
## 体の絵は tools/build_star_tape.gd が作った、ふくらむ形の入った物に差し替える。頭と手は、骨の大きさで。動きのデータには触らない
const Strip := preload("res://scripts/star_strip.gd")
const PARTS := ["belly", "arm_l", "arm_r", "leg_l", "leg_r", "head", "hand_l", "hand_r"]
const LEVEL_PARTS := [[], ["arm_l", "hand_l"], ["arm_r", "hand_r", "leg_r"], ["belly"], ["head", "leg_l"]]
const LEVEL_BANDS := [[], [0, 1], [2, 3], [4, 5], [6, 7]]
const BONES := {"head": "HEAD", "hand_l": "HAND.L", "hand_r": "HAND.R"}
const GROW := {"head": 0.34, "hand_l": 0.42, "hand_r": 0.42}      # 骨で大きくする所が、どれだけ大きくなるか
const NECK := {"04H": 0.46}         # ばねの首（監督）：頭はふくらまず、首に巻いたテープがはじけると、びよーんと伸びてゆれる。その長さ
const STIFF := ["M02H"]             # 鉄の体：頭も手もふくらまない。代わりに、板が外れ、フォークが縮み、首が沈む（chopper_rig.gd）
const LAST := 4
const CRACK := [0.0, 0.22, 0.48, 0.74, 1.0]      # 段ごとの、石の頭のひび（探偵。star_gem.gdshader）
const HANG := {"09H": 0.60, "02H": 0.46, "01H": 0.66, "06H": 0.0, "03H": 0.34, "04H": 0.40}             # 腹がふくらんだ時、首から下げた物が前へ出る角度
const LIFT := {"06H": ["BEARD.1", 0.46]}                          # 腹がふくらんだ時、上に乗って前へ出る骨（あごひげ）と、その角度
const ELBOW := {"03H": Vector2(-0.68, 0.26), "04H": Vector2(-0.30, 0.40)}                    # 立ち姿で帯や腰に手をかけている左腕を、ふくらんだ腹が押し出す角度（前・外）
# 長いすそ：脚が後ろへ上がったら（大きく跳ぶ・よじ登る）、その側のすそも持ち上げる（脚が背中を突き抜けないように）。[すその骨, 左脚の分, 右脚の分]
const TRAIN := {"03H": [["COAT1", 0.9, 0.0], ["COAT2", 1.0, 0.6], ["COAT3", 0.6, 1.0], ["COAT4", 0.0, 0.9]]}
const HEAD_BAND := 7
const SPRING := 210.0
const DAMP := 9.0                    # 弱め：3回くらい、ぼよぼよする
const SNAP := 0.10                   # テープがはじける秒

var level := 0
var hair_away := false:                # 髪をしまう衣装の間は、髪の上から留めた頭の帯も隠す（role_wear.gd）
	set(on):
		hair_away = on
		_shown[HEAD_BAND] = 0.0 if on else 1.0
		_show()
var vis: Node3D
var _body: MeshInstance3D
var _tape: MeshInstance3D
var _paint: ShaderMaterial
var _strip_paint: ShaderMaterial
var _ends: Array = []
var _pins: Array = []
var _strips := {}                    # 帯の番号 → star_strip.gd
var _shown := PackedFloat32Array()
var _snap := {}                      # はじけている途中の帯 → 経った秒
var _x := {}                         # 所 → ふくらみ（0〜1。ばねで行きすぎる）
var _v := {}
var _goal := {}
var _wait := {}                      # 所 → ふくらむまでの残り秒（その間は、ぎゅっと縮む）
var _ham := 0.0
var _shape := {}                     # 形の名前 → 番号
var _bone := {}
var _was := Vector3.ZERO
var _speed := 0.0
var _t := 0.0

var _gem: ShaderMaterial              # 石の頭（探偵）。頭の今の置き方と、ひびを渡す
var _crack := 0.0
var _face := -1
var _elbow := 0.0
var _hung: Array = []                # 首から下げた物：[置き場所, 元の置き方, 首の前の場所]

signal popped_out(part: String)          # その所が、ふくらみ始めた（音を鳴らす人へ）


# 体の絵とは別に付いている絵（ロボットの画面とガラス・探偵の石の頭）
static func apart(m: Node) -> bool:
	var n := String(m.name)
	return n.ends_with("_glass") or n.ends_with("_screen") or n.ends_with("_gem")


static func has(tag: String) -> bool:
	return ResourceLoader.exists("res://assets/cast/cast%s_tape.res" % tag)


# この体のテープ（無ければ巻く）。テープの無いキャラなら null
static func of(body: Node3D) -> SkeletonModifier3D:
	var had: Node = body.skel.get_node_or_null("StarWrap")
	if had != null:
		return had
	if not has(str(body.tag)):
		return null
	var made: SkeletonModifier3D = load("res://scripts/star_wrap.gd").new()
	made.name = "StarWrap"
	body.skel.add_child(made)
	made.call("_build", body)
	return made


# その所が、どれだけゆるんでいるか（0〜1。ばねで行きすぎる）
func loose(part: String) -> float:
	return float(_x.get(part, 0.0))


# 首から下げた物を、腹のふくらみに乗せる（首の前を支点に、下を前へ振り出す）
func hang(hook: Node3D, neck: Vector3) -> void:
	_hung.append([hook, hook.transform, neck])
	_show()


func _build(body: Node3D) -> void:
	vis = body
	var tag := str(vis.tag)
	for m: MeshInstance3D in vis.skel.find_children("*", "MeshInstance3D", false, false):
		if m.skin != null and m.mesh != null and m.mesh.get_surface_count() > 0 and not apart(m) and _body == null:
			_body = m
		elif String(m.name).ends_with("_gem"):
			_gem = ShaderMaterial.new()
			_gem.shader = preload("res://shaders/star_gem.gdshader")
			m.material_override = _gem
			_face = vis.skel.find_bone("FACE")
			vis.skel.skeleton_updated.connect(_turn_gem)
	var swell: ArrayMesh = load("res://assets/cast/cast%s_swell.res" % tag)
	if swell.surface_get_material(0) == null:
		swell.surface_set_material(0, _body.mesh.surface_get_material(0))
	_body.mesh = swell
	var wrap: ArrayMesh = load("res://assets/cast/cast%s_tape.res" % tag)
	_ends = wrap.get_meta("ends")
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/star_tape.gdshader")
	_strip_paint = _paint.duplicate()
	_shown.resize(12)
	_shown.fill(1.0)
	_paint.set_shader_parameter("shown", _shown)
	_strip_paint.set_shader_parameter("shown", _shown)
	_tape = MeshInstance3D.new()
	_tape.name = "StarTape"
	_tape.mesh = wrap
	_tape.skin = _body.skin
	_tape.material_override = _paint
	vis.skel.add_child(_tape)
	_tape.skeleton = NodePath("..")
	for i in swell.get_blend_shape_count():
		_shape[String(swell.get_blend_shape_name(i))] = i
	for part: String in PARTS:
		_x[part] = 0.0
		_v[part] = 0.0
		_goal[part] = 0.0
	for part: String in BONES:
		_bone[part] = vis.skel.find_bone(BONES[part])
	_bone["body"] = vis.skel.find_bone("BODY")
	for e: Dictionary in _ends:
		var pin := BoneAttachment3D.new()
		vis.skel.add_child(pin)
		pin.bone_name = e["bone"]
		_pins.append([pin, vis.skel.get_bone_global_rest(vis.skel.find_bone(e["bone"])).affine_inverse()])
	_was = vis.global_position
	_crack = CRACK[level]
	_ham = _ham_goal()
	_sway()
	_show()


# 髪のゆれ方：硬さ、止まりやすさ、重さ、太さ、先の長さ。髪が短くて背中に届かなければ、当たりも要らない
const SWAY := {
	"01H": {"stiff": 10.0, "drag": 0.20, "gravity": 1.5, "radius": 0.11, "tip": 0.2, "back": true},
	"09H": {"stiff": 26.0, "drag": 0.16, "gravity": 0.0, "radius": 0.02, "tip": 0.1, "back": false},      # 段ボールの前髪：硬くて、びよんと戻る
	"M02H": {"stiff": 34.0, "drag": 0.10, "gravity": 0.0, "radius": 0.02, "tip": 0.1, "back": false},     # ばねに乗ったサドルのリーゼント：こきざみに、びよびよ
}


# 何本もゆれる体（毛ひもの王様）：[最初の骨, 最後の骨, 硬さ, 止まりやすさ, 重さ, 太さ, 先の長さ]。動きのデータの形を目標に、遅れて追いかける
const CHAINS := {
	"06H": [
		["HAIR.1", "HAIR.3", 9.0, 0.22, 1.6, 0.10, 0.22], ["BEARD.1", "BEARD.2", 9.0, 0.20, 1.4, 0.07, 0.25],
		["CAPE0.1", "CAPE0.4", 5.0, 0.34, 1.6, 0.05, 0.10], ["CAPE1.1", "CAPE1.4", 5.0, 0.34, 1.6, 0.05, 0.10],
		["CAPE2.1", "CAPE2.4", 5.0, 0.34, 1.6, 0.05, 0.10], ["CAPE3.1", "CAPE3.4", 5.0, 0.34, 1.6, 0.05, 0.10],
	],
	# 探偵の、床までの革のコート：前のふち・脇・背中の6本
	"03H": [
		["COAT0.1", "COAT0.3", 9.0, 0.28, 0.3, 0.05, 0.10], ["COAT1.1", "COAT1.3", 9.0, 0.28, 0.3, 0.05, 0.10],
		["COAT2.1", "COAT2.3", 9.0, 0.28, 0.3, 0.05, 0.10], ["COAT3.1", "COAT3.3", 9.0, 0.28, 0.3, 0.05, 0.10],
		["COAT4.1", "COAT4.3", 9.0, 0.28, 0.3, 0.05, 0.10], ["COAT5.1", "COAT5.3", 9.0, 0.28, 0.3, 0.05, 0.10],
	],
	"04H": [["SCARF.1", "SCARF.4", 6.0, 0.24, 1.0, 0.04, 0.12]],      # 監督の、背中へ流した長いえり巻き
}
# その時の当たり：[骨, 半径, 長さ, 骨からのずれ]。床は、いつも足元の高さ
const BUMPERS := {
	"06H": [["CHEST", 0.30, 0.95, Vector3(0, 0.36, 0.03)], ["BODY", 0.30, 0.70, Vector3(0, 0.05, 0.02)],
		["THIGH.L", 0.24, 0.90, Vector3(0, 0.38, 0)], ["THIGH.R", 0.24, 0.90, Vector3(0, 0.38, 0)],
		["SHIN.L", 0.23, 0.95, Vector3(0, 0.40, 0)], ["SHIN.R", 0.23, 0.95, Vector3(0, 0.40, 0)]],
	"03H": [["THIGH.L", 0.15, 0.86, Vector3(0, 0.40, 0)], ["THIGH.R", 0.15, 0.86, Vector3(0, 0.40, 0)],
		["SHIN.L", 0.13, 0.90, Vector3(0, 0.40, 0)], ["SHIN.R", 0.13, 0.90, Vector3(0, 0.40, 0)]],
	"04H": [["CHEST", 0.16, 0.62, Vector3(0.10, 0.14, 0)], ["THIGH.L", 0.15, 0.86, Vector3(0, 0.36, 0)], ["SHIN.L", 0.12, 0.90, Vector3(0, 0.40, 0)]],
}


func _sway_many(rows: Array) -> void:
	var spring := SpringBoneSimulator3D.new()
	spring.name = "HairSway"
	vis.skel.add_child(spring)
	spring.setting_count = rows.size()
	for i in rows.size():
		var row: Array = rows[i]
		spring.set_root_bone_name(i, row[0])
		spring.set_end_bone_name(i, row[1])
		spring.set_extend_end_bone(i, true)
		spring.set_end_bone_length(i, row[6])
		spring.set_stiffness(i, row[2])
		spring.set_drag(i, row[3])
		spring.set_gravity(i, row[4])
		spring.set_radius(i, row[5])
	for b: Array in BUMPERS.get(str(vis.tag), []):
		var body := SpringBoneCollisionCapsule3D.new()
		spring.add_child(body)
		body.bone_name = b[0]
		body.radius = b[1]
		body.height = b[2]
		body.position_offset = b[3]
	spring.add_child(SpringBoneCollisionPlane3D.new())


# 長い髪（HAIR.1〜3）は、頭の動きに遅れてついて来て、行きすぎて戻る。髪の骨が無いキャラには何もしない
func _sway() -> void:
	if CHAINS.has(str(vis.tag)):
		_sway_many(CHAINS[str(vis.tag)])
		return
	if vis.skel.find_bone("HAIR.1") < 0:
		return
	var how: Dictionary = SWAY.get(str(vis.tag), SWAY["01H"])
	var spring := SpringBoneSimulator3D.new()
	spring.name = "HairSway"
	vis.skel.add_child(spring)
	spring.setting_count = 1
	spring.set_root_bone_name(0, "HAIR.1")
	spring.set_end_bone_name(0, "HAIR.3" if vis.skel.find_bone("HAIR.3") >= 0 else "HAIR.2")
	spring.set_extend_end_bone(0, true)
	spring.set_end_bone_length(0, how["tip"])
	spring.set_stiffness(0, how["stiff"])
	spring.set_drag(0, how["drag"])
	spring.set_gravity(0, how["gravity"])
	spring.set_radius(0, how["radius"])
	if not how["back"]:
		return
	var back := SpringBoneCollisionCapsule3D.new()      # 背中へめり込まない
	spring.add_child(back)
	back.bone_name = "CHEST"
	back.radius = 0.13
	back.height = 0.62
	back.position_offset = Vector3(0, 0.16, 0)


# 段を変える。now＝動きを見せずに、その形にする（途中から見た人・見返しの始まり）
func set_level(to: int, now := false) -> void:
	to = clampi(to, 0, LAST)
	if to == level and not now:
		return
	var up := to > level
	level = to
	var loose: Array = []
	var cut: Array = []
	for i in to + 1:
		loose.append_array(LEVEL_PARTS[i])
		cut.append_array(LEVEL_BANDS[i])
	for part: String in PARTS:
		var want := 1.0 if part in loose else 0.0
		if want != _goal[part]:
			_goal[part] = want
			_wait[part] = 0.10 if up else 0.0
		if now:
			_x[part] = want
			_v[part] = 0.0
			_wait.erase(part)
	for n in _ends.size():
		if n in cut:
			if not _snap.has(n):
				_snap[n] = SNAP if now else -0.10
				if now:
					_peel(n)
		elif _snap.has(n):
			_snap.erase(n)
			_shown[n] = 1.0
			if _strips.has(n):
				_strips[n].queue_free()
				_strips.erase(n)
	if now:
		_ham = _ham_goal()
		_crack = CRACK[level]
	_show()


# 巻き直す時に、帯を順に見せる（0＝まだ、1＝巻き終わり）
func winding(k: float) -> void:
	for n in _ends.size():
		if not _snap.has(n):
			_shown[n] = clampf(k * float(_ends.size()) * 0.55 - float(n) * 0.55 + 0.45, 0.0, 1.0) if k < 1.0 else 1.0
	_paint.set_shader_parameter("shown", _shown)


func _ham_goal() -> float:
	return 0.72 + 0.10 * level


# 帯の途中から、端がはがれて垂れる
func _peel(n: int) -> void:
	if _strips.has(n):
		return
	var strip: MeshInstance3D = Strip.new()
	add_child(strip)
	var e: Dictionary = _ends[n]
	strip.setup(_grip.bind(n), minf(float(e["long"]) * (1.0 - float(e["cut"])) * 0.80, 0.66), _strip_paint, 5.5, n)
	_strips[n] = strip


func _grip(n: int) -> Array:
	var e: Dictionary = _ends[n]
	var pin: BoneAttachment3D = _pins[n][0]
	var x: Transform3D = pin.global_transform * (_pins[n][1] as Transform3D)
	var part := str(e["part"])
	var at: Vector3 = (e["at"] as Vector3) + (e["push"] as Vector3) * float(_x.get(part, 0.0)) + (e["out"] as Vector3) * 0.01
	var along := (x.basis * (e["along"] as Vector3)).normalized()
	var out := (x.basis * (e["out"] as Vector3)).normalized()
	return [x * at, along, along.cross(out).normalized(), out]


# 張り裂けた：付いていたテープを全部はがして渡す（体が作り直されても残るように、holder の子にする）
func burst(holder: Node, floor_y: float) -> Array:
	var out: Array = []
	for n in _ends.size():
		_peel(n)
		var strip: MeshInstance3D = _strips[n]
		strip.reparent(holder)
		strip.global_transform = Transform3D.IDENTITY
		strip.layers = 1
		strip.ground(floor_y)
		out.append(strip)
	_strips.clear()
	return out


func _process(delta: float) -> void:
	if vis == null or delta <= 0.0:
		return
	_t += delta
	# 体が上下すると、ふくらんだ所が遅れてゆれる
	var now := vis.global_position
	var speed := clampf((now.y - _was.y) / delta, -8.0, 8.0)
	var jolt := clampf(speed - _speed, -4.0, 4.0)
	var run := Vector2(now.x - _was.x, now.z - _was.z).length() / delta
	_was = now
	_speed = speed
	for part: String in PARTS:
		if float(_wait.get(part, 0.0)) > 0.0:
			_wait[part] = float(_wait[part]) - delta
			_x[part] = move_toward(_x[part], -0.35, delta * 4.5)          # 予備動作：はじける前に、ぎゅっと締まる
			_v[part] = 0.0
			if float(_wait[part]) <= 0.0:
				popped_out.emit(part)
			continue
		var loose: float = _goal[part]
		_v[part] += ((loose - _x[part]) * SPRING - _v[part] * DAMP) * minf(delta, 0.033)
		if loose > 0.0:
			_v[part] -= jolt * 0.9
			_v[part] += sin(_t * 13.0 + hash(part) % 7) * clampf(run - 1.0, 0.0, 4.0) * 9.0 * delta      # 走ると、たぷたぷ
		_x[part] += _v[part] * minf(delta, 0.033)
	_ham = move_toward(_ham, _ham_goal(), delta * 0.6)
	_crack = move_toward(_crack, CRACK[level], delta * 2.6)          # ぴきっと走って、止まる
	var moving := false
	for n: int in _snap:
		if float(_snap[n]) < SNAP:
			var before: float = _snap[n]
			_snap[n] = minf(before + delta, SNAP)
			if before < 0.0 and float(_snap[n]) >= 0.0:
				_peel(n)
			_shown[n] = lerpf(1.0, float(_ends[n]["cut"]), clampf(float(_snap[n]) / SNAP, 0.0, 1.0))
			moving = true
	if moving:
		_paint.set_shader_parameter("shown", _shown)
	_show()


func _show() -> void:
	for n: int in _snap:
		if float(_snap[n]) >= SNAP:
			_shown[n] = float(_ends[n]["cut"])
	if hair_away:
		_shown[HEAD_BAND] = 0.0
	_paint.set_shader_parameter("shown", _shown)
	var breath := sin(_t * 2.1) * 0.05 + (sin(_t * 47.0) * 0.05 if level >= LAST else 0.0)
	for name_of: String in _shape:
		var part := name_of.substr(name_of.find("_") + 1)
		var x: float = _x[part]
		var amount: float = maxf(x, -0.3) if name_of.begins_with("full") else (_ham + breath) * clampf(1.0 - x, 0.0, 1.35)
		for m: MeshInstance3D in [_body, _tape]:
			if _shape[name_of] < m.get_blend_shape_count():
				m.set_blend_shape_value(_shape[name_of], amount)
	for i in range(_hung.size() - 1, -1, -1):
		var row: Array = _hung[i]
		if not is_instance_valid(row[0]):
			_hung.remove_at(i)
			continue
		var tilt := Transform3D(Basis(Vector3.RIGHT, -float(HANG.get(str(vis.tag), 0.5)) * maxf(float(_x["belly"]), 0.0)), Vector3.ZERO)
		(row[0] as Node3D).transform = (row[1] as Transform3D) * Transform3D(Basis.IDENTITY, row[2]) * tilt * Transform3D(Basis.IDENTITY, -(row[2] as Vector3))
	_tape.layers = _body.layers
	_tape.visible = _body.visible
	var inside := vis.has_meta("nini")          # 2人用の着ぐるみの中：体のテープの端は、布の外へ出さない（頭だけ見える）
	for n: int in _strips:
		_strips[n].layers = _body.layers
		_strips[n].visible = vis.is_visible_in_tree() and not (hair_away if n == HEAD_BAND else inside)


# 石の中の光は、骨組みの形の石で計算する：今の頭を、そこへ戻す行列を渡す
func _turn_gem() -> void:
	var skel: Skeleton3D = vis.skel
	_gem.set_shader_parameter("to_rest", Projection(skel.get_bone_global_rest(_face) * skel.get_bone_global_pose(_face).affine_inverse()))
	_gem.set_shader_parameter("crack", _crack)


# 骨の付け根から先を見て、真下からどれだけ後ろへ上がっているか（一番上がっている所）
func _behind(skel: Skeleton3D, from: String, tips: Array) -> float:
	var at := skel.get_bone_global_pose(skel.find_bone(from)).origin
	var most := -PI
	for tip: String in tips:
		var way := skel.get_bone_global_pose(skel.find_bone(tip)).origin - at
		most = maxf(most, atan2(-way.z, maxf(-way.y, 0.05)))
	return most


func _process_modification_with_delta(_delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or vis == null:
		return
	for part: String in BONES:
		var bone: int = _bone[part]
		if part == "head" and NECK.has(str(vis.tag)):
			if absf(_x[part]) > 0.001:
				skel.set_bone_pose_position(bone, skel.get_bone_pose_position(bone) + Vector3(0, float(NECK[str(vis.tag)]) * float(_x[part]), 0))
				skel.set_bone_pose_rotation(bone, skel.get_bone_pose_rotation(bone) * Quaternion(Vector3.BACK, clampf(float(_v[part]) * 0.035, -0.35, 0.35)))      # 伸び縮みに合わせて、頭が左右へ振れる
		elif bone >= 0 and absf(_x[part]) > 0.001 and not str(vis.tag) in STIFF:
			skel.set_bone_pose_scale(bone, skel.get_bone_pose_scale(bone) * (1.0 + float(GROW[part]) * float(_x[part])))
	if LIFT.has(str(vis.tag)) and float(_x["belly"]) > 0.001:
		var up: Array = LIFT[str(vis.tag)]
		var beard := skel.find_bone(up[0])
		skel.set_bone_pose_rotation(beard, skel.get_bone_pose_rotation(beard) * Quaternion(Vector3.RIGHT, float(up[1]) * float(_x["belly"])))
	if ELBOW.has(str(vis.tag)):
		var at_belt: bool = str(vis.current) == "idle" and not bool(vis._hand_props.hidden)
		_elbow = move_toward(_elbow, 1.0 if at_belt else 0.0, _delta * 6.0)
		var push := _elbow * maxf(float(_x["belly"]), 0.0)
		if push > 0.001:
			var arm := skel.find_bone("UPPER_ARM.L")
			var turn := Basis(Vector3.BACK, float(ELBOW[vis.tag].y) * push) * Basis(Vector3.RIGHT, float(ELBOW[vis.tag].x) * push)
			var up_ := skel.get_bone_global_pose(skel.get_bone_parent(arm)).basis.orthonormalized()
			skel.set_bone_pose_rotation(arm, (up_.inverse() * turn * skel.get_bone_global_pose(arm).basis.orthonormalized()).get_rotation_quaternion())
	if TRAIN.has(str(vis.tag)):
		var legs := [_behind(skel, "THIGH.L", ["SHIN.L", "FOOT.L"]), _behind(skel, "THIGH.R", ["SHIN.R", "FOOT.R"])]
		for row: Array in TRAIN[str(vis.tag)]:
			var hem := skel.find_bone(str(row[0]) + ".1")
			var now := _behind(skel, str(row[0]) + ".1", [str(row[0]) + ".3"])
			var need := maxf((float(legs[0]) + 0.16) * float(row[1]), (float(legs[1]) + 0.16) * float(row[2])) - now
			if need > 0.0:
				var over := skel.get_bone_global_pose(skel.get_bone_parent(hem)).basis.orthonormalized()
				skel.set_bone_pose_rotation(hem, (over.inverse() * Basis(Vector3.RIGHT, minf(need, 1.4)) * skel.get_bone_global_pose(hem).basis.orthonormalized()).get_rotation_quaternion())
	if level >= LAST and int(_bone["body"]) >= 0:
		# もう持たない：体じゅうが、ぶるぶる
		var shake := Vector3(sin(_t * 71.0), 0.0, cos(_t * 63.0)) * 0.012
		skel.set_bone_pose_position(_bone["body"], skel.get_bone_pose_position(_bone["body"]) + shake)
