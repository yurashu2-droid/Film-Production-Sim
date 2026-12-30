extends "res://tests/tape_scene_base.gd"
# 隕石が落ちてくる：転がる物と、逃げる役者に貼って、切り返す（chase）。大岩の予告編とちがい、撮れると録画が止まる台本
#   godot --headless --path godot --fixed-fps 60 --script res://tests/tape_meteor_test.gd
var ball: RigidBody3D


func title() -> String:
	return "隕石が落ちてくる（パニック大作）"


func label() -> String:
	return "TAPEMETEOR"


func targets() -> Array:
	return [2]


func accept(job: int) -> void:
	await super(job)
	game.h_open_order()
	game.h_order_set("boulder", 1)
	game.h_order_confirm()
	await frames(10)
	ball = game.hooks.feature("boulder").rock


func prepare() -> void:
	ready_cams()
	for aid in 2:
		set_mark(aid, 1, C + Vector3(-1.6, 0.05, -1.5 + 1.2 * aid))
		set_mark(aid, 2, C + Vector3(4.4, 0.05, -1.5 + 1.2 * aid))
	await aim_camera(C + Vector3(2.0, 0.05, 6.0), C + Vector3(1.6, 0.8, -1.0), 60.0)
	await light(C + Vector3(1.0, 0, -1.0))


func chase(first: RigidBody3D, second: RigidBody3D) -> void:
	for i in 400:
		if beats._all("beat_walking") and game.actors[0].global_position.distance_to(beats.spot(0, 1)) < 1.2:
			break
		await physics_frame
	use(first)
	var from: Vector3 = Vector3(minf(game.actors[0].global_position.x, game.actors[1].global_position.x) - 3.0, C.y + 0.05, C.z - 0.9)
	ball.launch(from, Vector3(3.8, 0, 0), Vector3(0, 0, -4.9))
	await frames(32)
	use(second)
	await until_lit(2, 60)
	place(ball, C + Vector3(-5.6, 0.05, -0.9))
	for i in 400:
		if not game.actors[0].is_flat() and not game.actors[1].is_flat():
			break
		await physics_frame


func before(_t: int) -> void:
	# 貼っていない2台：役者だけ・隕石だけ
	await aim_cam(cams[1], C + Vector3(4.2, 0.05, 3.6), C + Vector3(4.2, 0.9, -0.9), 38.0)
	await aim_cam(cams[2], C + Vector3(-2.6, 0.05, 4.6), C + Vector3(-1.6, 0.5, -0.9), 30.0)


func during(_t: int) -> void:
	await chase(cams[2], cams[1])
	use(cams[2])
	check(not beats._half_taped and not beats.lit[2], "貼っていない2台で、隕石だけ・役者だけを切り返しても、撮れない（%.2f・%s）" % [beats._acc[2], beats._top_reason(2)])
	await again()
	await frames(80)
	check(await stick_on(cams[1], game.actors[0], true), "逃げる人の顔に貼れる")
	var mid: Vector3 = ball.center_global()
	check(await stick(cams[2], mid + Vector3(1.8, 0.8, 0.2), mid), "隕石に貼れる")
	await again()
	await chase(cams[1], cams[2])
	print("HALVES 貼る ", beats._halves, " ", beats._half_taped)
	check(beats._half_taped and bool(beats.lit[2]), "顔と隕石を切り返すと、撮れる（逃げる側 %.2f・迫る側 %.2f）" % beats._halves)
