extends Node3D
## 楽屋の車（assets/stage/places/gakuya_sha.glb）を動かす。戸・車体のゆれ・屋根の食パン・戸の星・戸口の灯りとスモーク。
## 時刻 t だけで形が決まる（見返しでも、あとから見ても同じ）。中の人の動きは star_ride.gd が、同じ t から決める。
##
## 変身（up）：入る → 戸が閉まる → 中でごそごそ → ぐっと縮んで、車ごと背が伸びる → 静か → 戸を蹴り開けて、光とスモークの中から出てくる
## 戻る　　　：頭を下げて入る → 空気が抜けて、車ごとしぼむ → 静か → 戸がそろそろ開くが、だれもいない（目線が高すぎた）→ 足元から飛び出す
const Lib := preload("res://vfx/vfx_lib.gd")
const DOOR := Vector3(-1.98, 0.5, 1.13)      # 戸口の床（車から見た位置。GLB の寸法）
const HINGE := Vector3(-2.28, 0.0, 1.17)
const TAPE := Vector3(-2.03, 1.53, 1.20)     # 星を留めている、上のテープ
const FOOT := Vector3(-1.98, 0.0, 2.28)      # 踏み台を降りた所

# 時刻（秒）。up＝変身、down＝戻る
const T := {
	true: {"open": 0.28, "hop": 0.46, "in": 0.84, "shut": 0.92, "swap": 2.62, "kick": 3.85, "out": 4.0, "foot": 5.35, "pose": 5.55, "close": 6.9, "end": 7.7},
	false: {"open": 0.28, "hop": 0.50, "in": 1.45, "shut": 1.50, "swap": 2.50, "kick": 3.35, "out": 4.35, "foot": 4.72, "pose": 5.0, "close": 5.5, "end": 6.0},
}
# 車体のゆれ：[時刻, かたむき（ラジアン）, 縦の伸び]。ばねのように、行きすぎて戻る
const JOLT := {
	true: [[1.00, 0.004, -0.035], [1.28, 0.020, -0.02], [1.68, -0.030, -0.03], [2.06, 0.038, -0.045], [3.88, 0.012, -0.03]],
	false: [[1.58, 0.004, -0.035], [1.86, -0.016, -0.02], [2.78, 0.010, 0.07]],
}
# 車体の伸び縮み：[時刻, 縦の倍率]。間はなめらかにつなぐ
const STRETCH := {
	true: [[2.30, 1.0], [2.50, 0.88], [2.64, 1.20], [2.94, 1.17], [3.04, 0.95], [3.18, 1.02], [3.30, 1.0]],
	false: [[1.95, 1.0], [2.08, 1.05], [2.70, 0.80], [2.78, 0.80], [2.88, 1.08], [3.02, 0.98], [3.14, 1.0]],
}
const SOUNDS := {
	true: [[0.28, "gate", -8.0], [0.50, "whoosh_soft", -6.0], [0.96, "thump", 0.0], [1.28, "bump", -4.0], [1.68, "bump", -1.0], [2.06, "thump", 0.0], [2.34, "rig_wind", 0.0], [2.62, "whoosh", 0.0], [3.02, "land", 0.0],
		[3.85, "thump", 4.0], [3.87, "whoosh", 2.0], [3.98, "crowd_oh", 0.0]],
	false: [[0.28, "gate", -8.0], [1.54, "thump", 0.0], [1.86, "bump", -3.0], [2.08, "whoosh_soft", 4.0], [2.80, "bump", 0.0], [3.35, "gate", -4.0], [4.35, "whoosh_soft", -4.0], [4.72, "land", 0.0], [4.85, "crowd_hm", 0.0]],
}
# 戸口から転がり出るスモーク：[遅れ, 横, 前, 上, 直径]
const PUFFS := [[0.0, -0.05, 0.9, 0.10, 0.62], [0.02, 0.35, 1.0, 0.02, 0.5], [0.03, -0.45, 1.05, 0.03, 0.52], [0.08, 0.1, 1.7, -0.02, 0.58], [0.10, 0.8, 1.35, 0.0, 0.42], [0.12, -0.9, 1.4, 0.0, 0.44],
	[0.16, 0.45, 2.1, 0.0, 0.42], [0.18, -0.4, 2.2, 0.0, 0.40], [0.22, 1.2, 1.7, 0.0, 0.30], [0.24, -1.25, 1.8, 0.0, 0.30], [0.05, 0.1, 0.5, 0.9, 0.42], [0.12, -0.15, 0.45, 1.25, 0.30], [0.30, 0.1, 2.7, 0.0, 0.26]]
const PUFF_LIFE := 1.45

var t := -1.0                      # 負＝動いていない
var up := true
var crooked := 0.0                 # 戸の星のかたむき（変身した車は、星がはがれかけたまま）
var _heard := 0
var _body: Node3D
var _door: Node3D
var _star: Node3D
var _bread: Node3D
var _hole: MeshInstance3D
var _glow: ShaderMaterial
var _light: OmniLight3D
var _smoke: MultiMesh


# この車の動かし役（無ければ付ける）。place＝map_parts.gd が置いた車
static func of(place: Node3D) -> Node3D:
	var had: Node3D = place.get_node_or_null("StarBus")
	if had != null:
		return had
	var made: Node3D = load("res://scripts/star_bus.gd").new()
	made.name = "StarBus"
	place.add_child(made)
	made._build(place.get_node("Model"))
	return made


func _build(model: Node3D) -> void:
	_body = _pivot(self, "Body", Vector3.ZERO)
	_door = _pivot(_body, "Door", HINGE)
	_star = _pivot(_door, "Star", TAPE - HINGE)
	_bread = _pivot(_body, "Bread", Vector3(-1.25, 2.36, 0))
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := String(mesh.name)
		if part.begins_with("niwa"):
			continue                       # 踏み台・椅子・ひさしは地面の物。車がゆれても動かない
		mesh.reparent({"tobira": _door, "hoshi": _star, "pan": _bread}.get(part.rstrip("0123456789_"), _body))
	_hole = MeshInstance3D.new()
	_hole.name = "Doorway"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.58, 1.40)
	_hole.mesh = quad
	_hole.position = Vector3(-1.98, 1.24, 1.155)
	_hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow = ShaderMaterial.new()
	_glow.shader = preload("res://shaders/star_doorway.gdshader")
	_hole.material_override = _glow
	_body.add_child(_hole)
	_light = OmniLight3D.new()
	_light.position = Vector3(-1.98, 1.55, 1.30)              # 戸口のきわ。出てくる人の、後ろから当たる
	_light.light_color = Color(1.0, 0.86, 0.62)
	_light.omni_range = 4.5
	_light.omni_attenuation = 1.2
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	set_process(false)
	_pose()


func _pivot(parent: Node3D, called: String, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = called
	n.position = at
	parent.add_child(n)
	return n


func busy() -> bool:
	return t >= 0.0


func start(is_up: bool) -> void:
	up = is_up
	t = 0.0
	_heard = 0
	set_process(true)
	_pose()


# 途中でやめる（見返しに入る・場所を移る時など）
func stop() -> void:
	if t < 0.0:
		return
	t = -1.0
	crooked = -0.30 if up else 0.0
	set_process(false)
	_pose()


func _process(delta: float) -> void:
	t += delta
	var list: Array = SOUNDS[up]
	while _heard < list.size() and t >= float(list[_heard][0]):
		Sfx.play(str(list[_heard][1]), to_global(Vector3(-1.98, 1.0, 1.2)), float(list[_heard][2]))
		_heard += 1
	if t >= float(T[up]["end"]):
		stop()
		return
	_pose()


# 戸の開き（0＝閉、1＝全開。蹴り開けた時は、行きすぎてはね返る）
func door_at(s: float) -> float:
	var k: Dictionary = T[up]
	if s < float(k["shut"]) + 0.06:
		return ease_back((s - float(k["open"])) / 0.24) * (1.0 - smoothstep(float(k["shut"]) - 0.05, float(k["shut"]) + 0.05, s))
	if s < float(k["close"]):
		if up:
			var q := s - float(k["kick"])
			return 0.0 if q <= 0.0 else 1.0 - exp(-7.0 * q) * cos(16.0 * q) if q > 0.055 else q / 0.055 * 1.12
		# そろそろと、2回に分けて開く
		return 0.42 * smoothstep(0.0, 0.32, s - float(k["kick"])) + 0.58 * ease_back((s - float(k["kick"]) - 0.62) / 0.22)
	return 1.0 - pow(clampf((s - float(k["close"])) / 0.42, 0.0, 1.0), 2.0)


static func ease_back(x: float) -> float:
	var q := clampf(x, 0.0, 1.0) - 1.0
	return 1.0 + 2.6 * q * q * q + 1.6 * q * q


func _stretch_at(s: float) -> float:
	var rows: Array = STRETCH[up]
	if s <= float(rows[0][0]) or s >= float(rows[-1][0]):
		return 1.0
	for i in rows.size() - 1:
		if s < float(rows[i + 1][0]):
			return lerpf(float(rows[i][1]), float(rows[i + 1][1]), smoothstep(float(rows[i][0]), float(rows[i + 1][0]), s))
	return 1.0


func _pose() -> void:
	var on := t >= 0.0
	_hole.visible = on
	_light.visible = on
	if not on:
		_body.transform = Transform3D.IDENTITY
		_door.rotation = Vector3.ZERO
		_star.rotation = Vector3(0, 0, crooked)
		_bread.transform = Transform3D(Basis.IDENTITY, Vector3(-1.25, 2.36, 0))
		return
	var k: Dictionary = T[up]
	# 車体：かたむきと伸び縮み（縦に伸びた分、横は細る）
	var tall := _stretch_at(t)
	var roll := 0.0
	for j: Array in JOLT[up]:
		var q := t - float(j[0])
		if q > 0.0:
			roll += float(j[1]) * exp(-5.5 * q) * sin(17.0 * q)
			tall += float(j[2]) * exp(-8.0 * q) * sin(24.0 * q)
	if up and t > 2.62 and t < 2.96:
		roll += 0.006 * sin(t * 95.0)                         # 伸びきって、ぷるぷるする
	var wide := 1.0 / sqrt(maxf(tall, 0.5))
	_body.transform = Transform3D(Basis(Vector3.BACK, roll) * Basis.from_scale(Vector3(lerpf(1.0, wide, 0.6), tall, wide)), Vector3.ZERO)
	# 戸
	_door.rotation.y = -deg_to_rad(112.0) * door_at(t)
	# 星：蹴り開けた時に、片方のテープがはがれて、ぶら下がってゆれる
	var hang := crooked
	if up and t > float(k["kick"]):
		var q := t - float(k["kick"])
		hang = -0.30 - 0.9 * exp(-1.9 * q) * cos(9.0 * q)
	elif up:
		hang = crooked * (1.0 - smoothstep(0.0, 0.3, t))
	elif t > 1.2:
		hang = crooked * (1.0 - smoothstep(1.50, 1.56, t))       # ばたんと閉まって、星がまっすぐに戻る
	_star.rotation.z = hang
	# 食パン：車体がはねるたびに、おくれて浮く
	var lift := 0.0
	var tilt := 0.0
	for row: Array in ([[1.02, 0.05], [1.70, 0.06], [2.08, 0.08], [2.97, 0.42], [3.88, 0.10]] if up else [[1.58, 0.06], [2.80, 0.24]]):
		var h := float(row[1])
		var air := sqrt(h / 1.225)                              # 上がって落ちるまで（9.8 m/秒²）
		var q := (t - float(row[0])) / (air * 2.0) * 2.0
		if q > 0.0 and q < 1.0:
			lift = maxf(lift, h * 4.0 * q * (1.0 - q))
			tilt = 0.55 * h * sin(q * TAU)
	_bread.transform = Transform3D(Basis(Vector3.BACK, tilt), Vector3(-1.25, 2.36 + lift / maxf(tall, 0.5), 0))
	# 戸口の灯り
	var lit := 0.0
	if up:
		# 蹴り開けた瞬間がいちばん明るく、出てくる間に落ち着く
		lit = smoothstep(float(k["kick"]) - 0.02, float(k["kick"]) + 0.05, t) * (1.0 - 0.55 * smoothstep(0.1, 1.1, t - float(k["kick"]))) * (1.0 - smoothstep(float(k["close"]) - 0.5, float(k["close"]) + 0.3, t))
		if t > 1.0 and t < 2.9:
			lit = 0.35 if sin(t * 31.0) * sin(t * 47.0) > 0.3 else 0.0    # 中で、灯りがちらつく
	_glow.set_shader_parameter("lit", lit)
	_light.light_energy = 2.4 * lit if door_at(t) > 0.05 else 0.0
	_puffs()


# 中の人の場所・動き・向き（車から見た値）。from＝F を押した時に立っていた所。戻り値は [場所, 動きの名前, 向き（0＝車の外を向く）]
func actor_at(s: float, from: Vector3) -> Array:
	var k: Dictionary = T[up]
	var mark := Vector3(FOOT.x, 0.0, 1.95)                    # 踏み台の手前
	if s < float(k["hop"]):
		var q := smoothstep(0.0, float(k["hop"]) - 0.06, s)
		return [from.lerp(mark, q), "walk" if q < 1.0 else "crouch_idle", PI]
	if s < float(k["in"]):
		var q := (s - float(k["hop"])) / (float(k["in"]) - float(k["hop"]))
		if up:                                                # 小さい体で、ぴょんと飛び込む
			return [Vector3(FOOT.x, 0.45 * q + 0.95 * q * (1.0 - q), lerpf(mark.z, 0.2, q)), "jump", PI]
		var z := lerpf(mark.z, 0.2, q)                        # 大きい体で、頭を下げて入る
		return [Vector3(FOOT.x, _stairs(z), z), "crouch_walk", PI]
	if s < float(k["out"]):                                   # 車の中（外からは見えない）
		return [Vector3(FOOT.x, 0.3, 0.0), "crouch_idle", PI if s < float(k["swap"]) else 0.0]
	if s < float(k["foot"]):
		var q := (s - float(k["out"])) / (float(k["foot"]) - float(k["out"]))
		if up:
			var z := lerpf(0.1, FOOT.z, 1.0 - pow(1.0 - q, 1.35))
			return [Vector3(FOOT.x, _stairs(z), z), "crouch_walk" if z < 1.55 else "walk", 0.0]
		return [Vector3(FOOT.x, 0.45 * (1.0 - q) + 1.0 * q * (1.0 - q), lerpf(0.45, FOOT.z, q)), "jump", 0.0]
	if s < float(k["pose"]):
		return [FOOT, "idle" if up else "crouch_idle", 0.0]
	return [FOOT, "hat" if up else "idle", 0.0]                 # hat＝決めの動き（人ごと。star_casts.gd の SHOWN_OFF）


# 中の人は、外から見えないか
func inside(s: float) -> bool:
	return s > float(T[up]["in"]) + 0.03 and s < float(T[up]["out"])


# 小さいほうの体（横に太い）は、戸口より太いので、通る間だけ細長くなり、着地でつぶれて戻る
func squeeze_at(s: float) -> Vector3:
	var k: Dictionary = T[up]
	var from := float(k["hop"] if up else k["out"])
	var to := float(k["in"] if up else k["foot"])
	var thin := 0.0
	if s > from and s < to:
		var z := actor_at(s, FOOT)[0].z as float
		thin = 0.42 * (1.0 - smoothstep(0.35, 0.95, absf(z - 1.05)))
	elif not up and s >= to:
		thin = -0.24 * exp(-7.5 * (s - to)) * cos(15.0 * (s - to))
	return Vector3(1.0 - thin, 1.0 + thin * 0.32, 1.0 - thin * 0.25)


# 戸口の床から、踏み台を2段おりる高さ
static func _stairs(z: float) -> float:
	return 0.5 - 0.05 * smoothstep(1.0, 1.15, z) - 0.225 * smoothstep(1.28, 1.48, z) - 0.225 * smoothstep(1.55, 1.78, z)


func _puffs() -> void:
	var since := t - float(T[up]["kick"])
	if not up or since < 0.0 or since > PUFF_LIFE + 0.35:
		if _smoke != null:
			_smoke.visible_instance_count = 0
		return
	if _smoke == null:
		_smoke = MultiMesh.new()
		_smoke.transform_format = MultiMesh.TRANSFORM_3D
		_smoke.use_colors = true
		_smoke.mesh = Lib.cloud_mesh(1)
		_smoke.instance_count = PUFFS.size()
		var holder := MultiMeshInstance3D.new()
		holder.name = "Smoke"
		holder.multimesh = _smoke
		holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.custom_aabb = AABB(Vector3(-5, 0, 0), Vector3(6, 4, 6))
		holder.material_override = Lib.material("cloud", {"dissolve_texture": Lib.noise("cells"), "shadow_tint": Vector3(0.80, 0.78, 0.86), "highlight_tint": Vector3(1.1, 1.08, 1.02), "shadow_threshold": -0.25, "band_softness": 0.2})
		add_child(holder)
	_smoke.visible_instance_count = PUFFS.size()
	for i in PUFFS.size():
		var p: Array = PUFFS[i]
		var q := (since - float(p[0])) / PUFF_LIFE
		if q <= 0.0 or q >= 1.0:
			_smoke.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -3, 0)))
			continue
		var run := 1.0 - pow(1.0 - q, 3.2)                     # 吹き出して、すぐ失速する
		var high := float(p[3])
		var at := Vector3(-1.98 + float(p[1]) * run, 0.0, 1.0 + float(p[2]) * run)
		var floor_y := 0.5 * (1.0 - smoothstep(1.15, 1.8, at.z))       # 踏み台に沿って、床へ流れ落ちる
		# 小さい房ほど先にしぼむ。しぼみながら床へ沈むので、かけらが散らばって残らない
		var grow := smoothstep(0.0, 0.16, q) * (1.0 - smoothstep(0.34, lerpf(0.50, 0.74, clampf((float(p[4]) - 0.26) / 0.36, 0.0, 1.0)), q)) * float(p[4])
		if grow < 0.05:
			grow = 0.001
		at.y = floor_y + grow * 0.35 - 0.26 * smoothstep(0.36, 0.74, q) * (1.0 if high <= 0.2 else 0.0) + (high * run if high > 0.2 else 0.0)
		var flat_y := lerpf(0.95, 0.55, smoothstep(0.1, 0.6, q)) if high <= 0.2 else 1.0
		_smoke.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(i) * 1.7 + run) * Basis.from_scale(Vector3(grow, grow * flat_y, grow * lerpf(1.35, 1.0, run))), at))
		_smoke.set_instance_color(i, Color(1.0, 0.96, 0.88, 1.0))
