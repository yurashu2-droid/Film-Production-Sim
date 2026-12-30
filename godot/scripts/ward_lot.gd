extends RefCounted
## 敷地を「区の土地」と「映画制作班の土地」に分ける（西半分が区、東半分が班）。
##   ・区の土地：粗大ごみ置き場（dump_dressing.gd）と、清掃事務所の車庫（フォークリフト・資材。production_office.gd の北西）
##   ・境のフェンス（区の緑の網）：北の塀から南の塀まで。ヤードの金網の穴の前だけ板が外れて倒れていて、班はそこから勝手に入る
##     （ヤードの本当の入口は南の区道の側。会社の側には入口が無く、金網をペンチで切った穴がある。dump_dressing.gd）
##   ・南の区道：塀の外に通りを通し、区の入口（引き戸の門）とゴミ集積所を面させる。住民もゴミ収集車も来る場所に見せる
##   ・文字の看板は置かない。札は板と色の帯と絵記号（Look.picto）だけ
##   ・ゴミ収集車：区の入口の内側に停めてある
## 遊びの道のり（廃材の置き場所・軽トラまで）は変えない。破れ目は大きな物を運べる幅にしてある
const Look := preload("res://scripts/production_look.gd")
const Dump := preload("res://scripts/dump_dressing.gd")
const Parts := preload("res://scripts/map_parts.gd")

const FENCE_X := 62.85                  # 境のフェンス（この西が区の土地）
const FENCE_Z := Vector2(-14.2, 36.25)  # 北の塀から南の塀まで
const GAP_Z := Vector2(7.0, 21.0)       # 破れ目（廃材置き場の金網の穴の前から、段ボール置き場の西まで。物を並べて詰める場所を空けておく）
const GATE_X := Vector2(39.6, 44.2)     # 南の塀に開けた区の入口
const WALL_Z := 36.4                    # 南の塀
const STREET_Z := Vector2(36.55, 44.5)  # 区道（車道）。その南に歩道
const STREET_X := Vector2(31.6, 73.6)   # 西の高い塀から、今の道まで
const GREEN := Color("2f7d4f")
const WARD := "みどり区"


static func build(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "WardLot"
	parent.add_child(root)
	var b := Look.Batch.new()
	_fence(b, root)
	Parts.place(root, "mon_ku", Vector3((GATE_X.x + GATE_X.y) * 0.5, 0, WALL_Z))          # 区の入口（引き戸の門。閉まっている。南向き）
	Parts.place(root, "ku_shuushuusha", Vector3(47.9, 0, 33.45), -PI * 0.5)              # 収集車。頭が西、口のある後ろが会社の側
	_street_solids(b)
	b.build(root, "WardLot")
	var street := Look.Batch.new()
	street.no_shadow = true
	_street(street)
	street.build(root, "WardStreet")
	# 通りのゴミ集積所（区の入口の西、塀の外）と、通りの西の行き止まり
	Parts.place(root, "shuuseki_a", Vector3(35.6, 0, WALL_Z + 0.95))
	Parts.place(root, "yukidomari", Vector3(32.75, 0, 41.05), PI * 0.5)
	for k in 3:
		Parts.place(root, ["hei_a", "hei_c", "hei_b"][k], Vector3(STREET_X.x - 0.1, 0, STREET_Z.x + 1.5 + k * 3.02), PI * 0.5, false).scale.x = 3.02 / 4.0
	Parts.lamp(root, Vector3(42.0, 2.6, 37.2), 6.0, 0.9)          # 門柱の灯り
	return root


# ---- 境のフェンス ----

static func _fence(b: Look.Batch, root: Node3D) -> void:
	var post := Look.plain(Color("3f6b4a"), 0.5, 0.4)
	var mesh := Look.Tint.new(Dump.net_mat(), Color("4f8a5f"))
	var h := 1.8
	var step := 2.0
	var z := FENCE_Z.x
	while z < FENCE_Z.y - 0.05:
		var z2 := minf(z + step, FENCE_Z.y)
		var open := z2 > GAP_Z.x and z < GAP_Z.y
		var mid := (z + z2) * 0.5
		if not open:
			# 網の板（両面に網目）と上下の枠。当たり判定は板ごとの薄い箱
			b.boxp(mesh, Vector3(FENCE_X, h * 0.5 + 0.05, mid), Vector3(0.02, h - 0.1, z2 - z - 0.06), Look.Batch.ALL)
			for y: float in [0.06, h]:
				b.boxp(post, Vector3(FENCE_X, y, mid), Vector3(0.05, 0.05, z2 - z), Look.Batch.ALL)
			b.solidp(Vector3(FENCE_X, h * 0.5, mid), Vector3(0.12, h, z2 - z))
		if z <= GAP_Z.x or z >= GAP_Z.y:
			b.boxp(post, Vector3(FENCE_X, h * 0.5 + 0.05, z), Vector3(0.07, h + 0.1, 0.07), Look.Batch.GROUND)
		b.boxp(Look.mat("concrete", Color("a8a59a")), Vector3(FENCE_X, 0.08, z), Vector3(0.3, 0.16, 0.3), Look.Batch.GROUND)
		z = z2
	# 破れ目：網の板が2枚、倒れている（1枚は斜めに立てかけて）。切れた針金
	var lying := Transform3D(Basis(Vector3.BACK, PI * 0.5 - 0.06) * Basis(Vector3.UP, 0.12), Vector3(FENCE_X - 0.9, 0.052, GAP_Z.x + 4.2))
	b.box(mesh, lying, Vector3(0.02, 1.7, 1.94), Look.Batch.ALL)
	b.solid(lying, Vector3(0.05, 1.7, 1.94))
	b.box(post, lying * Transform3D(Basis.IDENTITY, Vector3(0, 0.85, 0)), Vector3(0.05, 0.05, 1.94), Look.Batch.ALL)
	b.box(post, lying * Transform3D(Basis.IDENTITY, Vector3(0, -0.85, 0)), Vector3(0.045, 0.045, 1.94), Look.Batch.ALL)
	var lean := Transform3D(Basis(Vector3.BACK, 0.55), Vector3(FENCE_X - 0.55, 0.78, GAP_Z.y - 1.3))
	b.box(mesh, lean, Vector3(0.02, 1.7, 1.94), Look.Batch.ALL)
	b.solid(lean, Vector3(0.05, 1.7, 1.94))
	b.box(post, lean * Transform3D(Basis.IDENTITY, Vector3(0, 0.85, 0)), Vector3(0.05, 0.05, 1.94), Look.Batch.ALL)
	for zz: float in [GAP_Z.x, GAP_Z.y]:
		for k in 3:
			var y := 0.4 + k * 0.5
			b.bar(Look.plain(Color("8d9396"), 0.4, 0.7), Vector3(FENCE_X, y, zz), Vector3(FENCE_X + 0.05, y - 0.15, zz + (0.25 if zz < 12.0 else -0.25)), 0.012)
	# 区の札（班の側＝東へ向けて）。白地に緑の帯と、進入禁止の絵
	for zz: float in [-6.0, 4.0, 27.0]:
		_plate(b, root, Vector3(FENCE_X + 0.03, 1.2, zz))


# 区の札（白地に緑の帯、進入禁止の絵）。東（班の側）を向く。針金で網に留める
static func _plate(b: Look.Batch, root: Node3D, p: Vector3) -> void:
	var face := Basis(Vector3.UP, PI * 0.5)
	b.box(Look.plain(Color("f4f2ea"), 0.6), Transform3D(face, p), Vector3(0.62, 0.42, 0.012), Look.Batch.ALL)
	b.box(Look.plain(GREEN, 0.6), Transform3D(face, p + Vector3(0.008, 0.15, 0)), Vector3(0.62, 0.12, 0.006), Look.Batch.ALL)
	for dz: float in [-0.27, 0.27]:
		for dy: float in [-0.17, 0.17]:
			b.bar(Look.plain(Color("c9cfd1"), 0.35, 0.8), p + Vector3(0.008, dy, dz), p + Vector3(-0.03, dy, dz), 0.006)
	Look.picto(root, Transform3D(face, p + Vector3(0.0068, -0.05, 0)), "no_entry", Vector2(0.26, 0.26))


# ---- 南の区道（車道と歩道、白線、止まれ） ----

static func _street(b: Look.Batch) -> void:
	b.quad_up(Look.mat("asphalt", Color("4a4e50")), STREET_X.x, STREET_X.y, STREET_Z.x, STREET_Z.y, 0.008)
	var paving := Look.mat("paving", Color("aca698"))
	b.quad_up(paving, STREET_X.x, STREET_X.y - 0.9, STREET_Z.y, STREET_Z.y + 1.1, 0.12)
	b.boxp(Look.mat("concrete", Color("d6d1c4")), Vector3((STREET_X.x + STREET_X.y - 0.9) * 0.5, 0.06, STREET_Z.y), Vector3(STREET_X.y - 0.9 - STREET_X.x, 0.12, 0.12), Look.Batch.GROUND)
	var white := Look.mat("paint", Color("ece6d2"))
	b.strip(white, Vector3(STREET_X.x, 0, STREET_Z.x + 0.35), Vector3(STREET_X.y - 1.2, 0, STREET_Z.x + 0.35), 0.12, 0.016)
	b.strip(white, Vector3(STREET_X.x, 0, STREET_Z.y - 0.3), Vector3(STREET_X.y - 1.2, 0, STREET_Z.y - 0.3), 0.12, 0.016)
	# 今の道へ出る手前の、止まれの線
	b.strip(white, Vector3(STREET_X.y - 1.6, 0, STREET_Z.x + 0.4), Vector3(STREET_X.y - 1.6, 0, STREET_Z.y - 0.35), 0.4, 0.017)


# 歩けない場所に落ちないよう、床と、通りの南と西の見えない壁。今の道（x 73.5 から東）の床とは重ねず、高さも道の床にそろえる。
# 当たり判定は、フェンスなどと同じ体（WardLot）に入れている。別の体に分けてもよい
# （体の数・作る順が変わっても、荷台のロープの確認 carton_rope_test.gd の結果は変わらない）
static func _street_solids(b: Look.Batch) -> void:
	# 歩道の上面 y=0.12 に合わせる。道路の床の上へ薄く重ねる。
	b.solidp(Vector3((STREET_X.x + STREET_X.y - 0.9) * 0.5, 0.055, STREET_Z.y + 0.55), Vector3(STREET_X.y - 0.9 - STREET_X.x, 0.13, 1.1))
	var x1 := 73.45
	b.solidp(Vector3((STREET_X.x + x1) * 0.5, -0.21, (STREET_Z.x + STREET_Z.y + 1.1) * 0.5), Vector3(x1 - STREET_X.x, 0.4, STREET_Z.y + 1.1 - STREET_Z.x))
	b.solidp(Vector3((STREET_X.x + 72.75) * 0.5, 1.5, STREET_Z.y + 1.2), Vector3(72.75 - STREET_X.x, 3.0, 0.2))
	b.solidp(Vector3(STREET_X.x - 0.1, 1.5, (STREET_Z.x + STREET_Z.y) * 0.5), Vector3(0.2, 3.0, STREET_Z.y - STREET_Z.x + 1.2))
