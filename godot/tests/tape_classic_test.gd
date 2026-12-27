extends "res://tests/tape_scene_base.gd"
# 場面の列の無い、3場面の台本（怪獣映画）でも、貼ったカメラで撮れる：怪獣の目線（1）・顔と顔の切り返しの背後で爆発（2）・背中と全景（3）
#   godot --headless --path godot --fixed-fps 60 --script res://tests/tape_classic_test.gd


func label() -> String:
	return "TAPECLASSIC"


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.input_locked = true
	while not game.startup_complete:
		await process_frame
	await frames(10)
	flow = game.production
	beats = game.beats
	S = game.S
	me = game.local_player()
	flow.day = 2
	var job := -1
	for i in flow.JOBS.size():
		if flow.JOBS[i]["script"] == "kaiju" and job < 0:
			job = i
	game.h_accept_job(job)
	await frames(20)
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await frames(490)
	check(flow.phase == 4 and game.judge.story == "kaiju" and game.judge.beats == null, "3場面の台本で、現場にいる")
	ready_cams()
	var monster: RigidBody3D = of_kind("tomato_monster")
	var boom: RigidBody3D = of_kind("boomflat")
	place(monster, Vector3(0.9, 0.05, 4.4), PI)
	place(boom, Vector3(1.2, 0.05, -4.2))
	for i in 3:
		game.stage.spawn("carton", Vector3(-1.4 + 2.2 * i, 0.05, -2.4), 0.0)
	game.actors[0].mark.restore([Vector3(0.6, 0.05, 0.0), Quaternion.IDENTITY, false])
	game.actors[1].mark.restore([Vector3(1.9, 0.05, 0.3), Quaternion.IDENTITY, false])
	for i in 2:
		place(game.spots[i], Vector3(-2.2 + 6.0 * i, 0.05, 4.4), PI)
	me.global_position = Vector3(5.5, 0.1, 8.0)
	game.h_standby()
	await frames(60)
	for i in 2:
		game._aim_spot(game.spots[i], game.actors[i].global_position + Vector3(0, 1.2, 0))
		game.spots[i].level = 3
	var top: Vector3 = monster.center_global() + Vector3(0, monster.half.y * 0.4, 0)
	check(await stick(cams[0], top + Vector3(0, 0.3, -1.6), top), "怪獣に貼れる")
	await turn(cams[0], Vector3(1.0, 0.6, -0.6), 75.0)
	use(cams[0])
	game.h_take()
	await frames(200)
	check(game.state == S.TAKE, "本番が始まった")
	game.h_cue(1)
	await frames(200)
	dump("1")
	check(game.judge.passed()[0], "1：怪獣の目線で撮れる（%s）" % game.judge._top_reason(0))
	# 2：顔と顔を切り返して、後ろで爆発
	var both_ok := true
	for k in 2:
		both_ok = await stick_on(cams[1 + k], game.actors[k], true, 0.9) and tape.way(cams[1 + k]) == "face" and both_ok
	check(both_ok, "二人の顔に貼れる")
	use(cams[1])
	await frames(30)
	game.h_cue(2)
	await frames(24)
	use(cams[2])
	await frames(110)
	dump("2")
	check(game.judge.passed()[1], "2：顔と顔の切り返しで、背後の爆発が撮れる（%s）" % game.judge._top_reason(1))

	print("TAPECLASSIC_TEST_FAIL" if failed else "TAPECLASSIC_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)
