extends SceneTree
# 役者のハリウッドの姿（scripts/features/star_look.gd・star_bus.gd・star_ride.gd）の、画面なしの確認。
#   楽屋の車で着替える・戻る / 入っている間は、体が動かず、外から見えない / 名簿が届いても、姿が戻らない / 特技・選ぶ画面・スタッフの名前は中の人のまま /
#   物を持っている人・まだ姿の無いキャラは入れない / 取り直し・見返しで途中でやめても、壁の中に残らない / 表の抜け（動き・役の衣装）が無い
#   bash tools/run_some.sh star_look_test
const Stars := preload("res://scripts/star_casts.gd")
var game: Node
var look: Node
var me: CharacterBody3D
var place: Node3D
var failed := false


func check(ok: bool, what: String) -> void:
	print("STAR_LOOK_CHECK ", what, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	run.call_deferred()


func to_door() -> void:
	me.global_position = place.to_global(Vector3(-1.7, 0.05, 2.9))
	me.velocity = Vector3.ZERO
	me.aim_yaw = place.global_rotation.y
	me.aim_pitch = -0.05
	await frames(12)


func until(t: float) -> void:
	var bus: Node3D = place.get_node("StarBus")
	for i in 900:
		if not bus.busy() or bus.t >= t:
			return
		await physics_frame


func run() -> void:
	var CastVisual: GDScript = load("res://scripts/cast_visual.gd")
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(10)
	me = game.local_player()
	look = game.hooks.feature("star_look")
	check(look != null and game.hooks.problems().is_empty(), "the feature is registered")
	check(look.buses().size() >= 1, "a dressing-room bus stands at the base")
	place = look.buses()[0]

	# ---- 表の抜け ----
	for base: String in Stars.UP:
		var up: String = Stars.UP[base]
		var a: Node3D = CastVisual.new()
		var b: Node3D = CastVisual.new()
		game.add_child(a)
		game.add_child(b)
		a.setup(base)
		b.setup(up)
		var missing: Array = []
		for clip: String in ["idle", "walk", "run", "jump", "crouch_idle", "crouch_walk", "carry_idle", "carry_walk", "onehand_idle", "onehand_walk", "run_start", "run_stop", "step_down"]:
			if a.has(clip) and not b.has(clip):
				missing.append(clip)
		check(missing.is_empty() and b.has(Stars.SHOWN_OFF[up]), "%s can do everything %s does, and shows off by the bus %s" % [up, base, missing])
		var acts: Array = game.performance.ACTION_NAMES.keys().filter(func(clip: String) -> bool: return b.has(clip))
		check(not acts.is_empty(), "%s has a performance of its own %s" % [up, acts])
		var wear: GDScript = load("res://scripts/role_wear.gd")
		check(wear.FIT.has(up) and wear.CHEST.has(up) and load("res://scripts/role_wear_body.gd").TABLE.has(up), "%s has its own fit for the role costumes" % up)
		# 元のロボットは頭の骨が無く、身長が決め打ち（1.6m）なので、低い物差しで比べる
		check(b.height > a.height * (1.2 if a.skel.find_bone("HEAD") >= 0 else 1.0), "%s is taller (%.2f / %.2f m)" % [up, b.height, a.height])
		check(Stars.base_of(up) == base and Stars.base_of(base) == base, "%s belongs to %s" % [up, base])
		a.queue_free()
		b.queue_free()

	check(game.PLAYER_CASTS.all(func(c: String) -> bool: return Stars.UP.has(c)), "everyone in the crew has a star look")

	# ---- 着替える ----
	game.h_select_cast.rpc_id(1, 5)
	await frames(5)
	await to_door()
	check(look._facing(me) == place and "F" in str(look.hook_hud(me, "", "").get("keys_all", "")), "in front of the door: F is offered")
	var carton: RigidBody3D = null
	for p: Node in game.props.values():
		if p is RigidBody3D and str(p.kind) == "carton":
			carton = p
	carton.set_holder(1, Vector3.ZERO)
	me.held = carton.pid
	look.h_star.rpc_id(1, place.global_position)
	await frames(3)
	check(not look.running(1), "with hands full: no")
	carton.set_holder(0, Vector3.ZERO)
	me.held = 0
	await to_door()
	check(look.hook_f(me), "F is used at the door")
	await frames(3)
	check(look.running(1) and me.vehicle_riding() and me.collision_layer == 0 and look._cam.current, "the bus takes over, and the own screen shows the bus from outside")
	await until(2.0)
	check(not me.vis.visible and str(me.vis.tag) == "02", "inside: not seen, still the old look")
	await until(3.0)
	check(str(me.vis.tag) == "02H" and not me.vis.visible, "the look changes inside")
	await until(4.6)
	var bus: Node3D = place.get_node("StarBus")
	check(me.vis.visible and bus.door_at(bus.t) > 0.8 and place.to_local(me.global_position).z > 0.5, "comes out through the open door")
	await until(99.0)
	await frames(5)
	check(str(me.vis.tag) == "02H" and look.starred(1), "dressed")
	check(not me.vehicle_riding() and me.collision_layer != 0 and me.vis.visible and me.vis.scale.is_equal_approx(Vector3.ONE) and me.cam.current, "walks on their own again, on their own screen")
	check(me.is_on_floor() and not me.test_move(me.global_transform.translated(Vector3(0, 0.05, 0)), Vector3.ZERO), "stands free of the steps and the bus")
	check(not bus.busy() and is_zero_approx(bus.get_node("Body/Door").rotation.y), "the door is shut again")

	# ---- 中の人は同じ ----
	check(game.talent.cast_of(1) == "02" and me.vis.skel.get_node_or_null("TalentPaddle") != null, "the talent is still the frog's")
	check(game.PLAYER_CASTS.find(Stars.base_of(str(me.vis.tag))) == 5, "the wardrobe opens at the frog")
	game.ev("roster", [game._roster.duplicate(true)])
	check(str(me.vis.tag) == "02H", "a new roster does not undress them, not even for a frame")
	game.h_select_cast.rpc_id(1, 3)
	await frames(4)
	check(str(me.vis.tag) == game.PLAYER_CASTS[3], "another cast is the plain one")
	game.h_select_cast.rpc_id(1, 5)
	await frames(4)
	check(str(me.vis.tag) == "02H", "back to the frog: the star look is kept")

	# ---- 段ボール頭：頭の道具箱は、小さい箱でも使える ----
	game.host_ev("stars", [{1: ["02", "09"]}])
	game.h_select_cast.rpc_id(1, game.PLAYER_CASTS.find("09"))
	await frames(4)
	var small: Array = game.props.values().filter(func(p: Node) -> bool: return p is RigidBody3D and game.talent.stow_refusal(1, p) == "")
	check(str(me.vis.tag) == "09H" and game.talent.cast_of(1) == "09" and small.size() >= 3, "the box head keeps its talent (%d props fit)" % small.size())
	for i in 3:
		var one: RigidBody3D = small[i]
		one.restore([me.global_position + me.flat_forward() * 0.9 + Vector3(0, 0.5, 0), Quaternion.IDENTITY, false])
		await frames(2)
		game.talent.host_stow(1, one)
		await frames(4)
	check(game.talent.stowed_of(1).size() == 3, "three things go into the small box")
	var rack: Node3D = me.vis.skel.get_node_or_null("TalentStow")
	check(rack != null and rack.get_child_count() == 3, "three things stick out of the small box")
	var lid: float = me.vis.skel.to_global(Vector3(0, 3.21, 0)).y
	check(absf(game.talent.head_top(me).y - lid) < 0.12, "they are taken from the lid, not from the cardboard fringe above it (%.2f / %.2f)" % [game.talent.head_top(me).y, lid])
	game.talent.host_spill(1)
	await frames(3)
	check(rack.get_child_count() == 0, "and out again")

	# ---- 毛ひもの王様：頭の毛はそのまま使える。大木づちは、見せる動きの間だけ手にある ----
	game.host_ev("stars", [{1: ["02", "06", "09"]}])
	game.h_select_cast.rpc_id(1, game.PLAYER_CASTS.find("06"))
	await frames(10)
	var tufts: Node3D = me.vis.skel.get_node_or_null("TalentTufts")
	check(str(me.vis.tag) == "06H" and game.talent.cast_of(1) == "06" and tufts != null and tufts.get_child_count() == 1, "the king keeps his talent: tufts grow from the small crown")
	var hammer: int = me.vis.skel.find_bone("PROP")
	check(me.vis.skel.get_bone_pose_scale(hammer).x < 0.01, "no hammer in the hand while standing")
	game.host_ev("perform", [1, Stars.SHOWN_OFF["06H"]])
	await frames(60)
	check(str(me.vis.current) == "plant" and me.vis.skel.get_bone_pose_scale(hammer).x > 0.9, "the hammer comes out from behind the cape (%s %.2f)" % [me.vis.current, me.vis.skel.get_bone_pose_scale(hammer).x])
	await frames(180)
	check(me.vis.skel.get_bone_pose_scale(hammer).x < 0.01, "and is gone again")

	# ---- 石頭の探偵：手帳の特技はそのまま。決めの動きで、床までのコートがひろがる ----
	game.host_ev("stars", [{1: ["02", "03", "09"]}])
	game.h_select_cast.rpc_id(1, game.PLAYER_CASTS.find("03"))
	await frames(20)
	check(str(me.vis.tag) == "03H" and game.talent.cast_of(1) == "03" and me.vis.has("memo"), "the detective keeps his notebook")
	var hem: int = me.vis.skel.find_bone("COAT0.3")
	var still: Vector3 = me.vis.skel.get_bone_global_pose(hem).origin
	game.host_ev("perform", [1, Stars.SHOWN_OFF["03H"]])
	var wide := 0.0
	for i in 60:
		await frames(1)
		var at: Vector3 = me.vis.skel.get_bone_global_pose(hem).origin
		wide = maxf(wide, at.y - still.y)
	check(str(me.vis.current) == "sweep" and wide > 0.25, "the long coat flies out when he turns to point (%s %.2f)" % [me.vis.current, wide])
	await frames(60)

	# ---- 監督：首を伸ばす特技はそのまま。カチンコは、決めの動きの間だけ手にある ----
	game.host_ev("stars", [{1: ["02", "04", "09"]}])
	game.h_select_cast.rpc_id(1, game.PLAYER_CASTS.find("04"))
	await frames(20)
	var top: int = me.vis.skel.find_bone("HEAD")
	var seen := {"y": 0.0}                    # 首は、動きの後から重ねて伸ばすので、描く直前の位置を読む
	me.vis.skel.skeleton_updated.connect(func() -> void: seen["y"] = me.vis.skel.get_bone_global_pose(top).origin.y)
	await frames(3)
	var low: float = seen["y"]
	check(str(me.vis.tag) == "04H" and game.talent.cast_of(1) == "04", "the director keeps his talent")
	game.talent.host_neck(1, true)
	await frames(60)
	var tall: float = (float(seen["y"]) - low) * me.vis.SCALE
	check(me.neck > 0.4 and absf(tall - me.neck) < 0.15, "K stretches the long spring neck as well (%.2f m, eyes %.2f m)" % [tall, me.neck])
	game.talent.host_neck(1, false)
	await frames(60)
	check(me.neck < 0.01, "and lets it down again")
	var clapper: int = me.vis.skel.find_bone("PROP")
	check(me.vis.skel.get_bone_pose_scale(clapper).x < 0.01, "no clapper in the hand while standing")
	game.host_ev("perform", [1, Stars.SHOWN_OFF["04H"]])
	await frames(32)
	check(str(me.vis.current) == "cue" and me.vis.skel.get_bone_pose_scale(clapper).x > 0.9, "he snaps a clapper shut (%s %.2f)" % [me.vis.current, me.vis.skel.get_bone_pose_scale(clapper).x])
	await frames(120)
	check(me.vis.skel.get_bone_pose_scale(clapper).x < 0.01, "and puts it away")

	# ---- ロボット：おなかのランプはそのまま使える。長いフォークは、前に物があると縮む ----
	game.host_ev("stars", [{1: ["02", "09", "M02"]}])
	game.h_select_cast.rpc_id(1, game.PLAYER_CASTS.find("M02"))
	await frames(4)
	me.global_position = Vector3(62.0, 0.05, 16.6)      # 前が開いている所で
	me.velocity = Vector3.ZERO
	me.vis.rotation.y = 0.0
	await frames(20)
	var rig: Node = me.vis.skel.get_node_or_null("ChopperRig")
	check(str(me.vis.tag) == "M02H" and game.talent.cast_of(1) == "M02" and rig != null, "the robot keeps its talent")
	game.talent.host_lamp(1, true)
	await frames(4)
	var lamp: SpotLight3D = me.vis.get_node_or_null("TalentLamp")
	var glass := me.vis.find_child("castM02H_game_glass", true, false) as MeshInstance3D
	check(lamp != null and lamp.visible and glass != null and glass.material_override != null, "the headlight in the belly lights up")
	var ahead: Vector3 = game.talent.lamp_origin(me) + game.talent.lamp_dir(me) * 1.0
	check(game.talent.lamp_light(me.get_world_3d().direct_space_state, ahead) > 0.05, "and counts as light on a face")
	game.talent.host_lamp(1, false)
	await frames(30)
	var open: float = rig._x
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(2, 2, 0.2)
	wall.add_child(shape)
	game.add_child(wall)
	wall.global_transform = Transform3D((me.vis as Node3D).global_basis.orthonormalized(), me.global_position + (me.vis as Node3D).global_basis.z.normalized() * 1.15 + Vector3.UP)
	await frames(40)
	var pressed: float = rig._x
	wall.queue_free()
	await frames(90)
	check(pressed > open + 0.3 and rig._x < pressed - 0.2, "the long fork shrinks before a wall and springs back (%.2f, %.2f, %.2f)" % [open, pressed, rig._x])
	game.h_select_cast.rpc_id(1, 5)
	await frames(4)

	# ---- 見返し ----
	check(game.hooks.records("star"), "the bus is recorded")
	var here := me.global_position
	game.replaying = true
	look.hook_event("star", [1, place.global_position, true])
	await frames(5)
	check(bus.busy() and not look.running(1) and me.global_position.distance_to(here) < 0.05, "in the replay only the bus moves; the body follows the record")
	look._stop_all()
	bus.stop()
	game.replaying = false

	# ---- 途中でやめる ----
	await to_door()
	look.hook_f(me)
	await until(2.0)
	check(not me.vis.visible, "going back: inside")
	look.hook_retake()
	await frames(5)
	check(str(me.vis.tag) == "02" and me.vis.visible and not me.vehicle_riding() and me.collision_layer != 0 and not bus.busy(), "a retake in the middle: out of the bus, in the final look")
	check(place.to_local(me.global_position).z > 1.9, "and not left inside the wall")

	# ---- 戻る（最初から最後まで） ----
	await to_door()
	look.hook_f(me)
	await until(99.0)
	await to_door()
	look.hook_f(me)
	await until(4.0)
	check(bus.door_at(bus.t) > 0.8 and not me.vis.visible, "going back: the door opens and nobody is there")
	await until(99.0)
	await frames(5)
	check(str(me.vis.tag) == "02" and me.vis.visible and not look.starred(1), "the small frog is back")
	print("STAR_LOOK_TEST_FAIL" if failed else "STAR_LOOK_TEST_OK")
	quit(1 if failed else 0)
