extends RefCounted
## 廃材置き場を「となりの区の粗大ごみ置き場（収集所）」に見せる飾り。制作班は、ここから勝手に拾ってきて撮影に使っている。
##   ・本当の入口（区の門）は、南の区道の側（会社の反対側）。門は閉まったまま、扉の合わせ目に鎖と南京錠。
##     門の脇に区の看板と、柱に取り付けた防犯カメラ（production_yard.gd が門の扉をここへ移す）
##   ・会社の側（東。ローカル +Z）には入口が無い。金網をペンチで切った穴があり、制作班はそこから入る。
##     依頼を受けている間は、切った網をめくって開けておき、それ以外は元に戻して針金で留めておく（set_hole）
##   ・文字の看板は置かない。札は板と色の帯と絵記号（Look.picto）だけ
##   ・中の棚・屋根・ごみの山・囲いと、外のフェンス際の集積所・粗大ごみは、Blender で作った部品（map_parts.gd。oki_…・yama_…・shuuseki_…・sodai_…）
##   ・拾ってきた廃材には、黄色い「粗大ごみ処理券」が貼ったままになっている（sticker_on）
## 位置はヤードのローカル座標（x：横 −15 〜 15、z：奥 −12 〜 会社の側 +12。+z が会社の側、−x が南の区道の側）
const Look := preload("res://scripts/production_look.gd")
const Parts := preload("res://scripts/map_parts.gd")
const Foliage := preload("res://scripts/foliage.gd")

const TICKET := Color("f2d23c")          # 処理券の黄色
const TICKET_RED := Color("c8352b")
const GREEN := Color("2f7d4f")           # 区の看板の緑

const FRONT_Z := 12.0                    # 会社の側の金網の面
const HOLE := Vector2(0.15, 2.85)        # ペンチで切った穴の横の範囲（x）。右端（x=2.85）を軸に、網をめくる
const HOLE_TOP := 1.95                   # 穴の上の端（その上は網が残る）
const FENCE_TOP := 2.06
const FLAP_OPEN := 2.45                  # めくった網の開き（ラジアン。外＝会社の側へ）
const FLAP_TIP := 0.85                   # めくった網の先の、反り返った部分の幅

static var _net_mat: ShaderMaterial


# 会社の側の門の場所（モデルの門）を、南の区道の側へ移す変換。
# 門の面 z=12（x −3..3、外が +z）→ 南の面 x=−15（z −9..−3、外が −x）
static func south_gate() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-3.0, 0.0, -6.0))


# ヤードのモデルのうち、外す物。店の看板・白線のほか、棚・屋根・ごみの山・囲いは、作り直した部品（FURNITURE・HEAPS・_fence）に替えた。
# モデルから使うのは、砕石の地面・通路・柱の飾り・排水の格子・会社の側の金網・門だけ
const HIDDEN := ["zone title", "zone subtitle", "zone bolt", "materials title", "materials subtitle", "materials bolt",
		"second take salvage", "crosswalk edge", "faded aisle boundary", "aisle 5_5m clear", "aisle 3m clear", "pad stencil",
		"container bay side marking", "container optional pad", "twistlock corner landing marker", "entry public apron",
		"main sign timber upright",
		"pile_", "ground scar pile", "loose ground offcut", "rooted weed blade", "reclaimed plywood back",
		"timber rack", "reclaimed long plank", "timber bundle webbing", "pipe rack", "open end reclaimed pipe", "second layer nested pipe",
		"metal sorting worktop", "sorting bench legs", "cut angle offcut", "metal bin", "bin front toe", "saved metal sheet",
		"fabric ", "folded fabric", "hung canvas", "dry bay", "old corrugated canopy", "roof repaired patch", "foam",
		"lean-to", "roof purlin", "roof longitudinal", "door ", "reclaimed door leaf", "window ", "dusty glass", "old brass knob",
		"rear fence bay", "side fence bay", "pallet"]


static func hidden_part(nm: String) -> bool:
	for key: String in HIDDEN:
		if nm.contains(key):
			return true
	if nm.begins_with("p") and nm.contains("_"):          # 作業台の上の撮影機の細かい部品（p05_socket など）
		return nm.get_slice("_", 0).substr(1).is_valid_int()
	return false


# 置く物の表：[部品, x, z, 向き（0 で会社の側＝+z 向き）]。形と当たりは map_shapes.gd・assets/stage/places/
const FURNITURE := [
	["oki_yane_e", 9.5, 5.75, 0.0], ["oki_yane_n", 0.75, -9.0, 0.0],            # 屋根2つ（発泡スチロールの小物・戸と窓）
	["oki_tana_ki", -10.0, 6.25, 0.0], ["oki_tana_kan", -10.0, -6.75, 0.0],     # 木の棚・管の棚
	["oki_sagyou", -10.0, -4.35, 0.0], ["oki_nuno", -5.55, 0.85, 0.0],          # 作業台・幕かけ
	["paretto_kara", -5.4, 6.5, 0.05], ["paretto_ni", -5.1, -8.2, 0.1],
	# 会社の側の金網の外：集積所と、処理券を貼った粗大ごみ（テレビは _tv）
	["shuuseki_b", -11.4, 12.88, 0.0], ["shuuseki_a", 10.0, 12.88, 0.0],
	["sodai_matto", 5.6, 12.2, 0.0], ["sodai_sentaku", 7.3, 12.95, -0.15],
	["sodai_sofa", 12.7, 12.75, 0.08], ["sodai_jitensha", 14.6, 13.7, 0.35],
]
# ごみの山：[部品, x, z, 向き, 大きさ]。前と同じ場所と広さ（廃材の置き場所 production_yard_slots.gd をふさがない）。見せ場は通路と穴の側へ
const HEAPS := [
	["yama_happo", -5.63, 10.05, 0.8, 1.05], ["yama_hako", -9.88, 1.68, 0.6, 1.15], ["yama_kuzu", 9.75, 0.98, -0.8, 1.0],
	["yama_happo", 7.7, 6.2, -1.2, 0.8], ["yama_kuzu", -12.3, -10.05, 0.8, 1.1], ["yama_ita", 6.18, -7.3, -0.5, 0.95],
	["yama_fukuro", -5.68, -10.4, 0.2, 0.92], ["yama_ita", -10.36, -9.67, 0.5, 0.8], ["yama_ita", -11.4, 10.06, 0.9, 1.05],
	["yama_fukuro", -8.11, 10.37, 0.5, 0.72], ["yama_hako", 6.24, -9.2, -0.4, 0.74], ["yama_fukuro", -12.18, 1.1, 1.3, 1.1],
	["yama_hako", 5.13, 0.85, -0.9, 0.92], ["yama_ita", 7.67, 4.67, -1.0, 0.8], ["yama_kuzu", -11.78, 3.02, 1.2, 0.8],
	["yama_fukuro", 7.18, 0.6, -0.6, 0.85], ["yama_hako", -8.47, -10.6, 0.2, 0.68], ["yama_ita", 11.82, 0.8, -0.7, 0.9],
	["yama_kuzu", -9.4, 9.7, 0.6, 0.7],
]


static func build(root: Node3D, xf: Transform3D) -> void:
	var things := Node3D.new()
	things.name = "DumpFurniture"
	things.transform = xf
	root.add_child(things)
	for row: Array in FURNITURE:
		Parts.place(things, row[0], Vector3(row[1], 0, row[2]), row[3])
	for row: Array in HEAPS:
		Parts.place(things, row[0], Vector3(row[1], 0, row[2]), row[3], true, true, 0, row[4])
	_fence(things)
	Parts.lamp(things, Vector3(9.5, 2.4, 6.4), 6.5, 1.0)          # 屋根の下の電球
	Parts.lamp(things, Vector3(0.6, 2.5, -8.0), 6.0, 0.9)
	Parts.lamp(things, Vector3(-10.0, 1.9, -4.0), 3.5, 0.7)       # 作業台の電気スタンド
	var b := Look.Batch.new()
	b.xf = xf
	_weeds(b)
	crt_tv(b, Transform3D(Basis(Vector3.UP, 0.25), Vector3(-8.9, 0.0, 13.15)), true)      # ブラウン管テレビ（集積所の横、少し斜め）
	_front_notice(b, root, xf)
	b.build(root, "DumpDressing")
	_south_entrance(root, xf)
	_front_fence(root, xf)


# 囲い：古い波板・戸・看板の寄せ集め。3 m の板を並べる（板の柱は、板の −x の端に付いている）。内側がこちら（+Z）を向く。
# 奥（z −12）、南の区道の側（x −15。門の2枚ぶんは空ける）、北の側（x +15）
static func _fence(things: Node3D) -> void:
	var kinds := ["oki_saku_a", "oki_saku_b", "oki_saku_a", "oki_saku_c", "oki_saku_a", "oki_saku_a", "oki_saku_b"]
	for k in 10:
		Parts.place(things, kinds[(k + 2) % 7], Vector3(-13.5 + k * 3.0, 0, -12.0))
	for k in 8:
		var z := -10.5 + k * 3.0
		if k != 1 and k != 2:
			Parts.place(things, kinds[(k * 2 + 1) % 7], Vector3(-15.0, 0, z), PI * 0.5)
		Parts.place(things, kinds[(k + 4) % 7], Vector3(15.0, 0, z), -PI * 0.5)


# 囲いの根もとと、棚の足もとの雑草
static func _weeds(b: Look.Batch) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for k in 44:
		var p := Vector3(rng.randf_range(-14.6, 14.6), 0, -11.75)
		match k % 4:
			1:
				p = Vector3(-14.75, 0, rng.randf_range(-2.5, 11.5))
			2:
				p = Vector3(14.75, 0, rng.randf_range(-11.5, 11.5))
			3:
				p = Vector3(rng.randf_range(-14.5, -3.2), 0, 11.8)
		Foliage.tuft(b, p, rng.randf_range(0.16, 0.36), rng, rng.randf() * 0.7)


# ---- 本当の入口（南の区道の側）：門の鎖と南京錠、区の看板、防犯カメラ ----

static func _south_entrance(root: Node3D, xf: Transform3D) -> void:
	# 門の扉の合わせ目に鎖を巻き、南京錠をかける（門の場所の座標で作って、南へ移す）。
	# モデルの扉は少し斜めで、閉じると先の縦枠が x≈0、z≈12.25（外寄り）で合わさる。鎖はその2本の縦枠を抱く
	var lock := Look.Batch.new()
	lock.xf = xf * south_gate()
	var steel := Look.plain(Color("a9afb2"), 0.35, 0.8)
	for y: float in [1.05, 1.2]:
		var loop := [Vector3(-0.17, y, 12.12), Vector3(0.17, y + 0.03, 12.12), Vector3(0.17, y - 0.03, 12.38), Vector3(-0.17, y, 12.38)]
		for k in 4:
			_chain(lock, steel, loop[k], loop[(k + 1) % 4], 1.6)
	_chain(lock, steel, Vector3(0.0, 1.05, 12.38), Vector3(0.03, 0.78, 12.42), 1.6)
	_padlock(lock, Vector3(0.03, 0.68, 12.43), 0.0, 1.6)
	lock.build(root, "DumpLockShut")
	var b := Look.Batch.new()
	b.xf = xf
	var wood := Look.mat("wood", Color("7a5a3c"))
	var pole := Look.plain(Color("9aa3a6"), 0.45, 0.6)
	var x := -15.4                            # 金網の外（区道の側）
	# 区の看板：門の西どなり。木の柱と、カメラの鉄の柱に渡して留める
	var sc := Vector3(x - 0.07, 2.1, -10.75)
	b.boxp(wood, Vector3(x, 1.4, -11.75), Vector3(0.12, 2.8, 0.12), Look.Batch.GROUND)
	b.solidp(Vector3(x, 1.4, -11.75), Vector3(0.12, 2.8, 0.12))
	b.boxp(Look.plain(Color("f4f2ea"), 0.6), sc, Vector3(0.03, 1.15, 2.3), Look.Batch.ALL)
	b.solidp(sc, Vector3(0.05, 1.15, 2.3))
	b.boxp(Look.plain(GREEN, 0.6), sc + Vector3(-0.018, 0.44, 0), Vector3(0.008, 0.27, 2.3), Look.Batch.ALL)
	b.boxp(Look.plain(TICKET_RED, 0.6), sc + Vector3(-0.018, -0.46, 0), Vector3(0.008, 0.23, 2.3), Look.Batch.ALL)
	for z: float in [-1.05, 1.05]:
		for y: float in [0.44, -0.44]:
			b.boxp(Look.plain(Color("9aa0a2"), 0.4, 0.6), sc + Vector3(-0.02, y, z), Vector3(0.02, 0.05, 0.05), Look.Batch.ALL)
	Look.picto(root, xf * Transform3D(Basis(Vector3.UP, -PI * 0.5), sc + Vector3(-0.0165, -0.02, 0.0)), "no_entry", Vector2(0.62, 0.62))
	# 防犯カメラの鉄の柱（門の西の柱の外）。腕木の先に、門と区道の入口をにらむカメラ
	var pz := -9.45
	b.boxp(pole, Vector3(x, 1.65, pz), Vector3(0.1, 3.3, 0.1), Look.Batch.GROUND)
	b.solidp(Vector3(x, 1.65, pz), Vector3(0.1, 3.3, 0.1))
	b.boxp(Look.mat("concrete", Color("a8a59a")), Vector3(x, 0.06, pz), Vector3(0.3, 0.12, 0.3), Look.Batch.GROUND)
	b.boxp(pole, Vector3(x, 3.31, pz), Vector3(0.12, 0.02, 0.12), Look.Batch.ALL)
	# 看板を柱へ留める金具（帯で柱を抱く）
	for y: float in [2.5, 1.7]:
		b.boxp(pole, Vector3(x, y, pz), Vector3(0.13, 0.04, 0.13), Look.Batch.ALL)
		b.boxp(pole, Vector3(x - 0.06, y, (pz + sc.z + 1.15) * 0.5), Vector3(0.03, 0.05, absf(pz - (sc.z + 1.15)) + 0.1), Look.Batch.ALL)
	_camera(b, Vector3(x, 3.05, pz), xf)
	# 柱の札：黄色地に防犯カメラの絵（帯金で柱に巻いて留める）
	var tag := Vector3(x - 0.057, 1.15, pz)
	b.boxp(Look.plain(TICKET, 0.6), tag, Vector3(0.012, 0.42, 0.34), Look.Batch.ALL)
	for y: float in [0.16, -0.16]:
		b.boxp(pole, Vector3(x, tag.y + y, pz), Vector3(0.13, 0.025, 0.13), Look.Batch.ALL)
	Look.picto(root, xf * Transform3D(Basis(Vector3.UP, -PI * 0.5), tag + Vector3(-0.0068, 0.0, 0.0)), "camera", Vector2(0.3, 0.3))
	b.build(root, "DumpEntrance")


# 防犯カメラ：柱の頭から腕木を出し、先の取付け板にカメラを吊る。カメラは門（+z）と区道（−x）を見下ろす
static func _camera(b: Look.Batch, top: Vector3, xf: Transform3D) -> void:
	var white := Look.plain(Color("e8e8e2"), 0.5, 0.2)
	var dark := Look.plain(Color("26282a"), 0.3)
	var metal := Look.plain(Color("9aa3a6"), 0.45, 0.6)
	var arm_end := top + Vector3(-0.12, 0.0, 0.42)
	# 腕木（柱の側面に取付け板。斜めの控えつき）
	b.boxp(metal, top + Vector3(0, 0, 0.06), Vector3(0.14, 0.18, 0.02), Look.Batch.ALL)
	b.bar(metal, top + Vector3(0, 0.02, 0.06), arm_end, 0.045)
	b.bar(metal, top + Vector3(0, -0.2, 0.06), arm_end + Vector3(0, -0.02, -0.12), 0.025)
	# 吊り金具と首振りの台
	b.boxp(metal, arm_end + Vector3(0, -0.05, 0), Vector3(0.08, 0.08, 0.08), Look.Batch.ALL)
	var aim := (Vector3(-17.5, 0.0, -6.0) - (arm_end + Vector3(0, -0.2, 0))).normalized()
	var basis := Basis.looking_at(aim, Vector3.UP)
	var body_at := arm_end + Vector3(0, -0.2, 0) + basis * Vector3(0, 0, -0.08)
	b.bar(metal, arm_end + Vector3(0, -0.08, 0), body_at + basis * Vector3(0, 0.08, 0.06), 0.035)
	b.box(white, Transform3D(basis, body_at + basis * Vector3(0, 0, 0.019)), Vector3(0.15, 0.14, 0.302), Look.Batch.ALL)
	b.box(white, Transform3D(basis, body_at + basis * Vector3(0, 0.085, -0.03)), Vector3(0.19, 0.016, 0.42), Look.Batch.ALL)
	for sign_dir: float in [-1.0, 1.0]:
		b.box(white, Transform3D(basis, body_at + basis * Vector3(sign_dir * 0.066, 0, -0.159)),
				Vector3(0.018, 0.14, 0.059), Look.Batch.ALL)
		b.box(white, Transform3D(basis, body_at + basis * Vector3(0, sign_dir * 0.060, -0.159)),
				Vector3(0.114, 0.020, 0.059), Look.Batch.ALL)
	b.box(dark, Transform3D(basis, body_at + basis * Vector3(0, 0, -0.139)), Vector3(0.115, 0.101, 0.012), Look.Batch.ALL)
	var lens_axis := basis * Basis(Vector3.RIGHT, -PI * 0.5)
	b.cyl(metal, Transform3D(lens_axis, body_at + basis * Vector3(0, 0, -0.143)), 0.037, 0.025, 16)
	b.cyl(Look.plain(Color("436683"), 0.16), Transform3D(lens_axis,
			body_at + basis * Vector3(0, 0, -0.166)), 0.027, 0.004, 16)
	# 配線：カメラの後ろから腕木に沿って、柱の中へ
	var cable := Look.plain(Color("1e2022"), 0.6)
	var back := body_at + basis * Vector3(0, -0.02, 0.17)
	b.bar(cable, back, back + Vector3(0, 0.0, -0.06), 0.012)
	b.bar(cable, back + Vector3(0, 0.0, -0.06), top + Vector3(-0.055, -0.08, 0.06), 0.012)
	b.bar(cable, top + Vector3(-0.055, -0.08, 0.06), top + Vector3(-0.055, -0.5, 0.0), 0.012)


# ---- 会社の側：ペンチで切った金網の穴（入口は無い） ----

# 門のあった所（x −3..3）を、モデルと同じ溶接金網でふさぐ。右半分は、ペンチで切った穴
static func _front_fence(root: Node3D, xf: Transform3D) -> void:
	var b := Look.Batch.new()
	b.xf = xf
	var steel := Look.plain(Color("9aa3a6"), 0.45, 0.6)
	var net := Look.Tint.new(grid_mat(), Color("aab3b5"))
	var cut := Look.plain(Color("b9c0c2"), 0.35, 0.8)
	var z := FRONT_Z
	var h := FENCE_TOP
	for x: float in [-2.95, 0.0, 2.95]:
		b.boxp(steel, Vector3(x, h * 0.5, z), Vector3(0.07, h, 0.07), Look.Batch.GROUND)
		b.solidp(Vector3(x, h * 0.5, z), Vector3(0.07, h, 0.07))
		b.boxp(Look.mat("concrete", Color("a8a59a")), Vector3(x, 0.05, z), Vector3(0.24, 0.1, 0.24), Look.Batch.GROUND)
	b.boxp(steel, Vector3(0.0, h, z), Vector3(5.97, 0.05, 0.05), Look.Batch.ALL)
	b.boxp(steel, Vector3(-1.475, 0.1, z), Vector3(2.88, 0.04, 0.04), Look.Batch.ALL)
	# 左半分：切られていない網
	b.boxp(net, Vector3(-1.475, (0.1 + h) * 0.5, z), Vector3(2.88, h - 0.1, 0.012), Look.Batch.ALL)
	b.solidp(Vector3(-1.475, h * 0.5, z), Vector3(2.9, h, 0.1))
	# 右半分：穴のまわりに残った網（上の帯と、柱ぎわの細い帯）
	b.boxp(net, Vector3(1.475, (HOLE_TOP + h) * 0.5, z), Vector3(2.88, h - HOLE_TOP, 0.012), Look.Batch.ALL)
	b.solidp(Vector3(1.475, (HOLE_TOP + h) * 0.5, z), Vector3(2.9, h - HOLE_TOP + 0.05, 0.1))
	b.boxp(net, Vector3((0.035 + HOLE.x) * 0.5, (0.1 + HOLE_TOP) * 0.5, z), Vector3(HOLE.x - 0.035, HOLE_TOP - 0.1, 0.012), Look.Batch.ALL)
	b.solidp(Vector3((0.035 + HOLE.x) * 0.5, HOLE_TOP * 0.5, z), Vector3(HOLE.x - 0.035, HOLE_TOP, 0.1))
	# 切り口：針金の端が、穴の縁から短く飛び出す（横の針金 0.2m ごと、縦の針金 0.05m ごと）
	var y := 0.2
	while y < HOLE_TOP - 0.05:
		b.bar(cut, Vector3(HOLE.x, y, z), Vector3(HOLE.x + 0.035 + fmod(y * 7.3, 0.03), y - 0.01, z + 0.006), 0.006)
		y += 0.2
	var cx := HOLE.x + 0.05
	while cx < HOLE.y - 0.02:
		b.bar(cut, Vector3(cx, HOLE_TOP, z), Vector3(cx + 0.006, HOLE_TOP - 0.03 - fmod(cx * 5.1, 0.03), z + 0.008 * (fmod(cx * 20.0, 2.0) - 1.0)), 0.006)
		cx += 0.05
	for height: float in [0.28, 0.83, 1.37, 1.84]:
		# めくった網の端と、動かない柱を金具でつなぐ。
		b.boxp(steel, Vector3(HOLE.y + 0.035, height, z), Vector3(0.15, 0.056, 0.045), Look.Batch.ALL)
	b.build(root, "DumpFrontFence")
	# めくる網（右端の柱ぎわを軸に、外へ開く。先は反り返る）
	var hinge := Node3D.new()
	hinge.name = "HoleFlap"
	hinge.set_meta("base", xf * Transform3D(Basis.IDENTITY, Vector3(HOLE.y, 0.0, z)))
	root.add_child(hinge)
	var w := HOLE.y - HOLE.x
	var fb := Look.Batch.new()
	_flap_part(fb, steel, cut, -w + FLAP_TIP, false)
	fb.build(hinge, "Mesh")
	var tip := Node3D.new()
	tip.name = "Tip"
	tip.position = Vector3(-w + FLAP_TIP, 0.0, 0.0)
	tip.set_meta("base", Transform3D(Basis.IDENTITY, tip.position))
	hinge.add_child(tip)
	var tb := Look.Batch.new()
	_flap_part(tb, steel, cut, -FLAP_TIP, true)
	tb.build(tip, "Mesh")
	# 閉じている間：網を戻して、針金で留めてある（ねじった針金の輪）
	var ties := Look.Batch.new()
	ties.xf = xf
	var tie := Look.plain(Color("c9cfd1"), 0.35, 0.8)
	for p: Vector3 in [Vector3(HOLE.x, 0.45, z), Vector3(HOLE.x, 1.05, z), Vector3(HOLE.x, 1.6, z), Vector3(0.9, HOLE_TOP, z), Vector3(1.9, HOLE_TOP, z)]:
		var along := Vector3(0, 0.03, 0) if p.y < HOLE_TOP - 0.01 else Vector3(0.03, 0, 0)
		var across := Vector3(0.04, 0, 0) if p.y < HOLE_TOP - 0.01 else Vector3(0, 0.04, 0)
		ties.bar(tie, p - across + Vector3(0, 0, 0.012), p + across + Vector3(0, 0, 0.012), 0.008)
		ties.bar(tie, p - across + along + Vector3(0, 0, -0.012), p + across + along + Vector3(0, 0, -0.012), 0.008)
		ties.bar(tie, p + across + Vector3(0, 0, 0.012), p + across + along * 1.6 + Vector3(0.01, 0.01, 0.03), 0.008)
	ties.build(root, "HoleTies")
	# 開いている間：外の地面に、ペンチと、切り落とした針金のくず
	var lay := Look.Batch.new()
	lay.xf = xf
	_pliers(lay, Transform3D(Basis(Vector3.UP, 0.7), Vector3(0.85, 0.02, 12.75)))
	for k in 5:
		var p := Vector3(0.4 + k * 0.33, 0.012, 12.35 + fmod(k * 0.37, 0.5))
		lay.bar(cut, p, p + Vector3(0.06 + k * 0.012, 0.0, 0.03 - k * 0.015), 0.006)
	lay.build(root, "HolePliers")
	set_hole(root, 0.0)


# めくる網の一枚（x0..x0+幅、高さは穴の下から上まで）。tip：先の反り返る部分（自由な縁に切り口を付ける）
static func _flap_part(b: Look.Batch, steel: Look.Tint, cut: Look.Tint, x0: float, tip: bool) -> void:
	var w := FLAP_TIP if tip else (HOLE.y - HOLE.x) - FLAP_TIP
	var y0 := 0.1
	var y1 := HOLE_TOP - 0.012
	var bow := 0.055 if tip else 0.025
	var columns := roundi(w / 0.05)
	var mid_y := (y0 + y1) * 0.5
	for column in columns + 1:
		var t := float(column) / columns
		var x := x0 + w * t
		var z := sin(t * PI) * bow
		var end := Vector3(x, y1 + 0.018 + fmod(absf(x) * 5.1, 0.024), z - 0.009)
		b.bar(steel, Vector3(x, y0, z), Vector3(x, mid_y, z * 1.6), 0.008, Look.Batch.ALL)
		b.bar(steel, Vector3(x, mid_y, z * 1.6), Vector3(x, y1, z), 0.008, Look.Batch.ALL)
		b.bar(cut, Vector3(x, y1, z), end, 0.007, Look.Batch.ALL)
	for row in 10:
		var y := y0 + row * 0.2
		var prev := Vector3(x0 - (0.028 if tip else 0.0), y, -0.006 if tip else 0.0)
		for segment in range(1, 5):
			var t := segment / 4.0
			var lift := 1.0 - absf(y - mid_y) / (mid_y - y0)
			var z := sin(t * PI) * bow * lerpf(1.0, 1.6, lift)
			var next := Vector3(x0 + w * t, y, z)
			b.bar(cut, prev, next, 0.008, Look.Batch.ALL)
			prev = next


# ペンチ（赤い握りの、大きめの針金切り）。at の +Z が握りの向き
static func _pliers(b: Look.Batch, at: Transform3D) -> void:
	var steel := Look.plain(Color("6a7074"), 0.4, 0.8)
	var red := Look.plain(Color("c8352b"), 0.5)
	for s: float in [-1.0, 1.0]:
		b.box(steel, at * Transform3D(Basis(Vector3.UP, s * 0.05), Vector3(s * 0.012, 0.0, -0.06)), Vector3(0.016, 0.014, 0.1), Look.Batch.ALL)
		b.box(steel, at * Transform3D(Basis(Vector3.UP, s * 0.16), Vector3(s * 0.03, 0.0, 0.05)), Vector3(0.012, 0.012, 0.12), Look.Batch.ALL)
		b.box(red, at * Transform3D(Basis(Vector3.UP, s * 0.16), Vector3(s * 0.05, 0.0, 0.16)), Vector3(0.024, 0.02, 0.15), Look.Batch.ALL)
	b.cyl(steel, at * Transform3D(Basis.IDENTITY, Vector3(0, -0.01, -0.01)), 0.016, 0.02, 8)


# 穴の開き（0..1）。0：網を戻して針金で留めてある。1：網をめくって外へ開き、ペンチが転がっている
static func set_hole(root: Node3D, open: float) -> void:
	var hinge := root.get_node_or_null("HoleFlap") as Node3D
	if hinge:
		hinge.transform = (hinge.get_meta("base") as Transform3D) * Transform3D(Basis(Vector3.UP, FLAP_OPEN * open), Vector3.ZERO)
		var tip := hinge.get_node_or_null("Tip") as Node3D
		if tip:
			tip.transform = (tip.get_meta("base") as Transform3D) * Transform3D(Basis(Vector3.UP, -0.55 * open), Vector3.ZERO)
	var ties := root.get_node_or_null("HoleTies") as Node3D
	if ties:
		ties.visible = open < 0.05
	var pliers := root.get_node_or_null("HolePliers") as Node3D
	if pliers:
		pliers.visible = open >= 0.05


# ---- 札（文字なし。板と色の帯と絵記号） ----


# 会社の側の金網の札：進入禁止の絵（穴の左の、切られていない網に、針金で四隅を留める）
static func _front_notice(b: Look.Batch, root: Node3D, xf: Transform3D) -> void:
	var p := Vector3(-1.5, 1.35, FRONT_Z + 0.022)
	b.boxp(Look.plain(Color("f4f2ea"), 0.6), p, Vector3(0.5, 0.5, 0.012), Look.Batch.ALL)
	b.boxp(Look.plain(GREEN, 0.6), p + Vector3(0, 0.2, 0.007), Vector3(0.5, 0.1, 0.004), Look.Batch.ALL)
	for cx: float in [-0.22, 0.22]:
		for cy: float in [-0.22, 0.22]:
			b.bar(Look.plain(Color("c9cfd1"), 0.35, 0.8), p + Vector3(cx, cy, 0.008), p + Vector3(cx, cy, -0.03), 0.006)
	Look.picto(root, xf * Transform3D(Basis.IDENTITY, p + Vector3(0, -0.04, 0.0068)), "no_entry", Vector2(0.32, 0.32))


# 金網フェンスの網（ひし形。遠くでも透けて消えない）
static func net_mat() -> ShaderMaterial:
	if _net_mat == null:
		_net_mat = Look.chain_link(Vector2(0.06, 0.06), 0.0055, true)
	return _net_mat


# 溶接金網（縦長の格子。ヤードのモデルの金網に合わせる）
static func grid_mat() -> ShaderMaterial:
	return Look.chain_link(Vector2(0.05, 0.2), 0.005, false)


# ブラウン管テレビ（原点は底のまん中、＋Z が画面の側）。事務所に置く1台も、同じ作り（features/opening_movie.gd）。
# 画面のガラスは、高さ 0.33 を中心に 0.46 x 0.34（4:3）。ticket：粗大ごみの処理券を貼るか
const CRT_GLASS_Z := 0.200


static func crt_tv(b: Look.Batch, tv: Transform3D, ticket: bool) -> void:
	var dark := Look.plain(Color("3a3d40"), 0.5)
	var cabinet := Look.mat("wood", Color("6b5a48"))
	var bezel := Look.plain(Color("ada89a"), 0.58)
	# 古い木目調キャビネットは角を落とし、画面より奥に厚いブラウン管を持たせる。
	var profile := [Vector2(-0.3, 0.0), Vector2(0.3, 0.0), Vector2(0.32, 0.035), Vector2(0.32, 0.52),
			Vector2(0.28, 0.56), Vector2(-0.28, 0.56), Vector2(-0.32, 0.52), Vector2(-0.32, 0.035)]
	b.extrude(cabinet, tv * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.05)), profile, 0.34)
	b.solid(tv * Transform3D(Basis.IDENTITY, Vector3(0, 0.28, 0)), Vector3(0.64, 0.56, 0.44))
	b.solid(tv * Transform3D(Basis.IDENTITY, Vector3(0, 0.27, -0.33)), Vector3(0.44, 0.38, 0.24))
	b.box(dark, tv * Transform3D(Basis.IDENTITY, Vector3(0, 0.27, -0.33)), Vector3(0.44, 0.38, 0.24), Look.Batch.ALL)
	var mouth := [Vector2(-0.238, 0.144), Vector2(0.238, 0.144), Vector2(0.253, 0.156), Vector2(0.253, 0.504),
			Vector2(0.238, 0.516), Vector2(-0.238, 0.516), Vector2(-0.253, 0.504), Vector2(-0.253, 0.156)]
	var rim: Array[Vector3] = []
	var tube: Array[Vector3] = []
	var face: Array[Vector3] = []
	var view := b.xf * tv
	for p: Vector2 in mouth:
		rim.append(view * Vector3(p.x, p.y, 0.244))
		p = p.move_toward(Vector2(0, 0.33), 0.012)
		tube.append(view * Vector3(p.x, p.y, 0.171))
		p = p.move_toward(Vector2(0, 0.33), 0.033)
		face.append(view * Vector3(p.x, p.y, CRT_GLASS_Z - 0.004))
	var forward := view.basis.z
	var glass := Look.plain(Color("263735"), 0.15)
	for i in profile.size():
		var j := (i + 1) % profile.size()
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[j]
		var pos := view * Vector3(p.x, p.y, 0.244)
		var next := view * Vector3(q.x, q.y, 0.244)
		b.poly_out(cabinet, [view * Vector3(p.x, p.y, 0.12), view * Vector3(q.x, q.y, 0.12),
				next, pos], view.basis * Vector3(q.y - p.y, p.x - q.x, 0))
		b.poly_out(bezel, [pos, next, rim[j], rim[i]], forward)
		b.poly_out(dark, [rim[i], rim[j], tube[j], tube[i]], forward)
		b.poly_out(glass, [tube[i], tube[j], face[j], face[i]], forward)
	b.poly_out(glass, face, forward)
	# 選局つまみとスピーカー。
	for k in 5:
		b.box(dark, tv * Transform3D(Basis.IDENTITY, Vector3(0.281, 0.23 + k * 0.034, 0.243)), Vector3(0.032, 0.01, 0.005), Look.Batch.ALL)
	b.cyl(dark, tv * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.282, 0.445, 0.243)), 0.027, 0.024, 10, -1.0, true, true)
	for k in 3:
		b.box(dark, tv * Transform3D(Basis.IDENTITY, Vector3(-0.16 + k * 0.08, 0.09, 0.245)), Vector3(0.05, 0.03, 0.013), Look.Batch.ALL)
	# 室内アンテナ（V字の2本の棒）
	var ant := tv * Vector3(0.05, 0.57, -0.05)
	b.box(dark, tv * Transform3D(Basis.IDENTITY, Vector3(0.05, 0.585, -0.05)), Vector3(0.12, 0.03, 0.08), Look.Batch.ALL)
	for s: float in [-1.0, 1.0]:
		b.bar(Look.plain(Color("c8ccce"), 0.3, 0.8), ant, tv * Vector3(0.05 + s * 0.28, 0.98, -0.12), 0.012)
	if ticket:
		_ticket(b, tv * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-0.17, 0.562, 0.08)))


# 粗大ごみ処理券（黄色い紙。at の +Z が表）。文字は書かず、赤い帯だけ
static func _ticket(b: Look.Batch, at: Transform3D) -> void:
	b.box(Look.plain(TICKET, 0.8), at, Vector3(0.16, 0.1, 0.004), Look.Batch.ALL)
	b.box(Look.plain(TICKET_RED, 0.8), at * Transform3D(Basis.IDENTITY, Vector3(0, 0.032, 0.0025)), Vector3(0.16, 0.026, 0.001), Look.Batch.ALL)


# ---- 門の鎖 ----

# 鎖：a から b まで、向きを交互に変えた輪を並べる
static func _chain(b: Look.Batch, m: Look.Tint, a: Vector3, c: Vector3, k_size := 1.0) -> void:
	var d := c - a
	var n := maxi(int(d.length() / (0.055 * k_size)), 1)
	var fwd := d.normalized()
	var side := fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT).normalized()
	for k in n:
		var p := a + d * ((k + 0.5) / n)
		var up := fwd.cross(side) if k % 2 == 0 else side
		b.box(m, Transform3D(Basis(up.cross(fwd).normalized(), up.normalized(), fwd), p), Vector3(0.012, 0.035, 0.06) * k_size, Look.Batch.ALL)


static func _padlock(b: Look.Batch, p: Vector3, yaw: float, k := 1.0) -> void:
	var at := Transform3D(Basis(Vector3.UP, yaw), p)
	b.box(Look.plain(Color("c9a04a"), 0.35, 0.8), at, Vector3(0.08, 0.075, 0.03) * k, Look.Batch.ALL)
	b.box(Look.plain(Color("9aa0a2"), 0.3, 0.8), at * Transform3D(Basis.IDENTITY, Vector3(0, 0.06 * k, 0)), Vector3(0.06, 0.05, 0.012) * k, Look.Batch.ALL)


# ---- 拾ってきた廃材に、処理券を貼ったままにする ----
# 物の見た目のうち、正面（+Z）を向いた面の、右上寄りの点を探して貼る（頂点を見るだけなので軽い）
static func sticker_on(prop: Node3D, visual: Node3D) -> void:
	if String(prop.get("kind")) == "carton":
		return              # 段ボール箱は会社の段ボール置き場の物（ゴミ捨て場から拾った物ではない）
	var best := Vector3.ZERO
	var best_n := Vector3.ZERO
	var best_score := -INF
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var pts: Array = []
	var stack: Array = [[visual, visual.transform]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var node: Node = it[0]
		var t: Transform3D = it[1]
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mesh: Mesh = (node as MeshInstance3D).mesh
			for s in mesh.get_surface_count():
				var arr: Array = mesh.surface_get_arrays(s)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				if ns.size() != vs.size():
					continue
				var step := maxi(vs.size() / 1500, 1)
				for i in range(0, vs.size(), step):
					var v := t * vs[i]
					lo = lo.min(v)
					hi = hi.max(v)
					pts.append([v, (t.basis * ns[i]).normalized()])
		for c in node.get_children():
			if c is Node3D:
				stack.push_back([c, t * (c as Node3D).transform])
	if pts.is_empty():
		return
	var size := hi - lo
	var aim := Vector2(lo.x + size.x * 0.68, lo.y + size.y * 0.66)
	for pn: Array in pts:
		var v: Vector3 = pn[0]
		var n: Vector3 = pn[1]
		if n.z < 0.82:
			continue
		var score := (v.z - hi.z) * 2.0 - Vector2(v.x, v.y).distance_to(aim) / maxf(size.length(), 0.01)
		if score > best_score:
			best_score = score
			best = v
			best_n = n
	# 制作資料から作り直した物は、鍵穴や取っ手を隠さない位置をモデルに指定できる。
	# マーカーの +Z が貼る面の外向き。通常の廃材はこれまでどおり自動配置する。
	var anchor := visual.find_child("DisposalTicketAnchor", true, false) as Node3D
	if anchor != null:
		var authored := anchor.transform
		var parent := anchor.get_parent() as Node3D
		while parent != prop:
			authored = parent.transform * authored
			parent = parent.get_parent() as Node3D
		best = authored.origin
		best_n = authored.basis.z.normalized()
		best_score = 0.0
	if best_score == -INF:
		return
	var side := Vector3.UP.cross(best_n).normalized()
	if side.length() < 0.5:
		side = Vector3.RIGHT
	var up := best_n.cross(side).normalized()
	var at := Transform3D(Basis(side, up, best_n).rotated(best_n, -0.12), best + best_n * 0.004)
	var b := Look.Batch.new()
	b.box(Look.plain(TICKET, 0.8), Transform3D(Basis.IDENTITY, Vector3.ZERO), Vector3(0.13, 0.085, 0.003), Look.Batch.ALL)
	b.box(Look.plain(TICKET_RED, 0.8), Transform3D(Basis.IDENTITY, Vector3(0, 0.028, 0.002)), Vector3(0.13, 0.022, 0.001), Look.Batch.ALL)
	b.no_shadow = true
	# 見た目（visual）の子にして、物が消える時はいっしょに消える。visual の縮尺は打ち消す
	var node := b.build(visual, "Ticket")
	node.transform = visual.transform.affine_inverse() * at
