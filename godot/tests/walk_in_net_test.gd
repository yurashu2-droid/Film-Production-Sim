extends "res://tests/pair_net_base.gd"
# 本番中の来客と「演出です」の二人通信：配達の人が両方の画面で同じ所にいる・つぶれる・参加者がサインする・荷物を開ける・
# 試写会で両方の画面が止まる・参加者がスクリーンの前で演じると通る。
#   godot --headless --path godot res://tests/walk_in_net_test.tscn -- --walk-in-net-test-host   （参加者は -client）
func configure() -> void:
	prefix = "WALK_IN_NET"
	port = 24944
	flag = "walk-in-net-test"
	budget = 80.0


func walk() -> Node:
	return game.hooks.feature("walk_ins")


func excuse() -> Node:
	return game.hooks.feature("excuse")


func view() -> Dictionary:
	var w := walk()
	return {"phase": game.production.phase, "here": w.doll != null, "flat": w._flat, "box": w.box.absent, "spare": w.spare.absent, "asking": excuse().asking, "line": game.hooks.feature("premiere").last_line}


func host_action(action: String, _arg: Variant, who: int) -> Dictionary:
	var flow: Node = game.production
	var w := walk()
	match action:
		"setup":
			flow.day = 2
			game.h_accept_job(9)
			await frames(10)
			crew_to(1, flow.HOME_TRUCK + Vector3(-3, 0.1, 0))
			crew_to(who, flow.HOME_TRUCK + Vector3(-3, 0.1, 1.5))
			await wait(0.3)
			game.h_depart()
			await until(func() -> bool: return flow.phase == 4, 9.0)
		"take":
			crew_to(1, Vector3(-6.0, 0.05, 4.0))
			crew_to(who, Vector3(-1.0, 0.05, 1.0))
			w.force = true
			game.h_take()
			await until(func() -> bool: return game.state == game.S.TAKE, 8.0)
			w._scene = int(game.beats.scene)
			w._wait = 0.02
			await until(func() -> bool: return w.doll != null, 3.0)
		"where":
			return {"at": w.doll.global_position if w.doll != null else Vector3.INF, "gap": w._flat_gap(game.players[who].global_position) if w.doll != null else 99.0}
		"flat":
			w._squash()
		"beside":
			crew_to(who, w.doll.global_position + Vector3(0.9, 0.05, 0.5))
			await wait(0.3)
		"open":
			crew_to(who, w.box.global_position + Vector3(0.9, 0.05, 0.5))
			await wait(0.3)
		"ramen":
			w.host_bowl(game.players[who].global_position + Vector3(0.8, 0.03, 0.4))
			await wait(0.3)
		"bites":
			return {"bites": w._bites}
		"show":
			game._cut()
			await wait(0.2)
			game.takes[0]["passed"][0] = true
			w._by_take[0] = {"note": {"at": 0.3, "flat": 0.4}, "boxes": [false, false, 0]}
			game.request_deliver(0)
			await until(func() -> bool: return excuse().asking, 8.0)
		"won":
			return {"won": excuse()._won.get(0, [])}
	return {}


func client_run() -> void:
	var w := walk()
	var me: Node3D = game.local_player()
	var reply: Dictionary = await request("setup")
	sees(reply["view"], ["phase"], "both crews are at the location")
	await until(func() -> bool: return game.production.phase == 4)
	reply = await request("take")
	await sees(reply["view"], ["here"], "the visitor walks in on both screens")
	check(await until(func() -> bool: return w.doll != null and w._flat_gap(me.global_position) < 1.9, 9.0), "the visitor reaches the participant")
	reply = await request("where")
	check(w.doll != null and w.doll.global_position.distance_to(reply["at"]) < 0.9, "he stands in the same place on both screens (%.2f m)" % w.doll.global_position.distance_to(reply["at"]))
	reply = await request("flat")
	await sees(reply["view"], ["flat"], "he is flattened on both screens")
	check(await until(func() -> bool: return not w._flat, 5.0), "he pops back")
	await request("beside")
	check(await until(func() -> bool: return w._near(me), WAIT), "the participant can sign")
	check(w.hook_f(me), "the participant signs with F")
	check(await until(func() -> bool: return not w.box.absent, WAIT), "the parcel is left behind")
	check(await until(func() -> bool: return w.doll == null, 12.0), "he leaves")
	await request("open")
	await until(func() -> bool: return me.global_position.distance_to(w.box.global_position) < 2.0, WAIT)
	me.target = w.box
	check(w.hook_f(me), "the participant opens the parcel with F")
	check(await until(func() -> bool: return w.box.absent and not w.spare.absent and w.spare.global_position.y > -1.0, WAIT), "the spare rock comes out on the participant's screen")
	await request("ramen")
	check(await until(func() -> bool: return not w.bowl.absent and w.bowl.global_position.distance_to(me.global_position) < 2.0, WAIT), "the ramen is there on the participant's screen")
	me.target = w.bowl
	check(w.hook_f(me), "the participant takes a bite with F")
	check(await until(func() -> bool: return w._bites == 1, WAIT), "the bowl goes down on the participant's screen")
	reply = await request("bites")
	check(int(reply["bites"]) == 1, "the host counts the same bite")
	reply = await request("show")
	await sees(reply["view"], ["asking", "line"], "the film stops and the client asks on both screens")
	me.global_position = excuse().LIT + Vector3(0.5, 0.1, 0.2)
	await wait(0.4)
	game.performance.refresh_actions()
	game.performance.request_act()
	check(await until(func() -> bool: return (excuse().DEEP["flat"] as Dictionary).values().any(func(l: Array) -> bool: return game.hooks.feature("premiere").last_line in l), WAIT), "the client reads a deep meaning into it (%s)" % game.hooks.feature("premiere").last_line)
	reply = await request("won")
	check((reply["won"] as Array).size() == 1 and int(reply["won"][0]["coins"]) == excuse().FRONT_COINS, "the host counts the act in the light (%s)" % str(reply["won"]))
	check(await until(func() -> bool: return not excuse().asking, WAIT), "the film goes on")
