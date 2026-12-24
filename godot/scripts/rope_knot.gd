extends RefCounted
## ロープの結び目（contraptions.gd）。結んだ物の形に合わせて、くくる。
##   ・片腕で抱えられる太さの物：ロープを2周まわして、結び目を作る。上の面を見て結ぶと、縦に回す（下からすくう）
##   ・大きな物・壁・地面：留め金（丸い環）を打って、そこに結ぶ
##   ・滑車・ハーネス：結び目だけ
## 返すのは、物の場所を原点にした Node3D（物と一緒に動かすのは、呼ぶ側）

const RopeSkin := preload("res://scripts/rope_skin.gd")
const R := RopeSkin.RADIUS
const BIG := 1.35                 # これより大きい輪は、作らない（留め金にする）
const JOIN := 0.03                # これより近い切り口は、つながっているとみなす


# 結び目：玉と、余った端
static func ball(at: Vector3, out: Vector3, down: Vector3) -> Node3D:
	var up := out.normalized()
	var x := up.cross(down)
	x = x.normalized() if x.length() > 0.05 else up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
	var y := x.cross(up)
	var size := R * 0.78
	var pts := PackedVector3Array()
	for i in 34:
		var t := TAU * (0.03 + 0.9 * float(i) / 33.0)
		var c := Vector3(sin(t) + 2.0 * sin(2.0 * t), cos(t) - 2.0 * cos(2.0 * t), -sin(3.0 * t) * 1.15)
		pts.append(at + (x * c.x + y * c.y + up * (c.z + 0.7)) * size)
	# 余った端：玉から出て、垂れる
	var last := pts[pts.size() - 1]
	var way := (last - pts[pts.size() - 2]).normalized()
	for i in 5:
		way = (way + down * 0.42 + up * 0.10).normalized()
		last += way * 0.026
		pts.append(last)
	var skin := RopeSkin.new()
	skin.show_line(pts)
	var root := Node3D.new()
	root.add_child(skin)
	root.add_child(fray(last, way, 0.06))
	return root


# ほつれた端：細い糸が広がる
static func fray(at: Vector3, way: Vector3, size: float, color: Color = RopeSkin.HEMP) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 13:
		var a := TAU * float(i) / 13.0 + rng.randf() * 0.4
		var wide := 0.18 + 0.75 * rng.randf()
		var l := size * rng.randf_range(0.6, 1.1)
		var side := Vector3(cos(a), 0, sin(a))
		var flat := Vector3(-sin(a), 0, cos(a)) * 0.0045
		var p0 := side * R * 0.5 - Vector3(0, 0.012, 0)
		var p1 := p0 + Vector3(0, l * 0.5, 0) + side * wide * l * 0.25
		var p2 := p1 + Vector3(0, l * 0.42, 0) + side * wide * l * 0.6
		for tri: Array in [[p0 - flat, p1 - flat, p0 + flat], [p0 + flat, p1 - flat, p1 + flat], [p1 - flat, p2, p1 + flat]]:
			for v: Vector3 in tri:
				st.set_normal((side + Vector3(0, 0.4, 0)).normalized())
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color * 0.94
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.transform = facing(at, way)
	return mi


# y を way に向けた置き方
static func facing(at: Vector3, way: Vector3) -> Transform3D:
	var y := way.normalized() if way.length() > 0.001 else Vector3.UP
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at)


# 物をくくる。at・down は物から見た向き。物が大きければ null
static func round_prop(prop: Node3D, at: Vector3, down: Vector3) -> Node3D:
	var visual: Node3D = prop.get("visual") if prop.get("visual") != null else prop
	var back := prop.global_transform.affine_inverse()
	var tris := PackedVector3Array()
	for mi: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false) + ([visual] if visual is MeshInstance3D else []):
		if mi.mesh == null or not mi.visible:
			continue
		tris.append_array((back * mi.global_transform) * mi.mesh.get_faces())
	if tris.is_empty():
		return null
	var lo := tris[0]
	var hi := tris[0]
	for v in tris:
		lo = lo.min(v)
		hi = hi.max(v)
	# 立っている向き（重さの向きに、いちばん近い物の軸）
	var k := down.abs().max_axis_index()
	var up := Vector3.ZERO
	up[k] = -signf(down[k])
	var tall := hi[k] - lo[k]
	var high := at[k] if up[k] > 0.0 else -at[k]
	var top := hi[k] if up[k] > 0.0 else -lo[k]
	var root := Node3D.new()
	var center := (lo + hi) * 0.5
	var out := Vector3.ZERO
	var made := false
	if top - high < minf(0.05, tall * 0.2):
		# 上の面：縦に回す（下からすくう）
		out = up
		for t in 3:
			if t != k:
				var n := Vector3.ZERO
				n[t] = 1.0
				var loop := _loop(tris, at - up * minf(0.04, tall * 0.25), n, up)
				if loop.size() >= 3:
					root.add_child(_turns(loop, n, 1, at))
					made = true
	else:
		var loop := _loop(tris, at, up, at - center)
		if loop.size() >= 3:
			out = at - center
			out[k] = 0.0
			root.add_child(_turns(loop, up, 2, at))
			made = true
	if not made:
		root.free()
		return null
	root.add_child(ball(at, out, down))
	return root


# 物を平らに切った切り口のうち、at にいちばん近い一続きの、外まわり
static func _loop(tris: PackedVector3Array, at: Vector3, n: Vector3, hint: Vector3) -> PackedVector3Array:
	var u := n.cross(hint)
	u = u.normalized() if u.length() > 0.01 else n.cross(Vector3.RIGHT if absf(n.x) < 0.8 else Vector3.BACK).normalized()
	var v := n.cross(u)
	var d := at.dot(n)
	var segs: Array[PackedVector2Array] = []
	for i in range(0, tris.size(), 3):
		var a := tris[i]
		var b := tris[i + 1]
		var c := tris[i + 2]
		var da := a.dot(n) - d
		var db := b.dot(n) - d
		var dc := c.dot(n) - d
		if (da > 0.0) == (db > 0.0) and (db > 0.0) == (dc > 0.0):
			continue
		var cutp := PackedVector2Array()
		if (da > 0.0) != (db > 0.0):
			var p := a.lerp(b, da / (da - db)) - at
			cutp.append(Vector2(p.dot(u), p.dot(v)))
		if (db > 0.0) != (dc > 0.0):
			var p := b.lerp(c, db / (db - dc)) - at
			cutp.append(Vector2(p.dot(u), p.dot(v)))
		if (dc > 0.0) != (da > 0.0):
			var p := c.lerp(a, dc / (dc - da)) - at
			cutp.append(Vector2(p.dot(u), p.dot(v)))
		if cutp.size() == 2:
			segs.append(cutp)
	if segs.is_empty():
		return PackedVector3Array()
	# つながっている切り口を集める（格子に入れて、同じ所・となりの所をたどる）
	var cells := {}
	for i in segs.size():
		var l := segs[i][0].distance_to(segs[i][1])
		for s in int(l / JOIN) + 2:
			var p := segs[i][0].lerp(segs[i][1], minf(float(s) * JOIN / maxf(l, 0.0001), 1.0))
			var key := Vector2i((p / JOIN).round())
			if not cells.has(key):
				cells[key] = PackedInt32Array()
			cells[key].append(i)
	var first := Vector2i.ZERO
	var near := INF
	for key: Vector2i in cells:
		var l := Vector2(key).length_squared()
		if l < near:
			near = l
			first = key
	var seen := {first: true}
	var queue: Array[Vector2i] = [first]
	var points := PackedVector2Array()
	while not queue.is_empty():
		var key: Vector2i = queue.pop_back()
		for i in cells[key]:
			points.append_array(segs[i])
		for x in range(-1, 2):
			for y in range(-1, 2):
				var next := key + Vector2i(x, y)
				if cells.has(next) and not seen.has(next):
					seen[next] = true
					queue.append(next)
	var lo := points[0]
	var hi := points[0]
	for p in points:
		lo = lo.min(p)
		hi = hi.max(p)
	if maxf(hi.x - lo.x, hi.y - lo.y) > BIG or maxf(hi.x - lo.x, hi.y - lo.y) < 0.012:
		return PackedVector3Array()
	var hull := Geometry2D.convex_hull(points)
	if hull.size() < 4:
		return PackedVector3Array()
	hull.remove_at(hull.size() - 1)
	var grown := Geometry2D.offset_polygon(hull, R * 0.8, Geometry2D.JOIN_ROUND)
	if grown.is_empty():
		return PackedVector3Array()
	var out := PackedVector3Array()
	for p in grown[0]:
		out.append(at + u * p.x + v * p.y)
	return out


# 輪に沿って、何周かまわす（at にいちばん近い所から始める）
static func _turns(loop: PackedVector3Array, n: Vector3, turns: int, at: Vector3) -> MeshInstance3D:
	var first := 0
	for i in loop.size():
		if loop[i].distance_squared_to(at) < loop[first].distance_squared_to(at):
			first = i
	var ring := PackedVector3Array()
	for i in loop.size() + 1:
		ring.append(loop[(first + i) % loop.size()])
	var total := 0.0
	for i in ring.size() - 1:
		total += ring[i].distance_to(ring[i + 1])
	var each := maxi(10, int(total / 0.035))
	var one := preload("res://scripts/rope_line.gd").spread(ring, each + 1)
	var pts := PackedVector3Array()
	var width := R * 2.0 * float(turns - 1)
	for t in turns:
		for i in each if t < turns - 1 else each + 1:
			var k := (float(t) + float(i) / float(each)) / float(turns)
			pts.append(one[i] + n * (k - 0.5) * (width + R * 0.6))
	var skin := RopeSkin.new()
	skin.show_line(pts)
	return skin


# 柱・手すり（動かない物）：細ければ、まわりを調べて、くくる。太ければ null
static func round_post(space: PhysicsDirectSpaceState3D, at: Vector3, normal: Vector3) -> Node3D:
	if absf(normal.y) > 0.6:
		return null
	var out := Vector3(normal.x, 0, normal.z).normalized()
	var back := space.intersect_ray(PhysicsRayQueryParameters3D.create(at - out * 0.6, at, 1))
	if back.is_empty():
		return null
	var far: Vector3 = back["position"]
	if far.distance_to(at) < 0.02 or far.distance_to(at) > 0.5:
		return null
	var mid := (at + far) * 0.5
	var found := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		var way := Vector3(cos(a), 0, sin(a))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + way * 0.45, mid, 1))
		if hit.is_empty() or (hit["position"] as Vector3).distance_to(mid) > 0.4:
			return null
		var p := (hit["position"] as Vector3) - mid
		found.append(Vector2(p.x, p.z))
	var hull := Geometry2D.convex_hull(found)
	hull.remove_at(hull.size() - 1)
	var grown := Geometry2D.offset_polygon(hull, R * 0.8, Geometry2D.JOIN_ROUND)
	if grown.is_empty():
		return null
	var loop := PackedVector3Array()
	for p in grown[0]:
		loop.append(mid + Vector3(p.x, 0, p.y))
	var root := Node3D.new()
	root.add_child(_turns(loop, Vector3.UP, 2, at))
	root.add_child(ball(at, out, Vector3.DOWN))
	return root


# 留め金：面に付けた台座と、環。結び目は環に付く
static func ring_bolt(at: Vector3, normal: Vector3, down: Vector3) -> Node3D:
	var root := Node3D.new()
	var plate := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.062
	disc.bottom_radius = 0.07
	disc.height = 0.016
	disc.radial_segments = 20
	disc.rings = 1
	plate.mesh = disc
	plate.material_override = _metal(Color(0.80, 0.16, 0.13), 0.1)
	plate.transform = facing(at + normal * 0.008, normal)
	root.add_child(plate)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.026
	torus.outer_radius = 0.042
	torus.rings = 20
	torus.ring_segments = 8
	ring.mesh = torus
	ring.material_override = _metal(Color(0.62, 0.65, 0.70), 0.8)
	var x := normal.cross(down)
	x = x.normalized() if x.length() > 0.05 else normal.cross(Vector3.RIGHT if absf(normal.x) < 0.8 else Vector3.BACK).normalized()
	ring.transform = Transform3D(Basis(x, x.cross(normal).normalized() * -1.0, normal).orthonormalized().rotated(normal, 0.0), at + normal * 0.046)
	ring.basis = Basis(normal, x, normal.cross(x))
	root.add_child(ring)
	for i in 3:
		var bolt := MeshInstance3D.new()
		var head := SphereMesh.new()
		head.radius = 0.009
		head.height = 0.01
		head.radial_segments = 8
		head.rings = 4
		bolt.mesh = head
		bolt.material_override = ring.material_override
		var a := TAU * float(i) / 3.0 + 0.5
		bolt.position = at + normal * 0.017 + (x * cos(a) + normal.cross(x) * sin(a)) * 0.048
		root.add_child(bolt)
	root.add_child(ball(at + normal * 0.072, normal, down))
	return root


static func _metal(color: Color, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = 0.42
	return mat


# 束：手で巻いたロープ。length の長さを、そのまま巻いた形（使った分だけ、巻きが減る）。置いた面が y＝0
static func coil_line(length: float, radius: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var pitch := R * 2.02
	var run := 0.0
	var a := 0.0
	var last := Vector3.ZERO
	var first := true
	while run < length and pts.size() < 260:
		var turn := a / TAU
		# 内と外へ3列ずつ、下から積む。列を移る所は、なめらかにずらす
		var whole := int(turn)
		var part := smoothstep(0.75, 1.0, turn - float(whole))
		var from := _coil_slot(whole)
		var to := _coil_slot(whole + 1)
		var slot := from.lerp(to, part)
		var wob := sin(a * 0.73 + 1.1) * 0.010 + sin(a * 2.31) * 0.004
		var r := radius - slot.x * pitch + wob
		var y := R + slot.y * pitch * 0.94 + absf(sin(a * 1.37 + 0.4)) * 0.008
		var p := Vector3(cos(a) * r, y, sin(a) * r)
		if not first:
			run += p.distance_to(last)
		first = false
		last = p
		pts.append(p)
		a += TAU / 16.0
	return pts


static func _coil_slot(i: int) -> Vector2:
	var layer := i / 3
	var k := i % 3
	return Vector2(float(k if layer % 2 == 0 else 2 - k) + (0.0 if layer % 2 == 0 else 0.0), float(layer))
