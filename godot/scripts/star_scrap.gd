extends Node3D
## ロボットのハリウッドの姿（M02H）がはじけた時、外れて飛ぶ部品（features/star_tape.gd の _pop）。
##   装甲板・下のフォーク：外へ飛ぶ → 床で一度はねる → 平らに寝る
##   前輪：ひとりで前へ転がっていく → おそくなってふらつく → くるくる回りながら、ぱたんと倒れる
##   毛ひもの輪（王様のハリウッドの姿 06H）：腕・すねから、1本ずつ外へ抜けて飛び、床で小さくはねて、ぺたんと寝る
##   石の頭のかけらと、コートのボタン（探偵のハリウッドの姿 03H）：頭が砕けて四方へ、ボタンは前へぴんぴん飛ぶ
##   胴着のボタン2つと、赤い長手袋の口（監督のハリウッドの姿 04H）
##   どれも、最後にひと回りふくらんでから、きゅっと縮んで消える（かけらは残さない）
## 部品の形は tools/build_star_tape.gd が、体の絵から骨ごとに切り出しておく（castM02H_scrap.res）
# 飛ばし方：骨 → [横（体の右が −、左が ＋）, 前, 上, 回る速さ, 残る秒]。乱数にせず、1つずつ決める
const THROW := {
	"PANEL.CL": [2.4, 1.9, 3.6, 7.0, 2.7], "PANEL.CR": [-1.7, 2.6, 4.6, -9.0, 3.0],
	"PANEL.BL": [3.0, -0.9, 2.7, 8.0, 2.5], "PANEL.BR": [-3.1, -0.4, 3.2, -6.5, 2.8],
	"PAD.L": [2.1, -1.6, 5.2, 11.0, 3.1], "PAD.R": [-2.3, -1.9, 4.2, -10.0, 2.6],
	"FORK.2": [1.0, 2.6, 2.4, 5.0, 2.9],
	"PAD.L0": [2.0, 0.9, 5.4, 7.0, 2.9], "PAD.L1": [3.1, -0.8, 4.2, -8.0, 2.6], "PAD.L2": [3.9, 1.5, 3.0, 6.0, 2.4],
	"PAD.R0": [-1.7, -1.2, 5.8, -7.0, 3.0], "PAD.R1": [-3.3, 0.9, 4.0, 8.0, 2.7], "PAD.R2": [-3.8, -1.4, 2.8, -6.0, 2.3],
	"CUFF.L0": [2.6, 2.4, 3.9, 9.0, 2.7], "CUFF.L1": [4.3, 0.3, 2.6, -7.0, 2.4], "CUFF.L2": [3.4, -2.3, 3.4, 8.0, 2.5],
	"CUFF.R0": [-2.4, 2.7, 4.4, -9.0, 2.8], "CUFF.R1": [-4.5, -0.2, 2.3, 7.0, 2.3], "CUFF.R2": [-3.0, -2.6, 3.6, -8.0, 2.6],
	"SHIN.L0": [1.6, 2.9, 2.7, 6.0, 2.5], "SHIN.L2": [2.9, 1.9, 2.0, -5.0, 2.3], "SHIN.L4": [2.2, -1.8, 1.6, 5.0, 2.2],
	"SHIN.R0": [-1.4, 3.1, 3.0, -6.0, 2.6], "SHIN.R2": [-3.1, 1.6, 1.8, 5.0, 2.4], "SHIN.R4": [-2.0, -2.0, 1.7, -5.0, 2.1],
	"BELT": [0.5, 1.3, 6.4, 5.0, 3.2], "BUCKLE": [-0.7, 3.4, 3.8, 12.0, 2.9],
	"GEM0": [1.2, 0.5, 6.8, 9.0, 3.3], "GEM1": [-1.5, -3.0, 4.4, -8.0, 2.8], "GEM2": [-3.9, 0.8, 4.0, 10.0, 2.7], "GEM3": [3.8, -1.2, 3.8, -9.0, 2.6], "GEM4": [-1.0, -1.8, 7.4, 7.0, 3.5],
	"GEM5": [-1.1, 3.6, 5.4, -11.0, 3.0], "GEM6": [3.4, 1.8, 2.6, 8.0, 2.4], "GEM7": [1.6, 3.9, 3.4, 12.0, 2.6], "GEM8": [-2.6, 2.4, 2.2, -10.0, 2.3],
	"BUTTON.L0": [1.5, 4.6, 3.6, 22.0, 2.4], "BUTTON.L1": [2.6, 5.2, 2.6, -24.0, 2.2], "BUTTON.L2": [1.0, 5.6, 2.0, 20.0, 2.0],
	"GAUNTLET.L": [3.4, 1.4, 4.6, 9.0, 2.8], "GAUNTLET.R": [-3.7, 0.6, 3.6, -10.0, 2.5],
	"BUTTON.R0": [-1.8, 4.2, 4.4, -22.0, 2.5], "BUTTON.R1": [-2.9, 4.8, 3.0, 24.0, 2.3], "BUTTON.R2": [-0.8, 6.0, 2.4, -20.0, 2.1],
}
const Wrap := preload("res://scripts/star_wrap.gd")
const FALL := 13.0
const ROLL := 3.4                  # 前輪が転がり出す速さ（m/秒）
const ROLL_TIME := 1.7             # 転がっている秒。この後、倒れる
const TOPPLE := 1.25               # ふらついてから、寝るまで
const WHEEL_LIFE := 3.9

var _bits: Array = []
var _age := 0.0
var _floor := 0.0
var _hard := true               # 鉄の部品（床で鳴る）


static func spawn(parent: Node, vis: Node3D, floor_y: float) -> Node3D:
	var path := "res://assets/cast/cast%s_scrap.res" % vis.tag
	if not ResourceLoader.exists(path):
		return null
	var fx: Node3D = load("res://scripts/star_scrap.gd").new()
	parent.add_child(fx)
	fx.call("_build", vis, load(path), floor_y)
	return fx


# カメラのすぐ前に来た破片は透かす（自分の画面で、目の前をふさがないように）
static func near_clear(from: Material) -> Material:
	var paint := from.duplicate() as BaseMaterial3D
	if paint == null:
		return from
	paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	paint.distance_fade_min_distance = 0.45
	paint.distance_fade_max_distance = 1.0
	return paint


func _build(vis: Node3D, set_of: Resource, floor_y: float) -> void:
	_floor = floor_y
	_hard = str(vis.tag) == "M02H"
	var skel: Skeleton3D = vis.skel
	var skin_of: Material
	for m: MeshInstance3D in skel.find_children("*", "MeshInstance3D", false, false):
		if m.skin != null and skin_of == null and not Wrap.apart(m):
			skin_of = near_clear(m.get_active_material(0))
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://shaders/star_gem_shard.gdshader")
	var face := vis.global_basis.orthonormalized()
	var parts: Dictionary = set_of.get_meta("parts")
	for bone_name: String in parts:
		var row: Dictionary = parts[bone_name]
		var bone := skel.find_bone(str(row.get("bone", bone_name)))
		if bone < 0:
			continue
		var x: Transform3D = skel.global_transform * skel.get_bone_global_pose(bone) * skel.get_bone_global_rest(bone).affine_inverse() * Transform3D(Basis.IDENTITY, row["at"])
		var body := MeshInstance3D.new()
		body.mesh = row["mesh"]
		body.material_override = stone if row.get("gem", false) else skin_of
		add_child(body)
		var size: Vector3 = (row["mesh"] as Mesh).get_aabb().size
		var bit := {"name": bone_name, "node": body, "at": x.origin, "turn": x.basis.orthonormalized(), "size": x.basis.get_scale().x, "hits": 0, "wheel": bone_name == "WHEEL.F"}
		var thin := size.min_axis_index()
		bit["flat"] = Vector3.RIGHT if thin == 0 else (Vector3.UP if thin == 1 else Vector3.BACK)      # 寝た時に、上を向く面
		bit["half"] = size[thin] * 0.5 * float(bit["size"])
		if bit["wheel"]:
			bit["life"] = WHEEL_LIFE
			bit["radius"] = size.y * 0.5 * float(bit["size"])
			bit["way"] = (face * Vector3(0.34, 0, 1)).normalized()
			bit["axle"] = (bit["way"] as Vector3).cross(Vector3.UP).normalized()
			bit["gone"] = 0.0
		else:
			var t: Array = THROW.get(bone_name, [1.0, 1.0, 3.0, 6.0, 2.6])
			bit["speed"] = face * Vector3(t[0], t[2], t[1])
			bit["spin"] = face * Vector3(0.8, 0.35, signf(float(t[3])) * 0.6).normalized() * absf(float(t[3]))
			bit["life"] = float(t[4])
		_bits.append(bit)
	_step(0.0)


func _process(delta: float) -> void:
	_step(minf(delta, 0.05))


func _step(delta: float) -> void:
	_age += delta
	var left := 0
	for bit: Dictionary in _bits:
		var end := _age - float(bit["life"])
		if end > 0.22:
			(bit["node"] as Node3D).visible = false
			continue
		left += 1
		if bit["wheel"]:
			_roll(bit, delta)
		else:
			_fly(bit, delta)
		var grow := 1.0
		if end > 0.0:
			grow = 1.0 + 0.14 * sin(clampf(end / 0.08, 0.0, 1.0) * PI * 0.5) if end < 0.08 else maxf(1.14 * (1.0 - pow((end - 0.08) / 0.14, 2.0)), 0.001)
		(bit["node"] as Node3D).global_transform = Transform3D((bit["turn"] as Basis) * Basis.from_scale(Vector3.ONE * float(bit["size"]) * grow), bit["at"])
	if left == 0:
		queue_free()


func _fly(bit: Dictionary, delta: float) -> void:
	var speed: Vector3 = bit["speed"]
	speed.y -= FALL * delta
	var at: Vector3 = (bit["at"] as Vector3) + speed * delta
	var spin: Vector3 = bit["spin"]
	var turn: Basis = bit["turn"]
	if spin.length() > 0.05:
		turn = Basis(spin.normalized(), spin.length() * delta) * turn
	var up: Vector3 = turn * (bit["flat"] as Vector3)
	var lying := up if up.y >= 0.0 else -up
	# 傾いている間は、角が先に床に着く
	var low := _floor + float(bit["half"]) + 0.10 * (1.0 - lying.y) * float(bit["size"]) / 0.62
	if at.y < low and speed.y < 0.0:
		at.y = low
		bit["hits"] = int(bit["hits"]) + 1
		speed = Vector3(speed.x * 0.55, -speed.y * (0.36 if int(bit["hits"]) < 3 else 0.0), speed.z * 0.55)
		spin *= 0.45
		if int(bit["hits"]) == 1 and str(bit["name"]) in ["PANEL.CR", "PANEL.BL", "PAD.L"]:
			_clank(at, -7.0)
	if int(bit["hits"]) > 0:                # 床に着いたら、平らな向きへ倒れていく
		var tip := lying.cross(Vector3.UP)
		if tip.length() > 0.001:
			turn = Basis(tip.normalized(), minf(lying.angle_to(Vector3.UP), (4.0 + 5.0 * int(bit["hits"])) * delta)) * turn
		speed.x *= 1.0 - minf(delta * 2.2, 1.0)
		speed.z *= 1.0 - minf(delta * 2.2, 1.0)
	bit["at"] = at
	bit["speed"] = speed
	bit["spin"] = spin
	bit["turn"] = turn.orthonormalized()


# 前輪：立って転がる → ふらつく → 円をえがいて、ぱたん
func _roll(bit: Dictionary, delta: float) -> void:
	var radius: float = bit["radius"]
	var way: Vector3 = bit["way"]
	var k := clampf((_age - ROLL_TIME) / TOPPLE, 0.0, 1.0)
	var fast := ROLL * lerpf(1.0, 0.26, smoothstep(0.1, ROLL_TIME, _age)) * (1.0 - smoothstep(0.0, 0.8, k))
	bit["gone"] = float(bit["gone"]) + fast * delta
	# だんだん内側へ曲がり、倒れる時は、くるくる回る
	way = way.rotated(Vector3.UP, (0.25 + 1.1 * smoothstep(0.5, ROLL_TIME, _age) + 9.0 * k * k) * delta * (1.0 if k < 1.0 else 0.0))
	bit["way"] = way
	var lean := 0.10 * sin(_age * 9.0) * smoothstep(0.7, ROLL_TIME, _age) * (1.0 - k) + (PI * 0.5) * pow(k, 2.6)
	if k > 0.86:                            # 寝る間ぎわに、かたかた
		lean -= 0.10 * absf(sin((_age - ROLL_TIME) * 38.0)) * (1.0 - smoothstep(0.86, 1.0, k))
	var side := way.cross(Vector3.UP).normalized()
	var axle := side.rotated(way, lean)     # 車軸の向き。寝ると、真上か真下を向く
	var up := axle.cross(way).normalized()
	if up.y < 0.0:
		up = -up
	var turn := Basis(axle, up, axle.cross(up)).orthonormalized()
	bit["turn"] = turn * Basis(Vector3.RIGHT, -float(bit["gone"]) / radius)
	var flat_at: Vector3 = (bit["at"] as Vector3) + way * fast * delta
	var high := _floor + maxf(radius * cos(minf(lean, PI * 0.5)), float(bit["half"])) + 0.012
	flat_at.y = lerpf(flat_at.y, high, 1.0 - exp(-delta * 18.0)) if _age < 0.4 else high
	bit["at"] = flat_at
	if k >= 1.0 and int(bit["hits"]) == 0:
		bit["hits"] = 1
		_clank(flat_at, -2.0)


func _clank(at: Vector3, db: float) -> void:
	var sound: Node = get_node_or_null("/root/Sfx")
	if _hard and sound != null and sound.has_sound("robot_land"):
		sound.play("robot_land", at, db)
