extends Node
## 仕掛けの試し運転と、連鎖を数える所。
##   ・試し運転：準備中に仕掛けが動き出す（ワゴンのスイッチ・押しボタン・トーチ・時計・パンチ）と、その直前の様子を控える。
##     ワゴンのスイッチを上げると、動いた物が、フィルムの逆回しのように元の場所へ戻る。焼けたロープも、使った火薬も戻る。
##     だから、組む → 動かしてみる → 戻す → 直す、を何度でもできる。
##     途中で人が持った物・置き直した物は、直した所なので、戻さない
##   ・本番を始めると、試し運転で動いた物は、始まる前にひとりでに戻る（戻し忘れを心配しなくてよい）
##   ・連鎖：1つの合図から、続けて何段動いたか。段は、合図・ロープ・ボタンが次を動かした時に、1つ進む（contraptions.gd の step）。
##     1つの物は、1回の連鎖で1度だけ数える。人の手で押した・火を付けた所は、数えない
##     段が進むたびに、音が1つずつ高くなり、ワゴンの電球が1つずつ点く（どちらも制作班だけ。映画には残らない）
##   ・ギャラ：場面が撮れたテイクで、2段より長く続いていれば上乗せ。部品が1つも映っていなければ、もう少し上乗せ
##     （2026-12-25 ユーザー：仕掛けを、ゲームの軸になるように）
## 決めるのはホスト。説明は docs/production/contraptions.md、確認は tests/rig_run_test.gd
const TAPE_STEP := 0.1           # 動いた物の道すじを控える間隔（秒）
const IDLE_SEC := 8.0            # これだけ何も起きず、動いている途中の物も無ければ、連鎖は終わり
const TAPE_MAX := 90.0           # 道すじを控える長さの上限（秒）
const BACK_MIN := 0.9            # 逆回しの長さ（秒）
const BACK_MAX := 2.2
const COINS := [0, 0, 40, 90, 140, 190, 240, 300]      # 連鎖の段の数 → 上乗せ（最後の数が上限）
const HIDDEN_COINS := 60         # 部品が映らなかった
const HIDDEN_SEC := 0.3          # 映ってよい秒数の合計
const WOW := 3                   # これだけ続いたら、試写会で依頼主が気づく

var game: Node
var run := {}                    # 試し運転の控え（ホスト。空＝していない）：states・riders・rig・bomb・glue・at
var touched := {}                # 途中で人が触った物（戻さない）
var tape := {}                   # 動いた物の道すじ：物のID → [[秒, 置き方], ...]
var best := 0                    # いまの連鎖の段の数
var take_best := 0               # このテイクで、いちばん長かった連鎖
var steps: Array = []            # このテイクの、進んだ時刻 [[秒, 段, 場所], ...]
var seen_sec := 0.0              # このテイクで、部品が映った秒数
var by_take := {}                # テイクの番号 → {best, steps, seen}
var _seen := {}                  # いまの連鎖で、数えた物
var _idle := 0.0
var _clock := 0.0
var _tape_t := 0.0
var _burst := false              # 試し運転の間に、火薬・導火線を使った
var _back := {}                  # 逆回しの途中（空＝していない）：t・sec・from・to・layers
var _watch := 0


func _rig() -> Node:
	return game.hooks.feature("contraptions") if game != null and game.get("hooks") != null else null


func _wagon() -> Node:
	return game.hooks.feature("rig_wagon") if game != null and game.get("hooks") != null else null


func rewinding() -> bool:
	return not _back.is_empty()


# ---- 試し運転（ホスト） ----

# ワゴンのスイッチ（手ぶらで F）
func host_switch(who: int) -> void:
	var w := _wagon()
	if w == null or rewinding():
		return
	if game.state == game.S.TAKE:
		if not game.take_held():
			w.host_clap()
		return
	if w.down:
		host_rewind()
		return
	if (_rig().wires.get(w.wagon.pid, []) as Array).is_empty():
		game.ev.rpc_id(who, "toast", ["まだ、何もつながっていない。装置（トーチ・パンチなど）を持って、ワゴンを見て F", 0])
	w.host_clap(true)


# 仕掛けが動き出す直前（contraptions.gd から）。準備中だけ、いまの様子を控える
func before_event() -> void:
	if not Net.is_host() or game.state != game.S.PREP or rewinding() or game.replaying:
		return
	_idle = 0.0
	if run.is_empty():
		_note_start()
		return
	# 続きの試し運転：手で直した所は、直した様子を控え直す
	for pid: int in touched.keys():
		var p: RigidBody3D = game.props.get(pid)
		if p != null and not p.absent and p.holder == 0:
			run["states"][pid] = p.get_state()
			_note_rider(p)
			tape.erase(pid)
			touched.erase(pid)


func _note_start() -> void:
	run = {"states": {}, "riders": {}, "rig": _rig().snapshot(), "bomb": game.bomb_kit.snapshot(true) if game.bomb_kit != null else {},
		"glue": game.adhesive.snapshot()}
	_wagon().host_lever(true)
	touched.clear()
	tape.clear()
	_clock = 0.0
	_tape_t = 0.0
	_burst = false
	for p: RigidBody3D in game.props.values():
		if p.absent or p.kind in ["truck", "mark"]:
			continue
		run["states"][p.pid] = p.get_state()
		_note_rider(p)
		if p.holder != 0:
			touched[p.pid] = true


func _note_rider(p: RigidBody3D) -> void:
	if p.rider_of != 0:
		run["riders"][p.pid] = [p.rider_of, p.ride_local]
	else:
		run["riders"].erase(p.pid)


# 戻さない物：人が触った・ワゴンに掛けてある・留めた滑車（留めた先と一緒に動く）
func _skip(p: RigidBody3D) -> bool:
	return p.absent or touched.has(p.pid) or _wagon().in_slot(p.pid) or (_rig().mounts as Dictionary).has(p.pid)


func _physics_process(delta: float) -> void:
	if game == null or game.get("production") == null or not Net.is_host() or game.replaying or _rig() == null or _wagon() == null:
		return
	if rewinding():
		_tick_back(delta)
		return
	if best > 0 or not run.is_empty():
		_idle = 0.0 if _rig().busy() else _idle + delta
	if not run.is_empty():
		_tick_tape(delta)
	_watch_parts(delta)


func _tick_tape(delta: float) -> void:
	for pl: Node in game.players.values():
		if int(pl.held) != 0:
			touched[int(pl.held)] = true
		if int(pl.operating) != 0:
			touched[int(pl.operating)] = true
	_clock += delta
	_tape_t -= delta
	if _tape_t > 0.0:
		return
	_tape_t = TAPE_STEP
	# 何もつながっていないのにスイッチを下ろした：少しして、ひとりでに上がる
	if tape.is_empty() and _idle > 1.0 and best == 0 and (_rig().wires.get(_wagon().wagon.pid, []) as Array).is_empty() and _wagon().down:
		run = {}
		_wagon().host_lever(false)
		return
	if _idle > IDLE_SEC or _clock > TAPE_MAX:
		return
	for pid: int in run["states"]:
		var p: RigidBody3D = game.props.get(pid)
		if p == null or _skip(p):
			continue
		var was: Array = run["states"][pid]
		if bool(p.fixed) != bool(was[2]):
			touched[pid] = true
			continue
		var row: Array = tape.get(pid, [])
		var last: Transform3D = row[-1][1] if not row.is_empty() else Transform3D(Basis(was[1] as Quaternion), was[0])
		var now: Transform3D = p.global_transform.orthonormalized()
		if last.origin.distance_to(now.origin) < 0.012 and last.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion()) < 0.02:
			continue
		if row.is_empty():
			row = [[maxf(_clock - TAPE_STEP, 0.0), last]]
			tape[pid] = row
		row.append([_clock, now])


func hook_core_event(n: String, _a: Array) -> void:
	if n == "burst" and Net.is_host() and not run.is_empty():
		_burst = true


# 元へ戻す（ホスト）。quick＝逆回しを見せずに、すぐ戻す
func host_rewind(quick: bool = false) -> void:
	var w := _wagon()
	if rewinding():
		if quick:
			_finish_back()
		return
	if run.is_empty():
		w.host_lever(false)
		return
	# 動いた物だけを戻す
	var moved := {}
	var from := INF
	var to := 0.0
	for pid: int in tape:
		var p: RigidBody3D = game.props.get(pid)
		if p == null or _skip(p):
			continue
		var row: Array = (tape[pid] as Array).duplicate()
		row.append([maxf(_clock, float(row[-1][0]) + 0.01), p.global_transform.orthonormalized()])
		moved[pid] = row
		from = minf(from, float(row[0][0]))
		to = maxf(to, float(row[-2][0]))
	for cord: Node3D in (game.bomb_kit.cords.values() if game.bomb_kit != null else []):
		_burst = _burst or bool(cord.burning)
	w.host_lever(false)
	_rig().rewind(run["rig"])
	_clear_chain()
	if quick or moved.is_empty():
		_back = {"t": 0.0, "sec": 0.0, "from": 0.0, "to": 0.0, "moved": moved, "layers": {}}
		_finish_back()
		return
	var sec := clampf((to - from) * 0.4, BACK_MIN, BACK_MAX)
	var layers := {}
	for pid: int in moved:
		var p: RigidBody3D = game.props[pid]
		if p.rider_of != 0:
			game.host_unload(p)
		layers[pid] = [p.collision_layer, p.collision_mask]
		p.collision_layer = 0
		p.collision_mask = 0
		p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		p.freeze = true
	_back = {"t": 0.0, "sec": sec, "from": from, "to": to, "moved": moved, "layers": layers}
	game.host_ev("rig_back", [sec])


func _tick_back(delta: float) -> void:
	_back["t"] = float(_back["t"]) + delta
	var k := clampf(float(_back["t"]) / float(_back["sec"]), 0.0, 1.0)
	# ゆっくり動き出して、勢いよく戻り、最後にぴたっと止まる
	var u := k * k * (2.2 - 1.2 * k)
	var at := lerpf(float(_back["to"]), float(_back["from"]), u)
	for pid: int in _back["moved"]:
		var p: RigidBody3D = game.props.get(pid)
		if p == null:
			continue
		var place := _on_tape(_back["moved"][pid], at)
		if k < 0.12:
			place = p.global_transform.orthonormalized().interpolate_with(place, k / 0.12)
		p.global_transform = place
	if k >= 1.0:
		_finish_back()


# 道すじの上の、その時刻の置き方
static func _on_tape(row: Array, at: float) -> Transform3D:
	if at <= float(row[0][0]):
		return row[0][1]
	for i in row.size() - 1:
		var b := float(row[i + 1][0])
		if at <= b:
			var a := float(row[i][0])
			return (row[i][1] as Transform3D).interpolate_with(row[i + 1][1], clampf((at - a) / maxf(b - a, 0.001), 0.0, 1.0))
	return row[-1][1]


func _finish_back() -> void:
	var back := _back
	_back = {}
	var states: Dictionary = run["states"]
	for pid: int in back["layers"]:
		var p: RigidBody3D = game.props.get(pid)
		if p != null:
			p.collision_layer = int(back["layers"][pid][0])
			p.collision_mask = int(back["layers"][pid][1])
	for pid: int in back["moved"]:
		var p: RigidBody3D = game.props.get(pid)
		if p == null or p.absent or p.holder != 0:
			continue
		p.restore(states[pid])
	for pid: int in back["moved"]:
		var r: Array = run["riders"].get(pid, [])
		if not r.is_empty() and game.props.has(pid) and game.props.has(r[0]) and not touched.has(r[0]):
			game._set_rider(game.props[pid], game.props[r[0]], r[1])
	# 合図で点けた・消したライト（動いてはいないので、明るさだけ戻す）
	for pid: int in states:
		var p: Node = game.props.get(pid)
		if p != null and p.kind == "spot" and not touched.has(pid) and int(p.level) != int(states[pid][5]):
			p.level = int(states[pid][5])
	if _burst and game.bomb_kit != null:
		var fx: RigidBody3D = game.fx
		if fx != null and states.has(fx.pid) and not touched.has(fx.pid) and fx.fuse < 0.0:
			fx.charges = int(states[fx.pid][3])
			fx.powder = float(states[fx.pid][4])
		game.bomb_kit.apply(run["bomb"])
		game.bomb_kit._broadcast(true)
	_mend_glue(run["glue"])
	_rig()._quiet()
	run = {}
	tape.clear()
	touched.clear()
	game.host_ev("rig_back", [0.0])


# 爆風などではがれた接着を、付け直す（あとから人が付けた・はがした分は、そのまま）
func _mend_glue(was: Dictionary) -> void:
	if not _burst:
		return
	var now: Array = game.adhesive.pairs
	var lost: Array = (was.get("pairs", []) as Array).filter(func(one: Dictionary) -> bool:
		return not touched.has(int(one["a"])) and not touched.has(int(one["b"])) and not now.any(func(have: Dictionary) -> bool:
			return have["a"] == one["a"] and have["b"] == one["b"] and (have["pa"] as Vector3).is_equal_approx(one["pa"])))
	if not lost.is_empty():
		var data: Dictionary = game.adhesive.snapshot()
		data["pairs"] = (data["pairs"] as Array) + lost.duplicate(true)
		game.adhesive.restore(data)


# ---- 連鎖を数える（ホスト） ----

func _alive() -> bool:
	return best > 0 and _idle <= IDLE_SEC


# 物がひとりでに次を動かした時の、段
func next_depth() -> int:
	return best + 1 if _alive() else 1


# 1段すすんだ。key＝動いた物、depth＝何段目か
func step(key: int, depth: int, at: Vector3) -> void:
	if not Net.is_host() or rewinding() or game.replaying or depth <= 0:
		return
	if not _alive() or (depth == 1 and _seen.has(key)):
		_seen.clear()
		best = 0
	_idle = 0.0
	if _seen.has(key):
		return
	_seen[key] = true
	# 輪になってぐるぐる回る仕掛けは、出てきた物の数まで
	var now := mini(depth, _seen.size())
	if now <= best:
		return
	best = now
	if game.state == game.S.TAKE and not game.take_held():
		take_best = maxi(take_best, best)
		steps.append([float(game.take_t), best, at])
	game.host_ev("rig_step", [best, at])


# 人の手・カチンコから始まった：段は、また1から
func fresh() -> void:
	_seen.clear()
	best = 0


func _clear_chain() -> void:
	_seen.clear()
	best = 0
	_idle = 0.0
	game.host_ev("rig_step", [0, Vector3.ZERO])


# 本番中、部品が撮影カメラに映っている秒数（1コマに1つずつ見る）
func _watch_parts(delta: float) -> void:
	if game.state != game.S.TAKE or game.take_held() or game.production.in_more():          # 場面のつづきの間に映っても、「映っていない」は消えない
		return
	var sample: Node = game.hooks.feature("rig_sample")
	var list: Array = (_rig().parts as Array).filter(func(p: RigidBody3D) -> bool: return not p.absent and not _wagon().in_slot(p.pid) and not (sample != null and sample.idle(p)))
	list.append(_wagon().wagon)
	_watch = (_watch + 1) % list.size()
	var p: RigidBody3D = list[_watch]
	if not p.absent and bool(game.production.notes._seen(p.center_global(), p.get_rid())):
		seen_sec += delta * float(list.size())


func hook_new_job() -> void:
	by_take.clear()


func hook_take_ready() -> void:
	host_rewind(true)
	_clear_chain()


func hook_take_start() -> void:
	take_best = 0
	steps = []
	seen_sec = 0.0
	_seen.clear()
	best = 0


func hook_take_cut() -> void:
	if not (game.takes as Array).is_empty():
		by_take[game.takes.size() - 1] = {"best": take_best, "steps": steps.duplicate(true), "seen": seen_sec}


func hook_retake_done() -> void:
	run = {}
	tape.clear()
	touched.clear()
	_clear_chain()


# 出発する直前：試し運転のまま積まれないように、先に戻す
func hook_depart() -> void:
	host_rewind(true)


func hook_return_office() -> void:
	if not Net.is_host():
		return
	if rewinding():
		_finish_back()
	run = {}
	tape.clear()
	touched.clear()
	_clear_chain()
	_wagon().host_lever(false, true)


static func coins_for(depth: int) -> int:
	return int(COINS[clampi(depth, 0, COINS.size() - 1)])


func hook_fee_lines(index: int) -> Array:
	var got: Dictionary = by_take.get(index, {})
	if int(got.get("best", 0)) < 2 or index >= (game.takes as Array).size() or (game.takes[index]["passed"] as Array).count(true) == 0:
		return []
	var out: Array = [["仕掛けが %d つ続けて動いた" % int(got["best"]), coins_for(int(got["best"]))]]
	if float(got["seen"]) < HIDDEN_SEC:
		out.append(["仕掛けは映っていない", HIDDEN_COINS])
	return out


func hook_premiere_cues(index: int) -> Array:
	var got: Dictionary = by_take.get(index, {})
	if int(got.get("best", 0)) < WOW:
		return []
	for row: Array in got["steps"]:
		if int(row[1]) == WOW:
			return [[maxf(float(row[0]), 0.5) + 0.3, "え、いま誰も触ってないよね？", "wow"]]
	return []


# ---- 全員の画面 ----

func hook_events() -> Array:
	return ["rig_step", "rig_back"]


func hook_event(n: String, a: Array) -> void:
	var w := _wagon()
	if w == null:
		return
	if n == "rig_step":
		var depth := int(a[0])
		w.show_lamps(depth)
		if depth > 0:
			Sfx.play("rig_ding%d" % clampi(depth, 1, 6), a[1])
			_rig().pop((a[1] as Vector3) + Vector3(0, 0.35, 0), 0.32)
	elif n == "rig_back":
		if float(a[0]) > 0.0:
			Sfx.play("rig_rewind", w.wagon.global_position)
		else:
			w.set_back()


func hook_sync(who: int) -> void:
	if Net.is_host() and who != Net.my_id() and best > 0:
		game.ev.rpc_id(who, "rig_step", [best, _wagon().wagon.global_position])
