extends SceneTree
# 「それ、演出です」（features/excuse.gd）：試写会で変な物が写ると、映写機が止まって聞かれる。演じると、依頼主が深読みする。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/excuse_test.gd
# 止まる（時計も画面も）→ 明かり → 演じる → 感心 → 続きが流れる → 精算に上乗せ・締めのひとことが変わる。
# 2つ目は、だれも何もしない → 「まあ、いいか」→ 減らない。とばしても、止まったままにならない。
var game: Node
var flow: Node
var excuse: Node
var premiere: Node
var S: Dictionary
var failed := false


func _initialize() -> void:
	create_timer(120).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("EXCUSE_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func until(test: Callable, count: int) -> bool:
	for i in count:
		if test.call():
			return true
		await physics_frame
	return false


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(20)
	S = game.S
	flow = game.production
	excuse = game.hooks.feature("excuse")
	premiere = game.hooks.feature("premiere")
	var me: Node3D = game.local_player()
	game.h_accept_job(0)
	await frames(20)
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await until(func() -> bool: return flow.phase == 4, 900)
	me.global_position = game.film.global_position + game.film.global_basis.z * 4.4 + Vector3(0, 0.1, 0)
	game.h_take()
	await until(func() -> bool: return game.state == S.TAKE, 400)
	await frames(420)
	game._cut()
	await frames(5)
	game.takes[0]["passed"][0] = true
	# 0.7 秒目に配達の人がつぶれ、6 秒目に班の人が映り込んだ事にする
	game.hooks.feature("walk_ins")._by_take[0] = {"note": {"at": 0.5, "flat": 0.7}, "boxes": [false, false, 0]}
	premiere._cameo_times[0] = [[1.0, "ロボット"], [6.0, "ロボット"]]
	game.request_deliver(0)
	check(await until(func() -> bool: return excuse.asking, 400), "映写機が止まる")
	check(excuse.asks.size() == 2 and str(excuse.asks[0]["kind"]) == "flat" and str(excuse.asks[1]["kind"]) == "crew", "聞かれるのは2つまで、来客が先（%s）" % str(excuse.asks.map(func(q: Dictionary) -> String: return "%s %.1f" % [q["kind"], q["at"]])))
	check(premiere.last_line in excuse.ASK, "依頼主が聞く（%s）" % premiere.last_line)
	var t := float(game.replay_t)
	await frames(100)
	check(absf(float(game.replay_t) - t) < 0.05 and game.state == S.REPLAY, "待っている間、映画は進まない")
	check(premiere._screen_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "スクリーンの絵も、止まっている")
	check(excuse._light != null and excuse._light.light_energy > 1.0, "スクリーンの前に、明かりが付く")
	# スクリーンの前へ歩いて、演じる
	me.global_position = excuse.LIT + Vector3(0.4, 0.1, 0.2)
	await frames(5)
	check(excuse.in_light(me.global_position), "明かりの中に立った")
	me.vis.rotation.y = PI * 0.9
	game.performance.selected_animation = "POSE" if me.vis.has("POSE") else game.performance.actions[0]
	game.performance.request_act()
	check(await until(func() -> bool: return not (excuse._won.get(0, []) as Array).is_empty(), 300), "言い張りが通る")
	check(absf(wrapf(me.vis.rotation.y, -PI, PI)) < 0.15, "演じる人は、お客の方を向く")
	print("EXCUSE_MEASURE ", game.performance.selected_animation, " → ", premiere.last_line)
	check((excuse.DEEP["flat"] as Dictionary).values().any(func(l: Array) -> bool: return premiere.last_line in l), "依頼主が、深い意味を読み取る")
	check(await until(func() -> bool: return not excuse.asking, 300), "続きが流れる")
	check(premiere._screen_vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "スクリーンの絵も、動き出す")
	var after := float(game.replay_t)
	await frames(30)
	check(float(game.replay_t) > after + 0.3, "時計が進む")
	# 2つ目：何もしない
	check(await until(func() -> bool: return excuse.asking, 600), "映り込みでも、止まる")
	check(premiere.last_line.contains("ロボット"), "だれの事か言う（%s）" % premiere.last_line)
	check(await until(func() -> bool: return premiere.last_line == excuse.SHRUG, 700), "だれも何もしないと、「まあ、いいか」")
	check(await until(func() -> bool: return not excuse.asking, 200), "何もしなくても、続きが流れる")
	var lines: Array = excuse.hook_fee_lines(0)
	check(lines.size() == 1 and int(lines[0][1]) == excuse.FRONT_COINS, "上乗せは、言い張った分だけ（%s）" % str(lines))
	check(str(excuse.closing(0)).contains("平たい人"), "締めのひとことが、その人の話になる")
	check(await until(func() -> bool: return game.state == S.DELIVERED, 900), "最後まで流れて、納品になる")
	await frames(150)
	check(premiere.tally.any(func(r: Array) -> bool: return str(r[0]).begins_with("『演出です』")), "精算のフィルムに、その行が出る（%s）" % str(premiere.tally.filter(func(r: Array) -> bool: return str(r[0]).contains("演出"))))
	# 同じ演技でも、続けて同じ事は言わない
	var list: Array = excuse.DEEP["walk"]["pose"]
	var heard: Array = range(3).map(func(_i: int) -> String: return excuse._pick(list))
	check(list.all(func(w: String) -> bool: return w in heard), "同じ演技でも、毎回ちがう読み取り方をする（%s）" % str(heard))
	print("EXCUSE_TEST_FAIL" if failed else "EXCUSE_TEST_OK")
	quit(1 if failed else 0)
