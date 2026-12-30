extends SceneTree
# ハリウッドの姿のテープ（features/star_tape.gd）：体に巻けるか・時間でゆるむ段・張り裂けて小さい体に戻る・自分からはじける・車で着直すと巻き直し
#   godot --headless --path godot --fixed-fps 60 --script res://tests/star_tape_test.gd
var game: Node
var look: Node
var tape: Node
var me: CharacterBody3D
var failed := false


func _initialize() -> void:
	create_timer(130).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, text: String) -> void:
	print("STAR_TAPE_CHECK ", text, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func tapes() -> Node:
	return me.vis.skel.get_node_or_null("StarWrap")


func dress() -> void:
	game.host_ev("stars", [{1: ["02"]}])
	await frames(6)


func until_level(n: int, most: int) -> void:
	for i in most:
		if tape.level_of(1) >= n:
			return
		await physics_frame


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.input_locked = true
	while not game.startup_complete:
		await process_frame
	await frames(10)
	look = game.hooks.feature("star_look")
	tape = game.hooks.feature("star_tape")
	me = game.local_player()
	check(game.hooks.problems().is_empty(), "仕組みの登録に、食い違いが無い")
	game.h_select_cast.rpc_id(1, 5)
	await frames(6)
	check(tapes() == null, "ふだんの体には、テープが無い")
	await dress()
	check(str(me.vis.tag) == "02H" and tapes() != null and tape.level_of(1) == 0, "ハリウッドの姿には、テープが巻いてある")
	var body: MeshInstance3D = tapes()._body
	check(body.mesh.surface_get_material(0) != null and body.mesh.get_blend_shape_count() == 10 and tapes()._tape.mesh.get_blend_shape_count() == 10, "ふくらむ体と、テープの形がそろっている")
	# 立っているだけでも進む。段は順番に
	tape.pace = 14.0
	var seen: Array = []
	for i in 600:
		var now: int = tape.level_of(1)
		if str(me.vis.tag) != "02H":
			break
		if seen.is_empty() or seen[-1] != now:
			seen.append(now)
		if now == 3 and not seen.has("belly"):
			await frames(30)
			check(float(tapes()._x["belly"]) > 0.6, "腹がふくらんだ（%.2f）" % float(tapes()._x["belly"]))
			seen.append("belly")
			seen.append(3)
		await physics_frame
	seen.erase("belly")
	check(seen == [0, 1, 2, 3, 3, 4] or seen == [0, 1, 2, 3, 4], "左腕から、順番にはじけた %s" % str(seen))
	check(str(me.vis.tag) == "02" and not look.starred(1), "張り裂けて、小さい体に戻った")
	check(me.velocity.y > 2.0 or not me.is_on_floor(), "上へ飛び出した")
	check(tape._hats.has(1), "1本だけ、頭に引っかかった")
	await frames(70)
	check(me.vis.scale.is_equal_approx(Vector3.ONE) and me.is_on_floor(), "着地して、もとの大きさに落ち着いた")
	# ぶるぶるの時に跳ぶと、そこではじける
	tape.pace = 0.0
	await dress()
	check(tape.level_of(1) == 0, "もう一度着ると、きっちり巻いてある")
	tape.tape[1]["load"] = tape.LOAD[4] - 0.01
	tape.pace = 1.0
	await until_level(4, 240)
	await frames(20)
	check(tape.level_of(1) == 4 and str(me.vis.tag) == "02H", "ぶるぶるしている")
	me.global_position.y += 0.9
	for i in 90:
		if str(me.vis.tag) == "02":
			break
		await physics_frame
	check(str(me.vis.tag) == "02", "その時に跳ぶと、着地ではじける")
	# 持っている物は、手から飛ぶ。カメラをのぞいている間は、待つ
	await frames(60)
	await dress()
	tape.tape[1]["load"] = tape.LOAD[5] + 1.0
	me.operating = game.film.pid
	await until_level(4, 240)
	await frames(30)
	check(str(me.vis.tag) == "02H", "カメラをのぞいている間は、はじけない")
	me.operating = 0
	await frames(10)
	check(str(me.vis.tag) == "02", "のぞくのをやめると、はじける")
	# 巻き直し
	await frames(60)
	await dress()
	tape.tape[1]["load"] = tape.LOAD[2]
	await until_level(2, 240)
	tape.host_tighten(1)
	await frames(80)
	check(tape.level_of(1) == 0 and float(tape.tape[1]["load"]) < 4.0 and float(tapes()._shown[0]) == 1.0 and tapes()._strips.is_empty() and absf(me.vis._model.rotation.y) < 0.001, "巻き直すと、きっちり元どおり")
	# 養生テープを持って F：自分で巻き直す（ゆるんでいない時・テープを持っていない時は、何もしない）
	game.input_locked = false
	var roll: RigidBody3D = null
	for p: Node in game.props.values():
		if p.kind == "tape":
			roll = p
	check(roll != null and not tape.hook_f(me), "ゆるんでいなければ、F は巻き直しに使わない")
	tape.tape[1]["load"] = tape.LOAD[1]
	await until_level(1, 240)
	check(not tape.hook_f(me), "養生テープを持っていなければ、巻けない")
	roll.set_absent(false)
	roll.restore([me.global_position + me.flat_forward() * 0.9 + Vector3.UP, Quaternion.IDENTITY, false])
	await frames(3)
	game.h_grab(roll.pid)
	await frames(6)
	check("巻き直す" in str(tape.hook_hud(me, "", "").get("keys_all", "")), "持つと、案内が出る")
	check(tape.hook_f(me), "F で巻く")
	await frames(80)
	check(tape.level_of(1) == 0 and tape._mend(me) == 0, "自分で巻き直した")
	game.host_release(roll)
	game.input_locked = true
	# 拠点を出る時は、巻き直してから
	tape.tape[1]["load"] = tape.LOAD[2]
	await until_level(2, 240)
	tape.hook_depart()
	await frames(4)
	check(tape.level_of(1) == 0, "出発の前に、巻き直した")
	await frames(460)
	check(game.find_children("*", "", false, false).filter(func(n: Node) -> bool: return n.get_script() == load("res://scripts/star_strip.gd") or n.get_script() == load("res://scripts/star_burst.gd")).is_empty(), "飛んだテープと煙は、残っていない")
	# ほかの人のハリウッドの姿も、同じように巻けて、はじける
	var stars: GDScript = load("res://scripts/star_casts.gd")
	for base: String in stars.UP:
		if base == "02":
			continue
		tape.pace = 0.0
		game.h_select_cast.rpc_id(1, game.PLAYER_CASTS.find(base))
		game.host_ev("stars", [{1: [base]}])
		await frames(20)
		check(str(me.vis.tag) == stars.UP[base] and tapes() != null and tapes()._ends.size() == 10 and tapes()._body.mesh.get_blend_shape_count() == 10, "%s にも、テープが10本巻いてある" % stars.UP[base])
		if me.vis.skel.find_bone("HAIR.1") >= 0:
			check(me.vis.skel.get_node_or_null("HairSway") != null, "%s の髪は、遅れてついて来る" % stars.UP[base])
		for n in range(1, 5):
			tape.tape[1]["load"] = tape.LOAD[n]
			await until_level(n, 240)
		await frames(40)
		check(tape.level_of(1) == 4 and float(tapes()._x["belly"]) > 0.6 and float(tapes()._x["head"]) > 0.6, "%s も、段が進むとふくらむ" % stars.UP[base])
		if stars.UP[base] == "03H":              # 石の頭：ひびが頭じゅうに走り、中の光は、いまの頭の向きで計算する
			var stone: ShaderMaterial = tapes()._gem
			var face: int = me.vis.skel.find_bone("FACE")
			var home: Transform3D = Transform3D(stone.get_shader_parameter("to_rest") as Projection) * me.vis.skel.get_bone_global_pose(face)
			check(float(stone.get_shader_parameter("crack")) > 0.95 and home.origin.distance_to(me.vis.skel.get_bone_global_rest(face).origin) < 0.03, "石の頭に、ひびが走っている（%.2f）" % float(stone.get_shader_parameter("crack")))
			var same := true
			for seed_at: Vector3 in load("res://tools/build_star_tape.gd").CASTS["03H"]["shards"]:
				same = same and ("vec3(%.3f, %.3f, %.3f)" % [seed_at.x, seed_at.y, seed_at.z]) in stone.shader.code
			check(same, "ひびと、かけらの割れ目が、同じ場所")
		tape.tape[1]["load"] = tape.LOAD[5] + 1.0
		await frames(20)
		check(str(me.vis.tag) == base, "%s も、はじけて元の姿に戻る" % stars.UP[base])
		if ResourceLoader.exists("res://assets/cast/cast%s_scrap.res" % stars.UP[base]):
			var scraps := func() -> Array: return game.get_children().filter(func(n: Node) -> bool: return n.get_script() == load("res://scripts/star_scrap.gd"))
			var parts: int = {"M02H": 8, "06H": 20, "03H": 15, "04H": 4}[stars.UP[base]]       # 装甲板と前輪／毛ひもの輪と帯／石のかけらとボタン／ボタンと手袋の口
			check(scraps.call().size() == 1 and scraps.call()[0].get_child_count() == parts, "%s は、部品が %d 個、外れて飛ぶ" % [stars.UP[base], parts])
			await frames(300)
			check(scraps.call().is_empty(), "外れた部品は、最後に残らない")
		await frames(110)                    # 飛び出した体が、着地するまで（次の人が、着地ではじけないように）
	print("STAR_TAPE_TEST_FAIL" if failed else "STAR_TAPE_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)
