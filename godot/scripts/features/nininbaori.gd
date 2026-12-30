extends Node
## 二人羽織（特大どてら）：1着の中に、2人で入る。安い映画なので、大男の役者を雇うかわりに、2人で1人をやる。
##   ・前の人：顔と足。歩く・走る・跳ぶ・表情はそのまま。手は布の中なので、物は持てない
##   ・後ろの人：両手。物を持つ・動かすのはいつもと同じ操作。足は無い（前の人に付いて行く）。前は布で、襟のすき間からしか見えない
##   ・着る：どてらを持って F。人（仲間・雇った役者）を見ていれば、その人に着せる。見ていなければ、自分が着る
##   ・入る：手ぶらで、着ている人を見て F。後ろにもぐりこむ
##   ・出る：後ろの人は F。前の人が脱ぐ・外すのは、ハーネスと同じ（真下を見て左クリック・着ている人を見て左クリック）
##   ・食べる：後ろの人がどんぶりを口もとへ持って来たら、前の人が F。勢いよく来ると、顔に当たる
## だれがどこに入っているかは、ホストが決めて全員に送る（"nini"。本番中は記録に残り、見返しでも着ている）。
## 後ろの人の場所は、どの画面でも、前の人の見えている体から決める（scripts/nini_ride.gd）。見た目は scripts/nini_look.gd
##
## 着ぐるみは2種類（kind_of()）。どてら（"nini"）のほかに、恐竜（"kyoryu"）：
##   ・前の人：前足と口。左クリックでつかんだ物は、口でくわえる。手ぶらの F で「がおー」
##   ・後ろの人：後ろ足としっぽ。左クリックでしっぽを振る。見えるのは、足もとと、おしりのチャックのすき間だけ
##   ・2人とも自分の足で歩く。間は、伸び縮みする布でつながっている（scripts/kyoryu.gd。見た目は scripts/kyo_look.gd）
const Prop := preload("res://scripts/prop.gd")
const Ride := preload("res://scripts/nini_ride.gd")
const Look := preload("res://scripts/nini_look.gd")
const Ramen := preload("res://scripts/ramen_bowl.gd")
const Kyoryu := preload("res://scripts/kyoryu.gd")
const KyoLook := preload("res://scripts/kyo_look.gd")

const HOME := [["nini", Vector3(68.65, 0.05, 19.65), 0.2], ["kyoryu", Vector3(67.0, 0.05, 20.3), 0.5]]
const LOOK_REACH := 3.4
const DOWN_PITCH := -1.0             # これより下を見ていたら、自分のどてらを見ている
const MOUTH_REACH := 0.46            # 丼のふちが、口からこれより近ければ食べられる（m）
const FACE_NEAR := 0.13              # 持っている物の面が、顔からこれより近ければ、当たっている（m）
const FACE_FAST := 1.6               # その時の速さが、これより速ければ「べちゃ」（m/秒）
const STUCK_SEC := 5.0               # 顔に麺が乗っている秒
const AIM_STEP := 0.1                # 後ろの人の向きを、記録に残す間かく（秒）

var game: Node
var parts: Array = []                # 着ぐるみ（物）。[どてら, 恐竜]
var dino: RefCounted                 # 恐竜の、動きの決まり（kyoryu.gd）
var pairs: Dictionary = {}           # 着ている着ぐるみ：物のID → [前の人, 後ろの人]（正＝参加者の番号 / 負＝−(役の番号+1) / 0＝いない）
var _before_take := {}
var _live := {}
var _playback := false
var _looks: Dictionary = {}          # 物のID → 見た目（nini_look.gd）
var _dressed: Dictionary = {}        # 体を減らしてある見た目（CastVisual）→ "front"・"back"
var _aims: Dictionary = {}           # 見返しの間の、後ろの人の向き：番号 → [上下, 左右, 持っている物]
var _smooth: Dictionary = {}         # なめらかにした、後ろの人の向き：番号 → Quaternion
var _exempt: Dictionary = {}         # 前の人に当たらないようにしてある物：物のID → [物, 前の人の体]
var _aim_t := 0.0
var _face_wait := 0.0
var _last_prop: Dictionary = {}      # 物のID → 前のコマの場所
var _stuck: Array = []               # 顔に乗っている麺 [[節, 残り秒], ...]
var _fp_before := false              # 入る前に、一人称だったか
var _inside := false                 # 自分が後ろに入っているか（どてら）
var _stooping := false               # 　　　　　　　　　　　　（恐竜）


func setup() -> void:
	process_priority = 20                 # 体・腕・カメラが決まってから、どてらを重ねる
	process_physics_priority = 12         # 人が歩いたあとで、2人の間の布を引っぱる
	dino = Kyoryu.new(self)
	for row: Array in HOME:
		parts.append(_spawn(row[0], row[1], float(row[2])))
	if Net.is_host() and game.production != null:
		for p: RigidBody3D in parts:
			game.production._home_layout[p.pid] = p.get_state()


func _spawn(kind: String, pos: Vector3, yaw: float) -> RigidBody3D:
	var p: RigidBody3D = Prop.new()
	p.kind = kind
	p.label = "特大どてら（2人用）" if kind == "nini" else "恐竜の着ぐるみ（2人用）"
	p.mass = 2.0 if kind == "nini" else 5.0
	var root: Node3D = Look.folded() if kind == "nini" else KyoLook.folded()
	p.visual = root
	p.add_child(root)
	# 恐竜は骨で丸めてあるので、メッシュの箱（立った形）は使えない
	var box: AABB = game.stage.merged_aabb(root) if kind == "nini" else KyoLook.FOLD
	p.center = box.get_center()
	p.half = box.size * 0.5
	p.hold_min = maxf(1.1, p.half.z + 0.95)
	game.stage._shape(p, box.get_center(), box.size * 0.97, false)
	return game.stage._register(p, pos, yaw)


# ---- 人 ----

func body_of(who: int) -> Node3D:
	if who > 0:
		return game.players.get(who)
	var i := -who - 1
	return game.actors[i] if who < 0 and i < (game.actors as Array).size() else null


# 見えている体（試写会の間は、班の人のかわりの人形）
func shown(who: int) -> Node3D:
	if who > 0 and bool(game.replaying) and (game.replay_doubles as Dictionary).has(who):
		return game.replay_doubles[who]
	return body_of(who)


func suit_of(who: int) -> int:
	for pid: int in pairs:
		if int(pairs[pid][0]) == who or int(pairs[pid][1]) == who:
			return pid
	return 0


func is_front(who: int) -> bool:
	var pid := suit_of(who)
	return who != 0 and pid != 0 and int(pairs[pid][0]) == who


func is_back(who: int) -> bool:
	var pid := suit_of(who)
	return who != 0 and pid != 0 and int(pairs[pid][1]) == who


# 着ぐるみの種類（"nini"＝どてら / "kyoryu"＝恐竜。着ていなければ ""）
func kind_of(pid: int) -> String:
	var p: RigidBody3D = game.props.get(pid)
	return str(p.kind) if p != null else ""


func in_dino(who: int) -> bool:
	return kind_of(suit_of(who)) == "kyoryu"


func partner(who: int) -> int:
	var pid := suit_of(who)
	if pid == 0:
		return 0
	return int(pairs[pid][1]) if int(pairs[pid][0]) == who else int(pairs[pid][0])


func _flat(body: Node3D) -> bool:
	return body.is_flat() if body.has_method("is_flat") else float(body.get("down")) > 0.0


func _usable() -> bool:
	return game.production != null and not game.replaying and game.state in [game.S.PREP, game.S.COUNTDOWN, game.S.TAKE]


func _looked(me: Node) -> int:
	var harness: Node = game.hooks.feature("harness")
	return int(harness.looked(me, false)) if harness != null else 0


# ---- 自分の操作 ----

func action(me: Node, click: bool) -> Dictionary:
	if me == null or int(me.operating) != 0 or not _usable():
		return {}
	var mine := int(me.peer_id)
	var held: Node = game.props.get(me.held) if int(me.held) != 0 else null
	if is_back(mine):
		if click:
			return {"do": "tail"} if in_dino(mine) else {}
		return {"do": "leave"}
	if is_front(mine):
		if click:
			if float(me.aim_pitch) <= DOWN_PITCH and held == null:
				return {"do": "strip", "pid": suit_of(mine)}
			return {} if in_dino(mine) else {"do": "none"}          # 恐竜は、口で物をつかめる
		if in_dino(mine):
			return {"do": "roar"} if held == null else {}
		return {"do": "eat"} if _bowl_near(mine) else {}
	if click:
		if held != null:
			return {}
		var worn := _looked(me)
		return {"do": "strip", "pid": suit_of(worn), "other": true} if worn != 0 and is_front(worn) and int(pairs[suit_of(worn)][1]) == 0 else {}
	if held != null:
		if held not in parts:
			return {}
		var to := _looked(me)
		return {"do": "wear", "pid": int(held.pid), "who": to if to != 0 else mine, "other": to != 0}
	var who := _looked(me)
	if who != 0 and is_front(who) and int(pairs[suit_of(who)][1]) == 0:
		return {"do": "enter", "pid": suit_of(who)}
	return {}


func hook_f(me: Node) -> bool:
	var act := action(me, false)
	match str(act.get("do", "")):
		"wear":
			h_wear.rpc_id(1, int(act["pid"]), int(act["who"]))
		"enter":
			h_enter.rpc_id(1, int(act["pid"]))
		"leave":
			h_leave.rpc_id(1)
		"eat":
			h_eat.rpc_id(1)
		"roar":
			h_roar.rpc_id(1)
		_:
			return false
	return true


func hook_click(me: Node) -> bool:
	var act := action(me, true)
	match str(act.get("do", "")):
		"strip":
			h_strip.rpc_id(1, int(act["pid"]))
		"tail":
			h_tail.rpc_id(1)
		"none":
			pass
		_:
			return false
	return true


func hook_right_click(me: Node) -> bool:
	return me != null and is_front(int(me.peer_id)) and not in_dino(int(me.peer_id))


func hook_hud(me: Node, label: String, _keys: String) -> Dictionary:
	if game.replaying:
		return {}
	var mine := int(me.peer_id)
	if is_back(mine) and in_dino(mine):
		return {"label": "", "keys_all": "左クリック しっぽを振る ／ F 恐竜から出る"}
	if is_back(mine):
		var held := int(me.held) != 0
		var out := {"keys_all": ("左クリック 置く" if held else "左クリック つかむ") + " ／ F どてらから出る"}
		if held or label != "":
			out["label"] = "なにか"                 # 布の中からは、何なのか見えない
		return out
	var act := action(me, false)
	var big := kind_of(int(act.get("pid", 0))) == "kyoryu"
	var named := "恐竜" if big else "どてら"
	match str(act.get("do", "")):
		"wear":
			var put: String = "\n" + str(game.hold_hint())
			if bool(act["other"]):
				return {"label": "人", "keys_all": "F %sを着せる" % named + put}
			return {"keys_all": "F %sを着る" % named + put}
		"enter":
			return {"label": named, "keys_all": "F 後ろに入る（%s）\n左クリック 脱がせる" % ("後ろ足としっぽの係" if big else "両手の係")}
		"eat":
			return {"keys_all": "F 食べる"}
		"roar":
			return {"keys_all": "F がおー\n真下を見て左クリック　恐竜を脱ぐ" if label == "" else "F がおー ／ 左クリック くわえる"}
	if is_front(mine) and not in_dino(mine):
		return {"keys_all": "真下を見て左クリック　どてらを脱ぐ"}
	return {}


# 前の人は、手が布の中（ホスト。h_grab の途中で呼ばれるので、頼んだ人が分かる）
func hook_grab_block(_p: Node) -> String:
	if pairs.is_empty() or not Net.is_host():
		return ""
	if in_dino(Net.sender()):
		return "手は、着ぐるみの中で使えない" if is_back(Net.sender()) else ""
	return "手は、どてらの中で使えない" if is_front(Net.sender()) else ""


# ---- ホスト：決める ----

func _host_ok() -> bool:
	return Net.is_host() and not _playback and _usable()


func _say(who: int, text: String) -> void:
	if who > 0:
		game.ev.rpc_id(who, "toast", [text, 0])


@rpc("any_peer", "call_local", "reliable")
func h_wear(pid: int, who: int) -> void:
	var from := Net.sender()
	var p: RigidBody3D = game.props.get(pid)
	var body := body_of(who)
	var me: Node3D = game.players.get(from)
	if not _host_ok() or p == null or p not in parts or int(p.holder) != from or pairs.has(pid) or body == null or me == null or suit_of(who) != 0:
		return
	if who != from and me.global_position.distance_to(body.global_position) > LOOK_REACH + 1.5:
		return
	if who > 0:
		if int(body.operating) != 0 or body.vehicle_riding():
			return
		var had: RigidBody3D = game._held_by(who)
		if had != null:
			game.host_release(had)
	game.host_release(p)
	host_wear(p, who)
	if str(p.kind) == "kyoryu":
		_say(from, "だれかがもう1人、後ろに入ると、後ろ足としっぽが動く")
		return
	_say(from, "だれかがもう1人、後ろに入ると、手が使える" if who == from else "もう1人が後ろに入ると、手が使える（その人を見て F）")


func host_wear(p: RigidBody3D, who: int) -> void:
	pairs[int(p.pid)] = [who, 0]
	_park(p)
	_changed("wear", who)


@rpc("any_peer", "call_local", "reliable")
func h_enter(pid: int) -> void:
	var from := Net.sender()
	var me: Node3D = game.players.get(from)
	if not _host_ok() or not pairs.has(pid) or me == null or int(pairs[pid][1]) != 0 or suit_of(from) != 0 or game._held_by(from) != null:
		return
	var body := body_of(int(pairs[pid][0]))
	if body == null or _flat(body) or me.vehicle_riding() or me.global_position.distance_to(body.global_position) > LOOK_REACH + 1.5:
		return
	host_enter(pid, from)
	if kind_of(pid) == "kyoryu":
		_say(from, "あなたは後ろ足としっぽ。前の人の足に合わせて歩こう")
		_say(int(pairs[pid][0]), "あなたは前足と口。「せーの」で一緒に歩こう")
		return
	_say(from, "あなたは両手。前の人の声をたよりに動かそう")
	_say(int(pairs[pid][0]), "あなたは顔と足。手は、後ろの人に声で頼もう")


func host_enter(pid: int, who: int) -> void:
	pairs[pid] = [int(pairs[pid][0]), who]
	_changed("enter", int(pairs[pid][0]))


@rpc("any_peer", "call_local", "reliable")
func h_leave() -> void:
	var from := Net.sender()
	if _host_ok() and is_back(from):
		host_leave(suit_of(from))


func host_leave(pid: int) -> void:
	var who := int(pairs[pid][1])
	var had: RigidBody3D = game._held_by(who) if who != 0 else null
	if had != null:
		game.host_release(had)
	pairs[pid] = [int(pairs[pid][0]), 0]
	_changed("leave", int(pairs[pid][0]))


@rpc("any_peer", "call_local", "reliable")
func h_tail() -> void:
	var from := Net.sender()
	if _host_ok() and is_back(from) and in_dino(from) and not _flat(game.players[from]):
		dino.host_swing(suit_of(from))


@rpc("any_peer", "call_local", "reliable")
func h_roar() -> void:
	var from := Net.sender()
	if _host_ok() and is_front(from) and in_dino(from):
		dino.host_roar(suit_of(from))


@rpc("any_peer", "call_local", "reliable")
func h_strip(pid: int) -> void:
	var from := Net.sender()
	var me: Node3D = game.players.get(from)
	if not _host_ok() or not pairs.has(pid) or me == null:
		return
	var body := body_of(int(pairs[pid][0]))
	if int(pairs[pid][0]) != from and (int(pairs[pid][1]) != 0 or (body != null and me.global_position.distance_to(body.global_position) > LOOK_REACH + 1.5)):
		return
	host_strip(pid)


# 脱ぐ（ホスト）。畳んだどてらが、その人の前に落ちる
func host_strip(pid: int) -> void:
	var p: RigidBody3D = game.props.get(pid)
	if int(pairs[pid][1]) != 0:
		var had: RigidBody3D = game._held_by(int(pairs[pid][1]))
		if had != null:
			game.host_release(had)
	var who := int(pairs[pid][0])
	var body := body_of(who)
	pairs.erase(pid)
	if p != null:
		p.set_absent(false)
		var at: Vector3 = p.global_position
		var yaw := 0.0
		if body != null:
			var front: Vector3 = (body.vis as Node3D).global_basis.z
			front.y = 0.0
			at = body.global_position + Vector3(0, 0.8, 0) + front.normalized() * 0.7
			yaw = atan2(front.x, front.z)
		elif at.y < -20.0 and game.production != null:
			at = (game.production._home_layout.get(pid, [at]) as Array)[0]
		p.restore([at, Quaternion(Vector3.UP, yaw), false])
		p.sleeping = false
	_changed("strip", who)


func _park(p: RigidBody3D) -> void:
	p.set_absent(true)
	if Net.is_host():
		p.linear_velocity = Vector3.ZERO
		p.angular_velocity = Vector3.ZERO
		p.global_position = Vector3(float(p.pid) * 3.0, -60.0, 9.0)


# ---- 食べる・顔に当たる ----

# 後ろの人が、前の人の口もとへ持って来ている丼（無ければ null）
func _bowl_near(front: int) -> RigidBody3D:
	var back := partner(front)
	var body := body_of(front)
	if back <= 0 or body == null:
		return null
	var held := int(game.players[back].held) if game.players.has(back) else 0
	var p: RigidBody3D = game.props.get(held)
	if p == null or str(p.kind) != "ramen" or p.absent or _bites() >= Ramen.BITES:
		return null
	var rim: Vector3 = p.global_transform * Vector3(0, Ramen.TALL, 0)
	return p if rim.distance_to(Look.face_at(body.vis)[0]) < MOUTH_REACH else null


func _walk() -> Node:
	return game.hooks.feature("walk_ins")


func _bites() -> int:
	return int(_walk()._bites) if _walk() != null else 0


@rpc("any_peer", "call_local", "reliable")
func h_eat() -> void:
	var from := Net.sender()
	if _host_ok() and is_front(from):
		host_eat(from)


func host_eat(who: int) -> void:
	var p := _bowl_near(who)
	if p == null:
		return
	game.host_ev("walk_in", ["eat", who, _bites() + 1])
	game.host_ev("nini_do", ["eat", who, false])
	game.host_ev("sfx", ["whoosh_soft", p.global_position])


# 持っている物が、勢いよく前の人の顔に来たか（ホスト）
func _watch_face(delta: float) -> void:
	_face_wait = maxf(_face_wait - delta, 0.0)
	for pid: int in pairs:
		if kind_of(pid) != "nini":
			continue
		var back := int(pairs[pid][1])
		var body := body_of(int(pairs[pid][0]))
		var pl: Node3D = game.players.get(back)
		if back == 0 or body == null or pl == null or int(pl.held) == 0:
			_last_prop.erase(pid)
			continue
		var p: RigidBody3D = game.props.get(pl.held)
		if p == null:
			continue
		var face: Vector3 = (Look.face_at(body.vis)[1] as Vector3)
		var local: Vector3 = p.global_transform.affine_inverse() * face - (p.center as Vector3)
		var off: Vector3 = local - local.clamp(-(p.half as Vector3), p.half)
		# 顔から見た、物の近づく速さ
		var seen: Vector3 = p.global_transform * (p.center as Vector3) - face
		var before: Array = _last_prop.get(pid, [int(pl.held), seen])
		var closing := ((before[1] as Vector3).length() - seen.length()) / maxf(delta, 0.0001) if int(before[0]) == int(pl.held) else 0.0
		_last_prop[pid] = [int(pl.held), seen]
		if off.length() < FACE_NEAR and closing > FACE_FAST and _face_wait <= 0.0:
			_face_wait = 1.4
			var wet: bool = str(p.kind) == "ramen" and _bites() < Ramen.BITES
			game.host_ev("nini_do", ["face", int(pairs[pid][0]), wet])
			game.host_ev("sfx", ["bump" if not wet else "thump", face])
			if wet:
				game.host_ev("walk_in", ["eat", 0, _bites() + 1])        # こぼれた分だけ減る


func _show_do(what: String, who: int, wet: bool) -> void:
	var body := shown(who)
	if body == null:
		return
	var vis: Node3D = body.vis
	var look: Node3D = _looks.get(suit_of(who))
	match what:
		"eat":
			vis.set_face("happy")
			if look != null:
				look.bump(1.1)
		"face":
			vis.set_face("shock")
			if look != null:
				look.bump(2.2)
			if wet:
				_noodles(vis)
		"wear", "enter", "leave", "strip":
			if look != null:
				look.bump(2.6 if what in ["wear", "enter"] else 1.6)
		"tail":
			Sfx.play("whoosh", vis.global_position + Vector3(0, 0.7, 0))
			if look != null:
				look.swing(1.0 if wet else -1.0)
		"roar":
			Sfx.play("roar", vis.global_position + Vector3(0, 2.0, 0))
			vis.set_face("shock")
			if look != null:
				look.roar()
			dino.scare(who)
		"snap":
			vis.set_face("shock")
			if look != null:
				look.bump(3.4)
				look.startle()
			if not game.replaying and pairs.has(suit_of(who)):
				dino.snap(suit_of(who))
	if what in ["eat", "face", "roar", "snap"] and body.get("_face_t") != null:
		body._face_t = 2.2


# 顔に、麺となるとが乗る。しばらくして、ずり落ちる
func _noodles(vis: Node3D) -> void:
	var skel: Skeleton3D = vis.skel
	var bone := skel.find_bone("HEAD")
	if bone < 0:
		bone = skel.find_bone("BODY")
	var hook := BoneAttachment3D.new()
	hook.bone_name = skel.get_bone_name(bone)
	skel.add_child(hook)
	var heap := Node3D.new()
	heap.top_level = true
	hook.add_child(heap)
	# 頭の上に引っかかって、顔の前に垂れる麺。1本ずつ、長さ・うねり・落ち始める時刻を変える
	for i in 11:
		var x := (float(i) - 5.0) * 0.040 + 0.012 * sin(i * 2.3)
		var lace := _strand(x, 0.30 + 0.17 * absf(sin(i * 1.9 + 0.6)), i)
		lace.set_meta("late", 0.25 * float((i * 4) % 11) / 1.6)
		heap.add_child(lace)
	var naruto: MeshInstance3D = Ramen._disc(0.052, 0.015, Color("fbf4ea"), 0.8)
	naruto.position = Vector3(0.085, 0.10, 0.065)
	naruto.rotation = Vector3(PI * 0.5 - 0.12, 0.18, 0.1)
	naruto.set_meta("late", 2.2)
	heap.add_child(naruto)
	var curl: MeshInstance3D = Ramen._ring(0.024, 0.0058, Color("ea7f98"))
	curl.position.y = 0.0085
	naruto.add_child(curl)
	_stuck.append([hook, heap, vis, 0.0])


# 麺1本：頭のてっぺんの後ろから、顔の丸みに沿って垂れる、うねったひも（原点＝顔のまん中の表）
static var _noodle: StandardMaterial3D
static func _strand(x: float, long: float, seed_: int) -> MeshInstance3D:
	if _noodle == null:
		_noodle = StandardMaterial3D.new()
		_noodle.albedo_color = Color("f0d27c")
		_noodle.roughness = 0.42
		_noodle.rim_enabled = true
		_noodle.rim = 0.35
	var path: Array = []
	var parts := 26
	for k in parts + 1:
		var t := float(k) / parts
		var y := 0.24 - long * t
		var wave := 0.016 * sin(t * 15.0 + seed_ * 1.7) * (0.35 + t)
		var px := x + wave + 0.02 * t * sin(seed_ * 3.1)
		# 顔の丸み：横へ行くほど後ろ。上のはしは、頭の上へ乗る
		var pz := 0.030 - 0.9 * px * px + 0.010 * sin(t * 11.0 + seed_) - 0.30 * pow(maxf(0.0, 0.22 - t), 1.3) + 0.008 * float(seed_ % 3)
		path.append(Vector3(px, y, pz))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 7
	for k in path.size():
		var along: Vector3 = ((path[mini(k + 1, parts)] as Vector3) - (path[maxi(k - 1, 0)] as Vector3)).normalized()
		var side := along.cross(Vector3.BACK).normalized()
		var up := side.cross(along)
		var thick := 0.0105 * (1.0 if k > 0 and k < parts else 0.45)
		for j in sides:
			var a := TAU * j / sides
			var out := side * cos(a) + up * sin(a)
			st.set_normal(out)
			st.add_vertex((path[k] as Vector3) + out * thick)
	for k in parts:
		for j in sides:
			var a := k * sides + j
			var b := k * sides + (j + 1) % sides
			for v: int in [a, b, a + sides, b, b + sides, a + sides]:
				st.add_index(v)
	var made := MeshInstance3D.new()
	made.mesh = st.commit()
	made.material_override = _noodle
	return made


func _tick_stuck(delta: float) -> void:
	for row: Array in _stuck.duplicate():
		if not is_instance_valid(row[0]) or not is_instance_valid(row[2]):
			_stuck.erase(row)
			continue
		row[3] += delta
		var t := float(row[3])
		var face: Vector3 = Look.face_at(row[2])[1]
		var yaw := Basis(Vector3.UP, (row[2] as Node3D).global_rotation.y)
		# べちゃっと横に広がって、縮む（つぶしと伸ばし）
		var pop := 1.0 + 0.5 * exp(-t * 6.0) * cos(t * 22.0)
		(row[1] as Node3D).global_transform = Transform3D(yaw * Basis.from_scale(Vector3(pop, 2.0 - pop, 1.0)), face + yaw.z * 0.02)
		# 重みで、つっかえながらずり下がり、1本ずつ離れて落ちる
		for part: Node3D in (row[1] as Node3D).get_children():
			var late := float(part.get_meta("late", 0.0))
			if not part.has_meta("home"):
				part.set_meta("home", part.position)
			var stick := maxf(0.0, t - 0.6)
			var slide := 0.016 * (stick + 0.35 * sin(stick * 5.0 + late * 3.0))
			var fall := maxf(0.0, t - (STUCK_SEC - 1.6) - late)
			part.position = (part.get_meta("home") as Vector3) + Vector3(0, -slide - 4.9 * fall * fall, 0.25 * fall)
			part.visible = fall < 0.62
		if t > STUCK_SEC + 1.6:
			(row[0] as Node).queue_free()
			_stuck.erase(row)


# ---- 毎コマ（物理） ----

func _physics_process(delta: float) -> void:
	if game == null or game.production == null:
		return
	for pid: int in pairs.keys():
		var p: RigidBody3D = game.props.get(pid)
		if p != null and not p.absent:
			_park(p)
		if not Net.is_host() or _playback or game.replaying:
			continue
		var front := body_of(int(pairs[pid][0]))
		if front == null or (int(pairs[pid][0]) > 0 and front.vehicle_riding()):
			host_strip(pid)
		elif int(pairs[pid][1]) != 0 and (not game.players.has(int(pairs[pid][1])) or _flat(front) or (kind_of(pid) == "kyoryu" and (_flat(game.players[int(pairs[pid][1])]) or game.players[int(pairs[pid][1])].vehicle_riding()))):
			host_leave(pid)              # 前の人が倒れたら、後ろの人は転がり出る
	_ride()
	dino.tick(delta)
	_stoop(delta)
	_excuse_props()
	var me: Node = game.local_player()
	if me != null and suit_of(int(me.peer_id)) != 0 and is_front(int(me.peer_id)) != in_dino(int(me.peer_id)):
		me.target = null                 # 手が無いので、何も狙えない（どてらの前の人・恐竜の後ろの人）
	if not Net.is_host() or _playback or game.replaying:
		return
	_watch_face(delta)
	_aim_t -= delta
	if game.state == game.S.TAKE and _aim_t <= 0.0:
		_aim_t = AIM_STEP
		for pid: int in pairs:
			for who: int in (pairs[pid] if kind_of(pid) == "kyoryu" else [pairs[pid][1]]):          # 恐竜は、首の向きも残す
				var pl: Node3D = game.players.get(who)
				if pl != null:
					game._rec_events.append([float(game.take_t), "nini_arm", [who, float(pl.aim_pitch), float(pl.aim_yaw), int(pl.held)]])


# 恐竜の後ろの人の、自分の画面：かがんで、布の中から見る（いつも一人称）
func _stoop(delta: float) -> void:
	var me: CharacterBody3D = game.local_player()
	if me == null or me.head == null or me.arm == null:
		return
	var inside: bool = is_back(int(me.peer_id)) and in_dino(int(me.peer_id)) and not game.replaying
	if inside and not _stooping:
		_fp_before = me.first_person
	elif not inside and _stooping:
		me.set_first_person(_fp_before)
	_stooping = inside
	if not inside:
		return
	if not me.first_person:
		me.set_first_person(true)
	var look: Node3D = _looks.get(suit_of(int(me.peer_id)))
	var at: Vector3 = look.eye(float(me.aim_yaw), Kyoryu.EYE, delta) if look != null else Vector3(0, Kyoryu.EYE, 0)
	me.arm.position = me.head.basis.inverse() * (at - Vector3(0, float(me.HEAD_Y), 0))


# 後ろの人を、席に付ける・降ろす（全員の画面）
func _ride() -> void:
	for id: int in game.players:
		var pl: CharacterBody3D = game.players[id]
		var seat: Variant = pl._vehicle_ride
		var on: bool = seat is Ride and seat.vehicle != null
		var front: Node3D = body_of(partner(id)) if is_back(id) and not in_dino(id) and not game.replaying else null
		if front != null and not (on and seat.vehicle == front):
			if on:
				seat.finish(pl)
			elif pl.vehicle_riding():
				continue
			var made := Ride.new()
			made.feature = self
			pl._vehicle_ride = made
			made.begin(pl, front)
			made.far = Look.fit_of(str(front.vis.tag), front.vis.skel).z
			if pl.is_local:
				_fp_before = pl.first_person
				_inside = true
				pl.set_first_person(true)
				pl.aim_yaw = (front.vis as Node3D).global_rotation.y + PI
				pl.aim_pitch = -0.2
		elif front == null and on:
			# 後ろへ、すぽっと出る
			var back: Vector3 = pl.global_position
			if seat.vehicle != null and is_instance_valid(seat.vehicle):
				back = _free_spot(pl, seat.vehicle)
			seat.finish(pl)
			if pl.is_local and not game.replaying:
				pl.global_position = back
		if pl.is_local and _inside and not (pl._vehicle_ride is Ride):
			_inside = false
			pl.set_first_person(_fp_before)


func _free_spot(pl: CharacterBody3D, front: Node3D) -> Vector3:
	var away: Vector3 = -(front.vis as Node3D).global_basis.z
	away.y = 0.0
	away = away.normalized()
	var from := front.global_position + Vector3(0, 0.7, 0)
	var ray := PhysicsRayQueryParameters3D.create(from, from + away * 1.35, 1 | 2, [pl.get_rid(), (front as CollisionObject3D).get_rid()])
	var hit := pl.get_world_3d().direct_space_state.intersect_ray(ray)
	var far := 0.95 if hit.is_empty() else maxf(0.0, from.distance_to(hit.position) - 0.40)
	return front.global_position + away * far + Vector3(0, 0.03, 0)


# 後ろの人が持っている物は、前の人の体に当たらない（手は、体の前にある）
func _excuse_props() -> void:
	var want := {}
	for pid: int in pairs:
		if kind_of(pid) != "nini":
			continue
		var back: Node = game.players.get(int(pairs[pid][1]))
		var front := body_of(int(pairs[pid][0]))
		if back != null and front is CollisionObject3D and int(back.held) != 0 and game.props.has(back.held):
			want[int(back.held)] = [game.props[back.held], front]
	for id: int in _exempt.keys():
		var row: Array = _exempt[id]
		if want.has(id) and want[id][1] == row[1]:
			continue
		_exempt.erase(id)
		if is_instance_valid(row[0]) and is_instance_valid(row[1]):
			(row[0] as PhysicsBody3D).remove_collision_exception_with(row[1])
			(row[1] as PhysicsBody3D).remove_collision_exception_with(row[0])
	for id: int in want:
		if not _exempt.has(id):
			_exempt[id] = want[id]
			(want[id][0] as PhysicsBody3D).add_collision_exception_with(want[id][1])
			(want[id][1] as PhysicsBody3D).add_collision_exception_with(want[id][0])


# ---- 同期と記録 ----

func _changed(what: String = "", who: int = 0) -> void:
	game.host_ev("nini", [pairs.duplicate(true)])
	_sync_looks()
	if what != "":
		var body := body_of(who)
		if body != null:
			game.host_ev("sfx", ["whoosh_soft", body.global_position + Vector3(0, 0.9, 0)])
		game.host_ev("nini_do", [what, who, false])


func hook_events() -> Array:
	return ["nini", "nini_arm", "nini_do", "kyo_hit"]


func hook_rec_events() -> Array:
	return ["nini", "nini_do", "kyo_hit"]


func hook_event(n: String, a: Array) -> void:
	match n:
		"nini":
			if not Net.is_host() or _playback or game.replaying:
				_apply(a[0])
		"nini_arm":
			_aims[int(a[0])] = [float(a[1]), float(a[2]), int(a[3])]
		"kyo_hit":
			dino.hit_seen(a[1])
			var suit: Node3D = _looks.get(suit_of(int(a[0])))
			if suit != null:
				suit.bump(1.2)
		"nini_do":
			_show_do(str(a[0]), int(a[1]), bool(a[2]))


func _apply(data: Dictionary) -> void:
	pairs = data.duplicate(true)
	for p: RigidBody3D in parts:
		if pairs.has(p.pid):
			_park(p)
		elif p.absent and int(p.stored_in) == 0:
			p.set_absent(false)
	_sync_looks()


func hook_sync(who: int) -> void:
	if multiplayer.is_server() and who != multiplayer.get_unique_id():
		game.ev.rpc_id(who, "nini", [pairs.duplicate(true)])


func hook_take_ready() -> void:
	_before_take = pairs.duplicate(true)


func hook_take_start() -> void:
	game._rec_events.append([0.0, "nini", [pairs.duplicate(true)]])


func hook_take_resume() -> void:
	game._rec_events.append([float(game.take_t), "nini", [pairs.duplicate(true)]])


func hook_retake() -> void:
	if Net.is_host():
		_apply(_before_take)
		game.host_ev("nini", [pairs.duplicate(true)])


func hook_playback(on: bool) -> void:
	if on:
		_live = pairs.duplicate(true)
		_playback = true
	else:
		_playback = false
		_apply(_live)
		game.host_ev("nini", [pairs.duplicate(true)])


func hook_depart() -> void:
	_all_off()


func hook_return_office() -> void:
	_all_off()


func _all_off() -> void:
	if not Net.is_host():
		return
	_apply({})
	game.host_ev("nini", [{}])


# ---- 全員の画面：見た目 ----

func _sync_looks() -> void:
	for pid: int in _looks.keys():
		if not pairs.has(pid):
			(_looks[pid] as Node).queue_free()
			_looks.erase(pid)
	for pid: int in pairs:
		if not _looks.has(pid):
			var look: Node3D = Look.new() if kind_of(pid) == "nini" else KyoLook.new()
			look.name = "Suit%d" % pid
			game.add_child(look)
			_looks[pid] = look


# どてらから出ない所の体を、描かない。キャラを替えた・試写会の人形に替わった、にも合わせる
func _sync_bodies() -> void:
	var want := {}
	for pid: int in pairs:
		for k in 2:
			var body := shown(int(pairs[pid][k])) if int(pairs[pid][k]) != 0 else null
			if body != null and is_instance_valid(body.vis) and not (body.vis as Node).is_queued_for_deletion():
				# 恐竜の後ろの人の画面では、目の前に前の人のおしりがある（切り口を見せない）
				want[body.vis] = "back" if k == 1 else ("seen" if kind_of(pid) == "kyoryu" and _from_within(pid) else "front")
	for vis: Variant in _dressed.keys():
		if not is_instance_valid(vis):
			_dressed.erase(vis)
		elif want.get(vis, "") != _dressed[vis]:
			Look.uncut(vis)
			if int(vis.get_meta("nini_layer", 1)) != 1:
				_veil(vis, 1)
			_dressed.erase(vis)
	for vis: Node3D in want:
		if not _dressed.has(vis):
			Look.cut(vis, want[vis])
			_dressed[vis] = want[vis]


# この画面の人が、後ろに入って見ている
func _from_within(pid: int) -> bool:
	var me: Node = game.local_player()
	return me != null and me.is_local and int(me.peer_id) == int(pairs[pid][1]) and not game.replaying


func _process(delta: float) -> void:
	if game == null or (pairs.is_empty() and _dressed.is_empty() and _stuck.is_empty()):
		return
	_sync_bodies()
	_tick_stuck(delta)
	var me: Node = game.local_player()
	for pid: int in pairs:
		var look: Node3D = _looks.get(pid)
		var front := shown(int(pairs[pid][0]))
		var back := shown(int(pairs[pid][1])) if int(pairs[pid][1]) != 0 else null
		if look == null or front == null:
			continue
		if kind_of(pid) == "nini":
			look.follow(front.vis, back.vis if back != null else null, _arm_of(int(pairs[pid][1]), back, delta), delta)
		else:
			var head := _arm_of(int(pairs[pid][0]), front, delta) if int(pairs[pid][0]) > 0 else {}
			var arm := {"roof": _roof(front)}
			if not head.is_empty():
				arm["front_aim"] = head["aim"]
				arm["front_prop"] = head["prop"]
			if back != null:
				arm["back_aim"] = _arm_of(int(pairs[pid][1]), back, delta)["aim"]
			look.follow(front.vis, back.vis if back != null else null, arm, delta)
		var mine := _from_within(pid)
		look.inside(me.cam if mine else null, Vector2(front.global_position.x, front.global_position.z).length() * 3.2)
		if kind_of(pid) == "kyoryu":
			look.see_through(mine)           # 自分の画面だけ、布の内側を抜く（しっぽと、前の人の足は見える）
			continue
		look.body.layers = me.SELF_LAYER if mine else 1
		_veil(front.vis, me.SELF_LAYER if mine else 1)
	_no_psychic()
	# 着ている間は、一人称の自分の腕（写し）も出さない。腕は布の中
	if me != null and is_instance_valid(me.arms) and suit_of(int(me.peer_id)) != 0 and not game.replaying:
		me.arms.visible = false


# 後ろの人の自分の画面には、目の前の人の頭を出さない（近すぎて、画面いっぱいの切り口になる）。
# すき間のまん中が狭いのが、その人の首
func _veil(vis: Node3D, layer: int) -> void:
	if int(vis.get_meta("nini_layer", 1)) == layer:
		return
	var from := int(vis.get_meta("nini_layer", 1))
	vis.set_meta("nini_layer", layer)
	for mesh: GeometryInstance3D in vis.find_children("*", "GeometryInstance3D", true, false):
		if mesh.layers == from:
			mesh.layers = layer


# 後ろの人は、じかに手で持つ：念力の光（features/psychic_hold.gd）は出さない
func _no_psychic() -> void:
	var psychic: Node = game.hooks.feature("psychic_hold")
	if psychic == null:
		return
	for pid: int in pairs:
		var row: Array = psychic._links.get(int(pairs[pid][0 if kind_of(pid) == "kyoryu" else 1]), [])
		if row.size() > 1 and is_instance_valid(row[1]):
			(row[1] as Node3D).visible = false


# 恐竜の頭が、天井に刺さらないように：前の人の上の、天井の高さ
func _roof(front: Node3D) -> float:
	var from := front.global_position + Vector3(0, 1.0, 0)
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 3.0, 0), 1)
	var hit := front.get_world_3d().direct_space_state.intersect_ray(ray)
	return INF if hit.is_empty() else float((hit["position"] as Vector3).y)


func _arm_of(id: int, body: Node3D, delta: float) -> Dictionary:
	if body == null:
		return {}
	var pitch := 0.0
	var yaw := 0.0
	var held := 0
	if game.replaying:
		var row: Array = _aims.get(id, [-0.3, (body.vis as Node3D).global_rotation.y + PI, 0])
		pitch = row[0]
		yaw = row[1]
		held = row[2]
	else:
		pitch = body.aim_pitch
		yaw = body.aim_yaw
		held = body.held
	var goal := Quaternion.from_euler(Vector3(pitch, yaw, 0.0))
	var now: Quaternion = _smooth.get(id, goal)
	now = now.slerp(goal, 1.0 - exp(-(16.0 if not game.replaying else 9.0) * delta))
	_smooth[id] = now
	var prop: Node3D = game.props.get(held) if held != 0 else null
	var seat: Variant = body.get("_vehicle_ride")
	return {"eye": body.global_position + Vector3(0, 1.45, 0), "aim": Basis(now), "prop": prop,
		"one": prop != null and (prop.kind in (body.vis as Node3D).ONE_HAND_PROPS or bool(prop.get("hand_held"))),
		"lag": seat.lag() if seat is Ride else Vector3.ZERO}
