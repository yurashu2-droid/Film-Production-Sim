extends Node
## スタントの組み物：依頼主が、現場へ直接届ける物（production_flow.gd の JOBS の "sets"）。会社へは持って帰らない。
##   "roof"：ハリボテのビル3棟（上に乗って走れる、背丈ほどの書割）。どう並べるか・どれだけ離すかは、制作班が決める。
## 現場に着いた時だけ、軽トラの手前に並べて出す（決めるのはホスト）。ほかの現場・会社では、しまってある。
const Prop := preload("res://scripts/prop.gd")
const PropShapes := preload("res://scripts/prop_shapes.gd")
const EVENT := "stunt_sets_layout"
const DIR := "res://assets/production/stunt/"
const SETS := {"roof": ["biru_a", "biru_b", "biru_c"]}
# 種類 → [名前, 重さ（kg。裏に土のうが積んである。走って乗っても、押されてずれない重さ）]
const KINDS := {
	"biru_a": ["ハリボテのビル（れんが）", 40.0],
	"biru_b": ["ハリボテのビル（日よけ）", 40.0],
	"biru_c": ["ハリボテのビル（看板）", 40.0],
}
# 届く場所（野外の現場。軽トラの南の、車の通らない所。撮影する所からは外れている）と、向き
const SPOTS := [Vector3(12.0, 0.0, 12.2), Vector3(14.6, 0.0, 12.2), Vector3(17.2, 0.0, 12.2)]
const GRIP := 1.5                            # 足元の踏ん張り（ふつうの物は 0.9）
const ROOF := 1.75                           # 屋上の床の高さ
const STILL := 0.5
const WINDOW := Color(1.0, 0.78, 0.42)       # 窓のあかり
const SIGN := Color(0.55, 0.9, 1.0)          # 看板のあかり

var game: Node
var _pool: Dictionary[String, RigidBody3D] = {}
var _active: Array[int] = []
var _stood := {}                             # ホスト：物のID → 屋上に人がいた、あと何秒は傾けないか


func setup() -> void:
	# ほかの小道具のIDを変えないように、全員の末尾に、同じ順で登録する（features/site_props.gd のあと）
	game.startup_ready.connect(_make_pool, CONNECT_ONE_SHOT)


func _make_pool() -> void:
	for kind: String in KINDS:
		var p := build_body(game.stage, kind)
		game.stage._register(p, Vector3(float(_pool.size()) * 3.0, -60.0, 6.0), 0.0)
		p.physics_material_override.friction = GRIP
		p.set_absent(true)
		_pool[kind] = p


# 物の体を1つ作る（確認・撮影の道具も使う）
static func build_body(stage: Node3D, kind: String) -> RigidBody3D:
	var p: RigidBody3D = Prop.new()
	p.kind = kind
	p.label = KINDS[kind][0]
	p.mass = KINDS[kind][1]
	p.tags = ["建物"]
	p.visual = Node3D.new()
	p.visual.add_child((load(DIR + kind + ".glb") as PackedScene).instantiate())
	p.add_child(p.visual)
	_light_up(p.visual)
	var box: AABB = stage.merged_aabb(p.visual)
	p.center = box.get_center()
	p.half = box.size * 0.5
	p.hold_min = 1.75
	p.angular_damp = 2.5
	if PropShapes.build(p, kind).is_empty():
		stage._shape(p, box.get_center(), box.size, false)
	return p


# 窓と看板（材質の名前 mado・kanban）は、自分で光る。昼は、うす明るいだけに見える
static func _light_up(root: Node3D) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var was: Material = m.mesh.surface_get_material(i)
			if was == null or was.resource_name not in ["mado", "kanban"]:
				continue
			var mat := StandardMaterial3D.new()
			var tint: Color = WINDOW if was.resource_name == "mado" else SIGN
			mat.albedo_color = tint.darkened(0.25)
			mat.emission_enabled = true
			mat.emission = tint
			mat.emission_energy_multiplier = 1.3 if was.resource_name == "mado" else 1.6
			mat.roughness = 0.4
			m.set_surface_override_material(i, mat)


# 人が登っている・屋上にいる間は、棟を動かさない（ホスト）。端から降りる足が棟の角を押し下げて倒したり、
# 登る体が棟を回したりするため（裏に積んだ土のうが、押さえている事にする）
func _physics_process(delta: float) -> void:
	if _active.is_empty() or not Net.is_host() or game.replaying:
		return
	for p: RigidBody3D in _pool.values():
		if p.pid not in _active or p.holder != 0:
			_stood.erase(p.pid)
			_pin(p, false)
			continue
		for pl: Node3D in (game.players as Dictionary).values():
			var at: Vector3 = p.to_local(pl.global_position)
			if at.y > 0.12 and at.y < ROOF + 1.5 and absf(at.x) < 0.9 + 0.7 and absf(at.z) < 0.6 + 0.7:
				_stood[p.pid] = STILL
		_stood[p.pid] = maxf(float(_stood.get(p.pid, 0.0)) - delta, 0.0)
		_pin(p, float(_stood[p.pid]) > 0.0 and p.global_basis.y.y > 0.97 and p.linear_velocity.length() < 0.8)


func _pin(p: RigidBody3D, on: bool) -> void:
	if p.lock_rotation == on:
		return
	p.lock_rotation = on
	p.axis_lock_linear_x = on
	p.axis_lock_linear_z = on


func hook_events() -> Array:
	return [EVENT]


# states：物のID → 置き方。入っていない棟は、しまう
func hook_event(_name: String, args: Array) -> void:
	var states: Dictionary = args[0]
	_active.clear()
	for p: RigidBody3D in _pool.values():
		if not states.has(p.pid):
			p.set_absent(true)
			continue
		_active.append(p.pid)
		p.set_absent(false)
		if Net.is_host():
			p.restore(states[p.pid])
		else:
			p.apply_state(states[p.pid], true)
			p.apply_state(states[p.pid])


func hook_core_event(name: String, _args: Array) -> void:
	if name == "absent":
		# 発注の更新は、品目ぜんぶの表示を戻す。現場に出していない棟は、また、しまう
		for p: RigidBody3D in _pool.values():
			if p.pid not in _active:
				p.set_absent(true)


func hook_production_applied() -> void:
	if not Net.is_host() or _pool.is_empty() or not _active.is_empty():
		return
	var flow: Node = game.production
	var kinds: Array = SETS.get(str(flow.job().get("sets", "")), []) if flow.chosen_job >= 0 else []
	if kinds.is_empty() or flow.phase != 4 or flow.shoots_home():
		return
	var states := {}
	for i in kinds.size():
		var p: RigidBody3D = _pool[kinds[i]]
		states[p.pid] = [SPOTS[i] + Vector3(0, 0.01, 0), Quaternion.IDENTITY, false]
	game.host_ev(EVENT, [states])
	game.host_ev("toast", ["ビルのセットが、軽トラの南に届いている", 0])


func hook_return_office() -> void:
	if not _active.is_empty():
		game.host_ev(EVENT, [{}])


func hook_sync(who: int) -> void:
	var states := {}
	for pid: int in _active:
		states[pid] = game.props[pid].get_state()
	game.ev.rpc_id(who, EVENT, [states])
