extends "res://tests/pair_net_base.gd"
# ハリウッドの姿のテープ（scripts/features/star_tape.gd）の二人通信：
#   参加者のテープがゆるむと、両方の画面で同じ段に見える / 途中から入り直した人にも、その段で見える / 張り裂けると、両方で小さい体に戻る
#   godot --headless --path godot res://tests/star_tape_net_test.tscn -- --star-tape-net-test-host      （参加者は -client）
func configure() -> void:
	prefix = "STAR_TAPE_NET"
	port = 24948
	flag = "star-tape-net-test"
	budget = 85.0


func tape() -> Node:
	return game.hooks.feature("star_tape")


func levels() -> Array:
	var ids: Array = game.players.keys()
	ids.sort()
	return ids.map(func(id: int) -> int:
		var wrap: Node = game.players[id].vis.skel.get_node_or_null("StarWrap")
		return -1 if wrap == null else int(wrap.level))


func view() -> Dictionary:
	return {"levels": levels()}


func host_action(action: String, arg: Variant, who: int) -> Dictionary:
	match action:
		"dress":
			tape().pace = 0.0
			game._roster = game._roster.map(func(r: Array) -> Array: return [r[0], 5] + r.slice(2))
			game.ev.rpc("roster", [game._roster])
			var stars := {}
			for id: int in game.players:
				stars[id] = ["02"]
			game.host_ev("stars", [stars])
		"wear":                              # [だれ（0＝ホスト）, 段]
			var id: int = 1 if int(arg[0]) == 0 else who
			tape().tape[id]["load"] = tape().LOAD[int(arg[1])]
		"roll":                              # 参加者に養生テープを持たせて、ホストの前に立たせる
			var roll: RigidBody3D = null
			for p: Node in game.props.values():
				if p.kind == "tape":
					roll = p
			roll.restore([game.players[who].global_position + Vector3(0, 1.0, 0.6), Quaternion.IDENTITY, false])
			return {"pid": roll.pid, "at": game.players[1].global_position}
	await frames(20)
	return {}


func client_run() -> void:
	var reply: Dictionary = await request("hello")
	reply = await request("dress")
	check(await until(func() -> bool: return levels() == [0, 0]), "both are taped tight %s" % [levels()])
	var me: CharacterBody3D = game.local_player()
	reply = await request("wear", [1, 3])
	check(await until(func() -> bool: return levels() == [0, 3]), "the participant's belly is out here %s" % [levels()])
	reply = await request("snapshot")
	check(reply["view"]["levels"] == [0, 3], "and on the host's screen %s" % [reply["view"]["levels"]])
	reply = await request("wear", [0, 2])
	check(await until(func() -> bool: return levels()[0] == 2), "the host's tape slips here too")
	# 参加者が養生テープを持って、ホストを巻き直す
	reply = await request("roll")
	var pid := int(reply["pid"])
	game.h_grab.rpc_id(1, pid)
	check(await until(func() -> bool: return me.held == pid), "the participant picks up the roll of tape")
	me.global_position = (reply["at"] as Vector3) + Vector3(0, 0.05, 1.5)
	me.aim_yaw = 0.0
	me.aim_pitch = 0.0
	await wait(0.6)
	check(tape()._mend(me) == 1, "looking at the loose teammate")
	check(tape().hook_f(me), "F wraps them")
	check(await until(func() -> bool: return levels() == [0, 3]), "the host is tight again on this screen %s" % [levels()])
	reply = await request("snapshot")
	check(reply["view"]["levels"] == [0, 3], "and on the host's own screen %s" % [reply["view"]["levels"]])
	game.act_release()
	reply = await request("wear", [0, 2])
	check(await until(func() -> bool: return levels()[0] == 2), "and slips again later")
	reply = await request("wear", [1, 5])
	check(await until(func() -> bool: return str(me.vis.tag) == "02"), "the participant bursts")
	check(me.velocity.y > 2.0 or not me.is_on_floor() or me.global_position.y > 0.3, "and flies up on their own screen")
	await wait(0.5)
	reply = await request("snapshot")
	check(reply["view"]["levels"] == [2, -1], "small again on the host's screen %s" % [reply["view"]["levels"]])
	await rejoin()
	check(await until(func() -> bool: return levels()[0] == 2, LATE), "a late joiner sees the host half undone %s" % [levels()])
	check(str(game.local_player().vis.tag) == "02" or game.local_player().vis.skel.get_node_or_null("StarWrap") == null, "and nobody else taped")
