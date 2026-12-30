extends SceneTree
# 2人で入る恐竜の着ぐるみ（scripts/kyoryu.gd・kyo_look.gd。着方は features/nininbaori.gd）の、画面なしの確認。1人で動かし、ほかの2人は作り物（通信なし）：
#   着る・入る（2人とも自分の足のまま）/ 前の人は口で物を持てて、後ろの人は持てない / 離れると引っぱられる・ばちんと戻る・すっぽ抜ける /
#   しっぽで物と人が飛び、前にある物は飛ばない / がおーで前の人がびっくりする / 倒れたら出る / 取り直し・見返し・出発 /
#   7キャラ全員で、頭が着ている人の上に来て、頭の先まで首がつながっている
#   bash tools/run_some.sh kyoryu_test
const Kyo := preload("res://scripts/kyo_look.gd")
const SPOT := Vector3(75.0, 0.05, 12.0)
var game: Node
var nini: Node
var dino: RefCounted
var suit: RigidBody3D
var me: CharacterBody3D
var mate: CharacterBody3D
var third: CharacterBody3D
var failed := false


func check(ok: bool, what: String) -> void:
	print("KYORYU_CHECK ", what, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	run.call_deferred()


func ask(who: int, call: Callable) -> void:
	root.get_node("Net").acting_as = who
	call.call()
	root.get_node("Net").acting_as = 0


# 作り物の人を、その場に立たせる（通信で届く「いまの場所」を差し替える）
func stand(who: CharacterBody3D, at: Vector3, yaw := 0.0) -> void:
	who.global_position = at
	who.vis.rotation.y = yaw
	who.velocity = Vector3.ZERO
	who.aim_yaw = yaw + PI
	who.aim_pitch = 0.0
	if who != me:
		who._net = [at, yaw, "idle"]


func dress(front: int, back: int) -> void:
	if nini.pairs.has(suit.pid):
		nini.host_strip(suit.pid)
	stand(nini.body_of(front), SPOT)
	stand(nini.body_of(back), SPOT + Vector3(0, 0, -0.85))
	nini.host_wear(suit, front)
	nini.host_enter(suit.pid, back)
	await frames(6)


func thing(at: Vector3) -> RigidBody3D:
	for p: Node in game.props.values():
		if p is RigidBody3D and str(p.kind) == "carton":
			p.set_absent(false)
			p.set_fixed(false)
			p.restore([at, Quaternion.IDENTITY, false])
			return p
	return null


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(10)
	me = game.local_player()
	game._roster = [[me.peer_id, 0], [2, 1], [3, 2]]
	game._apply_roster()
	mate = game.players[2]
	third = game.players[3]
	nini = game.hooks.feature("nininbaori")
	dino = nini.dino
	suit = nini.parts[1]
	check(str(suit.kind) == "kyoryu", "the dinosaur costume exists")
	for p: Node in game.props.values():
		if p is RigidBody3D and p != suit and (p as Node3D).global_position.distance_to(SPOT) < 7.0:
			(p as Node3D).global_position += Vector3(0, 0, 40)
	var tall := 0.0
	for mesh: MeshInstance3D in suit.find_children("*", "MeshInstance3D", true, false):
		tall = maxf(tall, (suit.global_transform.affine_inverse() * mesh.global_transform * mesh.mesh.get_aabb()).end.y)
	check(tall > 0.3 and tall < 0.9, "on the floor it is curled up, down to the mesh itself (%.2f m)" % tall)

	# ---- 着る・入る ----
	stand(me, SPOT)
	stand(mate, SPOT + Vector3(0, 0, -0.85))
	stand(third, SPOT + Vector3(8, 0, 0))
	suit.restore([SPOT + Vector3(0, 0.6, 1.0), Quaternion.IDENTITY, false])
	suit.set_holder(1, Vector3.ZERO)
	me.held = suit.pid
	check(str(nini.action(me, false).get("do", "")) == "wear", "F with the costume in hand puts it on")
	ask(1, func() -> void: nini.h_wear(suit.pid, 1))
	await frames(3)
	check(nini.is_front(1) and nini.in_dino(1) and suit.absent, "the wearer is the front half")
	ask(2, func() -> void: nini.h_enter(suit.pid))
	await frames(5)
	check(nini.is_back(2) and not mate.vehicle_riding() and mate.collision_layer != 0, "the back half walks on their own legs")
	check(str(nini.action(me, false).get("do", "")) == "roar", "the front's F roars")
	check(str(nini.action(mate, true).get("do", "")) == "tail" and str(nini.action(mate, false).get("do", "")) == "leave", "the back's click swings the tail, F gets out")
	root.get_node("Net").acting_as = 1
	check(nini.hook_grab_block(suit) == "", "the front can bite things")
	root.get_node("Net").acting_as = 2
	check(nini.hook_grab_block(suit) != "", "the back has no hands")
	root.get_node("Net").acting_as = 0

	# ---- 引っぱり合い ----
	check(dino.strain(0.8) == 0.0 and dino.strain(1.3) > 5.0 and dino.strain(0.4) < -5.0, "slack in the middle, pulls when far, pushes when close")
	stand(mate, SPOT + Vector3(0, 0, -1.45))
	await frames(12)
	check(me.global_position.z < SPOT.z - 0.05, "the front is pulled back towards the back (%.2f m)" % (SPOT.z - me.global_position.z))
	await dress(1, 2)
	var pops := 0
	for i in 40:
		me.global_position = SPOT
		stand(mate, SPOT + Vector3(0, 0, -1.65))
		await physics_frame
		pops = maxi(pops, 1 if float(dino._wait.get(suit.pid, 0.0)) > 0.0 else 0)
	check(pops == 1 and str(me.vis.face) == "shock", "stretched too far for a moment: it snaps back")
	stand(mate, SPOT + Vector3(0, 0, -3.4))
	await frames(5)
	check(not nini.is_back(2) and nini.is_front(1), "much too far: the back slips out")

	# ---- しっぽ ----
	await dress(2, 3)
	var behind := thing(SPOT + Vector3(0.2, 0.05, -2.4))
	stand(me, SPOT + Vector3(-0.7, 0, -2.3))
	await frames(12)
	var from := behind.global_position
	ask(3, func() -> void: nini.h_tail())
	check(float(dino._cool.get(suit.pid, 0.0)) > 0.0, "the tail swings")
	var fastest := 0.0
	for i in 40:
		await physics_frame
		fastest = maxf(fastest, me.velocity.length())
	check(behind.global_position.distance_to(from) > 0.6, "a box behind is swept away (%.2f m)" % behind.global_position.distance_to(from))
	check(fastest > 2.5, "so is a person (%.1f m/s)" % fastest)
	stand(me, SPOT + Vector3(6, 0, 0))
	await frames(40)
	thing(SPOT + Vector3(0, 0.05, 1.6))
	await frames(12)
	from = behind.global_position
	ask(3, func() -> void: nini.h_tail())
	await frames(40)
	check(behind.global_position.distance_to(from) < 0.1, "a box in front of the dinosaur stays")

	# ---- がおー ----
	stand(me, SPOT + Vector3(0, 0, 2.6))
	me.vis.set_face("neutral")
	ask(2, func() -> void: nini.h_roar())
	await frames(2)
	check(str(me.vis.face) == "shock" and float(dino._hoarse.get(suit.pid, 0.0)) > 0.0, "a roar startles whoever is in front")
	check(not dino.host_roar(suit.pid), "and needs a breath before the next one")

	# ---- くわえる ----
	await dress(1, 2)
	var food := thing(SPOT + Vector3(0, 0.05, 1.6))
	food.set_holder(1, Vector3.ZERO)
	me.held = food.pid
	for i in 60:
		food.global_position = SPOT + Vector3(0, 0.9, 1.5)
		await physics_frame
	var look: Node3D = nini._looks[suit.pid]
	check(look.mouth_at.distance_to(food.center_global()) < 0.55, "the jaws reach for what the front holds (%.2f m)" % look.mouth_at.distance_to(food.center_global()))
	food.set_holder(0, Vector3.ZERO)
	me.held = 0

	# ---- 倒れる ----
	mate.down = 2.0
	await frames(5)
	check(not nini.is_back(2) and nini.is_front(1), "when the back falls, they roll out")
	mate.down = 0.0
	await frames(3)

	# ---- 取り直し・見返し・出発 ----
	await dress(1, 2)
	nini.hook_take_ready()
	nini.host_strip(suit.pid)
	await frames(3)
	check(nini.pairs.is_empty() and not suit.absent and suit.global_position.y > -1.0, "taken off: it is back on the ground")
	nini.hook_retake()
	await frames(3)
	check(nini.is_front(1) and nini.is_back(2) and suit.absent, "a retake puts both back in")
	nini.hook_playback(true)
	nini.hook_event("nini", [{}])
	check(nini.pairs.is_empty(), "the film shows what was recorded")
	nini.hook_playback(false)
	check(nini.is_front(1) and nini.is_back(2), "after the film, they are still in it")
	nini.hook_depart()
	await frames(5)
	check(nini.pairs.is_empty() and not suit.absent, "leaving for the set takes it off")

	# ---- 雇った役者が前、班の人が後ろ ----
	if not (game.actors as Array).is_empty():
		var hired: CharacterBody3D = game.actors[0]
		var post := hired.global_position          # 役者は、自分の持ち場に立つ
		stand(me, post + Vector3(0, 0, -1.45))
		nini.host_wear(suit, -1)
		nini.host_enter(suit.pid, 1)
		await frames(4)
		look = nini._looks.get(suit.pid)
		check(nini.is_front(-1) and nini.is_back(1) and look != null and look.mouth_at.distance_to(post) < 3.0, "a hired actor can be the front half")
		await frames(50)
		check(me.global_position.distance_to(post) < 1.25 and nini.is_back(1), "and pulls the back half in (%.2f m apart)" % me.global_position.distance_to(post))
		nini.host_strip(suit.pid)
		await frames(5)
		check(nini.pairs.is_empty() and not suit.absent and not hired.vis.has_meta("nini"), "and is whole again afterwards")
	else:
		check(false, "there is a hired actor to dress")

	# ---- 7キャラ ----
	for tag: String in ["01", "02", "03", "04", "06", "09", "M02"]:
		mate.set_cast(tag)
		await dress(2, 3)
		await frames(30)
		look = nini._looks[suit.pid]
		var sk: Skeleton3D = look.skel
		var head: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("HEAD")).origin
		var nape: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("NECK4")).origin
		check(head.y > mate.global_position.y + Kyo.top_of(mate.vis) + 0.1 and head.distance_to(nape) < 0.6, "%s: the head sits above the wearer's (%.2f m)" % [tag, head.y - mate.global_position.y])
	print("KYORYU_TEST_FAIL" if failed else "KYORYU_TEST_OK")
	quit(1 if failed else 0)
