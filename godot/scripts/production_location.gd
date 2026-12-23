extends RefCounted
## Removable location dressing; the parent owns environment, central set, actors and cameras.
## 撮影現場ごとの場所づくり。大きな部品は map_parts.gd（Blender 製の GLB）、地面と土手と塀はここで組む。文字の札は置かない
const Look := preload("res://scripts/production_look.gd")
const OutdoorLot := preload("res://scripts/production_outdoor_lot.gd")
const Yard := preload("res://scripts/production_yard.gd")
const Foliage := preload("res://scripts/foliage.gd")
const Parts := preload("res://scripts/map_parts.gd")

static func build(parent: Node3D, _font: Font, index: int) -> Node3D:
	var root := Node3D.new()
	root.name = "LocationDressing_%d" % index
	parent.add_child(root)
	match index:
		0: _warehouse(root)
		1:
			_perimeter(root)
			_studio(root)
		2:
			_perimeter(root)
			_yard(root)
	return root

# ---- 倉庫：動いている物流倉庫を、すき間の時間だけ借りている ----
# 部屋は x ±17・z ±12・壁 6m（当たり判定は stage.gd の箱のまま）。舞台のまわりと、搬入口・機材の並ぶ東の手前は空けておく。
# 西の中二階へのぼると、舞台を上から撮れる
static func _warehouse(root: Node3D) -> void:
	Parts.place(root, "souko_kabe", Vector3.ZERO)
	Parts.place(root, "souko_nikai", Vector3(-16.95, 0, -3.0), PI * 0.5)
	# 北の壁：まん中の大きな引き戸は、映画の背景に使えるよう空けておく
	for x: float in [-10.4, -6.8, 6.8, 10.4]:
		Parts.place(root, "souko_tana", Vector3(x, 0, -11.0))
	for x: float in [-9.0, -5.4, 5.2, 8.8]:
		Parts.place(root, "souko_tana", Vector3(x, 0, 11.0), PI)
	Parts.place(root, "souko_lift", Vector3(14.6, 0, -8.6), -0.62)
	var b := Look.Batch.new()
	var paint := func(color: Color, rough := 0.85, wear := 1.0) -> Look.Tint:
		return Look.Tint.new(Parts.plain_paint(color, rough, wear), Color.WHITE)
	b.quad_up(paint.call(Color("9c9b92"), 0.62, 1.35), -17.3, 17.3, -12.3, 12.3, 0.0)
	# 床の目地（柱の並びに合わせた細い線）と、フォークリフトの行き来で付いた黒い筋
	var seam := Look.plain(Color("5f605c"), 0.95)
	for k in 5:
		var x := -11.33 + k * 5.667
		b.quad_up(seam, x - 0.012, x + 0.012, -12.0, 12.0, 0.002)
	for z: float in [-6.0, 0.0, 6.0]:
		b.quad_up(seam, -17.0, 17.0, z - 0.012, z + 0.012, 0.002)
	var rubber: Look.Tint = paint.call(Color("86857d"), 0.7, 1.9)
	_track(b, rubber, [Vector2(17.0, 6.9), Vector2(12.5, 6.7), Vector2(11.2, 3.0), Vector2(12.0, -3.5), Vector2(14.2, -7.4)], 0.86)
	_track(b, rubber, [Vector2(10.6, 5.9), Vector2(2.0, 6.0), Vector2(-7.0, 6.1), Vector2(-9.6, 3.0), Vector2(-9.2, -5.0)], 0.86)
	# 床の塗り：搬入口から中二階の階段までの通路（緑）と、トラックの前の黄色い斜め線。踏まれてところどころ切れる
	var green: Look.Tint = paint.call(Color("5c8a73"), 0.7, 2.0)
	var white: Look.Tint = paint.call(Color("cfcab8"), 0.8, 2.0)
	var yellow: Look.Tint = paint.call(Color("cfa33a"), 0.8, 2.0)
	b.quad_up(green, -11.6, 9.2, 5.2, 6.5, 0.003)
	b.quad_up(green, -11.6, -10.4, -10.0, 5.2, 0.003)
	for piece: Vector2 in [Vector2(-10.4, -3.1), Vector2(-2.7, 4.4), Vector2(4.9, 9.2)]:
		b.quad_up(white, piece.x, piece.y, 5.1, 5.19, 0.005)
	for piece: Vector2 in [Vector2(-11.6, -5.2), Vector2(-4.7, 1.6), Vector2(2.2, 9.2)]:
		b.quad_up(white, piece.x, piece.y, 6.51, 6.6, 0.005)
	for piece: Vector2 in [Vector2(-10.0, -1.2), Vector2(-0.8, 5.1)]:
		b.quad_up(white, -10.4, -10.31, piece.x, piece.y, 0.005)
	for k in 9:
		var x := 10.2 + k * 0.42
		b.poly_out(yellow, [Vector3(x, 0.004, 8.7), Vector3(x + 0.2, 0.004, 8.7),
				Vector3(x + 0.75, 0.004, 9.5), Vector3(x + 0.55, 0.004, 9.5)], Vector3.UP)
	b.build(root, "WarehouseFloor")
	# 搬入口の外：塀に囲まれた、日なたの荷さばき場
	var yard := Look.Batch.new()
	yard.quad_up(Look.mat("asphalt", Color("6a6c69")), 17.3, 27.2, 1.0, 12.0, 0.0)
	yard.quad_up(Look.mat("concrete", Color("a6a08e")), -60.0, 31.0, -60.0, 60.0, -0.06)
	Yard._wall(yard, root, Vector3(27.1, 0, 1.0), Vector3(27.1, 0, 12.0), -PI * 0.5)
	Yard._wall(yard, root, Vector3(17.6, 0, 1.2), Vector3(27.0, 0, 1.2), 0.0)
	Yard._wall(yard, root, Vector3(17.6, 0, 11.8), Vector3(27.0, 0, 11.8), PI)
	for at: Vector3 in [Vector3(29.3, 0, 3.4), Vector3(29.4, 0, 9.6)]:
		Foliage.tree(yard, at, 1.35, "street")
	yard.build(root, "LoadingYard")
	_lamps(root, [Vector3(-14.2, 5.8, -3.9), Vector3(-8.5, 5.8, 3.9), Vector3(-2.8, 5.8, -8.55), Vector3(2.8, 5.8, 8.55), Vector3(14.2, 5.8, 3.9)])
	# 明かり取りから舞台へ差す光の筋
	Parts.shafts(root, 7.2, 0.05, [Vector4(-2.4, 2.6, 2.1, 0.5), Vector4(1.0, 4.4, 1.5, -0.4), Vector4(3.6, 0.6, 2.4, 0.9), Vector4(7.0, 3.4, 1.8, 0.1), Vector4(5.0, -2.6, 1.6, -0.8)])


# タイヤの跡：点の並びをなめらかにたどる、左右2本の筋（gap はタイヤの間）
static func _track(b: Look.Batch, mat: Look.Tint, points: Array, gap: float) -> void:
	var line := Curve2D.new()
	for k in points.size():
		var before: Vector2 = points[maxi(k - 1, 0)]
		var after: Vector2 = points[mini(k + 1, points.size() - 1)]
		line.add_point(points[k], -(after - before) / 5.0, (after - before) / 5.0)
	var path := line.tessellate(4, 6.0)
	for side: float in [-gap * 0.5, gap * 0.5]:
		for k in path.size() - 1:
			var n0 := (path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]).normalized().orthogonal()
			var n1 := (path[mini(k + 2, path.size() - 1)] - path[k]).normalized().orthogonal()
			var quad: Array = []
			for p: Vector2 in [path[k] + n0 * (side - 0.07), path[k] + n0 * (side + 0.07), path[k + 1] + n1 * (side + 0.07), path[k + 1] + n1 * (side - 0.07)]:
				quad.append(Vector3(p.x, 0.0025, p.y))
			b.poly_out(mat, quad, Vector3.UP)


# 梁から下げた作業灯の光（かさと電球は souko_kabe のモデル）。影は落とさない
# （役者の明るさの判定は、日や作業灯を数えない。撮影にはライトが要るまま）
static func _lamps(root: Node3D, spots: Array) -> void:
	for at: Vector3 in spots:
		Parts.lamp(root, at, 9.5, 1.5)


# ---- 貸しスタジオと、オープンセット（正面だけの街） ----
# スタジオの入口（南）の正面に昭和の商店街、西に西洋の街角。どちらも裏へ回れる。塀の外に大手の撮影棟が並ぶ
static func _studio(root: Node3D) -> void:
	var g := Look.Batch.new()
	g.solidp(Vector3(0, -0.24, 0), Vector3(51, 0.4, 44))
	g.quad_up(Look.mat("concrete", Color("a29f96")), -60.0, 31.0, -60.0, 60.0, -0.06)
	g.quad_up(Look.mat("concrete", Color("9b9a92")), -22.0, 22.0, -18.0, 18.0, 0.0)
	# 書割の前だけ、道と歩道がある
	var asphalt := Look.mat("asphalt", Color("5b5e60"))
	var paving := Look.mat("paving", Color("b9b09c"))
	g.quad_up(asphalt, -13.2, 22.0, 7.2, 11.9, 0.004)
	g.quad_up(asphalt, -13.2, -8.6, -13.0, 7.2, 0.004)
	g.quad_up(paving, -9.6, 7.4, 11.9, 13.4, 0.006)
	g.quad_up(paving, -14.8, -13.2, -10.6, 6.2, 0.006)
	var paint := Look.plain(Color("ddd8c6"), 0.9)
	for k in 9:
		g.quad_up(paint, -12.0 + k * 3.6, -10.4 + k * 3.6, 9.46, 9.58, 0.007)
	for k in 5:
		g.quad_up(paint, -10.96, -10.84, -12.0 + k * 3.4, -10.4 + k * 3.4, 0.007)
	# スタジオの入口から商店街へ渡る横断歩道
	for k in 6:
		g.quad_up(paint, -1.75 + k * 0.62, -1.4 + k * 0.62, 7.5, 9.1, 0.008)
	g.build(root, "BacklotGround")
	Parts.place(root, "bl_shoten", Vector3(-1.2, 0, 14.0), PI)
	Parts.place(root, "bl_seiyou", Vector3(-15.6, 0, -2.2), PI * 0.5)
	if Parts.has("studio_soto"):
		Parts.place(root, "studio_soto", Vector3(0, 0, -2.0))
	Parts.lamp(root, Vector3(-1.2, 3.0, 11.6), 7.5, 1.0)       # 商店街の電球
	Parts.lamp(root, Vector3(-12.2, 3.0, -2.2), 6.5, 1.0)      # 石の街角の街灯
	# 北東：空を描いた大きな壁。東：楽屋がわりの、動かないパン屋のバス
	Parts.place(root, "sora_kakiwari", Vector3(11.8, 0, -14.4))
	Parts.place(root, "gakuya_sha", Vector3(20.2, 0, -5.2), -PI * 0.5)
	Parts.lamp(root, Vector3(17.4, 2.0, -5.2), 5.0, 1.0)       # 楽屋の化粧台
	# 大手の撮影所が、塀のすぐ外に見える
	var far := Look.Batch.new()
	for spot: Array in [[Vector3(-13.0, 0, -36.0), 0.0], [Vector3(5.5, 0, -35.0), 0.0], [Vector3(-42.0, 0, 6.0), PI * 0.5]]:
		Parts.place(root, "satsueijo_hall", spot[0], spot[1], false)
	Parts.place(root, "satsueijo_tower", Vector3(-28.0, 0, -31.0), 0.5, false)
	for at: Vector3 in [Vector3(-25.0, 0, -13.0), Vector3(-25.4, 0, 12.0), Vector3(-18.0, 0, 21.5), Vector3(-9.0, 0, 22.0),
			Vector3(3.0, 0, 21.6), Vector3(12.0, 0, 22.2), Vector3(20.0, 0, 21.4), Vector3(17.0, 0, -21.0), Vector3(25.2, 0, -8.0), Vector3(25.4, 0, 12.0)]:
		Foliage.tree(far, at, 1.25, "far")
	far.build(root, "BacklotTrees")
	_table(root, Vector3(10.4, 0, -4.4))
	_bench(root, Vector3(10.4, 0, -6.4), Color("76634c"))
	_parking(root, Vector3(16.0, 0, 6.5), Vector2(6, 3.6), Color("ded8bc"))


# ---- 空き地：西に土手、南に大きな木、北東に貨車の物置 ----
static func _yard(root: Node3D) -> void:
	OutdoorLot.build(root)
	Parts.lamp(root, Vector3(-19.95, 6.0, 7.72), 8.0, 1.6)      # 土手の街灯
	Parts.place(root, "akichi_kasha", Vector3(10.6, 0, -8.6))
	var big := Parts.place(root, "akichi_ki", Vector3(-6.6, 0, 12.8), PI)
	big.get_node("Model").find_child("happa*", true, false).free()      # 葉は、ほかの木と同じ作り（風でゆれる）に替える
	var leaves := Look.Batch.new()
	Foliage.put(leaves, "ki_himitsu", Vector3.ZERO)
	leaves.build(big, "Leaves")
	_bench(root, Vector3(12.5, 0, -2.8), Color("7b684b"))
	_parking(root, Vector3(16.0, 0, 6.5), Vector2(6, 6), Color("ded8bc"))

static func _perimeter(root: Node3D) -> void:
	# フェンスの外にも床を残し、ジャンプや大きな機材で柵を越えたときの余白にする。
	var fence := Look.Batch.new()
	var steel := Look.mat("metal", Color("667675"))
	var curb := Look.mat("concrete", Color("969993"))
	var wire := Look.Tint.new(Look.chain_link(Vector2(0.11, 0.11), 0.0035), Color("717e7b"))
	var corners := [Vector3(-22, 0, -18), Vector3(22, 0, -18),
			Vector3(22, 0, 18), Vector3(-22, 0, 18)]
	for side in corners.size():
		var start: Vector3 = corners[side]
		var finish: Vector3 = corners[(side + 1) % corners.size()]
		var run := finish - start
		var count := ceili(run.length() / 2.75)
		var mid := (start + finish) * 0.5
		var yaw := 0.0 if absf(run.x) > 0.0 else PI * 0.5
		fence.boxy(curb, mid + Vector3.UP * 0.10, Vector3(run.length() + 0.18, 0.28, 0.27), yaw)
		for bay in count:
			var a := start + run * (float(bay) / count)
			var b := start + run * (float(bay + 1) / count)
			fence.cylp(steel, a + Vector3.UP * 0.23, 0.055, 2.22)
			fence.poly(wire, [a + Vector3.UP * 0.24, b + Vector3.UP * 0.24,
					b + Vector3.UP * 2.37, a + Vector3.UP * 2.37])
		fence.bar(steel, start + Vector3.UP * 2.39, finish + Vector3.UP * 2.39, 0.065)
		fence.solid(Transform3D(Basis(Vector3.UP, yaw), mid + Vector3.UP * 1.2),
				Vector3(run.length() + 0.16, 2.48, 0.22))
	fence.build(root, "LocationFence")

static func _table(root: Node3D, at: Vector3) -> void:
	var b := Look.Batch.new()
	var steel := Look.plain(Color("4f5c5f"), 0.6, 0.3)
	for k in 4:
		b.boxp(Look.mat("wood", Color("c79a63") if k % 2 == 0 else Color("b98a55")), at + Vector3(0, 0.95, -0.34 + k * 0.226), Vector3(2.0, 0.08, 0.215), Look.Batch.ALL)
	for x: float in [-0.82, 0.82]:
		for z: float in [-0.36, 0.36]:
			b.bar(steel, at + Vector3(x, 0.0, z), at + Vector3(x, 0.91, z * 0.7), 0.06, 63)
		b.bar(steel, at + Vector3(x, 0.32, -0.33), at + Vector3(x, 0.32, 0.33), 0.045)
	b.bar(steel, at + Vector3(-0.82, 0.32, 0), at + Vector3(0.82, 0.32, 0), 0.045)
	b.solidp(at + Vector3(0, 0.95, 0), Vector3(2.0, 0.1, 0.9))
	for x: float in [-0.82, 0.82]:
		b.solidp(at + Vector3(x, 0.45, 0), Vector3(0.1, 0.9, 0.7))
	b.build(root, "Table")


static func _bench(root: Node3D, at: Vector3, color: Color) -> void:
	var b := Look.Batch.new()
	var iron := Look.plain(Color("454d4e"), 0.6, 0.3)
	for k in 3:
		b.boxp(Look.mat("wood", color.lightened(0.05 * k)), at + Vector3(0, 0.46, -0.16 + k * 0.2), Vector3(2.5, 0.06, 0.17), Look.Batch.ALL)
	for y: float in [0.72, 0.95]:
		b.boxp(Look.mat("wood", color.lightened(0.08)), at + Vector3(0, y, -0.32 - (y - 0.72) * 0.25), Vector3(2.5, 0.17, 0.05), Look.Batch.ALL)
	for x: float in [-1.0, 1.0]:
		b.bar(iron, at + Vector3(x, 0, 0.26), at + Vector3(x, 0.43, 0.22), 0.07, 63)
		b.bar(iron, at + Vector3(x, 0, -0.30), at + Vector3(x, 1.04, -0.42), 0.07, 63)
		b.bar(iron, at + Vector3(x, 0.40, -0.33), at + Vector3(x, 0.40, 0.28), 0.06, 63)
	b.solidp(at + Vector3(0, 0.45, 0.02), Vector3(2.5, 0.12, 0.62))
	b.solidp(at + Vector3(0, 0.78, -0.35), Vector3(2.5, 0.55, 0.1))
	for x: float in [-1.0, 1.0]:
		b.solidp(at + Vector3(x, 0.2, 0), Vector3(0.12, 0.4, 0.56))
	b.build(root, "Bench")


static func _parking(root: Node3D, at: Vector3, size: Vector2, color: Color) -> void:
	for x in [-size.x / 2, size.x / 2]:
		_box(root, at + Vector3(x, 0.024, 0), Vector3(0.08, 0.025, size.y), color)
	for z in [-size.y / 2, size.y / 2]:
		_box(root, at + Vector3(0, 0.024, z), Vector3(size.x, 0.025, 0.08), color)

static func _box(root: Node3D, at: Vector3, size: Vector3, color: Color, solid := false) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	mesh.material_override = mat
	mesh.position = at
	root.add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var collider := BoxShape3D.new()
		collider.size = size
		shape.shape = collider
		body.add_child(shape)
		mesh.add_child(body)
