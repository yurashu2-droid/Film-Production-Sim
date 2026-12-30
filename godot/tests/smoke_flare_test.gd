extends SceneTree
# 発煙筒（features/smoke_flare.gd）：点ける・ふたをする・持って歩く・風・燃え尽きる・トーチから火が移る・朝の元どおり（会社の庭で、本物のプレイヤーの操作で）
#   godot --headless --path godot --fixed-fps 60 --script res://tests/smoke_flare_test.gd
const AT := Vector3(69.0, 0.05, 25.6)
var game: Node
var smoke: Node
var me: Node3D
var failed := false


func _initialize() -> void:
	create_timer(200).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, text: String) -> void:
	print("SMOKE_CHECK ", text, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func middle() -> Vector3:
	var sum := Vector3.ZERO
	for p: RefCounted in smoke.haze.puffs:
		sum += p.pos
	return sum / maxf(1.0, smoke.haze.puffs.size())


func wipe() -> void:
	game.host_ev("smoke_set", [{}, smoke.left, smoke.count, []])


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(120)
	smoke = game.hooks.feature("smoke_flare")
	me = game.local_player()
	check(smoke != null and smoke.flares.size() == 3, "発煙筒が3本ある")
	check(smoke.flares.all(func(p: Node) -> bool: return p.global_basis.y.y > 0.98 and p.linear_velocity.length() < 0.05), "3本とも立っている")
	var f: RigidBody3D = smoke.flares[0]
	var cap: Node3D = smoke._cap(f.pid)
	check(cap != null and cap.visible, "ふたが付いている")

	# 手に持って、F で点ける
	f.restore([AT, Quaternion.IDENTITY, false])
	me.global_position = AT + Vector3(0, 0, 1.4)
	me.aim_yaw = 0.0
	await frames(10)
	game.h_grab.rpc_id(1, f.pid)
	await frames(20)
	check(int(me.held) == int(f.pid), "手に持てる")
	check("火をつける" in str(smoke.hook_hud(me, "", "").get("keys_all", "")), "持つと、F の案内が出る")
	check(smoke.hook_f(me), "F で火をつける")
	await frames(60)
	check(smoke.lit.has(f.pid) and smoke.haze.puffs.size() >= 4 and not cap.visible, "煙が湧いて、ふたが飛ぶ（%d個）" % smoke.haze.puffs.size())
	check("ふたをする" in str(smoke.hook_hud(me, "", "").get("keys_all", "")), "点いている間は、ふたの案内")
	check(smoke.hook_f(me), "もう一度 F")
	await frames(40)
	var n0: int = smoke.haze.puffs.size()
	var rest := float(smoke.left[f.pid])
	await frames(60)
	check(not smoke.lit.has(f.pid) and smoke.haze.puffs.size() <= n0 and cap.visible, "ふたをすると、もう湧かない")
	check(is_equal_approx(rest, float(smoke.left[f.pid])) and rest < smoke.BURN - 0.8, "残りは減らない（%.1f 秒）" % rest)
	game.host_release(f)

	# 風が無ければ、その場に溜まる。送風機で流れる
	wipe()
	f.restore([AT, Quaternion.IDENTITY, false])
	smoke.host_light(f, true)
	await frames(300)
	var still := middle()
	check(Vector2(still.x - AT.x, still.z - AT.z).length() < 0.9 and still.y > AT.y + 0.4, "風が無ければ、筒のまわりに溜まる（ずれ %.2f・高さ %.2f）" % [Vector2(still.x - AT.x, still.z - AT.z).length(), still.y])
	var eye := AT + Vector3(0, 1.4, 4.0)
	var back := AT + Vector3(0, 1.0, -1.6)
	check(smoke.veiled(eye, back), "煙の向こうは見えない（光の残り %.2f）" % smoke.clear(eye, back))
	check(smoke.clear(eye + Vector3(5, 0, 0), back + Vector3(5, 0, 0)) > 0.95, "煙の無い所は見える")
	var rig: Node = game.hooks.feature("contraptions")
	var fan: RigidBody3D = null
	for p: Node in game.props.values():
		if p.kind == "scrap_fan" and not p.absent:
			fan = p
	check(fan != null, "送風機がある")
	fan.restore([AT + Vector3(-2.6, 0.0, 0), Quaternion(Vector3.UP, PI * 0.5), true])
	rig.fans[fan.pid] = -1.0
	await frames(150)
	var blown := middle()
	check(blown.x > still.x + 0.9, "送風機の風で、向こうへ流れる（%.2f → %.2f m）" % [still.x - AT.x, blown.x - AT.x])
	check(not smoke.veiled(eye, back), "風で流れると、うしろが見える（光の残り %.2f）" % smoke.clear(eye, back))
	rig.fans.erase(fan.pid)
	fan.restore([AT + Vector3(-9, 0, 6), Quaternion.IDENTITY, false])

	# 現場の突風と、爆風
	wipe()
	await frames(150)
	smoke.host_light(f, true)
	await frames(200)
	still = middle()
	smoke.gust(Vector3(0, 0, -1))
	await frames(70)
	check(middle().z < still.z - 1.2, "突風で、さらわれる（%.2f m）" % (middle().z - still.z))

	# 燃え尽きる
	smoke.left[f.pid] = 1.0
	await frames(90)
	check(not smoke.lit.has(f.pid) and float(smoke.left[f.pid]) <= 0.0, "残りが無くなると、消える")
	me.global_position = f.global_position + Vector3(0, 0, 1.3)
	game.h_grab.rpc_id(1, f.pid)
	await frames(15)
	check(not smoke.hook_f(me) and "空っぽ" in str(smoke.hook_hud(me, "", "").get("keys_all", "")), "空の筒は点かず、そう出る")
	game.host_release(f)
	await frames(700)
	check(smoke.haze.puffs.is_empty(), "煙は、最後に全部消える")

	# トーチの炎で点く
	var g: RigidBody3D = smoke.flares[1]
	g.restore([AT, Quaternion.IDENTITY, false])
	var torch: RigidBody3D = null
	for p: Node in game.props.values():
		if p.kind == "igniter" and not p.absent:
			torch = p
	check(torch != null, "点火トーチがある")
	torch.restore([AT + Vector3(0.45, 0.0, 0), Quaternion(Vector3.BACK, 0.35), true])
	rig.flames[torch.pid] = 2.0
	await frames(5)
	check(smoke.lit.has(g.pid), "トーチの炎を近づけると、点く")
	rig.flames.erase(torch.pid)
	# 投げても、煙の尾を引く
	g.launch(AT + Vector3(0, 0.8, 0), Vector3(5.0, 4.0, 0), Vector3.ZERO)
	await frames(70)
	var xs: Array = smoke.haze.puffs.map(func(p: RefCounted) -> float: return p.from.x)
	check(xs.max() - xs.min() > 2.0, "投げると、通った所に煙を引く（%.1f m）" % (xs.max() - xs.min()))

	# 朝
	smoke.hook_office_ready()
	await frames(5)
	check(smoke.lit.is_empty() and smoke.haze.puffs.is_empty() and smoke.left.values().all(func(v: float) -> bool: return v == smoke.BURN), "次の日の朝は、3本とも新しい")
	print("SMOKE_TEST_FAIL" if failed else "SMOKE_TEST_OK")
	quit(1 if failed else 0)
