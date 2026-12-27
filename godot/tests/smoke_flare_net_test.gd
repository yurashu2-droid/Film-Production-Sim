extends "res://tests/pair_net_base.gd"
# 発煙筒の二人通信：参加者が F で点ける・両方の画面で同じ所に煙が溜まる・途中から入った人にも見える・ふたをする・遠くからは点けられない
#   godot --headless --path godot res://tests/smoke_flare_net_test.tscn -- --smoke-flare-net-test-host   （参加者は -client）
const AT := Vector3(69.0, 0.05, 25.6)


func configure() -> void:
	prefix = "SMOKE_FLARE_NET"
	port = 24943
	flag = "smoke-flare-net-test"
	budget = 60.0


func smoke() -> Node:
	return game.hooks.feature("smoke_flare")


func middle() -> Vector3:
	var sum := Vector3.ZERO
	for p: RefCounted in smoke().haze.puffs:
		sum += p.pos
	return sum / maxf(1.0, smoke().haze.puffs.size())


func view() -> Dictionary:
	var lit: Array = smoke().lit.keys()
	lit.sort()
	return {"lit": lit}


func host_action(action: String, _arg: Variant, who: int) -> Dictionary:
	var f: RigidBody3D = smoke().flares[0]
	match action:
		"start":
			f.restore([AT, Quaternion.IDENTITY, false])
			crew_to(1, AT + Vector3(6, 0, 6))
			crew_to(who, AT + Vector3(0, 0, 1.5), 0.0)
			await wait(0.4)
		"far":
			crew_to(who, AT + Vector3(0, 0, 9.0), 0.0)
			await wait(0.4)
		"look":
			return {"at": middle(), "n": smoke().haze.puffs.size(), "left": float(smoke().left[f.pid]), "see": smoke().clear(AT + Vector3(0, 1.4, 4), AT + Vector3(0, 1.0, -1.6))}
		"morning":
			smoke().hook_office_ready()
			await wait(0.4)
	return {}


func client_run() -> void:
	var f: RigidBody3D = smoke().flares[0]
	var me: Node3D = game.local_player()
	var reply: Dictionary = await request("start")
	check(await until(func() -> bool: return me.global_position.distance_to(AT + Vector3(0, 0, 1.5)) < 0.5, WAIT), "the participant stands by the flare")
	game.h_grab.rpc_id(1, f.pid)
	check(await until(func() -> bool: return int(me.held) == int(f.pid), WAIT), "the participant holds the flare")
	check(smoke().hook_f(me), "F lights it")
	check(await until(func() -> bool: return smoke().lit.has(f.pid) and smoke().haze.puffs.size() > 3, WAIT), "smoke comes out on the participant's screen")
	reply = await request("none")
	check(await sees(reply["view"], ["lit"], "both screens say it is lit"), "agree")
	game.h_release.rpc_id(1)
	await wait(7.0)
	reply = await request("look")
	var mine := middle()
	check(mine.distance_to(reply["at"]) < 0.45 and absi(int(reply["n"]) - smoke().haze.puffs.size()) <= 2, "the smoke gathers at the same place (%.2f m, %d and %d puffs)" % [mine.distance_to(reply["at"]), int(reply["n"]), smoke().haze.puffs.size()])
	var see: float = smoke().clear(AT + Vector3(0, 1.4, 4), AT + Vector3(0, 1.0, -1.6))
	check(absf(see - float(reply["see"])) < 0.2, "both see about the same through it (%.2f and %.2f)" % [see, float(reply["see"])])
	# 途中から
	await rejoin()
	me = game.local_player()
	f = smoke().flares[0]
	check(await until(func() -> bool: return smoke().lit.has(f.pid) and smoke().haze.puffs.size() > 10, LATE), "a late joiner sees the smoke already there")
	# 遠くからは操作できない
	reply = await request("far")
	smoke().h_flare.rpc_id(1, f.pid)
	await wait(0.5)
	check(smoke().lit.has(f.pid), "the host ignores a cap from far away")
	reply = await request("start")
	await until(func() -> bool: return me.global_position.distance_to(AT + Vector3(0, 0, 1.5)) < 0.5, WAIT)
	smoke().h_flare.rpc_id(1, f.pid)
	check(await until(func() -> bool: return not smoke().lit.has(f.pid), WAIT), "the cap goes back on")
	var rest: float = smoke().left[f.pid]
	reply = await request("look")
	check(absf(rest - float(reply["left"])) < 0.5 and rest < smoke().BURN - 5.0, "the remaining fuel agrees (%.1f and %.1f)" % [rest, float(reply["left"])])
	reply = await request("morning")
	check(await until(func() -> bool: return float(smoke().left[f.pid]) == float(smoke().BURN) and smoke().haze.puffs.is_empty(), WAIT), "next morning it is new again")
