extends SceneTree
# 仕掛けワゴン（scripts/features/rig_wagon.gd）と、試し運転・連鎖（scripts/features/rig_run.gd）を確かめる。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/rig_run_test.gd
# A：ワゴンに部品が掛かっている。取って離れると外れ、そばで手を離すと戻る。
# B：スイッチを下ろすと、パンチ → 重り → ボタン → トーチ → ロープが焼き切れる → 重り → ボタン → パンチ、と続く。電球の数＝段の数。
# C：スイッチを上げると、動いた物が元の場所へ戻る。人が置き直した物は、戻らない。
# D：試し運転のまま本番を始めても、始まる前に戻る。カチンコで、同じ仕掛けがもう一度動く。段の数が控えに残り、ギャラと注文に乗る。
# E：撮り直しでも戻る。出発すると、置きっぱなしの部品はワゴンに掛かって付いてくる。
var game: Node
var rig: Node
var w: Node
var rr: Node
var failed := false


func _initialize() -> void:
	create_timer(240).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("RIGRUN_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func part(kind: String, n: int) -> RigidBody3D:
	for p: RigidBody3D in rig.parts:
		if p.kind == kind:
			if n == 0:
				return p
			n -= 1
	return null


func put(p: RigidBody3D, at: Vector3, yaw: float = 0.0) -> void:
	p.restore([at, Quaternion(Vector3.UP, yaw), false])


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(20)
	var flow: Node = game.production
	rig = game.hooks.feature("contraptions")
	w = game.hooks.feature("rig_wagon")
	rr = game.hooks.feature("rig_run")
	var me: Node3D = game.local_player()
	var home: Array = flow.gear_home("rig_wagon", 0)
	check((home[0] as Vector3).distance_to(w.HOME_AT) < 0.01 and is_equal_approx(home[1], w.HOME_YAW), "ワゴンの置き場所は、機材の表と同じ")
	check(w.slots.size() == rig.KIT.size(), "部品は全部、ワゴンに掛かっている（%d / %d）" % [w.slots.size(), rig.KIT.size()])

	# ---- A：取る・戻す ----
	var bell := part("buzzer", 0)
	me.global_position = w.wagon.global_transform * Vector3(0, 0.1, 1.4)
	await frames(3)
	game.h_grab.rpc_id(1, bell.pid)
	await frames(6)
	check(bell.holder == me.peer_id and not w.in_slot(bell.pid), "取ると、影絵から外れる")
	game.h_release.rpc_id(1)
	await frames(6)
	check(bell.holder == 0 and w.in_slot(bell.pid), "ワゴンのそばで手を離すと、影絵へ戻る")
	# ワゴンの裏から取って下がる：となりの部品に引っかからずに、手に付いてくる
	var clock := part("timer", 0)
	var back: Vector3 = -(w.wagon.global_basis.z as Vector3)
	me.global_position = w.wagon.global_transform * Vector3(0.4, 0.1, -1.4)
	me.aim_yaw = atan2(back.x, back.z)
	me.aim_pitch = -0.35
	await frames(4)
	var away := func() -> float: return Vector2(clock.global_position.x - w.wagon.global_position.x, clock.global_position.z - w.wagon.global_position.z).length()
	game.h_grab.rpc_id(1, clock.pid)
	await frames(4)
	for i in 90:
		me.global_position += back * 0.03
		await physics_frame
	check(clock.holder == me.peer_id and away.call() > 1.0, "ワゴンの裏から取っても、手に付いてくる（ワゴンから %.2f m）" % away.call())
	check(not w._leaving.has(clock.pid) and not (part("igniter", 0) in clock.get_collision_exceptions()), "離れたら、ほかの部品と、またぶつかる")
	game.h_release.rpc_id(1)
	await frames(4)
	w.host_dock(clock)
	await frames(4)
	put(w.wagon, w.HOME_AT + Vector3(1.0, 0, 1.5), 0.5)
	await frames(4)
	check(bell.global_position.distance_to(w.wagon.global_transform * (w.slot_at(w.slots[bell.pid]).origin as Vector3)) < 0.02, "ワゴンを動かすと、部品も付いてくる")

	# ---- 出発：置きっぱなしの部品が、付いてくる ----
	game.h_accept_job(0)
	await frames(30)
	put(part("timer", 0), Vector3(66, 0.1, 8), 0.0)
	await frames(5)
	check(not w.in_slot(part("timer", 0).pid), "時計を、よそに置いた")
	me.global_position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await frames(550)
	check(flow.phase == 4 and flow.at_site(w.wagon) and w.slots.size() == rig.KIT.size(), "現場に着くと、ワゴンに部品が全部掛かっている")

	# ---- B：組む ----
	var O := Vector3(5.0, 0.0, -6.5)          # 倉庫の空いている所
	for p: RigidBody3D in game.props.values():
		if p != w.wagon and not w.in_slot(p.pid) and p.kind not in ["truck", "mark"] and not p.absent and absf(p.global_position.z - O.z) < 1.6 and p.global_position.x > O.x - 2.0 and p.global_position.x < O.x + 11.0:
			p.restore([p.global_position + Vector3(0, 0, 14.0), Quaternion.IDENTITY, false])
	put(w.wagon, O + Vector3(1.6, 0.03, -2.2))
	var p1 := part("punch", 0)
	var p2 := part("punch", 1)
	var b1 := part("buzzer", 0)
	var b2 := part("buzzer", 1)
	var torch := part("igniter", 0)
	var tall := 0.0
	# 重りの台は箱馬3つ、パンチの台は2つ（げんこつの真ん中が、重りに当たる高さ）
	for i in 3:
		var box: RigidBody3D = game.stage.spawn("applebox", O + Vector3(0.62, 0.02 + tall, 0), 0.0)
		if i < 2:
			game.stage.spawn("applebox", O + Vector3(0.0, 0.02 + tall, 0), 0.0)
		tall += box.half.y * 2.0 + 0.004
	put(p1, O + Vector3(-0.05, tall * 2.0 / 3.0 + 0.03, 0), PI * 0.5)
	var ball: RigidBody3D = game.stage.spawn("sandbag", O + Vector3(0.7, tall + 0.03, 0), PI * 0.5)
	put(b1, O + Vector3(4.2, 0.02, 0), PI * 0.5)          # 重りが真上から落ちて来る所（端に当たると、押さずに転がす事がある）
	put(torch, O + Vector3(5.7, 0.02, -0.9))          # 重りの滑って来る線からは、外しておく（倒されると、そこで止まる）
	put(b2, O + Vector3(7.0, 0.02, 0), PI * 0.5)
	put(p2, O + Vector3(8.0, 0.02, 0), PI * 0.5)
	var last: RigidBody3D = game.stage.spawn("applebox", O + Vector3(8.95, 0.02, 0), 0.0)
	await frames(60)
	var pul := part("pulley", 0)
	rig.host_mount(pul, O + Vector3(7.0, 3.0, -0.3), Vector3(0, 0, 1), null)
	var wheel: Vector3 = rig._wheel(pul.pid)
	var bag: RigidBody3D = game.stage.spawn("sandbag", Vector3(wheel.x, 1.7, wheel.z), 0.0)
	var head: Vector3 = torch.global_transform * rig.TORCH_HEAD
	var top: Vector3 = bag.global_transform * (bag.center + Vector3(0, bag.half.y * 0.9, 0))
	var row: int = rig.host_add_row([0, head + Vector3(0, 0.1, 0) - (wheel - head).normalized() * 0.8], [bag.pid, bag.to_local(top)], [pul.pid])
	me.global_position = w.wagon.global_transform * Vector3(0, 0.1, 1.3)
	await frames(100)
	check(not w.in_slot(p1.pid) and not w.in_slot(pul.pid), "置いた部品は、影絵から外れている")
	# ケーブル：装置を持って、ワゴンを見て F（中心の合図を直接呼ぶ）
	rig.wires[w.wagon.pid] = [p1.pid]
	rig.wires[b1.pid] = [torch.pid]
	rig.wires[b2.pid] = [p2.pid]
	rig._changed()
	await frames(20)
	var ball_at: Vector3 = ball.global_position
	var bag_at: Vector3 = bag.global_position
	var last_at: Vector3 = last.global_position
	check(rr.run.is_empty() and not w.down, "まだ、試し運転は始まっていない")

	# ---- B：スイッチを下ろす ----
	w.h_lever.rpc_id(1)
	await frames(8)
	check(w.down and not rr.run.is_empty(), "スイッチを下ろすと、試し運転が始まる")
	await frames(330)
	check(rr.best >= 6 and w._lit == rr.best, "ひとりでに %d 段つづいた（電球 %d）" % [rr.best, w._lit])
	check(bool(rig.rows[row]["cut"]) and last.global_position.distance_to(last_at) > 0.4, "ロープは焼き切れ、最後の箱は飛んだ")
	# 人が置き直した物は、戻さない
	var moved: RigidBody3D = b2
	game.h_grab.rpc_id(1, moved.pid)
	me.global_position = moved.global_position + Vector3(0, 0.1, 1.3)
	await frames(3)
	game.h_grab.rpc_id(1, moved.pid)
	await frames(12)
	check(moved.holder == me.peer_id, "途中で、ボタンを手に取った")
	me.global_position += Vector3(-0.15, 0, 0)
	await frames(30)
	game.h_release.rpc_id(1)
	await frames(30)
	var moved_at: Vector3 = moved.global_position

	# ---- C：上げる ----
	me.global_position = w.wagon.global_transform * Vector3(0, 0.1, 1.3)
	await frames(3)
	w.h_lever.rpc_id(1)
	await frames(10)
	check(rr.rewinding() and not w.down, "スイッチを上げると、逆回しが始まる")
	await frames(170)
	check(not rr.rewinding() and rr.run.is_empty(), "逆回しが終わった")
	check(ball.global_position.distance_to(ball_at) < 0.03 and last.global_position.distance_to(last_at) < 0.03, "飛んだ物が、元の場所へ戻った")
	check(not bool(rig.rows[row]["cut"]) and bag.global_position.distance_to(bag_at) < 0.35, "焼けたロープも戻り、重りがまた、ぶら下がっている（ずれ %.2f m）" % bag.global_position.distance_to(bag_at))
	check(moved.global_position.distance_to(moved_at) < 0.05, "手で置き直したボタンは、置き直した所のまま")
	check(w._lit == 0, "電球は消えた")
	put(b2, O + Vector3(7.0, 0.02, 0), PI * 0.5)
	await frames(60)

	# 野外の突風：軽い物は押されるが、組んだ部品は倒れない（試し運転どおりに、本番で動くように）
	var sheet: RigidBody3D = game.stage.spawn("carton", O + Vector3(2.0, 0.02, 6.0))
	await frames(20)
	var parts_at: Array = [torch.global_position, b1.global_position, p1.global_position]
	flow._gust_dir = Vector3(1, 0, 0)
	for i in 54:
		flow._blow(1.0 / 60.0)
		await physics_frame
	await frames(20)
	check(torch.global_basis.y.y > 0.98 and torch.global_position.distance_to(parts_at[0]) < 0.03 and b1.global_position.distance_to(parts_at[1]) < 0.03 and p1.global_position.distance_to(parts_at[2]) < 0.03, "突風が吹いても、組んだ部品は倒れない（トーチの立ち %.2f）" % torch.global_basis.y.y)
	check(sheet.global_position.x > O.x + 2.1, "段ボールは、風に押される")

	# ---- D：試し運転のまま、本番へ ----
	w.h_lever.rpc_id(1)
	await frames(60)
	check(not rr.run.is_empty() and ball.global_position.distance_to(ball_at) > 0.5, "もう一度、試し運転を始めた")
	game.hooks.feature("order_cards").cards = [{"id": "rig_chain", "need": "", "coins": 150, "ref": 0, "shown": true}]
	game.program_camera().restore([O + Vector3(4, 0.1, 9.0), Quaternion(Vector3.UP, PI), false])
	game.h_take()
	for i in 60:
		await physics_frame
		if game.state == game.S.COUNTDOWN:
			break
	check(ball.global_position.distance_to(ball_at) < 0.03 and rr.run.is_empty(), "本番の前に、ひとりでに戻った（%.2f m）" % ball.global_position.distance_to(ball_at))
	for i in 600:
		await physics_frame
		if game.state == game.S.TAKE:
			break
	check(game.state == game.S.TAKE and w.down, "カチンコで、スイッチがひとりでに落ちた")
	await frames(340)
	check(rr.take_best >= 6, "本番でも、ひとりでに %d 段つづいた" % rr.take_best)
	var best: int = rr.take_best
	game._cut()
	await frames(10)
	var index: int = game.takes.size() - 1
	check(rr.by_take.has(index) and int(rr.by_take[index]["best"]) == best and (rr.by_take[index]["steps"] as Array).size() >= 3, "段の数と時刻が、テイクの控えに残った")
	check(rr.hook_fee_lines(index).is_empty(), "場面が撮れていないテイクには、上乗せは無い")
	(game.takes[index]["passed"] as Array)[0] = true
	var fees: Array = rr.hook_fee_lines(index)
	check(fees.size() >= 1 and int(fees[0][1]) == rr.coins_for(best), "場面が撮れたテイクなら、続いた段の数だけ上乗せ（%s）" % str(fees))
	check(game.hooks.feature("order_cards").met(0, game.takes[index]), "「カタカタ動くやつ」の注文を守れた")
	check((rr.hook_premiere_cues(index) as Array).size() == 1, "試写会で、依頼主が気づく")

	# ---- E：撮り直し ----
	game.h_retake()
	await frames(30)
	check(game.state == game.S.PREP and ball.global_position.distance_to(ball_at) < 0.05 and not bool(rig.rows[row]["cut"]) and not w.down, "撮り直しで、仕掛けも元どおり")
	check(rr.run.is_empty() and rr.best == 0, "撮り直したあとは、試し運転していない所から")

	# ---- 帰社 ----
	flow.lease_left = 0.01
	await frames(4)
	game.h_deliver(0)
	await frames(4)
	game.h_return_office()
	await frames(90)
	check(flow.phase == 0 and w.slots.size() == rig.KIT.size() and Vector2(w.wagon.global_position.x - w.HOME_AT.x, w.wagon.global_position.z - w.HOME_AT.z).length() < 0.1, "帰社すると、ワゴンは元の場所へ。部品も全部、掛かっている")
	print("RIGRUN_TEST_FAIL" if failed else "RIGRUN_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)
