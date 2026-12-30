extends "res://tests/parody_base.gd"
# ハリウッドの姿を、撮影の流れの中で：拠点で着替える → 出発 → 撮影所でもその姿のまま → 本番中に、撮影所の楽屋の車で元に戻る → 見返しでも、途中で姿が変わる
#   godot --headless --path godot --fixed-fps 60 --script res://tests/star_look_take_test.gd
var look: Node


func title() -> String:
	return "取調室から屋上へ（刑事ドラマ）"


func label() -> String:
	return "STAR_LOOK_TAKE"


func targets() -> Array:
	return [0]


func tag() -> String:
	return str(me.vis.tag)


func go_in(place: Node3D) -> void:
	me.global_position = place.to_global(Vector3(-1.7, 0.05, 2.9))
	me.velocity = Vector3.ZERO
	me.aim_yaw = place.global_rotation.y
	me.aim_pitch = -0.05
	await frames(12)
	look.hook_f(me)
	await frames(3)


func leave(place: Node3D) -> void:
	for i in 900:
		if not place.get_node("StarBus").busy():
			break
		await physics_frame
	await frames(5)


func accept(job: int) -> void:
	look = game.hooks.feature("star_look")
	game.h_select_cast.rpc_id(1, 5)
	await super.accept(job)
	await go_in(look.buses()[0])
	check(look.running(1), "拠点で、楽屋の車に入った")
	await leave(look.buses()[0])
	check(tag() == "02H", "拠点で着替えた")


func prepare() -> void:
	check(tag() == "02H" and me.is_on_floor() and me.vis.visible, "撮影所に着いても、その姿のまま")


func during(_t: int) -> void:
	var place: Node3D = null
	for b: Node3D in look.buses():
		if b.global_position.distance_to(C) < 40.0:
			place = b
	check(place != null, "撮影所にも、楽屋の車がある")
	var cut_at: float = game.take_t
	await go_in(place)
	check(look.running(1), "本番中に入った")
	await leave(place)
	check(tag() == "02", "元の姿で出てきた")
	await frames(20)
	var cut_t: float = game.take_t
	game._cut()
	await frames(20)
	if not game.replaying:
		game.h_replay(game.takes.size() - 1)
	await frames(6)
	check(game.replaying and tag() == "02H", "見返しの始めは、ハリウッドの姿")
	var hidden := false
	var after := false
	var wrong := false
	for i in int(cut_t * 60.0) + 60:
		await physics_frame
		if not game.replaying:
			break
		hidden = hidden or not me.vis.visible
		if tag() == "02" and me.vis.visible:
			after = true
		wrong = wrong or (after and tag() != "02")
	check(hidden, "見返しでも、中にいる間は見えない")
	check(after and not wrong, "見返しでも、途中で元の姿に変わる（入ったのは %.1f 秒）" % cut_at)
	if game.replaying:
		game.h_stop_replay()
	await frames(10)
	check(tag() == "02" and me.vis.visible and me.vis.scale.is_equal_approx(Vector3.ONE) and not me.vehicle_riding(), "見返しが終わると、いまの姿に戻る")
	game.h_retake()
	await frames(30)
	check(tag() == "02" and look._films.is_empty() and look._runs.is_empty(), "撮り直しでも変わらない")
	print(label(), "_TEST_FAIL" if failed else "_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)
	await create_timer(9.0).timeout
