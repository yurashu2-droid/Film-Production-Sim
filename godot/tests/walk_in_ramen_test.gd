extends SceneTree
# 本番中の来客の2人目：出前の人（features/walk_ins.gd の "ramen"）。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/walk_in_ramen_test.gd
# カップ麺のCMには必ず来る → 受け取ると、本物のラーメンを置いて帰る → 3口で空になる → 見返しの初めには無く、終わると元に戻る
# → 試写会では「本物が 通ったね？」と聞かれる
var game: Node
var flow: Node
var walk: Node
var S: Dictionary
var failed := false


func _initialize() -> void:
	create_timer(150).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("RAMEN_CHECK ", label, " ", "OK" if ok else "FAIL")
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
	walk = game.hooks.feature("walk_ins")
	var me: Node3D = game.local_player()
	check(walk.bowl.absent, "ふだんは、ラーメンは無い")
	flow.day = 2
	var noodle := -1
	for i in (flow.JOBS as Array).size():
		if str(flow.JOBS[i].get("script", "")) == "noodle":
			noodle = i
	game.h_accept_job(noodle)
	check(await until(func() -> bool: return flow.phase == 4, 900), "会社の前で、撮影の準備に入った")
	await frames(30)
	flow.daily = true
	check(walk._may_come(), "カップ麺のCMなら、2日目でも必ず来る")
	flow.daily = false
	walk.force = true
	game.h_take()
	check(await until(func() -> bool: return game.state == S.TAKE, 400), "本番が始まった")
	check(walk._next == "ramen", "来るのは、出前の人")
	walk._scene = int(game.beats.scene)
	walk._wait = 0.1
	check(await until(func() -> bool: return walk.doll != null, 60), "来た")
	if walk.doll == null:
		quit(1)
		return
	check(walk.guest == "ramen" and walk.words == walk.GUESTS["ramen"]["hello"] and walk._slip_name.text == "出前の人", "名乗りが、出前の人になる（%s）" % walk.words)
	check(walk._tray != null, "岡持ちを提げている")
	check(walk.bowl.absent, "受け取るまでは、ラーメンは出ていない")
	check(await until(func() -> bool: return walk._flat_gap(me.global_position) < walk.ASK_AT + 0.35, 700), "そばまで来る（%.2f m）" % walk._flat_gap(me.global_position))
	await frames(20)
	var low: float = walk._tray.global_position.y - 0.445 - walk.doll.global_position.y
	check(low > -0.02 and low < 0.6, "岡持ちは、手から下がっていて、地面に埋まらない（底 %.2f m）" % low)
	walk._squash()
	await frames(20)
	check(walk.doll._sk.scale.y < 0.3 and walk._tray.global_basis.get_scale().y > 0.9, "つぶれても、岡持ちは無事")
	check(await until(func() -> bool: return not walk._flat, 160), "ぽんと戻る")
	await frames(40)
	check(walk.words == walk.GUESTS["ramen"]["flat"], "戻って、まず麺の話（%s）" % walk.words)
	me.global_position = walk.doll.global_position + Vector3(0.9, 0.05, 0.5)
	await frames(3)
	check(str(walk.hook_hud(me, "", "").get("keys", "")) == "F 受け取る", "そばに行くと、F 受け取る")
	check(walk.hook_f(me), "F で受け取る")
	await frames(30)
	check(not walk.bowl.absent and walk.box.absent, "荷物ではなく、ラーメンが出る")
	check(walk.bowl.global_position.distance_to(me.global_position) < 4.0 and walk.bowl.global_basis.y.y > 0.95, "足もとに、こぼれずに置いてある")
	check(await until(func() -> bool: return walk.doll == null, 900), "帰る")
	# 食べる
	me.global_position = walk.bowl.global_position + Vector3(0.9, 0.05, 0.5)
	await frames(3)
	me.target = walk.bowl
	check(str(walk.hook_hud(me, "", "").get("keys", "")) == "F 食べる", "F 食べる の案内")
	var food: Node3D = walk.bowl.visual.get_node("Food")
	var seen := []
	for i in 3:
		seen.append(food.get_children().filter(func(c: Node3D) -> bool: return c.visible).size())
		me.target = walk.bowl
		walk.hook_f(me)
		await frames(5)
	seen.append(food.get_children().filter(func(c: Node3D) -> bool: return c.visible).size())
	check(seen[0] > seen[1] and seen[1] > seen[2] and seen[3] == 0, "ひと口ごとに減って、空の丼になる（%s）" % str(seen))
	me.target = walk.bowl
	check(not walk.hook_f(me), "空の丼は、もう食べられない")
	walk._note["at"] = 0.6
	walk._note.erase("flat")
	game._cut()
	await frames(5)
	check(str(walk.filmed(0).get("guest", "")) == "ramen", "撮れたテイクに、だれが来たかが残る")
	# 見返し
	game.h_replay(0)
	await frames(3)
	check(game.state == S.REPLAY and walk.bowl.absent, "見返しの初めは、ラーメンがまだ無い")
	check(await until(func() -> bool: return walk.doll != null and walk.guest == "ramen", 200), "見返しでも、出前の人が来る")
	game.h_stop_replay()
	await frames(5)
	check(not walk.bowl.absent and walk._bites == 3, "見返しが終わると、空の丼に戻る")
	# 試写会
	var excuse: Node = game.hooks.feature("excuse")
	game.takes[0]["passed"][0] = true
	game.request_deliver(0)
	check(await until(func() -> bool: return excuse.asking, 600), "映写機が止まる")
	check(game.hooks.feature("premiere").last_line in excuse.ASK_REAL and str(excuse.asks[0]["kind"]) == "real", "本物の話を聞かれる（%s）" % game.hooks.feature("premiere").last_line)
	for kind: String in ["flat", "food", "real", "walk", "crew"]:
		check(excuse.DEEP[kind].size() == 4 and excuse.CLOSING.has(kind), "返しと締めのことばが、そろっている（%s）" % kind)
	print("WALK_IN_RAMEN_TEST_FAIL" if failed else "WALK_IN_RAMEN_TEST_OK")
	quit(1 if failed else 0)
