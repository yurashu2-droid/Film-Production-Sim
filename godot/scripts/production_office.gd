extends RefCounted
## Coordinates are in the shared world's space; this root remains at the origin.
## 拠点の事務所・駐車場・道・敷地の小物。見た目は production_look.gd の Batch でマテリアルごとにまとめる。
##   ・事務所・街灯・机などの形は Blender で作った部品（map_parts.gd。assets/stage/places/ の sha_…・gaitou など）。ここは置き場所と当たり判定
##   ・事務所は、屋根と2階のある本物の建物。入口の隙間 x 69.93..74.07（z=4）、高さ 2.75 は空けておく。2階の床は高さ 3.2（階段は東の壁ぞい）
##   ・小物は実体のある部品に当たり判定を付ける。入口・積込口・機材置場・道路の通路は空ける
##   ・文字の看板・路面の文字は置かない（浮いた文字は使わない）。札は板と色と絵記号（Look.picto）だけ。
##     例外は、正面の壁の社名（CompanyNameSign）。そのまま出す（会社の名前として呼ぶのは、入口の上に掛けた段ボールの看板。features/company_sign.gd）
const Look := preload("res://scripts/production_look.gd")
const Foliage := preload("res://scripts/foliage.gd")
const Parts := preload("res://scripts/map_parts.gd")
const SUN_PATCH := preload("res://shaders/sun_patch.gdshader")
const VENDING_MODEL := preload("res://assets/production/scrap/S059_vending_machine_jp.glb")
const ALL := 63
const GROUND := 55
const FACADE := 23
# 正面の壁の、入口より上（2階）。中にいてカメラが外に出た人の視点からは、この層を映さない
# （features/office_facade.gd）。撮影カメラには、いつでも映る
const FACADE_LAYER := 1 << 14
const FRONT_TOP := 2.75             # 入口の高さ。ここより上の正面の壁は OfficeFacade
const OFFICE_AT := Vector3(72, 0, 4)     # 部品 sha_omote・sha_hako・sha_naka の原点（正面の壁のまん中の床）

const CONTRACT_POINT := Vector3(72, 0, 1.5)
const TRUCK_POINT := Vector3(82, 0, 18)
const SPAWN_POINT := Vector3(72, 0.1, 5)
const TRUCK_EXIT_Z := 36.4
const ROAD_END := 81.0
# 機材置き場（軽トラの北東の囲い。x, z, 幅, 奥行き）。会社の機材をここに並べておく。
# 並べ方は production_flow.gd の GEAR_HOME。出発すると、機材はいっしょに現場へ運ばれる
const GEAR_YARD := Rect2(82.0, 11.75, 4.0, 3.7)
# 監督の机（窓口の机の上）。のぞき箱と、発注の電話の置き場所。物そのものは production_director.gd が作る
const DESK_TOP := 0.96
const PEEP_BOX := Vector3(70.95, 0.96, 0.14)
const ORDER_PHONE := Vector3(71.9, 0.96, 0.3)


static func build(parent: Node3D, font: Font) -> Node3D:
	var root := Node3D.new()
	root.name = "ProductionOffice"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	_ground(root, rng)
	var office := Look.Batch.new()
	_office(office, root)
	office.build(root, "OfficeBuilding")
	_facade(root, font)
	_lot(root)
	var road := Look.Batch.new()
	_road(road, root)
	_road_gate(root)
	_road_end_wall(road)
	road.build(root, "RoadDressing")
	return root


static func P(c: Color, rough := 0.85, metal := 0.0) -> Look.Tint:
	return Look.plain(c, rough, metal)


# ---- 地面：コンクリートの敷地、駐車場のアスファルト、道、白線、染み、水たまり ----

static func _ground(root: Node3D, rng: RandomNumberGenerator) -> void:
	var g := Look.Batch.new()
	g.no_shadow = true
	# 公道の床を歩道の終端まで通す。
	var road_end := ROAD_END
	g.solidp(Vector3(62, -0.2, 11), Vector3(60, 0.4, 50))
	g.solidp(Vector3(80, -0.21, (33.0 + road_end) * 0.5), Vector3(13, 0.4, road_end - 33.0))
	g.quad_up(Look.mat("concrete", Color("9a958a")), 32.0, 92.0, -14.0, 36.0, 0.0)
	var asp := Look.mat("asphalt", Color("45494c"))
	g.quad_up(asp, 74.0, 86.0, 11.5, 24.0, 0.010)
	g.quad_up(asp, 73.5, 86.5, 24.0, road_end + 1.0, 0.010)
	# 新しい舗装の継ぎはぎ（色の違う長方形）
	var patch := Look.mat("asphalt", Color("2e3133"))
	g.quad_up(patch, 79.0, 83.5, 33.2, 35.0, 0.0115)
	g.quad_up(patch, 75.2, 77.0, 52.0, 56.5, 0.0115)
	g.quad_up(Look.mat("concrete", Color("8c887c")), 38.0, 45.0, -5.0, -1.6, 0.004)
	g.quad_up(Look.mat("concrete", Color("b2ad9f")), 84.0, 90.5, 6.0, 9.6, 0.004)
	# 事務所の前の歩道（敷石）
	var paving := Look.mat("paving", Color("aca698"))
	g.quad_up(paving, 63.0, 81.0, 4.3, 6.7, 0.012)
	g.quad_up(paving, 70.4, 73.6, 6.7, 9.2, 0.012)
	g.quad_up(Look.mat("concrete", Color("c4bfb1")), 63.0, 81.0, 6.7, 6.95, 0.013)
	# 道の脇の歩道。見える段差に床を合わせる（区道の出口は空ける）
	var side := Look.Batch.new()
	side.no_shadow = true
	# 西側の歩道は、区道（ward_lot.gd）の出口のところで切れる
	for sd: Array in [[72.725, 73.55, 45.6], [86.45, 87.275, 36.4]]:
		side.quad_up(paving, sd[0], sd[1], sd[2], road_end, 0.12)
		side.solidp(Vector3((sd[0] + sd[1]) * 0.5, 0.06, (sd[2] + road_end) * 0.5), Vector3(sd[1] - sd[0], 0.12, road_end - sd[2]))
		var edge_x: float = sd[0] if sd[0] > 80.0 else sd[1]
		var curb := Look.mat("concrete", Color("d6d1c4"))
		var curb_len: float = road_end - sd[2]
		var count := ceili(curb_len / 1.5)
		var section := curb_len / count
		for k in count:
			side.boxp(curb, Vector3(edge_x, 0.06, sd[2] + section * (k + 0.5)),
					Vector3(0.12, 0.12, section - 0.012), GROUND)
		var gutter_x := edge_x + (0.115 if edge_x < 80.0 else -0.115)
		var gutter := Look.mat("concrete", Color("62656a"))
		side.quad_up(gutter, gutter_x - 0.08, gutter_x + 0.08, sd[2], road_end, 0.0122)
		var iron := P(Color("666b6d"), 0.62, 0.5)
		for z: float in [sd[2] + 4.2, (sd[2] + road_end) * 0.5 + 2.0, 78.3]:
			side.quad_up(P(Color("2b2e31")), gutter_x - 0.078, gutter_x + 0.078, z - 0.22, z + 0.22, 0.013)
			for rib in 8:
				side.boxp(iron, Vector3(gutter_x, 0.014, z - 0.19 + rib * 0.054),
						Vector3(0.154, 0.008, 0.024), GROUND)
	# 白線・黄線（かすれた塗装）
	var white := Look.mat("paint", Color("ece6d2"))
	var cream := Look.mat("paint", Color("e6d9a4"))
	var yellow := Look.mat("paint", Color("e0b43a"))
	# 社用車の駐車枠。北東の角は、機材置き場の囲いに譲る
	var yard0: Vector2 = GEAR_YARD.position
	var yard1: Vector2 = GEAR_YARD.end
	g.strip(cream, Vector3(77.3, 0, 13.4), Vector3(77.3, 0, 22.8), 0.12, 0.018)
	g.strip(cream, Vector3(83.2, 0, yard1.y + 1.35), Vector3(83.2, 0, 22.8), 0.12, 0.018)
	g.strip(cream, Vector3(77.3, 0, 13.4), Vector3(yard0.x - 0.15, 0, 13.4), 0.12, 0.018)
	# 機材置き場の黄色い囲い
	for edge: Array in [[yard0, Vector2(yard1.x, yard0.y)], [Vector2(yard0.x, yard1.y), yard1], [yard0, Vector2(yard0.x, yard1.y)], [Vector2(yard1.x, yard0.y), yard1]]:
		g.strip(yellow, Vector3(edge[0].x, 0, edge[0].y), Vector3(edge[1].x, 0, edge[1].y), 0.12, 0.019)
	g.strip(white, Vector3(74.4, 0, 12.0), Vector3(74.4, 0, 81.0), 0.14, 0.018)
	g.strip(white, Vector3(85.6, 0, 12.0), Vector3(85.6, 0, 81.0), 0.14, 0.018)
	for z in range(31, 75, 8):
		g.strip(cream, Vector3(80, 0, z), Vector3(80, 0, z + 3.2), 0.16, 0.018)
	# 横断歩道と停止線
	for k in 12:
		var cx := 74.5 + k * 1.0
		g.strip(white, Vector3(cx, 0, 27.0), Vector3(cx, 0, 29.6), 0.5, 0.018)
	g.strip(white, Vector3(80.0, 0, 25.9), Vector3(86.2, 0, 25.9), 0.4, 0.018)
	# 直進の矢印
	g.poly_out(white, [Vector3(83.0 - 0.12, 0.018, 36.6), Vector3(83.0 + 0.12, 0.018, 36.6), Vector3(83.0 + 0.12, 0.018, 38.4), Vector3(83.0 - 0.12, 0.018, 38.4)], Vector3.UP)
	g.poly_out(white, [Vector3(83.0 - 0.5, 0.018, 38.4), Vector3(83.0 + 0.5, 0.018, 38.4), Vector3(83.0, 0.018, 39.9)], Vector3.UP)
	# 荷物の積み込み場所の黄色い囲い（門の前）
	g.strip(yellow, Vector3(66.5, 0, 11.6), Vector3(70.5, 0, 11.6), 0.14, 0.014)
	# 染み・タイヤ跡・水たまり
	var stain := Look.mat("stain")
	for s: Array in [[79.4, 17.4, 0.55, 0.4, 0.2, 0.014], [82.3, 19.6, 0.4, 0.3, 1.0, 0.014], [78.6, 21.0, 0.3, 0.25, 0.4, 0.014],
			[80.0, 40.0, 1.4, 0.8, 0.3, 0.014], [77.0, 61.0, 1.8, 0.9, 1.1, 0.014], [84.0, 49.0, 1.2, 0.7, 0.7, 0.014],
			[61.8, 15.8, 1.6, 1.1, 0.2, 0.006], [68.4, 12.5, 0.9, 0.6, 0.9, 0.006], [49.0, -6.5, 1.6, 1.0, 0.5, 0.006],
			[85.5, 3.0, 1.3, 0.8, 0.1, 0.006], [72.0, 7.4, 1.1, 0.7, 0.4, 0.006]]:
		g.blob(stain, Vector3(s[0], s[5], s[1]), s[2] * 1.7, s[3] * 1.7, s[4], rng, 16, 0.1)
	for k in 4:
		var tx := 78.2 + k * 1.6
		g.blob(stain, Vector3(tx, 0.0145, 26.0 + k * 0.4), 0.22, 1.7, 0.08 * k, rng, 12, 0.08)
	# 路面のひび（細長い暗い帯）
	var crack := P(Color("2c2e30"), 0.9)
	_crack(g, crack, Vector3(41.0, 0.0045, -9.0), 5.0, rng)
	_crack(g, crack, Vector3(56.0, 0.0045, 0.5), 3.2, rng)
	_crack(g, crack, Vector3(88.0, 0.0045, 14.0), 4.0, rng)
	_crack(g, crack, Vector3(70.0, 0.0045, 28.0), 3.6, rng)
	_crack(g, crack, Vector3(79.0, 0.0115, 45.0), 4.4, rng)
	var wet := Look.mat("puddle")
	for p: Array in [[68.6, 25.5, 1.7, 0.9, 0.1, 0.0075], [62.4, 9.4, 1.3, 0.8, 0.5, 0.0075], [81.2, 29.9, 1.4, 0.7, 0.2, 0.0155],
			[56.0, -9.0, 2.0, 1.0, 0.3, 0.0075], [86.5, 30.6, 0.9, 0.5, 0.9, 0.0075], [76.0, 47.0, 2.2, 0.9, 0.0, 0.0155], [89.0, 20.0, 1.4, 0.8, 0.5, 0.0075]]:
		g.blob(wet, Vector3(p[0], p[5], p[1]), p[2], p[3], p[4], rng, 16, 0.22)
	# マンホール・排水溝
	var iron := Look.plain(Color("45484b"), 0.5, 0.6)
	var iron_l := Look.plain(Color("6a6e70"), 0.45, 0.6)
	for m: Array in [[70.6, 0.0075, 22.0], [79.0, 0.0155, 43.0], [83.0, 0.0155, 66.0], [56.5, 0.0075, 14.0], [40.0, 0.0075, 31.0]]:
		g.blob(iron_l, Vector3(m[0], m[1] + 0.001, m[2]), 0.52, 0.52, 0.0, null, 18)
		g.blob(iron, Vector3(m[0], m[1] + 0.003, m[2]), 0.44, 0.44, 0.0, null, 18)
	for d: Array in [[73.2, 0.0155, 30.0], [86.8, 0.0155, 30.0], [73.9, 0.0155, 60.0], [86.1, 0.0155, 51.0]]:
		g.boxp(iron, Vector3(d[0], d[1] + 0.01, d[2]), Vector3(0.5, 0.02, 1.2), ALL)
		for k in 5:
			g.boxp(iron_l, Vector3(d[0], d[1] + 0.022, d[2] - 0.45 + k * 0.225), Vector3(0.4, 0.008, 0.05), ALL)
	# 駐車スペースの輪止め
	g.boxp(Look.mat("concrete", Color("d5d0c2")), Vector3(80.2, 0.07, 13.8), Vector3(2.0, 0.12, 0.22), ALL)
	g.solidp(Vector3(80.2, 0.07, 13.8), Vector3(2.0, 0.12, 0.22))
	# 敷地の外周の雑草
	for k in 70:
		var edge := rng.randi() % 3
		var wp := Vector3.ZERO
		match edge:
			0:
				wp = Vector3(rng.randf_range(32.5, 91.5), 0.0, -13.9)
			1:
				wp = Vector3(rng.randf_range(32.5, 72.0), 0.0, 35.9)
			_:
				wp = Vector3(91.9, 0.0, rng.randf_range(-13.0, 35.0))
		if absf(wp.x - 80.0) < 8.0 and wp.z > 30.0:
			continue
		var dry := rng.randf() * 0.5
		Foliage.tuft(g, wp + Vector3(rng.randf_range(-0.1, 0.1), 0, 0), rng.randf_range(0.25, 0.5), rng, dry)
		if rng.randf() < 0.6:
			Foliage.tuft(g, wp + Vector3(rng.randf_range(0.15, 0.35), 0, rng.randf_range(-0.1, 0.1)), rng.randf_range(0.15, 0.3), rng, dry)
	# 積み込み口の目印の黒黄の縞
	var hazard := Look.mat("paint", Color("e0b43a"))
	g.strip(P(Color("26282a"), 0.9), Vector3(64.7, 0, 12.8), Vector3(64.7, 0, 19.2), 0.55, 0.0075)
	for k in 12:
		var z0 := 12.9 + k * 0.52
		g.poly_out(hazard, [Vector3(64.45, 0.0105, z0), Vector3(64.95, 0.0105, z0 + 0.22), Vector3(64.95, 0.0105, z0 + 0.4), Vector3(64.45, 0.0105, z0 + 0.18)], Vector3.UP)
	# 事務所から駐車場への通り道に、踏まれてできた汚れ
	for k in 6:
		var t := k / 5.0
		g.blob(stain, Vector3(lerpf(72.6, 79.0, t), 0.006, lerpf(8.0, 16.0, t)), 1.5, 0.55, 0.9, rng, 12, 0.15)
	_slab_shades(g)
	_joint_weeds(g)
	g.build(root, "BaseGround")
	side.build(root, "RoadSidewalk")


# 雑草も色むらも置かない場所：事務所の中、事務所の前の歩道、駐車場と道
static func _bare(p: Vector3) -> bool:
	for r: Rect2 in [Rect2(64.3, -8.6, 15.4, 13.0), Rect2(62.8, 4.2, 18.4, 5.2), Rect2(73.4, 11.3, 13.3, 25.0)]:
		if r.grow(0.2).has_point(Vector2(p.x, p.z)):
			return true
	return false


# 敷地のコンクリートの目地（2.5m ごと。テクスチャの継ぎ目と同じ位置）から生えた雑草
static func _joint_weeds(g: Look.Batch) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 515
	for n in 190:
		var on_x := rng.randf() < 0.5
		var p := Vector3(2.5 * rng.randi_range(13, 36), 0.0, rng.randf_range(-13.5, 35.5)) if on_x \
				else Vector3(rng.randf_range(32.5, 91.5), 0.0, 2.5 * rng.randi_range(-5, 14))
		if _bare(p):
			continue
		for i in rng.randi_range(1, 3):
			var along := rng.randf_range(-0.3, 0.3)
			Foliage.tuft(g, p + (Vector3(0, 0, along) if on_x else Vector3(along, 0, 0)), rng.randf_range(0.12, 0.26), rng, rng.randf() * 0.6)


# 敷石の色むら：目地で区切られた 2.5m 角を、いくつか色違いにする（同じテクスチャなので継ぎ目はそろう）
static func _slab_shades(g: Look.Batch) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 616
	var shades := [Color("a8a397"), Color("8b877d"), Color("a19a8b"), Color("928f87")]
	for n in 60:
		var x := 2.5 * rng.randi_range(13, 35)
		var z := 2.5 * rng.randi_range(-5, 13)
		if _bare(Vector3(x + 1.25, 0, z + 1.25)) or _bare(Vector3(x, 0, z)) or _bare(Vector3(x + 2.5, 0, z + 2.5)):
			continue
		g.quad_up(Look.mat("concrete", shades[n % shades.size()]), x + 0.05, x + 2.45, z + 0.05, z + 2.45, 0.002)


static func _crack(g: Look.Batch, m: Look.Tint, from: Vector3, length: float, rng: RandomNumberGenerator) -> void:
	var p := from
	var a := rng.randf() * TAU
	var step := length / 7.0
	for k in 7:
		a += rng.randf_range(-0.6, 0.6)
		var q := p + Vector3(cos(a), 0, sin(a)) * step
		g.strip(m, p, q, 0.045, from.y)
		p = q


# ---- 事務所の建物（屋根と2階のある、本物の建物） ----

# 事務所：正面の壁（sha_omote）、横・裏の壁と屋根（sha_hako）、2階・階段・小屋組み（sha_naka）。
# 正面の壁の当たり判定だけは、ここと _facade で付ける（入口の上は、カメラが通りぬける別の当たりにするため）
static func _office(b: Look.Batch, root: Node3D) -> void:
	# 床：板張り。奥の柄がわかるよう、少し暗めの木
	b.quad_up(Look.mat("floor", Color("c9a574")), 65.0, 79.0, -8.0, 4.0, 0.015)
	for x: float in [67.5, 76.5]:
		b.solidp(Vector3(x, FRONT_TOP * 0.5, 4), Vector3(5, FRONT_TOP, 0.24))
	for x: float in [69.85, 74.15]:
		b.solidp(Vector3(x, FRONT_TOP * 0.5, 4), Vector3(0.16, FRONT_TOP, 0.3))
	var front := Parts.place(root, "sha_omote", OFFICE_AT)
	_layer(front, "ue", FACADE_LAYER)
	_layer(front, "garasu", FACADE_LAYER)
	for mesh: MeshInstance3D in Parts.place(root, "sha_hako", OFFICE_AT).find_children("yane*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON      # 中は、窓から入る日の光だけが床に落ちる
	Parts.place(root, "sha_naka", OFFICE_AT)
	# 入口のたたき・ドアマット
	b.boxp(Look.mat("concrete", Color("b9b4a6")), Vector3(72, 0.025, 4.0), Vector3(4.3, 0.05, 0.9), ALL)
	b.boxp(Look.mat("rug", Color("cfd6cc")), Vector3(72, 0.04, 4.9), Vector3(1.6, 0.03, 0.9), ALL)
	# 中の家具。西の壁と、奥の壁の上の段は空けておく：納品した作品のポスターが貼られていく（features/office_wall.gd）
	# 机の上の西側は、のぞき箱と電話（PEEP_BOX・ORDER_PHONE）の場所
	Parts.place(root, "sha_tsukue", Vector3(72, 0, 0.05))
	Parts.place(root, "sha_isu", Vector3(65.52, 0, -3.3), PI * 0.5)
	Parts.place(root, "sha_hikidashi", Vector3(76.7, 0, -7.2))
	Parts.place(root, "sha_tana", Vector3(78.87, 0, 1.9), -PI * 0.5, false)
	# 敷物（机の前）。ケーブルとテープ
	b.box(Look.mat("rug"), Transform3D(Basis.IDENTITY, Vector3(72, 0.022, 1.9)), Vector3(5.4, 0.02, 3.4), ALL)
	var cable := P(Color("2a2c2e"), 0.5)
	b.bar(cable, Vector3(73.9, 0.03, 0.8), Vector3(75.0, 0.03, 1.4), 0.04)
	b.bar(cable, Vector3(75.0, 0.03, 1.4), Vector3(77.3, 0.03, 0.9), 0.04)
	b.bar(cable, Vector3(77.3, 0.03, 0.9), Vector3(78.7, 0.03, 0.4), 0.04)
	b.boxp(P(Color("e0b43a")), Vector3(75.6, 0.026, 1.15), Vector3(0.1, 0.01, 0.8), ALL)
	# 観葉植物
	_plant(b, Vector3(65.75, 0, 3.3), 1.0, "hachi_monstera")
	_plant(b, Vector3(78.3, 0, 3.3), 0.9, "hachi_ken")
	_plant(b, Vector3(65.8, 0, -7.3), 1.2, "hachi_yashi")
	_plant(b, Vector3(69.5, 0, 4.75), 0.85, "hachi_gomu")
	_plant(b, Vector3(74.5, 0, 4.75), 0.85, "hachi_kare")      # 水をやり忘れて、残りは1枚
	# 駐車場・廃材置き場・スタジオへ向かう矢印看板（文字は書かず、矢印の絵だけ）
	_sign(root, Vector3(76.8, 0, 6.5), 1.0, "truck")
	_sign(root, Vector3(66.5, 0, 12.2), -1.0, "box")
	_sign(root, Vector3(87, 0, 33), 1.0, "movie_camera")
	_office_lights(root)


# 事務所の中の明かり：電気の笠（sha_naka・sha_omote の光る玉の所）と、屋根のガラスから落ちる日の筋。
# 屋根があるので、空からの明るさ（環境光）は、部屋の箱の中だけ弱める
static func _office_lights(root: Node3D) -> void:
	for spot: Array in [
			[Vector3(-3.3, 2.5, -2.0), 6.0, 1.5], [Vector3(3.3, 2.5, -2.0), 6.0, 1.5],        # 2階の下
			[Vector3(-2.8, 3.9, -8.1), 8.5, 1.0], [Vector3(2.8, 3.9, -8.1), 8.5, 1.25],        # 大部屋
			[Vector3(-5.9, 4.75, -1.0), 4.5, 1.3], [Vector3(-5.6, 4.3, -2.8), 3.0, 0.8],      # 2階のスタンド・編集の机
			[Vector3(2.2, 5.4, -1.6), 6.5, 1.1]]:
		Parts.lamp(root, OFFICE_AT + spot[0], spot[1], spot[2], Color("ffd9a0"))
	var probe := ReflectionProbe.new()
	probe.name = "OfficeAir"
	probe.position = OFFICE_AT + Vector3(0, 3.5, -6.0)
	probe.size = Vector3(13.9, 7.4, 11.9)
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color("cdbfa6")
	probe.ambient_color_energy = 0.34
	probe.blend_distance = 0.4
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.intensity = 0.5
	root.add_child(probe)
	Parts.shafts(root, 6.95, 0.02, [Vector4(71.3, -1.7, 1.3, 0.5), Vector4(72.6, -2.6, 1.0, -0.3), Vector4(71.8, -3.9, 1.5, 0.8), Vector4(72.9, -4.6, 0.9, 0.2)])
	# 天窓の日だまり。天窓（部品の x -1.18..1.18、奥行き 5.2..9.1、高さ 6.27）を、日の向きに床まで伸ばした所
	var patch := MeshInstance3D.new()
	patch.name = "SunPatch"
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.36, 3.3)
	patch.mesh = plane
	var sun := ShaderMaterial.new()
	sun.shader = SUN_PATCH
	sun.set_shader_parameter("panes", Vector2(2, 4))
	sun.set_shader_parameter("size", plane.size)
	patch.material_override = sun
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.position = OFFICE_AT + Vector3(-2.07, 0.03, -10.18)
	root.add_child(patch)


# 部品の中の、名前が head で始まるメッシュだけを、描く層 layer へ移す
static func _layer(part: Node3D, head: String, layer: int) -> void:
	for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
		if String(mesh.name).begins_with(head):
			mesh.layers = layer


# ---- 正面の壁の、入口より上（2階）。社名の看板と、夜の灯り ----
# 体が中にあってカメラが外に出る時は、自分の視点からここだけ消える（FACADE_LAYER。features/office_facade.gd）
static func _facade(root: Node3D, font: Font) -> void:
	var b := Look.Batch.new()
	b.solidp(Vector3(72, (FRONT_TOP + 6.6) * 0.5, 4.0), Vector3(14.24, 6.6 - FRONT_TOP, 0.24))
	b.build(root, "OfficeFacade")
	Parts.place(root, "nobori_bench", Vector3(67.6, 0, 6.05))
	# 夜：社名の看板と、入口の灯り
	for x: float in [68.4, 72.0, 75.6]:
		Parts.lamp(root, Vector3(x, 6.0, 5.6), 4.5, 1.1)
	Parts.lamp(root, Vector3(72, 2.5, 5.2), 5.0, 0.8)
	# 表の社名（会社の名前。プレイヤーがスプレーで書き直す。features/spray_sign.gd）。ほかの文字は置かない
	var sign := Look.label(root, Transform3D(Basis.IDENTITY, Vector3(72, 5.43, 4.18)), "格安アクション映画制作班", 0.011, 72, Color("f6e7c4"), font, false)
	sign.layers = FACADE_LAYER
	sign.name = "CompanyNameSign"


static func _poster(b: Look.Batch, pos: Vector3, yaw: float, size: Vector2, bg: Color, fg: Color, art: int) -> void:
	var fwd := Basis(Vector3.UP, yaw)
	b.box(P(Color("efe6cc"), 0.9), Transform3D(fwd, pos), Vector3(size.x + 0.08, size.y + 0.08, 0.02), ALL)
	b.box(P(bg, 0.9), Transform3D(fwd, pos + fwd * Vector3(0, 0, 0.012)), Vector3(size.x, size.y, 0.012), ALL)
	# 絵：月・火・山のどれか
	var ap := pos + fwd * Vector3(0, size.y * 0.12, 0.022)
	match art:
		0:
			b.cyl(P(fg, 0.8), Transform3D(fwd * Basis(Vector3.RIGHT, PI * 0.5), ap + fwd * Vector3(0.15, 0.1, 0.0)), size.x * 0.2, 0.012, 14)
			b.extrude(P(fg.darkened(0.55), 0.9), Transform3D(fwd, ap + fwd * Vector3(-0.1, -size.y * 0.25, 0.0)), [Vector2(-0.4, 0), Vector2(0.4, 0), Vector2(0.0, 0.35)], 0.015)
		1:
			b.extrude(P(fg, 0.8), Transform3D(fwd, ap + fwd * Vector3(0, -0.15, 0.0)), [Vector2(-0.3, 0), Vector2(0.3, 0), Vector2(0.12, 0.3), Vector2(0.0, 0.18), Vector2(-0.12, 0.34)], 0.015)
		2:
			b.extrude(P(fg.darkened(0.3), 0.8), Transform3D(fwd, ap + fwd * Vector3(0, -0.2, 0.0)), [Vector2(-0.38, 0), Vector2(0.38, 0), Vector2(0.2, 0.5), Vector2(0.0, 0.3), Vector2(-0.2, 0.55)], 0.015)
		_:
			b.box(P(fg, 0.8), Transform3D(fwd, ap), Vector3(size.x * 0.7, 0.02, 0.014), ALL)
	# 題名の代わりに、下に太い帯と細い帯（刷った色の帯）
	b.box(P(fg, 0.85), Transform3D(fwd, pos + fwd * Vector3(0, -size.y * 0.33, 0.014)), Vector3(size.x * 0.72, size.y * 0.075, 0.004), ALL)
	b.box(P(fg.darkened(0.25), 0.85), Transform3D(fwd, pos + fwd * Vector3(0, -size.y * 0.43, 0.014)), Vector3(size.x * 0.5, size.y * 0.025, 0.004), ALL)


static func _plant(b: Look.Batch, pos: Vector3, s: float, kind: String) -> void:
	Foliage.put(b, kind, pos, 0.0, s)
	b.solidp(pos + Vector3(0, 0.2 * s, 0), Vector3(0.44, 0.4, 0.44) * s)


# 矢印看板。arrow：+1 で右（+x）、−1 で左を指す絵を、板の表（+z）にぴったり貼る
static func _sign(root: Node3D, pos: Vector3, arrow: float, destination: String) -> void:
	Parts.place(root, "yajirushi", pos)
	var board := pos + Vector3(0, 1.41, 0)
	for side: float in [-1.0, 1.0]:
		var face := Basis(Vector3.UP, PI if side < 0.0 else 0.0)
		var target := board + face * Vector3(-0.36, 0, 0.0468)
		if destination == "box":              # 段ボールの絵は茶色なので、明るい紙の上に
			var card := MeshInstance3D.new()
			var paper := QuadMesh.new()
			paper.size = Vector2(0.38, 0.38)
			card.mesh = paper
			card.material_override = Parts.plain_paint(Color("efe3c0"), 0.85)
			card.transform = Transform3D(face, target)
			card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(card)
			target += face.z * 0.002
		Look.picto(root, Transform3D(face, target), destination, Vector2(0.36, 0.36))
		var flip := Basis(Vector3.BACK, PI) if arrow * side < 0.0 else Basis.IDENTITY
		Look.picto(root, Transform3D(face * flip, board + face * Vector3(0.32, 0, 0.0468)),
				"arrow", Vector2(0.53, 0.43))


# ---- 敷地の小物（部品に沿った当たり判定。脚の間や機材の開口部はふさがない） ----

# 置く物の表：[部品, x, z, 向き（0 で南向き、+90 度で東向き）]。形と当たりは map_shapes.gd・assets/stage/places/
const LOT := [
	# 北西：区の清掃事務所の車庫と、粗大ごみを運ぶフォークリフト。ここから西は区の土地（ward_lot.gd）
	["ku_shako", 49.0, -11.65, 0.0],
	["ku_forklift", 50.6, -4.6, 0.45],
	["paretto_ni", 34.1, -8.3, 1.45],
	["paretto_kara", 34.2, -10.6, 1.7],
	["taiya_b", 35.6, -5.0, 0.7],
	["koon_saku", 41.7, -1.6, 0.05],
	["koon", 44.5, -1.3, 0.4],
	["doramu_yama", 59.3, -5.6, -0.35],
	# 北：事務所の裏手（ごみ置き場と資材、缶の風呂）
	["gomi_okiba", 69.6, -12.95, 0.0],
	["danboru_yama", 75.0, -12.4, 0.06],
	["paretto_kara", 79.4, -12.6, -0.08],
	["doramu_furo", 84.3, -12.3, 0.0],
	["paipu_dana", 89.1, -11.9, PI + 0.3],
	# 東：自販機・ベンチ・自転車置き場。書割の立てかけと、出しっぱなしの照明
	["jihanki_yane", 79.62, -2.125, PI * 0.5],
	["nobori_bench", 83.0, -2.1, -PI * 0.5],
	["gomibako", 81.5, -4.3, 0.5],
	["jitensha_okiba", 83.2, 6.6, -PI * 0.5],
	["kakiwari_tate", 91.75, 0.4, -PI * 0.5],
	["gakuya_sha", 88.5, -4.4, -1.2],      # 楽屋の車（features/star_look.gd）。照明が、その戸を照らす
	["shoumei_a", 83.9, -6.9, 1.30],
	["shoumei_b", 88.3, 5.6, 2.5],
	# 事務所と駐車場のあいだ
	["keijiban", 69.2, 9.8, 0.0],
	["nobori_bench", 71.2, 30.4, PI],
	["kibako_yama", 65.7, 33.6, PI - 0.1],
	["koon_saku", 72.0, 25.0, PI * 0.5],
	# 南：生け垣のあいだの荷物
	["paretto_ni", 33.4, 32.0, 1.2],
	["koon", 34.9, 33.1, 0.0],
	["taiya_a", 52.6, 31.75, 0.4],
	["paretto_kara", 58.4, 33.8, PI + 0.1],
	# 東の端：荷物と、缶の机
	["paretto_ni", 90.6, 12.0, -PI * 0.5],
	["doramu_retsu", 90.9, 22.9, -PI * 0.5],
	["taiya_a", 90.4, 26.8, -PI * 0.5],
	["koon", 89.2, 28.7, 0.2],
	["koon", 88.9, 29.6, 1.0],
]


static func _lot(root: Node3D) -> void:
	for row: Array in LOT:
		Parts.place(root, row[0], Vector3(row[1], 0, row[2]), row[3])
	# 機材置き場の屋根と棚。黄色い枠（GEAR_YARD）の外に柱を立てる
	Parts.place(root, "kizai_ya", Vector3(GEAR_YARD.get_center().x, 0, GEAR_YARD.get_center().y))
	Parts.lamp(root, Vector3(44.0, 2.7, -11.0), 6.5, 1.0)       # 車庫の蛍光灯（拾い物の棚と、休けい所）
	Parts.lamp(root, Vector3(56.2, 2.6, -11.0), 6.0, 0.9)
	Parts.lamp(root, Vector3(80.6, 2.5, -2.1), 4.0, 0.9)        # 自販機
	Parts.lamp(root, Vector3(84.5, 3.0, -6.4), 6.5, 1.5)        # 楽屋の車の戸（出しっぱなしの照明。スタンドの頭の高さ。戸口に置くと、背の高い人の顔が白く飛ぶ）
	_lamp_post(Vector3(64.0, 0, 6.4), root, true)
	_lamp_post(Vector3(84.2, 0, 11.0), root, true)
	_lamp_post(Vector3(70.4, 0, 33.5), root, false)
	_lamp_post(Vector3(35.75, 0, 31.6), root, false)   # 区の門（x 39..45）と看板の前は空ける
	_lamp_post(Vector3(57.0, 0, 31.6), root, false)
	# 木・植え込み・自販機。場所ごとに別メッシュにして、見えない場所は描かないようにする（Batch ごとに視錐台で間引かれる）
	var west := Look.Batch.new()
	_tree(west, Vector3(33.9, 0, -2.0), 1.2, "ki_b")
	west.build(root, "Lot0")
	var east := Look.Batch.new()
	_vending(east, Vector3(79.62, 0, -2.7), PI * 0.5, Color("c4503a"), root)
	_vending(east, Vector3(79.62, 0, -1.55), PI * 0.5, Color("3b6ea5"), root)
	_planter(east, Vector3(67.6, 0, 5.15), 3.2, "ue_hana")
	_planter(east, Vector3(76.6, 0, 5.15), 3.2, "ue_kaiju")
	_tree(east, Vector3(89.6, 0, 4.9), 1.4, "ki_a")
	_tree(east, Vector3(90.2, 0, -8.5), 1.2, "ki_icho")
	east.build(root, "Lot1")
	var south := Look.Batch.new()
	_tree(south, Vector3(68.4, 0, 31.8), 1.5, "ki_a")
	_tree(south, Vector3(90.4, 0, 31.4), 1.3, "ki_c")
	for k: int in [0, 2, 3, 4]:            # 区の入口（ward_lot.gd）の前は空ける
		_planter(south, Vector3(36.5 + k * 5.4, 0, 35.2), 4.0, "ue_naga", PI if k % 2 == 0 else 0.0)
	south.build(root, "Lot2")


static func _vending(b: Look.Batch, pos: Vector3, yaw: float, c: Color, root: Node3D) -> void:
	var at := Transform3D(Basis(Vector3.UP, yaw), pos)
	# 採用済みの日本型自販機。プロップ生成/ID登録を通さず、固定の背景として置く。
	# 元モデルは Y上、正面+Z。商品窓・投入口・受取口のある形を、従来の外寸へ合わせる。
	var model := VENDING_MODEL.instantiate() as Node3D
	model.name = "OfficeVending"
	root.add_child(model)
	model.transform = at * Transform3D(Basis.IDENTITY.scaled(Vector3(0.9 / 0.82, 1.86 / 1.5, 0.78 / 0.655)), Vector3(0, 0, -0.0375 * 0.78 / 0.655))
	# 既存の棚と取出口を使い、商品窓だけ枠の内側に透明板をはめる。
	var glazing := MeshInstance3D.new()
	glazing.name = "DisplayGlazing"
	var pane := BoxMesh.new()
	pane.size = Vector3(0.630, 0.632, 0.003)
	glazing.mesh = pane
	glazing.position = Vector3(-0.05, 1.11, 0.314)
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.albedo_color = Color(0.75, 0.88, 0.91, 0.13)
	clear.roughness = 0.12
	glazing.material_override = clear
	glazing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface) as StandardMaterial3D
			if material != null and material.resource_name.contains("cobalt"):
				var painted := material.duplicate() as StandardMaterial3D
				painted.albedo_color = c
				mesh.set_surface_override_material(surface, painted)
	model.add_child(glazing)
	b.solid(at * Transform3D(Basis.IDENTITY, Vector3(0, 0.93, 0)), Vector3(0.9, 1.86, 0.78))


static func _planter(b: Look.Batch, pos: Vector3, len: float, kind: String, yaw := 0.0) -> void:
	var concrete := Look.mat("concrete", Color("c4bfb0"))
	b.boxp(concrete, pos + Vector3(0, 0.216, 0), Vector3(len - 0.05, 0.432, 0.55), GROUND)
	b.solidp(pos + Vector3(0, 0.25, 0), Vector3(len, 0.5, 0.6))
	for side: float in [-1.0, 1.0]:
		b.boxp(concrete, pos + Vector3(0, 0.455, side * 0.266), Vector3(len, 0.09, 0.068), ALL)
		b.boxp(concrete, pos + Vector3(side * (len - 0.075) * 0.5, 0.455, 0),
				Vector3(0.075, 0.09, 0.463), ALL)
	b.boxp(P(Color("3a2a20"), 0.95), pos + Vector3(0, 0.436, 0), Vector3(len - 0.14, 0.019, 0.47), ALL)
	Foliage.put(b, kind, pos + Vector3(0, 0.445, 0), yaw)


static func _tree(b: Look.Batch, pos: Vector3, s: float, kind := "street") -> void:
	Foliage.tree(b, pos, s, kind)
	Foliage.tree_solid(b, pos, s, kind)
	b.solidp(pos + Vector3(0, 0.07, 0), Vector3(1.3 * s, 0.14, 1.3 * s))


# 街灯（gaitou）。腕は、向き 0 で東へ出る
static func _lamp_post(pos: Vector3, root: Node3D, with_light: bool, yaw := 0.0) -> void:
	Parts.place(root, "gaitou", pos, yaw)
	if with_light:
		Parts.lamp(root, pos + Basis(Vector3.UP, yaw) * Vector3(1.15, 5.0, 0), 9.0, 1.1, Color("ffe0a8"))


static func _road(b: Look.Batch, root: Node3D) -> void:
	var cols := [Color("2f4b6e"), Color("a8442e"), Color("46704f"), Color("8a6940")]
	# 柱と柱の間だけに、塀の面に接する掲示物を残す。
	var bays := [[48.08, 56.78, 65.48, 74.18], [45.62, 53.87, 62.13, 74.51]]
	for side in 2:
		var x := 72.730 if side == 0 else 87.270
		var yaw := PI * 0.5 if side == 0 else -PI * 0.5
		for k in 4:
			var i := (k + side) % cols.size()
			_poster(b, Vector3(x, 1.50, bays[side][k]), yaw, Vector2(0.9, 1.25),
					cols[i], Color("f6efd2"), i)
	# 街灯（歩道に立ち、道の上へ腕を伸ばす）
	var iron := P(Color("2f3438"), 0.5, 0.5)
	for side in 2:
		var px := 73.12 if side == 0 else 86.88
		for k in 4:
			var z := 41.0 + k * 12.0 + side * 6.0
			_lamp_post(Vector3(px, 0.12, z), root, k % 2 == 0, 0.0 if side == 0 else PI)
	# 信号機（道の奥、手前を向く）
	var sp := Vector3(86.7, 0.12, 73.0)
	b.cylp(iron, sp, 0.07, 4.2, 8, 0.06)
	b.solidp(sp + Vector3(0, 2.1, 0), Vector3(0.12, 4.2, 0.12))
	b.boxp(P(Color("2d3035"), 0.5, 0.2), sp + Vector3(0, 4.55, 0), Vector3(0.36, 1.0, 0.3), ALL)
	b.solidp(sp + Vector3(0, 4.55, 0), Vector3(0.36, 1.0, 0.3))
	for k in 3:
		var lc: Color = [Color("e84a3a"), Color("e8c24a"), Color("4ec27a")][k]
		var m: Look.Tint = Look.mat("lit", lc) if k == 2 else P(lc.darkened(0.6), 0.4)
		b.boxp(m, sp + Vector3(0, 4.85 - k * 0.3, -0.16), Vector3(0.22, 0.22, 0.03), ALL)
	# 止まれの標識（敷地の出口、道へ出る側へ向く。手のひらの絵）と、道の入口の車止め
	Parts.place(root, "tomare", Vector3(72.9, 0, 27.6), PI)
	for bx: float in [73.8, 86.2]:
		Parts.place(root, "kurumadome", Vector3(bx, 0, 24.4), PI)


# 車の出口の門（赤い板に電球の付いたアーチ）と、公道の側へ開く左右の扉。扉の軸は x = 80 ∓ 4.04
static func _road_gate(root: Node3D) -> void:
	var gate := Node3D.new()
	gate.name = "TruckExitGate"
	gate.position.z = TRUCK_EXIT_Z
	root.add_child(gate)
	Parts.place(gate, "mon_deguchi", Vector3(80, 0, 0), PI)
	for side: float in [-1.0, 1.0]:
		var leaf := Node3D.new()
		leaf.name = "Left" if side < 0.0 else "Right"
		leaf.position.x = 80.0 + side * 4.04
		gate.add_child(leaf)
		Parts.place(leaf, "mon_tobira", Vector3.ZERO, 0.0 if side < 0.0 else PI)
	Parts.lamp(gate, Vector3(80, 4.3, -1.2), 9.0, 1.3)


static func set_truck_exit_open(gate: Node3D, amount: float) -> void:
	var rotation_y := amount * PI * 0.5
	(gate.get_node("Left") as Node3D).rotation.y = -rotation_y
	(gate.get_node("Right") as Node3D).rotation.y = rotation_y


static func _road_end_wall(b: Look.Batch) -> void:
	# 公道の突き当たりは、大手の撮影所の正門（production_yard.gd の _landmarks）。ここは通れない壁だけ
	b.solidp(Vector3(80, 1.29, ROAD_END - 0.16), Vector3(15.0, 2.58, 0.29))
