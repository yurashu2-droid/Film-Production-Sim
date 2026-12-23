extends RefCounted
## 木・茂み・生け垣・鉢植え・草を置く。葉は1枚ずつ形のある、低い面数のモデル（assets/stage/midori/midori.glb）。
##   ・元は places/source/midori/build_midori.py（Blender）。1つの GLB に、形ごとのメッシュが入っている
##   ・木は大きさ 1 で高さ約 4.4m、茂みは半径 1、鉢は大きさ 1 で高さ約 1.1m、草は高さ 1
##   ・塗りと風のゆれは shaders/midori.gdshader（材質は全部で共用）
##   ・木と茂みは1つずつ置く（見えない物は描かない）。草は数が多いので、置く先のメッシュへ流し込む
const Look := preload("res://scripts/production_look.gd")
const Parts := preload("res://scripts/map_parts.gd")
const MODEL := preload("res://assets/stage/midori/midori.glb")
const SHADER := preload("res://shaders/midori.gdshader")

# 種類の名前 → その中から場所ごとに1つ選ぶ。形の名前（ki_a など）をじかに渡してもよい
const KINDS := {
	"street": ["ki_a", "ki_b", "ki_c"],
	"young": ["ki_b", "ki_c", "ki_icho"],
	"far": ["ki_a", "ki_b", "ki_a", "ki_sugi", "ki_b", "ki_c", "ki_sugi", "ki_icho"],
	"bush": ["shige_a", "shige_b", "shige_a", "shige_c"],
}
# 幹と支えの当たり判定（大きさ 1 の時）：[下, 上, 太さ]
const TRUNK := {
	"ki_a": [[Vector3(0, 0, 0), Vector3(0.02, 1.62, 0), 0.26]],
	"ki_b": [[Vector3(0, 0, 0), Vector3(0.0, 2.0, 0), 0.24]],
	"ki_c": [[Vector3(0, 0, 0), Vector3(-0.02, 1.72, 0), 0.24], [Vector3(-0.45, 0, -0.10), Vector3(-0.42, 1.17, -0.10), 0.09], [Vector3(0.45, 0, -0.10), Vector3(0.42, 1.17, -0.10), 0.09]],
	"ki_icho": [[Vector3(0, 0, 0), Vector3(0, 1.5, 0), 0.24]],
	"ki_matsu": [[Vector3(0, 0, 0), Vector3(0.16, 0.5, 0), 0.30], [Vector3(0.16, 0.45, 0), Vector3(0.10, 0.95, 0), 0.28], [Vector3(0.10, 0.95, 0), Vector3(-0.27, 1.6, 0), 0.26],
			[Vector3(1.23, 0, -0.05), Vector3(1.22, 1.34, -0.05), 0.09]],
	"ki_sugi": [[Vector3(0, 0, 0), Vector3(0, 1.2, 0), 0.26]],
}
static var _meshes := {}
static var _mats := {}


# 形を1つ（名前は build_midori.py の Mesh(…)）
static func mesh(nm: String) -> Mesh:
	if _meshes.is_empty():
		var all := MODEL.instantiate()
		for mi: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = mi.mesh
		all.free()
	return _meshes[nm]


# 塗り。"tree" は幹ごとしなる。"grass" は地面に付いたまま、先だけゆれる
static func paint(kind := "tree") -> ShaderMaterial:
	if not _mats.has(kind):
		_mats[kind] = new_paint(kind)
	return _mats[kind]


static func new_paint(kind := "tree") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("grain", Parts._noise())
	m.set_shader_parameter("whole", 0.0 if kind == "grass" else 1.0)
	return m


# 形を1つ置く。s は大きさ（数か Vector3）
static func put(b: Look.Batch, nm: String, pos: Vector3, yaw := 0.0, s: Variant = 1.0) -> void:
	var size: Vector3 = s if s is Vector3 else Vector3.ONE * float(s)
	b.place(mesh(nm), paint(), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), pos))


# 木を1本。向きと形は場所で決まる（毎回同じ）
static func tree(b: Look.Batch, pos: Vector3, s: float, kind := "street", with_pit := true) -> void:
	if with_pit:
		pit(b, pos, 1.3 * s)
	put(b, _pick(pos, kind), pos + Vector3(0, 0.08 * s if with_pit else 0.0, 0), _yaw(pos, kind), s)


# 木の幹と支えの当たり判定（葉は通り抜ける）
static func tree_solid(b: Look.Batch, pos: Vector3, s: float, kind := "street") -> void:
	var turn := Basis(Vector3.UP, _yaw(pos, kind))
	for bar: Array in TRUNK[_pick(pos, kind)]:
		var p: Vector3 = pos + turn * (bar[0] as Vector3) * s
		var q: Vector3 = pos + turn * (bar[1] as Vector3) * s
		var up := (q - p).normalized()
		var x := up.cross(Vector3.BACK).normalized()
		b.solid(Transform3D(Basis(x, up, x.cross(up)), (p + q) * 0.5), Vector3(float(bar[2]) * s, p.distance_to(q), float(bar[2]) * s))


# 茂みを1つ。pos は地面、r は半径
static func bush(b: Look.Batch, pos: Vector3, r: float, kind := "bush") -> void:
	var rng := _rng(pos)
	put(b, _pick(pos, kind), pos, rng.randf() * TAU, Vector3(r, r * rng.randf_range(0.82, 1.08), r))


# 木の植えます：低い縁石で囲んだ土と、草の房
static func pit(b: Look.Batch, pos: Vector3, w: float) -> void:
	var curb := Look.mat("concrete", Color("bdb7a6"))
	var h := w * 0.5
	for k in 4:
		var side := Vector3.RIGHT.rotated(Vector3.UP, PI * 0.5 * k)
		b.box(curb, Transform3D(Basis(Vector3.UP, PI * 0.5 * k), pos + side * (h - 0.06) + Vector3(0, 0.07, 0)), Vector3(0.12, 0.14, w), Look.Batch.GROUND)
	b.boxp(Look.plain(Color("4a3a2c"), 1.0), pos + Vector3(0, 0.05, 0), Vector3(w - 0.2, 0.1, w - 0.2), Look.Batch.ALL)
	var rng := _rng(pos + Vector3(0.5, 0, 0.5))
	for k in 9:
		var a := rng.randf() * TAU
		tuft(b, pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.55, 0.92) * (h - 0.16) + Vector3(0, 0.1, 0), rng.randf_range(0.16, 0.30), rng)


# 草の房を1つ。h は高さ、dry は枯れ具合。ときどき、たんぽぽやねこじゃらしが混じる
static func tuft(b: Look.Batch, pos: Vector3, h: float, rng: RandomNumberGenerator, dry := 0.0, mat: Material = null) -> void:
	var pick := rng.randf()
	var nm: String = ("kare_" if rng.randf() < dry else "kusa_") + ["a", "b", "c"][rng.randi() % 3]
	if pick < 0.05:
		nm = "tanpopo"
		h = clampf(h, 0.14, 0.24)
	elif pick < 0.10:
		nm = "nekoja"
		h = maxf(h * 1.35, 0.3)
	var size := Vector3(h * rng.randf_range(0.85, 1.2), h * 1.1, h * rng.randf_range(0.85, 1.2))
	b.pour(mat if mat != null else paint("grass"), mesh(nm), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(size), pos))


static func _pick(pos: Vector3, kind: String) -> String:
	if not KINDS.has(kind):
		return kind
	var list: Array = KINDS[kind]
	return list[_rng(pos).randi() % list.size()]


# 松は正面（+Z）のまま。ほかの木は場所ごとに向きを変える
static func _yaw(pos: Vector3, kind: String) -> float:
	return 0.0 if kind == "ki_matsu" else _rng(pos + Vector3(3, 0, 7)).randf() * TAU


# 置き場所ごとに決まった乱数（毎回同じ形になる）
static func _rng(pos: Vector3) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(pos.x * 10.0), roundi(pos.y * 10.0), roundi(pos.z * 10.0)))
	return rng
