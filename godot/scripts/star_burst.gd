extends "res://vfx/vfx_base.gd"
## 「ばちん！」：ハリウッドの姿のテープが全部はじけた瞬間（features/star_tape.gd）。
##   テープ：四方へ飛ぶ → 空気でひらひら減速 → 床に落ちて、丸まって消える（star_strip.gd）
##   土けむり：足元から輪に広がり、床に沈みながらしぼむ（かけらは残さない）
# 飛ばし方：[角度（度）, 横の速さ, 上の速さ, 残る秒]。乱数にせず、1本ずつ決める
const THROW := [[20, 4.6, 3.4, 2.5], [75, 3.2, 5.2, 3.0], [160, 5.0, 2.6, 2.3], [215, 3.4, 4.4, 2.8], [255, 4.8, 3.6, 2.6], [300, 2.6, 6.0, 3.2], [340, 5.4, 2.2, 2.2], [120, 2.2, 6.4, 3.3], [190, 4.0, 4.8, 2.9], [40, 2.8, 4.0, 2.4]]
# 土けむり：[角度, 届く距離, 高さ, 直径, 遅れ]
const PUFFS := [[0, 1.25, 0.0, 0.62, 0.0], [38, 1.45, 0.0, 0.50, 0.02], [74, 1.20, 0.0, 0.58, 0.0], [112, 1.50, 0.0, 0.46, 0.03], [150, 1.25, 0.0, 0.62, 0.01], [188, 1.45, 0.0, 0.50, 0.0], [226, 1.20, 0.0, 0.60, 0.02], [262, 1.50, 0.0, 0.48, 0.0], [300, 1.25, 0.0, 0.58, 0.03], [334, 1.45, 0.0, 0.46, 0.01],
	[20, 0.55, 1.15, 0.62, 0.0], [140, 0.60, 0.95, 0.66, 0.0], [260, 0.55, 1.30, 0.58, 0.0], [80, 0.45, 1.75, 0.46, 0.0], [230, 0.50, 1.70, 0.44, 0.0]]
const PUFF_LIFE := 1.0

var _smoke: MultiMesh
var _yaw := 0.0


static func spawn(parent: Node, at_floor: Vector3, strips: Array, seed_value: int) -> Node3D:
	var fx: Node3D = load("res://scripts/star_burst.gd").new()
	parent.add_child(fx)
	fx.global_position = at_floor
	fx.call("_build", strips, seed_value)
	return fx


func _build(strips: Array, seed_value: int) -> void:
	life = PUFF_LIFE + 0.2
	_yaw = float(seed_value % 7) * 0.9
	for i in strips.size():
		var row: Array = THROW[i % THROW.size()]
		var a := deg_to_rad(float(row[0])) + _yaw
		strips[i].let_go(Vector3(sin(a) * float(row[1]), float(row[2]), cos(a) * float(row[1])), float(row[3]))
	_smoke = MultiMesh.new()
	_smoke.transform_format = MultiMesh.TRANSFORM_3D
	_smoke.use_colors = true
	_smoke.mesh = Lib.cloud_mesh(1)
	_smoke.instance_count = PUFFS.size()
	var holder := MultiMeshInstance3D.new()
	holder.multimesh = _smoke
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 5, 6))
	holder.material_override = Lib.material("cloud", {"dissolve_texture": Lib.noise("cells"), "shadow_tint": Vector3(0.80, 0.78, 0.86), "highlight_tint": Vector3(1.1, 1.08, 1.02), "shadow_threshold": -0.25, "band_softness": 0.2})
	add_child(holder)
	_pose()


func _tick(_delta: float) -> void:
	_pose()


func _pose() -> void:
	for i in PUFFS.size():
		var p: Array = PUFFS[i]
		var q := (age - float(p[4])) / PUFF_LIFE
		var high: float = p[2]
		if high > 0.0:
			q *= 1.7                       # 体の所の煙は、先に晴れる
		if q < 0.0 or q >= 1.0:
			_smoke.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -3, 0)))
			continue
		var run := 1.0 - pow(1.0 - q, 3.4)
		var a := deg_to_rad(float(p[0])) + _yaw
		var grow := (0.45 + 0.55 * smoothstep(0.0, 0.14, q)) * (1.0 - smoothstep(0.32, 0.72, q)) * float(p[3])
		if grow < 0.05:
			grow = 0.001
		var reach: float = 0.25 + float(p[1]) * run
		var y := grow * 0.35 - 0.24 * smoothstep(0.34, 0.72, q) if high <= 0.0 else high + 0.35 * run
		_smoke.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(i) * 1.7 + run) * Basis.from_scale(Vector3(grow, grow * (lerpf(0.95, 0.55, smoothstep(0.1, 0.6, q)) if high <= 0.0 else 1.0), grow)), Vector3(sin(a) * reach, y, cos(a) * reach)))
		_smoke.set_instance_color(i, Color(1.0, 0.96, 0.88, 1.0))
