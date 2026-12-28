extends SceneTree
# 1日目の講師の案内（features/day1_guide.gd）：箱を開けて、あいさつが済んだあと、講師がやる事を1つずつ教える。
#   ・箱を開ける前・あいさつの途中は、出ない。掲示板の札も出さない（1日目は、掲示板を通らない）
#   ・あいさつが済むと、そのまま撮影の準備に入る。最初の本番までは、段ボール → カメラ → 役 → カチンコ、の4つだけ
#   ・残りは、カットのあと、フィルムが止まっている間に、次のカットで使う物だけ：城・向き・顔 → 爆発・ライト → 看板・ポーズ
#   ・青い影は、いまの番の物だけ。だいたい合わせて手を離すと、影の所へ吸い付く。城の裏返しだけは、裏のまま立つ
#   ・せりふが出ている間は、やる事の札を出さない（同じ事を2か所に出さない）
#   ・教えている間は、撮影時間が減らない。撮り直しても、途中で置いた物は残る
#   godot --headless --path godot --fixed-fps 60 --script res://tests/day1_guide_test.gd
var game: Node
var failed := false


func _initialize() -> void:
	create_timer(240).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("GUIDE_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func place(prop: Node, pos: Vector3, yaw: float = 0.0, fixed: bool = false) -> void:
	if prop.holder != 0:
		game.host_release(prop)
	prop.restore([pos, Quaternion(Vector3.UP, yaw), fixed])


func of_kind(kind: String) -> Array:
	return game.props.values().filter(func(p: Node) -> bool: return p.kind == kind and not p.absent)


# 人が持って行って、その場所・その向きで手を離したのと同じ（吸い付きを見る）
func let_go(prop: Node, pos: Vector3, yaw: float) -> void:
	place(prop, pos, yaw)
	prop.set_holder(int(game.local_player().peer_id))
	await physics_frame
	await physics_frame
	prop.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	prop.set_holder(0)
	await frames(50)


# 台本のそばで 1 を押して、フィルムを回してから、そこへ行く
func roll(flow: Node, to: Vector3) -> void:
	var me: Node3D = game.local_player()
	me.global_position = flow.script_prop.global_position + Vector3(0, 0.1, -1.0)
	await frames(5)
	game.h_beat(1)
	me.global_position = to
	await frames(10)


# 撮れて、フィルムが止まるまで待つ
func hold(beats: Node) -> void:
	for i in 420:
		if beats.holding:
			break
		await physics_frame
	await frames(10)


func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(20)
	var flow: Node = game.production
	var box: Node = game.hooks.feature("delivery_box")
	var guide: Node = game.hooks.feature("day1_guide")
	var guides: Node = game.hooks.feature("holo_guides")
	var stand: Node = game.hooks.feature("stand_ins")
	var beats: Node = game.beats
	var S: Dictionary = game.S
	var me: Node3D = game.local_player()
	check(guide != null and not guide.on and not guide.teacher.visible, "自動確認の中では、案内の講師は出ない")
	# ---- 1日目：箱を開けて、あいさつが済むまでは出ない ----
	guide.force = true
	guides.force = true
	game.hooks.feature("night_sky").force = true
	flow.daily = true
	flow.levels["camera"] = 0
	game.hooks.feature("camera_kit").apply()
	box.start()
	await frames(5)
	check(not guide.on, "箱を開ける前は、まだ出ない")
	check(not str(guide.hook_hud(me, "", "F 依頼を見る ／ Tab あそびかた").get("keys_all", "F 依頼を見る")).contains("依頼を見る"), "箱を開ける前は、掲示板の札を出さない")
	box.host_open()
	await frames(40)
	check(not guide.on and box.talking(), "講師が箱の上であいさつしている間は、まだ出ない")
	me.global_position = box.box.global_position + Vector3(0, 0.1, 1.6)
	await frames(100)
	for i in box.LINES.size():
		box.hook_f(me)
	await frames(70)
	check(not box.talking() and guide.on and guide.teacher.visible, "あいさつが済むと、案内の講師に替わる")
	# ---- 掲示板を通らずに、準備へ ----
	check(flow.phase == 4 and bool(flow.job().get("debut", false)) and guide.step == "boxes", "あいさつが済むと、掲示板へ行かずに、紹介動画の準備に入る（%s）" % guide.step)
	check(str(guide.said).contains("段ボール"), "最初のせりふは、段ボール（%s）" % str(guide.said).replace("\n", " "))
	var O: Vector3 = flow.site_center()
	var hud_line := "左クリック 持つ ／ 事務所の前の物を、舞台の青い影に合わせて置こう（あと 5）\nTab あそびかた"
	var keys: String = str(guide.hook_hud(me, "", hud_line).get("keys_all", ""))
	check(not keys.contains("段ボール") and not keys.contains("合わせて置こう") and keys.contains("左クリック 持つ"), "せりふが出ている間は、やる事の札を出さない（%s）" % keys.replace("\n", " | "))
	await frames(int(guide.LINE_SEC * 60.0))
	check(str(guide.said) == "", "せりふは、%.1f 秒で消える" % guide.LINE_SEC)
	keys = str(guide.hook_hud(me, "", hud_line).get("keys_all", ""))
	check(keys.begins_with(str(guide.TASK["boxes"])) and not keys.contains("合わせて置こう") and keys.contains("Tab あそびかた"), "せりふが消えたら、やる事の札に替わる（%s）" % keys.replace("\n", " | "))
	guide._same_t = guide.AGAIN_SEC - 0.2
	await frames(30)
	check(str(guide.said).contains("段ボール"), "進まないままだと、同じ事をもう一度言う")
	var lease: float = flow.lease_left
	await frames(60)
	check(is_equal_approx(flow.lease_left, lease), "教えている間は、撮影時間が減らない")
	# ---- 使う物は、立った所から見える近さにある ----
	var far := 0.0
	for p: Node3D in [game.film, game.clapper, flow.script_prop, of_kind("flat")[0], of_kind("boomflat")[0]]:
		far = maxf(far, flat(p.global_position, O + guides.CAM_AT))
	check(far < 7.0, "カメラ・カチンコ・台本・城・爆発は、置く所から 7m 以内にある（いちばん遠い物 %.1f m）" % far)
	# ---- 段ボール → カメラ → 役 → カチンコ ----
	var shown := func() -> Array:
		return guides.guides.filter(func(g: Dictionary) -> bool: return (g["node"] as Node3D).visible).map(func(g: Dictionary) -> String: return str(g["name"]))
	await frames(80)
	check(shown.call() == ["box0"], "青い影は、いまの番の物だけ（%s）" % ", ".join(shown.call()))
	var boxes: Array = of_kind("carton").filter(func(b: Node) -> bool: return not b.opened)
	check(boxes.any(func(b: Node) -> bool: return flat(guide.target(), b.global_position) < 0.1), "目当ては、段ボール")
	# 先に城を置いても、番は段ボールのまま。城は、済みとして数える
	var board: Node = of_kind("flat")[0]
	place(board, O + guides.CASTLE_AT)
	await frames(40)
	check(guide.step == "boxes", "先に城を置いても、いまの番は段ボールのまま")
	# だいたいの所で手を離すと、影の所へ吸い付く（持っている間は、まだ次へ進まない）
	var spot: Vector3 = O + guides.CAM_AT
	await let_go(boxes[0], spot + Vector3(0.5, 0.15, -0.4), 0.7)
	check(flat(boxes[0].global_position, spot) < 0.08 and absf(boxes[0].global_basis.x.x) > 0.98, "だいたいの所で離した段ボールが、影の所へそろう（ずれ %.2f）" % flat(boxes[0].global_position, spot))
	check(guide.step == "camera" and str(guide.said).contains("カメラ"), "段ボールを置くと、次はカメラ（%s）" % guide.step)
	check(flat(guide.target(), game.film.global_position) < 0.1, "目当ては、カメラ（まだ手に持っていない）")
	await let_go(game.film, spot + Vector3(-0.4, 1.0, 0.3), 2.6)
	print("GUIDE film ", game.film.global_position - O, " 向き ", game.film.shoot_dir())
	check(game.film.global_position.y > 0.6 and game.film.shoot_dir().dot(Vector3.FORWARD) > 0.95, "よそを向けて離したカメラも、段ボールの上で、撮る所を向く")
	check(guide.step == "role" and str(guide.said).contains("Y"), "カメラを載せると、次は役（%s）" % guide.step)
	stand.h_cast_actor("player", int(me.peer_id), 0)
	await frames(20)
	check(guide.step == "take" and str(guide.said).contains("カチンコ"), "役に入ると、もう本番（%s）" % guide.step)
	check(flat(guide.target(), game.clapper.global_position) < 0.1, "目当ては、カチンコ")
	# ---- 1カット目（昼。ライトは要らない）----
	var sky: Node = game.hooks.feature("night_sky")
	check(float(sky.night) < 0.05 and bool(sky.sunlit()), "1カット目は昼。日の光で顔が明るい")
	game.h_grab(game.clapper.pid)
	await frames(5)
	game.h_standby()
	await frames(30)
	game.h_take()
	for i in 400:
		if game.state == S.TAKE:
			break
		await physics_frame
	await frames(10)
	check(game.state == S.TAKE and guide.step == "scene0" and str(guide.said).contains("近づきます"), "本番が回ると、1カット目のひとこと（%s）" % guide.step)
	check(int(game.clapper.holder) == 0, "本番が回ると、カチンコは手から離れる（顔を隠さない・カメラに当たらない）")
	game.host_ev("guide_say", ["寄りが足りない"])
	await frames(5)
	check(str(guide.said).contains("近づきます") and not str(guide.said).contains("足りない"), "撮れない理由は、講師の言い方で、いまやる事に直す（%s）" % str(guide.said).replace("\n", " "))
	game.host_ev("guide_say", ["役者Aの顔が暗い（ライトを当てる）"])
	await frames(5)
	check(str(guide.said).begins_with("社長の顔が"), "役者A ではなく、役の名前で言う（%s）" % str(guide.said).replace("\n", " "))
	me.global_position = O + Vector3(0, 0.05, 3.1)
	await hold(beats)
	check(beats.holding and int(beats.next_scene) == 1, "カメラに近づくと、ライト無しで、1カット目が撮れる")
	# ---- 2カット目の用意：城 → 向き → 顔 ----
	check(guide.step == "face", "先に置いてあった城は飛ばして、顔を決める番（%s）" % guide.step)
	place(board, O + Vector3(4.0, 0.1, 3.0))
	await frames(40)
	guide._done.erase("castle_turn")
	guide._done.erase("castle")
	await frames(10)
	check(guide.step == "castle" and str(guide.said).contains("カメラに映る所だけ"), "城の番で、この会社の撮り方を1度だけ言う（%s）" % guide.step)
	await let_go(board, O + guides.CASTLE_AT + Vector3(0.6, 0.3, 0.5), PI * 0.9)
	check(guide.step == "castle_turn" and str(guide.said).contains("右ドラッグ"), "裏返しに置いた城は、裏のまま立つ → 回し方を言う（%s）" % guide.step)
	check(flat(board.global_position, O + guides.CASTLE_AT) < 0.1 and board.global_basis.z.z < -0.95, "裏返しの城も、場所はそろう")
	await let_go(board, O + guides.CASTLE_AT + Vector3(-0.4, 0.2, 0.3), 0.6)
	check(guide.step == "face" and board.global_basis.z.z > 0.95, "表をカメラへ向けて置くと、次は顔（%s）" % guide.step)
	place(board, O + Vector3(6.0, 0.0, 6.0))
	await frames(30)
	check(guide.step == "face", "済んだ城を動かしても、番は戻らない")
	place(board, O + guides.CASTLE_AT)
	var picker: Node = me.face_picker
	check(picker.open(), "止まっている間に、F3 の表情選びを開ける")
	picker.close(false)
	await frames(5)
	check(guide.step == "face", "表情を選ばずに閉じても次へ進まない")
	picker.open()
	picker.select(picker.faces.find("happy"))
	picker.close(true)
	await frames(20)
	check(guide.step == "roll1" and str(guide.said).contains("台本のそばで 1"), "顔が決まると、続きを回す（%s）" % guide.step)
	check(flat(guide.target(), flow.script_prop.global_position) < 0.1, "目当ては、台本")
	# ---- 途中でカットしかけた時 ----
	game.h_take()
	await frames(5)
	check(game.state == S.TAKE and str(guide.said).contains("カットは、まだ"), "途中でカットしかけると、止めずに、まだ続くと言う（%s）" % str(guide.said).replace("\n", " "))
	await roll(flow, O + Vector3(0.4, 0.05, 1.4))
	check(guide.step == "scene1" and str(guide.said).contains("お城"), "2カット目のひとこと（%s）" % guide.step)
	await hold(beats)
	check(beats.holding and int(beats.next_scene) == 2, "城の前に立つと、2カット目が撮れる")
	# ---- 3カット目の用意：爆発。日が暮れて、ライト ----
	check(guide.step == "blast" and bool(sky._dusk), "次は爆発。日が暮れ始める（%s）" % guide.step)
	var boom: Node = of_kind("boomflat")[0]
	await let_go(boom, O + guides.FLAT_AT + Vector3(0.3, 0.2, 0.4), 0.4)
	for i in 400:
		if guide.step == "light":
			break
		await physics_frame
	check(guide.step == "light" and bool(sky.dark()) and str(guide.said).contains("日が暮れました"), "用意が先に済むと、すぐ暮れて、ライトの番（%s %.2f）" % [guide.step, float(sky.night)])
	check(not bool(sky.sunlit()), "暗くなったら、ライトが要る")
	await frames(80)
	check(shown.call() == ["light"], "ライトの置き場所にも、青い影が出る（%s）" % ", ".join(shown.call()))
	var lamp: Node = of_kind("spot")[0]
	await let_go(lamp, O + guide.LIGHT_AT + Vector3(0.4, 0.2, -0.5), 1.0)
	await frames(30)
	check(guide.step == "roll2", "青い影に置くだけで、立つ所が明るくなる（%s）" % guide.step)
	await roll(flow, O + Vector3(0.4, 0.05, 1.4))
	await hold(beats)
	check(beats.holding and int(beats.next_scene) == 3, "爆発のカットが撮れる")
	# ---- 4カット目の用意：看板 → ポーズ ----
	check(guide.step == "sign_paint" and str(guide.said).contains("看板"), "最後は看板（%s）" % guide.step)
	check(of_kind("spray_paint").any(func(c: Node) -> bool: return flat(guide.target(), c.global_position) < 0.1), "目当ては、スプレー缶")
	# 目当ての四方のどこに立っても、講師は手元と目線をふさがない。像に重なったら、像のほうが消える
	var stood: Vector3 = me.global_position
	var ink: ShaderMaterial = guide._mats[0]
	for way: Vector3 in [Vector3(1.1, 0, 0.5), Vector3(-1, 0, 0.2), Vector3(0.1, 0, 1), Vector3(0, 0, -1)]:
		var goal: Vector3 = guide.target()
		me.global_position = Vector3(goal.x, 0.05, goal.z) + way
		await frames(150)
		var gap := flat(me.global_position, guide.teacher.global_position)
		check(gap >= 1.4 and float(ink.get_shader_parameter("strength")) > 0.3, "目当ての手元にいても、講師は離れて見えている（%.2fm 濃さ %.2f）" % [gap, float(ink.get_shader_parameter("strength"))])
	me.global_position = guide.teacher.global_position + Vector3(0.3, 0.05, 0)
	await frames(2)
	check(float(ink.get_shader_parameter("strength")) < 0.05, "像の中に立つと、像は見えなくなる（%.2f）" % float(ink.get_shader_parameter("strength")))
	me.global_position = stood
	await frames(30)
	var sheet: Node = of_kind("cardboard")[0]
	for i in 6:
		sheet.draw_line(Vector2(80, 80 + i * 60), Vector2(900, 100 + i * 60), Color.BLACK, 22.0)
	await frames(30)
	check(guide.step == "sign_paint", "書いている途中では、次の話を始めない")
	await frames(int(guide.WRITE_REST * 60.0))
	check(guide.step == "sign_stand", "段ボール板に書くと、次は立てる（%s）" % guide.step)
	await let_go(sheet, O + guide.SIGN_AT + Vector3(0.4, 0.4, 0.3), 1.2)
	await frames(180)
	print("GUIDE sheet up.y=%.2f pos=%s" % [sheet.global_basis.y.normalized().y, str(sheet.global_position - O)])
	check(guide._sign_board(true) == sheet and sheet.global_basis.z.z > 0.9, "影に置いた看板は、字をカメラへ向けて、立ったまま（上向き %.2f）" % sheet.global_basis.y.normalized().y)
	check(guide.step == "act" and str(guide.said).contains("ポーズ"), "看板を立てると、最後のポーズ（%s）" % guide.step)
	game.performance._last_act.erase(int(me.peer_id))  # 固定 FPS のテストでも実時間の連打制限を待たない
	if "acts" in picker:
		picker.open()
		picker.select_row(1)
		picker.close(true)
	else:
		game.performance.request_act()
	await frames(20)
	check(guide.step == "roll3", "ポーズを決めると、最後の本番（%s）" % guide.step)
	await roll(flow, O + Vector3(4.0, 0.05, 6.0))
	# ---- 途中で終わったら、撮り直し。置いた物は、そのまま ----
	game.h_take()
	await frames(5)
	game.h_take()
	for i in 120:
		if game.state == S.RESULT:
			break
		await physics_frame
	await frames(10)
	# ---- 見返しでは、昼に撮ったカットは昼の空、暮れてからのカットは夜の空 ----
	game.h_replay(0)
	await frames(10)
	check(game.state == S.REPLAY and float(sky._drawn) < 0.1 and float(sky.night) > 0.9, "見返しの始まりは、撮った時と同じ昼（画面 %.2f・いま %.2f）" % [float(sky._drawn), float(sky.night)])
	for i in 3000:
		if game.state != S.REPLAY or float(sky._drawn) > 0.9:
			break
		await physics_frame
	check(game.state == S.REPLAY and float(sky._drawn) > 0.9, "暮れてから撮ったカットは、夜で見える（画面 %.2f）" % float(sky._drawn))
	game.h_stop_replay()
	await frames(10)
	check(game.state == S.RESULT and is_equal_approx(float(sky._drawn), float(sky.night)), "見返しが終わると、いまの空へ戻る（画面 %.2f・いま %.2f）" % [float(sky._drawn), float(sky.night)])
	if guide.step == "retake":
		check(str(guide.said).contains("撮り直します"), "途中のテイクなら、撮り直しを言う")
		game.h_retake() if game.has_method("h_retake") else game._back_to_prep()
		await frames(60)
		check(flat(board.global_position, O + guides.CASTLE_AT) < 0.2 and flat(boom.global_position, O + guides.FLAT_AT) < 0.2 and flat(sheet.global_position, O + guide.SIGN_AT) < 0.3, "撮り直しても、途中で置いた城・爆発・看板は、置いた所にある")
	else:
		check(guide.step == "deliver", "全部撮れたら、納品（%s）" % guide.step)
	# ---- 2日目からは出ない ----
	flow.day = 2
	await frames(90)
	check(not guide.on and not guide.teacher.visible and not guide.marker.visible, "2日目からは、案内の講師は出ない")
	# 初めて持った物に矢印が出て、実際に回すと一度だけ反応する。
	var first_use: Node = game.hooks.feature("first_use_guide")
	first_use.force = true
	first_use._seen.clear()
	game._set_state(S.PREP)
	if me.held != 0:
		game.h_release()
	game.h_grab(board.pid)
	await frames(12)
	check(first_use._active.is_empty(), "物を拾った瞬間には、回転の案内を割り込ませない")
	await frames(28)
	check(first_use._active == "rotate" and guide.teacher.visible and first_use._arrow.visible,
			"初めて物を持つとバズ山と回転の矢印が出る")
	me.spin_hold(Vector3.UP, 0.55)
	await frames(8)
	check(first_use._active == "rotated" and not first_use._arrow.visible and guide._field_words.contains("回りました"),
			"持った物を回すと矢印が消えてバズ山が答える")
	await frames(160)
	game.h_release()
	game.h_grab(board.pid)
	await frames(8)
	check(first_use._active != "rotate", "回し方を覚えたら、持ち直しても同じ案内は出ない")
	game.h_release()
	game.h_grab(boxes[0].pid)
	await frames(35)
	check(first_use._active == "carton" and guide._field_words.contains("ふたが開きます"),
			"初めて段ボールを持った場面で、ふたの操作を教える")
	game.h_release()
	await frames(6)
	check(first_use._active.is_empty() and not first_use._seen.has("carton"),
			"読む前に道具を置くと案内は閉じ、見たことにはしない")
	game.h_grab(boxes[0].pid)
	await frames(80)
	check(first_use._active == "carton", "案内を読まずに置いた道具は、持ち直したときにもう一度教える")
	await frames(150)
	game.h_release()
	await frames(8)
	check(first_use._seen.has("carton"), "読む時間があった案内は、次から繰り返さない")
	# 使い方のある物は、回し方より先に、その使い方。回し方は、回さなくても2回まで
	first_use._seen.erase("rotate")
	first_use._seen.erase("script")
	var book: Node3D = flow.script_prop
	game.h_grab(book.pid)
	await frames(80)
	check(first_use._active == "script", "台本を持ったら、回し方より先に、台本の開き方（%s）" % first_use._active)
	game.script_open = true
	await frames(10)
	check(first_use._active == "" and first_use._seen.has("script"), "台本を開いている間は、せりふを出さない")
	game.script_open = false
	game.h_release()
	first_use._rotate_told = 0
	for n in 3:
		game.h_grab(board.pid)
		await frames(75)
		check((first_use._active == "rotate") == (n < 2), "回し方は、2回まで（%d回目：%s）" % [n + 1, first_use._active])
		await frames(150)
		game.h_release()
		await frames(80)
	# 照準の横切りでは出さず、操作できる距離で狙い続けたときだけ教える。
	me.set_physics_process(false)
	var monitor: Node3D = game.camera_switcher.monitor
	me.global_position = monitor.global_position + Vector3(0, 0, 1.8)
	me.target = null
	await frames(75)
	me.target = monitor
	await frames(15)
	me.target = null
	await frames(10)
	check(first_use._active.is_empty() and not first_use._seen.has("monitor"),
			"照準が一瞬通っただけではモニターの案内を出さない")
	me.target = monitor
	await frames(51)
	check(first_use._active == "monitor", "モニターの近くで狙い続けると、その場で操作を教える")
	# ---- 2日目の依頼：台本のある所・見立て・役者がいない事を、1つずつ ----
	me.target = null
	flow.phase = 5
	flow.day = 1
	flow.return_office()
	await frames(20)
	first_use._seen.clear()
	first_use._seen["rotate"] = true
	flow.accept(15)               # カップ麺の3分（会社の前で撮る）
	me.global_position = O + Vector3(0, 0.05, 2)
	me.velocity = Vector3.ZERO
	await frames(120)
	me.target = null
	check(flow.phase == 4 and first_use._active == "", "依頼を受けてすぐは、口をはさまない（%s）" % first_use._active)
	first_use._job_age = 20.0
	await frames(6)
	check(first_use._active == "desk" and guide._field_words.contains("台本"), "台本に触らないままなら、台本のある所を言う（%s）" % first_use._active)
	await frames(330)
	var round_thing: Node3D = game.props.values().filter(func(p: Node3D) -> bool:
		return not p.absent and flow.Cast.castable(p.kind) and p.mass < 6.0 and p.kind not in flow.GEAR_KINDS and not first_use.HELD.has(p.kind) and str(flow.role_of(p)) == "")[0]
	game.h_grab(round_thing.pid)
	await frames(60)
	check(first_use._active == "cast", "役の決まっていない物を持ったら、見立ての仕方（%s・%s）" % [round_thing.kind, first_use._active])
	await frames(330)
	game.h_release()
	await frames(5)
	game.h_grab(game.clapper.pid)
	await frames(60)
	check(first_use._active == "actors" and guide._field_words.contains("役者"), "役者がいないままカチンコを持ったら、出し方を言う（%s）" % first_use._active)
	await frames(330)
	check(first_use._active != "actors", "同じ依頼では、1回だけ")
	game.h_release()
	first_use.hook_core_event("site_gust", [])
	await frames(110)
	check(first_use._active == "gust", "初めての突風のあとに、対策を言う（%s）" % first_use._active)
	await frames(330)
	first_use.hook_core_event("site_gust", [])
	await frames(110)
	check(first_use._active != "gust", "突風の対策は、1回だけ")
	print("GUIDE_TEST_FAIL" if failed else "GUIDE_TEST_OK")
	root.get_node("Sfx").silence_all()
	await frames(4)
	quit(1 if failed else 0)
