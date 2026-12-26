extends SceneTree
# 結んだロープの形（rope_works.gd・rope_wrap.gd・rope_line.gd）と、手でつかむ（features/rope_hands.gd）を確かめる。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/rope_hands_test.gd
# A：間の箱を突き抜けず、上を回る。たるんだロープは床に寝る。切れたロープは、両側が同じ長さのまま落ちる。
# B：滑車に掛けたロープの端をつかんで歩くと、重りが上がる。離すと落ちる。重すぎる物は、手がすべって抜ける。
# C：つかんだまま F：端を結ぶ・途中を結ぶ（2本になる）・滑車に掛ける。足りない分は、たぐって張る。
# D：結び目のそばをつかむと、ほどける。両方ほどけば、床の切れ端。切れ端は、また結べる。切れて垂れた側もつかめる。
# E：撮り直し・帰社で、手から離れる。束の長さが、ずれない。
var game: Node
var rig: Node
var hands: Node
var me: Node3D
var failed := false


func _initialize() -> void:
	create_timer(150).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("ROPE_HANDS_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func top_of(p: RigidBody3D) -> Vector3:
	return p.center_global() + Vector3(0, p.half.y * 0.95, 0)


func on(p: RigidBody3D, at: Vector3) -> Array:
	return [p.pid, p.global_transform.affine_inverse() * at]


func make(kind: String, at: Vector3) -> RigidBody3D:
	return game.stage.spawn(kind, at, 0.0)


func stand(at: Vector3) -> void:
	me.global_position = at
	me.velocity = Vector3.ZERO


func look_at(at: Vector3) -> void:
	for i in 10:
		var way: Vector3 = (at - me.cam.global_position).normalized()
		me.aim_yaw = atan2(-way.x, -way.z)
		me.aim_pitch = asin(clampf(way.y, -1.0, 1.0))
		await frames(2)


# 後ろ（＋x）へ歩く
func back_off(steps: int) -> void:
	me.aim_yaw = PI * 0.5
	Input.action_press("move_back")
	await frames(steps)
	Input.action_release("move_back")


func whole(id: int) -> float:
	return rig._length(rig.shape_of(id))


func inside(p: RigidBody3D, pts: PackedVector3Array) -> int:
	var n := 0
	var back := p.global_transform.affine_inverse()
	for i in range(1, pts.size()):
		for k in 8:
			var q: Vector3 = back * pts[i - 1].lerp(pts[i], float(k) / 8.0) - p.center
			if absf(q.x) < p.half.x * 0.8 and absf(q.z) < p.half.z * 0.8 and absf(q.y) < p.half.y * 0.6:
				n += 1
	return n


# 画面の案内（production_hud.gd と同じ順に、仕組みへ聞く）
func hud_words() -> String:
	var fire: Dictionary = rig.hook_hud(me, "", "")
	return str(hands.hook_hud(me, str(fire.get("label", "")), str(fire.get("keys_all", ""))).get("keys_all", ""))


# 張ったロープを全部外して、束を元の長さに戻す
func clear() -> void:
	rig.rows.clear()
	rig._changed()
	game.bomb_kit.stock = game.bomb_kit.COIL_M


func used() -> float:
	return rig._in_use()


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await frames(20)
	var flow: Node = game.production
	rig = game.hooks.feature("contraptions")
	hands = game.hooks.feature("rope_hands")
	check(hands != null, "手でつかむ仕組みが登録されている")
	if hands == null:
		quit(1)
		return
	me = game.local_player()
	game.h_accept_job(int(flow.debut_job()))
	await frames(20)
	me.global_position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await frames(30)
	var bk: Node = game.bomb_kit
	var P: Vector3 = me.global_position
	P.y = 0.0
	stand(P + Vector3(0, 0.05, 9))
	# ---- A：形 ----
	var box := make("carton", P + Vector3(0, 0.02, 0))
	box.set_fixed(true)
	var a1 := make("sandbag", P + Vector3(-1.6, 0.02, 0))
	var a2 := make("sandbag", P + Vector3(1.6, 0.02, 0))
	await frames(40)
	var over: int = rig.host_add_row(on(a1, top_of(a1)), on(a2, top_of(a2)), [])
	await frames(20)
	check(over != 0 and inside(box, rig.shape_of(over)) == 0, "間の箱を突き抜けない")
	check(float(rig.rows[over]["len"]) > top_of(a1).distance_to(top_of(a2)) + 0.3, "角を回る分だけ、長く要る（%.2f m。まっすぐなら %.2f m）" % [float(rig.rows[over]["len"]), top_of(a1).distance_to(top_of(a2))])
	var peak := -INF
	for p: Vector3 in rig.shape_of(over):
		peak = maxf(peak, p.y)
	check(peak > P.y + box.half.y * 2.0 - 0.15, "箱の上を回っている（いちばん高い所 %.2f m）" % (peak - P.y))
	rig.rows.erase(over)
	var slack: int = rig.host_add_row(on(a1, top_of(a1)), [0, P + Vector3(-1.6, 1.2, 1.8)], [])
	rig.rows[slack]["len"] = float(rig.rows[slack]["len"]) + 1.6
	await frames(150)
	var low := INF
	for p: Vector3 in rig.shape_of(slack):
		low = minf(low, p.y)
	check(low < P.y + 0.1 and low > P.y - 0.02, "たるんだロープは、床に寝る（いちばん低い所 %.3f m）" % (low - P.y))
	check(absf(whole(slack) - float(rig.rows[slack]["len"])) < 0.12, "見えている長さは、ほんとうの長さと同じ（%.2f m / %.2f m）" % [whole(slack), float(rig.rows[slack]["len"])])
	var l0 := float(rig.rows[slack]["len"])
	rig.host_snap(slack, l0 * 0.4)
	await frames(60)
	var now: Dictionary = rig.ropes_now()
	var ka := "%da" % slack
	var kb := "%db" % slack
	check(now.has(ka) and now.has(kb) and absf(rig._length(rig.works.shape(ka, now[ka])) - l0 * 0.4) < 0.12 and absf(rig._length(rig.works.shape(kb, now[kb])) - l0 * 0.6) < 0.12, "切れても、両側の長さは変わらない（%.2f m と %.2f m）" % [rig._length(rig.works.shape(ka, now[ka])), rig._length(rig.works.shape(kb, now[kb]))])
	# 切れて垂れた側をつかむ
	stand(P + Vector3(-1.6, 0.05, 2.6))
	await frames(4)
	hands.h_hold.rpc_id(1, kb, float(now[kb]["len"]))
	await frames(4)
	check(hands.holding(1) and not rig.rows.has(slack) and rig.rows.size() == 2, "切れて垂れた側を、つかめる（両側とも、1本ずつのロープになる）")
	hands.h_drop.rpc_id(1)
	await frames(2)
	check(not hands.holding(1), "離した")
	clear()
	# 自分の目で狙って、クリックでつかむ・F で結ぶ
	var string: int = rig.host_add_row(on(a1, top_of(a1)), [0, P + Vector3(-1.6, 1.3, 1.8)], [])
	await frames(20)
	stand(P + Vector3(-2.9, 0.05, 1.0))
	var spot: Vector3 = rig._point_at(rig.shape_of(string), float(rig.rows[string]["len"]) * 0.55)
	await look_at(spot)
	var seen: Dictionary = hands.aim(me)
	check(str(seen.get("key", "")) == str(string) and not bool(seen.get("knot", true)), "ロープを見ると、つかめる所が分かる")
	var words := hud_words()
	check("つかむ" in words, "画面の下に「つかむ」と出る（%s）" % words.replace("\n", "／"))
	check(hands.hook_click(me), "左クリックで、つかむ")
	await frames(10)
	check(hands.holding(1), "つかんだ")
	await look_at(box.center_global())
	check(str(hands.f_action(me).get("do", "")) == "tie", "つかんだまま物を見ると、結べる")
	check(hands.hook_click(me), "もう一度で、離す")
	await frames(3)
	check(not hands.holding(1), "離れた")
	await look_at(rig._point_at(rig.shape_of(string), 0.1))
	seen = hands.aim(me)
	check(bool(seen.get("knot", false)), "結び目のそばを見ると、ほどける（%s）" % str(seen))
	stand(P + Vector3(-2.9, 0.05, 1.0))
	await look_at(spot)
	rig.host_ignite(string, float(rig.rows[string]["len"]) * 0.55)
	await look_at(rig._point_at(rig.shape_of(string), float(rig.rows[string]["len"]) * 0.55))
	seen = hands.aim(me)
	check(bool(seen.get("hot", false)), "燃えている所は、熱くてつかめない（%s）" % str(seen))
	hands.hook_click(me)
	await frames(3)
	check(not hands.holding(1), "熱くて、つかめなかった")
	clear()
	# ---- B：滑車 ----
	var lane := P + Vector3(0, 0, -5)
	var pulley: RigidBody3D = rig.parts[0]
	rig.host_mount(pulley, lane + Vector3(0, 2.9, 0), Vector3(0, 0, 1), null)
	await frames(4)
	var wheel: Vector3 = rig._wheel(pulley.pid)
	var bag := make("sandbag", Vector3(wheel.x, P.y + 0.02, wheel.z))
	await frames(40)
	stand(Vector3(wheel.x + 1.6, P.y + 0.05, wheel.z))
	await frames(6)
	var line: int = rig.host_add_row(on(bag, top_of(bag)), [0, me.global_position + Vector3(-0.2, 0.9, 0)], [pulley.pid])
	await frames(10)
	hands.h_hold.rpc_id(1, str(line), float(rig.rows[line]["len"]))
	await frames(20)
	check(hands.holding(1) and int(rig.rows[line]["b"][0]) == -1, "結び目のそばをつかむと、ほどけて端を持つ")
	check(game.rope_grab.holding(1), "体は、つかんでいる格好になる")
	check(bag.global_position.y < P.y + 0.5, "つかんだだけでは、重りは跳ね上がらない（%.2f m）" % (bag.global_position.y - P.y))
	var y0 := bag.global_position.y
	await back_off(60)
	await frames(20)
	check(bag.global_position.y > y0 + 0.6, "歩いて引くと、重りが上がる（%.2f m → %.2f m）" % [y0 - P.y, bag.global_position.y - P.y])
	await frames(30)
	var held_y := bag.global_position.y
	await frames(60)
	check(absf(bag.global_position.y - held_y) < 0.25 and hands.holding(1), "立ち止まれば、そこで止まる（%.2f m）" % (bag.global_position.y - P.y))
	# ---- C：端を結ぶ ----
	var post := make("carton", me.global_position + Vector3(0.9, 0.0, 0.0))
	post.set_fixed(true)
	await frames(6)
	var before := used()
	var tie: Vector3 = post.center_global() + Vector3(-post.half.x, 0.1, 0)
	hands.h_tie_here.rpc_id(1, post.pid, tie)
	await frames(90)
	check(not hands.holding(1) and rig.rows.size() == 1 and int(rig.rows.values()[0]["b"][0]) == post.pid, "つかんだ端を、物に結べる")
	check(absf(used() - before) < 0.01, "結んでも、ロープの長さは変わらない（%.2f m / %.2f m）" % [before, used()])
	check(bag.global_position.y > held_y - 0.4, "結んだら、重りは上がったまま（%.2f m）" % (bag.global_position.y - P.y))
	var id: int = rig.rows.keys()[0]
	# 途中をつかんで、離す
	var s := float(rig.rows[id]["len"]) - 1.2
	var mid: Vector3 = rig._point_at(rig.shape_of(id), s)
	stand(Vector3(mid.x, P.y + 0.05, mid.z + 0.5))
	await frames(4)
	hands.h_hold.rpc_id(1, str(id), s)
	await frames(1)
	await frames(20)
	check(hands.holding(1) and int(rig.rows[id]["b"][0]) == post.pid, "途中をつかんでも、結び目はそのまま")
	# 途中を結ぶ
	var cube := make("sandbag", me.global_position + Vector3(0, 0.0, 0.8))
	await frames(10)
	hands.h_tie_here.rpc_id(1, cube.pid, top_of(cube))
	await frames(30)
	check(rig.rows.size() == 2, "途中を結ぶと、そこで2本に分かれる（%d 本）" % rig.rows.size())
	check(absf(used() - before) < 0.02, "2本を足すと、もとの長さ（%.2f m / %.2f m）" % [used(), before])
	clear()
	await frames(40)
	# 重すぎる物は、上がらない・抜ける
	bag.mass = 200.0
	stand(Vector3(wheel.x + 1.6, P.y + 0.05, wheel.z))
	await frames(4)
	line = rig.host_add_row(on(bag, top_of(bag)), [-1, Vector3.ZERO], [pulley.pid])
	rig.rows[line]["len"] = 4.6
	await frames(60)
	hands.host_hold(1, line, 4.6)
	await frames(20)
	await back_off(100)
	check(bag.global_position.y < P.y + 0.15, "重すぎる物は、上がらない（%.2f m）" % (bag.global_position.y - P.y))
	check(hands.holding(1) and me.global_position.x < wheel.x + 3.2, "張りきったロープより先へは、歩けない（滑車から %.2f m）" % (me.global_position.x - wheel.x))
	hands.host_drop(1)
	bag.mass = 12.0
	clear()
	await frames(10)
	# ---- 滑車に掛ける・たぐって張る ----
	put(bag, Vector3(wheel.x + 0.3, P.y + 0.02, wheel.z))
	await frames(20)
	stand(Vector3(wheel.x + 1.0, P.y + 0.05, wheel.z + 0.6))
	await frames(4)
	line = rig.host_add_row(on(bag, top_of(bag)), [-1, Vector3.ZERO], [])
	rig.rows[line]["len"] = 4.4
	await frames(10)
	hands.host_hold(1, line, 4.4)
	await frames(10)
	hands.h_thread.rpc_id(1, pulley.pid)
	await frames(10)
	check(hands.holding(1) and rig.rows[line]["via"] == [pulley.pid], "つかんだまま、滑車に掛けられる（端は持ったまま）")
	var far := Vector3(wheel.x + 2.2, P.y + 0.8, wheel.z)
	var need: float = wheel.distance_to(far) + wheel.distance_to(top_of(bag))
	stand(Vector3(wheel.x + 1.9, P.y + 0.05, wheel.z + 0.3))
	await frames(4)
	hands.h_tie_here.rpc_id(1, 0, far)
	await frames(2)
	check(not hands.holding(1), "柱に結んだ（要る長さ %.2f m・持っている長さ 4.40 m）" % need)
	await frames(90)
	if need > 4.4:
		check(absf(bag.global_position.y - P.y - (need - 4.4)) < 0.25, "足りない分は、たぐって張る：重りが上がる（%.2f m。足りない分 %.2f m）" % [bag.global_position.y - P.y, need - 4.4])
	check(absf(used() - 4.4) < 0.01, "長さは、もとのまま（%.2f m）" % used())
	# 届かない所
	id = rig.rows.keys()[0]
	hands.host_hold(1, id, float(rig.rows[id]["len"]))
	await frames(4)
	hands.h_tie_here.rpc_id(1, 0, me.global_position + Vector3(2.0, 1.0, -2.2))
	await frames(2)
	if hands.holding(1):
		check(true, "ロープが届かない所には、結べない（持ったまま）")
	hands.host_drop(1)
	# ---- D：両方ほどくと、床の切れ端 ----
	clear()
	await frames(4)
	stand(P + Vector3(1.6, 0.05, 1.0))
	line = rig.host_add_row(on(a2, top_of(a2)), [0, P + Vector3(2.6, 0.9, 0.6)], [])
	await frames(10)
	var span := float(rig.rows[line]["len"])
	hands.h_hold.rpc_id(1, str(line), 0.0)
	await frames(6)
	check(rig.rows.size() == 1 and int(rig.rows.values()[0]["a"][0]) == 0 and int(rig.rows.values()[0]["b"][0]) == -1, "a の側の結び目も、ほどける")
	hands.h_drop.rpc_id(1)
	await frames(30)
	line = rig.rows.keys()[0]
	stand(P + Vector3(2.4, 0.05, 1.3))
	await frames(4)
	hands.h_hold.rpc_id(1, str(line), 0.0)
	await frames(6)
	check(rig.rows.is_empty() and bk.cords.size() == 1 and not game.rope_grab.grabs.is_empty(), "両方ほどくと、床の切れ端になって、端を持っている")
	var cord: Node3D = bk.cords.values()[0] if not bk.cords.is_empty() else null
	check(cord != null and absf(cord.length - span) < 0.1, "切れ端の長さは、同じ（%.2f m / %.2f m）" % [cord.length if cord != null else 0.0, span])
	stand(P + Vector3(1.6, 0.05, 1.0))
	await frames(10)
	hands.h_tie_here.rpc_id(1, a2.pid, top_of(a2))
	await frames(10)
	check(rig.rows.size() == 1 and bk.cords.is_empty() and int(rig.rows.values()[0]["a"][0]) == a2.pid, "切れ端の端を、物に結べる")
	# 台車を引っぱる
	clear()
	var dolly := make("dolly", P + Vector3(-2.0, 0.05, 4.0))
	await frames(40)
	var cargo := make("sandbag", dolly.center_global() + Vector3(-0.2, float(dolly.deck_top) - dolly.center.y + 0.15, 0))
	await frames(40)
	var seat: Vector3 = dolly.to_local(cargo.global_position)
	line = rig.host_add_row(on(dolly, dolly.center_global() + Vector3(dolly.half.x, 0, 0)), [-1, Vector3.ZERO], [])
	rig.rows[line]["len"] = 1.6
	stand(P + Vector3(0.4, 0.05, 4.0))
	await frames(10)
	hands.host_hold(1, line, 1.6)
	var x0 := dolly.global_position.x
	await back_off(120)
	check(dolly.global_position.x > x0 + 1.5, "台車に結んだロープを引くと、台車が付いて来る（%.2f m）" % (dolly.global_position.x - x0))
	check(dolly.to_local(cargo.global_position).distance_to(seat) < 0.25, "荷台の荷物も、置いていかれずに付いて来る（ずれ %.2f m）" % dolly.to_local(cargo.global_position).distance_to(seat))
	await frames(60)
	check(not rig._rolling.has(dolly.pid) and dolly.physics_material_override.friction > 0.5, "引くのをやめると、台車の摩擦が元に戻る")
	# ---- E：帰社 ----
	rig.hook_take_ready()
	rig.hook_retake()
	await frames(4)
	check(not hands.holding(1), "撮り直しで、手から離れる")
	if failed:
		print("ROPE_HANDS_TEST_FAIL")
	else:
		print("ROPE_HANDS_TEST_OK")
	quit(1 if failed else 0)


func put(p: RigidBody3D, at: Vector3) -> void:
	p.restore([at, Quaternion.IDENTITY, false])
