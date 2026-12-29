extends SceneTree
# 寝かせて組んだ背の高い怪獣（アーチの足・車・冷蔵庫・便器で 5.6m）を F で起こすと、立ったままでいる。強く押せば倒れる。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/monster_stand_test.gd
const KINDS := ["scrap_arch", "scrap_car_front_shell", "scrap_fridge", "scrap_toilet"]
const AT := [0.0, 2.215, 3.32, 4.735]          # 足から数えた、下の端
var game: Node
var failed := false
var parts: Array = []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("STAND_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


# 背中を床にそろえて寝かせ、つなぎ目に3点ずつ塗る（人が床で組む時の形。頭の方が、足より前へ出る）
func lay(where: Vector3) -> void:
	var b := Basis(Vector3.BACK, -PI * 0.5) * Basis(Vector3.UP, -PI * 0.5)
	for i in 4:
		var p: Node3D = parts[i]
		p.set_absent(false)
		p.set_fixed(false)
		p.restore([where + Vector3(float(AT[i]), p.half.z - p.center.z + 0.012, 0), b.get_rotation_quaternion(), true])
	await frames(6)
	var d: Dictionary = game.adhesive.snapshot()
	d["pairs"] = []
	for i in 3:
		for w: Vector3 in [Vector3(0.3, -0.004, -0.15), Vector3(-0.3, -0.004, -0.15), Vector3(0.0, -0.004, 0.1)]:
			var at: Vector3 = parts[i + 1].to_global(w)
			d["pairs"].append({"a": parts[i].pid, "b": parts[i + 1].pid, "pa": parts[i].to_local(at), "pb": w, "joined": true})
	game.adhesive.restore(d)
	await frames(10)


func tilt() -> float:
	return rad_to_deg(parts[2].global_basis.y.angle_to(Vector3.UP))


func rise() -> void:
	var me: Node3D = game.local_player()
	me.global_position = parts[2].center_global() + Vector3(0, 0, 2.4)
	me.global_position.y = 0.05
	await frames(10)
	game.h_prop_action(parts[2].pid)
	await frames(6)
	check(game._topple.busy(parts[2]), "F で起き上がり始める")


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(20)
	var flow: Node = game.production
	game.h_accept_job(30)
	await frames(60)
	game.local_player().global_position = game.truck.global_position + Vector3(-2.6, 0.1, 0.0)
	await frames(40)
	game.h_depart()
	for i in 1800:
		if flow.phase == 4: break
		await physics_frame
	check(flow.phase == 4, "現場に着いた")
	for kind: String in KINDS:
		for p: Node3D in game.props.values():
			if p.kind == kind:
				parts.append(p)
				break
	check(parts.size() == 4, "部品がそろっている")
	await lay(Vector3(2.0, 0, -5.0))
	flow.cast_set(parts[2].pid, "monster", 0, 1)
	flow.casting[parts[2].pid] = "monster"
	await rise()
	await frames(120)
	var early := tilt()
	var most := 0.0
	for i in 600:
		await physics_frame
		most = maxf(most, tilt())
	check(early < 8.0 and most < 8.0, "起きた後、10秒たっても立っている（傾き %.1f度、いちばん %.1f度）" % [early, most])
	check(parts[2].global_position.y > 3.0, "胴は、足の上にある（%.2fm）" % parts[2].global_position.y)
	# 少し小突いても、戻る
	parts[2].apply_central_impulse(Vector3(-6.0, 0, 0))
	await frames(240)
	check(tilt() < 8.0, "軽く小突いても、立ち直る（%.1f度）" % tilt())
	# 撮り直しと同じ：いまの形をしまって、倒してから、戻す
	var was: Array = parts.map(func(p: Node3D) -> Array: return p.get_state())
	game.local_player().global_position = parts[0].global_position + Vector3(0, 0.05, 1.8)
	await frames(10)
	game.h_prop_action(parts[0].pid)
	await frames(200)
	check(tilt() > 60.0, "F で、ばったり倒れる（%.1f度）" % tilt())
	for i in 4:
		parts[i].restore(was[i])
	await frames(300)
	check(tilt() < 8.0, "撮り直しで元の形に戻しても、立っている（%.1f度）" % tilt())
	# 強く押す（爆風くらい）
	for p: RigidBody3D in parts:
		p.sleeping = false
		p.linear_velocity += Vector3(-1.4, 0, 0) * p.global_position.y
		p.angular_velocity += Vector3(0, 0, 1.4)
	await frames(240)
	check(tilt() > 40.0, "強く押されたら、踏ん張りきれずに倒れる（%.1f度）" % tilt())
	print("MONSTER_STAND_FAIL" if failed else "MONSTER_STAND_OK")
	quit(1 if failed else 0)
