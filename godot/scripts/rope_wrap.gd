extends RefCounted
## 張ったロープが、物や壁の角に掛かる所を求める（contraptions.gd）。
## 動かない所どうしの間に物があれば、突き抜けずに、いちばん近い角を回る。角は、滑車のように、引く向きを変える。
## 角の記録：[物のID（0＝壁など）, 物から見た位置, 物から見た角の向き, その向きに動ける幅の下, 上]

const HITS := 1 | 2
const OFF := 0.03                 # 角から、ロープの中心まで
const MOST := 6                   # 1区間の角の数の上限
const GRAZE := 0.06               # これより浅くしか通らない所は、かすっただけ（角にしない）

static var _boxes := {}           # 箱でない形の、外形の箱（形 → AABB）


static func place(corner: Array, game: Node) -> Vector3:
	var pid := int(corner[0])
	if pid == 0:
		return corner[1]
	var p: Variant = game.props.get(pid)
	return (p as Node3D).global_transform * (corner[1] as Vector3) if p is Node3D else corner[1]


# 1区間の角を、いまの場所に合わせて直す。変わったら true
static func solve(space: PhysicsDirectSpaceState3D, game: Node, a: Vector3, b: Vector3, list: Array, skip: Array[RID]) -> bool:
	var changed := false
	# 物が無くなった角は外す
	for i in range(list.size() - 1, -1, -1):
		var pid := int(list[i][0])
		if pid != 0 and (not game.props.has(pid) or game.props[pid].absent or game.props[pid].holder != 0):
			list.remove_at(i)
			changed = true
	# まっすぐ通れるようになった角は外す
	for i in range(list.size() - 1, -1, -1):
		var before := a if i == 0 else place(list[i - 1], game)
		var after := b if i == list.size() - 1 else place(list[i + 1], game)
		if _through(space, before, after, skip).is_empty():
			list.remove_at(i)
			changed = true
			break
	# 残った角は、いちばん短く回れる所へ、角に沿ってすべる
	for i in list.size():
		_slide(list[i], a if i == 0 else place(list[i - 1], game), b if i == list.size() - 1 else place(list[i + 1], game), game)
	# 新しく当たった所に、角を足す
	if list.size() < MOST:
		for i in list.size() + 1:
			var before := a if i == 0 else place(list[i - 1], game)
			var after := b if i == list.size() else place(list[i], game)
			var hit := _through(space, before, after, skip)
			if hit.is_empty():
				continue
			var made := _corners(hit, before, after)
			if made.is_empty() or list.size() + made.size() > MOST:
				continue
			for k in made.size():
				list.insert(i + k, made[k])
			changed = true
			break
	# からまって、まっすぐの2倍より長くなったら、やり直す
	if list.size() > 1:
		var total := 0.0
		var last := a
		for one: Array in list:
			var at := place(one, game)
			total += last.distance_to(at)
			last = at
		total += last.distance_to(b)
		if total > a.distance_to(b) * 2.0 + 1.6:
			list.clear()
			changed = true
	return changed


# a から b までの間に、突き抜けている物。{body, shape, in（入る所）, n_in, out, n_out}。無ければ {}
static func _through(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, skip: Array[RID]) -> Dictionary:
	if a.distance_squared_to(b) < 0.0025:
		return {}
	var omit := skip.duplicate()
	for turn in 4:
		var q := PhysicsRayQueryParameters3D.create(a, b, HITS, omit)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return {}
		var body: Object = hit["collider"]
		if body is RigidBody3D and "holder" in body and int(body.holder) != 0:
			omit.append((body as RigidBody3D).get_rid())
			continue
		# 出て行く側：向こうから調べる（別の物に当たったら、それはよける）
		var others := omit.duplicate()
		for turn2 in 4:
			var back := space.intersect_ray(PhysicsRayQueryParameters3D.create(b, a, HITS, others))
			if back.is_empty():
				break
			if back["collider"] == body:
				# 向かい合う面を抜けているなら、薄い板でも突き抜けている
				var across: bool = (back["normal"] as Vector3).dot(hit["normal"]) < -0.5
				if (back["position"] as Vector3).distance_to(hit["position"]) > (0.004 if across else GRAZE):
					return {"body": body, "shape": int(hit["shape"]), "in": hit["position"], "n_in": hit["normal"], "out": back["position"], "n_out": back["normal"], "shape_out": int(back["shape"])}
				break
			others.append((back["collider"] as CollisionObject3D).get_rid())
		omit.append((body as CollisionObject3D).get_rid())
	return {}


# 入った部品と出た部品をまとめた、外形の箱（段ボール箱の、手前の板と奥の板など）。物から見た箱
static func _both(body: CollisionObject3D, one: Array, two: Array) -> Array:
	var back := body.global_transform.orthonormalized().affine_inverse()
	var box := AABB()
	var first := true
	for part: Array in [one, two]:
		var at: Transform3D = back * (part[0] as Transform3D)
		var half: Vector3 = part[1]
		for i in 8:
			var p := at * (half * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1))
			box = AABB(p, Vector3.ZERO) if first else box.expand(p)
			first = false
	return [body.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, box.get_center()), box.size * 0.5]


# その形の、外形の箱 [箱の中心と向き（世界）, 半分の大きさ]。箱で考えられない形（細かい面の地形）は []
static func _box_of(body: CollisionObject3D, index: int) -> Array:
	var holder := body.shape_find_owner(index)
	var place_at := body.global_transform * body.shape_owner_get_transform(holder)
	for k in body.shape_owner_get_shape_count(holder):
		if body.shape_owner_get_shape_index(holder, k) != index:
			continue
		var shape := body.shape_owner_get_shape(holder, k)
		if shape is BoxShape3D:
			return [place_at, (shape as BoxShape3D).size * 0.5]
		if shape is ConcavePolygonShape3D or shape is HeightMapShape3D or shape is WorldBoundaryShape3D:
			return []
		if not _boxes.has(shape):
			_boxes[shape] = shape.get_debug_mesh().get_aabb()
		var box: AABB = _boxes[shape]
		return [place_at * Transform3D(Basis.IDENTITY, box.get_center()), box.size * 0.5]
	return []


static func _corners(hit: Dictionary, a: Vector3, b: Vector3) -> Array:
	var body: CollisionObject3D = hit["body"]
	var pid := int(body.pid) if "pid" in body else 0
	var box := _box_of(body, int(hit["shape"]))
	if box.is_empty():
		return _fold(hit, a, b, body, pid)
	if int(hit["shape_out"]) != int(hit["shape"]) and body is RigidBody3D:
		var far := _box_of(body, int(hit["shape_out"]))
		if not far.is_empty():
			box = _both(body, box, far)
	var at: Transform3D = (box[0] as Transform3D).orthonormalized()
	var half: Vector3 = (box[1] as Vector3) * (box[0] as Transform3D).basis.get_scale()
	var back := at.affine_inverse()
	var la := back * a
	var lb := back * b
	var n1 := back.basis * (hit["n_in"] as Vector3)
	var n2 := back.basis * (hit["n_out"] as Vector3)
	if int(hit["shape_out"]) != int(hit["shape"]) and not (body is RigidBody3D):
		# 向こう側は、同じ建物の別の部品：この部品だけを回る（残りは、次のコマに）
		n2 = _face(lb, half)
	var k1 := _axis(n1)
	var k2 := _axis(n2)
	var out: Array = []
	if k1 != k2:
		var c := Vector3.ZERO
		c[k1] = signf(n1[k1]) * (half[k1] + OFF * 0.7)
		c[k2] = signf(n2[k2]) * (half[k2] + OFF * 0.7)
		out = [_edge(c, 3 - k1 - k2, half, la, lb)]
	else:
		# 向かい合う面を突き抜けている：まわりの4通りから、いちばん短い回り方。上を回るのを、少し好む
		var best := INF
		for u in 3:
			if u == k1:
				continue
			for side: float in [-1.0, 1.0]:
				var c1 := Vector3.ZERO
				c1[k1] = signf(n1[k1]) * (half[k1] + OFF * 0.7)
				c1[u] = side * (half[u] + OFF * 0.7)
				var c2 := c1
				c2[k1] = -c1[k1]
				var e1 := _edge(c1, 3 - k1 - u, half, la, lb)
				var e2 := _edge(c2, 3 - k1 - u, half, e1[1], lb)
				var up: float = (at.basis[u] * side).y
				var cost := la.distance_to(e1[1]) + (e1[1] as Vector3).distance_to(e2[1]) + (e2[1] as Vector3).distance_to(lb) - 0.25 * maxf(up, 0.0) + 3.0 * maxf(-up, 0.0)
				if cost < best:
					best = cost
					out = [e1, e2]
		# 大きな壁の両側：回ると長すぎる（solve の「やり直し」と同じ決まり。ここで断らないと、掛かる・外れるをくり返す）
		if best + 0.25 > la.distance_to(lb) * 2.0 + 1.5:
			return []
	var into := (body.global_transform.affine_inverse() if pid != 0 else Transform3D.IDENTITY) * at
	var rows: Array = []
	for e: Array in out:
		rows.append([pid, into * (e[1] as Vector3), (into.basis * (e[2] as Vector3)).normalized(), e[3], e[4]])
	return rows


static func _axis(v: Vector3) -> int:
	return v.abs().max_axis_index()


# 箱の外の点が、どの面の外にあるか（その面の向き）
static func _face(p: Vector3, half: Vector3) -> Vector3:
	var over := p.abs() - half
	var k := over.max_axis_index()
	var out := Vector3.ZERO
	out[k] = signf(p[k])
	return out


# 角の線の上で、a から b へいちばん短く回れる所 [_, 位置, 角の向き, 下, 上]（下・上は、いまの位置から見た幅）
static func _edge(c: Vector3, t: int, half: Vector3, a: Vector3, b: Vector3) -> Array:
	var fa := a - c
	var fb := b - c
	var ta := a[t]
	var tb := b[t]
	fa[t] = 0.0
	fb[t] = 0.0
	var da := fa.length()
	var db := fb.length()
	c[t] = clampf((ta * db + tb * da) / maxf(da + db, 0.0001), -half[t], half[t])
	var way := Vector3.ZERO
	way[t] = 1.0
	return [0, c, way, -half[t] - c[t], half[t] - c[t]]


static func _slide(corner: Array, a: Vector3, b: Vector3, game: Node) -> void:
	if corner[2] == Vector3.ZERO:
		return
	var body: Node3D = game.props.get(int(corner[0])) if int(corner[0]) != 0 else null
	var at := place(corner, game)
	var way: Vector3 = body.global_basis * (corner[2] as Vector3) if body != null else corner[2]
	var fa := a - at
	var fb := b - at
	var ta := fa.dot(way)
	var tb := fb.dot(way)
	var da := (fa - way * ta).length()
	var db := (fb - way * tb).length()
	var go := clampf(clampf((ta * db + tb * da) / maxf(da + db, 0.0001), float(corner[3]), float(corner[4])), -0.03, 0.03)
	if absf(go) < 0.002:
		return
	corner[1] = (corner[1] as Vector3) + (corner[2] as Vector3) * go
	corner[3] = float(corner[3]) - go
	corner[4] = float(corner[4]) - go


# 箱でない壁：入った面と出た面が折れる線を、角とみなす。向かい合う面なら、回り方が分からないので、まっすぐのまま
static func _fold(hit: Dictionary, a: Vector3, b: Vector3, body: CollisionObject3D, pid: int) -> Array:
	var n1: Vector3 = hit["n_in"]
	var n2: Vector3 = hit["n_out"]
	if absf(n1.dot(n2)) > 0.94:
		return []
	var way := n1.cross(n2).normalized()
	var p1: Vector3 = hit["in"]
	var p2: Vector3 = hit["out"]
	# p1 の面の上を、角の線に直角に進んで、p2 の面に当たる所
	var along := n1.cross(way).normalized()
	var den := along.dot(n2)
	if absf(den) < 0.01:
		return []
	var at := p1 + along * ((p2 - p1).dot(n2) / den)
	if at.distance_to(p1) > 1.5 or at.distance_to(p2) > 1.5:
		return []
	at += (n1 + n2).normalized() * OFF
	if pid != 0:
		var back := body.global_transform.affine_inverse()
		return [[pid, back * at, Vector3.ZERO, 0.0, 0.0]]
	return [[0, at, Vector3.ZERO, 0.0, 0.0]]
