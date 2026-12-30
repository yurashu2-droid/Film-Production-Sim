extends Node3D
## 役の衣装：役に入った人（と等身大パネル・雇った役者）が身につける、手作りのかぶり物・胸の飾り。features/stand_ins.gd が使う。
##   ・形は assets/production/role_wear/*.glb（台所用品・紙・布で作った、にせ物の衣装。Blender で作った。作り方は SOURCE.md）。
##     頭の半径 0.15m の見本の頭に合わせて作ってあり、ここで、キャラごとの頭の太さ・傾きに合わせて形を伸ばす（FIT）
##   ・頭の骨・体の骨に付けるので、首をかしげる・しゃがむ・跳ぶにもそのままついて行く
##   ・自前の帽子があるキャラは、かぶり物の間だけ、それを脱ぐ（FIT の cut）。帽子の上に帽子が浮かない
##   ・「yure_」で始まる部品（房・ひも・髪・触角）は、体の動きに遅れて揺れる。帽子そのものも、少し遅れて傾く
##   ・かぶる時は、上から落ちてつぶれて戻る。脱ぐ時は、ぽんと跳ねて消える
## 何を着るかは、台本の番号と役（COSTUMES。production_flow.gd の JOBS と同じ並び）
const DIR := "res://assets/production/role_wear/"
const BodyTable := preload("res://scripts/role_wear_body.gd")
const HEAD_R := 0.15                    # 見本の頭の半径・高さ（m）
const UNIT := 1.0 / 0.62                # モデルの寸法 ÷ m（cast_visual.gd の SCALE の逆）
const RED := Color("c8312b")
const BLACK := Color("2a2a31")

# 台本ごとの衣装。役 A・B・（C・D）の順。書き方：物の名前を空白で区切る。necktie・necktie_red・necktie_black は布の帯で作る
const COSTUMES := [
	["tiara", "knight"],                                    # 0 月下の城と大爆発
	["crown", "knight"],                                    # 1 わが城と大爆発
	["tiara", "crown"],                                     # 2 月が主役の夜の城
	["helmet", "zukin"],                                    # 3 怪獣、段ボールの街に現る
	["wig corsage", "helmet"],                              # 4 お嬢様の大怪獣
	["helmet", "zukin"],                                    # 5 怪獣・完全版
	["knit", "helmet"],                                     # 6 怪獣ドラマ 第1話
	["tophat necktie_red", "card necktie", "headset card", "cap card"],      # 7 わが社の紹介動画（社長・社員×3）
	["straw", "fedora"],                                    # 8 旅する二人
	["fedora", "helmet"],                                   # 9 転がる大岩・予告編
	["knit furoshiki", "hunting"],                          # 10 空き巣にご用心
	["cap", "antenna"],                                     # 11 月夜の自転車
	["sailor", "straw"],                                    # 12 沈まない船の舳先で
	["shades necktie_black", "headset necktie_black"],      # 13 弾をよける男
	["hachimaki", "cap whistle"],                           # 14 階段を駆け上がれ
	["towel", "naruto"],                                    # 15 カップ麺の3分
	["wig", "shades"],                                      # 16 髪がなびく車のCM
	["nejiri", "party"],                                    # 17 商店街の福引き
	["bowtie corsage", "veil", "party", "party corsage"],   # 18 結婚式（新郎・新婦・友人×2）
	["headset card", "helmet"],                             # 19 心霊スポット生中継
	["chonmage", "amigasa"],                                # 20 夕暮れの決闘
	["cowboy star", "cowboy"],                              # 21 荒野の早撃ち
	["toque", "sankaku"],                                   # 22 きょうのお料理
	["hunting necktie", "knit"],                            # 23 取調室から屋上へ
	["bandana", "knight", "bandage", "bandage"],            # 24 ゾンビの街（A・B・ゾンビ×2）
	["gakusei", "cap whistle"],                             # 25 夕日に向かって走れ
	["antenna panel", "headset panel"],                     # 26 宇宙船、発進せよ
	["ninja", "amigasa"],                                   # 27 忍者屋敷
	["helmet", "zukin"],                                    # 28 隕石が落ちてくる
	["shades bowtie", "helmet"],                            # 29 ハリウッド監督の新作
	["bandana", "helmet"],                                  # 30 屋上の逃走
	["shades star", "party"],                               # 31 ミュージックビデオ（歌手・ダンサー）
	["nejiri", "shades necktie_red"],                       # 32 燃えよ出前（出前持ち・食い逃げ）
]
const NO_NAME := "kabuto"               # 表に無い役：新聞紙のかぶと

# 頭への合わせ方（キャラごと。モデルの寸法）。bone 付ける骨、at 帽子のふちのまん中、up 帽子の上の向き、a 横・b 前後の半径、c 縦（見本の 0.15 が、この長さになる）、dome ふちの面から頭のてっぺんまで。
# cut 自前の帽子（と、てっぺんの巻き毛）の三角形（始まり, 数）、hair 髪も全部、tris モデルの三角形の数（変わっていたら、脱がすのをやめる）
const FIT := {
	"M02": {"bone": "BODY", "at": Vector3(0, 2.10, 0.13), "up": Vector3(0, 1, -0.10), "a": 0.49, "b": 0.40, "c": 0.41, "dome": 0.142, "cut": [[17044, 932]], "tris": 17976},
	"04": {"bone": "FACE", "at": Vector3(-0.195, 2.465, 0), "up": Vector3(-0.42, 0.90, 0), "a": 0.235, "b": 0.20, "c": 0.21, "dome": 0.136, "cut": [[7836, 1144]], "tris": 16916},
	"09": {"bone": "FACE", "at": Vector3(-0.03, 3.235, -0.05), "up": Vector3(0.09, 1, -0.03), "a": 0.44, "b": 0.42, "c": 0.38, "dome": 0.03, "cut": [], "tris": 0},
	"03": {"bone": "FACE", "at": Vector3(-0.025, 2.40, 0.01), "up": Vector3(-0.42, 0.90, 0), "a": 0.285, "b": 0.195, "c": 0.23, "dome": 0.03, "cut": [[0, 1384]], "tris": 16138},
	"01": {"bone": "FACE", "at": Vector3(0, 2.50, -0.05), "up": Vector3(0, 0.993, -0.12), "a": 0.50, "b": 0.50, "c": 0.43, "dome": 0.3, "cut": [[6322, 408]], "hair": [[2518, 4212]], "tris": 16694},
	"02": {"bone": "FACE", "at": Vector3(0, 2.13, -0.02), "up": Vector3(0, 0.99, -0.12), "a": 0.39, "b": 0.365, "c": 0.34, "dome": 0.11, "cut": [[7664, 1870]], "tris": 14888},
	"02H": {"bone": "FACE", "at": Vector3(0, 3.14, 0.0), "up": Vector3(0, 0.99, -0.12), "a": 0.225, "b": 0.255, "c": 0.23, "dome": 0.13, "cut": [[6870, 2132]], "tris": 17984},
	"01H": {"bone": "FACE", "at": Vector3(0, 3.055, -0.045), "up": Vector3(0, 0.99, -0.12), "a": 0.238, "b": 0.255, "c": 0.23, "dome": 0.165, "cut": [[20148, 408]], "hair": [[15936, 4620]], "tris": 21686},
	"09H": {"bone": "FACE", "at": Vector3(0, 3.215, -0.03), "up": Vector3(0.05, 1, -0.03), "a": 0.20, "b": 0.19, "c": 0.19, "dome": 0.015, "cut": [[1970, 264]], "tris": 15394, "keep": ["shades", "headset", "nejiri", "hachimaki"]},
	"M02H": {"bone": "HEAD", "at": Vector3(0, 2.692, -0.505), "up": Vector3(0, 1, 0.07), "a": 0.205, "b": 0.18, "c": 0.19, "dome": 0.012, "cut": [[10433, 696]], "tris": 19815, "keep": ["shades", "headset", "nejiri", "hachimaki"]},
	"03H": {"bone": "FACE", "at": Vector3(-0.064, 3.379, 0.04), "up": Vector3(-0.509, 0.861, 0), "a": 0.285, "b": 0.195, "c": 0.253, "dome": 0.033, "cut": [[0, 1384]], "tris": 14360},
	"04H": {"bone": "FACE", "at": Vector3(-0.181, 3.666, 0.05), "up": Vector3(-0.356, 0.927, 0), "a": 0.219, "b": 0.187, "c": 0.196, "dome": 0.127, "cut": [[1332, 1144]], "tris": 19668},
	"06H": {"bone": "FACE", "at": Vector3(0, 3.528, 0.10), "up": Vector3(0, 0.99, -0.06), "a": 0.315, "b": 0.29, "c": 0.26, "dome": 0.198, "cut": [[0, 1128]], "hair": [[6088, 1520]], "tris": 21128},
	"06": {"bone": "FACE", "at": Vector3(0, 3.13, 0), "up": Vector3(0, 0.99, -0.06), "a": 0.50, "b": 0.44, "c": 0.43, "dome": 0.33, "cut": [[0, 1572]], "tris": 21664},
}
# 段ボールの箱の頭に「巻く・かぶる」物は、小さくのせずに、箱の形に合わせて角ばらせる
const BOX_WRAP := {
	"09": {"bone": "FACE", "at": Vector3(-0.03, 3.05, -0.06), "up": Vector3(0, 1, 0), "a": 0.905, "b": 0.725, "c": 0.26, "round": 0.36, "box": 9.0},
	"09H": {"bone": "FACE", "at": Vector3(-0.003, 3.164, -0.02), "up": Vector3(0, 1, 0), "a": 0.237, "b": 0.196, "c": 0.105, "round": 0.146, "box": 9.0},
	"M02H": {"bone": "HEAD", "at": Vector3(0, 2.640, -0.515), "up": Vector3(0, 1, 0.07), "a": 0.250, "b": 0.212, "c": 0.105, "round": 0.10, "box": 6.0},
}
# 箱の頭に巻く帯：細いまま伸ばすと糸のように見えるので、幅を広く取る
const BOX_BAND := {
	"09": {"bone": "FACE", "at": Vector3(-0.03, 2.99, -0.06), "up": Vector3(0, 1, 0), "a": 0.905, "b": 0.725, "c": 0.52, "round": 0.36, "box": 9.0},
	"09H": {"bone": "FACE", "at": Vector3(-0.003, 3.14, -0.02), "up": Vector3(0, 1, 0), "a": 0.237, "b": 0.196, "c": 0.21, "round": 0.146, "box": 9.0},
	"M02H": {"bone": "HEAD", "at": Vector3(0, 2.618, -0.515), "up": Vector3(0, 1, 0.07), "a": 0.250, "b": 0.212, "c": 0.20, "round": 0.10, "box": 6.0},
}
const BANDS := ["nejiri", "hachimaki", "bandage"]
# 髪をしまった頭（COVERS の物）
const BARE := {
	"01": {"bone": "FACE", "at": Vector3(0, 2.49, -0.03), "up": Vector3(0, 0.993, -0.12), "a": 0.425, "b": 0.42, "c": 0.42},
	"01H": {"bone": "FACE", "at": Vector3(0, 3.06, -0.025), "up": Vector3(0, 0.993, -0.12), "a": 0.180, "b": 0.205, "c": 0.20},
}
# 顔まで包む物（忍者の頭巾）の合わせ方。ふちより下を、drop 倍に伸ばし、flare（横・前後）の割合で下へ広げる（首が無くて、体へ広がるキャラ）
const HOODS := {
	"M02": {"bone": "BODY", "at": Vector3(0, 2.10, 0.10), "up": Vector3(0, 1, -0.10), "a": 0.50, "b": 0.44, "c": 0.41, "drop": 1.15, "flare": Vector2(0.20, 0.10)},
	"04": {"bone": "FACE", "at": Vector3(-0.195, 2.462, 0.01), "up": Vector3(-0.42, 0.90, 0), "a": 0.295, "b": 0.285, "c": 0.26, "drop": 1.0, "flare": Vector2(-0.05, 0.0)},
	"03": {"bone": "FACE", "at": Vector3(0.0, 2.40, 0.01), "up": Vector3(0.24, 0.97, 0), "a": 0.335, "b": 0.235, "c": 0.36, "drop": 1.25, "flare": Vector2(0.0, 0.0)},
	"01": {"bone": "FACE", "at": Vector3(0, 2.48, -0.03), "up": Vector3(0, 0.993, -0.12), "a": 0.43, "b": 0.425, "c": 0.42, "drop": 1.2, "flare": Vector2(0.08, 0.08)},
	"02": {"bone": "FACE", "at": Vector3(0, 2.13, -0.02), "up": Vector3(0, 0.99, -0.12), "a": 0.40, "b": 0.375, "c": 0.34, "drop": 1.1, "flare": Vector2(0.16, 0.20)},
	"02H": {"bone": "FACE", "at": Vector3(0, 3.14, 0.0), "up": Vector3(0, 0.99, -0.12), "a": 0.235, "b": 0.27, "c": 0.24, "drop": 1.15, "flare": Vector2(0.02, 0.02)},
	"01H": {"bone": "FACE", "at": Vector3(0, 3.06, -0.025), "up": Vector3(0, 0.993, -0.12), "a": 0.185, "b": 0.210, "c": 0.205, "drop": 1.15, "flare": Vector2(0.02, 0.02)},
	"03H": {"bone": "FACE", "at": Vector3(-0.04, 3.382, 0.04), "up": Vector3(0.078, 0.997, 0), "a": 0.335, "b": 0.235, "c": 0.401, "drop": 1.25, "flare": Vector2(0.0, 0.0)},
	"04H": {"bone": "FACE", "at": Vector3(-0.181, 3.663, 0.06), "up": Vector3(-0.356, 0.927, 0), "a": 0.274, "b": 0.265, "c": 0.242, "drop": 1.0, "flare": Vector2(-0.05, 0.0)},
	"06H": {"bone": "FACE", "at": Vector3(0, 3.528, 0.10), "up": Vector3(0, 0.99, -0.06), "a": 0.345, "b": 0.335, "c": 0.264, "drop": 1.0, "flare": Vector2(0.28, 0.32)},
	"06": {"bone": "FACE", "at": Vector3(0, 3.13, 0), "up": Vector3(0, 0.99, -0.06), "a": 0.535, "b": 0.515, "c": 0.44, "drop": 1.0, "flare": Vector2(0.28, 0.32)},
}
# 頭にのせる物の、底の高さ（見本の m）。てっぺんの低い頭では、浮かないように、この底が頭に着くまで下げる
const SITS := {"naruto": 0.06}
const WRAPS := ["ninja", "zukin", "towel", "sankaku", "wig", "veil", "antenna", "headset", "shades", "nejiri", "hachimaki", "bandage", "bandana"]
# 頭をすっぽりおおう物。自前の髪があるキャラは、髪も中へしまう（FIT の hair）
const COVERS := ["ninja", "zukin", "towel", "sankaku", "wig", "veil", "bandana", "chonmage", "bandage"]
const ON_BODY := ["card", "bowtie", "corsage", "star", "whistle", "panel", "furoshiki", "necktie", "necktie_red", "necktie_black"]
# 体への合わせ方：k 大きさ、w 胸の飾りの横の位置（モデルの寸法）、h 首もとからの下がり方
const CHEST := {
	"M02": {"k": 1.25, "w": 0.30, "h": 1.0}, "04": {"k": 0.72, "w": 0.10, "h": 0.55}, "09": {"k": 1.1, "w": 0.25, "h": 0.95},
	"03": {"k": 0.95, "w": 0.16, "h": 1.0}, "01": {"k": 1.25, "w": 0.27, "h": 1.0}, "02": {"k": 1.25, "w": 0.28, "h": 1.0},
	"06": {"k": 1.35, "w": 0.28, "h": 1.15}, "02H": {"k": 0.95, "w": 0.18, "h": 1.0}, "01H": {"k": 0.85, "w": 0.13, "h": 1.0}, "09H": {"k": 0.90, "w": 0.16, "h": 1.0},
	"M02H": {"k": 0.95, "w": 0.17, "h": 1.0}, "06H": {"k": 1.20, "w": 0.33, "h": 1.0}, "03H": {"k": 0.90, "w": 0.17, "h": 1.0},
	"04H": {"k": 0.80, "w": -0.17, "h": 0.72},          # えり巻きの短い端が左の胸に下がるので、飾りは右の胸へ
}
# 小さくて見えにくい物は、大きめに
# 長いあごひげのキャラ：首まわりの物は、ひげの上に付ける（体に付けると、横を向いた時に、ひげの下へもぐる）
const ON_BEARD := {"06H": "BEARD.1"}
const BIGGER := {"whistle": 1.7, "star": 1.35, "corsage": 1.2, "bowtie": 1.15}
# 胸の物の置き場所：x（w の何倍か）、首もとからの下がり（モデルの寸法 × h）
const PIN := {"card": Vector2(0, 0.46), "bowtie": Vector2(0, 0.0), "corsage": Vector2(1, 0.22), "star": Vector2(1, 0.20), "whistle": Vector2(0, 0.42), "panel": Vector2(0, 0.42), "furoshiki": Vector2(0, 0.30)}
# 等身大パネル：板の上のふちに、かぶり物を差す。胸の物は、絵の胸の高さに留める（m）
const PANEL_SEAT := {"at": Vector3(0, 1.755, -0.02), "up": Vector3(0.06, 1, 0), "a": 0.215, "b": 0.19, "c": 0.20}
const PANEL_NECK := 1.40
const PANEL_FACE := 0.022

const DROP := 0.15                      # 落ちてくる秒
const DROP_FROM := 0.55                 # どの高さから（m）
const GAP := 0.10                       # 2つめ以降を、何秒ずつ遅らせるか

static var _shapes := {}                # 合わせた形の控え [物/キャラ] → [{mesh, role, at, yure}...]
static var _bald := {}                  # 帽子を脱いだ体の控え [キャラ] → Mesh
static var _cloth: StandardMaterial3D
static var _tinted := {}                # 役の色 → 材質

var items: Array = []                   # 着ている物の名前
var top := 0.0                          # 衣装のてっぺんの高さ（m。足元から。立っている時）
var _worn: Array = []                   # 物ごとの動き {node, seat, base, delay, t, spin, spin_v, last, vel, head, sways:[...]}
var _stripped: Array = []               # 帽子を脱がせた体 [MeshInstance3D, 元の Mesh]


# この台本・この役の衣装（物の名前の列）
static func costume(job: int, role: int) -> Array:
	var row: Array = COSTUMES[job] if job >= 0 and job < COSTUMES.size() else []
	return Array((str(row[role]) if role >= 0 and role < row.size() else NO_NAME).split(" ", false))


# holder（見た目の入れ物。cast_visual.gd か、等身大パネル）に着せる。名前は必ず "RoleProps"
static func dress(holder: Node3D, wear: Array, color: Color) -> Node3D:
	var box: Node3D = load("res://scripts/role_wear.gd").new()
	box.name = "RoleProps"
	box.items = wear.duplicate()
	holder.add_child(box)
	box._build(holder, color)
	return box


func _build(holder: Node3D, color: Color) -> void:
	var skel: Skeleton3D = holder.get("skel") as Skeleton3D
	var tag: String = str(holder.get("tag")) if skel != null else ""
	if skel != null and not FIT.has(tag):
		tag = "01"                              # 表に無いキャラ（紹介動画の依頼主など）
	var delay := 0.0
	for item: String in items:
		if not ON_BODY.has(item) and skel != null and item not in FIT[tag].get("keep", []):
			_take_off_own_hat(holder, tag, COVERS.has(item))
	for item: String in items:
		var on_body := ON_BODY.has(item)
		var fit := _fit_for(item, tag if skel != null else "")
		var bone := "" if skel == null else ("BODY" if on_body else str(fit["bone"]))
		if on_body and ON_BEARD.has(tag) and (item in ["card", "whistle", "bowtie"] or item.begins_with("necktie")):
			bone = ON_BEARD[tag]
		var hook := _hook(skel, bone)
		var made: Array = _chest_parts(item, tag, color) if on_body else [[_seat_of(fit, item), _shape(item, tag, fit), true]]
		for m: Array in made:
			_put(hook, m[0], m[1], bool(m[2]), color, delay, item)
		if skel != null and (item in ["card", "whistle"] or item.begins_with("necktie")):
			var wrap: Node = load("res://scripts/star_wrap.gd").of(holder)
			if wrap != null:                    # ハリウッドの姿：腹が出たら、首から下げた物も、腹に乗って前へ出る
				var neck: float = BodyTable.TABLE[tag]["neck"]
				wrap.hang(hook, Vector3(0, neck, _skin(tag, 0.0, neck - 0.05)))
		delay += GAP
	if skel != null:
		top *= 1.0 / UNIT


# もう着終わっていることにする（落ちてくる動きと音を出さない。試写会の映画の中など、前から着ていた時）
func settle() -> void:
	for w: Dictionary in _worn:
		w["t"] = 10.0
		w["landed"] = true
		(w["node"] as Node3D).visible = true


# 骨に付ける所。中身は、骨が最初の姿勢の時の、モデルの座標で置ける
func _hook(skel: Skeleton3D, bone: String) -> Node3D:
	var at := Node3D.new()
	if skel == null:
		add_child(at)
		return at
	var clip := BoneAttachment3D.new()
	add_child(clip)
	clip.set_use_external_skeleton(true)
	clip.set_external_skeleton(clip.get_path_to(skel))
	clip.bone_name = bone
	clip.add_child(at)
	at.transform = skel.get_bone_global_rest(skel.find_bone(bone)).affine_inverse()
	return at


# この物を、このキャラの頭にどう合わせるか（tag が空なら等身大パネル）
static func _fit_for(item: String, tag: String) -> Dictionary:
	var fit := _fit_shape(item, tag)
	if item == "bandage":                # 頭に巻き付ける物は、てっぺんの丸みに沿わせる（浮いた輪に見えないように）
		fit = fit.duplicate()
		fit["c"] = float(fit["round"]) if fit.has("box") else maxf(float(fit.get("dome", 0.17)) * 1.15, float(fit["a"]) * 0.55)
	return fit


static func _fit_shape(item: String, tag: String) -> Dictionary:
	if tag == "":
		return PANEL_SEAT
	if BOX_WRAP.has(tag) and WRAPS.has(item):
		return BOX_BAND[tag] if BANDS.has(item) else BOX_WRAP[tag]
	if HOODS.has(tag) and item == "ninja":
		return HOODS[tag]
	if BARE.has(tag) and COVERS.has(item):
		return BARE[tag]
	return FIT[tag]


static func _seat_of(fit: Dictionary, item: String) -> Transform3D:
	var up: Vector3 = (fit["up"] as Vector3).normalized()
	var front := (Vector3.BACK - up * up.dot(Vector3.BACK)).normalized()       # BACK＝+Z＝キャラの正面
	var at: Vector3 = fit["at"]
	if SITS.has(item) and fit.has("dome"):
		at += up * minf(0.0, float(fit["dome"]) - float(SITS[item]) / HEAD_R * float(fit["c"]))
	return Transform3D(Basis(up.cross(front), up, front), at)


# 1つの物を置く。parts は _shape の戻り値
func _put(hook: Node3D, seat: Transform3D, parts: Array, on_head: bool, color: Color, delay: float, item: String) -> void:
	var place := Node3D.new()
	place.transform = seat
	hook.add_child(place)
	var node := Node3D.new()
	place.add_child(node)
	var worn := {"place": place, "node": node, "t": -delay, "spin": Vector3.ZERO, "spin_v": Vector3.ZERO, "head": on_head, "item": item, "sways": [], "seen": false, "last": Vector3.ZERO, "vel": Vector3.ZERO, "acc": Vector3.ZERO, "landed": false}
	for p: Dictionary in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = p["mesh"]
		mi.position = p["at"]
		var tint: Array = p["role"]
		for s in tint.size():
			mi.set_surface_override_material(s, _tint(color) if tint[s] else _plain())
		node.add_child(mi)
		var b: AABB = (p["mesh"] as Mesh).get_aabb()
		if on_head:
			top = maxf(top, (seat * ((p["at"] as Vector3) + Vector3(0, b.end.y, 0))).y)
		if p["yure"]:
			var hang: bool = b.get_center().y < 0.0
			var out := Vector3(p["at"].x, 0, p["at"].z)
			worn["sways"].append({"node": mi, "hang": hang, "len": maxf(b.size.y, 0.05), "out": out.normalized() if on_head and out.length() > 0.08 else Vector3.ZERO, "a": Vector3.ZERO, "v": Vector3.ZERO, "flat": not on_head})
	node.visible = delay <= 0.0 or not is_inside_tree()
	_worn.append(worn)


static func _plain() -> StandardMaterial3D:
	if _cloth == null:
		_cloth = StandardMaterial3D.new()
		_cloth.vertex_color_use_as_albedo = true
		_cloth.roughness = 0.88
		_cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _cloth


static func _tint(color: Color) -> StandardMaterial3D:
	if not _tinted.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.88
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_tinted[color] = m
	return _tinted[color]


# ---- 形を頭に合わせる ----

# 見本の頭（半径 0.15）の座標 → このキャラの頭の座標。box があれば、丸い頭を箱に置きかえる
static func _to_head(p: Vector3, fit: Dictionary) -> Vector3:
	var q := p / HEAD_R
	var k := 1.0
	if fit.has("box"):
		var n: float = fit["box"]
		var y := maxf(q.y, 0.0)
		var round_r := sqrt(q.x * q.x + y * y + q.z * q.z)
		var box_r := pow(pow(absf(q.x), n) + pow(y, n) + pow(absf(q.z), n), 1.0 / n)
		# 丸い頭の面は箱の面まで広げる。もう箱の外にある所（つば・ひもの先）は、そのまま
		k = maxf(1.0, minf(round_r, 1.06) / box_r) if box_r > 0.0001 else 1.0
		return Vector3(q.x * k * float(fit["a"]), (y * k if q.y > 0.0 else q.y * 2.2) * float(fit["c"]), q.z * k * float(fit["b"]))
	if q.y < 0.0 and fit.has("drop"):
		var flare: Vector2 = fit["flare"]
		return Vector3(q.x * float(fit["a"]) * (1.0 - q.y * flare.x), q.y * float(fit["c"]) * float(fit["drop"]), q.z * float(fit["b"]) * (1.0 - q.y * flare.y))
	return Vector3(q.x * float(fit["a"]), q.y * float(fit["c"]), q.z * float(fit["b"]))


static func _shape(item: String, key: String, fit: Dictionary) -> Array:
	var id := "%s/%s" % [item, key]
	if not _shapes.has(id):
		_shapes[id] = _load_parts(item, func(p: Vector3) -> Vector3: return _to_head(p, fit), fit.has("box"))
	return _shapes[id]


# glb を読み、点を map で動かして、面ごとの向きを付け直した形にする
static func _load_parts(item: String, map: Callable, finer: bool) -> Array:
	var out: Array = []
	var scene := load(DIR + item + ".glb") as PackedScene
	if scene == null:
		return out
	var root := scene.instantiate() as Node3D
	var list: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		list.push_front(root)
	for mi: MeshInstance3D in list:
		var xf := Transform3D.IDENTITY
		var up: Node = mi
		while up != root and up is Node3D:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var sway := str(mi.name).begins_with("yure")
		var pivot: Vector3 = map.call(xf.origin) if sway else Vector3.ZERO
		var mesh := ArrayMesh.new()
		var role: Array = []
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var c: Variant = a[Mesh.ARRAY_COLOR]
			var mat := mi.mesh.surface_get_material(s)
			var pos := PackedVector3Array()
			var nor := PackedVector3Array()
			var col := PackedColorArray()
			for i in range(0, ix.size(), 3):
				var tri := [xf * v[ix[i]], xf * v[ix[i + 1]], xf * v[ix[i + 2]]]
				var tone: Color = c[ix[i]] if c != null else Color.WHITE
				var small: Array = [tri]
				if finer:
					var ab: Vector3 = (tri[0] + tri[1]) * 0.5
					var bc: Vector3 = (tri[1] + tri[2]) * 0.5
					var ca: Vector3 = (tri[2] + tri[0]) * 0.5
					small = [[tri[0], ab, ca], [ab, tri[1], bc], [ca, bc, tri[2]], [ab, bc, ca]]
				for t: Array in small:
					_tri(pos, nor, col, map.call(t[0]) - pivot, map.call(t[1]) - pivot, map.call(t[2]) - pivot, tone)
			_surface(mesh, pos, nor, col)
			role.append(mat != null and str(mat.resource_name).begins_with("ROLE"))
		out.append({"mesh": mesh, "role": role, "at": pivot, "yure": sway})
	root.free()
	return out


static func _tri(pos: PackedVector3Array, nor: PackedVector3Array, col: PackedColorArray, a: Vector3, b: Vector3, c: Vector3, tone: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	pos.append(a); pos.append(b); pos.append(c)
	nor.append(n); nor.append(n); nor.append(n)
	col.append(tone); col.append(tone); col.append(tone)


static func _surface(mesh: ArrayMesh, pos: PackedVector3Array, nor: PackedVector3Array, col: PackedColorArray) -> void:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nor
	a[Mesh.ARRAY_COLOR] = col
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


# ---- 自前の帽子を脱ぐ ----

func _take_off_own_hat(holder: Node3D, tag: String, hair: bool) -> void:
	var covered: bool = hair and (FIT[tag].has("hair") or BOX_WRAP.has(tag))          # 頭をおおう物の下では、はがれた頭のテープも隠す
	hair = hair and FIT[tag].has("hair")
	if "skel" in holder and holder.skel != null:
		var wrap: Node = load("res://scripts/star_wrap.gd").of(holder)          # ハリウッドの姿は、先にテープを巻く（後から巻くと、脱いだ帽子が戻る）
		if wrap != null and covered:
			wrap.hair_away = true
	var cut: Array = FIT[tag]["hair" if hair else "cut"]
	var id := tag + ("髪" if hair else "")
	if cut.is_empty() or not _stripped.is_empty():
		return
	for mi: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null or mi.mesh == null or mi.mesh.get_surface_count() != 1:
			continue
		if _bald.has(id) and _bald[id][0] == mi.mesh:
			_stripped.append([mi, mi.mesh])
			mi.mesh = _bald[id][1]
			return
		var a := mi.mesh.surface_get_arrays(0)
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if ix.size() != int(FIT[tag]["tris"]) * 3:
			continue
		var keep := PackedInt32Array()
		var at := 0
		for run: Array in cut:
			keep.append_array(ix.slice(at, int(run[0]) * 3))
			at = (int(run[0]) + int(run[1])) * 3
		keep.append_array(ix.slice(at))
		a[Mesh.ARRAY_INDEX] = keep
		var bald := ArrayMesh.new()
		var eight: bool = (a[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).size() == (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 8
		# ハリウッドの姿の「ふくらむ形」（star_wrap.gd）も、そのまま写す
		var whole := mi.mesh as ArrayMesh
		var swell: Array = []
		if whole != null and whole.get_blend_shape_count() > 0:
			bald.blend_shape_mode = whole.blend_shape_mode
			for i in whole.get_blend_shape_count():
				bald.add_blend_shape(whole.get_blend_shape_name(i))
			swell = whole.surface_get_blend_shape_arrays(0)
		bald.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, swell, {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if eight else 0)
		bald.surface_set_material(0, mi.mesh.surface_get_material(0))
		bald.custom_aabb = mi.mesh.get_aabb()
		_bald[id] = [mi.mesh, bald]
		_stripped.append([mi, mi.mesh])
		mi.mesh = bald
		return


# ---- 胸と背中 ----

# 体の面の z（モデルの寸法）。front＝前か後ろか
static func _skin(tag: String, x: float, y: float, front := true) -> float:
	if tag == "":
		return PANEL_FACE if front else -0.06
	var t: Dictionary = BodyTable.TABLE[tag]
	var g: Array = t["front" if front else "back"]
	var fx := clampf((x - BodyTable.LEFT) / BodyTable.STEP, 0.0, BodyTable.COLS - 1.001)
	var fy := clampf((float(t["neck"]) - y) / BodyTable.STEP, 0.0, g.size() / BodyTable.COLS - 1.001)
	var i := int(fy)
	var j := int(fx)
	var u := fx - j
	var w := fy - i
	var n: int = BodyTable.COLS
	return lerpf(lerpf(g[i * n + j], g[i * n + j + 1], u), lerpf(g[(i + 1) * n + j], g[(i + 1) * n + j + 1], u), w)


# 胸の物を、体の面に沿わせて置く。戻り値は [置き場所, 部品, 頭の物か] の列
func _chest_parts(item: String, tag: String, color: Color) -> Array:
	var c: Dictionary = CHEST.get(tag, {"k": 1.0, "w": 0.13, "h": 0.62})
	var k: float = float(c["k"]) * (UNIT if tag != "" else 1.0)         # 物の 1m が、モデルのいくつになるか
	var neck: float = float(BodyTable.TABLE[tag]["neck"]) if tag != "" else PANEL_NECK
	var out: Array = []
	if item.begins_with("necktie"):
		var tone: Color = RED if item == "necktie_red" else (BLACK if item == "necktie_black" else color)
		return [[Transform3D.IDENTITY, [_necktie(tag, neck, k, tone, items.has("card"))], false]]
	var pin: Vector2 = PIN[item]
	var x := pin.x * float(c["w"])
	var y := neck - pin.y * float(c["h"])
	if item == "card" and _has_tie():
		x = {"04": -0.06, "04H": -0.13}.get(tag, -float(c["w"]) * 0.75)             # ネクタイとならべる時は、少し横へ
	var front := item != "furoshiki"
	var span := 0.05 * k
	var z := _skin(tag, x, y, front)
	for dx: float in [-1.0, 1.0]:
		for dy: float in [-1.6, 0.0, 1.0]:
			var q := _skin(tag, x + dx * span, y + dy * span, front)
			z = maxf(z, q) if front else minf(z, q)
	# 体の面の傾きに合わせて、おじぎさせる（半分だけ。つるす物は、重さで垂れるので傾けない）
	var lean := 0.0
	if not item in ["card", "whistle", "furoshiki"]:
		lean = atan2(_skin(tag, x, y - 0.1) - _skin(tag, x, y + 0.1), 0.2) * -0.5
	var turn := 0.0
	if tag != "" and absf(x) > 0.05:
		turn = atan2(_skin(tag, x - 0.08, y) - _skin(tag, x + 0.08, y), 0.16) * 0.7
	var seat := Transform3D(Basis.from_euler(Vector3(lean, turn, 0)), Vector3(x, y, z + (0.012 if front else -0.012)))
	if item in ["card", "whistle"]:
		out.append([Transform3D.IDENTITY, [_lanyard(tag, neck, Vector3(x, y + 0.03 * k, z + 0.02), k)], false])
		seat.origin.z += 0.02
	var parts: Array = _load_scaled(item, k * float(BIGGER.get(item, 1.0)))
	out.append([seat, parts, false])
	return out


func _has_tie() -> bool:
	return items.any(func(i: String) -> bool: return i.begins_with("necktie"))


static func _load_scaled(item: String, k: float) -> Array:
	var id := "%s*%.3f" % [item, k]
	if not _shapes.has(id):
		_shapes[id] = _load_parts(item, func(p: Vector3) -> Vector3: return p * k, false)
	return _shapes[id]


# 布の帯：rows＝[まん中, 半分の幅の向きと長さ, 色]。縁を体の側へ折って、厚みを見せる
static func _strip(rows: Array, thick: float) -> ArrayMesh:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var col := PackedColorArray()
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var tone: Color = (a[2] as Color).srgb_to_linear()
		var back := Vector3(0, 0, -thick)
		var bulge := Vector3(0, 0, thick * 0.45)
		var la: Vector3 = a[0] - a[1]
		var ra: Vector3 = a[0] + a[1]
		var lb: Vector3 = b[0] - b[1]
		var rb: Vector3 = b[0] + b[1]
		var ma: Vector3 = a[0] + bulge
		var mb: Vector3 = b[0] + bulge
		for quad: Array in [[la, ma, mb, lb], [ma, ra, rb, mb], [la + back, la, lb, lb + back], [ra, ra + back, rb + back, rb]]:
			_tri(pos, nor, col, quad[0], quad[1], quad[2], tone)
			_tri(pos, nor, col, quad[0], quad[2], quad[3], tone)
	var mesh := ArrayMesh.new()
	_surface(mesh, pos, nor, col)
	return mesh


# ネクタイ：結び目と、腹の丸みに沿って垂れる剣。ななめのしま
static func _necktie(tag: String, neck: float, k: float, tone: Color, _with_card: bool) -> Dictionary:
	var dark := tone.darkened(0.28)
	var rows: Array = []
	var y0 := neck + 0.02 * k
	var z := _skin(tag, 0, neck) + 0.03 * k
	# 結び目：上が広い台形
	for r: Array in [[0.0, 0.034], [0.012, 0.040], [0.045, 0.026], [0.050, 0.020]]:
		rows.append([Vector3(0, y0 - r[0] * k, z + (0.012 if r[0] > 0.0 and r[0] < 0.05 else 0.0) * k), Vector3(r[1] * k, 0, 0), dark])
	# 剣：しまは 3 段ごと。体のふくらみに乗り、へこみでは宙に垂れる
	var long := 0.30 * k
	var n := 15
	for i in n + 1:
		var f := float(i) / n
		var y := y0 - 0.052 * k - long * f
		var skin := -INF
		for dx: float in [-0.04, 0.0, 0.04]:
			skin = maxf(skin, _skin(tag, dx * k, y))
		z = maxf(skin + 0.020 * k, z - 0.004 * k)
		var wide := lerpf(0.022, 0.056, minf(f / 0.82, 1.0))
		if f > 0.82:
			wide = lerpf(0.056, 0.002, (f - 0.82) / 0.18)
		rows.append([Vector3(0, y, z), Vector3(wide * k, wide * k * 0.42, 0), dark if i % 4 == 1 else tone])
	return {"mesh": _strip(rows, 0.012 * k), "role": [false], "at": Vector3.ZERO, "yure": false}


# 首ひも：両肩から、留め金まで。胸の面に沿う
static func _lanyard(tag: String, neck: float, to: Vector3, k: float) -> Dictionary:
	var pos := ArrayMesh.new()
	var role: Array = []
	for side: float in [-1.0, 1.0]:
		var from := Vector3(side * 0.105 * k, neck + 0.055 * k, 0)
		var rows: Array = []
		var n := 9
		for i in n + 1:
			var f := float(i) / n
			var x := lerpf(from.x, to.x + side * 0.006 * k, f)
			var y := lerpf(from.y, to.y, f)
			var z := _skin(tag, x, minf(y, neck)) + 0.014 * k
			if y > neck:
				z -= (y - neck) * 0.9                 # 肩の向こうへ
			if f > 0.6:
				z = lerpf(z, to.z, (f - 0.6) / 0.4)
			rows.append([Vector3(x, y, z), Vector3(0.011 * k, side * 0.004 * k, 0), Color.WHITE])
		var one := _strip(rows, 0.004 * k)
		pos.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, one.surface_get_arrays(0))
		role.append(true)
	return {"mesh": pos, "role": role, "at": Vector3.ZERO, "yure": false}


# ---- 動き ----

func _process(delta: float) -> void:
	for w: Dictionary in _worn:
		_move(w, minf(delta, 0.05))


func _move(w: Dictionary, dt: float) -> void:
	var node: Node3D = w["node"]
	if not is_instance_valid(node) or dt <= 0.0:
		return
	w["t"] = float(w["t"]) + dt
	var t: float = w["t"]
	node.visible = t >= 0.0
	if t < 0.0:
		return
	var unit := 1.0 / maxf(node.get_parent_node_3d().global_basis.get_scale().y, 0.001)      # m → この入れ物の寸法
	# かぶる：伸びながら落ちて、つぶれて、行き過ぎてから戻る（胸の物は、ぽんと付く）
	var y := 0.0
	var tall := 1.0
	if w["head"]:
		if t < DROP:
			var f := t / DROP
			y = DROP_FROM * unit * (1.0 - f * f)
			tall = lerpf(1.05, 1.28, f)
		else:
			tall = 1.0 - 0.42 * exp(-8.5 * (t - DROP)) * cos(21.0 * (t - DROP))
	else:
		tall = 1.0 - exp(-10.0 * t) * cos(17.0 * t)
	if not w["landed"] and t >= (DROP if w["head"] else 0.0):
		w["landed"] = true
		if is_inside_tree():
			Sfx.play("pickup", node.global_position, -13.0)
	# 動きの勢い（付いている所の加速度）
	var place: Node3D = w["place"]
	var at := place.global_position
	if not w["seen"] or at.distance_to(w["last"]) > 1.2:
		w["seen"] = true
		w["last"] = at
		w["vel"] = Vector3.ZERO
		w["acc"] = Vector3.ZERO
	var v: Vector3 = (at - (w["last"] as Vector3)) / dt
	w["acc"] = (w["acc"] as Vector3).lerp(((v - (w["vel"] as Vector3)) / dt).limit_length(40.0), minf(1.0, dt * 18.0))
	w["vel"] = v
	w["last"] = at
	var turn := place.global_basis.orthonormalized().inverse()
	var push: Vector3 = turn * (w["acc"] as Vector3)
	var down: Vector3 = turn * Vector3.DOWN
	# 物そのもの：根元は動かず、先が遅れる（ばね）
	if w["head"]:
		var aim := Vector3(-push.z, 0, push.x) * 0.012
		_spring(w, "spin", "spin_v", aim.limit_length(0.22), 15.0, 0.32, dt)
	var spin: Vector3 = w["spin"]
	var wide := 1.0 / sqrt(maxf(tall, 0.05)) if w["head"] else tall
	node.transform = Transform3D(Basis.from_euler(Vector3(spin.x, 0, spin.z)) * Basis.from_scale(Vector3(wide, tall, wide)), Vector3(0, y, 0))
	# 揺れる部品：ふりこ。下がる物は重さの向きへ、立つ物は元の向きへ戻る
	for s: Dictionary in w["sways"]:
		var mi: Node3D = s["node"]
		var goal := Vector3.ZERO
		if s["hang"]:
			goal = Vector3(clampf(-down.z, -0.5, 0.5), 0, clampf(down.x, -0.5, 0.5)) * 0.7 + Vector3(push.z, 0, -push.x) * 0.045
		else:
			goal = Vector3(-push.z, 0, push.x) * 0.045
		if s["flat"]:
			goal.x = 0.0                              # 胸の前の物は、左右にだけ揺れる
		var hz := clampf(4.2 / sqrt(float(s["len"]) / unit / 0.12), 4.0, 11.0) * (1.0 if s["hang"] else 1.5)
		_spring(s, "a", "v", goal.limit_length(0.75), hz, 0.16, dt)
		var a: Vector3 = s["a"]
		# 頭の側へは、ほとんど入らない
		var out: Vector3 = s["out"]
		if out != Vector3.ZERO:
			var lean := Vector3(a.z, 0, -a.x) if s["hang"] else Vector3(-a.z, 0, a.x)
			var into := lean.dot(out)
			if into < -0.10:
				lean -= out * (into + 0.10)
				a = Vector3(-lean.z, 0, lean.x) if s["hang"] else Vector3(lean.z, 0, -lean.x)
				s["a"] = a
				s["v"] = (s["v"] as Vector3) * 0.6
		mi.basis = Basis.from_euler(Vector3(a.x, 0, a.z))


# ばね（speed は 1 秒の角度、damp は 1 で行き過ぎない）。細かく刻んで、コマ数が落ちても暴れない
static func _spring(d: Dictionary, at: String, vel: String, goal: Vector3, speed: float, damp: float, dt: float) -> void:
	var n := maxi(1, ceili(dt * 120.0))
	var h := dt / n
	var x: Vector3 = d[at]
	var v: Vector3 = d[vel]
	for i in n:
		v += ((goal - x) * speed * speed - v * 2.0 * damp * speed) * h
		x += v * h
	d[at] = x
	d[vel] = v


# ---- 脱ぐ ----

# 役から抜けた：自前の帽子を戻し、衣装は、ぽんと跳ねて消える
func take_off() -> void:
	name = "RolePropsOff"
	for s: Array in _stripped:
		if is_instance_valid(s[0]):
			(s[0] as MeshInstance3D).mesh = s[1]
			var wrap: Node = s[0].get_parent().get_node_or_null("StarWrap")
			if wrap != null:
				wrap.hair_away = false
	_stripped.clear()
	set_process(false)
	if is_inside_tree():
		var world: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
		var k := 0
		for w: Dictionary in _worn:
			var node: Node3D = w["node"]
			if not is_instance_valid(node) or not node.visible:
				continue
			var was := node.global_transform
			node.get_parent().remove_child(node)
			world.add_child(node)
			node.global_transform = was
			var hop := node.create_tween()
			var side := Vector3(0.22 if k % 2 == 0 else -0.22, 0, 0.1)
			var up_at := was.origin + Vector3.UP * 0.5 + side
			hop.tween_property(node, "global_position", up_at, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			hop.parallel().tween_property(node, "rotation", node.rotation + Vector3(-0.5, 0.6, 0.7 * signf(side.x)), 0.4)
			hop.tween_property(node, "global_position", up_at + Vector3.DOWN * 0.35 + side, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			hop.parallel().tween_property(node, "scale", node.scale * 0.02, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			hop.tween_callback(node.queue_free)
			k += 1
		if k > 0:
			Sfx.play("whoosh_soft", global_position + Vector3(0, 1.2, 0), -12.0)
	queue_free()
