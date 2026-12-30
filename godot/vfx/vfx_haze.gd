extends Node3D
## 発煙筒の煙（features/smoke_flare.gd が使う）
## 素材：発煙筒の白い煙／どこから：筒の口から、続けて湧く／形の変化：固まりで噴き出す → 広がって巻く → 風と人に押されて流れる
## 終わり：薄い所から消え、細い筋になってたなびく（穴を開けない・縮めない）
## ひとかたまり＝板1枚。形の変化は連番の絵、動きはここで計算する（20回/秒。間は描く時になめらかにつなぐ）
## 同じ合図（どの筒の何個目か）と同じ風なら、どの画面でも同じように流れる。撮影の判定（thick）は、この同じかたまりで測る
const SHADER := preload("res://vfx/shaders/haze_puff.gdshader")
const SHEET := "res://assets/vfx/haze/puff_8x8.png"
const LIFE := 11.0               # ひとかたまりの一生（秒）
const STEP := 1.0 / 20.0
const RHO := 0.90                # 濃さ：まん中を通る光が、exp(-RHO) になる（見た目の thick と組で決めた値）
const FILL := 0.52               # 板の絵の、煙のある所の割合（人の位置336か所で、画面の濃さと比べて決めた。output の確かめは docs に）
const NEAR := Vector2(0.5, 2.4)  # 目のすぐ前の煙は、うすく見せる（中に入っても、まわりが少し見える。描く重さも減る）。シェーダーの near と組
const MOST := 120                # 同時に出す、かたまりの数

class Puff:
	var key := 0                 # 筒の物のID × 1000 ＋ 何個目か
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var from := Vector3.ZERO     # 湧いた所
	var age := 0.0
	var size := 1.0
	var turn := 0.0
	var floor_y := 0.0
	var look := 0                # 壁を見る順番
	var r := 0.0                 # いまの半径と濃さ（動かした時に控える。thick が何度も使う）
	var d := 0.0

var puffs: Array = []
var wind := Callable()           # func(at: Vector3) -> Vector3：そこの風の速さ（m/秒）
var bodies: Array = []           # 通る人 [[場所, 速さ], ...]
var hurry := 1.0                 # 早く消す（撮り直しの時など）
var _acc := 0.0
var _mm: MultiMesh
var _tick := 0
var _box := AABB()               # 煙のある範囲（濃さを測る時、外を通る線はすぐ帰す）


func _ready() -> void:
	top_level = true
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = _disc()
	_mm.instance_count = MOST
	_mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-400, -80, -400), Vector3(800, 200, 800))
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("sheet", load(SHEET))
	mat.set_shader_parameter("near", NEAR)
	node.material_override = mat
	add_child(node)
	global_transform = Transform3D.IDENTITY


# 絵のある所だけの、12角の板（四角の角は、何も無いのに描く分だけ重い）
static func _disc() -> ArrayMesh:
	var at := PackedVector3Array([Vector3.ZERO])
	var uv := PackedVector2Array([Vector2(0.5, 0.5)])
	var order := PackedInt32Array()
	for i in 12:
		var a := TAU * float(i) / 12.0
		var v := Vector2(cos(a), sin(a)) * 0.98 / cos(PI / 12.0)
		at.append(Vector3(v.x, v.y, 0.0))
		uv.append(Vector2(0.5 + v.x * 0.5, 0.5 - v.y * 0.5))
		order.append_array([0, 1 + (i + 1) % 12, 1 + i])
	var rows := []
	rows.resize(Mesh.ARRAY_MAX)
	rows[Mesh.ARRAY_VERTEX] = at
	rows[Mesh.ARRAY_TEX_UV] = uv
	rows[Mesh.ARRAY_INDEX] = order
	var normals := PackedVector3Array()
	normals.resize(13)
	normals.fill(Vector3.BACK)
	rows[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rows)
	return mesh


static func radius(p: Puff) -> float:
	return (0.16 + 1.25 * (1.0 - exp(-p.age / 2.8)) + 0.05 * p.age) * p.size


# いまの濃さ（まん中）。湧いてすぐは濃く、広がるほど薄い
static func density(p: Puff) -> float:
	var k := p.age / LIFE
	return RHO * smoothstep(0.0, 0.03, k) * (1.0 - 0.35 * k) * (1.0 - smoothstep(0.55, 1.0, k))


func emit(key: int, at: Vector3, up: Vector3, carry: Vector3, floor_y: float) -> void:
	if puffs.size() >= MOST:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = key * 7919 + 13
	var p := Puff.new()
	p.key = key
	p.pos = at
	p.from = at
	p.floor_y = floor_y
	p.size = rng.randf_range(0.82, 1.16)
	p.turn = rng.randf_range(0.02, 0.7) * (1.0 if rng.randf() < 0.5 else -1.0)
	p.look = rng.randi_range(0, 9)
	var a := rng.randf() * TAU
	p.vel = up * rng.randf_range(1.1, 1.9) + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.3, 1.9) + carry * 0.6
	p.r = radius(p)
	p.d = density(p)
	puffs.append(p)
	if _box.size == Vector3.ZERO:
		_bound()


func _physics_process(delta: float) -> void:
	_acc += delta
	while _acc >= STEP:
		_acc -= STEP
		_tick += 1
		_move(STEP)


func _move(dt: float) -> void:
	if puffs.is_empty():
		hurry = 1.0
		return
	var space := get_world_3d().direct_space_state
	for p: Puff in puffs:
		var blow: Vector3 = wind.call(p.pos) if wind.is_valid() else Vector3.ZERO
		var r := radius(p)
		# 何も無い時も、ゆっくりさまよう（場所と時刻の、なめらかな渦）
		var t := p.age * 0.55 + float(p.key % 97)
		var drift := Vector3(sin(p.pos.z * 0.9 + t), 0.25 * sin(t * 1.3), cos(p.pos.x * 0.9 + t * 0.8)) * 0.20
		drift.y += 0.06 * exp(-p.age * 0.5) - 0.05 * smoothstep(1.5, 5.0, p.age)          # 冷めると、低くたまる
		p.vel += (drift + blow - p.vel) * (1.0 - exp(-(1.5 + blow.length() * 0.35) * dt))
		for b: Array in bodies:
			var off: Vector3 = p.pos - (b[0] as Vector3)
			var near := 0.5 + r * 0.55
			if off.length_squared() < near * near:
				var flat := Vector3(off.x, 0.0, off.z)
				p.vel += ((b[1] as Vector3) * 1.5 + flat.normalized() * (b[1] as Vector3).length() * 0.9) * dt
		# 壁・床の中へは入らない（何回かに1回、行く先を見る）
		if (_tick + p.look) % 6 == 0 and p.vel.length_squared() > 0.02:
			var q := PhysicsRayQueryParameters3D.create(p.pos, p.pos + p.vel.normalized() * (r * 0.5 + p.vel.length() * dt * 6.0), 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				p.vel = p.vel.slide(hit["normal"]) * 0.8 + (hit["normal"] as Vector3) * 0.1
		p.pos += p.vel * dt
		p.pos.y = maxf(p.pos.y, p.floor_y + r * 0.42)
		# 風に当たるほど、早く散る
		p.age += dt * hurry * (1.0 + minf(blow.length(), 6.0) * 0.22)
	puffs = puffs.filter(func(p: Puff) -> bool: return p.age < LIFE)
	_bound()


func _bound() -> void:
	_box = AABB()
	for p: Puff in puffs:
		p.r = radius(p)
		p.d = density(p)
		var one := AABB(p.pos, Vector3.ZERO).grow(p.r * 1.15)
		_box = one if _box.size == Vector3.ZERO else _box.merge(one)


func _process(_delta: float) -> void:
	var n := mini(puffs.size(), MOST)
	_mm.visible_instance_count = n
	for i in n:
		var p: Puff = puffs[i]
		var r := radius(p)
		_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * r), p.pos + p.vel * _acc))
		_mm.set_instance_custom_data(i, Color(minf((p.age + _acc) / LIFE, 0.9999), p.turn * (1.0 + p.age * 0.05), density(p) / RHO, 0.0))


# from から to までの間にある煙の濃さ（光の残りは exp(-この値)）
func thick(from: Vector3, to: Vector3) -> float:
	if puffs.is_empty() or not _box.intersects_segment(from, to):
		return 0.0
	var dir := to - from
	var far := dir.length()
	if far < 0.01:
		return 0.0
	dir /= far
	var sum := 0.0
	for p: Puff in puffs:
		var rel := p.pos - from
		var along := rel.dot(dir)
		var r := p.r
		if along < -r or along > far + r:
			continue
		var d2 := (rel - dir * along).length_squared()
		if d2 > r * r:
			continue
		var mid := 1.0 - d2 / (r * r)
		sum += p.d * mid * mid * clampf((far - along) / (r * 0.9) + 0.02, 0.0, 1.0) * smoothstep(NEAR.x, NEAR.y, along)
	return sum * FILL


func snapshot() -> Array:
	return puffs.map(func(p: Puff) -> Array: return [p.key, p.pos, p.vel, p.from, p.age, p.size, p.turn, p.floor_y, p.look])


func restore(list: Array) -> void:
	puffs = []
	hurry = 1.0
	for a: Array in list:
		var p := Puff.new()
		p.key = a[0]
		p.pos = a[1]
		p.vel = a[2]
		p.from = a[3]
		p.age = a[4]
		p.size = a[5]
		p.turn = a[6]
		p.floor_y = a[7]
		p.look = a[8]
		puffs.append(p)
	_bound()
