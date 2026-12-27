extends "res://tests/tape_scene_base.gd"
# 心霊スポット生中継：顔の前に貼って進む（track）・落ちる物に貼る（drop）・おばけに貼る（show の役）
#   godot --headless --path godot --fixed-fps 60 --script res://tests/tape_ghost_test.gd
var ghost: RigidBody3D
var box: RigidBody3D


func title() -> String:
	return "心霊スポット生中継"


func label() -> String:
	return "TAPEGHOST"


func targets() -> Array:
	return [0, 1, 2]


func prepare() -> void:
	ready_cams()
	for aid in 2:
		set_mark(aid, 0, C + Vector3(-3.4, 0.05, -2.0 + 1.6 * aid))
		set_mark(aid, 1, C + Vector3(1.2, 0.05, -2.0 + 1.6 * aid))
		game.actors[aid].global_position = beats.spot(aid, 0)
		game.actors[aid].rotation.y = PI * 0.5
	await aim_camera(C + Vector3(0.6, 0.05, 5.0), C + Vector3(0.6, 0.9, -1.0), 62.0)
	await light(C + Vector3(0.4, 0, -1.0))
	check(await stick_on(cams[1], game.actors[0], true, 0.8) and tape.way(cams[1]) == "face", "Aの顔の前に貼れる")
	check(await stick_on(cams[2], game.actors[1], true, 0.8) and tape.way(cams[2]) == "face", "Bの顔の前に貼れる")
	for i in 2:
		place(game.spots[i], C + Vector3(4.6, 0.05, -2.0 + 1.6 * i), PI * 0.5)
	await frames(10)
	for i in 2:
		game._aim_spot(game.spots[i], C + Vector3(-1.0, 1.3, -2.0 + 1.6 * i))
		game.spots[i].level = 3
	use(cams[1])


func before(t: int) -> void:
	if t == 1:
		box = game.stage.spawn("carton", C + Vector3(0.6, 2.9, 0.9), 0.0)
		box.set_fixed(true)
		await frames(5)
		await light(C + Vector3(1.0, 0, -1.0))
		check(await stick(cams[1], box.center_global() + Vector3(0.1, 0.0, -1.3), box.center_global()), "落とす箱に貼れる")
	elif t == 2:
		ghost = game.stage.spawn("carton", C + Vector3(1.3, 0.9, 2.4), 0.0)
		ghost.set_fixed(true)
		await frames(10)
		check(await stick(cams[2], ghost.center_global() + Vector3(0, 0.2, -1.4), ghost.center_global()), "おばけにする物に貼れる")


func during(t: int) -> void:
	var a: Node3D = game.actors[0]
	if t == 0:
		await arrived()
		check(not beats.lit[0], "Aの顔のカメラだけでは、撮れない（%s）" % beats._top_reason(0))
		await again()
		for i in 300:
			if beats._all("beat_walking"):
				break
			await physics_frame
		await frames(30)
		dump("A")
		use(cams[2])
		for i in 5:
			await frames(12)
			dump("B")
		check(await until_lit(0, 90), "Aの顔 → Bの顔と切り替えると、並んで進む画になる")
	elif t == 1:
		await arrived()
		# 「カメラを見る」場面で、背中に貼ったカメラを使っても、役者が回り続けない
		check(await stick_on(cams[2], a, false, 0.9) and tape.way(cams[2]) == "back", "背中に貼れる")
		use(cams[2])
		var yaw: float = a.rotation.y
		await frames(50)
		check(absf(angle_difference(yaw, a.rotation.y)) < 0.05, "背中のカメラを追いかけて、回り続けない（%.2f）" % angle_difference(yaw, a.rotation.y))
		# 貼っていないカメラで、箱だけを写す：撮れない
		await aim_cam(cams[2], C + Vector3(-3.0, 0.05, 1.5), box.center_global() - Vector3(0, 1.0, -0.3), 26.0)
		use(cams[2])
		await frames(10)
		var top: Vector3 = box.global_position
		box.set_fixed(false)
		await frames(70)
		use(cams[0])
		await frames(60)
		check(not beats.lit[1], "貼っていないカメラで箱だけを写し、あとから役者を写しても、撮れない（%s）" % beats._top_reason(1))
		await again()
		await arrived()
		place(box, top, 0.0, true)
		await frames(6)
		if not tape.is_taped(cams[1]):
			await stick(cams[1], box.center_global() + Vector3(0.1, 0.0, -1.3), box.center_global())
		use(cams[1])
		await frames(4)
		box.set_fixed(false)
		await frames(50)
		var caught: bool = beats._react_t > 0.0
		check(caught or beats.lit[1], "落ちる箱の目線で撮った")
		use(cams[0])
		check(await until_lit(1, 90), "落ちる箱の目線 → 驚く顔で、つながる")
	elif t == 2:
		await arrived()
		use(cams[2])
		await frames(110)
		dump("ghost")
		check((game.judge.frame["actors"] as Array).slice(0, 2).all(func(d: Dictionary) -> bool: return d["vis"]), "おばけから、二人が見えている")
		check(not beats.lit[2], "役を決めていない物に貼っても、おばけは出ない（%s）" % beats._top_reason(2))
		check(flow.cast_set(ghost.pid, "ghost"), "おばけの役にする")
		check(await until_lit(2, 200), "おばけに貼ると、おばけの目線で撮れる")
		# 布は、すそが広い：真上に布があれば、レンズは布の中
		var dress: Node = ghost.get_node_or_null("CastDress")
		var lens: Vector3 = cams[2].view_cam.global_position
		var under := 0
		for m: Node in dress.find_children("*", "MeshInstance3D", true, false) if dress != null else []:
			var x: Transform3D = (m as MeshInstance3D).global_transform.affine_inverse()
			under += int(not (m as MeshInstance3D).mesh.generate_triangle_mesh().intersect_ray(x * lens, (x.basis * Vector3.UP).normalized()).is_empty())
		check(dress != null and under == 0 and lens.distance_to(ghost.center_global()) < 1.6, "あとから役を付けて、布をかぶっても、レンズは布の外にいる（%.2f m）" % lens.distance_to(ghost.center_global()))
		check(crowd.sat.size() == 4 and crowd.people.size() > 0, "見物人が来ている（%s・%s）" % [str(crowd.sat), str(crowd.now)])
		check(crowd.sat.all(func(s: Array) -> bool: return s.size() <= crowd.CRAFT_ONLY and s.all(crowd._is_craft)), "ふつうの台本では、撮り方だけで来る（1場面 %d 人まで）" % crowd.CRAFT_ONLY)
		check(crowd.doubt == 0.0 and not crowd.busted, "疑われない")
