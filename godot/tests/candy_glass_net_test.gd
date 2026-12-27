extends "res://tests/pair_net_base.gd"
# 飴ガラスの二人通信：参加者が走って突っこむ（止まらずに割れて抜ける・両方の画面で同じ割れ方）・板をはめ直す・投げた物で割れる・途中から入った人にも見える
#   godot --headless --path godot res://tests/candy_glass_net_test.tscn -- --candy-glass-net-test-host   （参加者は -client）
func configure() -> void:
	prefix = "CANDY_GLASS_NET"
	port = 24942
	flag = "candy-glass-net-test"
	budget = 60.0


func glass() -> Node:
	return game.hooks.feature("candy_glass")


func view() -> Dictionary:
	var g := glass()
	var seeds: Array = g.lying.map(func(a: Array) -> int: return int(a[4]))
	seeds.sort()
	var gone: Array = g.gone.keys()
	gone.sort()
	return {"inside": g.inside, "gone": gone, "seeds": seeds, "teeth": g._teeth.mesh != null}


func host_action(action: String, _arg: Variant, who: int) -> Dictionary:
	var g := glass()
	var x: Transform3D = g._opening()
	match action:
		"start":
			crew_to(1, x * Vector3(3.0, -1.0, 4.0))
			crew_to(who, x * Vector3(0, -1.0, 3.4), atan2(x.basis.z.x, x.basis.z.z))
			await wait(0.4)
		"fake":
			# 遠くから「割った」と言われても、割れない
			crew_to(who, x * Vector3(0, -1.0, 9.0), atan2(x.basis.z.x, x.basis.z.z))
			await wait(0.4)
		"pane":
			crew_to(who, x * Vector3(0, -1.0, 2.2), atan2(x.basis.z.x, x.basis.z.z))
			g.panes[1].restore([x * Vector3(0, 0.1, 1.2), Quaternion(x.basis), false])
			await wait(0.3)
		"throw":
			crew_to(who, x * Vector3(-3.0, -1.0, 3.0))
			var bag: RigidBody3D = game.stage.spawn("sandbag", x * Vector3(0, 0.1, 1.6), 0.0)
			await frames(1)
			bag.launch(x * Vector3(0, 0.1, 1.6), -x.basis.z * 6.0 + Vector3.UP * 0.8, Vector3.ZERO)
			await wait(0.8)
		"morning":
			g.hook_office_ready()
			await wait(0.4)
	return {}


func client_run() -> void:
	var g := glass()
	var me: Node3D = game.local_player()
	check(await until(func() -> bool: return g.inside == g.panes[0].pid and g.panes[0].absent, WAIT), "the participant sees the window with its pane")
	var reply: Dictionary = await request("start")
	var x: Transform3D = g._opening()
	check(await until(func() -> bool: return me.global_position.distance_to(x * Vector3(0, -1.0, 3.4)) < 0.4, WAIT), "the participant stands in front of the window")
	me.aim_yaw = atan2(x.basis.z.x, x.basis.z.z)
	me.aim_pitch = 0.0
	Input.action_press("move_forward")
	Input.action_press("run")
	var slowest := 99.0
	var through := false
	for i in 200:
		await get_tree().physics_frame
		var z: float = (x.affine_inverse() * me.global_position).z
		if z < 0.7 and z > -0.7:
			slowest = minf(slowest, Vector2(me.velocity.x, me.velocity.z).length())
		if z < -0.8:
			through = true
			break
	Input.action_release("move_forward")
	Input.action_release("run")
	check(through and slowest > 3.6, "the participant bursts through without stopping (slowest %.1f m/s)" % slowest)
	check(g.inside == 0 and g._bursts.size() == 1, "it broke once on the participant's own screen")
	await wait(0.6)
	reply = await request("none")
	check(await sees(reply["view"], ["inside", "gone", "seeds", "teeth"], "both screens have the same shards"), "agree")
	check(g._bursts.size() == 1, "the same break is not drawn twice")
	# はめ直す
	reply = await request("pane")
	x = g._opening()
	await until(func() -> bool: return me.global_position.distance_to(x * Vector3(0, -1.0, 2.2)) < 0.4, WAIT)
	me.aim_yaw = atan2(x.basis.z.x, x.basis.z.z)
	game.h_grab.rpc_id(1, g.panes[1].pid)
	check(await until(func() -> bool: return int(me.held) == int(g.panes[1].pid), WAIT), "the participant holds a spare pane")
	await wait(0.3)
	check(g.hook_f(me), "F fits it into the frame")
	check(await until(func() -> bool: return g.inside == g.panes[1].pid and int(me.held) == 0 and g._teeth.mesh == null, WAIT), "the window is whole again")
	# 途中から
	await rejoin()
	g = glass()
	me = game.local_player()
	check(await until(func() -> bool: return g.inside == g.panes[1].pid and g.gone.size() == 1 and g._bursts.size() == 1, LATE), "a late joiner sees the new pane and the old shards")
	# うその知らせ
	reply = await request("fake")
	g.h_rush.rpc_id(1, g.inside, g._opening().origin, Vector3(0, 0, -5), 123456)
	await wait(0.5)
	reply = await request("none")
	check(int(reply["view"]["inside"]) == int(g.panes[1].pid), "the host ignores a break from far away")
	# 投げた物
	reply = await request("throw")
	check(await sees(reply["view"], ["inside", "gone", "seeds", "teeth"], "a thrown bag breaks it on both screens"), "agree")
	check(g.inside == 0 and g.gone.size() == 2, "two panes are gone")
	reply = await request("morning")
	check(await sees(reply["view"], ["inside", "gone", "seeds", "teeth"], "next morning everything is back"), "agree")
	check(g.gone.is_empty() and g._bursts.is_empty(), "no shards left")
