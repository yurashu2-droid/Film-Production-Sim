extends Node
## 依頼主の立ち会い：本番中、依頼主がカメラのうしろに来て、思いついた注文を、その場で叫ぶ（docs/production/live-orders.md）。
##   ・台本の場面とは別の仕事が、場面と同時に来る。応えると、すぐ次の注文が来る。格3からは、2つ重なる
##   ・注文は、いま現場にある物・いる人で、できる事だけ（送風機が無ければ「風」は言わない）。やり方は問わない：撮影カメラに映れば、応えた事になる
##   ・2つ重なる時は、役者・カメラ・道具の、ちがう係の注文にする（一人が片付ける間に、もう一人が別の事をする）
##   ・待ちきれなくなると、もう一度、大きな声で言う。応えなくても何も引かれない（「もういい、次！」）
##   ・応えた数だけ、ギャラに上乗せ。続けて応えるほど、1つが高くなる
##   ・カット割りの依頼では、注文が残っている間、自動のカットを待つ（production_beats.gd の _hold_in）。1 で、いつでもカットできる
## 決めるのはホスト。"live_order" の合図で全員へ
const CastVisual := preload("res://scripts/cast_visual.gd")
const Briefs := preload("res://scripts/production_briefs.gd")
const Cast := preload("res://scripts/production_cast.gd")
const UI := preload("res://scripts/ui/ui_theme.gd")
const PoseAim := preload("res://scripts/pose_aim.gd")
const TeacherVisual := preload("res://scripts/buzzyama_visual.gd")      # 講師バズ山（第2章の依頼主）は、体の作りが別

# job＝係（act 役者 / cam カメラ / hand 道具）、say＝言い方（rough は、いばった依頼主）、again＝待ちきれない時
const CALLS := {
	"wind": {"job": "hand", "say": "風！ 風が足りない！", "rough": "風が無い！ 風だ！", "again": "風ーっ！"},
	"move": {"job": "hand", "say": "怪獣、止まってる！ 動かして！", "rough": "怪獣が止まっとる！ 動かせ！", "again": "動かせーっ！"},
	"smoke": {"job": "hand", "say": "煙！ 煙がほしい！", "rough": "煙が足りん！", "again": "けむりーっ！"},
	"throw": {"job": "hand", "say": "何か飛ばして！ 何でもいい！", "rough": "何か飛ばせ！ 何でもいい！", "again": "飛ばせーっ！"},
	"like": {"job": "hand", "say": "%sがほしい！", "rough": "%sが足りん！", "again": "%sーっ！"},
	"shake": {"job": "cam", "say": "揺らして！ 地震！", "rough": "揺らせ！ 地震だ！", "again": "カメラを揺らせーっ！"},
	"close": {"job": "cam", "say": "寄って！ 顔！ 顔！", "rough": "寄れ！ 顔だ、顔！", "again": "もっと寄れーっ！"},
	"run": {"job": "act", "say": "走って！ 走って！", "rough": "走れ！ 止まるな！", "again": "走れーっ！"},
	"jump": {"job": "act", "say": "跳んで！", "rough": "そこで跳べ！", "again": "跳べーっ！"},
	"scared": {"job": "act", "say": "もっと、こわがって！", "rough": "もっとこわがれ！", "again": "こわい顔ーっ！"},
	"freeze": {"job": "act", "say": "止まって！ 時間よ、止まれ！", "rough": "止まれ！ 時間を止めろ！", "again": "動くなーっ！"},
	"round": {"job": "cam", "say": "まわって！ 役者のまわりを、ぐるっと！", "rough": "回せ！ カメラを、ぐるっと回せ！", "again": "回れーっ！",
		"more": "もう1周！ もう1周だけ！", "more_rough": "もう1周だ！ 回せ！"},
}
# 依頼主の好み（briefs の likes）→ 叫ぶ時の言い方
const LIKE_WORDS := {"食べ物": "食い物", "生き物": "生き物", "光る": "光る物", "火": "火", "石": "石", "お宝": "お宝", "街角": "街角の物", "こわい": "こわい物",
	"おとぎ話": "おとぎ話の物", "宇宙": "宇宙っぽい物", "乗り物": "乗り物", "機械": "機械", "はで": "はでな物", "丸い": "丸い物", "自然": "草か木", "水まわり": "水まわりの物"}
const ROUGH := ["04", "06"]                 # いばって言う依頼主
const FROM_DAY := 2                         # 1日目は来ない（講師が教えている）
const MANY := [1, 1, 2, 2]                  # 依頼の格ごとの、同時に残る数（ひとり遊びは、いつも1つ）
const WINDOW := 9.0                         # この秒数、待ってくれる
const AGAIN := 4.4                          # これだけ待たされると、もう一度言う
const FIRST := 1.6                          # 場面が始まってから、最初の注文まで
const NEXT := 0.9                           # 応えてから、次まで
const SKIP := 1.8                           # あきらめてから、次まで
const COINS := 20
const COIN_STEP := 10                       # 続けて応えると、1つごとにこれだけ高くなる
const COIN_TOP := 60
const SHAKE := 0.018                        # 「揺らせ」：この角度（ラジアン）より大きく振って、すぐ返す、を2秒に4回（三脚はねばるので、大きく振る）
const ROUND := 0.7                          # 「回せ」：止まらずに、役者のまわりをこれだけ（ラジアン。約40度）
const LAP := 4.2                            # 「もう1周」：言葉どおり、ぐるっと（約240度）
const TAPED_AWAY := 5.5              # 物に貼ったカメラの時、役者からこれだけ離れて見る（m）
const ELBOW := 1.1                          # 裏方の人と、これより近くには立たない（m）
const CRAMPED := 1.0                        # 近くに居続けられたら、この秒数で場所をゆずる
const REACH := 22.0                         # 現場の真ん中から、この距離までの物だけを当てにする
const SEND := 0.5
const YELLOW := Color("f0b429")

var game: Node
var force := false                          # 自動確認・撮影用：必ず来る
var asks: Array = []                        # いま残っている注文 [{"id", "t", "acc", "again", "tag"}, ...]（ホスト）
var script_calls: Array = []                # 撮影・確認用：この順に言わせる（空なら、くじ）
var streak := 0
var done: Array = []                        # このテイクで応えた注文 [[秒, id, コイン], ...]
var best := 0
var _by_take := {}
var _next_in := -1.0
var _scene := -1
var _recent: Array = []
var _cam_hist: Array = []                   # カメラの向きの折り返し [[時刻, 向き], ...]
var _cam_was := Vector2.INF
var _tops := {}                             # 怪獣の頭の場所（前のコマ）
var _pace := {}                             # 役に入った人の速さ [場所, m/秒]（ほかの人の体は velocity が届かないので、動いた道のりから）
var _clock := 0.0
var _send_t := 0.0
var _rng := RandomNumberGenerator.new()
# ---- 全員の画面 ----
var guest: Node3D                           # 立ち会いの依頼主（いなければ null）
var _vis: Node3D
var _horn: Node3D
var _grip: MeshInstance3D                   # メガホンの柄（手から口元まで。腕の短い依頼主でも届く）
var _arm: SkeletonModifier3D
var _arm_len := 0.0
var _raise := 0.0                           # メガホンを構えている度合い
var _goal := Vector3.INF
var _cramped := 0.0            # 立っている所に、裏方の人が居続けている秒数
var _watch := Vector3.INF
var _leaving := false
var _hop_t := -1.0
var _slips := {}                            # 注文 → 紙
var _stack: VBoxContainer


func setup() -> void:
	_rng.randomize()
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_stack = VBoxContainer.new()
	_stack.alignment = BoxContainer.ALIGNMENT_END
	_stack.add_theme_constant_override("separation", 10)
	_stack.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_stack.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_stack.offset_left = 34.0
	_stack.offset_bottom = -112.0
	_stack.offset_top = -112.0
	UI.ignore_mouse(_stack)
	layer.add_child(_stack)


func _flow() -> Node:
	return game.production


# ---- 来るかどうか（ホスト） ----

func _may_come() -> bool:
	var flow: Node = _flow()
	if flow == null or game.get("beats") == null or not game.beats.active() or bool(flow.job().get("debut", false)):
		return false
	return force or (bool(flow.daily) and int(flow.day) >= FROM_DAY)


func hook_new_job() -> void:
	_by_take.clear()
	_quiet()


func hook_return_office() -> void:
	_quiet()


func hook_retake() -> void:
	_quiet()


func _quiet() -> void:
	asks.clear()
	_next_in = -1.0
	if guest != null or not _slips.is_empty():
		game.host_ev("live_order", ["clear"])


func hook_take_start() -> void:
	asks.clear()
	done = []
	streak = 0
	best = 0
	_recent = []
	_scene = -1
	_next_in = -1.0
	_cam_hist.clear()
	_cam_was = Vector2.INF
	if guest != null:
		game._rec_events.append([0.0, "live_order", ["in", guest.global_position, _watch, _tag()]])


func hook_take_cut() -> void:
	if not (game.takes as Array).is_empty():
		_by_take[game.takes.size() - 1] = {"done": done.duplicate(true), "best": best}
	asks.clear()
	_next_in = -1.0
	if guest != null:
		game.host_ev("live_order", ["out", _door(), done.size()])


# 注文が残っている間は、カット割りの自動のカットを待つ（production_beats.gd）
func pending() -> bool:
	return not asks.is_empty()


func _tag() -> String:
	return str(Briefs.brief(int(_flow().chosen_job)).get("cast", "04"))


func _rough() -> bool:
	return _tag() in ROUGH


# ---- ホスト：毎コマ ----

func _physics_process(delta: float) -> void:
	if not Net.is_host() or _flow() == null or game.replaying:
		return
	_clock += delta
	if game.state == game.S.COUNTDOWN and guest == null and _may_come():
		_goal = Vector3.INF
		_cramped = 0.0
		var at := _stand_at()
		game.host_ev("live_order", ["in", _door(), _set_point(), _tag()])
		game.host_ev("live_order", ["go", at, _set_point()])
	if guest == null or game.state != game.S.TAKE or game.take_held():
		return
	_send_t -= delta
	if _send_t <= 0.0:
		_send_t = SEND
		_cramped = _cramped + SEND if _goal != Vector3.INF and _in_way(_goal) else 0.0
		var at := _stand_at()
		if _goal == Vector3.INF or at.distance_to(_goal) > 1.6 or _set_point().distance_to(_watch) > 1.0:
			game.host_ev("live_order", ["go", at if at.distance_to(_goal) > 1.6 else _goal, _set_point()])
	_watch_camera()
	_watch_stars(delta)
	var f: Dictionary = game.judge.frame
	if f.is_empty():
		return
	for a: Dictionary in asks.duplicate():
		a["t"] = float(a["t"]) + delta
		if _met(a, f, delta):
			_answered(a)
		elif float(a["t"]) >= WINDOW:
			asks.erase(a)
			streak = 0
			_next_in = SKIP
			game.host_ev("live_order", ["drop", a["id"]])
		elif not bool(a["again"]) and float(a["t"]) >= AGAIN:
			a["again"] = true
			game.host_ev("live_order", ["again", a["id"], _words(a, true)])
	_tops = _monster_tops()
	var beats: Node = game.beats
	if int(beats.scene) != _scene:
		_scene = int(beats.scene)
		if asks.is_empty():
			_next_in = FIRST
	if _scene < 0 or _lit_all() or (beats.cut_mode() and float(beats._hold_in) > 0.0):
		return          # まだ始まっていない・撮り終わる所・カットする所では、新しい注文はしない
	var more: Node = game.hooks.feature("scene_more")
	if asks.size() + (1 if more != null and more.open() else 0) >= _many():
		return          # 場面のつづき（features/scene_more.gd）も、一つの注文と数える
	_next_in -= delta
	if _next_in <= 0.0:
		var pick := _pick(f)
		_next_in = NEXT if not pick.is_empty() else 0.5
		if not pick.is_empty():
			_ask(pick)


func _lit_all() -> bool:
	var lit: Array = game.beats.lit
	return not lit.is_empty() and not false in lit


func _many() -> int:
	if (game.players as Dictionary).size() < 2:
		return 1
	return int(MANY[clampi(int(_flow().job_rank(_flow().chosen_job)) - 1, 0, MANY.size() - 1)])


func _ask(pick: Dictionary) -> void:
	var a := {"id": pick["id"], "tag": str(pick.get("tag", "")), "t": 0.0, "acc": 0.0, "again": false, "more": _once_more(pick)}
	asks.append(a)
	_recent.append(str(a["id"]))
	if _recent.size() > 4:
		_recent.pop_front()
	_cam_hist.clear()
	game.host_ev("live_order", ["ask", a["id"], _words(a, false)])


func _words(a: Dictionary, again: bool) -> String:
	var c: Dictionary = CALLS[a["id"]]
	var text: String = c["again"] if again else c["more_rough" if _rough() else "more"] if a.get("more", false) else c["rough"] if _rough() else c["say"]
	return text % str(LIKE_WORDS.get(a["tag"], a["tag"])) if text.contains("%s") else text


# 回して応えた、その次の「回せ」は「もう1周」になる
func _once_more(pick: Dictionary) -> bool:
	return str(pick["id"]) == "round" and not done.is_empty() and str((done[-1] as Array)[1]) == "round"


func _answered(a: Dictionary) -> void:
	asks.erase(a)
	streak += 1
	best = maxi(best, streak)
	done.append([float(game.take_t), str(a["id"]), mini(COINS + COIN_STEP * (streak - 1), COIN_TOP)])
	_next_in = NEXT
	game.host_ev("live_order", ["ok", a["id"], streak])


# ---- 何を言うか ----

func _pick(f: Dictionary) -> Dictionary:
	if not script_calls.is_empty():
		var want: Variant = script_calls[0]
		var row: Dictionary = want if want is Dictionary else {"id": str(want)}
		if _scene < int(row.get("scene", 0)) or not can(str(row["id"]), f, str(row.get("tag", ""))):
			return {}          # できるようになるまで、待つ
		script_calls.pop_front()
		return row
	# 回り込みは、1回ではすませない：応えると、続けて「もう1周！」（1回の本番に1度だけ。台車の火薬は、もう使ってしまっている）
	if _once_more({"id": "round"}) and done.filter(func(d: Array) -> bool: return str(d[1]) == "round").size() == 1 and asks.is_empty() and can("round", f):
		return {"id": "round"}
	var pool: Array = []
	var busy: Array = asks.map(func(a: Dictionary) -> String: return str(CALLS[a["id"]]["job"]))
	for id: String in CALLS:
		if CALLS[id]["job"] in busy or id in _recent:
			continue
		if id == "like":
			for tag: String in Briefs.brief(int(_flow().chosen_job)).get("likes", []):
				if can(id, f, tag):
					pool.append({"id": id, "tag": tag})
		elif can(id, f):
			pool.append({"id": id})
	return pool[_rng.randi_range(0, pool.size() - 1)] if not pool.is_empty() else {}


# いま、それができるか。もう映っている事は言わない
func can(id: String, f: Dictionary, tag := "") -> bool:
	match id:
		"wind":
			return _site_props().any(func(p: Node3D) -> bool: return p.kind == "scrap_fan") and not _windy()
		"move":
			var m: Dictionary = f["monster"]
			return bool(m["in"]) and bool(m["up"])
		"smoke":
			var smoke: Node = game.hooks.feature("smoke_flare")
			return smoke != null and (smoke.lit as Dictionary).is_empty() and (smoke.flares as Array).any(func(p: Node3D) -> bool: return _near(p) and float(smoke.left[p.pid]) > 4.0)
		"throw":
			return _site_props().any(func(p: Node3D) -> bool: return p.mass <= 8.0 and str(_flow().role_of(p)) == "" and p.holder == 0)
		"like":
			var l := _tagged(tag)
			return not l.is_empty() and not l.any(_seen)
		"shake":
			return not bool(f["taped"]) and not _film().taped
		"close":
			return not bool(f["taped"]) and _biggest(f) < 0.36
		"run", "jump", "scared":
			return not _stars().is_empty()
		"freeze":
			return _stars().any(func(p: Node3D) -> bool: return float(_pace.get(p.peer_id, [null, 0.0])[1]) > 0.8)      # 動いている時だけ言う
		"round":
			return not _film().fixed and _biggest(f) > 0.0
	return false


func _film() -> Node3D:
	return game.program_camera()


func _near(p: Node3D) -> bool:
	return not p.absent and p.global_position.distance_to(_flow().site_center()) < REACH


func _site_props() -> Array:
	return game.props.values().filter(func(p: Node3D) -> bool: return _near(p) and not bool(p.fixed) and _flow().on_set(p))


func _tagged(tag: String) -> Array:
	return _site_props().filter(func(p: Node3D) -> bool: return tag in Cast.attrs(str(p.kind)))


func _seen(p: Node3D) -> bool:
	return bool(_flow().notes._seen(p.center_global(), p.get_rid()))


# 役に入って、演じている班の人
func _stars() -> Array:
	return game.players.values().filter(func(p: Node3D) -> bool: return _flow().notes._acting(p))


func _star_seen(p: Node3D) -> bool:
	return bool(_flow().notes._seen(p.vis.head_pos(), p.get_rid())) or bool(_flow().notes._seen(p.vis.chest_pos(), p.get_rid()))


func _biggest(f: Dictionary) -> float:
	var out := 0.0
	for d: Dictionary in f["actors"]:
		if bool(d["shown"]):
			out = maxf(out, float(d["h"]))
	return out


func _windy() -> bool:
	var flow: Node = _flow()
	var rig: Node = game.hooks.feature("contraptions")
	for a: Node3D in game.beats.present():
		if not _seen_actor(a):
			continue
		if float(flow._gust_left) > 0.0:
			return true          # 突風でもいい
		for pid: int in rig.fans:
			var fan: Node3D = game.props.get(pid)
			if fan != null and not fan.absent and rig.in_wind(fan, a.chest_pos()):
				return true
	return false


func _seen_actor(a: Node3D) -> bool:
	var i: int = game.actors.find(a)
	var l: Array = game.judge.frame.get("actors", [])
	return i >= 0 and i < l.size() and bool(l[i]["shown"])


func _monster_tops() -> Dictionary:
	var out := {}
	for p: Node3D in game.props.values():
		if not p.absent and str(_flow().role_of(p)) == "monster":
			out[p.pid] = p.global_transform * (p.center + Vector3(0, p.half.y, 0))
	return out


func _watch_stars(delta: float) -> void:
	for p: Node3D in _stars():
		var at := Vector2(p.global_position.x, p.global_position.z)
		var was: Array = _pace.get(p.peer_id, [at, 0.0])
		var step := at.distance_to(was[0])
		_pace[p.peer_id] = [at, lerpf(float(was[1]), step / delta if step < 0.6 else 0.0, 0.25)]


# カメラの向きの折り返しを控える（揺らしているか）
func _watch_camera() -> void:
	var cam: Camera3D = _film().view_cam
	var dir: Vector3 = -cam.global_basis.z
	var now := Vector2(atan2(dir.x, dir.z), asin(clampf(dir.y, -1.0, 1.0)))
	if _cam_was == Vector2.INF:
		_cam_was = now
		return
	var d := Vector2(wrapf(now.x - _cam_was.x, -PI, PI), now.y - _cam_was.y)
	if d.length() < 0.004:
		return
	_cam_was = now
	if _cam_hist.is_empty() or (_cam_hist[-1][1] as Vector2).dot(d) < 0.0:
		_cam_hist.append([_clock, d])          # 向きが変わった
	else:
		_cam_hist[-1][1] = (_cam_hist[-1][1] as Vector2) + d
	while not _cam_hist.is_empty() and _clock - float(_cam_hist[0][0]) > 2.0:
		_cam_hist.pop_front()


func _met(a: Dictionary, f: Dictionary, dt: float) -> bool:
	var need := 0.5
	var ok := false
	match str(a["id"]):
		"wind":
			ok = _windy()
		"move":
			need = 1.0          # 秒ではなく、頭が動いた道のり（m）
			var now := _monster_tops()
			for pid: int in now:
				if _tops.has(pid) and (bool(f["monster"]["in"]) or bool(f["monster_peek"])):
					a["acc"] = float(a["acc"]) + minf((now[pid] as Vector3).distance_to(_tops[pid]), 0.2)
			return float(a["acc"]) >= need
		"smoke":
			var smoke: Node = game.hooks.feature("smoke_flare")
			var cam: Camera3D = _film().view_cam
			var vs := Vector2(_film().view.size)
			var n := 0
			for puff: RefCounted in smoke.haze.puffs:
				n += 1 if game.judge._in_frame(cam, vs, puff.pos) else 0
			ok = n >= 4
		"throw":
			need = 0.1
			ok = _site_props().any(func(p: Node3D) -> bool: return p.holder == 0 and p.mass <= 12.0 and p is RigidBody3D and p.linear_velocity.length() > 2.6 and p.global_position.y > 0.25 and _seen(p))
		"like":
			ok = _tagged(str(a["tag"])).any(_seen)
		"shake":
			return _cam_hist.filter(func(h: Array) -> bool: return (h[1] as Vector2).length() > SHAKE).size() >= 4
		"close":
			ok = _biggest(f) >= 0.5
		"run":
			need = 0.6
			ok = _stars().any(func(p: Node3D) -> bool: return float(_pace.get(p.peer_id, [null, 0.0])[1]) > 2.6 and _star_seen(p))
		"jump":
			need = 0.05
			ok = _stars().any(func(p: Node3D) -> bool: return _off_floor(p) and _star_seen(p))
		"freeze":
			need = 1.4
			ok = _stars().any(func(p: Node3D) -> bool: return float(_pace.get(p.peer_id, [null, 0.0])[1]) < 0.25 and _star_seen(p))
			if not ok:
				a["acc"] = 0.0          # 動いたら、数え直し
		"round":
			var eye: Vector3 = _film().global_position - game.actors_mid()
			var ang := atan2(eye.x, eye.z)
			var step := wrapf(ang - float(a.get("ang", ang)), -PI, PI)
			# 「もう1周！」は、言われてから回した分だけ（前の回転の残りでは、応えた事にしない）：一度ゆるむか、また速くなってから
			var pace := absf(step) / maxf(dt, 0.0001)
			if a.has("ang"):          # 最初の1コマは、まだ比べられない
				a["low"] = minf(float(a.get("low", INF)), pace)
			a["live"] = bool(a.get("live", not bool(a.get("more", false)))) or float(a.get("low", INF)) < 0.35 or pace > float(a.get("low", INF)) + 0.5
			a["ang"] = ang
			if absf(step) < 0.3 and _biggest(f) > 0.0 and bool(a["live"]):
				a["acc"] = float(a["acc"]) + step          # 行って戻った分は、打ち消し合う
			return absf(float(a["acc"])) >= (LAP if bool(a.get("more", false)) else ROUND)
		"scared":
			need = 0.3
			ok = _stars().any(func(p: Node3D) -> bool: return (str(p.vis.face) in ["shock", "surprised"] or str(p.vis.current).contains("flinch")) and _star_seen(p))
	if ok:
		a["acc"] = float(a["acc"]) + dt
	return float(a["acc"]) >= need


func _off_floor(p: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.2, 0), p.global_position + Vector3(0, -0.3, 0), 1 | 2)
	q.exclude = [(p as CollisionObject3D).get_rid()]
	return p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---- どこに立つか（カメラのうしろ、よこへ少し） ----

func _ahead() -> Vector3:
	var d: Vector3 = -(_film().view_cam as Camera3D).global_basis.z
	d.y = 0.0
	return d.normalized() if d.length() > 0.05 else Vector3.FORWARD


func _set_point() -> Vector3:
	var p: Vector3 = _film().global_position
	return Vector3(p.x, _flow().site_center().y, p.z) + _ahead() * 6.0 + Vector3(0, 1.0, 0)


func _stand_at() -> Vector3:
	var film: Node3D = _film()
	if bool(film.taped):
		# 動く物に貼ったカメラは、追いかけない。円の外で、立って見る
		var mid: Vector3 = game.actors_mid()
		var out: Vector3 = (film.global_position if _goal == Vector3.INF else _goal) - mid
		out.y = 0.0
		if _goal != Vector3.INF and out.length() > TAPED_AWAY - 0.5:
			return _goal
		var spot := mid + (out.normalized() if out.length() > 0.1 else Vector3.BACK) * TAPED_AWAY
		return Vector3(spot.x, _flow().site_center().y, spot.z)
	var dir := _ahead()
	var side := dir.cross(Vector3.UP).normalized()
	var base: Vector3 = film.global_position
	var space := film.get_world_3d().direct_space_state
	var book: Node3D = _flow().script_prop
	var free: Array[Vector3] = []
	for row: Array in [[-1.7, 0.5], [1.7, 0.5], [-1.9, 1.6], [1.9, 1.6], [0.0, 2.6]]:
		var at: Vector3 = base + side * float(row[0]) - dir * float(row[1])
		if book != null and not book.absent and Vector2(at.x - book.global_position.x, at.z - book.global_position.z).length() < 0.8:
			continue          # 台本を踏まない
		var floor_ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.6, 0), at - Vector3(0, 1.0, 0), 1 | 2)
		var hit := space.intersect_ray(floor_ray)
		if hit.is_empty() or absf((hit.position as Vector3).y - _flow().site_center().y) > 0.35:
			continue
		free.append(hit.position)
	# いまの所で用が足りるなら、動かない。裏方の人の目の前に立ち続けない（メガホンの腕で、画面の半分がふさがる）
	if _goal != Vector3.INF and _cramped < CRAMPED:
		for at: Vector3 in free:
			if at.distance_to(_goal) <= 1.6:
				return at
	for at: Vector3 in free:
		if not _in_way(at):
			return at
	if not free.is_empty():
		return free[0]
	return Vector3(base.x, _flow().site_center().y, base.z) - dir * 2.0


# そこに、裏方の人（役に入っていない班の人）がいるか
func _in_way(at: Vector3) -> bool:
	return (game.players as Dictionary).values().any(func(p: Node3D) -> bool:
		return Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < ELBOW and not (game.actors as Array).any(func(a: Node3D) -> bool: return a.stand_in == p))


func _door() -> Vector3:
	var at := _stand_at()
	return at - _ahead() * 4.5


# ---- 合図 ----

func hook_events() -> Array:
	return ["live_order"]


func hook_rec_events() -> Array:
	return ["live_order"]


func hook_event(_n: String, a: Array) -> void:
	match str(a[0]):
		"in":
			_drop()
			_build(str(a[3]))
			_leaving = false
			_goal = a[1]
			_watch = a[2]
			guest.global_position = a[1]
			_face(1.0)
		"go":
			_goal = a[1]
			_watch = a[2]
		"ask":
			_shout(1.0)
			_slip(str(a[1]), str(a[2]), false)
			_sound("rig_horn", -13.0)
		"again":
			_shout(1.5)
			_slip(str(a[1]), str(a[2]), true)
			_sound("rig_horn", -7.0)
		"ok":
			_shout(1.2)
			if _vis != null:
				_vis.set_face("happy")
			_stamp(str(a[1]))
			_sound("rig_ding%d" % clampi(int(a[2]), 1, 6), 0.0)
		"drop":
			if _vis != null:
				_vis.set_face("sad")
			_crumple(str(a[1]))
		"out":
			_leaving = true
			_goal = a[1]
			_watch = a[1]
			for id: String in _slips.keys():
				_crumple(id)
			if _vis != null:
				_vis.set_face("happy" if int(a[2]) >= 2 else "neutral")
		"clear":
			_drop()
			for id: String in _slips.keys():
				if is_instance_valid(_slips[id]):
					_slips[id].queue_free()
			_slips.clear()


func hook_sync(who: int) -> void:
	if Net.is_host() and who != Net.my_id() and guest != null and not _leaving:
		game.ev.rpc_id(who, "live_order", ["in", guest.global_position, _watch, _tag()])


func hook_playback(_on: bool) -> void:
	if Net.is_host():
		game.host_ev("live_order", ["clear"])


func _sound(what: String, db: float) -> void:
	if guest != null and not game.replaying and DisplayServer.get_name() != "headless":
		Sfx.play(what, guest.global_position + Vector3(0, 1.0, 0), db)


# ---- 依頼主の体 ----

func _build(tag: String) -> void:
	guest = Node3D.new()
	guest.name = "Guest"
	add_child(guest)
	_vis = TeacherVisual.new() if tag == "BZ" else CastVisual.new()
	guest.add_child(_vis)
	_vis.setup(tag)
	_vis.play("idle", 0.0, true)
	_horn = _megaphone()
	guest.add_child(_horn)
	_grip = MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.02
	rod.bottom_radius = 0.02
	rod.height = 1.0
	rod.radial_segments = 10
	_grip.mesh = rod
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("3a3230")
	dark.roughness = 0.8
	_grip.material_override = dark
	guest.add_child(_grip)
	_arm = null
	if _vis.skel != null and _vis.skel.find_bone("HAND.R") >= 0:
		_arm = PoseAim.new()
		_arm.weight = 0.0
		_vis.skel.add_child(_arm)
		var at := func(bone: String) -> Vector3: return _vis.skel.get_bone_global_rest(_vis.skel.find_bone(bone)).origin
		_arm_len = (at.call("HAND.R") as Vector3).distance_to(at.call("FOREARM.R")) + (at.call("FOREARM.R") as Vector3).distance_to(at.call("UPPER_ARM.R"))
	_raise = 0.0
	_hop_t = -1.0


# 黄色いメガホン（紙を巻いた、昔ながらの形）
func _megaphone() -> Node3D:
	var out := Node3D.new()
	for row: Array in [[0.028, 0.105, 0.25, 0.0, YELLOW], [0.106, 0.112, 0.022, 0.13, Color("fff3d0")], [0.036, 0.03, 0.03, -0.13, Color("3a3230")]]:
		var mi := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.bottom_radius = row[0]
		cone.top_radius = row[1]
		cone.height = row[2]
		cone.cap_top = false
		cone.cap_bottom = false
		cone.radial_segments = 20
		mi.mesh = cone
		mi.position = Vector3(0, 0, float(row[3]))
		mi.rotation = Vector3(PI * 0.5, 0, 0)          # 口は +Z
		var mat := StandardMaterial3D.new()
		mat.albedo_color = row[4]
		mat.roughness = 0.8
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		out.add_child(mi)
	return out


func _drop() -> void:
	if is_instance_valid(guest):
		guest.queue_free()
	guest = null
	_vis = null
	_horn = null
	_grip = null
	_arm = null


func _shout(_strength: float) -> void:
	_hop_t = 0.0
	if _vis != null:
		_vis.set_face("angry")


func _face(k: float) -> void:
	var d := _watch - guest.global_position
	if Vector2(d.x, d.z).length() > 0.1:
		guest.rotation.y = lerp_angle(guest.rotation.y, atan2(d.x, d.z), k)


func _process(delta: float) -> void:
	if guest == null or not is_instance_valid(guest) or _vis == null:
		return
	# 歩く：遠ければ走る。着いたら、撮っている方を向く
	var to := _goal - guest.global_position
	var flat := Vector2(to.x, to.z)
	if flat.length() > 0.12:
		var speed := 3.6 if flat.length() > 1.6 else 1.5
		var step := flat.normalized() * minf(speed * delta, flat.length())
		guest.global_position += Vector3(step.x, clampf(to.y, -delta, delta), step.y)
		guest.rotation.y = lerp_angle(guest.rotation.y, atan2(flat.x, flat.y), minf(1.0, delta * 12.0))
		_vis.play("run" if speed > 2.0 else "walk")
		if "moving" in _vis:
			_vis.moving = 1.0
	elif _leaving:
		_drop()
		return
	else:
		_face(minf(1.0, delta * 8.0))
		_vis.play("onehand_idle")
		if "moving" in _vis:
			_vis.moving = 0.0
	# 叫ぶ：縮む → 伸び上がって跳ぶ → 着いて、つぶれて戻る
	var tall := 1.0
	var up := 0.0
	var mouth := 1.0
	if _hop_t >= 0.0:
		_hop_t += delta
		if _hop_t < 0.09:
			tall = lerpf(1.0, 0.8, _hop_t / 0.09)
		elif _hop_t < 0.36:
			var k := (_hop_t - 0.09) / 0.27
			tall = lerpf(1.18, 0.96, k)
			up = 0.26 * 4.0 * k * (1.0 - k)
			mouth = 1.45
		elif _hop_t < 0.62:
			var k := (_hop_t - 0.36) / 0.26
			tall = 1.0 - 0.16 * cos(k * PI * 1.5) * (1.0 - k)
			mouth = lerpf(1.3, 1.0, k)
		else:
			_hop_t = -1.0
	_vis.scale = Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))
	_vis.position.y = up
	_hold_horn(delta, mouth)


# 注文が残っている間は、口元に構えて叫ぶ。無い時は、腰の横に下げている
func _hold_horn(delta: float, mouth: float) -> void:
	if _horn == null or _vis.skel == null:
		return
	var up := _goal != Vector3.INF and not _leaving and not _slips.is_empty()
	_raise = move_toward(_raise, 1.0 if up else 0.0, delta * (9.0 if up else 3.0))
	var k := _raise * _raise * (3.0 - 2.0 * _raise)
	var skel: Skeleton3D = _vis.skel
	var into: Transform3D = guest.global_transform.affine_inverse() * skel.global_transform
	var hand: Vector3 = into * skel.get_bone_global_pose(skel.find_bone("HAND.R")).origin if skel.find_bone("HAND.R") >= 0 else Vector3(-0.3, 0.6, 0.2)
	var bone := skel.find_bone("MOUTH.C")
	var lips: Vector3 = into * skel.get_bone_global_pose(bone).origin if bone >= 0 else guest.global_transform.affine_inverse() * (_vis.head_pos() as Vector3)
	# 口の骨が無い依頼主（箱・モアイ・ロボ）は、顔の面が前に出ているので、その前まで出す
	var at_lips := lips + (Vector3(0, 0, 0.2) if bone >= 0 else (Vector3(0, -0.52, 0.85) if _vis.tag == "BZ" else Vector3(0, -0.06, 0.52)))
	if _arm != null:
		var shoulder := skel.get_bone_global_pose(skel.find_bone("UPPER_ARM.R")).origin
		var dir := (into.affine_inverse() * (at_lips + Vector3(0, -0.12, 0)) - shoulder).normalized()
		_arm.set_aim("UPPER_ARM.R", dir)
		_arm.set_aim("FOREARM.R", dir)
		_arm.weight = k
		hand = hand.lerp(into * (shoulder + dir * _arm_len), k)
	_horn.position = (hand + Vector3(0, 0.1, 0.06)).lerp(at_lips, k)
	_horn.rotation.x = lerpf(0.35, -0.12, k)
	_horn.scale = Vector3.ONE * mouth
	var top := _horn.position + Vector3(0, -0.04, -0.02)
	var along := top - hand
	_grip.visible = along.length() > 0.03
	if _grip.visible:
		var y := along.normalized()
		var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		_grip.transform = Transform3D(Basis(x, along, x.cross(y)), (top + hand) * 0.5)


# ---- 場面のつづき（features/scene_more.gd）も、同じ紙で出し、立ち会いがいれば叫ぶ ----

func call_out(id: String, text: String, loud: bool, paper: Color) -> void:
	_shout(1.5 if loud else 1.0)
	_slip(id, text, loud, paper)
	_sound("rig_horn", -7.0 if loud else -13.0)


func answer(id: String, n: int) -> void:
	_shout(1.2)
	if _vis != null:
		_vis.set_face("happy")
	_stamp(id)
	_sound("rig_ding%d" % clampi(n + 1, 1, 6), 0.0)


func give_up(id: String) -> void:
	_crumple(id)


# ---- 注文の紙（画面の左下。応えると丸が付いて、飛んでいく） ----

func _slip(id: String, text: String, loud: bool, ground := Color("fff3a6")) -> void:
	if game.replaying:
		return
	var old: Control = _slips.get(id)
	if is_instance_valid(old):
		(old.get_meta("text") as Label).text = text
		(old.get_meta("text") as Label).add_theme_font_size_override("font_size", 50 if loud else 40)
		old.reset_size()
		_jolt(old)
		return
	var hold := Control.new()          # 並べる場所（中の紙だけを、傾けて動かす）
	hold.custom_minimum_size = Vector2(10, 74)
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_child(hold)
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", UI.box(ground, Color(0, 0, 0, 0), 0, 2, 24, 8, Vector2(0, 5)))
	paper.rotation = deg_to_rad(-1.6 if _slips.size() % 2 == 0 else 1.3)
	var words := UI.label(text, 40, Color("2b2320"), "bold")
	paper.add_child(words)
	hold.add_child(paper)
	UI.ignore_mouse(paper)
	hold.set_meta("text", words)
	hold.set_meta("paper", paper)
	_slips[id] = hold
	_jolt(hold)


func _jolt(hold: Control) -> void:
	var paper: Control = hold.get_meta("paper")
	paper.reset_size()
	paper.pivot_offset = Vector2(0, paper.size.y * 0.5)
	paper.scale = Vector2(0.7, 0.5)
	var t := hold.create_tween()
	t.tween_property(paper, "scale", Vector2(1.07, 1.14), 0.09)
	t.tween_property(paper, "scale", Vector2.ONE, 0.1)


# 赤い丸を、筆でぐるっと付けて、左へ抜ける
func _stamp(id: String) -> void:
	var hold: Control = _slips.get(id)
	_slips.erase(id)
	if not is_instance_valid(hold):
		return
	var paper: Control = hold.get_meta("paper")
	var ring := Ring.new()
	ring.box = paper.size
	hold.add_child(ring)
	var t := hold.create_tween()
	t.tween_property(ring, "drawn", 1.0, 0.16)
	t.parallel().tween_property(paper, "scale", Vector2(1.06, 0.94), 0.08)
	t.tween_property(paper, "scale", Vector2.ONE, 0.08)
	t.tween_interval(0.28)
	t.tween_property(hold, "position:x", 14.0, 0.08).as_relative()
	t.tween_property(hold, "position:x", -700.0, 0.2).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(hold.queue_free)


# くしゃっと丸めて、落とす
func _crumple(id: String) -> void:
	var hold: Control = _slips.get(id)
	_slips.erase(id)
	if not is_instance_valid(hold):
		return
	var paper: Control = hold.get_meta("paper")
	paper.pivot_offset = paper.size * 0.5
	var t := hold.create_tween()
	t.tween_property(paper, "scale", Vector2(0.12, 0.5), 0.12)
	t.tween_property(paper, "scale", Vector2(0.1, 0.42), 0.05)
	t.tween_property(paper, "position:y", 260.0, 0.3).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(paper, "rotation", 2.4, 0.3)
	t.tween_callback(hold.queue_free)


class Ring extends Control:
	var box := Vector2.ZERO
	var drawn := 0.0:
		set(v):
			drawn = v
			queue_redraw()

	func _draw() -> void:
		var pts := PackedVector2Array()
		var mid := box * 0.5
		var n := maxi(2, int(44.0 * drawn))
		for i in n + 1:
			var a := -2.2 + TAU * 1.08 * drawn * float(i) / float(n)
			var wob := 1.0 + 0.05 * sin(a * 2.0 + 0.6)
			pts.append(mid + Vector2(cos(a) * (box.x * 0.53 + 6.0) * wob, sin(a) * (box.y * 0.62 + 5.0) * wob))
		draw_polyline(pts, Color("d8372b"), 5.0, true)


# ---- ギャラ・試写会 ----

# そのテイクで、注文にこたえた時刻（features/editors.gd）
func times(index: int) -> Array:
	return ((_by_take.get(index, {}) as Dictionary).get("done", []) as Array).map(func(row: Array) -> float: return float(row[0]))


func hook_fee_lines(index: int) -> Array:
	var l: Array = (_by_take.get(index, {}) as Dictionary).get("done", [])
	if l.is_empty():
		return []
	var sum := 0
	for row: Array in l:
		sum += int(row[2])
	return [["立ち会いの注文に %d 回こたえた" % l.size(), sum]]


func hook_premiere_cues(index: int) -> Array:
	var l: Array = (_by_take.get(index, {}) as Dictionary).get("done", [])
	return [] if l.is_empty() else [[float(l[0][0]) + 0.2, "ここ、わたしが言った所！" if not _rough() else "わしの言ったとおりだ", "happy"]]
