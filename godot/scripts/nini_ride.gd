extends RefCounted
## 二人羽織の、後ろの人の乗りもの（features/nininbaori.gd）。player.gd は「車に乗っている間は、自分では歩かない」ので、
## その席を、前の人の背中にする。どの画面でも、前の人の見えている体から場所を決める（2人がばらばらにならない）
const VehicleRide := preload("res://scripts/vehicle_ride.gd")
const BEHIND := 0.50             # 前の人から、後ろの人まで（m）
const LAG := 0.13                # 後ろの人の足が、前の人より遅れる秒
const TWIST := 1.35              # 前の人の向きから、腕を回せる角度（ラジアン）

var vehicle: Node3D              # 前の人の体（vehicle_riding() が見る）
var feature: Node
var far := 1.0                   # どてらの大きさ（体の太い人は、後ろへ離れる）
var _layer := 8
var _mask := 15
var _yaw := INF
var _lag := Vector3.ZERO         # 遅れて付いて行く分（m）
var _vel := Vector3.ZERO
var _last := Vector3.INF
var _past: Array = []            # [[時刻, 前の人の動き], ...]
var _clock := 0.0


func begin(player: CharacterBody3D, front: Node3D) -> void:
	vehicle = front
	_layer = player.collision_layer
	_mask = player.collision_mask
	player.collision_layer = 0
	player.collision_mask = 0
	player.velocity = Vector3.ZERO
	player.cancel_performance()
	player._net.clear()
	_last = front.global_position


# leave_vehicle()（production_flow.gd が、移動していない間は毎コマ呼ぶ）では出ない。出るのは finish()
func leave(_player: CharacterBody3D) -> void:
	pass


# 本物の車に乗る時は、席をゆずる
func enter(player: CharacterBody3D, truck: Node3D, index: int) -> void:
	finish(player)
	player.board_vehicle(truck, index)


func finish(player: CharacterBody3D) -> void:
	if vehicle == null:
		return
	vehicle = null
	player.collision_layer = _layer
	player.collision_mask = _mask
	player.velocity = Vector3.ZERO
	player._net.clear()
	player._vehicle_ride = null


func seat() -> Vector3:
	return vehicle.global_position - Vector3(sin(_yaw), 0.0, cos(_yaw)) * BEHIND * far


func update(player: CharacterBody3D) -> void:
	if not is_instance_valid(vehicle):
		finish(player)
		return
	var delta := player.get_physics_process_delta_time()
	_clock += delta
	var vis: Node3D = vehicle.vis
	if _yaw == INF:
		_yaw = vis.global_rotation.y
	var before := _yaw
	_yaw = lerp_angle(_yaw, vis.global_rotation.y, 1.0 - exp(-9.0 * delta))
	if player.is_local and not player.game.replaying:
		# 前の人が向きを変えると、後ろの人も、腕ごと回される
		player.aim_yaw += wrapf(_yaw - before, -PI, PI)
		player.aim_yaw = _yaw + PI + clampf(wrapf(player.aim_yaw - _yaw - PI, -PI, PI), -TWIST, TWIST)
	# 走り出しは置いて行かれ、止まると押す（ばね）
	var step := vehicle.global_position - _last
	_last = vehicle.global_position
	if step.length() > 1.5:
		step = Vector3.ZERO
	step.y = 0.0
	_lag -= step * 0.55
	_vel += (-_lag * 90.0 - _vel * 11.0) * delta
	_lag = (_lag + _vel * delta).limit_length(0.22)
	player.global_position = seat() + _lag
	player.velocity = Vector3.ZERO
	player.vis.rotation.y = _yaw
	_past.append([_clock, str(vis.current)])
	while _past.size() > 1 and float(_past[1][0]) <= _clock - LAG:
		_past.pop_front()
	var clip: String = (_past[0][1] as String).trim_prefix("carry_").trim_prefix("onehand_")
	player.vis.play(clip if player.vis.has(clip) else "idle", 0.12)
	if not player.is_local:
		return
	_own(player, delta)


func lag() -> Vector3:
	return _lag


# 自分の画面：見回す・つかむ・送る（player.gd の _physics_process のうち、足いがいの分）
func _own(player: CharacterBody3D, delta: float) -> void:
	var game: Node = player.game
	if game.replaying and not game.audience:
		return
	if not player.first_person:
		player.set_first_person(true)
	player.head.rotation = Vector3(player.aim_pitch, player.aim_yaw, 0.0)
	player._place_view()
	game.update_hold_collision(player)
	var held: Node = game.props.get(player.held)
	if held != null and not game.ui_blocking() and not held.axis_lock_angular_z:
		if Input.is_action_pressed("rot_left"):
			player.spin_hold(Vector3.FORWARD, delta * 1.6)
		if Input.is_action_pressed("rot_right"):
			player.spin_hold(Vector3.FORWARD, -delta * 1.6)
	player._find_target()
	player._send_t -= delta
	if player._send_t <= 0.0 and Net.has_peers():
		player._send_t = 0.05
		game.send_player_state(player.global_position, player.vis.rotation.y, player.aim_yaw, player.aim_pitch, player.hold_dist, player.hold_yaw, player.hold_pitch, player.vis.current + "|" + player.vis.face)
		if player.held != 0:
			game.send_hold_controls(player.hold_dist, player.hold_yaw, player.hold_pitch, player.hold_offset, player.hold_roll, player.hold_revision)
