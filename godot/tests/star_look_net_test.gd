extends "res://tests/pair_net_base.gd"
# 役者のハリウッドの姿（scripts/features/star_look.gd）の二人通信：
#   参加者が楽屋の車で着替える → ホストの画面でも、体が入れ替わって、同じ所に出てくる / 名簿が届き直しても、両方の画面で戻らない /
#   ホストも着替える → 途中から入り直した人にも、その姿で見える / 着替えの最中に入ってきた人にも、終わった姿で見える
#   godot --headless --path godot res://tests/star_look_net_test.tscn -- --star-look-net-test-host      （参加者は -client）
func configure() -> void:
	prefix = "STAR_LOOK_NET"
	port = 24947
	flag = "star-look-net-test"
	budget = 85.0


func star() -> Node:
	return game.hooks.feature("star_look")


func bus() -> Node3D:
	return star().buses()[0]


func tags() -> Array:
	var ids: Array = game.players.keys()
	ids.sort()
	return ids.map(func(id: int) -> String: return "%s" % game.players[id].vis.tag)


func view() -> Dictionary:
	return {"tags": tags(), "busy": star()._runs.size()}


func host_action(action: String, _arg: Variant, who: int) -> Dictionary:
	var out := {}
	match action:
		"frogs":
			game._roster = game._roster.map(func(r: Array) -> Array: return [r[0], 5] + r.slice(2))
			game.ev.rpc("roster", [game._roster])
		"door":
			crew_to(who, bus().to_global(Vector3(-1.7, 0.05, 2.9)))
		"roster":
			game.ev.rpc("roster", [game._roster])
		"where":
			out["at"] = (game.players[who] as Node3D).global_position
			out["seen"] = bool(game.players[who].vis.visible)
			out["riding"] = bool(game.players[who].vehicle_riding())
		"host_in":
			crew_to(1, bus().to_global(Vector3(-1.7, 0.05, 2.9)))
			await frames(5)
			star().h_star.rpc_id(1, bus().global_position)
			out["running"] = star().running(1)
	await frames(3)
	return out


func client_run() -> void:
	var reply: Dictionary = await request("hello")
	reply = await request("frogs")
	check(await until(func() -> bool: return tags() == ["02", "02"]), "two frogs")
	reply = await request("door")
	var me: CharacterBody3D = game.local_player()
	check(await until(func() -> bool: return bus().to_local(me.global_position).distance_to(Vector3(-1.7, 0.05, 2.9)) < 0.6), "the participant is at the door")
	star().h_star.rpc_id(1, bus().global_position)
	check(await until(func() -> bool: return star().running(int(me.peer_id))), "the participant goes in")
	reply = await request("where")
	check(bool(reply["riding"]), "the host sees them go in")
	check(await until(func() -> bool: return str(me.vis.tag) == "02H"), "the participant's look changes")
	check(await until(func() -> bool: return not me.vehicle_riding(), 12.0), "the participant is out")
	await wait(0.4)
	reply = await request("where")
	check(not bool(reply["riding"]) and bool(reply["seen"]), "out on the host's screen too")
	check((reply["at"] as Vector3).distance_to(me.global_position) < 0.4, "at the same place (%.2f m)" % (reply["at"] as Vector3).distance_to(me.global_position))
	check(reply["view"]["tags"] == ["02", "02H"], "the host sees the star look %s" % [reply["view"]["tags"]])
	reply = await request("roster")
	check(reply["view"]["tags"] == ["02", "02H"] and tags() == ["02", "02H"], "a new roster changes nothing on either screen")

	# ---- ホストの着替えの最中に、入り直す ----
	reply = await request("host_in")
	check(bool(reply["running"]), "the host goes in")
	await rejoin()
	check(await until(func() -> bool: return tags()[0] == "02H", LATE), "a late joiner sees the host's star look %s" % [tags()])
	# ホストが出てくるまで（返事を聞きながら待つ）
	for i in 40:
		reply = await request("snapshot")
		if int(reply["view"]["busy"]) == 0:
			break
		await wait(0.4)
	reply = await request("snapshot")
	check(str(reply["view"]["tags"][0]) == "02H" and int(reply["view"]["busy"]) == 0, "the host is dressed and out")
	check(str(tags()[0]) == "02H" and game.players[1].vis.visible, "and still looks so for the late joiner")
