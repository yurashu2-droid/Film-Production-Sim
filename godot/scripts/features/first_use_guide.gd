extends Node
## 自分が初めて触れた道具だけを、いま試せる操作と一緒にバズ山が案内する。

const Keys := preload("res://scripts/keybinds.gd")
const Cast := preload("res://scripts/production_cast.gd")
const SAVE := "user://buzzyama_lessons.cfg"
const CREW_LAYER := 1 << 11
const TIP_TIME := 5.2
const READ_TIME := 2.2
const TIP_GAP := 1.1
const LOOK_TIME := 0.72
const DEPART_TIME := 2.6     # 出発の仕方は、荷台の前で手が止まってから（1つ積むたびに割り込まない）
const ARRIVAL_TIME := 2.8
const DESK_TIME := 9.0       # 依頼を受けてから、これだけ台本に触らなければ、台本のある所を言う
const CAST_LINE := "Y で、これの役を決めます。\n似ていなくても、映れば、それに見えます"
const DESK_LINE := "まず、机の台本です。\n持って F で、読めます"
const ACTORS_LINE := "役者が、まだいません。\n手ぶらで Y で自分が、パネルを持って Y で板が、出ます"
const GUST_LINE := "いまのは突風です。軽い物は倒れます。\n重い物に接着剤で付けるか、倉庫を買えば防げます"
const DAY_ONE_LESSONS := ["carton", "script", "clapper", "spray"]
const TAPE_LINE := "カメラは、テープで何にでも貼れます。\n岩でも、役者でも、見て F です"
const ROTATE_TIMES := 2      # 回し方を教えるのは、この回数まで（回さずに撮れる物も多い。持つたびに言わない）
const ROTATE := "持った物は、右クリックを押したまま\nマウスを動かすと、回せます"
const HELD := {
	"carton": ["carton", "段ボールは、F でふたが開きます。\n小物を持って、開いた箱を見て F で、しまえます"],
	"trashbag": ["bags", "袋は、持ったまま左右に振ると、中身が出ます。\nF でも出せます"],
	"tarpbundle": ["bags", "包みは、持ったまま左右に振ると、中身が出ます。\nF でも出せます"],
	"script": ["script", "台本は、持って F で開きます。\n読めるのは、持っている人だけです。仲間に伝えます"],
	"cue_card": ["cue_card", "カンペは、F で書けます。\n字を、読む人のほうへ向けます"],
	"clapper": ["clapper", "カチンコを持って F で、本番です。\n次の場面は、台本のそばで 1"],
	"glue": ["glue", "F で塗って、点と点を合わせると、くっつきます。\n回ってしまう時は、離れた所をもう1か所"],
	"rope": ["rope", "結ぶ所を見て F で、ロープの先を結びます。\n荷台では、荷物の上を通して、反対側へ"],
	"pulley": ["pulley", "掛けたい所を見て F で、滑車を留めます。\nロープを掛けると、引く向きが変わります"],
	"harness": ["harness", "吊る人を見て F で、着せます。\nロープは、背中の金具に結びます"],
	"scrap_fan": ["fan", "床に置いて F で、風が出ます。\n正面の軽い物が、動きます"],
	"timer": ["timer", "F で巻くと、鳴るまでの時間が延びます。\nつないだ機材が、鳴った時に動きます"],
	"buzzer": ["buzzer", "機材とケーブルでつなぐと、\n離れた所から、押して動かせます"],
	"igniter": ["igniter", "F で、火が出ます。\nつないだボタンや時計からも、火を付けられます"],
	"punch": ["punch", "ボタンやワゴンとつなぐと、げんこつが出ます。\n物を離して置くほど、弱く当たります"],
	"rig_domino": ["domino", "立てて並べると、順に倒れます。\n倒れる先に、ボタンを置けます"],
	"nightgel": ["nightgel", "持ったまま、カメラを見て F で、映像が夜になります。\n顔には、ライトが要ります"],
	"slowray": ["slowray", "F で、光線が出ます。\n浴びた人と物だけ、遅くなります"],
	"spray_paint": ["spray", "段ボール板へ向けて F を押している間、\n色が出ます"],
	"standin": ["standin", "パネルを持って Y で、代役になります。\n人が足りない時は、板で十分です"],
	"powdersack": ["powder", "爆弾の口の上で F を押すと、火薬が入ります。\n外すと、床にこぼれます"],
}
const TARGETS := {
	"monitor": ["monitor", "モニターは、右クリックで開きます。\n3台の映像から、使うカメラを選べます"],
	"lift_cart": ["lift", "台にカメラを載せて、台を見て F。\nカメラごと、高さが変わります"],
	"crane": ["crane", "荷物をロープで結んで、塔の滑車に掛けます。\n反対の端を引くと、上がります"],
	"rig_wagon": ["rig_wagon", "スイッチを F で下ろすと、つないだ仕掛けが動きます。\n上げると、全部もとに戻ります"],
	"fx": ["bomb", "爆弾の口に、ロープを F で結ぶと、導火線になります。\n火は、離れた先から付けます"],
}

var game: Node
var force := false  # テストでは設定を読み書きしない
var _seen := {}
var _guide: Node
var _active := ""
var _left := 0.0
var _elapsed := 0.0
var _gap := 0.0
var _arrival_age := 0.0
var _active_context := ""
var _candidate_context := ""
var _candidate_age := 0.0
var _rotation_prop: Node3D
var _attempt_pid := 0
var _rotate_told := 0
var _carried := 0            # 直前のコマで、自分が持っていた物（番号）
var _job_age := 0.0          # 依頼を受けてからの時間（秒）
var _gusted := false         # 突風が吹いた（まだ、対策を言っていない）
var _start_spin := Quaternion.IDENTITY
var _arrow: MeshInstance3D


func setup() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE) == OK and file.has_section("completed"):
		for id: String in file.get_section_keys("completed"):
			if file.get_value("completed", id, false):
				_seen[id] = true


# 外の現場で、初めて突風が吹いたら、対策を1回だけ言う（全員の画面。production_flow.gd の gust）
func hook_core_event(n: String, _a: Array) -> void:
	if n == "site_gust" and not game.replaying:
		_gusted = true


func _process(delta: float) -> void:
	var flow: Node = game.get("production")
	if flow == null or not (flow.daily or force):
		return
	if _guide == null:
		_guide = game.hooks.feature("day1_guide")
	if _guide == null:
		return
	_gap = maxf(0.0, _gap - delta)
	_arrival_age = _arrival_age + delta if flow.phase == 4 and not flow.shoots_home() else 0.0
	var me: Node = game.local_player()
	# 案内を待たずに目的の画面を開けた人には、次から開き方を重ねて言わない。
	if game.monitor_popup != null and game.monitor_popup.opened and not _seen.has("monitor"):
		_remember("monitor")
	if flow.phase == 2 and game.ordering() and not _seen.has("order"):
		_remember("order")
	_job_age = _job_age + delta if flow.day >= 2 and flow.phase in [2, 4] else 0.0
	if flow.phase == 0:
		_seen.erase("actors")          # 役者がいない事は、依頼ごとに1回まで言う
	# 積めた人・積み込み確認を開けた人も、もう知っている
	if me != null and flow.phase == 2:
		var carried: Node = game.props.get(_carried)
		if me.held == 0 and carried != null and carried.rider_of == game.truck.pid and not _seen.has("pack"):
			_remember("pack")
		_carried = me.held
		if game.menu_open == "packing" and not _seen.has("depart"):
			_remember("depart")
	if game.script_open and not _seen.has("script"):
		_remember("script")
	# 台本を開いている間も、しゃべらない（せりふの帯が、台本の3場面目に重なる）
	if me == null or me.down > 0.0 or game.ui_blocking() or game.script_open or game.state != game.S.PREP:
		_finish()
		_track("", delta)
		return
	if flow.day <= 1 and not force and not _guide.on:
		return
	if me.held == 0:
		_attempt_pid = 0
	var lesson := _lesson(me, flow)
	var context: String = lesson.get("context", "")
	_track(context, delta)
	if _active == "rotate":
		if not is_instance_valid(_rotation_prop) or me.held != _rotation_prop.pid:
			_finish()
		elif _spin(me).angle_to(_start_spin) > 0.20:
			_remember("rotate")
			_arrow.hide()
			_active = "rotated"
			_left = 1.5
			_guide.show_field_tip("回りました。左クリックで置けます", _guide._field_focus, _guide._field_stand)
	elif _active != "" and _active != "rotated" and context != _active_context:
		_finish()
	if _active != "":
		_left -= delta
		_elapsed += delta
		if _active == "rotate" and is_instance_valid(_rotation_prop):
			var radius: float = clampf(maxf(_rotation_prop.half.x, _rotation_prop.half.z) + 0.20, 0.38, 1.25)
			_arrow.global_position = _rotation_prop.center_global() + Vector3.UP * minf(_rotation_prop.half.y + 0.26, 1.2)
			_arrow.scale = Vector3.ONE * radius
			_arrow.rotate_y(delta * 1.65)
		if _left > 0.0:
			return
		_finish()
		return
	if lesson.is_empty() or _gap > 0.0 or _candidate_age < float(lesson.get("delay", LOOK_TIME)):
		return
	var id: String = lesson.id
	if id == "rotate":
		if _spin(me).angle_to(Quaternion.IDENTITY) > 0.20:
			_remember(id) # 説明が出る前にできたなら、その操作はもう知っている。
		else:
			_start_rotation(me, game.props[me.held])
	elif not _seen.has(id):
		_active = id
		_active_context = context
		_elapsed = 0.0
		_left = TIP_TIME
		_guide.show_field_tip(Keys.translate(lesson.line), lesson.focus, _teacher_stand(me))


func _track(context: String, delta: float) -> void:
	if _candidate_context != context:
		_candidate_context = context
		_candidate_age = 0.0
	elif context != "":
		_candidate_age += delta


func _lesson(me: Node3D, flow: Node) -> Dictionary:
	if _gusted and flow.phase == 4 and not _seen.has("gust"):
		return _cue("gust", GUST_LINE, _nearby_focus(me), 0, 1.4)
	var held: Node3D = game.props.get(me.held)
	if held != null:
		# その物の使い方が先。回し方は、教えることが無い時に
		var own := _held_tip(held, me, flow)
		if not own.is_empty() and not _seen.has(own.id):
			return own
		# 1日目に講師が教えている間は、回す必要がある番（城の板）まで、回し方を割り込ませない（一度に1つだけ）
		var early: bool = _guide.on and str(_guide.step) not in ["castle", "castle_turn"]
		if not _seen.has("rotate") and held.pid != _attempt_pid and me.operating == 0 and not early:
			return _cue("rotate", ROTATE, _nearby_focus(me), held.pid, 0.55)
		return own
	var operating: Node3D = game.props.get(me.operating)
	if operating != null:
		if operating.kind == "camera":
			return _cue("camera", "マウスで向き、ホイールで寄り引きです。\n離れるのは F", operating.global_position, operating.pid, 0.22)
		elif operating.kind == "spot":
			return _cue("light", "マウスで光の向き、ホイールで明るさです。\n役者の顔に当てます。離れるのは F", operating.global_position, operating.pid, 0.22)
		return {}
	if me.target != null:
		var entry: Array = TARGETS.get(me.target.get("kind"), [])
		if not entry.is_empty() and not _seen.has(entry[0]):
			if entry[0] != "monitor" or (game.camera_switcher.allowed() and game.camera_switcher.nearby(me)):
				return _cue(entry[0], entry[1], me.target.global_position, me.target.pid)
	if flow.day >= 2 and _job_age >= DESK_TIME and not _seen.has("script") and not _seen.has("desk"):
		var book: Node3D = flow.script_prop
		if book != null and int(book.holder) == 0 and int(book.rider_of) == 0:
			return _cue("desk", DESK_LINE, book.global_position, 0, 0.0)
	var station: String = game.station() if flow.phase == 2 else ""
	if station == "packing" and (me.target == null or me.target == game.truck):
		return _cue("depart", "会社のカメラやライトは、勝手に届きます。\n全員がここに集まったら、手ぶらで F", flow.HOME_TRUCK, 0, DEPART_TIME)
	var desk_order: bool = game.director != null and game.director.aimed() == "order"
	if flow.phase == 2 and flow.orderer == 0 and (station == "order" or desk_order):
		return _cue("order", "この電話は、F で機材を頼めます。\n借りる分は制作費、買う分は会社の貯金から出ます", _nearby_focus(me))
	if _arrival_age >= ARRIVAL_TIME and _arrival_age < 12.0 and me.global_position.distance_to(game.SPAWN) < 6.0:
		return _cue("arrival", "荷物を降ろしたら、まわりも見てみます。\nここにある物も、撮影に使えます", game.SPAWN, 0, 0.0)
	return {}


func _held_tip(prop: Node3D, me: Node3D, flow: Node) -> Dictionary:
	var focus := _nearby_focus(me)
	if flow.phase == 2 and not _seen.has("pack") and me.global_position.distance_to(flow.HOME_TRUCK) < 4.5:
		return _cue("pack", "持ったまま、荷台のそばで F で、積めます", focus, prop.pid)
	if prop.kind == "camera" and flow.day >= 2 and flow.phase == 4 and not _seen.has("tape"):
		return _cue("tape", TAPE_LINE, focus, prop.pid, 0.45)
	if prop.kind.begins_with("bgcan_"):
		return _cue("backdrop", "持ったまま、カメラを見て F。\n映った緑の布が、この背景に変わります", focus, prop.pid)
	if prop.kind == "clapper" and flow.day >= 2 and flow.phase == 4 and not _seen.has("actors") and _no_actor():
		return _cue("actors", ACTORS_LINE, focus, prop.pid, 0.45)
	var entry: Array = HELD.get(prop.kind, [])
	if entry.is_empty() and flow.day >= 2 and not _seen.has("cast") and _wants_role(prop, flow):
		return _cue("cast", CAST_LINE, focus, prop.pid, 0.45)
	if entry.is_empty() or (flow.day <= 1 and _guide.on and entry[0] in DAY_ONE_LESSONS):
		return {}
	return _cue(entry[0], entry[1], focus, prop.pid, 0.45)


# 必ず要る役に、まだ誰も入っていないか
func _no_actor() -> bool:
	if game.beats != null and game.beats.active():
		return not game.beats.missing_cast().is_empty()
	return game.actors.slice(0, 2).any(func(a: Node) -> bool: return not a.present())


# 役の決まっていない物で、台本にはまだ空いている役があるか
func _wants_role(prop: Node, flow: Node) -> bool:
	if not Cast.castable(prop.kind) or prop.kind in flow.GEAR_KINDS or str(flow.role_of(prop)) != "":
		return false
	var taken := {}
	for other: Node in game.props.values():
		if not other.absent:
			taken[str(flow.role_of(other))] = true
	return Cast.roles_for(str(flow.story())).any(func(role: String) -> bool: return role not in Cast.OPTIONAL and not taken.has(role))


func _cue(id: String, line: String, focus: Vector3, pid: int = 0, delay: float = LOOK_TIME) -> Dictionary:
	return {"id": id, "line": line, "focus": focus, "context": "%s:%d" % [id, pid], "delay": delay}


func _start_rotation(me: Node3D, prop: Node3D) -> void:
	if _arrow == null:
		_arrow = _build_arrow()
		game.add_child(_arrow)
	_active = "rotate"
	_elapsed = 0.0
	_left = TIP_TIME + 1.0
	_rotation_prop = prop
	_attempt_pid = prop.pid
	_start_spin = _spin(me)
	_arrow.global_position = prop.center_global() + Vector3.UP * minf(prop.half.y + 0.26, 1.2)
	_arrow.show()
	_guide.show_field_tip(ROTATE, _nearby_focus(me), _teacher_stand(me))


func _nearby_focus(me: Node3D) -> Vector3:
	var forward: Vector3 = me.flat_forward()
	return me.global_position + forward * 2.1 + forward.cross(Vector3.UP) * 0.75


func _teacher_stand(me: Node3D) -> Vector3:
	var forward: Vector3 = me.flat_forward()
	var side := forward.cross(Vector3.UP)
	var origin := me.global_position + Vector3.UP * 1.1
	var space := me.get_world_3d().direct_space_state
	for sign in [1.0, -1.0]:
		var spot: Vector3 = me.global_position + forward * 1.5 + side * (1.65 * sign)
		var query := PhysicsRayQueryParameters3D.create(origin, spot + Vector3.UP * 1.1, 1 | 2)
		if space.intersect_ray(query).is_empty():
			return Vector3(spot.x, 0.0, spot.z)
	return Vector3.INF


func _spin(me: Node) -> Quaternion:
	return Basis.from_euler(Vector3(me.hold_pitch, me.hold_yaw, me.hold_roll)).get_rotation_quaternion()


func _finish() -> void:
	if _active == "":
		return
	if _active not in ["rotate", "rotated"] and _elapsed >= READ_TIME:
		_remember(_active)
	elif _active == "rotate" and _elapsed >= READ_TIME:
		_rotate_told += 1
		if _rotate_told >= ROTATE_TIMES:
			_remember("rotate")
	_active = ""
	_active_context = ""
	_gap = TIP_GAP
	_rotation_prop = null
	if _arrow != null:
		_arrow.hide()
	_guide.close_field_tip()


func _remember(id: String) -> void:
	_seen[id] = true
	if force:
		return
	var file := ConfigFile.new()
	for key: String in _seen:
		file.set_value("completed", key, true)
	file.save(SAVE)


# 回す向きの印：太い弧の矢印を2本、輪の形に向かい合わせる（「回す」の記号）。持った物の上で、ゆっくり回る。
# 2026-11-24 見た目を作り直した（1 版は、細くて平らな水色の輪に三角が1つ。物に隠れて、何の印か分かりにくかった）。
# 色は、講師のガイド（holo_guides.gd）と同じ青。物に隠れないよう、奥行きを見ずに上から描く。制作班にだけ見える
func _build_arrow() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for half in 2:
		var start := PI * float(half) + 0.35
		_arc(st, start, start + PI - 1.05, 0.085, 0.04)
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.35, 0.72, 1.0, 0.92)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.render_priority = 2
	# ふち：同じ形を少し太く、濃い青で後ろに描く（明るい地でも、形が立つ）
	var rim := mat.duplicate() as StandardMaterial3D
	rim.albedo_color = Color(0.03, 0.16, 0.42, 0.85)
	rim.render_priority = 1
	rim.grow = true
	rim.grow_amount = 0.022
	rim.cull_mode = BaseMaterial3D.CULL_FRONT
	mat.next_pass = rim
	var model := MeshInstance3D.new()
	model.name = "GuideRotationArrow"
	model.mesh = mesh
	model.material_override = mat
	model.layers = CREW_LAYER
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return model


# 半径 1 の輪に沿った、丸い管の弧（from〜to ラジアン）と、先の矢じり（円すい）
func _arc(st: SurfaceTool, from: float, to: float, tube: float, tilt: float) -> void:
	const SEG := 28
	const SIDES := 10
	var rings: Array = []
	for i in SEG + 1:
		var a := lerpf(from, to, float(i) / float(SEG))
		var center := Vector3(cos(a), sin(a * 2.0) * tilt, sin(a))
		var out := Vector3(cos(a), 0, sin(a))
		var ring: Array = []
		for j in SIDES:
			var b := TAU * float(j) / float(SIDES)
			ring.append(center + (out * cos(b) + Vector3.UP * sin(b)) * tube)
		rings.append(ring)
	for i in SEG:
		for j in SIDES:
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][(j + 1) % SIDES]
			var c: Vector3 = rings[i + 1][j]
			var d: Vector3 = rings[i + 1][(j + 1) % SIDES]
			for v: Vector3 in [a, c, b, b, c, d]:
				st.add_vertex(v)
	# 矢じり：弧の先から、進む向き（接線）へ
	var tip_a := to
	var base := Vector3(cos(tip_a), sin(tip_a * 2.0) * tilt, sin(tip_a))
	var ahead := Vector3(-sin(tip_a), 0, cos(tip_a))
	var out2 := Vector3(cos(tip_a), 0, sin(tip_a))
	var point := base + ahead * 0.34
	var head := tube * 2.7
	for j in SIDES:
		var b0 := TAU * float(j) / float(SIDES)
		var b1 := TAU * float(j + 1) / float(SIDES)
		var p0 := base + (out2 * cos(b0) + Vector3.UP * sin(b0)) * head
		var p1 := base + (out2 * cos(b1) + Vector3.UP * sin(b1)) * head
		for v: Vector3 in [p0, point, p1, p1, base, p0]:
			st.add_vertex(v)
