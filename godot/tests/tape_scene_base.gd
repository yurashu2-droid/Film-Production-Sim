extends "res://tests/parody_base.gd"
# ほかの台本でも、貼ったカメラ（features/tape_cam.gd）で場面が撮れる事を確かめる土台（parody_base.gd の流れに、3台のカメラと、貼る手を足した物）。
# 決まり：貼った物・人は、写っている事にする／写っていない役者は、ほかのカメラで写して切り替えればつながる／
#   貼っていないカメラでは、今までどおり全員が要る（一部しか写っていない絵では、撮れない）
var tape: Node
var crowd: Node
var cams: Array


func ready_cams() -> void:
	tape = game.hooks.feature("tape_cam")
	crowd = game.hooks.feature("onlookers")
	cams = game.camera_switcher.cameras


# ふつうに置いたカメラを、向ける
func aim_cam(cam: RigidBody3D, at: Vector3, look: Vector3, fov: float = 60.0) -> void:
	if tape.is_taped(cam):
		tape.host_peel(int(cam.pid))
		await frames(3)
	place(cam, at, atan2(at.x - look.x, at.z - look.z))          # 首は、左右に決まった角度までしか回らないので、台ごと向ける
	await frames(12)
	var d: Vector3 = cam.global_basis.inverse() * (look - (cam.global_position + Vector3(0, cam.HEAD_Y, 0)))
	cam.cam_yaw = atan2(-d.x, -d.z)
	cam.cam_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	cam.fov = fov


# カメラを持って、from から to を見て貼る（ホストの受け口を通す）。貼ったら、写らない所へ下がる
func stick(cam: RigidBody3D, from: Vector3, to: Vector3) -> bool:
	var was := me.global_position
	me.global_position = Vector3(from.x, maxf(from.y - 1.5, 0.05), from.z)
	await frames(2)
	if cam.holder == 0:
		place(cam, from)
		game.h_grab(cam.pid)
	tape.h_tape(from, (to - from).normalized(), Vector3.FORWARD)
	await frames(2)
	me.global_position = was
	await frames(2)
	return tape.is_taped(cam)


# 役者の前（front）か後ろから、貼る
func stick_on(cam: RigidBody3D, a: Node3D, front: bool, away: float = 1.5) -> bool:
	var ahead: Vector3 = a.vis.global_basis.z.normalized()
	return await stick(cam, a.chest_pos() + ahead * (away if front else -away), a.chest_pos())


# 貼ったカメラをのぞいて、向きを直す（F のぞいて向きを直す、と同じ所を動かす）
func turn(cam: RigidBody3D, look: Vector3, fov: float = 60.0) -> void:
	var d: Vector3 = cam.global_basis.orthonormalized().inverse() * (look - cam.view_cam.global_position)
	cam.cam_yaw = atan2(-d.x, -d.z)
	cam.cam_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	cam.fov = fov
	await frames(4)


func use(cam: RigidBody3D) -> void:
	game.select_program_camera(cam.pid)


func arrived() -> void:
	for i in 500:
		if beats._all("beat_arrived"):
			return
		await physics_frame


func again() -> void:
	game.h_beat(2)
	await frames(25)


# 調べる時だけ：いまの画の中身（TAPE_DUMP=1）
func dump(tag: String) -> void:
	if OS.get_environment("TAPE_DUMP") == "":
		return
	var f: Dictionary = game.judge.frame
	var acts: Array = []
	for d: Dictionary in f.get("actors", []):
		acts.append("%s%s%s%s h=%.2f %s" % ["in " if d["in"] else "- ", "seen " if d["seen"] else "- ", "size " if d["size"] else "- ", "lit" if d["lit"] else "-", float(d["h"]), str(d["ride"])])
	print("DUMP ", tag, " t=%.1f " % game.judge.t, acts, " taped ", f.get("taped"), " role ", f.get("ride_role"), " walk ", game.actors.map(func(a: Node) -> bool: return a.beat_walking()),
		" cam ", (game.program_camera().view_cam.global_position - C).snapped(Vector3.ONE * 0.1), " dir ", game.program_camera().shoot_dir().snapped(Vector3.ONE * 0.1),
		" crew ", flow.notes.crew_in_frame(), " ", game.judge.problems(f), " cut ", game.judge._cut, " track %.2f" % beats._track_m,
		" scene ", beats.scene, " arr ", beats._all("beat_arrived"), " st ", beats._stuck(), " acc ", beats._acc, " on ", tape.taped)


func until_lit(i: int, count: int) -> bool:
	for k in count:
		if beats.lit[i]:
			return true
		await physics_frame
	return bool(beats.lit[i])
