extends SceneTree
# 二人羽織（scripts/features/nininbaori.gd）の、画面なしの確認。1人で動かし、2人目は作り物（通信なし）：
#   着る・入る・出る・脱ぐ / 前の人は物を持てない / 後ろの人は、前の人に付いて行く / 前の人が倒れたら出る /
#   丼を口もとへ持って行くと食べられる・勢いよく当てると麺が乗る / 取り直し・見返しで着方が戻る / 出発で脱げる /
#   7キャラ全員で、体が減って、元に戻る
#   bash tools/run_some.sh nininbaori_test
const Look := preload("res://scripts/nini_look.gd")
var game: Node
var nini: Node
var me: CharacterBody3D
var mate: CharacterBody3D
var failed := false


func check(ok: bool, what: String) -> void:
	print("NININBAORI_CHECK ", what, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	run.call_deferred()


# その人になりかわって、ホストに頼む
func ask(who: int, call: Callable) -> void:
	root.get_node("Net").acting_as = who
	call.call()
	root.get_node("Net").acting_as = 0


func hold(who: Node, p: RigidBody3D) -> void:
	p.set_holder(int(who.peer_id), Vector3.ZERO)
	who.held = int(p.pid)


func triangles(vis: Node3D) -> int:
	var n := 0
	for mesh: MeshInstance3D in (vis.skel as Node).find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null or mesh.mesh == null or not mesh.visible or mesh.get_parent().name == "FirstPersonArms":
			continue
		for s in mesh.mesh.get_surface_count():
			n += mesh.mesh.surface_get_array_index_len(s)
	return n / 3


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(10)
	me = game.local_player()
	game._roster = [[me.peer_id, 0], [2, 1]]
	game._apply_roster()
	mate = game.players[2]
	nini = game.hooks.feature("nininbaori")
	check(nini != null and nini.parts.size() == 2, "the two-person costumes exist")
	var robe: RigidBody3D = nini.parts[0]
	var spot := Vector3(75.0, 0.1, 10.0)
	for p: Node in game.props.values():
		if p is RigidBody3D and p != robe and (p as Node3D).global_position.distance_to(spot) < 5.0:
			(p as Node3D).global_position += Vector3(0, 0, 30)
	me.global_position = spot
	mate.global_position = spot + Vector3(0, 0, -1.3)
	await frames(10)

	# ---- 着る・入る ----
	ask(1, func() -> void: nini.h_wear(robe.pid, 1))
	check(nini.pairs.is_empty(), "nobody gets dressed without the robe in hand")
	robe.global_position = spot + Vector3(0, 0.8, 1.2)
	hold(me, robe)
	check(str(nini.action(me, false).get("do", "")) == "wear", "F with the robe in hand puts it on")
	ask(1, func() -> void: nini.h_wear(robe.pid, 1))
	await frames(5)
	check(nini.is_front(1) and robe.absent and me.held == 0, "the wearer is the front, and the prop is gone")
	ask(2, func() -> void: nini.h_enter(robe.pid))
	await frames(10)
	check(nini.is_back(2) and mate.vehicle_riding(), "the second one is in the back")
	check(mate.collision_layer == 0, "the back does not push the front")
	check(mate.global_position.distance_to(me.global_position) < 0.75, "the back is right behind the front")
	check(game.feature_grab_block(robe) == "" if game.has_method("feature_grab_block") else true, "the back can grab")
	root.get_node("Net").acting_as = 1
	check(nini.hook_grab_block(robe) != "", "the front cannot grab")
	root.get_node("Net").acting_as = 2
	check(nini.hook_grab_block(robe) == "", "the back can grab")
	root.get_node("Net").acting_as = 0

	# ---- 付いて行く ----
	var far := 0.0
	for i in 90:
		me.global_position += Vector3(0.05, 0, 0)
		await physics_frame
		far = maxf(far, mate.global_position.distance_to(me.global_position))
	check(far > 0.52 and far < 0.95, "the back lags but never comes off (%.2f m)" % far)
	await frames(40)
	var look: Node3D = nini._looks[robe.pid]
	check(look.hands[0] != null and look.hand_at[0].distance_to(me.global_position) < 2.2, "the back's hands are out of the sleeves")

	# ---- 食べる・顔に当たる ----
	var walk: Node = game.hooks.feature("walk_ins")
	var bowl: RigidBody3D = walk.bowl
	game.host_ev("walk_in", ["bowl", [true, 0], []])
	bowl.freeze = true
	hold(mate, bowl)
	var mouth: Vector3 = Look.face_at(me.vis)[0]
	var ahead: Vector3 = me.vis.global_basis.z.normalized()
	bowl.global_position = mouth + ahead * 1.4
	await frames(3)
	ask(1, func() -> void: nini.h_eat())
	check(walk._bites == 0, "too far to eat")
	for i in 70:
		bowl.global_position = mouth + ahead * lerpf(1.4, 0.33, i / 69.0) - Vector3(0, 0.12, 0)
		await physics_frame
	check(str(nini.action(me, false).get("do", "")) == "eat", "the front can eat when the bowl is at the mouth")
	ask(1, func() -> void: nini.h_eat())
	check(walk._bites == 1, "one bite goes down")
	check(nini._stuck.is_empty(), "coming in slowly does not hit the face")
	bowl.global_position = mouth + ahead * 1.0
	await frames(2)
	for i in 12:
		bowl.global_position = mouth + ahead * lerpf(1.0, 0.1, i / 11.0)
		await physics_frame
	await frames(3)
	check(nini._stuck.size() == 1 and walk._bites == 2, "coming in fast: noodles on the face, and some are gone")
	check(str(me.vis.face) == "shock", "the front is shocked")

	# ---- 前の人が倒れる ----
	me.down = 2.0
	await frames(5)
	check(not nini.is_back(2) and nini.is_front(1) and not mate.vehicle_riding() and mate.collision_layer != 0, "when the front falls, the back rolls out")
	check(mate.held == 0, "the bowl is dropped")
	me.down = 0.0
	await frames(5)

	# ---- 出る・脱ぐ・取り直し・見返し ----
	nini.host_enter(robe.pid, 2)
	await frames(5)
	nini.hook_take_ready()
	ask(2, func() -> void: nini.h_leave())
	ask(1, func() -> void: nini.h_strip(robe.pid))
	await frames(5)
	check(nini.pairs.is_empty() and not robe.absent and robe.global_position.y > -1.0, "taken off: the robe is back on the ground")
	nini.hook_retake()
	await frames(5)
	check(nini.is_front(1) and nini.is_back(2) and robe.absent, "a retake puts both back in")
	nini.hook_playback(true)
	nini.hook_event("nini", [{}])
	check(nini.pairs.is_empty(), "the film shows what was recorded")
	nini.hook_playback(false)
	check(nini.is_front(1) and nini.is_back(2), "after the film, they are still in it")
	nini.hook_depart()
	await frames(5)
	check(nini.pairs.is_empty() and not robe.absent and not mate.vehicle_riding(), "leaving for the set takes it off")

	# ---- 体を減らして、戻す ----
	for tag: String in ["01", "02", "03", "04", "06", "09", "M02"]:
		mate.set_cast(tag)
		await frames(2)
		var full := triangles(mate.vis)
		Look.cut(mate.vis, "front")
		var front := triangles(mate.vis)
		Look.cut(mate.vis, "back")
		var back := triangles(mate.vis)
		var hand: Array = Look.hand_mesh(mate.vis, "L")
		Look.uncut(mate.vis)
		check(front > 0 and front < full and back > 0 and back < front and triangles(mate.vis) == full, "%s: only what sticks out is drawn, and it comes back (%d / %d / %d)" % [tag, front, back, full])
		check((hand[0] as Mesh).get_surface_count() > 0 and float(hand[1]) > 0.07 and float(hand[1]) < 0.4, "%s: has a hand (%.2f m)" % [tag, hand[1]])
	print("NININBAORI_TEST_FAIL" if failed else "NININBAORI_TEST_OK")
	quit(1 if failed else 0)
