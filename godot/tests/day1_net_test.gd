extends "res://tests/pair_net_base.gd"
# 1日目の案内（features/day1_guide.gd）の二人通信：参加者が箱を運び、役に入り、カチンコで回す。
#   ・どちらの画面でも、講師は同じ番を言う
#   ・参加者が青い影のそばで手を離した物も、影の所へそろう（そろえるのはホスト）
#   ・本番が回ると、役に入っている参加者の手から、カチンコが離れる
#   ・顔を決める番は、役に入った人にだけ出る。ほかの人には「台本のそばで 1」が出る
#   godot --headless --path godot res://tests/day1_net_test.tscn -- --day1-net-test-host   （参加者は -client）


func configure() -> void:
	prefix = "DAY1_NET"
	port = 24899
	flag = "day1-net-test"
	budget = 120.0


func after_game() -> void:
	for id: String in ["day1_guide", "holo_guides", "night_sky"]:
		game.hooks.feature(id).force = true
	# ふつうに遊ぶ1日目と同じ始まり（三脚なし・宅配の箱あり）。どちらの画面でも同じに
	game.production.daily = true
	game.production.levels["camera"] = 0
	feature("camera_kit").apply()
	feature("delivery_box").start()


func feature(id: String) -> Node:
	return game.hooks.feature(id)


func view() -> Dictionary:
	return {"phase": game.production.phase, "state": game.state, "step": feature("day1_guide").step, "hold": game.beats.holding}


func ghost(id: String) -> Vector3:
	for g: Dictionary in feature("holo_guides").guides:
		if g["name"] == id:
			return (g["node"] as Node3D).global_position
	return Vector3.INF


func off(prop: Node3D, id: String) -> float:
	var d := prop.global_position - ghost(id)
	return Vector2(d.x, d.z).length()


# ホスト：人がそこで手を離したのと同じ
func let_go(prop: Node, pos: Vector3, yaw: float) -> void:
	prop.restore([pos, Quaternion(Vector3.UP, yaw), false])
	prop.set_holder(1)
	await wait(0.15)
	prop.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	prop.set_holder(0)
	await wait(1.0)


func host_action(action: String, arg: Variant, who: int) -> Dictionary:
	var flow: Node = game.production
	var box: Node = feature("delivery_box")
	match action:
		"open":
			box.host_open()
		"near":
			crew_to(who, arg)
			await wait(0.3)
		"camera":
			crew_to(1, flow.site_center() + Vector3(4.0, 0.1, 6.0))
			await let_go(game.film, ghost("camera") + Vector3(-0.3, 0.3, 0.2), 1.0)
		"castle":
			await let_go(of_kind("flat").filter(func(p: Node) -> bool: return not p.absent)[0], ghost("castle") + Vector3(0.4, 0.2, 0.3), 0.3)
	return {}


# 参加者：両方の画面が、その番になるまで待つ
func both(id: String, label: String, sec := WAIT) -> void:
	var mine: bool = await until(func() -> bool: return feature("day1_guide").step == id, sec)
	var reply: Dictionary = await request("look")
	for i in 20:
		if str(reply["view"].get("step", "")) == id:
			break
		await wait(0.1)
		reply = await request("look")
	check(mine and str(reply["view"]["step"]) == id, "%s（参加者 %s・ホスト %s）" % [label, feature("day1_guide").step, reply["view"]["step"]])


func client_run() -> void:
	var flow: Node = game.production
	var guide: Node = feature("day1_guide")
	var me: Node3D = game.local_player()
	await request("open")
	await both("boxes", "あいさつが済むと、二人とも段ボールの番になる", 30.0)
	# ---- 参加者が、箱を持って、影のそばで離す ----
	var o: Vector3 = flow.site_center()
	var carton: Node3D = of_kind("carton").filter(func(p: Node) -> bool: return not p.absent and not p.opened and Vector2(p.global_position.x - o.x, p.global_position.z - o.z).length() < 9.0)[0]
	await request("near", carton.global_position + Vector3(0, 0.1, 1.5))
	game.act_grab(carton.pid, carton.to_local(carton.center_global()))
	check(await until(func() -> bool: return me.held == carton.pid), "参加者が、段ボールを持つ")
	me.aim_yaw = 0.0
	await request("near", ghost("box0") + Vector3(0.2, 0.1, 1.9))
	me.aim_yaw = 0.0
	await until(func() -> bool: return off(carton, "box0") < 0.7, 4.0)
	print("DAY1_NET 離す前のずれ %.2f" % off(carton, "box0"))
	game.act_release()
	await request("near", o + Vector3(2.5, 0.1, 4.0))
	check(await until(func() -> bool: return off(carton, "box0") < 0.08), "参加者が離した段ボールが、影の所へそろう（ずれ %.2f）" % off(carton, "box0"))
	await both("camera", "段ボールを置くと、二人ともカメラの番になる")
	await request("camera")
	check(await until(func() -> bool: return off(game.film, "camera") < 0.08), "ホストが離したカメラが、参加者の画面でも、影の所にある（ずれ %.2f）" % off(game.film, "camera"))
	await both("role", "カメラを載せると、二人とも役の番になる")
	# ---- 参加者が役に入って、カチンコで回す ----
	feature("stand_ins").h_cast_actor.rpc_id(1, "player", int(me.peer_id), 0)
	await both("take", "参加者が役に入ると、二人とも本番の番になる")
	await request("near", game.clapper.global_position + Vector3(0, 0.1, 1.2))
	game.act_grab(game.clapper.pid, Vector3.ZERO)
	check(await until(func() -> bool: return me.held == game.clapper.pid), "参加者が、カチンコを持つ")
	game.h_standby.rpc_id(1)
	await wait(0.5)
	game.h_take.rpc_id(1)
	await both("scene0", "本番が回ると、二人とも1カット目のひとことになる", 12.0)
	check(await until(func() -> bool: return me.held == 0), "役に入っている参加者の手から、カチンコが離れる")
	await request("near", o + Vector3(0, 0.1, 3.1))
	check(await until(func() -> bool: return game.beats.holding, 12.0), "参加者がカメラに近づくと、1カット目が撮れて、フィルムが止まる")
	await both("castle", "止まると、二人ともお城の番になる")
	# ---- 顔を決めるのは、役に入った人だけ ----
	await request("castle")
	check(await until(func() -> bool: return guide.step == "face"), "役に入った参加者には、顔を決める番が出る（%s）" % guide.step)
	var reply: Dictionary = await request("look")
	check(str(reply["view"]["step"]) == "roll1", "役の無いホストには、台本で回す番が出る（%s）" % reply["view"]["step"])
