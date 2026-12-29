extends "res://tests/parody_base.gd"
# 殺陣（features/fight.gd）を、自分で操作して確かめる。相手は、雇った役者。
#   手ぶらで人を見て左クリック＝なぐるふり ・ 肩ごしなら当たって見え、真横ならすき間が見える ・ 近すぎると本当に当たってのびる ・ 3発目は突き上げて、相手が吹っ飛ぶ
#   なぐられる側：何もしないと平気な顔 ・ S でのけぞる ・ Space で吹っ飛んで、後ろの物をはね飛ばす ・ 早すぎると、当たる前にのけぞった
#   見返しに、同じ動きと音が残る
#   godot --headless --path godot --fixed-fps 60 --script res://tests/fight_test.gd
var fight: Node
var parkour: Node
var a1: CharacterBody3D


func title() -> String:
	return "燃えよ出前"


func label() -> String:
	return "FIGHT"


func targets() -> Array:
	return [1, 2]


func prepare() -> void:
	fight = game.hooks.feature("fight")
	parkour = game.hooks.feature("parkour")
	a1 = game.actors[1]
	var n := 0
	for p: RigidBody3D in game.props.values():
		if not p.absent and not p.immovable and p.kind not in ["mark", "truck", "script"] and p != game.film and p.rider_of == 0 and Vector2(p.global_position.x - C.x, p.global_position.z - C.z).length() < 6.0:
			place(p, C + Vector3(9.0 + 0.7 * float(n % 5), 0.1, -4.0 + 0.7 * float(n / 5)))
			n += 1
	for aid in 2:
		for step in 3:
			set_mark(aid, step, C + Vector3(2.0 * float(aid) - 1.0, 0.05, -1.2))
	game.hooks.feature("stand_ins").h_cast_actor("player", int(me.peer_id), 0)
	place(flow.script_prop, C + Vector3(-0.6, 0.0, -0.2))
	await stand(C + Vector3(-1.0, 0.05, -1.2), C + Vector3(1.0, 0, -1.2))
	await aim_camera(C + Vector3(0, 0, 3.0), C + Vector3(0, 1.1, -1.2), 60.0)
	game.input_locked = false


# 自分を、at に立たせて、look のほうを向ける
func stand(at: Vector3, look: Vector3) -> void:
	me.global_position = at
	me.velocity = Vector3.ZERO
	var d := look - at
	me.rotation.y = 0.0
	me.aim_yaw = atan2(-d.x, -d.z)
	me.aim_pitch = -0.05
	await frames(12)


# 相手から gap 離れて立つ
func face(gap: float) -> void:
	for k in 240:
		if int(a1.st) == int(a1.St.BEAT_HOLD) and not a1.is_flat():
			break
		await physics_frame
	var way := Vector3(1, 0, 0)
	await stand(a1.global_position - way * gap + Vector3.UP * 0.03, a1.global_position)


# なぐる側 by の肩ごし（deg＝二人を結ぶ線からの角度）
func shoulder(by: Vector3, to: Vector3, deg: float, high: float) -> void:
	var way := (to - by) * Vector3(1, 0, 1)
	var at := by.lerp(to, 0.7) - way.normalized().rotated(Vector3.UP, deg_to_rad(deg)) * 2.8
	at.y = C.y
	await aim_camera(at, to + Vector3.UP * high, 50.0)
	await frames(6)


func last(n: int, limit: int = 160) -> Dictionary:
	for k in limit:
		if fight.log.size() > n:
			return fight.log[-1]
		await physics_frame
	return {}


func click() -> Dictionary:
	var n: int = fight.log.size()
	check(game.world_click(), "左クリックが、なぐるふりになる")
	return await last(n)


# なぐられる側：雇った役者が振ったら、当たる瞬間から off 秒ずらして、キーを押す
func answer(key: String, off: float) -> Dictionary:
	for k in 90:
		if fight._threat.is_empty():
			break
		await physics_frame          # 振っている途中のは、見送る
	for k in 400:
		if not fight._threat.is_empty():
			break
		await physics_frame
	var n: int = fight.log.size()
	if fight._threat.is_empty():
		return {}
	var hit: float = fight._threat.hit
	if key != "":
		while fight._clock < hit + off:
			await physics_frame
		Input.action_press(key)
		await frames(3)
		Input.action_release(key)
	return await last(n)


# 向き合うと、自分の視点が肩の横へずれる。ずれた照準の先に小道具があっても、左クリックは、なぐるふりのまま
func aim_past() -> void:
	await frames(50)
	check(fight._shift > 1.0 and absf(me.arm.position.x) > 1.0, "視点が、肩の横へ %.2f m ずれる" % fight._shift)
	var ahead: Vector3 = -me.cam.global_basis.z
	var tall: RigidBody3D = null
	for p: RigidBody3D in game.props.values():
		if not p.absent and not p.immovable and p.kind not in ["mark", "truck", "script", "spot", "camera"] and (tall == null or p.half.y > tall.half.y) and p.half.y < 1.2:
			tall = p
	var was: Vector3 = tall.global_position
	me.aim_pitch = -0.3
	await frames(20)
	ahead = -me.cam.global_basis.z
	var along: float = (me.cam.global_position.y - me.global_position.y - tall.half.y) / maxf(-ahead.y, 0.05)
	place(tall, Vector3(me.cam.global_position.x, me.global_position.y + 0.02, me.cam.global_position.z) + Vector3(ahead.x, 0, ahead.z) * along)
	await frames(3)
	me._find_target()
	check(me.target == tall, "照準の先に、小道具がある（%s・%.1f m）" % [tall.kind, me.global_position.distance_to(tall.global_position)])
	await process_frame
	check(me.target == null and fight._may(me), "それでも、手は空いている扱い（つかむに化けない）")
	place(tall, was)
	me.aim_pitch = -0.05
	await frames(20)


func during(t: int) -> void:
	if t == 1:
		await face(1.6)
		var high: float = a1.head_pos().y - a1.global_position.y
		await shoulder(me.global_position, a1.global_position, 90.0, high)
		check(fight.facing(me) == -2, "目の前の人は、食い逃げ役の役者")
		await aim_past()
		var one := await click()
		check(not one.is_empty() and not one.ok and str(one.why).begins_with("すき間") and str(one.react) == "reel", "真横から：%s" % str(one.get("why", "")))
		await frames(60)
		await face(3.4)
		check(not game.world_click(), "遠すぎる人には、振らない")
		await face(0.75)
		await shoulder(me.global_position, a1.global_position, 25.0, high)
		one = await click()
		check(bool(one.get("touch", false)) and a1.is_flat(), "近すぎると、本当に当たって、のびる")
		await frames(200)
		await face(1.6)
		await shoulder(me.global_position, a1.global_position, 28.0, high)
		one = await click()
		check(bool(one.get("ok", false)), "肩ごしなら、当たって見える（%s）" % str(one.get("why", "")))
		await frames(100)
		# 続けて3発
		var from: Vector3 = a1.global_position
		var n: int = fight.log.size()
		var far := 0.0
		for k in 3:
			for q in 90:
				if parkour.mode == "":
					break
				await physics_frame
			game.world_click()
			await frames(6)
		for k in 150:
			far = maxf(far, Vector2(a1.global_position.x - from.x, a1.global_position.z - from.z).length())
			await physics_frame
		var kinds: Array = fight.log.slice(n).map(func(o: Dictionary) -> String: return str(o.what))
		check(kinds == ["punch", "punch", "upper"], "続けると、3発目は突き上げる %s" % str(kinds))
		check(far > 1.4, "相手は、%.1f m 吹っ飛ぶ" % far)
		return
	# なぐられる側（食い逃げが、なぐる）
	await stand(C + Vector3(-0.8, 0.05, -1.2), C + Vector3(1.0, 0, -1.2))
	for k in 400:
		if int(a1.st) == int(a1.St.BEAT_HOLD):
			break
		await physics_frame
	var head: float = me.vis.head_pos().y - me.global_position.y
	await shoulder(a1.global_position, me.global_position, 30.0, head)
	var got := await answer("", 0.0)
	check(str(got.get("why", "")).contains("平気な顔"), "何もしないと：%s" % str(got.get("why", "なぐられない")))
	got = await answer("move_back", -0.35)
	check(str(got.get("why", "")).contains("当たる前"), "早すぎると：%s" % str(got.get("why", "なぐられない")))
	await frames(40)
	await stand(C + Vector3(-0.8, 0.05, -1.2), C + Vector3(1.0, 0, -1.2))
	got = await answer("move_back", 0.05)
	check(bool(got.get("ok", false)) and str(got.react) == "reel", "S でのけぞる（%s）" % str(got.get("why", "")))
	check(not beats.lit[2], "のけぞっただけでは、吹っ飛ぶ場面は撮れない")
	await frames(60)
	await stand(C + Vector3(-0.8, 0.05, -1.2), C + Vector3(1.0, 0, -1.2))
	var boxes: Array = game.props.values().filter(func(p: Node) -> bool: return not p.absent and str(p.kind).begins_with("scrap") and p.half.y > 0.2 and p.half.y < 0.7 and p.half.x < 0.5 and p.mass < 25.0 and not p.immovable)
	for k in 3:
		place(boxes[k], me.global_position + Vector3(-1.4, 0.05, 0.6 * float(k - 1)))
	await frames(20)
	await shoulder(a1.global_position, me.global_position, 34.0, head)
	var from: Vector3 = me.global_position
	got = await answer("jump", 0.05)
	var far: float = Vector2(me.global_position.x - from.x, me.global_position.z - from.z).length()
	check(bool(got.get("ok", false)) and str(got.react) == "blown", "Space で吹っ飛ぶ（%s）" % str(got.get("why", "")))
	check(far > 1.2 and int(got.get("rammed", 0)) >= 2, "%.1f m 飛んで、後ろの物を %d 個はね飛ばした" % [far, int(got.get("rammed", 0))])


func after(t: int) -> void:
	if t != 2:
		return
	# 見返しに載る合図
	var names: Array = game._rec_events.filter(func(e: Array) -> bool: return str(e[1]) == "parkour" and int(e[2][0]) < 0).map(func(e: Array) -> String: return str(e[2][1]))
	check("reel" in names and "blown" in names and "upper" in names, "雇った役者の動きが、見返しの記録に残る（%d）" % names.size())
	check(game._rec_events.any(func(e: Array) -> bool: return str(e[1]) == "fight_hit"), "当たった音も、残る")
	game.input_locked = true
