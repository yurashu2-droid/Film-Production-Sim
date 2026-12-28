extends Node
## 仕掛けワゴン：仕掛けの部品（滑車・押しボタン・点火トーチ・目覚まし時計・びっくりパンチ。features/contraptions.gd）の置き場と、合図の大もと。
##   ・部品は、板と棚の影絵の所に掛けてある。左クリックで取る。部品を持ってワゴンのそばで離すと、自分の影絵へ戻る
##   ・カチンコの線：装置を持ってワゴンを見て F で、だいだいのケーブルがつながる。本番のカチンコが鳴ると、ワゴンの耳（メガホン）が聞いて、
##     つないだ装置へ合図が出る。誰も手を触れなくても、仕掛けが動き出す
##   ・大きなスイッチ：手ぶらでワゴンを見て F。下ろすと、カチンコが鳴ったのと同じ合図が出る（試し運転）。上げると、動いた物が元へ戻る（rig_run.gd）。
##     本番中は、下ろすだけ（その場で合図を出す。戻しはしない）
##   ・横木の電球：仕掛けがひとりでに続いた段の数だけ、左から点く
##   ・会社の機材なので、荷台に積まなくても現場へ運ばれる（production_flow.gd の GEAR_KINDS）。出発すると、置きっぱなしの部品はワゴンへ戻って付いてくる
## 掛けてある部品を動かすのはホスト（毎コマ、ワゴンの動きに合わせる）。どれが掛かっているかは "rig_slots" の合図で全員へ配る。
const Prop := preload("res://scripts/prop.gd")
const PropShapes := preload("res://scripts/prop_shapes.gd")
const HOME_AT := Vector3(80.4, 0.03, 9.7)       # 会社での置き場所：事務所と、機材置き場の間（production_flow.gd の GEAR_HOME と同じ）
const HOME_YAW := -PI * 0.42                    # 影絵の面を、事務所の出口へ向ける
# 部品の掛け場所（ワゴンから見た位置）。順番は contraptions.gd の KIT と同じ
const SLOTS := [
	["pulley", Vector3(-0.48, 0.94, -0.18)], ["pulley", Vector3(-0.16, 0.94, -0.18)],
	["buzzer", Vector3(-0.45, 0.802, 0.08)], ["buzzer", Vector3(-0.03, 0.802, 0.08)],
	["igniter", Vector3(0.16, 0.94, -0.13)], ["igniter", Vector3(0.48, 0.94, -0.13)],
	["timer", Vector3(0.40, 0.802, 0.08)],
	["punch", Vector3(-0.32, 0.236, -0.08)], ["punch", Vector3(0.32, 0.236, -0.08)],
]
const NEAR := 0.55                              # ワゴンから、これだけ離れた所で手を離しても、影絵へ戻る（m）
const LEVER_DOWN := deg_to_rad(160.0)
const LEVER_SEC := 0.16

var game: Node
var wagon: RigidBody3D
var slots := {}                                 # 掛けてある部品：物のID → SLOTS の番号
var down := false                               # スイッチが下りているか（全員の画面）
var _leaving := {}                              # ホスト：取ったばかりの部品（ワゴンから離れるまで、ぶつからない）
var _was_held := {}                             # ホスト：前のコマで、誰かが持っていた部品
var _last := Transform3D.IDENTITY               # ホスト：前のコマの、ワゴンの置き方
var _before := {}                               # ホスト：テイクを始める前の slots
var _playback := false
var _down_live := false                         # 見返しの前の、スイッチの位置
var _lamps: Array = []
var _lit := 0
var _horn_t := -1.0
var _lever_tw: Tween


static func home() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, HOME_YAW), HOME_AT)


static func slot_at(i: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, SLOTS[i][1])


# ワゴンの体（見た目と当たり判定）だけを作る（登録はしない。当たり判定の確認でも使う）
static func build_body() -> RigidBody3D:
	var p: RigidBody3D = Prop.new()
	p.kind = "rig_wagon"
	p.label = "仕掛けワゴン"
	p.mass = 34.0
	p.rolls = true
	var model: Node3D = (load("res://assets/production/rig/rig_wagon.glb") as PackedScene).instantiate()
	p.visual = model
	p.add_child(model)
	p.center = Vector3(0, 0.9, 0)
	p.half = Vector3(0.72, 0.93, 0.36)
	p.hold_min = 1.25
	PropShapes.build(p, "rig_wagon")
	p.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	p.center_of_mass = Vector3(0, 0.3, 0)
	p.angular_damp = 2.0
	return p


func setup() -> void:
	var p := build_body()
	wagon = game.stage._register(p, HOME_AT, HOME_YAW)
	if game.production != null and "_home_layout" in game.production:
		game.production._home_layout[p.pid] = p.get_state()
	for i in 6:
		_lamps.append(p.visual.find_child("Lamp_%d" % i, true, false))
	var rig := _rig()
	if rig != null:
		for i in mini(rig.parts.size(), SLOTS.size()):
			slots[rig.parts[i].pid] = i
	if Net.is_host():
		for pid: int in slots:
			_pin(game.props[pid])
	_last = wagon.global_transform


func _rig() -> Node:
	return game.hooks.feature("contraptions") if game.get("hooks") != null else null


func _run() -> Node:
	return game.hooks.feature("rig_run") if game.get("hooks") != null else null


func in_slot(pid: int) -> bool:
	return slots.has(pid)


# ---- 部品を掛ける・外す（ホスト） ----

func _pin(p: RigidBody3D) -> void:
	p.add_collision_exception_with(wagon)
	wagon.add_collision_exception_with(p)
	p.linear_velocity = Vector3.ZERO
	p.angular_velocity = Vector3.ZERO
	p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	p.freeze = true
	p._restore_pending = false          # 置き直しの途中だった物も、掛けた場所が正しい
	p.global_transform = wagon.global_transform * slot_at(int(slots[p.pid]))


func host_dock(p: RigidBody3D) -> bool:
	if slots.has(p.pid):
		return true
	var best := -1
	for i in SLOTS.size():
		if str(SLOTS[i][0]) == str(p.kind) and i not in slots.values():
			best = i
			break
	if best < 0 or p.absent:
		return false
	var rig := _rig()
	if rig != null and (rig.mounts as Dictionary).has(p.pid):
		rig.host_unmount(p)
	if p.holder != 0:
		game.host_release(p)
	if p.rider_of != 0:
		game.host_unload(p)
	if rig != null:
		rig.host_unplug(p.pid)
	slots[p.pid] = best
	if _leaving.erase(p.pid):
		_slip(p, false)
	_pin(p)
	game.host_ev("sfx", ["fix", p.global_position])
	_send()
	return true


# 掛けてある部品を、外へ出す（置き場所は、呼ぶ側が決める）
func host_undock(p: RigidBody3D) -> void:
	_free(p.pid)
	_send()


func _free(pid: int) -> void:
	slots.erase(pid)
	var p: RigidBody3D = game.props.get(pid)
	if p != null:
		p._apply_freeze()
		p.sleeping = false
		_leaving[pid] = true
		_slip(p, true)


# 取ったばかりの部品は、となりに掛かっている部品にも引っかからない。
# 引っかかると、手の中にあるはずの部品が、ワゴンに残ったままになる（ワゴンの裏から取った時に起きた）
func _slip(p: RigidBody3D, on: bool) -> void:
	for other: RigidBody3D in _rig().parts:
		if other == p:
			continue
		if on:
			p.add_collision_exception_with(other)
			other.add_collision_exception_with(p)
		elif not _leaving.has(other.pid):
			p.remove_collision_exception_with(other)
			other.remove_collision_exception_with(p)


func _send() -> void:
	game.host_ev("rig_slots", [slots.duplicate()])


func _physics_process(_delta: float) -> void:
	if game == null or wagon == null or not Net.is_host() or _playback or game.replaying:
		return
	var changed := false
	var moved: bool = wagon.global_transform != _last
	for pid: int in slots.keys():
		var p: RigidBody3D = game.props.get(pid)
		if p == null or p.absent or p.holder != 0 or p.fixed or p.global_position.distance_to(_last * (SLOTS[slots[pid]][1] as Vector3)) > 0.06:
			_free(pid)          # 誰かが取った（ほかの仕組みが、よそへ置いた）
			changed = true
			continue
		if not p.freeze:
			_pin(p)             # 物の置き直し（撮り直し・帰社）で、固めたのが解けた
		if moved:
			p.global_transform = wagon.global_transform * slot_at(int(slots[pid]))
	_last = wagon.global_transform
	# 本番中は、フィルムを止めている間に、スイッチが上がる（次のカチンコで、また落ちる）
	if down and game.state == game.S.TAKE and game.take_held():
		host_lever(false)
	for pid: int in _leaving.keys():
		var p: RigidBody3D = game.props.get(pid)
		if p == null or not near(p.center_global(), 0.25):
			if p != null:
				p.remove_collision_exception_with(wagon)
				wagon.remove_collision_exception_with(p)
				_slip(p, false)
			_leaving.erase(pid)
	# ワゴンのそばで手を離した部品は、影絵へ戻る
	var rig := _rig()
	if rig != null:
		for p: RigidBody3D in rig.parts:
			var held: bool = p.holder != 0
			if not held and bool(_was_held.get(p.pid, false)) and not slots.has(p.pid) and not p.absent and near(p.center_global(), NEAR):
				host_dock(p)
			_was_held[p.pid] = held
	if changed:
		_send()


# その点が、ワゴンのそば（まわりの箱を pad だけ広げた中）か
func near(at: Vector3, pad: float) -> bool:
	var q: Vector3 = wagon.global_transform.affine_inverse() * at
	return absf(q.x) < 0.72 + pad and absf(q.z) < 0.36 + pad and q.y > -0.3 and q.y < 1.9 + pad


# ---- 合図 ----

# カチンコが鳴った：スイッチがひとりでに落ちて、つないだ装置へ合図が出る（ホスト）。
# 何もつながっていなければ、何もしない（empty＝手でスイッチを下ろした時。つながっていなくても、鳴る）
func host_clap(empty: bool = false) -> void:
	var rig := _rig()
	if rig != null and not wagon.absent and (empty or not (rig.wires.get(wagon.pid, []) as Array).is_empty()):
		host_lever(true)
		rig.host_ring(wagon, 0)


func hook_take_start() -> void:
	host_clap()


# 耳が鳴った音にびくっと立ち上がる（全員の画面。contraptions.gd の _ring_seen から）
func horn_seen() -> void:
	_horn_t = 0.0
	Sfx.play("rig_horn", wagon.global_position)


func hook_events() -> Array:
	return ["rig_slots", "rig_lever"]


func hook_event(n: String, a: Array) -> void:
	if n == "rig_slots":
		if not Net.is_host():
			slots = (a[0] as Dictionary).duplicate()
	elif n == "rig_lever":
		_lever_seen(bool(a[0]), bool(a[1]) if a.size() > 1 else false)


func hook_rec_events() -> Array:
	return ["rig_lever"]


func hook_sync(who: int) -> void:
	if Net.is_host() and who != Net.my_id():
		game.ev.rpc_id(who, "rig_slots", [slots.duplicate()])
		game.ev.rpc_id(who, "rig_lever", [down, true])


# スイッチ（ホスト）。quiet＝音を出さずに、位置だけそろえる
func host_lever(on: bool, quiet: bool = false) -> void:
	if on != down or quiet:
		game.host_ev("rig_lever", [on, quiet])


func _lever_seen(on: bool, quiet: bool) -> void:
	down = on
	var lever: Node3D = wagon.visual.find_child("Lever", true, false)
	if lever == null:
		return
	if _lever_tw != null:
		_lever_tw.kill()
	var goal := LEVER_DOWN if on else 0.0
	if quiet:
		lever.rotation.x = goal
		return
	# 少し逆へ引いてから、ばたんと倒れて、はね返る
	_lever_tw = lever.create_tween()
	var back := -0.16 if on else LEVER_DOWN + 0.1
	_lever_tw.tween_property(lever, "rotation:x", back, 0.07).set_ease(Tween.EASE_OUT)
	_lever_tw.tween_property(lever, "rotation:x", goal, LEVER_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_lever_tw.tween_callback(func() -> void: Sfx.play("rig_lever", lever.global_position))
	_lever_tw.tween_property(lever, "rotation:x", goal - (0.14 if on else -0.14), 0.05)
	_lever_tw.tween_property(lever, "rotation:x", goal, 0.06)


# 元へ戻し終わった（全員の画面。rig_run.gd から）
func set_back() -> void:
	show_lamps(0)
	Sfx.play("fix", wagon.global_position)


# 電球を n 個まで点ける（全員の画面。rig_run.gd から）
func show_lamps(n: int) -> void:
	for i in _lamps.size():
		var lamp := _lamps[i] as MeshInstance3D
		if lamp == null:
			continue
		var on := i < n
		lamp.material_override = _lamp_mat() if on else null
		if on and i >= _lit:
			var tw := lamp.create_tween()
			tw.tween_property(lamp, "scale", Vector3.ONE * 1.5, 0.06)
			tw.tween_property(lamp, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		elif not on:
			lamp.scale = Vector3.ONE
	_lit = n


static var _bulb: StandardMaterial3D


static func _lamp_mat() -> StandardMaterial3D:
	if _bulb == null:
		_bulb = StandardMaterial3D.new()
		_bulb.albedo_color = Color("ffe9a8")
		_bulb.emission_enabled = true
		_bulb.emission = Color("ffc23a")
		_bulb.emission_energy_multiplier = 3.4
	return _bulb


func _process(delta: float) -> void:
	if _horn_t < 0.0 or wagon == null:
		return
	_horn_t += delta
	var horn: Node3D = wagon.visual.find_child("Horn", true, false)
	if horn == null:
		return
	var k := exp(-_horn_t * 6.0)
	horn.scale = Vector3.ONE * (1.0 + 0.35 * k * cos(_horn_t * 34.0))
	horn.rotation.z = 0.26 * k * sin(_horn_t * 40.0)
	if _horn_t > 1.0:
		_horn_t = -1.0
		horn.scale = Vector3.ONE
		horn.rotation.z = 0.0


# ---- 触る ----

# いま F を押すと起きること
func f_action(me: Node) -> String:
	if me == null or me.operating != 0 or me.target == null or not is_instance_valid(me.target) or game.production == null or game.replaying:
		return ""
	if me.target != wagon and not ("pid" in me.target and slots.has(int(me.target.pid))):
		return ""
	if game.state not in [game.S.PREP, game.S.TAKE]:
		return ""
	if me.held == 0:
		return "lever"
	var p: Node = game.props.get(me.held)
	return "hang" if p != null and p.kind in ["pulley", "buzzer"] else ""


func hook_f(me: Node) -> bool:
	match f_action(me):
		"lever":
			h_lever.rpc_id(1)
		"hang":
			h_hang.rpc_id(1)
		_:
			return false
	return true


func hook_hud(me: Node, _label: String, _keys: String) -> Dictionary:
	match f_action(me):
		"lever":
			var word := "F スイッチを上げる（元へ戻す）" if down and game.state == game.S.PREP else "F スイッチを下ろす（合図を出す）"
			var aimed: Node = me.target
			return {"label": "仕掛けワゴン" if aimed == wagon else str(aimed.label), "keys_all": word + ("\n左クリック 押して運ぶ" if aimed == wagon else "\n左クリック 取る")}
		"hang":
			return {"label": "仕掛けワゴン", "keys_all": "F 掛ける\n" + str(game.hold_hint())}
	return {}


func _close(who: int) -> bool:
	var pl: Node = game.players.get(who)
	return pl != null and pl.global_position.distance_to(wagon.global_position) <= game.Player.REACH + 1.6


@rpc("any_peer", "call_local", "reliable")
func h_lever() -> void:
	var who := Net.sender()
	if not Net.is_host() or game.replaying or not _close(who) or game.state not in [game.S.PREP, game.S.TAKE] or _run() == null:
		return
	_run().host_switch(who)


@rpc("any_peer", "call_local", "reliable")
func h_hang() -> void:
	var who := Net.sender()
	if not Net.is_host() or game.replaying or not _close(who):
		return
	var pl: Node = game.players.get(who)
	var p: Node = game.props.get(pl.held) if pl != null and pl.held != 0 else null
	if p != null and p.kind in ["pulley", "buzzer"]:
		host_dock(p)


# ---- 出発・帰社・撮り直し ----

# 出発する直前：荷台に積んでいない部品は、ワゴンに掛けて連れて行く
func hook_depart() -> void:
	var riding: Array = game.production.cargo(true)
	var rig := _rig()
	if rig == null:
		return
	for i in mini(rig.parts.size(), SLOTS.size()):
		var p: RigidBody3D = rig.parts[i]
		if p.pid not in riding and p.pid not in slots:
			host_dock(p)


# 帰社：部品は全部、影絵へ戻る（物の置き場所は、このあと production_flow.gd が戻す）
func hook_office_ready() -> void:
	if not Net.is_host():
		return
	var rig := _rig()
	if rig != null:
		for i in mini(rig.parts.size(), SLOTS.size()):
			host_dock(rig.parts[i])
	_last = wagon.global_transform


func hook_take_ready() -> void:
	_before = slots.duplicate()


func hook_retake_done() -> void:
	if not Net.is_host():
		return
	for pid: int in slots.keys():
		if not _before.has(pid):
			_free(pid)
	slots = _before.duplicate()
	for pid: int in slots:
		_pin(game.props[pid])
	_last = wagon.global_transform
	host_lever(false, true)
	_send()


func hook_playback(on: bool) -> void:
	_playback = on
	if on:
		_down_live = down
	elif Net.is_host():
		host_lever(_down_live, true)
		for pid: int in slots:
			_pin(game.props[pid])
		_last = wagon.global_transform
