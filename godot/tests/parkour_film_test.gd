extends SceneTree
# パルクールの姿勢が、できた映画に残るか。本物のキー入力で撮ってから、見返し（R）と試写会（編集なし・名匠）を流して確かめる：
#   ・姿勢は、流れている映画の時刻で決まる（編集者が切る・戻す・遅くしても、撮った時と同じ所で同じ形）
#   ・付くのは映画の中の人形で、客席の本人ではない
#   godot --headless --path godot --fixed-fps 60 --script res://tests/parkour_film_test.gd
#   絵で見る：画面ありで、うしろに  -- --shots=<フォルダ>
var game: Node
var failed := false
var base := Vector3(0.0, 60.0, 0.0)
var shots := ""
var editor := "none"          # 頼む編集者（parkour_film_pro_test.gd は、名匠）
var seen := {}               # 撮った時：動き → [始まり, 終わり]


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	create_timer(170).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PARKOUR_FILM_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func block(size: Vector3, at: Vector3, color := Color(0.62, 0.36, 0.24)) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var look := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	look.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	look.material_override = mat
	body.add_child(look)
	game.add_child(body)
	body.global_position = base + at


# 流れている間、姿勢を毎コマ見る。body＝映画の中の体を返す関数
func watch(label: String, body: Callable, seated: Node3D) -> void:
	var f: Node = game.hooks.feature("parkour")
	var got := {}
	var wrong := 0
	var on_seat := false
	var off := 0.0
	var shot := {}
	var dust := false
	for i in 60 * 45:
		await process_frame
		if game.state != game.S.REPLAY:
			break
		var who: Node3D = body.call()
		if who == null or who.vis == null:
			continue
		var pose: Node = who.vis.skel.get_node_or_null("ParkourPose")
		var mode: String = pose.mode if pose != null else ""
		var t := float(game.replay_t)
		dust = dust or (mode == "slide" and game.hooks.feature("parkour").get_children().any(func(n: Node) -> bool: return n.is_in_group("dash_dust")))
		if seated != null:
			var mine: Node = seated.vis.skel.get_node_or_null("ParkourPose")
			on_seat = on_seat or (mine != null and mine.mode in ["slide", "hang", "climb", "vault", "roll"])
		if mode != "":
			got[mode] = int(got.get(mode, 0)) + 1
		for name: String in seen:
			var span: Array = seen[name]
			if t > float(span[0]) + 0.12 and t < float(span[1]) - 0.12:
				if mode != name:
					wrong += 1
				elif name == "slide":
					off = maxf(off, absf(pose.u - clampf((t - float(span[0])) / 0.75, 0.0, 1.0)))
				if shots != "" and t > (float(span[0]) + float(span[1])) * 0.5 and not shot.has(name):
					shot[name] = true
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("%s/%s_%s.png" % [shots, label, name])
	print("  ", label, " 出た姿勢 ", got, " 違ったコマ ", wrong, " 割合のずれ ", snappedf(off, 0.01))
	for name: String in ["slide", "climb"]:
		check(got.has(name), "%s：映画の中の体に「%s」の姿勢が出る" % [label, name])
	check(dust, "%s：滑り込みの土煙も、映画の中に出る" % label)
	check(wrong <= 4 and off < 0.12, "%s：撮った時と同じ時刻に、同じ形になる" % label)
	if seated != null:
		check(not on_seat, "%s：客席の本人は、つられて動かない" % label)


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(20)
	var flow: Node = game.production
	var f: Node = game.hooks.feature("parkour")
	var me: Node3D = game.local_player()
	game.h_accept_job(0)
	await frames(20)
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await frames(490)
	block(Vector3(30, 1, 60), Vector3(0, -0.5, -20), Color(0.5, 0.5, 0.5))
	block(Vector3(4, 1.4, 1.2), Vector3(0, 1.75, -6))
	block(Vector3(6, 2.2, 5), Vector3(0, 1.1, -18.5))
	me.global_position = base
	me.velocity = Vector3.ZERO
	me.aim_yaw = 0.0
	var cam: Node3D = game.film
	cam.restore([base + Vector3(9.0, 0.02, -9.0), Quaternion(Vector3.UP, PI * 0.5), true])
	cam.fov = 70.0
	game.h_take()
	for i in 400:
		if game.state == game.S.TAKE:
			break
		await physics_frame
	me.global_position = base
	me.aim_yaw = 0.0
	await frames(60)
	Input.action_press("move_forward")
	Input.action_press("run")
	var used := {}
	for i in 420:
		await physics_frame
		var z := me.global_position.z
		# 押したら、しばらく押したまま（毎コマ離して押し直すと、押した瞬間として届かない）
		if z < -3.7 and not used.has("crouch"):
			used["crouch"] = i
			Input.action_press("crouch")
		if z < -14.6 and not used.has("jump"):
			used["jump"] = i
			Input.action_press("jump")
		for n: String in used:
			if i == int(used[n]) + 4:
				Input.action_release(n)
		if f.mode != "":
			if not seen.has(f.mode):
				seen[f.mode] = [float(game.take_t), 0.0]
			seen[f.mode][1] = float(game.take_t)
		if me.global_position.y > base.y + 2.1 and f.mode == "" and z < -17.5:
			break
	for n: String in ["move_forward", "run", "crouch", "jump"]:
		Input.action_release(n)
	await frames(150)
	print("  撮った動き ", seen)
	check(seen.has("slide") and seen.has("climb"), "本番中に、滑り込みと、よじ登りをした")
	game._cut()
	await frames(5)
	check(game.state == game.S.RESULT and game.takes.size() == 1, "カットした")

	# 見返し（R）：本人の体が、撮った時の動きをくり返す
	if editor == "none":
		game.h_replay(0)
		await watch("見返し", func() -> Node3D: return me, null)
	# 試写会：映画の中は人形、本人は客席
	game.takes[0]["passed"][0] = true
	game.hooks.feature("editors").host_pick(editor)
	await frames(2)
	game.h_request_deliver(0)
	for i in 600:
		if game.state == game.S.REPLAY:
			break
		await physics_frame
	check(game.state == game.S.REPLAY, "試写会（%s）が流れ始めた" % editor)
	await watch("試写会_" + editor, func() -> Node3D: return game.replay_doubles.get(int(me.peer_id)), me)
	print("PARKOUR_FILM_", "FAIL" if failed else "OK")
	quit(1 if failed else 0)
