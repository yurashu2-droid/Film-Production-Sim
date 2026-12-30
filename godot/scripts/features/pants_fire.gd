extends Node
## お尻に火（docs/production/scene-more.md）。炎に当たった役者のお尻が燃え続け、転がると消える。
##   ・場面のつづきに "ablaze" と書いてあると、その場面の役者に付く（features/scene_more.gd）。カットか、次の場面で消える
##   ・体から少し遅れて付いて行き、走ると後ろへ煙を引く
##   ・見返しと試写会にも載る（合図は、いま燃えている人の一覧を丸ごと送る。[[プレイヤーの番号 か 0, 役者の番号], ...]）
const VfxFire := preload("res://vfx/vfx_fire.gd")
const VfxSmoke := preload("res://vfx/vfx_smoke.gd")
const SIZE := 0.66
const GLOW := 0.4
const HIPS := 0.36            # お尻の高さ（しゃがむ・滑ると、胴の骨と一緒に下がる）
const OUT := 0.06             # 服の表面から、これだけ外
const LAG := 26.0             # 大きいほど、体にぴったり付く
const TRAIL := 0.02          # 速さに応じて、後ろへ流れる分（秒）

var game: Node
var burning: Array = []
var _fx := {}                 # [番号, 番号] → {fx, at, was}
var _scene := -1              # 火が付いた場面（ホスト）
var _depth := {}              # キャラ → 背中までの奥行き


# ---- ホスト ----

func host_set(list: Array) -> void:
	if Net.is_host() and str(list) != str(burning):
		_scene = int(game.beats.scene) if game.get("beats") != null else -1
		game.host_ev("pants_fire", [list])


# カットがかかったら・次の場面へ移ったら、消す
func _physics_process(_delta: float) -> void:
	if burning.is_empty() or not Net.is_host() or game.replaying:
		return
	if game.state != game.S.TAKE or game.take_held() or int(game.beats.scene) != _scene:
		host_set([])


func hook_take_start() -> void:
	host_set([])


func hook_take_cut() -> void:
	host_set([])


# カットの間に消えた分は、記録に残らない。回し直した時の様子を、足しておく
func hook_take_resume() -> void:
	game._rec_events.append([float(game.take_t), "pants_fire", [burning.duplicate(true)]])


func hook_playback(_on: bool) -> void:
	host_set([])


func hook_return_office() -> void:
	host_set([])


# ---- 全員の画面 ----

func hook_events() -> Array:
	return ["pants_fire"]


func hook_rec_events() -> Array:
	return ["pants_fire"]


func hook_sync(who: int) -> void:
	if Net.is_host() and who != Net.my_id() and not burning.is_empty():
		game.ev.rpc_id(who, "pants_fire", [burning])


func hook_event(_n: String, a: Array) -> void:
	burning = (a[0] as Array).duplicate(true)
	for key: Array in _fx.keys():
		if key in burning:
			continue
		var row: Dictionary = _fx[key]
		_fx.erase(key)
		if is_instance_valid(row.fx):
			row.fx.extinguish()
			VfxSmoke.spawn(self, row.at, 0.5, 0.4, true, Color(2.6, 2.7, 2.8))          # 湯気
			Sfx.play("whoosh_soft", row.at, -4.0)
	for key: Array in burning:
		if _fx.has(key):
			continue
		var vis := _body(key)
		if vis == null:
			continue
		var at := _seat(vis)
		var fx := VfxFire.spawn(self, at, SIZE, -1.0)
		fx.glow = GLOW
		_fx[key] = {"fx": fx, "at": at, "was": at}
		Sfx.play("whoosh_soft", at)
		Sfx.play("fuse", at, -6.0)


# その人の体。見返しの間は、人形（premiere.gd）
func _body(key: Array) -> Node3D:
	var who: Node3D = null
	if int(key[0]) != 0:
		var doubles: Dictionary = game.replay_doubles
		who = doubles[int(key[0])] if game.replaying and doubles.has(int(key[0])) else game.players.get(int(key[0]))
	elif int(key[1]) < (game.actors as Array).size():
		who = game.actors[int(key[1])]
	if who == null or not is_instance_valid(who) or who.get("vis") == null:
		return null
	return who.vis


# お尻の表面（胴の骨と一緒に動く）
func _seat(vis: Node3D) -> Vector3:
	var turn := vis.global_basis.orthonormalized()
	var skel: Skeleton3D = vis.get("skel")
	var bone := skel.find_bone("BODY") if skel != null else -1
	if bone < 0:
		return vis.global_position + Vector3(0, HIPS, 0) - turn.z * 0.4
	var rest: Transform3D = skel.get_bone_global_rest(bone)
	var unit := 1.0 / maxf(skel.global_basis.get_scale().y, 0.0001)
	var spot := Vector3(0, HIPS * unit, -_back(vis) * unit)          # 立っている時の、お尻の場所（骨格の中）
	return skel.global_transform * (skel.get_bone_global_pose(bone) * (rest.affine_inverse() * spot))


# お尻の高さで、体と服が後ろへ出ている分（m。ドレスとつなぎでは倍ちがう）。キャラの種類ごとに1回だけ測る
func _back(vis: Node3D) -> float:
	var tag := str(vis.get("tag"))
	if _depth.has(tag):
		return _depth[tag]
	var skel: Skeleton3D = vis.skel
	var unit := 1.0 / maxf(skel.global_basis.get_scale().y, 0.0001)
	var most := 0.0
	for mesh: MeshInstance3D in vis.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null or mesh.mesh == null:
			continue
		var pose: Array = []
		for b in mesh.skin.get_bind_count():
			var named := mesh.skin.get_bind_name(b)
			var bone := skel.find_bone(named) if named != "" else mesh.skin.get_bind_bone(b)
			pose.append(skel.get_bone_global_rest(bone) * mesh.skin.get_bind_pose(b) if bone >= 0 else Transform3D.IDENTITY)
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if arrays[Mesh.ARRAY_BONES] == null or vertices.is_empty():
				continue
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var each := bones.size() / vertices.size()
			for i in range(0, vertices.size(), 2):
				var p: Vector3 = pose[bones[i * each]] * vertices[i]
				if absf(p.y - HIPS * unit) < 0.1 * unit and absf(p.x) < 0.18 * unit:
					most = maxf(most, -p.z)
	_depth[tag] = clampf(most / unit, 0.2, 0.7) + OUT
	return _depth[tag]


func _process(delta: float) -> void:
	for key: Array in _fx.keys():
		var row: Dictionary = _fx[key]
		var vis := _body(key)
		if vis == null or not is_instance_valid(row.fx):
			if is_instance_valid(row.fx):
				row.fx.extinguish()
			_fx.erase(key)
			continue
		var seat := _seat(vis)
		var v: Vector3 = (seat - (row.was as Vector3)) / maxf(delta, 0.001)
		row.was = seat
		if v.length() > 20.0:          # 場所が飛んだ（撮り直し・見返しの頭）
			row.at = seat
			v = Vector3.ZERO
		row.at = (row.at as Vector3).lerp(seat - Vector3(v.x, 0.0, v.z) * TRAIL, 1.0 - exp(-LAG * delta))
		row.fx.global_position = row.at
