extends Node
## 1日目の青いガイド（情報商材の投影機が、事務所の前に映す影。docs/production/tutorial-cm.md）
##   紹介動画の準備中と撮影中だけ、置く所に青い影が出る。合わせて置くと、影が緑に変わって、少しして消える：
##   ・カメラ：段ボールを1つ置いて、その前のふちにカメラ（三脚があれば、床にカメラ）。
##     2つ積む（1.5m）と、レンズが頭より高くなり、箱の上の面が画面の下半分を隠して、胸から上が映らなかった（2026-12-24）
##   ・城に見立てる物（城の役を決めた物か、書割）・爆炎の書割・ライト・会社の看板
##   ・講師が案内している間は、いま言っている物の影だけを出す（全部を並べると、どれからか分からない）。
##     「青い影に置く」は、全部の物で同じ約束。1回覚えれば、最後まで使える
##   ・講師が案内している間は、だいたい合わせて手を離すと、影の所へ吸い付いて、向きもそろう（2026-12-24）。
##     細かく合わせる腕は、1日目に求めない（箱が斜めに崩れる・カメラがよそを向く、で止まってしまう）。
##     ただし、城の板だけは、裏返しなら裏返しのまま立つ（裏が映る、と教えるため。day1_guide.gd の "castle_turn"）
##   影の形は、事務所の前に出してある本物の物の写し（features/tutorial_day.gd が出す物）。
## 映画には映らない（制作班にだけ見える層）。ふつうに遊ぶときだけ出す（確認では force を立てる）。
## 置き場所の計算は、各自の画面（物の位置は全員にそろって届く）
const HOLO := preload("res://shaders/hologram.gdshader")
const CREW_LAYER := 1 << 11
const BLUE := Color(0.15, 0.55, 1.0)
const GREEN := Color(0.35, 1.0, 0.45)
# 置く所（事務所の前の舞台の真ん中 production_flow.gd の HOME_SET から）。tests/pr_test.gd の置き方と同じ
const CAM_AT := Vector3(0.0, 0.0, 5.0)
const CASTLE_AT := Vector3(-0.9, 0.0, -0.9) # 真ん中に立つ社長に、お城が隠れない
const FLAT_AT := Vector3(1.9, 0.0, -1.1)
const LIGHT_AT := Vector3(-0.8, 0.0, 7.0)    # ライト（カメラの少し後ろ、左）
const SIGN_AT := Vector3(-2.2, 0.0, 0.6)    # 会社の看板（城の、爆炎の書割と反対のとなり）
# 講師の番（day1_guide.gd の step）→ その間に出す影
const SHOWN := {"boxes": ["box0", "box1"], "camera": ["camera"], "castle": ["castle"], "castle_turn": ["castle"],
	"blast": ["blast"], "light": ["light"], "sign_stand": ["sign"]}
const LINGER := 1.0                  # 合わせたあと、緑のまま見せておく秒数
const STEADY_MASS := 60.0            # 吸い付いた物の重さ（kg）。体や、運んでいる板が当たっても、動かない
const RETRY := 0.3                   # 吸い付いた先に人が立っていて押し出された時、この秒数ごとにもう一度そろえる
const RETRIES := 12
const SETTLE := 0.4                  # 置いてから、この秒数だけ落ち着いていたら、置けた（崩れかけを数えない）
const FLIP_DOT := 0.25               # 城の板：影の向きとの内積がこれより小さければ、裏返しと見る
const NEAR := 0.6                    # この距離（横）まで寄せたら、合っている
const CAM_TILT := 0.1                # 吸い付いた時の、レンズの上向き（箱のふちを画面の下へ逃がし、城の上まで入れる）
const STACK := 1                     # カメラを載せる箱の数
const CAM_EDGE := 0.33               # カメラは、箱の真ん中よりこれだけ前のふちに載せる（箱の上の面が、画面に入らない）
const BOX_H := 0.2905                # 閉じた段ボール箱の高さ（拡大率 1 のとき。carton.gd のふたの上の面）
const Carton := preload("res://scripts/carton.gd")

var game: Node
var force := false                   # 自動確認でも出す
var root: Node3D
var guides: Array = []               # [{"name", "node", "mats", "ok"}, ...]
var _built := false
var _stack_top := 0.0
var _tripod := false
var _steady := {}                    # ホスト：吸い付いた物の、もとの重さ（物のID → kg。体が当たっても動かないよう、重くしてある間）
var _again := {}                     # ホスト：そろえ直しの予定（物のID → [場所, 置き方, あと何秒, あと何回]）
var _held := {}                      # ホスト：ひとつ前のコマで、誰かが持っていた物（物のID → true）


func active() -> bool:
	var flow: Node = game.production
	if flow == null or not (bool(flow.daily) or force):
		return false
	return int(flow.phase) in [2, 4] and bool(flow.job().get("debut", false)) and flow.shoots_home()


func _process(delta: float) -> void:
	var on := active()
	if on and (not _built or _tripod != bool(game.film.get("tripod"))):
		_build()
	if root != null:
		root.visible = on
	if not on:
		_again.clear()
	if not on and not _steady.is_empty():
		for pid: int in _steady.keys():
			_loosen(pid)
	if on:
		if Net.is_host():
			_catch_released()
			_settle_again(delta)
		_check(delta)
		_show(delta)


# 講師が案内している間は、いまの番の影だけ。合わせたら、少しの間だけ緑で残す。案内が無ければ（確認など）全部
func _show(delta: float) -> void:
	var teacher: Node = game.hooks.feature("day1_guide")
	var teaching: bool = teacher != null and bool(teacher.on)
	var now: Array = SHOWN.get(str(teacher.step), []) if teaching else []
	for g: Dictionary in guides:
		g["on"] = teaching and g["name"] in now
		var showing: bool = not teaching or (g["name"] in now and not bool(g.get("set", false)))
		g["left"] = LINGER if showing else maxf(0.0, float(g.get("left", 0.0)) - delta)
		(g["node"] as Node3D).visible = float(g["left"]) > 0.0


# 影を作る（はじめて出すとき・三脚の有り無しが変わったとき）
func _build() -> void:
	if root != null:
		root.queue_free()
	guides = []
	_built = true
	var flow: Node = game.production
	var o: Vector3 = flow.HOME_SET
	root = Node3D.new()
	root.name = "HoloGuides"
	game.add_child(root)
	var film: RigidBody3D = game.film
	_tripod = film.get("tripod") == null or bool(film.tripod)
	_stack_top = 0.0
	if not _tripod:
		# 台は、ふたを閉じた段ボール箱（影の形も、閉じた箱）
		var box: Node = _one("carton")
		if box != null:
			var shape: Node3D = Carton.closed_model(float(game.stage.DEFS["carton"]["scale"]))
			for k in STACK:
				_add("box%d" % k, shape, o + CAM_AT + Vector3(0, _stack_top, 0), 0.0)
				_stack_top += BOX_H * float(game.stage.DEFS["carton"]["scale"])
			shape.free()
	_add("camera", film.visual, o + CAM_AT + Vector3(0, _stack_top, 0.0 if _tripod else -CAM_EDGE), 0.0)
	# 役者の立ち位置（印）は、1日目の案内に入れない（2026-10-24 ユーザー：分かりづらく、意味がない）
	var flat: Node = _one("flat")
	if flat != null:
		_add("castle", flat.visual, o + CASTLE_AT, 0.0)
	var boom: Node = _one("boomflat")
	if boom != null:
		_add("blast", boom.visual, o + FLAT_AT, 0.0)
	var lamp: Node = _one("spot")
	if lamp != null:
		_add("light", lamp.visual, o + LIGHT_AT, PI)      # 灯体の前は +z（城のほうへ向ける）
	var sheet: Node = _one("cardboard")
	if sheet != null:
		_add("sign", sheet.visual, o + SIGN_AT, 0.0)


func _one(kind: String) -> Node:
	for p: Node in game.props.values():
		if p.kind == kind and p.visual != null:
			return p
	return null


func _material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = HOLO
	mat.set_shader_parameter("tint", BLUE)
	mat.set_shader_parameter("base_alpha", 0.45)
	mat.set_shader_parameter("flicker", 0.15)
	return mat


func _holo(node: Node3D, mat: ShaderMaterial) -> void:
	for mesh: Node in [node] + node.find_children("*", "", true, false):
		if mesh is GeometryInstance3D:
			(mesh as GeometryInstance3D).material_override = mat
			(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh is VisualInstance3D:
			(mesh as VisualInstance3D).layers = CREW_LAYER


# 本物の物の見た目を写して、影にする
func _add(gname: String, visual: Node3D, at: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	holder.name = gname
	holder.position = at
	holder.rotation.y = yaw
	root.add_child(holder)
	var copy: Node3D = visual.duplicate(0)
	for s: Node in copy.find_children("*", "", true, false):
		# 写しには、形だけあればよい（動きの再生機・覗き窓のカメラ・明かり・音・当たりは要らない）
		if not (s is Node3D) or s is Camera3D or s is Light3D or s is CollisionObject3D or s is AudioStreamPlayer3D or s is GPUParticles3D:
			if is_instance_valid(s) and not s.is_queued_for_deletion():
				s.queue_free()
	holder.add_child(copy)
	var mat := _material()
	_holo(copy, mat)
	guides.append({"name": gname, "node": holder, "mats": [mat], "ok": false})


# 合っているかを見て、色を変える（"ok"。手に持ったままでも、合えば緑になる＝ここで離せばよいと分かる）。
# "set" は、手を離して置いてある（講師は、これを見て次へ進む。持っている間に次の話を始めない）
func _check(delta: float) -> void:
	for g: Dictionary in guides:
		g["calm"] = float(g.get("calm", 0.0)) + delta if _fits(g, false) else 0.0
		g["set"] = float(g["calm"]) >= SETTLE
		var ok: bool = bool(g["set"]) or _fits(g, true)
		if ok != bool(g["ok"]):
			g["ok"] = ok
			for m: ShaderMaterial in g["mats"]:
				m.set_shader_parameter("tint", GREEN if ok else BLUE)
			if ok:
				Sfx.play("ui_select", (g["node"] as Node3D).global_position, -10.0)


# その影の所に、合う物があるか（held＝手に持っている物も数える）
func _fits(g: Dictionary, held: bool) -> bool:
	var flow: Node = game.production
	var at: Vector3 = (g["node"] as Node3D).global_position
	var name: String = g["name"]
	match name:
		"box0", "box1":
			# ふたの開いた箱は、数えない（上に物が載らない）
			return _near_any(at, func(p: Node3D) -> bool:
				return p.kind == "carton" and not bool(p.opened) and (held or int(p.holder) == 0) and absf(p.global_position.y - at.y) < (0.35 if held else 0.2), NEAR + 0.2)
		"camera":
			var film: Node3D = game.film
			return (held or int(film.holder) == 0) and _flat_dist(film.global_position, at) < NEAR and film.global_position.y > flow.HOME_SET.y + CAM_AT.y + _stack_top * 0.6
		"castle":
			return _near_any(at, func(p: Node3D) -> bool: return (flow.role_of(p) == "castle" or p.kind == "flat") and (held or int(p.holder) == 0), 1.1)
		"blast":
			return _near_any(at, func(p: Node3D) -> bool: return p.kind == "boomflat" and (held or int(p.holder) == 0), 1.1)
		"light":
			return _near_any(at, func(p: Node3D) -> bool: return p.kind == "spot" and (held or int(p.holder) == 0), 1.1)
		"sign":
			return _near_any(at, func(p: Node3D) -> bool: return p.kind == "cardboard" and (held or int(p.holder) == 0), 1.1)
	return false


# 手を離した物が、いまの番の影のそばにあれば、影の所へ吸い付ける（ホスト）
func _catch_released() -> void:
	var now := {}
	for pid: int in game.props:
		var p: Node = game.props[pid]
		if int(p.holder) != 0:
			now[pid] = true
			if _steady.has(pid):
				_loosen(pid)
		elif _held.has(pid) and not p.absent and int(p.rider_of) == 0:
			_snap(p)
	_held = now


func _snap(p: RigidBody3D) -> void:
	for g: Dictionary in guides:
		if not bool(g.get("on", false)) or bool(g.get("set", false)) or not _catches(g, p):
			continue
		var to: Transform3D = (g["node"] as Node3D).global_transform
		if g["name"] == "castle" and p.global_basis.z.dot(to.basis.z) < FLIP_DOT:
			to.basis = to.basis * Basis(Vector3.UP, PI)
		var from: Transform3D = p.global_transform
		var state: Array = p.get_state()
		state[0] = to.origin
		state[1] = Quaternion(to.basis.orthonormalized())
		state[2] = false
		if g["name"] == "camera":
			state[3] = 0.0          # 首振りはまっすぐ、上下は少し見上げる
			state[4] = CAM_TILT
		p.restore(state)
		# 体が当たるだけで、カメラの向きが変わる・看板が倒れる、を防ぐ（player.gd は、8kg より重い物を押さない）
		_steady[p.pid] = p.mass
		p.mass = maxf(p.mass, STEADY_MASS)
		if game.clapper != null and p != game.clapper:
			p.add_collision_exception_with(game.clapper)      # 手に持ったカチンコが、カメラの向きを変えない
		_again[p.pid] = [to.origin, state, RETRY, 1 << 30 if g["name"] in ["box0", "camera"] else RETRIES]
		game.host_ev("holo_snap", [p.pid, from.origin, Quaternion(from.basis.orthonormalized())])
		return


# 影の所に人の足があると、そろえた物が押し出される。人がどいたら、もう一度そろえる（ホスト）。
# カメラとその台だけは、撮り終わるまで見ておく：運んでいる板が当たってずれても、元の所へ戻す（人が持ち上げたら、やめる）
func _settle_again(delta: float) -> void:
	for pid: int in _again.keys():
		var row: Array = _again[pid]
		var p: Node3D = game.props.get(pid)
		row[2] = float(row[2]) - delta
		if p == null or p.absent or int(p.holder) != 0 or int(row[3]) <= 0:
			_again.erase(pid)
		elif float(row[2]) <= 0.0:
			row[2] = RETRY
			row[3] = int(row[3]) - 1
			var turn := (p.global_basis.get_rotation_quaternion() as Quaternion).angle_to(row[1][1])
			if p.global_position.distance_to(row[0]) < 0.06 and turn < 0.05:
				if int(row[3]) < RETRIES:
					_again.erase(pid)
			elif not _crew_at(row[0], maxf(p.half.x, p.half.z)):
				p.restore((row[1] as Array).slice(0, 3) + (p.get_state() as Array).slice(3))


func _crew_at(at: Vector3, reach: float) -> bool:
	for pl: Node3D in game.players.values():
		if _flat_dist(pl.global_position, at) < reach + 0.35:
			return true
	return false


# 持ち上げた（または撮影が終わった）：重さを戻す
func _loosen(pid: int) -> void:
	if game.props.has(pid):
		game.props[pid].mass = float(_steady[pid])
		if game.clapper != null:
			game.props[pid].remove_collision_exception_with(game.clapper)
	_steady.erase(pid)


# 離した所が、その影に吸い付く近さか
func _catches(g: Dictionary, p: Node3D) -> bool:
	var at: Vector3 = (g["node"] as Node3D).global_position
	var name: String = g["name"]
	var up: float = p.global_position.y - at.y
	match name:
		"box0":
			return p.kind == "carton" and not bool(p.opened) and _flat_dist(p.global_position, at) < 0.8 and up < (1.4 if STACK == 1 else 0.3)
		"box1":
			# 1つ目の箱の上まで持ち上げてあれば、上に載る
			return p.kind == "carton" and not bool(p.opened) and _flat_dist(p.global_position, at) < 0.8 and up > -0.45 and _box_ready()
		"camera":
			return p == game.film and _flat_dist(p.global_position, at) < 0.8 and up > -0.6
		"castle":
			return p.kind == "flat" and _flat_dist(p.global_position, at) < 1.2
		"blast":
			return p.kind == "boomflat" and _flat_dist(p.global_position, at) < 1.2
		"light":
			return p.kind == "spot" and _flat_dist(p.global_position, at) < 1.2
		"sign":
			return p.kind == "cardboard" and _flat_dist(p.global_position, at) < 1.2
	return false


# 1つ目の箱が、置いてあるか
func _box_ready() -> bool:
	for g: Dictionary in guides:
		if g["name"] == "box0":
			return _fits(g, false)
	return false


func hook_events() -> Array:
	return ["holo_snap"]


# 吸い付く動き：体（当たり判定）はすぐ影の所へ。見た目だけ、離した所から、少し行き過ぎて収まる（全員の画面）
func hook_event(_n: String, a: Array) -> void:
	var p: Node3D = game.props.get(int(a[0]))
	if p == null or p.visual == null:
		return
	if not p.has_meta("snap_home"):
		p.set_meta("snap_home", (p.visual as Node3D).transform)
	var home: Transform3D = p.get_meta("snap_home")
	var target: Transform3D = p.global_transform if Net.is_host() else Transform3D(Basis(a[2] as Quaternion), a[1] as Vector3)
	var start: Transform3D = target.affine_inverse() * Transform3D(Basis(a[2] as Quaternion), a[1] as Vector3) * home
	var visual: Node3D = p.visual
	visual.transform = start
	var from_turn := start.basis.get_rotation_quaternion()
	var to_turn := home.basis.get_rotation_quaternion()
	var size := Basis.from_scale(home.basis.get_scale())
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(visual):
			visual.transform = Transform3D(Basis(from_turn.slerp(to_turn, clampf(k, 0.0, 1.0))) * size, start.origin.lerp(home.origin, k)), 0.0, 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(visual):
			visual.transform = home)
	Sfx.play("drop", p.global_position, -8.0)


# まだ影に合わせていない物の数（HUD の案内に使う）
func left() -> int:
	var n := 0
	for g: Dictionary in guides:
		if not bool(g.get("ok", false)):
			n += 1
	return n


func done(gname: String) -> bool:
	for g: Dictionary in guides:
		if g["name"] == gname:
			return bool(g.get("set", false))
	return false


func _near_any(at: Vector3, want: Callable, reach: float) -> bool:
	for p: Node3D in game.props.values():
		if not p.absent and want.call(p) and _flat_dist(p.global_position, at) < reach:
			return true
	return false


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
