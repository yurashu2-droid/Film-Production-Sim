extends SceneTree
# 小道具を作り直した時に、ゲームの中で「置く・持つ・手元へ寄せる・歩く・離す」を通して撮り、物ごとに1枚の一覧にする。
#   python tools/godot_quiet.py --path godot --fixed-fps 60 --windowed --resolution 960x720 \
#       --script res://tools/prop_hold_shots.gd -- <絵を置くフォルダ> scrap_train,scrap_chicken [キャラのタグ]
# 一覧の並び：上段＝置いた正面・置いた後ろ・横から見た持ち姿　下段＝一人称で掴んだ所・手元へ寄せた所・離して3秒後
# 数字（HOLD <種類> …）：掴めたか、寄せた時に画面をどれだけふさぐか、離した後の傾き。
var game: Node
var me: Node3D
var cam3: Camera3D
var tiles: Array[Image] = []


func _initialize() -> void:
	create_timer(900).timeout.connect(func(): quit(2))
	run.call_deferred()


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func snap() -> void:
	game.hud.root.visible = false
	await process_frame
	await RenderingServer.frame_post_draw
	tiles.append(root.get_texture().get_image())


func snap_from(at: Vector3, target: Vector3, fov := 45.0) -> void:
	cam3.fov = fov
	cam3.global_position = at
	cam3.look_at(target)
	cam3.make_current()
	await frames(2)
	await snap()


func snap_eyes() -> void:
	me.set_first_person(true)
	me.cam.make_current()
	await frames(45)
	await snap()
	me.set_first_person(false)
	await frames(5)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(20)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.input_locked = true
	game.hud.root.visible = false
	me = game.local_player()
	if args.size() > 2:
		me.set_cast(args[2])
	cam3 = Camera3D.new()
	cam3.far = 200.0
	root.add_child(cam3)
	var spot := Vector3(66.0, 0.1, 12.0)
	for kind: String in args[1].split(","):
		var prop: RigidBody3D = null
		for p: Node in game.props.values():
			if p.kind == kind:
				prop = p
				break
		if prop == null:
			print("HOLD ", kind, " 見つからない NG")
			continue
		tiles.clear()
		prop.set_absent(false)          # ゴミ袋から出てくる物は、最初は現れていない
		var reach: float = maxf(prop.half.x, maxf(prop.half.y, prop.half.z))
		var away: float = prop.half.z + 1.0
		me.global_position = spot
		me.vis.rotation.y = PI
		me.aim_yaw = 0.0
		me.aim_pitch = -0.1
		await frames(20)
		# 正面（+Z）が、人のほうを向く
		prop.restore([spot + Vector3(0, -0.05, -away), Quaternion.IDENTITY, false])
		await frames(30)
		var mid: Vector3 = prop.global_position + Vector3(0, prop.half.y, 0)
		me.vis.visible = false
		await snap_from(mid + Vector3(-0.55, 0.42, 1.0).normalized() * (reach * 2.7 + 0.25), mid)
		await snap_from(mid + Vector3(0.6, 0.45, -1.0).normalized() * (reach * 2.7 + 0.25), mid)
		me.vis.visible = true
		game.h_grab(prop.pid)
		await frames(50)
		var held: bool = prop.holder != 0
		await snap_from(me.global_position + Vector3(4.0, 1.4, -0.9), me.global_position + Vector3(0, 0.95, -0.9), 42.0)
		await snap_eyes()
		game.h_hold_command("pull")
		await frames(50)
		await snap_eyes()
		game.host_release(prop)
		await frames(180)
		var tilt := rad_to_deg(prop.global_transform.basis.y.angle_to(Vector3.UP))
		mid = prop.global_position + Vector3(0, prop.half.y, 0)
		await snap_from(mid + Vector3(-1.0, 0.5, -0.9).normalized() * (reach * 2.7 + 0.6), mid)
		var w := 480
		var h := 360
		var sheet := Image.create(w * 3, h * 2, false, Image.FORMAT_RGB8)
		for i in tiles.size():
			var im: Image = tiles[i]
			im.convert(Image.FORMAT_RGB8)
			im.resize(w, h, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i(i % 3 * w, i / 3 * h))
		sheet.save_png("%s/%s.png" % [args[0], kind])
		print("HOLD %s 掴めた=%s 離した後の傾き=%.1f度 速さ=%.3f %s" % [kind, held, tilt, prop.linear_velocity.length(), "OK" if held else "NG"])
		prop.restore([spot + Vector3(-6, 0, 8), Quaternion.IDENTITY, false])
		await frames(10)
	quit(0)
