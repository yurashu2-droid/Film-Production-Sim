extends SceneTree
# 飴ガラス（features/candy_glass.gd）：割れる・割れない境目、枠へのはめ直し、朝の元どおり（会社の庭で、本物のプレイヤーの操作で）
#   godot --headless --path godot --fixed-fps 60 --script res://tests/candy_glass_test.gd
var game: Node
var glass: Node
var me: Node3D
var failed := false


func _initialize() -> void:
	create_timer(200).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, text: String) -> void:
	print("GLASS_CHECK ", text, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func key(on: bool, names: Array) -> void:
	for n: String in names:
		if on:
			Input.action_press(n)
		else:
			Input.action_release(n)


# 窓の前（+Z 側へ away m）に立って、窓へ向かって進む。最後に、窓のどちら側にいるかを返す
func go(away: float, run_it: bool, sec: float) -> float:
	var x: Transform3D = glass._opening()
	me.velocity = Vector3.ZERO
	me.global_position = x * Vector3(0, -1.0, away)
	var ahead: Vector3 = -x.basis.z
	me.aim_yaw = atan2(-ahead.x, -ahead.z)
	me.aim_pitch = 0.0
	await frames(20)
	key(true, ["move_forward"] + (["run"] if run_it else []))
	await frames(int(sec * 60))
	key(false, ["move_forward", "run"])
	await frames(10)
	return (x.affine_inverse() * me.global_position).z


func broken(p: Node) -> bool:
	return glass.gone.has(p.pid)


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(150)
	glass = game.hooks.feature("candy_glass")
	me = game.local_player()
	check(glass != null and glass.panes.size() == 3 and glass.bottles.size() == 3, "窓の枠・板3枚・びん3本がある")
	check(glass.inside == glass.panes[0].pid and glass.panes[0].absent, "1枚は、枠に入っている")
	for i in [1, 2]:
		var p: RigidBody3D = glass.panes[i]
		var up: float = p.global_basis.y.dot(Vector3.UP)
		check(up > 0.95 and not broken(p) and p.linear_velocity.length() < 0.05, "台に立て掛けた板 %d は、倒れずに止まっている（立ち %.3f）" % [i, up])
	check(glass.bottles.all(func(b: Node) -> bool: return b.global_basis.y.y > 0.98), "びんは立っている")
	check(glass.frame.global_basis.y.y > 0.99, "窓の枠は立っている")
	check(not (glass.see_through() as Array).is_empty(), "板ガラスは、撮影の判定で素通しにする")

	# 歩く → 止まる / 走る → 割れて通り抜ける
	var z := await go(2.2, false, 1.6)
	check(glass.inside != 0 and z > 0.0, "歩いて当たると、止まる（割れない。%.2f）" % z)
	z = await go(3.2, true, 1.2)
	check(glass.inside == 0 and broken(glass.panes[0]) and z < -0.5, "走って突っこむと、割れて通り抜ける（%.2f）" % z)
	check(glass._bursts.size() == 1 and glass._teeth.mesh != null, "破片が出て、枠のふちに少し残る")

	# はめ直す
	var spare: RigidBody3D = glass.panes[1]
	var x: Transform3D = glass._opening()
	me.global_position = x * Vector3(0, -1.0, 2.2)
	me.aim_yaw = atan2(x.basis.z.x, x.basis.z.z)
	me.aim_pitch = 0.0
	me.velocity = Vector3.ZERO
	spare.restore([x * Vector3(0, 0.1, 1.3), Quaternion(x.basis), false])
	await frames(3)
	game.h_grab(spare.pid)
	await frames(30)
	check(me.held == spare.pid and not broken(spare), "板を持てる")
	check(str(glass.hook_hud(me, "", "").get("keys_all", "")).begins_with("F 枠にはめる"), "空の枠を見ると、案内が出る")
	check(glass.hook_f(me), "F が効く")
	await frames(5)
	check(glass.inside == spare.pid and spare.absent and me.held == 0 and glass._teeth.mesh == null, "枠に、板がはまった")

	# 物が当たる
	var bag: RigidBody3D = game.stage.spawn("sandbag", x * Vector3(0, 0.0, 1.6), 0.0)
	await frames(1)
	bag.launch(x * Vector3(0, 0.0, 1.6), -x.basis.z * 5.0 + Vector3.UP, Vector3.ZERO)
	await frames(40)
	check(glass.inside == 0 and broken(spare), "投げた砂袋で、窓が割れる")
	check((x.affine_inverse() * bag.global_position).z < -0.3, "砂袋は、窓を突き抜けた")

	# 持てる板：そっと倒れても割れない／落とすと割れる
	var last: RigidBody3D = glass.panes[2]
	var open := Vector3(69.0, 0.1, 25.6)          # 庭の、何も置いていない所
	last.restore([open + Vector3(0, 0.98, 0), Quaternion.IDENTITY, false])
	await frames(2)
	last.apply_central_impulse(Vector3(0, 0, 1.0))
	await frames(150)
	check(absf(last.global_basis.z.y) > 0.9 and not broken(last), "立てた板が、ぱたんと倒れただけでは割れない")
	last.restore([open + Vector3(0, 1.6, 0), Quaternion(Vector3.RIGHT, PI * 0.5), false])
	await frames(80)
	check(broken(last), "高い所から落とすと、割れる")

	# びん
	var b0: RigidBody3D = glass.bottles[0]
	b0.restore([open + Vector3(1.5, 0.12, 0), Quaternion.IDENTITY, false])
	await frames(40)
	check(not broken(b0), "びんを、低い所から置いても割れない")
	b0.restore([open + Vector3(1.5, 1.3, 0), Quaternion.IDENTITY, false])
	await frames(60)
	check(broken(b0), "びんを落とすと、割れる")
	game.host_ev("burst", [(glass.bottles[1] as Node3D).global_position + Vector3(1.5, 0.3, 0), 0.0])
	await frames(5)
	check(broken(glass.bottles[1]) and broken(glass.bottles[2]), "爆発で、近くのびんが割れる")

	# 次の朝
	glass.hook_office_ready()
	await frames(120)
	check(glass.gone.is_empty() and glass.inside == glass.panes[0].pid and glass._bursts.is_empty(), "次の日の朝、元の数に戻る（破片も片づく）")
	check([1, 2].all(func(i: int) -> bool: return glass.panes[i].global_basis.y.y > 0.95 and glass.panes[i].global_position.distance_to(glass.RACK_AT) < 1.6), "板は、台に戻っている")
	check(glass.bottles.all(func(b: Node) -> bool: return not b.absent and b.global_position.distance_to(glass.RACK_AT) < 2.0), "びんも、戻っている")
	print("GLASS_FAIL" if failed else "GLASS_TEST_OK")
	quit(1 if failed else 0)
