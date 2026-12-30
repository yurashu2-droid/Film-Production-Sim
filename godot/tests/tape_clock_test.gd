extends "res://tests/parody_noodle_test.gd"
# カップ麺の3分：鳴る時計に貼って、時計の目線で待つ二人を撮る（ring）
#   godot --headless --path godot --fixed-fps 60 --script res://tests/tape_clock_test.gd


func label() -> String:
	return "TAPECLOCK"


func targets() -> Array:
	return [1]


func before(t: int) -> void:
	await super(t)
	place(of_kind("timer"), C + Vector3(0.0, 0.05, 1.8))
	await frames(10)
	for i in 2:
		place(game.spots[i], C + Vector3(-2.4 + 4.8 * i, 0.05, 3.4), PI)
	await frames(10)
	for i in 2:
		game._aim_spot(game.spots[i], C + Vector3(0, 1.3, -1.0))
		game.spots[i].level = 3


func during(t: int) -> void:
	if t != 1:
		return
	var tape: Node = game.hooks.feature("tape_cam")
	var cam: RigidBody3D = game.camera_switcher.cameras[1]
	var clock: RigidBody3D = of_kind("timer")
	var from: Vector3 = clock.center_global() + Vector3(0, 0.15, -1.0)
	me.global_position = Vector3(from.x, 0.05, from.z)
	place(cam, from)
	game.h_grab(cam.pid)
	tape.h_tape(from, (clock.center_global() - from).normalized(), Vector3.FORWARD)
	me.global_position = C + Vector3(4.5, 0.1, 7.0)
	await frames(3)
	check(tape.rides(cam, clock), "時計に貼れる")
	# のぞいて、向きを直す
	var d: Vector3 = cam.global_basis.orthonormalized().inverse() * (C + Vector3(0, 0.9, -1.0) - cam.view_cam.global_position)
	cam.cam_yaw = atan2(-d.x, -d.z)
	cam.cam_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	game.select_program_camera(cam.pid)
	await frames(30)
	var f: Dictionary = game.judge.frame
	print("CLOCK cam ", (cam.view_cam.global_position - C).snapped(Vector3.ONE * 0.1), " dir ", cam.shoot_dir().snapped(Vector3.ONE * 0.1), " A ", (game.actors[0].global_position - C).snapped(Vector3.ONE * 0.1),
		" ", (f["actors"] as Array).slice(0, 2).map(func(d: Dictionary) -> Array: return [d["in"], d["seen"], d["size"], d["lit"]]), " left ", rig.timers)
