extends MeshInstance3D
## はがれた養生テープ1本。片方の端が体に付いたまま、ひらひらする（pin）。張り裂けると、飛んで、床に落ちて、丸まって消える（let_go）。
## 点の列を、重さ・空気・しなりで動かす。長さは変わらない。Tween は使わない（止めている間は、いっしょに止まる）
const POINTS := 8
const GRAVITY := 5.2
const DRAG := 0.955                  # 薄いので、空気でよく止まる
const CURL := 0.13                   # くせ：1節ごとに、この角度だけ巻く
const STIFF := 0.16
const WIDTH := 0.075
const SIDES := 6

var pin: Callable                    # () -> [位置, はがれていく向き, 幅の向き, 外向き]。空なら、離れて飛んでいる
var ball: Callable                   # () -> [中心, 半径]。この中には入らない（頭に引っかかったテープ用）
var thick := 0.0                     # 0 より大きければ、平たいテープでなく、この太さの丸いひもに描く（ほどけた毛ひも）
var life := -1.0                     # 飛んでからの残り（秒）。負＝まだ付いている
var _p := PackedVector3Array()
var _q := PackedVector3Array()       # 1つ前の位置
var _seg := 0.05
var _across := Vector3.UP
var _turn := 1.0
var _mesh := ImmediateMesh.new()
var _t := 0.0
var _left := 0.0


func setup(from: Callable, length: float, material: Material, kick: float, seed_value: int) -> void:
	pin = from
	mesh = _mesh
	top_level = true
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seg = length / float(POINTS - 1)
	_turn = 1.0 if seed_value % 2 == 0 else -1.0
	_t = float(seed_value) * 1.7
	global_transform = Transform3D.IDENTITY
	var x: Array = pin.call()
	_across = x[2]
	for i in POINTS:
		_p.append((x[0] as Vector3) + (x[1] as Vector3) * _seg * i)
		# はじけた勢い：先ほど、外へ速い
		_q.append(_p[i] - ((x[3] as Vector3) * kick + (x[1] as Vector3) * kick * 0.3) * (float(i) / (POINTS - 1)) / 60.0)
	_draw()


func let_go(speed: Vector3, seconds: float) -> void:
	pin = Callable()
	ball = Callable()
	life = seconds
	for i in POINTS:
		_q[i] = _p[i] - speed * (0.75 + 0.5 * float(i) / (POINTS - 1)) / 60.0


func _process(delta: float) -> void:
	_left = minf(_left + delta, 0.05)
	while _left >= 1.0 / 60.0:
		_left -= 1.0 / 60.0
		_step()
	if life >= 0.0:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
	_draw()


func _step() -> void:
	_t += 1.0 / 60.0
	var held := pin.is_valid()
	var root := _p[0]
	var way := Vector3.ZERO
	if held:
		var x: Array = pin.call()
		root = x[0]
		way = ((x[1] as Vector3) + (x[3] as Vector3) * 0.9).normalized()
		_across = x[2]
	var floor_y := -INF if held else _ground
	for i in POINTS:
		if held and i == 0:
			_q[0] = root
			_p[0] = root
			continue
		var move := (_p[i] - _q[i]) * DRAG
		_q[i] = _p[i]
		var flutter := Vector3(sin(_t * 5.1 + i * 0.9), sin(_t * 6.3 + i * 1.3) * 0.5, cos(_t * 4.4 + i * 1.1)) * (0.9 if held else 1.6)
		_p[i] += move + (Vector3.DOWN * GRAVITY + flutter) / 3600.0
		if _p[i].y < floor_y:
			_p[i].y = floor_y
			_q[i] = _q[i].lerp(_p[i], 0.6)
	if ball.is_valid():
		var b: Array = ball.call()
		for i in range(1, POINTS):
			var gap: Vector3 = _p[i] - (b[0] as Vector3)
			if gap.length() < float(b[1]):
				_p[i] = (b[0] as Vector3) + gap.normalized() * float(b[1])
				_q[i] = _q[i].lerp(_p[i], 0.5)
	# くせ（巻き）と、長さ
	for pass_i in 3:
		for i in range(1, POINTS):
			var before := way if i == 1 and held else (_p[i - 1] - _p[maxi(i - 2, 0)])
			if before.length_squared() > 0.000001:
				var axis := (_across - before.normalized() * _across.dot(before.normalized())).normalized()
				if axis.is_normalized():
					var want := _p[i - 1] + before.normalized().rotated(axis, CURL * _turn) * _seg
					_p[i] = _p[i].lerp(want, STIFF * (1.0 if i > 1 else 1.6) / 3.0)
			var gap := _p[i] - _p[i - 1]
			var off := gap.length()
			if off > 0.00001:
				var fix := gap * ((off - _seg) / off)
				if held and i == 1:
					_p[i] -= fix
				else:
					_p[i] -= fix * 0.6
					if i - 1 > 0 or not held:
						_p[i - 1] += fix * 0.4


var _ground := 0.0


func ground(y: float) -> void:
	_ground = y + maxf(0.012, thick)


# 体から離れて、いきなり飛ぶひも（burst）。from から to まで、まっすぐ伸びた所から
func loose_rope(from: Vector3, to: Vector3, radius: float, material: Material, seed_value: int) -> void:
	thick = radius
	var way := to - from
	setup(func() -> Array: return [from, way.normalized(), way.cross(Vector3.UP + Vector3(0.01, 0, 0)).normalized(), Vector3.UP], way.length(), material, 0.0, seed_value)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _draw_rope() -> void:
	_mesh.clear_surfaces()
	var show := 1.0 if life < 0.0 or life > 0.55 else smoothstep(0.0, 0.55, life)
	var line: Array = []                 # なめらかにつなぐ
	for i in (POINTS - 1) * 3 + 1:
		var k := mini(i / 3, POINTS - 2)
		line.append(_p[POINTS / 2].lerp(_p[k].cubic_interpolate(_p[k + 1], _p[maxi(k - 1, 0)], _p[mini(k + 2, POINTS - 1)], float(i) / 3.0 - k), show))
	var w := _across
	var ring: Array = []
	for i in line.size():
		var along: Vector3 = ((line[mini(i + 1, line.size() - 1)] as Vector3) - (line[maxi(i - 1, 0)] as Vector3)).normalized()
		w = (w - along * w.dot(along)).normalized()
		if not w.is_normalized():
			w = Vector3.RIGHT.cross(along).normalized() if absf(along.x) < 0.9 else Vector3.UP
		ring.append([w, along.cross(w).normalized()])
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size() - 1:
		for s in SIDES:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
				var n := i + c.x
				var a := TAU * float(s + c.y) / SIDES
				var out: Vector3 = (ring[n][0] as Vector3) * cos(a) + (ring[n][1] as Vector3) * sin(a)
				# 撚り目：こぶが斜めに走る。両端は、丸く細る
				var end := minf(float(n), float(line.size() - 1 - n))
				var r := thick * (1.0 + 0.16 * cos(3.0 * a + 1.5 * n)) * (0.35 if end < 0.5 else 1.0) * lerpf(0.4, 1.0, show)
				_mesh.surface_set_normal(out)
				_mesh.surface_set_uv(Vector2(float(n) * 0.33, a / TAU))
				_mesh.surface_add_vertex((line[n] as Vector3) + out * r)
	_mesh.surface_end()


func _draw() -> void:
	if thick > 0.0:
		_draw_rope()
		return
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	# 消える時は、端から巻き取られるように短くなる
	var show := 1.0 if life < 0.0 or life > 0.55 else smoothstep(0.0, 0.55, life)
	var w := _across
	for i in POINTS:
		var along := (_p[mini(i + 1, POINTS - 1)] - _p[maxi(i - 1, 0)]).normalized()
		w = (w - along * w.dot(along)).normalized()
		if not w.is_normalized():
			w = Vector3.UP.cross(along).normalized() if absf(along.y) < 0.9 else Vector3.RIGHT
		var at := _p[POINTS / 2].lerp(_p[i], show)
		var up := along.cross(w).normalized()
		for side in 2:
			_mesh.surface_set_normal(up)
			_mesh.surface_set_uv(Vector2(float(i) * _seg / 0.62, side))
			_mesh.surface_set_uv2(Vector2(0.5, float(i) / (POINTS - 1)))
			_mesh.surface_add_vertex(at + w * WIDTH * (float(side) - 0.5) * lerpf(0.3, 1.0, show))
	_mesh.surface_end()
