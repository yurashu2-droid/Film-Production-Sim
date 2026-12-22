extends SceneTree
# 事務所の正面の壁の切り欠きと、2階へ上がれる事を確かめる（scripts/features/office_facade.gd）。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/office_facade_test.gd
# 自分の視点のカメラと体のあいだに壁が挟まるときだけ、自分の視点から消える。撮影カメラには、いつでも映る。
var game: Node
var failed := false


func _initialize() -> void:
	create_timer(120).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("OFFICE_FACADE_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


# その場所に立って、カメラが体の南（事務所の外の側）に来る向きにする
func stand(me: Node3D, at: Vector3, camera_south: bool) -> void:
	me.global_position = at
	for yaw: float in [0.0, PI]:
		me.aim_yaw = yaw
		me.aim_pitch = -0.25
		await frames(8)
		if (me.cam.global_position.z > me.global_position.z) == camera_south:
			return


# カメラが、事務所の屋根・横の壁・裏の壁の外にあるか（正面の外は、切り欠きがあるのでよい）
func outside(c: Vector3) -> bool:
	if c.z > 4.0:
		return false
	var side := absf(c.x - 72.0)
	var roof := 5.0 + (7.0 - side) * 0.17 + 0.35 if c.z < -0.3 else 6.9 + (2.1 - absf(c.z - 1.9)) * 0.45
	return side > 6.95 or c.z < -7.95 or c.y > roof


var out_frames := 0          # カメラが外にあったコマ数
var out_at := Vector3.ZERO


# point のほうへ歩く。平らな向きで 0.4 m まで近づいたら true
# turn：1コマに向きを変える割合（1＝すぐ。小さいと、人が操作するように曲がりながら歩く）
func walk(me: Node3D, point: Vector3, seconds: float, turn := 1.0) -> bool:
	Input.action_press("move_forward")
	var ok := false
	for i in int(seconds * 60):
		var d := point - me.global_position
		d.y = 0.0
		if d.length() < 0.4:
			ok = true
			break
		me.aim_yaw = lerp_angle(me.aim_yaw, atan2(-d.x, -d.z), turn)
		await physics_frame
		if outside(me.cam.global_position):
			out_frames += 1
			out_at = me.cam.global_position
	Input.action_release("move_forward")
	return ok


# 2階：階段を歩いて上がり、客席の後ろを西の端まで行って、同じ道で下りられる。カメラは屋根・壁の中にとどまる
func loft(me: Node3D) -> void:
	game.input_locked = false
	me.global_position = Vector3(76.4, 0.1, -5.6)
	me.aim_pitch = -0.2
	await frames(10)
	var up := [Vector3(78.33, 0, -5.4), Vector3(78.33, 0, 0.5), Vector3(77.6, 0, 2.3), Vector3(72.0, 0, 2.2), Vector3(66.6, 0, 2.2)]
	for turn: float in [1.0, 0.085]:
		me.global_position = Vector3(76.4, 0.1, -5.6)
		await frames(10)
		out_frames = 0
		for p: Vector3 in up:
			var ok: bool = await walk(me, p, 6.0, turn)
			check(ok, "2階へ：(%.1f, %.1f) へ歩ける（今 %.1v）" % [p.x, p.z, me.global_position])
		check(absf(me.global_position.y - 3.2) < 0.25, "2階の床（高さ 3.2）に立っている（%.2f）" % me.global_position.y)
		check(out_frames <= 3, "上がる間、カメラは屋根と壁の中にいる（外に出た %d コマ %.1v）" % [out_frames, out_at])
	for yaw: float in [0.0, PI * 0.5, PI, PI * 1.5]:
		me.aim_yaw = yaw
		await frames(10)
		check(not outside(me.cam.global_position), "2階で見回しても、カメラは屋根・横・裏へ抜けない（%.1v）" % me.cam.global_position)
	for p: Vector3 in [Vector3(77.6, 0, 2.2), Vector3(78.33, 0, 0.5), Vector3(78.33, 0, -5.2)]:
		check(await walk(me, p, 6.0), "下りる：(%.1f, %.1f) へ歩ける（今 %.1v）" % [p.x, p.z, me.global_position])
	check(out_frames <= 3, "下りる間も、カメラは中にいる（外に出た %d コマ %.1v）" % [out_frames, out_at])
	check(me.global_position.y < 0.3, "1階の床に戻った（%.2f）" % me.global_position.y)
	# 窓ぎわで外へ歩いても、正面の壁を抜けて落ちない
	me.global_position = Vector3(68.7, 3.3, 2.6)
	await walk(me, Vector3(68.7, 0, 9.0), 2.0)
	check(me.global_position.y > 2.9 and me.global_position.z < 4.0, "2階の開いた窓から落ちない（%.1v）" % me.global_position)
	game.input_locked = true


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.input_locked = true
	while not game.startup_complete:
		await process_frame
	await frames(10)
	var facade: Node = game.hooks.feature("office_facade")
	var Office := preload("res://scripts/production_office.gd")
	check(facade != null and game.find_child("OfficeFacade", true, false) != null, "正面の壁と、切り欠きの仕組みがある")
	var me: Node3D = game.local_player()
	# 通りから見る：消えない
	await stand(me, Vector3(72, 0.1, 14), true)
	check(not facade.hidden and (me.cam.cull_mask & Office.FACADE_LAYER) != 0, "通りから見ると、正面の壁が見える")
	# 入口から入ってすぐ（カメラは外）：自分が隠れるので消える
	await stand(me, Vector3(72, 0.1, 2.5), true)
	print("OFFICE_FACADE_MEASURE 入口：体 z=%.1f カメラ z=%.1f y=%.1f" % [me.global_position.z, me.cam.global_position.z, me.cam.global_position.y])
	check(facade.hidden and (me.cam.cull_mask & Office.FACADE_LAYER) == 0, "入口から入ってすぐは、カメラと体のあいだの壁が消える")
	# 奥で、正面のほうを向く（カメラは奥の側）：壁の内側が見える
	await stand(me, Vector3(72, 0.1, -5.5), false)
	check(not facade.hidden and (me.cam.cull_mask & Office.FACADE_LAYER) != 0, "奥から正面を向くと、正面の壁の内側が見える")
	# 撮影カメラには、いつでも映る
	check((game.film.view_cam.cull_mask & Office.FACADE_LAYER) != 0, "撮影カメラには、正面の壁がいつでも映る")
	await loft(me)
	print("OFFICE_FACADE_TEST_FAIL" if failed else "OFFICE_FACADE_TEST_OK")
	root.get_node("Sfx").silence_all()
	await frames(8)
	quit(1 if failed else 0)
