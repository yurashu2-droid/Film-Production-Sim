extends Node
## くい（会社の備品。1本）と、くいにロープでつないだ台車（2026-12-29 ユーザー：台車を爆破や紐で走らせて、役者の周りをぐるりと回る）
##   ・くいを持って F（または、床のくいを見て F）で、その場の地面に打ち込む。打ったくいは、押しても爆発でも動かない。もう一度 F で抜ける
##   ・ロープの束で、くいと台車の横腹を結ぶ（結ぶのは features/contraptions.gd。どの物とも同じ）。
##     ロープは、くいの首の「回る輪」に掛かる。だから、何周しても、くいに巻き付いて短くならない
##   ・つないだ台車を押すと（爆発・びっくりパンチ・ぶつけた物・人の手）、ロープに引かれて、くいの周りを回る。カメラを貼っておけば、そのまま回り込みの画になる
##   ・つないだ台車を手で持って歩いても、ロープより外へは出られないので、同じ円になる
## 円を描かせているのは、ロープの張りだけ（contraptions.gd の _pull_run）。ここで足すのは、台車の足まわりの理屈だけ：
##   1. 車輪が回っている間は、ブレーキ（置いた台車が勝手に動かないための減衰）が掛からない。遅くなったら、また掛かって止まる
##   2. 爆風・げんこつは、低い台車の横腹を押すので、上へは跳ねず、押した分が全部、前へ進む勢いになる。
##      一瞬でなく、数コマかけて速くなる（貼ったカメラのテープがはがれるのは、それでも速すぎた時だけ）
##   3. ロープが張っている間は、結んだ横腹がロープに引かれて、くいの方を向く。車輪は横へ滑りにくいので、余計な首振りと、
##      横（くいの方）へ寄っていく勢いが収まる。たるんでいる間は、何もしない（まっすぐ走って、張った所から曲がり始める）
##   くい・ロープ・台車のどれかが外れたら、その場で、ふつうの台車に戻る（ロープが切れれば、まっすぐ飛び出して止まる）
## 決めるのはホスト。打ってあるかは "peg_set" の合図で全員へ（本番中は記録にも残る）。確認は tests/orbit_peg_test.gd
const Prop := preload("res://scripts/prop.gd")
const Look := preload("res://scripts/production_look.gd")

const HOME_AT := Vector3(66.9, 0.08, 25.6)      # 会社の庭。発煙筒のとなりに、寝かせてある
const LONG := 0.95                   # くいの長さ（m）
const DEEP := 0.2                    # 打ち込んだ時に、地面へ入る長さ
const THICK := 0.055                 # 胴の太さ（半径）
const RING_Y := 0.44                 # 回る輪の高さ（先から）。打つと、地面から 0.24m＝台車の横腹の高さ
const SEAT := Vector3(0.012, RING_Y, 0.0)       # ロープの端：輪の真ん中（くいの芯）。どちらへ引いても、くいに当たらない
const REACH_DOWN := 2.5              # これだけ下までに地面があれば、打てる
# 打つ
const HITS := 3
const BEAT := 0.34                   # 1打の長さ（秒）
const STRIKE := 0.62                 # 1打の中で、当たる時（割合）
const CREW_LAYER := 1 << 11          # 木づちは、制作班にだけ見える（contraptions.gd と同じ層）
# 台車
const SHOVE := 0.8                   # 1コマに、これより急に速くなったら「押された」（m/秒）
const PUSH_SHARE := 0.3              # 押された勢いのうち、1コマに乗る割合（残りは、次のコマから）
const ROLL_ON := 0.5                 # これより速ければ、車輪が回っている（m/秒）
const ROLL_OFF := 0.2                # これより遅くなったら、止まる
const ROLL_DAMP := 0.04              # 車輪が回っている間の、空気と軸の重さ（ふだんの台車は 1.5）
const SIDEWAYS := 8.0                # 車輪の横滑り（余計な首振りと、くいの方へ寄る勢い）が収まる速さ（毎秒）
const TAUT := 0.06                   # これよりたるんでいたら、ロープは引いていない（m）
const REIN := 8.0                    # 手で持った台車が、張ったロープに引き戻される速さ（伸び 1m あたり）

var game: Node
var peg: RigidBody3D
var driven := false                  # 打ってあるか（全員の画面）
var _ring: Node3D
var _mallet: Node3D
var _hit_t := -1.0                   # 打ち始めてからの秒（負＝打っていない）
var _hits_done := 0
var _carts := {}                     # ホスト：つないだ台車の物のID → {last, owed, step, damp, spin, rolling}
var _before: Array = []              # ホスト：テイクを始める前（打ってあったか）
var _live: Array = []                # ホスト：見返しに入る前
var _playback := false


func _init() -> void:
	process_physics_priority = 35     # 爆発・げんこつ・ロープの張り（0）が台車を押した後、貼ったカメラ（tape_cam.gd の 40）が速さを見る前


func setup() -> void:
	peg = game.stage._register(build_body(), HOME_AT, 0.0)
	peg.rotation = Vector3(0.0, 0.5, PI * 0.5)
	peg.position = HOME_AT
	_ring = peg.visual.get_node("Ring")
	if Net.is_host() and game.production != null:
		game.production._home_layout[peg.pid] = peg.get_state()


# 物の体を1つ作る（登録はしない。確認の道具も使う）
static func build_body() -> RigidBody3D:
	var p: RigidBody3D = Prop.new()
	p.kind = "orbit_peg"
	p.label = "くい"
	p.mass = 5.0
	p.visual = build_look()
	p.add_child(p.visual)
	p.center = Vector3(0, LONG * 0.5, 0)
	p.half = Vector3(0.085, LONG * 0.5, 0.085)
	p.hold_min = 1.2
	p.angular_damp = 3.0
	for row: Array in [[Vector3(0, LONG * 0.47, 0), Vector3(THICK * 2.0, LONG * 0.94, THICK * 2.0)], [Vector3(0, LONG - 0.03, 0), Vector3(0.155, 0.06, 0.155)]]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = row[1]
		shape.shape = box
		shape.position = row[0]
		p.add_child(shape)
	return p


# 見た目：使い込んだ鉄のくい。先はとがり、頭は、打たれてつぶれて、ふちが外へめくれている。原点は先
static func build_look() -> Node3D:
	var root := Node3D.new()
	var iron := Look.plain(Color("4c4a49"), 0.62, 0.35)
	var worn := Look.plain(Color("85807a"), 0.45, 0.55)
	var rust := Look.plain(Color("54413a"), 0.95)
	var red := Look.plain(Color("93483c"), 0.85)
	var white := Look.plain(Color("b9b2a4"), 0.88)
	var b := Look.Batch.new()
	b.cylp(rust, Vector3.ZERO, 0.006, 0.17, 12, THICK)                         # 先
	b.cylp(rust, Vector3(0, 0.17, 0), THICK, 0.09, 12, THICK)
	b.cylp(iron, Vector3(0, 0.26, 0), THICK, 0.36, 12, THICK * 0.98)
	b.cylp(white, Vector3(0, 0.62, 0), THICK * 1.02, 0.07, 12)                 # 色のあせた、ペンキの帯
	b.cylp(red, Vector3(0, 0.69, 0), THICK * 1.02, 0.11, 12)
	b.cylp(iron, Vector3(0, 0.80, 0), THICK * 0.98, 0.085, 12)
	# 頭：下がふくらみ、上がつぶれて広い。打たれた面は光っている
	b.cylp(iron, Vector3(0, 0.885, 0), THICK, 0.035, 12, 0.079)
	b.cylp(iron, Vector3(0, 0.92, 0), 0.079, 0.018, 12, 0.082)
	b.cyl(worn, Transform3D(Basis(Vector3.RIGHT, 0.05), Vector3(0.004, 0.936, 0.0)), 0.082, 0.013, 12, 0.068)
	# めくれたふち
	for one: Array in [[0.4, 0.05, 0.020], [1.9, 0.062, 0.028], [3.2, 0.042, 0.017], [4.7, 0.055, 0.024]]:
		var out := Basis(Vector3.UP, float(one[0]))
		b.box(iron, Transform3D(out * Basis(Vector3.RIGHT, 0.55), out * Vector3(0, 0.916, 0.082)), Vector3(float(one[1]), 0.014, float(one[2]) + 0.012), Look.Batch.ALL)
	# 輪の上と下の、止めのつば
	for y: float in [RING_Y - 0.042, RING_Y + 0.026]:
		b.cyl(iron, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), THICK + 0.014, 0.016, 14, -1.0, true, true)
	b.build(root, "Kui")
	# 回る輪：ロープの引く方へ、環が向く
	var ring := Node3D.new()
	ring.name = "Ring"
	ring.position = Vector3(0, RING_Y, 0)
	root.add_child(ring)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("8d8983")
	steel.metallic = 0.6
	steel.roughness = 0.4
	for k in 2:
		var hoop := MeshInstance3D.new()
		var mesh := TorusMesh.new()
		mesh.inner_radius = THICK + 0.003 if k == 0 else 0.020
		mesh.outer_radius = THICK + 0.023 if k == 0 else 0.036
		mesh.rings = 20
		mesh.ring_segments = 8
		hoop.mesh = mesh
		hoop.material_override = steel
		if k == 1:
			hoop.position = Vector3(0, 0, THICK + 0.04)
			hoop.rotation.z = PI * 0.5
		ring.add_child(hoop)
	return root


# ---- 操作 ----

func _busy() -> bool:
	return game.replaying or game.input_locked or game.state not in [game.S.PREP, game.S.TAKE]


# その人が、くいを持っているか、見ているか
func _mine(me: Node) -> bool:
	if me == null or peg == null or peg.absent or _busy():
		return false
	if int(me.held) != 0:
		# 軽トラのそばの F は、荷台に積む（production_main.gd）
		var flow: Node = game.production
		var loading: bool = flow != null and flow.phase == 2 and me.global_position.distance_to(flow.HOME_TRUCK) < 4.5
		return int(me.held) == peg.pid and not loading
	return me.operating == 0 and (me.target == peg or (me.target == null and _near_view(me)))


# 細い物なので、視線が少しずれていても、くいを見ている事にする
func _near_view(me: Node) -> bool:
	var cam: Camera3D = me.get("cam")
	if cam == null or peg.center_global().distance_to(me.global_position + Vector3.UP) > me.REACH:
		return false
	var from := cam.global_position
	var pair := Geometry3D.get_closest_points_between_segments(from, from - cam.global_basis.z * 9.0, peg.global_transform * Vector3(0, 0.1, 0), peg.global_transform * Vector3(0, LONG, 0))
	return pair[0].distance_to(pair[1]) < 0.16


func hook_f(me: Node) -> bool:
	if not _mine(me):
		return false
	h_peg.rpc_id(1)
	return true


func hook_hud(me: Node, _label: String, _keys: String) -> Dictionary:
	if not _mine(me):
		return {}
	if int(me.held) == peg.pid:
		return {"keys_all": "F 打ち込む\n" + str(game.hold_hint())}
	return {"label": "くい", "keys_all": "F 抜く" if driven else "F 打ち込む\n左クリック 持つ"}


@rpc("any_peer", "call_local", "reliable")
func h_peg() -> void:
	var who := Net.sender()
	var pl: Node3D = game.players.get(who)
	if not Net.is_host() or pl == null or peg.absent or game.replaying or game.state not in [game.S.PREP, game.S.TAKE]:
		return
	if peg.holder != who and (peg.holder != 0 or pl.global_position.distance_to(peg.center_global()) > pl.REACH + 1.5):
		return
	if driven:
		host_pull()
	else:
		host_drive(peg.center_global())


# at の真下の地面へ、まっすぐ打ち込む（ホスト）。打てたら true
func host_drive(at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at + Vector3.DOWN * REACH_DOWN, Prop.L_WORLD)
	var hit: Dictionary = peg.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return false
	if peg.holder != 0:
		game.host_release(peg)
	if peg.rider_of != 0:
		game.host_unload(peg)
	var yaw: float = peg.global_basis.get_euler().y
	game.host_ev("peg_set", [true, [(hit["position"] as Vector3) - Vector3(0, DEEP, 0), Quaternion(Vector3.UP, yaw), true], true])
	return true


# 抜く（ホスト）：すぽんと跳ねて、倒れる
func host_pull() -> void:
	var at := peg.global_position + Vector3(0, DEEP + 0.02, 0)
	game.host_ev("peg_set", [false, [at, peg.global_basis.get_rotation_quaternion(), false], true])
	peg.launch(at, Vector3(0, 1.9, 0), peg.global_basis.x * 1.6)


# ---- 合図 ----

func hook_events() -> Array:
	return ["peg_set"]


func hook_rec_events() -> Array:
	return ["peg_set"]


# [打ってあるか, 置き方（空＝いまのまま）, いま人が打った・抜いたか]
func hook_event(_n: String, a: Array) -> void:
	driven = bool(a[0])
	peg.immovable = driven          # 爆発でも、手でも動かない（main.gd の host_burst・h_grab）
	if not (a[1] as Array).is_empty() and not _playback and not game.replaying:
		if Net.is_host():
			peg.restore(a[1])
		else:
			peg.apply_state(a[1], true)
			peg.apply_state(a[1])
	_hit_t = -1.0
	_rest()
	if not bool(a[2]):
		return
	if driven:
		_hit_t = 0.0
		_hits_done = 0
	else:
		Sfx.play("unfix", peg.global_position)
		Sfx.play("whoosh_soft", peg.global_position, -8.0)


func hook_sync(who: int) -> void:
	if Net.is_host() and who != Net.my_id():
		game.ev.rpc_id(who, "peg_set", [driven, peg.get_state(), false])


# ---- ホスト：毎コマ ----

func _rig() -> Node:
	return game.hooks.feature("contraptions") if game.get("hooks") != null else null


func hub() -> Vector3:
	return peg.global_transform * Vector3(0, RING_Y, 0)


func _physics_process(delta: float) -> void:
	if game == null or peg == null or game.get("production") == null or not Net.is_host() or game.replaying or _playback or _rig() == null:
		return
	_seat_ropes()
	var now := tethers()
	for pid: int in _carts.keys():
		if not now.has(pid):
			_let_go(pid)
	for pid: int in now:
		_cart_tick(game.props[pid], now[pid], delta)


# くいに結んだロープの端を、回る輪へ移す。長さは、移した分だけ合わせる（束から出た長さも）
func _seat_ropes() -> void:
	var rig := _rig()
	var moved := false
	for who: int in rig.pending:
		var end: Array = rig.pending[who]["a"]
		if int(end[0]) == peg.pid and not (end[1] as Vector3).is_equal_approx(SEAT):
			end[1] = SEAT
			moved = true
	for id: int in rig.rows:
		var row: Dictionary = rig.rows[id]
		for side: String in ["a", "b"]:
			var end: Array = row[side]
			if int(end[0]) != peg.pid or (end[1] as Vector3).is_equal_approx(SEAT):
				continue
			var via: Array = row["via"]
			var next: Vector3 = rig._end_at(row["b" if side == "a" else "a"]) if via.is_empty() else rig._wheel(int(via[0 if side == "a" else -1]))
			var before: float = next.distance_to(rig._end_at(end))
			end[1] = SEAT
			if not bool(row["cut"]):
				var more: float = next.distance_to(rig._end_at(end)) - before
				row["len"] = float(row["len"]) + more
				rig._use(more)
			moved = true
	if moved:
		rig._changed()


# 打ったくいに、ロープ1本で、じかにつながっている台車：物のID → ロープの番号
# （滑車を通した先は、くいを中心に回らないので、ふつうの台車のまま）
func tethers() -> Dictionary:
	var out := {}
	if not driven or peg.absent:
		return out
	var rig := _rig()
	for id: int in rig.rows:
		var row: Dictionary = rig.rows[id]
		if bool(row["cut"]) or not (row["via"] as Array).is_empty():
			continue
		var far := 0
		if int(row["a"][0]) == peg.pid:
			far = int(row["b"][0])
		elif int(row["b"][0]) == peg.pid:
			far = int(row["a"][0])
		var cart: Node = game.props.get(far) if far > 0 else null
		if cart != null and cart.kind == "dolly" and not cart.absent:
			out[far] = id
	return out


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _cart_tick(cart: RigidBody3D, id: int, delta: float) -> void:
	var state := PhysicsServer3D.body_get_direct_state(cart.get_rid())
	if state == null or cart.freeze or cart._restore_pending:
		_let_go(cart.pid)
		return
	var out := _flat(cart.global_position - hub())
	var r := maxf(out.length(), 0.3)
	out /= r
	if cart.holder != 0:
		_let_go(cart.pid)
		_rein(cart, id, out)
		return
	var v := state.linear_velocity
	if not _carts.has(cart.pid):
		_carts[cart.pid] = {"last": v, "owed": Vector3.ZERO, "step": 0.0, "rolling": false}
	var c: Dictionary = _carts[cart.pid]
	var last: Vector3 = c["last"]
	# このコマに、急に押されたか（ロープがくいの方へ引いた分は、数えない）
	var jump := v - last
	var pull := maxf(0.0, -jump.dot(out))
	jump += out * pull
	var push := _flat(jump)
	if jump.length() > SHOVE and push.length() > jump.length() * 0.5 and _flat(last + jump).length() > _flat(last).length() + 0.3:
		var whole: Vector3 = push.normalized() * jump.length() + (c["owed"] as Vector3)
		c["step"] = whole.length() * PUSH_SHARE
		c["owed"] = whole
		v = Vector3(last.x, minf(last.y, 0.0), last.z) - out * pull
		state.angular_velocity = Vector3(0.0, state.angular_velocity.y, 0.0)
		# げんこつが押し続ける分は、ここで引き継ぐ
		var rig := _rig()
		for i in range((rig._shoving as Array).size() - 1, -1, -1):
			if rig._shoving[i][0] == cart:
				rig._shoving.remove_at(i)
	var owed: Vector3 = c["owed"]
	if owed != Vector3.ZERO:
		var give := owed.limit_length(float(c["step"]))
		v += give
		c["owed"] = owed - give if owed.length() > float(c["step"]) + 0.001 else Vector3.ZERO
	# 車輪
	var speed := _flat(v).length()
	if not bool(c["rolling"]) and speed > ROLL_ON:
		c["rolling"] = true
		c["damp"] = cart.linear_damp
		c["spin"] = cart.angular_damp
		cart.linear_damp = ROLL_DAMP
		cart.angular_damp = 0.0
	elif bool(c["rolling"]) and speed < ROLL_OFF:
		_brake(cart, c)
	if bool(c["rolling"]):
		_rig()._roll(cart)
		var spin := state.angular_velocity
		if _slack(id) < TAUT:
			# くいの方へ寄っていく勢いは、残らない：ロープは、ばねではないし、くいの方は、車輪にとって真横
			v += out * maxf(-v.dot(out), 0.0) * (1.0 - exp(-SIDEWAYS * delta))
			var turn := (out * r).cross(_flat(v)).y / (r * r)          # 円に沿って回る速さ
			spin.y = turn + (spin.y - turn) * exp(-SIDEWAYS * delta)
		else:
			spin.y *= exp(-float(c["spin"]) * delta)                    # たるんでいる：ふだんの台車と同じ
		cart.angular_velocity = spin
	if v != state.linear_velocity:       # 止まっている台車は、起こさない
		cart.linear_velocity = v
	c["last"] = v


# ロープが、あとどれだけたるんでいるか（負＝伸びている）。まだ測っていなければ、たるんでいる事にする
func _slack(id: int) -> float:
	var info: Dictionary = _rig().works.infos.get(str(id), {})
	if info.is_empty():
		return INF
	var run: Dictionary = info["runs"][0]
	return float(run["len"]) - float(run["path"])


# 手で持っている台車：張ったロープより外へは行けない（持っている物は、ロープの張りの計算に入らないため）
func _rein(cart: RigidBody3D, id: int, out: Vector3) -> void:
	var over := -_slack(id)
	if over > 0.0:
		cart.linear_velocity -= out * (maxf(cart.linear_velocity.dot(out), 0.0) + minf(over * REIN, 1.5))


func _brake(cart: RigidBody3D, c: Dictionary) -> void:
	if bool(c["rolling"]):
		c["rolling"] = false
		cart.linear_damp = float(c["damp"])
		cart.angular_damp = float(c["spin"])


# つながりが外れた・持たれた・置き直された：ふつうの台車に戻す
func _let_go(pid: int) -> void:
	if _carts.has(pid):
		var cart: RigidBody3D = game.props.get(pid)
		if cart != null:
			_brake(cart, _carts[pid])
		_carts.erase(pid)


# ---- 見た目（全員の画面） ----

func _process(delta: float) -> void:
	if game == null or peg == null or peg.absent or _rig() == null:
		return
	# 輪は、結んだロープの方を向く
	for row: Dictionary in _rig().rows.values():
		if int(row["a"][0]) != peg.pid and int(row["b"][0]) != peg.pid:
			continue
		var far: Vector3 = _rig()._end_at(row["b"] if int(row["a"][0]) == peg.pid else row["a"])
		var way := peg.global_basis.inverse() * (far - hub())
		if Vector2(way.x, way.z).length() > 0.1:
			_ring.rotation.y = atan2(way.x, way.z)
		break
	if _hit_t >= 0.0:
		_show_hits(delta)


# 打つ：木づちを大きく振りかぶって（予備動作）、当たった瞬間に、くいがつぶれて沈み、伸びて戻る。3打で入る
func _show_hits(delta: float) -> void:
	_hit_t += delta
	var k := int(_hit_t / BEAT)
	var u := fmod(_hit_t, BEAT) / BEAT
	if k >= HITS:
		_hit_t = -1.0
		_rest()
		return
	var done := k + (1 if u >= STRIKE else 0)
	if done > _hits_done:
		_hits_done = done
		Sfx.play("thump", peg.global_position, -7.0 + 2.5 * float(done))
		Sfx.play("fix", peg.global_position, -8.0 + 3.0 * float(done))
	var since := (_hit_t - (float(done) - 1.0 + STRIKE) * BEAT) if done > 0 else 1.0
	var squash := 0.2 * exp(-since * 16.0) * cos(since * 34.0)
	var up := DEEP * (1.0 - float(done) / float(HITS))
	peg.visual.position = Vector3(0, up, 0)
	peg.visual.scale = Vector3(1.0 + squash * 0.6, 1.0 - squash * 0.5, 1.0 + squash * 0.6)
	if _mallet == null:
		_mallet = _build_mallet()
		add_child(_mallet)
	_mallet.visible = true
	# 振りかぶる → 一気に下ろす → 当たって少し跳ね返る
	var angle := 0.0
	if u < STRIKE:
		var w := u / STRIKE
		angle = sin(minf(w / 0.7, 1.0) * PI * 0.5) * 1.35 if w < 0.7 else 1.35 * (1.0 - pow((w - 0.7) / 0.3, 2.0))
	else:
		angle = 0.16 * sin((u - STRIKE) / (1.0 - STRIKE) * PI)
	var top := peg.global_transform * Vector3(0, LONG + up, 0)
	# 柄は、いちばん近い人の方から伸びる
	var from := Vector3.RIGHT
	var near := 4.0
	for pl: Node3D in game.players.values():
		var way := _flat(pl.global_position - peg.global_position)
		if way.length() > 0.1 and way.length() < near:
			near = way.length()
			from = way.normalized()
	var side := Basis(Vector3.UP, atan2(-from.z, from.x))
	_mallet.global_transform = Transform3D(side * Basis(Vector3.BACK, -angle), top + side * Vector3(0.85, 0.07, 0))


func _rest() -> void:
	peg.visual.position = Vector3.ZERO
	peg.visual.scale = Vector3.ONE
	if _mallet != null:
		_mallet.visible = false


# 木づち。原点は柄の握り。頭は −X の先
func _build_mallet() -> Node3D:
	var root := Node3D.new()
	root.top_level = true
	for one: Array in [[0.016, 0.85, Vector3(-0.425, 0, 0), Vector3(0, 0, PI * 0.5), Color("b08a58")], [0.075, 0.22, Vector3(-0.85, 0.04, 0), Vector3.ZERO, Color("8a623c")]]:
		var part := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = one[0]
		mesh.bottom_radius = one[0]
		mesh.height = one[1]
		mesh.radial_segments = 14
		var mat := StandardMaterial3D.new()
		mat.albedo_color = one[4]
		mat.roughness = 0.9
		mesh.material = mat
		part.mesh = mesh
		part.position = one[2]
		part.rotation = one[3]
		part.layers = CREW_LAYER
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(part)
	return root


# ---- テイク・見返し・一日 ----

# 1日目（会社の紹介動画）は使わないので、ほかの備品と同じ条件で、しまっておく（features/tutorial_day.gd の SPARE）
func hook_new_job() -> void:
	var flow: Node = game.production
	if not Net.is_host() or flow == null or not bool(flow.job().get("debut", false)):
		return
	var day: Node = game.hooks.feature("tutorial_day")
	var start: Node = game.hooks.feature("start_day")
	if not (bool(flow.daily) or (day != null and bool(day.tidy_force))) or (start != null and bool(start.keeps_everything())):
		return
	if not peg.absent and peg.holder == 0 and peg.rider_of == 0 and not peg.pid in flow.stash:
		game.host_ev("stash", [(flow.stash as Array) + [peg.pid]])


func hook_take_ready() -> void:
	_before = [driven]


func hook_take_start() -> void:
	game._rec_events.append([0.0, "peg_set", [driven, [], false]])


# 場転の間に打った・抜いた分も、見返しに残す
func hook_take_resume() -> void:
	game._rec_events.append([float(game.take_t), "peg_set", [driven, [], false]])


# 撮り直し：動かない物は置き直されないので、戻す間だけ外す
func hook_retake() -> void:
	if Net.is_host():
		peg.immovable = false


func hook_retake_done() -> void:
	if Net.is_host() and not _before.is_empty():
		game.host_ev("peg_set", [_before[0], peg.get_state(), false])


func hook_playback(on: bool) -> void:
	if on:
		_live = [driven]
		for pid: int in _carts.keys():
			_let_go(pid)
	_playback = on
	if not on and not _live.is_empty():
		game.host_ev("peg_set", [_live[0], [], false])
		_live = []


func hook_return_office() -> void:
	if Net.is_host() and driven:
		game.host_ev("peg_set", [false, [], false])
		peg.set_fixed(false)
