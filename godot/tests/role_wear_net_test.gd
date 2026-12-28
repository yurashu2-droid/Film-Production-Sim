extends "res://tests/pair_net_base.gd"
# 役の衣装（features/stand_ins.gd・role_wear.gd）の二人通信：
#   ・参加者が役に入ると、どちらの画面でも、その人が同じ衣装を着る
#   ・等身大パネルの役も同じ。役から抜けると、どちらの画面でも脱ぐ
#   ・先に役 A に入った人がいるとき、もう一人が Y を押すと、空いている B に入る（A の人を追い出さない）
#   ・途中から入り直した人の画面でも、いまの役の衣装を着ている
#   godot --headless --path godot res://tests/role_wear_net_test.tscn -- --role-wear-net-test-host   （参加者は -client）


func configure() -> void:
	prefix = "ROLE_WEAR_NET"
	port = 24904
	flag = "role-wear-net-test"
	budget = 80.0


func roles() -> Node:
	return game.hooks.feature("stand_ins")


# 役ごとに、着ている物の名前と、体に付いているか
func view() -> Dictionary:
	var out := {}
	for body: Variant in roles()._marks:
		var mark: Array = roles()._marks[body]
		if is_instance_valid(body) and is_instance_valid(mark[0]) and mark[0].is_inside_tree():
			out[int(mark[1])] = [mark[2], mark[0].get_child_count() > 0]
	return {"job": game.production.chosen_job, "wear": out, "plan": roles().plan}


func host_action(action: String, arg: Variant, who: int) -> Dictionary:
	var flow: Node = game.production
	match action:
		"start":
			crew_to(1, flow.HOME_TRUCK + Vector3(-3, 0.1, 0))
			crew_to(who, flow.HOME_TRUCK + Vector3(-3, 0.1, 1.5))
			game.h_accept_job(int(arg))
			await wait(0.5)
			flow.phase = 4
		"host_in":
			roles().h_cast_actor("player", 1, int(arg))
			await wait(0.2)
		"panel":
			roles().h_cast_actor("player", 1, -1)
			var table: Array = roles().holders.duplicate(true)
			table[1] = ["prop", first("standin").pid]
			game.host_ev("stand_in", [table])
			await wait(0.2)
	return {}


func client_run() -> void:
	var me: Node3D = game.local_player()
	var wear: GDScript = load("res://scripts/role_wear.gd")
	var job := 1                                   # わが城と大爆発（王冠・騎士）
	await request("start", job)
	check(await until(func() -> bool: return int(game.production.phase) == 4 and int(game.production.chosen_job) == job), "依頼が、参加者にも届く")
	roles().h_cast_actor.rpc_id(1, "player", int(me.peer_id), 0)
	check(await until(func() -> bool: return view()["wear"].get(0, [])  == [wear.costume(job, 0), true]), "参加者が役に入ると、自分の画面で衣装を着る")
	await sees((await request("look"))["view"], ["job", "wear"], "ホストの画面でも、同じ衣装")
	check(me.vis.find_child("RoleProps", true, false) != null, "衣装は、参加者の体に付いている")
	await sees((await request("panel"))["view"], ["job", "wear"], "等身大パネルの衣装も、同じ")
	check(view()["wear"].size() >= 2, "役 A・B の両方が、衣装を着ている")
	roles().h_cast_actor.rpc_id(1, "player", int(me.peer_id), -1)
	check(await until(func() -> bool: return roles().role_of("player", int(me.peer_id)) == -1 and me.vis.find_child("RoleProps", true, false) == null), "役から抜けると脱ぐ")
	await sees((await request("look"))["view"], ["job", "wear"], "ホストの画面でも、脱いでいる")
	# ---- 先に入った人を、追い出さない ----
	await request("host_in", 0)
	check(await until(func() -> bool: return roles().role_of("player", 1) == 0), "ホストが、先に役 A に入る")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Y
	key.pressed = true
	me.target = null
	roles().hook_key(key, me)
	check(await until(func() -> bool: return roles().role_of("player", int(me.peer_id)) == 1), "あとから Y を押した人は、空いている役 B に入る")
	check(roles().role_of("player", 1) == 0, "先に入っていた人は、役 A のまま")
	roles().h_cast_actor.rpc_id(1, "player", int(me.peer_id), -1)
	await request("panel")
	# ---- 途中から入り直す ----
	await rejoin()
	var reply: Dictionary = await request("look")
	check(reply["view"]["wear"].has(1), "ホストの画面では、パネルが衣装を着たまま")
	await sees(reply["view"], ["job", "wear"], "途中から入った人の画面でも、いまの役の衣装を着ている", LATE)
