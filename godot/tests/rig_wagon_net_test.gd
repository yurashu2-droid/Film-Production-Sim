extends "res://tests/pair_net_base.gd"
# 仕掛けワゴン（scripts/features/rig_wagon.gd）・見本（rig_sample.gd）・試し運転（rig_run.gd）・メイキング（rig_making.gd）の二人通信：
#   2日目の見本が、参加者の画面にも出る。参加者がスイッチを下ろす・上げる。電球・倒れるドミノ・元へ戻る様子が、両方で同じ。
#   参加者が部品を取る・戻す。途中参加でも、スイッチ・電球・掛かっている部品・見本が届く。
#   参加者が納品を頼むと、映画のあとのメイキングが、参加者の画面でも流れる。
#   godot --headless --path godot res://tests/rig_wagon_net_test.tscn -- --rigwagon-net-test-host      （参加者は -client）


func configure() -> void:
	prefix = "RIGWAGON_NET"
	port = 24907
	flag = "rigwagon-net-test"
	budget = 120.0


func f(name: String) -> Node:
	return game.hooks.feature(name)


func lean(d: Node3D) -> bool:
	return d.global_basis.y.angle_to(Vector3.UP) > 0.7


func view() -> Dictionary:
	var w: Node = f("rig_wagon")
	var rs: Node = f("rig_sample")
	var slots: Array = w.slots.keys()
	slots.sort()
	return {"slots": slots, "down": w.down, "lit": w._lit, "sample": rs.on, "shown": (rs.items as Array).all(func(p: Node3D) -> bool: return p.visible and not p.absent),
		"wires": (f("contraptions").wires as Dictionary).duplicate(true), "fallen": (rs.dominoes as Array).map(func(d: Node3D) -> bool: return lean(d)),
		"films": game.takes.size(), "delivered": game.state == game.S.DELIVERED}


func host_action(action: String, _arg: Variant, who: int) -> Dictionary:
	var w: Node = f("rig_wagon")
	var rs: Node = f("rig_sample")
	match action:
		"day2":
			game.production.day = 2
			await until(func() -> bool: return rs.on, 3.0)
			await wait(0.5)
		"wagon":
			crew_to(who, w.wagon.global_transform * Vector3(0, 0.1, 1.3))
			crew_to(1, w.wagon.global_transform * Vector3(3.0, 0.1, 3.0))          # 見本のボタンを踏まない所
			await until(func() -> bool: return w._close(who), 4.0)          # 立ち位置は、参加者の画面から届く
		"far":
			crew_to(who, w.wagon.global_transform * Vector3(0, 0.1, 9.0))
			await until(func() -> bool: return not w._close(who), 4.0)
		"ran":
			await until(func() -> bool: return f("rig_run").best >= 3 and not f("contraptions").busy(), 8.0)
			await wait(0.6)
		"back":
			await until(func() -> bool: return f("rig_run").run.is_empty() and not f("rig_run").rewinding(), 8.0)
			await wait(0.4)
		"shoot":
			# 会社の前で撮る依頼：ワゴンと見本をつなぎ直して、1本撮る
			for i in game.production.JOBS.size():
				if bool(game.production.JOBS[i].get("home", false)) and not bool(game.production.JOBS[i].get("debut", false)):
					game.h_accept_job(i)
					break
			await wait(0.6)
			f("contraptions").wires[w.wagon.pid] = [rs.starter.pid]
			f("contraptions")._changed()
			game.h_take()
			await until(func() -> bool: return game.state == game.S.TAKE, 15.0)
			await wait(4.5)
			game._cut()
			await wait(0.4)
			(game.takes[-1]["passed"] as Array)[0] = true
			game.host_ev("takes", [game.takes, game.takes.size() - 1])
	await frames(3)
	return {}


func client_run() -> void:
	var w: Node = f("rig_wagon")
	var rs: Node = f("rig_sample")
	var reply: Dictionary = await request("hello")
	check(not rs.on and not rs.starter.visible, "on day one the participant sees no sample")
	reply = await request("day2")
	await sees(reply["view"], ["slots", "sample", "shown", "wires", "fallen"], "on day two the sample stands on both screens, wired to the wagon")
	check(reply["view"]["shown"] and not (reply["view"]["fallen"] as Array).has(true), "the dominoes stand upright")

	# ---- スイッチ ----
	reply = await request("far")
	w.h_lever.rpc_id(1)
	await wait(0.4)
	reply = await request("snapshot")
	check(not reply["view"]["down"], "the switch does not answer from far away")
	reply = await request("wagon")
	w.h_lever.rpc_id(1)
	check(await until(func() -> bool: return w.down), "the participant pulls the switch down")
	reply = await request("ran")
	check(int(reply["view"]["lit"]) == 3 and not (reply["view"]["fallen"] as Array).has(false), "the sample runs three steps on the host (%d)" % int(reply["view"]["lit"]))
	await sees(reply["view"], ["down", "lit", "fallen"], "the participant sees the same lamps and fallen dominoes")

	# ---- 途中参加 ----
	var expected: Dictionary = reply["view"]
	await rejoin()
	w = f("rig_wagon")
	rs = f("rig_sample")
	reply = await request("hello")
	await sees(expected, ["slots", "down", "lit", "sample", "shown", "wires", "fallen"], "a late joiner receives the switch, the lamps, the docked parts and the sample", LATE)

	reply = await request("wagon")
	w.h_lever.rpc_id(1)
	check(await until(func() -> bool: return not w.down), "the participant pushes the switch up")
	reply = await request("back")
	check(not (reply["view"]["fallen"] as Array).has(true) and int(reply["view"]["lit"]) == 0, "everything goes back on the host")
	await sees(reply["view"], ["down", "lit", "fallen"], "and on the participant's screen")

	# ---- 部品を取る・戻す ----
	var bell: RigidBody3D = null
	for pid: int in w.slots:
		if game.props[pid].kind == "buzzer":
			bell = game.props[pid]
			break
	game.h_grab.rpc_id(1, bell.pid)
	check(await until(func() -> bool: return game.local_player().held == bell.pid and not w.slots.has(bell.pid)), "the participant takes a button off the wagon")
	game.h_release.rpc_id(1)
	check(await until(func() -> bool: return game.local_player().held == 0 and w.slots.has(bell.pid)), "letting go next to the wagon hangs it back")

	# ---- 本番 → 納品 → メイキング ----
	var mk: Node = f("rig_making")
	var pm: Node = f("premiere")
	reply = await request("shoot")
	check(int(reply["view"]["films"]) == 1, "one take is shot")
	check(await until(func() -> bool: return game.takes.size() == 1 and game.state == game.S.RESULT), "the participant has the take")
	game.request_deliver(0)
	check(await until(func() -> bool: return pm.screening == 0 and game.state == game.S.REPLAY, 10.0), "the film plays on the participant's screen")
	check(await until(func() -> bool: return mk.on, 20.0) and pm.making and (mk.steps as Array).size() >= 2, "the making-of follows the film on the participant's screen (%d steps)" % (mk.steps as Array).size())
	check(await until(func() -> bool: return game.state == game.S.REPLAY, 5.0), "and its footage plays")
	check(await until(func() -> bool: return int(mk._next) >= (mk.steps as Array).size(), 15.0), "all of its lamps light up")
	check(await until(func() -> bool: return game.state == game.S.DELIVERED and not mk.on and not pm.making, 15.0), "then the film is delivered")
