extends "res://tests/parody_base.gd"
# 飴ガラス（features/candy_glass.gd）を、撮影の流れの中で：試し運転の巻き戻し・ガラスごしの判定・本番で割れる・びんで殴る（hit）・見返し・撮り直し
#   godot --headless --path godot --fixed-fps 60 --script res://tests/candy_glass_take_test.gd
var glass: Node
var trial: Node
var bag: RigidBody3D          # 試し運転の前から置いておく（動くと、試し運転が続く）


func title() -> String:
	return "空き巣にご用心"


func label() -> String:
	return "GLASSTAKE"


func targets() -> Array:
	return [1]


func whole(p: Node) -> bool:
	return not glass.gone.has(p.pid)


func throw_bag(speed: float = 6.0) -> void:
	var x: Transform3D = glass._opening()
	bag.restore([x * Vector3(0, 0.1, -1.5), Quaternion.IDENTITY, false])
	await frames(1)
	bag.launch(x * Vector3(0, 0.1, -1.5), x.basis.z * speed + Vector3.UP * 0.8, Vector3.ZERO)


func prepare() -> void:
	glass = game.hooks.feature("candy_glass")
	trial = game.hooks.feature("rig_run")
	for aid in 2:
		set_mark(aid, 0, C + Vector3(-2.4, 0.05, -1.6 + 0.9 * aid))
		set_mark(aid, 1, C + Vector3(-0.2, 0.05, -1.6 + 0.9 * aid))
		set_mark(aid, 2, C + Vector3(0.6, 0.05, -0.2 + 0.6 * aid))
	await aim_camera(C + Vector3(0, 0.05, 5.0), C + Vector3(-0.2, 0.9, -1.2), 62.0)
	await light(C + Vector3(-0.8, 0, -1.2))
	place(glass.frame, C + Vector3(1.6, 0.05, -1.6))
	place(glass.panes[1], C + Vector3(4.0, 1.1, -3.0))
	place(glass.bottles[0], C + Vector3(-3.4, 0.05, 1.6))
	bag = game.stage.spawn("sandbag", C + Vector3(4.5, 0.1, -2.0), 0.0)
	await frames(40)
	# 試し運転で割れた分は、巻き戻すと戻る
	trial.host_switch(1)
	await frames(5)
	check(not trial.run.is_empty(), "試し運転が始まった")
	await throw_bag()
	await frames(50)
	check(glass.inside == 0 and not whole(glass.panes[0]), "試し運転で、窓が割れた")
	trial.host_rewind(false)
	await frames(30)
	check(not glass._back.is_empty() or glass.inside != 0, "破片が、逆回しで集まる")
	await frames(200)
	check(trial.run.is_empty() and glass.inside == glass.panes[0].pid and glass.gone.is_empty() and glass._bursts.is_empty(), "巻き戻すと、窓が元どおり（破片も消える）")
	# 試し運転のまま本番：始まる直前に戻る
	trial.host_switch(1)
	await frames(5)
	await throw_bag()
	await frames(50)
	check(glass.inside == 0, "もう一度、試し運転で割れた")


func during(_t: int) -> void:
	check(glass.inside == glass.panes[0].pid and glass.gone.is_empty(), "試し運転のまま本番を始めても、窓は元どおり")
	# ガラスごし：板をカメラと役者の間に立てても、写っている事にする
	var a: Node3D = game.actors[1]          # 手前の役者
	for i in 200:
		if a.beat_walking():
			break
		await physics_frame
	await frames(20)
	var cam: Vector3 = game.film.view_cam.global_position
	var mid: Vector3 = cam.lerp(a.chest_pos(), 0.4)
	var pane: RigidBody3D = glass.panes[1]
	pane.restore([mid, Quaternion(Vector3.UP, atan2(cam.x - mid.x, cam.z - mid.z)), true])
	await frames(3)
	var space: PhysicsDirectSpaceState3D = game.film.get_world_3d().direct_space_state
	var direct := PhysicsRayQueryParameters3D.create(cam, a.chest_pos(), 3, [game.film.get_rid()])
	check(space.intersect_ray(direct).get("collider") == pane, "板が、カメラと役者の間に立っている")
	check(not game.judge._blocked(space, cam, a.chest_pos(), [game.film.get_rid(), a.get_rid()]) and flow.notes._seen(a.chest_pos(), a.get_rid()), "ガラスごしでも、写っている事になる")
	pane.restore([C + Vector3(4.0, 1.1, -3.0), Quaternion.IDENTITY, false])
	# 本番で割れる
	await throw_bag()
	await frames(30)
	check(glass.inside == 0 and (glass.filmed as Array).size() == 1, "本番で割れる所が、映った")
	var cards: Node = game.hooks.feature("order_cards")
	cards.cards = [{"id": "crash", "need": "", "coins": 150, "ref": 0, "shown": true}]
	check(cards.met(0, {}), "「派手に割って」の注文を守れた")
	# びんで殴る
	a = game.actors[0]
	var b: RigidBody3D = glass.bottles[0]
	b.restore([a.head_pos() + Vector3(0.0, 0.0, 0.75), Quaternion.IDENTITY, false])
	await frames(1)
	b.launch(a.head_pos() + Vector3(0, 0.0, 0.75), Vector3(0, 0.3, -4.0), Vector3.ZERO)
	await frames(20)
	check(not whole(b), "びんが、役者の頭で割れた")
	for i in 60:
		if beats.lit[1]:
			break
		await physics_frame
	check(beats.lit[1], "それで「当たる」の場面が撮れた（%s）" % beats._top_reason(1))
	var cut_t: float = game.take_t
	game._cut()
	await frames(20)
	var index: int = game.takes.size() - 1
	check((glass.hook_premiere_cues(index) as Array).size() == 1, "試写会で、依頼主が驚く")
	# 見返し
	if not game.replaying:
		game.h_replay(index)
	await frames(6)
	check(game.replaying and glass.inside == glass.panes[0].pid and glass._bursts.is_empty(), "見返しの始めは、割れていない")
	var broke := false
	for i in int(cut_t * 60.0) + 60:
		await physics_frame
		if game.replaying and glass.inside == 0 and glass._bursts.size() >= 1:
			broke = true
		if not game.replaying:
			break
	check(broke, "見返しでも、割れる")
	if game.replaying:
		game.h_stop_replay()
	await frames(10)
	check(glass.gone.size() == 2 and glass.inside == 0 and glass._bursts.size() == 2, "見返しが終わると、いまの様子に戻る")
	game.h_retake()
	await frames(30)
	check(game.state == S.PREP and glass.gone.size() == 2 and glass._bursts.is_empty() and glass._teeth.mesh == null, "撮り直し：床の破片は片づき、割れた物は戻らない")
	check(glass.inside == 0 and whole(glass.panes[1]) and not glass.panes[1].absent, "残りの板は、まだある")
	print(label(), "_TEST_FAIL" if failed else "_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)
	await create_timer(9.0).timeout
