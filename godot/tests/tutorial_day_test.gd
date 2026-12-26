extends SceneTree
# 1日目の段取り（scripts/features/tutorial_day.gd）：会社の紹介動画を受けても、廃材置き場の門は開かない。
# 使いそうな物（城の書割・爆炎の書割・等身大パネル・カンペ・台にする段ボール箱）は、事務所の前に出してある。2日目の依頼では、門が開く。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/tutorial_day_test.gd
var game: Node
var failed := false


func _initialize() -> void:
	create_timer(90).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("TUTDAY_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(20)
	var flow: Node = game.production
	var day: Node = game.hooks.feature("tutorial_day")
	# 日替わりで、しまってある物がある日にする（いつもの遊びと同じ）
	flow.daily = true
	flow.restock()
	await frames(5)
	# 依頼を受ける前に出ていた備品（借りていない物は、はじめから出ていない）
	var spare: Array = game.props.values().filter(func(p: Node) -> bool: return str(p.kind) in day.SPARE and not p.absent)
	game.h_accept_job(flow.debut_job())
	await frames(150)
	check(day != null and flow.phase >= 1, "会社の紹介動画を受けた")
	check(is_zero_approx(float(flow._gate)), "1日目は、廃材置き場の門が開かない")
	for row: Array in day.PILE:
		var near: bool = game.props.values().any(func(p: Node) -> bool:
			return p.kind == row[0] and not p.absent and Vector2(p.global_position.x - row[1].x, p.global_position.z - row[1].z).length() < 0.8)
		check(near, "事務所の前に「%s」が出してある" % row[0])
	# ふつうに遊ぶ 1 日目は、その日に使わない会社の備品をしまう
	check(not spare.is_empty() and spare.all(func(p: Node) -> bool: return p.absent), "1日目は、会社の備品（滑車・押しボタンなど %d 個）をしまってある" % spare.size())
	# 1日目を終えて帰ると、しまってあった備品が、元の置き場所に出ている（地面の下の待機場所から、落ち続けない）
	flow.phase = 5
	game.h_return_office()
	await frames(90)
	var gone: Array = spare.filter(func(p: Node3D) -> bool:
		var home: Vector3 = flow._home_layout[p.pid][0]
		return p.absent or p.global_position.distance_to(home) > 0.6)
	check(gone.is_empty(), "帰社した朝に、備品が置き場にある（無い物：%s）" % ", ".join(gone.map(func(p: Node3D) -> String: return "%s %s" % [p.kind, p.global_position])))
	# 地図の下へ落ちた物は、置き場へ戻る
	var lost: RigidBody3D = spare.filter(func(p: Node) -> bool: return p.kind == "timer")[0]
	lost.restore([Vector3(200.0, -50.0, 0.0), Quaternion.IDENTITY, false])
	await frames(60)
	check(lost.global_position.distance_to(flow._home_layout[lost.pid][0]) < 0.6, "地図の下へ落ちた物は、置き場へ戻る")
	# 2日目の依頼では、門が開く
	flow.phase = 0
	flow.day = 2
	game.h_accept_job(0)
	await frames(150)
	flow.restock()
	await frames(5)
	check(spare.all(func(p: Node) -> bool: return not p.absent), "2日目の朝には、備品が元に戻る")
	check(float(flow._gate) > 0.9, "2日目の依頼では、門が開く")
	print("TUTDAY_TEST_FAIL" if failed else "TUTDAY_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)
