extends SceneTree
# 事務所の前の、仕掛けの見本（scripts/features/rig_sample.gd）と、試写会のあとのメイキング（scripts/features/rig_making.gd）を確かめる。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/rig_sample_test.gd
# A：1日目は出ていない。2日目は組んであり、ドミノは立っていて、ワゴンとつながっている。
# B：スイッチを下ろすと、パンチ → ドミノ → ボタン → パンチ → ニワトリ、と3段つづく。上げると、元の並びへ戻る。
# C：会社の前で撮る日は、ワゴンのケーブルが抜けている（カチンコで見本が動かない）。自分でつなげば、本番でも動く。
# D：納品すると、映画 → メイキング → 納品、の順に流れる。テイクの録画の数は変わらない。とばすと、メイキングは流れない。
# E：次の日の朝、また組んである。軽トラで出かける日は、ケーブルを抜いて、事務所に残る。
var game: Node
var rig: Node
var w: Node
var rr: Node
var rs: Node
var mk: Node
var pm: Node
var failed := false


func _initialize() -> void:
	create_timer(240).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("SAMPLE_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func until(ok: Callable, limit: int) -> bool:
	for i in limit:
		if ok.call():
			return true
		await physics_frame
	return ok.call()


func lean() -> float:
	var worst := 0.0
	for d: RigidBody3D in rs.dominoes:
		worst = maxf(worst, rad_to_deg(d.global_basis.y.angle_to(Vector3.UP)))
	return worst


func off() -> float:
	var worst := 0.0
	for p: RigidBody3D in rs.items:
		worst = maxf(worst, p.global_position.distance_to(rs.home[p.pid][0]))
	return worst


func wired(bell: RigidBody3D, dev: RigidBody3D) -> bool:
	return dev.pid in (rig.wires.get(bell.pid, []) as Array)


func shoot() -> int:
	game.h_take()
	await until(func() -> bool: return game.state == game.S.TAKE, 900)
	await frames(260)
	game._cut()
	await frames(20)
	return game.takes.size() - 1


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
	rs = game.hooks.feature("rig_sample")
	mk = game.hooks.feature("rig_making")
	pm = game.hooks.feature("premiere")
	var me: Node3D = game.local_player()

	# ---- A ----
	check(not rs.on and (rs.items as Array).all(func(p: RigidBody3D) -> bool: return p.absent and not p.visible), "1日目は、見本が出ていない")
	flow.day = 2
	game._set_state(game.S.PREP)
	await frames(90)
	check(rs.on and (rs.items as Array).all(func(p: RigidBody3D) -> bool: return not p.absent and p.visible), "2日目は、出ている")
	check(lean() < 1.5 and off() < 0.06, "ドミノは立っていて、朝の並びのまま（傾き %.1f 度・ずれ %.3f m）" % [lean(), off()])
	check(wired(w.wagon, rs.starter) and wired(rs.button, rs.flinger), "ワゴンと、ボタンのケーブルがつながっている")

	# ---- B ----
	me.global_position = w.wagon.global_transform * Vector3(0, 0.1, 1.3)
	await frames(3)
	w.h_lever.rpc_id(1)
	await frames(260)
	check(rr.best == 3 and w._lit == 3, "ひとりでに %d 段つづいた" % rr.best)
	check(lean() > 45.0 and rs.chicken.global_position.distance_to(rs.home[rs.chicken.pid][0]) > 1.5, "ドミノは倒れ、ニワトリは飛んだ（%.1f m）" % rs.chicken.global_position.distance_to(rs.home[rs.chicken.pid][0]))
	w.h_lever.rpc_id(1)
	await until(func() -> bool: return not rr.rewinding() and rr.run.is_empty(), 300)
	await frames(60)
	check(off() < 0.08 and lean() < 1.5, "上げると、元の並びへ戻った（ずれ %.3f m・傾き %.1f 度）" % [off(), lean()])

	# ---- C ----
	var home_job := -1
	for i in flow.JOBS.size():
		if bool(flow.JOBS[i].get("home", false)) and not bool(flow.JOBS[i].get("debut", false)):
			home_job = i
			break
	game.h_accept_job(home_job)
	await frames(60)
	check(flow.phase == 4 and flow.shoots_home(), "会社の前で撮り始めた")
	check(not wired(w.wagon, rs.starter) and wired(rs.button, rs.flinger), "撮る日は、ワゴンのケーブルだけ抜けている")
	rig.wires[w.wagon.pid] = [rs.starter.pid]
	rig._changed()
	await frames(10)
	check(wired(w.wagon, rs.starter), "自分でつないだケーブルは、抜けない")

	# ---- D ----
	var index: int = await shoot()
	check(rr.by_take.has(index) and int(rr.by_take[index]["best"]) >= 3, "本番で %d 段つづいた" % (int(rr.by_take[index]["best"]) if rr.by_take.has(index) else 0))
	(game.takes[index]["passed"] as Array)[0] = true
	check(mk.wants(index), "メイキングを流すテイク")
	var films: int = game._take_data.size()
	game.request_deliver(index)
	check(await until(func() -> bool: return pm.screening == index and game.state == game.S.REPLAY, 200) and not mk.on, "先に、映画が流れる")
	check(await until(func() -> bool: return mk.on, 3000), "映画のあとに、メイキングが始まる")
	check(game.state != game.S.DELIVERED and pm.making, "まだ、納品していない")
	check(await until(func() -> bool: return game.state == game.S.REPLAY, 200), "裏側の録画が流れる")
	var lit := 0
	var moved := false
	var aim: Vector3 = mk._aim
	while mk.on:
		lit = maxi(lit, int(mk._next))
		moved = moved or (mk._aim as Vector3).distance_to(aim) > 0.3
		await physics_frame
	check(lit >= (mk.steps as Array).size() and lit >= 2, "段の電球が、全部点いた（%d）" % lit)
	check(moved, "カメラが、仕掛けを追った")
	check(await until(func() -> bool: return game.state == game.S.DELIVERED, 200) and not pm.making and pm.screening < 0, "メイキングのあとで、納品した")
	check(game._take_data.size() == films, "テイクの録画の数は、変わらない")
	check(pm.build_tally().any(func(row: Array) -> bool: return row.size() > 3 and str(row[3]) == "rig"), "仕掛けのギャラの行が、メイキングのコマに付く")

	# ---- E ----
	game.h_return_office()
	await frames(120)
	check(flow.phase == 0 and rs.on and off() < 0.06 and lean() < 1.5, "次の日の朝、また組んである（ずれ %.3f m）" % off())
	check(wired(w.wagon, rs.starter) and wired(rs.button, rs.flinger), "ケーブルも、つながっている")
	check(w.slots.size() == rig.KIT.size() and not w.in_slot(rs.button.pid), "ワゴンの部品も、全部掛かっている（%d）" % w.slots.size())

	# 軽トラで出かける依頼：見本は事務所に残り、ケーブルは抜ける
	game.h_accept_job(0)
	await frames(30)
	check(flow.phase == 2 and wired(w.wagon, rs.starter), "依頼を受けても、出発するまでは、つながっている")
	me.global_position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await frames(550)
	check(flow.phase == 4 and flow.at_site(w.wagon) and not flow.at_site(rs.starter) and (rig.wires as Dictionary).values().all(func(list: Array) -> bool: return list.is_empty()), "出発すると、見本は事務所に残り、ケーブルは抜けている")
	flow.lease_left = 0.01
	await frames(4)
	game.h_deliver(0)
	await frames(4)
	game.h_return_office()
	await frames(120)
	check(wired(w.wagon, rs.starter) and off() < 0.06, "帰った次の朝、またつながっている")

	# とばした映画では、メイキングは流れない
	game.h_accept_job(home_job)
	await frames(60)
	rig.wires[w.wagon.pid] = [rs.starter.pid]
	rig._changed()
	index = await shoot()
	(game.takes[index]["passed"] as Array)[0] = true
	check(mk.wants(index), "2本目も、仕掛けが続いた")
	game.request_deliver(index)
	await until(func() -> bool: return game.state == game.S.REPLAY, 200)
	await frames(60)
	game.h_stop_replay()
	var seen := false
	for i in 200:
		seen = seen or mk.on
		await physics_frame
	check(not seen and game.state == game.S.DELIVERED, "映画をとばすと、メイキングは流れずに納品")
	print("SAMPLE_TEST_FAIL" if failed else "SAMPLE_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)
