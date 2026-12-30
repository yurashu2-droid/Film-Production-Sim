extends RefCounted
## 2人で入る恐竜の着ぐるみの、動きの決まり（features/nininbaori.gd が、着ぐるみの2種類目として呼ぶ。見た目は kyo_look.gd）。
##   ・どてらと違い、2人とも自分の足で歩く。間は、ゴムのような布でつながっている：離れると引っぱり合い、近づくと押し合う
##   ・片方だけが歩くと、もう片方を引きずるので遅い。声をかけて足を合わせると、ふだんの速さで走れる
##   ・伸びすぎると、ばちんと戻る：後ろの人が飛んで来て、前の人のおしりに当たる。それでも離れたら、後ろの人がすっぽ抜ける
##   ・後ろの人の左クリック：しっぽを振る。届いた物と人を、なぎ払う
const Look := preload("res://scripts/kyo_look.gd")
const Prop := preload("res://scripts/prop.gd")

const REST := 0.92               # これより離れると、布が張る（m）
const CLOSE := 0.64              # これより近いと、押し合う
const SNAP := 1.54               # ここまで伸びて、
const SNAP_SEC := 0.12           # これだけ続くと、ばちんと戻る
const SNAP_WAIT := 1.25
const LOST := 2.9                # ここまで離れたら、すっぽ抜ける
const TURN_FRONT := 1.15         # 前の人が、胴の向きから体をひねれる角度
const EYE := 1.02                # 後ろの人の目の高さ（かがんでいる）
const TAIL_WAIT := 0.85
const TAIL_FROM := 0.55          # しっぽが届く所（後ろの人の足もとから。m）
const TAIL_TO := 2.15
const TAIL_ARC := 1.25           # 振り抜く幅（まん中から左右へ。ラジアン）
const TAIL_SPEED := 5.2          # 当たった物が飛ぶ速さ（m/秒）
const TAIL_FORCE := 95.0         # 重い物は、ここまでの力（N・秒）
const ROAR_WAIT := 1.5
const ROAR_NEAR := 5.0           # この近さで、前にいる人は、びっくりする

var feature: Node
var _cool: Dictionary = {}       # 物のID → しっぽを、次に振れるまでの秒
var _hoarse: Dictionary = {}     # 物のID → 次に「がおー」できるまでの秒
var _long: Dictionary = {}       # 物のID → 伸びきっている秒
var _wait: Dictionary = {}       # 物のID → 次に、ばちんとなるまでの秒
var _hip: Dictionary = {}        # 物のID → 後ろの人の腰の向き
var _swings: Array = []          # 振っている途中のしっぽ [物のID, 残り秒, 向き]
var _next_side := 1.0


func _init(owner: Node) -> void:
	feature = owner


# 全員の画面・物理のコマごと。人が動いたあとで呼ぶ
func tick(delta: float) -> void:
	var game: Node = feature.game
	for pid: int in feature.pairs:
		if feature.kind_of(pid) != "kyoryu" or int(feature.pairs[pid][1]) == 0:
			_long.erase(pid)
			_hip.erase(pid)
			continue
		var front: Node3D = feature.body_of(int(feature.pairs[pid][0]))
		var back: Node3D = feature.body_of(int(feature.pairs[pid][1]))
		if front == null or back == null or bool(game.replaying):
			continue
		var gap: Vector3 = front.global_position - back.global_position
		gap.y = 0.0
		var far := gap.length()
		var way := gap / far if far > 0.05 else (front.vis as Node3D).global_basis.z
		_face(front, way)
		_hips(pid, back, way, delta)
		_pull(front, -way, far, back, delta)
		_pull(back, way, far, front, delta)
		if Net.is_host() and not feature._playback:
			_watch(pid, far, delta)
	if Net.is_host():
		for row: Dictionary in [_cool, _hoarse, _wait]:
			for pid: int in row:
				row[pid] = maxf(float(row[pid]) - delta, 0.0)
		for i in range(_swings.size() - 1, -1, -1):
			_swings[i][1] = float(_swings[i][1]) - delta
			if float(_swings[i][1]) <= 0.0:
				var row: Array = _swings[i]
				_swings.remove_at(i)
				_hit(int(row[0]), float(row[2]))


# 胴がつながっているので、体は胴の向きから大きくはひねれない（後ろへ歩くと、後ずさりになる）
static func _face(body: Node3D, way: Vector3) -> void:
	if body.get("peer_id") == null:
		return
	var vis: Node3D = body.vis
	var spine := atan2(way.x, way.z)
	vis.rotation.y = spine + clampf(wrapf(vis.rotation.y - spine, -PI, PI), -TURN_FRONT, TURN_FRONT)


# 後ろの人の腰は、いつも前の人の方を向く（布の中で振り返っても、回るのは顔だけ。しっぽは、見ている方へ振れる）
func _hips(pid: int, back: Node3D, way: Vector3, delta: float) -> void:
	var yaw: float = lerp_angle(float(_hip.get(pid, atan2(way.x, way.z))), atan2(way.x, way.z), 1.0 - exp(-11.0 * delta))
	_hip[pid] = yaw
	(back.vis as Node3D).rotation.y = yaw


# 自分の体だけを引っぱる（相手の体は、相手の画面が引っぱる）。相手が役者なら、役者は引っぱられないので、その分も自分が動く
static func strain(far: float) -> float:
	if far > REST:
		var x := minf(far - REST, 1.4)
		return 30.0 * x + 32.0 * x * x
	return -46.0 * (CLOSE - far) if far < CLOSE else 0.0


func _pull(me: Node3D, way: Vector3, far: float, mate: Node3D, delta: float) -> void:
	if me.get("is_local") != true or me.vehicle_riding():
		return
	me.velocity += way * strain(far) * (1.0 if mate.get("peer_id") != null else 2.0) * delta


func _watch(pid: int, far: float, delta: float) -> void:
	var who := int(feature.pairs[pid][0])
	if far > LOST:
		_long.erase(pid)
		feature.host_leave(pid)
		return
	_long[pid] = float(_long.get(pid, 0.0)) + delta if far > SNAP else 0.0
	if float(_long[pid]) > SNAP_SEC and float(_wait.get(pid, 0.0)) <= 0.0:
		_wait[pid] = SNAP_WAIT
		_long[pid] = 0.0
		feature.game.host_ev("nini_do", ["snap", who, false])
		var body: Node3D = feature.body_of(who)
		feature.game.host_ev("sfx", ["thump", body.global_position + Vector3(0, 0.7, 0)])


# ばちんと戻る（全員の画面）：後ろの人が前へ飛ぶ。前の人は、いちど引かれて、よろける
func snap(pid: int) -> void:
	var front: Node3D = feature.body_of(int(feature.pairs[pid][0]))
	var back: Node3D = feature.body_of(int(feature.pairs[pid][1])) if int(feature.pairs[pid][1]) != 0 else null
	if front == null or back == null:
		return
	var way: Vector3 = front.global_position - back.global_position
	way.y = 0.0
	way = way.normalized()
	if back.get("is_local") == true:
		back.velocity += way * 9.0 + Vector3(0, 2.4, 0)
	if front.get("is_local") == true:
		front.velocity -= way * 3.0


# ---- しっぽ ----

func host_swing(pid: int) -> bool:
	if float(_cool.get(pid, 0.0)) > 0.0:
		return false
	_cool[pid] = TAIL_WAIT
	_next_side = -_next_side
	_swings.append([pid, Look.WIND + Look.SWEEP * 0.55, _next_side])
	feature.game.host_ev("nini_do", ["tail", int(feature.pairs[pid][0]), _next_side > 0.0])
	return true


# 振り抜いた瞬間：後ろの半円にある物と人を、振った向きへ飛ばす
func _hit(pid: int, side: float) -> void:
	if not feature.pairs.has(pid) or int(feature.pairs[pid][1]) == 0:
		return
	var game: Node = feature.game
	var front: Node3D = feature.body_of(int(feature.pairs[pid][0]))
	var back: Node3D = game.players.get(int(feature.pairs[pid][1]))
	if front == null or back == null:
		return
	var yaw: float = (back.vis as Node3D).global_rotation.y
	var tail := yaw + PI + Look.tail_turn(Basis.from_euler(Vector3(back.aim_pitch, back.aim_yaw, 0.0)), yaw)
	var from: Vector3 = back.global_position
	var round_ := CylinderShape3D.new()
	round_.radius = TAIL_TO
	round_.height = 0.80
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = round_
	q.transform = Transform3D(Basis.IDENTITY, from + Vector3(0, 0.62, 0))
	q.collision_mask = Prop.L_PROP | Prop.L_CHAR
	q.exclude = [(front as CollisionObject3D).get_rid(), (back as CollisionObject3D).get_rid()]
	var people: Array = []
	var seen := {}
	var touched := Vector3.INF
	for hit: Dictionary in back.get_world_3d().direct_space_state.intersect_shape(q, 32):
		var body: Node3D = hit["collider"]
		if seen.has(body):
			continue
		seen[body] = true
		var middle: Vector3 = body.center_global() if body.has_method("center_global") else body.global_position + Vector3(0, 0.6, 0)
		var to := middle - from
		to.y = 0.0
		if to.length() < TAIL_FROM or absf(wrapf(atan2(to.x, to.z) - tail, -PI, PI)) > TAIL_ARC:
			continue
		# 振った向き（円にそった向き）へ、少し外と上へ
		var out := to.normalized()
		var dir := (Vector3(out.z, 0, -out.x) * side * 0.85 + out * 0.45 + Vector3(0, 0.30, 0)).normalized()
		if body is CharacterBody3D:
			if body.has_method("knock"):
				var id: int = int(body.peer_id) if body.get("peer_id") != null else -(int((game.actors as Array).find(body)) + 1)
				if id != 0:
					people.append([id, dir * 4.6 + Vector3(0, 1.4, 0)])
					touched = middle
			continue
		if not (body is RigidBody3D) or not ("pid" in body) or body.absent:
			continue
		if body.fixed or body.immovable:
			touched = middle
			continue
		if body.holder != 0:
			game.host_release(body)
		if body.rider_of != 0:
			game.host_unload(body)
		var rb := body as RigidBody3D
		rb.sleeping = false
		rb.apply_impulse(dir * minf(TAIL_SPEED * rb.mass, TAIL_FORCE), middle + Vector3(0, minf(float(rb.half.y) * 0.5, 0.35), 0) - rb.global_position)
		touched = middle
	if touched != Vector3.INF:
		game.host_ev("kyo_hit", [int(feature.pairs[pid][0]), people, touched])
		game.host_ev("sfx", ["thump", touched])


func hit_seen(people: Array) -> void:
	for row: Array in people:
		var body: Node = feature.body_of(int(row[0]))
		if body != null and not bool(feature.game.replaying):
			body.knock(row[1])


# ---- がおー ----

func host_roar(pid: int) -> bool:
	if float(_hoarse.get(pid, 0.0)) > 0.0:
		return false
	_hoarse[pid] = ROAR_WAIT
	feature.game.host_ev("nini_do", ["roar", int(feature.pairs[pid][0]), false])
	return true


# 前にいる人は、びっくりする（顔だけ。全員の画面）
func scare(front_id: int) -> void:
	var game: Node = feature.game
	var front: Node3D = feature.shown(front_id)
	if front == null:
		return
	var ahead: Vector3 = (front.vis as Node3D).global_basis.z
	var bodies: Array = (game.players as Dictionary).values() + game.actors
	for body: Node3D in bodies:
		var to := body.global_position - front.global_position
		if to.length() < 0.9 or to.length() > ROAR_NEAR or to.normalized().dot(ahead) < 0.35 or not is_instance_valid(body.vis):
			continue
		body.vis.set_face("shock")
		if body.get("_face_t") != null:
			body._face_t = 1.8
