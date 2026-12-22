extends SceneTree
# 撮影現場の大きな部品（map_parts.gd）を、本物のプレイヤーで歩く：
#   のぼれる所へのぼれる・くぐれる所をくぐれる・外へ出られない・立ち位置と搬入の場所がふさがっていない
#   godot --headless --path godot --fixed-fps 60 --script res://tests/place_walk_test.gd [-- 現場の番号,…]
const ROUTES := {
	0: [
		["階段から中二階の撮る所へ", [Vector3(-14.2, 0, -12.0 + 0.9), Vector3(-16.1, 0, -11.2), Vector3(-16.1, 2.8, -6.0), Vector3(-13.2, 2.8, -2.6)], 2.7],
		["中二階の下を通りぬける", [Vector3(-10.0, 0, 1.6), Vector3(-14.0, 0, 1.6), Vector3(-14.0, 0, -3.2)], -0.2],
		["搬入口から舞台へ", [Vector3(20.5, 0, 6.4), Vector3(12.0, 0, 6.0), Vector3(0, 0, 0)], -0.2],
	],
	1: [
		["商店街の開いた戸をくぐって裏へ", [Vector3(-1.0, 0, 10.0), Vector3(-1.0, 0, 16.6)], -0.2],
		["西洋の門をくぐって裏へ", [Vector3(-10.5, 0, -2.2), Vector3(-19.0, 0, -2.2)], -0.2],
		["スタジオの入口から中へ", [Vector3(0, 0, 8.4), Vector3(0, 0, -4.0)], -0.2],
		["スタジオのまわりを一周", [Vector3(7.8, 0, 6.4), Vector3(7.8, 0, -12.4), Vector3(-7.4, 0, -12.4), Vector3(-7.4, 0, 6.4)], -0.2],
	],
	2: [
		["土手の斜面をのぼる", [Vector3(-12.0, 0, 1.6), Vector3(-20.2, 2.2, 1.6)], 2.0],
		["土手の北の坂をのぼる", [Vector3(-20.4, 0, -8.0), Vector3(-20.4, 2.2, 6.0)], 2.0],
		["木の基地へのぼる", [Vector3(-13.0, 0, 10.65), Vector3(-7.4, 2.3, 10.65)], 2.1],
		["貨車の中へ入る", [Vector3(10.6, 0, -4.6), Vector3(10.6, 0.35, -8.6)], 0.25],
	],
}
# ここから外へは出られない（向かって歩き続けても、この線を越えない）
const EDGES := {
	0: [[Vector3(0, 0, 8.6), Vector3(0, 0, 16)], [Vector3(-15.0, 0, 9.5), Vector3(-22, 0, 9.5)]],
	1: [[Vector3(0, 0, 16.6), Vector3(0, 0, 24)], [Vector3(-19.5, 0, 0), Vector3(-28, 0, 0)]],
	2: [[Vector3(-20.0, 2.4, 9.0), Vector3(-28, 0, 9.0)], [Vector3(-20.0, 2.4, 15.0), Vector3(-20.0, 0, 26)]],
}
const LIMIT := {0: Vector2(17.1, 12.1), 1: Vector2(22.1, 18.1), 2: Vector2(22.1, 18.1)}
var game: Node
var me: Node
var failed := false


func _initialize() -> void:
	create_timer(240).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PLACE_WALK_CHECK ", label, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func put(at: Vector3) -> void:
	me.global_position = at + Vector3.UP * 0.05
	me.velocity = Vector3.ZERO
	for i in 6:
		await physics_frame


# point へ向かって歩く。着いたら true
func walk(point: Vector3, seconds: float) -> bool:
	Input.action_press("move_forward")
	var ok := false
	for i in int(seconds * 60):
		var d := point - (me.global_position as Vector3)
		d.y = 0
		if d.length() < 0.35:
			ok = true
			break
		me.aim_yaw = atan2(-d.x, -d.z)
		await physics_frame
	Input.action_release("move_forward")
	return ok


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	for i in 30:
		await physics_frame
	me = game.local_player()
	var flow: Node = game.production
	var args := OS.get_cmdline_user_args()
	var sites: Array = [0, 1, 2] if args.is_empty() else Array(args[0].split(",")).map(func(s): return int(s))
	for site: int in sites:
		for i in flow.JOBS.size():
			if int(flow.JOBS[i]["site"]) == site:
				flow.chosen_job = i
				break
		flow._configure_site()
		for i in 10:
			await physics_frame
		for route: Array in ROUTES[site]:
			var points: Array = route[1]
			await put(points[0])
			var ok := true
			for k in range(1, points.size()):
				ok = ok and await walk(points[k], 7.0)
			var y: float = me.global_position.y
			check(ok and y > float(route[2]) and y < 3.4, "現場%d %s（%s）" % [site, route[0], me.global_position.snapped(Vector3.ONE * 0.01)])
		for edge: Array in EDGES[site]:
			await put(edge[0])
			await walk(edge[1], 4.0)
			var p: Vector3 = me.global_position
			check(absf(p.x) < LIMIT[site].x and absf(p.z) < LIMIT[site].y and p.y > -0.3, "現場%d 外へ出られない（%s）" % [site, p.snapped(Vector3.ONE * 0.01)])
		# 立ち位置・搬入の場所・舞台のまん中に、当たり判定が入りこんでいない
		var space := (me as Node3D).get_world_3d().direct_space_state
		var box := BoxShape3D.new()
		box.size = Vector3(1.2, 1.7, 1.2)
		for spot: Vector3 in [Vector3(9.5, 0, 6.5), Vector3(0, 0, -2.5), Vector3(-6.4, 0, 2), Vector3(6.4, 0, 2), Vector3(3.2, 0, -6.4), Vector3(13.0, 0, 6.5)]:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			q.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 1.0)
			q.collision_mask = 1
			var hits := space.intersect_shape(q, 8).filter(func(h): return String(h.collider.name).begins_with("Place_"))
			check(hits.is_empty(), "現場%d 空けておく所 %s %s" % [site, spot, hits.map(func(h): return h.collider.name)])
	print("PLACE_WALK ", "FAILED" if failed else "ALL_OK")
	quit(1 if failed else 0)
