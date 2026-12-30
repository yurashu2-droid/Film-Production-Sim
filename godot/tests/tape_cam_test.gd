extends SceneTree
# カメラをテープで貼る（features/tape_cam.gd）を確かめる。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/tape_cam_test.gd
# 岩に埋め込む・顔の前・背中・壁・下向きの面／貼った物について行く／ゆるむ → 落ちる／貼り直す／持つとはがれる／
# 撮り直しで貼り方が戻る／見返しでも同じ所から写す／野次馬が、撮り方で増える（同じ撮り方は、1本に1回）
var game: Node
var flow: Node
var beats: Node
var crowd: Node
var tape: Node
var cams: Array
var rock: RigidBody3D
var me: Node3D
var S: Dictionary
var failed := false


# 描く直前（全員の _process のあと）に、カメラと岩のずれを測る
class Late extends Node:
	var what: Callable
	func _process(_delta: float) -> void:
		if what.is_valid():
			what.call()


func _initialize() -> void:
	create_timer(170).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("TAPE_CAM_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func place(prop: Node, pos: Vector3, yaw: float = 0.0) -> void:
	if prop.holder != 0:
		game.host_release(prop)
	if prop.rider_of != 0:
		game.host_unload(prop)
	prop.restore([pos, Quaternion(Vector3.UP, yaw), false])


# 本物の操作の道すじ：カメラを持って、狙って、貼る（ホストの受け口を通す）
func stick(cam: RigidBody3D, from: Vector3, to: Vector3) -> bool:
	me.global_position = Vector3(from.x, maxf(from.y - 1.5, 0.05), from.z)
	await frames(2)
	if cam.holder == 0:
		cam.restore([from + Vector3(0, 0, 0), Quaternion.IDENTITY, false])
		game.h_grab(cam.pid)
	tape.h_tape(from, (to - from).normalized(), Vector3.FORWARD)
	await frames(2)
	return tape.is_taped(cam)


# 貼った相手から見た、レンズの場所
func lens_in(cam: RigidBody3D, base: Transform3D) -> Transform3D:
	return base.orthonormalized().affine_inverse() * cam.view_cam.global_transform.orthonormalized()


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
	me = game.local_player()
	crowd = game.hooks.feature("onlookers")
	tape = game.hooks.feature("tape_cam")
	check(tape != null, "仕組みが入っている")
	flow.day = 2
	game.hooks.feature("scene_more").off = true          # 場面のつづき（scene_more_test・more_scripts_test）は、ここでは付けない
	game.h_accept_job(9)
	await frames(20)
	game.h_open_order()
	game.h_order_set("boulder", 1)
	game.h_order_confirm()
	await frames(10)
	rock = game.hooks.feature("boulder").rock
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await frames(490)
	cams = game.camera_switcher.cameras
	var had_tripod: bool = cams[0].tripod
	place(rock, Vector3(-4.0, 0.02, 1.0))
	await frames(20)
	# ---- 岩（丸い物）：埋め込む ----
	var mid: Vector3 = rock.center_global()
	check(await stick(cams[0], mid + Vector3(1.8, 0.7, 1.0), mid), "岩に貼れる")
	check(cams[0].holder == 0 and me.held == 0, "貼ると、手から離れる")
	check(tape.way(cams[0]) == "roll" and tape.key(cams[0]) == "on:boulder" and tape.name_of(cams[0]) == "大岩", "丸い物は埋め込む（%s・%s・%s）" % [tape.way(cams[0]), tape.key(cams[0]), tape.name_of(cams[0])])
	var out: float = cams[0].view_cam.global_position.distance_to(mid)
	check(out < 0.85 and out > 0.7 and cams[0].shoot_dir().dot((cams[0].view_cam.global_position - mid).normalized()) > 0.98, "レンズは岩の面のすぐ内側で、外を向く（%.2f）" % out)
	check(not cams[0].tripod, "三脚から外れている")
	var was := lens_in(cams[0], rock.global_transform)
	rock.launch(rock.global_position, Vector3(2.0, 0, 0), Vector3(0, 0, -2.4))
	var low := INF
	var turned := 0.0
	var dir0: Vector3 = cams[0].shoot_dir()
	for i in 130:
		await physics_frame
		await process_frame
		low = minf(low, cams[0].view_cam.global_position.y)
		turned = maxf(turned, dir0.angle_to(cams[0].shoot_dir()))
	var now := lens_in(cams[0], rock.global_transform)
	check(turned > 2.0 and now.origin.distance_to(was.origin) < 0.03 and now.basis.z.angle_to(was.basis.z) < 0.05, "岩が転がると、一緒に回る（%.1f rad・ずれ %.3f m）" % [turned, now.origin.distance_to(was.origin)])
	check(low > 0.0, "下を向いても、レンズは床より下へ出ない（%.3f）" % low)
	check(rock.linear_velocity.length() > 0.6, "カメラが、岩の転がるじゃまをしない（%.2f）" % rock.linear_velocity.length())
	# ---- 持つと、はがれる ----
	me.global_position = cams[0].global_position + Vector3(0.6, -0.6, 0.6)
	game.h_grab(cams[0].pid)
	await frames(3)
	check(not tape.is_taped(cams[0]) and cams[0].holder == 1 and not cams[0].freeze, "左クリックで持つと、はがれる")
	me.global_position = Vector3(-6.0, 0.05, 3.0)
	await frames(10)
	game.h_release()
	await frames(5)
	check(cams[0].tripod == had_tripod and not tape.bare.has(int(cams[0].pid)), "置くと、三脚に戻る（三脚 %s）" % str(had_tripod))
	# ---- 板：外を向く・倒れると一緒に倒れる・ゆるむ・落ちる ----
	var box: RigidBody3D = game.stage.spawn("carton", Vector3(-3.0, 0.1, 3.5), 0.0)
	await frames(30)
	var side: Vector3 = box.center_global()
	check(await stick(cams[0], side + Vector3(0, 0.3, 2.0), side), "段ボール箱に貼れる")
	check(tape.way(cams[0]) == "move" and cams[0].shoot_dir().z > 0.95, "平らな面では、面の外を向く（%s）" % str(cams[0].shoot_dir().snapped(Vector3.ONE * 0.01)))
	check(tape._lump.has(int(cams[0].pid)) and tape._lump[int(cams[0].pid)].get_parent() == box, "貼った物に、カメラの分の出っぱりが付く")
	tape._loosen(int(cams[0].pid), Vector3.ZERO, false)
	await frames(100)
	var tilt: float = cams[0].view_cam.global_basis.y.angle_to(Vector3.UP)
	check(tape.is_taped(cams[0]) and tilt > 0.12 and tilt < 0.45, "強くぶつかると、片側がはがれて傾く（%.2f rad）" % tilt)
	me.global_position = side + Vector3(0, -0.4, 1.6)
	tape.h_fix(int(cams[0].pid))
	await frames(3)
	check(int(tape.taped[int(cams[0].pid)][3]) == 0 and cams[0].view_cam.global_basis.y.angle_to(Vector3.UP) < 0.05, "F で貼り直すと、まっすぐに戻る")
	tape._loosen(int(cams[0].pid), Vector3.ZERO, true)
	check(tape.key(cams[0]) == "drop", "落ちて転がっている間は「落ちたカメラ」")
	await frames(60)
	check(not tape.is_taped(cams[0]) and cams[0].global_position.y < 0.5 and cams[0].collision_layer == 2, "落ちて、床で止まる（%.2f）" % cams[0].global_position.y)
	check(tape._lump.is_empty(), "出っぱりは、片づく")
	# ---- 下を向いた面：真上から ----
	box.freeze = true
	box.global_position = Vector3(-3.0, 2.2, 3.5)
	await frames(3)
	check(await stick(cams[0], Vector3(-2.6, 1.5, 4.0), box.global_position + Vector3(0, 0.0, 0)), "物の下の面に貼れる")
	check(tape.way(cams[0]) == "top" and cams[0].shoot_dir().y < -0.95 and tape.key(cams[0]) == "top", "下向きの面なら、真下を写す（%s）" % str(cams[0].shoot_dir().snapped(Vector3.ONE * 0.01)))
	tape.host_peel(int(cams[0].pid))
	box.set_absent(true)
	# ---- 建物の壁 ----
	var wall := {}
	for x: float in [0.0, -1.0, 1.0, 2.0, -2.0, 3.0, -3.0]:
		me.global_position = Vector3(x, 0.1, -8.4)
		for dir: Vector3 in [Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT]:
			var from: Vector3 = me.global_position + Vector3.UP * 1.5
			var spot: Dictionary = tape._aim(me, from, dir, cams[0])
			if wall.is_empty() and not spot.is_empty() and str(spot["kind"]) == "world":
				wall = {"from": from, "to": from + dir, "me": me.global_position, "dir": dir}
	check(not wall.is_empty(), "建物の壁をねらえる")
	if not wall.is_empty():
		me.global_position = wall["me"]
		check(await stick(cams[0], wall["from"], wall["to"]) and tape.way(cams[0]) == "still" and tape.name_of(cams[0]) == "壁" and tape.key(cams[0]) == "" and cams[0].shoot_dir().dot(wall["dir"]) < -0.9, "壁に貼ると、壁の外を向いて、動かない（撮り方には数えない）")
		var stay: Vector3 = cams[0].global_position
		await frames(60)
		check(cams[0].global_position.distance_to(stay) < 0.001, "壁のカメラは、落ちない")
		tape.host_peel(int(cams[0].pid))
	# ---- 事務所では貼らない（F は、荷台に積むのに使う） ----
	flow.phase = 2
	check(tape._busy() and tape._busy_host(), "事務所では貼らない")
	flow.phase = 4
	# ---- 準備中の役者（当たり判定が無い）。2人は 1.2m で向かい合っているので、斜め前からねらう ----
	var early: Node3D = game.actors[0]
	check(await stick(cams[1], early.global_position + early.vis.global_basis.z * 1.0 + early.vis.global_basis.x * 1.5 + Vector3.UP * 1.4, early.chest_pos()) and tape.key(cams[1]) == "face", "準備中の役者にも貼れる（%s）" % tape.key(cams[1]))
	tape.host_peel(int(cams[1].pid))
	# ---- 本番：顔の前・背中 ----
	place(flow.script_prop, Vector3(-7.6, 0.05, 0.2))
	place(rock, Vector3(-6.4, 0.02, -0.9))
	for i in 3:
		place(cams[i], Vector3(-6.0 + i, 0.05, 4.0))
	await frames(10)
	game.h_take()
	for i in 400:
		if game.state == S.TAKE:
			break
		await physics_frame
	await frames(5)
	beats._met(0)
	await frames(20)
	print("TAPE_CAM_SCENE ", beats.scene, beats.holding)
	game.h_take()
	await frames(20)
	me.global_position = Vector3(-7.4, 0.05, -0.4)
	game.h_beat(1)
	await frames(20)
	beats._met(1)
	await frames(20)
	game.h_take()
	await frames(150)
	var a: Node3D = game.actors[0]
	var b: Node3D = game.actors[1]
	var fa: Vector3 = a.vis.global_basis.z
	var fb: Vector3 = b.vis.global_basis.z
	check(await stick(cams[1], a.global_position + fa * 1.7 + Vector3.UP * 1.3, a.chest_pos()), "役者の前に貼れる")
	check(tape.key(cams[1]) == "face" and cams[1].shoot_dir().dot(fa) < -0.9 and crowd._spot(a.vis.head_pos(), {"x": cams[1].view_cam.global_transform, "fov": cams[1].fov}).length() < 0.6, "前側なら、顔を写す（%s）" % tape.key(cams[1]))
	check(await stick(cams[2], b.global_position - fb * 1.7 + Vector3.UP * 1.3, b.chest_pos()), "役者の後ろに貼れる")
	check(tape.key(cams[2]) == "back" and cams[2].shoot_dir().dot(fb) < -0.9, "後ろ側なら、後ろを写す")
	# 岩にも貼って、追いかける場面
	mid = rock.center_global()
	check(await stick(cams[0], mid + Vector3(0.6, 0.7, 1.9), mid), "本番の途中（場転の間）でも貼れる")
	me.global_position = Vector3(-7.4, 0.05, -0.4)
	crowd.sat = [[], [], [], []]
	game.select_program_camera(cams[1].pid)
	var back_t: float = game.take_t          # 場転のあと、回し直した時刻
	game.h_beat(1)
	for i in 300:
		if a.beat_walking():
			break
		await physics_frame
	rock.launch(Vector3(minf(a.global_position.x, b.global_position.x) - 3.2, 0.05, -0.9), Vector3(4.2, 0, 0), Vector3(0, 0, -5.4))
	await frames(50)
	check("face" in crowd.now, "顔の前のカメラが走る役者と一緒に動くと、人が来る（%s）" % str(crowd.now))
	game.select_program_camera(cams[2].pid)
	await frames(60)
	print("TAPE_CAM_RIDE ", crowd._ride, " key ", tape.key(cams[2]), " t ", game.take_t, " story ", crowd._story, " rock ", rock.global_position, rock.linear_velocity)
	check("back" in crowd.now, "背中のカメラに切り替えると、また来る（%s）" % str(crowd.now))
	game.select_program_camera(cams[0].pid)
	await frames(70)
	check("on:boulder" in crowd.now, "岩のカメラに切り替えると、また来る（%s）" % str(crowd.now))
	check(bool(beats.lit[2]), "切り返しで、追われる場面が撮れる（逃げる側 %.2f・迫る側 %.2f）" % beats._halves)
	check(crowd.now.size() <= crowd.PER_SCENE and crowd.now.filter(func(k: String) -> bool: return k != "script" and not crowd._is_craft(k)).size() <= 1, "上限と、出来事だけの1人")
	# つぶれた役者の背中・顔でも、レンズは床の上・体の外
	b.stunt_flat(3.0)
	a.stunt_flat(3.0)
	await frames(30)
	check(b.is_flat() and cams[2].view_cam.global_position.y > b.global_position.y + 0.25 and cams[1].view_cam.global_position.y > a.global_position.y + 0.25, "ぺちゃんこの間も、レンズは床の上（背中 %.2f・顔 %.2f）" % [cams[2].view_cam.global_position.y - b.global_position.y, cams[1].view_cam.global_position.y - a.global_position.y])
	# 貼っていない1台：1人しか映っていなければ、岩が映っていても成立しない。全員と岩が一緒なら、ふつうの決まりに任せる
	var kept: Dictionary = tape.taped
	tape.taped = {}
	for row: Array in [[true, false, false, "1人と岩だけ"], [true, true, false, "全員と岩が一緒（ふつうの撮り方）"], [false, true, false, "全員だけ"]]:
		beats._halves = [0.0, 0.0]
		var ok := false
		for i in 60:
			ok = beats._cross_cut(1.0 / 60.0, rock, row[0], row[1]) or ok
		check(ok == row[2], "貼っていないカメラ1台：%s では、切り返しにならない" % row[3])
	beats._halves = [0.0, 0.0]
	var turned_back := false
	for i in 60:
		turned_back = beats._cross_cut(1.0 / 60.0, rock, i >= 30, i < 30)
	check(turned_back, "貼っていなくても、全員 → 岩 と切り返せば成立する")
	tape.taped = kept
	# 同じ撮り方は、ほかの場面では増えない
	crowd.sat[0] = ["script", "face"]
	crowd.now = ["script"]
	crowd._add("face")
	check(crowd.now == ["script"], "同じ撮り方は、1本に1回")
	crowd.sat = [["script"], ["script"], [], []]
	crowd.now = ["script", "face", "on:boulder"]
	# 本番の途中で落とす → 撮り直し・見返し
	var fell_at: float = game.take_t
	tape._loosen(int(cams[0].pid), Vector3(2, 0, 0), true)
	await frames(60)
	check(not tape.is_taped(cams[0]), "本番の途中で落ちた")
	# モニターの画面の T も、場面のカット（テイクは終わらない）
	place(flow.monitor_prop, Vector3(-8.4, 0.0, 3.2), 0.6)
	me.global_position = Vector3(-7.4, 0.05, 2.0)
	await frames(3)
	game.monitor_popup.set_open(true)
	await frames(2)
	check(game.camera_switcher.operator_peer == 1 and game.monitor_popup.opened, "モニターの画面を開く")
	check(game.monitor_popup.choices[1].get_node("Caption").text == "顔" and game.monitor_popup.crowd_row.row.size() == crowd.people.size(), "画面に、貼った所の名前と、集まった人の後ろ頭（%d人）" % crowd.people.size())
	check(game.monitor_popup.cues[0].text == "カット", "回している間は「カット」（%s）" % game.monitor_popup.cues[0].text)
	check("drop" in crowd.now, "落ちて転がる絵も、撮り方のうち（%s）" % str(crowd.now))
	beats._met(int(beats.scene))
	await frames(5)
	game.h_monitor_stop()
	await frames(5)
	check(game.state == S.TAKE and beats.holding and game.monitor_popup.cues[0].text == "アクション", "モニターの T で、場転へ（テイクは続く）")
	check("face" in crowd.sat[2] and "on:boulder" in crowd.sat[2], "来た人が、座る（%s）" % str(crowd.sat[2]))
	game.monitor_popup.set_open(false)
	while game.state == S.TAKE:
		game._cut()
		await frames(5)
	check(game.state == S.RESULT, "カット")
	var lines: Array = crowd.hook_fee_lines(game.takes.size() - 1)
	print("TAPE_CAM_LINES ", lines)
	check(lines.any(func(l: Array) -> bool: return "大岩の目線" in str(l[0]) and "顔の前" in str(l[0]) and "落ちたカメラ" in str(l[0])), "精算の行に、撮り方の名前（%s）" % str(lines))
	var sample := {}
	for row: Array in game._rec_events:
		if str(row[1]) == "cam_tape":
			sample[snappedf(float(row[0]), 0.01)] = (row[2][0] as Dictionary).size()
	check(sample.size() >= 3, "貼った・落ちた事が、記録に残っている（%s）" % str(sample))
	print("TAPE_CAM_TIMES fell ", fell_at)
	var resumes: Array = game._rec_events.filter(func(e: Array) -> bool: return str(e[1]) == "camera_program")
	check(resumes.size() >= 2, "回し直した時のカメラも、記録に残る（%d）" % resumes.size())
	# 見返し
	var live: Dictionary = tape.taped.duplicate(true)
	game.h_replay(game.takes.size() - 1) if game.has_method("h_replay") else null
	await frames(3)
	check(game.replaying, "見返しが始まる")
	var got := {"seen": 0, "worst": 0.0}
	var late := Late.new()
	late.process_priority = 200
	late.what = func() -> void:
		if game.replaying and tape.is_taped(cams[0]):
			var row: Array = tape.taped[int(cams[0].pid)]
			got["seen"] += 1
			got["worst"] = maxf(got["worst"], cams[0].view_cam.global_position.distance_to((rock.global_transform.orthonormalized() * (row[2] as Transform3D) * tape._lens_of(cams[0])).origin))
	root.add_child(late)
	var gone := false
	var looked := false
	for i in 1800:
		await physics_frame
		await process_frame
		if not looked and float(game.replay_t) > back_t + 0.1:
			looked = true
			check(tape.taped.size() == 3 and cams.all(func(c: Node) -> bool: return not c.tripod) and game.program_camera() == cams[1], "場転の間に貼って選んだカメラが、見返しでも最初から写す（%d 台・三脚 %s）" % [tape.taped.size(), str(cams.map(func(c: Node) -> bool: return c.tripod))])
			var seen: Vector2 = crowd._spot(a.vis.head_pos(), {"x": cams[1].view_cam.global_transform, "fov": cams[1].fov})
			check(seen.length() < 0.6, "見返しでも、顔が真ん中に写る（%s）" % str(seen.snapped(Vector2.ONE * 0.01)))
		if not game.replaying:
			break
		if float(game.replay_t) > fell_at + 0.2 and not tape.is_taped(cams[0]):
			gone = true
			break
	late.queue_free()
	check(int(got["seen"]) > 60 and float(got["worst"]) < 0.04, "見返しでも、岩と一緒に写す（%d コマ・ずれ %.3f）" % [got["seen"], got["worst"]])
	check(gone, "見返しでも、落ちた所で落ちる")
	game._end_replay()
	await frames(5)
	check(tape.taped.hash() == live.hash(), "見返しのあと、いまの貼り方に戻る")
	# 撮り直し：始める前（貼っていない）に戻る
	game.h_retake()
	await frames(5)
	check(game.state == S.PREP and tape.taped.is_empty(), "撮り直しでは、始める前の貼り方に戻る（%s）" % str(tape.taped.size()))
	await frames(60)
	mid = rock.center_global()
	print("TAPE_CAM_AGAIN rock ", rock.global_position, " me ", me.global_position, " phase ", game.production.phase, " locked ", game.input_locked)
	await stick(cams[0], mid + Vector3(0.6, 0.7, 1.9), mid)
	check(tape.is_taped(cams[0]), "もう一度貼る（状態 %d・持っている物 %d・岩 %s・自分 %s）" % [game.state, me.held, str(rock.global_position), str(me.global_position)])
	tape.hook_return_office()
	check(tape.taped.is_empty() and cams[0].tripod == had_tripod, "帰社で、全部はがれる")
	print("TAPE_CAM_TEST_", "FAIL" if failed else "OK")
	quit(1 if failed else 0)
