extends Node
## 場面の列を持つ台本（production_script.gd の "beats"）の、進め方と採点。
## 今までの3場面の依頼は、ここを通らない（judge.gd の3条件と、合図 1・2・3 のまま）。
##
## ・進め方：監督がページをめくる。台本を読める人（持っている・手帳で開いている・置いた台本のすぐそばにいる）だけが、
##   1＝次の場面へ / 2＝今の場面をもう一度、を出せる。決めるのはホスト（host_step）。
##   役者は、場面ごとに決まった立ち位置（①②③）へ、決まった動きでまっすぐ進み、着いたら、その姿のまま次の合図を待つ（actor.gd の play_beat）。
##   立ち位置は、ふだんは決まった場所（MARK_HOME。床には何も出ない）。班が役者を見て F → 床を左クリックで教えると、
##   そこが立ち位置になり、足元に役者の色のバミリ（床のテープ。features/bami.gd が貼る飾り）が付く（spots。host_teach）
##   準備中に進めると、通し稽古になる（カードは減らない。採点もしない。爆弾は、今までどおり準備中は鳴らない）。
## ・時計は物：テイクは、カード1枚（FILM_SEC）で終わる。残りは、撮影カメラの上のリール（film_camera.gd）と、
##   確認用モニターの枠の目盛り（production_monitor_prop.gd）で見せる。残り秒数の数字は、どこにも出さない。
## ・採点：カメラに映った出来事の、順番と関係だけを見る（映り方は judge.gd の look() の見方をそのまま使う）。
##   解き方（怪獣の隠し方・火薬の量・点火の間合い・寄りの撮り方）は決めない。
##   班の誰か（プレイヤー）が撮影カメラに映っている間は、その場面は「撮れている時間」に数えない（production_notes.gd の数え方）。
##   撮れた場面は、確認用モニターの枠のランプが点く。撮れなかった理由（why）は、テイクのあとの確認に、場面ごとに出す。
## ・通信：ホストが決めて、"beat" の合図で配る（いまの場面・ランプ・稽古かどうか）。本番中の合図は、見返しにも残る。
##   役者の動きは、今までどおり、世界の同期で届く。教えた立ち位置は "spots" の合図で配る。カードの残りは、テイクの時計（main.gd の take_t）から出す。
##   採点は、役者・人の位置とカメラの映りだけを見る（床のバミリは飾り。無くても採点は変わらない）
const Scripts := preload("res://scripts/production_script.gd")
const Marks := preload("res://scripts/ui/monitor_marks.gd")
const Cast := preload("res://scripts/production_cast.gd")

const CREW_LAYER := 1 << 11       # 制作班にだけ見える表示（film_camera.gd と同じ番号）
const FILM_SEC := 90.0            # カード1枚ぶんの秒数（この依頼のテイクの長さ）
const FILM_MORE := 16.0           # 場面のつづき（"more"）1つにつき、長いカードになる分（秒）。何もせずに待った時に使う分（features/scene_more.gd の GAP＋WAIT）より短くしない
const LOW_SEC := 15.0             # 残りがこれより少ないと、リールがカタカタ鳴る
const DIRECT_REACH := 2.5         # 置いた台本から、この距離までなら場面を進められる
const STEP_GAP := 0.35            # 続けて押したときに、場面を飛ばさないための間（秒）
const BOOM_DELAY := 0.9           # 場面に入ってから、爆発役の物（爆弾を除く）に合図が出るまで
const MEET_GAP := 1.0             # 「近づく」場面で、二人が向かい合って立つ間隔（場面の "apart" で変える）
const CUT_TAIL := 1.2             # カット割りの依頼：場面が撮れてから、録画を止める（カット）までの間
# ---- 採点の数字 ----
const NEED_STROLL := 1.0          # 街を歩く：歩いている二人と街が、映っている秒数（決まった立ち位置 ①→② は 2.8m＝約1.47秒しか歩かない）
const NEED_APPEAR := 2.0          # 怪獣あらわる：怪獣・街・固まった二人が、映っている秒数
const NEED_BOOM := 0.5            # 怪獣の技：爆発と二人が、一緒に映っている秒数（爆発から judge.BOOM_WINDOW 秒のうちに）
const FALL_WINDOW := 3.0          # 爆発のあと、この秒数のうちに街が倒れること（そのあいだ、怪獣は立っていること）
const MIN_FALL := 2               # 倒れる・吹き飛ぶ街役の物の数
const BLOWN_M := 0.8              # 爆発の瞬間から、これだけ動いていれば「吹き飛んだ」
const TILT := 0.64                # 爆発の瞬間の向きから、これより傾いていれば「倒れた」（上向きどうしの内積。約50度）
const UPRIGHT := 0.6              # 怪獣が「立っている」とみなす傾き（judge.gd と同じ）
const SEEN_GRACE := 1.0           # 爆発の直前、この秒数のうちに映っていた街役の物を数える
const NEED_UP := 0.5              # 怪獣が倒れる：倒れる前に、立っている怪獣が映っている秒数
const NEED_DOWN := 1.0            # 倒れたあと、倒れた怪獣が映っている秒数
const CREW_GRACE := 0.5           # 怪獣が倒れる前後、この秒数のうちに班の誰かが映っていたら「倒す人が映っていた」
const NEED_CHEER := 1.5           # 勝利：万歳する二人と倒れた怪獣が、寄りで映っている秒数
const CLOSE_MIN := 0.30           # 寄り：画面の高さに対する、二人の大きさの下限（ふつうの場面は judge.MIN_SIZE＝0.10）
const CLOSE_TIMES := 1.3          # 寄り：「怪獣あらわる」で映っていた大きさの、この倍より大きく
const NEED_SHOW := 1.5            # 見せる（show）：着いた二人（と、決めた役の物）が映っている秒数
const NEED_TRACK := 0.8           # 動くカメラ（track）：歩く二人を映したまま、カメラが動いた距離（m）
const TRACK_SPEED := 0.2          # これより遅いカメラは、動いていないとみる（m/秒）
const TRACK_JUMP := 0.12          # 1コマにこれより大きく動いたら、カメラの切り替え（数えない）
const DROP_M := 1.0               # 上から落ちる（drop）：場面の間に、物がこれだけ下がったら「落ちた」
const PitBoard := preload("res://scripts/pit_board.gd")
const NEED_PIT := 0.4             # 穴（pit）：穴の中の二人のそばを、転がる物が通っている秒数（通るのは一瞬）
const PIT_PASS := 2.2             # 穴の二人から、この距離までを転がっていけば「上を通った」（m）
const REACT_SEC := 3.0            # 一瞬の出来事を貼ったカメラで撮ったあと、この秒数のうちに残りの役者を写せば、つながる（_happened）
const NEED_HALF := 0.35           # 　〃　切り返しで撮る時：逃げる側・迫る側の、それぞれの秒数（_cross_cut）
const NEED_CHASE := 0.6           # 大岩に追われる（chase）：逃げる二人と、後ろから転がって迫る物が映っている秒数（立ち位置の間が短いと、走るのは1秒ほど）
const CHASE_SPEED := 0.9          # これより速く動いている物を「迫っている」とみる（m/秒）
const CHASE_SPIN := 1.2           # これより速く回っていれば「転がっている」（滑っているだけではない。rad/秒）
const CHASE_NEAR := 4.5           # 二人のうち近いほうから、この距離までに迫っていること（m）
# 名場面のパロディ用（_rule_ring ほか）
const RING_WINDOW := 0.6          # 鳴る（ring）：鳴ってから、この秒数のうちに映っていれば数える
const NEED_CROSS := 0.25          # 月の前を横切る（cross）：月に重なって動いている秒数（横切るのは一瞬）
const HIT_SPEED := 1.4            # 当たる（hit）：これより速く動いている物が当たったら
const HIT_NEAR := 0.55            # 当たる：役者の胸から頭までの線と、物の真ん中との間（＋物の大きさの半分）
const SCORCH_NEAR := 1.0          # 焦げる（scorch）：炎が、役者の腰からこの距離まで
const NEED_SCORCH := 0.4
const HIGH_M := 0.4               # 高い所（high）：足元が、床からこれだけ上
const NEED_HIGH := 1.2
const NEED_WIND := 1.2            # 風（wind）：二人が風を受けて映っている秒数
const ORBIT_RAD := 1.05           # 回り込む（orbit）：カメラの向きが、二人のまわりでこれだけ（約60度）変わる
const CLIMB_M := 0.8              # 駆け上がる（climb）：場面の始まりより、これだけ高い所に着く
const PASS_SIZE := 0.45           # 走り抜ける（pass）：これより大きい物（いちばん長い向きの半分）
const PASS_SPEED := 0.9
const PASS_M := 2.0
# スタント（stunt。features/parkour.gd の動き）：決めた動きを、カメラの前でやり切る
const STUNT_SEEN := 0.6           # 動いている間のうち、これだけの割合が映っていること
const STUNT_SAFE := 0.7           # やり終えてから、この秒数のうちに、のびないこと
const FLOW_SAFE := 0.2            # 同じ。撮れたら続けて次の場面へ流れる台本（"flow"）の時
const GAP_M := 1.6                # 飛び移る（leap）：台本に書いていなければ、下が抜けている所を、これだけ跳び越える（m）
const VOID_DEEP := 0.6            # 踏み切りより、これだけ低ければ「抜けている」
const UNDER_M := 2.2              # くぐる：滑っている体から上へ、これだけのうちに物がある
const MOVES := {"vault": "物を跳び越える", "climb": "縁をよじ登る", "slide": "滑り込む", "leap": "飛び移る", "roll": "転がって受け身を取る"}
# 役者ごとの立ち位置 ①②③ の、決まった場所（現場の真ん中から）。教えていない役者は、ここに立つ・ここへ歩く
# （室内スタジオの左右の壁は x＝±4.1。どの現場でも、壁の内側に並ぶようにしてある）
const MARK_HOME := [[Vector3(-3.4, 0.05, -1.5), Vector3(-0.6, 0.05, -1.5), Vector3(2.6, 0.05, -1.5)],
	[Vector3(-3.4, 0.05, -0.3), Vector3(-0.6, 0.05, -0.3), Vector3(2.6, 0.05, -0.3)],
	[Vector3(-3.4, 0.05, 0.9), Vector3(-0.6, 0.05, 0.9), Vector3(2.6, 0.05, 0.9)],
	[Vector3(-3.4, 0.05, 2.1), Vector3(-0.6, 0.05, 2.1), Vector3(2.6, 0.05, 2.1)]]
# 3場面の依頼（場面の列が無い）の、役者A・B の待つ場所（前の印の置き場所。stage.gd の _spawn_actors と同じ）
const CLASSIC_HOME := [Vector3(-1.2, 0.05, -2.0), Vector3(1.2, 0.05, 0.2), Vector3(-0.6, 0.05, 1.2), Vector3(0.6, 0.05, 1.2)]
const ACTORS := ["A", "B", "C", "D"]
const MAX_CAST := 4               # 役者は台本ごとに最大4人（A・B は舞台がはじめから持っている。C・D はここで作る）
const Actor := preload("res://scripts/actor.gd")
const EXTRA_CAST := [["03", "役者C"], ["06", "役者D"]]
const STEPS := ["①", "②", "③"]
# 場面ごとの、理由が1つも控えられなかったときの文
const NO_REASON := {
	"sign": "看板と役者が一緒に映る時間が足りなかった",
	"roll": "一人ずつの寄りが、そろわなかった",
	"stroll": "歩いている二人が映る時間が足りなかった",
	"appear": "怪獣と二人が一緒に映る時間が足りなかった",
	"attack": "爆発が起きなかった",
	"topple": "怪獣が倒れなかった",
	"cheer": "万歳する二人が映る時間が足りなかった",
	"show": "二人が映る時間が足りなかった",
	"blast": "爆発が起きなかった",
	"track": "カメラが動きながら、歩く二人を映す時間が足りなかった",
	"drop": "二人のそばに、上から物が落ちてこなかった",
	"chase": "逃げる二人と、後ろから転がって迫る物が、一緒に映る時間が足りなかった",
	"pit": "穴の中の二人のそばを、転がる物が通るところが映らなかった",
	"ring": "時計（ボタン）が鳴るところが映らなかった",
	"cross": "月の前を横切るところが映らなかった",
	"hit": "役者に物が当たるところが映らなかった",
	"scorch": "役者のそばの炎が映らなかった",
	"high": "高い所に立つ二人が映る時間が足りなかった",
	"wind": "風を受ける二人が映る時間が足りなかった",
	"orbit": "二人のまわりを、カメラが回り込まなかった",
	"climb": "上りきった二人が映らなかった",
	"pass": "大きな物が、画面の中を走り抜けなかった",
	"stunt": "スタントが、映っている所で決まらなかった",
	"punch": "なぐるふりが、当たって見えなかった",
	"blown": "吹っ飛ぶところが、映らなかった",
	"gust": "こぶしを振っても、後ろの物が倒れなかった",
}

var game: Node
var flow: Node
# 教えた立ち位置（バミリ）。役者ごとに [①, ②, ③]（A〜D）。1つは [] ＝教えていない / [物のID, 物の中の場所, 世界の場所]。
# 物のIDが 0 でなければ、その物の上に貼ってある（物を動かすと、立ち位置もついて行く）。全員の画面で同じ（"spots" の合図）
var spots: Array = [[[], [], []], [[], [], []], [[], [], []], [[], [], []]]
var last_taught: Array = [-1, -1, -1, -1]     # 役者ごとに、最後に教えた立ち位置（全部教えたあとは、その次から教え直す）
var spots_rev := 0                # 立ち位置が届くたびに増える（features/bami.gd が、バミリを貼り直す合図に見る）
var anchors: Array = []           # 役者ごとの、待つ場所（立ち位置①）の目印（物ではない Node3D。actor.gd の mark）
var scene := -1                   # いまの場面（-1＝まだ始めていない）。全員の画面で同じ
var lit: Array = []               # 場面ごとに、撮れたか（確認用モニターのランプ）
var rehearsal := false            # 通し稽古の最中か（準備中に場面を進めた）
var why: Array = []               # 場面ごとの「足りなかった理由」と秒数（ホスト）
var met_at: Array = []            # 場面が撮れた時刻（-1＝撮れていない。ホスト）
# カット割りの依頼（production_script.gd の cuts）：本番中に、録画を止めている（場転）。全員の画面で同じ。
# 止めている間は、テイクの時計・記録・採点・映り込みの数えが進まない（main.gd の take_held）
var holding := false
var next_scene := -1              # 場転のあと、1 で回し直したときに撮る場面
var _hold_in := -1.0              # 場面が撮れてから、カットするまでの残り（ホスト）
var _flow_to := -1                # 止まらずに続けて撮る場面（"flow"）が撮れた：次に入る場面（ホスト）

var _stunt := {}                  # スタント（stunt）：番号 → いまの動きの数え（ホスト）
var _acc: Array = []              # 場面ごとの、撮れている時間
# 一人ずつ寄り（"roll"）：役ごとに、寄りで撮れたか（全員の画面。view に載る）。全員そろうと、その場面が撮れる
var roll_done: Array = [false, false, false, false]
var roll_holds := 0               # 一人ずつ寄りの途中で、録画を止めた回数（0 のまま撮り切ると、カメラを振って一続きに撮った）
var roll_cut: Dictionary = {}     # 一人ずつ寄りで、頭が見切れたまま撮れた役（役の番号 → true）
const ROLL_MIN := 0.55            # 一人ずつ寄り：その人の身長が、画面の高さに対してこれ以上（胸から上が大きく映る）
var _entered: Array = []          # 本番で、その場面へ進んだか
var _clock := 0.0                 # ホストの物理コマで数えた時計（続けて押した合図の間をはかる）
var _step_at := -10.0
const END_ASK := 4.0              # 場転の間の T：この秒数のうちに、もう一度押すと、テイクが終わる
var _end_asked := -100.0
var entered := 0                  # 場面に入った回数（「もう一度」も数える。features/onlookers.gd が、やり直しの合図に見る）
var _boom_in := -1.0
var _crew_t := -100.0             # 班の誰かが、最後に映っていた時刻
var _city_seen := {}              # 街役の物が、最後に映っていた時刻（物のID → 時刻）
var _lead := 0                    # 「怪獣あらわる」で映った怪獣（物のID）
var _wide_sum := 0.0
var _wide := 0.0                  # 「怪獣あらわる」で映っていた、二人の大きさ（寄りの比べ先）
var _boom_before := false         # 怪獣の技の場面より前に、爆発が起きた
# 怪獣の技
var _boom_t := -1.0
var _boom_acc := 0.0
var _boom_ok := false
var _boom_done := false
var _boom_snap := {}              # 爆発の瞬間の街役の物（物のID → [場所, 上向き]）
var _fallen := {}
var _mon_watch := {}        # 爆発の瞬間に立っていた怪獣（物のID）
var _mon_fell := false
# 怪獣が倒れる
var _up_acc := 0.0
var _up_seen_t := -100.0
var _fell_t := -1.0
var _down_acc := 0.0
var _taint := false
var _topple_pid := 0
var _track_m := 0.0               # 動くカメラ：数えた距離
var _track_last := Vector3.INF    # 動くカメラ：前のコマのカメラの場所
var _drop_top := {}               # 上から落ちる：場面の間の、物の一番高い所（物のID → 高さ）
var _halves: Array = [0.0, 0.0]        # 追われる場面の切り返し：[逃げる側, 迫る側] を写した秒数（_cross_cut）
var _half_taped := false          # 　〃：どちらかを、貼ったカメラで写したか
var _react_t := -100.0            # 貼ったカメラが、一瞬の出来事を撮った時刻（_happened）
var _react_acc := 0.0
var _orbit_sum := 0.0             # 回り込む：カメラが二人のまわりを回った角度
var _orbit_last := NAN
var _climb_y0: Array = []         # 駆け上がる：場面の始まりの、二人の高さ
var _pass_m := {}                 # 走り抜ける：画面の中を走った距離（物のID → m）
# 画面
var _playback := false
var _before_replay := {}
var _rattle := 0.0


# 役者C・D を作り、役者ごとの待つ場所の目印を付ける。全員の画面で同じ順に呼ぶ（物のIDがそろう）。
# 床に置く印（物）は、もう無い：立ち位置は、教えるまでは決まった場所（MARK_HOME）、教えたら、その場所（spots）
func setup() -> void:
	flow = game.production
	# 役者C・D（ふだんは誰も演じない＝舞台の外で待つ。台本の人数が3人以上の依頼のときだけ出る）
	for k in EXTRA_CAST.size():
		var aid: int = 2 + k
		var a: CharacterBody3D = Actor.new()
		a.game = game
		a.aid = aid
		a.label = str(EXTRA_CAST[k][1])
		a.name = "Actor%d" % aid
		a.setup(str(EXTRA_CAST[k][0]), [])
		a.position = Vector3(float(aid) * 3.0, -40.0, -40.0)
		game.stage.add_child(a)
		game.actors.append(a)
		a.set_grade("none")
	for k in EXTRA_CAST.size():
		game.actors[2 + k].partner = game.actors[3 - k]
	# 役者A・B の、前の印（舞台が作った円盤）は片づける（持てる物としても、置き場所の控えからも外す）
	for a: CharacterBody3D in game.actors:
		var old: Node = a.mark
		if old != null and "pid" in old:
			game.props.erase(old.pid)
			if flow.get("_home_layout") is Dictionary:
				(flow._home_layout as Dictionary).erase(old.pid)
			old.queue_free()
	anchors = []
	for aid in MAX_CAST:
		var anchor := Spot.new()
		anchor.name = "Stand%s" % ACTORS[aid]
		anchor.beats = self
		anchor.aid = aid
		add_child(anchor)
		anchors.append(anchor)
		game.actors[aid].mark = anchor
	_place_anchors()
	refresh()


# 役者の待つ場所の目印（物ではない。持てない・当たらない・映らない）。actor.gd の mark はこれを見る。
# 前の印（物）と同じ restore で置くと、立ち位置①を教えたことになる（見本のセット main.gd の h_sample など。ホスト）
class Spot extends Node3D:
	var beats: Node
	var aid := 0

	func restore(state: Array) -> void:
		if beats != null and not state.is_empty():
			beats.host_teach(aid, 0, 0, Vector3.ZERO, state[0] as Vector3, false)

	func get_state() -> Array:
		return [global_position, Quaternion.IDENTITY, false]


# ---- 立ち位置（全員の画面で同じ） ----

# 決まった立ち位置（教えていないときの場所）
func home(aid: int, step: int) -> Vector3:
	var center: Vector3 = flow.site_center() if flow != null else Vector3.ZERO
	if not active():
		return CLASSIC_HOME[clampi(aid, 0, MAX_CAST - 1)] + center
	return MARK_HOME[clampi(aid, 0, MAX_CAST - 1)][clampi(step, 0, 2)] + center


# その立ち位置を、教えてあるか
func taught(aid: int, step: int) -> bool:
	return aid >= 0 and aid < spots.size() and step >= 0 and step < 3 and not (spots[aid][step] as Array).is_empty()


# 役者の立ち位置（教えてあれば、教えた所。物の上に貼ってあれば、いまの物の上。教えていなければ、決まった場所）
func spot(aid: int, step: int) -> Vector3:
	step = clampi(step, 0, 2)
	if not taught(aid, step):
		return home(aid, step)
	var e: Array = spots[aid][step]
	var prop: Node3D = game.props.get(int(e[0])) if int(e[0]) != 0 else null
	if prop != null and is_instance_valid(prop) and not prop.absent:
		return prop.to_global(e[1] as Vector3)
	return e[2] as Vector3


# この依頼で使う立ち位置の数（場面の列の from・to の大きいほう＋1。3場面の依頼は、待つ場所の1つだけ）
func step_count() -> int:
	if not active():
		return 1
	var n := 1
	for b: Dictionary in list():
		n = maxi(n, maxi(int(b.get("from", 0)), int(b.get("to", 0))) + 1)
	return mini(n, 3)


# いま教えると、どの立ち位置になるか（全員の画面で同じ答え。F の案内と、ホストの決め方に使う）：
#   ・カット割りの本番で、録画を止めている間（場転）：次に撮る場面で、役者が向かう立ち位置（その場面の to）
#   ・それ以外（準備中）：まだ教えていない、いちばん若い立ち位置。全部教えてあれば、最後に教えた立ち位置の次
func teach_step(aid: int) -> int:
	var n := step_count()
	if active() and holding and next_scene >= 0 and next_scene < list().size():
		return clampi(int((list()[next_scene] as Dictionary).get("to", 0)), 0, n - 1)
	for s in n:
		if not taught(aid, s):
			return s
	return (int(last_taught[aid]) + 1) % n if aid >= 0 and aid < last_taught.size() else 0


# 立ち位置を教えた（ホスト）。pid・local：物の上なら、その物と物の中の場所 / world：世界の場所。
# walk：役者を、そこへ歩かせる（準備中。場転の間は、行って確かめてから、次の場面の始まりへ戻る）
func host_teach(aid: int, step: int, pid: int, local: Vector3, world: Vector3, walk: bool = true) -> void:
	if not multiplayer.is_server() or aid < 0 or aid >= MAX_CAST or step < 0 or step > 2 or not world.is_finite():
		return
	var table: Array = spots.duplicate(true)
	table[aid][step] = [pid, local, world]
	var last: Array = last_taught.duplicate()
	last[aid] = step
	_send_spots(table, last)
	if walk:
		_walk_to_spot(aid, step)


# 教えた立ち位置を消す（ホスト）。そこは、決まった場所に戻る
func host_unteach(aid: int, step: int) -> void:
	if not multiplayer.is_server() or not taught(aid, step):
		return
	var table: Array = spots.duplicate(true)
	table[aid][step] = []
	_send_spots(table, last_taught.duplicate())
	var a: CharacterBody3D = game.actors[aid] if aid < (game.actors as Array).size() else null
	if a != null and step == 0 and a.st == a.St.STANDBY and a.stand_in == null and a.present():
		a.play_beat({"to": spot(aid, 0), "gait": "walk", "pose": "idle", "look": "", "face_go": "neutral", "face_hold": "neutral"})


# 教えた立ち位置を、全部はがす（ホスト。依頼を受けた・帰社した）
func host_clear_spots() -> void:
	if multiplayer.is_server():
		_send_spots([[[], [], []], [[], [], []], [[], [], []], [[], [], []]], [-1, -1, -1, -1])


# 役者でテスト用：その立ち位置を、世界の場所に決める（ホスト。役者は歩かない。待っている役者は、その場へ移る）
func place_spot(aid: int, step: int, pos: Vector3) -> void:
	host_teach(aid, step, 0, Vector3.ZERO, pos, false)


func _send_spots(table: Array, last: Array) -> void:
	_set_spots(table, last)
	game.host_ev("spots", [table, last])


func _set_spots(table: Array, last: Array) -> void:
	spots = table.duplicate(true)
	last_taught = last.duplicate()
	spots_rev += 1
	_place_anchors()


func _place_anchors() -> void:
	for aid in anchors.size():
		(anchors[aid] as Node3D).global_position = spot(aid, 0)


# 教えた役者を、その立ち位置へ歩かせる（ホスト）。役に入った人（班・等身大パネル）は動かさない
func _walk_to_spot(aid: int, step: int) -> void:
	if aid >= (game.actors as Array).size():
		return
	var a: CharacterBody3D = game.actors[aid]
	if a.stand_in != null or not a.present():
		return
	var S: Dictionary = game.S
	var go := {"to": spot(aid, step), "gait": "walk", "pose": "idle", "look": "", "face_go": "neutral", "face_hold": "neutral"}
	if game.state == S.TAKE and holding and next_scene >= 0 and next_scene < list().size():
		# 場転の間：教えた所まで行ってから、次の場面の始まりの立ち位置へ戻って待つ
		var from := int((list()[next_scene] as Dictionary).get("from", 0))
		if from != step:
			go["back"] = go["to"]
			go["to"] = spot(aid, from)
	elif game.state != S.PREP:
		return
	a.play_beat(go)


# いまの依頼の、場面の列（無ければ空）
func list() -> Array:
	return Scripts.beats(flow.chosen_job) if flow != null else []


# 場面のつづき（features/scene_more.gd）。無ければ null
func _more() -> Node:
	return game.hooks.feature("scene_more") if game.get("hooks") != null else null


# その場面で、いま演じている事（つづきの途中なら、そのつづき）
func _beat(i: int) -> Dictionary:
	var more := _more()
	return more.beat(i) if more != null else list()[i]


# いまの場面で、まだ何かを待っているか（撮れていない・つづきの途中）
func _waiting() -> bool:
	if scene < 0 or scene >= lit.size():
		return false
	var more := _more()
	return not bool(lit[scene]) or (more != null and more.open() and not more.resting())


# いまの依頼が、場面の列で進む依頼か（依頼を受けてから、事務所へ戻るまで）
func active() -> bool:
	return flow != null and flow.phase >= 1 and not list().is_empty()


# この台本の役者の人数（台本の "cast"。場面の列が無い依頼は二人）
func cast_count() -> int:
	return int(Scripts.cast_size(flow.chosen_job)) if active() else 2


# 出ている役者：この台本の人数の中で、いま誰かが演じている役者（数えるのは、この役者たちだけ）。
# 場面に "who"（出る役の番号の並び）があれば、その役者だけ（社長だけの場面 など）
func present() -> Array:
	var who := _who(scene)
	var out: Array = []
	for a: CharacterBody3D in game.actors:
		if int(a.aid) < cast_count() and a.present() and (who.is_empty() or int(a.aid) in who):
			out.append(a)
	return out


# その場面に出る役の番号（"who"。無ければ全員）
func _who(i: int) -> Array:
	var l := list()
	if i >= 0 and i < l.size() and str((l[i] as Dictionary).get("rule", "")) == "roll":
		var next := roll_target()
		return [next] if next >= 0 else [-1]
	return _beat(i).get("who", []) if i >= 0 and i < l.size() else []


# 一人ずつ寄り：次に寄りで撮る役（出ている役のうち、まだ撮れていない最初の役。全員撮れていれば -1）
func roll_target() -> int:
	for a: CharacterBody3D in game.actors:
		var aid := int(a.aid)
		if aid < cast_count() and a.present() and not bool(roll_done[aid]):
			return aid
	return -1


# 一人ずつ寄り：撮れた人数と、出ている人数
func roll_count() -> Vector2i:
	var done := 0
	var here := 0
	for a: CharacterBody3D in game.actors:
		var aid := int(a.aid)
		if aid < cast_count() and (a.present() or bool(roll_done[aid])):
			here += 1
			done += 1 if bool(roll_done[aid]) else 0
	return Vector2i(done, here)


# 役の呼び名（台本の "cast"。"社員" のように同じ名前が続くときは、役の記号を付ける）
func role_name(aid: int) -> String:
	var names: Array = Scripts.cast(flow.chosen_job) if active() else []
	var name: String = str(names[aid]) if aid < names.size() else "役者%s" % ACTORS[aid]
	return name if names.count(name) <= 1 else "%s%s" % [name, ACTORS[aid]]


# 出ている役者が全員、そうなっているか（例：_all("beat_arrived")）。誰も出ていなければ false
func _all(method: String) -> bool:
	var here := present()
	return not here.is_empty() and here.all(func(a: Node) -> bool: return bool(a.call(method)))


# 必ず誰かが演じる役のうち、誰も演じていない役の名前
func missing_cast() -> Array:
	var out: Array = []
	if not active():
		return out
	var names: Array = Scripts.cast(flow.chosen_job)
	for aid in mini(Scripts.cast_need(flow.chosen_job), (game.actors as Array).size()):
		if not game.actors[aid].present():
			out.append(str(names[aid]) if str(names[aid]).length() > 1 else "役者%s" % ACTORS[aid])
	return out


# いまの依頼が、場面ごとにカットを割って撮る依頼か（そうでなければ長回し）
func cut_mode() -> bool:
	return active() and Scripts.cuts(flow.chosen_job)


# 撮れても止まらない依頼か（カットは、T・カチンコ・台本の 1 で、人がかける）
func keeps_rolling() -> bool:
	return active() and Scripts.rolls(flow.chosen_job)


func _all_lit() -> bool:
	return not lit.is_empty() and not false in lit


# T・カチンコ（ホスト。止まらない依頼の本番だけ。だれでもかけられる）：回っていれば、カットして場転へ。
# 全部の場面が撮れたあとのカットと、場転の間に続けて2回押した時は、false を返す（＝テイクが終わる）
func host_cut(who: int) -> bool:
	if not keeps_rolling() or game.state != game.S.TAKE or scene < 0:
		return false
	if holding:
		if _clock - _end_asked < END_ASK:
			return false
		_end_asked = _clock
		_tell(who, "ここでテイクを終えるなら、もう一度（続きは、台本を読める人が 1 で回す）", false)
		return true
	if _all_lit():
		return false
	_end_asked = -100.0
	_start_hold(scene + 1 if bool(lit[scene]) and scene < lit.size() - 1 else scene)
	return true


func _falses(count: int) -> Array:
	var out: Array = []
	out.resize(count)
	out.fill(false)
	return out


# 依頼が変わった・物の出し入れがあった（全員の画面）：この依頼のときだけ、採点をこちらへ回す
func refresh() -> void:
	if flow == null:
		return
	var on := active()
	game.judge.beats = self if on else null
	var count := list().size() if on else 0
	if lit.size() != count:
		lit = _falses(count)
		scene = -1
		rehearsal = false
	_place_anchors()


# 依頼を受けた（ホスト）：教えた立ち位置（バミリ）をはがし、場面を最初へ戻す。役者は、決まった場所で待つ
func host_new_job() -> void:
	if not multiplayer.is_server():
		return
	scene = -1
	rehearsal = false
	_boom_in = -1.0
	lit = _falses(list().size() if active() else 0)
	host_clear_spots()
	if active():
		refresh()
		for a: CharacterBody3D in game.actors:
			a.set_state(a.St.STANDBY)
	_broadcast()


# 帰社（ホスト）：現場のバミリは、はがして帰る。会社の前で撮ったあとは、役者も決まった場所へ戻る
func hook_return_office() -> void:
	if not multiplayer.is_server():
		return
	host_clear_spots()
	if not flow.shoots_home():
		return
	for a: CharacterBody3D in game.actors:
		a.set_state(a.St.STANDBY)


# ---- 画面に出す物（全員） ----

# 使ったカード（秒）。本番中はテイクの時計、見返し中は見返しの時計、確認中は選んだテイクの長さ
func film_used() -> float:
	var S: Dictionary = game.S
	if game.state == S.TAKE:
		return float(game.take_t)
	if game.state == S.REPLAY:
		return float(game.replay_t)
	if game.state in [S.RESULT, S.DELIVERED] and not (game.takes as Array).is_empty():
		return float(game.takes[clampi(game.selected, 0, game.takes.size() - 1)].get("dur", 0.0))
	return 0.0


# いまの台本で使うカードの長さ（秒）。つづきのある台本は、その分だけ長いカード
func film_sec() -> float:
	var n := 0
	for b: Dictionary in list():
		n += (b.get("more", []) as Array).size()
	return FILM_SEC + FILM_MORE * float(n)


# カードの残り（1＝まるごと / 0＝切れた）
func film_frac() -> float:
	return clampf(1.0 - film_used() / film_sec(), 0.0, 1.0)


# モニターのランプ：本番と見返しでは、撮れた場面。確認中は、選んだテイクの成否。それ以外は消えている
func lamps() -> Array:
	var S: Dictionary = game.S
	var count := list().size()
	if game.state in [S.TAKE, S.REPLAY] and lit.size() == count:
		return lit
	if game.state in [S.RESULT, S.DELIVERED] and not (game.takes as Array).is_empty():
		var passed: Array = game.takes[clampi(game.selected, 0, game.takes.size() - 1)]["passed"]
		if passed.size() == count:
			return passed
	return _falses(count)


func _process(delta: float) -> void:
	if flow == null:
		return
	_place_anchors()          # 物の上に貼った立ち位置は、物と一緒に動く。決まった場所は、依頼と現場で変わる
	if game.camera_switcher == null:
		return
	var on := active()
	var S: Dictionary = game.S
	var used := film_used() if on else 0.0
	var frac := clampf(1.0 - used / film_sec(), 0.0, 1.0)
	var rolling: bool = on and game.state in [S.TAKE, S.REPLAY] and not holding     # 場転の間は、リールが止まる
	var low: bool = rolling and film_sec() - used < LOW_SEC
	for cam: Node in game.camera_switcher.cameras:
		cam.set_film(on and flow.phase in [2, 4, 5], frac, rolling, low)
	game.camera_switcher.monitor.set_marks(lamps() if on else [], frac)
	# 残りわずか：リールがカタカタ鳴る。切れる間際ほど、せわしなく
	if not low:
		_rattle = 0.0
		return
	_rattle -= delta
	if _rattle <= 0.0:
		_rattle = lerpf(0.14, 0.42, clampf((film_sec() - used) / LOW_SEC, 0.0, 1.0))
		var sfx: Node = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_sound("ui_select"):
			sfx.play("ui_select", (game.program_camera() as Node3D).global_position + Vector3(0, 1.4, 0), -3.0)


# ---- 場面を進める ----

# 台本を持っている人（いなければ 0）。物を持つ・置くの知らせ（"hold"）は全員に届くので、どの画面でも分かる
func _book_holder() -> int:
	var book: Node = flow.script_prop
	if book == null:
		return 0
	for id: int in game.players:
		if int(game.players[id].held) == book.pid:
			return id
	return 0


# その人が、場面を進められるか：台本を持っている・手帳で台本の写しを開いている・置いてある台本のすぐそばにいる
func may_direct(who: int) -> bool:
	if flow == null:
		return false
	var pl: Node3D = game.players.get(who)
	if pl == null:
		return false
	if game.talent != null and game.talent.note_open(who):
		return true
	var book: Node3D = flow.script_prop
	if book == null or book.absent:
		return false
	var holder := _book_holder()
	if holder != 0:
		return holder == who
	return pl.global_position.distance_to(book.global_position) <= DIRECT_REACH


# 場面を進める頼み（ホスト）。n：1＝次の場面へ / 2＝今の場面をもう一度
func host_step(who: int, n: int) -> void:
	var S: Dictionary = game.S
	if not multiplayer.is_server() or not active() or flow.phase != 4 or game.replaying or game.state not in [S.PREP, S.TAKE] or n not in [1, 2]:
		return
	if not may_direct(who):
		_tell(who, "場面を進められるのは、台本を読める人だけ（台本を持つか、すぐそばに置く）", true)
		return
	if _clock - _step_at < STEP_GAP:
		return
	var count := list().size()
	# つづきの途中：1 は切り上げ（最後の場面なら、テイクの終わり）、2 は、いまのつづきをもう一度。
	# 覗きに来た人にばれて帰られた時の 2 は、場面のはじめから（つづきだけやり直しても、人は戻って来ない）
	var more := _more()
	if more != null and more.open() and game.state == S.TAKE and not holding:
		if n == 2 and _busted():
			more.close()
			_enter(scene, true)
		elif n == 2:
			more.again()
		elif scene >= count - 1:
			game._cut()
		elif cut_mode():
			_start_hold(scene + 1)
		else:
			_enter(scene + 1, false)
		_step_at = _clock
		return
	# カット割りの依頼の本番：場転の間は、1 でも 2 でも「回し直す」（用意した場面から）。
	# 回している間の 1 は「カット」（撮れていれば次の場面へ、撮れていなければ同じ場面を、場転のあとに撮り直す）
	if cut_mode() and game.state == S.TAKE:
		if holding:
			_action()
		elif n == 1 and keeps_rolling() and _all_lit():
			game._cut()          # 最後の場面も撮れている：これで、テイクが終わる
		elif n == 1 and scene >= 0:
			var ahead: bool = scene < lit.size() and bool(lit[scene]) and scene < count - 1
			_start_hold(scene + 1 if ahead else scene)
		elif n == 2 and scene >= 0:
			_enter(scene, true)
		_step_at = _clock
		return
	if n == 1:
		if scene >= count - 1:
			_tell(who, "最後の場面まで来ている（2 で、もう一度）", false)
			return
		_enter(scene + 1, false)
	elif scene >= 0:
		_enter(scene, true)
	_step_at = _clock


# 覗きに来た人に、ばれて帰られたか（features/onlookers.gd）
func _busted() -> bool:
	var crowd: Node = game.hooks.feature("onlookers") if game.get("hooks") != null else null
	return crowd != null and bool(crowd.busted)


# 頼んだ本人にだけ、知らせを返す（もう抜けた人には送らない）
func _tell(who: int, text: String, bad: bool) -> void:
	if who != multiplayer.get_unique_id() and who not in multiplayer.get_peers():
		return
	game.ev.rpc_id(who, "toast", [text, 1 if bad else 0])
	if bad:
		game.ev.rpc_id(who, "sfx", ["ui_fail", null])


# 役者の行き先（その場面の最後の立ち位置）。二人が近づく場面では、二人の立ち位置のあいだで向かい合う
func _targets(b: Dictionary) -> Array:
	var to := int(b.get("to", 0))
	var out: Array = []
	for aid in MAX_CAST:
		out.append(spot(aid, to))
	if b.get("meet", false):
		var here: Array = present().map(func(a: Node) -> int: return int(a.aid))
		if here.size() >= 2:
			var first: Vector3 = out[here[0]]
			var last: Vector3 = out[here[here.size() - 1]]
			var apart := Vector3(first.x - last.x, 0.0, first.z - last.z)
			var gap := float(b.get("apart", MEET_GAP))
			if apart.length() > gap * float(here.size() - 1):
				var mid := Vector3.ZERO
				for k: int in here:
					mid += out[k]
				mid /= float(here.size())
				var dir := apart.normalized()
				for n in here.size():
					var k: int = here[n]
					var off := dir * gap * (float(here.size() - 1) * 0.5 - float(n))
					out[k] = Vector3(mid.x + off.x, (out[k] as Vector3).y, mid.z + off.z)
	return out


# その場面を始める（again＝やり直し。役者は、その場面の最初の立ち位置まで走って戻ってから、もう一度演じる）
func _enter(i: int, again: bool) -> void:
	if _more() != null:
		_more().close()
	scene = i
	_flow_to = -1
	entered += 1
	rehearsal = game.state == game.S.PREP
	_play(again)


# 場面のつづきを演じる（features/scene_more.gd。録画は回ったまま）
func play_more(again: bool) -> void:
	_play(again)


# いまの場面（つづきの途中なら、そのつづき）の通りに、役者を動かし、数えを最初からにして、音と爆発の合図を出す
func _play(again: bool) -> void:
	var i := scene
	var b := _beat(i)
	var targets := _targets(b)
	var faces: Array = b.get("face", ["neutral", "neutral"])
	var who := _who(i)
	for a: CharacterBody3D in game.actors:
		if not who.is_empty() and int(a.aid) not in who:
			continue          # この場面に出ない役者は、その場で待つ
		var pose := str((b.get("pose_by", {}) as Dictionary).get(str(a.aid), b.get("pose", "idle")))
		var spec := {"to": targets[a.aid], "gait": str(b.get("gait", "walk")), "pose": pose,
			"look": str(b.get("look", "")), "face_go": str(faces[0]), "face_hold": str(faces[1]), "dive": bool(b.get("dive", false))}
		var from := int(b.get("from", 0))
		# 役に入った人（班・等身大パネル）は、立ち位置を教えていなければ、止まった所がその場面の立ち位置（床に何も無いので）
		var stand: bool = a.stand_in != null
		spec["free"] = stand and not taught(int(a.aid), int(b.get("to", 0)))
		if again and not (stand and not taught(int(a.aid), from)):
			spec["back"] = spot(int(a.aid), from)
		if b.get("stay", false):
			spec["to"] = a.global_position
			spec.erase("back")
		a.play_beat(spec)
	if game.state == game.S.TAKE:
		game.judge.clear_cuts()
	if game.state == game.S.TAKE and i < _entered.size():
		_entered[i] = true
		if _waiting():
			_restart_rule(i)
	game.host_ev("sfx", ["cue", null])
	if b.has("music"):
		game.host_ev("music", [str(b["music"])])
	if b.get("roar", false):
		game.host_ev("sfx", ["roar", game.actors[0]._monster_pos()])
	_boom_in = BOOM_DELAY if b.get("boom", false) else -1.0
	_broadcast()


# カット（ホスト。カット割りの依頼の本番）：録画を止めて、場転に入る。
# 役者は、次に撮る場面の最初の立ち位置へ歩いて行き、そこで待つ。テイクは続いている（時計と記録が止まるだけ）
func _start_hold(next: int) -> void:
	if _more() != null:
		_more().close()
	_hold_in = -1.0
	_boom_in = -1.0
	# 一人ずつ寄りの途中で止めた（カメラを寄せ直す）
	if scene >= 0 and scene < list().size() and str(list()[scene].get("rule", "")) == "roll" and scene < lit.size() and not bool(lit[scene]):
		roll_holds += 1
	next_scene = clampi(next, 0, list().size() - 1)
	var b: Dictionary = list()[next_scene]
	var who := _who(next_scene)
	for a: CharacterBody3D in game.actors:
		if not who.is_empty() and int(a.aid) not in who:
			continue
		var from := int(b.get("from", 0))
		a.play_beat({"to": spot(int(a.aid), from), "gait": "walk", "pose": "idle",
			"look": "", "face_go": "neutral", "face_hold": "neutral", "free": a.stand_in != null and not taught(int(a.aid), from)})
	game.host_ev("music", [""])
	game.host_ev("sfx", ["clap", null])
	var title := hold_title(next_scene)
	if not flow.learning():      # 1日目は、講師が同じ事を言う（features/day1_guide.gd）
		game.host_ev("toast", ["カット！ 録画を止めた。場転：『%s』の用意ができたら、台本を読める人が 1 で回す" % title, 0])
	holding = true          # 止めてから配る（止めた知らせは、見返しの記録に入らない）
	_broadcast()


# 場転の札・知らせに出す、次に撮る物の名前（一人ずつ寄りの途中なら、次に寄る人も）
func hold_title(next: int) -> String:
	var titles: Array = flow.job()["scenes"]
	var title: String = str(titles[next]) if next >= 0 and next < titles.size() else ""
	if next >= 0 and next < list().size() and str(list()[next].get("rule", "")) == "roll":
		var aid := roll_target()
		if aid >= 0:
			var c := roll_count()
			title = "%s・%sの寄り %d/%d" % [title.get_slice("（", 0), role_name(aid), c.x + 1, c.y]
	return title


# 回し直す（ホスト）：場転で用意した場面から、録画を回す
func _action() -> void:
	holding = false
	# 止めている間に選んだカメラ・変えた物を、見返しの記録に残す（止めている間の合図は、記録されない）
	game._rec_events.append([float(game.take_t), "camera_program", [game.program_camera().pid]])
	game.hooks.run("hook_take_resume")
	game.host_ev("sfx", ["clap", null])
	_enter(next_scene, false)
	next_scene = -1


# 場面を閉じる（ホスト。テイクが終わった・準備へ戻った・役者を立ち位置へ戻した）
func host_reset() -> void:
	if not multiplayer.is_server():
		return
	_boom_in = -1.0
	_hold_in = -1.0
	_flow_to = -1
	if _more() != null:
		_more().close()
	if scene == -1 and not rehearsal and not holding:
		return
	scene = -1
	rehearsal = false
	holding = false
	next_scene = -1
	_broadcast()


# 爆発役の物への合図（ホスト）。爆弾は合図では鳴らない（導火線に火を付ける）。
# 爆炎の書割・爆発役に見立てた物（怪獣の技）は、この場面に入ると鳴る・飛ぶ
func _cue_boom() -> void:
	var S: Dictionary = game.S
	if not active() or scene < 0 or game.state not in [S.PREP, S.TAKE]:
		return
	if game.bomb_armed() or game.fx.fuse >= 0.0:
		return
	var flat: RigidBody3D = game._pick_boom()
	if flat == null:
		return
	if game.host_cast_boom(flat):
		return
	var pos: Vector3 = flat.burst_point()
	if game.state == S.TAKE:
		game.judge.on_burst(pos, flat.pid)
	game.host_ev("pop", [flat.pid])
	game.host_ev("burst", [pos, 0.0])
	game.host_ev("sfx", ["explosion", pos])
	if game.state == S.TAKE:
		for a: CharacterBody3D in game.actors:
			if a.global_position.distance_to(pos) < 9.0:
				a.knock(Vector3(0, 3.2, 0))


func _physics_process(delta: float) -> void:
	if flow == null or not multiplayer.is_server():
		return
	_clock += delta
	# カット割りの依頼：場面が撮れたら、少し回してからカット（最後の場面は、テイクの終わり＝main.gd の自動カット）
	# 立ち会いの依頼主の注文が残っている間は、待つ（features/live_orders.gd。1 なら、いつでもカットできる）
	if _hold_in > 0.0 and game.state == game.S.TAKE and not holding and not _asked():
		_hold_in -= delta
		if _hold_in <= 0.0:
			_start_hold(scene + 1)
	# 体を張る場面は、撮れたら、そのまま次の場面へ流れる（屋上にいる人は、台本の 1 を押せない）
	if _flow_to >= 0:
		var next := _flow_to
		_flow_to = -1
		if game.state == game.S.TAKE and scene == next - 1:
			_enter(next, false)
	if _boom_in > 0.0:
		_boom_in -= delta
		if _boom_in <= 0.0:
			_boom_in = -1.0
			_cue_boom()
	# 本番でも準備中でもなくなった（確認・納品・移動）：場面を閉じる
	var S: Dictionary = game.S
	if (scene >= 0 or rehearsal) and not _playback and (not active() or flow.phase != 4 or game.state not in [S.PREP, S.TAKE]):
		host_reset()


# 撮れた場面から、止めずに次の場面へ（features/whip_turn.gd。カメラを振った）
func host_flow(next: int) -> void:
	if game.state == game.S.TAKE and scene == next - 1 and next < list().size():
		_flow_to = next


func _asked() -> bool:
	var orders: Node = game.hooks.feature("live_orders") if game.get("hooks") != null else null
	return orders != null and orders.pending()


# ---- 通信 ----

func view() -> Dictionary:
	return {"scene": scene, "lit": lit.duplicate(), "rehearsal": rehearsal, "hold": holding, "next": next_scene, "roll": roll_done.duplicate()}


# 全員へ配る（ホスト）。本番中の合図は、見返しのために記録にも残る（production_main.gd の host_ev）
func _broadcast() -> void:
	if multiplayer.is_server():
		game.host_ev("beat", [view()])


# あとから入った人へ、いまの様子を送る
func sync_to(who: int) -> void:
	if multiplayer.is_server() and who != multiplayer.get_unique_id():
		game.ev.rpc_id(who, "beat", [view()])


# 合図を受け取った（全員）。ホストは自分で決めた物なので、見返しの間だけ受け取る
func receive(data: Dictionary) -> void:
	if multiplayer.is_server() and not _playback:
		return
	_apply(data)


func _apply(data: Dictionary) -> void:
	scene = int(data.get("scene", -1))
	lit = (data.get("lit", []) as Array).duplicate()
	rehearsal = bool(data.get("rehearsal", false))
	holding = bool(data.get("hold", false))
	next_scene = int(data.get("next", -1))
	roll_done = (data.get("roll", [false, false, false, false]) as Array).duplicate()


# 見返しの始まりと終わり（ホスト）。見返しの間は記録どおりに見せ、終わったら今の様子へ戻す
func playback_changed(on: bool) -> void:
	if not multiplayer.is_server():
		return
	if on:
		_before_replay = view()
		_playback = true
	elif _playback:
		_playback = false
		_apply(_before_replay)
		_before_replay = {}
		game.ev.rpc("beat", [view()])


# ---- 採点（ホスト。judge.gd から呼ばれる） ----

func judge_reset() -> void:
	var count := list().size()
	lit = _falses(count)
	met_at = []
	why = []
	_acc = []
	_entered = []
	for i in count:
		met_at.append(-1.0)
		why.append({})
		_acc.append(0.0)
		_entered.append(false)
	_crew_t = -100.0
	roll_done = [false, false, false, false]
	roll_holds = 0
	roll_cut = {}
	_city_seen = {}
	_lead = 0
	_wide_sum = 0.0
	_wide = 0.0
	_boom_before = false
	_react_t = -100.0
	_react_acc = 0.0
	_reset_attack()
	_reset_topple()


func passed() -> Array:
	var count := list().size()
	return lit.duplicate() if lit.size() == count else _falses(count)


func _rule_index(rule: String) -> int:
	var beats := list()
	for i in beats.size():
		if str(beats[i].get("rule", "")) == rule:
			return i
	return -1


func _note(i: int, reasons: Array, dt: float) -> void:
	for reason: String in reasons:
		why[i][reason] = float(why[i].get(reason, 0.0)) + dt


func _top_reason(i: int) -> String:
	var best := ""
	var best_t := 0.0
	for reason: String in why[i]:
		if float(why[i][reason]) > best_t:
			best_t = why[i][reason]
			best = reason
	return best


func _met(i: int) -> void:
	var more := _more()
	if more != null and more.took(i):
		return          # 撮れたのは、場面のつづき
	lit[i] = true
	met_at[i] = float(game.judge.t)
	game.host_condition_met(i)
	if more == null or not more.begin(i):
		leave(i)
	_broadcast()


# 場面が（つづきも）終わった：カット割りなら少し回してからカット、流れる台本なら次の場面へ
func leave(i: int) -> void:
	if cut_mode() and not keeps_rolling() and i == scene and i < list().size() - 1:
		_hold_in = CUT_TAIL
	elif i == scene and i < list().size() - 1 and bool(list()[i].get("flow", false)):
		_flow_to = i + 1


# その場面の数えを、最初からやり直す（場面に入った・「もう一度」）。理由も、やり直した回のものだけを残す
func _restart_rule(i: int) -> void:
	_acc[i] = 0.0
	why[i] = {}
	_react_t = -100.0
	_react_acc = 0.0
	match str(_beat(i).get("rule", "")):
		"attack", "blast":
			_reset_attack()
		"topple":
			_reset_topple()
		"appear":
			_wide_sum = 0.0
		"track":
			_track_m = 0.0
			_track_last = Vector3.INF
		"drop":
			_drop_top = {}
		"chase":
			_halves = [0.0, 0.0]
			_half_taped = false
		"orbit":
			_orbit_sum = 0.0
			_orbit_last = NAN
		"climb":
			_climb_y0 = []
		"pass":
			_pass_m = {}
		"stunt":
			_stunt = {}


func _reset_attack() -> void:
	_boom_t = -1.0
	_boom_acc = 0.0
	_boom_ok = false
	_boom_done = false
	_boom_snap = {}
	_fallen = {}
	_mon_watch = {}
	_mon_fell = false


func _reset_topple() -> void:
	_up_acc = 0.0
	_up_seen_t = -100.0
	_fell_t = -1.0
	_down_acc = 0.0
	_taint = false
	_topple_pid = 0


# 傾いているか（上向きが、まっすぐ上から大きく外れた）
func _tipped(prop: Node3D) -> bool:
	return prop.global_basis.y.normalized().y < UPRIGHT


# 本番中、毎コマ。f＝いまの画面の見え方（judge.look()）
func judge_tick(dt: float, f: Dictionary) -> void:
	var t: float = game.judge.t
	for pid: int in f.get("city_pids", []):
		_city_seen[pid] = t
	var crew: bool = not (flow.notes.crew_in_frame() as Array).is_empty()
	if crew:
		_crew_t = t
	var beats := list()
	if scene < 0 or scene >= beats.size() or scene >= lit.size() or not _waiting():
		return
	var missing := missing_cast()
	if not missing.is_empty():
		_note(scene, ["%sを、誰も演じていない（Y で役に入る・電話で雇う・等身大パネル）" % "・".join(PackedStringArray(missing))], dt)
		return
	var rule := str(_beat(scene).get("rule", ""))
	match rule:
		"stroll":
			_rule_stroll(scene, f, dt, crew)
		"appear":
			_rule_appear(scene, f, dt, crew)
		"attack":
			_rule_attack(scene, f, dt, crew, t)
		"topple":
			_rule_topple(scene, f, dt, crew, t)
		"cheer":
			_rule_cheer(scene, f, dt, crew)
		"show":
			_rule_show(scene, f, dt, crew)
		"blast":
			_rule_blast(scene, f, dt, crew, t)
		"track":
			_rule_track(scene, f, dt, crew)
		"drop":
			_rule_drop(scene, f, dt, crew)
		"chase":
			_rule_chase(scene, f, dt, crew)
		"pit":
			_rule_pit(scene, f, dt, crew)
		"ring":
			_rule_ring(scene, f, dt, crew)
		"cross":
			_rule_cross(scene, f, dt, crew)
		"hit":
			_rule_hit(scene, f, dt, crew)
		"scorch":
			_rule_scorch(scene, f, dt, crew)
		"high":
			_rule_high(scene, f, dt, crew)
		"wind":
			_rule_wind(scene, f, dt, crew)
		"orbit":
			_rule_orbit(scene, f, dt, crew)
		"climb":
			_rule_climb(scene, f, dt, crew)
		"pass":
			_rule_pass(scene, f, dt, crew)
		"stunt":
			_rule_stunt(scene, f, dt, crew)
		"punch", "blown", "gust":
			game.hooks.feature("fight").judge(rule, scene, f, dt, crew)          # 殺陣（features/fight.gd）
		"sign":
			_rule_sign(scene, f, dt, crew)
		"roll":
			_rule_roll(scene, f, dt, crew)
		_:
			if _more() != null:
				_more().judge(rule, scene, f, dt, crew)          # つづきだけの決まり（倒れる・立て直す・よける・走り回る）


# 採用中のカメラが、その物・その人に貼ってあるか（features/tape_cam.gd）
func _rides(body: Node) -> bool:
	var tape: Node = game.hooks.feature("tape_cam")
	return tape != null and tape.rides(game.program_camera(), body)


# その物が、写っているか。その物に貼ったカメラの絵（物の目線）も、写っている事にする
func _covers(p: Node3D) -> bool:
	return _rides(p) or _shows(p.center_global(), [p.get_rid()])


# 一瞬の出来事（落ちる・当たる・鳴る）が、いまの画面で起きた。others＝役者のほかに足りない事 / thing＝起こした物に貼ってあるか。
# 全員が写っていれば、その場で撮れる。貼ったカメラで撮ったなら、そのあとに役者を写してもいい（出来事 → 驚く顔）
func _happened(i: int, f: Dictionary, dt: float, others: Array, thing: bool) -> void:
	var r: Array = game.judge.problems(f, true, thing)
	if r.is_empty() and others.is_empty():
		_met(i)
		return
	if others.is_empty() and bool(f["taped"]) and (thing or (f["present"] as Array).any(func(k: int) -> bool: return f["actors"][k]["vis"])):
		_react_t = game.judge.t
		_react_acc = 0.0
	r.append_array(others)
	_note(i, r, dt)


# 出来事のあとの、驚く顔。撮れたら true
func _reacts(i: int, f: Dictionary, dt: float, crew: bool) -> bool:
	if game.judge.t - _react_t > REACT_SEC:
		return false
	if not crew and game.judge.problems(f).is_empty():
		_react_acc += dt
		if _react_acc >= NEED_HALF:
			_met(i)
			return true
	return false


func _stuck() -> bool:
	return present().any(func(a: Node) -> bool: return a.beat_stuck())


# 数える・理由を控える、の共通の終わり方
func _count(i: int, reasons: Array, dt: float, need: float) -> void:
	if reasons.is_empty():
		_acc[i] = float(_acc[i]) + dt
		if float(_acc[i]) >= need:
			_met(i)
	else:
		_note(i, reasons, dt)


# 1：街を歩いてくる。歩いている二人と、街役の物が2つ以上。怪獣役の物は、まだ映ってはいけない
func _rule_stroll(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if _stuck():
		_note(i, ["役者が物にぶつかって、立ち止まった"], dt)
		return
	if not _all("beat_walking"):
		return          # 歩いていない間（戻っている・着いたあと）は、数えない
	var r: Array = game.judge.problems(f)
	if int(f["city_n"]) < game.judge.MIN_CITY:
		r.append("街役の物が%dつ以上映っていなかった" % game.judge.MIN_CITY)
	if f.get("monster_peek", false):
		r.append("怪獣が先に映っていた")
	if crew:
		r.append("スタッフが映っていた")
	_count(i, r, dt, NEED_STROLL)


# 2：怪獣あらわる。怪獣が、立っていて、街より大きく映る。二人は立ち位置②で見上げて固まる
func _rule_appear(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if _stuck():
		_note(i, ["役者が物にぶつかって、立ち止まった"], dt)
		return
	if not _all("beat_arrived"):
		return
	var r: Array = game.judge.problems(f)
	r.append_array(game.judge.kaiju_problems(f))
	if crew:
		r.append("スタッフが映っていた")
	if r.is_empty():
		var acts: Array = f["actors"]
		_wide_sum += game.judge.min_h(f) * dt
		_lead = int(f["monster"]["pid"])
	_count(i, r, dt, NEED_APPEAR)
	if lit[i]:
		_wide = _wide_sum / maxf(float(_acc[i]), 0.001)


# 爆発が起きた（judge.on_burst から）。怪獣の技の場面の間に起きた、最初の爆発を数える
func on_burst(pos: Vector3, src: int) -> bool:
	if holding:
		return true          # 録画を止めている間の爆発は、映画に映らない（使い損）
	var jd: RefCounted = game.judge
	# 背後で爆発（blast）の場面の間に起きた爆発：そこから BOOM_WINDOW 秒の映り方を数える
	var beats_now := list()
	if scene >= 0 and scene < beats_now.size() and str(_beat(scene).get("rule", "")) == "blast" and _waiting():
		if _boom_t >= 0.0 and jd.t - _boom_t < jd.BOOM_WINDOW:
			return true          # 数えている最中の爆発に、もう1つ重なった
		_reset_attack()
		_boom_t = jd.t
		jd.boom_t0 = jd.t
		jd.boom_pos = pos
		jd.boom_src = src
		jd.boom_power = 0
		return true
	var at := _rule_index("attack")
	if at < 0 or scene != at or at >= lit.size() or lit[at]:
		if at >= 0 and scene < at:
			_boom_before = true
			var shown := _rule_index("appear")
			if shown < 0 or shown >= lit.size() or not lit[shown]:
				jd.boom_early = true
		return true
	if _boom_t >= 0.0 and jd.t - _boom_t < FALL_WINDOW:
		return true          # 数えている最中の爆発に、もう1つ重なった
	_reset_attack()
	why[at] = {}
	_boom_t = jd.t
	jd.boom_t0 = jd.t
	jd.boom_pos = pos
	jd.boom_src = src
	jd.boom_power = 0
	# 直前まで映っていた街役の物と、立っている怪獣を控える
	for pid: int in _city_seen:
		var prop: Node3D = game.props.get(pid)
		if prop != null and not prop.absent and jd.t - float(_city_seen[pid]) <= SEEN_GRACE:
			_boom_snap[pid] = [prop.global_position, prop.global_basis.y.normalized()]
	for prop: Node3D in game.props.values():
		if prop.absent or jd.role_of(prop) != "monster" or _tipped(prop):
			continue
		if _lead == 0 or prop.pid == _lead:
			_mon_watch[prop.pid] = prop.global_position
	return true


# 3：怪獣の技。爆発が二人の背後に映る。そのあと FALL_WINDOW 秒のうちに、街役の物が2つ以上倒れる・吹き飛ぶ。怪獣は立ったまま
func _rule_attack(i: int, f: Dictionary, dt: float, crew: bool, t: float) -> void:
	if _boom_t < 0.0 or _boom_done:
		return
	var jd: RefCounted = game.judge
	var since := t - _boom_t
	if since <= jd.BOOM_WINDOW and not _boom_ok:
		var r: Array = jd.problems(f, false)
		if not f["fx_in"]:
			r.append("爆発が画面に入っていなかった")
		elif not f["fx_behind"]:
			r.append("爆発が二人より手前だった")
		if crew:
			r.append("スタッフが映っていた")
		if r.is_empty():
			_boom_acc += dt
			_boom_ok = _boom_acc >= NEED_BOOM
		else:
			_note(i, r, dt)
	for pid: int in _boom_snap:
		var prop: Node3D = game.props.get(pid)
		if prop == null or _fallen.has(pid):
			continue
		var was: Array = _boom_snap[pid]
		if prop.global_basis.y.normalized().dot(was[1] as Vector3) < TILT or prop.global_position.distance_to(was[0] as Vector3) > BLOWN_M:
			_fallen[pid] = true
	for pid: int in _mon_watch:
		var monster: Node3D = game.props.get(pid)
		if monster != null and (_tipped(monster) or monster.global_position.distance_to(_mon_watch[pid] as Vector3) > BLOWN_M):
			_mon_fell = true
	if since < FALL_WINDOW:
		return
	# 判定：ここで決まる。だめなら、次の爆発（「もう一度」）を待つ
	_boom_done = true
	# 判定の理由は、途中の映り方の理由より前に出す（重みを足す。大きいほど先）
	var bad := {}
	if not _boom_ok and _top_reason(i) == "":
		bad["爆発と二人が一緒に映る時間が足りなかった"] = 10.0
	if _fallen.size() < MIN_FALL:
		bad["街が倒れなかった（爆発のすぐあとに、街役の物が%dつ以上倒れること）" % MIN_FALL] = 11.0
	if _mon_watch.is_empty():
		bad["爆発のとき、怪獣が立っていなかった"] = 12.0
	elif _mon_fell:
		bad["怪獣まで倒れた"] = 13.0
	if bad.is_empty() and _boom_ok:
		_met(i)
		return
	for reason: String in bad:
		_note(i, [reason], float(bad[reason]))


# 4：怪獣が倒れる。この場面の間に、怪獣が「立っている → 倒れた」になる。倒す人は映ってはいけない
func _rule_topple(i: int, f: Dictionary, dt: float, crew: bool, t: float) -> void:
	var m: Dictionary = f["monster"]
	var standing: bool = m["exists"] and m["up"] and m["in"] and m["seen"]
	var prop: Node3D = game.props.get(_topple_pid) if _topple_pid != 0 else null
	if _fell_t < 0.0:
		if standing:
			_topple_pid = int(m["pid"])
			_up_seen_t = t
			if crew:
				_note(i, ["スタッフが映っていた"], dt)
			else:
				_up_acc += dt
			return
		if prop != null and _tipped(prop):
			if _up_acc >= NEED_UP and t - _up_seen_t <= 0.4:
				_fell_t = t
				_down_acc = 0.0
				_taint = t - _crew_t <= CREW_GRACE
			else:
				_note(i, ["怪獣が倒れるところが映っていなかった"], 1.0)
				_reset_topple()
			return
		if f["monster_down"]:
			_note(i, ["怪獣が、この場面の前に倒れていた（起こしてから倒す）"], dt)
		else:
			_note(i, ["立っている怪獣が映っていなかった"], dt)
		return
	if prop == null or not _tipped(prop):
		_reset_topple()          # 起こし直した：もう一度、立っている所から
		return
	if crew and t - _fell_t <= CREW_GRACE:
		_taint = true
	if _taint:
		_note(i, ["倒す人が映っていた"], dt)
		return
	var r: Array = []
	if not f["monster_down"]:
		r.append("倒れた怪獣が映っていなかった")
	if crew:
		r.append("スタッフが映っていた")
	if r.is_empty():
		_down_acc += dt
		if _down_acc >= NEED_DOWN:
			_met(i)
	else:
		_note(i, r, dt)


# 寄りに要る、二人の大きさ
func close_need() -> float:
	return maxf(CLOSE_MIN, _wide * CLOSE_TIMES)


# 5：勝利。倒れた怪獣の前で、二人が近づいて万歳。寄りで撮る
func _rule_cheer(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if _stuck():
		_note(i, ["役者が物にぶつかって、立ち止まった"], dt)
		return
	if not _all("beat_arrived"):
		return
	var r: Array = game.judge.problems(f)
	var acts: Array = f["actors"]
	if not f["close"] and present().size() >= 2:
		r.append("二人が近づいていなかった")
	if not f["monster_down"]:
		r.append("倒れた怪獣が映っていなかった")
	if r.is_empty() and game.judge.min_h(f) < close_need():
		r.append("寄りが足りない（二人を、今までより大きく映す）")
	if crew:
		r.append("スタッフが映っていた")
	_count(i, r, dt, NEED_CHEER)


# 見せる（どの台本でも使える）：着いた二人が、明るく映っている。
#   role＝その役の物も一緒に映る（"castle"：城役が、倒れず・裏を見せずに映る / "moon"：月役が画面に入る）
#   hide＝その役の物が映っていてはいけない（場所が変わった場面。"castle"）/ close＝寄りで大きく、二人が近づいている
# 動くカメラ：歩いている二人を映したまま、撮影カメラが動く（台車に載せる・押す・引かせる）。押す人が映ってはいけない
func _rule_track(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var cam: Vector3 = game.program_camera().global_position
	var step := 0.0 if _track_last == Vector3.INF else Vector2(cam.x - _track_last.x, cam.z - _track_last.z).length()
	_track_last = cam
	if step > TRACK_JUMP:
		return          # カメラを切り替えた
	if _stuck():
		_note(i, ["役者が物にぶつかって、立ち止まった"], dt)
		return
	if not _all("beat_walking"):
		return          # 歩いていない間は、数えない
	var r: Array = game.judge.problems(f)
	if crew:
		r.append("スタッフが映っていた")
	if r.is_empty() and step < TRACK_SPEED * dt:
		r.append("カメラが止まっていた（歩く二人と一緒に、カメラを動かす）")
	if not r.is_empty():
		_note(i, r, dt)
		return
	_track_m += step
	if _track_m >= NEED_TRACK:
		_met(i)


# 上から落ちる：立ち止まった二人を映している間に、そばで物が1m以上落ちる（画面の中で）。落とす人が映ってはいけない
func _rule_drop(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if _reacts(i, f, dt, crew):
		return
	var film: Node3D = game.program_camera()
	var cam: Camera3D = film.view_cam
	var vs := Vector2(film.view.size)
	var fell := false
	var on_it := false          # 落ちた物に貼ったカメラで撮っている
	for p: Node3D in game.props.values():
		if p.absent or p.holder != 0 or p.immovable or p.fixed or p.stored_in != 0 or p.kind in ["mark", "truck"]:
			continue
		var c: Vector3 = p.center_global()
		var top := maxf(float(_drop_top.get(p.pid, c.y)), c.y)
		_drop_top[p.pid] = top
		if top - c.y >= DROP_M and (_rides(p) or game.judge._in_frame(cam, vs, c)):
			fell = true
			on_it = on_it or _rides(p)
			_drop_top[p.pid] = c.y          # 同じ物は、もう一度持ち上がるまで数えない
	if not fell:
		return
	if not _all("beat_arrived"):
		_note(i, ["二人が立ち止まる前に落ちた"], dt)
		return
	_happened(i, f, dt, ["スタッフが映っていた（落とす人は映さない）"] if crew else [], on_it)


# 大岩に追われる：走って逃げる二人の後ろから、転がる物（回りながら進む物）が迫ってくる。押す人・引く人が映ってはいけない。
# 「後ろ」は二人の逃げる向きで決める（カメラの向きは問わない。正面から撮っても、横から撮ってもいい）
func _rule_chase(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if present().any(func(a: Node) -> bool: return a.is_flat()):
		_note(i, ["大岩に追いつかれて、ぺちゃんこになった（もっと離して転がす）"], dt)
		return
	if _stuck():
		_note(i, ["役者が物にぶつかって、立ち止まった"], dt)
		return
	if not _all("beat_walking"):
		return          # 走っていない間は、数えない
	var a0: Node3D = present()[0]
	var r: Array = game.judge.problems(f)
	if crew:
		r.append("スタッフが映っていた（押す人・引く人は映さない）")
	var mid: Vector3 = game.actors_mid()
	var goal: Vector3 = (a0.beat as Dictionary).get("to", mid)
	var run := Vector3(goal.x - mid.x, 0.0, goal.z - mid.z)
	if run.length() < 0.05:
		return
	run = run.normalized()
	var film: Node3D = game.program_camera()
	var cam: Camera3D = film.view_cam
	var vs := Vector2(film.view.size)
	var space := film.get_world_3d().direct_space_state
	var miss := "二人の後ろから、転がって迫る物が無かった"
	var chased := false
	var chaser: Node3D = null
	for p: Node3D in game.props.values():
		if p.absent or p.holder != 0 or p.kind in ["mark", "truck"]:
			continue
		var v: Vector3 = p.linear_velocity
		var flat := Vector3(v.x, 0.0, v.z)
		if flat.length() < CHASE_SPEED or p.angular_velocity.length() < CHASE_SPIN or flat.dot(run) <= 0.0:
			continue
		var c: Vector3 = p.center_global()
		var rel := Vector3(c.x - mid.x, 0.0, c.z - mid.z)
		if rel.dot(run) > 0.3:
			miss = "転がる物が、二人の前にあった（後ろから迫って見えない）"
			continue
		var near := INF
		for a: Node3D in present():
			near = minf(near, Vector2(c.x - a.global_position.x, c.z - a.global_position.z).length())
		if near > CHASE_NEAR:
			miss = "転がる物が、二人から遠かった"
			continue
		chaser = p
		if not game.judge._in_frame(cam, vs, c) or game.judge._blocked(space, cam.global_position, c, [film.get_rid(), p.get_rid()]):
			miss = "転がって迫る物が、映っていなかった"
			continue
		chased = true
		break
	if chaser != null and not crew and _cross_cut(dt, chaser, chased, r.is_empty()):
		_met(i)
		return
	if not chased:
		r.append(miss)
	_count(i, r, dt, NEED_CHASE)


# 切り返し（撮れても止まらない依頼は、どのカメラでも。ほかの依頼は、どちらかを貼ったカメラで撮った時だけ）：逃げる側と、迫る側を、別々に写しても、つなげば追われて見える。
#   逃げる側＝出ている全員が、ちゃんと映っている（clear）・だれかに貼ったカメラ（features/tape_cam.gd）で撮っている
#   迫る側＝転がる物が映っている（shown）・その物に貼ったカメラで撮っている
# 本当に追われている間だけ数える（岩が、後ろの近い所を転がっている）。両方がたまれば撮れた。
# 貼っていない1台に両方が映っている間は、数えない（それは、ふつうの撮り方。_rule_chase の NEED_CHASE で決まる）
func _cross_cut(dt: float, chaser: Node3D, shown: bool, clear: bool) -> bool:
	var on_run: bool = present().any(func(a: Node) -> bool: return _rides(a.stand_in if a.stand_in != null else a))
	var on_rock: bool = _rides(chaser)
	if not on_run and not on_rock and shown and clear:
		return false
	if on_run or clear:
		_halves[0] += dt
	if on_rock or shown:
		_halves[1] += dt
	_half_taped = _half_taped or on_run or on_rock
	if not keeps_rolling() and not _half_taped:
		return false
	return float(_halves[0]) >= NEED_HALF and float(_halves[1]) >= NEED_HALF


# 穴に飛び込んで、大岩をよける（転がる大岩・予告編の落ち）：二人が穴の役の物の中（板なら、立てた板の後ろ。pit_board.gd）でしゃがみ、
# そのそばを、転がる物が通る。穴の中なので、顔が隠れていても・小さくてもいい（画面に入っていればいい）
func _rule_pit(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if present().any(func(a: Node) -> bool: return a.is_flat()):
		_note(i, ["穴に入る前に、大岩にぺちゃんこにされた"], dt)
		return
	if _stuck():
		_note(i, ["役者が物にぶつかって、立ち止まった（役者を見て F で、③の立ち位置を穴の役の物の中に教える）"], dt)
		return
	if not _all("beat_arrived"):
		return
	var r: Array = []
	var acts: Array = f["actors"]
	# 穴の役の物に貼ったカメラ（穴の中から見上げる）は、二人の絵。転がる物に貼ったカメラなら、少し前に二人を写してあればいい
	var in_hole := str(f["ride_role"]) == "pit"
	var riding: bool = game.props.values().any(func(p: Node3D) -> bool: return not p.absent and p.linear_velocity.length() >= CHASE_SPEED and _rides(p))
	for a: Node3D in present():
		if not acts[a.aid]["in"] and not (in_hole or (riding and game.judge.cut_seen(int(a.aid), false))):
			r.append("%sが画面に入っていない" % a.label)
			continue
		var pit: Node3D = a.in_pit()
		if pit == null:
			r.append(_pit_miss(a))
		elif PitBoard.is_board(pit):
			# 板の後ろ：絵のある側から撮っているか・頭だけ出しているか
			if not in_hole and not riding and not PitBoard.faces(pit, flow, game.program_camera().view_cam.global_position):
				r.append("穴の裏側が映っていた（絵のある側から撮る）")
			elif a.stand_in != null and a.stand_in.get("vis") != null and not str(a.stand_in.vis.current).contains("crouch"):
				r.append("%sがしゃがんでいない（頭だけ出す）" % a.label)
	if crew:
		r.append("スタッフが映っていた（押す人・引く人は映さない）")
	var mid: Vector3 = game.actors_mid()
	var passing := false
	var miss := "穴のそばを、転がる物が通らなかった"
	for p: Node3D in game.props.values():
		if p.absent or p.holder != 0 or p.kind in ["mark", "truck"] or (flow.casting.get(p.pid, "") == "pit"):
			continue
		var v: Vector3 = p.linear_velocity
		if Vector3(v.x, 0.0, v.z).length() < CHASE_SPEED or p.angular_velocity.length() < CHASE_SPIN:
			continue
		var c: Vector3 = p.center_global()
		if Vector2(c.x - mid.x, c.z - mid.z).length() > PIT_PASS:
			continue
		if not _covers(p):
			miss = "穴のそばを転がる物が、映っていなかった"
			continue
		passing = true
		break
	if not passing:
		r.append(miss)
	_count(i, r, dt, NEED_PIT)


# 穴に入っていない時に、どうすればいいか
func _pit_miss(a: Node3D) -> String:
	for p: Node3D in game.props.values():
		if str(flow.casting.get(p.pid, "")) == "pit" and not p.absent and PitBoard.is_board(p):
			if not PitBoard.stands(p, flow):
				return "穴の板が倒れている（立てて、その後ろにしゃがむ）"
			return "%sが穴の板の後ろにいない（役者を見て F で、③の立ち位置を板の後ろに教える）" % a.label
	return "%sが穴に入っていない（役者を見て F で、③の立ち位置を穴の役の物の中に教える）" % a.label


# ---- 名場面のパロディ用の決まり（ring・cross・hit・scorch・high・wind・orbit・climb・pass） ----

func _view() -> Array:
	var film: Node3D = game.program_camera()
	return [film, film.view_cam, Vector2(film.view.size), film.get_world_3d().direct_space_state]


# その点が、撮影カメラに映っているか（画面の中にあって、隠れていない）
func _shows(point: Vector3, skip: Array) -> bool:
	var v := _view()
	var cam: Camera3D = v[1]
	if not game.judge._in_frame(cam, v[2], point):
		return false
	var ex: Array = [(v[0] as Node3D).get_rid()]
	ex.append_array(skip)
	return not game.judge._blocked(v[3], cam.global_position, point, ex)


func _rig() -> Node:
	return game.hooks.feature("contraptions")


# 鳴る：二人が映っている間に、目覚まし時計か押しボタンが、画面の中で鳴る（カップ麺の3分・合図のチン）
func _rule_ring(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if not _all("beat_arrived"):
		return
	if _reacts(i, f, dt, crew):
		return
	var others: Array = ["スタッフが映っていた"] if crew else []
	var rig := _rig()
	var heard := false
	var off := false
	var on_it := false          # 鳴った物に貼ったカメラで撮っている
	if rig != null:
		for pid: int in rig.rang:
			var p: Node3D = game.props.get(pid)
			if p == null or float(game.take_t) - float(rig.rang[pid]) > RING_WINDOW:
				continue
			if _covers(p):
				heard = true
				on_it = on_it or _rides(p)
			else:
				off = true
	if not heard:
		var r: Array = game.judge.problems(f)
		r.append_array(others)
		r.append("鳴った物が、映っていなかった" if off else "時計もボタンも、鳴らなかった")
		_note(i, r, dt)
		return
	_happened(i, f, dt, others, on_it)


# 月の前を横切る：月役の物の前を、役者が横切る（画面の上で、月の丸に重なって動く）。シルエットなので、顔の明るさは問わない
func _rule_cross(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var moving: Array = []
	for a: Node in present():
		if a.beat_walking():
			moving.append(a)
	if moving.is_empty():
		return
	var r: Array = game.judge.problems(f, false)
	if crew:
		r.append("スタッフが映っていた")
	var flying: bool = moving.any(func(a: Node) -> bool: return _rides(a.stand_in if a.stand_in != null else a))
	var moon: Node3D = null
	for p: Node3D in game.props.values():
		if not p.absent and game.judge.role_of(p) == "moon":
			moon = p
	if moon == null:
		r.append("月役の物が決まっていない（物を見て Y で月の役にする）")
		_note(i, r, dt)
		return
	var v := _view()
	var cam: Camera3D = v[1]
	var c: Vector3 = moon.center_global()
	if not _covers(moon):
		r.append("月が映っていなかった")
		_note(i, r, dt)
		return
	var at := cam.unproject_position(c)
	var rad := at.distance_to(cam.unproject_position(c + cam.global_basis.x * maxf(moon.half.x, moon.half.y))) * 1.15
	var depth := (c - cam.global_position).dot(-cam.global_basis.z)
	var over := flying          # 飛んでいる人に貼ったカメラに、月が写っている
	for a: Node in moving:
		var chest: Vector3 = a.chest_pos()
		if _rides(moon):
			over = over or bool(f["actors"][int(a.aid)]["shown"])          # 月に貼ったカメラの前を、横切った
			continue
		if cam.is_position_behind(chest) or (chest - cam.global_position).dot(-cam.global_basis.z) >= depth:
			continue
		if cam.unproject_position(chest).distance_to(at) <= rad or cam.unproject_position(a.head_pos()).distance_to(at) <= rad:
			over = true
	if not over:
		r.append("月の前を、横切っていなかった（画面の上で、月に重ねる）")
	_count(i, r, dt, NEED_CROSS)


# 当たる：動いている物（振り子・投げた物・転がる物）が、役者に当たる。当たった役者は、のけぞる（雇った役者だけ）
func _rule_hit(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if _reacts(i, f, dt, crew):
		return
	var others: Array = ["スタッフが映っていた（落とす人・投げる人は映さない）"] if crew else []
	var hit: Node = null
	var by: Node3D = null
	# 飴ガラスのびんが、役者の頭で割れた（割れると物は消えるので、割れた側に聞く。のけぞりも、もう済んでいる）
	var glass: Node = game.hooks.feature("candy_glass")
	if glass != null and glass.fresh_smack(present()):
		_happened(i, f, dt, others, false)
		return
	for p: Node3D in game.props.values():
		if p.absent or p.holder != 0 or p.kind in ["mark", "truck"] or p.linear_velocity.length() < HIT_SPEED:
			continue
		for a: Node in present():
			var c: Vector3 = p.center_global()
			if c.distance_to(Geometry3D.get_closest_point_to_segment(c, a.chest_pos(), a.head_pos())) <= HIT_NEAR + maxf(p.half.x, maxf(p.half.y, p.half.z)) * 0.5:
				hit = a
				by = p
	if hit == null:
		var r: Array = game.judge.problems(f)
		r.append_array(others)
		r.append("役者に、何も当たらなかった")
		_note(i, r, dt)
		return
	if hit.get("stand_in") == null:
		hit.knock(Vector3(by.linear_velocity.x, 0.0, by.linear_velocity.z).normalized() * 2.4 + Vector3(0, 1.4, 0))
	_happened(i, f, dt, others, _rides(by))


# 焦げる：点火トーチの炎が、役者のすぐそばで燃えている（お尻に火）。火を付ける人・ボタンを押す人は映さない
func _rule_scorch(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var rig := _rig()
	var near := false
	var seen := false
	var on_it := false          # 燃えているトーチに貼ったカメラで撮っている
	if rig != null:
		for pid: int in rig.flames:
			var t: Node3D = game.props.get(pid)
			if t == null:
				continue
			var head: Vector3 = t.global_transform * rig.TORCH_HEAD
			for a: Node in present():
				if head.distance_to(a.global_position + Vector3(0, 0.6, 0)) <= SCORCH_NEAR:
					near = true
					on_it = on_it or _rides(t)
					seen = seen or on_it or _shows(head, [t.get_rid()])
	var r: Array = game.judge.problems(f, true, on_it)
	if crew:
		r.append("スタッフが映っていた")
	if not near:
		r.append("炎が、役者のそばで燃えていなかった")
	elif not seen:
		r.append("炎が映っていなかった")
	_count(i, r, dt, NEED_SCORCH)


# 高い所：二人とも、床より高い所（台・バルコニー・箱の上）に立っている（船の舳先・頂上）
func _rule_high(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if not _all("beat_arrived"):
		return
	var r: Array = game.judge.problems(f)
	if crew:
		r.append("スタッフが映っていた")
	for a: Node3D in present():
		if a.global_position.y < HIGH_M:
			r.append("%sが、高い所に立っていなかった（役者を見て F で、台や箱の上を立ち位置に教える）" % str(a.label))
	_count(i, r, dt, NEED_HIGH)


# 風：回っている送風機の風を、二人が正面から受けている（両手を広げる・髪がなびく）
func _rule_wind(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if not _all("beat_arrived"):
		return
	var r: Array = game.judge.problems(f)
	if crew:
		r.append("スタッフが映っていた")
	var rig := _rig()
	var windy := 0
	var running := false
	if rig != null:
		for pid: int in rig.fans:
			var fan: Node3D = game.props.get(pid)
			if fan == null:
				continue
			running = true
			var count := 0
			for a: Node in present():
				if rig.in_wind(fan, a.chest_pos()):
					count += 1
			windy = maxi(windy, count)
	if not running:
		r.append("送風機が回っていなかった")
	elif windy < present().size():
		r.append("出ている役者が全員、送風機の風の正面にいなかった")
	_count(i, r, dt, NEED_WIND)


# 回り込む：止まった二人を映したまま、カメラが二人のまわりを回る（向きが ORBIT_RAD 変わる）。
# "still"：映っている役が動いたら、角度を数え直す ／ "air"：宙に止まった物が、これだけ映っている
func _rule_orbit(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var mid: Vector3 = game.actors_mid()
	var cam: Vector3 = game.program_camera().global_position
	var ang := atan2(cam.x - mid.x, cam.z - mid.z)
	var step := 0.0 if is_nan(_orbit_last) else absf(wrapf(ang - _orbit_last, -PI, PI))
	_orbit_last = ang
	if step > 0.3 or not _all("beat_arrived"):
		return          # カメラの切り替え・まだ着いていない
	var r: Array = game.judge.problems(f)
	if crew:
		r.append("スタッフが映っていた（カメラを押す人は映さない）")
	# 時間が止まって見えるか（features/frozen_time.gd）
	var b: Dictionary = _beat(i)
	var frozen: Node = game.hooks.feature("frozen_time")
	if frozen != null and bool(b.get("still", false)):
		for who: String in frozen.moved():
			r.append("%sが動いて、時間が止まって見えなかった" % who)
			_orbit_sum = 0.0
	if frozen != null and int(b.get("air", 0)) > 0 and frozen.floating().size() < int(b["air"]):
		r.append("宙に止まった物が、足りなかった（つるす・スロー光線で受ける・カメラの陰で持つ）")
	if not r.is_empty():
		_note(i, r, dt)
		return
	if step < 0.002:
		_note(i, ["カメラが、二人のまわりを回っていなかった"], dt)
		return
	_orbit_sum += step
	if _orbit_sum >= ORBIT_RAD:
		_met(i)


# 駆け上がる：二人が、この場面の始まりより CLIMB_M 以上高い立ち位置に着く（階段・坂・箱を上る）
func _rule_climb(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if _climb_y0.is_empty():
		for a: Node3D in game.actors:
			_climb_y0.append(a.global_position.y)
	if not _all("beat_arrived"):
		if _stuck():
			_note(i, ["役者が段差にぶつかって、上れなかった（坂や低い段を並べる）"], dt)
		return
	var r: Array = game.judge.problems(f)
	if crew:
		r.append("スタッフが映っていた")
	for a: Node3D in present():
		if a.global_position.y < float(_climb_y0[int(a.aid)]) + CLIMB_M:
			r.append("%sが、上っていなかった（役者を見て F で、上の立ち位置を高い所に教える）" % a.label)
	_count(i, r, dt, NEED_HIGH)


# 看板の前で：手描きの看板（会社の名前など。features/signboard.gd）と、着いた役者が一緒に映る
func _rule_sign(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if _stuck():
		_note(i, ["役者が物にぶつかって、立ち止まった"], dt)
		return
	if not _all("beat_arrived"):
		return
	var r: Array = game.judge.problems(f)
	var board: Node = game.hooks.feature("signboard")
	if board == null or not board.showing():
		r.append("手描きの看板が映っていなかった（板やパネルに会社の名前を描いて、表をカメラへ向ける）")
	if crew:
		r.append("スタッフが映っていた")
	_count(i, r, dt, NEED_SHOW)


# 一人ずつ寄り（会社の紹介動画の社員紹介）：出ている役を一人ずつ、寄りで大きく映す（決めポーズ）。
# 一人分が撮れたら、次の人の番。止めずにカメラを振って寄る（撮影技術の加算。features/camera_craft.gd）か、
# 1 で録画を止めて、カメラを寄せ直してから回す。全員そろうと、場面が撮れる。
# 頭が画面から切れていても（見切れ）撮れたことにするが、精算で少し引かれる。
# 同じ人が、場転のたびに役を替えて（Y）全部を演じてもいい
func _rule_roll(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var aid := roll_target()
	if aid < 0:
		_met(i)
		return
	var who: CharacterBody3D = game.actors[aid]
	if who.beat_stuck():
		_note(i, ["役者が物にぶつかって、立ち止まった"], dt)
		return
	if not who.beat_arrived():
		return
	var r: Array = game.judge.problems(f)
	var acts: Array = f["actors"]
	if r.is_empty() and float(acts[aid]["h"]) < ROLL_MIN:
		r.append("寄りが足りない（カメラを%sへ寄せて、胸から上を大きく映す）" % role_name(aid))
	if crew:
		r.append("スタッフが映っていた")
	if not r.is_empty():
		_note(i, r, dt)
		return
	_acc[i] = float(_acc[i]) + dt
	if float(_acc[i]) < NEED_SHOW:
		return
	# 一人分、撮れた（頭が切れていれば、見切れとして控える）
	_acc[i] = 0.0
	roll_done[aid] = true
	if not bool(acts[aid].get("head", true)):
		roll_cut[aid] = true
	var c := roll_count()
	var next := roll_target()
	if next < 0:
		game.host_ev("toast", ["%sの寄り、OK！（%d/%d）　社員紹介、そろった" % [role_name(aid), c.x, c.y], 0])
		_met(i)
		return
	game.host_ev("sfx", ["ui_ok", null])
	if cut_mode() and game.state == game.S.TAKE:
		game.host_ev("toast", ["%sの寄り、OK！（%d/%d）　次は%s：止めずにカメラを振って寄る（撮影技術）か、1 で止めて寄せ直す" % [role_name(aid), c.x, c.y, role_name(next)], 0])
	else:
		game.host_ev("toast", ["%sの寄り、OK！（%d/%d）　次は%s" % [role_name(aid), c.x, c.y, role_name(next)], 0])
	_enter(i, false)


# 走り抜ける：大きな物（車・バスの書割・台車に載せた物）が、画面の中を PASS_M 以上走る（役者は問わない）
func _rule_pass(i: int, _f: Dictionary, dt: float, crew: bool) -> void:
	var r: Array = []
	if crew:
		r.append("スタッフが映っていた（押す人・引く人は映さない）")
	var best := 0.0
	for p: Node3D in game.props.values():
		if p.absent or p.holder != 0 or p.kind in ["mark", "truck"] or maxf(p.half.x, maxf(p.half.y, p.half.z)) < PASS_SIZE:
			continue
		var v: Vector3 = p.linear_velocity
		if Vector2(v.x, v.z).length() < PASS_SPEED or not _covers(p):
			continue
		if r.is_empty():
			_pass_m[p.pid] = float(_pass_m.get(p.pid, 0.0)) + Vector2(v.x, v.z).length() * dt
		best = maxf(best, float(_pass_m.get(p.pid, 0.0)))
	if best >= PASS_M:
		_met(i)
	elif best <= 0.0:
		_note(i, r if not r.is_empty() else ["大きな物が、画面の中を走らなかった"], dt)


# スタント：役に入った人が、決めた動き（"moves" のどれか）を、カメラの前でやり切る。"times" 回（書いていなければ1回）。
# 跳び越える・よじ登る・滑り込む・飛び移る・転がるの、始まりから終わりまでの STUNT_SEEN が映っていて、そのあと、のびなければ1回。
#   飛び移る：下が抜けている所（踏み切りより VOID_DEEP 低い）を "gap" m 跳び越えて、踏み切りより 1.2m より下でない所に着く。
#     向こうの縁にぶら下がって、よじ登っても、飛び移った事にする
#   "with"：その役の物も、いっしょに映す（"monster"）／"under"：何かの下をくぐる（滑り込む）
func _rule_stunt(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var b: Dictionary = _beat(i)
	var moves: Array = b.get("moves", ["vault"])
	var parkour: Node = game.hooks.feature("parkour")
	var beside: bool = str(b.get("with", "")) != "monster" or bool(f["monster_peek"])
	var body: Node3D = null
	for a: Node3D in present():
		if a.stand_in == null or a.stand_in.get("peer_id") == null:
			continue
		body = a.stand_in
		var who := int(body.peer_id)
		var row: Dictionary = _stunt.get(who, {"on": "", "wait": -1.0, "n": 0})
		_stunt[who] = row
		var now := str(parkour.doing(who)) if parkour != null else ""
		if row.on == "leap" and (now in ["fall", "hang", "climb"] or (now == "" and str(body.vis.current) == "jump")):
			now = "leap"                      # 落ちてくる所も、縁にぶら下がって登る所も、飛び移りの続き
		elif now == "hang":
			now = "climb"
		if float(body.down) > 0.0:
			if float(row.wait) >= 0.0 or row.on != "":
				_note(i, ["%sが、のびてしまった" % a.label], 1.0)
			row.wait = -1.0
			row.on = ""
			continue
		if row.on != "" and now != row.on:
			var r := _stunt_miss(b, row, body, str(a.label))
			row.on = ""
			if r == "":
				row.wait = FLOW_SAFE if b.get("flow", false) else STUNT_SAFE
			else:
				_note(i, [r], 1.0)
		if now in moves:
			if row.on == "":
				row.merge({"on": now, "all": 0.0, "seen": 0.0, "crew": 0.0, "alone": 0.0, "over": 0.0, "under": false,
					"from": body.global_position, "last": body.global_position}, true)
			row.all += dt
			if crew:
				row.crew += dt
			elif f["actors"][a.aid]["vis"] or _shows(a.chest_pos(), [body.get_rid()]):
				row.seen += dt
				if not beside:
					row.alone += dt
			var step: Vector3 = body.global_position - (row.last as Vector3)
			row.last = body.global_position
			if now == "leap" and (row.from as Vector3).y - _floor_under(body) >= VOID_DEEP:
				row.over += Vector2(step.x, step.z).length()
			if not row.under and b.get("under", false):
				row.under = _roof_over(body)
		if float(row.wait) >= 0.0:
			row.wait -= dt
			if float(row.wait) < 0.0:
				row.n += 1
				_acc[i] = float(row.n)
				if int(row.n) >= int(b.get("times", 1)):
					_met(i)
					return
				_broadcast()
	if body == null:
		_note(i, ["スタントは、班の誰かが役に入ってやる（雇った役者・パネルには出来ない）"], dt)


# その動きが、数えられない理由（""＝よし）
func _stunt_miss(b: Dictionary, row: Dictionary, body: Node3D, label: String) -> String:
	var name := str(MOVES.get(row.on, "動く"))
	if row.on == "leap":
		if body.global_position.y - (row.from as Vector3).y < -1.2:
			return "向こうへ届かず、落ちてしまった"
		if float(row.over) < 0.3:
			return "跳んだ下が、ただの床だった（高い所から、高い所へ跳ぶ）"
		if float(row.over) < float(b.get("gap", GAP_M)):
			return "飛び移る幅が、足りなかった（もっと離す・走って跳ぶ）"
	if b.get("under", false) and not row.under:
		return "何もくぐらずに、%s（怪獣の足の間・物の下をくぐる）" % str({"slide": "滑った", "roll": "転がった"}.get(row.on, "動いた"))
	if float(row.crew) > float(row.all) * (1.0 - STUNT_SEEN):
		return "%sところに、スタッフが映っていた" % name
	if float(row.seen) < float(row.all) * STUNT_SEEN:
		return "%sが%sところが、映っていなかった" % [label, name]
	if float(row.alone) > float(row.seen) * 0.5:
		return "%sところに、怪獣が映っていなかった" % name
	return ""


# その人の真下の床の高さ（何も無ければ、ずっと下）
func _floor_under(body: Node3D) -> float:
	var at: Vector3 = body.global_position + Vector3(0, 0.3, 0)
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 8.0, 1 | 2)
	q.exclude = [body.get_rid()]
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
	return float(hit.position.y) if not hit.is_empty() else -INF


# 物の下をくぐっているか（頭の上 UNDER_M までに、物がある）
func _roof_over(body: Node3D) -> bool:
	var at: Vector3 = body.global_position + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.UP * UNDER_M, 2)
	q.exclude = [body.get_rid()]
	return not game.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _rule_show(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	if _stuck():
		_note(i, ["役者が物にぶつかって、立ち止まった"], dt)
		return
	if not _all("beat_arrived"):
		return
	var b: Dictionary = _beat(i)
	var r: Array = game.judge.problems(f)
	match str(b.get("role", "")):
		"castle":
			if not f.get("castle", false):
				r.append("城の裏側が映っていた" if f.get("castle_back", false) else ("城役の物が映っていなかった" if f.get("castle_any", false) else "城役の物が決まっていない（物を見て Y で城の役にする）"))
		"moon":
			if not f.get("moon", false):
				r.append("月役の物が映っていなかった（物を見て Y で月の役にする）")
		var want:
			# 名場面のパロディの役（船・玄関・カップ麺 など。production_cast.gd の SCRIPT_ROLES）
			if want != "" and not (f.get("roles_in", {}) as Dictionary).has(want):
				var title: String = Cast.role_title(want, game.production.story() if game.production != null else "")
				r.append("%sの物が映っていなかった（物を見て Y で%sにする）" % [title, title])
	# 場所が変わった場面：前の場面の物が映っていたら、同じ場所に見える（場転で、片づける・隠す）
	match str(b.get("hide", "")):
		"castle":
			if f.get("castle", false) or f.get("castle_back", false):
				r.append("前の場面の城が映っていた（場所が変わったように見えない。片づけるか、隠す）")
	if b.get("close", false):
		var acts: Array = f["actors"]
		if not f["close"] and present().size() >= 2:
			r.append("二人が近づいていなかった")
		elif r.is_empty() and game.judge.min_h(f) < CLOSE_MIN:
			r.append("寄りが足りない（カメラを二人へ寄せる）")
	if crew:
		r.append("スタッフが映っていた")
	_count(i, r, dt, NEED_SHOW)


# 背後で爆発（どの台本でも使える）：この場面の間に起きた爆発が、二人の背後に、二人と一緒に映る。
# 爆発から judge.BOOM_WINDOW 秒のうちに NEED_BOOM 秒。だめなら、次の爆発を待つ
func _rule_blast(i: int, f: Dictionary, dt: float, crew: bool, t: float) -> void:
	if _boom_t < 0.0 or _boom_done:
		return
	var jd: RefCounted = game.judge
	if t - _boom_t <= jd.BOOM_WINDOW:
		var r: Array = jd.problems(f, false)
		if not f["fx_in"]:
			r.append("爆発が画面に入っていなかった")
		elif not f["fx_behind"]:
			r.append("爆発が二人より手前だった")
		if crew:
			r.append("スタッフが映っていた")
		if r.is_empty():
			_boom_acc += dt
			if _boom_acc >= NEED_BOOM:
				_boom_done = true
				_met(i)
		else:
			_note(i, r, dt)
		return
	# 間に合わなかった：次の爆発を待つ
	if _top_reason(i) == "":
		_note(i, ["爆発と二人が一緒に映る時間が足りなかった"], 1.0)
	_boom_t = -1.0
	_boom_acc = 0.0


# テイクの結果（場面ごとの成否と、撮れなかった理由）
func results() -> Array:
	var out: Array = []
	var beats := list()
	var titles: Array = flow.job()["scenes"]
	var film_out: bool = float(game.take_t) >= film_sec() - 0.05
	for i in beats.size():
		var ok: bool = i < lit.size() and bool(lit[i])
		var rule := str(beats[i].get("rule", ""))
		var detail := ""
		if ok:
			detail = "%.1f秒で成立" % float(met_at[i])
		elif i >= _entered.size() or not _entered[i]:
			detail = "カードがいっぱいになって、この場面まで進まなかった" if film_out else "この場面まで進めなかった（台本を読める人が、1 で進める）"
		else:
			detail = _top_reason(i)
			if detail == "" and rule == "attack" and _boom_t < 0.0 and _boom_before:
				detail = "爆発が、この場面より前に起きた（順序が違う）"
			if detail == "":
				detail = str(NO_REASON.get(rule, "映る時間が足りなかった"))
		out.append({"ok": ok, "title": str(titles[i]) if i < titles.size() else "", "detail": detail, "at": float(met_at[i]) if i < met_at.size() else -1.0})
	return out


# ---- 登録（feature_hooks.gd）。決まった名前の関数を持っていると、中心の側が呼ぶ ----

func hook_events() -> Array:
	return ["beat", "spots"]


# 場面の進み：いまの場面・撮れた場面のランプ・稽古かどうか
func hook_event(n: String, a: Array) -> void:
	if n == "spots":
		if not multiplayer.is_server():
			_set_spots(a[0], a[1])
		return
	receive(a[0])


# 場面の進み（いまの場面・ランプ）は、見返しでも同じに流す
func hook_rec_events() -> Array:
	return ["beat"]


func hook_sync(who: int) -> void:
	sync_to(who)
	if multiplayer.is_server() and who != multiplayer.get_unique_id():
		game.ev.rpc_id(who, "spots", [spots, last_taught])


# 準備中にテイクを始める直前：通し稽古は、ここまで。役者は最初の立ち位置へ戻る
func hook_take_ready() -> void:
	host_reset()


# 本番が始まった：場面は最初から。ランプは全部消えている（この知らせは、見返しの最初にも流れる）。
# カット割りの依頼では、カチンコの合図で、最初の場面がそのまま始まる
func hook_take_start() -> void:
	if active():
		host_reset()
		_broadcast()
		if cut_mode():
			_enter(0, false)
		if keeps_rolling():
			game._auto_cut = INF          # 全部撮れても、3秒後に自動では終わらない（main.gd の _auto_cut）


func hook_take_cut() -> void:
	host_reset()


func hook_retake_done() -> void:
	host_reset()


func hook_playback(on: bool) -> void:
	playback_changed(on)


# 依頼を受けた：前の現場のバミリをはがし、場面を最初へ戻す
func hook_new_job() -> void:
	host_new_job()


# 場面の列を持つ依頼のときだけ、採点をこちらへ回す（リール・ランプは _process）
func hook_production_applied() -> void:
	refresh()
