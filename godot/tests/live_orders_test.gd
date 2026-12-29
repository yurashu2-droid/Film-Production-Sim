extends SceneTree
# 依頼主の立ち会い（features/live_orders.gd）：本番中に来て、その場で注文を叫ぶ。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/live_orders_test.gd
# 来る → カメラのうしろに立つ → できる事だけを言う → 応える（10種類を1つずつ）→ 続けると高くなる → 放っておくと「次」 → ギャラ → 帰る。
# カット割りの依頼では、注文が残っている間、自動のカットを待つ。講師のいる最初の一本には来ない。
var game: Node
var flow: Node
var orders: Node
var beats: Node
var me: Node3D
var film: Node3D
var S: Dictionary
var failed := false


func _initialize() -> void:
	create_timer(200).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("LIVE_ORDERS_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func until(test: Callable, count: int) -> bool:
	for i in count:
		if test.call():
			return true
		await physics_frame
	return false


func aim(point: Vector3, fov: float) -> void:
	var d: Vector3 = film.global_basis.inverse() * (point - (film.global_position + Vector3(0, film.HEAD_Y, 0)))
	film.cam_yaw = atan2(-d.x, -d.z)
	film.cam_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	film.fov = fov


func first(kind: String) -> Node3D:
	return game.props.values().filter(func(p: Node3D) -> bool: return p.kind == kind)[0]


func go(job: int) -> void:
	game.h_accept_job(job)
	await frames(20)
	game.h_open_order()
	game.h_order_confirm()
	await frames(10)
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await until(func() -> bool: return flow.phase == 4, 900)
	await frames(30)


# その注文だけを言わせて、応えてみる
func one(id: String, act: Callable, limit := 240, tag := "") -> void:
	orders.asks.clear()
	orders._recent = []
	var f: Dictionary = game.judge.frame
	check(orders.can(id, f, tag), "「%s」は、いまできる" % id)
	orders._ask({"id": id, "tag": tag})
	orders._next_in = 999.0
	await frames(20)
	check(orders.asks.size() == 1, "　何もしなければ、応えた事にならない（%s）" % id)
	var n: int = orders.done.size()
	for i in limit:
		if orders.done.size() > n:
			break
		await act.call(i)
		await physics_frame
	check(orders.done.size() == n + 1 and str(orders.done[-1][1]) == id, "　応えた（%s）" % id)
	orders._next_in = 999.0


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(20)
	S = game.S
	flow = game.production
	beats = game.beats
	orders = game.hooks.feature("live_orders")
	me = game.local_player()
	check(not orders._may_come(), "依頼が無い間は来ない")
	flow.chosen_job = flow.debut_job()
	orders.force = true
	check(not orders._may_come(), "最初の一本（講師の回）には来ない")
	await go(5)
	check(flow.phase == 4, "現場に着いた")
	film = game.program_camera()
	film.restore([Vector3(0, 0, 6), Quaternion.IDENTITY, false])
	me.global_position = Vector3(0.4, 0.1, -1.0)
	game.hooks.feature("stand_ins").h_cast_actor("player", me.peer_id, 0)
	aim(Vector3(0, 0.9, -1.0), 56.0)
	var fridge := first("scrap_fridge")
	fridge.restore([Vector3(3.0, 0, 0.0), Quaternion.IDENTITY, false])
	flow.casting[fridge.pid] = "monster"
	var fan := first("scrap_fan")
	fan.set_absent(false)
	fan.restore([Vector3(-3.6, 0, -1.0), Quaternion(Vector3.UP, PI * 0.5), false])
	await frames(40)
	game.h_take()
	check(await until(func() -> bool: return orders.guest != null, 200), "秒読みの間に来る")
	check(await until(func() -> bool: return game.state == S.TAKE, 400), "本番が始まった")
	await frames(90)
	check(not film.view_cam.is_position_in_frustum(orders.guest.global_position + Vector3.UP), "カメラのうしろに立つ（%s）" % orders.guest.global_position)
	check(orders.guest.global_position.distance_to(film.global_position) < 3.2, "カメラのそばに立つ")
	check(orders.asks.is_empty(), "場面が始まるまでは、何も言わない")
	# 裏方の人が同じ所に居続けたら、場所をゆずる（目の前でメガホンを構えられると、画面がふさがる）
	var role: Node3D = game.actors[0].stand_in
	var was: Vector3 = me.global_position
	var there: Vector3 = orders.guest.global_position
	game.actors[0].stand_in = null
	me.global_position = there + Vector3(0.2, 0.1, 0.1)
	await frames(200)
	var gap := Vector2(orders.guest.global_position.x - me.global_position.x, orders.guest.global_position.z - me.global_position.z).length()
	check(gap >= orders.ELBOW, "裏方の人が来たら、場所をゆずる（%.1fm 離れた）" % gap)
	check(orders.guest.global_position.distance_to(film.global_position) < 3.4 and not film.view_cam.is_position_in_frustum(orders.guest.global_position + Vector3.UP), "ゆずった先も、カメラのうしろ")
	me.global_position = was
	there = orders.guest.global_position
	await frames(120)
	check(orders.guest.global_position.distance_to(there) < 0.3, "人がいなくなっても、行ったり来たりしない")
	game.actors[0].stand_in = role
	beats.host_step(1, 1) if beats.may_direct(1) else beats._enter(0, false)
	check(await until(func() -> bool: return not orders.asks.is_empty(), 200), "場面が始まると、注文が来る（%s）" % [orders.asks.map(func(a: Dictionary) -> String: return a["id"])])
	await frames(120)
	check(orders.asks.size() <= orders._many(), "いっぺんに残るのは %d つまで" % orders._many())
	check(game.hooks.feature("live_orders")._slips.size() == orders.asks.size(), "紙の数がそろっている")

	# ---- 1つずつ
	orders.done = []
	orders.streak = 0
	var mid := Vector3(0.4, 0.05, -1.0)
	await one("shake", func(i: int) -> void:
		film.cam_yaw += 0.05 if (i / 9) % 2 == 0 else -0.05)
	aim(Vector3(0, 0.9, -1.0), 56.0)
	await frames(40)
	await one("close", func(_i: int) -> void: film.fov = maxf(film.fov - 1.0, 18.0))
	aim(Vector3(0, 0.9, -1.0), 56.0)
	await frames(60)
	var rig: Node = game.hooks.feature("contraptions")
	await one("wind", func(i: int) -> void:
		if i == 0: rig.host_fan(fan, -1.0))
	rig.fans.clear()
	await one("move", func(i: int) -> void:
		fridge.restore([Vector3(3.0 + 0.12 * sin(i * 0.5), 0, 0.0), Quaternion.IDENTITY, false]))
	var box: Node3D = first("carton")
	await one("throw", func(i: int) -> void:
		if i % 60 == 0:
			box.restore([Vector3(-1.5, 1.2, -1.6), Quaternion.IDENTITY, false])
			await physics_frame
			box.linear_velocity = Vector3(5, 3, 0))
	await one("run", func(i: int) -> void:
		me.global_position = mid + Vector3(sin(i * 0.05) * 1.6, 0, 0)
		me.velocity = Vector3(4, 0, 0))
	me.global_position = mid
	me.velocity = Vector3.ZERO
	await frames(20)
	await one("jump", func(i: int) -> void:
		if i % 60 == 0: me.velocity.y = 5.8)
	await frames(40)
	await one("scared", func(_i: int) -> void: me.vis.set_face("shock"))
	me.vis.set_face("neutral")
	var pie: Node3D = first("scrap_banana_peel")
	pie.set_absent(false)
	pie.restore([Vector3(0, 0, 12.0), Quaternion.IDENTITY, false])
	await frames(10)
	await one("like", func(i: int) -> void:
		if i == 5: pie.restore([Vector3(-0.8, 0.3, 0.5), Quaternion.IDENTITY, false]), 240, "ばっちい")
	var smoke: Node = game.hooks.feature("smoke_flare")
	var flare: Node3D = smoke.flares[0]
	flare.restore([Vector3(-1.0, 0.05, -2.0), Quaternion.IDENTITY, false])
	await frames(10)
	await one("smoke", func(i: int) -> void:
		if i == 0: smoke.host_light(flare, true), 500)
	smoke.host_light(flare, false)
	check(not orders.can("freeze", game.judge.frame), "止まっている人に「止まれ」とは言わない")
	for i in 40:                                    # 走っている所へ「止まれ」
		me.global_position = mid + Vector3(sin(i * 0.05) * 1.6, 0, 0)
		await physics_frame
	await one("freeze", func(_i: int) -> void: me.velocity = Vector3.ZERO)
	me.global_position = mid
	await frames(30)
	var away: Vector3 = film.global_position - mid
	await one("round", func(i: int) -> void:
		film.global_position = mid + away.rotated(Vector3.UP, 0.012 * i)
		var to: Vector3 = mid - film.global_position
		film.global_rotation = Vector3.ZERO
		film.cam_yaw = atan2(-to.x, -to.z))
	check(orders.done.size() == 12, "12種類、ぜんぶ応えられる")
	check(str(orders._pick(game.judge.frame).get("id", "")) == "round" and orders._words({"id": "round", "tag": "", "more": orders._once_more({"id": "round"})}, false).begins_with("もう1周"), "回したら、続けて「もう1周」")
	# 「もう1周」は、言われてから回した分だけ。言われた時の回転の残りでは、応えた事にしない
	var spin := func(ask: Dictionary, paces: Array) -> bool:
		var turn := 0.0
		for v: float in paces:
			turn += v
			film.global_position = mid + away.rotated(Vector3.UP, turn)
			if orders._met(ask, game.judge.frame, 1.0 / 60.0):
				return true
		return false
	var fading: Array = range(300).map(func(i: int) -> float: return 0.06 * pow(0.985, i))
	var pushed: Array = range(300).map(func(_i: int) -> float: return 0.05)
	var more := {"id": "round", "acc": 0.0, "more": true}
	check(not spin.call(more, fading.slice(0, 200)) and absf(float(more["acc"])) < 1.0, "「もう1周」は、残りの回転では数えない（%.2f）" % absf(float(more["acc"])))
	check(spin.call(more, pushed), "回し直せば、応えたことになる")
	check(spin.call({"id": "round", "acc": 0.0, "more": false}, fading), "はじめの「まわって」は、回っている最中でも数える")
	film.global_position = mid + away
	orders.done.append((orders.done[-1] as Array).duplicate())
	check(range(20).all(func(_i: int) -> bool: return str(orders._pick(game.judge.frame).get("id", "")) != "round"), "「もう1周」は、1回の本番に1度だけ")
	orders.done.pop_back()
	var coins: Array = orders.done.map(func(r: Array) -> int: return int(r[2]))
	check(coins[0] == orders.COINS and coins[1] == orders.COINS + orders.COIN_STEP and coins.max() == orders.COIN_TOP, "続けるほど高く、上限がある %s" % str(coins))

	# ---- 放っておく
	orders._ask({"id": "shake"})
	orders._next_in = 999.0
	await frames(int(orders.AGAIN * 60.0) + 10)
	check(orders.asks.size() == 1 and bool(orders.asks[0]["again"]), "待たされると、もう一度言う")
	await frames(int((orders.WINDOW - orders.AGAIN) * 60.0) + 10)
	check(orders.asks.is_empty() and orders.streak == 0, "あきらめる（続きは切れる）")
	check(orders.done.size() == 12, "応えた分は、減らない")
	check(orders.guest != null, "まだいる")
	game._cut()
	await frames(10)
	var lines: Array = orders.hook_fee_lines(0)
	check(lines.size() == 1 and int(lines[0][1]) == coins.reduce(func(a: int, b: int) -> int: return a + b, 0), "ギャラに載る %s" % str(lines))
	check(orders.hook_premiere_cues(0).size() == 1, "試写会で、ひとこと言う")
	check(await until(func() -> bool: return orders.guest == null, 400), "撮り終わると、帰る")
	check(orders._slips.is_empty(), "紙は残らない")

	# ---- カット割り：注文が残っている間は、カットを待つ
	game.h_retake()
	await until(func() -> bool: return game.state == S.PREP, 200)
	beats._hold_in = 0.3
	orders.asks = [{"id": "shake", "tag": "", "t": 0.0, "acc": 0.0, "again": false}]
	check(beats._asked(), "注文が残っている")
	orders.asks = []
	check(not beats._asked(), "無くなれば、待たない")
	beats._hold_in = -1.0
	print("LIVE_ORDERS_", "FAIL" if failed else "OK")
	quit(1 if failed else 0)
