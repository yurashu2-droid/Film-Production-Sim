extends SceneTree
# ミュージックビデオの依頼（production_script.gd の 31番）を、本物の採点で通す。
#   歌い出し → カメラをゆっくり向けても進まない → 速く振ると次へ → 風 → 振る → 時間が止まる（動くと数え直し・宙の物が無いと数えない） → 振る →
#   跳ぶ → 振る → ミラーボールの前で決め → 精算に、宙の物と1周が載る
#   godot --headless --path godot --fixed-fps 60 --script res://tests/mv_test.gd
var game: Node
var flow: Node
var beats: Node
var frozen: Node
var me: CharacterBody3D
var cam: Node
var failed := false

const WHO := Vector3(0, 0.05, 0)


func _initialize() -> void:
	create_timer(170).timeout.connect(func(): print("MV_TIMEOUT"); quit(2))
	run.call_deferred()


func check(ok: bool, text: String) -> void:
	print("MV_CHECK ", text, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func kind(k: String) -> RigidBody3D:
	for p: Node in game.props.values():
		if p.kind == k:
			return p
	return null


func place(p: Node, at: Vector3, yaw: float = 0.0, fixed := false) -> void:
	p.set_absent(false)
	p.restore([flow.site_center() + at, Quaternion(Vector3.UP, yaw), fixed])


# カメラを、その点へ向けた時の向き
func yaw_to(look: Vector3) -> float:
	var d: Vector3 = cam.global_basis.inverse() * (flow.site_center() + look - (cam.global_position + Vector3(0, cam.head_y, 0)))
	cam.cam_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	return atan2(-d.x, -d.z)


func aim(look: Vector3, fov: float) -> void:
	cam.cam_yaw = yaw_to(look)
	cam.fov = fov


# sec 秒かけて、その点へ振る
func pan(look: Vector3, sec: float) -> void:
	var from: float = cam.cam_yaw
	var by := wrapf(yaw_to(look) - from, -PI, PI)
	var n := int(sec * 60.0)
	for k in n:
		cam.cam_yaw = from + by * smoothstep(0.0, 1.0, float(k + 1) / n)
		await physics_frame
	await ticks(40)          # カメラは、少し遅れてついてくる


func stand(at: Vector3) -> void:
	me.global_position = flow.site_center() + at
	me.velocity = Vector3.ZERO
	await ticks(50)


func wait_lit(i: int, limit: float) -> bool:
	for k in int(limit * 60.0):
		if beats.lit[i]:
			return true
		await physics_frame
	print("  なぜ：", beats._top_reason(i), "  場面=", beats.scene, " 判定=", game.state)
	return bool(beats.lit[i])


# カメラを、歌手のまわりで回す（deg 度。sec 秒）
func go_round(deg: float, sec: float, each := Callable()) -> void:
	var c: Vector3 = flow.site_center() + WHO
	var from: Vector3 = cam.global_position - c
	var n := int(sec * 60.0)
	for k in n:
		var at := c + from.rotated(Vector3.UP, deg_to_rad(deg) * float(k + 1) / n)
		cam.global_position = Vector3(at.x, cam.global_position.y, at.z)
		cam.cam_yaw = yaw_to(WHO + Vector3(0, 1.2, 0))
		if each.is_valid():
			each.call(k)
		await physics_frame


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await ticks(10)
	flow = game.production
	beats = game.beats
	frozen = game.hooks.feature("frozen_time")
	me = game.local_player()
	var S: Dictionary = game.S
	var job := -1
	for i in flow.JOBS.size():
		if str(flow.JOBS[i].get("board", "")) == "mv":
			job = i
	flow.day = 5
	flow.daily = true
	game.h_accept_job(job)
	await ticks(20)
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await ticks(3)
	game.h_depart()
	await ticks(490)
	check(flow.phase == 4 and game.state == S.PREP, "現場で準備中")
	game.hooks.feature("stand_ins").h_cast_actor("player", int(me.peer_id), 0)
	cam = game.camera_switcher.cameras[0]
	place(cam, Vector3(0, 0, 3.4), 0.0, true)
	for i in 2:
		place(game.spots[i], [Vector3(-3.0, 0, 4.6), Vector3(3.4, 0, 4.4)][i], 0.0)
		game.spots[i].level = 3
	await stand(WHO)
	for i in 2:
		game._aim_spot(game.spots[i], flow.site_center() + WHO + Vector3(0, 1.2, 0))
	game.host_ev("camera_program", [cam.pid])
	place(flow.script_prop, Vector3(0.9, 0, 0.9))
	aim(WHO + Vector3(0, 1.3, 0), 40.0)
	await ticks(20)
	check(beats.missing_cast().is_empty(), "歌手に、班の人が入っている（ダンサーは、いなくてもいい）")

	place(kind("scrap_toilet"), Vector3(3.6, 0, 2.0))
	await ticks(5)
	game.h_cast(kind("scrap_toilet").pid, "moon")
	game.h_take()
	for i in 400:
		if game.state == S.TAKE:
			break
		await physics_frame
	game.h_beat(1)
	await ticks(5)
	check(beats.scene == 0, "歌い出しから")
	check(await wait_lit(0, 6.0), "1 歌い出しが撮れた（一人の寄り）")
	await pan(Vector3(-4.6, 1.2, 0), 2.4)
	check(beats.scene == 0, "ゆっくり向きを変えても、進まない")
	# 向きの少しちがうカメラへ切り替えても、振ったことにはしない（1コマで向きが変わるので、とても速く見える）
	var other: Node = game.camera_switcher.cameras[1]
	place(other, Vector3(0.4, 0, 3.4), 0.0, true)
	other.cam_yaw = cam.cam_yaw + 0.55
	other.settle()
	await ticks(10)
	for c: Node in [other, cam, other, cam]:
		game.host_ev("camera_program", [c.pid])
		await ticks(12)
	check(beats.scene == 0, "カメラを切り替えても、次の場面へ進まない")
	place(other, Vector3(9, 0, 9))
	# 物に貼ったカメラが速く回っても、振ったことにはしない
	cam.taped = true
	await pan(WHO + Vector3(0, 1.3, 0), 0.3)
	await pan(Vector3(-4.6, 1.2, 0), 0.3)
	check(beats.scene == 0, "貼ったカメラが速く回っても、次の場面へ進まない")
	cam.taped = false
	await ticks(10)
	await pan(WHO + Vector3(0, 1.3, 0), 0.3)
	check(beats.scene == 1, "速く振ると、次の場面へ")

	# ---- 風
	var fan := kind("scrap_fan")
	var rig: Node = game.hooks.feature("contraptions")
	place(fan, Vector3(1.9, 0, 0), 0.0, true)
	for q in 8:
		fan.global_basis = Basis(Vector3.UP, q * PI / 4.0)
		if rig.in_wind(fan, me.global_position + Vector3(0, 1.2, 0)):
			break
	check(not beats.lit[1], "送風機が止まっている間は、撮れない")
	if not fan.pid in rig.fans:
		rig.h_fan(fan.pid)
	check(await wait_lit(1, 6.0), "2 風の中で歌う")
	place(fan, Vector3(9, 0, 9))
	await pan(Vector3(-4.6, 1.2, 0), 0.25)
	await pan(WHO + Vector3(0, 1.3, 0), 0.3)
	check(beats.scene == 2, "振って、3つめの場面へ")

	# ---- 時間が止まる
	await go_round(80.0, 2.0)
	check(not beats.lit[2], "宙の物が無いと、数えない：" + beats._top_reason(2))
	var boxes: Array = [kind("scrap_teapot"), kind("scrap_pie"), kind("scrap_toilet")].filter(func(p: Variant) -> bool: return p != null)
	for k in boxes.size():
		place(boxes[k], Vector3([-0.8, 0.8, 0.0][k], 1.7 + 0.2 * k, [0.1, -0.2, -0.7][k]), 0.4 * k, true)      # 宙に固定（つるした・接着した、の代わり）
	await ticks(20)
	for p: Node3D in boxes:
		print("  ", p.kind, " 高さ ", p.global_position.y, " 速さ ", frozen.speed(p), " 宙 ", frozen.is_floating(p), " 写る ", beats._covers(p))
	check(frozen.floating().size() >= 2, "宙に止まった物が %d つ" % frozen.floating().size())
	# 爆風で飛んだ物：流れている間は数えないが、スロー光線を浴びていれば数える
	var slow: Node = game.hooks.feature("slow_ray")
	var home: Vector3 = boxes[0].global_position
	for i in 12:
		boxes[0].global_position.y += 1.2 / 60.0
		await physics_frame
	var lit_before: Array = slow.props_in
	check(not frozen.is_floating(boxes[0]), "秒速 %.1fm で流れる物は、数えない" % frozen.speed(boxes[0]))
	slow.props_in = lit_before + [int(boxes[0].pid)]
	check(frozen.is_floating(boxes[0]), "光を浴びていれば、流れていても数える")
	slow.props_in = lit_before
	boxes[0].global_position = home
	await ticks(20)
	beats._orbit_sum = 0.0
	await go_round(40.0, 1.0, func(k: int) -> void: me.global_position.x = flow.site_center().x + 0.5 * sin(k * 0.12))
	check(not beats.lit[2], "動くと、数え直し：" + beats._top_reason(2))
	await stand(WHO)
	await go_round(-360.0, 6.0)
	check(beats.lit[2], "3 時間が止まった（カメラだけが動く）")
	check(absf(frozen.turned) > 5.8, "ぐるりと1周 %.2f" % absf(frozen.turned))
	for p: Node in boxes:
		place(p, Vector3(8, 0, 8))
	place(cam, Vector3(0, 0, 4.6), 0.0, true)
	aim(Vector3(-4.6, 1.2, 0), 60.0)
	await ticks(10)
	await pan(WHO + Vector3(0, 1.0, 0), 0.3)
	check(beats.scene == 3, "振って、4つめの場面へ")

	# ---- 跳ぶ（滑り込む）
	await stand(Vector3(-2.2, 0.05, 0))
	me.aim_yaw = -PI * 0.5
	Input.action_press("move_forward")
	Input.action_press("run")
	await ticks(34)
	Input.action_press("crouch")
	await ticks(40)
	for a: String in ["move_forward", "run", "crouch"]:
		Input.action_release(a)
	check(await wait_lit(3, 3.0), "4 サビで体を張る（滑り込む）")
	place(cam, Vector3(0, 0, 3.4), 0.0, true)
	aim(Vector3(-4.6, 1.2, 0), 40.0)
	cam.settle()
	await ticks(10)
	check(beats.scene == 3, "カメラを置き直しただけでは、進まない")
	await pan(WHO + Vector3(0, 1.3, 0), 0.6)        # 三脚はねばるので、ふつうの人が振ると、このくらいの速さになる
	check(beats.scene == 4, "約50度を0.6秒で振って、最後の場面へ")

	# ---- 決め
	var ball: Node = boxes[-1]
	place(ball, Vector3(0.7, 1.5, -0.4), 0.0, true)
	await stand(WHO)
	print("  月 ", ball.kind, " 写る ", beats._covers(ball), " ", game.judge.look().get("moon"))
	check(await wait_lit(4, 6.0), "5 ミラーボールの前で決め")
	for i in 1500:                                  # 全部撮れたら、つづき（引いて、一人になる）を15秒待ってから、ひとりでにカットがかかる
		if game.state != S.TAKE:
			break
		await physics_frame
	await ticks(30)
	var lines: Array = frozen.hook_fee_lines(game.takes.size() - 1)
	print("MV_LINES ", lines)
	check(lines.size() >= 2, "精算に、宙の物と1周が載る")
	# 裏側の映像のひとことは、この台本に合った物（ビルの話はしない）
	var mk: Node = game.hooks.feature("rig_making")
	mk._stunt = true
	mk.steps = [[1.0, 1, Vector3.ZERO]]
	check(str(mk.cues()[1][1]) == mk.SAY_STILL, "裏側を見た依頼主：" + str(mk.cues()[1][1]))
	mk._stunt = false
	mk.steps = []
	print("MV_TEST_FAIL" if failed else "MV_TEST_OK")
	quit(1 if failed else 0)
