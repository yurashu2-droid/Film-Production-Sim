extends SceneTree
# 廃材を接着剤で組んだ物が、ひとつの役として扱われるか：役・らしさ・コンボ・採点の大きさ・さえぎり・倒す／起こす・技の出どころ。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/build_cast_test.gd
const Cast := preload("res://scripts/production_cast.gd")
var game: Node
var flow: Node
var me: Node3D
var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("BUILD_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func prop(kind: String) -> Node3D:
	for p: Node3D in game.props.values():
		if p.kind == kind:
			if p.absent:
				p.set_absent(false)
			return p
	return null


func put(p: Node3D, at: Vector3, turn := Quaternion.IDENTITY) -> void:
	p.restore([at, turn, false])


# a と b を、その世界の点で留める（接着剤で点を3つ付けた後と同じ形）
func glue(a: Node3D, b: Node3D, points: Array) -> void:
	for at: Vector3 in points:
		game.adhesive.pairs.append({"a": a.pid, "b": b.pid, "pa": a.to_local(at), "pb": b.to_local(at), "joined": true})
	game.adhesive.rebuild()


func top_of(p: Node3D) -> float:
	return (p.global_transform * (game.body_bounds(p) as AABB)).end.y


# 留めた点が重なる、head の位置（body から見て）
func gap_of(body: Node3D) -> Vector3:
	var pair: Dictionary = game.adhesive.pairs[0]
	return (pair["pa"] as Vector3) - (pair["pb"] as Vector3) if pair["a"] == body.pid else (pair["pb"] as Vector3) - (pair["pa"] as Vector3)


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.input_locked = true
	while not game.startup_complete:
		await process_frame
	flow = game.production
	me = game.local_player()
	flow.day = 2
	flow.all_jobs = true
	for i in flow.JOBS.size():
		if str(flow.JOBS[i]["title"]).begins_with("怪獣、段ボールの街"):
			game.h_accept_job(i)
			break
	await frames(30)
	check(flow.story() == "kaiju", "the kaiju job is on")

	# ---- 冷蔵庫の体に、トイレの頭、段ボール箱の腕
	var at := Vector3(77.0, 0.0, 18.0)
	var body := prop("scrap_fridge")
	var head := prop("scrap_toilet")
	var arm := prop("carton")
	put(body, at)
	await frames(30)
	put(head, Vector3(at.x, top_of(body) + 0.01, at.z))
	put(arm, at + Vector3(body.half.x + arm.half.x + 0.02, 0.0, 0.0))
	await frames(20)
	var y := top_of(body)
	check(flow.build_of(head).size() == 1 and flow.lead_of(body) == body, "before gluing, everything is on its own")
	flow.cast_set(head.pid, "monster", 0, 1)
	await frames(2)
	var alone: int = flow.cast_fit(head, "monster")
	check(flow.role_of(arm) == "city", "a carton nobody has cast is part of the city")
	glue(body, head, [Vector3(at.x - 0.1, y, at.z + 0.1), Vector3(at.x + 0.1, y, at.z + 0.1), Vector3(at.x, y, at.z - 0.1)])
	var seam: float = at.x + body.half.x
	glue(body, arm, [Vector3(seam, 0.1, at.z - 0.1), Vector3(seam, 0.1, at.z + 0.1), Vector3(seam, 0.3, at.z)])
	await frames(30)
	check(flow.build_of(head).size() == 3 and flow.lead_of(body) == head and flow.lead_of(arm) == head, "glued parts belong to the prop that was cast")
	check(flow.role_of(head) == "monster" and flow.role_of(body) == "" and flow.role_of(arm) == "", "a carton used as an arm is no longer the city")
	var box: AABB = head.global_transform * flow.build_box(head)
	check(box.size.y > body.half.y * 2.0 + head.half.y * 2.0 - 0.1, "the box of the build reaches from the floor to the head (%.2f)" % box.size.y)
	var item: Dictionary = flow._cast_item(head)
	check((item["parts"] as Array).size() == 2 and "食べ物" in Cast.item_attrs(item) and "水まわり" in Cast.item_attrs(item), "the build has the traits of every part")
	check(flow.cast_fit(head, "monster") >= alone, "gluing never makes a cast worse")

	# ---- 採点：らしさは良いほう、コンボは部品でもそろう、組んだぶんのギャラ
	var toilet := {"kind": "scrap_toilet", "label": "トイレ", "tags": []}
	var built := toilet.duplicate(true)
	built["parts"] = [{"kind": "scrap_duck", "label": "アヒル", "tags": []}, {"kind": "scrap_cactus", "label": "サボテン", "tags": []}]
	check(Cast.item_fit(toilet, "monster") == 0 and Cast.item_fit(built, "monster") == 2, "a duck and a cactus turn a forced toilet monster into a perfect one")
	var poop := {"kind": "scrap_poop", "label": "うんこ", "tags": []}
	var plain: Dictionary = Cast.score("kaiju", {"monster": [toilet], "boom": [poop]})
	var made: Dictionary = Cast.score("kaiju", {"monster": [built], "boom": [poop]})
	var body_first := {"kind": "scrap_fridge", "label": "冷蔵庫", "tags": [], "parts": [toilet]}
	var hidden: Dictionary = Cast.score("kaiju", {"monster": [body_first], "boom": [poop]})
	check((hidden["combos"] as Array).any(func(c: Dictionary) -> bool: return "トイレ怪獣" in str(c["name"])), "the named combo counts a toilet that is only a part")
	check(int(made["coins"]) > int(plain["coins"]) and (made["combos"] as Array).any(func(c: Dictionary) -> bool: return str(c["name"]) == "3点を組んだ怪獣"), "building it pays more: %d > %d" % [made["coins"], plain["coins"]])
	print("BUILD lines ", Cast.lines(made))

	# ---- 倒す・起こす：どの部品を押しても、ぜんぶがひとまとまりで動く
	me.global_position = at + Vector3(0, 0.1, 1.9)
	await frames(10)
	var gap: Vector3 = body.global_transform.affine_inverse() * head.global_position
	check(game.is_action_prop(body) and game.prop_action_hint(body) == "倒す", "F on the body topples the whole build")
	game.h_prop_action(body.pid)
	await frames(15)
	var mid: float = head.global_basis.y.y
	check(mid < 0.999 and mid > 0.3, "it is falling, not teleporting (%.2f)" % mid)
	await frames(75)
	check(head.global_basis.y.y < 0.5 and body.global_basis.y.y < 0.5, "the head and the body lie on the floor (%.2f %.2f)" % [head.global_basis.y.y, body.global_basis.y.y])
	check((body.global_transform.affine_inverse() * head.global_position).distance_to(gap) < 0.12, "the parts stay where they were glued")
	check(head.global_position.z < at.z - 0.4, "it fell away from the one who pushed it")
	var low: float = minf((head.global_transform * (game.body_bounds(head) as AABB)).position.y, (body.global_transform * (game.body_bounds(body) as AABB)).position.y)
	check(low > -0.08, "nothing sinks into the floor (%.2f)" % low)
	me.global_position = body.global_position + Vector3(1.7, 0.1, 0)
	await frames(10)
	check(game.prop_action_hint(head) == "起こす", "now F raises it")
	game.h_prop_action(body.pid)
	await frames(110)
	check(head.global_basis.y.y > 0.95 and body.global_basis.y.y > 0.95 and head.global_position.y > body.half.y, "it stands up again with its head on (%.2f %.2f)" % [head.global_basis.y.y, body.global_basis.y.y])

	# ---- 別の役を付けた物・はがした物は、部品でなくなる
	flow.cast_set(arm.pid, "city", 0, 1)
	flow.casting[arm.pid] = "city"
	await frames(2)
	check(flow.build_of(head).size() == 2 and flow.role_of(arm) == "city", "a part with a role of its own is not a part")
	game.adhesive.clear()
	await frames(3)
	check(flow.build_of(head).size() == 1 and flow.lead_of(body) == body, "peeled off, it is alone again")

	# ---- 点の間隔が2つの物で違っても、無理な力がたまらない（前は、持ち上げたとたんに飛んで行った）
	me.global_position = at + Vector3(0, 0.1, 2.0)      # 先にどいておく（体を瞬間移動させると、途中の物を押してしまう）
	await frames(5)
	put(body, at)
	await frames(30)
	put(head, Vector3(at.x, top_of(body) + 0.01, at.z))
	await frames(20)
	y = top_of(body)
	var spots := [Vector3(at.x - 0.15, y, at.z + 0.15), Vector3(at.x + 0.15, y, at.z + 0.15), Vector3(at.x, y, at.z - 0.15)]
	for i in 3:
		var off: Vector3 = [Vector3.ZERO, Vector3(-0.04, 0.0, 0.0), Vector3(0.04, 0.0, 0.08)][i]
		game.adhesive.pairs.append({"a": body.pid, "b": head.pid, "pa": body.to_local(spots[i]), "pb": head.to_local(spots[i] + off), "joined": false, "pull": true, "left": 0.8})
		await frames(70)
	var gaps: Array = game.adhesive.bond_metrics().map(func(m: Dictionary) -> float: return m["gap"])
	check(gaps.size() == 3 and gaps.max() < 0.015, "every glue point closes, even when the spacing differs %s" % str(gaps))
	check(head.pid in game.adhesive.rigid_ids(body.pid), "three points make it solid")
	check(head.global_basis.y.dot(body.global_basis.y) > 0.98 and body.global_basis.y.y > 0.98, "the third point keeps the pose instead of twisting it (%.2f)" % head.global_basis.y.dot(body.global_basis.y))
	game.h_grab(head.pid)
	var fast := 0.0
	for i in 90:
		await physics_frame
		fast = maxf(fast, maxf(head.linear_velocity.length(), body.linear_velocity.length()))
	check(me.held == head.pid and fast < 3.0, "picking it up does not fling it (%.1f m/s)" % fast)
	check(head.global_basis.y.dot(body.global_basis.y) > 0.97, "head and body stay together in the hand")
	game.h_release()
	await frames(20)

	# ---- 荷台：組んだ形のまま積めて、現場に着いても、くっついたまま載っている
	var truck: Node3D = game.truck
	me.global_position = truck.global_position + Vector3(-2.6, 0.1, 0.6)
	await frames(5)
	put(body, me.global_position + Vector3(0.0, 0.0, -1.6))
	put(head, body.global_transform * gap_of(body))
	await frames(30)
	var shape: Transform3D = body.global_transform.affine_inverse() * head.global_transform
	game.h_grab(body.pid)
	await frames(20)
	check(me.held == body.pid, "the build is in the hands, next to the truck")
	game.h_load_truck(body.pid)
	await frames(4)
	check(me.held == 0 and body.rider_of == truck.pid and head.rider_of == truck.pid, "one F puts the whole build on the truck")
	await frames(120)
	var now: Transform3D = body.global_transform.affine_inverse() * head.global_transform
	check(body.rider_of == truck.pid and head.rider_of == truck.pid and body.global_position.y > 0.8, "it stays on the deck (%.2f m)" % body.global_position.y)
	check(now.origin.distance_to(shape.origin) < 0.05, "in the same shape (off by %.3f m)" % now.origin.distance_to(shape.origin))
	game.h_depart()
	for i in 900:
		if flow.phase == 4: break
		await physics_frame
	await frames(60)
	now = body.global_transform.affine_inverse() * head.global_transform
	check(flow.phase == 4 and body.rider_of == truck.pid and body.global_position.distance_to(truck.global_position) < 3.0, "it arrives with the truck (it may tip over on the way: nothing ties it down)")
	check(now.origin.distance_to(shape.origin) < 0.05 and flow.role_of(head) == "monster", "still the same monster (off by %.3f m, standing %.2f)" % [now.origin.distance_to(shape.origin), body.global_basis.y.y])

	# ---- 怪獣の技：落ちた所のまわりの、軽い物だけが吹き飛ぶ（怪獣・機材は動かない）
	var spot := Vector3(-3.0, 0.45, -4.0)
	var near: Node3D = arm
	put(near, Vector3(spot.x - 1.2, 0.0, spot.z - 0.6))
	var lamp: Node3D = game.spots[0]
	put(lamp, Vector3(spot.x + 1.5, 0.0, spot.z))
	await frames(40)
	var was: Array = [near.global_position, lamp.global_position, body.global_position]
	game._attack_push(spot, 0)
	await frames(60)
	check(near.global_position.distance_to(was[0]) > 0.8 and near.global_position.x < was[0].x, "a carton next to the attack is blown away (%.2f m)" % near.global_position.distance_to(was[0]))
	check(lamp.global_position.distance_to(was[1]) < 0.05 and body.global_position.distance_to(was[2]) < 0.05, "the lamp and the monster are not")
	print("BUILD_TEST_FAIL" if failed else "BUILD_TEST_OK")
	root.get_node("Sfx").silence_all()
	await frames(4)
	quit(1 if failed else 0)
