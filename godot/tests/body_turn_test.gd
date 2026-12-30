extends SceneTree
# その場で大きく振り向いたら、体も向き直る（features/body_turn.gd）
#   ・見回すくらいでは動かない。後ろを向けば、体も付いてくる
#   ・ポーズの間は動かない。終われば付いてくる
#   ・本番でも同じ
#   godot --headless --path godot --fixed-fps 60 --script res://tests/body_turn_test.gd
var game: Node
var failed := false


func _initialize() -> void:
	create_timer(100).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("BODY_TURN_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


# 視線と体の向きの差（度）
func off(me: Node3D) -> float:
	var a: Vector3 = me.flat_forward()
	return rad_to_deg(absf(angle_difference(me.vis.rotation.y, atan2(a.x, a.z))))


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(60)
	var me: Node3D = game.local_player()
	Input.action_press("move_forward")
	await frames(20)
	Input.action_release("move_forward")
	await frames(40)
	check(off(me) < 8.0, "歩いた向きに、体が向いている（差 %.0f 度）" % off(me))
	var body: float = me.vis.rotation.y
	me.aim_yaw += deg_to_rad(45.0)
	await frames(60)
	check(absf(angle_difference(me.vis.rotation.y, body)) < 0.02, "45度見回しても、体は動かない")
	me.aim_yaw += deg_to_rad(125.0)
	var at: Vector3 = me.global_position
	await frames(8)
	var mid := off(me)
	await frames(50)
	check(mid > 15.0 and mid < 160.0, "一瞬で切り替わらず、途中の向きがある（8コマで残り %.0f 度）" % mid)
	check(off(me) < 5.0, "後ろを向くと、体も付いてくる（差 %.0f 度）" % off(me))
	check(me.global_position.distance_to(at) < 0.05, "その場から動かない")
	# ポーズの間は、体を保つ
	var clip: String = game.performance.selected_animation if game.get("performance") != null and game.performance.get("selected_animation") != null else "celebrate"
	me.start_performance(clip)
	await frames(4)
	if me.performance_active():
		body = me.vis.rotation.y
		me.aim_yaw += PI
		await frames(12)
		check(not me.performance_active() or absf(angle_difference(me.vis.rotation.y, body)) < 0.02, "ポーズの間は、見回しても体を保つ（%s）" % clip)
		me.cancel_performance()
		await frames(60)
		check(off(me) < 5.0, "ポーズが終わると、付いてくる")
	else:
		check(false, "ポーズを始められた（%s）" % clip)
	# 本番でも
	game.state = game.S.TAKE
	me.aim_yaw += PI
	await frames(60)
	check(off(me) < 5.0, "本番でも、体が付いてくる")
	print("BODY_TURN_TEST_FAIL" if failed else "BODY_TURN_TEST_OK")
	quit(1 if failed else 0)
