extends "res://tests/tape_scene_base.gd"
# 怪獣、段ボールの街に現る・完全版（止めずに撮る）：怪獣に貼る（appear・topple）
#   godot --headless --path godot --fixed-fps 60 --script res://tests/tape_kaiju_test.gd
var monster: RigidBody3D
var city: Array = []


func title() -> String:
	return "怪獣、段ボールの街に現る・完全版"


func label() -> String:
	return "TAPEKAIJU"


func targets() -> Array:
	return [1, 3]


func until_holding() -> void:
	# 長回し：録画は止まらない。最初の場面も、台本を読める人が進めて始まる
	if beats.scene < 0:
		game.h_beat(1)
		await frames(40)
		beats._met(0)
	await frames(60)


func prepare() -> void:
	ready_cams()
	monster = of_kind("tomato_monster")
	place(monster, C + Vector3(-0.6, 0.05, 2.6), PI)
	for i in 3:
		city.append(game.stage.spawn("carton", C + Vector3(-1.9 + 1.3 * i, 0.05, -3.4), 0.0))
	await aim_camera(C + Vector3(-0.6, 0.05, 6.0), C + Vector3(-0.6, 0.7, -1.0), 60.0)
	await light(C + Vector3(-0.6, 0, -1.0))
	await frames(10)
	check(game.judge.role_of(monster) == "monster" or flow.cast_set(monster.pid, "monster"), "怪獣役")
	for p: Node in city:
		if game.judge.role_of(p) != "city":
			flow.cast_set(p.pid, "city")
	var top: Vector3 = monster.center_global() + Vector3(0, monster.half.y * 0.5, 0)
	check(await stick(cams[1], top + Vector3(0, 0.3, -1.6), top), "怪獣に貼れる（%s）" % tape.name_of(cams[1]))
	await turn(cams[1], C + Vector3(-0.6, 0.6, -1.6), 75.0)


func during(t: int) -> void:
	if t == 1:
		use(cams[1])
		await arrived()
		await frames(10)
		var f: Dictionary = game.judge.frame
		dump("kaiju")
		print("KAIJU ", f["monster"], " city ", f["city_n"], " A ", f["actors"][0]["vis"], " B ", f["actors"][1]["vis"], " taped ", f["taped"], " role ", f["ride_role"])
		check(await until_lit(1, 260), "怪獣の目の高さから、街と二人を見下ろすと、撮れる（%s）" % beats._top_reason(1))
	elif t == 3:
		await arrived()
		use(cams[1])
		await frames(45)
		monster.apply_central_impulse(Vector3(0, 0, 0))
		for i in 40:
			monster.angular_velocity = Vector3(-2.6, 0, 0)
			await physics_frame
		await frames(20)
		dump("topple")
		print("TOPPLE ", monster.global_basis.y.y, " taped ", tape.is_taped(cams[1]), " fell ", beats._fell_t)
		check(await until_lit(3, 200), "倒れる怪獣の目線で、撮れる（%s）" % beats._top_reason(3))
		check((crowd.sat[1] as Array).size() + (crowd.sat[3] as Array).size() + crowd.now.size() > 0, "見物人が来る（%s・%s）" % [str(crowd.sat), str(crowd.now)])
