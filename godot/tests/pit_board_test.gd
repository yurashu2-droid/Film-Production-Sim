extends SceneTree
# 穴の板（pit_board.gd）を確かめる：穴の役の板は、立てて使う切り出し。後ろにしゃがむと、撮影カメラからは、穴から頭だけ出て見える。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/pit_board_test.gd
# 床に敷いても、中へは入れない（沈まない）。ひとりで立つ。大岩がぶつかると、穴ごと押されてずれる。
# 画面ありで PIT_SHOTS=1 なら、撮影カメラの絵・横から・本人の目の絵を残す（tests/shots/pit_board/）
var game: Node
var flow: Node
var beats: Node
var S: Dictionary
var failed := false


func _initialize() -> void:
	create_timer(150).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PIT_BOARD_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func place(prop: Node, pos: Vector3, turn := Quaternion.IDENTITY) -> void:
	if prop.holder != 0:
		game.host_release(prop)
	if prop.rider_of != 0:
		game.host_unload(prop)
	prop.restore([pos, turn, false])


func shot(name: String, from := Vector3.INF, to := Vector3.ZERO) -> void:
	if OS.get_environment("PIT_SHOTS") == "" or DisplayServer.get_name() == "headless":
		return
	var cam: Camera3D = null
	if from != Vector3.INF:
		cam = Camera3D.new()
		cam.fov = 45
		cam.cull_mask = 0xFFFFF & ~(1 << 13)
		root.add_child(cam)
		cam.global_position = from
		cam.look_at(to)
		cam.make_current()
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/shots/pit_board/"))
	(game.film.view if name.ends_with("_film") else root).get_texture().get_image().save_png("res://tests/shots/pit_board/%s.png" % name)
	if cam != null:
		cam.queue_free()
		game.local_player().cam.make_current()


# 撮影カメラの絵・横から・本人の目
func shots(name: String, eye := false) -> void:
	await shot(name + "_film")
	await shot(name + "_side", hole + Vector3(-3.0, 1.5, 0.4), hole + Vector3(0, 0.5, -0.4))
	if eye:
		await shot(name + "_eye")


var hole := Vector3(1.6, 0.0, -2.0)       # 板のまん中。絵は +z（撮影カメラの側）


func lay(board: Node, turn: Quaternion) -> void:
	place(board, hole + Vector3(0, 0.1, 0), turn)
	await frames(20)
	var off: Vector3 = hole - board.center_global()
	place(board, board.global_position + Vector3(off.x, 0.01, off.z), board.global_basis.get_rotation_quaternion())
	await frames(20)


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
	var me: Node3D = game.local_player()
	me.set_first_person(true)
	var rock: RigidBody3D = game.hooks.feature("boulder").rock
	var job := -1
	for i in flow.JOBS.size():
		if str(flow.JOBS[i]["title"]) == "転がる大岩・予告編":
			job = i
	flow.day = 2
	game.h_accept_job(job)
	await frames(20)
	game.h_open_order()
	game.h_order_set("boulder", 1)
	game.h_order_confirm()
	await frames(10)
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	for i in 700:
		if flow.phase == 4:
			break
		await physics_frame
	await frames(60)
	var board: RigidBody3D = null
	for p: Node in game.props.values():
		if p.kind == "cardboard" and not p.absent and not p.fixed:
			board = p
			break
	var film: Node3D = game.film
	place(film, hole + Vector3(0.3, 0.05, 4.4))
	await frames(10)
	# ---- 床に寝かせて、役を付ける：絵は付くが、上に立っても、しゃがんでも、中へは入らない
	await lay(board, Quaternion(Vector3.RIGHT, -PI * 0.5))
	me.global_position = hole + Vector3(0, 0.05, 1.4)
	check(flow.cast_set(board.pid, "pit", game.cast_face_side(board, me.cam.global_position)), "板は、穴の役になる")
	var roles: Node = game.hooks.feature("stand_ins")
	roles.h_cast_actor("player", int(me.peer_id), 0)
	me.global_position = hole + Vector3(0, 0.08, 0)
	me.aim_yaw = PI
	me.aim_pitch = 0.0
	game.input_locked = false
	Input.action_press("crouch")
	await frames(40)
	check(game.actors[0].stand_in == me and absf(me.vis.position.y) < 0.01 and game.actors[0].in_pit() == null, "床に敷いた板には、入れない（沈まない・穴に入ったことにならない）")
	await shot("0_laid", hole + Vector3(-1.6, 1.6, 2.6), hole + Vector3(0, 0.3, 0))
	# ---- 立てる：つっかえ棒で、ひとりで立つ
	me.global_position = hole + Vector3(0, 0.05, -0.75)
	await lay(board, Quaternion.IDENTITY)
	await frames(120)
	check(board.global_basis.y.y > 0.995 and board.find_children("*", "CollisionShape3D", false, false).size() == 2, "立てると、つっかえ棒が付いて、ひとりで立つ（傾き %.2f 度）" % rad_to_deg(acos(clampf(board.global_basis.y.y, -1.0, 1.0))))
	check(game.actors[0].in_pit() == board, "立てた板の後ろは、穴の中")
	check(me.vis.global_position.y > -0.05, "体は、床に立ったまま（%.2f m）" % me.vis.global_position.y)
	await shots("1_hide", true)
	await shot("1_hide_back", hole + Vector3(1.9, 1.3, -2.6), hole + Vector3(0, 0.4, 0))
	var double: Node3D = load("res://scripts/features/premiere.gd").Double.new()
	game.add_child(double)
	if OS.get_environment("PIT_SHOTS") != "":
		# 二人で隠れる・7人とも、頭が見えるか（絵だけ）
		me.global_position = hole + Vector3(-0.45, 0.05, -0.75)
		double.setup("01")
		for tag: String in ["01", "02", "03", "04", "06", "09", "M02"]:
			double.apply_state([hole + Vector3(0.45, 0.02, -0.75), PI, "crouch_idle", "shock", tag, 0])
			await frames(40)
			await shot("2_two_%s_film" % tag)
		await shots("2_two")
	double.queue_free()
	# ---- 後ろでなければ、穴に入ったことにならない
	me.global_position = hole + Vector3(0, 0.05, 0.9)
	await frames(10)
	check(game.actors[0].in_pit() == null, "板の前は、穴の中ではない")
	me.global_position = hole + Vector3(1.9, 0.05, -0.75)
	await frames(10)
	check(game.actors[0].in_pit() == null, "板の横に、はみ出していると、穴の中ではない")
	check(beats.PitBoard.faces(board, flow, film.view_cam.global_position) and not beats.PitBoard.faces(board, flow, hole + Vector3(0, 1.4, -3.0)), "絵の側から撮っているかが分かる")
	# ---- 大岩が、板とカメラの間を通る：板は倒れない
	me.global_position = hole + Vector3(0, 0.05, -0.75)
	var lane: float = hole.z + rock.half.z + 0.3
	rock.launch(Vector3(hole.x - 4.0, 0.0, lane), Vector3(4.6, 0, 0), Vector3(0, 0, -5.4))
	for i in 110:
		await physics_frame
		var x: float = rock.center_global().x - hole.x
		if i % 8 == 0 and x > -2.6 and x < 2.4:
			await shots("3_roll_%03d" % i, true)
	check(rock.center_global().x > hole.x + 2.0 and board.global_basis.y.y > 0.99 and game.actors[0].in_pit() == board, "大岩が前を通っても、板は立っている")
	await shots("4_after")
	# ---- 大岩がぶつかると、穴ごと押されてずれる
	place(rock, Vector3(hole.x - 3.4, 0.1, hole.z + 1.6))
	await frames(10)
	rock.launch(Vector3(hole.x - 3.0, 0.0, hole.z + rock.half.z * 0.45), Vector3(4.6, 0, 0), Vector3(0, 0, -5.4))
	for i in 90:
		await physics_frame
		if i in [30, 44, 60]:
			await shots("5_hit_%02d" % i)
	check(Vector2(board.center_global().x - hole.x, board.center_global().z - hole.z).length() > 0.25, "大岩がぶつかると、穴ごと押されて、ずれる（傾き %.0f 度・%.1f m 動いた）" % [rad_to_deg(acos(clampf(board.global_basis.y.y, -1.0, 1.0))), Vector2(board.center_global().x - hole.x, board.center_global().z - hole.z).length()])
	Input.action_release("crouch")
	print("PIT_BOARD_TEST_FAIL" if failed else "PIT_BOARD_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)
