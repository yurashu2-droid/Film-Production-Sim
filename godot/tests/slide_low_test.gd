extends "res://tests/parkour_test.gd"
# 滑り込み：どのキャラも、台（床から 1.05m）の下をくぐる間、体が台にめり込まない（本物のキー入力）。めり込みは、体の外側の点で測る
#   godot --headless --path godot --fixed-fps 60 --script res://tests/slide_low_test.gd
const LOW := 1.05
const ALLOW := 0.06          # 毛先・帽子の飾りくらいは、かすってよい


const FLOAT := 0.1           # 物の下で、胴か頭のいちばん低い所が、床からこれ以内（背中を付けて滑っている）
var worst := 0.0
var lifted := 0.0
var prop := ""             # いちばん浮いた時に、床に着いていた所
var where := ""
var deepest := 0.0         # 寝かせた割合の、いちばん深い値
var dusty := false         # かかとから、土煙が出たか


func measure(mod: SkeletonModifier3D) -> void:
	var sk := mod.get_skeleton()
	if str(mod.mode) == "slide":
		deepest = maxf(deepest, float(mod._duck))
		dusty = dusty or float(mod.scrape) > 0.0
	if float(mod._duck) > 0.95 and float(mod.influence) > 0.95:
		var low := INF
		for row: Array in mod._hull:
			var name := sk.get_bone_name(int(row[0]))
			if not (name.contains("FOOT") or name.contains("SHIN") or name.contains("THIGH") or name.contains("TOE")):
				low = minf(low, (sk.global_transform * (sk.get_bone_global_pose(int(row[0])) * (row[1] as Vector3))).y - base.y)
		if low > lifted:
			lifted = low
			var under := INF
			for row: Array in mod._hull:
				var y: float = (sk.global_transform * (sk.get_bone_global_pose(int(row[0])) * (row[1] as Vector3))).y - base.y
				if y < under:
					under = y
					prop = "支え %s u=%.2f" % [sk.get_bone_name(int(row[0])), float(mod.u)]
	for row: Array in mod._hull:
		var p: Vector3 = sk.global_transform * (sk.get_bone_global_pose(int(row[0])) * (row[1] as Vector3))
		if absf(p.z + 7.0) < 0.6 and p.y - base.y - LOW > worst:
			worst = p.y - base.y - LOW
			where = "%s u=%.2f 足 %.2f" % [sk.get_bone_name(int(row[0])), float(mod.u), sk.global_position.z]


func _initialize() -> void:
	create_timer(150).timeout.connect(func(): quit(2))
	go.call_deferred()


func go() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(10)
	base = Vector3(0, 60, 0)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	ground.add_child(shape)
	game.add_child(ground)
	ground.global_position = base + Vector3(0, -0.5, 0)
	var f: Node = game.hooks.feature("parkour")
	var me: Node3D = game.local_player()
	var only := OS.get_environment("SLIDE_ONLY")
	var depths := {}
	for tag: String in (["01", "02", "03", "04", "06", "09", "M02"] if only == "" else [only]):
		if str(me.vis.tag) != tag:
			me.set_cast(tag)
		await reset(me)
		block(Vector3(4, 1.4, 1.2), Vector3(0, LOW + 0.7, -7))
		press(["move_forward", "run"])
		var used := false
		worst = 0.0
		lifted = 0.0
		where = ""
		deepest = 0.0
		var through := INF         # 台の下を通っている時の、自分の視点の、台までのすき間（m）
		var normal: float = me.arm.position.y
		for mod: Node in me.vis.skel.get_children():
			if mod is SkeletonModifier3D and mod.get("_hull") is Array and not mod.modification_processed.is_connected(measure.bind(mod)):
				mod.modification_processed.connect(measure.bind(mod))          # 姿勢を直した後の骨は、この時だけ読める
		for i in 220:
			await process_frame
			if me.global_position.z < -4.6 and not used:
				press(["crouch"])
				await physics_frame
				await physics_frame
				press(["crouch"], false)
			used = used or f.mode == "slide"
			var eye: Vector3 = me.cam.global_position - base
			if absf(eye.z + 7.0) < 0.6:
				through = minf(through, LOW - eye.y)
			if me.global_position.z < -12.5:
				break
		check(used and me.global_position.z < -8.5, "%s：滑り込んで抜ける" % tag)
		check(worst <= ALLOW, "%s：台へのめり込み %.3f m（%s）" % [tag, worst, where])
		check(lifted <= FLOAT, "%s：背中が床から %.3f m 浮いている（%s）" % [tag, lifted, prop])
		check(through < INF and through > 0.0, "%s：自分の視点も、台の下をくぐる（すき間 %.2f m）" % [tag, through])
		var under := deepest
		var hit := worst
		depths[tag] = under
		press(["move_forward", "run"], false)
		await frames(40)
		check(absf(me.arm.position.y - normal) < 0.02, "%s：視点が、ふだんの高さへ戻る" % tag)
		# 何も無い所では、寝ころばない（上半身を起こした形のまま）
		await reset(me)
		deepest = 0.0
		dusty = false
		press(["move_forward", "run"])
		await frames(30)
		press(["crouch"])
		await frames(4)
		press(["crouch"], false)
		await frames(50)
		check(f.mode == "" and deepest < 0.05 and dusty, "%s：何も無い所では、上半身を起こして滑り、土煙が出る（寝た割合 %.2f）" % [tag, deepest])
		print("SLIDE ", tag, " 寝た割合 %.2f 視点のすき間 %.2f" % [under, through], " めり込み %.3f 浮き %.3f %s" % [hit, lifted, prop])
	if depths.size() == 7:
		check(float(depths["06"]) > float(depths["04"]) + 0.2, "低い台の下では、大きい体ほど、深く寝る（%s）" % str(depths))
	print("SLIDE_LOW_TEST_FAIL" if failed else "SLIDE_LOW_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)
