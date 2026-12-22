extends RefCounted
# 会社の拠点に置く「廃材置き場」と、まわりの景色。
#   ・ユーザー作成の廃材置き場（L01）とコンテナ（L03）を、そのままの形で置く
#   ・部品が千個以上あるので、同じ材質どうしを1つにまとめて描画を軽くする
#   ・歩ける床・囲い・棚など大きい物にだけ当たり判定を付ける（細かい廃材は素通り）
#   ・拠点のまわりを倉庫と塀で囲み、地平線が見えないようにする

const Slots := preload("res://scripts/production_yard_slots.gd")
const Dump := preload("res://scripts/dump_dressing.gd")
const Ward := preload("res://scripts/ward_lot.gd")
const Look := preload("res://scripts/production_look.gd")
const Parts := preload("res://scripts/map_parts.gd")

const YARD_PATH := "res://assets/stage/yard/dirty_yard_seed_41.glb"
const SOIL := preload("res://shaders/location_soil.gdshader")
const CONTAINER_PATH := "res://assets/stage/yard/L03_Container_Staged.glb"
const CENTER := Vector3(48.0, 0.03, 16.0)     # ヤードの中心（ワールド）
const YAW := PI * 0.5                         # 入口（ローカル+Z）を東の軽トラ側へ向ける
const CONTAINER_LOCAL := Vector3(11.0, 0.0, -8.0)


static func xform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, YAW), CENTER)


# ヤードのローカル座標(x,z)を、ワールドの位置にする
static func to_world(local: Vector2, y: float = 0.08) -> Vector3:
	var p := xform() * Vector3(local.x, 0.0, local.y)
	p.y = CENTER.y + y
	return p


# 種類ごとの置き場所（ワールド）。同じ種類は順番に使う
static func home_slots() -> Dictionary:
	var out := {}
	for kind: String in Slots.SLOTS:
		var pts: Array = []
		for p: Vector2 in Slots.SLOTS[kind]:
			pts.append(to_world(p))
		out[kind] = pts
	return out


static func build(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "ScrapYard"
	parent.add_child(root)
	if ResourceLoader.exists(YARD_PATH):
		var src: Node3D = (load(YARD_PATH) as PackedScene).instantiate()
		_yard_ground(src)
		# 門（扉・柱・蝶番）は、会社の側から南の区道の側へ移す。会社の側は、金網をペンチで切った穴（dump_dressing.gd）
		# 店の看板と通路の白線は外し、となりの区の粗大ごみ置き場に見せる
		_place(root, _merge(src, func(nm: String, box: AABB) -> bool: return not nm.begins_with("gate") and not Dump.hidden_part(nm) and not Dump.south_opening(nm, box), 0.9), xform())
		_gate(root, src)
		src.free()
	if ResourceLoader.exists(CONTAINER_PATH):
		var box_src: Node3D = (load(CONTAINER_PATH) as PackedScene).instantiate()
		_place(root, _merge(box_src, func(_nm: String, _box: AABB) -> bool: return true, 0.6), xform() * Transform3D(Basis.IDENTITY, CONTAINER_LOCAL))
		box_src.free()
	Dump.build(root, xform())
	_hole_block(root)
	Ward.build(root)
	_surroundings(root)
	return root


# 門の扉の部品か（0=ちがう / -1=左の扉 / 1=右の扉）。柱と蝶番は動かさない
static func _leaf(nm: String, box: AABB) -> int:
	if not nm.begins_with("gate"):
		return 0
	if nm.contains("stile") or nm.contains("top bottom") or nm.contains("wire") or nm.contains("diagonal brace"):
		return -1 if box.get_center().x < 0.0 else 1
	return 0


# 区の門（南の区道の側）：モデルでは開いた形なので、蝶番を軸に回して閉じ、南の金網の2区画のところへ移す。
# 門はいつも閉まっていて、鎖と南京錠がかかっている（dump_dressing.gd）。閉じた扉は見えない壁でふさぐ
static func _gate(root: Node3D, src: Node3D) -> void:
	var south := xform() * Dump.south_gate()
	_place(root, _merge(src, func(nm: String, box: AABB) -> bool: return nm.begins_with("gate") and _leaf(nm, box) == 0, 0.9), south)
	for side: int in [-1, 1]:
		var hinge := Vector3(-3.0 if side < 0 else 2.95, 0.0, 11.97)
		var mi := MeshInstance3D.new()
		mi.name = "WardGateL" if side < 0 else "WardGateR"
		mi.mesh = _merge(src, func(nm: String, box: AABB) -> bool: return _leaf(nm, box) == side, 99.0)[0]
		mi.transform = south * Transform3D(Basis.IDENTITY, hinge) * Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hinge)
		root.add_child(mi)
	var fittings := Look.Batch.new()
	fittings.xf = south
	var steel := Look.plain(Color("687377"), 0.48, 0.48)
	for x: float in [-3.0, 2.95]:
		for y: float in [0.31, 1.71]:
			fittings.boxp(steel, Vector3(x, y, 11.985), Vector3(0.143, 0.075, 0.044), Look.Batch.ALL)
			fittings.cylp(steel, Vector3(x, y - 0.055, 12.016), 0.031, 0.11, 10)
	fittings.build(root, "GateFittings")
	var block := StaticBody3D.new()
	block.name = "WardGateBlock"
	block.collision_layer = 1
	block.collision_mask = 0
	block.transform = south * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.1, 12.0))
	root.add_child(block)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(6.0, 2.2, 0.3)
	cs.shape = bs
	block.add_child(cs)


# 会社の側の、ペンチで切った金網の穴。めくった網を戻している間は、見えない壁でふさぐ（GateBlock）
static func _hole_block(root: Node3D) -> void:
	var block := StaticBody3D.new()
	block.name = "GateBlock"
	block.collision_layer = 1
	block.collision_mask = 0
	var w: float = Dump.HOLE.y - Dump.HOLE.x
	block.transform = xform() * Transform3D(Basis.IDENTITY, Vector3((Dump.HOLE.x + Dump.HOLE.y) * 0.5, Dump.HOLE_TOP * 0.5, Dump.FRONT_Z))
	root.add_child(block)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, Dump.HOLE_TOP, 0.3)
	cs.shape = bs
	block.add_child(cs)
	set_gate(root, 0.0)


# 穴の開き（0=網を戻して針金で留めてある、1=めくって開いている）。
# 名前は前の「門」のまま（production_flow.gd が、依頼を受けている間だけ開く）
static func set_gate(root: Node3D, open: float) -> void:
	Dump.set_hole(root, open)
	var block := root.get_node_or_null("GateBlock") as StaticBody3D
	if block:
		var shut := open < 0.6
		var shape := block.get_child(0) as CollisionShape3D
		if shape.disabled == shut:
			shape.set_deferred("disabled", not shut)


# 制作班の出入り口（会社の側の金網の穴）の前（ワールド）。目印や案内・音に使う
static func gate_point() -> Vector3:
	return to_world(Vector2((Dump.HOLE.x + Dump.HOLE.y) * 0.5, Dump.FRONT_Z + 1.0), 0.0)


# モデルの部品を、材質ごとに1つのメッシュへまとめる。大きい部品からは当たり判定の面も集める
# 戻り値：[ArrayMesh, 当たり判定の面]
static func _merge(src: Node3D, keep: Callable, min_solid: float) -> Array:
	var tools := {}          # 材質 → SurfaceTool
	var faces := PackedVector3Array()
	var stack: Array = [[src, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var node: Node = it[0]
		var t: Transform3D = it[1]
		if node is Node3D and node != src:
			t = t * (node as Node3D).transform
		if node is MeshInstance3D and (node as MeshInstance3D).visible:
			var mi := node as MeshInstance3D
			var mesh := mi.mesh
			var box: AABB = t * mesh.get_aabb()
			if keep.call(String(node.name).to_lower(), box):
				for s in mesh.get_surface_count():
					var mat: Material = mi.get_active_material(s)
					if not tools.has(mat):
						var st := SurfaceTool.new()
						st.begin(Mesh.PRIMITIVE_TRIANGLES)
						tools[mat] = st
					(tools[mat] as SurfaceTool).append_from(mesh, s, t)
				if maxf(box.size.x, maxf(box.size.y, box.size.z)) >= min_solid:
					var f := mesh.get_faces()
					for v: Vector3 in f:
						faces.append(t * v)
		for c in node.get_children():
			stack.push_back([c, t])
	var merged := ArrayMesh.new()
	for mat: Material in tools:
		var st: SurfaceTool = tools[mat]
		st.commit(merged)
		merged.surface_set_material(merged.get_surface_count() - 1, mat)
	return [merged, faces]


# 置き場の地面：ぼやけた絵のかわりに、砕石と油じみの塗り。古いコンクリートの通路も汚す
static func _yard_ground(src: Node3D) -> void:
	var gravel := ShaderMaterial.new()
	gravel.shader = SOIL
	gravel.set_shader_parameter("clay_dark", Vector3(0.225, 0.200, 0.165))
	gravel.set_shader_parameter("clay_light", Vector3(0.36, 0.325, 0.265))
	gravel.set_shader_parameter("verge_amount", 0.0)
	gravel.set_shader_parameter("weed_amount", 0.75)
	gravel.set_shader_parameter("oil", 1.0)
	var slab := Parts.plain_paint(Color("a39e92"), 0.85, 1.6)
	for mesh: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var from := mesh.mesh.surface_get_material(i)
			if from != null and from.resource_name == "Compacted reclaimed aggregate":
				mesh.set_surface_override_material(i, gravel)
			elif from != null and from.resource_name == "Old concrete":
				mesh.set_surface_override_material(i, slab)


static func _place(root: Node3D, made: Array, at: Transform3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = at
	root.add_child(body)
	var mi_out := MeshInstance3D.new()
	mi_out.mesh = made[0]
	body.add_child(mi_out)
	var faces: PackedVector3Array = made[1]
	if not faces.is_empty():
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)


# ---- まわりの景色：倉庫と塀で囲んで、地平線を隠す ----
# 見た目は Batch でまとめ、近景の倉庫と電柱にも実体を持たせる。遠景のスカイラインと細い電線は背景。
# 建物は「正面(+Z)」をローカルに作り、置く向きだけ回す。西側（x<31.4）は撮影現場の敷地なので何も建てない。

static func _surroundings(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var dress := Node3D.new()
	dress.name = "Surroundings"
	root.add_child(dress)
	# 塀（当たり判定つき）
	var walls := Look.Batch.new()
	_perimeter(walls, dress)
	walls.build(dress, "Walls")
	# 敷地の外の地面（建物の足元）
	var ground := Look.Batch.new()
	ground.no_shadow = true
	ground.quad_up(Look.mat("asphalt", Color("4a4e50")), 31.4, 132.0, -40.0, 100.0, -0.2)
	ground.build(dress, "OuterGround")
	# 北・東・南・道沿い・突き当たりの建物。向きは「敷地のほうへ正面」。南の列と道の西の列は、区道（ward_lot.gd）の分だけ下げる
	_town(dress, Vector3(31.6, 0, -21.4), Vector3.RIGHT, 78.0, 0.0,
			["koba", "apart", "renga", "zakkyo", "danchi", "kanban"])
	_town(dress, Vector3(99.4, 0, -14.5), Vector3.BACK, 13.6, -PI * 0.5, ["renga"])
	_town(dress, Vector3(99.4, 0, 15.6), Vector3.BACK, 26.0, -PI * 0.5, ["zakkyo", "apart"])
	_town(dress, Vector3(31.6, 0, 50.6), Vector3.RIGHT, 38.0, PI, ["kanban", "apart", "zakkyo"])
	_town(dress, Vector3(66.1, 0, 56.4), Vector3.BACK, 40.0, PI * 0.5, ["renga", "zakkyo", "koba"])
	_town(dress, Vector3(94.1, 0, 40.4), Vector3.BACK, 45.0, -PI * 0.5, ["kanban", "danchi", "koba"])
	_town(dress, Vector3(101.0, 0, 94.9), Vector3.RIGHT, 14.0, PI, ["koba"])
	_landmarks(dress)
	# 遠くのビルの並びは、前と同じ（この種の値から始める）
	rng.state = 8620763731790484732
	_skyline(dress, rng)
	_poles(dress)


# 塀：4 m ずつの部品（hei_a・b・c）を並べる。西は撮影現場側の高い塀（nishi_kabe）
static func _perimeter(b: Look.Batch, dress: Node3D) -> void:
	_wall(b, dress, Vector3(31.8, 0, -14.4), Vector3(92.2, 0, -14.4), 0.0)
	_wall(b, dress, Vector3(92.4, 0, -14.2), Vector3(92.4, 0, 36.2), -PI * 0.5)
	# 南の塀：区の入口（ward_lot.gd の引き戸の門）のところだけ開ける
	var gx: Vector2 = Ward.GATE_X
	_wall(b, dress, Vector3(31.5, 0, 36.4), Vector3(gx.x, 0, 36.4), PI)
	_wall(b, dress, Vector3(gx.y, 0, 36.4), Vector3(72.5, 0, 36.4), PI)
	_wall(b, dress, Vector3(87.4, 0, 36.4), Vector3(92.4, 0, 36.4), PI)
	# 道の両脇の塀。西側は、区道の出口（z 36.4〜45.6）を開ける
	_wall(b, dress, Vector3(72.6, 0, 45.6), Vector3(72.6, 0, 81.0), PI * 0.5)
	_wall(b, dress, Vector3(87.4, 0, 35.0), Vector3(87.4, 0, 81.0), -PI * 0.5)
	b.solidp(Vector3(31.4, 3.5, 11.0), Vector3(0.7, 7.0, 51.0))
	for k in 5:
		Parts.place(dress, "nishi_kabe_a" if k % 2 == 0 else "nishi_kabe_b", Vector3(31.4, 0, -9.4 + k * 10.2), PI * 0.5, false)


# まっすぐな塀。from から to まで。yaw：正面（会社・道の側）の向き。当たりは長い箱1つ
static func _wall(b: Look.Batch, dress: Node3D, from: Vector3, to: Vector3, yaw: float) -> void:
	var len := from.distance_to(to)
	var dir := (to - from) / len
	b.solidp((from + to) * 0.5 + Vector3(0, 1.4, 0), Vector3(absf(dir.x) * len + 0.3 * absf(dir.z), 2.8, absf(dir.z) * len + 0.3 * absf(dir.x)))
	var n := maxi(roundi(len / 4.0), 1)
	for k in n:
		var at := from + dir * (len * (k + 0.5) / n)
		# ふつうの塀を多めに、傷んだ塀と透かしブロックを間に
		var kind: String = ["hei_a", "hei_b", "hei_a", "hei_c", "hei_a", "hei_a", "hei_c", "hei_b"][(k * 3 + int(absf(from.x) + absf(from.z))) % 8]
		Parts.place(dress, kind, at, yaw, false).scale.x = len / (n * 4.0)


# ---- 目じるしの建物（いつか追いつきたい所を、いつも見える所に） ----
#   ・道の突きあたり：大手の撮影所の正門と給水塔（事務所の戸口から、道の先にまっすぐ見える）
#   ・広場の向かい：町の名画座（会社の映画がかかる所）
static func _landmarks(dress: Node3D) -> void:
	Parts.place(dress, "machi_eigakan", Vector3(98.6, 0, 7.2), -PI * 0.5)
	Parts.lamp(dress, Vector3(92.6, 4.6, 5.0), 10.0, 1.6)       # 絵看板を照らす灯り
	Parts.lamp(dress, Vector3(92.6, 4.6, 10.0), 10.0, 1.6)
	Parts.lamp(dress, Vector3(80.0, 3.4, 78.5), 13.0, 1.8)      # 正門
	Parts.place(dress, "satsueijo_gate", Vector3(80.0, 0, 84.0), PI, true, false)
	Parts.place(dress, "satsueijo_tower", Vector3(86.5, 0, 103.0), 0.4, false, false)
	for spot: Array in [[Vector3(69.0, 0, 107.0), PI], [Vector3(97.0, 0, 109.0), PI]]:
		Parts.place(dress, "satsueijo_hall", spot[0], spot[1], false, false)


# 街の建物の部品（machi_…）の幅（m）。色は map_parts.gd の REPAINT で塗り替える
const TOWN := {
	"apart": 14.0, "zakkyo": 9.5, "koba": 15.0, "renga": 13.0, "danchi": 16.0, "kanban": 12.0,
}


# 建物を一列に並べる。start：列の中心線の始点、dir：進む向き、length：ここまでに入るだけ、yaw：正面を敷地へ向ける回転
static func _town(dress: Node3D, start: Vector3, dir: Vector3, length: float, yaw: float, kinds: Array) -> void:
	var t := 0.0
	var face := Vector3(sin(yaw), 0.0, cos(yaw))
	var k := 0
	while k < 20:
		var kind: String = kinds[k % kinds.size()]
		var w: float = TOWN[kind]
		if t + w > length + 0.5:
			break
		# 正面を、少しずつ前後にずらす
		var back: float = [0.0, 0.7, 0.2, 1.1, 0.4][(k + int(absf(start.x))) % 5]
		var at := start + dir * (t + w * 0.5) - face * back
		Parts.place(dress, "machi_" + kind, at, yaw, true, true, k / kinds.size() + int(absf(start.x + start.z)) % 2)
		t += w + [0.5, 1.2, 0.35, 0.9][k % 4]
		k += 1


# 遠くの高いビル（霧でかすむ）：窓の格子の絵だけ。西（撮影現場側）には置かない
static func _skyline(dress: Node3D, rng: RandomNumberGenerator) -> void:
	var b := Look.Batch.new()
	b.no_shadow = true
	var tints := [Color("c9d1d6"), Color("d6cfc2"), Color("b9c4cc"), Color("cfc6c0")]
	var spots: Array = []
	var x := 36.0
	while x < 132.0:
		spots.append(Vector3(x, 0.0, -48.0 - rng.randf_range(0.0, 10.0)))
		x += rng.randf_range(11.0, 17.0)
	var z := -30.0
	while z < 100.0:
		spots.append(Vector3(124.0 + rng.randf_range(0.0, 8.0), 0.0, z))
		z += rng.randf_range(12.0, 17.0)
	x = 34.0
	while x < 58.0:
		spots.append(Vector3(x, 0.0, 62.0 + rng.randf_range(0.0, 8.0)))
		x += rng.randf_range(11.0, 15.0)
	x = 52.0
	while x < 132.0:
		spots.append(Vector3(x, 0.0, 113.0 + rng.randf_range(0.0, 8.0)))
		x += rng.randf_range(11.0, 16.0)
	for s: Vector3 in spots:
		var tw := rng.randf_range(9.0, 15.0)
		var th := rng.randf_range(18.0, 34.0)
		var td := rng.randf_range(9.0, 14.0)
		var tint: Color = tints[rng.randi() % tints.size()]
		var tank_box := rng.randf() < 0.6
		var tank_at := Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)) if tank_box else Vector3.ZERO
		# 道の突きあたりの上は空ける（大手の撮影所の給水塔を、空を背に見せる）
		if s.z > 100.0 and s.x > 66.0 and s.x < 102.0:
			continue
		b.boxp(Look.mat("tower", tint), s + Vector3(0, th * 0.5, 0), Vector3(tw, th, td), Look.Batch.GROUND)
		b.boxp(Look.plain(Color("8b8f92"), 0.8), s + Vector3(0, th + 0.2, 0), Vector3(tw + 0.4, 0.4, td + 0.4), Look.Batch.GROUND)
		if tank_box:
			b.boxp(Look.plain(Color("a9adb0"), 0.7, 0.3), s + tank_at + Vector3(0, th + 1.1, 0), Vector3(2.4, 1.4, 2.0), Look.Batch.GROUND)
	# 煙突（赤白）と給水塔：空の輪郭に変化をつける
	var red := Look.plain(Color("b9543f"), 0.8)
	var white := Look.plain(Color("ece6d6"), 0.8)
	var base := Vector3(40.0, 0.0, -36.0)
	for k in 6:
		b.cylp(red if k % 2 == 0 else white, base + Vector3(0, k * 4.6, 0), 1.0 - k * 0.04, 4.6, 12, 1.0 - (k + 1) * 0.04)
	var tank := Vector3(112.0, 0.0, 6.0)
	var steel := Look.plain(Color("9aa4a8"), 0.6, 0.3)
	for lx: float in [-1.6, 1.6]:
		for lz: float in [-1.6, 1.6]:
			b.boxp(steel, tank + Vector3(lx, 6.0, lz), Vector3(0.25, 12.0, 0.25), Look.Batch.GROUND)
	b.cylp(Look.plain(Color("c7573f"), 0.7), tank + Vector3(0, 12.0, 0), 3.0, 4.2, 16)
	b.cylp(steel, tank + Vector3(0, 16.2, 0), 3.1, 1.6, 16, 0.0)
	b.build(dress, "Skyline")


# 電柱と電線：北側の塀の外と道沿い。垂れた電線で空に線を引く
static func _poles(dress: Node3D) -> void:
	var b := Look.Batch.new()
	b.no_shadow = true
	var wood := Look.plain(Color("6e5a46"), 0.9)
	var dark := Look.plain(Color("34383c"), 0.7)
	var ins := Look.plain(Color("5a8f8c"), 0.4)
	var line: Array = []
	for k in 6:
		line.append(Vector3(38.0 + k * 11.0, 0.0, -15.4))
	_pole_line(b, line, wood, dark, ins)
	var east: Array = []
	for k in 6:
		east.append(Vector3(72.0, 0.0, 49.0 + k * 9.0))
	_pole_line(b, east, wood, dark, ins)
	var west: Array = []
	for k in 6:
		west.append(Vector3(88.0, 0.0, 44.0 + k * 9.0))
	_pole_line(b, west, wood, dark, ins)
	# 道をまたぐ電線
	for k in 4:
		var z := 49.0 + k * 9.0 + 4.5
		_wire(b, Vector3(72.0, 8.3, z), Vector3(88.0, 8.3, z), 0.7, dark)
	b.build(dress, "Poles")


static func _pole_line(b: Look.Batch, pts: Array, wood: Look.Tint, dark: Look.Tint, ins: Look.Tint) -> void:
	for p: Vector3 in pts:
		b.cylp(wood, p, 0.15, 9.8, 8, 0.11)
		# 幹だけに当てる。電線や腕の間を大きな箱で塞がない。
		b.solidp(p + Vector3(0, 4.9, 0), Vector3(0.27, 9.8, 0.27))
		b.boxp(wood, p + Vector3(0, 9.0, 0), Vector3(2.4, 0.13, 0.13), Look.Batch.ALL)
		b.boxp(wood, p + Vector3(0, 8.4, 0), Vector3(1.6, 0.11, 0.11), Look.Batch.ALL)
		for ox: float in [-1.0, 0.0, 1.0]:
			b.cylp(ins, p + Vector3(ox, 9.06, 0), 0.06, 0.22, 6)
		# 変圧器
		b.cylp(dark, p + Vector3(0.3, 6.4, 0.2), 0.3, 0.8, 8)
	for k in pts.size() - 1:
		var a: Vector3 = pts[k]
		var c: Vector3 = pts[k + 1]
		for ox: float in [-1.0, 0.0, 1.0]:
			_wire_lateral(b, a + Vector3(0, 9.15, 0), c + Vector3(0, 9.15, 0), ox, 0.9, dark)
		_wire_lateral(b, a + Vector3(0, 8.45, 0), c + Vector3(0, 8.45, 0), 0.0, 0.7, dark)


# 柱の並びに直交する向きへ ox ずらした電線
static func _wire_lateral(b: Look.Batch, p: Vector3, q: Vector3, ox: float, sag: float, m: Look.Tint) -> void:
	var dir := (q - p).normalized()
	var side := Vector3.UP.cross(dir).normalized() * ox
	_wire(b, p + side, q + side, sag, m)


# 垂れ下がる電線（細い箱を連ねる）
static func _wire(b: Look.Batch, p: Vector3, q: Vector3, sag: float, m: Look.Tint) -> void:
	var seg := 6
	var prev := p
	for k in range(1, seg + 1):
		var t := float(k) / seg
		var cur := p.lerp(q, t)
		cur.y -= sag * 4.0 * t * (1.0 - t)
		var len := prev.distance_to(cur)
		if len > 0.01:
			var basis := Basis.looking_at(cur - prev, Vector3.UP)
			b.box(m, Transform3D(basis, (prev + cur) * 0.5), Vector3(0.05, 0.05, len + 0.02), 15)
		prev = cur
