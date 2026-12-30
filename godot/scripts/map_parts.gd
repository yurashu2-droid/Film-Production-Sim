extends RefCounted
## 地図の大きな部品（倉庫・商店街の書割・貨車の物置など）を置く。
##   ・形は Blender のスクリプトで作った GLB（assets/stage/places/。元は source/）。1つにまとまっているので描画が軽い
##   ・当たり判定は map_shapes.gd の表（形の書き方は prop_shapes.gd と同じ。倍率はいつも 1）
##   ・GLB の正面は +Z。床に置く物は原点が床のまん中
##   ・<名前>_kage.webp は焼いた影の絵（source/dougu/yaku.py）。全部の色に掛け、ざらつきと汚れは place_paint.gdshader で足す
##   ・GLB の色は、焼く時に頂点の色へまとめてある（材質 nuri）。描く回数を減らすため
##   ・名前の決まり：材質 mado … 外の光で光る窓（夜は暗い） ／ akari… 半透明の明かり取り ／ garasu… 向こうが見える窓ガラス ／ yane… 影を落とさない屋根（中のスタジオを暗くしない。事務所だけは置く側で影を戻す）
const Shapes := preload("res://scripts/map_shapes.gd")
const PropShapes := preload("res://scripts/prop_shapes.gd")
const PATH := "res://assets/stage/places/%s.glb"
const KAGE := "res://assets/stage/places/%s_kage.webp"
const PAINT := preload("res://shaders/place_paint.gdshader")
const SHAFT := preload("res://shaders/light_shaft.gdshader")
const DAY_WINDOW := preload("res://shaders/day_window.gdshader")
const WEAR := {"sora_kakiwari": 0.35}      # 汚れとざらつきの強さ（書いていない物は 1）
# 街の建物の塗り替え：[主な壁 kabe, 2番目 obi]。何番目の色を使うかは place() の look（0 は元の色）
const REPAINT := [[], ["c9b48f", "7d5a4a"], ["a9b7a4", "8a5b45"], ["b9a7a0", "4f6d74"]]
static var _painted := {}
static var _grain: Texture2D


static func has(part: String) -> bool:
	return Shapes.TABLE.has(part)


# size：大きさ（当たり判定も合わせる）
static func place(parent: Node3D, part: String, at: Vector3, yaw := 0.0, solid := true, shadow := true, look := 0, size := 1.0) -> Node3D:
	var root := StaticBody3D.new() if solid else Node3D.new()
	root.name = "Place_" + part
	root.add_to_group("place_" + part)          # 仕組みが、置いてある場所を探せるように（楽屋の車など）
	root.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	if solid:
		(root as StaticBody3D).collision_layer = 1
		(root as StaticBody3D).collision_mask = 0
	parent.add_child(root)
	if not has(part):
		push_warning("地図の部品がまだ無い: " + part)
		return root
	var model := (load(PATH % part) as PackedScene).instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * size
	root.add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		_paint(mesh, part, look)
		if not shadow or String(mesh.name).begins_with("yane"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if String(mesh.name).begins_with("akari"):
			mesh.material_override = _skylight()
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if String(mesh.name).begins_with("garasu"):
			mesh.material_override = _glass()
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if solid:
		for row: Array in Shapes.TABLE[part]:
			PropShapes.add(root, row, size)
	return root


# 夜に効く、影なしの小さな灯り（街灯・看板の照明）。昼はほとんど見えない
static func lamp(parent: Node3D, at: Vector3, reach: float, power := 1.2, color := Color(1.0, 0.80, 0.52)) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = power
	light.omni_range = reach
	light.omni_attenuation = 1.3
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 70.0
	light.distance_fade_length = 20.0
	parent.add_child(light)


# 屋根の明かり取りから床へ差す光の筋（昼だけ見える）。spots：[上の口の x, z, 幅, 板の向き]。板の向きは日の向き（stage.gd の作業の光）に合わせる
static func shafts(parent: Node3D, top_y: float, floor_y: float, spots: Array) -> void:
	var down := (Basis.from_euler(Vector3(deg_to_rad(-58.0), deg_to_rad(32.0), 0.0)) * Vector3.FORWARD).normalized()
	var mat := ShaderMaterial.new()
	mat.shader = SHAFT
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spot: Vector4 in spots:
		var top := Vector3(spot.x, top_y, spot.y)
		var foot := top + down * ((top_y - floor_y) / -down.y)
		for turn: float in [spot.w, spot.w + PI * 0.5]:
			var side := Vector3(cos(turn), 0, sin(turn)) * spot.z * 0.5
			var n := side.cross(down).normalized()
			var quad := [[top - side, Vector2(0, 0)], [top + side, Vector2(1, 0)], [foot + side, Vector2(1, 1)], [foot - side, Vector2(0, 1)]]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(n)
				st.set_uv(quad[k][1])
				st.add_vertex(quad[k][0])
	var mi := MeshInstance3D.new()
	mi.name = "LightShafts"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


# 1色ずつの材質を、焼いた影と汚れの付いた塗りへ替える（光る色はそのまま）。同じ部品を何度置いても、材質は使い回す
static func _paint(mesh: MeshInstance3D, part: String, look := 0) -> void:
	if not ResourceLoader.exists(KAGE % part) or String(mesh.name).begins_with("akari"):
		return
	for i in mesh.mesh.get_surface_count():
		var from := mesh.mesh.surface_get_material(i) as BaseMaterial3D
		if from == null:
			continue
		var key := "%s/%s" % [part, from.resource_name]
		if from.resource_name == "mado":      # 外の光で光る窓
			if not _painted.has(key):
				var pane := ShaderMaterial.new()
				pane.shader = DAY_WINDOW
				pane.set_shader_parameter("tint", from.albedo_color)
				_painted[key] = pane
			mesh.set_surface_override_material(i, _painted[key])
			continue
		if from.emission_enabled:
			continue
		var tint := from.albedo_color
		var other: Array = REPAINT[look % REPAINT.size()]
		if not other.is_empty() and from.resource_name in ["kabe", "obi"]:
			tint = Color(other[0 if from.resource_name == "kabe" else 1])
			key += str(look)
		if not _painted.has(key):
			var m := ShaderMaterial.new()
			m.shader = PAINT
			m.set_shader_parameter("tint", tint)
			m.set_shader_parameter("by_vertex", from.resource_name == "nuri")
			m.set_shader_parameter("rough", from.roughness)
			m.set_shader_parameter("metal", from.metallic)
			m.set_shader_parameter("kage", load(KAGE % part))
			m.set_shader_parameter("grain", _noise())
			m.set_shader_parameter("wear", WEAR.get(part, 1.0))
			_painted[key] = m
		mesh.set_surface_override_material(i, _painted[key])


# 部品と同じ塗りを、床などの1色の面に使う（Look.Batch へは Look.Tint.new(…) で渡す）
static func plain_paint(color: Color, rough := 0.85, wear := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAINT
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("grain", _noise())
	m.set_shader_parameter("wear", wear)
	return m


static func _noise() -> Texture2D:
	if _grain == null:
		var n := FastNoiseLite.new()
		n.seed = 5
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.012
		n.fractal_octaves = 5
		n.fractal_gain = 0.55
		var img := n.get_seamless_image(512, 512)
		img.generate_mipmaps()
		_grain = ImageTexture.create_from_image(img)
	return _grain


# 明かり取りの、少しくもった板。日は通す（影を落とさない）
static func _glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.84, 0.88, 0.16)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.metallic_specular = 0.7
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED      # 街灯や月の照り返しで、中の物が白く飛ばないように（空の映りこみは残る）
	return m


static func _skylight() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.80, 0.90, 0.92, 0.30)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.35
	return m
