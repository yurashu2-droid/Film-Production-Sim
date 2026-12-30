extends "res://tests/pair_net_base.gd"
# 二人羽織（scripts/features/nininbaori.gd）の二人通信：
#   参加者が、どてらをホストに着せて、後ろに入る。だれがどこにいるかが、両方の画面で一致する /
#   ホストが歩くと、参加者は両方の画面で付いて行く / 前の人（ホスト）は物を持てず、後ろの人（参加者）は持てる /
#   参加者が抜けて入り直すと、後ろは空き、着ている人は、あとから来た画面でも着ている /
#   入れ替わり（前＝参加者・後ろ＝ホスト）：ホストが丼を口もとへ持って行き、参加者が食べる / 脱ぐと、物に戻る。
#   godot --headless --path godot res://tests/nininbaori_net_test.tscn -- --nininbaori-net-test-host      （参加者は -client）
const Look := preload("res://scripts/nini_look.gd")
const SPOT := Vector3(75.0, 0.1, 10.0)


func configure() -> void:
	prefix = "NININBAORI_NET"
	port = 24945
	flag = "nininbaori-net-test"
	budget = 80.0


func after_game() -> void:
	game.production.set_physics_process(false)


func nn() -> Node:
	return game.hooks.feature("nininbaori")


func robe() -> RigidBody3D:
	return nn().parts[0]


func view() -> Dictionary:
	var rows: Array = []
	for pid: int in nn().pairs:
		rows.append("%d:%d:%d" % [pid, int(nn().pairs[pid][0]), int(nn().pairs[pid][1])])
	return {"pairs": rows, "gone": bool(robe().absent)}


func box() -> RigidBody3D:
	return first("carton")


func host_action(action: String, _arg: Variant, who: int) -> Dictionary:
	var out := {}
	var pl: CharacterBody3D = game.players.get(who)
	match action:
		"stage":
			for p: Node in game.props.values():
				if p is RigidBody3D and p != robe() and (p as Node3D).global_position.distance_to(SPOT) < 6.0:
					(p as Node3D).global_position += Vector3(0, 0, 30)
			place(robe(), SPOT + Vector3(0.9, 0.1, -1.6))
			robe().set_fixed(false)
			crew_to(1, SPOT)
			crew_to(who, SPOT + Vector3(0, 0, -1.7))
			game.local_player().aim_yaw = PI
		"walk":
			# ホスト（前の人）が、自分の足で歩く
			var me: CharacterBody3D = game.local_player()
			var from: Vector3 = me.global_position
			var far := 0.0
			for i in 90:
				me.global_position += Vector3(0.03, 0, 0)
				await get_tree().physics_frame
				far = maxf(far, me.global_position.distance_to(pl.global_position))
			out["walked"] = me.global_position.distance_to(from)
			out["far"] = far
			out["at"] = me.global_position
		"where":
			out["mate"] = pl.global_position
			out["held"] = int(pl.held)
			out["layer"] = int(pl.collision_layer)
		"box":
			place(box(), game.local_player().global_position + Vector3(0, 0.1, 1.15))
			box().set_fixed(false)
			await frames(10)
		"front_grab":
			game.h_grab(box().pid)
			await frames(5)
			out["mine"] = int(game.local_player().held)
		"swap":
			# ホストが後ろへ。前は参加者
			if nn().pairs.has(robe().pid):
				nn().host_strip(robe().pid)
			await frames(10)
			nn().host_wear(robe(), who)
			crew_to(1, pl.global_position + Vector3(0, 0, -1.2))
			await frames(20)
			nn().h_enter(robe().pid)
			await frames(20)
			out["riding"] = game.local_player().vehicle_riding()
			out["near"] = game.local_player().global_position.distance_to(pl.global_position)
		"feed":
			var walk: Node = game.hooks.feature("walk_ins")
			var bowl: RigidBody3D = walk.bowl
			# 参加者は、まだこちらへ向き直っている途中かもしれないので、止まるのを待ってから、口の場所を見る
			await frames(60)
			var mouth: Vector3 = Look.face_at(pl.vis)[0]
			var ahead: Vector3 = pl.vis.global_basis.z.normalized()
			game.host_ev("walk_in", ["bowl", [true, 0], []])
			bowl.set_absent(false)
			bowl.restore([mouth + ahead * 0.32 - Vector3(0, 0.12, 0), Quaternion.IDENTITY, false])
			var me: Node = game.local_player()
			bowl.set_holder(1, Vector3.ZERO)
			me.held = bowl.pid
			game.host_ev("hold", [1, bowl.pid, game._hold_snapshot(me, bowl)])
			# 口もとに、置いたままにする（狙いは、別の確認で見る）
			bowl.freeze = true
			for i in 60:
				mouth = Look.face_at(pl.vis)[0]
				ahead = pl.vis.global_basis.z.normalized()
				bowl.global_position = mouth + ahead * 0.32 - Vector3(0, 0.12, 0)
				await get_tree().physics_frame
			out["near"] = nn()._bowl_near(who) != null
		"bites":
			out["bites"] = int(game.hooks.feature("walk_ins")._bites)
			var b: RigidBody3D = game.hooks.feature("walk_ins").bowl
			out["why"] = [int(game.local_player().held), int(b.holder), b.absent, b.global_position, Look.face_at(pl.vis)[0], view()["pairs"], pl.vis.current, pl.global_position]
	await frames(3)
	return out


func client_run() -> void:
	var reply: Dictionary = await request("hello")
	game.h_accept_job.rpc_id(1, job_of("kaiju"))
	check(await until(func() -> bool: return game.production.phase == 2), "the job starts on both peers")
	reply = await request("stage")
	var me: CharacterBody3D = game.local_player()
	var mine := int(me.peer_id)
	check(await until(func() -> bool: return me.global_position.distance_to(SPOT + Vector3(0, 0, -1.7)) < 1.0), "the participant stands by the host")

	# ---- 着せて、入る ----
	game.h_grab.rpc_id(1, robe().pid)
	check(await until(func() -> bool: return me.held == robe().pid), "the participant picks up the robe")
	nn().h_wear.rpc_id(1, robe().pid, 1)
	reply = await request("snapshot")
	check(reply["view"]["pairs"] == ["%d:1:0" % robe().pid], "the participant puts it on the host")
	nn().h_enter.rpc_id(1, robe().pid)
	reply = await request("snapshot")
	check(reply["view"]["pairs"] == ["%d:1:%d" % [robe().pid, mine]], "the participant slips into the back")
	await sees(reply["view"], ["pairs", "gone"], "both peers agree: who is in front, who is behind")
	check(await until(func() -> bool: return me.vehicle_riding() and me.first_person), "the participant's own legs are switched off, seen from inside")

	# ---- 付いて行く ----
	reply = await request("walk")
	check(float(reply["walked"]) > 2.0 and float(reply["far"]) < 1.1, "on the host: the back follows the front (%.1f m walked, %.2f m apart at most)" % [reply["walked"], reply["far"]])
	var goal: Vector3 = reply["at"]
	check(await until(func() -> bool: return me.global_position.distance_to(goal) < 0.8), "on the participant's screen too, they end up behind the host")
	reply = await request("where")
	check((reply["mate"] as Vector3).distance_to(me.global_position) < 0.35 and int(reply["layer"]) == 0, "both peers put the back at the same place (%.2f m)" % (reply["mate"] as Vector3).distance_to(me.global_position))

	# ---- 手は、後ろの人の物 ----
	await request("box")
	reply = await request("front_grab")
	check(int(reply["mine"]) == 0, "the front (host) cannot grab")
	check(await until(func() -> bool: return box().global_position.distance_to(me.global_position) < 2.6), "the box arrives")
	game.h_grab.rpc_id(1, box().pid)
	check(await until(func() -> bool: return me.held == box().pid), "the back grabs over the front's shoulders")
	reply = await request("where")
	check(int(reply["held"]) == box().pid, "the host sees it in the back's hands")
	check(await until(func() -> bool: return nn()._exempt.has(box().pid)), "what the back holds does not push the front")
	game.h_release.rpc_id(1)
	check(await until(func() -> bool: return me.held == 0), "and lets go of it")

	# ---- 抜けて、入り直す ----
	await rejoin()
	me = game.local_player()
	mine = int(me.peer_id)
	reply = await request("snapshot")
	check(reply["view"]["pairs"] == ["%d:1:0" % robe().pid], "when the back leaves the game, the back is empty")
	check(await sees(reply["view"], ["pairs", "gone"], "a late joiner sees the host still wearing it", LATE), "late join")
	check(await until(func() -> bool: return nn()._looks.has(robe().pid)), "the robe is drawn for the late joiner")

	# ---- 入れ替わり：前＝参加者、後ろ＝ホスト ----
	reply = await request("swap")
	check(reply["view"]["pairs"] == ["%d:%d:1" % [robe().pid, mine]] and bool(reply["riding"]) and float(reply["near"]) < 0.9, "swapped: the participant in front, the host behind (%.2f m)" % reply["near"])
	await sees(reply["view"], ["pairs", "gone"], "both peers agree after the swap")
	check(not me.vehicle_riding(), "the participant walks on their own legs")
	reply = await request("feed")
	check(bool(reply["near"]), "the host's hands bring the bowl to the participant's mouth")
	check(await until(func() -> bool: return str(nn().action(me, false).get("do", "")) == "eat"), "the participant is told they can eat")
	nn().h_eat.rpc_id(1)
	reply = await request("bites")
	check(int(reply["bites"]) == 1, "one bite")
	print(prefix, "_INFO bowl ", reply["why"], " mine ", nn()._bowl_near(mine), " ", game.players[1].held, " ", game.hooks.feature("walk_ins").bowl.global_position, " ", Look.face_at(me.vis)[0], me.global_position)
	check(await until(func() -> bool: return int(game.hooks.feature("walk_ins")._bites) == 1), "the bowl is emptier on both screens")

	# ---- 脱ぐ ----
	nn().h_strip.rpc_id(1, robe().pid)
	reply = await request("snapshot")
	check((reply["view"]["pairs"] as Array).is_empty() and not bool(reply["view"]["gone"]), "the front takes it off")
	await sees(reply["view"], ["pairs", "gone"], "both peers agree: nobody wears it, and the robe is back")
	check(await until(func() -> bool: return not nn()._looks.has(robe().pid)), "nothing is left on the bodies")
