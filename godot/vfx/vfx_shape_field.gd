extends RefCounted
# 物の形の地図：物を囲む箱を格子に切り、格子の点ごとに「いちばん近い表面は、どちらへ何 m か」を書いた、小さな立体の画像。
# 念力のオーラ（vfx_psychic.gd → shaders/psychic_shell.gdshader）が、物の本当の輪郭に沿うために引く。
#   ・脚・取っ手・竿のような細い所も、1本ずつ分かる（外側の点をつないだ塊では、すき間まで物に見えてしまう）
#   ・書いてあるのは向きと長さ（ベクトル）なので、格子の目（2〜6cm）より細い棒でも、間を補えば正しい場所が出る
# 作るのは、初めてその形をつかんだ時に1回だけ。裏のスレッドで 0.1〜0.3 秒。同じ形なら、2回目からは覚えている物を使う。
#
#   var field := ShapeField.of(prop, meshes)     # meshes＝MeshInstance3D の列。すぐ返る
#   if field.ready(): … field.texture / field.from / field.cell / field.count

const META := &"shape_field"        # 覚えておく所（最初のメッシュ自身。static 変数に持つと、終了時に「使用中の資源」の警告が増える）
const NODES := 22000                # 格子の点の数の目安（多いほど細かいが、作るのに時間がかかる）
const FINEST := 0.012               # 格子の目の、いちばん細かい大きさ（m）
const MARGIN := 0.1                 # 物の外側へ、これだけ広く作る（m）
# 箱の8つの角（AABB.get_endpoint の順）を、12枚の三角形にする番号
const BOX := [0, 1, 3, 0, 3, 2, 4, 6, 7, 4, 7, 5, 0, 4, 5, 0, 5, 1, 2, 3, 7, 2, 7, 6, 0, 2, 6, 0, 6, 4, 1, 5, 7, 1, 7, 3]
const KEEP := 4                     # 同じメッシュで覚えておく形の数（ふたの開いた箱・閉じた箱など）

var texture: ImageTexture3D         # rgb＝いちばん近い表面までの向きと長さ（物のローカル。m）、a＝その長さ
var from := Vector3.ZERO            # 格子の最初の点（物のローカル）
var cell := 0.05                    # 格子の目（m）
var count := Vector3i.ONE           # 格子の点の数
var box := AABB()                   # 物を囲む箱（物のローカル）

var msec := 0.0                     # 裏で作るのにかかった時間（確かめ用）

var _task := -1
var _slices: Array[Image] = []
var _parts: Array = []              # 作っている間だけ：[頂点（物のローカル）, 三角形の番号] の列


# prop の下の meshes の、いまの形の地図。もうあれば、それを返す
static func of(prop: Node3D, meshes: Array) -> RefCounted:
	if meshes.is_empty():
		return null
	var back := prop.global_transform.affine_inverse()
	var places: Array[Transform3D] = []
	var sign := []
	for src: MeshInstance3D in meshes:
		var at := back * src.global_transform
		places.append(at)
		# 形をシェーダーで作る物（ロープ rope_skin.gd）は、メッシュを見ても形が分からない。自分で教えてもらう
		sign.append(src.points if src.has_method("rough_shape") else src.mesh.get_instance_id())
		for v: Vector3 in [at.origin, at.basis.x, at.basis.y, at.basis.z]:
			sign.append(Vector3i((v * 100.0).round()))
	var key := hash(sign)
	var home: Mesh = (meshes[0] as MeshInstance3D).mesh
	var known: Dictionary = home.get_meta(META) if home.has_meta(META) else {}
	if known.has(key):
		return known[key]
	var field: RefCounted = new()
	field._begin(meshes, places)
	if known.size() >= KEEP:
		known.erase(known.keys()[0])
	known[key] = field
	home.set_meta(META, known)
	return field


func ready() -> bool:
	if texture != null:
		return true
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _slices.is_empty():
		return false
	texture = ImageTexture3D.new()
	texture.create(Image.FORMAT_RGBAH, count.x, count.y, count.z, false, _slices)
	_slices = []
	return true


func _notification(what: int) -> void:
	# 作っている途中で要らなくなったら、裏のスレッドが終わるのを待ってから消える
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _close(a: Vector3, b: Vector3, gap: float) -> bool:
	return absf(a.x - b.x) < gap and absf(a.y - b.y) < gap and absf(a.z - b.z) < gap


func _begin(meshes: Array, places: Array[Transform3D]) -> void:
	var whole := AABB()
	for i in meshes.size():
		var part: AABB = places[i] * (meshes[i] as MeshInstance3D).get_aabb()
		whole = part if i == 0 else whole.merge(part)
	var clear := _panes(meshes, places, whole)
	var done: Array = []
	var fine := minf(_cell_for(whole.grow(MARGIN)), 0.05)
	for i in meshes.size():
		if (meshes[i] as Node).has_method("rough_shape"):
			var made: Array = meshes[i].rough_shape()
			_parts.append([places[i] * (made[0] as PackedVector3Array), made[1]])
			continue
		var mesh: Mesh = (meshes[i] as MeshInstance3D).mesh
		# メッシュの中身を読むのは高い（GPU から読み戻す。1つ 0.5 ミリ秒）。
		# 格子の目より小さい部品（ねじ・滑り止めの溝）と、細い棒は、囲む箱で代用する（機材は 300 個の部品でできている）
		var hold := mesh.get_aabb()
		var sides: Vector3 = hold.size * places[i].basis.get_scale().abs()
		var order := [sides.x, sides.y, sides.z]
		order.sort()
		# 同じ所に重なった紙（スケッチブックの 24 ページ）は、1枚で足りる
		var room: AABB = places[i] * hold
		var same := false
		var points := (mesh as ArrayMesh).surface_get_array_len(0) if mesh is ArrayMesh and mesh.get_surface_count() > 0 else 0
		for other: Array in done:
			# 同じ広さの枠と板（屋根）を取り違えないよう、点の数も同じ物だけ
			if other[1] == points and _close(other[0].position, room.position, fine * 0.25) and _close(other[0].end, room.end, fine * 0.25):
				same = true
				break
		if same:
			continue
		done.append([room, points])
		if order[1] < fine * 1.3 or order[2] < fine * 2.0:
			var corners := PackedVector3Array()
			for k in 8:
				corners.append(places[i] * hold.get_endpoint(k))
			_parts.append([corners, BOX])
			continue
		for s in mesh.get_surface_count():
			if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			if clear and _see_through(meshes[i], s):
				continue
			var arrays := mesh.surface_get_arrays(s)
			if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = places[i] * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			var part := [verts, index if index != null else PackedInt32Array()]
			# 透ける絵を貼った板（爆発の看板など）：絵のある所だけを、物の形とみなす
			var paint := (meshes[i] as MeshInstance3D).get_active_material(s) as BaseMaterial3D
			if verts.size() <= 8 and paint != null and paint.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and paint.albedo_texture != null and arrays[Mesh.ARRAY_TEX_UV] != null:
				var picture := paint.albedo_texture.get_image()
				if picture != null and (not picture.is_compressed() or picture.decompress() == OK):
					part.append_array([picture, arrays[Mesh.ARRAY_TEX_UV]])
			_parts.append(part)
	if not _parts.is_empty():
		_task = WorkerThreadPool.add_task(_build, false, "shape field")


static func _see_through(src: MeshInstance3D, s: int) -> bool:
	var paint := src.get_active_material(s) as BaseMaterial3D
	return paint != null and paint.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]


# 枠にはまったガラス（電話ボックス・窓）は、すき間と同じに扱う（向こうが見える面いっぱいに膜を張らない）。
# 透ける所を除くと外形が小さくなる物（透明な袋・瓶）は、除かない
static func _panes(meshes: Array, places: Array[Transform3D], whole: AABB) -> bool:
	var solid := AABB()
	var any := false
	var glass := false
	for i in meshes.size():
		var src: MeshInstance3D = meshes[i]
		var full := src.mesh.get_surface_count() > 0
		for s in src.mesh.get_surface_count():
			if _see_through(src, s):
				glass = true
				full = false
		if full:
			var part: AABB = places[i] * src.get_aabb()
			solid = solid.merge(part) if any else part
			any = true
	return glass and any and solid.grow(0.02).encloses(whole)


static func _cell_for(room: AABB) -> float:
	return maxf(pow(room.size.x * room.size.y * room.size.z / float(NODES), 1.0 / 3.0), FINEST)


# ---- ここから裏のスレッド ----

func _build() -> void:
	var began := Time.get_ticks_usec()
	var first := true
	for part: Array in _parts:
		for v: Vector3 in part[0]:
			if first:
				box = AABB(v, Vector3.ZERO)
				first = false
			else:
				box = box.expand(v)
	if first:
		return
	var room := box.grow(MARGIN)
	cell = _cell_for(room)
	count = Vector3i((room.size / cell).ceil()) + Vector3i.ONE
	from = room.get_center() - Vector3(count - Vector3i.ONE) * cell * 0.5
	var nx := count.x
	var ny := count.y
	var nxy := nx * ny
	var total := nxy * count.z
	var spot := PackedVector3Array()          # 格子の点ごと：いちばん近い表面の点
	spot.resize(total)
	var far := PackedFloat32Array()           # その距離の2乗
	far.resize(total)
	far.fill(INF)
	var tri := PackedInt32Array()             # その点が載っている三角形
	tri.resize(total)
	var up := 1.0 / cell
	# 1. 表面に点を打って、いちばん近い格子の点へ書く
	var tris := PackedVector3Array()          # 三角形の角（後で、正確な近さを出す）。小さい三角形は、点を1つ打つだけ
	var step := cell * 0.7
	var tiny := step * step
	for part: Array in _parts:
		var verts: PackedVector3Array = part[0]
		var index: PackedInt32Array = part[1]
		var picture: Image = part[2] if part.size() > 2 else null
		var many := (index.size() if not index.is_empty() else verts.size()) / 3
		for t in many:
			var a: Vector3
			var b: Vector3
			var c: Vector3
			if index.is_empty():
				a = verts[t * 3]
				b = verts[t * 3 + 1]
				c = verts[t * 3 + 2]
			else:
				a = verts[index[t * 3]]
				b = verts[index[t * 3 + 1]]
				c = verts[index[t * 3 + 2]]
			var ab := a.distance_squared_to(b)
			var ac := a.distance_squared_to(c)
			if picture != null:
				_stamp(part, index[t * 3] if not index.is_empty() else t * 3, index[t * 3 + 1] if not index.is_empty() else t * 3 + 1, index[t * 3 + 2] if not index.is_empty() else t * 3 + 2, step, spot, far, tri)
				continue
			if ab < tiny and ac < tiny:
				var n := Vector3i(((a - from) * up).round())
				var id := n.x + n.y * nx + n.z * nxy
				var w := (a + b + c) / 3.0
				var gap := (from + Vector3(n) * cell).distance_squared_to(w)
				if gap < far[id]:
					far[id] = gap
					spot[id] = w
					tri[id] = tris.size()
					tris.append(a)
					tris.append(b)
					tris.append(c)
				continue
			var me := tris.size()
			tris.append(a)
			tris.append(b)
			tris.append(c)
			var rows := ceili(sqrt(maxf(ab, ac)) / step)
			var side := ceili(sqrt(maxf(b.distance_squared_to(c), 0.0)) / step)
			for i in rows + 1:
				var k := float(i) / float(rows)
				var p := a.lerp(b, k)
				var q := a.lerp(c, k)
				var cols := maxi(1, ceili(float(side) * k))
				# 細長い三角形は、1列でよい
				for j in (cols + 1 if side > 1 else 1):
					var w := p.lerp(q, float(j) / float(cols))
					var n := Vector3i(((w - from) * up).round())
					var id := n.x + n.y * nx + n.z * nxy
					var gap := (from + Vector3(n) * cell).distance_squared_to(w)
					if gap < far[id]:
						far[id] = gap
						spot[id] = w
						tri[id] = me
	# 2. となりへ伝える：波のように広げて、近いほうを残す
	var wave := PackedInt32Array()
	for id in total:
		if far[id] < INF:
			wave.append(id)
	var ways := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	var jump := PackedInt32Array([1, -1, nx, -nx, nxy, -nxy])
	var here := 0
	while here < wave.size():
		var id := wave[here]
		here += 1
		var x := id % nx
		var y := (id / nx) % ny
		var z := id / nxy
		var at := from + Vector3(x, y, z) * cell
		var s := spot[id]
		for w in 6:
			var way: Vector3i = ways[w]
			if x + way.x < 0 or x + way.x >= nx or y + way.y < 0 or y + way.y >= ny or z + way.z < 0 or z + way.z >= count.z:
				continue
			var to := id + jump[w]
			var gap := (at + Vector3(way) * cell).distance_squared_to(s)
			if gap < far[to] - 0.0000001:
				far[to] = gap
				spot[to] = s
				tri[to] = tri[id]
				wave.append(to)
	# 3. 打った点ではなく、その三角形の上のいちばん近い所にする（平らな面が、でこぼこにならない）
	var out := PackedFloat32Array()
	out.resize(total * 4)
	for id in total:
		var at := from + Vector3(id % nx, (id / nx) % ny, id / nxy) * cell
		var s := spot[id]
		if tri[id] >= 0:
			s = _nearest(at, tris[tri[id]], tris[tri[id] + 1], tris[tri[id] + 2])
		var v := s - at
		out[id * 4] = v.x
		out[id * 4 + 1] = v.y
		out[id * 4 + 2] = v.z
		out[id * 4 + 3] = v.length()
	var bytes := out.to_byte_array()
	var sheet := nxy * 16
	var slices: Array[Image] = []
	for z in count.z:
		var image := Image.create_from_data(nx, ny, false, Image.FORMAT_RGBAF, bytes.slice(z * sheet, (z + 1) * sheet))
		image.convert(Image.FORMAT_RGBAH)
		slices.append(image)
	_parts = []
	_slices = slices
	msec = (Time.get_ticks_usec() - began) / 1000.0


# 絵を貼った板の三角形：絵の濃い所にだけ点を打つ
func _stamp(part: Array, ia: int, ib: int, ic: int, step: float, spot: PackedVector3Array, far: PackedFloat32Array, tri: PackedInt32Array) -> void:
	var verts: PackedVector3Array = part[0]
	var picture: Image = part[2]
	var uv: PackedVector2Array = part[3]
	var size := Vector2(picture.get_size() - Vector2i.ONE)
	var rows := ceili(maxf(verts[ia].distance_to(verts[ib]), verts[ia].distance_to(verts[ic])) / step * 1.4)
	for i in rows + 1:
		var k := float(i) / float(rows)
		for j in i + 1:
			var l := float(j) / float(maxi(i, 1))
			var at := uv[ia].lerp(uv[ib], k).lerp(uv[ia].lerp(uv[ic], k), l).clamp(Vector2.ZERO, Vector2.ONE) * size
			if picture.get_pixelv(Vector2i(at)).a < 0.5:
				continue
			var w := verts[ia].lerp(verts[ib], k).lerp(verts[ia].lerp(verts[ic], k), l)
			var n := Vector3i(((w - from) / cell).round())
			var id := n.x + n.y * count.x + n.z * count.x * count.y
			var gap := (from + Vector3(n) * cell).distance_squared_to(w)
			if gap < far[id]:
				far[id] = gap
				spot[id] = w
				tri[id] = -1


# 三角形 abc の上で、p にいちばん近い点
static func _nearest(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / maxf(d1 - d3, 0.0000001))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / maxf(d2 - d6, 0.0000001))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and d4 - d3 >= 0.0 and d5 - d6 >= 0.0:
		return b + (c - b) * ((d4 - d3) / maxf((d4 - d3) + (d5 - d6), 0.0000001))
	var all := va + vb + vc
	if absf(all) < 0.0000000001:
		return a
	return a + ab * (vb / all) + ac * (vc / all)
