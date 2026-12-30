extends RefCounted
## 楽屋の車に入っている間の、体の乗りもの。player.gd は「車に乗っている間は、自分では歩かない」ので（vehicle_riding()）、
## その席を楽屋の車にする（やり方は nini_ride.gd と同じ）。場所と動きは star_bus.gd が時刻から決めるので、どの画面でも同じに見える
const Stars := preload("res://scripts/star_casts.gd")
var vehicle: Node3D              # 楽屋の車（vehicle_riding() が見る）
var bus: Node3D                  # その動かし役（star_bus.gd）
var _from := Vector3.ZERO        # 入る前に立っていた所（車から見た位置）
var _layer := 8
var _mask := 15


func begin(player: CharacterBody3D, place: Node3D, mover: Node3D) -> void:
	vehicle = place
	bus = mover
	_from = place.to_local(player.global_position)
	_from.y = 0.0
	_layer = player.collision_layer
	_mask = player.collision_mask
	player.collision_layer = 0
	player.collision_mask = 0
	player.velocity = Vector3.ZERO
	player.cancel_performance()
	player._net.clear()
	player._vehicle_ride = self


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
	if is_instance_valid(vehicle) and is_instance_valid(bus):
		player.global_position = vehicle.to_global(bus.FOOT)      # 途中でやめても、壁の中に残らない
		player.vis.rotation.y = vehicle.global_rotation.y
	vehicle = null
	plain(player.vis)
	player.collision_layer = _layer
	player.collision_mask = _mask
	player.velocity = Vector3.ZERO
	player._net.clear()
	player._vehicle_ride = null


func update(player: CharacterBody3D) -> void:
	if not is_instance_valid(vehicle) or not is_instance_valid(bus) or not bus.busy():
		finish(player)
		return
	var now: Array = bus.actor_at(bus.t, _from)
	player.global_position = vehicle.to_global(now[0])
	player.velocity = Vector3.ZERO
	player.vis.rotation.y = lerp_angle(player.vis.rotation.y, vehicle.global_rotation.y + float(now[2]), 0.35)
	player.vis.play(str(Stars.SHOWN_OFF.get(str(player.vis.tag), now[1])) if str(now[1]) == "hat" else str(now[1]), 0.12)
	fit(player.vis, bus, (now[0] as Vector3).z)


# 戸口を通る間の見た目（見返しの体にも使う）。z＝車から見た、奥と手前
static func fit(vis: Node3D, mover: Node3D, z: float) -> void:
	vis.visible = not mover.inside(mover.t)
	vis.scale = mover.squeeze_at(mover.t) if Stars.base_of(str(vis.tag)) == str(vis.tag) else Vector3.ONE
	_paddle(vis, z > 1.75)


static func plain(vis: Node3D) -> void:
	vis.visible = true
	vis.scale = Vector3.ONE
	_paddle(vis, true)


# 背中の札（特技「止まれ！」）は、戸口を通る間はしまう（壁を抜けて見えるので）
static func _paddle(vis: Node3D, on: bool) -> void:
	var rack: Node3D = vis.skel.get_node_or_null("TalentPaddle")
	if rack != null:
		rack.visible = on
