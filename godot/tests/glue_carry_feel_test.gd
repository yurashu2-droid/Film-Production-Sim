extends SceneTree
# 接着した物を持って歩く・振り向く時に、遅れて付いてきたり、自分の荷物に引っかかったりしないか。
# 1つだけ持った時と、点で留めた相手がぶら下がっている時を、同じ動きで比べる。
# 3つ以上をつないだ時（chain）は、立ち止まった時に暴れないか・手を離した時にはじけ飛ばないかも見る。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/glue_carry_feel_test.gd
const FIELD := Vector3(300, 0, 300)
var game: Node
var me: Node
var failed := false


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		print("GLUE_CARRY_FEEL_TEST_TIMEOUT")
		quit(2))
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("GLUE_CARRY_FEEL_CHECK ", what, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	game.production.set_physics_process(false)
	game.camera_switcher.set_process(false)
	game.production.phase = 4
	game._set_state(game.S.PREP)
	game.input_locked = false
	game.adhesive.clear()
	for body: Node in game.props.values():
		body.set_absent(true)
	for actor: Node3D in game.actors:
		actor.set_physics_process(false)
		actor.global_position = Vector3(25, 0, 25)
	# 何も無い、広い床
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(120, 1, 120)
	shape.shape = slab
	ground.add_child(shape)
	ground.position = FIELD + Vector3(0, -0.5, 0)
	game.add_child(ground)
	me = game.local_player()
	var solo: Dictionary = await carry("", Vector3.ZERO, 0)
	print("GLUE_CARRY_FEEL_METRIC solo ", solo)
	check(solo["walk"] > 3.0, "the walk itself is not blocked by anything on the test floor")
	for one: Array in [["applebox", Vector3.RIGHT, 1], ["applebox", Vector3.RIGHT, 3], ["sandbag", Vector3.FORWARD, 1], ["ruin", Vector3.RIGHT, 1], ["ruin", Vector3.BACK, 1], ["ruin", Vector3.BACK, 2]]:
		var with: Dictionary = await carry(one[0], one[1], one[2])
		var tag := "%s at %s, %d point(s)" % one
		print("GLUE_CARRY_FEEL_METRIC ", tag, " ", with)
		check(with["settle"] <= solo["settle"] + 0.2, "turning with a glued partner settles about as fast as a single prop: " + tag)
		check(with["lag"] <= solo["lag"] + 0.08, "walking with a glued partner trails no further than a single prop: " + tag)
		check(with["walk"] > 3.0, "a glued partner never blocks the person carrying it: " + tag)
		check(with["solid_again"], "a released partner is solid again once the carrier has stepped away: " + tag)
		check(with["gap"] < 0.03, "the glued points stay together: " + tag)
	# 3つ以上：[つなぐ物…, となりどうしを留める点の数…]。左端の物を持つ
	for one: Array in [
			[["applebox", "applebox", "applebox", "applebox"], [1, 1, 1]],
			[["applebox", "applebox", "applebox", "applebox", "applebox", "applebox"], [1, 1, 1, 1, 1]],
			[["applebox", "carton", "ruin"], [1, 1]],
			[["applebox", "sandbag", "applebox", "partition", "sandbag"], [3, 3, 1, 1]],
			[["carton", "ruin", "sandbag", "applebox"], [1, 3, 1]]]:
		var with: Dictionary = await chain(one[0], one[1])
		var tag := "%s by %s point(s)" % ["-".join(one[0]), "-".join(one[1].map(func(n: int) -> String: return str(n)))]
		print("GLUE_CARRY_FEEL_METRIC ", tag, " ", with)
		check(with["settle"] <= solo["settle"] + 0.35, "turning with a chain settles about as fast as a single prop: " + tag)
		check(with["lag"] <= solo["lag"] + 0.08, "walking with a chain trails no further than a single prop: " + tag)
		check(with["walk"] > 3.0, "a chain never blocks the person carrying it: " + tag)
		check(with["still"] < 0.6, "a chain hangs quietly once the carrier stands still: " + tag)
		check(with["held"] < 0.05, "the held prop does not shake under a chain: " + tag)
		check(with["gap"] < 0.03, "the glued points of a chain are together at rest: " + tag)
		check(with["fling"] < 7.0, "letting go of a chain drops it instead of flinging it: " + tag)
	many_bonds()
	print("GLUE_CARRY_FEEL_TEST_FAIL" if failed else "GLUE_CARRY_FEEL_TEST_OK")
	current_scene = null
	game.queue_free()
	game = null
	root.get_node("Sfx").silence_all()
	await frames(8)
	quit(1 if failed else 0)


# 箱馬を1つ持つ（kind があれば、その向きの隣に count 点で留めた相手も付ける）。
# 前へ歩く → 止まる → 0.25秒で90度振り向く → 止まる、を本物の入力で動かして、遅れを返す
func carry(kind: String, dir: Vector3, count: int) -> Dictionary:
	me.global_position = FIELD + Vector3(0, 0.02, 0)
	me.velocity = Vector3.ZERO
	me.aim_yaw = 0.0
	me.aim_pitch = 0.0
	var at := FIELD + Vector3(0, 0.02, -2.0)
	var held: Node = game.stage.spawn("applebox", at)
	var list: Array = [held]
	await frames(1)
	if kind != "":
		var other: Node = game.stage.spawn(kind, at + Vector3(0, 3, 0))
		await frames(1)
		var beside: Vector3 = held.global_position + held.center + dir * (absf(held.half.dot(dir)) + absf(other.half.dot(dir)) + 0.004) - other.center
		other.restore([Vector3(beside.x, FIELD.y + 0.02, beside.z), Quaternion.IDENTITY, false])
		list.append(other)
	await frames(50)
	if kind != "":
		var other: Node = list[1]
		var across := Vector3.BACK if absf(dir.x) > 0.5 else Vector3.RIGHT
		var pairs: Array = []
		for spot: Vector2 in [[], [Vector2.ZERO], [Vector2(-0.8, 0), Vector2(0.8, 0)], [Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(0, 0.8)]][count]:
			var point: Vector3 = held.center_global() + dir * (absf(held.half.dot(dir)) + 0.002) + across * spot.x * absf(held.half.dot(across)) + Vector3.UP * spot.y * held.half.y
			pairs.append({"a": held.pid, "b": other.pid, "pa": held.to_local(point), "pb": other.to_local(point), "joined": true})
		game.adhesive.restore({"first": {}, "pairs": pairs})
		await frames(10)
	game.h_grab(held.pid, held.center)
	for i in 4:
		game.h_hold_command("lift", 0.12)
	await frames(60)
	var out := {"lag": 0.0, "settle": 0.0, "walk": 99.0, "gap": 0.0, "solid_again": true}
	for i in 240:
		if i == 0:
			Input.action_press("move_forward")
		if i == 90:
			Input.action_release("move_forward")
		if i >= 150 and i < 165:
			me.aim_yaw += deg_to_rad(90.0) / 15.0
		await frames(1)
		var target: Array = game.hold_target(held.holder, held)
		var behind: float = (held.global_transform * held.hold_grip_local).distance_to(target[5])
		var turned: float = Quaternion(target[4] as Basis).angle_to(Quaternion(held.global_basis.orthonormalized()))
		if i > 40 and i < 90:
			out["lag"] = maxf(out["lag"], behind)
			out["walk"] = minf(out["walk"], Vector2(me.velocity.x, me.velocity.z).length())
		# 重い相手を床で引きずっている時は、摩擦で数cmずれたまま止まる（見て分からない差）。それより大きい遅れだけを見る
		if i >= 165 and (behind > 0.1 or turned > deg_to_rad(6.0)):
			out["settle"] = (i - 164) / 60.0
		for bond: Dictionary in game.adhesive.bond_metrics():
			out["gap"] = maxf(out["gap"], bond["gap"])
	game.h_release()
	me.global_position = FIELD + Vector3(20, 0.02, 0)
	await frames(3)
	for body: Node in list:
		out["solid_again"] = out["solid_again"] and not body.get_collision_exceptions().has(me) and not me.get_collision_exceptions().has(body)
	game.adhesive.clear()
	for body: Node in list:
		body.set_absent(true)
	await frames(4)
	return out


# kinds を右へ1列に並べて、となりどうしを counts の点の数で留め、左端を持って動かす。
# 前へ歩く → 止まる → 0.25秒で90度振り向く → じっと立つ → 手を離す
func chain(kinds: Array, counts: Array) -> Dictionary:
	me.global_position = FIELD + Vector3(0, 0.02, 0)
	me.velocity = Vector3.ZERO
	me.aim_yaw = 0.0
	me.aim_pitch = 0.0
	var list: Array = []
	for kind: String in kinds:
		list.append(game.stage.spawn(kind, FIELD + Vector3(list.size() * 4.0, 3, 10)))
	await frames(1)
	var at := FIELD.x
	for body: Node in list:
		if body != list[0]:
			at += body.half.x
		body.restore([Vector3(at - body.center.x, FIELD.y + 0.02, FIELD.z - 2.0 - body.center.z), Quaternion.IDENTITY, false])
		at += body.half.x + 0.004
	await frames(40)
	var pairs: Array = []
	for i in counts.size():
		var a: Node = list[i]
		var b: Node = list[i + 1]
		var small: Node = a if a.half.length() < b.half.length() else b
		var face: Vector3 = small.center_global() + Vector3.RIGHT * (small.half.x + 0.002) * (1.0 if small == a else -1.0)
		for spot: Vector2 in [[], [Vector2.ZERO], [], [Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(0, 0.8)]][counts[i]]:
			var point: Vector3 = face + Vector3.BACK * spot.x * small.half.z + Vector3.UP * spot.y * small.half.y
			pairs.append({"a": a.pid, "b": b.pid, "pa": a.to_local(point), "pb": b.to_local(point), "joined": true})
	game.adhesive.restore({"first": {}, "pairs": pairs})
	await frames(20)
	var held: Node = list[0]
	game.h_grab(held.pid, held.center)
	for i in 4:
		game.h_hold_command("lift", 0.15)
	await frames(90)
	var out := {"lag": 0.0, "settle": 0.0, "walk": 99.0, "gap": 0.0, "still": 0.0, "held": 0.0, "fling": 0.0}
	var before: Vector3 = held.linear_velocity
	for i in 400:
		if i == 0:
			Input.action_press("move_forward")
		if i == 90:
			Input.action_release("move_forward")
		if i >= 150 and i < 165:
			me.aim_yaw += deg_to_rad(90.0) / 15.0
		await frames(1)
		var target: Array = game.hold_target(held.holder, held)
		var behind: float = (held.global_transform * held.hold_grip_local).distance_to(target[5])
		var turned: float = Quaternion(target[4] as Basis).angle_to(Quaternion(held.global_basis.orthonormalized()))
		if i > 40 and i < 90:
			out["lag"] = maxf(out["lag"], behind)
			out["walk"] = minf(out["walk"], Vector2(me.velocity.x, me.velocity.z).length())
		if i >= 165 and (behind > 0.1 or turned > deg_to_rad(6.0)):
			out["settle"] = (i - 164) / 60.0
		if i >= 340:
			for body: Node in list:
				out["still"] = maxf(out["still"], body.linear_velocity.length())
			out["held"] = maxf(out["held"], (held.linear_velocity - before).length())
			for bond: Dictionary in game.adhesive.bond_metrics():
				out["gap"] = maxf(out["gap"], bond["gap"])
		before = held.linear_velocity
	game.h_release()
	for i in 90:
		await frames(1)
		for body: Node in list:
			out["fling"] = maxf(out["fling"], body.linear_velocity.length())
	game.adhesive.clear()
	for body: Node in list:
		body.set_absent(true)
	await frames(4)
	return out


# 接着がたくさんあっても、荷台の物を数える計算は軽いまま（積み込みの画面は、これを毎コマ呼ぶ）
func many_bonds() -> void:
	var boxes: Array = []
	for i in 13:
		boxes.append(game.stage.spawn("applebox", FIELD + Vector3(i, 0.02, 10)))
	var pairs: Array = []
	for i in range(1, boxes.size()):
		for j in 3:
			pairs.append({"a": boxes[i - 1].pid, "b": boxes[i].pid, "pa": Vector3(0.3, 0.1 * j, 0), "pb": Vector3(-0.3, 0.1 * j, 0), "joined": true})
	game.adhesive.pairs = pairs
	var none: Array = game.production.cargo(false)
	check(not boxes.any(func(b: Node) -> bool: return b.pid in none), "glued props left on the ground are not cargo")
	boxes[5].rider_of = game.truck.pid
	var start := Time.get_ticks_usec()
	var ids: Array = game.production.cargo(false)
	var spent := (Time.get_ticks_usec() - start) / 1000.0
	check(boxes.all(func(b: Node) -> bool: return b.pid in ids) and ids.size() == none.size() + 13, "one prop on the truck brings everything glued to it, each once")
	print("GLUE_CARRY_FEEL_METRIC cargo with 36 bonds %.2f ms" % spent)
	check(spent < 4.0, "counting the cargo stays quick with 36 glued points")
	boxes[5].rider_of = 0
	game.adhesive.pairs = []
	for body: Node in boxes:
		body.set_absent(true)
