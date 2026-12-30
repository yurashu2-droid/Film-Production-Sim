extends SkeletonModifier3D
## ロボットのハリウッドの姿（M02H・三輪のロングチョッパー）の、動きのデータに無い動き。
## 長いフォークは、短い管を継ぎ足して伸ばしただけなので、前に物があると、するすると縮む。
##   ・前輪の先に壁・物・人があれば、当たる手前まで縮む（前輪は床の上を後ろへ寄る）。空くと、びよんと伸びて、行きすぎて戻る
##   ・向きを変えると、前輪が少し遅れてそちらを向く
##   ・肩の装甲は、腕の動きに半分だけついて行く（物を持つ時の腕は hold_arms.gd が後から直すので、ここで合わせる）
##   ・巻いたテープがゆるむと（star_wrap.gd の段）、装甲板のねじが外れてぶら下がり、フォークが縮み、首が沈む。元の丸い体へ戻ろうとしている
## 骨：FORK.1（上の管。首を軸に回る）→ FORK.2（下の管。すべる）→ WHEEL.F。寸法は output/chara/newM02h/dimsM02h.py と同じ
const NECK := Vector2(1.10, 0.94)      # 首から前輪の車軸まで（前へ, 下へ。素材の大きさ）
const REST := 1.76                     # 前輪の車軸（体のまん中から前へ）
const WHEEL := 0.50
const MOST := 0.80                     # いちばん縮んだ時に、前輪が下がる長さ
const SPRING := 160.0
const DAMP := 10.0

var vis: Node3D
var _want := 0.0
var _x := 0.0
var _v := 0.0
var _turn := 0.0
var _yaw := 0.0
var _probe: ShapeCast3D
var _fork: PackedInt32Array
var _arms: Array = []                  # [上腕の骨, 装甲の骨, 腕を下ろした時の向き, ゆるむ所]
var _wrap: Node
var _motor: AudioStreamPlayer3D
var _thud := false


static func attach(body: Node3D) -> void:
	if body.skel.find_bone("FORK.1") < 0:
		return
	var made: SkeletonModifier3D = load("res://scripts/chopper_rig.gd").new()
	made.name = "ChopperRig"
	made.vis = body
	body.skel.add_child(made)


func _ready() -> void:
	var skel := get_skeleton()
	_fork = [skel.find_bone("FORK.1"), skel.find_bone("FORK.2")]
	for side: String in ["L", "R"]:
		_arms.append([skel.find_bone("UPPER_ARM." + side), skel.find_bone("PAD." + side), Quaternion(Vector3.BACK, deg_to_rad(-38.0 if side == "L" else 38.0)), "arm_" + side.to_lower()])
	_yaw = vis.global_rotation.y
	var up: Node = vis.get_parent()
	if not up is CollisionObject3D:
		return                            # 楽屋・タンス・見返しの人形などは、前を見ない
	_probe = ShapeCast3D.new()
	var pole := CapsuleShape3D.new()           # 床の段差には反応せず、前輪の上の端（62cm）の物までは見る。持って浮かせた物の下にも、もぐり込まない
	pole.radius = 0.16
	pole.height = 0.46
	_probe.shape = pole
	_probe.collision_mask = 1 | 2 | 4 | 8
	_probe.add_exception(up)
	_probe.position = Vector3(0, 0.43, 0)
	_probe.target_position = Vector3(0, 0, (REST + WHEEL) * 0.62 - 0.12)
	_probe.max_results = 1
	vis.add_child(_probe)


func _exit_tree() -> void:
	if is_instance_valid(_probe):
		_probe.queue_free()
	if is_instance_valid(_motor):
		_motor.queue_free()


# エンジンをふかす動き（rev）の音：走る時と同じモーターの音を、動きに合わせて高く・大きくする。前輪が落ちた所で「どすん」
func _rev_sound() -> void:
	var on: bool = vis.current == "rev" and vis.anim != null and vis.anim.is_playing()
	if not on:
		_thud = false
		if _motor != null and _motor.playing:
			_motor.stop()
		return
	var sound: Node = get_node_or_null("/root/Sfx")
	if sound == null or sound.muted or not sound.has_sound("robot_motor"):
		return
	if _motor == null:
		_motor = AudioStreamPlayer3D.new()
		_motor.stream = sound.get_stream("robot_motor")
		_motor.bus = "SFX"
		_motor.unit_size = 8.0
		_motor.max_distance = 40.0
		_motor.position = Vector3(0, 0.6, 0)
		vis.add_child(_motor)
	var t: float = vis.anim.current_animation_position / maxf(vis.anim.current_animation_length, 0.01)
	var gas := 0.0
	for blip: Array in [[0.06, 0.10, 0.20, 0.8], [0.24, 0.28, 0.40, 1.0], [0.42, 0.52, 0.70, 1.1]]:
		gas = maxf(gas, float(blip[3]) * smoothstep(blip[0], blip[1], t) * (1.0 - smoothstep(blip[1], blip[2], t)))
	_motor.pitch_scale = lerpf(0.55, 1.75, clampf(gas, 0.0, 1.1))
	_motor.volume_db = lerpf(-34.0, -15.0, clampf(gas * 1.6, 0.0, 1.0))
	if not _motor.playing:
		_motor.play()
	if t > 0.725 and not _thud:
		_thud = true
		if sound.has_sound("robot_land"):
			sound.play("robot_land", vis.global_position, -4.0)


func _physics_process(_delta: float) -> void:
	_want = 0.0
	if _probe == null or not vis.is_visible_in_tree():
		return
	_rev_sound()
	var up: Node = vis.get_parent()
	if up.has_method("vehicle_riding") and up.vehicle_riding() or vis.has_meta("nini"):
		_want = 1.0
		return
	if _probe.is_colliding():
		var room: float = _probe.get_closest_collision_safe_fraction() * _probe.target_position.z + 0.12
		_want = clampf((REST + WHEEL - room / 0.62) / MOST, 0.0, 1.0)


func _process_modification_with_delta(delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or vis == null:
		return
	var step := minf(delta, 0.033)
	var goal := maxf(_want, 0.34 * _loose("leg_r") + 0.42 * _loose("leg_l"))
	_v += ((goal - _x) * SPRING * (2.2 if goal > _x else 1.0) - _v * DAMP * (2.0 if goal > _x else 1.0)) * step      # 縮むのは早く、伸びるのは、びよん
	_x = clampf(_x + _v * step, -0.12, 1.05)
	var yaw := vis.global_rotation.y
	var rate := clampf(angle_difference(_yaw, yaw) / maxf(delta, 0.001), -6.0, 6.0)
	_yaw = yaw
	_turn = lerpf(_turn, clampf(rate * 0.16, -0.48, 0.48), 1.0 - exp(-step * 9.0))
	var back := MOST * _x
	var tilt := atan2(NECK.x, NECK.y) - atan2(NECK.x - back, NECK.y)
	var slide := NECK.length() - Vector2(NECK.x - back, NECK.y).length()
	var ahead := Vector3(0, -NECK.y, NECK.x).normalized()                 # 首から前輪へ（骨組みの向き。+Z が前）
	var rest := skel.get_bone_global_rest(_fork[0]).basis.orthonormalized().get_rotation_quaternion()
	var spin := Quaternion(Vector3.RIGHT, tilt) * Quaternion(-ahead, _turn)
	skel.set_bone_pose_rotation(_fork[0], skel.get_bone_pose_rotation(_fork[0]) * (rest.inverse() * spin * rest))
	skel.set_bone_pose_position(_fork[1], skel.get_bone_pose_position(_fork[1]) - rest.inverse() * (ahead * slide))
	var hips := skel.get_bone_global_rest(skel.find_bone("BODY")).basis.orthonormalized().get_rotation_quaternion()
	for row: Array in _arms:
		var arm: int = row[0]
		var pad: int = row[1]
		var home := skel.get_bone_global_rest(arm).basis.orthonormalized().get_rotation_quaternion()
		var parent := skel.get_bone_global_pose(skel.get_bone_parent(arm)).basis.orthonormalized().get_rotation_quaternion() * hips.inverse()
		var now := parent.inverse() * skel.get_bone_global_pose(arm).basis.orthonormalized().get_rotation_quaternion() * home.inverse()
		var rel := (row[2] as Quaternion).inverse() * now
		var mine := skel.get_bone_global_rest(pad).basis.orthonormalized().get_rotation_quaternion()
		var slip := _loose(row[3])
		var turned := mine.inverse() * Quaternion.IDENTITY.slerp(rel, 0.45) * Quaternion(Vector3.BACK, (-0.62 if row[3] == "arm_l" else 0.62) * slip) * mine
		skel.set_bone_pose_rotation(pad, skel.get_bone_rest(pad).basis.get_rotation_quaternion() * turned)
		skel.set_bone_pose_position(pad, skel.get_bone_rest(pad).origin + hips.inverse() * Vector3(0.05 * (1.0 if row[3] == "arm_l" else -1.0), -0.07, 0.02) * slip)
	_loosen(skel)


# テープのゆるみ：所 → 0〜1（ばねで行きすぎる）
func _loose(part: String) -> float:
	if _wrap == null or not is_instance_valid(_wrap):
		_wrap = vis.skel.get_node_or_null("StarWrap")
		if _wrap == null:
			return 0.0
	return clampf(_wrap.loose(part), -0.3, 1.5)


func _loosen(skel: Skeleton3D) -> void:
	for side: float in [1.0, -1.0]:
		var end := "L" if side > 0.0 else "R"
		var arm := _loose("arm_" + end.to_lower())
		var belly := _loose("belly")
		_swing(skel, "PANEL.C" + end, Quaternion(Vector3.RIGHT, -0.16 * arm - 0.26 * belly) * Quaternion(Vector3.BACK, side * (0.14 * arm + 0.10 * belly)))
		_swing(skel, "PANEL.B" + end, Quaternion(Vector3.BACK, side * 0.62 * belly))
	var down := _loose("head")
	if absf(down) > 0.001:
		var head := skel.find_bone("HEAD")
		skel.set_bone_pose_position(head, skel.get_bone_pose_position(head) + Vector3(0, -0.13, 0.02) * down)
		_swing(skel, "HEAD", Quaternion(Vector3.BACK, 0.12 * down))


# 骨を、いまの姿勢から、体の向き（+Z が正面）で回す
func _swing(skel: Skeleton3D, bone_name: String, q: Quaternion) -> void:
	var bone := skel.find_bone(bone_name)
	var rest := skel.get_bone_global_rest(bone).basis.orthonormalized().get_rotation_quaternion()
	skel.set_bone_pose_rotation(bone, skel.get_bone_pose_rotation(bone) * (rest.inverse() * q * rest))
