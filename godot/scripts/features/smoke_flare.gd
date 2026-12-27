extends Node
## 発煙筒（会社の備品。3本）。F で火をつけると、白い煙が出続ける。もう一度 F でふたをすると、止まる
##   ・置く・投げる・台車に載せて引く、のどれでも、口から煙が湧く。点火トーチの炎を近づけても、火がつく
##   ・煙は、送風機と現場の突風と爆風で流れ、通る人に押される。風に当たるほど早く散る
##   ・1本で BURN 秒ぶん。ふたをすれば残りは減らない。使った分は、次の日の朝に戻る（撮り直しでは戻らない）
##   ・濃い煙の向こうの人・物は、撮影の判定でも写っていない事になる（役者も、隠したいスタッフ・ロープも）。薄ければ、人影でも写る
##   ・煙の中から人が現れる所が映ると、「煙から現れる」が1つの出来事になる（onlookers.gd・order_cards.gd・試写会のひとこと）
##   ・X の演出「煙幕」は別の物で、今までどおり、見物人の目だけを隠す
## 決めるのはホスト（火・ふた・残り）。"smoke_lit" の合図で全員へ。煙のかたまりは、同じ合図と同じ風から、各自の画面で計算する（vfx/vfx_haze.gd）。
## 撮影の判定は、ホストの画面に出ているかたまりで測る（judge.gd の veiled）
const Prop := preload("res://scripts/prop.gd")
const PropShapes := preload("res://scripts/prop_shapes.gd")
const Haze := preload("res://vfx/vfx_haze.gd")
const MODEL := "res://assets/production/rig/smoke_flare.glb"
const HOMES := [Vector3(65.5, 0.05, 24.6), Vector3(65.78, 0.05, 24.72), Vector3(65.55, 0.05, 24.9)]      # 板ガラスの台のとなり

const BURN := 50.0                      # 1本で出る秒数
const EVERY := 0.32                     # かたまりが湧く間隔（秒）
const MOUTH := Vector3(0, 0.304, 0)     # 煙の出る口
const HIDE := 0.25                      # 光の残りが、これより少なければ「煙で見えない」
const CLEAR := 0.62                     # 　〃　　　　、これより多ければ「はっきり見える」
const HID_SEC := 0.4                    # これだけ隠れていてから、
const OUT_SEC := 4.0                    # この間に、はっきり見えれば「煙から現れた」
const GUST_SEC := 2.2                   # 突風の後も、空気が動いている秒数

var game: Node
var haze: Node3D
var flares: Array = []
var lit := {}                           # 物のID → true
var left := {}                          # 物のID → 残りの秒
var count := {}                         # 物のID → 何個めのかたまりまで出したか
var filmed: Array = []                  # ホスト：このテイクで、煙から人が現れた時刻
var _by_take := {}
var _acc := {}
var _mouth_was := {}
var _bodies_was := {}
var _gust := Vector3.ZERO
var _gust_t := 0.0
var _hid := {}                          # ホスト：役者の番号 → [隠れている秒, 最後に隠れていた時刻]
var _trial := {}
var _live: Array = []
var _back := {}                         # 逆回し：t・sec・state・at（[場所, 年] の控え）
var _hiss := 0.0
var _caps := {}                         # 物のID → ふたの飛び方 [経った秒, 向き]


func setup() -> void:
	process_physics_priority = 30
	haze = Haze.new()
	game.add_child(haze)
	haze.wind = wind_at
	for i in HOMES.size():
		var p: RigidBody3D = game.stage._register(build_body(game.stage), HOMES[i], float(i) * 2.2)
		flares.append(p)
		left[p.pid] = BURN
		count[p.pid] = 0
		if Net.is_host() and game.production != null:
			game.production._home_layout[p.pid] = p.get_state()


# 物の体を1つ作る（tools/collider_audit.gd も使う）
static func build_body(stage: Node3D) -> RigidBody3D:
	var p: RigidBody3D = Prop.new()
	p.kind = "smoke_flare"
	p.label = "発煙筒"
	p.mass = 0.6
	var root := Node3D.new()
	root.add_child((load(MODEL) as PackedScene).instantiate())
	p.visual = root
	p.add_child(root)
	var box: AABB = stage.merged_aabb(root)
	p.center = box.get_center()
	p.half = box.size * 0.5
	p.hold_min = 1.1
	PropShapes.build(p, "smoke_flare")
	return p


# ---- 見る側が使う ----

# from から to までの煙で、光がどれだけ残るか（1＝煙なし、0＝何も見えない）
func clear(from: Vector3, to: Vector3) -> float:
	return exp(-float(haze.thick(from, to))) if haze != null else 1.0


# 濃くて、向こうが見えないか（judge.gd・production_notes.gd）
func veiled(from: Vector3, to: Vector3) -> bool:
	return haze != null and not haze.puffs.is_empty() and clear(from, to) < HIDE


# ---- 風 ----

func wind_at(at: Vector3) -> Vector3:
	var out := Vector3.ZERO
	var rig: Node = game.hooks.feature("contraptions")
	if rig != null:
		for pid: int in rig.fans:
			var f: Node3D = game.props.get(pid)
			if f != null and not f.absent and rig.in_wind(f, at):
				var dir: Vector3 = f.global_basis.z.normalized()
				out += dir * lerpf(5.0, 1.0, clampf((at - rig.fan_hub(f)).dot(dir) / float(rig.WIND_REACH), 0.0, 1.0))
	if _gust_t > 0.0:
		out += _gust * 5.5 * smoothstep(0.0, 1.0, _gust_t / GUST_SEC)
	return out


# ---- 操作 ----

func _busy() -> bool:
	return game.replaying or game.input_locked or game.state not in [game.S.PREP, game.S.TAKE]


func _mine(me: Node) -> RigidBody3D:
	if _busy() or me == null:
		return null
	var p: RigidBody3D = game.props.get(me.held) if int(me.held) != 0 else me.target as RigidBody3D
	return p if p != null and p in flares else null


func hook_f(me: Node) -> bool:
	var p := _mine(me)
	if p == null or float(left[p.pid]) <= 0.0:
		return false
	h_flare.rpc_id(1, p.pid)
	return true


func hook_hud(me: Node, _label: String, _keys: String) -> Dictionary:
	var p := _mine(me)
	if p == null:
		return {}
	var words := "もう空っぽ。煙は出ない" if float(left[p.pid]) <= 0.0 else "F ふたをする（煙を止める）" if lit.has(p.pid) else "F 火をつける（煙が出る）"
	return {"keys_all": words + "\n" + str(game.hold_hint())} if int(me.held) == p.pid else {"keys": words}


@rpc("any_peer", "call_local", "reliable")
func h_flare(pid: int) -> void:
	var p: RigidBody3D = game.props.get(pid)
	var who := Net.sender()
	var pl: Node3D = game.players.get(who)
	if not Net.is_host() or pl == null or p == null or not (p in flares) or p.absent or _host_busy():
		return
	if p.holder != who and (p.holder != 0 or pl.global_position.distance_to(p.global_position) > 4.0):
		return
	host_light(p, not lit.has(pid))


func _host_busy() -> bool:
	return game.replaying or game.state not in [game.S.PREP, game.S.TAKE] or not _back.is_empty()


func host_light(p: RigidBody3D, on: bool) -> void:
	if on == lit.has(p.pid) or (on and float(left[p.pid]) <= 0.0):
		return
	game.host_ev("smoke_lit", [int(p.pid), on, float(left[p.pid]), int(count[p.pid])])


# ---- 合図 ----

func hook_events() -> Array:
	return ["smoke_lit", "smoke_set", "smoke_back", "smoke_clear"]


func hook_rec_events() -> Array:
	return ["smoke_lit", "smoke_set"]


func hook_event(n: String, a: Array) -> void:
	match n:
		"smoke_lit":
			var pid := int(a[0])
			left[pid] = float(a[2])
			count[pid] = int(a[3])
			_acc[pid] = EVERY
			_mouth_was.erase(pid)
			var p: Node3D = game.props[pid]
			if bool(a[1]):
				lit[pid] = true
				_caps[pid] = [0.0, Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0)).normalized()]
				Sfx.play("unfix", p.global_position, -4.0)
				Sfx.play("whoosh_soft", p.global_position, -8.0)
			else:
				lit.erase(pid)
				_caps[pid] = [-1.0, Vector3.ZERO]
				Sfx.play("fix" if float(left[pid]) > 0.0 else "drop", p.global_position, -8.0)
		"smoke_set":
			_apply(a)
		"smoke_clear":
			lit = {}
			haze.hurry = 9.0
			_show_caps()
		"smoke_back":
			_back = {"t": 0.0, "sec": maxf(float(a[0]), 0.1), "state": a[1], "at": haze.puffs.map(func(p: RefCounted) -> Array: return [p.pos, p.age])}


func hook_core_event(n: String, a: Array) -> void:
	if n == "burst" and haze != null:
		# 爆風は、煙を丸く押しのける
		for p: RefCounted in haze.puffs:
			var off: Vector3 = p.pos - (a[0] as Vector3)
			var d := off.length()
			if d < 5.5:
				p.vel += (off / maxf(d, 0.2) + Vector3.UP * 0.3) * 8.0 * (1.0 - d / 5.5)


# 現場の突風（features/site_gust.gd が、全員の画面で受けた時に知らせる）
func gust(dir: Vector3) -> void:
	_gust = dir
	_gust_t = GUST_SEC


func _state() -> Array:
	return [lit.duplicate(), left.duplicate(), count.duplicate(), haze.snapshot()]


func _apply(a: Array) -> void:
	lit = (a[0] as Dictionary).duplicate()
	left = (a[1] as Dictionary).duplicate()
	count = (a[2] as Dictionary).duplicate()
	haze.restore(a[3])
	_acc = {}
	_mouth_was = {}
	_back = {}
	_show_caps()


func hook_sync(who: int) -> void:
	if Net.is_host() and who != Net.my_id():
		game.ev.rpc_id(who, "smoke_set", _state())


# ---- 毎コマ ----

func _physics_process(delta: float) -> void:
	if game == null or haze == null or game.get("production") == null:
		return
	_gust_t = maxf(0.0, _gust_t - delta)
	if not _back.is_empty():
		_rewind(delta)
		return
	_people(delta)
	for p: RigidBody3D in flares:
		if not lit.has(p.pid) or p.absent:
			continue
		var at: Vector3 = p.global_transform * MOUTH
		var was: Vector3 = _mouth_was.get(p.pid, at)
		_mouth_was[p.pid] = at
		left[p.pid] = maxf(0.0, float(left[p.pid]) - delta)
		_acc[p.pid] = float(_acc.get(p.pid, 0.0)) + delta
		while float(_acc[p.pid]) >= EVERY:
			_acc[p.pid] = float(_acc[p.pid]) - EVERY
			count[p.pid] = int(count[p.pid]) + 1
			# 終わりぎわは、ぷすぷすと途切れる
			if float(left[p.pid]) > 3.0 or int(count[p.pid]) % 3 != 0:
				haze.emit(int(p.pid) * 1000 + int(count[p.pid]) % 1000, at, p.global_basis.y.normalized(), ((at - was) / delta).limit_length(6.0), _floor(at))
		if Net.is_host() and float(left[p.pid]) <= 0.0 and not game.replaying:
			host_light(p, false)
	if Net.is_host() and not game.replaying:
		_watch_trial()
		_torches()
		_watch_out(delta)


func _floor(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.1, 0), at + Vector3.DOWN * 14.0, Prop.L_WORLD)
	var hit := haze.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3).y if not hit.is_empty() else at.y - 0.3


# 煙を押す人（自分の画面で見えている動きから、速さを出す）
func _people(delta: float) -> void:
	haze.bodies = []
	if haze.puffs.is_empty():
		_bodies_was.clear()
		return
	for b: Node3D in (game.players as Dictionary).values() + game.actors:
		if not b.visible:
			continue
		var at := b.global_position + Vector3(0, 0.9, 0)
		var was: Vector3 = _bodies_was.get(b.get_instance_id(), at)
		_bodies_was[b.get_instance_id()] = at
		var v := (at - was) / delta
		if v.length() > 0.6 and v.length() < 14.0:
			haze.bodies.append([at, v])


# トーチの炎を近づけると、火がつく
func _torches() -> void:
	var rig: Node = game.hooks.feature("contraptions")
	if rig == null or (rig.flames as Dictionary).is_empty() or _host_busy():
		return
	for pid: int in rig.flames:
		var t: Node3D = game.props.get(pid)
		if t == null:
			continue
		var head: Vector3 = t.global_transform * (rig.TORCH_HEAD as Vector3)
		for p: RigidBody3D in flares:
			if not p.absent and not lit.has(p.pid) and head.distance_to(p.global_transform * MOUTH) <= float(rig.FLAME_REACH) + 0.15:
				host_light(p, true)


# 煙の中から、人が現れる所が映ったか
func _watch_out(delta: float) -> void:
	if game.state != game.S.TAKE or game.take_held() or (haze.puffs.is_empty() and _hid.is_empty()):
		return
	var film: Node3D = game.program_camera()
	var cam: Camera3D = film.view_cam
	var t: float = game.take_t
	var space: PhysicsDirectSpaceState3D = film.get_world_3d().direct_space_state
	for i in game.actors.size():
		var a: Node3D = game.actors[i]
		if not game.judge._in_frame(cam, Vector2(film.view.size), a.chest_pos()):
			_hid.erase(i)
			continue
		var see := clear(cam.global_position, a.chest_pos())
		var h: Array = _hid.get(i, [0.0, t])
		if see < HIDE:
			_hid[i] = [float(h[0]) + delta, t]
		elif float(h[0]) >= HID_SEC and t - float(h[1]) <= OUT_SEC:
			if see >= CLEAR and not game.judge._blocked(space, cam.global_position, a.chest_pos(), [film.get_rid()]):
				_hid.erase(i)
				filmed.append(t)
				var crowd: Node = game.hooks.feature("onlookers")
				if crowd != null:
					crowd.note("emerge", a.chest_pos())
		elif float(h[0]) > 0.0:
			_hid.erase(i)


func _process(delta: float) -> void:
	if game == null or haze == null:
		return
	# シューッと鳴り続ける（導火線と同じ音を、小さく）
	_hiss -= delta
	if _hiss <= 0.0:
		_hiss = randf_range(0.12, 0.24)
		for p: RigidBody3D in flares:
			if lit.has(p.pid) and not p.absent and Sfx.has_sound("fuse"):
				Sfx.play("fuse", p.global_transform * MOUTH, -17.0)
	for pid: int in _caps.keys():
		_move_cap(pid, delta)


# ---- ふた ----

func _cap(pid: int) -> Node3D:
	var p: Node3D = game.props.get(pid)
	return p.visual.find_child("futa", true, false) as Node3D if p != null and p.visual != null else null


func _show_caps() -> void:
	_caps.clear()
	for p: RigidBody3D in flares:
		var cap := _cap(p.pid)
		if cap != null:
			cap.position = MOUTH
			cap.rotation = Vector3.ZERO
			cap.scale = Vector3.ONE
			cap.visible = not lit.has(p.pid)


# 点ける：ひもに引かれて一度しゃがみ → ぽんと飛んで、くるくる落ちて消える。止める：上から落ちてきて、つぶれて、はまる
func _move_cap(pid: int, delta: float) -> void:
	var cap := _cap(pid)
	if cap == null:
		_caps.erase(pid)
		return
	var row: Array = _caps[pid]
	var t := float(row[0]) + delta
	row[0] = t
	cap.visible = true
	if t < 0.0 or row[1] == Vector3.ZERO:
		var k := clampf((t + 1.0) / 0.16, 0.0, 1.0)
		var land := clampf((t + 1.0 - 0.16) / 0.18, 0.0, 1.0)
		cap.position = MOUTH + Vector3(0, 0.22 * (1.0 - k * k), 0)
		cap.rotation = Vector3.ZERO
		var press := sin(land * PI) * 0.35
		cap.scale = Vector3(1.0 + press * 0.5, 1.0 - press, 1.0 + press * 0.5)
		if land >= 1.0:
			cap.scale = Vector3.ONE
			_caps.erase(pid)
		return
	if t < 0.09:
		var k := t / 0.09
		cap.scale = Vector3(1.0 + 0.18 * k, 1.0 - 0.35 * k, 1.0 + 0.18 * k)
		return
	var f := t - 0.09
	var out: Vector3 = row[1]
	cap.scale = Vector3(1.0, 1.0 + 0.4 * maxf(0.0, 1.0 - f * 8.0), 1.0)
	cap.position = MOUTH + out * 0.9 * f + Vector3(0, 3.4 * f - 5.5 * f * f, 0)
	cap.rotation = Vector3(out.z, 0, -out.x) * 9.0 * f
	if cap.position.y < 0.03:
		cap.visible = false
		_caps.erase(pid)


# ---- 試し運転・テイク・見返し・一日 ----

# 逆回し：煙が、だんだん速く、筒の口へ吸いこまれて戻る
func _rewind(delta: float) -> void:
	_back["t"] = float(_back["t"]) + delta
	var k := clampf(float(_back["t"]) / float(_back["sec"]), 0.0, 1.0)
	var e := k * k
	var list: Array = _back["at"]
	for i in mini(list.size(), haze.puffs.size()):
		var p: RefCounted = haze.puffs[i]
		p.pos = (list[i][0] as Vector3).lerp(p.from, e)
		p.vel = Vector3.ZERO
		p.age = float(list[i][1]) * (1.0 - e)
	if k >= 1.0:
		_apply(_back["state"])


# ready＝テイクを始める直前（rig_run.gd が、試し運転を一瞬で戻した後）
# 何もつながっていなくて、スイッチがひとりでに上がっただけの時は、煙はそのまま
func _watch_trial(ready: bool = false) -> void:
	var rig: Node = game.hooks.feature("rig_run")
	if rig == null:
		return
	if not (rig.run as Dictionary).is_empty():
		if _trial.is_empty():
			_trial = {"state": _state(), "sent": false}
		elif bool(rig.rewinding()) and not bool(_trial["sent"]) and _smoked(_trial["state"]):
			_trial["sent"] = true
			game.host_ev("smoke_back", [float(rig._back["sec"]), _trial["state"]])
	elif not _trial.is_empty():
		var was := _trial
		_trial = {}
		if (ready or bool(was["sent"])) and _smoked(was["state"]) and game.state in [game.S.PREP, game.S.COUNTDOWN, game.S.TAKE]:
			game.host_ev("smoke_set", was["state"])


# 試し運転の間に、煙が出たか
func _smoked(was: Array) -> bool:
	return str(count) != str(was[2]) or str(lit) != str(was[0])


func hook_take_ready() -> void:
	_watch_trial(true)


func hook_take_start() -> void:
	filmed = []
	_hid = {}
	game._rec_events.append([0.0, "smoke_set", _state()])


func hook_take_resume() -> void:
	_hid = {}
	game._rec_events.append([float(game.take_t), "smoke_set", _state()])


func hook_take_cut() -> void:
	_by_take[(game.takes as Array).size() - 1] = filmed.duplicate()


# 試写会で、依頼主がひとこと
func hook_premiere_cues(index: int) -> Array:
	var times: Array = _by_take.get(index, [])
	return [] if times.is_empty() else [[float(times[0]) + 0.3, "おお……煙の中から、来た！", "wow"]]


# 撮り直し：火は止めて、煙はすぐ晴らす。使った分は戻らない
func hook_retake_done() -> void:
	game.host_ev("smoke_clear", [])


func hook_playback(on: bool) -> void:
	if on:
		_live = _state()          # 見返しの始まりの様子は、記録の頭の "smoke_set" が作る
	elif not _live.is_empty():
		game.host_ev("smoke_set", _live)
		_live = []


func hook_new_job() -> void:
	_by_take.clear()
	filmed = []


func hook_depart() -> void:
	game.host_ev("smoke_clear", [])


func hook_return_office() -> void:
	game.host_ev("smoke_clear", [])


# 次の日の朝：3本とも、新しい物になる
func hook_office_ready() -> void:
	if not Net.is_host():
		return
	var full := {}
	var none := {}
	for p: RigidBody3D in flares:
		full[p.pid] = BURN
		none[p.pid] = 0
	game.host_ev("smoke_set", [{}, full, none, []])
