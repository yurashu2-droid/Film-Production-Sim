extends TextureRect
## モニターの画面を開いている間の、見物人の後ろ頭（映画館の前の席のように、画面の下のふちに並ぶ）。
## 画面を開くと、後ろに集まった人が見えなくなるので、同じ人の人形（onlooker.gd）を、うしろ姿で並べる。
##   立っている人は高く、座った人（もう帰らない人）は低い。驚くと跳ね、疑うと首をかしげ、帰る人は下へ沈む。
## 数や動きは、現場の人形（features/onlookers.gd の people）を写すだけ。ここでは何も決めない
const Onlooker := preload("res://scripts/onlooker.gd")
const HIGH := 0.96                 # 映す高さ（m）
const HEAD_TOP := 0.80             # 立っている人の、頭のてっぺん（下のふちから。m）
const SIT_DOWN := 0.25             # 座った人は、これだけ低い
const RISE := 5.5                  # せり上がる・沈む速さ

var view: SubViewport
var eye: Camera3D
var row: Array = []                # [{"src": 現場の人形, "node": うしろ姿, "y": いまの高さ, "top": 立った時の高さ, "out": 帰る途中}, ...]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	eye = Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = HIGH
	eye.position = Vector3(0, HIGH * 0.5, 4.0)
	view.add_child(eye)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8b95ad")
	env.ambient_light_energy = 0.55
	eye.environment = env
	# 画面の光：向こう側の、少し上から（頭のふちだけが明るい）
	var glow := DirectionalLight3D.new()
	glow.light_color = Color("fff1dc")
	glow.light_energy = 2.6
	view.add_child(glow)
	glow.look_at_from_position(Vector3(0, 1.6, -2.0), Vector3(0, 0.6, 0.0))
	# こちら側の、部屋のうす明かり（背中の柄が、かろうじて見える）
	var room := DirectionalLight3D.new()
	room.light_color = Color("a9b8d8")
	room.light_energy = 0.35
	view.add_child(room)
	room.look_at_from_position(Vector3(-1.5, 2.0, 3.0), Vector3(0, 0.6, 0.0))
	texture = view.get_texture()


func show_row(on: bool) -> void:
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if on else SubViewport.UPDATE_DISABLED
	if not on:
		for one: Dictionary in row:
			(one["node"] as Node).queue_free()
		row = []


# 現場の人形に合わせる（画面を開いている間、毎コマ）
func mirror(people: Array, delta: float) -> void:
	if view.size != Vector2i(size) and size.x > 8.0:
		view.size = Vector2i(size)
	var here: Array = people.map(func(p: Dictionary) -> Node: return p["node"])
	for one: Dictionary in row:
		if one["src"] not in here:
			one["out"] = true
	for p: Dictionary in people:
		if row.any(func(o: Dictionary) -> bool: return is_same(o["src"], p["node"])):
			continue
		row.append(_seat(p["node"]))
	for one: Dictionary in row:
		var node: Node3D = one["node"]
		var src: Variant = one["src"]
		var goal := -0.15 - float(one["top"])
		if not bool(one["out"]) and is_instance_valid(src):
			goal = -SIT_DOWN if src.seated else 0.0
			node.lean = src.lean * 0.5
			node.doubt = src.doubt
			if float(src._hop_t) >= 0.0 and float(one["hop"]) < 0.0:
				node.hop()
			one["hop"] = float(src._hop_t)
			if float(src._slump_t) >= 0.0 and float(one["slump"]) < 0.0:
				node.slump()
			one["slump"] = float(src._slump_t)
		# せり上がりは、行き過ぎて戻る（ばね）
		one["v"] = float(one["v"]) + ((goal - float(one["y"])) * 90.0 - float(one["v"]) * 11.0) * minf(delta, 0.033)
		one["y"] = float(one["y"]) + float(one["v"]) * minf(delta, 0.033)
		if bool(one["out"]) and float(one["y"]) < -0.9:
			node.queue_free()
			one["gone"] = true
		node.position = Vector3(float(one["x"]), float(one["base"]) + float(one["y"]), float(one["z"]))
		node.goal = node.global_position
	row = row.filter(func(o: Dictionary) -> bool: return not o.has("gone"))


func _seat(src: Node3D) -> Dictionary:
	var node: Node3D = Onlooker.new()
	view.add_child(node)
	node.setup(int(src._k))
	node._shade.visible = false
	# 真ん中から、左右へ交互に。1人おきに手前の列（少し低い）
	var used: Array = row.map(func(o: Dictionary) -> int: return int(o["n"]))
	var n := 0
	while n in used:
		n += 1
	var side := -1.0 if n % 2 == 0 else 1.0
	var x := side * (0.17 + 0.235 * float(n / 2)) + sin(float(n) * 5.3) * 0.03
	var near := (n / 2) % 2 == 1
	var tall: float = float(node._d.neck) + float((node._d.head as Vector3).y) * 2.0
	var top := HEAD_TOP - (0.13 if near else 0.0) + sin(float(n) * 2.7) * 0.05
	var one := {"src": src, "node": node, "n": n, "x": x, "z": 0.5 if near else 0.0, "base": top - tall, "top": top, "y": -1.0, "v": 0.0, "out": false, "hop": -1.0, "slump": -1.0}
	node.position = Vector3(x, top - tall - 1.0, float(one["z"]))
	node.goal = node.global_position
	node.watch = Vector3(x * 0.6, 1.0, -6.0)
	node.rotation.y = PI
	return one
