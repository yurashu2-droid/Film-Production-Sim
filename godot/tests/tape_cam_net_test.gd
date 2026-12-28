extends "res://tests/pair_net_base.gd"
# カメラをテープで貼る、の二人通信：参加者が貼る・転がる岩と一緒に回る（両方の画面で同じ）・ゆるむ・貼り直す・
# 持ってはがす・役者の顔に貼る・途中から入った人にも見える。
#   godot --headless --path godot res://tests/tape_cam_net_test.tscn -- --tape-cam-net-test-host   （参加者は -client）
func configure() -> void:
	prefix = "TAPE_CAM_NET"
	port = 24941
	flag = "tape-cam-net-test"
	budget = 100.0


func tape() -> Node:
	return game.hooks.feature("tape_cam")


func rock() -> Node:
	return game.hooks.feature("boulder").rock


func cam(i: int) -> Node:
	return game.camera_switcher.cameras[i]


func view() -> Dictionary:
	var names: Array = []
	var wear: Array = []
	for i in 3:
		names.append(tape().name_of(cam(i)))
		wear.append(int(tape().taped[int(cam(i).pid)][3]) if tape().is_taped(cam(i)) else -1)
	return {"phase": game.production.phase, "names": names, "wear": wear, "bare": tape().bare.size(), "tripod": cam(0).tripod}


# ふつうの層に描かれている部品の数
func shown(film: Node3D) -> int:
	return film.find_children("*", "GeometryInstance3D", true, false).filter(func(m: Node) -> bool: return m.layers == 1).size()


# 貼った相手から見た、レンズの場所と向き。両方の画面で同じになるはず
func from_rock() -> Transform3D:
	return rock().global_transform.orthonormalized().affine_inverse() * cam(0).view_cam.global_transform.orthonormalized()


func host_action(action: String, _arg: Variant, who: int) -> Dictionary:
	var flow: Node = game.production
	match action:
		"setup":
			flow.day = 2
			game.h_accept_job(9)
			await frames(10)
			crew_to(1, flow.HOME_TRUCK + Vector3(-3, 0.1, 0))
			crew_to(who, flow.HOME_TRUCK + Vector3(-3, 0.1, 1.5))
			await wait(0.3)
			game.h_open_order()
			game.h_order_set("boulder", 1)
			game.h_order_confirm()
			await wait(0.2)
			game.h_depart()
			await until(func() -> bool: return flow.phase == 4, 9.0)
		"near":
			rock().restore([Vector3(-4.0, 0.02, 1.0), Quaternion.IDENTITY, false])
			crew_to(who, Vector3(-2.4, 0.05, 2.0))
			crew_to(1, Vector3(-8.0, 0.05, 4.0))
			await wait(0.3)
			cam(0).restore([Vector3(-2.0, 0.05, 2.2), Quaternion.IDENTITY, false])
			await wait(0.2)
			return {"mid": rock().center_global()}
		"roll":
			rock().launch(rock().global_position, Vector3(1.6, 0, 0), Vector3(0, 0, -1.9))
			await wait(1.2)
			return {"x": from_rock(), "turn": rock().global_basis.y.angle_to(Vector3.UP)}
		"loosen":
			tape()._hurt.clear()
			tape()._loosen(int(cam(0).pid), Vector3.ZERO, false)
			crew_to(who, cam(0).global_position + Vector3(0.9, -cam(0).global_position.y + 0.05, 0.9))
			await wait(0.3)
		"beside":
			crew_to(who, cam(0).global_position + Vector3(0.9, -cam(0).global_position.y + 0.05, 0.9))
			await wait(0.3)
		"face":
			var a: Node3D = game.actors[0]
			# 2人は 1.2m で向かい合っているので、斜め前から
			crew_to(who, a.global_position + a.vis.global_basis.z * 1.0 + a.vis.global_basis.x * 1.5)
			cam(0).restore([a.global_position + a.vis.global_basis.z * 1.0 + a.vis.global_basis.x * 2.2, Quaternion.IDENTITY, false])
			await wait(0.3)
			return {"mid": a.chest_pos(), "at": a.global_position + a.vis.global_basis.z * 1.0 + a.vis.global_basis.x * 1.5, "ahead": a.vis.global_basis.z}
		"movie":
			# 参加者の背中に貼って、短い本番 → 試写会。撮った時の参加者は、人形が演じる
			var them: Node3D = game.players[who]
			crew_to(who, Vector3(2.0, 0.05, 1.0))
			await wait(0.4)
			var back: Vector3 = -(them.vis.global_basis.z as Vector3).normalized()
			cam(1).bare = true
			cam(1).set_tripod(false)
			crew_to(1, them.global_position + back * 2.0)
			await wait(0.2)
			cam(1).restore([them.global_position + back * 1.6 + Vector3.UP, Quaternion.IDENTITY, false])
			await frames(3)
			game.h_grab(cam(1).pid)
			await frames(3)
			tape().h_tape(them.global_position + Vector3.UP * 1.05 + back * 1.4, -back, Vector3.FORWARD)
			await wait(0.2)
			var on: String = tape().way(cam(1))
			game.select_program_camera(cam(1).pid)
			game.h_take()
			await until(func() -> bool: return game.state == game.S.TAKE, 6.0)
			return {"way": on, "shown": shown(cam(1))}
		"premiere":
			await wait(1.5)
			game._cut()
			await until(func() -> bool: return game.state == game.S.RESULT, 4.0)
			game.takes[0]["passed"][0] = true
			game.request_deliver(0)
			var films: Node = game.hooks.feature("premiere")
			await until(func() -> bool: return game.state == game.S.REPLAY and films.screening >= 0 and not films._doubles.is_empty(), 6.0)
			await wait(1.0)
			return {"lens": cam(1).view_cam.global_position}
	return {}


# 本物の F の道すじ：自分の目の向きを合わせて、hook_f を呼ぶ。
# 目の高さから見る（画面なしの実行では、視点が後ろ上から見る形になっていて、視線が手前の役者にかかる）
func look(at: Vector3) -> void:
	var me: Node3D = game.local_player()
	me.cam.global_position = me.global_position + Vector3.UP * 1.5
	me.cam.look_at(at, Vector3.UP)


func client_run() -> void:
	var reply: Dictionary = await request("setup")
	check(int(reply["view"]["phase"]) == 4, "the crew arrives at the warehouse with the boulder")
	reply = await request("near")
	var me: Node3D = game.local_player()
	await until(func() -> bool: return rock().global_position.distance_to(Vector3(-4.0, 0.02, 1.0)) < 0.2 and me.global_position.distance_to(Vector3(-2.4, 0.05, 2.0)) < 0.4, WAIT)
	await wait(0.3)
	game.h_grab.rpc_id(1, cam(0).pid)
	check(await until(func() -> bool: return int(me.held) == int(cam(0).pid), WAIT), "the participant holds the camera")
	look(reply["mid"])
	var hud: Dictionary = tape().hook_hud(me, "", "")
	check("岩に埋め込む" in str(hud.get("keys_all", "")), "the participant's key hint offers the rock (%s)" % str(hud))
	check(tape().hook_f(me), "F is taken by the tape")
	check(await until(func() -> bool: return tape().is_taped(cam(0)), WAIT), "the camera is taped on the participant's screen")
	check(tape().name_of(cam(0)) == "大岩" and int(me.held) == 0, "it is taped to the rock and out of the hands")
	reply = await request("roll")
	check(float(reply["turn"]) > 0.4, "the rock rolls")
	var theirs: Transform3D = reply["x"]
	var mine := from_rock()
	check(mine.origin.distance_to(theirs.origin) < 0.02 and mine.basis.z.angle_to(theirs.basis.z) < 0.02, "both screens film from the same place on the rock (%.3f m)" % mine.origin.distance_to(theirs.origin))
	reply = await request("loosen")
	check(await sees(reply["view"], ["names", "wear", "bare"], "the loosened tape is seen on both screens"), "loosened")
	check(int(view()["wear"][0]) == 1, "the picture tilts")
	await wait(0.4)
	tape().h_fix.rpc_id(1, int(cam(0).pid))
	check(await until(func() -> bool: return int(view()["wear"][0]) == 0, WAIT), "the participant presses it back on")
	# 途中から入り直しても、貼ってあるのが見える
	await rejoin()
	check(await until(func() -> bool: return tape().name_of(cam(0)) == "大岩" and not cam(0).tripod, LATE), "a late joiner sees the camera on the rock")
	me = game.local_player()
	# 持ってはがす → 役者の顔に貼る
	reply = await request("beside")
	await until(func() -> bool: return me.global_position.distance_to(cam(0).global_position) < 2.6, WAIT)
	game.h_grab.rpc_id(1, cam(0).pid)
	check(await until(func() -> bool: return int(me.held) == int(cam(0).pid) and not tape().is_taped(cam(0)), WAIT), "grabbing peels it off")
	game.h_release.rpc_id(1)
	check(await until(func() -> bool: return int(view()["bare"]) == 0, WAIT), "putting it down brings the tripod back")
	reply = await request("face")
	# 自分が、斜め前に着いてから（前の場所のままだと、後ろ側をねらってしまう）
	check(await until(func() -> bool: return cam(0).global_position.distance_to(reply["mid"]) < 3.0 and Vector2(me.global_position.x - reply["at"].x, me.global_position.z - reply["at"].z).length() < 0.4, WAIT), "the participant stands in front of the actor (%.2f)" % me.global_position.distance_to(reply["at"]))
	await wait(0.3)
	game.h_grab.rpc_id(1, cam(0).pid)
	await until(func() -> bool: return int(me.held) == int(cam(0).pid), WAIT)
	look(reply["mid"])
	check(tape().hook_f(me), "F tapes it in front of the actor")
	check(await until(func() -> bool: return tape().key(cam(0)) == "face", WAIT), "the face camera is up on the participant's screen (%s, %.2f in front)" % [str(view()), (me.cam.global_position - reply["mid"]).dot(reply["ahead"])])
	reply = await request("none")
	check(await sees(reply["view"], ["names", "wear", "bare"], "both screens agree at the end"), "agree")
	# 試写会：背中のカメラは、撮った時の自分（人形）に付いて行く。客席にいる自分にではない
	reply = await request("movie")
	check(str(reply["way"]) == "back", "the camera is on the participant's back (%s)" % str(reply["way"]))
	# 止まって振り向くと、体は前の向きのまま。自分の背中のカメラとテープが、目の前をふさがない
	me.set_first_person(true)
	await frames(3)
	check(int(reply["shown"]) > 0 and shown(cam(1)) == 0, "only the wearer does not see the camera on their own back (%d, %d)" % [int(reply["shown"]), shown(cam(1))])
	me.set_first_person(false)
	await frames(3)
	check(shown(cam(1)) == int(reply["shown"]), "from behind, the wearer sees it again (%d)" % shown(cam(1)))
	reply = await request("premiere")
	var seat: float = cam(1).view_cam.global_position.distance_to(me.global_position)
	check(await until(func() -> bool: return cam(1).view_cam.global_position.distance_to(reply["lens"]) < 0.3, WAIT), "the premiere films from the same place on both screens (%.2f m)" % cam(1).view_cam.global_position.distance_to(reply["lens"]))
	check(seat > 20.0, "it does not follow the participant in the seats (%.1f m)" % seat)
