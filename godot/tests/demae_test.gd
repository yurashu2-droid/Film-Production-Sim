extends "res://tests/parody_base.gd"
# 「燃えよ出前」（production_script.gd の 32番）を、雇った役者2人で、本物の採点で最後まで撮る。殺陣は features/fight.gd
#   にらみ合い → 肩ごしのパンチ（横からでは、すき間が見えて撮れない）→ おかわり2発 → 反撃で物の山へ → 上から一枚 → 空振りで後ろが倒れる → 仲直り → 現金のみ
#   godot --headless --path godot --fixed-fps 60 --script res://tests/demae_test.gd
var fight: Node
var pile: Array = []


func title() -> String:
	return "燃えよ出前"


func label() -> String:
	return "DEMAE"


func targets() -> Array:
	# DEMAE_ONLY=3 のように渡すと、その場面だけを撮る（ほかは撮れた事にして進む。直す時に、並べて流す）
	return [0, 1, 2, 3, 4] if OS.get_environment("DEMAE_ONLY") == "" else [int(OS.get_environment("DEMAE_ONLY"))]


func both_ready() -> void:
	for k in 600:
		if int(game.actors[0].st) == int(game.actors[0].St.BEAT_HOLD) and int(game.actors[1].st) == int(game.actors[1].St.BEAT_HOLD):
			return
		await physics_frame


# なぐる役 by の肩ごしに構える（deg＝二人を結ぶ線からの角度。0 で真後ろ、90 で真横）
func shoulder(by: int, deg: float, back := 1.9, fov := 50.0) -> void:
	var a: Node3D = game.actors[by]
	var b: Node3D = game.actors[1 - by]
	var way: Vector3 = b.global_position - a.global_position
	way.y = 0.0
	way = way.normalized()
	var mid: Vector3 = a.global_position.lerp(b.global_position, 0.7)
	var at := mid - way.rotated(Vector3.UP, deg_to_rad(deg)) * (back + 0.9)
	at.y = C.y
	await aim_camera(at, b.head_pos(), fov)
	await frames(8)


func prepare() -> void:
	fight = game.hooks.feature("fight")
	var n := 0
	for p: RigidBody3D in game.props.values():
		if p.absent or p.immovable or p.kind in ["mark", "truck", "script"] or p == game.film or p.rider_of != 0:
			continue
		if Vector2(p.global_position.x - C.x, p.global_position.z - C.z).length() < 6.0:
			place(p, C + Vector3(9.0 + 0.7 * float(n % 5), 0.1, -4.0 + 0.7 * float(n / 5)))
			n += 1
		if p.half.y > 0.24 and p.half.y < 0.9 and p.half.x < 0.6 and p.half.z < 0.6 and p.kind not in ["spot", "camera", "monitor", "clapper", "cue_card", "rig_wagon"] and str(p.kind).begins_with("scrap"):
			pile.append(p)
	pile.sort_custom(func(p: RigidBody3D, q: RigidBody3D) -> bool: return p.half.y / maxf(p.half.x, p.half.z) > q.half.y / maxf(q.half.x, q.half.z))          # 倒れやすい、細長い物から
	for aid in 2:
		for step in 3:
			set_mark(aid, step, C + Vector3([-0.4, 0.0, -1.0][step] + (2.2 * float(aid) - 1.1), 0.05, -1.2))
	place(of_kind("scrap_serving_hatch"), C + Vector3(-0.4, 0, -3.4))
	await frames(5)
	var away: Vector3 = me.global_position
	me.global_position = C + Vector3(-0.4, 0.05, -2.0)
	await frames(3)
	game.h_cast(of_kind("scrap_serving_hatch").pid, "saloon")
	me.global_position = away
	await frames(3)
	await aim_camera(C + Vector3(-0.4, 0, 3.0), C + Vector3(-0.4, 1.1, -1.2), 60.0)
	for i in 2:
		place(game.spots[i], C + Vector3(-3.4 + 6.8 * float(i), 0.0, 1.6), PI)
	await frames(10)
	for i in 2:
		game._aim_spot(game.spots[i], C + Vector3(0, 1.2, -1.2))
		game.spots[i].level = 3


# 後ろに物を立てる
func stack(center: Vector3, across: Vector3, count: int) -> void:
	for k in count:
		var p: RigidBody3D = pile[k % pile.size()]
		place(p, center + across * (0.62 * (float(k) - float(count - 1) * 0.5)) + Vector3.UP * 0.02, 0.0)
	await frames(25)


func during(t: int) -> void:
	await both_ready()
	var a: Node3D = game.actors[0]
	var b: Node3D = game.actors[1]
	match t:
		0:
			pass                  # 準備した絵のまま、にらみ合う
		1:
			check(absf(a.global_position.distance_to(b.global_position) - 1.6) < 0.25, "二人の間は %.2f m" % a.global_position.distance_to(b.global_position))
			var from: int = fight.log.size()
			await shoulder(0, 90.0, 2.2)
			for k in 400:
				if fight.log.size() >= from + 2:
					break
				await physics_frame
			var last: Dictionary = fight.log[-1] if not fight.log.is_empty() else {}
			check(not beats.lit[1] and str(last.get("why", "")).begins_with("すき間"), "真横からは、撮れない（%s）" % str(last.get("why", "なぐっていない")))
			await shoulder(0, 32.0)
		2:
			await shoulder(1, 40.0, 3.4, 60.0)
			var way: Vector3 = a.global_position - b.global_position
			way.y = 0.0
			way = way.normalized()
			await stack(a.global_position + way * 1.5, way.cross(Vector3.UP), 3)
			for q in 5:
				var from: int = fight.log.size()
				for k in 200:
					if fight.log.size() > from or beats.lit[2]:
						break
					await physics_frame
				if beats.lit[2]:
					break
				await frames(40)
				await stack(a.global_position + way * 1.5, way.cross(Vector3.UP), 3)
		3:
			var way: Vector3 = b.global_position - a.global_position
			way.y = 0.0
			way = way.normalized()
			await stack(b.global_position + way * 1.6, way.cross(Vector3.UP), 4)
			await shoulder(0, 40.0, 3.0, 62.0)
			for k in 700:
				if fight._swings.any(func(s: Dictionary) -> bool: return bool(s.struck)):
					break
				await physics_frame
			for k in 4:
				pile[k].apply_impulse((way * 2.2 + Vector3.UP * 0.4) * pile[k].mass, Vector3.UP * pile[k].half.y)
				await frames(8)
			await frames(50)
		4:
			await aim_camera(a.global_position.lerp(b.global_position, 0.5) + Vector3(0, 0, 1.9), a.global_position.lerp(b.global_position, 0.5) + Vector3(0, 1.15, 0), 50.0)


func after(t: int) -> void:
	var steps: Array = more.steps(t)
	if steps.is_empty():
		return
	for k in 200:
		if more.open() and not more.resting():
			break
		await physics_frame
	var b: Dictionary = steps[0]
	var had: int = more.got.size()
	check(more.open() and more.step == 1, "つづき「%s」が、始まる" % b["name"])
	await both_ready()
	match str(b["rule"]):
		"punch":
			await shoulder(0, 32.0)
		"blown":
			await frames(40)
			await shoulder(0, 38.0)
		"drop":
			await aim_camera(C + Vector3(0.0, 0, 3.0), C + Vector3(0.0, 1.0, -1.2), 66.0)
			var p: RigidBody3D = pile[0]
			var at: Vector3 = game.actors[1].global_position + Vector3(0.0, 3.0, 0.6)
			place(p, at)
	var done := false
	for k in 860:
		if more.got.size() > had:
			done = true
			break
		await physics_frame
	check(done, "つづき「%s」が、撮れる（理由：%s）" % [b["name"], beats._top_reason(t)])
