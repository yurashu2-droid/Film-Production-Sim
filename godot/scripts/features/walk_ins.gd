extends Node
## 本番中の来客。撮影の最中に、関係の無い人が、現場へ入って来る。「配達の人」と「出前の人」（GUESTS）。
##   ・録画が回っている間に、荷物を抱えて走って来て、いちばん近い人（役に入っていても、岩に追われていても）を、サインをもらうまで追いかける
##   ・映画に写る。写っても、撮り直しにはならない。試写会で依頼主に聞かれるので、「演出です」と言い張る（features/excuse.gd）
##   ・そばで F：サインする。荷物を足もとに置いて、帰る。場転（録画を止めている間）に済ませてもいい
##   ・転がる大岩に追いつかれると、ぺちゃんこになって、ぽんと戻り、また紙を差し出す。爆発のそばでも同じ
##   ・サインしないまま撮り終わると、荷物を置いて帰る（置き配）
##   ・荷物は F で開く。中身は、ふだんは、会社に置いてきた物が1つ。大岩に追われる台本では、ふくらむ予備の大岩
##   ・出前の人は、荷物のかわりに、本物のラーメンを置いていく（F で3口。空の丼が残る。食べ物の役にも使える）。
##     カップ麺のCMには、必ず来る（本物が、にせ物の撮影に割り込む）。大岩の台本は配達の人。ほかは、どちらか
## 来るのは3日目から、2本に1本くらい・1本の映画に1回だけ。撮影が始まってから決めるので、いつ来るかは分からない
## 決めるのはホスト（人形もホストの画面で歩かせ、行き先と場所を "walk_in" で配る。本番中の合図は録画にも残るので、試写会でも同じに動く）
const Prop := preload("res://scripts/prop.gd")
const PropShapes := preload("res://scripts/prop_shapes.gd")
const Onlooker := preload("res://scripts/onlooker.gd")
const UI := preload("res://scripts/ui/ui_theme.gd")
const Dust := preload("res://scripts/toon_dust.gd")
const Boulder := preload("res://scripts/features/boulder.gd")
const Ramen := preload("res://scripts/ramen_bowl.gd")

# 来る人：body＝onlooker.gd の番号、key＝そばで F の案内
const GUESTS := {
	"parcel": {"body": 5, "name": "配達の人", "hello": "お届け物でーす", "chase": ["サイン、お願いしまーす", "すぐ済みまーす", "あ、待ってくださーい", "ここに、お名前だけー"],
		"ask": ["ここに、サインを", "フルネームで、お願いします"], "flat": "……サイン、お願いします", "thanks": "ありがとうございましたー", "left": "置いておきますねー", "key": "F サインする"},
	"ramen": {"body": 3, "name": "出前の人", "hello": "出前でーす", "chase": ["のびちゃいますよー", "熱いですよー", "あ、待ってくださーい", "スープ、こぼれますー"],
		"ask": ["お待ちどうさまです", "冷めないうちに、どうぞ"], "flat": "……麺は、無事です", "thanks": "まいどありー", "left": "ここに、置いときますねー", "key": "F 受け取る"},
}
const REAL := ["noodle"]             # にせの食べ物を撮る台本：本物の出前が、必ず来る（日にちを問わない）
const RAMEN_CHANCE := 0.4            # ほかの台本で、来るのが出前の人になる割合
const FROM_DAY := 3
const CHANCE := 0.55
const FAR := 9.0                     # これだけ離れた所から、走って来る
const RUSH := 3.7                    # 追いかける速さ（m/秒）。走る人よりは遅いので、逃げれば離れる
const ASK_AT := 1.15                 # この近さまで来たら、止まって紙を差し出す
const REACH := 2.1                   # この近さなら、F でサインできる
const SEND := 0.14                   # 行き先を配る間隔（秒）
const TALL := 1.28                   # 見物の人の人形は小さいので、班のそばに立っても見劣りしない背にする
const FLAT_SEC := 1.5
const FLAT_SPEED := 1.0
const FLAT_SPIN := 0.8
const BLAST_NEAR := 3.5
const SEEN_SEC := 0.45               # これだけ、はっきり写っていれば、依頼主が気づく
const HOME := Vector3(-90.0, -60.0, 40.0)      # 使っていない間の置き場

var game: Node
var doll: Node3D                     # 来ている人（全員の画面。いなければ null）
var box: RigidBody3D                 # 荷物
var spare: RigidBody3D               # ふくらむ予備の大岩
var bowl: RigidBody3D                # 出前のラーメン
var guest := "parcel"                # いま来ている人（GUESTS）
var force := false                   # 確認と撮影用：次の本番で、必ず来る
var signed := false
var came := false                    # この依頼では、もう来た

# ---- ホスト ----
var _wait := -1.0                    # あと何秒で来るか（-1＝決まっていない）
var _scene := -1                     # 来る場面
var _next := "parcel"                # 次に来る人
var _send_t := 0.0
var _say_t := 0.0
var _said := 0
var _flat_t := 0.0
var _squashed := {}                  # いま上を通っている岩（続けて何度もつぶさない）
var _seen := 0.0
var _note := {}                      # このテイクで写った事：{"at": 秒, "flat": 秒か -1, "signed": 真偽}
var _by_take := {}
var _live := []                      # 見返しの前の、荷物の様子
var _start := []                     # 本番が始まった時の、荷物の様子
var _live_bowl := []
var _start_bowl := []
var _inside := 0                     # 荷物の中身（物のID）
# ---- 全員の画面 ----
var _flat := false
var _thin := 1.0                     # 1＝ふつう、0.1＝ぺちゃんこ
var _thin_v := 0.0
var words := ""                      # いま言っている事（確認用にも使う）
var _slip: PanelContainer            # せりふの紙（配達の伝票。画面の下、黒い帯のすぐ上）
var _slip_text: Label
var _slip_name: Label
var _slip_tween: Tween
var _talk_t := 0.0
var _leaving := false
var _tray: Node3D                    # 岡持ち（出前の人の手に下がる）
var _tray_swing := Vector2.ZERO
var _tray_v := Vector2.ZERO
var _tray_at := Vector3.INF
var _tray_speed := Vector3.ZERO
var _bites := 0


func setup() -> void:
	box = Prop.new()
	box.kind = "parcel"
	box.label = "だれも頼んでいない荷物"
	box.mass = 3.0
	var root := Node3D.new()
	root.add_child(_box_mesh())
	box.visual = root
	box.add_child(root)
	box.half = Vector3(0.27, 0.2, 0.21)
	box.center = Vector3(0, box.half.y, 0)
	box.hold_min = 1.1
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = box.half * 2.0
	shape.shape = cube
	shape.position = box.center
	box.add_child(shape)
	game.stage._register(box, HOME, 0.0)
	box.set_absent(true)
	spare = Boulder.build("ふくらむ大岩（予備）")
	game.stage._register(spare, HOME + Vector3(3, 0, 0), 0.0)
	spare.set_absent(true)
	bowl = Ramen.build()
	game.stage._register(bowl, HOME + Vector3(-3, 0, 0), 0.0)
	bowl.set_absent(true)
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_slip = PanelContainer.new()
	var paper := UI.box(Color("f6f1e4"), Color(0, 0, 0, 0), 0, 3, 0, 0, Vector2(0, 4))
	_slip.add_theme_stylebox_override("panel", paper)
	_slip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_slip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_slip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_slip.offset_bottom = -98.0
	_slip.offset_top = -98.0
	_slip.rotation = deg_to_rad(-1.1)
	_slip.visible = false
	UI.ignore_mouse(_slip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	_slip.add_child(row)
	var tab := PanelContainer.new()
	tab.add_theme_stylebox_override("panel", UI.box(Color("a8402f"), Color(0, 0, 0, 0), 0, 3, 12, 6))
	_slip_name = UI.label("配達の人", 15, Color("f6f1e4"), "bold")
	tab.add_child(_slip_name)
	row.add_child(tab)
	var body := PanelContainer.new()
	body.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 18, 6))
	_slip_text = UI.label("", 24, Color("2b2320"), "bold")
	body.add_child(_slip_text)
	row.add_child(body)
	layer.add_child(_slip)


# 段ボールの小包：茶色の箱に、黄土色のテープと、白い伝票
func _box_mesh() -> Node3D:
	var out := Node3D.new()
	var half := Vector3(0.27, 0.2, 0.21)
	for row: Array in [[half * 2.0, Vector3(0, half.y, 0), Color("b98a57")], [Vector3(half.x * 2.0 + 0.006, half.y * 2.0 + 0.006, 0.075), Vector3(0, half.y, 0), Color("d9bd86")],
			[Vector3(0.19, 0.004, 0.13), Vector3(0.12, half.y * 2.0 + 0.004, 0.115), Color("f3efe4")], [Vector3(0.10, 0.005, 0.03), Vector3(0.10, half.y * 2.0 + 0.005, 0.10), Color("b0483c")]]:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = row[0]
		mi.mesh = mesh
		mi.position = row[1]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = row[2]
		mat.roughness = 0.95
		mi.material_override = mat
		out.add_child(mi)
	return out


func _flow() -> Node:
	return game.production


func _rolling() -> bool:
	return game.state == game.S.TAKE and not game.replaying


# ---- ホスト：来るかどうか ----

func hook_new_job() -> void:
	came = false
	_by_take.clear()
	_gone_quiet()


func hook_take_start() -> void:
	_note = {}
	_seen = 0.0
	_wait = -1.0
	_scene = -1
	_start = _boxes()
	_start_bowl = _bowl_now()
	if came or not _may_come():
		return
	_next = "ramen" if _script() in REAL or randf() < RAMEN_CHANCE else "parcel"
	var beats: Node = game.beats
	var list: Array = beats.list()
	_scene = randi_range(1, maxi(1, list.size() - 1))
	for i in list.size():
		if str(list[i].get("rule", "")) == "chase":
			_scene = i               # 追われる場面があるなら、その最中に来る
			_next = "parcel"         # 　〃　荷物の中身は、予備の大岩
	_wait = randf_range(0.2, 1.4)


func _script() -> String:
	return str(_flow().job().get("script", ""))


func _may_come() -> bool:
	var flow: Node = _flow()
	if flow == null or game.get("beats") == null or not game.beats.active() or bool(flow.job().get("debut", false)):
		return false
	if force or bool(flow.get("debug")):
		return true
	if bool(flow.daily) and _script() in REAL:
		return true
	return bool(flow.daily) and int(flow.day) >= FROM_DAY and randf() < CHANCE


func hook_take_cut() -> void:
	if not (game.takes as Array).is_empty():
		_by_take[game.takes.size() - 1] = {"note": _note.duplicate(), "boxes": _start, "bowl": _start_bowl}
	_wait = -1.0


func hook_retake() -> void:
	_gone_quiet()
	came = false                     # 撮り直しなら、また来る


func hook_retake_done() -> void:
	if not _start.is_empty() and _start != _boxes():
		game.host_ev("walk_in", ["boxes", _start])
	if not _start_bowl.is_empty() and _start_bowl != _bowl_now():
		game.host_ev("walk_in", ["bowl", _start_bowl])


func hook_return_office() -> void:
	_gone_quiet()
	_by_take.clear()
	if not box.absent or not spare.absent:
		game.host_ev("walk_in", ["boxes", [false, false, 0]])
	if not bowl.absent:
		game.host_ev("walk_in", ["bowl", [false, 0]])


func _gone_quiet() -> void:
	_wait = -1.0
	if doll != null:
		game.host_ev("walk_in", ["clear"])


# 試写会で聞かれる事（features/excuse.gd）。写っていなければ空
func filmed(index: int) -> Dictionary:
	return _by_take.get(index, {}).get("note", {})


# ---- ホスト：人形を動かす ----

func _physics_process(delta: float) -> void:
	if not Net.is_host() or game.production == null or game.replaying:
		return
	if doll == null:
		if _wait >= 0.0 and _rolling() and not game.take_held() and int(game.beats.scene) == _scene:
			_wait -= delta
			if _wait < 0.0:
				_enter()
		return
	if _leaving:
		return
	if game.state not in [game.S.TAKE, game.S.COUNTDOWN]:
		_leave("left")               # 撮り終わった：置いて帰る
		return
	_watch_film(delta)
	if _flat_t > 0.0:
		_flat_t -= delta
		if _flat_t <= 0.0:
			game.host_ev("walk_in", ["pop"])
			game.host_ev("sfx", ["whoosh_soft", doll.global_position])
			_say_t = 0.35
			_said = -1
		return
	if _rolled_over():
		_squash()
		return
	_say_t -= delta
	var who := _nearest()
	if who == null:
		return
	var gap: float = _flat_gap(who.global_position)
	if _say_t <= 0.0:
		_say_t = randf_range(2.6, 3.6)
		var talk: Array = GUESTS[guest]["ask" if gap < ASK_AT + 0.4 else "chase"]
		var line: String = GUESTS[guest]["flat"] if _said < 0 else talk[_said % talk.size()]
		_said = maxi(_said, 0) + 1
		game.host_ev("walk_in", ["say", line])
	_send_t -= delta
	if _send_t <= 0.0:
		_send_t = SEND
		game.host_ev("walk_in", ["go", _step_to(who.global_position, gap), who.global_position + Vector3.UP * 1.1, doll.global_position, gap < ASK_AT + 0.25])


func _flat_gap(at: Vector3) -> float:
	return Vector2(at.x - doll.global_position.x, at.z - doll.global_position.z).length()


func _nearest() -> Node3D:
	var best: Node3D = null
	for p: Node3D in game.players.values():
		if best == null or _flat_gap(p.global_position) < _flat_gap(best.global_position):
			best = p
	return best


# 次に向かう所。前に壁や物があれば、横へよけて回り込む
func _step_to(target: Vector3, gap: float) -> Vector3:
	var here: Vector3 = doll.global_position
	var way := Vector3(target.x - here.x, 0, target.z - here.z)
	if gap <= ASK_AT:
		return here
	way = way.normalized()
	var ahead := minf(1.5, gap - ASK_AT * 0.8)
	var space := doll.get_world_3d().direct_space_state
	for deg: float in [0.0, 32.0, -32.0, 64.0, -64.0, 96.0, -96.0]:
		var dir := way.rotated(Vector3.UP, deg_to_rad(deg))
		var ray := PhysicsRayQueryParameters3D.create(here + Vector3(0, 0.55, 0), here + Vector3(0, 0.55, 0) + dir * (ahead + 0.35), 1)
		ray.exclude = [box.get_rid(), spare.get_rid(), bowl.get_rid()]
		if space.intersect_ray(ray).is_empty():
			return _on_floor(here + dir * ahead, here.y)
	return here


# 足元の床。屋上の役者に会いに来た時（出て来る高さが、役者と同じ高さ）も、地面まで見る（浅く見ると、空中を歩き続けた）
func _on_floor(at: Vector3, fallback: float) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.6, 0), at - Vector3(0, 6.0, 0), 1)
	var hit := game.film.get_world_3d().direct_space_state.intersect_ray(ray) as Dictionary
	return Vector3(at.x, float((hit.position as Vector3).y) if not hit.is_empty() else fallback, at.z)


# 軽トラのほうから走って来る。撮影カメラに、出て来た所が写らないように、写っていない側を選ぶ
func _enter() -> void:
	var who: Node3D = null
	for p: Node3D in game.players.values():
		if who == null or p.global_position.distance_to(_middle()) < who.global_position.distance_to(_middle()):
			who = p
	if who == null:
		return
	came = true
	signed = false
	_leaving = false
	_squashed.clear()
	_said = 0
	_send_t = 0.0
	_say_t = 2.4
	var here := who.global_position
	var out: Vector3 = game.truck.global_position - here
	out.y = 0.0
	var at := here + out.normalized() * FAR
	var cam: Camera3D = game.program_camera().view_cam
	for deg: float in [0.0, 35.0, -35.0, 70.0, -70.0, 110.0, -110.0, 150.0]:
		var way := out.normalized().rotated(Vector3.UP, deg_to_rad(deg))
		var ray := PhysicsRayQueryParameters3D.create(here + Vector3(0, 0.9, 0), here + Vector3(0, 0.9, 0) + way * FAR, 1)
		ray.exclude = [who.get_rid()]
		var hit := who.get_world_3d().direct_space_state.intersect_ray(ray)
		var reach: float = FAR if hit.is_empty() else (hit.position as Vector3).distance_to(ray.from) - 0.6
		var spot := here + way * reach
		if reach > 4.5 and not cam.is_position_in_frustum(spot + Vector3.UP):
			at = spot
			break
	game.host_ev("walk_in", ["in", _on_floor(at, here.y), here, _next])
	_note["guest"] = _next
	game.host_ev("walk_in", ["say", GUESTS[_next]["hello"]])


func _middle() -> Vector3:
	return game.actors_mid()


# 転がる大岩に追いつかれた（役者がつぶれるのと同じ条件。actor.gd の _rolled_over）
func _rolled_over() -> bool:
	var me: Vector3 = doll.global_position
	for p: Node3D in game.props.values():
		if p.absent or p.holder != 0 or (p.kind != "boulder" and _flow().role_of(p) != "bigrock"):
			continue
		var c: Vector3 = p.center_global()
		var r: float = maxf(p.half.x, maxf(p.half.y, p.half.z))
		var to_me := Vector3(me.x - c.x, 0.0, me.z - c.z)
		if to_me.length() > r + 0.3 or c.y - r > me.y + 1.0:
			_squashed.erase(p.pid)
			continue
		var v: Vector3 = p.linear_velocity
		if _squashed.has(p.pid) or Vector2(v.x, v.z).length() < FLAT_SPEED or p.angular_velocity.length() < FLAT_SPIN or v.dot(to_me) <= 0.0:
			continue
		_squashed[p.pid] = true
		return true
	return false


func _squash() -> void:
	_flat_t = FLAT_SEC
	if _seen_now() and _rolling() and not game.take_held():
		_note["flat"] = float(game.take_t)
		if not _note.has("at"):
			_note["at"] = float(game.take_t)
	game.host_ev("walk_in", ["flat"])
	game.host_ev("sfx", ["land", doll.global_position])


func _seen_now() -> bool:
	return _flow().notes != null and (_flow().notes._seen(doll.global_position + Vector3.UP * 0.8, RID()) or _flow().notes._seen(doll.global_position + Vector3.UP * 0.35, RID()))


func _watch_film(delta: float) -> void:
	if not _rolling() or game.take_held() or _note.has("at"):
		return
	if _seen_now():
		_seen += delta
		if _seen >= SEEN_SEC:
			_note["at"] = float(game.take_t)


func _leave(words_key: String) -> void:
	_leaving = true
	var here: Vector3 = doll.global_position
	var away: Vector3 = game.truck.global_position - here
	away.y = 0.0
	var at := _on_floor(here + doll.global_basis.z * 0.65, here.y)
	if guest == "ramen":
		if bowl.absent:
			host_bowl(at + Vector3.UP * 0.03, doll.rotation.y)
	elif box.absent:
		game.host_ev("walk_in", ["boxes", [true, false, _pick(), [at + Vector3.UP * 0.03, Quaternion(Vector3.UP, doll.rotation.y + 0.2), false]]])
	game.host_ev("walk_in", ["say", GUESTS[guest][words_key]])
	game.host_ev("walk_in", ["out", _on_floor(here + away.normalized() * maxf(away.length() - 2.0, 6.0), here.y)])


func hook_core_event(n: String, a: Array) -> void:
	if n == "absent":
		# 発注の更新は、品目全部の表示を戻す（main.gd）。来ていない荷物は、しまったままにする
		box.set_absent(not _shown[0])
		spare.set_absent(not _shown[1])
		bowl.set_absent(not _bowl_out)
	elif n == "burst" and Net.is_host() and doll != null and _flat_t <= 0.0 and not _leaving and not game.replaying and doll.global_position.distance_to(a[0]) < BLAST_NEAR:
		_squash()


# ---- F：サインする・荷物を開ける ----

func _near(me: Node3D) -> bool:
	return doll != null and not _leaving and not _flat and not game.replaying and me != null and me.global_position.distance_to(doll.global_position) < REACH and int(me.held) == 0 and not _aims_elsewhere(me)


# F で動く、ほかの物（送風機・怪獣など）を狙っている。その時の F は、その物が先（押したつもりが、サインになってしまうため）
func _aims_elsewhere(me: Node3D) -> bool:
	var at: Variant = me.get("target")
	return at is Node and at != box and at != bowl and game.has_method("is_action_prop") and game.is_action_prop(at)


func _mine(me: Node) -> bool:
	return not game.replaying and me != null and (int(me.held) == box.pid or (int(me.held) == 0 and me.target == box)) and not box.absent


func _my_bowl(me: Node) -> bool:
	return not game.replaying and me != null and (int(me.held) == bowl.pid or (int(me.held) == 0 and me.target == bowl)) and not bowl.absent and _bites < Ramen.BITES


func hook_f(me: Node) -> bool:
	if _near(me):
		h_sign.rpc_id(1)
		return true
	if _mine(me):
		h_open.rpc_id(1)
		return true
	if _my_bowl(me):
		h_eat.rpc_id(1)
		return true
	return false


func hook_hud(me: Node, _label: String, _keys: String) -> Dictionary:
	if _near(me):
		return {"keys": GUESTS[guest]["key"]}
	if _mine(me):
		return {"keys": "F 荷物を開ける"}
	if _my_bowl(me):
		return {"keys": "F 食べる"}
	return {}


@rpc("any_peer", "call_local", "reliable")
func h_sign() -> void:
	var who: Node3D = game.players.get(Net.sender())
	if not Net.is_host() or who == null or doll == null or _leaving or _flat_t > 0.0 or game.replaying:
		return
	if who.global_position.distance_to(doll.global_position) > REACH + 0.6:
		return
	signed = true
	if not _note.is_empty():
		_note["signed"] = true
	game.host_ev("sfx", ["pickup", doll.global_position])
	_leave("thanks")


@rpc("any_peer", "call_local", "reliable")
func h_open() -> void:
	var who: Node3D = game.players.get(Net.sender())
	if not Net.is_host() or who == null or box.absent or game.replaying or game.state not in [game.S.PREP, game.S.TAKE, game.S.RESULT]:
		return
	if who.global_position.distance_to(box.global_position) > 5.0:
		return
	if box.holder != 0:
		game.host_release(box)
	var at := _on_floor(box.global_position, box.global_position.y)
	var item: Node3D = game.props.get(_inside)
	if item == null:
		item = spare
	var up: float = maxf(item.half.y - item.center.y, 0.0) + 0.04
	game.host_ev("walk_in", ["open", item.pid, at])
	game.host_ev("walk_in", ["boxes", [false, _shown[1] or item == spare, 0, [], [at + Vector3.UP * up, Quaternion(Vector3.UP, who.aim_yaw + 0.3), false], item.pid]])
	game.host_ev("sfx", ["whoosh", at])


# ラーメンを、ひと口食べる。うれしい顔になる。3口で、丼だけになる
@rpc("any_peer", "call_local", "reliable")
func h_eat() -> void:
	var who: Node3D = game.players.get(Net.sender())
	if not Net.is_host() or who == null or bowl.absent or game.replaying or _bites >= Ramen.BITES or who.global_position.distance_to(bowl.global_position) > 5.0:
		return
	game.host_ev("walk_in", ["eat", who.peer_id, _bites + 1])
	game.host_ev("sfx", ["whoosh_soft", bowl.global_position])


# 荷物の中身：大岩に追われる台本なら、予備の大岩。ほかは、会社に置いてきた、手で持てる物
func _pick() -> int:
	for row: Dictionary in game.beats.list():
		if str(row.get("rule", "")) == "chase" and spare.absent:
			return int(spare.pid)
	var left: Array = []
	for pid: int in _flow()._home_layout:
		var p: Node3D = game.props.get(pid)
		if p == null or p.absent or p.immovable or p.holder != 0 or p.rider_of != 0 or p.stored_in != 0 or p.mass > 12.0 or p.half.length() > 0.8:
			continue
		if p.global_position.distance_to(_middle()) > 30.0:
			left.append(pid)
	return int(left.pick_random()) if not left.is_empty() else int(spare.pid)


# ---- 全員の画面 ----

func hook_events() -> Array:
	return ["walk_in"]


func hook_rec_events() -> Array:
	return ["walk_in"]


var _shown := [false, false, 0]      # 荷物・予備の大岩が出ているか、荷物の中身


func _boxes() -> Array:
	return [_shown[0], _shown[1], _inside]


# ラーメンの様子：[出ているか, 何口食べたか]
var _bowl_out := false


func _bowl_now() -> Array:
	return [_bowl_out, _bites]


# 手付かずのラーメンを、ここに出す（ホスト）
func host_bowl(at: Vector3, yaw := 0.0) -> void:
	game.host_ev("walk_in", ["bowl", [true, 0], [at, Quaternion(Vector3.UP, yaw), false]])


func _put_bowl(b: Array, at: Array = []) -> void:
	_bowl_out = bool(b[0])
	_bites = int(b[1])
	bowl.set_absent(not _bowl_out)
	Ramen.eat(bowl, _bites)
	if Net.is_host() and not game.replaying and not at.is_empty():
		bowl.restore(at)
		bowl.reset_physics_interpolation()


func hook_event(_n: String, a: Array) -> void:
	match str(a[0]):
		"in":
			_drop_doll()
			guest = str(a[3]) if a.size() > 3 else "parcel"
			_slip_name.text = GUESTS[guest]["name"]
			doll = Onlooker.new()
			doll.process_priority = -1          # 先に自分の姿勢を作らせてから、つぶす（下の _process）
			add_child(doll)
			doll.setup(GUESTS[guest]["body"])
			doll._size = TALL
			for mi: Node in doll.find_children("*", "MeshInstance3D", true, false):
				if mi.name == "Shade":
					(mi as MeshInstance3D).visible = false
				else:
					(mi as MeshInstance3D).layers = 1          # 映画に写る人なので、ふつうの層に。影も落とす
					(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var way: Vector3 = (a[2] as Vector3) - (a[1] as Vector3)
			doll.global_transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), a[1])
			doll.pace = RUSH
			doll.goal = a[1]
			doll.watch = a[2]
			_leaving = false
			_flat = false
			_thin = 1.0
			_thin_v = 0.0
			if guest == "ramen":
				_tray = Ramen.tray()
				_tray_at = Vector3.INF
				doll.add_child(_tray)
		"go":
			if doll != null and not _flat:
				if doll.global_position.distance_to(a[3]) > 0.9:
					doll.global_position = a[3]
				doll.goal = a[1]
				doll.watch = a[2]
				if bool(a[4]) and float(doll._point_t) < 0.0:
					doll.point_at(a[2])          # 紙を差し出す
		"say":
			_say(str(a[1]))
		"flat":
			_flat = true
			if doll != null:
				doll.goal = doll.global_position
				_puff(doll.global_position)
		"pop":
			_flat = false
			_thin_v = 9.0
			if doll != null:
				doll.hop()
		"out":
			_leaving = true
			if doll != null:
				doll.gone.connect(_drop_doll)
				doll.leave(a[1])
		"bowl":
			_put_bowl(a[1], a[2] if a.size() > 2 else [])
		"eat":
			_put_bowl([true, int(a[2])])
			var who: Node3D = game.players.get(int(a[1]))
			if who != null and who.vis.has_method("set_face"):
				who.vis.set_face("happy")
		"clear":
			_drop_doll()
		"open":
			_puff(a[2])
			_pop_item(game.props.get(int(a[1])))
		"boxes":
			_put_boxes(a[1])


# 荷物の様子：[荷物が出ているか, 予備の大岩が出ているか, 中身, 荷物の置き方, 出てきた物の置き方, 出てきた物]
func _put_boxes(b: Array) -> void:
	_shown = [bool(b[0]), bool(b[1]), int(b[2])]
	_inside = int(b[2])
	box.set_absent(not _shown[0])
	spare.set_absent(not _shown[1])
	if not Net.is_host() or game.replaying:
		return
	if b.size() > 3 and not (b[3] as Array).is_empty():
		box.restore(b[3])
		box.reset_physics_interpolation()
	if b.size() > 5 and game.props.has(int(b[5])):
		game.props[int(b[5])].restore(b[4])
		game.props[int(b[5])].reset_physics_interpolation()


# 箱から出た物が、小さい所からふくらむ（行きすぎて、戻る）
func _pop_item(p: Node3D) -> void:
	if p == null or p.visual == null:
		return
	var v: Node3D = p.visual
	var full: Vector3 = v.scale
	v.scale = full * 0.15
	var t := create_tween()
	t.tween_property(v, "scale", full * Vector3(0.82, 1.3, 0.82), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(v, "scale", full * Vector3(1.16, 0.84, 1.16), 0.11)
	t.tween_property(v, "scale", full, 0.16)


func _puff(at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 3:
		var dust: Node3D = Dust.new()
		game.add_child(dust)
		dust.global_position = at + Vector3(0, 0.1, 0)
		dust.burst(Vector3(sin(i * TAU / 3.0), 0.25, cos(i * TAU / 3.0)), 1.1)


func _drop_doll() -> void:
	if doll != null and is_instance_valid(doll):
		doll.queue_free()
	doll = null
	_tray = null
	_flat = false


func _process(delta: float) -> void:
	if _talk_t > 0.0:
		_talk_t -= delta
		if _talk_t <= 0.0 or game.audience:        # 試写会が始まったら、残さない
			_talk_t = 0.0
			_slip.visible = false
	if doll == null or not is_instance_valid(doll) or doll.get("_sk") == null or doll.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	# つぶれ：一気に平たく。戻る時は、伸びすぎてから、おさまる
	if _flat:
		_thin = move_toward(_thin, 0.09, delta * 14.0)
	else:
		_thin_v += ((1.0 - _thin) * 210.0 - _thin_v * 15.0) * delta
		_thin = clampf(_thin + _thin_v * delta, 0.05, 1.5)
	var wide := lerpf(1.5, 1.0, clampf(_thin, 0.0, 1.0)) if _thin < 1.0 else 1.0 / sqrt(_thin)
	doll._sk.scale *= Vector3(wide, _thin, wide)
	if _tray != null:
		_hang_tray(delta)


# 岡持ちは、手からまっすぐ下がる。走り出し・止まる時に、遅れて振れる。つぶれても、岡持ちだけは無事に立っている
func _hang_tray(delta: float) -> void:
	var arm: Transform3D = doll._sk.get_bone_global_pose(Onlooker.FARM_R)
	var hand: Vector3 = doll._sk.global_transform * (arm * Vector3(0, -float(doll._d.arm.y), 0))
	hand.y = maxf(hand.y, doll.global_position.y + 0.455)
	if _tray_at == Vector3.INF:
		_tray_at = hand
	var speed := (hand - _tray_at) / maxf(delta, 0.001)
	var push := doll.global_basis.inverse() * ((speed - _tray_speed) / maxf(delta, 0.001)).limit_length(30.0)
	_tray_speed = _tray_speed.lerp(speed, minf(1.0, delta * 14.0))
	_tray_at = hand
	_tray_v += (-_tray_swing * 95.0 - _tray_v * 7.0 + Vector2(push.z, -push.x) * 0.22) * delta
	_tray_swing = (_tray_swing + _tray_v * delta).limit_length(0.6)
	_tray.global_position = hand
	_tray.rotation = Vector3(_tray_swing.x, 0.0, _tray_swing.y)
	_tray.scale = Vector3.ONE


# 伝票の紙に書いて見せる。ぱっと出て、少し行きすぎてから、おさまる
func _say(text: String) -> void:
	words = text
	_talk_t = 2.4
	_slip_text.text = text
	_slip.visible = not game.replaying
	_slip.reset_size()
	_slip.pivot_offset = _slip.size * 0.5
	if _slip_tween != null:
		_slip_tween.kill()
	_slip.scale = Vector2(0.86, 0.6)
	_slip_tween = create_tween()
	_slip_tween.tween_property(_slip, "scale", Vector2(1.04, 1.1), 0.09)
	_slip_tween.tween_property(_slip, "scale", Vector2.ONE, 0.1)


# 試写会で止まっている間は、人形も止める（features/excuse.gd）
func hold_still(on: bool) -> void:
	if doll != null and is_instance_valid(doll):
		doll.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


# ---- 途中から入った人・見返し ----

func hook_sync(who: int) -> void:
	if not Net.is_host() or who == Net.my_id():
		return
	game.ev.rpc_id(who, "walk_in", ["boxes", _boxes()])
	game.ev.rpc_id(who, "walk_in", ["bowl", _bowl_now()])
	if doll != null and not _leaving:
		game.ev.rpc_id(who, "walk_in", ["in", doll.global_position, doll.watch, guest])


func hook_playback(on: bool) -> void:
	if not Net.is_host():
		return
	game.host_ev("walk_in", ["clear"])
	if not on:
		game.host_ev("walk_in", ["boxes", _live])
		game.host_ev("walk_in", ["bowl", _live_bowl])
		return
	# いま流すテイクの始まりの、荷物の様子にしておく（途中の出入りは、録画の合図で動く）
	_live = _boxes()
	_live_bowl = _bowl_now()
	var was: Array = [false, false, 0]
	var was_bowl: Array = [false, 0]
	for index: int in _by_take:
		if index < (game._take_data as Array).size() and is_same(game._take_data[index], game._replay):
			was = _by_take[index]["boxes"]
			was_bowl = _by_take[index].get("bowl", [false, 0])
	game.host_ev("walk_in", ["boxes", was])
	game.host_ev("walk_in", ["bowl", was_bowl])
