extends "res://tests/parody_car_test.gd"
# 髪がなびく車のCM：車に貼って走る（pass）。関係のない物に貼って、よそを向いた画では撮れない（wind）
#   godot --headless --path godot --fixed-fps 60 --script res://tests/tape_car_test.gd
var tape: Node
var cams: Array


func label() -> String:
	return "TAPECAR"


func stick(cam: RigidBody3D, from: Vector3, to: Vector3) -> bool:
	var was := me.global_position
	me.global_position = Vector3(from.x, maxf(from.y - 1.5, 0.05), from.z)
	await frames(2)
	if cam.holder == 0:
		place(cam, from)
		game.h_grab(cam.pid)
	tape.h_tape(from, (to - from).normalized(), Vector3.FORWARD)
	await frames(2)
	me.global_position = was
	await frames(2)
	return tape.is_taped(cam)


func prepare() -> void:
	await super()
	tape = game.hooks.feature("tape_cam")
	cams = game.camera_switcher.cameras
	rig.fans.clear()
	# 二人に背を向けた箱に貼る
	var box: RigidBody3D = game.stage.spawn("carton", C + Vector3(3.6, 0.05, 3.0), 0.0)
	await frames(10)
	check(await stick(cams[1], box.center_global() + Vector3(0.0, 0.3, 1.5), box.center_global()), "関係のない箱に貼れる")


func during(t: int) -> void:
	if t == 0:
		await frames(40)
		game.select_program_camera(cams[1].pid)
		rig.host_fan(fan, -1.0)
		await frames(120)
		check(not beats.lit[0], "二人を写したあとでも、だれも写っていない画では撮れない（%s）" % beats._top_reason(0))
		game.select_program_camera(cams[0].pid)
	elif t == 1:
		var at: Vector3 = bus.center_global()
		check(await stick(cams[2], at + Vector3(1.4, 0.5, 0.0), at), "車に貼れる（%s）" % tape.key(cams[2]))
		game.select_program_camera(cams[1].pid)
		await run_bus(60)
		check(not beats.lit[1], "車の写っていない画では、撮れない")
		place(bus, C + Vector3(-3.5, 0.05, 1.2), PI * 0.5)
		await frames(20)
		if not tape.is_taped(cams[2]):
			await stick(cams[2], bus.center_global() + Vector3(1.4, 0.5, 0.0), bus.center_global())
		game.select_program_camera(cams[2].pid)
		await run_bus(150)
		check(beats.lit[1] and game.program_camera() == cams[2], "車に貼ったカメラで走ると、撮れる")


func run_bus(count: int) -> void:
	for i in count:
		if beats.lit[1]:
			return
		bus.linear_velocity = Vector3(minf(3.0, 0.2 + 0.08 * float(i)), bus.linear_velocity.y, 0.0)
		bus.sleeping = false
		await physics_frame
