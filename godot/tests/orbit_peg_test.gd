extends SceneTree
# くい（features/orbit_peg.gd）と、くいにロープでつないだ台車が、押されると円を描いて回る事を確かめる。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/orbit_peg_test.gd
# A：くいは F で打て、押しても爆発でも動かず、もう一度 F で抜ける。結んだロープは、くいの「回る輪」に掛かる。
# B：半径 2.5m のロープで、台車を真横へ押す（3・5・7 m/秒、びっくりパンチ、爆弾、人の手）。
#    結び目までの距離・傾き・向き・回った角度・ロープの張りを測って、ORBIT_ROW の行に出す（表。合否ではない）。
# C：くいを抜く・ロープが切れると、ふつうの台車に戻る。撮り直し・帰社でも、くいの具合が合う。
# 全部の組み合わせの表は、環境変数 ORBIT_ALL=1 を付けて流す（長いので ORBIT_ONLY=名前の一部 で分ける。例：ORBIT_ONLY=火薬）。
#   ORBIT_ROPE=1.8 … ロープの長さを変える ／ ORBIT_JOB=依頼の題 … 別の現場で測る（ロープ 2.5m では、直径 9m の空きが要る）
#   ORBIT_RAW=1 … くいの仕組みの、台車への手入れを切って、素の物理と見比べる ／ ORBIT_DEBUG=1 … 現場の空き・さわっている物を出す
const FAR := 2.5            # ロープの長さ（m）

var game: Node
var flow: Node
var rig: Node
var tape: Node
var hands: Node
var peg_at: Node            # features/orbit_peg.gd
var peg: RigidBody3D
var S: Dictionary
var me: Node3D
var ROPE := FAR
var cart: RigidBody3D
var SIDE := Vector3.ZERO    # 台車の、くいを向く横腹（結び目）
var WIDE := 0.0             # 台車の真ん中から、横腹まで
var TAIL := 0.0             # 台車の真ん中から、後ろの端まで
var film: RigidBody3D
var C := Vector3.ZERO
var failed := false
var full := false
var only := ""
var line := 0               # くいと台車のロープ


func _initialize() -> void:
	create_timer(400).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, text: String) -> void:
	print("ORBIT_CHECK ", text, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func place(prop: Node, pos: Vector3, yaw: float = 0.0) -> void:
	if prop.holder != 0:
		game.host_release(prop)
	if prop.rider_of != 0:
		game.host_unload(prop)
	prop.restore([pos, Quaternion(Vector3.UP, yaw), false])


func parts(kind: String) -> Array:
	return (rig.parts as Array).filter(func(p: Node) -> bool: return p.kind == kind)


func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


# 台車を 3時の所に置き、結び直し、カメラを載せる（"set"）・貼る（"tape"）・無し（""）
func ready_cart(cam: String) -> void:
	rig.rows.clear()
	rig.holds.clear()
	rig._changed()
	game.bomb_kit.stock = game.bomb_kit.COIL_M
	if tape.is_taped(film):
		tape.host_peel(film.pid)
	place(film, C + Vector3(-9, 0.05, 9))
	place(cart, C + Vector3(ROPE + WIDE, 0.03, 0))
	await frames(20)
	line = rig.host_add_row([peg.pid, Vector3(0.05, 0.9, 0)], [cart.pid, SIDE], [])
	await frames(3)
	me.aim_yaw = PI * 0.5
	var deck := cart.global_position + Vector3(0, cart.deck_top, 0)
	if cam == "tape":
		var rim := deck + Vector3(0.12 - WIDE, 0, 0)          # くい側のふち。まん中に貼ると、荷台が画の下半分をふさぐ
		await _stick(rim + Vector3(0.7, 1.0, 0), rim)
	elif cam == "set":
		film.restore([deck + Vector3(0, 0.02, 0), Quaternion(Vector3.UP, PI * 0.5), false])
	me.global_position = C + Vector3(7, 0.05, 7)
	await frames(30)


func _stick(from: Vector3, to: Vector3) -> void:
	me.global_position = Vector3(to.x, 0.05, to.z + TAIL + 0.5)      # 台車の後ろから手を伸ばす（円の中心の方を見て貼る）
	me.velocity = Vector3.ZERO
	film.restore([from, Quaternion.IDENTITY, false])
	await frames(2)
	game.h_grab(film.pid)
	tape.h_tape(from, (to - from).normalized(), Vector3.LEFT)
	await frames(2)


# 役者：1人は、くいの横（まん中）に立たせる。ほかは、円の外へ。場面の歩きは止めておく
func cast_in_middle() -> void:
	for i in game.actors.size():
		var a: CharacterBody3D = game.actors[i]
		a.set_physics_process(false)
		a.velocity = Vector3.ZERO
		a.st = a.St.IDLE
		a.global_position = C + (Vector3(-0.5, 0.0, 0.35) if i == 0 else Vector3(-9.0, 0.0, -3.0 - float(i)))


# 押して、止まるまで測る
func measure(label: String, cam: String, push: Callable, limit: int = 1500) -> Dictionary:
	await ready_cart(cam)
	cast_in_middle()
	await frames(2)
	if OS.get_environment("ORBIT_RAW") != "":
		peg_at.set_physics_process(false)       # くいの仕組みの、台車への手入れを切る（素の物理と見比べる）
	var hub: Vector3 = peg_at.hub()
	var out := {"name": label, "cam": cam, "turn": 0.0, "near": INF, "far": 0.0, "tilt": 0.0, "hop": 0.0, "side": 0.0, "view": 0.0, "over": 0.0, "peak": 0.0, "bends": 0, "sec": 0.0}
	var y0: float = cart.global_position.y
	var last := flat(cart.global_position - hub)
	var lens0: float = film.global_position.distance_to(cart.global_position)
	if game.state == S.TAKE:
		game.take_t = 0.0
		game._auto_cut = -1.0
	await push.call()
	var still := 0
	var n := 0
	while n < limit and still < 20:
		await physics_frame
		n += 1
		var r := flat(cart.global_position - hub)
		out["turn"] += rad_to_deg(last.signed_angle_to(r, Vector3.UP))
		last = r
		var knot := flat(cart.global_transform * SIDE - hub)
		out["near"] = minf(out["near"], knot.length())
		out["far"] = maxf(out["far"], knot.length())
		out["tilt"] = maxf(out["tilt"], rad_to_deg(cart.global_basis.y.angle_to(Vector3.UP)))
		out["hop"] = maxf(out["hop"], cart.global_position.y - y0)
		out["side"] = maxf(out["side"], rad_to_deg(flat(-cart.global_basis.x).angle_to(-r)))
		if cam != "":
			out["view"] = maxf(out["view"], rad_to_deg(flat(film.shoot_dir()).angle_to(flat(hub - film.global_position))))
		var info: Dictionary = rig.works.infos.get(str(line), {})
		if not info.is_empty():
			out["over"] = maxf(out["over"], float(info["runs"][0]["path"]) - float(info["runs"][0]["len"]))
			out["bends"] = maxi(out["bends"], (info["runs"][0]["route"] as Array).size() - 2)
		var v := flat(cart.linear_velocity).length()
		out["peak"] = maxf(out["peak"], v)
		still = still + 1 if v < 0.05 and n > 90 else 0
		if absf(out["turn"]) > 1100.0:
			break
	out["sec"] = n / 60.0
	out["cut"] = not rig.rows.has(line) or bool(rig.rows[line]["cut"])
	match cam:
		"tape":
			out["held"] = "貼れたまま" if tape.is_taped(film) and int(tape.taped[film.pid][3]) == 0 else ("ゆるんだ" if tape.is_taped(film) else "落ちた")
		"set":
			out["held"] = "載ったまま" if absf(film.global_position.distance_to(cart.global_position) - lens0) < 0.12 else "ずれた・落ちた"
		_:
			out["held"] = "-"
	out["hurt"] = game.actors[0].st == game.actors[0].St.FLINCH
	if OS.get_environment("ORBIT_DEBUG") != "":
		for b: Node3D in cart.get_colliding_bodies():
			print("ORBIT_NOTE さわっている ", b.name, " ", b.get("kind"), " ", (b.global_position - C).snapped(Vector3.ONE * 0.1))
		print("ORBIT_NOTE テープ ", tape.taped, " 台車 ", cart.pid, " ", (cart.global_position - C).snapped(Vector3.ONE * 0.1), " カメラ ", film.pid, " ", (film.global_position - C).snapped(Vector3.ONE * 0.1))
		for p: Node3D in game.props.values():
			if not p.absent and p != cart and p.global_position.distance_to(C) < 5.0:
				print("ORBIT_NOTE 近くの物 ", p.kind, " ", (p.global_position - C).snapped(Vector3.ONE * 0.1))
	print("ORBIT_ROW %s | カメラ %s | 最高 %.1f m/秒 | 回った %.0f度 | %.1f秒 | 結び目まで %.2f〜%.2fm | 傾き %.1f度 | 浮き %.2fm | 横腹のずれ %.0f度 | 画の中心からのずれ %.0f度 | ロープの伸び %.3fm | 曲がり %d | %s%s" % [label, {"": "無し", "set": "載せる", "tape": "貼る"}[cam], out["peak"], absf(out["turn"]), out["sec"], out["near"], out["far"], out["tilt"], out["hop"], out["side"], out["view"], out["over"], out["bends"], out["held"], ("・ロープ切れ" if out["cut"] else "") + ("・役者が吹き飛ぶ" if out["hurt"] else "")])
	return out


# 円に乗ったか（固い目標）
func good(o: Dictionary, least: float) -> bool:
	return o["near"] > ROPE - 0.3 and o["far"] < ROPE + 0.3 and o["tilt"] < 5.0 and o["hop"] < 0.1 and o["side"] < 45.0 and o["over"] < 0.15 and o["bends"] == 0 and absf(o["turn"]) >= least and not o["cut"]


func shove(speed: float) -> void:
	cart.sleeping = false
	cart.apply_central_impulse(Vector3(0, 0, -speed * cart.mass))


# 台車の後ろに、びっくりパンチを並べて、同時に打つ（1つのボタンに2つつなげば、同時に鳴る）
func punch(count: int, gap: float) -> void:
	var fists: Array = parts("punch")
	for i in count:
		var fist: RigidBody3D = fists[i]
		place(fist, cart.global_position + Vector3(0.0 if count == 1 else -0.24 + 0.48 * float(i), 0.0, TAIL + fist.center.z + fist.half.z + gap), PI)
	await frames(20)
	for i in count:
		rig._cool.erase(fists[i].pid)
		rig.host_punch(fists[i])


func bomb(powder: float, far: float) -> void:
	var box: RigidBody3D = game.fx
	box.set_absent(false)
	place(box, cart.global_position + Vector3(0, 0, far))
	await frames(15)
	box.powder = powder
	game.host_burst(box)


func put_away() -> void:
	for i in 2:
		place(parts("punch")[i], C + Vector3(-9, 0.05, 6 + i))
	place(game.fx, C + Vector3(-9, 0.05, 3))


# 2本目のロープを台車の鼻先に結び、端をつかんで、円の外側を歩く
func lead(sec: float) -> void:
	var nose := cart.global_transform * Vector3(0, 0.24, -TAIL)
	var to := nose + Vector3(0.1, 0.0, -1.5)
	var id: int = rig.host_add_row([cart.pid, cart.to_local(nose)], [0, to], [])
	me.global_position = Vector3(to.x, 0.05, to.z - 0.3)
	me.velocity = Vector3.ZERO
	await frames(4)
	hands.h_hold.rpc_id(1, str(id), float(rig.rows[id]["len"]))
	await frames(2)
	if not hands.holding(1):
		print("ORBIT_NOTE ロープをつかめていない")
	walk_round(sec, func(): hands.h_drop.rpc_id(1))


# 台車を後ろから持って、押して歩く
func carry(sec: float) -> void:
	me.global_position = cart.global_position + Vector3(0, 0.02, TAIL + 1.1)
	me.velocity = Vector3.ZERO
	me.aim_yaw = 0.0
	await frames(4)
	game.act_grab(cart.pid, Vector3(0, 0.3, TAIL - 0.1))
	await frames(4)
	if int(me.held) != cart.pid:
		print("ORBIT_NOTE 台車を持てていない")
	walk_round(sec, func(): game.act_release())


func walk_round(sec: float, done: Callable) -> void:
	game.input_locked = false
	Input.action_press("move_forward")
	var hub: Vector3 = peg_at.hub()
	for i in int(sec * 60.0):
		await physics_frame
		var r := flat(me.global_position - hub)
		var ahead := hub + r.normalized().rotated(Vector3.UP, 0.45) * 3.2
		var way := flat(ahead - me.global_position)
		me.aim_yaw = atan2(-way.x, -way.z)
	Input.action_release("move_forward")
	game.input_locked = true
	done.call()


func wanted(label: String) -> bool:
	return only == "" or label.contains(only)


func run() -> void:
	if OS.has_environment("ORBIT_ROPE"):
		ROPE = float(OS.get_environment("ORBIT_ROPE"))
	full = OS.get_environment("ORBIT_ALL") != ""
	only = OS.get_environment("ORBIT_ONLY")
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.input_locked = true
	while not game.startup_complete:
		await process_frame
	await frames(10)
	flow = game.production
	rig = game.hooks.feature("contraptions")
	tape = game.hooks.feature("tape_cam")
	hands = game.hooks.feature("rope_hands")
	peg_at = game.hooks.feature("orbit_peg")
	S = game.S
	me = game.local_player()
	check(peg_at != null and peg_at.peg != null, "くいの仕組みが入っている")
	if failed:
		quit(1)
		return
	peg = peg_at.peg
	check(not peg.absent and not peg_at.driven and flow._home_layout.has(peg.pid), "会社の庭に、寝かせてある")
	var job := -1
	for i in flow.JOBS.size():
		if str(flow.JOBS[i]["title"]) == (OS.get_environment("ORBIT_JOB") if OS.has_environment("ORBIT_JOB") else "弾をよける男"):
			job = i
	flow.day = 2
	game.h_accept_job(job)
	await frames(20)
	# 手に持った物は、現場へ付いてくる
	me.position = peg.global_position + Vector3(1.0, 0.1, 0)
	await frames(3)
	game.h_grab(peg.pid)
	await frames(2)
	game.input_locked = false
	var yard: bool = peg_at._mine(me)
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	check(yard and me.held == peg.pid and not peg_at._mine(me), "軽トラのそばの F は、くいを打たず、荷台に積む方へ回る")
	game.input_locked = true
	game.h_depart()
	await frames(490)
	check(flow.phase == 4 and game.state == S.PREP and not peg.absent and peg.global_position.distance_to(game.SPAWN) < 4.0, "くいを手に持って、現場へ来た")
	C = flow.site_center()
	film = game.film
	cart = game.stage.spawn("dolly", C + Vector3(5, 0.05, 0), 0.0)
	WIDE = cart.half.x
	TAIL = cart.half.z
	for c: CollisionShape3D in cart.find_children("*", "CollisionShape3D", false, false):
		if c.shape is BoxShape3D:
			WIDE = (c.shape as BoxShape3D).size.x * 0.5
			TAIL = (c.shape as BoxShape3D).size.z * 0.5
	SIDE = Vector3(-WIDE, 0.55, 0)          # 荷台のふちの高さ（低い所に結ぶと、結び目が車輪に巻いて見える）
	print("ORBIT_NOTE 台車 横 %.2f 後ろ %.2f 重さ %.0f 荷台の高さ %.2f" % [WIDE, TAIL, cart.mass, cart.deck_top])
	if OS.get_environment("ORBIT_DEBUG") != "":
		scan()
	await part_a()
	# 本番中に測る（爆弾の力と、テープのはがれは、本番でしか働かない）
	if only == "" or only != "無し":
		game.h_take()
		for i in 400:
			if game.state == S.TAKE:
				break
			await physics_frame
		check(game.state == S.TAKE, "本番が始まった")
		await part_b()
	if only == "":
		await part_c()
	print("ORBIT_PEG_TEST_FAIL" if failed else "ORBIT_PEG_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)


# まわりの空き（壁までの距離。24方向）
func scan() -> void:
	for z: float in [-6.0, -3.0, 0.0, 3.0, 6.0, 9.0, 12.0]:
		var row := ""
		for k in 24:
			var far := 15.0
			for high: float in [0.3, 1.2]:
				var from := C + Vector3(0, high, z)
				var hit: Dictionary = (game as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 24.0) * 15.0, 1))
				if not hit.is_empty():
					far = minf(far, from.distance_to(hit["position"]))
			row += " %.1f" % far
		print("ORBIT_NOTE 現場 ", flow.site_index(), " z ", z, " 空き", row)


func part_a() -> void:
	me.global_position = C + Vector3(0.9, 0.05, 0)
	peg.global_position = C + Vector3(0, 0.9, 0)
	await frames(3)
	peg_at.h_peg.rpc_id(1)
	await frames(3)
	check(peg_at.driven and peg.holder == 0 and me.held == 0 and peg.fixed and peg.immovable, "F で打ち込むと、手を離れて動かなくなる")
	await frames(75)
	# 試すあいだは、まん中に打ち直す
	if peg_at.driven:
		peg.global_position = Vector3(C.x, peg.global_position.y, C.z)
	await frames(3)
	var top: float = peg.global_position.y + 0.95 - C.y
	check(absf(top - 0.75) < 0.03 and peg.global_basis.y.angle_to(Vector3.UP) < 0.01 and peg.visual.position.length() < 0.001 and peg.visual.scale.is_equal_approx(Vector3.ONE), "まっすぐ立ち、地面から 0.75m 出る（%.2f）" % top)
	var stood := peg.global_transform
	game.h_grab(peg.pid)
	peg.apply_central_impulse(Vector3(80, 0, 0))
	await frames(10)
	check(me.held == 0 and peg.global_transform.is_equal_approx(stood), "打ったくいは、つかんでも押しても動かない")
	# 人の手の道すじ：束を持って、台車の横腹 → くい の順に、見て F
	await ready_cart("")
	rig.rows.clear()
	rig._changed()
	game.bomb_kit.stock = game.bomb_kit.COIL_M
	me.global_position = C + Vector3(1.3, 0.05, 1.5)
	await frames(2)
	place(game.bomb_kit.coil, me.global_position + Vector3(0, 0.8, 0.4))
	game.h_grab(game.bomb_kit.coil.pid)
	await frames(2)
	for to: Vector3 in [cart.global_transform * SIDE, peg.global_transform * Vector3(0, 0.6, 0)]:
		me.cam.global_position = me.global_position + Vector3.UP * 1.5
		me.cam.look_at(to, Vector3.UP)
		var act: Dictionary = rig.f_action(me)
		check(str(act.get("do", "")) == "tie" and rig.hook_f(me), "束を持って見れば、F で結べる（%s）" % str(act.get("name", act.get("pid", "?"))))
		await frames(2)
	line = int(rig.rows.keys()[0]) if not rig.rows.is_empty() else 0
	game.host_release(game.bomb_kit.coil)
	place(game.bomb_kit.coil, C + Vector3(-9, 0.05, 1))
	await frames(5)
	if line == 0:
		return
	var row: Dictionary = rig.rows[line]
	check(rig._end_at(row["b"]).distance_to(peg_at.hub()) < 0.02 and absf(float(row["len"]) - ROPE) < 0.15, "後から結んだ端も、回る輪に掛かる（長さ %.2fm）" % float(row["len"]))
	check(absf(rig._in_use() + game.bomb_kit.stock - game.bomb_kit.COIL_M) < 0.05, "束の長さが、ずれない（使用 %.2f＋残り %.2f）" % [rig._in_use(), game.bomb_kit.stock])
	await bare_f()
	await trial_run()
	await ready_cart("")
	row = rig.rows[line]
	check(rig._end_at(row["a"]).distance_to(peg_at.hub()) < 0.02 and absf(float(row["len"]) - ROPE) < 0.06, "結び目は、回る輪に掛かる（長さ %.2fm）" % float(row["len"]))
	check(absf(rig._in_use() + game.bomb_kit.stock - game.bomb_kit.COIL_M) < 0.05, "束の長さが、ずれない（使用 %.2f＋残り %.2f）" % [rig._in_use(), game.bomb_kit.stock])


func part_b() -> void:
	var best := 0.0
	for speed: float in [3.0, 5.0, 7.0]:
		for cam: String in (["tape", "set"] if full else ["tape" if speed != 5.0 else "set"]):
			var label := "押す %d m/秒" % int(speed)
			if not wanted(label):
				continue
			var o: Dictionary = await measure(label, cam, shove.bind(speed))
			check(good(o, 20.0 * speed), "%s（%s）：円に沿って回り、倒れない" % [label, cam])
			best = maxf(best, absf(o["turn"]))
	for row: Array in ([[1, 0.15], [1, 0.4], [1, 0.7], [2, 0.15], [2, 0.4]] if full else [[2, 0.15]]):
		for cam: String in (["tape", "set"] if full and row[1] < 0.2 else ["tape"]):
			var label := "パンチ%dつ 間%.2fm" % row
			if not wanted(label):
				continue
			var o: Dictionary = await measure(label, cam, punch.bind(row[0], row[1]))
			put_away()
			if row[0] == 2 and cam == "tape" and row[1] < 0.2:
				# 1周すると、自分を押したパンチに、戻ってきてぶつかる（そこで止まる）
				check(good(o, 300.0) and o["held"] != "落ちた", "%s（%s）：1発で1周前後まわる" % [label, cam])
				best = maxf(best, absf(o["turn"]))
	put_away()
	for row: Array in ([[0.1, 1.9], [0.35, 1.9], [0.35, 2.5], [0.35, 3.8], [0.6, 2.5], [0.6, 3.8], [1.0, 2.5], [1.0, 3.8], [1.0, 5.0]] if full else [[1.0, 3.8]]):
		for cam: String in (["tape", "set"] if full and row[1] == 3.8 else ["tape"]):
			var label := "爆弾 火薬 %.2f 距離 %.1fm" % row
			if not wanted(label):
				continue
			var o: Dictionary = await measure(label, cam, bomb.bind(row[0], row[1]))
			if row == [1.0, 3.8] and cam == "tape":
				check(good(o, 330.0) and o["held"] == "貼れたまま", "%s（%s）：1発で1周まわり、カメラも落ちない" % [label, cam])
				best = maxf(best, absf(o["turn"]))
			check(peg_at.driven and peg.global_position.distance_to(C) < 0.4, "爆発でも、くいは抜けない")
	put_away()
	if wanted("ロープを引いて歩く"):
		var o: Dictionary = await measure("ロープを引いて歩く", "tape", lead.bind(12.0 if full else 6.0), 900 if full else 420)
		check(o["near"] > ROPE - 0.5 and o["far"] < ROPE + 0.3 and o["tilt"] < 5.0 and absf(o["turn"]) > 90.0, "人がロープで引いて歩いても、円になる")
	if wanted("台車を持って歩く"):
		var o: Dictionary = await measure("台車を持って歩く", "tape", carry.bind(12.0 if full else 6.0), 900 if full else 420)
		check(o["far"] < ROPE + 0.3 and absf(o["turn"]) > 90.0, "台車を持って歩いても、ロープより外へ出ない")
	if only == "":
		check(best >= 330.0, "1発で1周前後まで回れる押し方がある（%.0f度）" % best)


# たるんでいる間は、ふつうに、まっすぐ走る（見えないレールで曲げていない）。張った所から、曲がり始める
func slack_run(at: Vector3, way: Vector3, label: String) -> void:
	await ready_cart("")
	place(cart, C + at)
	await frames(20)
	var hub: Vector3 = peg_at.hub()
	var p0 := cart.global_position
	var yaw0 := cart.global_basis.get_euler().y
	cart.sleeping = false
	cart.apply_central_impulse(way * 5.0 * cart.mass)
	var off := 0.0
	var spun := 0.0
	var slow := INF
	var bent := 0.0
	var gone := 0.0
	for i in 300:
		await physics_frame
		var far := flat(cart.global_transform * SIDE - hub).length()
		if far < ROPE - 0.1 and bent == 0.0:
			var d := flat(cart.global_position - p0)
			gone = d.length()
			off = maxf(off, absf(d.cross(way).y))
			spun = maxf(spun, absf(rad_to_deg(angle_difference(yaw0, cart.global_basis.get_euler().y))))
			if i > 8:
				slow = minf(slow, flat(cart.linear_velocity).length())
		else:
			bent = maxf(bent, rad_to_deg(flat(cart.linear_velocity).angle_to(way)) if flat(cart.linear_velocity).length() > 0.3 else 0.0)
	print("ORBIT_NOTE たるみ（%s）：たるんだまま %.2fm・横ずれ %.3fm・首振り %.1f度・いちばん遅い所 %.2f m/秒／張ってから曲がった %.0f度" % [label, gone, off, spun, slow, bent])
	check(gone > 0.5 and off < 0.05 and spun < 3.0 and slow > 3.5, "たるんでいる間は、まっすぐ走る（%s）" % label)
	if absf(way.x) < 0.5:
		check(bent > 20.0, "張った所から、曲がる（%s）" % label)


# スロー光線を当てた所だけ、ゆっくり回る。輪からは外れない
func slow_run() -> void:
	var slow: Node = game.hooks.feature("slow_ray")
	if slow == null or slow.ray == null:
		return
	await ready_cart("tape")
	cast_in_middle()
	place(slow.ray, C + Vector3(-9, 0.05, -1))
	slow.ray.set_absent(false)
	var hub: Vector3 = peg_at.hub()
	slow.beam_override = [C + Vector3(0, 1.2, -9.0), Vector3(0, -0.1, 1).normalized()]
	if not slow.on:
		game.host_ev("slow_on", [true])
	await shove(7.0)
	var low := INF
	var high := 0.0
	var near := INF
	var far := 0.0
	var last := flat(cart.global_position - hub)
	var turn := 0.0
	for i in 900:
		await physics_frame
		var r := flat(cart.global_position - hub)
		turn += rad_to_deg(last.signed_angle_to(r, Vector3.UP))
		last = r
		var knot := flat(cart.global_transform * SIDE - hub).length()
		near = minf(near, knot)
		far = maxf(far, knot)
		var v := flat(cart.linear_velocity).length()
		if cart.pid in slow.props_in:
			low = minf(low, v)
		elif low < INF:
			high = maxf(high, v)
		if v < 0.05 and i > 90:
			break
	game.host_ev("slow_on", [false])
	slow.beam_override = []
	print("ORBIT_NOTE スロー光線：光の中 %.1f m/秒 → 出てから %.1f m/秒・回った %.0f度・結び目まで %.2f〜%.2fm・カメラ %s" % [low, high, absf(turn), near, far, "貼れたまま" if tape.is_taped(film) else "落ちた"])
	check(low < 3.0 and high > low * 2.0 and near > ROPE - 0.3 and far < ROPE + 0.3, "スロー光線の中だけゆっくり回り、出るとまた速くなる")


# 準備中の試し運転（ワゴンのスイッチ）：回った台車が、巻き戻しで、もとの所へ戻る
func trial_run() -> void:
	var rr: Node = game.hooks.feature("rig_run")
	var wagon: Node = game.hooks.feature("rig_wagon")
	if rr == null or wagon == null:
		return
	await ready_cart("tape")
	cast_in_middle()
	var fist: RigidBody3D = parts("punch")[0]
	place(fist, cart.global_position + Vector3(0, 0, TAIL + fist.center.z + fist.half.z + 0.2), PI)
	await frames(40)
	var was := cart.global_transform
	rig._cool.erase(fist.pid)
	rig.host_punch(fist)
	await frames(200)
	var gone := cart.global_position.distance_to(was.origin)
	rr.host_rewind()
	for i in 400:
		await physics_frame
		if not rr.rewinding():
			break
	await frames(20)
	check(gone > 2.0 and cart.global_position.distance_to(was.origin) < 0.1 and cart.global_basis.get_rotation_quaternion().angle_to(was.basis.get_rotation_quaternion()) < 0.05 and peg_at.driven and rig.rows.has(line), "試し運転でも回り、巻き戻すと、もとの所へ戻る（%.1fm → ずれ %.2fm）" % [gone, cart.global_position.distance_to(was.origin)])
	put_away()


# 手ぶらの F：頭を見れば抜ける。ロープを結んだ輪を見ると、ロープに火が付く（抜くのとは、見る所が違う）
func bare_f() -> void:
	await ready_cart("")
	me.global_position = C + Vector3(-1.2, 0.05, 0.9)
	await frames(3)
	var eye: Vector3 = me.global_position + Vector3.UP * 1.5
	me.cam.global_position = eye
	me.cam.look_at(peg.global_transform * Vector3(0, 0.92, 0), Vector3.UP)
	me._find_target()
	var act: Dictionary = rig.f_action(me)
	check(act.is_empty() and peg_at._mine(me), "くいの頭を見て F は「抜く」（ロープの操作に取られない）")
	me.cam.look_at(peg_at.hub() + Vector3(0.25, 0, 0), Vector3.UP)
	me._find_target()
	act = rig.f_action(me)
	print("ORBIT_NOTE 結び目のそばのロープを見て F ＝ ", act.get("do", "なし"))
	me.cam.global_position = eye
	me.cam.look_at(peg.global_transform * Vector3(0, 0.92, 0), Vector3.UP)
	me._find_target()
	game.input_locked = false
	var took: bool = peg_at.hook_f(me)
	game.input_locked = true
	await frames(5)
	check(took and not peg_at.driven, "ロープを結んだままでも、抜ける")
	peg_at.host_drive(Vector3(C.x, 0.5, C.z))
	await frames(75)


func part_c() -> void:
	await slack_run(Vector3(1.3 + WIDE, 0.03, 0), Vector3(0, 0, -1), "横へ")
	await slack_run(Vector3(0.8 + WIDE, 0.03, 0), Vector3(1, 0, 0), "外へ")
	await slow_run()
	# ロープが切れたら、まっすぐ飛び出して、ふつうの台車に戻る
	await ready_cart("")
	await shove(5.0)
	await frames(30)
	check(peg_at._carts.has(cart.pid) and cart.linear_damp < 0.1, "つながって走る間は、車輪が回る")
	rig.host_snap(line, 1.0)
	await frames(10)
	check(not peg_at._carts.has(cart.pid) and is_equal_approx(cart.linear_damp, 1.5) and is_equal_approx(cart.angular_damp, 4.0), "ロープが切れたら、ふつうの台車に戻る")
	# 撮り直し：本番の前（打ってあった）に戻る
	peg_at.host_pull()
	await frames(20)
	check(not peg_at.driven and not peg.fixed and not peg.immovable, "もう一度 F で抜ける")
	peg_at.host_drive(C + Vector3(2, 0.5, 2))
	await frames(5)
	check(game._rec_events.any(func(e: Array) -> bool: return e[1] == "peg_set"), "本番中の打つ・抜くは、録画に残る")
	game._cut()
	await frames(20)
	check(peg_at.driven and game.state == S.RESULT, "カットの後も、打ったまま")
	game.h_retake()
	await frames(20)
	check(game.state == S.PREP and peg_at.driven and peg.immovable and peg.fixed and flat(peg.global_position - C).length() < 0.05, "撮り直すと、テイクを始める前の所に、打ってある（%s）" % str((peg.global_position - C).snapped(Vector3.ONE * 0.01)))
	flow.phase = 5
	flow.return_office()
	await frames(30)
	check(not peg_at.driven and not peg.immovable and not peg.fixed and peg.global_position.distance_to(peg_at.HOME_AT) < 0.6, "帰社したら、抜けて、会社の庭に戻る（%s）" % str(peg.global_position.snapped(Vector3.ONE * 0.1)))
