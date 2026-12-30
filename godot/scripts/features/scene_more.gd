extends Node
## 場面のつづき（docs/production/scene-more.md）。台本の1場面を、「撮れた！」で終わらせず、話を転がす。
##   ・場面の決まりが撮れると、録画を止めずに、つづきの出来事が始まる（production_script.gd の beats の "more"。順に1つずつ）
##   ・つづきは、いま使った物が、思った通りに行かない形にする（用意は増えない）。手を動かさないと起きない事だけ
##   ・場面が撮れたかどうかは、今まで通り、最初の決まりだけで決まる。つづきは、撮れた分だけギャラに上乗せ。撮れなくても何も引かれない
##   ・つづきの間は、守る事（映り込み・機材・寄り引き・長さ）も借り時間も数えない（production_flow.gd の in_more）。起きなかったつづきの間は、
##     できあがった映画から落とす（features/editors.gd の idle）。倒れた物は、あとからでも F で起こせる
##   ・1 で、いつでも切り上げて次へ。2 で、いまのつづきをもう一度。待っても起きなければ、「もういい、次！」で終わる
##   ・いま出来ない事（倒れない物・役に入った人がいないスタント）は、言わずに飛ばす
## 決めるのはホスト。"scene_more" の合図で全員へ
##
## つづき1つの書き方：beats の1場面と同じ（rule・who・gait・pose・look・face・music…）に、足して
##   name＝短い名前 / say＝現場で飛ぶ声 / dir＝ト書き / lines＝せりふ。to を書かなければ、いまいる所で演じる（当てられてずれた所から、歩いて戻らない）
## つづきだけで使える決まり：
##   fall＝役の物（"role"）が、映っている所で倒れる（吊った物・台の上の物は、落ちてもいい） / raise＝倒れた役の物を、立て直す（この2つの番の間だけ、その物を見て F で、倒す・起こす。ロープで吊ってある物は、落とす）
##   dodge＝飛んで来た物の下で、しゃがんでよける / dash＝走り回る役者を、カメラが追う
##  カメラで付けるオチ（どれも、始まった時の画面から、どれだけ変わったかで見る）
##   push＝顔へ寄る / approach＝役者がカメラの前まで来る / pull＝引く（"role" も映す） / depart＝役者が背中で去る
##   away＝人を離れて、役の物だけを映す（"above"：真上から） / exit＝役者が画面の外へ出て、だれもいない所が残る
##   tilt＝カメラを傾ける / shake＝カメラを揺らす / gone＝板や煙で隠れている間に逃げて、どけると、いない / dark＝ライトを消して、影だけにする
##   loom＝物が、カメラへ向かって来る / stir＝止まっていた物が、ひとりでに動く / crew＝撮っている班が、画面に入る
##  同じオチを、2本の台本で使わない（tests/ochi_test.gd が見張る）
##  "walk"："approach"・"depart"＝その決まりでなくても、雇った役者を歩かせる / "calm"＝爆発に、よろけない
##  "sunset"＝本当に日が暮れる（features/night_sky.gd。夜になってから、撮れる）
##  "own_boom"＝依頼主が持ちこんだ火薬が、役者のうしろで爆発する（最後の一本だけ。班の爆発は、もう使った後なので）
## "ablaze"：そのつづきの間、役者のお尻に火が付いている（features/pants_fire.gd）
const WAIT := 15.0            # この秒数、待つ
const AGAIN := 6.5            # これだけ待たされると、もう一度、大きな声で言う
const GAP := 0.7              # 撮れてから、次のつづきが始まるまで（いま起きた事を、見せる間）
const COINS := [30, 50, 70]   # 場面の中で、1つ目・2つ目・3つ目のつづき
const PAPER := Color("fffaf0")  # 台本の紙（依頼主の思いつきは、黄色い紙）
const NEED_DASH := 1.6        # 走り回る：走っている役者が映っている秒数
const DASH := 2.3             # これより速ければ、走っている（m/秒）
const STOOD := 0.8            # 立っている（上向きの傾き）
const SINK := 0.6             # 吊った月・台の上の皿は、これだけ落ちれば「倒れた」
const NEAR := 11.0            # 役者から、この距離までの物だけを当てにする（m。事務所や廃材置き場の物は、数えない）
const NEED_STOOD := 0.5       # 立て直した物が、立ったままでいる秒数
const DODGE_NEAR := 0.85      # よける：飛んで来た物が、しゃがんだ頭の上の、これだけ近くを通る（m。横）
const DODGE_SPEED := 1.2
const SWAY := 4.0             # 起き上がった怪獣が、ひとりでに倒れるのを待つ秒数
const FAR_NEAR := 16.0        # 映すだけの役の物（月・城・屋敷）は、この距離まで当てにする（m）
const PUSH_GROW := 1.4        # 寄る：始まってから、いちばん小さかった時の、この倍まで大きく
const PUSH_MIN := 0.6         #   〃 身長が、画面の高さのこれ以上（胸から上）
const PUSH_FACE := 0.1         #   〃 顔が、こちらを向いているか（1＝真正面・0＝真横。後ろ頭のアップは、顔の寄りではない）
const COME_MIN := 0.75        # カメラの前まで来る：同じ
const NEED_PUSH := 0.35
const PULL_GROW := 1.45       # 引く：いちばん大きかった時の、この分の1まで小さく
const NEED_PULL := 0.5
const AWAY_SIZE := 0.12       # 物だけ映す：物の大きさが、画面の高さのこれ以上
const NEED_AWAY := 1.0
const ABOVE := -0.8           # 真上から：カメラの前向きの、上下の成分
const NEED_EXIT := 1.0        # 出ていく：だれもいない画面が、続く秒数
const EXIT_M := 0.4           #   〃 その間に、カメラがこれより動いたら（m）、カメラが逃げただけ
const EXIT_RAD := 0.15
const TILT_MIN := 0.26        # 傾ける：約15度（order_cards.gd の「斜めに」と同じ）
const NEED_TILT := 0.8
const SHAKE_RAD := 0.02       # 揺らす：これだけ振れて戻ったら、1回（ラジアン。約1.1度）
const SHAKE_M := 0.03         #   〃 カメラごと上下に揺らす時（m）
const SHAKES := 5
const SHAKE_SEC := 1.4        #   〃 この秒数のうちに、SHAKES 回
const NEED_HID := 0.4         # ドロン：これだけ隠れたら、逃げ始める
const PEEK := 0.7             #   〃 逃げるところが、これだけ見えてしまったら、やり直し
const NEED_GONE := 0.6        #   〃 隠していた物がどいて、だれもいない所が映る秒数
const NEED_DARK := 0.8
const LOOM_M := 1.2           # カメラへ来る：これだけ近づいて、
const LOOM_NEAR := 3.2        #   〃 この距離まで来る（m）
const LOOM_BIG := 0.25        #   〃 "big"：大きな物が来るはずの時は、画面の高さのこれだけまで、大きくなる
const BIG_HALF := 0.29        #   〃 "big" の物の、2番目に長い辺の半分（m）。手に持つ小物は 0.28 まで。依頼の役に選んだ物なら、大きさは問わない
const LOOM_KEEP := 1.5        #   〃 役者は、この秒数のうちに映っていればいい（来た物で隠れる）
const STIR_REST := 0.4        # ひとりでに動く：これだけ止まっていてから、
const STIR_M := 0.12          #   〃 これだけ動くか（m）、
const STIR_RAD := 0.2         #   〃 これだけ傾く
const STIR_NEAR := 5.0
const STIR_TALL := 0.08       #   〃 画面の高さの、これだけの大きさで映っているか（小さすぎると、動いても、だれも気づかない）
const THUD_M := 0.8           # うしろで、ガタン：これだけ落ちて、
const THUD_STOP := 0.8        #   〃 落ちる速さが、これより遅くなったら（m/秒）、着いた
const THUD_TALL := 0.07       #   〃 画面の高さの、これだけの大きさ（80cm の物なら、7m 先でも足りる）
const NEED_CREW := 1.0
const OWN_BOOM := 1.4         # 依頼主の火薬：歩き出してから、爆発するまで
const OWN_LOOK := 0.7         #   〃 爆発の見た目の強さ（1.0 だと、閃光で役者が消える間が長い）
const TURN_M := 0.4           # カメラへ歩いて来る役者は、カメラがこれだけ動いたら、向き直る（m）
const OWN_BOOM_M := 4.2       #   〃 役者の、これだけ後ろ
const TAIL := 3.5             # つづきが終わってから、録画が止まるまでの余白（この間も、守る事は数えない）
const DODGE_PAST := 0.2       # 頭の真上から、これだけ向こうへ抜けたら、よけた

var game: Node
var step := 0                 # いまのつづき（0＝場面そのもの。1 から数える）。全員の画面で同じ
var got: Array = []           # このテイクで撮れたつづき [[秒, 場面, つづき, コイン], ...]（ホスト）
var off := false              # つづきを付けない（場面だけを確かめるテスト用）
var spent := 0.0              # このテイクで、つづきに使った秒数（ホスト）
var _by_take := {}
var _idle: Array = []         # 起きなかったつづきの間 [[始め, 終わり], ...]（ホスト）
var _idle_by := {}
var _opened := -1.0           # いまのつづきの声が飛んだ時刻（起きたら -1）
var _laid := {}               # つづきの番に倒れた役の物（pid → true）。全員の画面で同じ
var _sway := 0.0
var _t := 0.0
var _loud := false
var _ran := false             # この場面で、つづきを1つでも始めたか
var _next_in := -1.0          # 次のつづきが始まるまで（いま起きた事を見せる間）
var _was_up := {}             # 立っている所を見た物（倒れる。pid → true）
var _top := {}                # いちばん高かった所（pid → 高さ）
var _was_down := {}           # 倒れている所を見た物（立て直す。pid → true）
var _over := {}
var _leg := {}
var _pace := {}
# カメラで付けるオチの、始まりの画面（_fresh で、はじめから）
var _from: Node3D             # 数え始めた時のカメラ。切り替えたら、はじめから
var _small := {}              # いちばん小さく映った時の身長（役者 → 画面の高さに対する割合）
var _big := 0.0               # いちばん小さい人の、いちばん大きかった時
var _met_eye := false         # 始まってから、役者が映ったか
var _lit_once := false
var _eye: Transform3D         # 役者が最後に映っていた時の、カメラの場所と向き
var _roll0 := NAN
var _swing: Array = []        # 揺れの数え（横・縦・高さ）：[いまの値, 折り返しの値, 向き, [折り返した時刻, ...]]
var _reach := {}              # 物からカメラまでの、いちばん遠かった距離（pid → m）
var _shown_t := -100.0
var _rest := {}               # 止まっている物：pid → [場所, 上向き, 止まっている秒数]
var _hid := 0.0
var _peek := 0.0
var _slip := false            # ドロン：隠れて、逃げているところ
var _own_in := -1.0
var _went := Vector3.ZERO     # カメラへ歩き出した時の、カメラの場所
var _start := {}              # いまのつづきが始まった時の、役者の場所（歩き去る・来るの「もう一度」は、ここへ戻ってから）
var _tail := 0.0
var _tail_crew := false


# ---- 台本 ----

# その場面の、つづきの列（無ければ空）
func steps(i: int) -> Array:
	var l: Array = game.beats.list()
	return (l[i] as Dictionary).get("more", []) if i >= 0 and i < l.size() else []


# つづきの途中か
func open() -> bool:
	return step > 0


# いま演じている事（つづきの途中なら、そのつづき）。production_beats.gd が、場面の列のかわりに読む
func beat(i: int) -> Dictionary:
	var l: Array = game.beats.list()
	if step <= 0 or i != int(game.beats.scene) or step > steps(i).size():
		return l[i]
	var base: Dictionary = l[i]
	var to := int(base.get("to", 0))
	var faces: Array = base.get("face", ["neutral", "neutral"])
	var out := {"from": to, "to": to, "gait": "walk", "pose": "idle", "look": "", "face": [faces[-1], faces[-1]]}
	out.merge(steps(i)[step - 1], true)
	out["stay"] = not (steps(i)[step - 1] as Dictionary).has("to")          # 話の続きなので、いまいる所で演じる
	return out


# いま出来る事か。出来ない事は、言わない
func can(b: Dictionary) -> bool:
	var role := str(b.get("role", ""))
	if (game.beats.present() as Array).is_empty():
		return false          # その役を、誰も演じていない（ゾンビは、いなくても撮れる）
	match str(b.get("rule", "")):
		"away", "pull", "cross":
			return (role == "" and str(b["rule"]) == "pull") or not _sights(role if role != "" else "moon").is_empty()
		"stir":
			return role == "" or not _role_props(role).is_empty()
		"dark":
			return not _daylight() and (game.beats.present() as Array).any(func(a: Node3D) -> bool: return _is_lit(a))
		"crew":
			return (game.players as Dictionary).values().any(func(p: Node) -> bool: return not game.production.notes._acting(p))
		"fall":
			return _role_props(str(b.get("role", ""))).any(func(p: Node3D) -> bool: return _up(p) >= STOOD or p.center_global().y >= SINK * 2.0)
		"raise":
			var l := _role_props(str(b.get("role", "")))
			return l.any(func(p: Node3D) -> bool: return _up(p) < game.beats.UPRIGHT)
		"stunt":
			return _humans(b) and (not bool(b.get("ablaze", false)) or _fire().burning.any(func(k: Array) -> bool: return int(k[0]) != 0))          # もう燃えていないのに「消して」とは言わない
		"punch", "blown", "gust":
			return game.hooks.feature("fight").can(b)
		"blast":
			return bool(b.get("own_boom", false)) or game._pick_boom() != null or bool(game.bomb_armed())
	return true


# 役に入った人（班の誰か）が、いるか
func _humans(b: Dictionary) -> bool:
	var who: Array = b.get("who", [])
	return (game.actors as Array).any(func(a: Node3D) -> bool:
		return (who.is_empty() or int(a.aid) in who) and a.stand_in != null and a.stand_in.get("peer_id") != null)


# その物を、F で倒す・起こす番か（production_main.gd。動きは怪獣と同じ topple.gd）
func tips(p: Node) -> bool:
	if _laid.has(p.pid) and _up(p) < game.beats.UPRIGHT:
		return true          # つづきで倒れた物は、場転でも、撮り直しの前でも、F で起こせる
	if step <= 0 or _next_in >= 0.0 or game.state != game.S.TAKE:
		return false
	var b := beat(int(game.beats.scene))
	return str(b.get("rule", "")) in ["fall", "raise"] and str(game.production.role_of(p)) == str(b.get("role", ""))


# 吊ってある物か（ロープで結んであって、下に床も台も無い）。倒す所が無いので、F で落とす
func hung(p: Node3D) -> bool:
	if _knots(p).is_empty():
		return false
	var box: AABB = p.global_transform * (game.body_bounds(p) as AABB)
	var from := Vector3(box.get_center().x, box.position.y + 0.05, box.get_center().z)
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.35)
	ray.exclude = (game.production._group(p) as Array).map(func(one: Node3D) -> RID: return one.get_rid())
	return p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# その物（いっしょに留めてある物も）に結んである所 [[ロープの番号, 端 a からの道のり], ...]
func _knots(p: Node3D) -> Array:
	var rig: Node = game.hooks.feature("contraptions")
	var out: Array = []
	if rig == null:
		return out
	var pids: Array = (game.production._group(p) as Array).map(func(one: Node3D) -> int: return int(one.pid))
	for id: int in rig.rows:
		var row: Dictionary = rig.rows[id]
		if bool(row["cut"]):
			continue
		for side: String in ["a", "b"]:
			if int(row[side][0]) in pids:
				out.append([id, 0.0 if side == "a" else float(row["len"])])
	return out


# 結び目がほどけて、落ちる（ホスト）
func host_let_go(p: Node3D) -> void:
	for knot: Array in _knots(p):
		game.hooks.feature("contraptions").host_snap(int(knot[0]), float(knot[1]))
	(p as RigidBody3D).sleeping = false


func _role_props(role: String) -> Array:
	var mid: Vector3 = game.actors_mid()
	return (game.props as Dictionary).values().filter(func(p: Node3D) -> bool:
		return not p.absent and not bool(p.fixed) and str(game.production.role_of(p)) == role and Vector2(p.global_position.x - mid.x, p.global_position.z - mid.z).length() <= NEAR)


# 映すだけの役の物（固定した物・遠くの物も）
func _sights(role: String) -> Array:
	var mid: Vector3 = game.actors_mid()
	return (game.props as Dictionary).values().filter(func(p: Node3D) -> bool:
		return not p.absent and str(game.production.role_of(p)) == role and Vector2(p.global_position.x - mid.x, p.global_position.z - mid.z).length() <= FAR_NEAR)


func _daylight() -> bool:
	var sky: Node = game.hooks.feature("night_sky")
	return bool(game.production.job().get("daylight", false)) or (sky != null and bool(sky.sunlit()))


func _is_lit(a: Node3D) -> bool:
	return game.judge.brightness(a.get_world_3d().direct_space_state, a.head_pos()) >= game.judge.MIN_LIGHT


func _up(p: Node3D) -> float:
	return p.global_basis.y.normalized().y


# ---- 進み（ホスト） ----

# その決まりが撮れた時に、production_beats.gd が聞く。true＝つづきの出来事だった（場面は、もう撮れている）
func took(i: int) -> bool:
	if step <= 0:
		return false
	var k := step
	_opened = -1.0
	got.append([float(game.take_t), i, k, int(COINS[mini(k, COINS.size()) - 1])])
	game.host_ev("scene_more", ["done", k])
	if str(beat(i).get("rule", "")) == "stunt":
		_fire().host_set(_fire().burning.filter(func(key: Array) -> bool: return int(key[0]) == 0))          # 転がった人の火は消える（雇った役者は、カットまで燃えている）
		_go(i, k + 1, false)
		return true
	_go(i, k + 1)
	return true


# 場面そのものが撮れた。つづきがあれば始める（true＝まだ、カットしない）
func begin(i: int) -> bool:
	if off or game.state != game.S.TAKE or i != int(game.beats.scene) or steps(i).is_empty():
		return false
	return _go(i, 1)


# k 番目から、出来る事を探して始める。無ければ、場面を終える
func _go(i: int, k: int, light := true) -> bool:
	while k <= steps(i).size():
		step = k
		if can(beat(i)):
			if light:
				_fire().host_set(_cast() if bool(beat(i).get("ablaze", false)) else [])
			_next_in = GAP
			_ran = true
			game._auto_cut = INF          # 最後の場面でも、つづきの間は、テイクが終わらない（main.gd）
			return true
		k += 1
	var ran := _ran
	var crew := str(beat(i).get("rule", "")) == "crew" if step > 0 and step <= steps(i).size() else false
	close()
	if ran:
		_tail = TAIL
		_tail_crew = crew or _tail_crew
		game.beats.leave(i)
	return false


func _fire() -> Node:
	return game.hooks.feature("pants_fire")


# いま舞台にいる役者 [[役に入った人の番号 か 0, 役者の番号], ...]
func _cast() -> Array:
	return (game.beats.present() as Array).map(func(a: Node3D) -> Array:
		return [int(a.stand_in.peer_id) if a.stand_in != null and a.stand_in.get("peer_id") != null else 0, int(a.aid)])


# いまのつづきを始める（役者が動き、声が飛ぶ）
func _open() -> void:
	var i: int = game.beats.scene
	_opened = float(game.take_t)
	_loud = false
	_fresh()
	game.beats.play_more(false)
	_start = {}
	for a: Node3D in game.beats.present():
		_start[a.aid] = a.global_position
	_send_off(beat(i), false)
	game.host_ev("scene_more", ["open", step, _say()])


# いま、依頼主が言っている事
func _say() -> String:
	return "隠れた！ いまのうちに逃げて！ ……よし、どけて！" if _slip else str(beat(int(game.beats.scene)).get("say", ""))


# 数えを、はじめから
func _fresh() -> void:
	_t = 0.0
	_was_up = {}
	_top = {}
	_was_down = {}
	_over = {}
	_leg = {}
	_from = null
	_met_eye = false
	_lit_once = false
	_roll0 = NAN
	_swing = []
	_reach = {}
	_shown_t = -100.0
	_rest = {}
	_hid = 0.0
	_peek = 0.0
	_slip = false
	_own_in = OWN_BOOM if bool(beat(int(game.beats.scene)).get("own_boom", false)) else -1.0


# 2（もう一度）：いまのつづきだけを、やり直す
func again() -> void:
	if _next_in < 0.0:
		_fresh()
		game.beats.play_more(true)
		_send_off(beat(int(game.beats.scene)), true)


# つづきが終わって、録画が止まるまでの余白か（最後のつづきの絵が、まだ映っている。production_flow.gd の in_more）
func tail() -> bool:
	return _tail > 0.0


# 班が映るのが、いまの絵のねらいか（features/editors.gd が、映り込みとして切らない）
func wants_crew() -> bool:
	return (_tail > 0.0 and _tail_crew) or (step > 0 and str(beat(int(game.beats.scene)).get("rule", "")) == "crew")


# つづきを終える（カット・次の場面・テイクの終わり）
func close() -> void:
	_tail = 0.0
	_tail_crew = false
	if step == 0:
		return
	if _opened >= 0.0:
		_idle.append([_opened, float(game.take_t)])
		_opened = -1.0
	var l: Array = game.beats.list()
	var i: int = game.beats.scene
	if _ran and game.state == game.S.TAKE and i >= 0 and i < l.size() - 1 and str(l[i].get("rule", "")) == "topple":
		_sway = SWAY
	step = 0
	_ran = false
	_next_in = -1.0
	if not game.beats.keeps_rolling():
		game._auto_cut = -1.0          # 全部の場面が撮れていれば、main.gd が、少し回してからテイクを終える
	game.host_ev("scene_more", ["close"])


# 倒す場面のつづきで起き上がった怪獣が、立ったまま次へ進むと、「倒れた怪獣の前で喜ぶ」が撮れない。
# 起き上がったばかりで足元がふらついているので、ひとりでに、また倒れる（ホスト）
func _stagger(delta: float) -> void:
	_sway = maxf(0.0, _sway - delta) if game.state == game.S.TAKE else 0.0
	for p: Node3D in _role_props("monster"):
		var lead: Node3D = game.production.lead_of(p)
		if lead != p or p.holder != 0 or game._topple.busy(p) or _up(p) < STOOD:
			continue
		var away: Vector3 = p.global_position - game.actors_mid()
		away.y = 0.0
		game._topple.start(p, game.production._group(p), away.normalized() if away.length() > 0.05 else Vector3.FORWARD)


func _physics_process(delta: float) -> void:
	if not Net.is_host():
		return
	if _sway > 0.0:
		_stagger(delta)
	_tail = maxf(0.0, _tail - delta) if game.state == game.S.TAKE and not game.beats.holding else 0.0
	if step <= 0:
		return
	if game.state != game.S.TAKE or game.replaying or game.take_held():
		return
	spent += delta
	if _next_in >= 0.0:
		_next_in -= delta
		if _next_in < 0.0:
			_open()
		return
	_t += delta
	if _own_in > 0.0:
		_own_in -= delta
		if _own_in <= 0.0:
			var mid: Vector3 = game.actors_mid()
			var back := mid - _cam().global_position
			back.y = 0.0
			game._soft_burst(mid + back.normalized() * OWN_BOOM_M + Vector3.UP * 0.6, 0, OWN_LOOK)
	var b := beat(game.beats.scene)
	if str(b.get("walk", b.get("rule", ""))) == "approach" and _went.distance_to(_cam().global_position) > TURN_M:
		_send_off(b, false)          # カメラが動いたら、そちらへ向き直って歩く
	if bool(b.get("ablaze", false)) or str(b.get("rule", "")) == "dash":
		for a: Node3D in game.beats.present():
			if a.stand_in == null and (a.beat_arrived() or a.beat_stuck()):
				_run_on(a)          # 雇った役者は、立ち位置のあいだを、行ったり来たり
	if _t >= AGAIN and not _loud:
		_loud = true
		game.host_ev("scene_more", ["again", step, _say()])
	if _t >= WAIT:
		var i: int = game.beats.scene
		game.host_ev("scene_more", ["drop"])
		_go(i, steps(i).size() + 1)          # 起きなければ、この場面は、ここまで


# まだ始まっていない（いま起きた事を見せる間）
func resting() -> bool:
	return step > 0 and _next_in >= 0.0


func hook_take_start() -> void:
	got = []
	close()
	_idle = []
	_sway = 0.0
	spent = 0.0


func hook_take_cut() -> void:
	if not (game.takes as Array).is_empty():
		if _opened >= 0.0:
			_idle.append([_opened, float(game.take_t)])
			_opened = -1.0
		_by_take[game.takes.size() - 1] = got.duplicate(true)
		_idle_by[game.takes.size() - 1] = _idle.duplicate(true)
	close()


func hook_new_job() -> void:
	_by_take.clear()
	_idle_by.clear()
	_laid.clear()
	close()


func hook_return_office() -> void:
	_laid.clear()
	close()


# ---- 決まり（ホスト。production_beats.gd の judge_tick から） ----

func judge(rule: String, i: int, f: Dictionary, dt: float, crew: bool) -> void:
	match rule:
		"fall":
			_rule_fall(i, f, dt, crew)
		"raise":
			_rule_raise(i, f, dt, crew)
		"dodge":
			_rule_dodge(i, f, dt, crew)
		"dash":
			_rule_dash(i, f, dt, crew)
		"push":
			_rule_near(i, f, dt, crew, PUSH_MIN, true)
		"approach":
			_rule_near(i, f, dt, crew, COME_MIN, false)
		"pull", "depart":
			_rule_far(i, f, dt, crew)
		"away":
			_rule_away(i, f, dt, crew)
		"exit":
			_rule_exit(i, f, dt, crew)
		"tilt":
			_rule_tilt(i, f, dt, crew)
		"shake":
			_rule_shake(i, f, dt, crew)
		"gone":
			_rule_gone(i, f, dt, crew)
		"dark":
			_rule_dark(i, f, dt, crew)
		"loom":
			_rule_loom(i, f, dt, crew)
		"stir":
			_rule_stir(i, f, dt, crew)
		"thud":
			_rule_thud(i, f, dt, crew)
		"crew":
			_rule_crew(i, f, dt, crew)


func _others(crew: bool) -> Array:
	return ["スタッフが映っていた"] if crew else []


# その物が、どこか映っているか（真ん中・上・左右。背の高い物は、前に役者が立って、真ん中が隠れやすい）
func _seen(p: Node3D) -> bool:
	var beats: Node = game.beats
	if beats._covers(p):
		return true
	var c: Vector3 = p.center_global()
	var r := maxf(p.half.x, maxf(p.half.y, p.half.z)) * 0.6
	var side: Vector3 = (game.program_camera().view_cam as Camera3D).global_basis.x * r
	return [c + Vector3.UP * r, c + side, c - side].any(func(at: Vector3) -> bool: return beats._shows(at, [p.get_rid()]))


# 倒れる：立っていた役の物が、映っている所で倒れる。押す人は映さない（役に入った人が押すのは、芝居）
func _rule_fall(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var beats: Node = game.beats
	if beats._reacts(i, f, dt, crew):
		return
	var hidden := false
	for p: Node3D in _role_props(str(beat(i).get("role", ""))):
		var y: float = p.center_global().y
		if p.holder != 0:
			_top.erase(p.pid)          # 持っている間は、数えない（放して落ちてから）
			continue
		_top[p.pid] = maxf(float(_top.get(p.pid, y)), y)
		if _up(p) >= STOOD:
			_was_up[p.pid] = true
		if (_was_up.has(p.pid) and _up(p) < beats.UPRIGHT and not hung(p)) or float(_top[p.pid]) - y >= SINK:
			if not _laid.has(p.pid):
				game.host_ev("scene_more", ["laid", p.pid])
			if not _seen(p):
				hidden = true          # ほかに、映っている所で倒れた物があるかもしれない
				continue
			beats._happened(i, f, dt, _others(crew), beats._rides(p))
			return
	if hidden:
		beats._note(i, ["倒れるところが、映っていなかった"], dt)


# 立て直す：倒れていた役の物が、また立つ。手を離しても、立っている事
func _rule_raise(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var beats: Node = game.beats
	var ok := false
	var hidden := false
	for p: Node3D in _role_props(str(beat(i).get("role", ""))):
		if _up(p) < beats.UPRIGHT:
			_was_down[p.pid] = true
		if _was_down.has(p.pid) and _up(p) >= STOOD and p.holder == 0 and p.linear_velocity.length() < 0.6:
			ok = ok or _seen(p)
			hidden = not ok
	if not ok:
		beats._acc[i] = 0.0
		if hidden:
			beats._note(i, ["立て直した物が、映っていない"], dt)
		return
	var r: Array = game.judge.problems(f, false)
	r.append_array(_others(crew))
	beats._count(i, r, dt, NEED_STOOD)


# よける：速い物が、しゃがんだ役者の頭の上を通り抜ける（当たったら、やり直し）
func _rule_dodge(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var beats: Node = game.beats
	for a: Node3D in beats.present():
		var low := _ducks(a)
		var body: Node3D = a.stand_in if a.stand_in != null and a.stand_in.get("vis") != null else a
		var head: Vector3 = body.vis.head_pos()
		for p: Node3D in game.props.values():
			if p.absent or p.holder != 0 or p.kind in ["mark", "truck"]:
				continue
			var key := "%d:%d" % [a.aid, p.pid]
			var c: Vector3 = p.center_global()
			var flat := Vector2(c.x - head.x, c.z - head.z)
			var row: Array = _over.get(key, [])
			if row.is_empty():
				if low and p.linear_velocity.length() >= DODGE_SPEED and flat.length() <= DODGE_NEAR and c.y > head.y and c.y < head.y + 1.6:
					_over[key] = [flat, beats._covers(p)]
				continue
			row[1] = bool(row[1]) or beats._covers(p)          # 頭の上を通る間に、映っていればいい（抜けた先は、体に隠れる）
			if not low or c.y <= head.y - 0.1:
				_over.erase(key)          # 立ってしまった・当たって落ちた
				continue
			if flat.dot((row[0] as Vector2).normalized()) < -DODGE_PAST:          # 来た側と反対へ、通り越した（振り子は、そのまま頭の上へ戻って来る）
				_over.erase(key)
				var others := _others(crew)
				if not bool(row[1]):
					others.append("よけた物が、映っていなかった")
				beats._happened(i, f, dt, others, false)
				return
			if flat.length() > DODGE_NEAR:
				_over.erase(key)


func _ducks(a: Node3D) -> bool:
	if a.stand_in != null:
		return a.stand_in.get("vis") != null and str(a.stand_in.vis.current).contains("crouch")
	return str(a.body_pose) == "duck"


# 走り回る：走っている役者が、映っている
func _rule_dash(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var beats: Node = game.beats
	var fast := false
	for a: Node3D in beats.present():
		var body: Node3D = a.stand_in if a.stand_in != null else a
		var at := Vector2(body.global_position.x, body.global_position.z)
		var was: Array = _pace.get(a.aid, [at, 0.0])
		var went := at.distance_to(was[0])
		_pace[a.aid] = [at, lerpf(float(was[1]), went / maxf(dt, 0.0001) if went < 0.6 else 0.0, 0.25)]
		if float(_pace[a.aid][1]) >= DASH and bool(f["actors"][int(a.aid)]["vis"]):
			fast = true
	if not fast:
		return
	beats._count(i, _others(crew), dt, NEED_DASH)


func _run_on(a: Node3D) -> void:
	var beats: Node = game.beats
	var n: int = maxi(beats.step_count(), 2)
	_leg[a.aid] = (int(_leg.get(a.aid, int(beat(beats.scene).get("to", 0)))) + 1) % n
	a.play_beat({"to": beats.spot(int(a.aid), int(_leg[a.aid])), "gait": "run", "pose": "idle", "look": "", "face_go": "shock", "face_hold": "shock", "free": false})


# ---- カメラで付けるオチ ----

func _cam() -> Camera3D:
	return game.program_camera().view_cam


# カメラを切り替えたら、始まりの画面を取り直す
func _same_camera() -> void:
	var film: Node3D = game.program_camera()
	if film == _from:
		return
	_from = film
	_small = {}
	_big = 0.0
	_met_eye = false
	_lit_once = false
	_roll0 = NAN
	_swing = []
	_reach = {}


func _anyone(f: Dictionary, key: String) -> bool:
	return (f["present"] as Array).any(func(k: int) -> bool: return bool(f["actors"][k][key]))


func _everyone(f: Dictionary, key: String) -> bool:
	return not (f["present"] as Array).is_empty() and (f["present"] as Array).all(func(k: int) -> bool: return bool(f["actors"][k][key]))


# 寄る・カメラの前まで来る：だれか一人の顔が、始まりより、ずっと大きくなる（カメラが動いても、役者が動いてもいい）
func _rule_near(i: int, f: Dictionary, dt: float, crew: bool, most: float, face: bool) -> void:
	_same_camera()
	var ok := false
	var why := "始まりより、大きくなっていない（いったん引いてから、寄ってもいい）"
	for a: Node3D in game.beats.present():
		var d: Dictionary = f["actors"][int(a.aid)]
		var h := float(d["h"])
		if float(d["depth"]) < 0.25 or h <= 0.0:
			continue
		_small[a.aid] = minf(float(_small.get(a.aid, h)), h)
		if h < maxf(float(_small[a.aid]) * PUSH_GROW, most):
			continue
		if not game.beats._shows(a.head_pos(), [a.get_rid()]):
			why = "顔が、映っていない"
		elif face and a.global_basis.z.normalized().dot((_cam().global_position - a.head_pos()).normalized()) < PUSH_FACE:
			why = "後ろを向いている（顔のほうへ、回りこむ）"
		elif face and not bool(d["lit"]):
			why = "顔が暗い（ライトを当てる）"
		else:
			ok = true
	game.beats._count(i, _others(crew) + ([] if ok else [why]), dt, NEED_PUSH)


# 引く・背中で去る：全員が映ったまま、始まりより、ずっと小さくなる
func _rule_far(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	_same_camera()
	var r := _others(crew)
	if not (_everyone(f, "in") and _everyone(f, "seen")):
		game.beats._note(i, r + ["役者が、画面から出た・隠れた"], dt)
		return
	var h: float = game.judge.min_h(f)
	_big = maxf(_big, h)
	if h > _big / PULL_GROW:
		r.append("始まりより、小さくなっていない")
	var role := str(beat(i).get("role", ""))
	if role != "" and not _sights(role).any(func(p: Node3D) -> bool: return _seen(p)):
		r.append("いっしょに見せる物が、映っていない")
	game.beats._count(i, r, dt, NEED_PULL)


# 物だけ残す：役者は映らず、役の物が映っている。"above" は、真上から見下ろす（役者の手や頭は、入ってもいい）
func _rule_away(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var b := beat(i)
	var cam := _cam()
	var tall := float((game.program_camera().view as SubViewport).size.y)
	var r := _others(crew)
	var size := 0.0
	for p: Node3D in _sights(str(b.get("role", ""))):
		var c: Vector3 = p.center_global()
		if cam.is_position_behind(c) or not _seen(p):
			continue
		size = maxf(size, cam.unproject_position(c).distance_to(cam.unproject_position(c + cam.global_basis.x * maxf(p.half.x, maxf(p.half.y, p.half.z)))) * 2.0 / tall)
	if size < AWAY_SIZE:
		r.append("その物が映っていない" if size <= 0.0 else "その物が、小さすぎる")
	if bool(b.get("above", false)):
		if (-cam.global_basis.z).y > ABOVE:
			r.append("真上から、見下ろしていない")
	elif (f["present"] as Array).any(func(k: int) -> bool: return bool(f["actors"][k]["in"]) and bool(f["actors"][k]["seen"])):
		r.append("役者が、まだ映っている")
	game.beats._count(i, r, dt, NEED_AWAY)


# 画面の外へ出ていく：映っていた役者が、みんないなくなる。カメラは動かない
func _rule_exit(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	_same_camera()
	var cam := _cam()
	if _anyone(f, "in"):
		_met_eye = _met_eye or _anyone(f, "shown")
		_eye = cam.global_transform
		game.beats._acc[i] = 0.0
		game.beats._note(i, ["まだ、だれか映っている"], dt)
		return
	var r := _others(crew)
	if not _met_eye:
		r.append("出ていくところが、映っていない")
	elif cam.global_position.distance_to(_eye.origin) > EXIT_M or (-cam.global_basis.z).angle_to(-_eye.basis.z) > EXIT_RAD:
		r.append("カメラが動いた（出ていくのは、役者のほう）")
	game.beats._count(i, r, dt, NEED_EXIT)


# 傾ける：始まりの画面から、カメラが横に傾く
func _rule_tilt(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	_same_camera()
	var roll := asin(clampf(_cam().global_basis.x.y, -1.0, 1.0))
	if is_nan(_roll0):
		_roll0 = roll
	var r: Array = game.judge.problems(f, false) + _others(crew)
	if absf(roll) < TILT_MIN or absf(roll - _roll0) < TILT_MIN:
		r.append("カメラが、傾いていない")
	game.beats._count(i, r, dt, NEED_TILT)


# 揺らす：カメラを、細かく振る（横・縦に振っても、カメラごと上下に揺すってもいい）
func _rule_shake(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	_same_camera()
	var cam := _cam()
	var d := -cam.global_basis.z
	var now := [atan2(d.x, d.z), asin(clampf(d.y, -1.0, 1.0)), cam.global_position.y * SHAKE_RAD / SHAKE_M]
	if _swing.is_empty():
		for v: float in now:
			_swing.append([v, v, 1.0, []])
	var most := 0
	for k in 3:
		var row: Array = _swing[k]
		row[0] = float(row[0]) + (wrapf(float(now[k]) - float(row[0]), -PI, PI) if k == 0 else float(now[k]) - float(row[0]))
		var v := float(row[0])
		var way := float(row[2])
		if (v - float(row[1])) * way > 0.0:
			row[1] = v          # まだ、同じ向きに動いている
		elif (float(row[1]) - v) * way >= SHAKE_RAD:
			row[1] = v
			row[2] = -way
			(row[3] as Array).append(_t)
		row[3] = (row[3] as Array).filter(func(t: float) -> bool: return _t - t <= SHAKE_SEC)
		most = maxi(most, (row[3] as Array).size())
	var r: Array = game.judge.problems(f, false) + _others(crew)
	if most < SHAKES:
		r.append("カメラが、揺れていない")
	if r.is_empty():
		game.beats._met(i)
	else:
		game.beats._note(i, r, dt)


# 消える（ドロン）：板・セット・煙で隠れている間に、役者が逃げて、隠していた物がどくと、だれもいない
func _rule_gone(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	_same_camera()
	_met_eye = _met_eye or _everyone(f, "shown")
	var r := _others(crew)
	if not _slip:
		if not _met_eye:
			r.append("消える前の役者が、映っていない")
		elif not _everyone(f, "in"):
			r.append("画面の外へ出ただけ（隠れてから、逃げる）")
		elif _anyone(f, "seen"):
			r.append("まだ見えている（板か煙で隠す）")
		_hid = _hid + dt if r.is_empty() else 0.0
		if _hid >= NEED_HID:
			_slip = true          # 隠れた。雇った役者は、いまのうちに走って逃げる
			_t = 0.0
			game.beats._acc[i] = 0.0
			_send_off({"walk": "exit", "face": beat(i)["face"]}, false)
			game.host_ev("scene_more", ["open", step, _say()])
		game.beats._note(i, r, dt)
		return
	if _anyone(f, "in") and _anyone(f, "seen"):
		_peek += dt          # 板の端から、ちらっと見えるのは、いい
		game.beats._acc[i] = 0.0
		if _peek >= PEEK:
			_slip = false          # 丸見え：元の所へ戻って、もう一度、隠れる所から
			_hid = 0.0
			_peek = 0.0
			_send_off(beat(i), true)
			game.beats._note(i, ["逃げるところが、見えてしまった"], 1.0)
		return
	if not _start.values().any(func(at: Vector3) -> bool: return game.beats._shows(at + Vector3.UP, [])):
		r.append("まだ、隠したまま（板をどける・煙が晴れるのを待つ）")
	game.beats._count(i, r, dt, NEED_GONE)


# 暗くする：当たっていたライトが消えて、影だけになる
func _rule_dark(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	_lit_once = _lit_once or _anyone(f, "lit")
	var r: Array = game.judge.problems(f, false) + _others(crew)
	if not _lit_once:
		r.append("はじめから暗い")
	elif _anyone(f, "lit"):
		r.append("まだ明るい（ライトを消す・よける）")
	var sky: Node = game.hooks.feature("night_sky")
	if bool(beat(i).get("sunset", false)) and sky != null and not sky.dark():
		r.append("まだ、日が沈みきっていない")
	game.beats._count(i, r, dt, NEED_DARK)


# 役に入った人が、芝居で持っている物か（隠れた班が、手や超能力で動かすのは、いい）
func _in_hand(p: Node3D) -> bool:
	var who: Node = game.players.get(int(p.holder)) if int(p.holder) != 0 else null
	return who != null and game.production.notes._acting(who)


func _plain(p: Node3D) -> bool:
	return not p.absent and p.kind not in ["mark", "truck", "script"] and p != game.program_camera() and not _in_hand(p)


# カメラへ来る：映っている物が、カメラへ向かって近づいて来る。役者は、来る前に映っていればいい
func _rule_loom(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	_same_camera()
	if game.judge.problems(f, false).is_empty():
		_shown_t = _t
	var at := _cam().global_position
	var ok := false
	var tiny := false
	for p: Node3D in game.props.values():
		if not _plain(p):
			continue
		var gap := at.distance_to(p.center_global())
		if gap > NEAR or not game.beats._covers(p):
			_reach.erase(p.pid)
			continue
		_reach[p.pid] = maxf(float(_reach.get(p.pid, gap)), gap)
		if float(_reach[p.pid]) - gap < LOOM_M or gap > LOOM_NEAR or (p.linear_velocity as Vector3).length() <= 0.5:
			continue
		if bool(beat(i).get("big", false)) and (_size(p) < LOOM_BIG or not _hefty(p, str(beat(i)["big_role"]))):
			tiny = true
		else:
			ok = true
	var r := _others(crew)
	if not ok and tiny:
		game.beats._note(i, ["来た物が、小さい（もっと大きな物で）"], 6.0)
		return
	if not ok:
		r.append("カメラへ来る物が、映っていない")
	elif _t - _shown_t > LOOM_KEEP:
		r.append("その前に、役者が映っていない")
	if r.is_empty():
		game.beats._met(i)
	else:
		game.beats._note(i, r, dt)


# 大きな物か（小物は、レンズの目の前まで来ても、隕石や車には見えない）。その役に選んだ物なら、いい
func _hefty(p: Node3D, role: String) -> bool:
	var h := [p.half.x, p.half.y, p.half.z]
	h.sort()
	return float(h[1]) >= BIG_HALF or p in _role_props(role)


# その物が、画面の高さの、どれだけの大きさで映るか（だいたい）
func _size(p: Node3D) -> float:
	var cam := _cam()
	return maxf(p.half.x, maxf(p.half.y, p.half.z)) / maxf(p.center_global().distance_to(cam.global_position), 0.1) / tan(deg_to_rad(cam.fov) * 0.5)


# ひとりでに動く：止まっていた物が、だれもさわっていないように、動く
func _rule_stir(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var beats: Node = game.beats
	if beats._reacts(i, f, dt, crew):
		return
	var role := str(beat(i).get("role", ""))
	var mid: Vector3 = game.actors_mid()
	var hidden := false
	var tiny := false
	for p: Node3D in game.props.values():
		if not _plain(p) or (role != "" and str(game.production.role_of(p)) != role) or p.global_position.distance_to(mid) > STIR_NEAR:
			continue
		var c: Vector3 = p.center_global()
		var up: Vector3 = p.global_basis.y.normalized()
		var row: Array = _rest.get(p.pid, [c, up, 0.0])
		if float(row[2]) < STIR_REST:
			var still: bool = c.distance_to(row[0]) < 0.02 and up.angle_to(row[1]) < 0.03
			_rest[p.pid] = [row[0], row[1], float(row[2]) + dt] if still else [c, up, 0.0]
			continue
		if c.distance_to(row[0]) < STIR_M and up.angle_to(row[1]) < STIR_RAD:
			continue
		_rest.erase(p.pid)
		if not beats._covers(p):
			hidden = true
			continue
		if _size(p) < STIR_TALL:
			tiny = true
			continue
		beats._happened(i, f, dt, _others(crew), false)
		return
	var why := "動いた物が、小さくて分からない（寄る・手前に置く）" if tiny else ("動いた物が、映っていなかった" if hidden else "何も、動かなかった")
	beats._note(i, _others(crew) + [why], 6.0 if hidden or tiny else dt)          # 動かしたのに撮れなかった理由を、待っていた間の「何も」より先に出す


# うしろで、ガタン：役者より後ろに物が落ちて、着く。落ちている間ではなく、音がしてから数える
func _rule_thud(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var beats: Node = game.beats
	if beats._reacts(i, f, dt, crew):
		return
	var mid: Vector3 = game.actors_mid()
	var eye := _cam().global_position
	var why := ""
	for p: Node3D in game.props.values():
		var y: float = p.center_global().y
		if p.holder != 0 or not _plain(p) or p.global_position.distance_to(mid) > STIR_NEAR:
			_top.erase(p.pid)
			continue
		_top[p.pid] = maxf(float(_top.get(p.pid, y)), y)
		if float(_top[p.pid]) - y < THUD_M or (p.linear_velocity as Vector3).y < -THUD_STOP:
			continue
		_top[p.pid] = y          # 同じ物は、もう一度持ち上がるまで、数えない
		if eye.distance_to(p.center_global()) < eye.distance_to(mid):
			why = "落ちたのが、役者より手前だった"
		elif not _seen(p):
			why = "落ちた物が、役者に隠れていた・画面の外だった"
		elif _size(p) < THUD_TALL:
			why = "落ちた物が、小さくて分からない（もっと大きな物で）"
		else:
			beats._happened(i, f, dt, _others(crew), false)
			return
	beats._note(i, _others(crew) + ["うしろに、何も落ちていない" if why == "" else why], dt if why == "" else 6.0)


# 班が映る：撮っている人が、役者といっしょに、画面に入る
func _rule_crew(i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var r: Array = [] if crew else ["班が、だれも映っていない"]
	if not _anyone(f, "shown"):
		r.append("役者が、映っていない")
	game.beats._count(i, r, dt, NEED_CREW)


# ---- 雇った役者を、歩かせる（役に入った人は、自分で歩く） ----

func _send_off(b: Dictionary, again: bool) -> void:
	var way := str(b.get("walk", b.get("rule", "")))
	if way not in ["approach", "depart", "exit"] and not (way == "gone" and again):
		return
	var cam := _cam()
	var eye := cam.global_position
	var side := Vector3(cam.global_basis.x.x, 0.0, cam.global_basis.x.z).normalized()
	var here: Array = game.beats.present()
	if way == "approach":
		_went = eye
		here.sort_custom(func(a: Node3D, b2: Node3D) -> bool: return a.global_position.dot(side) < b2.global_position.dot(side))          # いまの並びのまま、横に広がる（重なると、後ろの人が隠れる）
	for n in here.size():
		var a: Node3D = here[n]
		if a.stand_in != null:
			continue
		var at: Vector3 = _start.get(a.aid, a.global_position) if again else a.global_position
		var out := Vector3(at.x - eye.x, 0.0, at.z - eye.z)
		var to := at
		match way:
			"gone":
				again = false          # 消えるのを、もう一度：元の所へ、走って戻る
			"approach":
				var stop := 0.95 if str(b["rule"]) == "approach" else 2.2          # 爆発を背に歩く時は、うしろが見える所まで
				var mid: Vector3 = game.actors_mid()
				var goal := Vector3(eye.x, at.y, eye.z) + Vector3(mid.x - eye.x, 0.0, mid.z - eye.z).normalized() * stop + side * (float(n) - float(here.size() - 1) * 0.5) * (0.9 if stop < 1.0 else 1.25)
				var go := goal - at
				to = _clear(a, at, go.normalized(), go.length(), [0.0, 20.0, -20.0])
			"depart":
				to = _clear(a, at, out.normalized(), 4.5, [0.0, 25.0, -25.0, 50.0, -50.0, 75.0, -75.0])
			"exit":
				to = _way_out(a, at, side, -out.normalized())
		var spec := {"to": to, "gait": "run" if way in ["exit", "gone"] else "walk", "pose": str(b.get("pose", "idle")), "look": "camera" if way == "approach" else "",
			"face_go": str((b["face"] as Array)[0]), "face_hold": str((b["face"] as Array)[1]), "free": false, "calm": bool(b.get("calm", false))}
		if again:
			spec["back"] = at
		a.play_beat(spec)


# 画面の外へ、いちばん近い出方（真横か、カメラのわきを抜ける斜め前。人が邪魔で出られない側は、選ばない）
func _way_out(a: Node3D, from: Vector3, side: Vector3, near: Vector3) -> Vector3:
	var cam := _cam()
	var vs := Vector2(game.program_camera().view.size)
	var best := from
	var least := INF
	for sign: float in [1.0, -1.0]:
		for deg: float in [0.0, 25.0, 45.0, 60.0]:
			var d := (side * sign * cos(deg_to_rad(deg)) + near * sin(deg_to_rad(deg))).normalized()
			var free := _clear(a, from, d, 9.0, [0.0]).distance_to(from)
			var go := 0.5
			while go <= free and (game.judge._in_frame(cam, vs, from + d * go + Vector3.UP) or game.judge._in_frame(cam, vs, from + d * go + Vector3.UP * 0.35)):
				go += 0.5
			if go <= free and go < least:
				least = go
				best = from + d * minf(go + 0.8, free)
	return best


# その向きへ、物にぶつからず、床から落ちずに行ける、いちばん遠い所（少しずつ向きを変えて探す）
func _clear(a: Node3D, at: Vector3, dir: Vector3, far: float, turns: Array) -> Vector3:
	var space := a.get_world_3d().direct_space_state
	var best := at
	var skip: Array[RID] = [a.get_rid(), (game.program_camera() as CollisionObject3D).get_rid()]
	for deg: float in turns:
		var d := dir.rotated(Vector3.UP, deg_to_rad(deg))
		var from := at + Vector3.UP * 0.6
		var ray := PhysicsRayQueryParameters3D.create(from, from + d * far, 1 | 2)
		ray.exclude = skip
		var hit := space.intersect_ray(ray)
		var reach := far if hit.is_empty() else maxf(0.0, from.distance_to(hit["position"]) - 0.6)
		while reach > 0.4:
			var end := from + d * reach
			var down := PhysicsRayQueryParameters3D.create(end, end + Vector3.DOWN * 1.2, 1 | 2)
			down.exclude = skip
			if not space.intersect_ray(down).is_empty():
				break
			reach -= 0.4
		if reach > best.distance_to(at) + 0.3:
			best = at + d * reach
		if reach >= far * 0.9:
			break
	return best


# ---- 全員の画面 ----

func hook_events() -> Array:
	return ["scene_more"]


func hook_event(_n: String, a: Array) -> void:
	var orders: Node = game.hooks.feature("live_orders")
	match str(a[0]):
		"laid":
			_laid[int(a[1])] = true
		"open":
			step = int(a[1])
			orders.call_out("more", str(a[2]), false, PAPER)
		"again":
			orders.call_out("more", str(a[2]), true, PAPER)
		"done":
			orders.answer("more", int(a[1]))
		"drop":
			orders.give_up("more")
		"close":
			step = 0
			orders.give_up("more")


func hook_sync(who: int) -> void:
	if Net.is_host() and who != Net.my_id():
		for pid: int in _laid:
			game.ev.rpc_id(who, "scene_more", ["laid", pid])
	if Net.is_host() and who != Net.my_id() and step > 0 and _next_in < 0.0:
		game.ev.rpc_id(who, "scene_more", ["open", step, _say()])


# ---- ギャラ・試写会 ----

func times(index: int) -> Array:
	return (_by_take.get(index, []) as Array).duplicate(true)


# そのテイクの、起きなかったつづきの間 [[始め, 終わり], ...]。できあがった映画からは落とす（features/editors.gd）
func idle(index: int) -> Array:
	return (_idle_by.get(index, []) as Array).duplicate(true)


# 編集者へ渡す形：[[撮れた時刻, 名前], ...]（features/editors.gd）
func named(index: int) -> Array:
	return times(index).map(func(row: Array) -> Array:
		var l := steps(int(row[1]))
		return [float(row[0]), str((l[int(row[2]) - 1] as Dictionary).get("name", "")) if int(row[2]) <= l.size() else ""])


func hook_fee_lines(index: int) -> Array:
	var l: Array = _by_take.get(index, [])
	if l.is_empty():
		return []
	var sum := 0
	for row: Array in l:
		sum += int(row[3])
	return [["場面のつづきが %d つ撮れた" % l.size(), sum]]


func hook_premiere_cues(index: int) -> Array:
	var l: Array = _by_take.get(index, [])
	return [] if l.is_empty() else [[float(l[0][0]) + 0.3, "えっ、まだ続くの！？", "wow"]]
