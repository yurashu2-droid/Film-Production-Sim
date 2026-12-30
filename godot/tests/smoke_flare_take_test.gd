extends "res://tests/parody_base.gd"
# 発煙筒（features/smoke_flare.gd）を、撮影の流れの中で：試し運転の巻き戻し・煙に隠れた役者とスタッフ・煙から現れる・見返し・撮り直し
#   godot --headless --path godot --fixed-fps 60 --script res://tests/smoke_flare_take_test.gd
var smoke: Node
var trial: Node
var f: RigidBody3D


func title() -> String:
	return "空き巣にご用心"


func label() -> String:
	return "SMOKETAKE"


func targets() -> Array:
	return [1]


func prepare() -> void:
	smoke = game.hooks.feature("smoke_flare")
	trial = game.hooks.feature("rig_run")
	f = smoke.flares[0]
	for aid in 2:
		set_mark(aid, 0, C + Vector3(-2.4, 0.05, -1.6 + 0.9 * aid))
		set_mark(aid, 1, C + Vector3(-0.2, 0.05, -1.6 + 0.9 * aid))
		set_mark(aid, 2, C + Vector3(0.6, 0.05, -0.2 + 0.6 * aid))
	await aim_camera(C + Vector3(0, 0.05, 5.0), C + Vector3(-0.2, 0.9, -1.2), 62.0)
	await light(C + Vector3(-0.8, 0, -1.2))
	place(f, C + Vector3(3.0, 0.05, -4.0))
	await frames(20)
	# 試し運転で点いた分は、巻き戻すと戻る
	trial.host_switch(1)
	await frames(5)
	smoke.host_light(f, true)
	await frames(100)
	check(trial.run.is_empty() and smoke.haze.puffs.size() > 5, "何もつながっていなくて、スイッチがひとりでに上がっても、煙は消えない（%d個）" % smoke.haze.puffs.size())
	game.host_ev("smoke_set", [{}, {f.pid: smoke.BURN}, {f.pid: 0}, []])
	var bag: RigidBody3D = game.stage.spawn("sandbag", C + Vector3(4.0, 0.1, -5.0), 0.0)          # 何か動けば、試し運転は続く
	await frames(20)
	trial.host_switch(1)
	await frames(5)
	bag.launch(bag.global_position, Vector3(0.5, 3.0, 0), Vector3.ZERO)
	smoke.host_light(f, true)
	await frames(120)
	check(not trial.run.is_empty(), "試し運転が続いている")
	check(smoke.haze.puffs.size() > 6 and float(smoke.left[f.pid]) < smoke.BURN - 1.5, "試し運転で、煙が出た（%d個）" % smoke.haze.puffs.size())
	trial.host_rewind(false)
	await frames(12)
	check(not smoke._back.is_empty(), "煙が、筒へ吸いこまれて戻る")
	await frames(220)
	check(trial.run.is_empty() and smoke.lit.is_empty() and smoke.haze.puffs.is_empty() and float(smoke.left[f.pid]) == smoke.BURN, "巻き戻すと、煙も残りも元どおり")


func during(_t: int) -> void:
	var a: Node3D = game.actors[1]          # 手前の役者
	for i in 200:
		if a.beat_walking():
			break
		await physics_frame
	await frames(20)
	var film: Node3D = game.film
	var cam: Vector3 = film.view_cam.global_position
	check(game.judge.frame["actors"][1]["seen"], "煙の前は、役者が写っている")
	# 煙を、カメラと役者の間にたく
	var mid: Vector3 = a.global_position.lerp(Vector3(cam.x, a.global_position.y, cam.z), 0.35)
	place(f, mid + Vector3(0, 0.05, 0))
	smoke.host_light(f, true)
	var hid := -1
	for i in 600:
		await physics_frame
		var d: Dictionary = game.judge.frame["actors"][1]
		if d["smoke"] and not d["seen"]:
			hid = i
			break
	check(hid > 30, "煙が溜まると、役者が写っていない事になる（%.1f 秒）" % (hid / 60.0))
	var why: Array = game.judge.problems(game.judge.frame, false)
	check(why.any(func(s: String) -> bool: return "煙が濃くて" in s), "理由は、煙だと言う（%s）" % str(why))
	# 煙の向こうのスタッフは、写り込みにならない
	me.global_position = a.global_position + (a.global_position - cam).slide(Vector3.UP).normalized() * 0.9
	await frames(3)
	check(not flow.notes._seen(me.global_position + Vector3(0, 1.2, 0), me.get_rid()), "煙の向こうのスタッフは、映らない")
	me.global_position = film.global_position + Vector3(1.0, 0, 2.0)
	# 明かりは、煙を通る
	var space: PhysicsDirectSpaceState3D = film.get_world_3d().direct_space_state
	check(game.judge.brightness(space, a.head_pos()) >= game.judge.MIN_LIGHT, "ライトは、煙ごしでも役者を照らす")
	# 煙から現れる：ふたをして、風で払う
	await frames(40)
	smoke.host_light(f, false)
	smoke.gust(Vector3(1, 0, 0))
	for i in 240:
		if not (smoke.filmed as Array).is_empty():
			break
		if i % 90 == 80:
			smoke.gust(Vector3(1, 0, 0))
		await physics_frame
	check((smoke.filmed as Array).size() >= 1, "風で晴れて、役者が煙から現れる所が映った")
	var cards: Node = game.hooks.feature("order_cards")
	cards.cards = [{"id": "emerge", "need": "", "coins": 180, "ref": 0, "shown": true}]
	check(cards.met(0, {}), "「けむりの中から」の注文を守れた")
	check(game.judge.frame["actors"][1]["seen"], "晴れると、また写る")
	smoke.host_light(f, true)
	await frames(90)
	var left0 := float(smoke.left[f.pid])
	var cut_t: float = game.take_t
	game._cut()
	await frames(20)
	var index: int = game.takes.size() - 1
	check((smoke.hook_premiere_cues(index) as Array).size() == 1, "試写会で、依頼主が驚く")
	if not game.replaying:
		game.h_replay(index)
	await frames(6)
	check(game.replaying and smoke.haze.puffs.is_empty() and smoke.lit.is_empty(), "見返しの始めは、煙が無い")
	var most := 0
	for i in int(cut_t * 60.0) + 60:
		await physics_frame
		if not game.replaying:
			break
		most = maxi(most, smoke.haze.puffs.size())
	check(most > 15, "見返しでも、煙が出る（%d個）" % most)
	if game.replaying:
		game.h_stop_replay()
	await frames(10)
	check(smoke.lit.has(f.pid) and absf(float(smoke.left[f.pid]) - left0) < 1.0 and smoke.haze.puffs.size() > 3, "見返しが終わると、いまの様子に戻る")
	left0 = float(smoke.left[f.pid])
	game.h_retake()
	await frames(100)
	check(game.state == S.PREP and smoke.lit.is_empty() and smoke.haze.puffs.is_empty(), "撮り直し：火は止まり、煙はすぐ晴れる")
	check(absf(float(smoke.left[f.pid]) - left0) < 0.5, "使った分は、戻らない（残り %.1f 秒）" % float(smoke.left[f.pid]))
	print(label(), "_TEST_FAIL" if failed else "_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)
	await create_timer(9.0).timeout
