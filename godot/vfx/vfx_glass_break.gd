extends Node3D
## 飴ガラスが割れる（板・びん）。
##   素材：薄くて軽い、飴の板。割れ口が白く光る
##   どこから：当たった所から。ひびが外へ走り（1/14 秒で1m）、当たった所の破片は、当たった物の勢いで飛ぶ。
##             離れた所の破片は、少し遅れて、ほとんど真下へ落ちる（全部が一度に飛ぶと、紙ふぶきに見える）
##   形の変化：とがった破片。当たった所は細かく、外は大きい。1枚ずつ回りながら落ちる
##   終わり：消えない。床に平らに着いて、そのまま残る（片づけは、撮り直しの時）
## 動きは、割れてからの秒数の式だけで決まる（shaders/candy_shard.gdshader）。age を進めると割れ、戻すと元の板に戻る。
## 同じ種（seed）なら、どの画面でも同じ割れ方になる
const SHARD := preload("res://vfx/shaders/candy_shard.gdshader")
const CRACK := 14.0              # ひびの走る速さ（m/秒）
const THICK := 0.012
const REST := 2.6                # これだけたてば、全部の破片が止まっている（秒）

var age := 0.0:
	set(v):
		age = v
		if _mat != null:
			_mat.set_shader_parameter("age", v)
var pieces := 0
var teeth: Array = []            # 枠に残る破片（板だけ）：[点の列, ...]（板の面の上。m）
var _mat: ShaderMaterial


# 板が割れる。x＝板の置き方（真ん中が原点、+Z が面の向き）、size＝板の大きさ、hit＝当たった所（面の上。m）、
# push＝当たった物の速さ（世界）、floor_y＝床の高さ（世界）、framed＝枠に入っていた（ふちに少し残る）
static func pane(x: Transform3D, size: Vector2, hit: Vector2, push: Vector3, seed_n: int, floor_y: float, framed: bool) -> Node3D:
	var fx: Node3D = new()
	fx.name = "GlassBreak"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var b := x.basis.orthonormalized()
	var list: Array = []
	for poly: PackedVector2Array in cells(size, hit, rng):
		var c := _middle(poly)
		var d := c.distance_to(hit)
		if framed and _on_edge(poly, size) and d > 0.55 and _area(poly) < 0.05 and rng.randf() < 0.75:
			fx.teeth.append(poly)
			continue
		var near := exp(-d * d / 0.30)
		var away := (c - hit).normalized() if d > 0.001 else Vector2.UP
		var v := push * (0.10 + 0.90 * near) * rng.randf_range(0.65, 1.15)
		v += b * Vector3(away.x, away.y, 0.0) * (0.35 + 1.7 * near) * rng.randf_range(0.5, 1.3)
		v += b.z * rng.randf_range(-0.35, 0.35) + Vector3.UP * rng.randf_range(0.0, 1.3) * near
		var wait := d / CRACK + (rng.randf_range(0.02, 0.30) * smoothstep(0.35, 0.95, d))
		list.append(_shard(poly, b, v, wait, rng))
	# 当たった所から出る、細かいかけら
	for i in 70:
		var at := hit + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 0.24
		at = at.clamp(-size * 0.5, size * 0.5)
		var r := rng.randf_range(0.006, 0.017)
		var turn := rng.randf() * TAU
		var tri := PackedVector2Array([at + Vector2.from_angle(turn) * r, at + Vector2.from_angle(turn + 1.9) * r, at + Vector2.from_angle(turn + 4.2) * r * 0.8])
		var v := push * rng.randf_range(0.35, 1.45) + b * Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1.4), rng.randf_range(-0.5, 0.5)) * 1.9
		list.append(_shard(tri, b, v, at.distance_to(hit) / CRACK, rng))
	fx._finish(list, x.origin, floor_y)
	fx._mat.set_shader_parameter("hit_at", b * Vector3(hit.x, hit.y, 0.0))
	fx._mat.set_shader_parameter("crack_speed", CRACK)
	return fx


# びんが割れる：胴・首・底を、曲がった板に分ける
static func bottle(x: Transform3D, tall: float, wide: float, push: Vector3, seed_n: int, floor_y: float, tint: Color) -> Node3D:
	var fx: Node3D = new()
	fx.name = "BottleBreak"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var b := x.basis.orthonormalized()
	var rows := [[0.0, 0.5], [0.24, 0.5], [0.50, 0.5], [0.66, 0.36], [0.80, 0.17], [1.0, 0.17]]
	var list: Array = []
	for r in rows.size() - 1:
		var count := 7 if r < 3 else 4
		var start := rng.randf() * TAU
		for i in count:
			var a0 := start + TAU * float(i) / count
			var a1 := start + TAU * float(i + 1) / count
			var pts: Array = []
			for spec: Array in [[a0, r], [a1, r], [a1, r + 1], [a0, r + 1]]:
				var row: Array = rows[spec[1]]
				pts.append(Vector3(cos(spec[0]) * float(row[1]) * wide, float(row[0]) * tall, sin(spec[0]) * float(row[1]) * wide))
			var out := Vector3(cos((a0 + a1) * 0.5), 0.15, sin((a0 + a1) * 0.5)).normalized()
			# 1枚を、ななめに2つに割る
			for part: Array in ([[0, 1, 2], [0, 2, 3]] if rng.randf() < 0.6 else [[0, 1, 2, 3]]):
				var ring := PackedVector3Array()
				for k: int in part:
					ring.append(b * (pts[k] as Vector3))
				var v := push * rng.randf_range(0.25, 0.75) + b * out * rng.randf_range(0.8, 2.6) + Vector3.UP * rng.randf_range(0.2, 1.8)
				list.append(_row(ring, (b * out).normalized(), v, rng.randf_range(0.0, 0.03), rng))
	for i in 34:
		var at := b * Vector3(rng.randf_range(-0.4, 0.4) * wide, rng.randf_range(0.1, 0.9) * tall, rng.randf_range(-0.4, 0.4) * wide)
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var w := n.cross(u)
		var size := rng.randf_range(0.004, 0.011)
		var ring := PackedVector3Array([at + u * size, at + (w - u * 0.5) * size, at - (w + u * 0.3) * size])
		list.append(_row(ring, n, push * rng.randf_range(0.3, 1.1) + Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 1.4), rng.randf_range(-1, 1)) * 1.7, 0.0, rng))
	fx._finish(list, x.origin, floor_y)
	fx._mat.set_shader_parameter("tint", Color(tint.r, tint.g, tint.b, 0.62))
	fx._mat.set_shader_parameter("rim", Color(tint.r, tint.g, tint.b).lerp(Color.WHITE, 0.55))
	return fx


# 枠に残った、とがった破片（板の置き方で置く、動かない絵）
static func teeth_mesh(list: Array) -> ArrayMesh:
	var rows: Array = []
	var rng := RandomNumberGenerator.new()
	for poly: PackedVector2Array in list:
		rows.append(_shard(poly, Basis.IDENTITY, Vector3.ZERO, 1.0e6, rng))
	return _mesh(rows) if not rows.is_empty() else null


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHARD
	return m


# ---- 割れ目 ----

# 板を、当たった所から広がる割れ目で分ける（放射の線と、くもの巣の輪。となりの線どうしの輪は、わざとずらす）
static func cells(size: Vector2, hit: Vector2, rng: RandomNumberGenerator) -> Array:
	var rect := PackedVector2Array([-size * 0.5, Vector2(size.x, -size.y) * 0.5, size * 0.5, Vector2(-size.x, size.y) * 0.5])
	var spokes := 15
	var base: Array = []
	var bend: Array = []
	for i in spokes:
		base.append(TAU * (float(i) + rng.randf_range(-0.32, 0.32)) / spokes)
		bend.append([rng.randf_range(-0.10, 0.10), rng.randf_range(2.0, 5.0), rng.randf() * TAU])
	var at := func(i: int, r: float) -> Vector2:
		var k := i % spokes
		var turn: float = float(base[k]) + (TAU if i >= spokes else 0.0)
		turn += float(bend[k][0]) * sin(r * float(bend[k][1]) + float(bend[k][2]))
		return hit + Vector2.from_angle(turn) * r
	var out: Array = []
	for i in spokes:
		var r := 0.0
		var next := rng.randf_range(0.05, 0.10)
		while r < size.length():
			var quad: PackedVector2Array
			if r == 0.0:
				quad = PackedVector2Array([hit, at.call(i, next), at.call(i + 1, next)])
			else:
				quad = PackedVector2Array([at.call(i, r), at.call(i, next), at.call(i + 1, next), at.call(i + 1, r)])
			var parts: Array = [quad]
			if quad.size() == 4 and r > 0.30:
				# 外の大きな破片は、ななめ、または縦に、もう一度割る
				if rng.randf() < 0.55:
					parts = [PackedVector2Array([quad[0], quad[1], quad[2]]), PackedVector2Array([quad[0], quad[2], quad[3]])]
				else:
					var f := rng.randf_range(0.3, 0.7)
					var g := rng.randf_range(0.3, 0.7)
					var low := quad[0].lerp(quad[3], f)
					var high := quad[1].lerp(quad[2], g)
					parts = [PackedVector2Array([quad[0], quad[1], high, low]), PackedVector2Array([low, high, quad[2], quad[3]])]
			for part: PackedVector2Array in parts:
				for cut: PackedVector2Array in Geometry2D.intersect_polygons(part, rect):
					if cut.size() >= 3 and _area(cut) > 0.00008:
						out.append(cut)
			r = next
			next = r * rng.randf_range(1.35, 1.95) + 0.05
	return out


static func _middle(poly: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for p in poly:
		sum += p
	return sum / poly.size()


static func _area(poly: PackedVector2Array) -> float:
	var sum := 0.0
	for i in poly.size():
		sum += poly[i].cross(poly[(i + 1) % poly.size()])
	return absf(sum) * 0.5


static func _on_edge(poly: PackedVector2Array, size: Vector2) -> bool:
	var n := 0
	for p in poly:
		if absf(absf(p.x) - size.x * 0.5) < 0.002 or absf(absf(p.y) - size.y * 0.5) < 0.002:
			n += 1
	return n >= 2


# ---- メッシュ ----

static func _shard(poly: PackedVector2Array, b: Basis, v: Vector3, wait: float, rng: RandomNumberGenerator) -> Array:
	var ring := PackedVector3Array()
	for p in poly:
		ring.append(b * Vector3(p.x, p.y, 0.0))
	return _row(ring, b.z, v, wait, rng)


# 破片1枚：[ふちの点, 面の向き, 速さ, はがれるまで, 乱数, ひっくり返る回数]。速い破片ほど、よく回る
static func _row(ring: PackedVector3Array, n: Vector3, v: Vector3, wait: float, rng: RandomNumberGenerator) -> Array:
	var most := clampi(int(v.length() * 0.45) + 1, 1, 4)
	return [ring, n, v, wait, rng.randf() * 90.0, float(rng.randi_range(-most, most - 1))]


func _finish(list: Array, origin: Vector3, floor_y: float) -> void:
	pieces = list.size()
	_mat = material()
	_mat.set_shader_parameter("crack_speed", 1000.0)
	_mat.set_shader_parameter("floor_y", floor_y - origin.y)
	_mat.set_shader_parameter("age", age)
	var skin := MeshInstance3D.new()
	skin.mesh = _mesh(list)
	skin.material_override = _mat
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skin.custom_aabb = AABB(Vector3(-9, floor_y - origin.y - 0.5, -9), Vector3(18, origin.y - floor_y + 5.0, 18))
	top_level = true
	position = origin
	add_child(skin)


static func _mesh(list: Array) -> ArrayMesh:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var c2 := PackedFloat32Array()
	for row: Array in list:
		var ring: PackedVector3Array = row[0]
		var n: Vector3 = row[1]
		var v: Vector3 = row[2]
		var c := Vector3.ZERO
		for p in ring:
			c += p
		c /= ring.size()
		var lift := n * THICK * 0.5
		var add := func(p: Vector3, normal: Vector3, u: Vector2) -> void:
			pos.append(p)
			nor.append(normal)
			uv.append(u)
			c0.append_array([c.x, c.y, c.z, row[4]])
			c1.append_array([v.x, v.y, v.z, row[3]])
			c2.append_array([n.x, n.y, n.z, row[5]])
		for i in ring.size():
			var a: Vector3 = ring[i]
			var b: Vector3 = ring[(i + 1) % ring.size()]
			for side: float in [1.0, -1.0]:
				add.call(c + lift * side, n * side, Vector2.ZERO)
				add.call(a + lift * side, n * side, Vector2(1, 0))
				add.call(b + lift * side, n * side, Vector2(1, 0))
			var out := (b - a).cross(n).normalized()
			for p: Vector3 in [a + lift, b + lift, b - lift, a + lift, b - lift, a - lift]:
				add.call(p, out, Vector2(1, 1))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nor
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_CUSTOM0] = c0
	arrays[Mesh.ARRAY_CUSTOM1] = c1
	arrays[Mesh.ARRAY_CUSTOM2] = c2
	var mesh := ArrayMesh.new()
	var f := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, (f << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (f << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (f << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT))
	return mesh
