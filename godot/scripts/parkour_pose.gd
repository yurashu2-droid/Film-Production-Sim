extends SkeletonModifier3D
## パルクールの姿勢（跳び越える・縁につかまる・よじ登る・滑り込む・転がる・大きく跳ぶ・落ちる）。
## 元の動きのデータには無いので、決めの形（キーポーズ）を並べて、間をつないで作る。描く直前に骨を置き直すだけで、
## 元の動き・体の場所には触らない（体を動かすのは features/parkour.gd）。
## cast_visual.gd の骨組みの子として、いちばん後に付ける（歩きの足・持つ腕より後）。効かせている間は、全部の骨をこちらで決める。
##
## 向きは骨組みの向きで書く：+Z が正面、+Y が上、キャラの右手側が -X。長さは m（中で骨組みの単位へ直す）。
## 決めの形（KEYS）の1つ：
##   t＝動きの中の割合（0〜1）／ root＝体ごとの傾き [前へ, 左右へひねる, 横へ倒す]（度。+ で前へ・左へ・右へ）
##   off＝体ごとのずらし（m）／ body・head＝胴・頭だけの前倒し（度）／ tall＝縦の伸び縮み（1＝そのまま）
##   al・ar＝左右の腕 [上腕の向き, 前腕の向き]／ ll・lr＝左右の脚 [ももの向き, すねの向き]／ gl・gr＝左右の手を縁に当てる強さ（0〜1）
## 腕と頭は、少し遅れて付いてくる（LAG）。

const UNIT := 0.62                 # 骨組みの単位 → m（cast_visual.gd の SCALE）
const LAG_ARM := 0.05              # 腕の遅れ（動きの中の割合）
const LAG_HEAD := 0.08
const BLEND_IN := 0.07             # 効き始め・効き終わりにかける秒
const BLEND_OUT := 0.16
const LOW_UNTIL := 0.7             # 滑り込み：ここまでは寝ている（この先で起き上がる）
const TALL_ROOM := 1.5
const DUCK := {"al": [Vector3(0.45, 0.25, 0.9), Vector3(-0.15, 0.3, 1.0)], "ar": [Vector3(-0.45, 0.25, 0.9), Vector3(0.15, 0.45, 0.9)],
	"ll": [Vector3(0.1, 0.22, 1.0), Vector3(0.03, 0.1, 1.0)], "lr": [Vector3(-0.12, 0.42, 1.0), Vector3(-0.03, 0.0, 1.0)]}          # 滑り込み：物の下での手足（床から見た向き）
const DUCK_GAP := 0.05             # 滑り込み：頭の上に空けておくすき間（m）
const SLIDE_WAIT := 0.55          # 滑り込みが終わったあと、頭が物の下から抜けるのを待つ、いちばん長い秒

const KEYS := {
	# 片手をついて、足を横から回して跳び越える
	"vault": [
		{"t": 0.0, "root": [14, 0, 0], "off": [0, -0.07, 0], "body": 8, "head": -10, "tall": 0.88,
			"al": [[0.35, -0.8, -0.6], [0.1, -0.6, -0.2]], "ar": [[-0.35, -0.5, 0.8], [0, -0.3, 1]],
			"ll": [[0.1, -0.7, 0.7], [0.05, -1, -0.5]], "lr": [[-0.1, -0.9, -0.5], [0, -0.8, -0.7]], "gl": 0, "gr": 0},
		{"t": 0.2, "root": [30, 0, 14], "off": [0, 0.02, 0], "body": 6, "head": -24, "tall": 1.1,
			"al": [[0.6, 0.2, 0.7], [0.3, 0.3, 1]], "ar": [[-0.3, -0.6, 0.9], [0, -0.7, 0.7]],
			"ll": [[0.25, -0.9, -0.5], [0.15, -0.7, -0.9]], "lr": [[0, -0.5, 0.8], [0, -1, -0.2]], "gl": 0, "gr": 1},
		{"t": 0.46, "root": [6, -10, 64], "off": [0.05, 0.05, 0], "body": 0, "head": -8, "tall": 1.0,
			"al": [[0.9, 0.55, 0.1], [0.7, 0.8, 0.1]], "ar": [[-0.35, -1, 0], [-0.1, -1, 0]],
			"ll": [[0.15, -0.75, 0.75], [0.1, -0.9, 0.35]], "lr": [[-0.05, -0.6, 0.9], [0, -0.9, 0.3]], "gl": 0, "gr": 1},
		{"t": 0.74, "root": [-16, 6, 18], "off": [0, 0.03, 0], "body": 4, "head": 6, "tall": 1.08,
			"al": [[0.7, 0.3, 0.7], [0.4, 0.4, 0.9]], "ar": [[-0.6, -0.2, -0.8], [-0.4, -0.2, -1]],
			"ll": [[0.1, -0.55, 0.9], [0.05, -0.75, 0.7]], "lr": [[-0.1, -0.8, 0.5], [0, -1, 0.1]], "gl": 0, "gr": 0},
		{"t": 1.0, "root": [12, 0, 0], "off": [0, -0.1, 0], "body": 12, "head": -14, "tall": 0.84,
			"al": [[0.7, -0.4, -0.5], [0.5, -0.5, 0.2]], "ar": [[-0.7, -0.4, -0.5], [-0.5, -0.5, 0.2]],
			"ll": [[0.12, -0.6, 0.8], [0.05, -1, -0.5]], "lr": [[-0.12, -0.7, 0.5], [0, -1, -0.6]], "gl": 0, "gr": 0}],
	# 縁につかまってから、体を引き上げる（ぶら下がりは hang）
	"climb": [
		{"t": 0.0, "root": [-4, 0, 0], "off": [0, 0, 0], "body": 0, "head": -22, "tall": 1.08,
			"al": [[0.2, 1, 0.3], [0, 1, 0.3]], "ar": [[-0.2, 1, 0.3], [0, 1, 0.3]],
			"ll": [[0.05, -1, 0.1], [0, -1, -0.3]], "lr": [[-0.05, -1, -0.2], [0, -1, -0.5]], "gl": 1, "gr": 1},
		{"t": 0.2, "root": [6, 0, 0], "off": [0, -0.06, 0], "body": 6, "head": -30, "tall": 0.9,
			"al": [[0.3, 0.9, 0.4], [0, 1, 0.3]], "ar": [[-0.3, 0.9, 0.4], [0, 1, 0.3]],
			"ll": [[0.2, -0.3, 1], [0.05, -1, 0.1]], "lr": [[-0.2, -0.5, 0.9], [0, -1, 0]], "gl": 1, "gr": 1},
		{"t": 0.55, "root": [38, 0, 0], "off": [0, 0, 0], "body": 14, "head": -44, "tall": 1.12,
			"al": [[0.6, -0.6, 0.4], [0.1, -1, 0.3]], "ar": [[-0.6, -0.6, 0.4], [-0.1, -1, 0.3]],
			"ll": [[0.15, -0.9, -0.5], [0.1, -0.6, -0.9]], "lr": [[-0.15, -0.7, -0.8], [0, -0.2, -1]], "gl": 1, "gr": 1},
		{"t": 0.78, "root": [26, 0, -6], "off": [0, 0, 0], "body": 16, "head": -30, "tall": 0.95,
			"al": [[0.5, -0.7, 0.6], [0.1, -1, 0.3]], "ar": [[-0.5, -0.7, 0.6], [-0.1, -1, 0.3]],
			"ll": [[0.45, -0.1, 0.9], [0.2, -1, -0.3]], "lr": [[-0.1, -0.9, -0.5], [0, -0.7, -0.8]], "gl": 0.7, "gr": 0.7},
		{"t": 1.0, "root": [4, 0, 0], "off": [0, -0.04, 0], "body": 6, "head": -8, "tall": 1.04,
			"al": [[0.6, -0.8, 0], [0.3, -0.9, 0.3]], "ar": [[-0.6, -0.8, 0], [-0.3, -0.9, 0.3]],
			"ll": [[0.08, -1, 0.3], [0, -1, -0.2]], "lr": [[-0.08, -1, 0.1], [0, -1, -0.1]], "gl": 0, "gr": 0}],
	# 走りながら滑り込む：低く溜める → 足を前へ投げ出して腰から落ちる → 上半身は起こしたまま、片ひざを立て、後ろの手を引きずる → 手で床を押す → 跳ね起きる
	"slide": [
		{"t": 0.0, "root": [26, 0, 0], "off": [0, -0.1, 0], "body": 14, "head": -20, "tall": 0.78,
			"al": [[0.5, -0.6, -0.7], [0.3, -0.5, -0.3]], "ar": [[-0.5, -0.6, 0.7], [-0.3, -0.2, 0.9]],
			"ll": [[0.05, -0.4, 0.95], [0, -0.9, 0.4]], "lr": [[-0.1, -0.9, -0.4], [0, -0.7, -0.8]], "gl": 0, "gr": 0},
		{"t": 0.14, "root": [-40, -12, 10], "off": [0, 0, 0], "body": 6, "head": 16, "tall": 1.22,
			"al": [[0.5, 0.6, 0.8], [0.2, 0.8, 0.7]], "ar": [[-0.7, -0.3, -0.6], [-0.4, -0.7, -0.6]],
			"ll": [[0.1, 0.1, 1], [0.03, 0.06, 1]], "lr": [[-0.35, 0.4, 0.8], [0.1, -0.7, 0.6]], "gl": 0, "gr": 0},
		{"t": 0.4, "root": [-50, 16, 20], "off": [0, 0, 0], "body": 16, "head": 30, "tall": 1.0,
			"al": [[0.75, 0.75, -0.3], [0.6, 0.65, -0.7]], "ar": [[-0.7, -0.6, -0.45], [-0.35, -0.85, -0.5]],
			"ll": [[0.12, 0, 1], [0.05, -0.05, 1]], "lr": [[-0.45, 0.65, 0.55], [0.15, -0.95, 0.35]], "gl": 0, "gr": 0},
		{"t": 0.7, "root": [-42, 26, 22], "off": [0, 0, 0], "body": 22, "head": 24, "tall": 0.9,
			"al": [[0.7, 0.35, 0.5], [0.3, 0.4, 0.9]], "ar": [[-0.6, -0.8, -0.1], [-0.25, -1, -0.1]],
			"ll": [[0.2, 0.15, 1], [0.1, -0.3, 0.9]], "lr": [[-0.4, 0.55, 0.6], [0.1, -1, -0.25]], "gl": 0, "gr": 0},
		{"t": 0.86, "root": [6, 14, 10], "off": [0, 0.04, 0], "body": 22, "head": 0, "tall": 1.16,
			"al": [[0.4, 0.2, 0.9], [0.1, 0.5, 0.9]], "ar": [[-0.5, -0.8, -0.4], [-0.2, -0.9, -0.3]],
			"ll": [[0.1, -0.35, 1], [0, -1, -0.1]], "lr": [[-0.2, -0.7, -0.2], [0, -0.35, -1]], "gl": 0, "gr": 0},
		{"t": 1.0, "root": [24, 0, 0], "off": [0, -0.04, 0], "body": 10, "head": -18, "tall": 0.94,
			"al": [[0.4, -0.7, -0.6], [0.2, -0.6, 0]], "ar": [[-0.4, -0.5, 0.8], [-0.2, 0, 1]],
			"ll": [[0.1, -0.9, -0.3], [0, -0.7, -0.8]], "lr": [[-0.1, -0.35, 0.95], [0, -1, -0.1]], "gl": 0, "gr": 0}],
	# 走り幅跳び（u は上下の速さで決まる：0＝踏み切り 0.5＝頂点 1＝着地の直前）。体ごと前へ投げ出し、宙で足を入れ替えて、両足を前へ振り出す
	"leap": [
		{"t": 0.0, "root": [34, 0, 0], "off": [0, 0, 0], "body": -8, "head": -24, "tall": 1.2,
			"al": [[0.3, 0.75, 0.9], [0.1, 0.8, 0.8]], "ar": [[-0.6, -0.3, -0.9], [-0.4, -0.1, -1]],
			"ll": [[0.1, -0.95, -0.5], [0.05, -0.9, -0.6]], "lr": [[-0.1, 0.2, 1], [0, -0.9, 0.2]], "gl": 0, "gr": 0},
		{"t": 0.3, "root": [26, 12, -8], "off": [0, 0.03, 0], "body": -10, "head": -22, "tall": 1.08,
			"al": [[0.9, 0.7, 0.2], [0.8, 0.9, -0.1]], "ar": [[-1, 0.15, -0.3], [-0.9, 0.4, -0.4]],
			"ll": [[0.15, -0.3, -1], [0.1, 0.3, -1]], "lr": [[-0.12, 0.1, 1], [0, -0.1, 1]], "gl": 0, "gr": 0},
		{"t": 0.6, "root": [4, -12, 6], "off": [0, 0.03, 0], "body": 4, "head": -8, "tall": 0.96,
			"al": [[0.8, 0.5, -0.5], [0.7, 0.6, -0.6]], "ar": [[-0.8, 0.8, 0.4], [-0.5, 1, 0.5]],
			"ll": [[0.15, 0.05, 1], [0.05, -0.5, 0.8]], "lr": [[-0.15, -0.7, -0.7], [-0.05, -0.1, -1]], "gl": 0, "gr": 0},
		{"t": 0.84, "root": [-20, 0, 0], "off": [0, 0, 0], "body": 26, "head": 6, "tall": 0.96,
			"al": [[0.4, 0.4, 1], [0.2, 0.3, 1]], "ar": [[-0.4, 0.5, 1], [-0.2, 0.4, 1]],
			"ll": [[0.15, 0.2, 1], [0.05, -0.1, 1]], "lr": [[-0.15, 0.1, 1], [-0.05, -0.2, 1]], "gl": 0, "gr": 0},
		{"t": 1.0, "root": [-8, 0, 0], "off": [0, 0, 0], "body": 18, "head": 0, "tall": 1.12,
			"al": [[0.6, 0.1, 0.9], [0.4, 0, 1]], "ar": [[-0.6, 0.1, 0.9], [-0.4, 0, 1]],
			"ll": [[0.1, -0.6, 0.8], [0.05, -0.85, 0.55]], "lr": [[-0.1, -0.7, 0.7], [0, -0.9, 0.45]], "gl": 0, "gr": 0}],
	# 転がる：形は丸まったまま、体ごと1回転（回りは _tumble が決める）
	"roll": [
		{"t": 0.0, "root": [0, 0, 0], "off": [0, -0.12, 0], "body": 24, "head": 6, "tall": 0.74,
			"al": [[0.4, -0.5, 0.9], [0, -0.6, 0.9]], "ar": [[-0.4, -0.5, 0.9], [0, -0.6, 0.9]],
			"ll": [[0.2, -0.35, 1], [0.05, -1, -0.6]], "lr": [[-0.2, -0.35, 1], [-0.05, -1, -0.6]], "gl": 0, "gr": 0},
		{"t": 0.2, "root": [0, 0, 0], "off": [0, 0, 0], "body": 36, "head": 34, "tall": 0.86,
			"al": [[0.45, -0.7, 0.8], [-0.5, -0.4, 0.8]], "ar": [[-0.45, -0.7, 0.8], [0.5, -0.4, 0.8]],
			"ll": [[0.2, 0.35, 1], [0.05, -0.9, -0.6]], "lr": [[-0.2, 0.35, 1], [-0.05, -0.9, -0.6]], "gl": 0, "gr": 0},
		{"t": 0.74, "root": [0, 0, 0], "off": [0, 0, 0], "body": 34, "head": 30, "tall": 0.88,
			"al": [[0.45, -0.7, 0.8], [-0.4, -0.4, 0.8]], "ar": [[-0.45, -0.7, 0.8], [0.4, -0.4, 0.8]],
			"ll": [[0.2, 0.3, 1], [0.05, -0.9, -0.5]], "lr": [[-0.2, 0.2, 1], [-0.05, -0.9, -0.5]], "gl": 0, "gr": 0},
		{"t": 1.0, "root": [0, 0, 0], "off": [0, -0.05, 0], "body": 10, "head": -14, "tall": 1.06,
			"al": [[0.8, -0.2, 0.3], [0.7, 0.2, 0.5]], "ar": [[-0.8, -0.2, 0.3], [-0.7, 0.2, 0.5]],
			"ll": [[0.12, -0.6, 0.8], [0, -1, -0.4]], "lr": [[-0.12, -0.9, -0.3], [0, -0.7, -0.7]], "gl": 0, "gr": 0}],
	# ---- 殺陣（features/fight.gd）。当たる瞬間は STRIKE ----
	# 右のこぶし：体ごと後ろへひねって溜める → 踏み込んで、こぶしが飛び出す → 振り切って、しばらく止まる
	"punch": [
		{"t": 0.0, "root": [4, -8, 0], "off": [0, -0.03, 0], "body": 4, "head": -4, "tall": 0.97,
			"al": [[0.4, -0.6, 0.6], [-0.1, 0.6, 0.8]], "ar": [[-0.4, -0.7, 0.4], [0.1, 0.6, 0.8]],
			"ll": [[0.12, -0.9, 0.4], [0, -1, -0.1]], "lr": [[-0.12, -0.9, -0.3], [0, -0.9, -0.3]], "gl": 0, "gr": 0},
		{"t": 0.24, "root": [-20, -58, -8], "off": [0, -0.05, -0.12], "body": -4, "head": 10, "tall": 0.86,
			"al": [[0.35, 0.1, 1], [0, 0.3, 1]], "ar": [[-0.7, 0.1, -0.9], [-0.1, 0.5, -0.9]],
			"ll": [[0.15, -0.55, 0.85], [0, -1, 0.1]], "lr": [[-0.2, -0.8, -0.2], [0, -0.8, -0.6]], "gl": 0, "gr": 0},
		{"t": 0.34, "root": [6, -10, 0], "off": [0, -0.03, 0.02], "body": 6, "head": 0, "tall": 1.0,
			"al": [[0.8, -0.1, 0.6], [0.3, 0.1, 0.9]], "ar": [[-1, 0.1, 0.0], [-0.7, 0.2, 0.7]],
			"ll": [[0.12, -0.7, 0.7], [0, -1, 0]], "lr": [[-0.2, -0.8, -0.5], [0, -0.7, -0.8]], "gl": 0, "gr": 0.2},
		{"t": 0.42, "root": [13, 46, 4], "off": [0, -0.02, 0.24], "body": 4, "head": -6, "tall": 1.08,
			"al": [[0.7, -0.4, -0.7], [0.3, -0.2, 0.5]], "ar": [[-0.1, 0.1, 1], [0, 0.1, 1]],
			"ll": [[0.1, -0.5, 0.9], [0, -1, 0]], "lr": [[-0.2, -0.7, -0.9], [-0.1, -0.5, -1]], "gl": 0, "gr": 1},
		{"t": 0.64, "root": [16, 52, 7], "off": [0, -0.04, 0.26], "body": 6, "head": -8, "tall": 1.0,
			"al": [[0.7, -0.5, -0.8], [0.4, -0.2, 0.2]], "ar": [[-0.1, 0.1, 1], [0, 0.1, 1]],
			"ll": [[0.1, -0.45, 0.9], [0, -1, 0]], "lr": [[-0.2, -0.7, -0.9], [-0.1, -0.5, -1]], "gl": 0, "gr": 1},
		{"t": 1.0, "root": [2, 6, 0], "off": [0, -0.02, 0], "body": 2, "head": -2, "tall": 1.0,
			"al": [[0.4, -0.8, 0.4], [-0.1, 0.1, 1]], "ar": [[-0.4, -0.8, 0.3], [0.1, 0, 1]],
			"ll": [[0.1, -1, 0.2], [0, -1, -0.1]], "lr": [[-0.1, -1, -0.1], [0, -1, -0.2]], "gl": 0, "gr": 0}],
	# 突き上げる：深くしゃがんで溜める → 伸び上がって、体が浮くほど突き上げる
	"upper": [
		{"t": 0.0, "root": [6, -6, 0], "off": [0, -0.03, 0], "body": 4, "head": -4, "tall": 0.96,
			"al": [[0.4, -0.6, 0.6], [-0.1, 0.6, 0.8]], "ar": [[-0.4, -0.7, 0.4], [0.1, 0.5, 0.8]],
			"ll": [[0.12, -0.9, 0.4], [0, -1, -0.1]], "lr": [[-0.12, -0.9, -0.2], [0, -0.9, -0.3]], "gl": 0, "gr": 0},
		{"t": 0.3, "root": [18, -46, 6], "off": [0, -0.1, -0.06], "body": 12, "head": -18, "tall": 0.78,
			"al": [[0.5, -0.1, 0.9], [0.1, 0.4, 0.9]], "ar": [[-0.7, -0.35, -0.7], [-0.3, -0.35, -0.6]],
			"ll": [[0.35, -0.15, 1], [0.1, -1, -0.4]], "lr": [[-0.4, -0.3, 0.7], [-0.1, -0.9, -0.7]], "gl": 0, "gr": 0},
		{"t": 0.46, "root": [2, 40, 4], "off": [0, 0.03, 0.24], "body": -4, "head": -18, "tall": 1.24,
			"al": [[0.6, -0.7, -0.5], [0.3, -0.7, 0.2]], "ar": [[-0.1, 0.6, 0.9], [0, 1, 0.5]],
			"ll": [[0.1, -1, 0.3], [0, -1, 0]], "lr": [[-0.1, -1, -0.3], [0, -0.9, -0.5]], "gl": 0, "gr": 1},
		{"t": 0.55, "root": [-3, 45, 5], "off": [0, 0.05, 0.22], "body": -6, "head": -20, "tall": 1.2,
			"al": [[0.6, -0.7, -0.5], [0.3, -0.7, 0.2]], "ar": [[-0.1, 0.7, 0.8], [0, 1, 0.4]],
			"ll": [[0.1, -1, 0.3], [0, -1, 0]], "lr": [[-0.1, -1, -0.2], [0, -0.9, -0.5]], "gl": 0, "gr": 1},
		{"t": 0.72, "root": [-18, 58, 6], "off": [0, 0.08, 0.1], "body": -10, "head": -26, "tall": 1.14,
			"al": [[0.7, -0.6, -0.5], [0.4, -0.7, 0]], "ar": [[-0.15, 1, 0.4], [0, 1, 0.1]],
			"ll": [[0.1, -1, 0.2], [0, -1, -0.2]], "lr": [[-0.1, -0.8, 0.5], [0, -0.9, -0.6]], "gl": 0, "gr": 0},
		{"t": 1.0, "root": [2, 4, 0], "off": [0, -0.02, 0], "body": 2, "head": -2, "tall": 0.98,
			"al": [[0.4, -0.8, 0.4], [-0.1, 0.1, 1]], "ar": [[-0.4, -0.8, 0.3], [0.1, 0, 1]],
			"ll": [[0.1, -1, 0.2], [0, -1, -0.1]], "lr": [[-0.1, -1, -0.1], [0, -1, -0.2]], "gl": 0, "gr": 0}],
	# のけぞる：頭が先にはじけて、体があとから付いてくる → よろけて → 前かがみで、ほおを押さえる
	"reel": [
		{"t": 0.0, "root": [2, 0, 0], "off": [0, 0, 0], "body": 4, "head": 4, "tall": 0.96,
			"al": [[0.4, -0.8, 0.3], [0.1, -0.2, 1]], "ar": [[-0.4, -0.8, 0.3], [-0.1, -0.2, 1]],
			"ll": [[0.1, -1, 0.1], [0, -1, -0.1]], "lr": [[-0.1, -1, -0.1], [0, -1, -0.2]], "gl": 0, "gr": 0},
		{"t": 0.07, "root": [-8, 34, -6], "off": [0, 0, -0.04], "body": -6, "head": -44, "tall": 0.9,
			"al": [[0.5, -0.1, 1], [0.2, 0.1, 1]], "ar": [[-0.5, 0, 1], [-0.2, 0.2, 1]],
			"ll": [[0.12, -0.9, 0.5], [0, -1, 0]], "lr": [[-0.12, -0.9, -0.3], [0, -0.9, -0.4]], "gl": 0, "gr": 0},
		{"t": 0.24, "root": [-34, 78, -18], "off": [0, 0, -0.14], "body": -20, "head": -34, "tall": 1.14,
			"al": [[1, 0.6, 0.2], [0.8, 0.9, 0]], "ar": [[-0.9, 0.7, 0.5], [-0.6, 1, 0.4]],
			"ll": [[0.15, -0.5, 0.9], [0.05, -0.8, 0.6]], "lr": [[-0.15, -0.8, -0.7], [0, -0.8, -0.7]], "gl": 0, "gr": 0},
		{"t": 0.44, "root": [-18, 50, 16], "off": [0, 0, -0.06], "body": -8, "head": -4, "tall": 0.96,
			"al": [[0.9, 0.1, -0.5], [0.8, -0.2, -0.3]], "ar": [[-1, 0.2, 0.2], [-0.9, -0.1, 0.4]],
			"ll": [[0.2, -0.8, -0.6], [0, -0.8, -0.7]], "lr": [[-0.2, -0.7, 0.7], [0, -1, 0]], "gl": 0, "gr": 0},
		{"t": 0.7, "root": [26, 10, -6], "off": [0, -0.06, 0], "body": 18, "head": 18, "tall": 0.88,
			"al": [[0.6, -0.4, 0.7], [-0.7, 0.9, 0]], "ar": [[-0.6, -0.8, -0.3], [-0.3, -0.7, 0.5]],
			"ll": [[0.2, -0.7, 0.6], [0, -1, -0.3]], "lr": [[-0.2, -0.8, -0.4], [0, -0.7, -0.7]], "gl": 0, "gr": 0},
		{"t": 1.0, "root": [2, 0, 0], "off": [0, 0, 0], "body": 4, "head": 0, "tall": 1.02,
			"al": [[0.4, -0.9, 0.2], [0.1, -0.7, 0.6]], "ar": [[-0.4, -0.9, 0.2], [-0.1, -0.7, 0.6]],
			"ll": [[0.1, -1, 0.1], [0, -1, -0.1]], "lr": [[-0.1, -1, 0], [0, -1, -0.1]], "gl": 0, "gr": 0}],
	# 後ろへ吹っ飛ぶ：体が「く」の字に折れて飛ぶ（手足は置いていかれる）→ 背中から落ちて、足がはね上がる → のびる → 起き上がる
	"blown": [
		{"t": 0.0, "root": [0, 0, 0], "off": [0, 0, 0], "body": 26, "head": 16, "tall": 0.84,
			"al": [[0.4, -0.2, 1], [0.1, 0, 1]], "ar": [[-0.4, -0.2, 1], [-0.1, 0, 1]],
			"ll": [[0.12, -0.8, 0.6], [0, -0.9, 0.4]], "lr": [[-0.12, -0.8, 0.5], [0, -0.9, 0.3]], "gl": 0, "gr": 0},
		{"t": 0.12, "root": [-36, 0, 8], "off": [0, 0.06, 0], "body": 34, "head": 26, "tall": 1.16,
			"al": [[0.3, 0.3, 1], [0.1, 0.4, 1]], "ar": [[-0.3, 0.1, 1], [-0.1, 0.1, 1]],
			"ll": [[0.15, -0.05, 1], [0.05, 0.1, 1]], "lr": [[-0.15, -0.25, 1], [-0.05, -0.1, 1]], "gl": 0, "gr": 0},
		{"t": 0.29, "root": [-84, 0, 14], "off": [0, 0.04, 0], "body": 12, "head": -10, "tall": 1.08,
			"al": [[0.6, 0.9, 0.5], [0.4, 0.9, 0.7]], "ar": [[-0.7, 0.7, 0.7], [-0.4, 0.8, 0.8]],
			"ll": [[0.2, 0.5, 0.9], [0.05, 0.3, 1]], "lr": [[-0.2, 0.25, 1], [-0.05, 0.1, 1]], "gl": 0, "gr": 0},
		{"t": 0.37, "root": [-94, 0, 4], "off": [0, 0, 0], "body": 2, "head": -20, "tall": 0.78,
			"al": [[1, 0.1, -0.2], [1, -0.1, -0.1]], "ar": [[-1, 0.1, -0.2], [-1, -0.1, -0.1]],
			"ll": [[0.25, 0.9, 0.6], [0.1, 0.9, 0.5]], "lr": [[-0.25, 0.8, 0.7], [-0.1, 0.7, 0.7]], "gl": 0, "gr": 0},
		{"t": 0.5, "root": [-88, 0, -4], "off": [0, 0, 0], "body": 0, "head": 4, "tall": 1.08,
			"al": [[1, 0, -0.5], [0.9, 0, -0.7]], "ar": [[-1, 0, -0.4], [-0.9, 0, -0.6]],
			"ll": [[0.3, 0.05, 1], [0.15, -0.1, 1]], "lr": [[-0.3, 0.2, 1], [-0.15, 0, 1]], "gl": 0, "gr": 0},
		{"t": 0.7, "root": [-90, 0, 0], "off": [0, 0, 0], "body": 2, "head": 0, "tall": 1.0,
			"al": [[1, 0, -0.4], [1, 0, -0.5]], "ar": [[-1, 0, -0.3], [-1, 0, -0.4]],
			"ll": [[0.3, -0.02, 1], [0.15, -0.05, 1]], "lr": [[-0.25, 0.7, 0.8], [-0.05, -0.8, 0.5]], "gl": 0, "gr": 0},
		{"t": 0.87, "root": [-34, 10, 10], "off": [0, 0, 0], "body": 34, "head": 14, "tall": 0.9,
			"al": [[0.6, -0.4, 0.8], [0.1, 0, 1]], "ar": [[-0.7, -0.7, -0.6], [-0.2, -1, -0.2]],
			"ll": [[0.2, 0.3, 1], [0.05, -0.9, 0.3]], "lr": [[-0.25, 0.1, 1], [-0.05, -1, -0.3]], "gl": 0, "gr": 0},
		{"t": 1.0, "root": [14, 0, 0], "off": [0, -0.06, 0], "body": 14, "head": -8, "tall": 0.92,
			"al": [[0.5, -0.7, 0.3], [0.2, -0.5, 0.8]], "ar": [[-0.5, -0.7, 0.3], [-0.2, -0.5, 0.8]],
			"ll": [[0.15, -0.7, 0.6], [0, -1, -0.3]], "lr": [[-0.15, -0.8, 0.3], [0, -0.9, -0.5]], "gl": 0, "gr": 0}],
}
# 殺陣の動き → [長さ（秒）, こぶしが届く瞬間（動きの中の割合。受ける側は 0）]
const FIGHT := {"punch": [0.66, 0.42], "upper": [0.74, 0.46], "reel": [1.0, 0.0], "blown": [1.3, 0.0]}
const BLOWN_LAND := 0.35            # 吹っ飛ぶ：ここから先は、背中が床に着いている

var mode := ""                      # いまの動き（""＝効かせない）
var u := 0.0                        # 動きの中の割合（0〜1）
var clock := 0.0                    # 動き出してからの秒（足をばたつかせる・腕を回す周期に使う）
var grips: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]        # 手を当てる所（左・右。ワールド）
var side := 1.0                     # 跳び越える時に足を回す側（1＝左 -1＝右。-1 は左右を入れ替える）
var weight := 0.0                   # 効いている強さ（0〜1。出入りは自動）
var tall := 1.0                     # いまの縦の伸び縮み（確認用）

var fist := Vector3.ZERO             # 殺陣：こぶしの場所（ワールド。いちばん新しく描いた形）

var _was := ""
var _low := 1.0                     # 滑り込み：見せている割合（物の下では、LOW_UNTIL で待つ）
var _duck := 0.0                    # 滑り込み：寝かせている割合（0＝上半身を起こした形 1＝背中を床に付けた形）。頭の上の高さに、ちょうど入るだけ寝る
var _duck_v := 0.0                  # その速さ（抜けたあと、勢いで少し起きすぎる）
static var _rear_cache := {}        # キャラ → 寝た時に、頭がどこまで後ろへ伸びるか（m）
static var _tops_cache := {}        # キャラ → 寝かせた割合ごとの、体のてっぺんの高さ（m）
var _after := 0.0                   # 滑り込みが終わってからの秒
var _vis: Node3D                    # 絵の持ち主（足元が、床の高さ）
var _tall := 1.5                    # 立っている時の、絵のてっぺんの高さ（m）
var _hull: Array = []               # 体の外側の点：[[骨, 骨から見た位置], ...]（床に着ける高さを測る）
static var _hull_cache := {}        # キャラ → _hull
var _part: PackedInt32Array = []    # _hull の1つずつが、体のどこか（0＝胴・頭 1＝左足 2＝右足）
var _key := ""
var _stout := 0.0                   # 胴の太さ（0＝細い 1＝ずんぐり）。太い体は、深く寝ないと、のけぞって立っているように見える
var scrape := 0.0                   # 滑り込み：床をこすっている強さ（0＝こすっていない）。土煙（features/parkour.gd）が見る
var heel := Vector3.ZERO            # その時の、前へ伸ばした足のかかと（ワールド）
var drag := Vector3.ZERO            # 引きずっている手（ワールド）


func setup(vis: Node3D) -> void:
	_vis = vis
	var s: Skeleton3D = vis.skel
	_key = "%s/%d" % [vis.tag, s.get_bone_count()]          # 偽物の人形は、同じキャラでも骨の数がちがう（顔の骨が無い）
	var key := _key
	if not _hull_cache.has(key):
		_hull_cache[key] = _read_hull(s, vis._model)
	_hull = _hull_cache[key]
	_part.clear()
	for row: Array in _hull:
		var name := s.get_bone_name(int(row[0]))
		_part.append((1 if name.ends_with(".L") else 2) if name.contains("THIGH") or name.contains("SHIN") or name.contains("FOOT") or name.contains("TOE") else 0)
	_tall = 0.0
	var wide := 0.0
	for i in _hull.size():
		var at := s.get_bone_global_rest(int(_hull[i][0])) * (_hull[i][1] as Vector3)
		_tall = maxf(_tall, at.y * UNIT)
		if _part[i] == 0 and at.y * UNIT < 0.9:
			wide = maxf(wide, absf(at.x) * UNIT)
	_stout = smoothstep(0.24, 0.36, wide) * (1.0 - 0.75 * smoothstep(0.6, 0.72, wide))          # 広がったスカートは、寝かせすぎない（すそが、前から開いて見える）
	active = true
	influence = 0.0


# 体の外側の点を、骨ごとに少しずつ選ぶ（26 の向きで、いちばん出ている頂点）。腕は入れない（床に着けるのは、胴・頭・脚）
static func _read_hull(s: Skeleton3D, model: Node3D) -> Array:
	var best := {}                  # 骨 → 向きごとの [出ている量, 骨から見た位置]
	var ways: Array[Vector3] = []
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for z in [-1, 0, 1]:
				if x != 0 or y != 0 or z != 0:
					ways.append(Vector3(x, y, z).normalized())
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null or mesh.mesh == null:
			continue
		var bones := PackedInt32Array()
		for i in mesh.skin.get_bind_count():
			var b := mesh.skin.get_bind_bone(i)
			bones.append(b if b >= 0 else s.find_bone(mesh.skin.get_bind_name(i)))
		for k in mesh.mesh.get_surface_count():
			var data := mesh.mesh.surface_get_arrays(k)
			var spots: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var who: PackedInt32Array = data[Mesh.ARRAY_BONES]
			var much: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
			if spots.is_empty() or who.is_empty():
				continue
			var per := who.size() / spots.size()
			for v in range(0, spots.size(), maxi(spots.size() / 6000, 1)):
				var top := 0
				for w in per:
					if much[v * per + w] > much[v * per + top]:
						top = w
				var bind := who[v * per + top]
				var bone := bones[bind]
				var name := s.get_bone_name(bone)
				if name.contains("ARM") or name.contains("HAND") or name.contains("FINGER") or name.contains("THUMB") or name.contains("JAW_") or name == "PROP":
					continue
				var at := mesh.skin.get_bind_pose(bind) * spots[v]
				if not best.has(bone):
					best[bone] = {}
				for w in ways.size():
					var far := at.dot(ways[w])
					if not best[bone].has(w) or far > float(best[bone][w][0]):
						best[bone][w] = [far, at]
	var out: Array = []
	for bone: int in best:
		for w: int in best[bone]:
			out.append([bone, best[bone][w][1]])
	return out


func _name() -> String:
	return _key


# いまの形の、いちばん低い所（骨組みの単位）。part：体のどこを見るか（-1＝全部 0＝胴・頭 1＝左足 2＝右足）
func _lowest(s: Skeleton3D, part := -1) -> float:
	var low := INF
	for i in _hull.size():
		if part < 0 or _part[i] == part:
			low = minf(low, (s.get_bone_global_pose(int(_hull[i][0])) * (_hull[i][1] as Vector3)).y)
	return 0.0 if low == INF else low


# 床の高さ（骨組みの単位）。歩き・走りの足合わせが、骨組みごと上げ下げしている事がある（cast_visual.gd の ground_lift・leg_stride.gd）ので、その分も入れる
func _floor(s: Skeleton3D) -> float:
	return (s.global_transform.affine_inverse() * _vis.global_position).y if is_instance_valid(_vis) else 0.0


# 動きを始める。hands：手を当てる所（左・右。ワールド）
func start(what: String, hands: Array = [], from_side: float = 1.0) -> void:
	mode = what
	_was = what
	u = 0.0
	clock = 0.0
	side = from_side
	for i in mini(hands.size(), 2):
		grips[i] = hands[i]


func stop() -> void:
	mode = ""


func _process(delta: float) -> void:
	clock += delta
	if _was == "slide":
		# 頭の上に物がある間は、寝たまま（起き上がると、めり込む）。抜けたら、すばやく追いつく
		var above := _above()
		var under := above < TALL_ROOM
		var room := LOW_UNTIL if u > LOW_UNTIL and under else 1.0
		_after = 0.0 if mode == "slide" else _after + delta
		under = under and _after < SLIDE_WAIT
		var want := _need(above) if under else 0.0
		var dt := minf(delta, 0.03)
		_duck_v += ((want - _duck) * (420.0 if want > _duck else 190.0) - _duck_v * (34.0 if want > _duck else 13.0)) * dt
		_duck = clampf(_duck + _duck_v * dt, -0.3, 1.0)
		if _duck >= 1.0:
			_duck_v = minf(_duck_v, 0.0)
		if under and mode == "":          # 滑り終わっても、頭が抜けるまでは起きない（足のほうが、先に抜ける）
			return
		_low = u if u <= LOW_UNTIL else minf(move_toward(maxf(_low, LOW_UNTIL), u, delta * 5.0), room)
	weight = move_toward(weight, 1.0 if mode != "" else 0.0, delta / (BLEND_IN if mode != "" else BLEND_OUT))
	influence = weight * weight * (3.0 - 2.0 * weight)
	if weight <= 0.0:
		_was = ""


func _process_modification() -> void:
	var s := get_skeleton()
	if s == null or _was == "" or influence <= 0.0:
		return
	var key := _was
	if key == "slide" and is_instance_valid(_vis) and is_instance_valid(_vis._model):
		# 走りの足合わせ（leg_stride.gd）は、加速に合わせてモデルごと傾ける。寝ている間に傾くと、頭が持ち上がって上の物へめり込む
		var model: Node3D = _vis._model
		model.rotation *= 1.0 - influence
		model.position = Vector3(model.position.x * (1.0 - influence), model.position.y, model.position.z * (1.0 - influence))
	if key == "slide" and not _tops_cache.has(_name()):
		_read_tops(s)
	var pose: Dictionary
	if key == "hang":
		pose = _hang()
	elif key == "fall":
		pose = _fall()
	else:
		pose = _sample(key)
	_apply(s, pose)


# 頭の上の、いちばん低い物の高さ（床から m。TALL_ROOM より上は見ない＝INF）。頭は足より後ろ、体は前へ滑っていくので、少し後ろと、すぐ先も見る
func _above() -> float:
	var s := get_skeleton()
	var low := INF
	if s == null or not s.is_inside_tree():
		return low
	var ahead := s.global_basis.z.slide(Vector3.UP).normalized()
	var ground := _vis.global_position.y
	var far := 1.25
	var rear := -(float(_rear_cache.get(_name(), _tall)) + 0.3)          # 頭が抜けたら、すぐ起きる（長く見ると、もう何も無いのに寝たまま滑る）
	while far > rear:
		var at := Vector3(s.global_position.x, ground, s.global_position.z) + ahead * far
		far -= 0.35
		var hit := s.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 0.3, 0.0), at + Vector3(0.0, TALL_ROOM, 0.0), 1 | 2 | 4))
		if not hit.is_empty():
			low = minf(low, (hit.position as Vector3).y - ground)
	return low


# その高さに入るには、どれだけ寝ればいいか（頭の大きいキャラ・首の長いキャラほど、深く寝る）
func _need(above: float) -> float:
	var tops: Array = _tops_cache.get(_name(), [])
	for i in tops.size():
		if float(tops[i]) <= above - DUCK_GAP:
			if i == 0:
				return 0.0
			var k := clampf((float(tops[i - 1]) - (above - DUCK_GAP)) / maxf(float(tops[i - 1]) - float(tops[i]), 0.001), 0.0, 1.0)
			return (float(i - 1) + k) / float(tops.size() - 1)
	return 1.0


# 寝かせた割合ごとに、形を作って、てっぺんの高さを測る（キャラごとに1回だけ）
func _read_tops(s: Skeleton3D) -> void:
	var keep := [u, _low, _duck]
	var tops: Array = []
	var rear := 0.0
	for i in 6:
		u = 0.4
		_low = 0.4
		_duck = float(i) / 5.0
		_apply(s, _sample("slide"))
		var top := -INF
		for row: Array in _hull:
			var p: Vector3 = s.get_bone_global_pose(int(row[0])) * (row[1] as Vector3)
			top = maxf(top, p.y)
			rear = maxf(rear, -p.z * UNIT)
		tops.append((top - _floor(s)) * UNIT)
	_tops_cache[_name()] = tops
	_rear_cache[_name()] = rear
	u = keep[0]
	_low = keep[1]
	_duck = keep[2]
	scrape = 0.0


# ---- 形を決める ----

# 決めの形の間をつなぐ。腕と頭は、少し前の時刻の形（遅れて付いてくる）
func _sample(key: String) -> Dictionary:
	var now := minf(u, _low) if key == "slide" else u
	var out := _at(key, now)
	var arms := _at(key, maxf(now - LAG_ARM, 0.0))
	var head := _at(key, maxf(now - LAG_HEAD, 0.0))
	# 手を縁に当てている間は、遅らせない（手が縁からずれる）
	if float(out.gl) + float(out.gr) < 0.5:
		out.al = arms.al
		out.ar = arms.ar
	out.head = head.head
	out.spin = _tumble(u) if key == "roll" else 0.0
	if key == "slide":
		# 地面のでこぼこを拾って、がたがた揺れる（滑り始めに強く、遅くなると止む）
		var rough := smoothstep(0.1, 0.2, now) * (1.0 - smoothstep(0.4, 0.8, now))
		out.root += Vector3(sin(clock * 71.0) * 2.4, 0.0, sin(clock * 53.0) * 3.0) * rough
		out.head += sin(clock * 71.0 - 1.1) * 4.0 * rough
		# 胴の太いキャラは、深く寝て、腰を横へひねる（足と靴の裏が、よく見える）
		var lying := smoothstep(20.0, 40.0, -(out.root as Vector3).x) * _stout
		out.root += Vector3(-20.0, 6.0, 8.0) * lying
		out.body = lerpf(float(out.body), 6.0, lying)
		out.head += 6.0 * lying
		# 物の下：入るだけ寝る。いちばん低い所では、背中を床に付けて、上を見る。抜けた勢いで、少し起きすぎる（_duck が、0 より小さい）
		out.root = (out.root as Vector3).lerp(Vector3(-86.0, 0.0, 4.0), _duck)
		out.body = lerpf(float(out.body), -4.0, _duck)
		out.head = lerpf(float(out.head), 2.0, _duck)
		out.tall = lerpf(float(out.tall), 1.34, maxf(_duck, 0.0))          # 細く伸びて、すべり抜ける（広いスカートも、すぼまる）
		var tuck := clampf(_duck * 1.5, 0.0, 1.0)                          # 上げた腕・立てたひざは、体より先に引っ込める
		for limb: String in DUCK:
			out[limb] = _pair_v(out[limb], DUCK[limb], tuck)
	return out


func _at(key: String, at: float) -> Dictionary:
	var list: Array = KEYS[key]
	var a: Dictionary = list[0]
	var b: Dictionary = list[list.size() - 1]
	for i in list.size() - 1:
		if at >= float(list[i].t) and at <= float(list[i + 1].t):
			a = list[i]
			b = list[i + 1]
			break
	if at >= float(b.t):
		a = b
	var k := 0.0 if a == b else clampf((at - float(a.t)) / maxf(float(b.t) - float(a.t), 0.001), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	return {"root": _v(a.root).lerp(_v(b.root), k), "off": _v(a.off).lerp(_v(b.off), k),
		"body": lerpf(a.body, b.body, k), "head": lerpf(a.head, b.head, k), "tall": lerpf(a.tall, b.tall, k),
		"al": _pair(a.al, b.al, k), "ar": _pair(a.ar, b.ar, k), "ll": _pair(a.ll, b.ll, k), "lr": _pair(a.lr, b.lr, k),
		"gl": lerpf(a.gl, b.gl, k), "gr": lerpf(a.gr, b.gr, k), "spin": 0.0}


# 縁にぶら下がる：体が前後に揺れて、足をばたつかせる
func _hang() -> Dictionary:
	var out := _at("climb", 0.0)
	var fade := exp(-clock * 0.35)
	var swing := sin(clock * 5.2)
	out.root = Vector3(-4.0 + 10.0 * sin(clock * 3.1) * fade, 0.0, 4.0 * sin(clock * 2.3))
	out.ll = [Vector3(0.12, -1, 0.75 * swing).normalized(), Vector3(0.05, -1, 0.5 * swing - 0.55).normalized()]
	out.lr = [Vector3(-0.12, -1, -0.75 * swing).normalized(), Vector3(-0.05, -1, -0.5 * swing - 0.55).normalized()]
	out.head = -24.0 + 8.0 * sin(clock * 3.7)
	return out


# 高い所から落ちる：腕をぐるぐる回して、足は空を走る
func _fall() -> Dictionary:
	var out := _at("leap", 1.0)
	var a := clock * 15.0
	out.root = Vector3(-14.0 + 6.0 * sin(clock * 6.0), 0.0, 7.0 * sin(clock * 4.5))
	out.al = [Vector3(0.75, sin(a), cos(a)).normalized(), Vector3(0.5, sin(a - 0.5), cos(a - 0.5)).normalized()]
	out.ar = [Vector3(-0.75, sin(a + PI), cos(a + PI)).normalized(), Vector3(-0.5, sin(a + PI - 0.5), cos(a + PI - 0.5)).normalized()]
	var b := clock * 12.0
	out.ll = [Vector3(0.1, -0.7, 0.9 * sin(b)).normalized(), Vector3(0.05, -0.9, 0.7 * sin(b) - 0.4).normalized()]
	out.lr = [Vector3(-0.1, -0.7, -0.9 * sin(b)).normalized(), Vector3(-0.05, -0.9, -0.7 * sin(b) - 0.4).normalized()]
	out.head = 12.0
	out.tall = 1.1
	return out


# 転がりの回り（度）：つぶれて溜める → 速く回る → 起き上がりで遅くなる
static func _tumble(at: float) -> float:
	if at < 0.1:
		return 0.0
	var k := clampf((at - 0.1) / 0.8, 0.0, 1.0)
	return 360.0 * (1.0 - pow(1.0 - k, 1.7))


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _pair(a: Array, b: Array, k: float) -> Array:
	return _pair_v([_v(a[0]), _v(a[1])], [_v(b[0]), _v(b[1])], k)


static func _pair_v(a: Array, b: Array, k: float) -> Array:
	return [_turned((a[0] as Vector3).normalized(), (b[0] as Vector3).normalized(), k), _turned((a[1] as Vector3).normalized(), (b[1] as Vector3).normalized(), k)]


# 向きの間（弧を描いて動く）
static func _turned(a: Vector3, b: Vector3, k: float) -> Vector3:
	if a.dot(b) < -0.98 or a.is_equal_approx(b):
		return a.lerp(b, k).normalized() if a.lerp(b, k).length() > 0.01 else a
	return a.slerp(b, k)


# ---- 骨へ書く ----

func _apply(s: Skeleton3D, pose: Dictionary) -> void:
	scrape = 0.0
	var flip := (_was == "vault" or FIGHT.has(_was)) and side < 0.0
	if flip:
		pose = _mirror(pose)
	for bone in _plain_bones(s):
		if bone >= 0:
			var rest := s.get_bone_rest(bone)
			s.set_bone_pose_position(bone, rest.origin)
			s.set_bone_pose_rotation(bone, rest.basis.get_rotation_quaternion())
			if s.get_bone_name(bone) not in HandProps.BONES:      # 外してある手の小道具は、外したまま
				s.set_bone_pose_scale(bone, rest.basis.get_scale())
	tall = float(pose.tall)
	var lean: Vector3 = pose.root
	var turn := Basis.from_euler(Vector3(deg_to_rad(lean.x), deg_to_rad(lean.y), deg_to_rad(lean.z)))
	var root := s.find_bone("ROOT")
	var body := s.find_bone("BODY")
	var spin := deg_to_rad(float(pose.spin))
	var pivot := Vector3(0.0, 0.45, 0.0)
	if _was == "roll":
		pivot.y = _tall * 0.42 * tall
		turn = Basis(Vector3.RIGHT, spin)
	elif _was == "slide":
		pivot.y = 0.22
	elif _was == "hang" or _was == "climb":
		pivot.y = 0.8
	var stretch := Basis.from_scale(Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall)))
	if root >= 0:
		var move := pose.off as Vector3
		# 縮めるのは足元から、回すのは体のまん中から
		var whole := Transform3D(Basis.IDENTITY, (pivot + move) / UNIT) * Transform3D(turn, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -pivot / UNIT) * Transform3D(stretch, Vector3.ZERO)
		var made := whole * s.get_bone_rest(root)
		s.set_bone_pose_position(root, made.origin)
		s.set_bone_pose_rotation(root, made.basis.get_rotation_quaternion())
		s.set_bone_pose_scale(root, made.basis.get_scale())
	if body >= 0:
		_tilt(s, body, deg_to_rad(float(pose.body)))
	var head := s.find_bone("HEAD")
	if head >= 0:
		_tilt(s, head, deg_to_rad(float(pose.head)))
	# 滑り込み・縁の動きは、手足の向きを床から見て決める。ほかは、体と一緒に傾く
	var frame := Basis.IDENTITY if _was in ["slide", "climb", "hang"] or FIGHT.has(_was) else turn
	for i in 2:
		var tag := "L" if i == 0 else "R"
		var arm: Array = pose.al if i == 0 else pose.ar
		var leg: Array = pose.ll if i == 0 else pose.lr
		_aim(s, "THIGH." + tag, "SHIN." + tag, frame * (leg[0] as Vector3))
		_aim(s, "SHIN." + tag, "FOOT." + tag, frame * (leg[1] as Vector3))
		_aim(s, "UPPER_ARM." + tag, "FOREARM." + tag, frame * (arm[0] as Vector3))
		_aim(s, "FOREARM." + tag, "HAND." + tag, frame * (arm[1] as Vector3))
		var grip: float = pose.gl if i == 0 else pose.gr
		if grip > 0.01:
			_reach(s, tag, s.global_transform.affine_inverse() * grips[i], grip, 1.0 if i == 0 else -1.0, 2.3 if FIGHT.has(_was) else 1.6)
			if FIGHT.has(_was):
				# 当たる瞬間だけ、腕が伸びて、こぶしが大きくなる（誇張）
				var hand := s.find_bone("HAND." + tag)
				if hand >= 0:
					if grip > 0.9:
						# 伸び上がった体（縦横で伸び方が違う）では、腕の計算が少しずれる。ずれた分だけ、先を足して合わせる
						var goal := s.global_transform.affine_inverse() * grips[i]
						var beyond := goal
						for n in 3:
							var miss := goal - s.get_bone_global_pose(hand).origin
							if miss.length() < 0.02:
								break
							beyond += miss
							_reach(s, tag, beyond, 1.0, 1.0 if i == 0 else -1.0, 2.3)
					s.set_bone_pose_scale(hand, s.get_bone_pose_scale(hand) * (1.0 + 0.45 * grip))
					fist = s.global_transform * s.get_bone_global_pose(hand).origin


	# 床を転がる・滑る間は、体のいちばん低い所を、床にちょうど着ける（頭の大きさも体つきも、キャラごとに違うので、絵から測る）
	if root >= 0 and (_was in ["roll", "slide", "punch", "reel"] or (_was == "upper" and u < 0.4) or (_was == "blown" and u > BLOWN_LAND)):
		var floor_at := _floor(s) + 0.004 / UNIT
		var low := _lowest(s)
		if _was == "slide":
			# 腰と背中で滑る：床に着けるのは、足ではなく胴（靴の厚みで、体が浮かない）。足は、そのあと床の上へ乗せる
			low = lerpf(low, _lowest(s, 0), smoothstep(15.0, 35.0, -lean.x))
		s.set_bone_pose_position(root, s.get_bone_pose_position(root) - Vector3(0.0, low - floor_at, 0.0))
		if _was == "slide" and lean.x < -15.0:
			_rest_leg(s, "L", 1, pose.ll, floor_at)
			_rest_leg(s, "R", 2, pose.lr, floor_at)
			scrape = 1.0 - 0.6 * u if mode == "slide" else 0.0
			var foot := s.find_bone("FOOT.L")
			var hand := s.find_bone("HAND.R")
			heel = s.global_transform * s.get_bone_global_pose(foot).origin if foot >= 0 else _vis.global_position + s.global_basis.z.normalized() * 0.4
			drag = s.global_transform * s.get_bone_global_pose(hand).origin if hand >= 0 else heel
	elif root >= 0 and _was == "upper":
		# 伸び上がって浮くのはいいが、床には沈まない
		s.set_bone_pose_position(root, s.get_bone_pose_position(root) + Vector3(0.0, maxf(0.0, 0.004 / UNIT + _floor(s) - _lowest(s)), 0.0))


# 滑り込みの足：かかと・靴の底が、ちょうど床に乗るまで、ももの向きを上げ下げする（足の長さも靴の大きさも、キャラごとに違う）
func _rest_leg(s: Skeleton3D, tag: String, part: int, leg: Array, floor_at: float) -> void:
	var thigh := s.find_bone("THIGH." + tag)
	var foot := s.find_bone("FOOT." + tag)
	if thigh < 0 or foot < 0 or not _part.has(part):
		return
	var long := maxf(s.get_bone_global_rest(thigh).origin.distance_to(s.get_bone_global_rest(foot).origin), 0.05)
	var a := (leg[0] as Vector3).normalized()
	var b := (leg[1] as Vector3).normalized()
	for n in 5:
		var miss := floor_at - _lowest(s, part)
		if absf(miss) < 0.01:
			return
		var turn := clampf(miss / long, -0.5, 0.5)
		a = (a + Vector3(0.0, turn, 0.0)).normalized()
		if b.y > -0.5:                    # 伸ばした足は、すねも一緒に。立てたひざは、もも だけ
			b = (b + Vector3(0.0, turn, 0.0)).normalized()
		_aim(s, "THIGH." + tag, "SHIN." + tag, a)
		_aim(s, "SHIN." + tag, "FOOT." + tag, b)


# 顔の骨のほか、全部の骨（髪・服のひだも、動きのデータの途中の形を引きずらないように、休みの形へ戻す）
var _plain: PackedInt32Array = []
func _plain_bones(s: Skeleton3D) -> PackedInt32Array:
	if _plain.is_empty():
		for bone in s.get_bone_count():
			var name := s.get_bone_name(bone)
			if name == "FACE" or name.begins_with("EYE") or name.begins_with("LID") or name.begins_with("PUPIL") or name.begins_with("MOUTH") or name == "JAW" or name.begins_with("WHEEL") or name.begins_with("JAW_"):
				continue
			_plain.append(bone)
	return _plain


# 左右を入れ替えた形
static func _mirror(pose: Dictionary) -> Dictionary:
	var out := pose.duplicate()
	var m := func(pair: Array) -> Array: return [(pair[0] as Vector3) * Vector3(-1, 1, 1), (pair[1] as Vector3) * Vector3(-1, 1, 1)]
	out.al = m.call(pose.ar)
	out.ar = m.call(pose.al)
	out.ll = m.call(pose.lr)
	out.lr = m.call(pose.ll)
	out.gl = pose.gr
	out.gr = pose.gl
	out.root = (pose.root as Vector3) * Vector3(1, -1, -1)
	out.off = (pose.off as Vector3) * Vector3(-1, 1, 1)
	return out


func _tilt(s: Skeleton3D, bone: int, angle: float) -> void:
	var rest := s.get_bone_global_rest(bone).basis.orthonormalized()
	# 骨の休みの向きから見た「横の軸」のまわりに回す
	var axis := (rest.inverse() * Vector3.RIGHT).normalized()
	s.set_bone_pose_rotation(bone, s.get_bone_pose_rotation(bone) * Quaternion(axis, angle))


func _aim(s: Skeleton3D, bone: String, child: String, direction: Vector3) -> void:
	var i := s.find_bone(bone)
	var j := s.find_bone(child)
	if i < 0 or j < 0 or direction.length() < 0.001:
		return
	var now := s.get_bone_global_pose(i).basis.orthonormalized()
	var along := (now * s.get_bone_pose_position(j)).normalized()
	_face(s, i, Basis(Quaternion(along, direction.normalized())) * now)


func _face(s: Skeleton3D, bone: int, want: Basis) -> void:
	var parent := s.get_bone_parent(bone)
	var up := s.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	s.set_bone_pose_rotation(bone, (up.inverse() * want).get_rotation_quaternion())


const HandProps := preload("res://scripts/hand_props_hide.gd")
const WRIST := 1.06                 # 腕を伸ばす時に、手首がひじから離れてよい割合（袖が手袋の中に入っている分まで）


# 手を、縁の上の点に当てる（ひじは外と下へ曲げる）。amount で、もとの形と混ぜる。届かない時は、腕を少し伸ばす
func _reach(s: Skeleton3D, tag: String, target: Vector3, amount: float, out: float, most: float = 1.6) -> void:
	var a := s.find_bone("UPPER_ARM." + tag)
	var b := s.find_bone("FOREARM." + tag)
	var c := s.find_bone("HAND." + tag)
	if a < 0 or b < 0 or c < 0:
		return
	var from := s.get_bone_global_pose(a).origin
	var hand := s.get_bone_global_pose(c).origin
	var goal := hand.lerp(target, amount)
	var l1 := s.get_bone_pose_position(b).length()
	var l2 := s.get_bone_pose_position(c).length()
	var gap := goal - from
	var need := gap.length() / maxf(l1 + l2, 0.001)
	if need > 0.98:
		# 伸ばすのは、ほとんど、ひじから上。手首を離すと、手袋と袖が別の部品のキャラは、手袋が腕から抜けて見える
		var whole := (l1 + l2) * minf(need / 0.98, most)
		var fore := l2 * minf(whole / (l1 + l2), WRIST)
		s.set_bone_pose_position(b, s.get_bone_pose_position(b) * ((whole - fore) / l1))
		s.set_bone_pose_position(c, s.get_bone_pose_position(c) * (fore / l2))
		l1 = whole - fore
		l2 = fore
	var distance := clampf(gap.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var way := gap.normalized()
	var pole := Vector3(out * 0.8, -0.6, -0.2)
	var bend := (pole - way * pole.dot(way)).normalized()
	var along := (l1 * l1 - l2 * l2 + distance * distance) / (2.0 * distance)
	var elbow := from + way * along + bend * sqrt(maxf(0.0, l1 * l1 - along * along))
	_aim(s, "UPPER_ARM." + tag, "FOREARM." + tag, elbow - from)
	_aim(s, "FOREARM." + tag, "HAND." + tag, goal - s.get_bone_global_pose(b).origin)
