extends "res://tests/demae_test.gd"
# なぐられる役が、等身大パネル（features/fight.gd の _panel）：雇った役者が、届く所まで寄って、本当になぐる。倒れて、撮れる
#   godot --headless --path godot --fixed-fps 60 --script res://tests/fight_panel_test.gd
var panel: RigidBody3D


func label() -> String:
	return "FIGHT_PANEL"


func targets() -> Array:
	return [1]


func both_ready() -> void:
	for k in 600:
		if int(game.actors[0].st) == int(game.actors[0].St.BEAT_HOLD):
			return
		await physics_frame


func prepare() -> void:
	await super.prepare()
	panel = of_kind("standin")
	stand_up()
	var away: Vector3 = me.global_position
	me.global_position = C + Vector3(2.1, 0.05, -1.2)          # 役を決めるには、手が届く所にいる
	await frames(3)
	game.hooks.feature("stand_ins").h_cast_actor("prop", panel.pid, 1)
	await frames(5)
	me.global_position = away
	check(game.actors[1].stand_in == panel, "パネルが、なぐられる役に入った")


func stand_up() -> void:
	place(panel, C + Vector3(1.1, 0.0, -1.2), -PI * 0.5)


func before(t: int) -> void:
	await super.before(t)
	stand_up()


func during(_t: int) -> void:
	await both_ready()
	var a: Node3D = game.actors[0]
	var from: int = fight.log.size()
	await aim_camera(a.global_position + Vector3(-1.9, 0, 1.1), panel.center_global() + Vector3.UP * 0.4, 52.0)
	for k in 700:
		if fight.log.size() > from or beats.lit[1]:
			break
		await physics_frame
	var last: Dictionary = fight.log[-1] if fight.log.size() > from else {}
	for k in 60:
		await physics_frame
	print("FIGHT_PANEL_LOG ", last)
	check(str(last.get("react", "")) == "blown", "パネルに、本当に当たった")
	check(panel.global_basis.y.y < 0.5, "パネルが、倒れた（立ち具合 %.2f）" % panel.global_basis.y.y)
	check(fight._name(-2) != "", "名前がある（%s）" % fight._name(-2))


func after(_t: int) -> void:
	pass
