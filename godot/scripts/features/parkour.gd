extends Node
## パルクール（体を張った移動）。新しいキーは足さず、走る・跳ぶ・しゃがむの組み合わせで出る。
## （2026-12-29 ユーザー：パルクールというか、スタントシーンの要素を追加したい）
##   ・走りながら、低い物（0.35〜1.15m・厚み 1.1m まで）の前で跳ぶ → 片手をついて跳び越える
##   ・高い物（跳んだ足元から 1.75m までの縁）へ、前を押しながら跳びつく → 縁にぶら下がって、よじ登る
##     （しゃがむ＝手を離す。前を押していなければ、ぶら下がったまま待つ）
##   ・走りながらしゃがむ → 滑り込む（背が低くなって、低いすき間をくぐれる）
##   ・宙にいる間にしゃがむを押しておいて着地 → 転がって受け身（のびずに済む高さが上がる。features/stunts.gd）
##   ・走って跳ぶ・高い所から落ちる時は、体の形も大きくなる（合図は要らない。どの画面でも、体の速さから決める）
##   ・物を持っていると出来ない（跳ぶのは今までどおり）。軽い物（8kg より軽い物）の縁には、つかまれない
## 体を動かすのは自分の画面（player.gd の物理のコマの前に、速さを決めて渡す）。姿勢は、合図（parkour）で全員の画面に出す（parkour_pose.gd）。
## 見返し・試写会では、姿勢を録画の時刻から決める（合図から時計を進めない）。編集者が切る・戻す・遅くしても、体の場所と姿勢がずれない。
## 付ける相手は、撮影中の動きを再現している体（試写会なら人形）で、客席の本人ではない。
## 殺陣（なぐるふり・のけぞる・吹っ飛ぶ。features/fight.gd が決める）の姿勢も、ここで出す。雇った役者は、番号が負（-(役の番号+1)）。
## 確認は tests/parkour_test.gd。説明は docs/production/parkour.md
const Pose := preload("res://scripts/parkour_pose.gd")
const Dust := preload("res://scripts/toon_dust.gd")

const RUN := 5.8                 # player.gd と同じ
const WALK := 3.4
const GRAVITY := 16.0
const FAST := 4.0                # これより速く走っていれば、跳び越える・滑り込む・大きく跳ぶ
const SOLID := 1 | 2 | 4         # 世界・物・手すり
# 跳び越える
const VAULT_LOW := 0.35
const VAULT_HIGH := 1.15
const VAULT_DEEP := 1.1          # 越えられる厚み（m）
const VAULT_REACH := 1.5         # この距離まで近づいていれば出る（m。体の真ん中から）
# 縁につかまる・よじ登る
const EDGE_LOW := 0.55           # 足元から縁まで：これより低ければ、ふつうに乗る
const EDGE_HIGH := 1.75
const EDGE_REACH := 0.75         # 体の真ん中から、縁まで（m）
const HANG_MIN := 0.26           # ぶら下がっている、いちばん短い間（秒）
const CLIMB_SEC := 0.6
const LIGHT := 8.0               # これより軽い物の縁には、つかまれない（kg）
# 滑り込む
const SLIDE_SEC := 0.75
const LOW_VIEW := 0.9           # 滑り込みの間の、自分の視点の高さ（床から m。ふだんは 2.3 くらい）。くぐる物の下を、視点も一緒にくぐる
const SCRAPE_STEP := 0.34        # 滑り込みの土煙を、何 m 進むごとに出すか
const SLIDE_FAST := 7.4
const SLIDE_SLOW := 3.2
const SLIDE_TALL := 0.8          # 滑っている間の、体の当たりの高さ（m。ふだんは 1.5）
const ROLL_TALL := 1.0
const CROUCH_TALL := 1.05        # しゃがんでいる間（飛んで来た物が、頭の上を抜ける）
const STAND_TALL := 1.5
# 転がる
const ROLL_SEC := 0.62
const ROLL_READY := 0.9          # 着地の前、この秒数のうちにしゃがむを押していれば（押したままでも）転がる
const ROLL_FALL := 4.5           # これより速く落ちてきた時だけ
const FALL_FAST := 7.0           # これより速く落ちていると、腕を回す
# 殺陣で吹っ飛ぶ：後ろへ・上へ（m/秒）、床に落ちてからの滑りの止まり方
const BLOWN_BACK := 4.7
const BLOWN_UP := 3.5
const BLOWN_DRAG := 4.0
const TIMED := ["vault", "climb", "roll", "punch", "upper", "reel", "blown"]          # 長さの決まっている動き

var game: Node
var mode := ""                   # 自分の、いまの動き（""＝無し）
var _t := 0.0
var _len := 1.0
var _way := Vector3.FORWARD      # 進む向き（床に平ら）
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _rise := 0.0
var _edge := Vector3.ZERO        # つかんでいる縁（body から見た位置）
var _body: Node3D                # 縁のある物（動く物なら、一緒に動く）
var _skip: Array = []            # 当たらないようにしている物
var _ready_t := 99.0             # 宙でしゃがむを押してからの秒
var _fall := 0.0                 # 直前の落ちる速さ
var _air := false
var _rolled_at := -100.0         # 最後に転がり始めた時刻（秒）
var _clock := 0.0
var _wait := 0.0                 # 手を離した直後は、つかまり直さない
var _tall := {}                  # 番号 → いまの、体の当たりの高さ
var _poses := {}                 # 番号（人形は "d番号"） → {pose, vis, mode, t, len, last, vy, hs}
var _film := {}                  # 見返し中：番号 → [動き, 割合, 手, 側, 始まった時刻, 長さ]（ホストが決めて配る）
var _film_t := 0.0
var _face: Variant = null        # 殺陣の間の、自分の体の向き（ラジアン。歩く向きに引っぱられない）


func setup() -> void:
	process_physics_priority = -10        # player.gd より先に、速さを決める


# ---- 自分の体（自分の画面） ----

func _physics_process(delta: float) -> void:
	if game == null:
		return
	_clock += delta
	_wait = maxf(_wait - delta, 0.0)
	_heights()
	var me := game.local_player() as CharacterBody3D
	if me == null or not me.is_local:
		return
	_low_view(me)
	if _face != null and mode == "":
		_face = null
	if me.vehicle_riding() or int(me.operating) != 0 or game.replaying or float(me.down) > 0.0:
		if mode != "":
			_finish(me)
		_air = false
		return
	var blocked: bool = game.ui_blocking()
	var way := _wish(me) if not blocked else Vector3.ZERO
	var floor_now := me.is_on_floor()
	var flat := Vector2(me.velocity.x, me.velocity.z).length()
	if mode != "":
		_run(me, delta, way, blocked)
		_air = not me.is_on_floor()
		_fall = 0.0
		return
	# 宙でしゃがむを押したか
	_ready_t += delta
	if not floor_now and not blocked and Input.is_action_pressed("crouch"):
		_ready_t = 0.0
	if not floor_now:
		_fall = maxf(-me.velocity.y, 0.0)
	if floor_now and _air and _fall >= ROLL_FALL and _ready_t <= ROLL_READY and way.length() > 0.1 and int(me.held) == 0:
		_air = false
		_begin_roll(me, way)
		_run(me, delta, way, blocked)
		return
	_air = not floor_now
	if blocked or int(me.held) != 0 or way.length() < 0.1:
		return
	if floor_now:
		if Input.is_action_just_pressed("jump"):
			var found := _obstacle(me, way, VAULT_REACH)
			if not found.is_empty() and flat > FAST:
				_begin_vault(me, way, found)
		elif Input.is_action_just_pressed("crouch") and flat > FAST and Input.is_action_pressed("run"):
			_begin_slide(me, way)
	elif _wait <= 0.0 and me.velocity.y < 4.4:
		var found := _obstacle(me, way, EDGE_REACH)
		if not found.is_empty():
			_begin_hang(me, way, found)
	if mode != "":
		_run(me, delta, way, blocked)         # 始めたコマから、もう動かす（1コマ止まって見えないように）


# 進みたい向き（床に平ら。長さは 0〜1）
func _wish(me: Node3D) -> Vector3:
	var iv := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var ahead: Vector3 = me.flat_forward()
	return (Vector3(-ahead.z, 0.0, ahead.x) * iv.x + ahead * iv.y).limit_length(1.0)


# 前にある物：{edge 手前の縁の点（ワールド）, top 上の面の高さ, height 足元からの高さ, gap 縁までの距離, body, normal}
func _obstacle(me: CharacterBody3D, way: Vector3, reach: float) -> Dictionary:
	var dir := way.normalized()
	var feet := me.global_position
	var space := me.get_world_3d().direct_space_state
	var skip: Array[RID] = [me.get_rid()]
	var best := {}
	for h: float in [0.25, 0.6, 1.0, 1.4, 1.7]:
		var from := feet + Vector3(0.0, h, 0.0)
		var ray := PhysicsRayQueryParameters3D.create(from, from + dir * reach, SOLID, skip)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.5 or (hit.normal as Vector3).dot(dir) > -0.55:
			continue
		if best.is_empty() or from.distance_to(hit.position) < float(best.gap) - 0.05:
			best = {"gap": from.distance_to(hit.position), "at": hit.position, "normal": hit.normal, "body": hit.collider}
	if best.is_empty():
		return {}
	# 上の面を、上から下へ探す
	var over: Vector3 = (best.at as Vector3) + dir * 0.12
	var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(over.x, feet.y + EDGE_HIGH + 0.35, over.z), Vector3(over.x, feet.y + 0.15, over.z), SOLID, skip))
	if top.is_empty() or (top.normal as Vector3).y < 0.7:
		return {}
	best.top = float((top.position as Vector3).y)
	best.height = float(best.top) - feet.y
	best.edge = Vector3((best.at as Vector3).x, best.top, (best.at as Vector3).z)
	best.owner = top.collider
	return best


# その場所に、体が入るか（tall：体の当たりの高さ）
func _fits(me: CharacterBody3D, feet: Vector3, skip: Array, tall: float = 1.5) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = maxf(tall - 0.06, 0.57)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = cap
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0.0, tall * 0.5 + 0.04, 0.0))
	query.collision_mask = SOLID
	var out: Array[RID] = [me.get_rid()]
	for node: Variant in skip:
		out.append((node as CollisionObject3D).get_rid())
	query.exclude = out
	return me.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


# ---- 跳び越える ----

func _begin_vault(me: CharacterBody3D, way: Vector3, found: Dictionary) -> void:
	var height := float(found.height)
	if height < VAULT_LOW or height > VAULT_HIGH:
		return
	var dir := way.normalized()
	var feet := me.global_position
	var space := me.get_world_3d().direct_space_state
	var mine: Array[RID] = [me.get_rid()]
	# 厚み：上の面が終わる所まで
	var deep := -1.0
	for k in 16:
		var at: Vector3 = (found.edge as Vector3) + dir * (0.12 + 0.1 * float(k))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, float(found.top) + 0.5, at.z), Vector3(at.x, float(found.top) - 0.3, at.z), SOLID, mine))
		if hit.is_empty():
			deep = 0.12 + 0.1 * float(k)
			break
		if float((hit.position as Vector3).y) > float(found.top) + 0.12:
			return                            # 奥が、もっと高い
	if deep < 0.0 or deep > VAULT_DEEP:
		return
	var land: Vector3 = (found.edge as Vector3) + dir * (deep + 0.6)
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(land.x, float(found.top) + 0.3, land.z), Vector3(land.x, feet.y - 1.2, land.z), SOLID, mine))
	var under := float((ground.position as Vector3).y) if not ground.is_empty() else feet.y - 1.2
	under = clampf(under, feet.y - 0.35, float(found.top))       # 向こうが低い（屋上の手すりなど）なら、そのまま落ちる
	_skip = [found.body]
	if found.owner != found.body:
		_skip.append(found.owner)
	_to = Vector3(land.x, under + 0.02, land.z)
	if not _fits(me, _to + Vector3(0.0, 0.05, 0.0), _skip):
		_skip = []
		return
	_from = feet
	_way = dir
	_rise = maxf(0.5, height * 0.82 + 0.08) - maxf(_to.y - _from.y, 0.0) * 0.5
	_len = clampf(Vector2(_to.x - _from.x, _to.z - _from.z).length() / RUN, 0.42, 0.85)
	for body: Variant in _skip:
		me.add_collision_exception_with(body as Node)
	var right := Vector3(-dir.z, 0.0, dir.x)
	var hand: Vector3 = (found.edge as Vector3) + dir * minf(deep * 0.5, 0.35)
	_enter(me, "vault", _len, [hand - right * 0.26, hand + right * 0.26], 1.0 if randf() < 0.5 else -1.0)


# ---- 縁にぶら下がる・よじ登る ----

func _begin_hang(me: CharacterBody3D, way: Vector3, found: Dictionary) -> void:
	var height := float(found.height)
	if height < EDGE_LOW or height > EDGE_HIGH:
		return
	var owner := found.owner as Node3D
	if owner is RigidBody3D and (owner as RigidBody3D).mass < LIGHT:
		return
	if int(owner.get("holder") if owner.get("holder") != null else 0) != 0:
		return                                # 誰かが持っている物
	var normal: Vector3 = found.normal
	var dir := Vector3(-normal.x, 0.0, -normal.z).normalized()
	var stand: Vector3 = (found.edge as Vector3) + dir * 0.4
	if not _fits(me, Vector3(stand.x, float(found.top) + 0.03, stand.z), []):
		return
	_way = dir
	_body = owner
	_edge = owner.global_transform.affine_inverse() * (found.edge as Vector3)
	_from = me.global_position
	var right := Vector3(-dir.z, 0.0, dir.x)
	var at: Vector3 = (found.edge as Vector3) + dir * 0.06
	_enter(me, "hang", 0.0, [at - right * 0.24, at + right * 0.24], 1.0)


func _hang_spot(me: Node3D) -> Vector3:
	var edge := _body.global_transform * _edge
	var arm := clampf(float(me.vis.height) * 0.95, 1.15, 1.6)
	return Vector3(edge.x, maxf(edge.y - arm, minf(_from.y, edge.y - EDGE_LOW)), edge.z) - _way * 0.36


# ---- 滑り込む・転がる ----

func _begin_slide(me: CharacterBody3D, way: Vector3) -> void:
	_way = way.normalized()
	_shrink(me, SLIDE_TALL)
	_enter(me, "slide", SLIDE_SEC, [], 1.0)


func _begin_roll(me: CharacterBody3D, way: Vector3) -> void:
	_way = way.normalized()
	_rolled_at = _clock
	_shrink(me, ROLL_TALL)
	_enter(me, "roll", ROLL_SEC, [], 1.0)


# いま着地したら（着地した直後なら）、転がって受け身を取るか。stunts.gd が、のびるかどうかを決める時に聞く
func rolling_in(me: Node) -> bool:
	if _clock - _rolled_at < 0.3:
		return true
	return _ready_t <= ROLL_READY and int(me.held) == 0 and not game.ui_blocking() and _wish(me).length() > 0.1


# 体の当たりの高さを変える（足元はそのまま）
func _shrink(me: Node, tall: float) -> void:
	_tall[int(me.peer_id)] = tall
	for child: Node in me.get_children():
		if child is CollisionShape3D:
			((child as CollisionShape3D).shape as CapsuleShape3D).height = tall
			(child as CollisionShape3D).position.y = tall * 0.5
			return


# しゃがむ・滑る・転がる人の、体の当たりを低くする。ほかの人の体も（物に当たったかどうかは、ホストの画面で決まるので）
func _heights() -> void:
	if game.replaying:
		return
	for who: int in game.players:
		var pl := game.players[who] as CharacterBody3D
		var row: Dictionary = _poses.get(who, {})
		var doing: String = mode if pl.is_local else str(row.get("mode", ""))
		var tall := STAND_TALL
		if doing == "slide":
			tall = SLIDE_TALL
		elif doing == "roll":
			tall = ROLL_TALL
		elif doing == "" and str(pl.vis.current).contains("crouch"):
			tall = CROUCH_TALL
		var now := float(_tall.get(who, STAND_TALL))
		if is_equal_approx(tall, now):
			continue
		if tall > now and pl.is_local and not _fits(pl, pl.global_position, [], tall):
			continue          # 頭の上に物がある：抜けるまで、体の当たりは低いまま（めり込んで、はじき飛ばされない）
		_shrink(pl, tall)


# ---- 毎コマ ----

func _enter(me: Node, what: String, secs: float, hands: Array, from_side: float, more: Array = []) -> void:
	mode = what
	_t = 0.0
	_len = secs
	var a := [int(me.peer_id), what, secs, hands, from_side, me.global_position] + more
	_show(a)
	h_move.rpc_id(1, a)


func _finish(me: CharacterBody3D) -> void:
	var was := mode
	mode = ""
	_body = null
	for body: Variant in _skip:
		if is_instance_valid(body):
			me.remove_collision_exception_with(body as Node)
	_skip = []
	if was in ["slide", "roll"]:
		_shrink(me, STAND_TALL)
	if was in ["hang", "climb"]:
		_wait = 0.35
	var a := [int(me.peer_id), "", 0.0, [], 1.0, me.global_position]
	_show(a)
	h_move.rpc_id(1, a)


func _run(me: CharacterBody3D, delta: float, way: Vector3, blocked: bool) -> void:
	_t += delta
	var k := clampf(_t / maxf(_len, 0.001), 0.0, 1.0)
	match mode:
		"vault":
			var at := _from.lerp(_to, k)
			at.y += _rise * 4.0 * k * (1.0 - k)
			if k >= 1.0:
				_finish(me)
				_drive(me, _way * RUN + Vector3(0.0, -1.0, 0.0), delta, way)
				return
			_drive(me, (at - me.global_position) / delta, delta, way)
		"hang":
			if _body == null or not is_instance_valid(_body):
				_finish(me)
				return
			_drive(me, ((_hang_spot(me) - me.global_position) / delta).limit_length(9.0), delta, way)
			if not blocked and Input.is_action_just_pressed("crouch"):
				_finish(me)
				return
			if _t >= HANG_MIN and not blocked and (way.dot(_way) > 0.35 or Input.is_action_just_pressed("jump")):
				_from = me.global_position
				var edge := _body.global_transform * _edge
				var right := Vector3(-_way.z, 0.0, _way.x)
				_enter(me, "climb", CLIMB_SEC, [edge + _way * 0.06 - right * 0.24, edge + _way * 0.06 + right * 0.24], 1.0)
		"climb":
			if _body == null or not is_instance_valid(_body):
				_finish(me)
				return
			var edge := _body.global_transform * _edge
			var up := smoothstep(0.12, 0.72, k)
			var ahead := smoothstep(0.55, 1.0, k)
			var out := edge - _way * 0.36
			var stand := edge + _way * 0.4
			var at := Vector3(lerpf(out.x, stand.x, ahead), lerpf(_from.y, edge.y + 0.04, up), lerpf(out.z, stand.z, ahead))
			_drive(me, ((at - me.global_position) / delta).limit_length(12.0), delta, way)
			if k >= 1.0:
				_finish(me)
				me.velocity = _way * 1.5
		"slide":
			var speed := lerpf(SLIDE_FAST, SLIDE_SLOW, k * k)
			if way.length() > 0.1:
				_way = _way.slerp(way.normalized(), clampf(delta * 2.5, 0.0, 1.0)).normalized() if _way.dot(way.normalized()) > -0.9 else _way
			var want := _way * speed
			want.y = me.velocity.y if not me.is_on_floor() else 0.0
			_drive(me, want, delta, way, false)
			if k >= 1.0:
				# 頭の上に何かある間は、抜けるまで滑る
				if _t < _len + 1.6 and not _fits(me, me.global_position, []):
					return
				_finish(me)
			elif not me.is_on_floor() and _t > 0.12:
				if _fits(me, me.global_position, []):
					_finish(me)
		"roll":
			var want := _way * lerpf(6.4, 4.6, k)
			want.y = me.velocity.y if not me.is_on_floor() else 0.0
			_drive(me, want, delta, way, false)
			if k >= 1.0:
				_finish(me)
		"punch", "upper":
			_drive(me, Vector3(0.0, me.velocity.y, 0.0), delta, way, false)
			if k >= 1.0:
				_finish(me)
		"reel":
			var want := _way * 1.5 * (1.0 - k) * (1.0 - k)
			want.y = me.velocity.y
			_drive(me, want, delta, way, false)
			if k >= 1.0:
				_finish(me)
		"blown":
			# 後ろへ飛んで、背中から落ちて、少し滑る。跳ぶ・歩くの操作は効かない
			var want := _way * blown_speed(_t)
			var landed: bool = me.is_on_floor() and _t > 0.12
			want.y = 0.0 if landed else BLOWN_UP - GRAVITY * _t
			_drive(me, want, delta, way, not landed)
			if k >= 1.0:
				_finish(me)


# 吹っ飛んでから t 秒の、後ろへの速さ（床に落ちると、すぐ遅くなる）
static func blown_speed(t: float) -> float:
	var land := 2.0 * BLOWN_UP / GRAVITY
	return BLOWN_BACK if t < land else BLOWN_BACK * exp(-(t - land) * BLOWN_DRAG)


# 殺陣の動きを始める（自分の体。features/fight.gd）。way＝体が動く向き、yaw＝体の向き、partner＝相手の番号
func act(me: CharacterBody3D, what: String, hands: Array, from_side: float, way: Vector3, yaw: float, partner: int, secs := 0.0) -> bool:
	if mode != "" and not (what in ["reel", "blown"] and mode in ["punch", "upper", "reel"]):
		return false
	if me.vehicle_riding() or int(me.operating) != 0 or game.replaying or float(me.down) > 0.0:
		return false
	_way = Vector3(way.x, 0.0, way.z).normalized() if way.length() > 0.01 else Vector3.BACK
	_face = yaw
	_enter(me, what, secs if secs > 0.0 else float(Pose.FIGHT[what][0]), hands, from_side, [partner])
	return true


# 雇った役者に、殺陣の動きをさせる（ホスト。体を動かすのは、呼ぶ側）
func host_play(who: int, what: String, hands: Array, from_side: float, partner: int, secs := 0.0) -> void:
	var body := body_of(who)
	if body != null:
		game.host_ev("parkour", [who, what, secs if secs > 0.0 else float(Pose.FIGHT[what][0]), hands, from_side, body.global_position, partner])


# 番号から体へ（参加者は、その番号。雇った役者は、負の番号）
func body_of(who: int) -> Node3D:
	if who < 0:
		return game.actors[-who - 1] as Node3D if -who - 1 < (game.actors as Array).size() else null
	return game.players.get(who) as Node3D


# いまの動き [名前, 割合]。無ければ空
func now(who: int) -> Array:
	var row: Dictionary = _poses.get(who, {})
	return [] if row.is_empty() or str(row.mode) == "" or not is_instance_valid(row.pose) else [str(row.mode), float(row.pose.u)]


# こぶしの場所（ワールド。骨に書いた、いちばん新しい形から）
func fist(who: int) -> Vector3:
	var row: Dictionary = _poses.get(who, {})
	return row.pose.fist if not row.is_empty() and is_instance_valid(row.pose) else Vector3.ZERO


# player.gd が、このあとで掛ける「床の効き」と「重さ」の分を先に引いて、狙った速さで動くようにする
func _drive(me: CharacterBody3D, want: Vector3, delta: float, way: Vector3, lift: bool = true) -> void:
	var speed := WALK * 0.5 if Input.is_action_pressed("crouch") else (RUN if Input.is_action_pressed("run") else WALK)
	var k := clampf(delta * (12.0 if me.is_on_floor() else 3.0), 0.0, 0.9)
	me.velocity.x = (want.x - way.x * speed * k) / (1.0 - k)
	me.velocity.z = (want.z - way.z * speed * k) / (1.0 - k)
	if lift:
		me.velocity.y = want.y + (0.0 if me.is_on_floor() else GRAVITY * delta)


# ---- 知らせる ----

@rpc("any_peer", "call_local", "reliable")
func h_move(a: Array) -> void:
	if not Net.is_host() or a.size() < 6 or game.replaying:
		return
	var who := Net.sender()
	if not game.players.has(who) or int(a[0]) != who or not (str(a[1]) in ["", "vault", "hang", "climb", "slide", "roll"] or Pose.FIGHT.has(str(a[1]))):
		return
	game.host_ev("parkour", a)


func hook_events() -> Array:
	return ["parkour"]


func hook_rec_events() -> Array:
	return ["parkour"]


func hook_event(_n: String, a: Array) -> void:
	var who := int(a[0])
	var pl := body_of(who)
	if game.replaying:
		_effects(a)                           # 姿勢は、録画の時刻から決める（_read_film）
		return
	if pl == null:
		return
	if who < 0 or not pl.is_local:            # 自分の分は、動き出した瞬間に出してある
		_show(a)
	var fight: Node = game.hooks.feature("fight")
	if fight != null and Pose.FIGHT.has(str(a[1])):
		fight.began(a)


# 姿勢と音・土ぼこりを出す（全員の画面）
func _show(a: Array) -> void:
	var who := int(a[0])
	var row := _row(who, body_of(who))
	if row.is_empty():
		return
	var what := str(a[1])
	row.mode = what
	row.t = 0.0
	row.len = float(a[2])
	if what == "":
		row.pose.stop()
		return
	row.pose.start(what, a[3], float(a[4]))
	_effects(a)


func _effects(a: Array) -> void:
	var at: Vector3 = a[5]
	match str(a[1]):
		"vault":
			Sfx.play("whoosh_soft", at)
			if not (a[3] as Array).is_empty():
				Sfx.play("land", a[3][0])
		"hang":
			Sfx.play("bump", at)
		"climb":
			Sfx.play("whoosh_soft", at)
		"slide":
			Sfx.play("whoosh", at)            # 土煙は、かかとの場所から出す（_scrape）
		"roll":
			Sfx.play("land", at)
			_dust(at, 0.9, 4)


func _dust(at: Vector3, size: float, count: int) -> void:
	for k in count:
		var turn := TAU * float(k) / float(count) + 0.5
		var puff: Node3D = Dust.new()
		add_child(puff)
		puff.global_position = at + Vector3(sin(turn), 0.0, cos(turn)) * 0.2
		puff.burst(Vector3(sin(turn), 0.0, cos(turn)), size)


# その人が、いま何をしているか（"vault"・"hang"・"climb"・"slide"・"roll"・"leap"・"fall"。""＝ふつう）。採点（production_beats.gd）が見る
func doing(who: int) -> String:
	var row: Dictionary = _poses.get(who, {})
	if row.is_empty() or not is_instance_valid(row.pose):
		return ""
	return str(row.mode) if str(row.mode) != "" else str(row.pose.mode)


# その体の姿勢の部品（キャラを替えたら作り直す）
func _row(who: Variant, pl: Node3D) -> Dictionary:
	if pl == null or not is_instance_valid(pl) or pl.vis == null or pl.vis.skel == null:
		_poses.erase(who)
		return {}
	var row: Dictionary = _poses.get(who, {})
	if row.is_empty() or not is_instance_valid(row.pose) or row.vis != pl.vis:
		var pose: SkeletonModifier3D = Pose.new()
		pose.name = "ParkourPose"
		pl.vis.skel.add_child(pose)
		pose.setup(pl.vis)
		row = {"pose": pose, "vis": pl.vis, "mode": "", "t": 0.0, "len": 1.0, "last": pl.global_position, "vy": 0.0, "hs": 0.0}
		_poses[who] = row
	return row


# 滑っている間、かかとから両わきへ、引きずる手から後ろへ、低い土煙が出る（全員の画面・見返しの人形も）。進んだ道のりで出すので、遅くなると、まばらになる
func _scrape() -> void:
	for row: Dictionary in _poses.values():
		var pose: Variant = row.pose
		if not is_instance_valid(pose) or not is_instance_valid(row.vis) or float(pose.scrape) <= 0.0 or not (row.vis as Node3D).is_visible_in_tree():
			row.erase("heel")
			continue
		var heel: Vector3 = pose.heel
		if not row.has("heel"):
			row.heel = heel
			row.puffs = 0
			var way: Vector3 = (row.vis as Node3D).global_basis.z.slide(Vector3.UP).normalized()
			for turn: float in [1.0, -1.0]:          # 腰が床に着いた瞬間は、大きく両わきへ
				var aside := Vector3(-way.z, 0.0, way.x) * turn
				_puff(Vector3(heel.x, (row.vis as Node3D).global_position.y, heel.z) + aside * 0.22, way * 0.3 - aside, 0.9)
			continue
		var gone := (heel - (row.heel as Vector3)).slide(Vector3.UP)
		if gone.length() < SCRAPE_STEP or gone.length() > 3.0:
			if gone.length() > 3.0:
				row.heel = heel
			continue
		row.heel = heel
		row.puffs = int(row.puffs) + 1
		var ahead := gone.normalized()
		var out := Vector3(-ahead.z, 0.0, ahead.x) * (1.0 if int(row.puffs) % 2 == 0 else -1.0)
		var ground := (row.vis as Node3D).global_position.y
		_puff(Vector3(heel.x, ground, heel.z) + out * 0.16, ahead * 0.55 - out, 0.7 * float(pose.scrape))
		if int(row.puffs) % 2 == 0:
			var hand: Vector3 = pose.drag
			_puff(Vector3(hand.x, ground, hand.z), ahead, 0.6 * float(pose.scrape))


# 低く平たい土煙を1つ。toward の反対側へ、尾を引く
func _puff(at: Vector3, toward: Vector3, size: float) -> void:
	var puff: Node3D = Dust.new()
	add_child(puff)
	puff.global_position = at
	puff.scale = Vector3(1.0, 0.7, 1.0)
	puff.burst(toward, size)


# 自分の視点（三人称）：滑り込みの間は床の近くまで下げて、くぐる物の下を一緒にくぐる。抜けたあとも、頭の上に物がある間は上げない（物の中を通り抜けて見えるので）
# 実際に下げるのは、視点の高さを決めている features/office_facade.gd（低い天井の下で下げるのと、同じ所）
func _low_view(me: CharacterBody3D) -> void:
	var view: Node = game.hooks.feature("office_facade")
	if view == null:
		return
	view.sink = 0.0
	if me.arm == null or me.first_person or game.replaying:
		return
	var back: Vector3 = me.head.global_basis.z * float(me.arm.get_hit_length())
	var axis := clampf(LOW_VIEW - back.y, 0.25, LOW_VIEW)          # 見下ろしている分、視点は後ろの高い所にある。その分も下げる
	if back.y < 0.0:
		axis = minf(maxf(LOW_VIEW, 0.35 - back.y), me.head.position.y)          # 見上げている時は、床にもぐらない高さ
	var full: float = me.head.position.y + float(view.rise) - axis
	var lowered: float = float(view.rise) - float(me._view_rise)
	if (mode == "slide" or (lowered > full * 0.5 and _roofed(me, full))) and _clear_behind(me, back, axis):
		view.sink = maxf(full, 0.0)


# 下げた視点が、後ろに置いてある物の中へ入らないか（ふだんの高さの視点は、物の上を越えている）
func _clear_behind(me: Node3D, back: Vector3, axis: float) -> bool:
	var from := me.global_position + Vector3(0.0, 0.6, 0.0)
	var to := me.global_position + Vector3(back.x * 1.05, maxf(axis + back.y, 0.35), back.z * 1.05)
	return me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, SOLID, [me.get_rid()])).is_empty()


# 視点から体までの間の、低い所の真上に、物があるか。カメラは体より少し遅れて付いてくるので、いま居る所から、その少し後ろまで見る
func _roofed(me: Node3D, up: float) -> bool:
	var space := me.get_world_3d().direct_space_state
	var back: Vector3 = me.cam.global_position - me.global_position
	back.y = 0.0
	back += back.normalized() * 0.15
	for k in 6:
		var at := me.global_position + back * (float(k) / 5.0) + Vector3(0.0, LOW_VIEW, 0.0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3(0.0, up + 0.2, 0.0), SOLID, [me.get_rid()])).is_empty():
			return true
	return false


# 全員の姿勢を進める。走って跳ぶ・落ちる形は、体の速さから決める
func _process(delta: float) -> void:
	if game == null or delta <= 0.0:
		return
	_scrape()
	var doubles: Dictionary = game.replay_doubles
	if game.replaying:
		_play_film(delta, doubles)
	if _face != null and mode != "" and not game.replaying:
		var me := game.local_player() as Node3D
		if me != null:
			me.vis.rotation.y = lerp_angle(me.vis.rotation.y, float(_face), 1.0 - exp(-delta * 26.0))
	if not game.replaying:
		for who: Variant in _poses.keys():
			if who is int and int(who) < 0:
				_actor_tick(int(who), delta)
	for who: Variant in (game.players as Dictionary).keys():
		if game.replaying and not doubles.has(who):
			continue                              # 人形がいない見返しは、本人の体で再現している
		var row := _row(who, game.players[who] as Node3D)
		if row.is_empty():
			continue
		var pl := game.players[who] as Node3D
		var move: Vector3 = (pl.global_position - (row.last as Vector3)) / delta
		row.last = pl.global_position
		if move.length() < 40.0:
			var soft := 1.0 - exp(-delta / 0.05)
			row.vy = lerpf(row.vy, move.y, soft)
			row.hs = lerpf(row.hs, Vector2(move.x, move.z).length(), soft)
		var pose: SkeletonModifier3D = row.pose
		if row.mode != "":
			row.t += delta
			if row.mode != "hang":
				_step(pose, clampf(float(row.t) / maxf(float(row.len), 0.01), 0.0, 1.0), pl)
			if row.mode in TIMED and float(row.t) > float(row.len) + 0.5:
				row.mode = ""                 # 終わりの合図が届かなかった
				pose.stop()
			continue
		var pace := maxf(float(pl.vis.time_scale), 0.05)
		var free: bool = str(pl.vis.current) == "jump" and int(pl.held) == 0 and float(pl.down) <= 0.0
		var want := ""
		if free and float(row.vy) / pace < -FALL_FAST:
			want = "fall"
		elif free and float(row.hs) / pace > FAST and pose.mode != "fall":
			want = "leap"
		if want != pose.mode:
			if want == "":
				pose.stop()
			else:
				pose.start(want)
		if want == "leap":
			pose.u = clampf(0.5 - float(row.vy) / pace / 11.6, 0.0, 1.0)


# 雇った役者の、殺陣の姿勢を進める
func _actor_tick(who: int, delta: float) -> void:
	var body := body_of(who)
	var row := _row(who, body)
	if row.is_empty() or str(row.mode) == "":
		return
	row.t += delta
	_step(row.pose, clampf(float(row.t) / maxf(float(row.len), 0.01), 0.0, 1.0), body)
	if float(row.t) >= float(row.len) or bool(body.is_flat()):
		row.mode = ""
		row.pose.stop()


# 姿勢を at まで進める。こぶしが風を切る・背中が床に着く所を通ったら、音と土ぼこり（ゆっくり見返しても、体と合う）
func _step(pose: SkeletonModifier3D, at: float, body: Node3D) -> void:
	var was: float = pose.u
	pose.u = at
	var what: String = pose.mode
	if at <= was or body == null:
		return
	if what in ["punch", "upper"]:
		var swing := float(Pose.FIGHT[what][1]) - 0.1
		if was < swing and at >= swing:
			Sfx.play("whoosh", body.global_position + Vector3.UP)
	elif what == "blown" and was < Pose.BLOWN_LAND and at >= Pose.BLOWN_LAND:
		Sfx.play("thump", body.global_position)
		Sfx.play("land", body.global_position)
		_dust(body.global_position, 1.0, 5)
	elif what == "reel" and was < 0.3 and at >= 0.3:
		Sfx.play("step", body.global_position)


# ---- 見返し・試写会 ----

# 録画の、いまの時刻の姿勢を、再現している体に付ける
func _play_film(delta: float, doubles: Dictionary) -> void:
	if Net.is_host():
		var was := _film
		_film = _read_film()
		_film_t -= delta
		if _film_t <= 0.0 and Net.has_peers() and not (_film.is_empty() and was.is_empty()):
			_film_t = 0.05
			c_film.rpc(_film)
	else:
		for who: Variant in _film:
			var e: Array = _film[who]
			if float(e[5]) > 0.0:
				e[1] = clampf(float(e[1]) + delta / float(e[5]), 0.0, 1.0)       # 次が届くまでの間
	var hired := range(-1, -(game.actors as Array).size() - 1, -1).filter(func(who: int) -> bool: return _film.has(who) or _poses.has(who))
	for who: Variant in (game.players as Dictionary).keys() + doubles.keys() + hired:
		var stand_in := doubles.has(who)
		var body := (doubles[who] if stand_in else body_of(int(who))) as Node3D
		var row := _row("d%d" % int(who) if stand_in else who, body)
		if row.is_empty():
			continue
		row.last = body.global_position
		row.vy = 0.0
		row.hs = 0.0
		var pose: SkeletonModifier3D = row.pose
		var now: Array = _film.get(who, [])
		if now.is_empty():
			row.mode = ""
			row.erase("key")
			if pose.mode != "":
				pose.stop()
			continue
		var key := "%s%.2f" % [now[0], float(now[4])]
		if pose.mode != str(now[0]) or row.get("key", "") != key:
			pose.start(str(now[0]), now[2], float(now[3]))
			row.key = key
			pose.u = float(now[1])
		_step(pose, float(now[1]), body)


@rpc("authority", "call_remote", "unreliable")
func c_film(film: Dictionary) -> void:
	_film = film


# ホスト：録画のコマと合図から、いまの時刻の姿勢を決める
func _read_film() -> Dictionary:
	var out := {}
	var shot: Array = game._replay.get("frames", [])
	if shot.size() < 2:
		return out
	var t := float(game.replay_t)
	# 動き出しの合図
	for e: Array in game._replay["events"]:
		if float(e[0]) > t:
			break
		if str(e[1]) != "parkour":
			continue
		var a: Array = e[2]
		var what := str(a[1])
		var age := t - float(e[0])
		var secs := float(a[2])
		if what == "" or (what in TIMED and age > secs + (0.0 if Pose.FIGHT.has(what) else 0.1)):
			out.erase(int(a[0]))
			continue
		out[int(a[0])] = [what, clampf(age / secs, 0.0, 1.0) if secs > 0.0 else 0.0, a[3], float(a[4]), float(e[0]), secs]
	# 走って跳ぶ・落ちる形は、コマの間の速さから
	var i := clampi(int(game._replay_i), 0, shot.size() - 2)
	var span := maxf(float(shot[i + 1][0]) - float(shot[i][0]), 0.001)
	for who: Variant in shot[i][1]["pl"]:
		if out.has(who) or not (shot[i + 1][1]["pl"] as Dictionary).has(who):
			continue
		var a: Array = shot[i][1]["pl"][who]
		var b: Array = shot[i + 1][1]["pl"][who]
		if str(a[2]) != "jump" or (a.size() >= 6 and int(a[5]) != 0):
			continue
		var move: Vector3 = ((b[0] as Vector3) - (a[0] as Vector3)) / span
		if move.y < -FALL_FAST:
			out[who] = ["fall", 0.0, [], 1.0, 0.0, 0.0]
		elif Vector2(move.x, move.z).length() > FAST:
			out[who] = ["leap", clampf(0.5 - move.y / 11.6, 0.0, 1.0), [], 1.0, 0.0, 0.0]
	return out
