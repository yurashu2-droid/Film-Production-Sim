extends SceneTree
## ハリウッドの姿（star_casts.gd）の体に巻くテープと、「ふくらむ体」を作る。体の絵（castNNH_game.glb）を作り直したら、もう一度流す
##   godot --headless --path godot --script res://tools/build_star_tape.gd
## 書き出す物（どちらも、体と同じ骨で動く）：
##   assets/cast/cast02H_swell.res  体と同じ絵に、ふくらむ形を足した物（ham_* ＝テープの間だけはみ出す / full_* ＝テープが切れて、まんまる）
##   assets/cast/castM02H_scrap.res はじけた時に外れて飛ぶ部品（表の scrap にある骨の分だけ、体の絵から切り出す）
##   assets/cast/cast02H_tape.res   巻いたテープ。UV2 = [帯の番号, 帯の始まり 0 → 終わり 1]。はがれた端を付ける所は meta "ends"
const TAPE_W := 0.105               # テープの幅（素材の大きさで。約 6.5cm）
const LIFT := 0.014                 # 体から浮かせる厚み
const PINCH := 0.075                # 食い込みの幅

# キャラごとの表。part＝ふくらむ所。axis＝その真ん中の線、bumps＝[線の上の位置, 幅, ふくらむ量]
#   also＝帯は巻かないが、ふくらみに押し出される骨（背中に垂れたえり巻き）
#   firm＝テープが効いている間は、線の上のこの位置から下を、ふくらませない（腰だけ丸くなって、下着のように見えないように）
#   within＝線からこの距離より外は、ふくらませず、帯も巻かない（スカートの中の脚。布まで一緒にふくらまないように）
const CASTS := {
	"02H": {
		"parts": {
			"belly": {"bones": ["BODY", "CHEST"], "at": Vector3(0, 0, 0.0), "axis": Vector3.UP, "bumps": [[2.04, 0.25, 0.38], [1.70, 0.13, 0.05]], "front": 0.42},
			"arm_l": {"bones": ["UPPER_ARM.L", "FOREARM.L", "HAND.L"], "at": Vector3(0, 2.625, 0.0), "axis": Vector3.RIGHT, "bumps": [[0.64, 0.17, 0.17], [1.08, 0.15, 0.14]], "front": 0.0},
			"arm_r": {"bones": ["UPPER_ARM.R", "FOREARM.R", "HAND.R"], "at": Vector3(0, 2.625, 0.0), "axis": Vector3.LEFT, "bumps": [[0.64, 0.17, 0.17], [1.08, 0.15, 0.14]], "front": 0.0},
			"leg_l": {"bones": ["THIGH.L", "SHIN.L"], "at": Vector3(0.19, 0, 0.0), "axis": Vector3.UP, "bumps": [[1.16, 0.21, 0.09], [0.60, 0.15, 0.12]], "front": 0.0},
			"leg_r": {"bones": ["THIGH.R", "SHIN.R"], "at": Vector3(-0.19, 0, 0.0), "axis": Vector3.UP, "bumps": [[1.16, 0.21, 0.09], [0.60, 0.15, 0.12]], "front": 0.0},
		},
		# 帯：ring＝ぐるりと巻く [part, 線の上の位置, かたむき, 巻き始めの角度（度。0＝正面側）, 巻く角度]。back＝背中に貼る [始まり, 終わり]
		"bands": [
			{"ring": ["arm_l", 0.60, 0.10, 20.0, 385.0]},
			{"ring": ["arm_l", 1.06, -0.07, -40.0, 385.0]},
			{"ring": ["arm_r", 0.66, -0.12, 30.0, 385.0]},
			{"ring": ["leg_r", 1.22, 0.10, -30.0, 385.0]},
			{"ring": ["belly", 2.11, 0.07, 40.0, 390.0]},
			{"ring": ["belly", 1.97, -0.06, -35.0, 390.0]},
			{"ring": ["leg_l", 0.63, 0.08, 25.0, 385.0]},
			{"ring": ["head", 3.17, 0.03, 62.0, 236.0]},
			{"back": [Vector2(-0.31, 2.68), Vector2(0.27, 2.18)]},
			{"back": [Vector2(0.32, 2.65), Vector2(-0.25, 2.22)]},
		],
		"head": {"bones": ["HEAD", "FACE", "JAW", "EYE.L", "EYE.R", "LID.L", "LID.R"], "at": Vector3(0, 0, 0.03), "axis": Vector3.UP},
	},
	# ドレスの人：ふくらむのは腹（元の姿と同じ、丸い胴）。帯は胸の下と腰、腕は長い手袋の上、脚はスカートから出ているすね。頭は、こめかみを後ろへ引っぱって留める
	"01H": {
		"parts": {
			"belly": {"bones": ["BODY", "CHEST", "THIGH.L", "THIGH.R"], "at": Vector3(0, 0, 0.0), "axis": Vector3.UP, "bumps": [[1.80, 0.30, 0.36]], "front": 0.25},
			"arm_l": {"bones": ["UPPER_ARM.L", "FOREARM.L", "HAND.L"], "at": Vector3(0, 2.455, 0.0), "axis": Vector3.RIGHT, "bumps": [[0.62, 0.15, 0.13], [1.00, 0.14, 0.12]], "front": 0.0},
			"arm_r": {"bones": ["UPPER_ARM.R", "FOREARM.R", "HAND.R"], "at": Vector3(0, 2.455, 0.0), "axis": Vector3.LEFT, "bumps": [[0.62, 0.15, 0.13], [1.00, 0.14, 0.12]], "front": 0.0},
			"leg_l": {"bones": ["THIGH.L", "SHIN.L"], "at": Vector3(0.112, 0, 0.0), "axis": Vector3.UP, "bumps": [[0.55, 0.19, 0.10]], "front": 0.0, "within": 0.15},
			"leg_r": {"bones": ["THIGH.R", "SHIN.R"], "at": Vector3(-0.112, 0, 0.0), "axis": Vector3.UP, "bumps": [[0.55, 0.19, 0.10]], "front": 0.0, "within": 0.15},
		},
		"bands": [
			{"ring": ["arm_l", 0.62, 0.10, 20.0, 385.0]},
			{"ring": ["arm_l", 1.00, -0.07, -40.0, 385.0]},
			{"ring": ["arm_r", 0.66, -0.12, 30.0, 385.0]},
			{"ring": ["leg_r", 0.60, 0.10, -30.0, 385.0]},
			{"ring": ["belly", 2.06, 0.06, 40.0, 390.0]},
			{"ring": ["belly", 1.79, -0.04, -35.0, 390.0]},
			{"ring": ["leg_l", 0.44, 0.08, 25.0, 385.0]},
			{"ring": ["head", 2.995, 0.03, 50.0, 260.0]},
			{"back": [Vector2(-0.15, 2.20), Vector2(0.15, 1.62)]},
			{"back": [Vector2(0.15, 2.17), Vector2(-0.15, 1.66)]},
		],
		"head": {"bones": ["HEAD", "FACE", "JAW", "EYE.L", "EYE.R", "LID.L", "LID.R", "HAIR.1"], "at": Vector3(0, 0, -0.03), "axis": Vector3.UP},
	},
	# 段ボール頭：ふくらむのは下腹（元の、たまごの体）。頭は箱の横から後ろへ巻く（目と、角の口は、よける）
	"09H": {
		"rigid": 0.10,                      # これより小さい部品（ボタン・留め金）は、伸ばさずに、そのまま押し出す
		"parts": {
			"belly": {"bones": ["BODY", "CHEST"], "at": Vector3(0, 0, 0.0), "axis": Vector3.UP, "bumps": [[1.90, 0.17, 0.27], [2.06, 0.15, 0.10]], "front": 0.45, "firm": [1.74, 1.96]},
			"arm_l": {"bones": ["UPPER_ARM.L", "FOREARM.L", "HAND.L"], "at": Vector3(0, 2.485, 0.0), "axis": Vector3.RIGHT, "bumps": [[0.57, 0.14, 0.13], [1.01, 0.13, 0.13]], "front": 0.0},
			"arm_r": {"bones": ["UPPER_ARM.R", "FOREARM.R", "HAND.R"], "at": Vector3(0, 2.485, 0.0), "axis": Vector3.LEFT, "bumps": [[0.57, 0.14, 0.13], [1.01, 0.13, 0.13]], "front": 0.0},
			"leg_l": {"bones": ["THIGH.L", "SHIN.L"], "at": Vector3(0.128, 0, 0.0), "axis": Vector3.UP, "bumps": [[1.18, 0.18, 0.045], [0.77, 0.10, 0.06]], "front": 0.0},
			"leg_r": {"bones": ["THIGH.R", "SHIN.R"], "at": Vector3(-0.128, 0, 0.0), "axis": Vector3.UP, "bumps": [[1.18, 0.18, 0.045], [0.77, 0.10, 0.06]], "front": 0.0},
		},
		"bands": [
			{"ring": ["arm_l", 0.585, 0.08, 20.0, 385.0]},
			{"ring": ["arm_l", 1.02, -0.07, -40.0, 385.0]},
			{"ring": ["arm_r", 0.585, -0.08, 30.0, 385.0]},
			{"ring": ["leg_r", 1.27, 0.10, -30.0, 385.0]},
			{"ring": ["belly", 2.17, 0.06, 40.0, 390.0]},
			{"ring": ["belly", 1.94, -0.04, -35.0, 390.0]},
			{"ring": ["leg_l", 0.80, 0.08, 25.0, 385.0]},
			{"ring": ["head", 3.09, 0.03, 68.0, 224.0]},
			{"back": [Vector2(-0.22, 2.50), Vector2(0.20, 2.08)]},
			{"back": [Vector2(0.22, 2.47), Vector2(-0.20, 2.11)]},
		],
		"head": {"bones": ["HEAD", "FACE", "JAW"], "at": Vector3(0, 0, 0.0), "axis": Vector3.UP},
	},
	# 毛ひもの王様：毛ひもを巻いて、筋肉とよろいにしてある。ふくらむのは下腹（帯の上）。胸で交差したひもは、ふくらませない
	"06H": {
		"rigid": 0.30,
		# はじけた時に、ほどけて飛ぶ輪（三角形の始まり, 数, 付いている骨）。並びは output/chara/new06h/p2.py が出す
		"rings": {
			"PAD.L0": [14992, 150, "UPPER_ARM.L"], "PAD.L1": [15142, 150, "UPPER_ARM.L"], "PAD.L2": [15292, 150, "UPPER_ARM.L"], "CUFF.L0": [15442, 130, "FOREARM.L"],
			"CUFF.L1": [15572, 130, "FOREARM.L"], "CUFF.L2": [15702, 130, "FOREARM.L"], "SHIN.L0": [12436, 120, "SHIN.L"], "SHIN.L2": [12676, 120, "SHIN.L"],
			"SHIN.L4": [12916, 120, "SHIN.L"], "PAD.R0": [16854, 150, "UPPER_ARM.R"], "PAD.R1": [17004, 150, "UPPER_ARM.R"], "PAD.R2": [17154, 150, "UPPER_ARM.R"],
			"CUFF.R0": [17304, 130, "FOREARM.R"], "CUFF.R1": [17434, 130, "FOREARM.R"], "CUFF.R2": [17564, 130, "FOREARM.R"], "SHIN.R0": [13420, 120, "SHIN.R"],
			"SHIN.R2": [13660, 120, "SHIN.R"], "SHIN.R4": [13900, 120, "SHIN.R"], "BELT": [9756, 208, "BODY"], "BUCKLE": [9964, 180, "BODY"],
		},
		"parts": {
			"belly": {"bones": ["BODY", "CHEST"], "at": Vector3(0, 0, 0.0), "axis": Vector3.UP, "bumps": [[2.23, 0.17, 0.21], [2.12, 0.08, 0.05]], "front": 0.45, "firm": [1.90, 2.08], "within": 0.62},
			"arm_l": {"bones": ["UPPER_ARM.L", "FOREARM.L", "HAND.L"], "at": Vector3(0, 2.70, 0.0), "axis": Vector3.RIGHT, "bumps": [[0.98, 0.12, 0.10], [1.27, 0.13, 0.11]], "front": 0.0},
			"arm_r": {"bones": ["UPPER_ARM.R", "FOREARM.R", "HAND.R"], "at": Vector3(0, 2.70, 0.0), "axis": Vector3.LEFT, "bumps": [[0.98, 0.12, 0.10], [1.27, 0.13, 0.11]], "front": 0.0},
			"leg_l": {"bones": ["THIGH.L", "SHIN.L"], "at": Vector3(0.24, 0, 0.0), "axis": Vector3.UP, "bumps": [[1.12, 0.14, 0.07], [0.60, 0.20, 0.06]], "front": 0.0, "within": 0.32},
			"leg_r": {"bones": ["THIGH.R", "SHIN.R"], "at": Vector3(-0.24, 0, 0.0), "axis": Vector3.UP, "bumps": [[1.12, 0.14, 0.07], [0.60, 0.20, 0.06]], "front": 0.0, "within": 0.32},
		},
		"bands": [
			{"ring": ["arm_l", 1.03, 0.05, 20.0, 385.0]},
			{"ring": ["arm_l", 1.235, -0.04, -40.0, 385.0]},
			{"ring": ["arm_r", 1.235, -0.05, 30.0, 385.0]},
			{"ring": ["leg_r", 1.06, 0.06, -30.0, 385.0]},
			{"ring": ["belly", 2.33, 0.05, 40.0, 390.0]},
			{"ring": ["belly", 2.17, -0.05, -35.0, 390.0]},
			{"ring": ["leg_l", 1.08, 0.05, 25.0, 385.0]},
			{"ring": ["head", 3.30, 0.03, 68.0, 224.0]},
			{"back": [Vector2(-0.25, 1.86), Vector2(0.23, 1.40)]},
			{"back": [Vector2(0.25, 1.83), Vector2(-0.23, 1.43)]},
		],
		"cape": ["CAPE0.1", "CAPE0.2", "CAPE0.3", "CAPE1.1", "CAPE1.2", "CAPE1.3", "CAPE2.1", "CAPE2.2", "CAPE2.3", "CAPE3.1", "CAPE3.2", "CAPE3.3"],      # 背中の×は、マントに貼る
		"head": {"bones": ["HEAD", "FACE", "JAW", "HAIR.1", "HAIR.2"], "at": Vector3(0, 0, 0.10), "axis": Vector3.UP},
	},
	# 石の頭の探偵：ふくらむのは下腹（帯の上）。コートのすその中の脚は、少しだけ。頭の帯は、別の絵（紫水晶）に巻く
	"03H": {
		"rigid": 0.09,                      # ボタン・留め金
		"rings": {
			"BUTTON.L0": [7286, 80, "CHEST"], "BUTTON.L1": [7366, 80, "CHEST"], "BUTTON.L2": [7446, 80, "BODY"],
			"BUTTON.R0": [7762, 80, "CHEST"], "BUTTON.R1": [7842, 80, "CHEST"], "BUTTON.R2": [7922, 80, "BODY"],
		},
		# 石が割れる時の、かけらの真ん中。shaders/star_gem.gdshader の SEED と同じ数字（ひびの通りに割れる）
		"shards": [Vector3(0.102, 3.409, 0.043), Vector3(-0.036, 3.019, -0.072), Vector3(-0.137, 3.117, 0.050), Vector3(0.116, 3.081, -0.011), Vector3(0.004, 3.274, 0.005), Vector3(0.040, 3.318, 0.146), Vector3(0.136, 2.933, 0.063), Vector3(0.028, 3.067, 0.133), Vector3(-0.014, 2.889, 0.053)],
		"parts": {
			"belly": {"bones": ["BODY", "CHEST"], "at": Vector3(0, 0, 0.0), "axis": Vector3.UP, "bumps": [[1.93, 0.19, 0.29], [2.13, 0.14, 0.09]], "front": 0.50, "firm": [1.97, 2.12], "within": 0.55},
			"arm_l": {"bones": ["UPPER_ARM.L", "FOREARM.L", "HAND.L"], "at": Vector3(0, 2.53, 0.0), "axis": Vector3.RIGHT, "bumps": [[0.58, 0.14, 0.12], [1.00, 0.12, 0.11]], "front": 0.0},
			"arm_r": {"bones": ["UPPER_ARM.R", "FOREARM.R", "HAND.R"], "at": Vector3(0, 2.53, 0.0), "axis": Vector3.LEFT, "bumps": [[0.58, 0.14, 0.12], [1.00, 0.12, 0.11]], "front": 0.0},
			"leg_l": {"bones": ["THIGH.L", "SHIN.L"], "at": Vector3(0.14, 0, 0.0), "axis": Vector3.UP, "bumps": [[0.50, 0.15, 0.035]], "front": 0.0, "within": 0.24},
			"leg_r": {"bones": ["THIGH.R", "SHIN.R"], "at": Vector3(-0.14, 0, 0.0), "axis": Vector3.UP, "bumps": [[0.50, 0.15, 0.035]], "front": 0.0, "within": 0.24},
		},
		"bands": [
			{"ring": ["arm_l", 0.585, 0.08, 20.0, 385.0]},
			{"ring": ["arm_l", 0.985, -0.06, -40.0, 385.0]},
			{"ring": ["arm_r", 0.60, -0.08, 30.0, 385.0]},
			{"ring": ["leg_r", 0.60, 0.05, -30.0, 385.0]},
			{"ring": ["belly", 2.34, 0.06, 40.0, 390.0]},
			{"ring": ["belly", 2.12, -0.04, -35.0, 390.0]},
			{"ring": ["leg_l", 0.48, 0.05, 25.0, 385.0]},
			{"ring": ["head", 3.02, 0.03, 68.0, 224.0]},
			{"back": [Vector2(-0.23, 2.52), Vector2(0.21, 2.10)]},
			{"back": [Vector2(0.23, 2.49), Vector2(-0.21, 2.13)]},
		],
		"head": {"bones": ["HEAD", "FACE", "JAW"], "at": Vector3(0, 0, 0.03), "axis": Vector3.UP},
	},
	# 監督：首は、元のままのばね（じゃばら）。真ん中をテープでぎゅっと巻いて、おとなしくさせてある。ふくらむ胴は、元のたまご形に近い。背中のえり巻きも、腹と一緒に押し出す（飲み込まれないように）
	"04H": {
		"rigid": 0.12,                      # ボタン
		"rings": {
			"BUTTON.R0": [8684, 144, "BODY"], "BUTTON.L0": [8828, 144, "BODY"], "GAUNTLET.L": [15964, 324, "FOREARM.L"], "GAUNTLET.R": [18034, 324, "FOREARM.R"],
		},
		"parts": {
			"belly": {"bones": ["BODY", "CHEST"], "also": ["SCARF.1", "SCARF.2", "SCARF.3"], "at": Vector3(0, 0, 0.0), "axis": Vector3.UP, "bumps": [[1.86, 0.18, 0.31], [2.08, 0.12, 0.035]], "front": 0.42, "firm": [1.70, 1.86], "within": 0.60},
			"arm_l": {"bones": ["UPPER_ARM.L", "FOREARM.L", "HAND.L"], "at": Vector3(0, 2.315, 0.0), "axis": Vector3.RIGHT, "bumps": [[0.60, 0.13, 0.12], [0.93, 0.12, 0.11]], "front": 0.0},
			"arm_r": {"bones": ["UPPER_ARM.R", "FOREARM.R", "HAND.R"], "at": Vector3(0, 2.315, 0.0), "axis": Vector3.LEFT, "bumps": [[0.60, 0.13, 0.12], [0.93, 0.12, 0.11]], "front": 0.0},
			"leg_l": {"bones": ["THIGH.L", "SHIN.L"], "at": Vector3(0.16, 0, 0.0), "axis": Vector3.UP, "bumps": [[1.28, 0.17, 0.07], [0.58, 0.16, 0.05]], "front": 0.0},
			"leg_r": {"bones": ["THIGH.R", "SHIN.R"], "at": Vector3(-0.16, 0, 0.0), "axis": Vector3.UP, "bumps": [[1.28, 0.17, 0.07], [0.58, 0.16, 0.05]], "front": 0.0},
		},
		"bands": [
			{"ring": ["arm_l", 0.625, 0.08, 20.0, 385.0]},
			{"ring": ["arm_l", 0.895, -0.06, -40.0, 385.0]},
			{"ring": ["arm_r", 0.64, -0.08, 30.0, 385.0]},
			{"ring": ["leg_r", 1.26, 0.06, -30.0, 385.0]},
			{"ring": ["belly", 1.862, 0.05, 40.0, 390.0]},
			{"ring": ["belly", 2.15, -0.04, -35.0, 390.0]},
			{"ring": ["leg_l", 0.60, 0.05, 25.0, 385.0]},
			{"ring": ["head", 2.93, 0.05, 40.0, 390.0]},
			{"back": [Vector2(-0.24, 2.32), Vector2(0.13, 1.99)]},
			{"back": [Vector2(0.13, 2.32), Vector2(-0.24, 1.99)]},
		],
		"head": {"bones": ["HEAD", "FACE", "JAW", "CHEST"], "at": Vector3(0.118, 0, 0.013), "axis": Vector3.UP},
	},
	# ロボット（三輪のロングチョッパー）：鉄なので、食い込まない（hard）。ふくらむのは、板の下の黒い胴だけ。脚の代わりに、フォークの継ぎ目を巻く
	#   板が外れてぶら下がる・フォークが縮む・首が沈む動きは、chopper_rig.gd
	"M02H": {
		"rigid": 0.75,
		"scrap": ["PANEL.CL", "PANEL.CR", "PANEL.BL", "PANEL.BR", "PAD.L", "PAD.R", "FORK.2", "WHEEL.F"],      # はじけた時に、外れて飛ぶ部品（star_scrap.gd）
		"parts": {
			"belly": {"bones": ["BODY", "PANEL.CL", "PANEL.CR", "PANEL.BL", "PANEL.BR"], "at": Vector3(0, 0, -0.50), "axis": Vector3.UP, "bumps": [[1.06, 0.19, 0.20]], "front": 0.25, "hard": true},
			"arm_l": {"bones": ["UPPER_ARM.L", "FOREARM.L", "HAND.L"], "at": Vector3(0, 1.775, -0.56), "axis": Vector3.RIGHT, "bumps": [], "front": 0.0, "hard": true},
			"arm_r": {"bones": ["UPPER_ARM.R", "FOREARM.R", "HAND.R"], "at": Vector3(0, 1.775, -0.56), "axis": Vector3.LEFT, "bumps": [], "front": 0.0, "hard": true},
			"leg_l": {"bones": ["FORK.1", "FORK.2"], "at": Vector3(0.122, 0.50, 1.76), "axis": Vector3(0, 0.64966, -0.76023), "bumps": [], "front": 0.0, "hard": true, "reach": 0.105},
			"leg_r": {"bones": ["FORK.1", "FORK.2"], "at": Vector3(-0.122, 0.50, 1.76), "axis": Vector3(0, 0.64966, -0.76023), "bumps": [], "front": 0.0, "hard": true, "reach": 0.105},
		},
		"bands": [
			{"ring": ["arm_l", 0.80, 0.05, 20.0, 385.0]},
			{"ring": ["arm_l", 1.19, -0.05, -40.0, 385.0]},
			{"ring": ["arm_r", 1.17, -0.06, 30.0, 385.0]},
			{"ring": ["leg_r", 0.98, 0.05, -30.0, 385.0]},
			{"ring": ["belly", 1.31, 0.05, 40.0, 390.0]},
			{"ring": ["belly", 1.86, -0.05, -35.0, 390.0]},
			{"ring": ["leg_l", 0.72, 0.05, 25.0, 385.0]},
			{"ring": ["head", 2.41, 0.03, 68.0, 224.0]},
			{"back": [Vector2(-0.26, 1.78), Vector2(0.24, 1.40)]},
			{"back": [Vector2(0.25, 1.74), Vector2(-0.23, 1.43)]},
		],
		"head": {"bones": ["HEAD"], "at": Vector3(0, 0, -0.52), "axis": Vector3.UP},
	},
}
const STEPS := 44                   # 帯の長さ方向の分け方
const ROWS := 3

var _vert: PackedVector3Array
var _nor: PackedVector3Array
var _bones: PackedInt32Array
var _weights: PackedFloat32Array
var _index: PackedInt32Array
var _names: PackedStringArray
var _spec: Dictionary


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()      # -- 06H のように書くと、その人の分だけ
	for tag: String in CASTS:
		if only.is_empty() or tag in only:
			_make(tag)
	print("STAR_TAPE_OK")
	quit()


func _make(tag: String) -> void:
	_spec = CASTS[tag]
	var model: Node = (load("res://assets/cast/cast%s_game.glb" % tag) as PackedScene).instantiate()
	var body: MeshInstance3D
	var gem: MeshInstance3D               # 石の頭（探偵）
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).ends_with("_gem"):
			gem = m
		elif body == null and not (String(m.name).ends_with("_glass") or String(m.name).ends_with("_screen")):      # ロボットの、顔の画面とランプのガラスは別の絵
			body = m
	var arrays: Array = (body.mesh as ArrayMesh).surface_get_arrays(0)
	_vert = arrays[Mesh.ARRAY_VERTEX]
	_nor = arrays[Mesh.ARRAY_NORMAL]
	_bones = arrays[Mesh.ARRAY_BONES]
	_weights = arrays[Mesh.ARRAY_WEIGHTS]
	_index = arrays[Mesh.ARRAY_INDEX]
	_names = PackedStringArray()
	for i in body.skin.get_bind_count():
		_names.append(String(body.skin.get_bind_name(i)))
	var parts: Dictionary = _spec["parts"]
	var shapes := ArrayMesh.new()
	shapes.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var kinds: Array = []
	for part: String in parts:
		for kind: String in ["ham", "full"]:
			kinds.append([part, kind])
			shapes.add_blend_shape("%s_%s" % [kind, part])
	var solid := _solid_centers(float(_spec.get("rigid", 0.0)))
	var moved: Array = []                 # 形ごとの、頂点の動き
	var blends: Array = []
	for k: Array in kinds:
		var pos := PackedVector3Array(_vert)
		var nor := PackedVector3Array(_nor)
		var shift := PackedVector3Array()
		shift.resize(_vert.size())
		for i in _vert.size():
			var w := _weight(i, (parts[k[0]]["bones"] as Array) + (parts[k[0]].get("also", []) as Array))
			if w < 0.001:
				continue
			var p := _vert[i]
			if solid.has(i):
				var push := _swell(solid[i], k[0], k[1]) * w * 1.05       # 伸びた布に、めり込まないように
				shift[i] = push
				pos[i] = p + push
				continue
			var d := _swell(p, k[0], k[1]) * w
			if d.length() < 0.00001:
				continue
			shift[i] = d
			pos[i] = p + d
			var h := 0.004
			var j := Basis(Vector3.RIGHT + (_swell(p + Vector3(h, 0, 0), k[0], k[1]) * w - d) / h, Vector3.UP + (_swell(p + Vector3(0, h, 0), k[0], k[1]) * w - d) / h, Vector3.BACK + (_swell(p + Vector3(0, 0, h), k[0], k[1]) * w - d) / h)
			if absf(j.determinant()) > 0.05:
				nor[i] = (j.inverse().transposed() * _nor[i]).normalized()
		moved.append(shift)
		var b: Array = []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = pos
		b[Mesh.ARRAY_NORMAL] = nor
		if arrays[Mesh.ARRAY_TANGENT] != null:
			b[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
		blends.append(b)
	shapes.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, blends)
	ResourceSaver.save(shapes, "res://assets/cast/cast%s_swell.res" % tag, ResourceSaver.FLAG_COMPRESS)
	if gem != null:                       # 頭の帯は、石の面に巻く：石の三角を、体の後ろに続ける（体の絵そのものには足さない）
		_add_gem(gem, moved)
	_tape(tag, kinds, moved)
	if _spec.has("scrap") or _spec.has("rings"):
		_scrap(tag, arrays, _shards(gem) if gem != null else {})
	model.free()


func _add_gem(gem: MeshInstance3D, moved: Array) -> void:
	var a: Array = (gem.mesh as ArrayMesh).surface_get_arrays(0)
	var first := _vert.size()
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	_vert.append_array(pos)
	_nor.append_array(a[Mesh.ARRAY_NORMAL])
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	for i in bones.size():
		_bones.append(maxi(_names.find(String(gem.skin.get_bind_name(bones[i]))), 0))
	_weights.append_array(a[Mesh.ARRAY_WEIGHTS])
	for i in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
		_index.append(first + i)
	for s in moved.size():
		var shift: PackedVector3Array = moved[s]
		shift.resize(_vert.size())
		moved[s] = shift


# 石のかけら：石の面と、かけらの種どうしの真ん中の面で囲まれた所を、1つずつ形にする
func _shards(gem: MeshInstance3D) -> Dictionary:
	var a: Array = (gem.mesh as ArrayMesh).surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var mid := Vector3.ZERO
	for p in pos:
		mid += p / pos.size()
	var walls: Array[Plane] = []
	for t in ix.size() / 3:
		var wall := Plane(pos[ix[t * 3]], pos[ix[t * 3 + 1]], pos[ix[t * 3 + 2]])
		if wall.normal.length() < 0.5:
			continue
		if wall.is_point_over(mid):
			wall = -wall
		var known := false
		for w in walls:
			known = known or (w.normal.dot(wall.normal) > 0.9995 and absf(w.d - wall.d) < 0.002)
		if not known:
			walls.append(wall)
	var out := {}
	var seeds: Array = _spec["shards"]
	for n in seeds.size():
		var around: Array[Plane] = walls.duplicate()
		for k in seeds.size():
			if k != n:
				var way: Vector3 = ((seeds[k] as Vector3) - (seeds[n] as Vector3)).normalized()
				around.append(Plane(way, ((seeds[k] as Vector3) + (seeds[n] as Vector3)) * 0.5))
		var corners := Geometry3D.compute_convex_mesh_points(around)
		var box := AABB(corners[0], Vector3.ZERO)
		for p in corners:
			box = box.expand(p)
		var at := box.get_center()
		var v := PackedVector3Array()
		var nor := PackedVector3Array()
		for wall in around:
			var ring: Array[Vector3] = []
			for p in corners:
				if absf(wall.distance_to(p)) < 0.0004 and not ring.any(func(q: Vector3) -> bool: return q.distance_to(p) < 0.0004):
					ring.append(p)
			if ring.size() < 3:
				continue
			var heart := Vector3.ZERO
			for p in ring:
				heart += p / ring.size()
			var x := (ring[0] - heart).normalized()
			var y := wall.normal.cross(x)
			ring.sort_custom(func(p: Vector3, q: Vector3) -> bool: return atan2((p - heart).dot(y), (p - heart).dot(x)) > atan2((q - heart).dot(y), (q - heart).dot(x)))
			for i in range(1, ring.size() - 1):
				for p: Vector3 in [ring[0], ring[i], ring[i + 1]]:
					v.append(p - at)
					nor.append(wall.normal)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = nor
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out["GEM%d" % n] = {"mesh": mesh, "at": at, "bone": "FACE", "gem": true}
		print("SHARD ", n, " ", v.size() / 3, " ", box.size)
	return out


# 骨ごとの部品を、真ん中を原点にした、動かない絵にして書き出す
func _scrap(tag: String, arrays: Array, parts: Dictionary) -> void:
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var tangent: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var rings: Dictionary = _spec.get("rings", {})
	for bone: String in (_spec["scrap"] if _spec.has("scrap") else rings.keys()):
		var seen := {}
		var from: Array[int] = []
		var index := PackedInt32Array()
		for t in _index.size() / 3:
			if rings.has(bone):
				if t < int(rings[bone][0]) or t >= int(rings[bone][0]) + int(rings[bone][1]):
					continue
			elif _weight(_index[t * 3], [bone]) + _weight(_index[t * 3 + 1], [bone]) + _weight(_index[t * 3 + 2], [bone]) < 2.4:
				continue
			for q in 3:
				var i := _index[t * 3 + q]
				if not seen.has(i):
					seen[i] = from.size()
					from.append(i)
				index.append(seen[i])
		var box := AABB(_vert[from[0]], Vector3.ZERO)
		for i in from:
			box = box.expand(_vert[i])
		var at := box.get_center()
		var out: Array = []
		out.resize(Mesh.ARRAY_MAX)
		var pos := PackedVector3Array()
		var nor := PackedVector3Array()
		var uvs := PackedVector2Array()
		var tan_ := PackedFloat32Array()
		for i in from:
			pos.append(_vert[i] - at)
			nor.append(_nor[i])
			uvs.append(uv[i])
			if not tangent.is_empty():
				for k in 4:
					tan_.append(tangent[i * 4 + k])
		out[Mesh.ARRAY_VERTEX] = pos
		out[Mesh.ARRAY_NORMAL] = nor
		out[Mesh.ARRAY_TEX_UV] = uvs
		if not tan_.is_empty():
			out[Mesh.ARRAY_TANGENT] = tan_
		out[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		parts[bone] = {"mesh": mesh, "at": at, "bone": rings[bone][2] if rings.has(bone) else bone}
		print("SCRAP ", bone, " ", index.size() / 3, " ", box.size)
	var holder := Resource.new()
	holder.set_meta("parts", parts)
	ResourceSaver.save(holder, "res://assets/cast/cast%s_scrap.res" % tag, ResourceSaver.FLAG_COMPRESS)


# 小さくて固い部品の、頂点 → その部品の真ん中（つながった三角のかたまりごと）
func _solid_centers(size: float) -> Dictionary:
	var out := {}
	if size <= 0.0:
		return out
	var same := {}                        # 同じ所にある頂点（絵の継ぎ目で分かれている）は、ひとつと数える
	var up: Array = []                    # 関数の中から書きかえるので、ふつうの Array
	up.resize(_vert.size())
	for i in _vert.size():
		var key := (_vert[i] * 20000.0).round()
		up[i] = int(same.get_or_add(key, i))
	var root := func(i: int) -> int:
		while up[i] != i:
			up[i] = up[up[i]]
			i = up[i]
		return i
	for t in _index.size() / 3:
		var a: int = root.call(_index[t * 3])
		for q in [1, 2]:
			up[root.call(_index[t * 3 + q])] = a
	var box := {}
	for i in _vert.size():
		var r: int = root.call(i)
		box[r] = (box[r] as AABB).expand(_vert[i]) if box.has(r) else AABB(_vert[i], Vector3.ZERO)
	for i in _vert.size():
		var b: AABB = box[root.call(i)]
		if b.get_longest_axis_size() < size:
			out[i] = b.get_center()
	return out


func _weight(i: int, bones: Array) -> float:
	var sum := 0.0
	for k in 4:
		if _names[_bones[i * 4 + k]] in bones:
			sum += _weights[i * 4 + k]
	return sum


# 帯が食い込む所（1＝帯の真下）
func _pinch(p: Vector3, part: String) -> float:
	var sum := 0.0
	for band: Dictionary in _spec["bands"]:
		if band.has("ring") and str(band["ring"][0]) == part:
			sum = maxf(sum, exp(-pow(_along(p, band["ring"]) / PINCH, 2.0)))
	return sum


# 帯の真ん中から、線の向きにどれだけ離れているか
func _along(p: Vector3, ring: Array) -> float:
	var part: Dictionary = _spec["parts"].get(ring[0], _spec.get(ring[0], {}))
	var axis: Vector3 = part["axis"]
	var rel: Vector3 = p - (part["at"] as Vector3)
	var flat := rel - axis * rel.dot(axis)
	return rel.dot(axis) - float(ring[1]) - float(ring[2]) * (flat.normalized().dot(_side(axis)) if flat.length() > 0.001 else 0.0)


static func _side(axis: Vector3) -> Vector3:
	return Vector3.UP if absf(axis.y) < 0.5 else Vector3.RIGHT


func _swell(p: Vector3, name: String, kind: String) -> Vector3:
	var part: Dictionary = _spec["parts"][name]
	var axis: Vector3 = part["axis"]
	var rel: Vector3 = p - (part["at"] as Vector3)
	var s := rel.dot(axis)
	var flat := rel - axis * s
	var r := flat.length()
	if r < 0.001:
		return Vector3.ZERO
	var out := flat / r
	var size := 0.0
	for b: Array in part["bumps"]:
		size += float(b[2]) * exp(-pow((s - float(b[0])) / float(b[1]), 2.0))
	size *= 1.0 + float(part["front"]) * out.z                       # 腹は前へ多く出る
	size *= smoothstep(0.0, 0.10, r)
	if part.has("within"):
		size *= 1.0 - smoothstep(float(part["within"]) * 0.75, float(part["within"]), r)
	if kind == "ham":
		if part.has("firm"):
			size *= smoothstep(float(part["firm"][0]), float(part["firm"][1]), s)
		var cut := _pinch(p, name)
		return out * (size * 0.52 * (1.0 - cut) - (0.0 if part.get("hard", false) else 0.042 * cut * smoothstep(0.05, 0.12, r)))
	return out * size


# ---- テープ ----

func _tape(tag: String, kinds: Array, moved: Array) -> void:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var index := PackedInt32Array()
	var shift: Array = []
	for k in kinds:
		shift.append([])                  # ふつうの Array（Packed は、as で取り出すと写しになる）
	var ends: Array = []
	var bands: Array = _spec["bands"]
	for n in bands.size():
		var band: Dictionary = bands[n]
		var grid: Array = _ring(band["ring"]) if band.has("ring") else _patch(band["back"])
		var first := pos.size()
		var length := 0.0
		# 三角の表が、体の外を向く回り方（逆だと、光が裏から当たって暗くなる）
		var c0: Dictionary = grid[STEPS / 2][0]
		var outward: bool = ((grid[STEPS / 2 + 1][0]["p"] as Vector3) - (c0["p"] as Vector3)).cross((grid[STEPS / 2][1]["p"] as Vector3) - (c0["p"] as Vector3)).dot(c0["n"]) > 0.0
		for i in STEPS + 1:
			if i > 0:
				length += (grid[i][1]["p"] as Vector3).distance_to(grid[i - 1][1]["p"])
			for row in ROWS:
				var c: Dictionary = grid[i][row]
				pos.append(c["p"])
				var a: Vector3 = (grid[mini(i + 1, STEPS)][row]["p"] as Vector3) - (grid[maxi(i - 1, 0)][row]["p"] as Vector3)
				var b: Vector3 = (grid[i][mini(row + 1, ROWS - 1)]["p"] as Vector3) - (grid[i][maxi(row - 1, 0)]["p"] as Vector3)
				var up := b.cross(a).normalized()
				nor.append(up if up.dot(c["n"]) >= 0.0 else -up)
				uv.append(Vector2(length, float(row) / float(ROWS - 1)))
				uv2.append(Vector2(float(n) + 0.5, float(i) / float(STEPS)))
				# 骨と、ふくらむ動きは、真下の体の三角から写す
				var mix := {}
				var tri: Array = c["tri"]
				for q in 3:
					for k in 4:
						var bone := _bones[int(tri[q]) * 4 + k]
						mix[bone] = float(mix.get(bone, 0.0)) + _weights[int(tri[q]) * 4 + k] * float(c["w"][q])
				var order: Array = mix.keys()
				order.sort_custom(func(x: int, y: int) -> bool: return mix[x] > mix[y])
				var total := 0.0
				for k in 4:
					total += float(mix[order[k]]) if k < order.size() else 0.0
				for k in 4:
					bones.append(int(order[k]) if k < order.size() else 0)
					weights.append(float(mix[order[k]]) / total if k < order.size() else 0.0)
				for s in kinds.size():
					var d := Vector3.ZERO
					for q in 3:
						d += (moved[s] as PackedVector3Array)[int(tri[q])] * float(c["w"][q])
					(shift[s] as Array).append(d)
				if i < STEPS and row < ROWS - 1:
					var at := first + i * ROWS + row
					index.append_array([at, at + 1, at + ROWS, at + 1, at + ROWS + 1, at + ROWS] if outward else [at, at + ROWS, at + 1, at + 1, at + ROWS, at + ROWS + 1])
		# はがれた端を付ける所（帯の途中）
		var hold := int(STEPS * (0.30 if band.has("ring") else 0.45))
		var mid: Dictionary = grid[hold][1]
		var along: Vector3 = ((grid[hold + 1][1]["p"] as Vector3) - (grid[hold - 1][1]["p"] as Vector3)).normalized()
		var part := str(band["ring"][0]) if band.has("ring") else "belly"
		var push := Vector3.ZERO                # まんまるになった時に、押し出される分
		for s in kinds.size():
			if kinds[s] == [part, "full"]:
				push = shift[s][first + hold * ROWS + 1]
		ends.append({"part": part, "push": push, "at": mid["p"], "along": along, "out": nor[first + hold * ROWS + 1], "cut": float(hold) / STEPS, "bone": _names[bones[(first + hold * ROWS + 1) * 4]], "long": length})
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nor
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var blends: Array = []
	for s in kinds.size():
		out.add_blend_shape("%s_%s" % [kinds[s][1], kinds[s][0]])
		var there := PackedVector3Array(pos)
		for i in there.size():
			there[i] += shift[s][i]
		var b: Array = []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = there
		b[Mesh.ARRAY_NORMAL] = nor
		blends.append(b)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, blends)
	out.set_meta("ends", ends)
	ResourceSaver.save(out, "res://assets/cast/cast%s_tape.res" % tag, ResourceSaver.FLAG_COMPRESS)
	print("TAPE ", tag, " verts ", pos.size(), " bands ", bands.size())


# その所の骨が付いた三角だけの、当たり
func _surface(part: Dictionary) -> Array:
	var bones: Array = part["bones"]
	var axis: Vector3 = part["axis"]
	var within: float = part.get("within", INF)
	var faces := PackedVector3Array()
	var from := PackedInt32Array()
	for t in _index.size() / 3:
		var w := 0.0
		for q in 3:
			w += _weight(_index[t * 3 + q], bones)
			var rel: Vector3 = _vert[_index[t * 3 + q]] - (part["at"] as Vector3)
			if (rel - axis * rel.dot(axis)).length() > within:
				w = -9.0
		if w < 1.4:
			continue
		for q in 3:
			faces.append(_vert[_index[t * 3 + q]])
		from.append(t)
	var tm := TriangleMesh.new()
	tm.create_from_faces(faces)
	return [tm, from]


func _cell(hit: Dictionary, from: PackedInt32Array) -> Dictionary:
	var t := from[int(hit["face_index"])]
	var tri := [_index[t * 3], _index[t * 3 + 1], _index[t * 3 + 2]]
	var w := Geometry3D.get_triangle_barycentric_coords(hit["position"], _vert[tri[0]], _vert[tri[1]], _vert[tri[2]])
	return {"p": hit["position"], "n": hit["normal"], "tri": tri, "w": [w.x, w.y, w.z]}


func _ring(ring: Array) -> Array:
	var part: Dictionary = _spec["parts"].get(ring[0], _spec.get(ring[0], {}))
	var axis: Vector3 = part["axis"]
	var side := _side(axis)
	var fore := side.cross(axis).normalized()
	if fore.z < 0.0:
		fore = -fore
	var found := _surface(part)
	var tm: TriangleMesh = found[0]
	var grid: Array = []
	var far: Array = []
	for i in STEPS + 1:
		var a := deg_to_rad(float(ring[3]) + float(ring[4]) * float(i) / STEPS)
		var out: Vector3 = fore * cos(a) + side * sin(a)
		var cells: Array = []
		var rs: Array = []
		for row in ROWS:
			var s: float = float(ring[1]) + float(ring[2]) * out.dot(side) + TAPE_W * (float(row) / (ROWS - 1) - 0.5)
			var mid: Vector3 = (part["at"] as Vector3) + axis * s
			var hit: Dictionary = tm.intersect_ray(mid + out * float(part.get("reach", 0.75)), -out)      # reach＝となりの物に当たらない近さから
			if hit.is_empty():
				push_error("帯が体に当たらない %s %d" % [ring, i])
				hit = {"position": mid + out * 0.2, "normal": out, "face_index": 0}
			var c := _cell(hit, found[1])
			c["mid"] = mid
			c["out"] = out
			cells.append(c)
			rs.append((hit["position"] - mid).dot(out))
		grid.append(cells)
		far.append(rs)
	# 張ったテープは、くぼみに沿わず、まっすぐ渡る
	for pass_i in 40:
		for i in range(1, STEPS):
			for row in ROWS:
				far[i][row] = maxf(far[i][row], (float(far[i - 1][row]) + float(far[i + 1][row])) * 0.5)
	for i in STEPS + 1:
		var turned := float(ring[4]) * float(i) / STEPS
		for row in ROWS:
			var c: Dictionary = grid[i][row]
			c["p"] = (c["mid"] as Vector3) + (c["out"] as Vector3) * (lerpf(far[i][row], maxf(maxf(far[i][0], far[i][1]), far[i][2]), 0.6) + LIFT + (0.008 if turned > 360.0 else 0.0))
	return grid


func _patch(line: Array) -> Array:
	var found := _surface({"bones": _spec["cape"], "at": Vector3.ZERO, "axis": Vector3.UP} if _spec.has("cape") else _spec["parts"]["belly"])
	var tm: TriangleMesh = found[0]
	var a: Vector2 = line[0]
	var b: Vector2 = line[1]
	var across := (b - a).normalized().orthogonal() * TAPE_W
	var grid: Array = []
	var far: Array = []
	for i in STEPS + 1:
		var cells: Array = []
		var rs: Array = []
		for row in ROWS:
			var q := a.lerp(b, float(i) / STEPS) + across * (float(row) / (ROWS - 1) - 0.5)
			var hit: Dictionary = tm.intersect_ray(Vector3(q.x, q.y, -1.6 if _spec.has("cape") else -0.9), Vector3.BACK)
			if hit.is_empty():
				push_error("背中の帯が体に当たらない %s %d" % [line, i])
				hit = {"position": Vector3(q.x, q.y, -0.2), "normal": Vector3.FORWARD, "face_index": 0}
			cells.append(_cell(hit, found[1]))
			rs.append(-float((hit["position"] as Vector3).z))
		grid.append(cells)
		far.append(rs)
	for pass_i in 40:
		for i in range(1, STEPS):
			for row in ROWS:
				far[i][row] = maxf(far[i][row], (float(far[i - 1][row]) + float(far[i + 1][row])) * 0.5)
	for i in STEPS + 1:
		for row in ROWS:
			var c: Dictionary = grid[i][row]
			c["p"] = Vector3(c["p"].x, c["p"].y, -(float(far[i][row]) + LIFT))
	return grid
