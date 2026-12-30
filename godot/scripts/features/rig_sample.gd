extends Node
## 仕掛けの見本：2日目の朝から、事務所の前に組んである（仕掛けワゴンの横）。
##   ワゴンのスイッチを下ろすと、パンチがドミノを押し、倒れたドミノがボタンを押し、もう1つのパンチがゴムのニワトリを飛ばす。
##   スイッチを上げると、全部が元へ戻る（rig_run.gd）。「つないで置けば、あとは勝手に動く」を、文ではなく、触って分かってもらう
##   ・毎朝、組み直してある。ドミノ・パンチ・ボタンは、ばらして現場へ持って行ってもよい（荷台に積んだ分だけ）
##   ・出発する時・会社の前で撮る時は、ワゴンからのケーブルを抜く（カチンコで、関係のない見本が動かないように）
##   ・1日目（会社の紹介動画の日）は、まだ無い。覚える事を増やさない
## 決めるのはホスト。出ているかどうかは "rig_sample" の合図で全員へ配る。確認は tests/rig_sample_test.gd
const Prop := preload("res://scripts/prop.gd")
const PropShapes := preload("res://scripts/prop_shapes.gd")
# 置き方 [種類, 場所, 向き]。東の端から、事務所の壁にそって西へ進む（出口からも、ワゴンのスイッチの前からも、横から見える）
const START := Vector3(80.7, 0.03, 7.75)
const WEST := -PI * 0.5
const STAND_TALL := 0.30                        # パンチを載せる箱馬の高さ（ドミノの、上の方を押す）
const DOMINOES := 5
const GAP := 0.44                               # ドミノの間
const DOMINO_KG := 4.0
const CHICKEN_SIZE := 0.8

var game: Node
var on := false                                 # 組んであるか（全員の画面）
var items: Array = []                           # 見本の物（作った順）
var home := {}                                  # 物のID → 朝の置き方
var starter: RigidBody3D                        # 1つ目のパンチ（ワゴンからつなぐ）
var button: RigidBody3D
var flinger: RigidBody3D                        # 2つ目のパンチ
var chicken: RigidBody3D
var dominoes: Array = []
var _laid := false
var _unplugged := false


func _rig() -> Node:
	return game.hooks.feature("contraptions")


func _wagon() -> Node:
	return game.hooks.feature("rig_wagon")


func setup() -> void:
	var box: RigidBody3D = game.stage.spawn("applebox", START, 0.0)
	items.append(box)
	starter = _rig().spawn_part("punch", START + Vector3(0, box.half.y * 2.0, 0), WEST)
	items.append(starter)
	var x := START.x - 1.33
	for i in DOMINOES:
		var d: RigidBody3D = game.stage._register(build_domino(), Vector3(x, START.y, START.z), WEST)
		dominoes.append(d)
		items.append(d)
		x -= GAP
	x += GAP
	button = _rig().spawn_part("buzzer", Vector3(x - 0.62, START.y, START.z), WEST)
	items.append(button)
	flinger = _rig().spawn_part("punch", Vector3(x - 1.75, START.y, START.z), WEST)
	items.append(flinger)
	chicken = game.stage._register(_build_chicken(), Vector3(x - 2.65, START.y, START.z), -WEST)
	items.append(chicken)
	for p: RigidBody3D in [starter, button, flinger]:
		_rig().parts.append(p)
	for p: RigidBody3D in items:
		home[p.pid] = p.get_state()
		if game.production != null and "_home_layout" in game.production:
			game.production._home_layout[p.pid] = p.get_state()
	_show(false)


# まな板のドミノ（見た目と当たり判定だけ。当たり判定の確認でも使う）
static func build_domino() -> RigidBody3D:
	return _body("rig_domino", "まな板のドミノ", DOMINO_KG, "res://assets/production/rig/rig_domino.glb", 0.0, "rig_domino")


static func _build_chicken() -> RigidBody3D:
	return _body("rig_chicken", "ゴムのニワトリ（見本の係）", 0.8, "res://assets/production/scrap/P043_rubber_chicken_rebuilt.glb", CHICKEN_SIZE, "scrap_chicken")


static func _body(kind: String, label: String, kg: float, file: String, size: float, shape: String) -> RigidBody3D:
	var p: RigidBody3D = Prop.new()
	p.kind = kind
	p.label = label
	p.mass = kg
	var root := Node3D.new()
	var model: Node3D = (load(file) as PackedScene).instantiate()
	root.add_child(model)
	p.visual = root
	p.add_child(root)
	var box: AABB = _bounds(model)
	if size > 0.0:
		var k := size / box.get_longest_axis_size()
		model.scale *= k
		model.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k
		box = AABB(Vector3(-box.size.x * 0.5, 0, -box.size.z * 0.5) * k, box.size * k)
	p.center = box.get_center()
	p.half = box.size * 0.5
	p.hold_min = maxf(1.1, p.half.z + 0.95)
	if size > 0.0:
		PropShapes.build_sized(p, shape, size)
	else:
		PropShapes.build(p, shape)
	return p


static func _bounds(model: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var n: Node3D = m
		while n != null and n != model:
			t = n.transform * t
			n = n.get_parent() as Node3D
		var one: AABB = t * m.get_aabb()
		out = one if first else out.merge(one)
		first = false
	return out


# 使っていない見本か（朝の場所に置いたままで、ワゴンともつながっていない）。会社の前で撮る時、映っても「仕掛けが映った」に数えない
func idle(p: RigidBody3D) -> bool:
	return on and home.has(p.pid) and p.global_position.distance_to(home[p.pid][0]) < 0.3 and starter.pid not in (_rig().wires.get(_wagon().wagon.pid, []) as Array)


# ---- 出す・しまう ----

func _wanted() -> bool:
	return game.production != null and int(game.production.day) >= 2


func _physics_process(_delta: float) -> void:
	if game == null or not Net.is_host() or items.is_empty() or game.replaying:
		return
	if _wanted() != on:
		game.host_ev("rig_sample", [_wanted()])
		if on:
			host_lay()
	# 会社の前で撮る時：ワゴンからのケーブルだけ抜く
	if on and not _unplugged and int(game.production.phase) >= 3:
		_unplugged = true
		if starter.pid in (_rig().wires.get(_wagon().wagon.pid, []) as Array):
			_rig().host_unplug(starter.pid)


# 朝の形に組む（ホスト）
func host_lay() -> void:
	var w := _wagon()
	for p: RigidBody3D in items:
		if w.in_slot(p.pid):
			w.host_undock(p)
		if p.holder != 0:
			game.host_release(p)
		if p.rider_of != 0:
			game.host_unload(p)
		p.restore(home[p.pid])
	_unplugged = false
	for p: RigidBody3D in [starter, button, flinger]:
		_rig().host_unplug(p.pid)
	_rig().wires[w.wagon.pid] = [starter.pid]
	_rig().wires[button.pid] = [flinger.pid]
	_rig()._changed()


func hook_office_ready() -> void:
	if Net.is_host() and _wanted():
		if not on:
			game.host_ev("rig_sample", [true])
		host_lay()


# 出発する直前：残していく見本のケーブルは抜く（遠くの会社まで、ケーブルが伸びないように）
func hook_depart() -> void:
	for p: RigidBody3D in [starter, button, flinger]:
		_rig().host_unplug(p.pid)
	_unplugged = true


func hook_events() -> Array:
	return ["rig_sample"]


func hook_event(_n: String, a: Array) -> void:
	_show(bool(a[0]))


# 借り物の出し入れで、全部の物の「ある・無い」が付け直される。見本の分は、付け直す
func hook_core_event(n: String, _a: Array) -> void:
	if n == "absent" and not on:
		_show(false)


func hook_sync(who: int) -> void:
	if Net.is_host() and who != Net.my_id():
		game.ev.rpc_id(who, "rig_sample", [on])


func _show(v: bool) -> void:
	on = v
	for p: RigidBody3D in items:
		p.set_absent(not v or p.stored_in != 0)
