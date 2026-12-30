extends RefCounted
# 接着剤で組んだ物を、組んだ形のまま荷台へ積む（main.gd の host_load は、物ひとつぶんの置き場所しか探さない）。
# 1つだけ動かすと、残りに引っぱられて荷台から落ちるので、くっついた全部をひとかたまりとして置き場所を探し、いっしょに移す。
# 組んだ物の上には積まない・ほかの荷物の上にも載せない（床の空いた所だけ）。入らなければ false（形はそのまま）

const EDGE := 0.03           # 荷台の壁・ほかの荷物との間（m）
const STEP := 0.12           # 置き場所を探す細かさ（m）
const LIFT := 0.1            # 壁に当たるとき、上げてみる刻み（m）


# いっしょに動く物（荷台そのものに留めてあるときは、もう積んであるのと同じなので、ひとりぶんとして扱う）
static func members(game: Node, prop: RigidBody3D, carrier: RigidBody3D) -> Array:
	if game.adhesive == null or game.production == null:
		return [prop]
	var group: Array = game.production._group(prop)
	return [prop] if carrier in group else group


# まとまりを囲む箱。turn（荷台から見た向きの変化）をかけたときの、荷台のローカル座標
static func _box(game: Node, group: Array, to_deck: Transform3D) -> AABB:
	var box := AABB()
	for i in group.size():
		var one: AABB = (to_deck * (group[i] as Node3D).global_transform) * (game.body_bounds(group[i]) as AABB)
		box = one if i == 0 else box.merge(one)
	return box


static func load_group(game: Node, prop: RigidBody3D, group: Array, carrier: RigidBody3D) -> bool:
	var to_deck: Transform3D = carrier.global_transform.affine_inverse()
	var pivot: Vector3 = _box(game, group, to_deck).get_center()
	# 荷台のふちに、いちばんそろう向き（回さないで済むなら回さない）
	var best := 0.0
	var least := INF
	for step in range(-9, 10):
		var turn := deg_to_rad(step * 5.0)
		var size: Vector3 = _box(game, group, _turned(to_deck, pivot, turn)).size
		var area := size.x * size.z + absf(turn) * 0.002
		if area < least:
			least = area
			best = turn
	var others: Array[AABB] = []
	for r: RigidBody3D in game.props.values():
		if r.rider_of == carrier.pid and not r.absent and r not in group:
			others.append((to_deck * r.global_transform) * (game.body_bounds(r) as AABB))
	for turn: float in [best, best + PI * 0.5]:
		var turned := _turned(to_deck, pivot, turn)
		var box := _box(game, group, turned)
		var spot: Variant = _find(game, group, carrier, turned, box, others)
		if spot != null:
			_put(game, prop, group, carrier, spot as Transform3D)
			return true
	return false


static func _turned(to_deck: Transform3D, pivot: Vector3, turn: float) -> Transform3D:
	var spin := Basis(Vector3.UP, turn)
	return Transform3D(spin, pivot - spin * pivot) * to_deck


# 床の空いた所を、いまの位置に近い順に試す。返すのは「世界 → 荷台のローカル（置いた後）」の動かし方
static func _find(game: Node, group: Array, carrier: RigidBody3D, turned: Transform3D, box: AABB, others: Array[AABB]) -> Variant:
	var half: Vector3 = box.size * 0.5
	var mid: Vector3 = box.get_center()
	var room := Vector2(maxf(carrier.deck_half.x - half.x - EDGE, 0.0), maxf(carrier.deck_half.y - half.z - EDGE, 0.0))
	var spots: Array[Vector2] = []
	for i in ceili(room.x * 2.0 / STEP) + 1:
		for k in ceili(room.y * 2.0 / STEP) + 1:
			spots.append(carrier.deck_c + Vector2(minf(-room.x + i * STEP, room.x), minf(-room.y + k * STEP, room.y)))
	var here := Vector2(mid.x, mid.z)
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(here) < b.distance_squared_to(here))
	var rids: Array[RID] = []
	for one: RigidBody3D in group:
		rids.append(one.get_rid())
	for spot: Vector2 in spots:
		var taken := false
		for other: AABB in others:
			var c: Vector3 = other.get_center()
			if absf(c.x - spot.x) < other.size.x * 0.5 + half.x + 0.02 and absf(c.z - spot.y) < other.size.z * 0.5 + half.z + 0.02:
				taken = true
				break
		if taken:
			continue
		var up := 0.0
		while up < game.LOAD_HIGH:
			var shift := Vector3(spot.x - mid.x, carrier.deck_top + 0.03 + up - box.position.y, spot.y - mid.z)
			var to := Transform3D(Basis.IDENTITY, shift) * turned
			if _clear(game, group, rids, carrier.global_transform * to):
				return to
			up += LIFT
	return null


static func _clear(game: Node, group: Array, rids: Array[RID], move: Transform3D) -> bool:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for one: RigidBody3D in group:
		for shape: CollisionShape3D in one.find_children("*", "CollisionShape3D", true, false):
			if shape.disabled or shape.shape == null:
				continue
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = shape.shape
			query.transform = move * shape.global_transform
			query.collision_mask = one.collision_mask
			query.exclude = rids
			if not space.intersect_shape(query, 1).is_empty():
				return false
	return true


static func _put(game: Node, prop: RigidBody3D, group: Array, carrier: RigidBody3D, to: Transform3D) -> void:
	var who: int = prop.holder
	var spots: Array[Transform3D] = []
	for one: RigidBody3D in group:
		spots.append(to * one.global_transform)
	for i in group.size():
		var one: RigidBody3D = group[i]
		if one != prop and one.holder != 0:
			game.host_release(one)
		var world: Transform3D = carrier.global_transform * spots[i]
		one.restore([world.origin, Quaternion(world.basis.orthonormalized()), false])
	for i in group.size():
		game._set_rider(group[i], carrier, spots[i])
	if who != 0:
		game.host_ev("hold", [who, 0])
	game.host_ev("sfx", ["load", prop.global_position])
