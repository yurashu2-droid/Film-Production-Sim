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
	match str(b.get("rule", "")):
		"fall":
			return _role_props(str(b.get("role", ""))).any(func(p: Node3D) -> bool: return _up(p) >= STOOD or p.center_global().y >= SINK * 2.0)
		"raise":
			var l := _role_props(str(b.get("role", "")))
			return l.any(func(p: Node3D) -> bool: return _up(p) < game.beats.UPRIGHT)
		"stunt":
			return _humans(b) and (not bool(b.get("ablaze", false)) or _fire().burning.any(func(k: Array) -> bool: return int(k[0]) != 0))          # もう燃えていないのに「消して」とは言わない
		"blast":
			return game._pick_boom() != null or bool(game.bomb_armed())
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
	close()
	if ran:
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
	_t = 0.0
	_opened = float(game.take_t)
	_loud = false
	_was_up = {}
	_top = {}
	_was_down = {}
	_over = {}
	_leg = {}
	game.beats.play_more(false)
	game.host_ev("scene_more", ["open", step, str(beat(i).get("say", ""))])


# 2（もう一度）：いまのつづきだけを、やり直す
func again() -> void:
	if _next_in < 0.0:
		_t = 0.0
		game.beats.play_more(true)


# つづきを終える（カット・次の場面・テイクの終わり）
func close() -> void:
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
	var b := beat(game.beats.scene)
	if bool(b.get("ablaze", false)) or str(b.get("rule", "")) == "dash":
		for a: Node3D in game.beats.present():
			if a.stand_in == null and (a.beat_arrived() or a.beat_stuck()):
				_run_on(a)          # 雇った役者は、立ち位置のあいだを、行ったり来たり
	if _t >= AGAIN and not _loud:
		_loud = true
		game.host_ev("scene_more", ["again", step, str(beat(game.beats.scene).get("say", ""))])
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
		game.ev.rpc_id(who, "scene_more", ["open", step, str(beat(game.beats.scene).get("say", ""))])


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
