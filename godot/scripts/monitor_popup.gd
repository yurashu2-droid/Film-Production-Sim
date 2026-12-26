extends CanvasLayer
# モニター係の作業画面。切り替えの権限はホストが管理する。
#   大きい絵＝採用中のカメラ。右の3つ＝3台の絵（赤い枠が採用中）。1・2・3 か、クリックで切り替える。
#   カメラを何かに貼ってあれば、その名前（大岩・顔・背中……）を出す（features/tape_cam.gd）。
#   下のふちに、集まった見物人の後ろ頭が並ぶ（ui/front_row.gd）。
# 見た目は 2026-12-27 に作り直した（黒縁の板と小さい字 → 絵を大きく、字は少なく）
const UI := preload("res://scripts/ui/ui_theme.gd")
const FrontRow := preload("res://scripts/ui/front_row.gd")
# 場面の列を持つ依頼（production_beats.gd）：枠の印（場面のランプ・フィルムの目盛り）と、場面を進める合図
const MonitorMarks := preload("res://scripts/ui/monitor_marks.gd")
const CUE_NAMES := ["演技の合図", "爆発の合図", "再会の合図"]
const PAGE_NAMES := ["次の場面へ", "もう一度", ""]
const NO_BOOK := "場面を進めるには、台本をそばに置く"
var game: Node
var opened := false
var root: Control
var title: Label
var status: Label
var program: TextureRect
var previews: Array[TextureRect] = []
var frames: Array[Panel] = []
var choices: Array[Button] = []
var cues: Array[Button] = []
var control_button: Button
var close_button: Button
var hint: Control
var marks: Control
var crowd_row: TextureRect
var _shown := -1                   # いま大きく出しているカメラ
var _punch := 0.0                  # 切り替えた瞬間の、小さな弾み（1 → 0）
var _previous_mouse := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.032, 0.038, 0.93)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	title = UI.label("", 22, UI.CLAP_WHITE, "bold")
	root.add_child(title)
	status = UI.label("", 15, UI.MUTED)
	root.add_child(status)
	program = _image(root)
	for i in 3:
		var button := Button.new()
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.set_meta("own_sfx", true)
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.pressed.connect(func() -> void: _cut(i))
		root.add_child(button)
		choices.append(button)
		var preview := _image(button)
		previews.append(preview)
		var frame := Panel.new()
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(frame)
		frames.append(frame)
		var number := UI.label(str(i + 1), 30, UI.CLAP_WHITE, "display")
		number.name = "Number"
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		number.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
		number.add_theme_constant_override("shadow_offset_x", 0)
		number.add_theme_constant_override("shadow_offset_y", 2)
		button.add_child(number)
		var caption := UI.label("", 16, UI.CLAP_WHITE, "bold")
		caption.name = "Caption"
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		caption.add_theme_constant_override("shadow_offset_x", 0)
		caption.add_theme_constant_override("shadow_offset_y", 1)
		button.add_child(caption)
	crowd_row = FrontRow.new()
	root.add_child(crowd_row)
	for i in 3:
		var button := _button(CUE_NAMES[i], "tape" if i == 0 else "slate")
		button.pressed.connect(func() -> void: game.h_monitor_cue.rpc_id(1, i + 1))
		cues.append(button)
	control_button = _button("切り替えを代わる", "slate")
	control_button.pressed.connect(func() -> void: game.h_monitor_control.rpc_id(1, true))
	close_button = Button.new()
	close_button.flat = true
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.text = "閉じる"
	close_button.add_theme_font_override("font", UI.fnt("bold"))
	close_button.add_theme_font_size_override("font_size", 16)
	close_button.add_theme_color_override("font_color", UI.MUTED)
	close_button.add_theme_color_override("font_hover_color", UI.CLAP_WHITE)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		close_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	close_button.pressed.connect(func() -> void: set_open(false))
	root.add_child(close_button)
	hint = UI.key_item("T カット", 15)
	root.add_child(hint)
	marks = MonitorMarks.new()
	marks.visible = false
	root.add_child(marks)


func _button(text: String, kind: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	UI.style_button(button, kind, 17, 40)
	root.add_child(button)
	return button


func _image(parent: Control) -> TextureRect:
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


func _cut(which: int) -> void:
	if game.camera_switcher.operator_peer == Net.my_id() and which != game.camera_switcher.index():
		Sfx.play("ui_press", null, -4.0)
	game.h_camera_cut.rpc_id(1, which)


func set_open(on: bool) -> void:
	if on == opened: return
	opened = on
	root.visible = on
	_shown = -1
	crowd_row.show_row(on)
	if on: _previous_mouse = Input.mouse_mode
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif game.camera_switcher.allowed():
		Input.mouse_mode = _previous_mouse
	game.h_monitor_control.rpc_id(1,on)

func state_changed() -> void:
	if not opened: return
	if game.camera_switcher.allowed():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		set_open(false)

func handle_input(event: InputEvent) -> bool:
	if not opened: return false
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			set_open(false)
			return true
		return event.button_index != MOUSE_BUTTON_LEFT
	if event is InputEventKey:
		if event.pressed and not event.echo:
			match event.keycode:
				KEY_ESCAPE: set_open(false)
				KEY_1,KEY_2,KEY_3: _cut(event.keycode-KEY_1)
				_:
					if event.physical_keycode == Keybinds.code("cut") and game.state == game.S.TAKE: game.h_monitor_stop.rpc_id(1)
		return true
	return event is InputEventMouseMotion


# そのカメラの呼び名：貼ってあれば、貼った物の名前。そうでなければ「カメラ A」
func name_of(i: int) -> String:
	var tape: Node = game.hooks.feature("tape_cam") if game.get("hooks") != null else null
	var on: String = tape.name_of(game.camera_switcher.cameras[i]) if tape != null else ""
	return on if on != "" else "カメラ %s" % ["A", "B", "C"][i]


func _process(delta: float) -> void:
	if not opened: return
	var switcher: Node = game.camera_switcher
	if not switcher.allowed() or not switcher.nearby(game.local_player()):
		set_open(false)
		return
	var own: bool = switcher.operator_peer == Net.my_id()
	var rolling: bool = game.state == game.S.TAKE and not game.take_held()
	title.text = "● REC" if rolling else "STANDBY"
	UI.recolor(title, UI.STAMP_RED if rolling else UI.MUTED)
	status.text = "" if own else ("ほかの人が切り替えています" if switcher.operator_peer != 0 else "")
	program.texture = game.program_camera().view.get_texture()
	if _shown != int(switcher.index()):
		_punch = 0.0 if _shown < 0 else 1.0
		_shown = int(switcher.index())
		for i in 3:
			frames[i].add_theme_stylebox_override("panel", _frame(i == _shown))
	_punch = maxf(0.0, _punch - delta * 6.0)
	for i in 3:
		previews[i].texture = switcher.cameras[i].view.get_texture()
		previews[i].modulate = Color.WHITE if i == _shown else Color(0.72, 0.72, 0.74)
		choices[i].disabled = not own
		choices[i].get_node("Caption").text = name_of(i)
	var paging: bool = game.beats != null and game.beats.active()
	var names := _cue_names(paging)
	# 場面を進められるのは、台本を読める人だけ。知らせ（toast）はこの画面の裏に隠れるので、押す前にここで言う
	var reads: bool = not paging or game.directs()
	if own and not reads:
		status.text = NO_BOOK
	if game.hud.toast.visible:
		status.text = game.hud.toast_label.text          # 知らせ。ふだんの場所は、この画面の裏に隠れる
	for i in cues.size():
		cues[i].text = names[i]
		cues[i].visible = names[i] != "" and own and reads
		cues[i].disabled = not own
	marks.visible = paging
	if paging:
		marks.set_marks(game.beats.lamps(), game.beats.film_frac())
	control_button.visible = not own
	control_button.disabled = switcher.operator_peer != 0
	_layout()
	var crowd: Node = game.hooks.feature("onlookers")
	crowd_row.mirror(crowd.people if crowd != null else [], delta)


# 合図の名前。カット割りの依頼（production_beats.gd の cut_mode）の本番では、場転の間は「アクション」、回している間は「カット」
func _cue_names(paging: bool) -> Array:
	if not paging:
		return CUE_NAMES
	if game.state == game.S.TAKE and game.beats.cut_mode():
		return ["アクション", "", ""] if game.beats.holding else ["カット", "もう一度", ""]
	return PAGE_NAMES


func _frame(on: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = UI.STAMP_RED
	s.set_border_width_all(4 if on else 0)
	return s


func _place(control: Control, at: Vector2, extent: Vector2) -> void:
	control.position = at
	control.size = extent


func _layout() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var gap := 20.0
	var top := 52.0
	var side_w := clampf(screen.x * 0.215, 200.0, 420.0)
	var main_w := minf(screen.x - side_w - gap * 3.0, (screen.y - top - 96.0) * 16.0 / 9.0)
	var left := (screen.x - main_w - side_w - gap) * 0.5
	var main_h := main_w * 9.0 / 16.0
	var thumb_h := side_w * 9.0 / 16.0
	_place(title, Vector2(left, 14), Vector2(300, 28))
	_place(status, Vector2(left + 130, 19), Vector2(main_w - 130, 24))
	_place(program, Vector2(left, top), Vector2(main_w, main_h))
	var x := left + main_w + gap
	_place(close_button, Vector2(x + side_w - 76, 12), Vector2(76, 30))
	for i in 3:
		var box := Vector2(side_w, thumb_h)
		var grow := 6.0 * sin(_punch * PI) if i == _shown else 0.0       # 切り替えた瞬間だけ、少しふくらむ
		_place(choices[i], Vector2(x, top + i * (thumb_h + 12.0)) - Vector2.ONE * grow * 0.5, box + Vector2.ONE * grow)
		_place(previews[i], Vector2.ZERO, choices[i].size)
		_place(frames[i], Vector2.ZERO, choices[i].size)
		_place(choices[i].get_node("Number"), Vector2(12, 4), Vector2(40, 40))
		_place(choices[i].get_node("Caption"), Vector2(12, thumb_h - 32), Vector2(side_w - 24, 24))
	var y := top + 3.0 * (thumb_h + 12.0) + 4.0
	_place(marks, Vector2(x, y), Vector2(side_w, 14))
	y += 28.0
	var shown: Array = cues.filter(func(b: Button) -> bool: return b.visible)
	for i in shown.size():
		_place(shown[i], Vector2(x + float(i) * (side_w + 10.0) / float(shown.size()), y), Vector2((side_w - 10.0 * float(shown.size() - 1)) / float(shown.size()), 40))
	_place(control_button, Vector2(x, y), Vector2(side_w, 40))
	hint.position = Vector2(x, y + 54.0)
	var row_h := minf(220.0, screen.y * 0.3)
	_place(crowd_row, Vector2(left, screen.y - row_h), Vector2(main_w, row_h))
