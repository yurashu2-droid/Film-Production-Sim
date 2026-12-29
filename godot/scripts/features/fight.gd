extends Node
## 殺陣（たて）：当てないパンチ。（2026-12-29 ユーザー：スタントアクションも作り込める？）
## 本物の映画と同じで、こぶしは顔の手前で止める。撮影カメラから見て、こぶしと顔が重なっていれば、当たって見える。
##   ・手ぶらで、人のほうを見て左クリック → なぐるふり。続けて出すと、3発目は突き上げる（相手は吹っ飛ぶ）
##   ・なぐられた人は、当たる瞬間に S（後ろへ）でのけぞる ／ Space で後ろへ吹っ飛ぶ。何もしないと、平気な顔のまま
##   ・等身大パネルは、本当になぐっていい（倒れる）。手が無いので、なぐる役はできない
##   ・雇った役者は、自分でのけぞる（新人は、ときどき遅れる）。なぐる役も、台本どおりに自分でくり返す
##   ・近いほど、どこから撮っても重なりやすい。ただし、近すぎると本当に当たって、相手がのびる（映像としては、本物なので使える）
##   ・当たって見えた時だけ、当たった音がする。横から撮ってすき間が見えた時は、風を切る音だけ
##   ・吹っ飛んだ人は、ぶつかった物をはね飛ばす。飴ガラスの窓なら、突き破る（features/candy_glass.gd）
## 体の動きと、全員の画面・見返しへの出し方は features/parkour.gd。形は parkour_pose.gd。決めるのはホスト。
## 台本の決まりは "punch"（なぐる）・"blown"（吹っ飛ぶ）・"gust"（ひと振りで、後ろの物がぜんぶ倒れる）。production_beats.gd の judge_tick から呼ばれる。
## 確認は tests/fight_test.gd。説明は docs/production/fight.md
const Pose := preload("res://scripts/parkour_pose.gd")

const REACH := 2.5               # これより遠い人には、振らない（体の真ん中どうし。m）
const TOUCH := 0.86              # これより近いと、本当に当たる
const APART := 1.5               # 雇った役者が、相手との間に空ける距離
const FACING := 0.6              # 見ている向きから、この角度までの人が相手（ラジアン）
const SHORT := 0.36              # こぶしは、顔のこれだけ手前で止まる
const ARM := 1.25                # こぶしの届く、いちばん遠く（体の真ん中から）
const FACE_R := 0.30             # 画面の上で、こぶしと顔が、これだけの近さなら重なって見える（顔の大きさ。m）
const HIDE := 0.24               # なぐる人の体が、相手の顔を隠す太さ
const FACE_TALL := 0.16          # なぐられる人の身長が、画面の高さのこれ以上
const EARLY := 0.17              # のけぞる：当たる瞬間より、これだけ早くてもいい（秒）
const LATE := 0.42               #   〃 これだけ遅くてもいい
const COMBO := 1.3               # 前の一発から、この秒数のうちなら続き
const SETTLE := 0.035            # こぶしの形は、画面のコマで進む。届いた形になるのを、これだけ待ってから見る（秒）
const KNOCK_OUT := 1.4           # 本当に当たった時に、のびている秒数
const EVERY := 1.9               # 雇った役者が、なぐる間隔
const RAM_R := 0.55              # 吹っ飛んだ体が、物をはね飛ばす太さ
const GUST_SEC := 1.6            # ひと振りの、溜めを入れた長さ
const GUST_EVERY := 5.0          # 雇った役者が、ひと振りする間隔（仕掛ける人が、合わせられるように）
const GUST_WAIT := 1.8           # ひと振りから、この秒数のうちに倒れたら、そのせいに見える
const GUST_EARLY := 0.25         # 仕掛けが、これだけ早いのは見のがす
const GUST_N := 3                # 倒れる物の数
const GUST_FELL := 0.35          # これだけ落ちたか（m）、
const GUST_TIP := 0.35           #   〃 これだけ傾いたら、倒れた（上向きの成分）
const GUST_SMALL := 0.12         # これより小さい物は、数えない（半分の大きさ。m）
const BESIDE := 1.3             # 向かい合う間、自分の視点（三人称）を、右の肩の横へずらす幅（m。まっすぐ後ろだと、相手が自分の体に隠れる）
const WALL_OFF := 0.55           #   〃 後ろの壁から離す長さ
const BESIDE_FAR := 3.0          #   〃 ずらし始める、相手までの近さ
const COINS := 25
const COINS_MOST := 100

var game: Node
var log: Array = []              # ホスト：このテイクの結果 [{t, by, to, what, ok, why, react, view, touch}, ...]
var rammed := 0                  # ホスト：いま吹っ飛んでいる人が、はね飛ばした物の数（いちばん新しい一発）
var _clock := 0.0
var _swings: Array = []          # ホスト：振っている最中
var _reacts: Array = []          # ホスト：[誰, 動き, 時刻]
var _by_take := {}
var _read := 0                   # 台本の決まりが、どこまで読んだか
var _mark := {}                  # 台本の決まりの数え
var _wait := 0.0
var _turn := 1.0                 # 右・左・右
var _chain := 0
var _last := -100.0
var _threat := {}                # 自分がなぐられる所 {by, hit}
var _shift := 0.0                # 自分の視点を、横へずらしている幅
var _side := 1.0                 #   〃 側（1＝右 -1＝左）
var _side_t := 0.0
var _tight := false
var _short := false              # 視点の、後ろへ下がる長さを、いま変えている


func setup() -> void:
	process_physics_priority = -11        # parkour.gd より先（のけぞるのを、同じコマで渡す）
	process_priority = -11                # 操作の案内より先（照準を、_beside が外してから、案内が読む）


func _parkour() -> Node:
	return game.hooks.feature("parkour")


# ---- 自分の操作 ----

func _may(me: Node) -> bool:
	if me == null or int(me.held) != 0 or me.target != null or int(me.operating) != 0 or float(me.down) > 0.0 or bool(me.vehicle_riding()) or game.replaying or bool(game.get("audience")):
		return false
	var board: Variant = game.production.display if game.get("production") != null and game.production != null else null
	if board != null and str(board.hover) != "":
		return false
	var hands: Node = game.hooks.feature("rope_hands")
	return hands == null or (not hands.holding(int(me.peer_id)) and (hands.aim(me) as Dictionary).is_empty())


# 目の前の人の番号（参加者は、その番号。雇った役者は、負の番号。いなければ 0）
func facing(me: Node3D) -> int:
	var ahead: Vector3 = me.flat_forward()
	var best := 0
	var best_turn := FACING
	for who: int in _people():
		if who == int(me.peer_id):
			continue
		var gap: Vector3 = _parkour().body_of(who).global_position - me.global_position
		if absf(gap.y) > 1.2:
			continue
		gap.y = 0.0
		if gap.length() > REACH or gap.length() < 0.05:
			continue
		var turn := ahead.angle_to(gap)
		if turn < best_turn:
			best_turn = turn
			best = who
	return best


func _people() -> Array:
	var out: Array = (game.players as Dictionary).keys().filter(func(who: int) -> bool: return is_instance_valid(game.players[who]))
	for i in (game.actors as Array).size():
		var a: Node3D = game.actors[i]
		if a != null and (_panel(-(i + 1)) != null or (a.stand_in == null and str(a.grade) != "none" and not bool(a.is_flat()))):
			out.append(-(i + 1))
	return out


# その番号の役が等身大パネルなら、そのパネル
func _panel(who: int) -> RigidBody3D:
	if who >= 0 or -who - 1 >= (game.actors as Array).size():
		return null
	var s: Variant = game.actors[-who - 1].stand_in
	return s as RigidBody3D if s != null and is_instance_valid(s) else null


func hook_click(me: Node) -> bool:
	if not _may(me):
		return false
	var gust: bool = str(_cue().get("rule", "")) == "gust" and _role_of(int(me.peer_id)) == int(_cue().get("by", 0))
	var to := 0 if gust else facing(me)
	if to == 0 and not gust:
		return false
	_chain = _chain + 1 if _clock - _last < COMBO else 0
	_last = _clock
	var ahead: Vector3 = me.flat_forward()
	if to != 0:
		ahead = _parkour().body_of(to).global_position - me.global_position
		ahead.y = 0.0
		ahead = ahead.normalized()
	var spot := _aim(me, _parkour().body_of(to) if to != 0 else null, ahead)
	var what := "upper" if to != 0 and (_chain >= 2 or str(_cue().get("rule", "")) == "blown") else "punch"
	if _parkour().act(me, what, [spot, spot], _turn, ahead, atan2(ahead.x, ahead.z), to, GUST_SEC if gust else 0.0):
		_turn = -_turn
		if what == "upper":
			_chain = -1
	return true


# こぶしを出す先：顔の手前（近い人には、近くで止める）
func _aim(by: Node3D, to: Node3D, ahead: Vector3) -> Vector3:
	var from := by.global_position
	if to == null:
		return from + ahead * ARM + Vector3.UP * (_head(by).y - from.y) * 0.85
	var head := _head(to)
	var gap := Vector2(head.x - from.x, head.z - from.z).length()
	var out := from + ahead * clampf(gap - (0.05 if to in game.actors and to.stand_in is RigidBody3D else SHORT), 0.45, ARM)
	out.y = clampf(head.y, from.y + 0.5, _head(by).y + 0.35)
	return out


func _head(body: Node3D) -> Vector3:
	return body.vis.head_pos()


# なぐられた：S でのけぞる・Space で吹っ飛ぶ
func _answer() -> void:
	if _threat.is_empty():
		return
	if _clock > float(_threat.hit) + LATE - 0.08:
		_threat = {}
		return
	var me := game.local_player() as CharacterBody3D
	if me == null or game.ui_blocking():
		return
	var what := ""
	if Input.is_action_just_pressed("jump") and me.is_on_floor():
		what = "blown"
	elif Input.is_action_just_pressed("move_back"):
		what = "reel"
	if what == "":
		return
	var by: Node3D = _parkour().body_of(int(_threat.by))
	var away: Vector3 = me.global_position - by.global_position
	away.y = 0.0
	if int(me.held) != 0:
		game.act_release()
	if _parkour().act(me, what, [], -float(_threat.side), away, atan2(-away.x, -away.z), int(_threat.by)):
		me.vis.set_face("shock")
		me._face_t = 1.3
		_threat = {}


# ---- 全員の画面 ----

# 誰かが、なぐる・のけぞる・吹っ飛ぶ動きを始めた（parkour.gd から）
func began(a: Array) -> void:
	var who := int(a[0])
	var what := str(a[1])
	var hit := _clock + float(a[2]) * float(Pose.FIGHT[what][1])
	var to := int(a[6]) if a.size() > 6 else 0
	if what in ["punch", "upper"]:
		if to == Net.my_id():
			_threat = {"by": who, "hit": hit, "side": float(a[4])}
		if Net.is_host():
			_swings.append({"by": who, "to": to, "what": what, "side": float(a[4]), "hit": hit, "struck": false, "react": "", "view": "", "touch": false, "late": -1.0})
	elif Net.is_host():
		_reacts.append([who, what, _clock])


func hook_events() -> Array:
	return ["fight_hit"]


func hook_rec_events() -> Array:
	return ["fight_hit"]


# 当たって見えた（全員の画面。見返しでも鳴る）
func hook_event(_n: String, a: Array) -> void:
	var at: Vector3 = a[1]
	Sfx.play("thump", at, 3.0)
	Sfx.play("bump", at, 2.0)
	if bool(a[2]):
		Sfx.play("land", at, 2.0)


# ---- 進み（ホスト） ----

func _process(delta: float) -> void:
	if game != null:
		_beside(delta)


# なぐり合いの間だけ、自分の視点を肩の横へ。視点の置き場所は、毎コマ player.gd がまん中へ戻すので、そのあとで足す
func _beside(delta: float) -> void:
	var me: Node3D = game.local_player()
	if me == null or me.arm == null or me.first_person:
		_shift = 0.0
		return
	var want := 0.0
	if not game.replaying and int(me.operating) == 0 and _role_of(int(me.peer_id)) >= 0 and not _cue().is_empty():
		for who: int in _people():
			var gap: Vector3 = _parkour().body_of(who).global_position - me.global_position
			gap.y = 0.0
			if who != int(me.peer_id) and gap.length() < BESIDE_FAR and gap.length() > 0.05 and me.flat_forward().angle_to(gap) < PI * 0.35:
				want = BESIDE
	if want > 0.0:
		_side_t -= delta
		if _side_t <= 0.0:
			_side_t = 0.3
			var open := _open_side(me)
			if open != 0.0 and _shift < 0.05:
				_side = open
			_tight = open == 0.0 or open != _side          # 空いている側が変わった：いちど、まん中へ戻ってから
		if _tight:
			want = 0.0
	_shift = lerpf(_shift, want, 1.0 - exp(-delta * (5.0 if want > _shift else 4.0)))
	if _shift < 0.01:
		if _short:
			_short = false
			me.arm.spring_length = me.VIEW_BACK
		return
	me.arm.position.x = _shift * _side
	# ずらした分、照準は相手の横を通る。そこにある小道具を「つかむ」に化けさせない：本番で向き合っている間は、なぐるのが先
	if game.state == game.S.TAKE and int(me.held) == 0 and facing(me) != 0:
		me.target = null
	# 後ろがすぐ壁なら、壁から離して置く（壁から出っぱった柱の中へ入らないように）
	var from: Vector3 = _eye(me) + me.head.global_basis.x.normalized() * _shift * _side
	_short = true
	me.arm.spring_length = minf(float(me.VIEW_BACK), maxf(_room(me, from) - WALL_OFF, 0.25))          # 壁に背中が付いた時は、頭の真上まで寄る（壁に掛けた物の中へ入らない）


func _eye(me: Node3D) -> Vector3:
	return me.head.global_position + Vector3.UP * float(me._view_rise)


# そこから真後ろの、壁までの長さ
func _room(me: Node3D, from: Vector3) -> float:
	var back: Vector3 = me.head.global_basis.z.normalized() * float(me.VIEW_BACK)
	var hit: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + back, 1))
	return from.distance_to(hit.position) if not hit.is_empty() else float(me.VIEW_BACK) + WALL_OFF


# 視点を置ける側：右が先。壁や柱の裏に入る側は使わない（0＝どちらも狭い。まん中のまま）
func _open_side(me: Node3D) -> float:
	var from := _eye(me)
	var right: Vector3 = me.head.global_basis.x.normalized()
	var back: Vector3 = me.head.global_basis.z.normalized() * maxf(_room(me, from) - WALL_OFF, 0.5)
	for way: float in [1.0, -1.0]:
		var free := true
		for far: float in [0.0, 0.5, 1.0]:          # 肩の横・途中・視点の所。それぞれ、まん中から外へ
			var at := from + back * far
			var ray := PhysicsRayQueryParameters3D.create(at, at + right * way * (BESIDE + 0.35), 1)
			free = free and me.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		if free:
			return way
	return 0.0


func _physics_process(delta: float) -> void:
	if game == null:
		return
	_clock += delta
	if game.replaying:
		_swings.clear()
		_threat = {}
		return
	_answer()
	if not Net.is_host():
		return
	_direct(delta)
	_ram()
	for s: Dictionary in _swings.duplicate():
		if not bool(s.struck) and _clock >= float(s.hit) + SETTLE:
			_strike(s)
		if float(s.late) > 0.0 and _clock >= float(s.late):
			s.late = -1.0
			_hired_reacts(s)
		if bool(s.struck) and _clock >= float(s.hit) + (LATE + 0.7 if str(s.what) == "upper" else LATE):
			_swings.erase(s)
			_close(s)
	while not _reacts.is_empty() and float(_reacts[0][2]) < _clock - 4.0:
		_reacts.pop_front()


# こぶしが届く瞬間
func _strike(s: Dictionary) -> void:
	s.struck = true
	s.t = float(game.take_t)
	s.film = game.state == game.S.TAKE and not game.take_held()
	var by: Node3D = _parkour().body_of(int(s.by))
	var to: Node3D = _parkour().body_of(int(s.to)) if int(s.to) != 0 else null
	if by == null or to == null:
		return
	var gap: Vector3 = to.global_position - by.global_position
	gap.y = 0.0
	s.crew = _crew()
	s.view = _view(by, to, int(s.by))
	if gap.length() > REACH + 0.5:
		s.view = "届かない所で、振った"
	rammed = 0
	var board := _panel(int(s.to))
	if board != null:
		# 等身大パネル：届いていれば、本当に当たって倒れる
		if gap.length() < ARM + 0.2:
			s.react = "blown"
			board.sleeping = false
			# 顔を突かれて、台ごと後ろへ倒れる。押すだけでは、台の広さで立ち直る（一度かたむいて、戻っていた）
			board.linear_velocity = gap.normalized() * 1.9 + Vector3.UP * 0.9
			board.angular_velocity = Vector3.UP.cross(gap.normalized()) * 4.5
			game.host_ev("fight_hit", [int(s.to), _head(to), false])
		elif s.view == "":
			s.view = "パネルに、届いていなかった（パネルは、本当になぐっていい）"
		return
	if gap.length() < TOUCH:
		s.touch = true
		s.react = "hit"
		game.host_ev("fight_hit", [int(s.to), _head(to), true])
		if int(s.to) < 0:
			to.stunt_flat(KNOCK_OUT)
		game.host_ev("stunt_down", [int(s.to), KNOCK_OUT, to.global_position, Vector3.UP])
		return
	if s.view == "":
		game.host_ev("fight_hit", [int(s.to), _head(to), false])
	if int(s.to) < 0:
		if str(to.grade) == "rookie" and randf() < 0.3:
			s.late = _clock + randf_range(0.3, 0.7)          # 新人：のけぞるのが、遅れる
		else:
			_hired_reacts(s)


func _hired_reacts(s: Dictionary) -> void:
	var a: CharacterBody3D = _parkour().body_of(int(s.to))
	var by: Node3D = _parkour().body_of(int(s.by))
	if a == null or by == null or a.is_flat():
		return
	var away: Vector3 = a.global_position - by.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else a.global_basis.z * -1.0
	var what := "blown" if str(s.what) == "upper" else "reel"
	_parkour().host_play(int(s.to), what, [], -float(s.side), int(s.by))
	if what == "blown" and int(a.st) != int(a.St.STANDBY):
		a.rotation.y = atan2(-away.x, -away.z)
		a.knock(away * _parkour().BLOWN_BACK + Vector3.UP * _parkour().BLOWN_UP)
	a.vis.set_face("shock")


# 撮影カメラから見て、当たって見えるか（""＝見える。そうでなければ、理由）
func _view(by: Node3D, to: Node3D, who: int) -> String:
	var film: Node3D = game.program_camera()
	var cam: Camera3D = film.view_cam
	var vs := Vector2(film.view.size)
	var jd: RefCounted = game.judge
	var face := _head(to)
	if not jd._in_frame(cam, vs, face):
		return "なぐられる人の顔が、映っていなかった"
	if not (jd._in_frame(cam, vs, _head(by)) or jd._in_frame(cam, vs, by.vis.chest_pos())):
		return "なぐる人が、映っていなかった"
	var foot := cam.unproject_position(to.global_position)
	var top := cam.unproject_position(face + Vector3.UP * 0.2)
	if absf(foot.y - top.y) / vs.y < FACE_TALL:
		return "二人が、小さすぎた（寄るか、ズーム）"
	if jd._blocked(film.get_world_3d().direct_space_state, cam.global_position, face, [film.get_rid(), (to as CollisionObject3D).get_rid(), (by as CollisionObject3D).get_rid()]):
		return "なぐられる人の顔が、隠れていた"
	# なぐる人の背中が、相手の顔を隠していないか
	var pair := Geometry3D.get_closest_points_between_segments(cam.global_position, face, by.global_position, _head(by))
	if pair[0].distance_to(pair[1]) < HIDE and cam.global_position.distance_to(pair[1]) < cam.global_position.distance_to(face):
		return "なぐる人の背中で、相手の顔が隠れた（少し横へずらす）"
	var fist: Vector3 = _parkour().fist(who)
	if fist == Vector3.ZERO or fist.distance_to(by.global_position) > 3.0:
		fist = _aim(by, to, (to.global_position - by.global_position).normalized())
	if cam.is_position_behind(fist):
		return "こぶしが、映っていなかった"
	var at := cam.unproject_position(face)
	var wide := at.distance_to(cam.unproject_position(face + cam.global_basis.x * FACE_R))
	if cam.unproject_position(fist).distance_to(at) > wide:
		return "すき間が見えて、当たっていないのが分かった（なぐる人の肩ごしから撮る）"
	return ""


# 一発の結果を決める
func _close(s: Dictionary) -> void:
	if int(s.to) == 0:
		return
	var why := str(s.view)
	if str(s.react) == "":
		var name := _name(int(s.to))
		var early := false
		for r: Array in _reacts:
			if int(r[0]) != int(s.to):
				continue
			var off := float(r[2]) - float(s.hit)
			if off >= -EARLY and off <= LATE:
				s.react = str(r[1])
				break
			early = early or (off < -EARLY and off > -0.6)
		if str(s.react) == "" and early:
			why = "%sが、当たる前にのけぞった" % name
		elif str(s.react) == "" and why == "":
			why = ("%sの、のけぞるのが遅れた" % name if int(s.to) < 0 else "%sが、平気な顔をしていた（なぐられたら S か Space）" % name)
	if why == "" and bool(s.get("crew", false)):
		why = "スタッフが映っていた"
	log.append({"t": float(s.t), "by": int(s.by), "to": int(s.to), "what": str(s.what), "react": str(s.react), "view": str(s.view), "touch": bool(s.touch),
		"ok": why == "" and str(s.react) != "", "why": why, "rammed": rammed, "film": bool(s.get("film", false))})


func _crew() -> bool:
	return game.get("production") != null and game.production != null and not (game.production.notes.crew_in_frame() as Array).is_empty()


func _name(who: int) -> String:
	var aid := _role_of(who)
	return str(game.actors[aid].label) if aid >= 0 else "相手"


# その番号の人の役（-1＝役に入っていない）
func _role_of(who: int) -> int:
	if who < 0:
		return -who - 1
	for a: Node3D in game.actors:
		if a.stand_in != null and a.stand_in.get("peer_id") != null and int(a.stand_in.peer_id) == who:
			return int(a.aid)
	return -1


# その役の体の番号（0＝誰もいない。等身大パネルは、なぐられる役 hit だけできる）
func _who_plays(aid: int, hit := false) -> int:
	if aid < 0 or aid >= (game.actors as Array).size():
		return 0
	var a: Node3D = game.actors[aid]
	if a.stand_in != null:
		return int(a.stand_in.peer_id) if a.stand_in.get("peer_id") != null else (-(aid + 1) if hit else 0)
	return -(aid + 1) if str(a.grade) != "none" else 0


# 吹っ飛んでいる体が、ぶつかった物をはね飛ばす（ホスト）
func _ram() -> void:
	for who: int in _people():
		var now: Array = _parkour().now(who)
		if now.is_empty() or str(now[0]) != "blown" or float(now[1]) > 0.62:
			_mark.erase("ram%d" % who)
			continue
		var body: Node3D = _parkour().body_of(who)
		var done: Array = _mark.get_or_add("ram%d" % who, [])
		var last: Vector3 = _mark.get("at%d" % who, body.global_position)
		var way := body.global_position - last
		_mark["at%d" % who] = body.global_position
		if way.length() > 0.5 or way.length() < 0.004:
			way = -(body.vis as Node3D).global_basis.z * 0.05
		way.y = 0.0
		way = way.normalized()
		var ball := SphereShape3D.new()
		ball.radius = RAM_R
		var ask := PhysicsShapeQueryParameters3D.new()
		ask.shape = ball
		ask.transform = Transform3D(Basis.IDENTITY, body.global_position + Vector3.UP * 0.6 + way * 0.2)
		ask.collision_mask = 2
		for hit: Dictionary in body.get_world_3d().direct_space_state.intersect_shape(ask, 12):
			var p := hit.collider as RigidBody3D
			if p == null or p.get("pid") == null or p.pid in done or p.freeze or int(p.holder) != 0 or bool(p.get("fixed")):
				continue
			done.append(p.pid)
			rammed += 1
			p.sleeping = false
			p.apply_impulse((way * 3.6 + Vector3.UP * 1.8) * minf(p.mass, 14.0), Vector3.UP * p.half.y * 0.5)
			game.host_ev("sfx", ["bump", p.global_position])


# ---- 台本の場面（ホスト） ----

# いま演じているのが、なぐる場面なら、その場面（"by" なぐる役 ／ "hit" なぐられる役）。そうでなければ空
func _cue() -> Dictionary:
	var beats: Node = game.get("beats")
	if beats == null or not beats.active() or int(beats.scene) < 0 or bool(beats.holding):
		return {}
	var b: Dictionary = beats._beat(int(beats.scene))
	if str(b.get("rule", "")) not in ["punch", "blown", "gust"]:
		return {}
	if game.state == game.S.TAKE and not beats._waiting():
		return {}
	return b


# 雇った役者が、なぐる役をくり返す
func _direct(delta: float) -> void:
	var b := _cue()
	if b.is_empty() or game.state not in [game.S.PREP, game.S.TAKE]:
		_wait = 1.0
		return
	var aid := int(b.get("by", 0))
	var by := _who_plays(aid)
	if by >= 0:
		return                           # なぐる役は、班の人（自分で振る）
	var a: CharacterBody3D = game.actors[aid]
	if int(a.st) != int(a.St.BEAT_HOLD):
		_wait = maxf(_wait, 0.5)
		return
	_wait -= delta
	if str(b["rule"]) == "gust":
		if _wait <= 0.0:
			_wait = GUST_EVERY
			var ahead: Vector3 = a.global_basis.z
			var spot := _aim(a, null, ahead)
			_parkour().host_play(by, "punch", [spot, spot], 1.0, 0, GUST_SEC)
		return
	var to := _who_plays(int(b.get("hit", 1)), true)
	if to == 0:
		return
	var body: Node3D = _parkour().body_of(to)
	var panel := _panel(to) != null
	if to < 0 and not panel and int(body.st) != int(body.St.BEAT_HOLD):
		_wait = maxf(_wait, 0.6)
		return
	var gap: Vector3 = body.global_position - a.global_position
	gap.y = 0.0
	if gap.length() > (ARM + 0.1 if panel else APART + 0.14) or gap.length() < TOUCH + 0.25:
		if gap.length() > 0.05:
			var at: Vector3 = body.global_position - gap.normalized() * (ARM - 0.05 if panel else APART)
			at.y = a.global_position.y
			a.play_beat({"to": at, "gait": "walk", "pose": "idle", "look": "partner", "face_go": "angry", "face_hold": "angry"})
		return
	if _wait > 0.0:
		return
	_wait = EVERY + randf_range(-0.2, 0.3)
	var way := gap.normalized()
	a.rotation.y = atan2(way.x, way.z)
	var fist := _aim(a, body, way)
	_parkour().host_play(by, "upper" if str(b["rule"]) == "blown" else "punch", [fist, fist], _turn, to)
	_turn = -_turn


# 場面のつづきで、この決まりが出せるか（features/scene_more.gd）
func can(b: Dictionary) -> bool:
	return _who_plays(int(b.get("by", 0))) != 0 and (str(b["rule"]) == "gust" or _who_plays(int(b.get("hit", 1)), true) != 0)


# 決まり（production_beats.gd の judge_tick から）
func judge(rule: String, i: int, f: Dictionary, dt: float, crew: bool) -> void:
	var b: Dictionary = game.beats._beat(i)
	var key := "%d/%s" % [i, str(b.get("name", rule))]
	if str(_mark.get("key", "")) != key or int(_mark.get("entered", -1)) != int(game.beats.entered):
		_mark = {"key": key, "entered": int(game.beats.entered)}
		_read = log.size()
	if _who_plays(int(b.get("by", 0))) == 0:
		game.beats._note(i, ["なぐる役が、いなかった（パネルには、手が無い）"], dt)
	if rule == "gust":
		_rule_gust(i, b, dt, crew)
		return
	for k in range(_read, log.size()):
		var one: Dictionary = log[k]
		_read = k + 1
		if not bool(one.film):
			continue          # 場転の間に始めた、カメラの回っていない一発
		if (b.has("by") and _role_of(int(one.by)) != int(b["by"])) or (b.has("hit") and _role_of(int(one.to)) != int(b["hit"])):
			continue
		if not bool(one.ok):
			game.beats._note(i, [str(one.why)], 1.0)
			continue
		if rule == "blown":
			if str(one.react) not in ["blown", "hit"]:
				game.beats._note(i, ["のけぞっただけで、吹っ飛ばなかった（Space で、後ろへ）"], 1.0)
				continue
			if int(one.rammed) < int(b.get("into", 0)):
				game.beats._note(i, ["吹っ飛んだ先に、何も無かった（後ろに、物を積んでおく）"], 1.0)
				continue
		game.beats._acc[i] = float(game.beats._acc[i]) + 1.0
		if float(game.beats._acc[i]) >= float(b.get("times", 1)):
			game.beats._met(i)
			return
		game.beats._broadcast()


# 拳圧：なぐる役の、ひと振り。触っていないのに、後ろの物が、つぎつぎ倒れる（倒す人は映さない）
func _rule_gust(i: int, b: Dictionary, dt: float, crew: bool) -> void:
	var up: Dictionary = _mark.get_or_add("up", {})
	var fell: Dictionary = _mark.get_or_add("fell", {})
	for p: Node3D in game.props.values():
		if p.absent or int(p.holder) != 0 or bool(p.fixed) or p.kind in ["mark", "truck", "camera"] or maxf(p.half.x, maxf(p.half.y, p.half.z)) < GUST_SMALL:
			continue
		var c: Vector3 = p.center_global()
		var tall := p.global_basis.y.normalized().y
		if not up.has(p.pid):
			if (p as RigidBody3D).linear_velocity.length() < 0.15 and _seen(p):
				up[p.pid] = [c, tall]
			continue
		if fell.has(p.pid):
			continue
		var was: Array = up[p.pid]
		if (was[0] as Vector3).y - c.y > GUST_FELL or float(was[1]) - tall > GUST_TIP:
			fell[p.pid] = [_clock, _seen(p) and not crew]
	if crew:
		_mark["crew"] = _clock
	var swing := -100.0
	for s: Dictionary in _swings:
		if _role_of(int(s.by)) == int(b.get("by", 0)) and bool(s.struck):
			swing = maxf(swing, float(s.hit))
	if swing > 0.0:
		_mark["swing"] = swing
	swing = float(_mark.get("swing", -100.0))
	if swing < 0.0 or _clock < swing:
		return
	var n := 0
	for pid: int in fell:
		var off := float(fell[pid][0]) - swing
		if off >= -GUST_EARLY and off <= GUST_WAIT and bool(fell[pid][1]):
			n += 1
	if n >= int(b.get("n", GUST_N)):
		var a: Node3D = game.actors[int(b.get("by", 0))]
		if _clock - float(_mark.get("crew", -100.0)) < 0.5:
			game.beats._note(i, ["スタッフが映っていた（倒す人は、映さない）"], 1.0)
		elif not game.beats._shows(a.head_pos(), [a.get_rid()]):
			game.beats._note(i, ["振った人が、映っていなかった"], 1.0)
		else:
			_mark.erase("swing")
			game.beats._met(i)
			return
	if _clock > swing + GUST_WAIT:
		var early := fell.values().any(func(row: Array) -> bool: return float(row[0]) < swing - GUST_EARLY)
		game.beats._note(i, ["振る前に、倒れてしまった" if n == 0 and early else "振ったのに、倒れた物が足りなかった（%d個。%d個いる）" % [n, int(b.get("n", GUST_N))]], 1.0)
		_mark.erase("swing")
		_mark["up"] = {}
		_mark["fell"] = {}


func _seen(p: Node3D) -> bool:
	return game.beats._covers(p)


# ---- 画面の案内・お金・試写会 ----

# 何も狙っていない時の案内なので、まるごと差し替える形（keys_all）で足す（production_hud.gd の _apply_view）
func hook_hud(me: Node, label: String, keys: String) -> Dictionary:
	if label != "":
		return {}
	var b := _cue()
	var mine := _role_of(int(me.peer_id)) if me != null else -1
	if not b.is_empty() and mine >= 0 and str(b["rule"]) != "gust" and mine == int(b.get("hit", 1)):
		return {"keys_all": "S のけぞる ／ Space 吹っ飛ぶ ／ " + keys}
	if not _may(me):
		return {}
	if str(b.get("rule", "")) == "gust":
		return {"keys_all": "左クリック こぶしを振る ／ " + keys} if mine == int(b.get("by", 0)) else {}
	# 本番と通し稽古で、役に入っている人どうし・役者のそばだけ（事務所で仲間を見るたびに出さない）
	var to := facing(me)
	return {"keys_all": "左クリック なぐるふり ／ " + keys} if to != 0 and mine >= 0 else {}


func hook_new_job() -> void:
	_by_take.clear()
	log = []
	_read = 0


func hook_take_start() -> void:
	log = []
	_read = 0
	_mark = {}
	_swings.clear()


func hook_take_cut() -> void:
	if not (game.takes as Array).is_empty():
		_by_take[game.takes.size() - 1] = log.filter(func(one: Dictionary) -> bool: return bool(one.film)).duplicate(true)


func hook_fee_lines(index: int) -> Array:
	var sold: Array = (_by_take.get(index, []) as Array).filter(func(one: Dictionary) -> bool: return bool(one.ok))
	if sold.is_empty() or index >= (game.takes as Array).size() or (game.takes[index]["passed"] as Array).count(true) == 0:
		return []
	var out: Array = [["殺陣：当てていないのに、当たって見えた %d発" % sold.size(), mini(COINS * sold.size(), COINS_MOST)]]
	if sold.any(func(one: Dictionary) -> bool: return bool(one.touch)):
		out[0][0] = "殺陣：当たって見えた %d発（本当に当たったのも、ある）" % sold.size()
	return out


func hook_premiere_cues(index: int) -> Array:
	var out: Array = []
	for one: Dictionary in _by_take.get(index, []):
		if bool(one.touch) and bool(one.ok):
			out.append([float(one.t) + 0.3, "……いまの、本当に当たってない？", "wow"])
			break
		if bool(one.ok):
			out.append([float(one.t) + 0.3, "うわっ、痛そう！", "wow"])
			break
	for one: Dictionary in _by_take.get(index, []):
		if str(one.view).begins_with("すき間") and str(one.react) != "":
			out.append([float(one.t) + 0.6, "いま、届いてなかったよね？", "sad"])
			break
	return out


func hook_playback(_on: bool) -> void:
	_swings.clear()
	_reacts.clear()
	_threat = {}


func hook_return_office() -> void:
	_by_take.clear()
	hook_take_start()
