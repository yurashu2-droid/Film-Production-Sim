extends "res://tests/pair_net_base.gd"
# 殺陣（scripts/features/fight.gd）の二人通信：
#   参加者が、ホストの体をなぐるふり → ホストの画面でも参加者が振っていて、ホストに「なぐられる」が届く /
#   ホストが参加者をなぐるふり → 参加者の画面に届き、参加者が Space で吹っ飛ぶ。両方の画面で後ろへ動き、ホストの記録に「吹っ飛んだ」が残る
#   godot --headless --path godot res://tests/fight_net_test.tscn -- --fight-net-test-host      （参加者は -client）

const SPOT := Vector3(-7.5, 0.0, -1.5)   # 軽トラ HOME から見た、広い場所


func configure() -> void:
	prefix = "FIGHT_NET"
	port = 24931
	flag = "fight-net-test"
	budget = 80.0


func after_game() -> void:
	game.production.set_physics_process(false)


func fight() -> Node:
	return game.hooks.feature("fight")


func parkour() -> Node:
	return game.hooks.feature("parkour")


func at() -> Vector3:
	return game.production.HOME_TRUCK + SPOT


func view() -> Dictionary:
	return {}


func host_action(action: String, _arg: Variant, who: int) -> Dictionary:
	var out := {}
	match action:
		"cast":
			# 参加者が、なぐられる役（B）・ホストが、なぐる役（A）。場面2「当てないパンチ」を始める
			game.hooks.feature("stand_ins").h_cast_actor("player", 1, 0)
			await frames(10)
			game.beats.set_physics_process(false)          # 現場へは行かないので、場面を閉じる片付けは止めておく
			game.beats._enter(1, false)
			game.beats._broadcast()
			out["ok"] = true
		"stage":
			crew_to(1, at() + Vector3(0.0, 0.1, 0.0))
			crew_to(who, at() + Vector3(1.6, 0.1, 0.0))
		"was_hit":
			# 参加者が振ったのが、ホストに届くまで待つ
			for i in 120:
				if not fight()._swings.is_empty():
					break
				await get_tree().physics_frame
			out["swing"] = (fight()._swings as Array).map(func(s: Dictionary) -> Array: return [int(s.by), int(s.to), str(s.what)])
			out["threat"] = int((fight()._threat as Dictionary).get("by", 0))
			out["pose"] = parkour().now(who)
			await frames(70)
		"swing":
			var me: CharacterBody3D = game.local_player()
			var to: Node3D = game.players[who]
			var way: Vector3 = (to.global_position - me.global_position) * Vector3(1, 0, 1)
			way = way.normalized()
			var fist: Vector3 = fight()._aim(me, to, way)
			out["swung"] = parkour().act(me, "upper", [fist, fist], 1.0, way, atan2(way.x, way.z), who)
		"result":
			await until(func() -> bool: return (fight().log as Array).any(func(o: Dictionary) -> bool: return int(o.by) == 1), 5.0)
			out["log"] = (fight().log as Array).map(func(o: Dictionary) -> Array: return [int(o.by), int(o.to), str(o.react)])
			out["x"] = (game.players[who] as Node3D).global_position.x - at().x
	await frames(3)
	return out


func client_run() -> void:
	var flow: Node = game.production
	await request("hello")
	game.h_accept_job.rpc_id(1, job_of("kungfu"))
	check(await until(func() -> bool: return flow.phase == 2), "the job starts on both peers")
	var reply: Dictionary = await request("stage")
	var me: CharacterBody3D = game.local_player()
	var mine := int(me.peer_id)
	check(await until(func() -> bool: return me.global_position.distance_to(at() + Vector3(1.6, 0.1, 0)) < 0.8 and (game.players[1] as Node3D).global_position.distance_to(at()) < 0.8), "both stand face to face")
	me.rotation.y = PI * 0.5
	me.aim_yaw = PI * 0.5
	await frames(20)
	# ---- 参加者の画面でも、向き合うと、視点が肩の横へずれる（役と場面は、ホストから届いた物で決まる）
	game.hooks.feature("stand_ins").h_cast_actor.rpc_id(1, "player", mine, 1)
	reply = await request("cast")
	check(await until(func() -> bool: return game.beats.scene == 1 and fight()._role_of(mine) == 1, 5.0), "the scene and the role reach the participant (scene %d, role %d)" % [game.beats.scene, fight()._role_of(mine)])
	me.aim_yaw = PI * 0.5
	check(await until(func() -> bool: return fight()._shift > 0.8, 4.0), "the participant's own view slides beside the shoulder (%.2f m)" % fight()._shift)
	# ---- 参加者が、振る
	check(fight().facing(me) == 1, "the participant faces the host")
	check(game.world_click(), "a click with empty hands throws a punch")
	check(parkour().mode == "punch", "the punch shows at once on the participant's own screen")
	reply = await request("was_hit")
	check(reply["swing"] == [[mine, 1, "punch"]] and int(reply["threat"]) == mine, "the host sees who swings at whom: %s" % str(reply["swing"]))
	check(not (reply["pose"] as Array).is_empty() and str(reply["pose"][0]) == "punch", "the participant's body swings on the host's screen too")
	# ---- ホストが、振る
	await frames(20)
	var from: float = me.global_position.x
	reply = await request("swing")
	check(bool(reply["swung"]), "the host swings back")
	check(await until(func() -> bool: return int((fight()._threat as Dictionary).get("by", 0)) == 1, 3.0), "the participant is told a fist is coming")
	await until(func() -> bool: return (fight()._threat as Dictionary).is_empty() or fight()._clock >= float(fight()._threat.hit) - 0.03, 3.0)   # こぶしが届く瞬間に合わせる
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	check(parkour().mode == "blown", "Space throws the participant backwards")
	reply = await request("result")
	check(me.global_position.x - from > 1.2, "the participant flies back %.2f m" % (me.global_position.x - from))
	check(absf(float(reply["x"]) - (me.global_position.x - at().x)) < 0.4, "the host sees the same place (%.2f / %.2f)" % [float(reply["x"]), me.global_position.x - at().x])
	check((reply["log"] as Array).any(func(o: Array) -> bool: return int(o[0]) == 1 and int(o[1]) == mine and str(o[2]) == "blown"), "the host records it: %s" % str(reply["log"]))
