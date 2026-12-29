extends SceneTree
# 本番中の来客（features/walk_ins.gd）：配達の人が、撮影の最中に来て、サインをもらうまで付いて来る。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/walk_in_test.gd
# 来る → 追いかける → 映画に写る → 大岩でぺちゃんこ → 戻る → サイン → 荷物を置いて帰る → 開けると予備の大岩。
# 見返しでも同じ人が同じ所を歩く。見返しが終わると、荷物は今の様子に戻る。撮り直すと、荷物は無くなる。
var game: Node
var flow: Node
var walk: Node
var S: Dictionary
var failed := false


func _initialize() -> void:
	create_timer(150).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("WALK_IN_CHECK ", label, " ", "OK" if ok else "FAIL")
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
	check(walk.box.absent and walk.spare.absent, "ふだんは、荷物も予備の大岩も、現場に無い")
	flow.day = 2
	game.h_accept_job(9)
	await frames(20)
	game.h_open_order()
	game.h_order_set("boulder", 1)
	game.h_order_confirm()
	await frames(10)
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await until(func() -> bool: return flow.phase == 4, 900)
	await frames(30)
	check(flow.phase == 4, "現場に着いた")
	check(walk.spare.absent, "大岩を借りても、予備は出て来ない")
	walk.force = true
	var film: Node3D = game.program_camera()
	var eye: Camera3D = film.view_cam
	var ahead: Vector3 = -eye.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var stand: Vector3 = eye.global_position + ahead * 6.0
	stand.y = film.global_position.y + 0.05
	me.global_position = stand
	game.h_take()
	check(await until(func() -> bool: return game.state == S.TAKE, 400), "本番が始まった")
	check(walk._scene == 2, "追われる場面で来る（場面 %d）" % walk._scene)
	walk._scene = int(game.beats.scene)       # 前の場面を撮らずに、いまの場面で来させる
	walk._wait = 0.1
	check(await until(func() -> bool: return walk.doll != null, 60), "配達の人が来た")
	if walk.doll == null:
		quit(1)
		return
	var from: float = walk._flat_gap(me.global_position)
	check(from > 4.0, "離れた所から来る（%.1f m）" % from)
	check(not eye.is_position_in_frustum(walk.doll.global_position + Vector3.UP), "写らない所から、入って来る")
	check(walk.words == walk.GUESTS["parcel"]["hello"], "声をかけて来る")
	var roof: Vector3 = walk._on_floor(walk.doll.global_position + Vector3(0, 1.5, 0), 99.0)
	check(roof.y < walk.doll.global_position.y + 0.4, "屋上の人に会いに来ても、地面に降りて来る（%.2f m）" % roof.y)
	check(await until(func() -> bool: return walk._flat_gap(me.global_position) < walk.ASK_AT + 0.35, 420), "そばまで来る（%.2f m）" % walk._flat_gap(me.global_position))
	# 逃げると、付いて来る
	var right: Vector3 = ahead.cross(Vector3.UP).normalized()
	for i in 90:
		me.global_position += right * 0.03 - ahead * 0.012
		await physics_frame
	check(await until(func() -> bool: return walk._flat_gap(me.global_position) < walk.ASK_AT + 0.4, 240), "逃げても、付いて来る")
	check(await until(func() -> bool: return walk._note.has("at"), 200), "映画に写った（%s）" % str(walk._note))
	# 大岩に追いつかれる
	var rock: RigidBody3D = game.hooks.feature("boulder").rock
	var dolly: Vector3 = walk.doll.global_position
	rock.restore([dolly - right * 2.6 + Vector3(0, 0.03, 0), Quaternion.IDENTITY, false])
	await frames(2)
	rock.linear_velocity = right * 5.0
	rock.angular_velocity = Vector3.UP.cross(right) * 5.5
	check(await until(func() -> bool: return walk._flat, 120), "大岩で、ぺちゃんこになる")
	await frames(20)
	check(walk.doll != null and walk.doll._sk.scale.y < 0.3, "平たい（高さ %.2f）" % walk.doll._sk.scale.y)
	check(walk._note.has("flat"), "つぶれた所も、写っている")
	rock.restore([dolly + right * 6.0, Quaternion.IDENTITY, false])
	check(await until(func() -> bool: return not walk._flat, 160), "ぽんと戻る")
	await frames(60)
	check(absf(walk.doll._sk.scale.y / walk.TALL - 1.0) < 0.12, "元の高さに落ち着く（%.2f）" % walk.doll._sk.scale.y)
	check(walk.words == walk.GUESTS["parcel"]["flat"], "戻って、まずサイン（%s）" % walk.words)
	# サイン
	me.global_position = walk.doll.global_position + ahead * 1.0
	await frames(3)
	check(str(walk.hook_hud(me, "", "").get("keys", "")) == "F サインする", "そばに行くと、F の案内が出る")
	var kept: Variant = me.target
	for p: Node3D in game.props.values():
		if not p.absent and game.is_action_prop(p):
			me.target = p                # F で動く物を狙っている間は、その物が先
			check(not walk._near(me), "送風機などを狙っている時の F は、サインにならない（%s）" % str(p.kind))
			break
	me.target = kept
	# 後ろの等身大パネルを見ていても、F はパネルの絵でなく、案内どおりサインになる
	var panel: Node3D = game.props.values().filter(func(p: Node3D) -> bool: return p.kind == "standin")[0]
	panel.restore([me.global_position - ahead * 1.6, Quaternion.IDENTITY, false])
	me.target = panel
	check(game.hooks.first("hook_f", [me]), "F でサインする")
	check(game.cue_cards == null or not game.cue_cards.editor.opened, "後ろのパネルの、絵をかく画面は開かない")
	await frames(3)
	check(walk.signed and not walk.box.absent, "荷物を置いていく")
	check(walk.words == walk.GUESTS["parcel"]["thanks"], "お礼を言う")
	check(await until(func() -> bool: return walk.doll == null, 900), "帰る")
	await frames(20)
	var parcel: Vector3 = walk.box.global_position
	check(parcel.distance_to(dolly) < 5.0 and parcel.y < 1.0, "荷物は、床にある")
	game._cut()
	await frames(5)
	var note: Dictionary = walk.filmed(0)
	check(note.has("flat") and bool(note.get("signed", false)), "撮れたテイクに、来客の事が残る（%s）" % str(note))
	# 開ける
	me.global_position = parcel + ahead * 1.2
	me.target = walk.box
	walk.h_open()
	await frames(5)
	check(walk.box.absent and not walk.spare.absent, "開けると、予備の大岩が出る")
	await frames(60)
	check(walk.spare.global_position.distance_to(parcel) < 3.0 and walk.spare.global_position.y > -0.5, "大岩は、荷物のあった所に出る")
	check(walk.spare.visual.scale.is_equal_approx(Vector3.ONE), "ふくらんで、ふつうの大きさに落ち着く")
	# 見返し
	game.h_replay(0)
	await frames(3)
	check(game.state == S.REPLAY and walk.box.absent and walk.spare.absent, "見返しの初めは、荷物がまだ無い")
	check(await until(func() -> bool: return walk.doll != null, 60), "見返しでも、配達の人が来る")
	check(await until(func() -> bool: return walk._flat, 2400), "見返しでも、つぶれる")
	check(walk.doll.global_position.distance_to(dolly) < 1.6, "同じ所でつぶれる（ずれ %.2f m）" % walk.doll.global_position.distance_to(dolly))
	check(await until(func() -> bool: return not walk.box.absent, 600), "見返しでも、荷物を置く")
	game.h_stop_replay()
	await frames(5)
	check(walk.doll == null and walk.box.absent and not walk.spare.absent, "見返しが終わると、今の様子に戻る")
	# 撮り直し
	game.h_retake()
	await frames(10)
	check(walk.doll == null and walk.box.absent and walk.spare.absent, "撮り直すと、荷物も予備も無くなる")
	check(not walk.came, "撮り直しでは、また来る")
	print("WALK_IN_TEST_FAIL" if failed else "WALK_IN_TEST_OK")
	quit(1 if failed else 0)
