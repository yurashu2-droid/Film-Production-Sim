extends RefCounted
## 出前のラーメン（features/walk_ins.gd が持って来る、本物の食べ物）。丼・汁・麺・具を、形のコードだけで作る。
##   build() → 物（prop.gd）。eat(物, 何口め) で、減った姿にする（0＝手付かず・BITES＝空の丼）
##   岡持ち（tray）も、ここで作る
const Prop := preload("res://scripts/prop.gd")
const BITES := 3
const WIDE := 0.20                   # 丼の口の半径（m）。班のみんなが着ぐるみの大きさなので、本物より大ぶり
const TALL := 0.17
const SOUP := 0.125                  # 汁の高さ


static func build() -> RigidBody3D:
	var p: RigidBody3D = Prop.new()
	p.kind = "ramen"
	p.label = "本物のラーメン"
	p.mass = 1.4
	var root := Node3D.new()
	root.add_child(_lathe([[0.0, 0.0], [0.085, 0.0], [0.09, 0.022], [0.075, 0.026], [0.13, 0.055], [0.18, 0.11], [WIDE, TALL], [WIDE - 0.012, TALL], [0.168, 0.112], [0.12, 0.062], [0.0, 0.05]], Color("b8372b"), 0.35))
	# 口のふちの、白い帯（雷文のかわり）
	root.add_child(_lathe([[0.176, 0.125], [0.192, 0.152], [0.194, 0.151], [0.178, 0.124]], Color("f2e8d2"), 0.4))
	var food := Node3D.new()
	food.name = "Food"
	root.add_child(food)
	var soup := _disc(0.176, 0.006, Color("c9833a"), 0.18)
	soup.name = "Soup"
	soup.position.y = SOUP
	food.add_child(soup)
	# 麺：ゆるい輪を、少しずつずらして重ねる
	for i in 9:
		var m := _ring(0.052 + 0.011 * (i % 4), 0.0095, Color("f3d98b"))
		m.name = "Noodle%d" % i
		m.position = Vector3(sin(i * 2.4) * 0.05, SOUP + 0.004 + 0.0025 * (i % 3), cos(i * 2.4) * 0.05)
		m.rotation = Vector3(0.16 * sin(i * 1.7), i * 0.7, 0.14 * cos(i * 2.1))
		food.add_child(m)
	# 具：チャーシュー2枚・なると・煮たまご・海苔・ねぎ
	for row: Array in [[Vector3(-0.075, 0.016, 0.035), 0.062, Color("a8623f"), Vector3(0.12, 0, 0.1)], [Vector3(-0.055, 0.024, -0.045), 0.058, Color("b06a45"), Vector3(-0.1, 0, 0.14)],
			[Vector3(0.062, 0.018, 0.062), 0.042, Color("fbf4ea"), Vector3(0.14, 0, -0.1)]]:
		var d := _disc(row[1], 0.013, row[2], 0.8)
		d.name = "Top"
		d.position = Vector3(0, SOUP, 0) + (row[0] as Vector3)
		d.rotation = row[3]
		food.add_child(d)
		if row[1] < 0.05:
			var curl := _ring(0.019, 0.0048, Color("ea7f98"))
			curl.position.y = 0.0075
			d.add_child(curl)
	var egg := _ball(0.034, Color("f7efe0"), Vector3(1.0, 0.62, 1.25))
	egg.name = "Top"
	egg.position = Vector3(0.085, SOUP + 0.012, -0.025)
	food.add_child(egg)
	var yolk := _ball(0.02, Color("f0982c"), Vector3(1.0, 0.45, 1.0))
	yolk.position.y = 0.017
	egg.add_child(yolk)
	var nori := MeshInstance3D.new()
	nori.name = "Top"
	var sheet := BoxMesh.new()
	sheet.size = Vector3(0.10, 0.11, 0.005)
	nori.mesh = sheet
	nori.material_override = _mat(Color("22322a"), 0.9)
	nori.position = Vector3(0.0, SOUP + 0.055, -0.135)
	nori.rotation.x = -0.32
	food.add_child(nori)
	for i in 7:
		var bit := _ring(0.0085, 0.0038, Color("7fb550"))
		bit.name = "Top"
		bit.position = Vector3(cos(i * 2.6) * 0.03 + 0.012, SOUP + 0.03 + 0.002 * (i % 2), sin(i * 2.6) * 0.028 + 0.02)
		bit.rotation = Vector3(i * 0.9, 0, i * 0.5)
		food.add_child(bit)
	root.add_child(_steam())
	p.visual = root
	p.add_child(root)
	p.half = Vector3(WIDE, 0.1, WIDE)
	p.center = Vector3(0, 0.1, 0)
	p.hold_min = 0.95
	var shape := CollisionShape3D.new()
	var can := CylinderShape3D.new()
	can.radius = 0.165
	can.height = TALL
	shape.shape = can
	shape.position.y = TALL * 0.5
	p.add_child(shape)
	return p


# 何口か食べた姿
static func eat(p: Node3D, bites: int) -> void:
	var food: Node3D = p.visual.get_node("Food")
	var left := 1.0 - float(bites) / BITES
	var n := 0
	for c: Node3D in food.get_children():
		if c.name == "Soup":
			c.position.y = lerpf(0.066, SOUP, left)
			c.scale = Vector3(lerpf(0.72, 1.0, left), 1, lerpf(0.72, 1.0, left))
			c.visible = bites < BITES
			continue
		c.visible = float(n) / float(food.get_child_count() - 1) < left
		n += 1
	(p.visual.get_node("Steam") as GPUParticles3D).emitting = bites < BITES


# 岡持ち：銀色の箱に、上の取っ手。原点は、手の所
static func tray() -> Node3D:
	var out := Node3D.new()
	for row: Array in [[Vector3(0.30, 0.34, 0.24), Vector3(0, -0.27, 0), Color("c3c9cb")], [Vector3(0.312, 0.02, 0.252), Vector3(0, -0.105, 0), Color("979fa3")], [Vector3(0.312, 0.02, 0.252), Vector3(0, -0.435, 0), Color("979fa3")],
			[Vector3(0.24, 0.24, 0.006), Vector3(0, -0.27, 0.122), Color("dfe4e4")], [Vector3(0.075, 0.075, 0.008), Vector3(0, -0.27, 0.124), Color("b8372b")],
			[Vector3(0.022, 0.12, 0.022), Vector3(-0.12, -0.045, 0), Color("8a6a48")], [Vector3(0.022, 0.12, 0.022), Vector3(0.12, -0.045, 0), Color("8a6a48")], [Vector3(0.27, 0.028, 0.028), Vector3(0, 0.01, 0), Color("8a6a48")]]:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = row[0]
		mi.mesh = mesh
		mi.position = row[1]
		mi.material_override = _mat(row[2], 0.45)
		out.add_child(mi)
	return out


# 湯気：にじんだ丸が、ゆっくり昇りながら広がって薄れる
static func _steam() -> GPUParticles3D:
	var out := GPUParticles3D.new()
	out.name = "Steam"
	out.amount = 7
	out.lifetime = 1.9
	out.preprocess = 1.5
	out.position.y = SOUP + 0.03
	out.visibility_aabb = AABB(Vector3(-0.4, -0.1, -0.4), Vector3(0.8, 1.1, 0.8))
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	move.emission_sphere_radius = 0.09
	move.direction = Vector3.UP
	move.spread = 9.0
	move.initial_velocity_min = 0.16
	move.initial_velocity_max = 0.27
	move.gravity = Vector3(0, 0.05, 0)
	move.scale_min = 0.8
	move.scale_max = 1.25
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	move.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
	var fade_tex := GradientTexture1D.new()
	fade_tex.gradient = fade
	move.color_ramp = fade_tex
	out.process_material = move
	var quad := QuadMesh.new()
	quad.size = Vector2(0.24, 0.3)
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	var ball := Gradient.new()
	ball.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	soft.gradient = ball
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = soft
	quad.material = mat
	out.draw_pass_1 = quad
	return out


static func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


static func _disc(r: float, h: float, c: Color, rough: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = h
	mesh.radial_segments = 24
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = _mat(c, rough)
	return mi


static func _ring(r: float, thick: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = r - thick
	mesh.outer_radius = r + thick
	mesh.rings = 20
	mesh.ring_segments = 8
	mi.mesh = mesh
	mi.material_override = _mat(c, 0.55)
	return mi


static func _ball(r: float, c: Color, squash: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	mi.mesh = mesh
	mi.scale = squash
	mi.material_override = _mat(c, 0.6)
	return mi


# ろくろ：[半径, 高さ] の線を、ぐるりと回した形
static func _lathe(line: Array, c: Color, rough: float) -> MeshInstance3D:
	const SIDES := 36
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size() - 1:
		var a := Vector2(line[i][0], line[i][1])
		var b := Vector2(line[i + 1][0], line[i + 1][1])
		var d := (b - a).normalized()
		var out := Vector2(d.y, -d.x)
		for k in SIDES:
			var p := [TAU * k / SIDES, TAU * (k + 1) / SIDES]
			var v: Array = []
			for t: float in p:
				for q: Vector2 in [a, b]:
					v.append([Vector3(cos(t) * q.x, q.y, sin(t) * q.x), Vector3(cos(t) * out.x, out.y, sin(t) * out.x)])
			for j: int in [0, 1, 2, 2, 1, 3]:
				st.set_normal(v[j][1])
				st.add_vertex(v[j][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := _mat(c, rough)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	return mi
