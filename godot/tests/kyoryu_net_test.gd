extends "res://tests/pair_net_base.gd"
# 2人で入る恐竜の着ぐるみ（scripts/kyoryu.gd・features/nininbaori.gd）の二人通信：
#   参加者が、ホストに着せて、後ろに入る。だれがどこにいるかが、両方の画面で一致する /
#   ホストが歩くと、参加者は（何も押さなくても）引っぱられて付いて行く / 伸びすぎると、両方の画面でばちんと戻る /
#   参加者のしっぽで、ホストの画面の物も飛ぶ / 後ろの人は物を持てない / 抜けて入り直しても、着ているのが見える /
#   入れ替わり（前＝参加者）：参加者が口で物をくわえ、がおーと言える / 脱ぐと、物に戻る。
#   godot --headless --path godot res://tests/kyoryu_net_test.tscn -- --kyoryu-net-test-host      （参加者は -client）
const SPOT := Vector3(75.0, 0.1, 10.0)


func configure() -> void:
	prefix = "KYORYU_NET"
	port = 24946
	flag = "kyoryu-net-test"
	budget = 80.0


func after_game() -> void:
	game.production.set_physics_process(false)


func nn() -> Node:
	return game.hooks.feature("nininbaori")


func suit() -> RigidBody3D:
	return nn().parts[1]


func box() -> RigidBody3D:
	return first("carton")


func view() -> Dictionary:
	var rows: Array = []
	for pid: int in nn().pairs:
		rows.append("%d:%d:%d" % [pid, int(nn().pairs[pid][0]), int(nn().pairs[pid][1])])
	return {"pairs": rows, "gone": bool(suit().absent)}


func host_action(action: String, _arg: Variant, who: int) -> Dictionary:
	var out := {}
	var pl: CharacterBody3D = game.players.get(who)
	var me: CharacterBody3D = game.local_player()
	match action:
		"stage":
			for p: Node in game.props.values():
				if p is RigidBody3D and p != suit() and (p as Node3D).global_position.distance_to(SPOT) < 8.0:
					(p as Node3D).global_position += Vector3(0, 0, 40)
			place(suit(), SPOT + Vector3(0.9, 0.1, -1.6))
			suit().set_fixed(false)
			crew_to(1, SPOT)
			crew_to(who, SPOT + Vector3(0, 0, -1.7))
			me.aim_yaw = PI
		"walk":
			# ホスト（前の人）が、自分の足で歩く。参加者は、何も押していない
			var from: Vector3 = me.global_position
			var far := 0.0
			me.aim_yaw = PI
			Input.action_press("move_forward")
			for i in 120:
				await get_tree().physics_frame
				far = maxf(far, me.global_position.distance_to(pl.global_position))
			Input.action_release("move_forward")
			await frames(20)
			out["walked"] = me.global_position.distance_to(from)
			out["far"] = far
			out["at"] = me.global_position
		"dash":
			var pops := 0
			for i in 50:
				me.global_position += Vector3(0, 0, 0.075)
				await get_tree().physics_frame
				pops = maxi(pops, 1 if float(nn().dino._wait.get(suit().pid, 0.0)) > 0.0 else 0)
			out["popped"] = pops
		"where":
			out["mate"] = pl.global_position
			out["held"] = int(pl.held)
		"box_behind":
			var back: Vector3 = pl.global_position - (pl.vis as Node3D).global_basis.z.normalized() * 1.45
			place(box(), back + Vector3(0, 0.05, 0))
			box().set_fixed(false)
			await frames(20)
			out["at"] = box().global_position
		"box":
			out["at"] = box().global_position
		"box_front":
			place(box(), pl.global_position + (pl.vis as Node3D).global_basis.z.normalized() * 1.4 + Vector3(0, 0.1, 0))
			box().set_fixed(false)
			await frames(10)
		"back_grab":
			game.h_grab(box().pid)
			await frames(5)
			out["mine"] = int(me.held)
		"swap":
			if nn().pairs.has(suit().pid):
				nn().host_strip(suit().pid)
			await frames(10)
			nn().host_wear(suit(), who)
			crew_to(1, pl.global_position + Vector3(0, 0, -0.9))
			await frames(20)
			nn().h_enter(suit().pid)
			await frames(20)
		"voice":
			out["cool"] = float(nn().dino._hoarse.get(suit().pid, 0.0))
	await frames(3)
	return out


func client_run() -> void:
	var reply: Dictionary = await request("hello")
	game.h_accept_job.rpc_id(1, job_of("kaiju"))
	check(await until(func() -> bool: return game.production.phase == 2), "the job starts on both peers")
	await request("stage")
	var me: CharacterBody3D = game.local_player()
	var mine := int(me.peer_id)
	check(await until(func() -> bool: return me.global_position.distance_to(SPOT + Vector3(0, 0, -1.7)) < 1.0), "the participant stands by the host")

	# ---- 着せて、入る ----
	game.h_grab.rpc_id(1, suit().pid)
	check(await until(func() -> bool: return me.held == suit().pid), "the participant picks up the costume")
	nn().h_wear.rpc_id(1, suit().pid, 1)
	nn().h_enter.rpc_id(1, suit().pid)
	reply = await request("snapshot")
	check(reply["view"]["pairs"] == ["%d:1:%d" % [suit().pid, mine]], "the participant puts it on the host and climbs in behind")
	await sees(reply["view"], ["pairs", "gone"], "both peers agree: who is the front, who is the back")
	check(await until(func() -> bool: return me.first_person and nn()._looks.has(suit().pid) and nn()._looks[suit().pid].dome != null), "the back looks out from inside the cloth")
	check(not me.vehicle_riding(), "the back still walks on their own legs")

	# ---- 引っぱられる ----
	reply = await request("walk")
	var goal: Vector3 = reply["at"]
	check(float(reply["walked"]) > 1.0 and await until(func() -> bool: return me.global_position.distance_to(goal) < 1.35), "standing still, the back is dragged along (%.2f m walked, %.2f m behind)" % [reply["walked"], me.global_position.distance_to(goal)])
	reply = await request("where")
	check((reply["mate"] as Vector3).distance_to(me.global_position) < 0.35, "both peers put the back at the same place (%.2f m)" % (reply["mate"] as Vector3).distance_to(me.global_position))
	reply = await request("dash")
	check(int(reply["popped"]) == 1, "when the front dashes off, it stretches and snaps")
	check(await until(func() -> bool: return str(me.vis.face) == "shock" or me.global_position.distance_to(game.players[1].global_position) < 1.5), "and the back is thrown forward on their own screen")
	reply = await request("snapshot")
	check(reply["view"]["pairs"] == ["%d:1:%d" % [suit().pid, mine]], "still in the costume")

	# ---- しっぽ ----
	await frames(60)
	me.aim_yaw = float((me.vis as Node3D).global_rotation.y) + PI
	reply = await request("box_behind")
	var from: Vector3 = reply["at"]
	nn().h_tail.rpc_id(1)
	await frames(60)
	reply = await request("box")
	check((reply["at"] as Vector3).distance_to(from) > 0.4, "the participant's tail sweeps the host's box away (%.2f m)" % (reply["at"] as Vector3).distance_to(from))
	check(await until(func() -> bool: return box().global_position.distance_to(reply["at"]) < 0.4), "and it lands at the same place on both screens")
	game.h_grab.rpc_id(1, box().pid)
	await frames(20)
	reply = await request("where")
	check(int(reply["held"]) == 0, "the back cannot pick things up")

	# ---- 抜けて、入り直す ----
	await rejoin()
	me = game.local_player()
	mine = int(me.peer_id)
	reply = await request("snapshot")
	check(reply["view"]["pairs"] == ["%d:1:0" % suit().pid], "when the back leaves the game, the back is empty")
	check(await sees(reply["view"], ["pairs", "gone"], "a late joiner sees the host still wearing it", LATE), "late join")
	check(await until(func() -> bool: return nn()._looks.has(suit().pid)), "the dinosaur is drawn for the late joiner")

	# ---- 入れ替わり：前＝参加者、後ろ＝ホスト ----
	reply = await request("swap")
	check(reply["view"]["pairs"] == ["%d:%d:1" % [suit().pid, mine]], "swapped: the participant in front, the host behind")
	await sees(reply["view"], ["pairs", "gone"], "both peers agree after the swap")
	await request("box_front")
	reply = await request("back_grab")
	check(int(reply["mine"]) == 0, "the host has no hands in the back")
	check(await until(func() -> bool: return box().global_position.distance_to(me.global_position) < 2.2), "the box arrives")
	game.h_grab.rpc_id(1, box().pid)
	check(await until(func() -> bool: return me.held == box().pid), "the participant bites the box")
	await frames(40)
	var look: Node3D = nn()._looks[suit().pid]
	check(look.mouth_at.distance_to(box().center_global()) < 0.8, "the jaws are at the box (%.2f m)" % look.mouth_at.distance_to(box().center_global()))
	game.h_release.rpc_id(1)
	check(await until(func() -> bool: return me.held == 0), "and lets go of it")
	nn().h_roar.rpc_id(1)
	reply = await request("voice")
	check(float(reply["cool"]) > 0.0, "the participant roars")

	# ---- 脱ぐ ----
	nn().h_strip.rpc_id(1, suit().pid)
	reply = await request("snapshot")
	check((reply["view"]["pairs"] as Array).is_empty() and not bool(reply["view"]["gone"]), "the front takes it off")
	await sees(reply["view"], ["pairs", "gone"], "both peers agree: nobody wears it, and it is back")
	check(await until(func() -> bool: return not nn()._looks.has(suit().pid)), "nothing is left on the bodies")
