extends SceneTree
# パルクール（features/parkour.gd）。本物のキー入力で動かして確かめる：
#   ・走りながら低い箱の前で跳ぶと、止まらずに跳び越える。その場で跳ぶだけなら、今までどおり
#   ・高い台には、跳びついてぶら下がり、よじ登る。軽い物の縁には、つかまれない
#   ・走りながらしゃがむと滑り込み、低いすき間を抜ける。抜けるまで立ち上がらない
#   ・宙でしゃがむを押して着地すると転がる。のびずに済む高さが上がる
#   ・姿勢の部品が全部の骨を決めている間も、終われば元の動きに戻る
#   godot --headless --path godot --fixed-fps 60 --script res://tests/parkour_test.gd
var game: Node
var failed := false
var base := Vector3.ZERO
var made: Array = []


func _initialize() -> void:
	create_timer(150).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PARKOUR_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func press(names: Array, on: bool = true) -> void:
	for n: String in names:
		if on: Input.action_press(n)
		else: Input.action_release(n)


func block(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	game.add_child(body)
	body.global_position = base + at
	made.append(body)
	return body


func tall_of(me: Node3D) -> float:
	for c: Node in me.get_children():
		if c is CollisionShape3D:
			return ((c as CollisionShape3D).shape as CapsuleShape3D).height
	return 0.0


# 頭の骨の高さ
func top_of(me: Node3D) -> float:
	var sk: Skeleton3D = me.vis.skel
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("HEAD")).origin).y - me.global_position.y


# 何も無い所から、-Z へ向いて始める
func reset(me: Node3D, at: Vector3 = Vector3.ZERO) -> void:
	press(["move_forward", "run", "jump", "crouch"], false)
	for b: Node in made:
		b.queue_free()
	made = []
	await frames(30)
	me.global_position = base + at
	me.velocity = Vector3.ZERO
	me.aim_yaw = 0.0
	await frames(20)


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(20)
	var f: Node = game.hooks.feature("parkour")
	var me: Node3D = game.local_player()
	check(f != null, "パルクールの仕組みが、登録されている")
	# 空の上に、広い床を作って、そこで試す
	base = Vector3(0.0, 60.0, 0.0)
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(60, 1, 60)
	gs.shape = gb
	ground.add_child(gs)
	game.add_child(ground)
	ground.global_position = base + Vector3(0, -0.5, 0)
	await reset(me)

	# 跳び越える
	block(Vector3(3, 0.8, 0.5), Vector3(0, 0.4, -5))
	press(["move_forward", "run"])
	var slow := 99.0
	var used := false
	for i in 150:
		await physics_frame
		var z: float = me.global_position.z
		if z < -3.55 and z > -4.6 and f.mode == "" and not used:
			press(["jump"])
			await physics_frame
			await physics_frame
			press(["jump"], false)
		used = used or f.mode == "vault"
		if used:
			slow = minf(slow, Vector2(me.velocity.x, me.velocity.z).length())
		if z < -7.0:
			break
	check(used, "走りながら低い箱の前で跳ぶと、跳び越える動きになる")
	check(me.global_position.z < -6.9, "箱の向こうへ着く（%.2f）" % me.global_position.z)
	check(slow > 4.0, "越える間も、止まらない（いちばん遅くて %.1f m/秒）" % slow)
	await frames(20)
	check(f.mode == "" and me.is_on_floor(), "終わったら、ふつうに走っている")
	check((f._poses[me.peer_id].pose as SkeletonModifier3D).influence < 0.05, "姿勢の部品は、効き終わっている")

	# 高い台：跳びついて、よじ登る
	await reset(me)
	block(Vector3(4, 2.4, 3), Vector3(0, 1.2, -4))
	press(["move_forward"])
	var hung := false
	for i in 220:
		await physics_frame
		if me.global_position.z < -1.95 and me.is_on_floor() and me.global_position.y < base.y + 0.5 and i % 12 == 0:
			press(["jump"])
			await physics_frame
			await physics_frame
			press(["jump"], false)
		hung = hung or f.mode == "hang"
		if me.global_position.y > base.y + 2.35 and me.is_on_floor() and f.mode == "":
			break
	press(["move_forward"], false)
	check(hung, "2.4m の台の縁に、ぶら下がる")
	check(me.global_position.y > base.y + 2.3 and me.is_on_floor(), "よじ登って、上に立つ（%.2f m）" % (me.global_position.y - base.y))

	# 高すぎる台には届かない
	await reset(me)
	block(Vector3(4, 3.4, 3), Vector3(0, 1.7, -4))
	press(["move_forward"])
	hung = false
	for i in 90:
		await physics_frame
		if i % 30 == 10: press(["jump"])
		if i % 30 == 14: press(["jump"], false)
		hung = hung or f.mode != ""
	check(not hung, "3.4m の台には、届かない")

	# 手を離す
	await reset(me)
	block(Vector3(4, 2.3, 3), Vector3(0, 1.15, -4))
	press(["move_forward"])
	for i in 120:
		await physics_frame
		if me.global_position.z < -1.95 and i % 12 == 0: press(["jump"])
		if i % 12 == 4: press(["jump"], false)
		if f.mode == "hang":
			break
	press(["move_forward", "jump"], false)
	await frames(60)
	check(f.mode == "hang", "前を押していなければ、ぶら下がったまま待つ")
	press(["crouch"])
	await frames(3)
	press(["crouch"], false)
	await frames(40)
	check(f.mode == "" and me.global_position.y < base.y + 0.2, "しゃがむを押すと、手を離して降りる")

	# 滑り込む
	await reset(me)
	block(Vector3(4, 1.4, 1.2), Vector3(0, 1.75, -7))         # 床から 1.05m のすき間
	press(["move_forward", "run"])
	used = false
	var stuck := false
	for i in 200:
		await physics_frame
		if me.global_position.z < -4.6 and not used:
			press(["crouch"])
			await physics_frame
			await physics_frame
			press(["crouch"], false)
		used = used or f.mode == "slide"
		if me.global_position.z < -8.6:
			break
	check(used and me.global_position.z < -8.5, "滑り込んで、1.05m のすき間を抜ける（%.2f）" % me.global_position.z)
	await frames(60)
	check(is_equal_approx(tall_of(me), 1.5), "立ち上がると、体の当たりの高さは元に戻る")

	# しゃがむと、飛んで来た物が頭の上を抜ける。立っていれば当たる
	for low: bool in [false, true]:
		await reset(me)
		press(["crouch"], low)
		await frames(40)
		var bag: RigidBody3D = game.stage.spawn("sandbag", base + Vector3(0, 1.28, -1.6), 0.0)
		await frames(1)
		bag.launch(base + Vector3(0, 1.28, -1.6), Vector3(0, 0.75, 9.0), Vector3.ZERO)
		var past := false
		for i in 30:
			await physics_frame
			past = past or bag.global_position.z > base.z + 1.0 and bag.global_position.y > base.y + 0.9
		check(past == low, "%s、飛んで来た袋%s" % ["しゃがむと" if low else "立っていると", "は、頭の上を抜ける" if low else "に当たる"])
		if low:
			check(top_of(me) < 1.35, "しゃがんだ頭は低い（%.2f）" % top_of(me))
			block(Vector3(3, 0.6, 3), Vector3(0, 1.5, 0))         # 床から 1.2m の天井
			press(["crouch"], false)
			await frames(30)
			check(is_equal_approx(tall_of(me), f.CROUCH_TALL) and me.global_position.distance_to(base) < 0.6, "天井の下では、体の当たりは低いまま")
			for b: Node in made: b.queue_free()
			made = []
			await frames(20)
			check(is_equal_approx(tall_of(me), 1.5), "天井が無くなると、元の高さに戻る")
		press(["crouch"], false)

	# 転がって受け身
	for row: Array in [[4.4, true, false], [4.4, false, true], [6.5, true, true]]:
		await reset(me)
		me.global_position = base + Vector3(0, float(row[0]), 0)
		me.velocity = Vector3(0, 0, -4)
		press(["move_forward", "run"])
		if bool(row[1]): press(["crouch"])
		var downed := false
		var rolled := false
		for i in 120:
			await physics_frame
			downed = downed or float(me.down) > 0.0
			rolled = rolled or f.mode == "roll"
			if i == 60: press(["crouch"], false)
		check(downed == bool(row[2]), "%.1fm から%s降りると、%s" % [row[0], "転がって" if row[1] else "そのまま", "のびる" if row[2] else "のびない"])
		if bool(row[1]) and not bool(row[2]):
			check(rolled, "転がる動きになる")
		press(["move_forward", "run", "crouch"], false)
		await frames(200)

	# 物を持っている間は、出ない
	await reset(me)
	block(Vector3(3, 0.8, 0.5), Vector3(0, 0.4, -5))
	me.held = 1
	press(["move_forward", "run"])
	used = false
	for i in 90:
		await physics_frame
		if i % 10 == 5: press(["jump"])
		if i % 10 == 8: press(["jump"], false)
		me.held = 1
		used = used or f.mode != ""
	me.held = 0
	press(["move_forward", "run", "jump"], false)
	check(not used, "物を持っている間は、出ない")
	print("PARKOUR_", "FAIL" if failed else "OK")
	quit(1 if failed else 0)
