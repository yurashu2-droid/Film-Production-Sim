extends "res://tests/pair_net_base.gd"
# 結んだロープを手でつかむ（features/rope_hands.gd）の二人通信：
#   ホストが、滑車に掛けたロープを張る。参加者が、その端をつかんで歩くと、重りが上がる（決めるのはホスト。自分の体は、自分の画面で動く）。
#   だれが・どのロープの・どこをつかんでいるかが、両方の画面で一致する / 参加者が結ぶと、両方の画面で同じ所に結ばれて、重りは上がったまま /
#   ロープの角（箱に掛かる所）が、両方の画面で同じ / 遠くからはつかめない / 離すと、両方の画面で手から離れる /
#   ホストがはさみで切ると、参加者は、切れた自分の側をつかんだまま。
# 会社での準備中（phase 2）のまま確かめる。
#   godot --headless --path godot res://tests/rope_hands_net_test.tscn -- --rope-hands-net-test-host      （参加者は -client）

const SPOT := Vector3(-7.5, 0.0, -1.5)   # 軽トラ HOME から見た、滑車の場所
const HEAVY := 9.0


func configure() -> void:
	prefix = "ROPE_HANDS_NET"
	port = 24913
	flag = "rope-hands-net-test"
	budget = 100.0


func after_game() -> void:
	game.production.set_physics_process(false)


func rig() -> Node:
	return game.hooks.feature("contraptions")


func hands() -> Node:
	return game.hooks.feature("rope_hands")


func at() -> Vector3:
	return game.production.HOME_TRUCK + SPOT


func weight() -> RigidBody3D:
	return first("carton")


func view() -> Dictionary:
	var holds := {}
	for who: int in rig().holds:
		var h: Array = rig().holds[who]
		holds[who] = [str(h[0]), snappedf(float(h[1]), 0.05), int(h[2])]
	var rows := {}
	for id: int in rig().rows:
		var row: Dictionary = rig().rows[id]
		rows[id] = [int(row["a"][0]), int(row["b"][0]), row["via"], snappedf(float(row.get("reel", row["len"])), 0.05), bool(row["cut"])]
	var bends := {}
	for key: String in rig().works.bends():
		bends[key] = (rig().works.bends()[key][1] as Array).map(func(one: Array) -> int: return one.size())
	return {"holds": holds, "rows": rows, "bends": bends}


func host_action(action: String, arg: Variant, who: int) -> Dictionary:
	var base := at()
	var out := {}
	match action:
		"stage":
			var pulley: RigidBody3D = rig().parts[0]
			rig().host_mount(pulley, base + Vector3(0, 2.9, 0), Vector3(0, 0, 1), null)
			await frames(5)
			var wheel: Vector3 = rig()._wheel(pulley.pid)
			var box := weight()
			box.empty_mass = HEAVY
			box.mass = HEAVY
			place(box, Vector3(wheel.x, base.y + 0.05, wheel.z))
			box.set_fixed(false)
			crew_to(who, Vector3(wheel.x + 1.8, base.y + 0.1, wheel.z + 0.2))
			crew_to(1, base + Vector3(-5.0, 0.1, 4.0))
			await frames(30)
			var end := Vector3(wheel.x + 1.6, base.y + 1.0, wheel.z)
			out["row"] = rig().host_add_row([box.pid, Vector3(0, float(box.half.y) * 2.0, 0)], [0, end], [pulley.pid])
			out["len"] = float(rig().rows[out["row"]]["len"])
			out["wheel"] = wheel
		"where":
			out["crew"] = game.players[who].global_position
			out["box_y"] = weight().global_position.y - base.y
		"far":
			crew_to(who, base + Vector3(12.0, 0.1, 6.0))
		"cut":
			for id: int in rig().rows.keys():
				rig().host_snap(id, float(arg))
		"corner":
			# 間に箱を置いて、角に掛ける
			rig().rows.clear()
			var box := weight()
			place(box, base + Vector3(0, 0.05, 4.0))
			box.set_fixed(true)
			await frames(20)
			out["row"] = rig().host_add_row([0, base + Vector3(-1.7, 0.4, 4.0)], [0, base + Vector3(1.7, 0.4, 4.0)], [])
	await frames(3)
	return out


func client_run() -> void:
	var flow: Node = game.production
	var reply: Dictionary = await request("hello")
	game.h_accept_job.rpc_id(1, job_of("kaiju"))
	check(await until(func() -> bool: return flow.phase == 2), "the job starts on both peers")
	weight().empty_mass = HEAVY
	weight().mass = HEAVY
	reply = await request("stage")
	var me: Node3D = game.local_player()
	var mine: int = int(me.peer_id)
	var id := int(reply["row"])
	var length := float(reply["len"])
	var wheel: Vector3 = reply["wheel"]
	var base := at()
	check(id != 0, "the host strings a rope over the pulley")
	await sees(reply["view"], ["rows"], "the rope reaches the participant")
	check(await until(func() -> bool: return me.global_position.distance_to(wheel) < 4.5), "the participant stands by the rope")

	# ---- つかんで歩く ----
	hands().h_hold.rpc_id(1, str(id), length)
	check(await until(func() -> bool: return rig().holds.has(mine)), "the participant takes hold of the end")
	reply = await request("where")
	await sees(reply["view"], ["holds", "rows"], "both peers agree on who holds which rope where, and the knot is undone")
	var y0 := float(reply["box_y"])
	var id2 := str(rig().holds[mine][0]).to_int()
	me.aim_yaw = PI * 0.5
	Input.action_press("move_back")
	await until(func() -> bool: return me.global_position.x > wheel.x + 3.3, 6.0)
	Input.action_release("move_back")
	await wait(1.0)
	reply = await request("where")
	check(float(reply["box_y"]) > y0 + 0.6, "walking back with the rope lifts the weight on the host (%.2f -> %.2f)" % [y0, float(reply["box_y"])])
	check(rig().holds.has(mine), "the rope does not slip out of the hand")
	var calm: float = me.global_position.x
	await wait(1.0)
	check(absf(me.global_position.x - calm) < 0.4, "standing still, the participant is not dragged about (%.2f m)" % absf(me.global_position.x - calm))

	# ---- 結ぶ ----
	var spot: Vector3 = me.global_position + Vector3(0.3, 0.6, 0.0)
	hands().h_tie_here.rpc_id(1, 0, spot)
	check(await until(func() -> bool: return not rig().holds.has(mine)), "the participant ties the end where they stand")
	await wait(1.2)
	reply = await request("where")
	await sees(reply["view"], ["holds", "rows"], "both peers agree on the new knot")
	check(float(reply["box_y"]) > y0 + 0.5, "the weight stays up (%.2f)" % float(reply["box_y"]))

	# ---- 切る ----
	id2 = rig().rows.keys()[0]
	var s: float = float(rig().rows[id2]["len"]) - 0.6
	hands().h_hold.rpc_id(1, str(id2), s)
	check(await until(func() -> bool: return rig().holds.has(mine)), "the participant holds the middle of the rope")
	reply = await request("cut", 1.0)
	await sees(reply["view"], ["holds", "rows"], "after the host cuts it, both peers agree")
	check(rig().holds.has(mine) and str(rig().holds[mine][0]).ends_with("b"), "the participant still holds their own side of the cut rope")
	hands().h_drop.rpc_id(1)
	check(await until(func() -> bool: return not rig().holds.has(mine)), "letting go")
	reply = await request("snapshot")
	await sees(reply["view"], ["holds"], "both peers agree that nobody holds it")

	# ---- 遠くから・角 ----
	reply = await request("corner")
	await sees(reply["view"], ["rows", "bends"], "both peers bend the rope over the same corners")
	check((reply["view"]["bends"] as Dictionary).size() == 1, "the rope goes over the box (%s)" % str(reply["view"]["bends"]))
	await request("far")
	await until(func() -> bool: return me.global_position.distance_to(base) > 9.0)
	hands().h_hold.rpc_id(1, str(int(reply["row"])), 1.0)
	reply = await request("snapshot")
	check((reply["view"]["holds"] as Dictionary).is_empty(), "a rope out of reach cannot be held")
