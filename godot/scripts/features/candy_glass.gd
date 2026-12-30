extends Node
## 飴ガラス（撮影用の、割れやすい偽物のガラス）。会社の備品：窓の枠1つ・板ガラス3枚（1枚は枠に入っている）・びん3本
##   ・窓：走って突っこむと、割れて通り抜けられる（歩いただけでは、止まる）。転がした物・投げた物・爆風でも割れる
##   ・板ガラス：手で運ぶ大きな板。高い所から落とすと割れる（ぱたんと倒れただけなら平気）。割れた枠には、板を持って F ではめ直す
##   ・びん：振って人の頭に当てる・落とすと割れる
##   ・割れたら、その日はもう戻らない（火薬と同じ。撮り直しには、残りを使う）。次の日の朝、元の数に戻る。
##     試し運転（features/rig_run.gd）の間に割れた分だけは、巻き戻すと、破片が飛んで戻って元の板になる
##   ・破片は物ではない（vfx/vfx_glass_break.gd。割れてからの秒数の式だけで動く）。床に残り、撮り直しの時に片づく
##   ・スロー光線（features/slow_ray.gd）の中で割れると、破片もゆっくり飛ぶ
##   ・ガラスごしでも、撮影の判定は見える（枠の板は L_THIN。持てる板は judge.gd・production_notes.gd が see_through() で素通しにする）
##   ・割れた数には、お金を付けない。割れる所が映っていれば、「割れる」が1つの出来事になる（onlookers.gd・order_cards.gd・試写会のひとこと）
## 決めるのはホスト。割れた事は "glass_break"、今の様子は "glass_set" の合図で全員へ（どちらも見返しに残る）。
## 自分の体は自分の画面で動くので、走って突っこんだ時だけは、自分の画面で先に割って、ホストへ知らせる（待つと、窓の前で一度止まる）
const Prop := preload("res://scripts/prop.gd")
const PropShapes := preload("res://scripts/prop_shapes.gd")
const Break := preload("res://vfx/vfx_glass_break.gd")
const PANE_SHADER := preload("res://vfx/shaders/candy_pane.gdshader")
const FRAME_MODEL := "res://assets/production/rig/candy_frame.glb"
const RACK_MODEL := "res://assets/production/rig/candy_rack.glb"
const BOTTLE_MODEL := "res://assets/production/rig/candy_bottle.glb"

const SIZE := Vector2(1.20, 2.05)       # 板ガラス（枠の開口と同じ）
const OPEN_Y := 1.055                   # 枠の開口の真ん中の高さ
const BOTTLE := Vector2(0.115, 0.32)    # びんの太さ・高さ
# 会社の庭（クレーンの南）。門へ行く道・トラックに積む道には置かない
const FRAME_AT := Vector3(66.9, 0.05, 28.8)          # 走って突き抜けられるように、前も後ろも空けておく
const FRAME_YAW := PI * 0.5
const RACK_AT := Vector3(64.6, 0.05, 25.5)
const RACK_YAW := PI * 0.5
const BOTTLES_AT := [Vector3(65.5, 0.05, 26.55), Vector3(65.72, 0.05, 26.4), Vector3(65.75, 0.05, 26.68)]
const LEAN_FOOT := Vector3(0.0, 0.112, 0.462)     # 台の、板の下のふちを受ける所（台から見て。前側）
const LEAN := deg_to_rad(12.0)          # 台に立て掛ける角度
const BOTTLE_TINTS := [Color(0.20, 0.42, 0.22), Color(0.45, 0.25, 0.10), Color(0.18, 0.36, 0.50)]

const RUSH := 4.2                       # 人が、これより速く突っこむと割れる（歩きは 3.4、走りは 5.8。m/秒）
const TOUCH := 0.8                      # 枠の板に、物がこれより速く当たると割れる
const PANE_KNOCK := 4.3                 # 板ガラス：これより速くぶつかる・落ちると割れる（立てた板が、ぱたんと倒れるのは 3.9 くらい。割れない）
const BOTTLE_KNOCK := 2.9               # びん
const BOTTLE_HEAD := 1.9                # びんが、人に当たる
const HEAD_NEAR := 0.42                 # びんと、人の胸〜頭の線との間
const BLAST := 4.6                      # 爆発が、この近さなら割れる（m）
const REACH := 3.2                      # 枠にはめられる近さ

var game: Node
var frame: RigidBody3D
var rack: RigidBody3D
var panes: Array = []
var bottles: Array = []
var inside := 0                         # 枠に入っている板（物のID。0＝入っていない）
var gone := {}                          # 割れた物（物のID → true）
var lying: Array = []                   # 床に残っている割れ [[割れ方の合図の中身], ...]
var smack: Array = []                   # ホスト：びんが人の頭で割れた [体, 撮影の時刻]（production_beats.gd の「当たる」が使う）
var filmed: Array = []                  # ホスト：このテイクで、割れる所が映った時刻
var _by_take := {}                      # テイクの番号 → 映った時刻の列
var _glass: MeshInstance3D              # 枠の中の板の見た目
var _wall: StaticBody3D                 # 　〃　当たり
var _teeth: MeshInstance3D
var _bursts := {}                       # 種 → 割れの見た目
var _back := {}                         # 逆回し：t・sec・from（種 → 秒）・state
var _clock := 0.0
var _home := {}
var _start: Array = []                  # ホスト：テイクの始めの様子
var _trial := {}                        # ホスト：試し運転の始めの様子
var _live: Array = []                   # ホスト：見返しに入る前の様子
var _was := {}                          # ホスト：物のID → [前のコマの速さ, 持っている人]
var _seed := 1
var _tries := {}                        # 自分の画面で先に割った物（物のID → 時刻）


func setup() -> void:
	process_priority = 46
	process_physics_priority = -20      # 人が動く前に、突っこむ先を見る
	_seed = randi() % 100000
	frame = _place("candy_window", FRAME_AT, FRAME_YAW)
	_build_opening()
	rack = _place("glass_rack", RACK_AT, RACK_YAW)
	for i in 3:
		var p := _place("candy_pane", _lean_at(i)[0], 0.0)
		p.global_transform = Transform3D(Basis(_lean_at(i)[1] as Quaternion), _lean_at(i)[0])
		p.reset_physics_interpolation()
		panes.append(p)
	for i in 3:
		var p := _place("candy_bottle", BOTTLES_AT[i], float(i) * 1.9)
		_tint_bottle(p.visual, BOTTLE_TINTS[i])
		bottles.append(p)
	inside = int(panes[0].pid)
	for p: RigidBody3D in _all():
		_home[p.pid] = p.get_state()
		if Net.is_host() and game.production != null:
			game.production._home_layout[p.pid] = p.get_state()
	_show()


func _all() -> Array:
	return [frame, rack] + panes + bottles


# 台に立て掛けた板の置き場所（0番は枠の中なので、しまう時の仮の場所。1・2番が、台の前と後ろ）
func _lean_at(i: int) -> Array:
	var turn := Quaternion(Vector3.UP, RACK_YAW + (PI if i == 2 else 0.0))
	var tilt := turn * Quaternion(Vector3.RIGHT, -LEAN)
	return [RACK_AT + turn * LEAN_FOOT + tilt * Vector3(0.0, SIZE.y * 0.5, 0.0), tilt, false]


# ---- 物を作る ----

const KINDS := {"candy_window": ["飴ガラスの窓", 11.0, FRAME_MODEL], "glass_rack": ["板ガラスの台", 14.0, RACK_MODEL],
	"candy_pane": ["飴ガラスの板", 4.0, ""], "candy_bottle": ["飴ガラスのびん", 0.4, BOTTLE_MODEL]}


func _place(kind: String, at: Vector3, yaw: float) -> RigidBody3D:
	return game.stage._register(build_body(game.stage, kind), at, yaw)


# 物の体を1つ作る（tools/collider_audit.gd も使う）
static func build_body(stage: Node3D, kind: String) -> RigidBody3D:
	var p: RigidBody3D = Prop.new()
	p.kind = kind
	p.label = KINDS[kind][0]
	p.mass = KINDS[kind][1]
	var root := Node3D.new()
	root.add_child(_sheet() if kind == "candy_pane" else (load(KINDS[kind][2]) as PackedScene).instantiate())
	p.visual = root
	p.add_child(root)
	var box: AABB = stage.merged_aabb(root)
	p.center = box.get_center()
	p.half = box.size * 0.5
	p.hold_min = maxf(1.1, p.half.z + 0.95)
	if PropShapes.build(p, kind).is_empty():
		stage._shape(p, box.get_center(), Vector3(box.size.x * 0.98, box.size.y * 0.99, maxf(box.size.z, 0.05)), false)
	return p


# びんのガラスの所（材質の名前 garasu）を、透ける色に
func _tint_bottle(root: Node3D, tint: Color) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(tint.r, tint.g, tint.b, 0.72)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	glass.rim_enabled = true
	glass.rim = 0.7
	glass.rim_tint = 0.2
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			if mat != null and mat.resource_name.begins_with("garasu"):
				m.set_surface_override_material(i, glass)


static func _sheet() -> MeshInstance3D:
	var h := SIZE * 0.5
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-h.x, -h.y, 0), Vector3(-h.x, h.y, 0), Vector3(h.x, h.y, 0), Vector3(h.x, -h.y, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)])
	a[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([SIZE, SIZE, SIZE, SIZE])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = PANE_SHADER
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


# 枠の開口：板の見た目と、人だけを止める薄い当たり（物は素通りさせて、_watch_frame が割る）
func _build_opening() -> void:
	_glass = _sheet()
	_glass.position.y = OPEN_Y
	frame.add_child(_glass)
	_wall = StaticBody3D.new()
	_wall.collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(SIZE.x, SIZE.y, 0.06)
	cs.shape = b
	_wall.add_child(cs)
	_wall.position.y = OPEN_Y
	frame.add_child(_wall)
	_teeth = MeshInstance3D.new()
	_teeth.position.y = OPEN_Y
	_teeth.material_override = Break.material()
	_teeth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.add_child(_teeth)


# ---- 見る側が使う ----

# 撮影の判定で、素通しにする物（持てる板ガラス）
func see_through() -> Array[RID]:
	var out: Array[RID] = []
	for p: RigidBody3D in panes:
		if not p.absent:
			out.append(p.get_rid())
	return out


# まだ割れていない板：[[物のID, 板の置き方（真ん中が原点）], ...]
func standing() -> Array:
	var out: Array = []
	if inside != 0 and not frame.absent:
		out.append([inside, _opening()])
	for p: RigidBody3D in panes:
		if not p.absent and not gone.has(p.pid) and p.pid != inside:
			out.append([p.pid, p.global_transform.orthonormalized()])
	return out


func _opening() -> Transform3D:
	return frame.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0, OPEN_Y, 0))


# ---- 枠にはめる ----

func _busy() -> bool:
	return game.replaying or game.input_locked or game.state not in [game.S.PREP, game.S.TAKE]


func _can_insert(me: Node) -> bool:
	if _busy() or me == null or inside != 0 or frame.absent or frame.holder != 0:
		return false
	var held: Node = game.props.get(me.held)
	if held == null or held.kind != "candy_pane":
		return false
	# 大きな板で前が見えにくいので、目線の高さは問わない。体が枠の前にいて、枠の方を向いていればよい
	var x := _opening().affine_inverse()
	var from: Vector3 = x * (me.global_position + Vector3(0, 1.0, 0))
	var dir: Vector3 = x.basis * -Vector3(sin(float(me.aim_yaw)), 0.0, cos(float(me.aim_yaw)))
	if absf(dir.z) < 0.25 or from.z * dir.z > 0.0 or absf(from.z) > REACH or absf(from.y) > 1.2:
		return false
	return absf(from.x - dir.x * (from.z / dir.z)) < SIZE.x * 0.5 + 0.35


func hook_f(me: Node) -> bool:
	if not _can_insert(me):
		return false
	h_insert.rpc_id(1)
	return true


func hook_hud(me: Node, _label: String, _keys: String) -> Dictionary:
	return {"keys_all": "F 枠にはめる\n" + str(game.hold_hint())} if _can_insert(me) else {}


@rpc("any_peer", "call_local", "reliable")
func h_insert() -> void:
	var pl: Node3D = game.players.get(Net.sender())
	if not Net.is_host() or pl == null or _host_busy() or inside != 0 or frame.absent:
		return
	var p: RigidBody3D = game.props.get(pl.held)
	if p == null or p.kind != "candy_pane" or pl.global_position.distance_to(frame.global_position) > REACH + 1.5:
		return
	host_insert(p)


func host_insert(p: RigidBody3D) -> void:
	if p.holder != 0:
		game.host_release(p)
	if p.rider_of != 0:
		game.host_unload(p)
	# 枠に残っていた破片は、外して足もとへ（床の破片は、そのまま）
	var left := lying.map(func(one: Array) -> Array: return one.slice(0, 7) + [false])
	_say([int(p.pid), gone.duplicate(), left])
	game.host_ev("sfx", ["fix", _opening().origin])


func _host_busy() -> bool:
	return game.replaying or game.state not in [game.S.PREP, game.S.TAKE] or not _back.is_empty()


# ---- 割れる（ホストが決める） ----

# pid を割る。at＝当たった所（世界）、push＝当たった物の速さ
func host_break(pid: int, at: Vector3, push: Vector3, seed_n: int = 0) -> void:
	if gone.has(pid):
		return
	var p: RigidBody3D = game.props.get(pid)
	if p == null or (p.absent and pid != inside):
		return
	var x := _opening() if pid == inside else p.global_transform.orthonormalized()
	if seed_n == 0:
		_seed += 1
		seed_n = _seed
	var local := x.affine_inverse() * at
	if p.holder != 0:
		game.host_release(p)
	if p.rider_of != 0:
		game.host_unload(p)
	var args := [pid, x, Vector2(local.x, local.y).clamp(-SIZE * 0.46, SIZE * 0.46), push.limit_length(9.0), seed_n, _floor_under(x.origin), "bottle" if p in bottles else "pane", pid == inside]
	game.host_ev("glass_break", args)
	if game.state == game.S.TAKE and not game.take_held() and _on_film(x):
		filmed.append(float(game.take_t))
		var crowd: Node = game.hooks.feature("onlookers")
		if crowd != null:
			crowd.note("crash", x.origin)


# 割れた所が、撮影カメラに映っているか（板は、真ん中と上下のどれか）
func _on_film(x: Transform3D) -> bool:
	var film: Node3D = game.program_camera()
	var cam: Camera3D = film.view_cam
	for y: float in [0.0, 0.5, -0.5]:
		var at := x * Vector3(0, y, 0)
		if game.judge._in_frame(cam, Vector2(film.view.size), at) and not game.judge._blocked(film.get_world_3d().direct_space_state, cam.global_position, at, [film.get_rid(), frame.get_rid()]):
			return true
	return false


# いま、この役者たちのだれかの頭で、びんが割れたか（一度だけ返す。production_beats.gd の「当たる」）
func fresh_smack(cast: Array) -> bool:
	if smack.is_empty() or absf(float(game.take_t) - float(smack[1])) > 0.5:
		return false
	var who: Node = smack[0]
	smack = []
	return cast.any(func(a: Node) -> bool: return a == who or a.get("stand_in") == who)


func _floor_under(at: Vector3) -> float:
	var skip: Array[RID] = [frame.get_rid()]
	for p: RigidBody3D in panes + bottles:
		skip.append(p.get_rid())
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 12.0, Prop.L_WORLD, skip)
	var hit := frame.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else game.production.site_center().y if game.production != null else 0.0


func _physics_process(delta: float) -> void:
	if game == null or game.get("production") == null or frame == null:
		return
	# 枠の中・割れた物は、現場に無い扱い（ほかの仕組みが「ある」に戻したら、もう一度しまう）
	for p: RigidBody3D in panes + bottles:
		if (gone.has(p.pid) or p.pid == inside) and not p.absent:
			_park(p)
	_wall.collision_layer = Prop.L_THIN if inside != 0 and not frame.absent and not game.replaying else 0
	if game.replaying:
		return
	var me: Node3D = game.local_player()
	if me != null and _back.is_empty() and not me.vehicle_riding():
		_rush(me, me.velocity, int(me.held), delta)
	if not Net.is_host():
		return
	_watch_trial()
	if _host_busy():
		_was.clear()
		return
	for a: Node3D in game.actors:
		if a.stand_in == null and a.visible and a is CharacterBody3D:
			_rush(a, a.velocity, 0, delta)
	if inside != 0 and not frame.absent:
		_watch_frame()
	for p: RigidBody3D in panes + bottles:
		_watch_loose(p, delta)


func _park(p: RigidBody3D) -> void:
	p.set_absent(true)
	if Net.is_host():
		p.linear_velocity = Vector3.ZERO
		p.angular_velocity = Vector3.ZERO
		p.global_position = Vector3(float(p.pid) * 3.0, -60.0, 9.0)


# 人が、板へ突っこむ（自分の体は自分の画面で、雇った役者はホストで見る）
func _rush(body: Node3D, v: Vector3, held: int, delta: float) -> void:
	if v.length() < RUSH:
		return
	for row: Array in standing():
		var pid := int(row[0])
		if pid == held or (held != 0 and pid == inside and held == int(frame.pid)) or _tries.has(pid):
			continue
		var x: Transform3D = row[1]
		var inv := x.affine_inverse()
		var at := inv * (body.global_position + Vector3(0, 0.95, 0))
		var flow := inv.basis * v
		if flow.z * at.z >= 0.0 or absf(flow.z) < RUSH or absf(at.z) > 0.40 + absf(flow.z) * delta * 2.0:
			continue
		if absf(at.x) > SIZE.x * 0.5 + 0.12 or absf(at.y) > SIZE.y * 0.5 + 0.6:
			continue
		var hit := x * Vector3(clampf(at.x, -SIZE.x * 0.45, SIZE.x * 0.45), clampf(at.y, -SIZE.y * 0.45, SIZE.y * 0.45), 0.0)
		if Net.is_host():
			host_break(pid, hit, v)
		else:
			# 自分の画面で先に割って、ホストへ知らせる
			var seed_n := 100000 + randi() % 900000
			_tries[pid] = _clock
			var p: Node = game.props[pid]
			_shatter([pid, x, Vector2((inv * hit).x, (inv * hit).y), v.limit_length(9.0), seed_n, _floor_under(x.origin), "pane", pid == inside])
			if not p.absent:
				p.set_absent(true)
			h_rush.rpc_id(1, pid, hit, v, seed_n)
		if "vis" in body and body.vis != null and body.vis.has_method("set_face"):
			body.vis.set_face("shock")


@rpc("any_peer", "call_remote", "reliable")
func h_rush(pid: int, at: Vector3, v: Vector3, seed_n: int) -> void:
	if not Net.is_host():
		return
	var who := Net.sender()
	var pl: Node3D = game.players.get(who)
	var ok := pl != null and not _host_busy() and not gone.has(pid) and seed_n >= 100000
	if ok:
		ok = standing().any(func(row: Array) -> bool: return int(row[0]) == pid and (row[1] as Transform3D).origin.distance_to(at) < 1.6)
		ok = ok and pl.global_position.distance_to(at) < 5.0
	if ok:
		host_break(pid, at, v, seed_n)
	else:
		game.ev.rpc_id(who, "glass_set", _state())      # 割れなかった：相手の画面を、元に戻す


# 枠の板に、物が当たる
func _watch_frame() -> void:
	var x := _opening()
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(SIZE.x * 0.97, SIZE.y * 0.96, 0.09)
	q.shape = b
	q.transform = x
	q.collision_mask = Prop.L_PROP | Prop.L_CHAR
	q.exclude = [frame.get_rid()]
	for hit: Dictionary in frame.get_world_3d().direct_space_state.intersect_shape(q, 12):
		var body := hit.collider as RigidBody3D
		if body == null or not "pid" in body or body.kind in ["truck", "mark"] or (body.rider_of != 0 and body.rider_of == frame.rider_of):
			continue
		if frame.rider_of != 0 and int(body.pid) == frame.rider_of:
			continue
		var rel: Vector3 = _speed_of(body) - _speed_of(frame)
		if rel.length() < TOUCH:
			continue
		host_break(inside, (body as Node3D).global_transform * (body.center as Vector3), rel)
		return


# その物の速さ。ぶつかって止められた直後でも、ぶつかる前の速さで見る
func _speed_of(body: RigidBody3D) -> Vector3:
	if body.freeze:
		return Vector3.ZERO
	var v := body.linear_velocity
	var was: Array = _was.get(body.pid, [])
	if not was.is_empty() and (was[0] as Vector3).length() > v.length():
		return was[0]
	return v


# 手で運べる板・びん：速くぶつかったら割れる
func _watch_loose(p: RigidBody3D, delta: float) -> void:
	if p.absent or p.freeze or p.rider_of != 0 or p._restore_pending:
		_was.erase(p.pid)
		return
	var v := p.linear_velocity
	var was: Array = _was.get(p.pid, [])
	_was[p.pid] = [v, p.holder, p.global_position]
	if was.is_empty() or int(was[1]) != p.holder or p.global_position.distance_to(was[2]) > 0.8:
		return
	var is_bottle := p in bottles
	var fast: Vector3 = was[0] if (was[0] as Vector3).length() > v.length() else v
	if is_bottle and fast.length() >= BOTTLE_HEAD and _on_head(p, fast):
		return
	var limit := BOTTLE_KNOCK if is_bottle else PANE_KNOCK
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = p.half * 2.0 + Vector3.ONE * (0.03 + minf(fast.length() * delta, 0.12))
	q.shape = b
	q.transform = p.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, p.center)
	q.collision_mask = Prop.L_WORLD | Prop.L_PROP
	q.exclude = [p.get_rid()]
	var hit := p.get_world_3d().direct_space_state.get_rest_info(q)
	if hit.is_empty():
		return
	var other: Vector3 = hit["linear_velocity"]
	var n: Vector3 = hit["normal"]
	var knock := absf((fast - other).dot(n))
	if knock >= limit:
		host_break(p.pid, hit["point"], fast * 0.35 - n * (fast - other).dot(n) * 0.25)


# びんが、人の胸〜頭に当たった
func _on_head(p: RigidBody3D, v: Vector3) -> bool:
	var at: Vector3 = p.center_global()
	var bodies: Array = []
	for id: int in game.players:
		if id != p.holder:
			bodies.append(game.players[id])
	for a: Node3D in game.actors:
		if a.visible and a.stand_in == null:
			bodies.append(a)
	for body: Node3D in bodies:
		if body.vis == null:
			continue
		var chest: Vector3 = body.vis.chest_pos()
		var head: Vector3 = body.vis.head_pos()
		var near := Geometry3D.get_closest_point_to_segment(at, chest, head + Vector3(0, 0.15, 0))
		if at.distance_to(near) > HEAD_NEAR or v.dot(near - at) < -0.2:
			continue
		smack = [body, float(game.take_t)]
		host_break(p.pid, at, v * 0.6)
		var kick := Vector3(v.x, 0.0, v.z).normalized() * 1.8 + Vector3(0, 1.0, 0)
		if body in game.actors:
			body.knock(kick)
		elif "peer_id" in body:
			game.host_ev("glass_ouch", [int(body.peer_id), kick])
		return true
	return false


func hook_core_event(n: String, a: Array) -> void:
	if n != "burst" or not Net.is_host() or _host_busy() or frame == null:
		return
	var from: Vector3 = a[0]
	for row: Array in standing():
		var x: Transform3D = row[1]
		var c := x.affine_inverse() * from
		var near := x * Vector3(clampf(c.x, -SIZE.x * 0.5, SIZE.x * 0.5), clampf(c.y, -SIZE.y * 0.5, SIZE.y * 0.5), 0.0)
		_blast(int(row[0]), from, near)
	for p: RigidBody3D in bottles:
		if not p.absent and not gone.has(p.pid):
			_blast(p.pid, from, p.center_global())


func _blast(pid: int, from: Vector3, near: Vector3) -> void:
	var d := from.distance_to(near)
	if d > BLAST:
		return
	var away := (near - from).normalized() if d > 0.05 else Vector3.UP
	host_break(pid, near, away * lerpf(9.0, 3.5, d / BLAST) + Vector3.UP * 1.2)


# ---- 合図 ----

func hook_events() -> Array:
	return ["glass_break", "glass_set", "glass_back", "glass_ouch"]


func hook_rec_events() -> Array:
	return ["glass_break", "glass_set"]


func hook_event(n: String, a: Array) -> void:
	match n:
		"glass_break":
			_shatter(a)
		"glass_set":
			_apply(a)
		"glass_ouch":
			var pl: Node3D = game.players.get(int(a[0]))
			if pl != null:
				pl.knock(a[1])
		"glass_back":
			var from := {}
			for s: int in _bursts:
				from[s] = minf(float(_bursts[s].age), Break.REST)
			_back = {"t": 0.0, "sec": maxf(float(a[0]), 0.1), "from": from, "state": a[1]}


func _state() -> Array:
	return [inside, gone.duplicate(), lying.duplicate(true)]


func _say(state: Array) -> void:
	game.host_ev("glass_set", state)


func hook_sync(who: int) -> void:
	if Net.is_host() and who != Net.my_id():
		game.ev.rpc_id(who, "glass_set", _state())


# 割れた：[物のID, 置き方, 当たった所, 勢い, 種, 床の高さ, 種類, 枠に入っていたか]
func _shatter(a: Array) -> void:
	var pid := int(a[0])
	_tries.erase(pid)
	if _bursts.has(int(a[4])) and gone.has(pid):
		return                           # 自分の画面で、もう割ってある
	gone[pid] = true
	if inside == pid:
		inside = 0
	lying.append(a.duplicate())
	var fx := _burst(a)
	fx.age = 0.0
	var at: Vector3 = (a[1] as Transform3D).origin
	var small := str(a[6]) == "bottle"
	Sfx.play("bottle_break" if small else "glass_break", at, -3.0 if small else 1.0)
	_show()


func _burst(a: Array) -> Node3D:
	var fx: Node3D
	if str(a[6]) == "bottle":
		var i := maxi(bottles.map(func(p: Node) -> int: return int(p.pid)).find(int(a[0])), 0)
		fx = Break.bottle(a[1], BOTTLE.y, BOTTLE.x, a[3], int(a[4]), float(a[5]), BOTTLE_TINTS[i])
	else:
		fx = Break.pane(a[1], SIZE, a[2], a[3], int(a[4]), float(a[5]), bool(a[7]))
	_bursts[int(a[4])] = fx
	game.add_child(fx)
	return fx


func _apply(a: Array) -> void:
	inside = int(a[0])
	gone = (a[1] as Dictionary).duplicate()
	lying = (a[2] as Array).duplicate(true)
	_back = {}
	_tries.clear()
	var keep := {}
	for one: Array in lying:
		keep[int(one[4])] = true
		if not _bursts.has(int(one[4])):
			_burst(one).age = Break.REST
	for s: int in _bursts.keys():
		if not keep.has(s):
			(_bursts[s] as Node).queue_free()
			_bursts.erase(s)
	_show()


# 物と枠の見た目を、いまの様子に合わせる
func _show() -> void:
	for p: RigidBody3D in panes + bottles:
		if gone.has(p.pid) or p.pid == inside:
			if not p.absent:
				_park(p)
		elif p.absent and not (game.production != null and p.pid in game.production.stash):
			p.set_absent(false)
	_glass.visible = inside != 0
	var left: Array = lying.filter(func(one: Array) -> bool: return bool(one[7]))
	_teeth.mesh = Break.teeth_mesh(_bursts[int(left[-1][4])].teeth) if inside == 0 and not left.is_empty() and _bursts.has(int(left[-1][4])) else null


func _process(delta: float) -> void:
	_clock += delta
	for pid: int in _tries.keys():
		if _clock - float(_tries[pid]) > 1.5:
			_tries.erase(pid)
	if not _back.is_empty():
		# 逆回し：床の破片が、だんだん速く集まって、最後にぴたっと板に戻る
		_back["t"] = float(_back["t"]) + delta
		var k := clampf(float(_back["t"]) / float(_back["sec"]), 0.0, 1.0)
		for s: int in _back["from"]:
			if _bursts.has(s):
				_bursts[s].age = float(_back["from"][s]) * (1.0 - k * k * (2.2 - 1.2 * k))
		if k >= 1.0:
			_apply(_back["state"])
		return
	if game == null or _bursts.is_empty():
		return
	var ray: Node = game.hooks.feature("slow_ray")
	var beam: Array = ray.beam() if ray != null and bool(ray.on) else []
	for s: int in _bursts:
		var fx: Node3D = _bursts[s]
		if fx.age < Break.REST:
			var slow: bool = not beam.is_empty() and bool(ray._in_beam(beam, fx.global_position))
			fx.age = minf(fx.age + delta * (float(ray.SLOW) if slow else 1.0), Break.REST)


# ---- 試し運転・テイク・見返し・一日 ----

func _states() -> Dictionary:
	var out := {}
	for p: RigidBody3D in panes + bottles:
		if not p.absent:
			out[p.pid] = p.get_state()
	return out


# 試し運転の間に割れた分は、巻き戻すと戻る
# ready＝テイクを始める直前（rig_run.gd が、試し運転を一瞬で戻した後）
# 何もつながっていなくて、スイッチがひとりでに上がっただけの時は、割れたまま
func _watch_trial(ready: bool = false) -> void:
	var rig: Node = game.hooks.feature("rig_run")
	if rig == null:
		return
	if not (rig.run as Dictionary).is_empty():
		if _trial.is_empty():
			_trial = {"state": _state(), "at": _states(), "sent": false}
		elif bool(rig.rewinding()) and not bool(_trial["sent"]) and _broke_since(_trial["state"]):
			_trial["sent"] = true
			game.host_ev("glass_back", [float(rig._back["sec"]), _mended(_trial["state"])])
	elif not _trial.is_empty():
		var was := _trial
		_trial = {}
		if game.state in [game.S.PREP, game.S.COUNTDOWN, game.S.TAKE] and (bool(was["sent"]) or (ready and _broke_since(was["state"]))):
			var next := _mended(was["state"])
			_say(next)
			for pid: int in was["at"]:
				if not next[1].has(pid) and pid != int(next[0]) and (game.props[pid] as Node3D).global_position.y < -20.0:
					game.props[pid].restore(was["at"][pid])


func _broke_since(was: Array) -> bool:
	return gone.size() > (was[1] as Dictionary).size()


# 試し運転の前の様子。ただし、そのあと人が枠にはめ直した板があれば、枠はそのまま
func _mended(was: Array) -> Array:
	if inside != 0 and int(was[0]) != 0 and inside != int(was[0]):
		var still: Dictionary = (was[1] as Dictionary).duplicate()
		still[int(was[0])] = true
		return [inside, still, (was[2] as Array).duplicate(true)]
	return [int(was[0]) if int(was[0]) != 0 else inside, (was[1] as Dictionary).duplicate(), (was[2] as Array).duplicate(true)]


func hook_take_ready() -> void:
	_watch_trial(true)                  # 試し運転を、始める直前に戻した（rig_run.gd が先）。割れた分も戻してから、覚える
	_start = _state()


func hook_take_cut() -> void:
	_by_take[(game.takes as Array).size() - 1] = filmed.duplicate()


# 試写会で、依頼主がひとこと
func hook_premiere_cues(index: int) -> Array:
	var times: Array = _by_take.get(index, [])
	return [] if times.is_empty() else [[float(times[0]) + 0.25, "ガシャーン！ …それ、うちの窓じゃないよね？", "wow"]]


func hook_new_job() -> void:
	_by_take.clear()
	filmed = []


func hook_take_start() -> void:
	smack = []
	filmed = []
	game._rec_events.append([0.0, "glass_set", _state()])


func hook_take_resume() -> void:
	game._rec_events.append([float(game.take_t), "glass_set", _state()])


# 撮り直し：床の破片を片づける。割れた板は戻らない。場転の間にはめ直した板は、テイクの始めの所へ戻る
func hook_retake_done() -> void:
	if _start.is_empty():
		return
	var pane := int(_start[0])
	_say([0 if gone.has(pane) else pane, gone.duplicate(), []])


func hook_playback(on: bool) -> void:
	if on:
		_live = _state()
	elif not _live.is_empty():
		game.host_ev("glass_set", _live)
		_live = []


func _sweep() -> void:
	if Net.is_host() and not lying.is_empty():
		_say([inside, gone.duplicate(), []])
	_start = []
	_trial = {}


func hook_depart() -> void:
	_sweep()


func hook_return_office() -> void:
	_sweep()


# 次の日の朝：割れた分も、元の数に戻る
func hook_office_ready() -> void:
	if not Net.is_host():
		return
	_say([int(panes[0].pid), {}, []])
	for p: RigidBody3D in panes + bottles:
		if p.pid != inside and not p.absent:
			p.restore(_home[p.pid])
