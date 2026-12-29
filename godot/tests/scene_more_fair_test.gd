extends "res://tests/more_scripts_test.gd"
# 場面のつづき（features/scene_more.gd）のせいで、損をしない事（2026-12-29 ユーザー：撮影としての出来には、マイナス方面での関わり方してない？）
#   ・つづきの間に、スタッフや機材が映っても、寄っても引いても、長くなっても、「守る事」（追加注文・札）は破れない。借り時間も減らない
#   ・場面そのものの間は、今まで通り数える
#   ・起きなかったつづきの間（待っていただけの所）は、編集を頼まなくても、できあがった映画に入らない。見せ場は残る
#   ・つづきで倒れた物は、あとからでも F で起こせる
#   bash tools/run_some.sh scene_more_fair_test


func label() -> String:
	return "MOREFAIR"


# いまの、守る事の数え
func tally(cards: Node) -> Dictionary:
	var cam: Dictionary = cards._cam
	return {"スタッフの映り込み": flow.notes.crew_seconds, "機材の映り込み": cards._gear_sec, "寄り引きの幅": float(cam.get("fov_max", 0.0)) - float(cam.get("fov_min", 0.0)),
		"低く構えた割合": float(cam.get("low", 0.0)) / maxf(float(cam.get("t", 0.0)), 0.001), "動かし続けた割合": float(cam.get("move", 0.0)) / maxf(float(cam.get("t", 0.0)), 0.001),
		"借り時間": flow.lease_left, "映った部品": game.hooks.feature("rig_run").seen_sec}


# 撮影カメラの前に、人と機材を立たせて、カメラを高くして寄る
func mess(gear: RigidBody3D, count: int) -> void:
	var was: Vector3 = me.global_position
	var back: Vector3 = gear.global_position
	var fov: float = game.film.fov
	place(gear, C + Vector3(-0.8, FLOOR, 2.6))
	me.global_position = C + Vector3(0.7, 0.1, 2.6)
	game.film.fov = fov - 12.0
	await frames(count)
	me.global_position = was
	place(gear, back)
	game.film.fov = fov
	await frames(4)


func run() -> void:
	idx = 10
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
	var cards: Node = game.hooks.feature("order_cards")
	S = game.S
	me = game.local_player()
	flow.day = 2
	await accept(idx)
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await frames(30 if flow.shoots_home() else 490)
	C = flow.site_center()
	me.global_position = C + Vector3(4.5, 0.1, 7.0)
	place(flow.script_prop, me.global_position + Vector3(0.5, 0.0, 0.0))
	var gear: RigidBody3D = null
	var n := 0
	for p: RigidBody3D in game.props.values():
		if p.kind == "clapper" and not p.absent:
			gear = p
		if not p.absent and not p.immovable and p.kind not in ["mark", "truck", "script"] and p != game.film and p.rider_of == 0 and Vector2(p.global_position.x - C.x, p.global_position.z - C.z).length() < 6.0:
			place(p, C + Vector3(9.0 + 0.7 * float(n % 5), 0.1, -4.0 + 0.7 * float(n / 5)))
			n += 1
	for aid in 4:
		for step in 3:
			set_mark(aid, step, C + Vector3(2.2 * float(step - 1) + 0.1 * float(aid), FLOOR, -1.2 + 0.75 * float(aid)))
	await aim_camera(C + Vector3(0, FLOOR, 5.6), C + Vector3(0.0, 0.9, -0.8), 70.0)
	await light(C + Vector3(0, 0, -0.8))
	await cast_roles()
	cards.cards = [
		{"id": "short", "need": "", "coins": 100, "ref": 0, "shown": true},
		{"id": "hide_gear", "need": "", "coins": 100, "ref": 0, "shown": true},
		{"id": "zoom_ban", "need": "", "coins": 100, "ref": 0, "shown": true}]
	game.h_take()
	for i in 400:
		if game.state == S.TAKE:
			break
		await physics_frame
	await frames(30)
	check(game.state == S.TAKE and gear != null, "本番が始まった")
	# ---- つづきの間：何をしても、守る事の数えは動かない ----
	if not beats.lit[0]:
		beats._met(0)
	for i in 200:
		if more.open() and not more.resting():
			break
		await physics_frame
	check(more.open(), "玄関の場面が撮れて、つづきが始まった")
	var a := tally(cards)
	await mess(gear, 90)
	var b := tally(cards)
	for key: String in a:
		check(is_equal_approx(float(a[key]), float(b[key])), "つづきの間は「%s」が動かない（%.2f → %.2f）" % [key, a[key], b[key]])
	# 1つ目だけ撮って、あとは待つ
	var door := role_prop("door")
	await press(door)
	for i in 300:
		if (more.got as Array).size() > 0:
			break
		await physics_frame
	check((more.got as Array).size() == 1, "1つ目（玄関が倒れる）は撮れた")
	for i in 1100:
		if not more.open():
			break
		await physics_frame
	check(not more.open() and door.global_basis.y.y < 0.6, "2つ目は、待っても起きずに終わった。玄関は、倒れたまま")
	# ---- 倒れた物は、あとからでも F で起こせる ----
	await until_holding()
	await press(door)
	await frames(150)
	check(door.global_basis.y.y > 0.9, "場転の間に、F で起こせる（傾き %.2f）" % door.global_basis.y.y)
	check(not game.is_action_prop(door), "起きた物は、もう F では倒れない（つづきの番ではない）")
	# ---- 場面そのものの間は、今まで通り数える ----
	for k in range(1, beats.list().size()):
		if int(beats.scene) != k or beats.holding:
			game.h_beat(1)
		for i in 200:
			if int(beats.scene) == k and not beats.holding:
				break
			await physics_frame
		check(int(beats.scene) == k and not beats.holding, "場面%d へ進む" % (k + 1))
		if k == 1:
			var c := tally(cards)
			await mess(gear, 60)
			var d := tally(cards)
			for key: String in ["スタッフの映り込み", "機材の映り込み", "寄り引きの幅"]:
				check(float(d[key]) > float(c[key]) + 0.3, "場面の間は「%s」を数える（%.2f → %.2f）" % [key, c[key], d[key]])
			check(float(d["借り時間"]) < float(c["借り時間"]) - 0.5, "場面の間は、借り時間が減る")
		if not beats.lit[k]:
			beats._met(k)
		if k < beats.list().size() - 1:
			await until_holding()          # つづきは切り上げて、次へ
			await frames(40)
	for i in 1500:          # 最後のつづき（画面の外へ逃げる）は、カメラが役者を追ってしまって、起きない
		if game.state != S.TAKE:
			break
		var d: Vector3 = game.film.global_basis.inverse() * (game.actors[0].global_position - game.film.global_position)
		game.film.cam_yaw = atan2(-d.x, -d.z)
		await physics_frame
	check(game.state != S.TAKE, "テイクが終わる")
	var take: Dictionary = game.takes[-1]
	var dur := float(take["dur"])
	check(not false in take["passed"], "全部の場面が、撮れている")
	check(dur > 32.0 and cards.met(0, take), "テイクは %.1f 秒でも、「短くまとめて」（4場面で32秒）は守れている" % dur)
	# ---- できあがった映画：待っていただけの所は、入らない ----
	var editors: Node = game.hooks.feature("editors")
	var passes: Array = game.hooks.feature("premiere")._times.get(0, [])
	for who: String in ["none", "steady", "cm", "mv", "wild"]:
		editors.pick = who
		editors.hook_premiere_cues(0)
		await frames(2)
		var cuts: Array = editors.edit.get("cuts", [])
		var sum: float = editors.cut_seconds(editors.edit)
		var kept := true
		for t: float in passes + more.times(0).map(func(r: Array) -> float: return float(r[0])):
			for c: Array in cuts:
				kept = kept and not (t >= float(c[0]) and t <= float(c[1]))
		check(sum > 25.0 and kept, "%s：%.1f 秒の映画から、待っていただけの %.1f 秒が落ちる。見せ場は残る" % [who, dur, sum])
	editors.pick = "none"
	# ---- 試写会で、本当に短く流れる ----
	var premiere: Node = game.hooks.feature("premiere")
	game.h_request_deliver(0)
	var shown := 0.0
	var last := 0.0
	for i in 3000:
		await physics_frame
		if int(premiere.screening) != 0:
			break
		if game.state == S.REPLAY and float(game.replay_t) != last:
			last = game.replay_t
			shown += 1.0 / float(Engine.physics_ticks_per_second)
	check(shown > 5.0 and shown < dur - 25.0 and last > dur - 1.0, "編集を頼まない試写会：%.1f 秒のテイクが、%.1f 秒の映画になって、最後まで流れる" % [dur, shown])
	print(label(), "_TEST_FAIL" if failed else "_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)
