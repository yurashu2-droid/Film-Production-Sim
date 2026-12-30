extends Node
## メイキング：試写会で映画を見終わったあと、仕掛けが続けて動いたテイクなら、その裏側を短く流す。
##   ・映すのは、撮影カメラの絵ではなく、横から見た現場（班・機材・ケーブルも映る）。仕掛けが順に動いていくのを、カメラが追う
##   ・段が進むたびに、試し運転と同じ高くなっていく音が鳴り、右下の電球が1つずつ点く
##   ・仕掛けが何もしていない間（時計を待っている間など）は、早送り
##   ・映画をとばした時・ひとりでに続いたのが2段より短い時は、流さない。Enter・Esc でとばせる
## 体を張ったテイク（登る・跳び越える・滑り抜けるを、台本の場面でやった時。production_script.gd の "stunt"）でも流す：
##   段は、登った・乗り越えた・滑った・転がった所と、爆発。映画では街に見えていた物が、横から見ると背の高さしかない、と分かる
## 流し方：そのテイクの録画から、いちばん長い連鎖の所だけを切り出して、いつもの見返し（main.gd の h_replay）で流す。
## 始めるのは premiere.gd の hook_playback（映画の終わり）、終わりも同じ所へ戻り、そのまま「終」と納品へ進む
const UI := preload("res://scripts/ui/ui_theme.gd")
const LEAST := 2                 # これより短い連鎖では、流さない
const LEAD := 0.9                # 1段目の前に見せる長さ（秒）
const TAIL := 1.9                # 最後の段のあと
const TAIL_STUNT := 4.6          # 体を張ったテイク：最後の段のあと（怪獣が倒れる所・押している人まで見せる）
const STUNT_GAP := 1.0           # 体を張ったテイク：これより近い段は、1つに数える（秒）
const CARD_SEC := 1.1            # 「メイキング」の札
const GAP_WAIT := 1.3            # 次の段まで、これより長く空く所は早送り（秒）
const FAST := 4.0                # 早送りの速さ（倍）
# 一瞬の合図（音・火花・人のしぐさ）。切り出した所より前の分は、流さない。それ以外（箱の中身・ロープの張り方など）は、まとめて先に当てる
const MOMENTS := ["sfx", "music", "burst", "fuse", "pop", "dash_dust", "stage_fx", "perform", "halt", "rig_ring", "rig_punch", "rig_hit", "rig_wind",
	"slow_dust", "stunt_down", "stunt_soft", "parkour"]
const SAY_START := ["え、裏側も撮ってたの？", "ほう、裏はこうなってたのか"]
const SAY_END := {2: "なるほど、そういう仕掛けか", 3: "手、誰も触ってないじゃない！", 5: "これを組んだの！？ 映画より面白いよ！"}
const SAY_SET := "ビル、背の高さしかないじゃない！"      # 体を張ったテイク：登った後、セットと人が並んで見えている間に
const SAY_STILL := "誰も、止まってないじゃない！"           # 時間が止まる場面のある台本では、こちら
const SAY_STUNT := "全部、本人がやってたの！？"             # 最後の段で（3段から）

var game: Node
var on := false                  # いま流しているか（全員の画面）
var vp: SubViewport
var steps: Array = []            # [[秒, 段, 場所], ...]（切り出した録画の時計）
var _cam: Camera3D
var _middle := Vector3.ZERO
var _aim := Vector3.ZERO
var _next := 0
var _shot := false               # 精算のフィルムに足す1コマを、写したか
var _bulbs: Control
var _dots: Array = []
var _stunt := false              # ホスト：いま流しているのは、体を張ったテイク


func setup() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.msaa_3d = Viewport.MSAA_2X
	vp.audio_listener_enable_3d = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	_cam = Camera3D.new()
	_cam.near = 0.1
	_cam.far = 90.0
	# 班にだけ見える物（コマの星など）も映す。一人称の手の写しと、試写会を見ている人は映さない（film_camera.gd と同じ）
	_cam.cull_mask = 0xFFFFF & ~(1 << 13) & ~(1 << 15)
	vp.add_child(_cam)
	_cam.current = true


func _run() -> Node:
	return game.hooks.feature("rig_run")


func _premiere() -> Node:
	return game.hooks.feature("premiere")


# そのテイクの裏側を流すか（ホスト）
func wants(index: int) -> bool:
	return index < (game._take_data as Array).size() and (_chained(index) or stunts(index).size() >= LEAST)


func _chained(index: int) -> bool:
	var got: Dictionary = _run().by_take.get(index, {}) if _run() != null else {}
	return int(got.get("best", 0)) >= LEAST and not (got["steps"] as Array).is_empty()


# 体を張ったテイクの、段の列（録画の合図から拾う）。スタントの場面が無い台本では、いつも空
func stunts(index: int) -> Array:
	var out: Array = []
	if game.get("beats") == null or not (game.beats.list() as Array).any(func(b: Dictionary) -> bool: return str(b.get("rule", "")) == "stunt"):
		return out
	var cast: Array = []             # 役に入っている班の人の番号
	for e: Array in game._take_data[index]["events"]:
		var at: Vector3
		match str(e[1]):
			"film_wear":
				cast = (e[2][0] as Array).filter(func(h: Array) -> bool: return str(h[0]) == "player").map(func(h: Array) -> int: return int(h[1]))
				continue
			"parkour":
				if not int(e[2][0]) in cast or not str(e[2][1]) in ["hang", "vault", "slide", "roll"]:
					continue
				at = e[2][5]
			"burst":
				at = e[2][0]
			_:
				continue
		if out.size() < 6 and (out.is_empty() or float(e[0]) - float(out[-1][0]) >= STUNT_GAP):
			out.append([float(e[0]), out.size() + 1, at])
	return out


# いちばん長かった連鎖の、段の列
static func longest(all: Array, best: int) -> Array:
	var last := -1
	for i in all.size():
		if int(all[i][1]) == best:
			last = i
			break
	var out: Array = []
	for i in range(last, -1, -1):
		if not out.is_empty() and int(all[i][1]) >= int(out[0][1]):
			break
		out.push_front(all[i])
	return out


# 録画から、連鎖の所だけを切り出す：{"data": 録画, "steps": 段の列（新しい時計）}
static func cut_out(data: Dictionary, chain: Array, tail := TAIL) -> Dictionary:
	var from := float(chain[0][0]) - LEAD
	var to := minf(float(chain[-1][0]) + tail, float(data["dur"]))
	var frames: Array = []
	var before: Array = []
	for f: Array in data["frames"]:
		if float(f[0]) <= from:
			before = f
		elif float(f[0]) <= to + 0.3:
			if frames.is_empty():
				frames.append([0.0, (before if not before.is_empty() else f)[1]])
			frames.append([float(f[0]) - from, f[1]])
	var events: Array = []
	for e: Array in data["events"]:
		var moment: bool = str(e[1]) in MOMENTS
		if float(e[0]) > to or (moment and float(e[0]) < maxf(from, 0.0)):
			continue
		events.append([maxf(float(e[0]) - from, 0.0) if moment or float(e[0]) > 0.0 else 0.0, e[1], e[2]])
	events.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return {"data": {"frames": frames, "events": events, "dur": to - from},
		"steps": chain.map(func(s: Array) -> Array: return [float(s[0]) - from, int(s[1]), s[2]])}


# 映画が終わった（ホスト。premiere.gd から）
func host_start(index: int) -> void:
	_stunt = not _chained(index)
	var chain: Array
	if _stunt:
		chain = stunts(index)
	else:
		var got: Dictionary = _run().by_take[index]
		chain = longest(got["steps"], int(got["best"]))
	var cut := cut_out(game._take_data[index], chain, TAIL_STUNT if _stunt else TAIL)
	var list: Array = cut["steps"]
	if (cut["data"]["frames"] as Array).size() < 2:
		_premiere().making_over()
		return
	game.host_ev("making_on", [list, choose(list.map(func(s: Array) -> Vector3: return s[2]))])
	await get_tree().create_timer(CARD_SEC).timeout
	if not on:
		return
	if game.state != game.S.RESULT:
		game.host_ev("making_off", [])
		return
	# 録画の一覧には残さない（テイクの数は変わらない）
	game._take_data.append(cut["data"])
	game.h_replay(game._take_data.size() - 1)
	game._take_data.pop_back()
	if game.state != game.S.REPLAY:
		_premiere().making_over()


# 時間が止まる場面のある台本か（production_script.gd の "still"）
func _still() -> bool:
	return (game.beats.list() as Array).any(func(b: Dictionary) -> bool: return bool(b.get("still", false)))


# 依頼主のひとこと（premiere.gd が、時刻になったら出す）
func cues() -> Array:
	var start: Array = [0.2, SAY_START[int(game.production.chosen_job) % SAY_START.size()], "neutral"]
	if _stunt:
		var out: Array = [start, [float(steps[0][0]) + 1.7, SAY_STILL if _still() else SAY_SET, "wow"]]
		if steps.size() >= 3:
			out.append([maxf(float(steps[-1][0]) + 0.6, float(out[1][0]) + 2.2), SAY_STUNT, "wow"])
		return out
	var say := ""
	for depth: int in SAY_END:
		if int(steps[-1][1]) >= depth:
			say = SAY_END[depth]
	return [start, [float(steps[-1][0]) + 0.5, say, "wow"]]


# カメラの場所 [場所, 縦の画角]：仕掛けの列の横で、なるべく全部の段が見えて、撮影カメラとは違う向き
func choose(points: Array) -> Array:
	var box := AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		box = box.expand(p)
	var middle := box.get_center() + Vector3(0, 0.15, 0)
	var reach := maxf(Vector2(box.size.x, box.size.z).length() * 0.5, box.size.y * 0.9) + 0.9
	var far := clampf(reach / 0.95 + 0.9, 2.8, 8.0)
	var axis := Vector3.ZERO
	for p: Vector3 in points:
		for q: Vector3 in points:
			var d := Vector3(q.x - p.x, 0, q.z - p.z)
			if d.length() > axis.length():
				axis = d
	axis = axis.normalized()
	var film: Vector3 = game.program_camera().global_position - middle
	film.y = 0.0
	film = film.normalized()
	var space: PhysicsDirectSpaceState3D = (game as Node3D).get_world_3d().direct_space_state
	var bulk := _bulk(middle, far + 3.0)
	var room := SphereShape3D.new()
	room.radius = 0.55
	var best := [middle + Vector3(0, 1.5, far), 50.0]
	var top := -INF
	for turn in 16:
		var flat := Vector3(sin(TAU * turn / 16.0), 0, cos(TAU * turn / 16.0))
		for lift: float in [0.22, 0.45, 0.75]:
			var dir := (flat + Vector3(0, lift, 0)).normalized()
			var dist := far
			var ray := PhysicsRayQueryParameters3D.create(middle + dir * 0.6, middle + dir * (far + 0.4), 1 | 16)
			var wall: Dictionary = space.intersect_ray(ray)
			if not wall.is_empty():
				dist = middle.distance_to(wall["position"]) - 0.4
			if dist < far * 0.5 or dist < 1.8:
				continue
			var eye := middle + dir * dist
			# 棚の中・物のすぐ裏には置かない
			var near := PhysicsShapeQueryParameters3D.new()
			near.shape = room
			near.transform = Transform3D(Basis.IDENTITY, eye)
			near.collision_mask = 1 | 2 | 16
			if not space.intersect_shape(near, 1).is_empty() or bulk.any(func(b: AABB) -> bool: return b.has_point(eye)):
				continue
			var seen := 0.0
			for p: Vector3 in points:
				var to := p + Vector3(0, 0.25, 0)
				var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to, 1 | 2 | 16))
				if not hit.is_empty() and to.distance_to(hit["position"]) > 0.7:
					continue
				var stop := to - (to - eye).normalized() * 0.8
				var veiled := bulk.any(func(b: AABB) -> bool: return b.intersects_segment(eye, stop) != null and not b.has_point(to))
				seen += 0.4 if veiled else 1.0
			var score := 4.0 * seen / float(points.size()) + 1.2 * absf(axis.cross(flat).y) - 0.8 * maxf(film.dot(flat), 0.0) - 2.0 * (1.0 - dist / far) - 0.5 * absf(lift - 0.35)
			if score > top:
				top = score
				best = [eye, clampf(rad_to_deg(2.0 * atan(reach / dist / 1.7)), 34.0, 58.0)]
	return best


# 現場の飾り（棚・荷物の山など）の、見た目の外形。当たり判定の無い物もあるので、見た目で確かめる
func _bulk(middle: Vector3, reach: float) -> Array:
	var out: Array = []
	var site: Node = game.production.get("_site_root") if game.production != null else null
	if site == null:
		return out
	for n: Node in site.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var box: AABB = m.global_transform * m.get_aabb()
		if box.size.y > 0.5 and box.get_longest_axis_size() < 9.0 and box.get_center().distance_to(middle) < reach + box.get_longest_axis_size():
			out.append(box.grow(0.05))
	return out


# ---- 全員の画面 ----

func hook_events() -> Array:
	return ["making_on", "making_off"]


func hook_event(n: String, a: Array) -> void:
	if n == "making_on":
		_open(a[0], a[1])
	elif n == "making_off":
		close()


func _open(list: Array, place: Array) -> void:
	on = true
	steps = list
	_next = 0
	_shot = false
	_middle = Vector3.ZERO
	for s: Array in steps:
		_middle += (s[2] as Vector3) / float(steps.size())
	_aim = _middle.lerp(steps[0][2], 0.6)
	_cam.fov = float(place[1])
	_cam.global_position = place[0]
	_cam.look_at(_aim)
	var film: Camera3D = game.program_camera().view_cam
	_cam.environment = film.environment
	_cam.attributes = film.attributes
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var wagon: Node = game.hooks.feature("rig_wagon")
	if wagon != null:
		wagon.show_lamps(0)
	_premiere().making_open()
	_build_bulbs()


func close() -> void:
	if not on:
		return
	on = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if is_instance_valid(_bulbs):
		_bulbs.queue_free()
	_bulbs = null
	_dots = []


# 右下に並ぶ電球（ワゴンの横木と同じ6つ）
func _build_bulbs() -> void:
	if is_instance_valid(_bulbs):
		_bulbs.queue_free()
	_bulbs = HBoxContainer.new()
	_bulbs.add_theme_constant_override("separation", 12)
	_bulbs.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_bulbs.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bulbs.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bulbs.offset_right = -34
	_bulbs.offset_bottom = -30
	_bulbs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots = []
	for i in 6:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(30, 30)
		dot.pivot_offset = Vector2(15, 15)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override("panel", _dot(false))
		_bulbs.add_child(dot)
		_dots.append(dot)
	_premiere().making_layer().add_child(_bulbs)


static func _dot(lit: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("ffe08a") if lit else Color(0.08, 0.07, 0.06, 0.75)
	box.border_color = Color("fff6d8") if lit else Color(0.93, 0.9, 0.82, 0.7)
	box.set_border_width_all(3)
	box.set_corner_radius_all(15)
	box.anti_aliasing = true
	if lit:
		box.shadow_color = Color(1.0, 0.72, 0.2, 0.55)
		box.shadow_size = 9
	return box


# 時計を待っている間などは、早送り（見返しの時計を進めるのはホスト）
func _physics_process(delta: float) -> void:
	if not on or not Net.is_host() or game.state != game.S.REPLAY:
		return
	var now := float(game.replay_t)
	var last := 0.0
	for s: Array in steps:
		if float(s[0]) > now:
			if now - last > 0.9 and float(s[0]) - now > GAP_WAIT:
				game.replay_t = now + delta * (FAST - 1.0)
			return
		last = float(s[0])


func _process(delta: float) -> void:
	if not on:
		return
	if _premiere().screening < 0 or game.state not in [game.S.RESULT, game.S.REPLAY]:
		close()
		return
	if game.state != game.S.REPLAY:
		return
	var now := float(game.replay_t)
	while _next < steps.size() and float(steps[_next][0]) <= now:
		_step(steps[_next])
		_next += 1
	if not _shot and now >= float(steps[-1][0]) + 0.35:
		_shot = true
		_premiere().making_shot(vp)
	# いま動いている所へ、少し先回りしながら向く。列の真ん中にも引かれるので、全体は見失わない
	var goal: Vector3 = steps[0][2]
	for i in steps.size():
		if float(steps[i][0]) <= now + 0.3:
			goal = steps[i][2]
			if i + 1 < steps.size():
				var span := maxf(float(steps[i + 1][0]) - float(steps[i][0]), 0.01)
				goal = goal.lerp(steps[i + 1][2], smoothstep(0.0, 1.0, clampf((now + 0.3 - float(steps[i][0])) / span, 0.0, 1.0)))
	_aim = _aim.lerp(_middle.lerp(goal, 0.72), 1.0 - exp(-delta * 4.0))
	_cam.look_at(_aim)


func _step(s: Array) -> void:
	_run().hook_event("rig_step", [s[1], s[2]])
	var i := int(s[1]) - 1
	for k in _dots.size():
		if k <= i:
			(_dots[k] as Panel).add_theme_stylebox_override("panel", _dot(true))
	if i < _dots.size():
		var tw: Tween = (_dots[i] as Panel).create_tween()
		tw.tween_property(_dots[i], "scale", Vector2.ONE * 1.55, 0.07)
		tw.tween_property(_dots[i], "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
