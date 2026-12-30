extends Node
## 「それ、演出です」：試写会で、写ってはいけない物（本番中の来客・映り込んだ班の人）が出ると、映写機が止まり、依頼主が聞いてくる。
##   ・スクリーンの前だけ、明かりが付く。だれかがそこで演じる（Z）と、依頼主が、勝手に深い意味を読み取って感心する
##   ・何を演じたかで、読み取り方が変わる（おじぎ・決めポーズ・大げさな動き・顔）。スクリーンの前で演じるほど、全員でやるほど、上乗せが多い
##   ・何もしなくても、減らない（「……まあ、いいか」で、続きが流れる）。編集者が切った所は、聞かれない
##   ・1本の映画で、止まるのは2回まで。来客のほうを先に聞く。会社の紹介動画（ネットに上げる）では、止まらない
## 見返しの時計（main.gd の replay_t）を、ホストが止めておく。画面の絵は、試写用の画面の描き直しを止めて、そのコマのまま見せる
const ANSWER_SEC := 8.0              # 待ってくれる秒数
const GATHER_SEC := 1.3              # 最初の人が演じてから、ほかの人を待つ秒数
const THINK_SEC := 0.9               # 「……」の間
const REPLY_SEC := 2.6               # 感心してから、続きが流れるまで
const SHRUG_SEC := 1.4
const FLAT_AT := 0.02                # ぺちゃんこになった所で止める（岩の下に消えてからでは、だれの事か分からない）
const TURN_SEC := 0.22               # 演じる人が、お客の方へ向き直る秒数
const MOST := 2
const APART := 4.0
const LIT := Vector3(72.0, 0.0, -6.15)         # スクリーンの前の、明かりの真ん中
const LIT_NEAR := Vector2(2.6, 1.25)           # ここまでなら、明かりの中（横・奥行き）
const ROOM_COINS := 60
const FRONT_COINS := 140
const ALL_COINS := 100
const ASK := ["……今の人は、だれかね？", "……いま、だれか通ったね？", "……すまない、今のは、なにかね？"]
const ASK_REAL := ["……いま、本物が 通ったね？", "……うちの商品より、湯気が出ていたね？"]      # カップ麺のCMに、本物のラーメン
const URGE := "……だれか、説明してくれるかね？"
const SHRUG := "……まあ、いいか"
const BOW := ["GREETING", "curtsy", "wave", "hat", "rose"]
const BIG := ["flinch", "spin", "shake", "drift_in", "skill_double_flinch", "skill_slow_flinch", "clap", "hide"]
# 読み取り方（flat：岩につぶれた来客／walk：配達の人／food：出前の人／real：カップ麺のCMに来た出前の人／crew：映り込んだ班の人。%s＝その人）。
# 同じ演技でも、毎回ちがう事を言う（しばらく同じ事は言わない＝_pick）
const DEEP := {
	"flat": {
		"bow": ["つぶれても、礼は忘れない……泣けるねえ！", "ぺちゃんこのあとに、おじぎ……育ちがいい！", "痛いとは、ひとことも言わない……立派だ！"],
		"pose": ["つぶれても、届ける……この人が主役か！", "岩より重いのは、責任……そういう事だね！", "平たくても、背筋はまっすぐ……見習いたい！"],
		"big": ["あの平たさ、演技だったのか……！", "岩の気持ちまで、伝わってきた……！", "うちの会社の朝を、見ているようだ……！"],
		"face": ["その顔……言いたい事は、分かった！", "その顔で、ぜんぶ許せる！", "目が、荷物の話をしているね……！"],
	},
	"walk": {
		"bow": ["どんな時でも、仕事は仕事……深い！", "急いでいても、ごあいさつ……ほっとするねえ！", "岩の映画に、礼儀を足したのか……新しい！"],
		"pose": ["追う者と、届ける者……深い！", "世界が終わる日も、荷物は届く……深い！", "あの人だけ、台本を知らない……攻めたねえ！"],
		"big": ["わざと気にさせたのか……やられた！", "話が分からなくなった所が、いちばん良い！", "荷物の中身で、続きが作れるね……！"],
		"face": ["その顔……言いたい事は、分かった！", "聞いたこちらが、野暮だった！", "その顔、ポスターにしよう！"],
	},
	"food": {
		"bow": ["どんな時でも、出前は出前……深い！", "熱い物を、熱いうちに……ていねいだねえ！"],
		"pose": ["世界が終わる日も、腹は減る……深い！", "あの人だけ、台本を知らない……攻めたねえ！"],
		"big": ["わざと腹を減らせたのか……やられた！", "話より、湯気が気になった……やられた！"],
		"face": ["その顔……しょうゆ味だね！", "聞いたこちらが、野暮だった！"],
	},
	"real": {
		"bow": ["本物にも、ごあいさつ……強い会社だ！", "負けを認めてからの、3分……泣ける！"],
		"pose": ["本物より、カップ麺……そういう事だね！", "本物を断って、3分待つ……これがCMだ！"],
		"big": ["本物が、自分から見に来るうまさ……やられた！", "となりで見ると、本物の方が作り物っぽい……！"],
		"face": ["その顔……どっちも、うまいんだね！", "3分で、その顔になれるのか……！"],
	},
	"crew": {
		"bow": ["ごあいさつだったのか！　ていねいだねえ", "作った人の顔が見える……野菜みたいで、いい！"],
		"pose": ["%sこそ、影の主役……深い！", "%sも、あの世界に住んでいるんだね！"],
		"big": ["体で語る%s……攻めてるねえ！", "いまの%sで、目が覚めた！"],
		"face": ["その顔……言いたい事は、分かった！", "隠れる気が無いのが、いい！"],
	},
}
const TOGETHER := "全員で……！　舞台あいさつ付きか！"
const CLOSING := {"flat": "ブラボー！　とくに、あの平たい人！", "walk": "ブラボー！　とくに、あの配達の人！", "food": "ブラボー！　とくに、あの出前の人！", "real": "ブラボー！　食べたいのは、カップ麺のほう！", "crew": "ブラボー！　%sの出番、もっと欲しいね！"}

enum { NONE, ASKED, GATHER, THINK, REPLY, SHRUGGED }

var game: Node
var step := NONE                     # ホスト：いまの段
var asking := false                  # 全員の画面：映写機が止まっている
var asks: Array = []                 # ホスト：聞く事 [{"at", "words", "kind", "who", "mark"}]（時刻の順）
var _next := 0
var _t := 0.0
var _hold := 0.0                     # 止めた時刻
var _acts := {}                      # 参加者 → [演じた物, 明かりの中か]
var _urged := false
var _said: Array = []                 # 最近言った事（同じ事を続けて言わない）
var _won := {}                       # テイク → [{"coins", "kind", "who", "all"}]
# 全員の画面
var _light: SpotLight3D
var _tween: Tween
var _cam_tween: Tween


func setup() -> void:
	process_physics_priority = 20        # 編集者（editors.gd）が時計を動かしたあとで、止める


func _premiere() -> Node:
	return game.hooks.feature("premiere")


# 依頼主の反応の予定（premiere.gd の _plan）から、映写機を止めて聞く分を引き取る（ホスト）
func take_over(index: int, plan: Array) -> Array:
	asks = []
	_next = 0
	step = NONE
	_won.erase(index)
	var films: Node = _premiere()
	if films._online():
		return plan
	var found: Array = []
	var visitor: Dictionary = game.hooks.feature("walk_ins").filmed(index) if game.hooks.feature("walk_ins") != null else {}
	if visitor.has("at"):
		var flat := visitor.has("flat")
		var ramen: bool = str(visitor.get("guest", "parcel")) == "ramen"
		var real: bool = ramen and str(game.production.job().get("script", "")) in game.hooks.feature("walk_ins").REAL
		found.append({"at": float(visitor["flat"]) + FLAT_AT if flat else float(visitor["at"]) + 0.8, "words": _pick(ASK_REAL if real else ASK), "kind": "flat" if flat else ("real" if real else ("food" if ramen else "walk")), "who": "出前の人" if ramen else "配達の人", "mark": "excuse"})
	for cue: Array in plan:
		if cue.size() >= 4 and str(cue[3]).begins_with("cameo:"):
			found.append({"at": float(cue[0]), "words": str(cue[1]), "kind": "crew", "who": str(cue[3]).trim_prefix("cameo:"), "mark": str(cue[3])})
	var editors: Node = game.hooks.feature("editors")
	var ends: float = float(game._take_data[index].get("dur", 0.0)) if index < (game._take_data as Array).size() else 0.0
	for q: Dictionary in found:
		if asks.size() >= MOST or float(q["at"]) > ends - 0.2 or (editors != null and editors.cut_at(float(q["at"]))):
			continue
		if asks.all(func(o: Dictionary) -> bool: return absf(float(o["at"]) - float(q["at"])) >= APART):
			asks.append(q)
	asks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))
	return plan.filter(func(c: Array) -> bool: return not asks.any(func(q: Dictionary) -> bool: return c.size() >= 4 and str(q["mark"]) == str(c[3]) and str(c[3]).begins_with("cameo:")))


func _physics_process(delta: float) -> void:
	if not Net.is_host() or game.production == null:
		return
	if step == NONE:
		if _next < asks.size() and game.state == game.S.REPLAY and _premiere().screening >= 0 and not _premiere().making and float(game.replay_t) >= float(asks[_next]["at"]):
			_hold = float(game.replay_t)
			step = ASKED
			_t = 0.0
			_acts = {}
			_urged = false
			game.host_ev("excuse_on", [])
			game.host_ev("premiere_react", [asks[_next]["words"], "sad", asks[_next]["mark"]])
			game.host_ev("sfx", ["crowd_hm", null])
		return
	game.replay_t = _hold
	_t += delta
	match step:
		ASKED:
			if not _urged and _t > 3.4:
				_urged = true
				game.host_ev("premiere_react", [URGE, "neutral", ""])
			if _t > ANSWER_SEC:
				_to(SHRUGGED)
				game.host_ev("premiere_react", [SHRUG, "neutral", ""])
		GATHER:
			if _t > GATHER_SEC or _acts.size() >= game.players.size():
				_to(THINK)
				game.host_ev("premiere_react", ["…………", "neutral", ""])
		THINK:
			if _t > THINK_SEC:
				_to(REPLY)
				_accept()
		REPLY:
			if _t > REPLY_SEC:
				_go_on()
		SHRUGGED:
			if _t > SHRUG_SEC:
				_go_on()


func _to(next: int) -> void:
	step = next
	_t = 0.0


func _go_on() -> void:
	step = NONE
	_next += 1
	game.host_ev("excuse_off", [])


# 最近言っていない物を選ぶ（ホスト）。初めては、いちばん前の物から
func _pick(list: Array) -> String:
	var fresh: Array = list.filter(func(w: String) -> bool: return w not in _said)
	var words: String = list.pick_random() if fresh.is_empty() else (fresh[0] if fresh.size() == list.size() else fresh.pick_random())
	_said.erase(words)
	_said.append(words)
	if _said.size() > 12:
		_said.pop_front()
	return words


# 演じた物から、深い意味を読み取る（ホスト）
func _accept() -> void:
	var q: Dictionary = asks[_next]
	var lit := 0
	var clip := ""
	for id: int in _acts:
		if clip == "" or (bool(_acts[id][1]) and lit == 0):
			clip = str(_acts[id][0])
		lit += 1 if bool(_acts[id][1]) else 0
	var way := "pose"
	if clip.begins_with("face:"):
		way = "face"
	elif clip in BOW:
		way = "bow"
	elif clip in BIG:
		way = "big"
	var words := _pick(DEEP[q["kind"]][way])
	if words.contains("%s"):
		words = words % str(q["who"])
	var all: bool = game.players.size() >= 2 and lit >= game.players.size()
	if all:
		words = TOGETHER
	var index: int = _premiere().screening
	if not _won.has(index):
		_won[index] = []
	(_won[index] as Array).append({"coins": (FRONT_COINS if lit > 0 else ROOM_COINS) + (ALL_COINS if all else 0), "kind": q["kind"], "who": q["who"], "all": all})
	game.host_ev("premiere_react", [words, "wow", ""])
	game.host_ev("excuse_ok", [])


func hook_core_event(n: String, a: Array) -> void:
	if n != "perform" or not asking:
		return
	var who: Node3D = game.players.get(int(a[0]))
	if who == null:
		return
	if int(a[0]) == Net.my_id():
		_turn(who.vis)
	if not Net.is_host() or step not in [ASKED, GATHER]:
		return
	_acts[int(a[0])] = [str(a[1]), in_light(who.global_position)]
	if step == ASKED:
		_to(GATHER)
	game.host_ev("excuse_seen", [who.global_position])


func in_light(at: Vector3) -> bool:
	return absf(at.x - LIT.x) < LIT_NEAR.x and absf(at.z - LIT.z) < LIT_NEAR.y


# ---- 精算・締めのひとこと ----

func hook_fee_lines(index: int) -> Array:
	var out: Array = []
	for w: Dictionary in _won.get(index, []):
		out.append(["『演出です』が通った（%s）" % ("全員で" if bool(w["all"]) else str(w["who"])), int(w["coins"])])
	return out


func closing(index: int) -> String:
	var won: Array = _won.get(index, [])
	if won.is_empty():
		return ""
	var words: String = CLOSING[won[0]["kind"]]
	return words % str(won[0]["who"]) if words.contains("%s") else words


func hook_new_job() -> void:
	_won.clear()
	asks = []


func hook_playback(on: bool) -> void:
	if not on and Net.is_host() and (step != NONE or asking):
		step = NONE                      # とばした
		game.host_ev("excuse_off", [])


# ---- 全員の画面 ----

func hook_events() -> Array:
	return ["excuse_on", "excuse_seen", "excuse_ok", "excuse_off"]


func hook_event(n: String, a: Array) -> void:
	match n:
		"excuse_on":
			_stop(true)
		"excuse_seen":
			_push(a[0])
		"excuse_ok":
			Sfx.play("applause")
		"excuse_off":
			_stop(false)


# 映写機が止まる・動き出す
func _stop(on: bool) -> void:
	asking = on
	var films: Node = _premiere()
	if films._screen_vp != null:
		films._screen_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ALWAYS
	var guest: Node = game.hooks.feature("walk_ins")
	if guest != null:
		guest.hold_still(on)
	if on:
		Sfx.play("unfix")
	_shine(on)
	if not on:
		_push(Vector3.INF)


# スクリーンへ歩いて来た人は、お客に背中を向けている。演じる時は、くるっと向き直る（自分の体の向きは、自分の画面から全員へ届く）
func _turn(vis: Node3D) -> void:
	var goal: float = vis.rotation.y + wrapf(-vis.rotation.y, -PI, PI)
	var tween := create_tween()
	tween.tween_property(vis, "rotation:y", goal, TURN_SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# スクリーンの前の明かり。ぱっと付いて、少し行きすぎてから落ち着く。消える時は、すっと
func _shine(on: bool) -> void:
	var films: Node = _premiere()
	if films._room == null:
		return
	if _light == null:
		_light = SpotLight3D.new()
		_light.name = "ExcuseLight"
		_light.light_color = Color(1.0, 0.93, 0.78)
		_light.spot_range = 9.0
		_light.spot_angle = 24.0
		_light.spot_angle_attenuation = 0.35
		_light.light_energy = 0.0
		films._room.add_child(_light)
		_light.global_position = LIT + Vector3(0, 3.7, 3.4)
		_light.look_at(LIT + Vector3(0, 0.5, 0))
	_light.visible = true
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if on:
		_tween.tween_interval(0.35)
		_tween.tween_property(_light, "light_energy", 11.0, 0.08)
		_tween.tween_property(_light, "light_energy", 7.0, 0.25)
	else:
		_tween.tween_property(_light, "light_energy", 0.0, 0.35)


# 演じた人へ、試写会のカメラがぐっと寄る（戻す時は INF）
func _push(at: Vector3) -> void:
	var films: Node = _premiere()
	var cam: Camera3D = films._cam
	if cam == null:
		return
	var home := Transform3D(Basis.IDENTITY, films.VIEW_AT).looking_at(films.SCREEN_TOP + Vector3(0, -films.SCREEN_H * 0.62, 0))
	var goal := home
	var fov := 50.0
	if at.is_finite():
		goal = home.looking_at((films.SCREEN_TOP + Vector3(0, -films.SCREEN_H * 0.62, 0)).lerp(at + Vector3(0, 1.2, 0), 0.5))
		fov = 38.0
	if _cam_tween != null:
		_cam_tween.kill()
	_cam_tween = create_tween().set_parallel()
	_cam_tween.tween_property(cam, "global_transform", goal, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_cam_tween.tween_property(cam, "fov", fov, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
