extends "res://tests/parody_base.gd"
# 場面のつづき（features/scene_more.gd）：場面が撮れても録画を止めず、次の出来事が始まる。空き巣にご用心で、最初から最後まで
#   倒れる → 立て直す ／ 戻って来て、もう一人にも → しゃがんでよける ／ 走り回る → （スタントは、役に入った人がいないので飛ばす）／ 最後の一発
#   bash tools/run_some.sh scene_more_test
var torch: RigidBody3D
var door: RigidBody3D


func title() -> String:
	return "空き巣にご用心"


func label() -> String:
	return "SCENEMORE"


func targets() -> Array:
	return [0, 1, 2, 3]


func prepare() -> void:
	for aid in 2:
		set_mark(aid, 0, C + Vector3(-1.4, 0.05, -1.0 + 0.7 * aid))
		set_mark(aid, 1, C + Vector3(-0.6 + 1.3 * aid, 0.05, -1.0))
		set_mark(aid, 2, C + Vector3(0.6, 0.05, -0.2 + 0.6 * aid))
	await aim_camera(C + Vector3(0, 0.05, 4.4), C + Vector3(-0.4, 0.9, -1.2), 62.0)
	await light(C + Vector3(-0.8, 0, -1.2))
	for p: RigidBody3D in rig.parts:
		if p.kind == "igniter" and torch == null:
			torch = p
	door = of_kind("scrap_hinged_door_wall")
	if door == null:
		for p: RigidBody3D in game.props.values():
			if p.kind == "scrap_hinged_door_wall":
				door = p
				game.host_ev("absent", [p.pid, false])
	place(door, C + Vector3(0.6, 0.05, -2.6))
	var was: Vector3 = me.global_position
	me.global_position = door.global_position + Vector3(0, 0.1, 1.6)          # 役は、そばで見て付ける
	await frames(4)
	game.h_cast(door.pid, "door")
	me.global_position = was
	await frames(20)
	check(flow.role_of(door) == "door" and door.global_basis.y.y > 0.9, "玄関の役の物が、立っている")


func before(t: int) -> void:
	for p: RigidBody3D in game.props.values():
		if p.kind == "sandbag" and p.global_position.distance_to(C) < 6.0:
			place(p, C + Vector3(9.0, 0.1, 3.0 + 0.1 * float(p.pid % 9)))          # 場転：投げた袋を片づける
	if t == 3:
		await aim_camera(C + Vector3(0.6, 0.05, 2.5), C + Vector3(0.6, 0.85, 0.1), 45.0)          # 寄りで締める


func bag(at: Vector3, vel: Vector3) -> void:
	var b: RigidBody3D = game.stage.spawn("sandbag", at, 0.0)
	await frames(1)
	b.launch(at, vel, Vector3.ZERO)


# 役者の手前から、頭に当てる
func smack(a: Node3D) -> void:
	await bag(a.chest_pos() + Vector3(0, 0.1, 1.5), Vector3(0, 0.7, -6.0))


func during(t: int) -> void:
	if t == 1:
		check(not more.open(), "場面が始まった時は、つづきの途中ではない")
	if t in [1, 2]:
		for i in 400:
			if game.actors[0].beat_arrived() and game.actors[1].beat_arrived():
				break
			await physics_frame
	if t == 1:
		await smack(game.actors[0])
	elif t == 2:
		place(torch, game.actors[0].global_position + Vector3(0.45, 0.05, 0.15))
		await frames(20)
		check((game.hooks.feature("pants_fire").burning as Array).is_empty(), "撮れるまでは、お尻に火は付いていない")
		rig.host_flame(torch)


# つづき k が始まるまで待つ
func opened(k: int) -> bool:
	for i in 240:
		if more.step == k and not more.resting():
			return true
		if not more.open():
			return false
		await physics_frame
	return false


# つづきが撮れるまで待つ
func shot(sec: float) -> bool:
	var n: int = more.got.size()
	for i in int(sec * 60.0):
		if more.got.size() > n:
			return true
		await physics_frame
	return false


func after(t: int) -> void:
	var scene: int = beats.scene
	match t:
		0:
			check(await opened(1), "撮れても録画は止まらず、つづきが始まる（玄関が倒れる）")
			await frames(150)
			check(not beats.holding and more.step == 1, "起きるまで、カットされずに回っている")
			check(more.got.is_empty(), "倒れていないうちは、撮れた事にならない")
			door.launch(door.global_position, Vector3.ZERO, Vector3.ZERO)
			door.angular_velocity = Vector3(-3.0, 0, 0)
			for i in 60:
				if door.global_basis.y.y < 0.75:
					break
				door.angular_velocity = Vector3(-3.0, 0, 0)
				await physics_frame
			check(await shot(4.0), "玄関が倒れると、つづきが1つ撮れる（%s）" % beats._top_reason(scene))
			check(await opened(2), "次のつづきへ（立て直す）")
			check(beats.lit[0] and beats.scene == 0, "場面は、もう撮れている。まだ同じ場面")
			await frames(60)
			place(door, C + Vector3(0.6, 0.05, -2.6))
			check(await shot(4.0), "立て直すと、撮れる（%s）" % beats._top_reason(scene))
			for i in 200:
				if beats.holding:
					break
				await physics_frame
			check(beats.holding and beats.next_scene == 1 and not more.open(), "つづきが終わると、カット。次は場面2")
		1:
			check(await opened(1), "振り子：もう一人にも、が始まる")
			await frames(40)
			await smack(game.actors[0])
			check(not await shot(1.2), "Aに当たっても、撮れない（Bの番）")
			await smack(game.actors[1])
			check(await shot(2.0), "Bに当たると、撮れる（%s）" % beats._top_reason(scene))
			check(await opened(2), "次は、しゃがんでよける")
			for i in 200:
				if game.actors[0].beat_arrived() and game.actors[1].beat_arrived():
					break
				await physics_frame
			await frames(30)
			var head: Vector3 = game.actors[0].head_pos()
			await bag(head + Vector3(0, 0.55, 1.6), Vector3(0, 0.9, -7.0))
			check(await shot(2.0), "しゃがんだ頭の上を通ると、撮れる（%s）" % beats._top_reason(scene))
		2:
			var fire: Node = game.hooks.feature("pants_fire")
			check(await opened(1), "火がついて、走り回る、が始まる")
			check(fire.burning.size() == 2 and fire._fx.size() == 2, "役者のお尻に、火が付く（%s）" % str(fire.burning))
			var worst := 0.0
			var ahead := 0
			for i in 60:
				await physics_frame
				for key: Array in fire._fx:
					var vis: Node3D = fire._body(key)
					var off: Vector3 = (fire._fx[key].at as Vector3) - vis.global_position
					worst = maxf(worst, off.length())
					ahead += int(off.dot(vis.global_basis.z) > 0.1)
			check(worst < 1.3 and ahead < 20, "火は、体の後ろに付いて来る（いちばん離れて %.2f m・前に出たのは %d 回）" % [worst, ahead])
			check(await shot(10.0), "走り回る二人を映すと、撮れる（%s）" % beats._top_reason(scene))
			await frames(80)
			check(not more.open(), "スタントは、役に入った人がいないので、言わない")
			for i in 200:
				if beats.holding:
					break
				await physics_frame
			await frames(4)
			check(beats.holding and fire.burning.is_empty() and fire._fx.is_empty(), "カットがかかると、火は消える")
		3:
			check(await opened(1), "最後の場面にも、つづきがある")
			var yaw: float = game.film.cam_yaw
			for i in 240:          # 逃げる役者を、カメラが追ってしまうと、撮れない
				var d: Vector3 = game.film.global_basis.inverse() * (game.actors[0].global_position - game.film.global_position)
				game.film.cam_yaw = atan2(-d.x, -d.z)
				await physics_frame
			check(more.got.size() == 5, "逃げる役者を、カメラが追うと、撮れない（%s）" % beats._top_reason(scene))
			check(game.state == S.TAKE, "全部の場面が撮れていても、つづきの間は、テイクが終わらない")
			game.film.cam_yaw = yaw
			await frames(30)
			game.h_beat(2)          # もう一度
			check(await shot(9.0), "もう一度：元の所へ戻ってから、また逃げる。だれもいない部屋が、撮れる（%s）" % beats._top_reason(scene))
			var sec: float = game.take_t
			for i in 400:
				if game.state != S.TAKE:
					break
				await physics_frame
			check(game.state != S.TAKE, "撮れたら、少し回して、テイクが終わる")
			print("SCENEMORE_SEC 本番 %.1f 秒（最後のつづきは %.1f 秒）" % [game.takes[-1]["dur"], sec])
			check(not false in game.takes[-1]["passed"], "4つの場面が、全部撮れている")
			var fee: Array = more.hook_fee_lines(game.takes.size() - 1)
			check(fee.size() == 1 and int(fee[0][1]) == 30 + 50 + 30 + 50 + 30 + 30, "上乗せ：%s" % str(fee))
