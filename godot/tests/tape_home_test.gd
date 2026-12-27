extends "res://tests/tape_scene_base.gd"
# 空き巣にご用心：当たる物に貼る（hit）・背中に貼って、お尻の炎を写す（scorch）
#   godot --headless --path godot --fixed-fps 60 --script res://tests/tape_home_test.gd
var torch: RigidBody3D
var bag: RigidBody3D


func title() -> String:
	return "空き巣にご用心"


func label() -> String:
	return "TAPEHOME"


func targets() -> Array:
	return [1, 2]


func prepare() -> void:
	ready_cams()
	for aid in 2:
		set_mark(aid, 0, C + Vector3(-2.4, 0.05, -1.6 + 1.1 * aid))
		set_mark(aid, 1, C + Vector3(-0.2, 0.05, -1.6 + 1.1 * aid))
		set_mark(aid, 2, C + Vector3(0.6, 0.05, -0.2 + 0.6 * aid))
	await aim_camera(C + Vector3(0, 0.05, 5.0), C + Vector3(-0.6, 0.8, -1.2), 60.0)
	await light(C + Vector3(-0.8, 0, -1.2))
	for p: RigidBody3D in rig.parts:
		if p.kind == "igniter" and torch == null:
			torch = p


func throw(from: Vector3) -> void:
	bag.launch(from, (game.actors[1].chest_pos() + Vector3(0, 0.1, 0) - from) * 2.4, Vector3.ZERO)


func during(t: int) -> void:
	var a: Node3D = game.actors[0]
	var b: Node3D = game.actors[1]
	if t == 1:
		await arrived()
		var from: Vector3 = b.chest_pos() + Vector3(0.2, 0.3, 2.2)
		# 貼っていないカメラで、Bだけを写して当てる：撮れない
		await aim_cam(cams[1], b.global_position + Vector3(-1.9, 0.0, 0.3), b.chest_pos() + Vector3(0, 0, 0.5), 34.0)
		use(cams[1])
		await frames(20)
		dump("one")
		print("AT ", (a.global_position - C).snapped(Vector3.ONE * 0.1), (b.global_position - C).snapped(Vector3.ONE * 0.1), (cams[1].view_cam.global_position - C).snapped(Vector3.ONE * 0.1), " spots ", beats.spot(0, 1) - C, beats.spot(1, 1) - C)
		check(not game.judge.frame["actors"][0]["in"] and game.judge.frame["actors"][1]["vis"], "一人だけの画")
		bag = game.stage.spawn("sandbag", from, 0.0)
		await frames(1)
		throw(from)
		await frames(70)
		use(cams[0])
		await frames(40)
		place(cams[1], C + Vector3(5.0, 0.05, 6.0))
		check(not beats.lit[1], "貼っていないカメラで一人だけ写して当て、あとから全員を写しても、撮れない")
		# 当たる物に貼る：物の目線で飛んで行って当たる → 驚く顔へ切り替える
		await again()
		await arrived()
		from = b.head_pos() + Vector3(0.2, 0.55, 2.3)          # 顔に当てる
		place(bag, from, 0.0, true)
		await frames(10)
		check(await stick(cams[2], bag.center_global() + Vector3(0, 0.35, -1.3), bag.center_global()), "当たる物に貼れる")
		use(cams[2])
		bag.set_fixed(false)
		bag.launch(from, (b.head_pos() + Vector3(0, 0.12, 0) - from) * 2.4, Vector3.ZERO)
		var hit := false
		for i in 60:
			hit = hit or beats._react_t > 0.0 or beats.lit[1]
			await physics_frame
		check(hit, "当たった所を、物の目線で撮った")
		if not beats.lit[1]:
			use(cams[0])
		check(await until_lit(1, 90), "そのあと驚く顔を写すと、つながる")
	elif t == 2:
		await arrived()
		var back: Vector3 = -a.vis.global_basis.z.normalized()
		place(torch, a.global_position + back * 0.95)
		check(await stick_on(cams[1], a, false) and tape.way(cams[1]) == "back", "背中に貼れる")
		await turn(cams[1], torch.global_transform * rig.TORCH_HEAD)          # お尻の炎は低いので、のぞいて下へ向ける
		use(cams[1])
		await frames(30)
		game.judge.clear_cuts()          # 本番の始めに、2人を写した分は使わない
		rig.host_flame(torch)
		await frames(50)
		check(not beats.lit[2] and "役者B" in beats._top_reason(2), "背中のカメラだけ（もう一人を、まだ写していない）では、撮れない（%s）" % beats._top_reason(2))
		rig.flames.clear()
		use(cams[0])
		await frames(26)
		check(not beats.lit[2], "炎の無い全景だけでは、撮れない")
		use(cams[1])
		rig.host_flame(torch)
		check(await until_lit(2, 60), "もう一人を写してから戻ると、つながる")
