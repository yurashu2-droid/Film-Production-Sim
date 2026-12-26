extends Node
## 場面が撮れた瞬間（「OK！」）の見せ方。各自の画面だけで、判定・通信・映画には何も足さない。
##   ・手元のモニターから、いま撮れたコマが飛び出す → 赤ペンで丸が付く → 依頼の板（左上）へ飛んで収まり、板がはずむ
##     （撮影現場で、使うテイクに丸を付ける習わし。テイク確認のフィルム ui/edit_desk.gd の赤丸と同じ印）
##   ・台本を読める人（場面を進められる人）にだけ出る。ほかの人は、撮影カメラの上に出る小さな合図で知る
##   ・コマが出せた時は、同じ事を言う「OK！」のメモは引っこめる（画面なしの確認では、今までどおりメモが出る）
const EditDesk := preload("res://scripts/ui/edit_desk.gd")
const FilmSet := preload("res://scripts/ui/film_set.gd")
const CREW_LAYER := 1 << 11           # 制作班だけに見える（撮影カメラには映らない）

var game: Node
var _print: Print
var _bump_t := -1.0                   # 依頼の板がはずみ始めてからの秒（-1＝はずんでいない）


func hook_core_event(n: String, a: Array) -> void:
	if n != "met" or game.replaying:
		return
	_camera_pop()
	if game.get("beats") != null and game.beats.active() and not game.directs():
		return
	_show(int(a[0]))


func _show(index: int) -> void:
	var hud: Node = game.hud
	var shot: Texture2D = hud._grab_frame(512)
	if shot == null:
		return
	if is_instance_valid(_print):
		_print.hurry()                    # 続けて撮れた：前のコマは、先に依頼の板へ
	var from := Rect2(hud.root.size * 0.5 - Vector2(320, 180), Vector2(640, 360))      # カメラをのぞいている時は、画面のまん中から
	if hud.take_monitor.visible:
		from = hud.take_monitor_view.get_global_rect()
	elif hud.monitor_box.visible:
		from = hud.monitor.get_global_rect()
	_print = Print.new()
	_print.shot = shot
	_print.words = hud.scene_name_only(str(hud.scene_titles()[index]))
	_print.from = from
	_print.goal = func() -> Vector2: return hud.order_panel.get_global_rect().get_center()
	_print.hold = Vector2(hud.root.size.x * 0.5, 252.0)
	_print.landed.connect(func() -> void: _bump_t = 0.0)
	hud.root.add_child(_print)
	hud.toast.visible = false
	hud._toast_t = 0.0


func _process(delta: float) -> void:
	if is_instance_valid(_print) and game.state != game.S.TAKE:
		_print.leave()                    # 撮り終わった：テイク確認のフィルムに、同じコマが並ぶ
	if _bump_t < 0.0:
		return
	_bump_t += delta
	var panel: Control = game.hud.order_panel
	panel.pivot_offset = panel.size * 0.5
	var push := exp(-8.0 * _bump_t) * cos(26.0 * _bump_t)
	panel.scale = Vector2(1.0 + 0.05 * push, 1.0 - 0.07 * push)      # 受け止めて、横へつぶれて、戻る
	if _bump_t > 0.7:
		_bump_t = -1.0
		panel.scale = Vector2.ONE


# 撮影カメラの上で、ぱっと弾ける合図（班の全員に見える）
func _camera_pop() -> void:
	var camera: Node3D = game.program_camera()
	if camera == null or camera.get("tally") == null or DisplayServer.get_name() == "headless":
		return
	var pop := CameraPop.new()
	game.add_child(pop)
	pop.global_position = (camera.tally as Node3D).global_position + Vector3(0, 0.05, 0)


# ---- 飛び出すコマ ----

class Print extends Control:
	signal landed
	const WIDE := 320.0
	const T_POP := 0.34            # 飛び出して、止まる
	const T_PEN := 0.40            # 赤ペンが丸を描き始める
	const T_PEN_END := 0.64
	const T_WORD := 0.68           # 「OK」が入る
	const T_BACK := 1.42           # 飛ぶ前に、少し反対へ引く
	const T_FLY := 1.56
	const T_LAND := 1.90
	const RED := Color("e8392d")

	var shot: Texture2D
	var words := ""
	var from: Rect2
	var hold: Vector2
	var goal: Callable
	var t := 0.0
	var _cell: Control
	var _gone := false
	var _said := {}

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 5
		_cell = EditDesk.Cell.new().setup(shot, true, 1, WIDE)
		_cell.pen = 0.0
		_cell.big = true
		_cell.size = _cell.custom_minimum_size
		_cell.pivot_offset = _cell.size * 0.5
		add_child(_cell)
		var name_l := FilmSet.label(words, 19, Color("f4ecd8"), "marker")
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.position = Vector2(0, _cell.size.y + 2.0)
		name_l.size = Vector2(_cell.size.x, 30)
		name_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
		name_l.add_theme_constant_override("outline_size", 6)
		_cell.add_child(name_l)
		_pose()

	func _process(delta: float) -> void:
		if _gone:
			modulate.a -= delta / 0.14
			if modulate.a <= 0.0:
				queue_free()
			return
		t += delta
		_once("shutter", 0.0, "ui_press", -6.0)
		_once("word", T_WORD + 0.05, "ui_select", -4.0)
		_once("fly", T_FLY, "whoosh_soft", -12.0)
		if t >= T_LAND:
			Sfx.play("pickup", null, -9.0)
			landed.emit()
			queue_free()
			return
		_pose()

	func _once(key: String, at: float, sound: String, db: float) -> void:
		if t >= at and not _said.has(key):
			_said[key] = true
			Sfx.play(sound, null, db)

	func hurry() -> void:
		t = maxf(t, T_BACK)

	func leave() -> void:
		_gone = true

	func _pose() -> void:
		var small := from.size.x / WIDE
		var at := hold
		var grow := Vector2.ONE
		var turn := deg_to_rad(-3.0)
		if t < T_POP:
			# モニターの大きさから、弧を描いて飛び出す。速い間は進む向きに伸び、着いたら行き過ぎてから戻る
			var k := t / T_POP
			var go := 1.0 - pow(1.0 - k, 3.0)
			var a := from.get_center()
			var via := Vector2(lerpf(a.x, hold.x, 0.35), minf(a.y, hold.y) - 70.0)
			at = a.lerp(via, go).lerp(via.lerp(hold, go), go)
			var over := 1.0 + 0.16 * sin(PI * clampf((k - 0.45) / 0.55, 0.0, 1.0))
			var s := lerpf(small, 1.0, go) * over
			var pull := 0.16 * sin(PI * clampf(k * 1.3, 0.0, 1.0))
			grow = Vector2(s * (1.0 - pull * 0.6), s * (1.0 + pull))
			turn = deg_to_rad(lerpf(0.0, -3.0, go) + 9.0 * sin(PI * k))
		elif t < T_BACK:
			# 赤ペンに押されて傾き、「OK」が入る所でつぶれて戻る
			var pen := clampf((t - T_PEN) / (T_PEN_END - T_PEN), 0.0, 1.0)
			turn += deg_to_rad(2.2) * sin(TAU * pen) * (1.0 - pen * 0.3)
			var hit := t - (T_WORD + 0.05)
			if hit > 0.0:
				var q := exp(-9.0 * hit) * cos(30.0 * hit)
				grow = Vector2(1.0 + 0.07 * q, 1.0 - 0.09 * q)
				turn += deg_to_rad(-2.5) * (1.0 - exp(-14.0 * hit))
			at.y += 3.0 * sin((t - T_POP) * 3.0)
		else:
			var to: Vector2 = goal.call()
			var away := (hold - to).normalized()
			turn = deg_to_rad(-5.5)
			if t < T_FLY:
				var b := (t - T_BACK) / (T_FLY - T_BACK)
				b = b * b * (3.0 - 2.0 * b)
				at = hold + away * 26.0 * b
				grow = Vector2(1.0 - 0.06 * b, 1.0 + 0.05 * b)
				turn += deg_to_rad(5.0) * b
			else:
				var k := (t - T_FLY) / (T_LAND - T_FLY)
				var go := k * k
				var a := hold + away * 26.0
				var via := Vector2(lerpf(a.x, to.x, 0.55), minf(a.y, to.y) - 60.0)
				at = a.lerp(via, go).lerp(via.lerp(to, go), go)
				var s := lerpf(1.0, 0.22, go)
				grow = Vector2(s * (0.94 + 0.22 * sin(PI * k)), s * 1.05)
				turn = deg_to_rad(lerpf(-0.5, -16.0, go))
				modulate.a = clampf((1.0 - k) / 0.12, 0.0, 1.0)
		_cell.scale = grow
		_cell.rotation = turn
		_cell.position = at - _cell.size * 0.5
		_cell.flash = clampf(1.0 - t / 0.16, 0.0, 1.0)
		var p := clampf((t - T_PEN) / (T_PEN_END - T_PEN), 0.0, 1.0)
		_cell.pen = p * p * (3.0 - 2.0 * p)
		_cell.word = clampf((t - T_WORD) / 0.09, 0.0, 1.0)
		_cell.queue_redraw()


# ---- 撮影カメラの上の合図：短い線が、まわりへ弾けて消える ----

class CameraPop extends Node3D:
	const LIFE := 0.5
	var t := 0.0
	var _rays: Array[MeshInstance3D] = []

	func _ready() -> void:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("7be08f")
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		for i in 7:
			var ray := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.03, 0.16 if i % 2 == 0 else 0.10, 0.03)
			ray.mesh = box
			ray.material_override = mat
			ray.layers = CREW_LAYER
			ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(ray)
			_rays.append(ray)
		_pose()

	func _process(delta: float) -> void:
		t += delta
		if t >= LIFE:
			queue_free()
			return
		_pose()

	func _pose() -> void:
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam != null:
			global_basis = cam.global_basis.orthonormalized()
		var k := t / LIFE
		var go := 1.0 - pow(1.0 - k, 3.0)
		for i in _rays.size():
			var a := lerpf(-1.25, 1.25, float(i) / float(_rays.size() - 1))      # 上半分へ扇の形に
			var dir := Vector3(sin(a), cos(a), 0.0)
			var ray := _rays[i]
			ray.position = dir * (0.10 + 0.30 * go)
			ray.rotation = Vector3(0, 0, -a)
			var thin := 1.0 - k
			ray.scale = Vector3(thin, maxf(0.02, sin(PI * pow(k, 0.55))), thin)      # 伸びてから、外の端へ縮む
