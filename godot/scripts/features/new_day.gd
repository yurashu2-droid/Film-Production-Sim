extends Node
## 次の日へ移る時の見せ方：昔の映画の場面転換「アイリス」（丸く閉じて、丸く開く）。各自の画面だけ。
##   ・精算の画面が、段ボールを丸く切り抜いた穴の形に閉じる（最後に、人の所で少し止まる）
##   ・暗い中に「2日目」。電話の音などは、暗いうちから聞こえている（絵より音が先に入る）
##   ・朝の会社が、自分の所から丸く開く
## 遊びの進みは待たせない（開く前に歩いてもよい）。キーかマウスを押すと、すぐ開く。
## 精算の画面は、移る前に出ていた絵を1枚控えて使うので、ホストの進め方には手を入れない
const FilmSet := preload("res://scripts/ui/film_set.gd")
const LAYER := 60
const OUT_SMALL := 0.32          # 小さい丸まで閉じる
const OUT_HOLD := 0.54           # そこで止まる
const OUT_END := 0.66            # 閉じきる
const WORD_AT := 0.80
const IN_START := 1.62
const IN_SMALL := 1.78           # 小さい丸まで開く
const IN_HOLD := 2.02
const IN_END := 2.44
const OPEN := 1.35               # 画面の角まで開いた大きさ（画面の高さを1として）
const SMALL := 0.17

const IRIS := "shader_type canvas_item;
uniform vec2 center = vec2(0.5, 0.6);
uniform float radius = 1.0;
uniform float aspect = 1.78;
uniform float turn = 0.0;
void fragment() {
	vec2 d = (UV - center) * vec2(aspect, 1.0);
	// 手で切り抜いた丸：角の少し立った十四角形と、小さな切り損ね
	float a = atan(d.y, d.x) + turn;
	float side = 6.2831853 / 14.0;
	float k = cos(side * 0.5) / cos(mod(a, side) - side * 0.5);
	float cut = radius * (mix(1.0, k, 0.75) + 0.010 * sin(a * 5.0 + 1.3) + 0.006 * sin(a * 11.0));
	float r = length(d);
	float px = fwidth(r);
	float rim = 0.016 * smoothstep(0.0, 0.05, radius);
	// 切り口：段ボールの色と、波の筋
	float wave = 0.80 + 0.20 * step(0.5, fract(a * 26.0));
	vec3 board = mix(vec3(0.62, 0.45, 0.28) * wave, vec3(0.012, 0.011, 0.014), smoothstep(cut + rim - px, cut + rim + px, r));
	COLOR = vec4(board, smoothstep(cut - px, cut + px, r));
	if (radius <= 0.0005) COLOR = vec4(0.012, 0.011, 0.014, 1.0);
}"

var game: Node
var t := -1.0                    # 始まってからの秒（-1＝出ていない）
var _day := 0
var _phase := 0
var _layer: CanvasLayer
var _last: TextureRect           # 移る前の画面
var _iris: ColorRect
var _word: Label
var _said := {}


func _process(delta: float) -> void:
	var flow: Node = game.production if game != null else null
	if flow == null:
		return
	if int(flow.phase) == 0 and _phase == 5 and int(flow.day) == _day + 1:
		start(int(flow.day))
	_day = int(flow.day)
	_phase = int(flow.phase)
	if t < 0.0:
		return
	t += minf(delta, 0.05)          # 朝の用意で1コマ重くなっても、閉じる動きをとばさない
	_pose()
	if t >= IN_END:
		_layer.queue_free()
		_layer = null
		t = -1.0


func _input(event: InputEvent) -> void:
	if t > 0.4 and t < IN_START and event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton):
		t = IN_START


func start(day: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = CanvasLayer.new()
	_layer.name = "NewDay"
	_layer.layer = LAYER
	add_child(_layer)
	# いま画面に出ているのは、まだ前のコマ（精算の画面）
	_last = TextureRect.new()
	_last.set_anchors_preset(Control.PRESET_FULL_RECT)
	_last.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_last.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_last.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	_layer.add_child(_last)
	_iris = ColorRect.new()
	_iris.set_anchors_preset(Control.PRESET_FULL_RECT)
	_iris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = IRIS
	_iris.material = mat
	_layer.add_child(_iris)
	_word = FilmSet.label("%d日目" % day, 92, Color("f4ecd8"), "mincho")
	_word.set_anchors_preset(Control.PRESET_FULL_RECT)
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_word)
	t = 0.0
	_said = {}
	_pose()


func _once(key: String, at: float, sound: String, db: float) -> void:
	if t >= at and not _said.has(key):
		_said[key] = true
		Sfx.play(sound, null, db)


func _pose() -> void:
	_once("close", 0.0, "whoosh_soft", -8.0)
	_once("word", WORD_AT, "clap", -9.0)
	_once("open", IN_HOLD, "whoosh_soft", -10.0)
	_last.visible = t < OUT_END
	var view := get_viewport().get_visible_rect().size
	var mat: ShaderMaterial = _iris.material
	mat.set_shader_parameter("aspect", view.x / maxf(view.y, 1.0))
	mat.set_shader_parameter("radius", _radius())
	mat.set_shader_parameter("turn", t * 0.5)
	var center := Vector2(0.5, 0.63)          # 精算の画面で、自分が立っている所
	if t >= OUT_END:
		center = _me_on_screen(view)
	mat.set_shader_parameter("center", center)
	# 字：フィルムの送りで、少しだけ揺れる（1秒に12コマ）
	var on := t >= WORD_AT and t < IN_START
	_word.visible = on
	if on:
		var beat := floorf(t * 12.0)
		_word.pivot_offset = view * 0.5
		_word.position = Vector2(1.6 * sin(beat * 2.3), 2.2 * sin(beat * 3.7))
		var hit := t - WORD_AT
		var q := exp(-13.0 * hit) * cos(30.0 * hit)
		_word.scale = Vector2(1.0 + 0.10 * q, 1.0 - 0.12 * q)


func _radius() -> float:
	if t < OUT_SMALL:
		var k := t / OUT_SMALL
		return lerpf(OPEN, SMALL, 1.0 - pow(1.0 - k, 2.2))
	if t < OUT_HOLD:
		return SMALL + 0.022 * sin(PI * (t - OUT_SMALL) / (OUT_HOLD - OUT_SMALL))      # 少しゆるんでから
	if t < OUT_END:
		var k := (t - OUT_HOLD) / (OUT_END - OUT_HOLD)
		return SMALL * (1.0 - k * k)
	if t < IN_START:
		return 0.0
	if t < IN_SMALL:
		var k := (t - IN_START) / (IN_SMALL - IN_START)
		return SMALL * (1.0 - pow(1.0 - k, 3.0)) * (1.0 + 0.18 * sin(PI * k))
	if t < IN_HOLD:
		return SMALL - 0.020 * sin(PI * 0.5 * (t - IN_SMALL) / (IN_HOLD - IN_SMALL))    # 開く前に、少しちぢむ
	var k := clampf((t - IN_HOLD) / (IN_END - IN_HOLD), 0.0, 1.0)
	return lerpf(SMALL - 0.020, OPEN, k * k)


# 自分の頭のあたりが、画面のどこか（0〜1）
func _me_on_screen(view: Vector2) -> Vector2:
	var me: Node3D = game.local_player()
	var cam := get_viewport().get_camera_3d()
	if me == null or cam == null or cam.is_position_behind(me.global_position + Vector3(0, 1.3, 0)):
		return Vector2(0.5, 0.55)
	var at := cam.unproject_position(me.global_position + Vector3(0, 1.3, 0)) / view
	return at.clamp(Vector2(0.2, 0.25), Vector2(0.8, 0.8))
