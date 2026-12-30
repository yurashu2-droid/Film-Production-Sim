extends "res://tests/parody_base.gd"
# 全部の台本の「場面のつづき」（production_script.gd の "more"）が、本当に起こせるかを、1本ずつ確かめる
#   ・場面そのものは、撮れた事にして進む（場面の確認は、台本ごとのテストの仕事）
#   ・つづきは、本物の決まりで撮る：倒す・起こすは F（h_prop_action）、当てる・よける・落とす・追う・走り抜けるは、物を飛ばす
#   ・スタント（転がる・滑る）は、役に入った人がいないので、言わずに飛ばされる事を見る（2人での通しは、output/jikkyo/nagare/d7.gd）
#   全部の台本：run_tests.sh の scene-more-*（MORE_JOB で番号を渡す）      1本だけ：… --script res://tests/more_scripts_test.gd -- --job=10
#   --kuwashiku を付けると、倒す・起こす物の傾きを、続けて書き出す
#   --muda（MORE_IDLE=1）：つづきを全部無視する。場面は撮れたまま最後まで行けて、カードも、つづきの分だけで足りる事を見る
#   --hitotsu（MORE_FIRST=1）：どの場面も、つづきを1つだけ撮って、残りは待つ。途中でやめても、次の場面が撮れる形になっている事を見る
const FLOOR := 0.05
var idx := 10
var skipped: Array = []
var idle := false
var first := false
var dressed := false          # つづきで使わない役の物も、並べる（絵を録る時。output/jikkyo/ochi_eiga.gd）


func title() -> String:
	return str(flow.JOBS[idx]["title"]) if flow != null else ""


func label() -> String:
	return "MORESCRIPTS"


func accept(job: int) -> void:
	flow.daily = true
	flow.restock()
	await frames(5)
	game.h_accept_job(job)
	await frames(20)
	flow.daily = false


func run() -> void:
	if OS.has_environment("MORE_JOB"):
		idx = int(OS.get_environment("MORE_JOB"))
	idle = OS.has_environment("MORE_IDLE") or OS.get_cmdline_user_args().has("--muda")
	first = OS.has_environment("MORE_FIRST") or OS.get_cmdline_user_args().has("--hitotsu")
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--job="):
			idx = int(a.trim_prefix("--job="))
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.input_locked = true
	while not game.startup_complete:
		await process_frame
	await frames(10)
	flow = game.production
	beats = game.beats
	rig = game.hooks.feature("contraptions")
	more = game.hooks.feature("scene_more")
	if more == null or game.hooks.feature("editors") == null:
		check(false, "つづきの仕組みが、読み込めない")          # 書き間違いは、待たずに終わる
		quit(1)
		return
	S = game.S
	me = game.local_player()
	flow.day = 2
	await accept(idx)
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await frames(30 if flow.shoots_home() else 490)
	check(flow.phase == 4 and game.state == S.PREP, "%d「%s」現場で準備中" % [idx, title()])
	C = flow.site_center()
	me.global_position = C + Vector3(4.5, 0.1, 7.0)
	place(flow.script_prop, me.global_position + Vector3(0.5, 0.0, 0.0))
	# 現場の物を、画面の外へ片づける
	var n := 0
	for p: RigidBody3D in game.props.values():
		if not p.absent and not p.immovable and p.kind not in ["mark", "truck", "script"] and p != game.film and p.rider_of == 0 and Vector2(p.global_position.x - C.x, p.global_position.z - C.z).length() < 6.0:
			place(p, C + Vector3(9.0 + 0.7 * float(n % 5), 0.1, -4.0 + 0.7 * float(n / 5)))
			n += 1
	var gap := 3.4 if beats.list().any(func(b: Dictionary) -> bool: return str(b["rule"]) == "chase") else 2.2          # 追われる場面は、長く走らせる
	for aid in 4:
		for step in 3:
			set_mark(aid, step, C + Vector3(gap * float(step - 1) + 0.1 * float(aid), FLOOR, -1.2 + 0.75 * float(aid)))
	await wide()
	await light(C + Vector3(0, 0, -0.8))
	await cast_roles()
	await frames(30)
	game.h_take()
	for i in 400:
		if game.state == S.TAKE:
			break
		await physics_frame
	await frames(5)
	check(game.state == S.TAKE, "本番が始まった")
	if int(beats.scene) < 0:
		await frames(20)
		game.h_beat(1)          # 止めずに撮る台本は、最初の場面も、監督が始める
		await frames(5)
	var list: Array = beats.list()
	var total := 0
	for i in list.size():
		var steps: Array = more.steps(i)
		for k in 500:
			if beats.present().all(func(a: Node3D) -> bool: return a.beat_arrived() or a.beat_stuck()):
				break
			await physics_frame
		if str(list[i]["rule"]) in ["topple", "cheer"]:
			for p: RigidBody3D in game.props.values():
				if not p.absent and flow.role_of(p) == "monster" and p.global_basis.y.y > 0.8:
					p.restore([p.global_position + Vector3(0, 0.6, 0), Quaternion(Vector3.RIGHT, -PI * 0.5), false])          # 怪獣は、本当に倒しておく（つづきで、起き上がる）
			await frames(90)
		var from_t: float = game.take_t
		if not beats.lit[i]:
			beats._met(i)
		if idle:
			for j in steps.size() * 1000 + 60:
				if not more.open():
					break
				await physics_frame
			var used: float = game.take_t - from_t
			check(not more.open() and beats.lit[i] and game.state == S.TAKE, "場面%d：つづき %d 個を無視しても、撮れたまま、先へ進める" % [i + 1, steps.size()])
			check(used <= beats.FILM_MORE * float(steps.size()) + 0.1, "使ったカード %.1f 秒が、延びた分 %.0f 秒に収まる" % [used, beats.FILM_MORE * float(steps.size())])
			total += steps.size()
		var k := 1 if not idle else steps.size() + 1
		while k <= steps.size():
			var b: Dictionary = steps[k - 1]
			var tag := "場面%d の %d「%s」（%s）" % [i + 1, k, b["name"], b["rule"]]
			if more.step > k or not more.open():
				# 飛ばされた：スタントだけは、それでいい
				check(b["rule"] == "stunt", tag + " が、飛ばされた")
				skipped.append(str(b["name"]))
				k += 1
				continue
			for j in 200:
				if not more.resting():
					break
				await physics_frame
			total += 1
			var before: int = more.got.size()
			await act(b, i)
			for j in 420:
				if more.got.size() > before or more.step != k:
					break
				await physics_frame
			check(more.got.size() > before, tag + " が、撮れる（%s）" % beats._top_reason(i))
			if more.got.size() == before:
				var eye: Camera3D = game.film.view_cam
				for p: RigidBody3D in (more._sights(str(b["role"])) if b.has("role") else []):
					var ray := PhysicsRayQueryParameters3D.create(eye.global_position, p.center_global(), 1 | 2)
					ray.exclude = [game.film.get_rid(), p.get_rid()]
					var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(ray)
					print("MORESCRIPTS_EYE カメラ %s 物 %s 画面の中 %s さえぎる %s" % [str(eye.global_position), str(p.center_global()), str(game.judge._in_frame(eye, Vector2(game.film.view.size), p.center_global())), str(hit.get("collider", "なし"))])
				for p: RigidBody3D in (more._role_props(str(b["role"])) if b.has("role") else []):
					print("MORESCRIPTS_PROP %s 傾き %.2f 場所 %s 速さ %.2f 映 %s" % [p.kind, p.global_basis.y.y, str(p.global_position), p.linear_velocity.length(), str(beats._covers(p))])
				more.close()          # 次の場面へ
				beats.leave(i)
				moved = false
				await wide()
				await light(C + Vector3(0, 0, -0.8))
				break
			k += 1
			await frames(3)
			if moved:          # つづきのために動かしたカメラ・ライトを、元に戻す
				moved = false
				await wide()
				await light(C + Vector3(0, 0, -0.8))
			if first:
				for j in steps.size() * 1000 + 60:
					if not more.open():
						break
					await physics_frame
				check(not more.open() and beats.lit[i], "場面%d：1つだけ撮って、残りを待っても、先へ進める" % (i + 1))
				break
		if i == list.size() - 1:
			break
		if beats.keeps_rolling():
			await frames(25)          # 続けて押すと、押し間違いとみて受けない
			game.h_beat(1)          # 撮れても止まらない依頼：カットは、人がかける
			await frames(30)
		if beats.cut_mode():
			await until_holding()
		else:
			await frames(40)
		await tidy()
		if int(beats.scene) != i + 1 or beats.holding:
			game.h_beat(1)
		for j in 200:
			if int(beats.scene) == i + 1 and not beats.holding and game.state == S.TAKE:
				break
			await physics_frame
		check(int(beats.scene) == i + 1, "場面%d へ進む" % (i + 2))
		if str(list[i]["rule"]) == "topple" and str(list[i + 1]["rule"]) == "cheer":
			await frames(150)
			var up: Array = more._role_props("monster").filter(func(p: Node3D) -> bool: return p.global_basis.y.y >= beats.UPRIGHT)
			check(up.is_empty(), "次は、倒れた怪獣の前で喜ぶ場面。怪獣は、倒れている（立っている %d 体）" % up.size())
	var sunk: float = game.hooks.feature("night_sky").night
	for i in 600:
		if game.state != S.TAKE:
			break
		sunk = maxf(sunk, game.hooks.feature("night_sky").night)
		if i == 200 and more.game.beats.keeps_rolling():
			game.h_beat(1)          # 大岩：カットは、人がかける
		await physics_frame
	check(game.state != S.TAKE, "テイクが終わる")
	if idx == 25 and not idle:
		var sky: Node = game.hooks.feature("night_sky")
		check(sunk > 0.8, "日が暮れる締めで、空が本当に暗くなった（%.2f）" % sunk)
		await frames(150)
		check(sky.night < 0.05, "本番が終わると、昼に戻る（%.2f）" % sky.night)
	var takes: Array = game.takes
	if idle:
		check(not takes.is_empty() and not false in takes[-1]["passed"], "全部の場面が、撮れている")
	elif not takes.is_empty():
		await in_the_film(takes.size() - 1)
	print("MORESCRIPTS_SEC %d「%s」 つづき %d 個（飛ばした %s） 本番 %.1f 秒 カード %.0f 秒" % [idx, title(), total, str(skipped), float(takes[-1]["dur"]) if not takes.is_empty() else -1.0, beats.film_sec()])
	print(label(), "_TEST_FAIL" if failed else "_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)


# 起きたつづきが、できあがった映画に残るか。編集者は、役者が映っていない間を切るので、
# 「だれもいない部屋」「商品だけ」「ドロン」は、起きる前の 0.6 秒も見る。どの編集者でも、編集を頼まなくても
func in_the_film(n: int) -> void:
	var editors: Node = game.hooks.feature("editors")
	for who: String in editors.ORDER:
		editors.pick = who
		editors.hook_premiere_cues(n)
		await frames(1)
		var gone: Array = []
		for row: Array in more.times(n):
			var b: Dictionary = more.steps(int(row[1]))[int(row[2]) - 1]
			var from := float(row[0]) - (0.6 if str(b["rule"]) in ["exit", "away", "gone", "tilt", "shake", "loom"] else 0.0)
			for c: Array in editors.edit.get("cuts", []):
				if float(c[0]) < float(row[0]) - 0.02 and float(c[1]) > from + 0.02:
					gone.append("%s %.1f 秒（切った所 %.1f〜%.1f）" % [b["name"], row[0], c[0], c[1]])
		check(gone.is_empty(), "編集「%s」：つづきが、映画に残る %s" % [who, str(gone)])
	editors.pick = "none"


# つづきで使う役の物を用意する：依頼の物のうち、その役にいちばん合う物。無ければ、背のある物
func cast_roles() -> void:
	var roles := {}
	for i in beats.list().size():
		if dressed and str(beats.list()[i].get("role", "")) != "":
			roles[str(beats.list()[i]["role"])] = true
		for b: Dictionary in more.steps(i):
			if str(b.get("role", "")) != "":
				roles[str(b["role"])] = true
			if b["rule"] == "pass" and idx == 16:
				roles["car"] = true
			elif b["rule"] == "cross":
				roles["moon"] = true
	if beats.list().any(func(b: Dictionary) -> bool: return (b.get("more", []) as Array).any(func(m: Dictionary) -> bool: return m["rule"] == "blast")):
		for p: RigidBody3D in game.props.values():
			if not p.absent and game.judge.role_of(p) == "boom":
				place(p, C + Vector3(0.0, FLOOR, -4.2), 0.0, p.kind == "boomflat")
				print("MORESCRIPTS_CAST boom=%s" % p.kind)
	var spot := 0
	var used: Array = []
	for role: String in roles:
		var pick: RigidBody3D = null
		var want: Array = flow.JOBS[idx].get("props", [])
		for p: RigidBody3D in game.props.values():
			if p.kind in want and p not in used and flow.Cast.fit(p.kind, role) >= 1 and bring(p) and flow.cast_set(p.pid, role):
				pick = p
				break
		if pick == null:
			for p: RigidBody3D in game.props.values():
				if p not in used and flow.Cast.castable(p.kind) and p.kind != "boulder" and flow.Cast.fit(p.kind, role) >= 2 and bring(p) and flow.cast_set(p.pid, role):
					pick = p
					break
		check(pick != null, "役「%s」の物を決めた（%s）" % [role, pick.kind if pick != null else "なし"])
		if pick == null:
			continue
		used.append(pick)
		var at := C + Vector3(-1.6 + 1.6 * float(spot), FLOOR, -2.3 if flow.shoots_home() else -3.0)          # 会社の前は、うしろに掲示板がある
		place(pick, at + Vector3(0, 1.8 if role == "meteor" else 0.0, 0))
		spot += 1
		if role == "meteor":          # 隕石は、台本どおり、ロープで吊る（F で、結び目がほどけて落ちる）
			await frames(1)
			var box: AABB = pick.global_transform * (game.body_bounds(pick) as AABB)
			var top := Vector3(box.get_center().x, box.end.y, box.get_center().z)
			game.bomb_kit.stock = float(game.bomb_kit.COIL_M)
			rig.host_add_row([0, top + Vector3(0, 0.8, 0)], [pick.pid, pick.to_local(top)], [])
			await frames(60)
			check(more.hung(pick), "隕石が、ロープで吊ってある（高さ %.2f m）" % pick.center_global().y)
		await frames(30)
		print("MORESCRIPTS_CAST %s=%s 立ち %.2f" % [role, pick.kind, pick.global_basis.y.y])


func bring(p: RigidBody3D) -> bool:
	if p.absent:
		p.set_absent(false)
	return true


var moved := false          # つづきのために、カメラやライトを動かしたか


func wide() -> void:
	await aim_camera(C + Vector3(0, FLOOR, 5.6), C + Vector3(0.0, 0.9, -0.8), 70.0)
	game.film.settle()


# カメラを、その場所から、その点へ（待たない）
func look_at_now(at: Vector3, look: Vector3, fov: float, roll := 0.0) -> void:
	var film: RigidBody3D = game.film
	film.restore([at, Quaternion(Vector3.BACK, roll), true])
	var d: Vector3 = look - (at + Vector3(0, film.HEAD_Y, 0))
	film.cam_yaw = atan2(-d.x, -d.z)
	film.cam_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	film.fov = fov
	film.settle()


# 場転：投げた物を片づける（役の物は、台本どおりに立て直す。次の場面で使う分だけ）
func tidy() -> void:
	for p: RigidBody3D in game.props.values():
		if p.kind == "sandbag" and Vector2(p.global_position.x - C.x, p.global_position.z - C.z).length() < 7.0:
			place(p, C + Vector3(12.0, 0.1, 3.0 + 0.1 * float(p.pid % 9)))
	await frames(3)


func role_prop(role: String) -> RigidBody3D:
	var l: Array = more._role_props(role)
	return l[0] if not l.is_empty() else null


func arrived() -> void:
	for i in 300:
		if beats.present().all(func(a: Node3D) -> bool: return a.beat_arrived() or a.beat_stuck()):
			return
		await physics_frame


func bag(at: Vector3, vel: Vector3) -> RigidBody3D:
	var b: RigidBody3D = game.stage.spawn("sandbag", at, 0.0)
	await frames(1)
	b.launch(at, vel, Vector3.ZERO)
	return b


# F で倒す・起こす：物のそばに立って押し、すぐ画面の外へ
func press(p: RigidBody3D) -> void:
	var was: Vector3 = me.global_position
	me.global_position = p.global_position + Vector3(0.0, 0.1, -1.2)
	await frames(2)
	check(game.is_action_prop(p), "この番の間は、F で動かせる（%s）" % game.prop_action_hint(p))
	game.h_prop_action(p.pid)
	me.global_position = was
	await frames(1)
	if OS.get_cmdline_user_args().has("--kuwashiku"):
		for i in 14:
			print("KATAMUKI %.2f %s 動 %s 持 %d" % [p.global_basis.y.y, str(p.global_position.snapped(Vector3.ONE * 0.01)), str(game._topple.busy(p)), p.holder])
			await frames(6)


func act(b: Dictionary, i: int) -> void:
	for k in 2:
		game._aim_spot(game.spots[k], game.actors_mid() + Vector3(0, 1.3, 0))
	match str(b["rule"]):
		"fall", "raise":
			var p := role_prop(str(b["role"]))
			await press(p)
		"hit":
			await arrived()
			var who: Array = b.get("who", [])
			for a: Node3D in beats.present():
				if who.is_empty() or int(a.aid) in who:
					await bag(a.head_pos() + Vector3(0, 1.5, 0.05), Vector3(0, -3.0, 0.0))          # 真上から（前の役者に当たらない）
					break
		"dodge":
			await arrived()
			await frames(30)
			var head: Vector3 = (beats.present()[0] as Node3D).vis.head_pos()
			await bag(head + Vector3(0, 0.55, 1.6), Vector3(0, 0.9, -7.0))
		"drop":
			await arrived()
			await bag(C + Vector3(1.4, 2.6, -1.8), Vector3.ZERO)
		"thud":
			await arrived()
			var n: int = (more.got as Array).size()
			await bag(C + Vector3(2.0, 2.6, -1.4), Vector3.ZERO)
			await frames(80)
			check((more.got as Array).size() == n, "小さな物を落としても、撮れない（%s）" % beats._top_reason(int(beats.scene)))
			for p: RigidBody3D in game.props.values():
				if p.kind == "scrap_kitchen_stove" and bring(p):
					p.launch(C + Vector3(2.0, 2.4, -1.4), Vector3.ZERO, Vector3.ZERO)
					break
			await frames(8)
			check((more.got as Array).size() == n, "落ちている途中では、まだ撮れない")
		"chase":
			var ball: RigidBody3D = game.hooks.feature("boulder").rock
			ball.set_absent(false)
			for j in 120:
				if game.actors[0].beat_walking():
					break
				await physics_frame
			var mid: Vector3 = game.actors_mid()
			var goal: Vector3 = (beats.present()[0].beat as Dictionary).get("to", mid)
			var dir := Vector3(goal.x - mid.x, 0, goal.z - mid.z).normalized()
			ball.launch(Vector3(mid.x, 0.7, mid.z) - dir * 2.6, dir * 3.0, dir.cross(Vector3.DOWN) * 4.5)
		"pass":
			var car: RigidBody3D = game.hooks.feature("boulder").rock
			car.set_absent(false)
			await frames(1)
			car.launch(C + Vector3(-3.4, 0.05, 1.6), Vector3(3.6, 0, 0), Vector3(0, 0, -4.2))
		"push":
			await arrived()
			await frames(10)
			var a: Node3D = beats.present()[0]
			moved = true
			var to: Vector3 = (a.global_basis.z + Vector3(0, 0, 1.0)).normalized() * 1.5          # 顔の、ななめ前へ回りこむ
			if idx == 21:
				var n: int = (more.got as Array).size()
				var stood: Vector3 = me.global_position
				me.global_position = C + Vector3(0.0, 0.1, -5.0)          # 撮る人は、カメラの後ろ
				look_at_now(Vector3(a.head_pos().x, FLOOR, a.head_pos().z - 1.5), a.head_pos(), 52.0)
				for j in 120:
					for one: Node3D in beats.present():
						one.rotation.y = 0.0          # 二人とも、カメラに背中を向ける
					await physics_frame
				me.global_position = stood
				check((more.got as Array).size() == n, "後ろ頭に寄っても、撮れない（%s）" % beats._top_reason(int(beats.scene)))
			look_at_now(Vector3(a.head_pos().x + to.x, FLOOR, a.head_pos().z + to.z), a.head_pos(), 52.0)
		"pull":
			await arrived()
			await frames(10)
			moved = true
			look_at_now(C + Vector3(0, FLOOR, 8.9), C + Vector3(0.0, 0.9, -0.8), 75.0)
		"away":
			await arrived()
			await frames(10)
			moved = true
			var p := role_prop(str(b["role"]))
			var mid: Vector3 = p.center_global()
			if b.get("above", false):
				look_at_now(Vector3(mid.x, maxf(mid.y - 0.3, 0.4), mid.z + 0.55), mid, 60.0)
			else:
				var back := maxf(0.7, maxf(p.half.x, p.half.y) * 1.1 + p.half.z)
				look_at_now(Vector3(mid.x, FLOOR, mid.z + back), mid, 75.0)
		"tilt":
			await arrived()
			await frames(10)
			moved = true
			look_at_now(C + Vector3(0.45, FLOOR, 5.6), C + Vector3(0.0, 0.9, -0.8), 70.0, 0.34)
		"shake":
			await arrived()
			moved = true
			var yaw: float = game.film.cam_yaw
			for j in 14:
				game.film.cam_yaw = yaw + (0.12 if j % 2 == 0 else -0.12)
				await frames(10)
			game.film.cam_yaw = yaw
		"orbit":
			await arrived()
			moved = true
			var mid: Vector3 = game.actors_mid()
			var from := Vector2(game.film.global_position.x - mid.x, game.film.global_position.z - mid.z)
			var stood: Vector3 = me.global_position
			for j in 200:
				if more.step == 0 or more.resting():
					break
				var at := from.rotated(1.35 * float(j) / 200.0)
				me.global_position = Vector3(mid.x + at.x * 1.25, 0.1, mid.z + at.y * 1.25)          # カメラを押す人は、カメラの後ろ
				look_at_now(Vector3(mid.x + at.x, FLOOR, mid.z + at.y), mid + Vector3(0, 0.9, 0), 70.0)
				await physics_frame
			me.global_position = stood
		"gone":
			await arrived()
			await frames(20)
			var wall: RigidBody3D = game.hooks.feature("boulder").rock
			wall.set_absent(false)
			await frames(1)
			wall.restore([game.film.global_position + Vector3(0, 0.75, -1.3), Quaternion.IDENTITY, true])
			await frames(130)
			wall.restore([C + Vector3(12.0, 0.8, 8.0), Quaternion.IDENTITY, false])
		"punch", "blown":
			# なぐる人の肩ごしから（features/fight.gd）。雇った役者が、自分で間を詰めて振る
			await arrived()
			moved = true
			var stood: Vector3 = me.global_position
			for j in 400:
				if more.step == 0 or more.resting():
					break
				if j % 40 == 0:
					var by: Node3D = game.actors[int(b.get("by", 0))]
					var to: Node3D = game.actors[int(b.get("hit", 1))]
					var way := ((to.global_position - by.global_position) * Vector3(1, 0, 1)).normalized()
					var at := by.global_position.lerp(to.global_position, 0.7) - way.rotated(Vector3.UP, 0.55) * 3.2
					look_at_now(Vector3(at.x, FLOOR, at.z), to.head_pos(), 52.0)
					me.global_position = Vector3(at.x, 0.1, at.z) + (at - to.global_position).slide(Vector3.UP).normalized() * 1.2          # 撮る人は、カメラの後ろ
				await physics_frame
			me.global_position = stood          # 台本のそばへ戻る（場面を進めるのは、台本を読める人）
		"dark":
			await arrived()
			await frames(10)
			moved = true
			for lamp: Node3D in game.spots:
				lamp.level = 0
		"loom":
			await arrived()
			await frames(10)
			var n: int = (more.got as Array).size()
			await bag(C + Vector3(0.5, 1.1, 0.6), Vector3(0, 2.2, 5.0))
			if bool(b.get("big", false)):
				await frames(70)
				check((more.got as Array).size() == n, "大きな物が来るはずの所へ、小さな物を投げても、撮れない（%s）" % beats._top_reason(int(beats.scene)))
				var rock: RigidBody3D = game.hooks.feature("boulder").rock
				rock.set_absent(false)
				await frames(1)
				rock.launch(C + Vector3(-2.3, 0.05, -0.4), Vector3(1.5, 0, 4.0), Vector3(4.2, 0, -1.5))
		"stir":
			await arrived()
			var p := role_prop(str(b["role"])) if b.has("role") else await bag(C + Vector3(1.3, 0.3, -0.6), Vector3.ZERO)
			await frames(20)
			if idx == 22:
				var n: int = (more.got as Array).size()
				await frames(40)
				p.restore([p.global_position + Vector3(0.16, 0.01, 0.0), p.global_basis.get_rotation_quaternion(), false])
				await frames(20)
				check((more.got as Array).size() == n, "小さく映っているだけでは、動いても撮れない（%s）" % beats._top_reason(int(beats.scene)))
			moved = true          # その物と二人が入るまで、望遠で寄る（小さすぎると、動いても、だれも気づかない）
			var mid: Vector3 = (p.center_global() + game.actors_mid()) * 0.5
			look_at_now(C + Vector3(0, FLOOR, 5.0), Vector3(mid.x, 0.95, mid.z), 26.0)
			await frames(130)
			p.restore([p.global_position + Vector3(0.16, 0.01, 0.0), p.global_basis.get_rotation_quaternion(), false])
		"cross":
			var moon := role_prop("moon")          # 月は、歩いて行く先の途中、胸の高さ
			var a: Node3D = beats.present()[0]
			var goal: Vector3 = (a.beat as Dictionary).get("to", a.global_position)
			moon.restore([moon.global_position + Vector3((a.global_position.x + goal.x) * 0.63, 1.15, -3.2) - moon.center_global() + Vector3(C.x * 0.37, C.y, C.z), moon.quaternion, true])
			print("MORESCRIPTS_MOON %s 半分 %s 役者 %s → %s" % [str(moon.center_global() - C), str(moon.half), str(a.global_position - C), str(goal - C)])
		"crew":
			await arrived()
			var was: Vector3 = me.global_position
			me.global_position = C + Vector3(0.9, 0.1, 1.2)
			await frames(90)
			me.global_position = was
		"ring":
			await arrived()
			for p: RigidBody3D in rig.parts:
				if p.kind == "buzzer":
					if p.absent:
						p.set_absent(false)
					place(p, C + Vector3(0.0, 0.1, 1.0))
					await frames(20)
					rig.host_ring(p)
					break
		_:
			pass          # 走り回る（dash）・来る・去る・出ていくは、雇った役者が、自分で歩く。爆発は、合図で出る
