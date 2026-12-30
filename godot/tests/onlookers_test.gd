extends SceneTree
# 「ばれる前に、カット！」の試作（features/onlookers.gd・production_beats.gd の "rolls"）を確かめる。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/onlookers_test.gd
# 撮れても止まらない／T でカット／出来事と撮り方で人が増える・止まったカメラでは増えない／
# 撮れたあとに裏側が映り続けるとばれる／通行人のふり（Z）と煙でごまかせる／座った人は残る／ギャラの行。
var game: Node
var flow: Node
var beats: Node
var crowd: Node
var film: RigidBody3D
var me: Node3D
var S: Dictionary
var failed := false


func _initialize() -> void:
	create_timer(150).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("ONLOOKERS_CHECK ", label, " ", "OK" if ok else "FAIL")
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


# カメラを、その点へ向ける（ねばりは待たない）
func look(at: Vector3, fov: float = 50.0) -> void:
	film.cam_yaw = 0.0
	film.cam_pitch = 0.0
	film.settle()
	await frames(2)
	var x: Transform3D = film.view_cam.global_transform
	var to: Vector3 = x.basis.inverse() * (at - x.origin)
	film.cam_yaw = atan2(-to.x, -to.z)
	film.cam_pitch = atan2(to.y, Vector2(to.x, to.z).length())
	film.fov = fov
	film.settle()
	await frames(3)


# 新しい場面として数え直す（場面の列は動かさず、見分けの控えだけを空にする）
func fresh() -> void:
	crowd.now = ["script"]
	crowd.busted = false
	crowd.doubt = 0.0
	crowd._hist = []
	crowd._switch = {}
	crowd._moments = []
	crowd._pend = []
	crowd._follow = {}
	crowd._vis_at = {}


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
	check(crowd != null, "野次馬の仕組みが入っている")
	var job := -1
	var others := 0
	for i in flow.JOBS.size():
		if str(flow.JOBS[i]["title"]) == "転がる大岩・予告編":
			job = i
		elif beats.Scripts.rolls(i):
			others += 1
	check(job == 9 and beats.Scripts.rolls(job) and others == 0, "止まらない録画は、転がる大岩だけ（番号 %d）" % job)
	flow.day = 2
	game.h_accept_job(job)
	await frames(20)
	game.h_open_order()
	game.h_order_set("boulder", 1)
	game.h_order_confirm()
	await frames(10)
	var rock: RigidBody3D = game.hooks.feature("boulder").rock
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await frames(490)
	check(flow.phase == 4, "現場（倉庫）に着いた")
	film = game.film
	var a0: Vector3 = beats.spot(0, 0)
	var a1: Vector3 = beats.spot(0, 1)
	var mid: Vector3 = (a0 + a1) * 0.5
	place(film, Vector3(mid.x, 0.05, mid.z + 5.0), 0.0)
	# 機材と板は、画面の外へ
	var away: Vector3 = film.global_position + Vector3(-1.5, 0.05, 2.5)
	var n := 0
	for p: Node in game.props.values():
		if p == film or p.absent or p.immovable or p.stored_in != 0:
			continue
		if p.kind in crowd.GEAR or p.one_sided or p == rock:
			place(p, away + Vector3(0.9 * float(n % 6), 0.1, 1.1 * float(n / 6)))
			n += 1
	me.global_position = film.global_position + Vector3(0.8, 0.1, 1.6)
	place(flow.script_prop, me.global_position + Vector3(0.5, 0.0, 0.0))
	await look(mid + Vector3(0, 1.0, 0))
	await frames(20)
	# ---- 本番：止まったカメラ ----
	game.h_take()
	for i in 400:
		if game.state == S.TAKE:
			break
		await physics_frame
	await frames(120)
	check(beats.scene == 0 and not beats.lit[0] and crowd.now.is_empty(), "止まったカメラで歩く二人を映しただけでは、だれも来ない（%s）" % str(crowd.now))
	# ---- 撮れても止まらない ----
	beats._met(0)
	await frames(180)
	check(beats.lit[0] and not beats.holding and crowd.now == ["script"] and not crowd.busted, "撮れると1人来て、フィルムは回り続ける（%s・疑い %.2f・%s）" % [str(crowd.now), crowd.doubt, crowd.why])
	check(crowd.people.size() == 1, "人形が1体、モニターの前へ来る")
	# ---- 裏側が映る：通行人のふり・ばれる ----
	var safe: Vector3 = me.global_position
	var bad: Vector3 = mid + Vector3(0.3, 0.1, 2.0)
	me.global_position = bad
	await frames(75)
	check(crowd.why == "crew" and crowd.doubt > 0.3 and not crowd.busted, "撮れたあとにスタッフが映ると、疑われる（%.2f・%s）" % [crowd.doubt, crowd.why])
	game.host_ev("perform", [1, "wave"])
	await frames(100)
	check(crowd.doubt < 0.05 and not crowd.busted, "演技（Z）で通行人のふりをすると、疑いが晴れる（%.2f）" % crowd.doubt)
	await frames(75 + 175)
	check(crowd.busted and crowd.now.is_empty(), "ふりが切れて、映ったままだと、ばれて帰る")
	check(beats.lit[0], "ばれても、撮れた場面は消えない")
	me.global_position = safe
	await frames(60)
	check(crowd.now.is_empty(), "ばれた場面には、そのままでは戻って来ない")
	# ---- もう一度：芝居を終わりまでやると、また来る（場面のつづきの途中でも） ----
	check(game.hooks.feature("scene_more").open(), "ばれた時、場面のつづきの途中")
	game.h_beat(2)
	await frames(20)
	check(not game.hooks.feature("scene_more").open(), "ばれたあとの「もう一度」は、つづきではなく、場面のはじめから")
	check(not crowd.busted and crowd.now.is_empty(), "もう一度：やり直しを始めただけでは、まだ来ない")
	for i in 400:
		if "script" in crowd.now:
			break
		await physics_frame
	check("script" in crowd.now, "芝居が終わりまで映ると、また来る（%s）" % str(crowd.now))
	# ---- T：カット → 場転。座る ----
	game.h_take()
	await frames(5)
	check(game.state == S.TAKE and beats.holding and beats.next_scene == 1 and (crowd.sat[0] as Array).has("script"), "T でカット：場転に入り、来た人が座る（%s）" % str(crowd.sat))
	var seats: int = (crowd.sat[0] as Array).size()
	me.global_position = bad
	await frames(200)
	check((crowd.sat[0] as Array).size() == seats and crowd.doubt == 0.0, "場転の間は、スタッフが映っても数えない")
	me.global_position = safe
	# ---- 場面2：追う・引いて見せる・切り替える ----
	game.h_beat(1)
	await frames(10)
	check(beats.scene == 1 and not beats.holding, "1 で回し直して、場面2へ")
	beats._met(1)
	await frames(5)
	var dir := Vector3.RIGHT
	var lane: Vector3 = mid + Vector3(0, 0.75, -1.2)
	# 追わない：転がる物を、止まったカメラで映す
	await look(mid + Vector3(0, 0.8, 0), 60.0)
	fresh()
	rock.launch(lane - dir * 0.4, dir * 2.4, dir.cross(Vector3.DOWN) * 3.4)
	await frames(50)
	check("roll" in crowd.now and "track" not in crowd.now and "pull" not in crowd.now, "転がる大岩が映ると1人。止まったカメラは「追う」にならない（%s）" % str(crowd.now))
	# 追う：カメラを振ってついて行く
	place(rock, lane - dir * 2.6)
	await look(lane - dir * 2.6, 45.0)
	fresh()
	rock.launch(lane - dir * 2.6, dir * 3.0, dir.cross(Vector3.DOWN) * 4.2)
	for i in 80:
		var x: Transform3D = film.view_cam.global_transform
		var to: Vector3 = x.basis.inverse() * (rock.center_global() - x.origin)
		film.aim(atan2(-to.x, -to.z), 0.0, 0.0)
		film.settle()
		await physics_frame
	check("roll" in crowd.now and "track" in crowd.now, "転がる大岩にカメラを振ってついて行くと「追う」（%s）" % str(crowd.now))
	# 何も無い所で振る
	place(rock, away + Vector3(-1.0, 0.8, 1.0))
	await frames(5)
	fresh()
	for i in 80:
		film.aim(0.02 * (1.0 if i % 40 < 20 else -1.0), 0.0, 0.0)
		await physics_frame
	check(crowd.now == ["script"], "何も起きていない時にカメラを振っても、増えない（%s）" % str(crowd.now))
	# 引いて見せる：役者の寄りから、引いて、横の大岩を見せる
	var chest: Vector3 = game.actors[0].chest_pos()
	await look(chest, 22.0)
	fresh()
	rock.launch(chest + Vector3(4.4, 0.2, -1.0), Vector3(-1.8, 0, 0), Vector3(-1.8, 0, 0).cross(Vector3.DOWN) * 1.4)
	await frames(20)
	check("roll" not in crowd.now, "寄っている間は、大岩が画面の外（%s）" % str(crowd.now))
	for i in 40:
		film.aim(0.0, 0.0, 1.2)
		await physics_frame
	await frames(30)
	check("pull" in crowd.now, "引いて見せる（%s・画角 %.0f）" % [str(crowd.now), film.view_cam.fov])
	# 切り替える：ちがう向きのカメラへ、出来事の瞬間に
	place(rock, away + Vector3(-1.0, 0.8, 1.0))
	var cams: Array = game.camera_switcher.cameras
	var second: RigidBody3D = cams[1] if cams[0] == film else cams[0]
	place(second, mid + Vector3(4.6, 0.05, 1.6), PI * 0.35)
	await look(mid + Vector3(0, 0.8, 0), 60.0)
	await frames(10)
	fresh()
	await frames(6)
	game.host_ev("burst", [mid + Vector3(0.4, 0.8, -0.6), 0.4])
	await frames(6)
	var one: RigidBody3D = film
	film = second
	await look(mid + Vector3(0.4, 0.8, -0.6), 60.0)
	film = one
	game.select_program_camera(second.pid)
	await frames(20)
	check("burst" in crowd.now and "switch" in crowd.now, "爆発の瞬間に、ちがう向きのカメラへ切り替える（%s）" % str(crowd.now))
	check(crowd.now.size() <= crowd.PER_SCENE, "1場面の上限は %d 人" % crowd.PER_SCENE)
	game.select_program_camera(film.pid)
	place(second, away + Vector3(0, 0.1, 3.0))
	# ---- 場転の間の T は、1回目は聞き返す ----
	crowd.now = ["script", "burst", "switch"]
	game.h_take()
	await frames(5)
	check(beats.holding and beats.next_scene == 2 and crowd.sat[1] == ["script", "burst", "switch"], "場面2もカット（%s）" % str(crowd.sat))
	game.h_take()
	await frames(5)
	check(game.state == S.TAKE and beats.holding, "場転の間の T は、1回目では終わらない")
	await frames(280)
	game.h_take()
	await frames(5)
	check(game.state == S.TAKE and beats.holding, "4秒より後の T は、また聞き返す")
	# ---- 全部撮れても、自動では終わらない ----
	game.h_beat(1)
	await frames(40)
	beats._met(2)
	await frames(5)
	game.h_take()
	await frames(40)
	game.h_beat(1)
	await frames(40)
	beats._met(3)
	await frames(240)
	check(game.state == S.TAKE and not false in beats.lit and not beats.holding, "4つとも撮れて4秒たっても、回り続ける")
	var final: Array = crowd.now.duplicate()
	game.h_take()
	await frames(5)
	check(game.state == S.RESULT and crowd.rows(game.takes.size() - 1).size() >= 3, "最後の場面のあとの T で、テイクが終わる（%s・最後 %s）" % [str(crowd.sat), str(final)])
	# ---- ギャラの行と、試写会のひとこと ----
	var lines: Array = crowd.hook_fee_lines(game.takes.size() - 1)
	print("ONLOOKERS_LINES ", lines)
	check(lines.size() >= 3 and str(lines[1][0]) == "野次馬3人（爆発・切り替える）" and int(lines[1][1]) == 3 * crowd.COINS, "ギャラの行：%s" % str(lines))
	flow.last_flubs.assign(lines.map(func(l: Array) -> String: return "%s +%d コイン" % l))
	var kinds: Array = game.hooks.feature("premiere").build_tally().filter(func(r: Array) -> bool: return str(r[0]).begins_with("野次馬")).map(func(r: Array) -> String: return str(r[3]))
	check(kinds == ["scene:0", "scene:1", "scene:2", "scene:3"], "試写会のフィルムでは、それぞれの場面のコマに付く（%s）" % str(kinds))
	print("ONLOOKERS_TEST_", "FAIL" if failed else "OK")
	quit(1 if failed else 0)
