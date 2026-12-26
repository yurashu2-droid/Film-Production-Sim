extends "res://tests/pair_net_base.gd"
# 「ばれる前に、カット！」の二人通信：参加者の画面でも人形が来る・座る／参加者の T でカットできる／
# 参加者が映ると疑われ、参加者の演技（Z）でごまかせる／ばれると、参加者の画面でも帰る。
#   godot --headless --path godot res://tests/onlookers_net_test.tscn -- --onlookers-net-test-host   （参加者は -client）
var bad := Vector3.ZERO           # 画面の中
var safe := Vector3.ZERO          # カメラの後ろ


func configure() -> void:
	prefix = "ONLOOKERS_NET"
	port = 24937
	flag = "onlookers-net-test"
	budget = 75.0


func view() -> Dictionary:
	var crowd: Node = game.hooks.feature("onlookers")
	return {"phase": game.production.phase, "state": game.state, "hold": game.beats.holding, "scene": game.beats.scene,
		"lit": game.beats.lit.duplicate(), "people": crowd.people.size(), "sit": crowd.people.filter(func(p: Dictionary) -> bool: return bool(p["sit"])).size()}


func host_action(action: String, _arg: Variant, who: int) -> Dictionary:
	var flow: Node = game.production
	var beats: Node = game.beats
	var crowd: Node = game.hooks.feature("onlookers")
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
		"film":
			var mid: Vector3 = (beats.spot(0, 0) + beats.spot(0, 1)) * 0.5
			place(game.film, mid + Vector3(0, 0, 5.0))
			safe = mid + Vector3(2.0, 0.1, 7.0)
			bad = mid + Vector3(0.3, 0.1, 2.0)
			crew_to(1, mid + Vector3(1.0, 0.1, 7.0))
			crew_to(who, safe)
			place(flow.script_prop, mid + Vector3(1.4, 0.05, 7.0))
			await wait(0.4)
			game._aim_camera(mid + Vector3(0, 1.0, 0), 50.0)
			game.h_take()
			await until(func() -> bool: return game.state == game.S.TAKE, 8.0)
			await wait(0.2)
			beats._met(0)
			crowd._add("burst")
			await wait(0.4)
		"enter":
			crew_to(who, bad)
			await until(func() -> bool: return crowd.doubt > 0.3, 6.0)
			return {"why": crowd.why, "doubt": crowd.doubt}
		"wait":
			await until(func() -> bool: return crowd.doubt == 0.0 or crowd.busted, 2.6)
			var out := {"doubt": crowd.doubt, "busted": crowd.busted}
			crew_to(who, safe)
			return out
		"roll2":
			game.h_beat(1)
			await wait(0.4)
			beats._met(1)
			await wait(0.4)
			crew_to(who, bad)
			await until(func() -> bool: return crowd.busted, 6.0)
			var out := {"busted": crowd.busted}
			crew_to(who, safe)
			return out
	return {}


func client_run() -> void:
	var crowd: Node = game.hooks.feature("onlookers")
	var reply: Dictionary = await request("setup")
	check(int(reply["view"]["phase"]) == 4, "the crew arrives at the warehouse")
	reply = await request("film")
	check(int(reply["view"]["phase"]) == 4 and int(reply["view"]["people"]) == 2, "the host's scene is taken and two neighbours come (%s)" % str(reply["view"]))
	check(await until(func() -> bool: return game.state == game.S.TAKE and crowd.people.size() == 2, WAIT), "the participant sees the two neighbours as well")
	reply = await request("enter")
	check(str(reply["why"]) == "crew" and float(reply["doubt"]) > 0.3, "the participant walks into the picture and the neighbours grow suspicious")
	game.h_perform.rpc_id(1, game.performance.actions[0])
	reply = await request("wait")
	check(float(reply["doubt"]) == 0.0 and not bool(reply["busted"]), "the participant acts and passes as a passer-by (%s)" % str(reply))
	game.h_take.rpc_id(1)
	check(await until(func() -> bool: return game.beats.holding, WAIT) and game.state == game.S.TAKE, "the participant's T cuts the scene without ending the take")
	check(await until(func() -> bool: return int(view()["sit"]) == 2, WAIT), "the neighbours sit down on the participant's screen")
	reply = await request("roll2")
	check(bool(reply["busted"]), "standing in the next picture gives the crew away")
	check(int(reply["view"]["people"]) == 2 and await until(func() -> bool: return crowd.people.size() == 2, WAIT), "the one standing goes home, the two sitting stay (both screens)")
