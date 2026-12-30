extends Node
## 撮影カメラを、テープで何にでも貼る（2026-12-27 ユーザー：撮影技法・カメラの演出を、ゲームとしてできるように）
##   ・カメラを持って、貼りたい物を見て F。貼った物が動くと、それがそのままカメラの動きになる（画面の設定ではなく、現場の物でやる）
##       転がる岩（丸い物）…… 中に埋め込む。レンズだけ外に出る。岩が転がると、画面ごと回る
##       人の前側 …… 棒の先に付いて、顔を写す。走ると、顔は真ん中のまま、後ろだけが流れる
##       人の後ろ側 …… 背中から、後ろを写す（追ってくる物が見える）
##       壁・板・吊った物 …… 貼った面の外を向く。下を向いた面なら、真下を写す
##       平らな上 …… 立てて貼る。見ている方を向く
##   ・貼ったあとも、カメラを見て F でのぞけば、向きと寄り引きを直せる。左クリックで持てば、はがれる
##   ・はがれる：強くぶつかると、片側がはがれて画面が傾く → もう一度ぶつかると、落ちて転がる（転がりながら写り続ける）。
##     爆発のそばでは、一度で落ちる。撮り直しでは、始める前に貼ってあったとおりに戻る
## 決めるのはホスト。どこに貼ってあるかは "cam_tape" の合図で全員へ配る（本番中は記録にも残る）。
## カメラの場所は、どの画面でも「貼った相手の今の場所 × 貼った位置」から毎コマ決める（通信の遅れや、見返しのコマの間でずれない）
const Prop := preload("res://scripts/prop.gd")
const L_AIM := 16                  # 貼ってある間のカメラの層：指せるが、だれにもぶつからない（目印の層。prop.gd の L_MARK）

const FOV := 62.0                  # 貼った時の画角。のぞいて直せる
const NEAR := 0.03                 # 貼ってある間：床や相手がすぐ前に来ても、抜けて見えないように
const FACE_AWAY := 0.95            # 人の前側：顔までの長さ（m）
const BACK_AWAY := 0.46            # 人の後ろ側：背中からの離れ（走ると揺れる。0.34 では、着ぶくれした人のコートがレンズにかぶさった）
const BACK_NEAR := 0.14            # 背中：それでもかかる、すぐ前の布・毛は写さない
const LOW := 0.3                   # 人に貼ったレンズの、足もとからのいちばん低い高さ
const BODY := 0.32                 # 役者をねらう時の、体の太さ（半径）
const SINK := 0.05                 # 丸い物：レンズを、面からこれだけ中へ入れる（下を向いた時に、床より下へ出ない）
const JOLT := 3.2                  # これだけ急に速さが変わると（m/秒）、テープがゆるむ
const JOLT_GAP := 0.5              # 続けて数えない間
const BLAST := 3.6                 # 爆発がこの近さなら、一度で落ちる（m）
const TILT := 0.24                 # ゆるんだ時の傾き（約14度）
const SWING_SEC := 1.6             # 　〃　揺れが収まるまで
const FALL_SEC := 2.5              # 落ちたカメラが、撮り方として数えられる間（秒）
const OUT_MAX := 1.2               # 見た目のふくらみ・役の飾り（おばけの布など）の外へ、レンズを出す長さの上限（m）
const SELF_LAYER := 1 << 12        # 本人の視点だけに映さない層（player.gd と同じ番号）
const LEAVE := 2.0                 # のぞいている人から、カメラがこれだけ遠ざかったら、手が離れる（届く長さに足す。m）

var game: Node
var taped := {}                    # カメラの物のID → [種類（prop・world・actor・player）, 相手の番号, 位置（相手から見た、カメラの置き方）, ゆるみ（0・1）, 付け方（stick・sink・face・back）]
var bare := {}                     # カメラの物のID → true。三脚から外してある（貼ってある・はがれて落ちている・はがして手に持っている）
var _lens := {}                    # カメラの物のID → 本体から見たレンズの置き方（首を正面に戻した時）
var _bits := {}                    # カメラの物のID → テープと棒の見た目
var _lump := {}                    # ホスト：カメラの物のID → 相手に足した当たり判定（出っぱり）
var _out := {}                     # カメラの物のID → [役の飾り, 貼った位置, 外へ出す長さ]（_clear_view）
var _speed := {}                   # ホスト：カメラの物のID → 直前の速さ
var _hurt := {}                    # ホスト：カメラの物のID → 最後にゆるんだ時刻
var _fell_at := {}                 # ホスト：カメラの物のID → ぶつかって落ちた時刻
var _swing := {}                   # カメラの物のID → ゆるんでからの秒
var _veiled := {}                  # カメラの物のID → true。自分の背中に貼ってあって、自分の視点から外してある
var _was_held := {}
var _start: Array = []             # ホスト：テイクを始める前の貼り方
var _trial: Array = []             # ホスト：試し運転を始める前の貼り方
var _live: Array = []              # ホスト：見返しに入る前の貼り方
var _clock := 0.0


func setup() -> void:
	process_priority = 45          # 物・人が動いた後、演出（50）の前
	process_physics_priority = 40


func cameras() -> Array:
	return game.camera_switcher.cameras if game != null and game.get("camera_switcher") != null else []


func is_taped(cam: Node) -> bool:
	return cam != null and taped.has(int(cam.pid))


# そのカメラを、何に貼ってあるか（""＝貼っていない）：roll・face・back・top・move・still
func way(cam: Node) -> String:
	if not is_taped(cam):
		return ""
	var row: Array = taped[int(cam.pid)]
	match str(row[4]):
		"sink":
			return "roll"
		"face", "back":
			return str(row[4])
	if cam.shoot_dir().y < -0.75:
		return "top"
	return "still" if str(row[0]) == "world" else "move"


# 撮り方としての名前（features/onlookers.gd が数える）：face・back＝人 / top＝真下を写す / on:<物の種類>＝物の目線 /
# drop＝はがれて落ちて、まだ転がっている / ""＝貼っていない・動かない所
func key(cam: Node) -> String:
	if not is_taped(cam):
		return "drop" if cam != null and _clock - float(_fell_at.get(int(cam.pid), -10.0)) < FALL_SEC and cam.holder == 0 else ""
	match way(cam):
		"face", "back", "top":
			return way(cam)
		"roll", "move":
			var p: Node = game.props.get(int(taped[int(cam.pid)][1]))
			return "on:%s" % str(p.kind) if p != null else ""
	return ""


# その人・その物に貼ってあるか（production_beats.gd の切り返しが使う）
func rides(cam: Node, body: Node) -> bool:
	if not is_taped(cam) or body == null:
		return false
	var row: Array = taped[int(cam.pid)]
	match str(row[0]):
		"prop":
			return game.props.get(int(row[1])) == body
		"actor":
			return "aid" in body and int(body.aid) == int(row[1])
		"player":
			return "peer_id" in body and int(body.peer_id) == int(row[1])
	return false


# 何に貼ってあるか（人が読む名前。モニターの画面と、精算の行で使う）
func name_of(cam: Node) -> String:
	if not is_taped(cam):
		return ""
	var row: Array = taped[int(cam.pid)]
	match str(row[0]):
		"prop":
			return str(game.props[int(row[1])].label).trim_prefix("張りぼての").get_slice("（", 0)
		"actor", "player":
			return "顔" if str(row[4]) == "face" else "背中"
	return "上" if way(cam) == "top" else "壁"


# ---- 自分の操作 ----

# 貼れるのは、現場だけ（事務所の F は、荷台に積む・電話などに使う。貼っても、出発ではがれる）
func _busy() -> bool:
	# 1日目、講師が案内している間は出さない（一度に教えるのは1つだけ。カメラは箱に載せる）
	var guide: Node = game.hooks.feature("day1_guide")
	if guide != null and bool(guide.on):
		return true
	return game.replaying or game.input_locked or game.state not in [game.S.PREP, game.S.TAKE] or game.production.phase != 4


func _held_cam(me: Node) -> Node:
	var held: Node = game.props.get(me.held) if me != null and me.held != 0 else null
	return held if held != null and held.kind == "camera" else null


func hook_f(me: Node) -> bool:
	var cam := _held_cam(me)
	if cam != null:
		if _busy():
			return false
		var from: Vector3 = me.cam.global_position
		var dir: Vector3 = -me.cam.global_basis.z
		if _aim(me, from, dir, cam).is_empty():
			return false
		h_tape.rpc_id(1, from, dir, me.flat_forward())
		return true
	if me.held == 0 and me.operating == 0 and is_taped(me.target) and int(taped[int(me.target.pid)][3]) > 0:
		h_fix.rpc_id(1, int(me.target.pid))
		return true
	return false


func hook_hud(me: Node, _label: String, _keys: String) -> Dictionary:
	if _busy():
		return {}
	var cam := _held_cam(me)
	if cam != null:
		var spot := _aim(me, me.cam.global_position, -me.cam.global_basis.z, cam)
		if spot.is_empty():
			return {}
		return {"keys_all": "F " + str({"sink": "岩に埋め込む", "face": "顔の前に貼る", "back": "背中に貼る"}.get(spot["how"], "ここに貼る")) + "\n" + str(game.hold_hint())}
	if me.held == 0 and me.operating == 0 and is_taped(me.target):
		var loose := int(taped[int(me.target.pid)][3]) > 0
		return {"keys_all": ("F 貼り直す" if loose else "F のぞいて向きを直す") + " ／ 左クリック はがす"}
	return {}


# ---- どこに貼るか（全員の画面で同じ計算） ----

# 狙った所：{kind, id, how, x（カメラの置き方。世界）}。貼れなければ空
func _aim(who: Node3D, from: Vector3, dir: Vector3, cam: RigidBody3D) -> Dictionary:
	if not from.is_finite() or not dir.is_finite() or dir.length() < 0.5 or from.distance_to(who.global_position) > 8.0:
		return {}
	var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * 9.0, 1 | 2 | 4 | 8)
	var skip: Array[RID] = [cam.get_rid(), (who as CollisionObject3D).get_rid()]
	q.exclude = skip
	var hit: Dictionary = who.get_world_3d().direct_space_state.intersect_ray(q)
	var near := _actor_on(from, dir.normalized(), from.distance_to(hit.position) if not hit.is_empty() else 9.0)
	if not near.is_empty() and (near["at"] as Vector3).distance_to(who.global_position + Vector3.UP) <= who.REACH:
		return _on_person(near["who"], near["at"], cam)
	if hit.is_empty() or (hit.position as Vector3).distance_to(who.global_position + Vector3.UP) > who.REACH:
		return {}
	var body: Node3D = hit.collider
	var at: Vector3 = hit.position
	var out: Vector3 = hit.normal
	if body is CharacterBody3D:
		return _on_person(body, at, cam)
	if body is RigidBody3D and "pid" in body:
		if body.absent or body.kind in ["camera", "mark", "monitor"]:
			return {}
		var ball := _ball(body)
		if ball != Vector4.ZERO:
			var mid: Vector3 = body.global_transform * Vector3(ball.x, ball.y, ball.z)
			var away := (at - mid).normalized()
			return {"kind": "prop", "id": int(body.pid), "how": "sink", "x": _put(cam, mid + away * (ball.w - SINK), away, Vector3.UP, who)}
		return {"kind": "prop", "id": int(body.pid), "how": "stick", "x": _on_face(cam, at, out, who)}
	if out.y > 0.7:
		return {}            # 床には貼らない（置けばいい）
	return {"kind": "world", "id": 0, "how": "stick", "x": _on_face(cam, at, out, who)}


# 視線の先の役者。準備中の役者は当たり判定を持たない（actor.gd の STANDBY）ので、体の太さで見る。far より奥は、手前の物に隠れている
func _actor_on(from: Vector3, dir: Vector3, far: float) -> Dictionary:
	var best := {}
	for a: Node3D in game.actors:
		if a.stand_in != null or not a.present() or a.vis == null or not a.vis.is_visible_in_tree():
			continue
		var foot: Vector3 = a.global_position + Vector3.UP * 0.2
		var top: Vector3 = a.vis.head_pos() + Vector3.UP * 0.1
		var pair := Geometry3D.get_closest_points_between_segments(from, from + dir * far, foot, top)
		if pair[0].distance_to(pair[1]) > BODY:
			continue
		var at := pair[0] - dir * 0.2          # 体の表面のあたり
		if best.is_empty() or from.distance_to(at) < from.distance_to(best["at"]):
			best = {"who": a, "at": at}
	return best


# 丸い物（当たり判定が球ひとつ）：中心と半径。丸くなければ 0
func _ball(body: Node) -> Vector4:
	for child: Node in body.get_children():
		if child is CollisionShape3D and child.shape is SphereShape3D:
			var c: Vector3 = child.position
			return Vector4(c.x, c.y, c.z, child.shape.radius)
	return Vector4.ZERO


# 本体から見たレンズの置き方（三脚なし・首は正面）
func _lens_of(cam: RigidBody3D) -> Transform3D:
	var pid := int(cam.pid)
	if not _lens.has(pid):
		var pan: float = cam.pan_node.rotation.y
		var tilt: float = cam.tilt_node.rotation.x
		cam.pan_node.rotation.y = 0.0
		cam.tilt_node.rotation.x = 0.0
		var x: Transform3D = cam.global_transform.affine_inverse() * cam.lens.global_transform
		if cam.tripod:
			x.origin.y -= cam.DROP
		_lens[pid] = x.orthonormalized()
		cam.pan_node.rotation.y = pan
		cam.tilt_node.rotation.x = tilt
	return _lens[pid]


# レンズを at に、away の向きで置いた時の、本体の置き方。up は画面の上（away とほぼ平行なら、貼る人の向き）
func _put(cam: RigidBody3D, at: Vector3, away: Vector3, up: Vector3, who: Node3D) -> Transform3D:
	var top := up
	if absf(away.dot(up)) > 0.94:
		top = who.flat_forward()
	return Transform3D(Basis.looking_at(away, top), at) * _lens_of(cam).affine_inverse()


# 平らな面：面の外を向く。上を向いた面には立てて、貼る人の見ている方を向ける
func _on_face(cam: RigidBody3D, at: Vector3, out: Vector3, who: Node3D) -> Transform3D:
	var lens := _lens_of(cam)
	var box: AABB = cam.body_box()
	if out.y > 0.7:
		var ahead: Vector3 = who.flat_forward()
		var flat := (ahead - out * ahead.dot(out)).normalized()
		return _put(cam, at + out * (lens.origin.y - box.position.y + 0.005), flat, out, who)
	return _put(cam, at + out * (box.end.z - lens.origin.z + 0.005), out, Vector3.UP, who)


# 人：狙ったのが前側なら棒の先から顔を、後ろ側なら背中から後ろを写す
func _on_person(body: Node3D, at: Vector3, cam: RigidBody3D) -> Dictionary:
	var kind := ""
	var id := 0
	if "aid" in body:
		if body.stand_in != null:
			return {}
		kind = "actor"
		id = int(body.aid)
	elif "peer_id" in body:
		kind = "player"
		id = int(body.peer_id)
	var vis: Node3D = body.get("vis")
	if kind == "" or vis == null or not vis.is_visible_in_tree():
		return {}
	var ahead := vis.global_basis.z.normalized()          # キャラの絵は +Z が顔
	var chest: Vector3 = vis.chest_pos()
	var head: Vector3 = vis.head_pos()
	var front := (at - body.global_position).dot(ahead) > 0.0
	var pos: Vector3 = head + ahead * FACE_AWAY - Vector3.UP * 0.10 if front else chest - ahead * BACK_AWAY + Vector3.UP * 0.12
	var look := (head - Vector3.UP * 0.02 - pos).normalized() if front else (-ahead - Vector3.UP * 0.04).normalized()
	return {"kind": kind, "id": id, "how": "face" if front else "back", "x": Transform3D(Basis.looking_at(look, Vector3.UP), pos) * _lens_of(cam).affine_inverse()}


# 貼った相手の、今の置き方（世界）。相手がいなければ null
func _base(row: Array) -> Variant:
	match str(row[0]):
		"world":
			return Transform3D.IDENTITY
		"prop":
			var p: Node3D = game.props.get(int(row[1]))
			return p.global_transform.orthonormalized() if p != null and not p.absent else null
	var body := _who(row)
	return _person(body.vis) if body != null else null


# 貼った人（人に貼っていない・もういないなら null）
func _who(row: Array) -> Node3D:
	var body: Node3D = null
	match str(row[0]):
		"actor":
			body = game.actors[int(row[1])] if int(row[1]) < game.actors.size() else null
		"player":
			body = game.replay_doubles.get(int(row[1]), game.players.get(int(row[1])))
	return body if body != null and body.get("vis") != null else null


# 貼った人の、いまの体のふくらみ（ぺちゃんこの間は、横に広い。actor.gd の _sink）
func _girth(row: Array) -> Vector3:
	var body := _who(row)
	return body.vis.scale if body != null else Vector3.ONE


# 人の体の置き方：場所は胸（走りの上下が画面に出る）、向きは体の向きに、胴の傾きを足した物（倒れると、カメラも一緒に倒れる）
func _person(vis: Node3D) -> Transform3D:
	var skel: Skeleton3D = vis.skel
	var bone := skel.find_bone("BODY")
	var turn := vis.global_basis.orthonormalized()
	if bone >= 0:
		var lean := (skel.get_bone_global_pose(bone).basis * skel.get_bone_global_rest(bone).basis.inverse()).orthonormalized()
		turn = (skel.global_basis.orthonormalized() * lean * skel.global_basis.orthonormalized().inverse()) * turn
	return Transform3D(turn.orthonormalized(), vis.chest_pos())


# ---- ホスト：貼る・ゆるむ・はがれる ----

@rpc("any_peer", "call_local", "reliable")
func h_tape(from: Vector3, dir: Vector3, _ahead: Vector3) -> void:
	var who := Net.sender()
	var pl: Node3D = game.players.get(who)
	if not Net.is_host() or pl == null or _busy_host():
		return
	var cam := _held_cam(pl)
	if cam == null:
		return
	var spot := _aim(pl, from, dir, cam)
	if spot.is_empty():
		return
	host_tape(cam, spot)


func _busy_host() -> bool:
	return game.replaying or game.state not in [game.S.PREP, game.S.TAKE] or game.production.phase != 4


func host_tape(cam: RigidBody3D, spot: Dictionary) -> void:
	var row: Array = [spot["kind"], spot["id"], Transform3D.IDENTITY, 0, spot["how"]]
	var base: Variant = _base(row)
	if base == null:
		return
	row[2] = (base as Transform3D).affine_inverse() * (spot["x"] as Transform3D)
	if cam.holder != 0:
		game.host_release(cam)
	if cam.rider_of != 0:
		game.host_unload(cam)
	cam.cam_yaw = 0.0
	cam.cam_pitch = 0.0
	cam.fov = FOV
	var next := taped.duplicate()
	next[int(cam.pid)] = row
	var off := bare.duplicate()
	off[int(cam.pid)] = true
	_say(next, off)
	game.host_ev("sfx", ["fix", (spot["x"] as Transform3D).origin])


@rpc("any_peer", "call_local", "reliable")
func h_fix(pid: int) -> void:
	var pl: Node3D = game.players.get(Net.sender())
	if not Net.is_host() or pl == null or _busy_host() or not taped.has(pid):
		return
	var cam: Node3D = game.props[pid]
	if cam.global_position.distance_to(pl.global_position + Vector3.UP) > pl.REACH + 1.0:
		return
	var next := taped.duplicate(true)
	next[pid][3] = 0
	_say(next, bare)
	game.host_ev("sfx", ["fix", cam.global_position])


# はがす。fly＝落ちて転がる勢い（持ってはがした時は 0）
func host_peel(pid: int, fly: Vector3 = Vector3.ZERO, spin: Vector3 = Vector3.ZERO) -> void:
	if not taped.has(pid):
		return
	var cam: RigidBody3D = game.props[pid]
	var next := taped.duplicate()
	next.erase(pid)
	_say(next, bare)
	game.host_ev("sfx", ["unfix", cam.global_position])
	if cam.holder == 0:
		cam.launch(cam.global_position + Vector3(fly.x, 0.0, fly.z).limit_length(0.3), fly, spin)


# v＝はじかれる向きと速さ（ぶつかった物から離れる向き。壁ぎわで、カメラが壁の中へ飛び込まない）
func _loosen(pid: int, v: Vector3, all_off: bool) -> void:
	if _clock - float(_hurt.get(pid, -10.0)) < JOLT_GAP:
		return
	_hurt[pid] = _clock
	var row: Array = taped[pid]
	if all_off or int(row[3]) > 0:
		var cam: Node3D = game.props[pid]
		_fell_at[pid] = _clock
		host_peel(pid, v.limit_length(3.2) + Vector3.UP * 1.8, cam.global_basis.x * 5.0 + cam.global_basis.z * 3.0)
		return
	var next := taped.duplicate(true)
	next[pid][3] = 1
	_say(next, bare)
	game.host_ev("sfx", ["unfix", (game.props[pid] as Node3D).global_position])


func _say(next: Dictionary, off: Dictionary) -> void:
	game.host_ev("cam_tape", [next.duplicate(true), off.duplicate()])


func _physics_process(delta: float) -> void:
	_clock += delta
	if game == null or game.get("production") == null or not Net.is_host() or game.replaying:
		return
	_watch_trial()
	for pid: int in taped.keys():
		if not taped.has(pid):
			continue
		var row: Array = taped[pid]
		var cam: RigidBody3D = game.props[pid]
		var base: Variant = _base(row)
		if base == null:
			host_peel(pid)          # 貼った相手がいなくなった
			continue
		if cam.operator != 0:
			var pl: Node3D = game.players.get(cam.operator)
			if pl == null or pl.global_position.distance_to(cam.global_position) > pl.REACH + LEAVE:
				game._stop_operating(cam)
		if str(row[0]) != "prop" or game.state != game.S.TAKE and _trial.is_empty():
			_speed.erase(pid)
			continue
		var body: RigidBody3D = game.props[int(row[1])]
		if body.freeze or body.holder != 0:
			_speed.erase(pid)
			continue
		# 転がるだけでは増えないように、カメラの所の速さではなく、相手の体の速さで見る
		var v := body.linear_velocity
		var jolt: Vector3 = v - (_speed[pid] as Vector3) if _speed.has(pid) else Vector3.ZERO
		if jolt.length() > JOLT:
			_loosen(pid, Vector3(jolt.x, 0.0, jolt.z) * 0.6, false)
		_speed[pid] = v
	for cam: RigidBody3D in cameras():
		var pid := int(cam.pid)
		if not bare.has(pid) or taped.has(pid):
			_was_held.erase(pid)
			continue
		if cam.holder != 0:
			_was_held[pid] = true
		elif _was_held.has(pid):
			_was_held.erase(pid)
			_stand(cam)


# はがして手に持っていたカメラを放した：三脚のある会社なら、足もとの床に、三脚で立つ
func _stand(cam: RigidBody3D) -> void:
	var off := bare.duplicate()
	off.erase(int(cam.pid))
	var ahead: Vector3 = cam.shoot_dir()
	_say(taped, off)
	if not cam.tripod:
		return
	var from := cam.global_position + Vector3.UP * 0.3
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, 1 | 2, [cam.get_rid()])
	var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(q)
	var at: Vector3 = hit.position if not hit.is_empty() else cam.global_position
	cam.restore([at + Vector3.UP * 0.02, Quaternion(Vector3.UP, atan2(-ahead.x, -ahead.z)), false])


# 試し運転：巻き戻したら、カメラも貼り直す
func _watch_trial() -> void:
	var rig: Node = game.hooks.feature("rig_run")
	if rig == null:
		return
	if not (rig.run as Dictionary).is_empty():
		if _trial.is_empty():
			_trial = [taped.duplicate(true), bare.duplicate()]
	elif not _trial.is_empty():
		var was := _trial
		_trial = []
		if game.state == game.S.PREP and _fell(was[0]):
			_say(was[0], was[1])


# 前に貼ってあったのに、今は落ちている・ゆるんでいる物があるか
func _fell(was: Dictionary) -> bool:
	for pid: int in was:
		var cam: Node = game.props[pid]
		if cam.holder == 0 and (not taped.has(pid) or int(taped[pid][3]) != int(was[pid][3])):
			return true
	return false


# ---- 全員の画面 ----

func hook_events() -> Array:
	return ["cam_tape"]


func hook_rec_events() -> Array:
	return ["cam_tape"]


func hook_event(_n: String, a: Array) -> void:
	var was := taped
	taped = (a[0] as Dictionary).duplicate(true)
	bare = (a[1] as Dictionary).duplicate()
	for cam: RigidBody3D in cameras():
		var pid := int(cam.pid)
		cam.bare = bare.has(pid)
		var kit: Node = game.hooks.feature("camera_kit")
		cam.set_tripod(kit.has_tripod() and not cam.bare)
		if taped.has(pid):
			var fresh: bool = not was.has(pid) or was[pid][0] != taped[pid][0] or was[pid][1] != taped[pid][1] or was[pid][2] != taped[pid][2]
			if fresh:
				_attach(cam, taped[pid])
			if int(taped[pid][3]) > 0 and (fresh or int(was[pid][3]) == 0):
				_swing[pid] = 0.0
			elif int(taped[pid][3]) == 0:
				_swing.erase(pid)
		elif was.has(pid):
			_detach(cam)
	_process(0.0)


func _attach(cam: RigidBody3D, row: Array) -> void:
	_detach(cam)
	cam.taped = true
	cam.collision_layer = L_AIM
	cam.collision_mask = 0
	cam._apply_freeze()
	cam.view_cam.near = BACK_NEAR if str(row[4]) == "back" else NEAR
	cam.settle()
	_bits[int(cam.pid)] = _dress(cam, str(row[4]))
	# 相手に、カメラの分の出っぱりを足す（倒れた時に、カメラが床や板にめり込まない）。丸い物は埋め込むので、出っぱらない
	if Net.is_host() and str(row[0]) == "prop" and str(row[4]) == "stick":
		var body: RigidBody3D = game.props[int(row[1])]
		var box: AABB = cam.body_box()
		var lump := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box.size * 0.86
		lump.shape = shape
		lump.transform = (row[2] as Transform3D) * Transform3D(Basis.IDENTITY, box.get_center())
		body.add_child(lump)
		_lump[int(cam.pid)] = lump


func _detach(cam: RigidBody3D) -> void:
	var pid := int(cam.pid)
	cam.taped = false
	cam.collision_layer = Prop.L_PROP
	cam.collision_mask = Prop.L_WORLD | Prop.L_PROP | Prop.L_CHAR
	cam._apply_freeze()
	cam.view_cam.near = 0.15
	_swing.erase(pid)
	_speed.erase(pid)
	_out.erase(pid)
	if _veiled.erase(pid):
		for skin: GeometryInstance3D in cam.find_children("*", "GeometryInstance3D", true, false):
			if skin.layers == SELF_LAYER:
				skin.layers = 1
	for table: Dictionary in [_bits, _lump]:
		if table.has(pid):
			if is_instance_valid(table[pid]):
				(table[pid] as Node).get_parent().remove_child(table[pid])
				(table[pid] as Node).queue_free()
			table.erase(pid)


func _process(delta: float) -> void:
	for pid: int in taped:
		var row: Array = taped[pid]
		var cam: RigidBody3D = game.props.get(pid)
		var base: Variant = _base(row)
		if cam == null or base == null:
			continue
		_veil(cam, row)
		var local: Transform3D = row[2]
		if str(row[4]) == "back":
			local.origin *= _girth(row)          # つぶされて平たく広がった時に、カメラが体の中へ入らない
		var x: Transform3D = (base as Transform3D) * local
		if str(row[0]) == "prop":
			x.origin -= (x * _lens_of(cam)).basis.z * _clear_view(cam, row)
		if int(row[3]) > 0:
			# 片側がはがれた：がくんと傾いて、揺れて収まる（予備動作は無し。行き過ぎて、戻る）
			var t: float = float(_swing.get(pid, SWING_SEC)) + delta
			_swing[pid] = t
			var k := TILT * (1.0 - cos(t * 11.0) * exp(-t * 3.2))
			var lens := _lens_of(cam)
			x = x * lens * Transform3D(Basis(Vector3.BACK, k) * Basis(Vector3.RIGHT, -k * 0.5), Vector3(0.0, -0.03, 0.0)) * lens.affine_inverse()
		var body := _who(row)
		if body != null:
			# 人がつぶれた・倒れた・しゃがんだ時も、レンズは足もとより上（床の下や、平たくなった体の中へ入らない）
			var low: float = body.global_position.y + LOW - (x * _lens_of(cam)).origin.y
			if low > 0.0:
				x.origin.y += low
		cam.global_transform = x
		cam.reset_physics_interpolation()
		cam.show_lens()


# 背中に貼ったカメラを、貼られた本人の視点から外す（自分の体と同じ。player.gd の _apply_self_layer）。
# 止まっている間は、体は最後に歩いた向きのままなので、振り向くと、背中のテープが目の前をふさいでいた。顔の前の棒は、見えるのが面白いので残す
func _veil(cam: RigidBody3D, row: Array) -> void:
	var body := _who(row)
	var on: bool = str(row[4]) == "back" and body != null and body == game.local_player() and bool(body.first_person)
	if on == _veiled.has(cam.pid):
		return
	if on:
		_veiled[cam.pid] = true
	else:
		_veiled.erase(cam.pid)
	for skin: GeometryInstance3D in cam.find_children("*", "GeometryInstance3D", true, false):
		if skin.layers == (1 if on else SELF_LAYER):
			skin.layers = SELF_LAYER if on else 1


# 見た目が当たり判定より外へふくらんだ物（アヒルの胸）や、役の飾り（cast_dress.gd。おばけの布）の中に、レンズが入る時は、外へ出す長さ（m）。
# 部品どうしが重なった模型もあるので、レンズの前の面を全部拾い、「出る面」が「入る面」より多く残っている間は、まだ中と見る。
# 飾りは貼った後から付く事もあるので、付け替わるたびに測り直す
func _clear_view(cam: RigidBody3D, row: Array) -> float:
	var pid := int(cam.pid)
	var prop: Node3D = game.props[int(row[1])]
	var dress: Node = prop.get_node_or_null("CastDress")
	if dress != null and dress.is_queued_for_deletion():
		dress = null
	var mark: int = dress.get_instance_id() if dress != null else 0
	if _out.has(pid) and int(_out[pid][0]) == mark and _out[pid][1] == row[2]:
		return _out[pid][2]
	var lens: Transform3D = (row[2] as Transform3D) * _lens_of(cam)
	var away := -lens.basis.z
	var to_prop := prop.global_transform.orthonormalized().affine_inverse()
	var hits: Array = []          # [レンズからの長さ, 1＝出る面・-1＝入る面]
	for m: Node in prop.find_children("*", "MeshInstance3D", true, false):
		var skin := m as MeshInstance3D
		# 丸い物は、わざと面の少し中に埋めてある（SINK）。裏が透ける絵なら、中からでも見えるので、そのままにする
		var clear: bool = str(row[4]) == "sink" and not (dress != null and dress.is_ancestor_of(skin)) and not _two_sided(skin)
		if skin.mesh != null and _drawn(skin, prop) and not clear:
			var x: Transform3D = to_prop * skin.global_transform
			if (x * skin.get_aabb()).grow(0.05).intersects_ray(lens.origin, away) != null:
				_walls(skin.mesh.generate_triangle_mesh(), x, lens.origin, away, hits)
	hits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var deep := 0
	for h: Array in hits:
		deep += int(h[1])
	var far := 0.0
	for k in hits.size():
		if deep <= 0 and float(hits[k][0]) - far > NEAR * 2.0:
			break          # 外に出ていて、次の面まで、すき間もある
		deep -= int(hits[k][1])
		far = float(hits[k][0]) + NEAR
	if far > OUT_MAX:
		far = 0.0
	_out[pid] = [mark, row[2], far]
	return far


# その物の絵として、描かれている部品か。どの参加者の画面でも同じ答えになるように、物より上の見え隠れと、
# 遠くから見る時だけの写し（far_merge.gd）は見ない
func _drawn(skin: Node3D, prop: Node3D) -> bool:
	var n: Node = skin
	while n != prop:
		if n.has_meta("far_mesh") or n is Node3D and n != prop.get("visual") and not (n as Node3D).visible:
			return false
		n = n.get_parent()
	return true


# 裏からも描く絵の物（ゴムアヒルなど）：中に入ると、内側の壁が見えてしまう
func _two_sided(skin: MeshInstance3D) -> bool:
	for k in skin.mesh.get_surface_count() if skin.mesh != null else 0:
		var m := skin.get_active_material(k) as BaseMaterial3D
		if m != null and m.cull_mode == BaseMaterial3D.CULL_DISABLED:
			return true
	return false


# まっすぐ前にある面を、近い順に全部拾う（いちばん近い面を見つけては、そのすぐ先から見直す）
func _walls(skin: TriangleMesh, x: Transform3D, from: Vector3, away: Vector3, hits: Array) -> void:
	if skin == null:
		return
	var faces := skin.get_faces()
	var back := x.affine_inverse()
	var ray := (back.basis * away).normalized()
	var at := 0.0
	for turn in 60:
		var hit: Dictionary = skin.intersect_ray(back * (from + away * at), ray)
		if hit.is_empty():
			return
		var k := int(hit["face_index"]) * 3
		at = (x * (hit["position"] as Vector3) - from).dot(away)
		hits.append([at, 1 if Plane(x * faces[k], x * faces[k + 1], x * faces[k + 2]).normal.dot(away) > 0.0 else -1])
		at += 0.0005


# ---- 見た目：テープ（銀色の布テープ）と、人に付ける棒 ----

const TAPE_W := 0.05               # テープの幅
const TAPE_AT := 0.62              # 巻く所（レンズの先から後ろの端までの、どこか）

func _dress(cam: RigidBody3D, how: String) -> Node3D:
	var root := Node3D.new()
	root.name = "TapeBits"
	cam.add_child(root)
	var box: AABB = cam.body_box()
	var tape := StandardMaterial3D.new()
	tape.albedo_color = Color("b9bcc0")
	tape.roughness = 0.42
	tape.metallic = 0.25
	var c := box.get_center()
	if how == "sink":
		return root
	var z := box.position.z + box.size.z * TAPE_AT
	if how == "face":
		# 廃材の角棒。胸から、カメラの下へ
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color("a9825a")
		wood.roughness = 0.9
		var end := Vector3(c.x, box.position.y - 0.02, c.z)
		var chest := Vector3(c.x, box.position.y - 0.46, box.position.z - FACE_AWAY * 0.72)
		_bar(root, chest, end, Vector2(0.035, 0.035), wood)
		_band(root, cam, z, tape)
		return root
	# 本体にひと巻きして、そこから四方へ引っぱって、面に貼る
	var ring := _band(root, cam, z, tape)
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var on := _edge(ring, dir)          # 巻いたテープの、その向きのいちばん外
		var side := dir.y == 0.0
		var from := Vector3(on.x, on.y, z)
		var out := Vector3(dir.x, dir.y, 0.0)
		var foot := from + out * 0.05
		foot.z = box.end.z
		_bar(root, from + out * 0.004, foot, Vector2(0.004, TAPE_W) if side else Vector2(TAPE_W, 0.004), tape)
		_bar(root, foot, foot + out * 0.13 + Vector3(0.0, 0.02 * dir.x, 0.003), Vector2(TAPE_W, 0.004), tape, true)
	return root


# カメラ本体を、前後 z の所でひと巻きする。ぴんと張った布テープ＝断面を外から囲む線（出っぱりをまたぐ）。巻いた線を返す
func _band(root: Node3D, cam: RigidBody3D, z: float, mat: Material) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var inv := cam.global_transform.affine_inverse()
	for mi: MeshInstance3D in cam.body_meshes():
		var x := inv * mi.global_transform
		var b := x * mi.get_aabb()
		if b.position.z > z or b.end.z < z:
			continue
		var f: PackedVector3Array = mi.mesh.get_faces()
		for k in range(0, f.size() - 2, 3):
			for e in 3:
				var p := x * f[k + e]
				var q := x * f[k + (e + 1) % 3]
				if (p.z - z) * (q.z - z) < 0.0:
					var h := p.lerp(q, (z - p.z) / (q.z - p.z))
					pts.append(Vector2(h.x, h.y))
	if pts.size() < 3:          # 形が読めない時は、外形の箱で
		var box: AABB = cam.body_box()
		pts = PackedVector2Array([Vector2(box.position.x, box.position.y), Vector2(box.end.x, box.position.y), Vector2(box.end.x, box.end.y), Vector2(box.position.x, box.end.y)])
	var ring := Geometry2D.convex_hull(pts)
	for k in ring.size() - 1:
		var a := ring[k]
		var c := ring[k + 1]
		if a.distance_to(c) < 0.001:
			continue
		var along := (c - a).normalized()
		var n := Vector2(along.y, -along.x) * 0.003
		var mid := (a + c) * 0.5 + n
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(a.distance_to(c) + 0.004, 0.004, TAPE_W)
		mi.mesh = mesh
		mi.material_override = mat
		mi.transform = Transform3D(Basis(Vector3(along.x, along.y, 0.0), Vector3(-along.y, along.x, 0.0), Vector3.BACK), Vector3(mid.x, mid.y, z))
		root.add_child(mi)
	return ring


# 巻いた線の、その向きのいちばん外の点（横なら高さの真ん中あたり、縦なら幅の真ん中あたり）
func _edge(ring: PackedVector2Array, dir: Vector2) -> Vector2:
	var mid := Vector2.ZERO
	for p: Vector2 in ring:
		mid += p / ring.size()
	var out := mid
	for k in ring.size() - 1:
		var hit: Variant = Geometry2D.segment_intersects_segment(mid, mid + dir * 2.0, ring[k], ring[k + 1])
		if hit != null:
			out = hit
	return out


# 2点の間の、平たい棒。flat＝面に寝かせる（厚みを Z へ）
func _bar(root: Node3D, a: Vector3, b: Vector3, cut: Vector2, mat: Material, flat := false) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	var d := b - a
	mesh.size = Vector3(cut.x, cut.y, d.length())
	mi.mesh = mesh
	mi.material_override = mat
	var up := Vector3.BACK if flat else (Vector3.UP if absf(d.normalized().y) < 0.9 else Vector3.BACK)
	mi.transform = Transform3D(Basis.looking_at(d.normalized(), up), (a + b) * 0.5)
	root.add_child(mi)


# ---- 登録（feature_hooks.gd） ----

func hook_core_event(n: String, a: Array) -> void:
	if not Net.is_host() or game.replaying:
		return
	match n:
		"hold":
			if int(a[1]) != 0 and taped.has(int(a[1])):
				host_peel(int(a[1]))
		"burst":
			if game.state not in [game.S.TAKE, game.S.PREP]:
				return
			for pid: int in taped.keys():
				var cam: Node3D = game.props[pid]
				var off := cam.global_position - (a[0] as Vector3)
				if off.length() < BLAST:
					_loosen(pid, off.normalized() * 4.0, true)


func hook_sync(who: int) -> void:
	if multiplayer.is_server() and who != multiplayer.get_unique_id():
		game.ev.rpc_id(who, "cam_tape", [taped, bare])


func hook_take_ready() -> void:
	_start = [taped.duplicate(true), bare.duplicate()]


func hook_take_start() -> void:
	game._rec_events.append([0.0, "cam_tape", [taped.duplicate(true), bare.duplicate()]])


# 場転の間に貼った・はがした物も、見返しに残す
func hook_take_resume() -> void:
	game._rec_events.append([float(game.take_t), "cam_tape", [taped.duplicate(true), bare.duplicate()]])


func hook_retake_done() -> void:
	if not _start.is_empty():
		_say(_start[0], _start[1])


func hook_playback(on: bool) -> void:
	if on:
		_live = [taped.duplicate(true), bare.duplicate()]
	elif not _live.is_empty():
		game.host_ev("cam_tape", _live)


# 出発・帰社：全部はがして、三脚に戻す
func _clear() -> void:
	if Net.is_host() and not (taped.is_empty() and bare.is_empty()):
		_say({}, {})
	_start = []
	_trial = []


func hook_depart() -> void:
	_clear()


func hook_return_office() -> void:
	_clear()
