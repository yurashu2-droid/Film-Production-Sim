extends Node
## 野次馬（見物人）。場面の列のある台本（production_beats.gd）なら、どれでも来る。最初の一本（講師の案内のある依頼）だけは来ない。
## 台本によって、2とおり（_full）：
##   ・ふつうの台本：撮り方だけを見に来る（1場面 CRAFT_ONLY 人まで）。場面が撮れて録画が止まると座る。疑われる事は無い
##   ・"rolls" の台本（「ばれる前に、カット！」の試作。いまは「転がる大岩・予告編」だけ）：下の全部
##   ・撮影をしていると、近所の人が確認用モニターをのぞきに集まってくる。集まった人の数が、そのまま上乗せの目盛り（1人 COINS コイン）。
##   ・主役は、撮り方（2026-12-27 ユーザー：撮影技法・カメラの演出を、ゲームとして）。台本どおりの場面が撮れると1人、出来事（爆発・倒れる など）が
##     映ると1人。あとは、新しい撮り方がそろうたびに1人：何かに貼ったカメラ（features/tape_cam.gd）が、貼った物と一緒に動く・追う・引いて見せる・
##     切り替える・真上から・落ちたカメラ。
##   ・同じ撮り方では、その映画の間は、もう増えない。貼る物を替えれば、別の撮り方になる（岩・背中・台車……。答えの一覧は無い）。
##   ・カットをかけると、その場面で来た人は座る（もう帰らない＝確定）。立っている人は、まだ帰るかもしれない。
##   ・撮れたあとも回していると、裏側（スタッフ・機材・板の裏・横から見たパネル）が映った時に疑われる。DOUBT_SEC 秒ごまかせないと
##     ばれて、立っている人は帰る（撮れた場面と、座った人は残る）。2（もう一度）で撮り直すと、また集まってくる。
##   ・ごまかし方：カメラを振る・前に立つ・煙や爆発で隠す・映り込んだ人が演技（Z）をして通行人のふりをする。
##     ごまかした事には、上乗せを付けない（わざとばらして稼げないように）。
##   ・映像のきれいさは見ない。何も起きていないのにカメラを振っても、増えない。
## 決めるのはホスト。人数と疑いは "onlookers" の合図で全員へ配り、人形は各自の画面で動かす（物ではない。当たり判定も無い。映画にも映らない）
const Onlooker := preload("res://scripts/onlooker.gd")

const COINS := 40                  # 1人ぶんの上乗せ
const PER_SCENE := 5               # 1場面で集まる人数の上限（台本どおりの1人 ＋ 4人）
const CRAFT_ONLY := 2              # ふつうの台本で、1場面に来る人数の上限（撮り方だけ）
const EVENTS := 1                  # そのうち、出来事だけで来る人の上限
const STEP := 0.05                 # 見分ける間隔（秒）
const HURRY := 2.0                 # 来る時の、いちばん遅い人の速さ（m/秒。騒ぎを聞きつけて、小走り）
const COME_FROM := 7.0             # これより遠くからは歩いて来ない（着くのが遅いと、何に驚いて来たのか分からなくなる）
const KEEP := 2.0                  # カメラの動きを覚えておく秒数

const DOUBT_SEC := 2.5             # 裏側が、これだけ映り続けると、ばれる
const CALM_SEC := 1.5              # 隠れてから、疑いが晴れるまで（いっぱいから 0 まで）
const DOUBT_BEFORE := 0.5          # 撮れる前は、首をかしげるだけ（ここまで。ばれない）
const PRETEND_SEC := 3.0           # 演技（Z）をしてから、通行人に見えている秒数
const GEAR := ["camera", "spot", "monitor", "clapper", "script", "cue_card", "rig_wagon"]
const GEAR_TALL := 0.05            # 画面の高さに対して、これより小さく映る機材は、気づかれない
const BACK := -0.12                # 板の表とカメラの向き（内積）：これより下なら、裏が見えている
const SIDE := 0.30                 # 等身大パネル：これより下なら、横から見えている（ただの板だと分かる。約70度より横）

const RUN := 2.6                   # 走っている（m/秒）
const WALK := 0.8
const ROLL_SIZE := 0.4             # 転がって目を引く大きさ（いちばん長い向きの半分）
const DROP_M := 1.0                # 落ちた
const TOPPLE_SEC := 1.2            # 立っていた物が、この秒数のうちに倒れたら「倒れた」

const TRACK_TURN := 0.35           # 追う：カメラの向きが、これだけ（約20度）変わる
const TRACK_MOVE := 0.9            # 　〃：または、カメラがこれだけ動く（m）
const TRACK_WENT := 1.2            # 　〃：そのあいだに、相手がこれだけ進む（m）
const PULL_FOV := 7.0              # 引いて見せる：画角が、これだけ広がる（度）
const PULL_BACK := 0.6             # 　〃：または、カメラがこれだけ下がる（m）
const PULL_WAIT := 0.7             # 　〃：相手が画面に入ってから、引き終わるまで待つ
const CUT_NEAR := 0.7              # 切り替える：出来事と切り替えの、時刻のずれ
const CUT_TURN := 0.44             # 　〃：前のカメラと、これだけ（約25度）ちがう向き
const CUT_RATIO := 1.6             # 　〃：または、これだけ寄り引きがちがう
const RIDE_SEC := 0.4              # 貼ったカメラ：芝居と一緒に動いている絵が、これだけ続いたら数える
const RIDE_MOVE := 0.8             # 　〃：カメラの速さ（m/秒）
const RIDE_TURN := 1.0             # 　〃：または、回る速さ（rad/秒）
const RIDE_SEEN := 1.2             # 　〃：役者か、動く物が、これだけ前までに映っていれば、続いているとみる（回るカメラは、映ったり外れたりする）

# 台本の決まりが、もともと求めている事（それだけでは増えない。撮れた時の1人に入っている）
const OWN := {"track": ["track"], "orbit": ["track"], "drop": ["fall"], "chase": ["run", "roll"], "pit": ["run", "roll", "dive"]}
const NAMES := {"run": "走る", "roll": "転がる", "fall": "落ちる", "topple": "倒れる", "burst": "爆発", "hit": "ぺちゃんこ", "dive": "飛び込む", "crash": "割れる", "emerge": "煙から現れる",
	"track": "追う", "pull": "引いて見せる", "switch": "切り替える",
	"face": "顔の前", "back": "背中から", "top": "真上から", "drop": "落ちたカメラ"}
# 試写会で、依頼主が気づくひとこと（ここにある物と、"on:"＝物に貼ったカメラが、撮り方）
const CRAFT := {"track": "おっ、追いかけてる", "pull": "うわ、後ろにいた！", "switch": "おっ、ここで切り替わるのか",
	"face": "わっ、顔が近い！", "back": "後ろ、後ろ！", "top": "おお、上から見てる", "drop": "あっ、カメラ落ちた？"}
const CRAFT_ON := "うわ、%sの目線だ"
const SMOKY := ["smoke", "explosion", "brawl", "tornado", "fire", "petals"]      # 演出効果（X）のうち、後ろを隠せる物

var game: Node

# ---- ホスト：いまの場面 ----
var now: Array = []                # この場面で来た人（来た理由。"script"＝台本どおりに撮れた）
var busted := false                # この場面は、ばれた（やり直すまで、だれも来ない）
var doubt := 0.0                   # 疑い（0〜1。1でばれる）
var why := ""                      # いま疑われている物（"crew"・"gear"・"back"・"side"。確認用）
var sat: Array = []                # 場面ごとの、座った人（来た理由の列）
var _scene := -1
var _entered := -1
var _redo := false                 # ばれたあとの撮り直し：芝居が終わりまで映ってから、また来る
var _held := false
var _tick := 0.0
var _sent := {}
var _marks: Array = []             # 撮り方が決まった時刻 [[秒, 名前, 場面], ...]
var _by_take := {}                 # テイクの番号 → {"sat": ..., "marks": ..., "names": ...}
var _names := {}                   # 物に貼ったカメラの呼び名（"on:boulder" → "大岩"）
var _ride := {}                    # 貼ったカメラの撮り方 → 芝居と一緒に動いた秒
var _story := -10.0                # 最後に、役者か動く物が映った時刻
var _told := {}                    # 映り込みを知らせた人
var _acted := {}                   # 演技をした時刻（人 → 秒）
var _clouds: Array = []            # 煙・爆発 [[場所, 晴れる時刻, 半径], ...]
var _hist: Array = []              # カメラの動き [{t, x, fov, pid}, ...]
var _switch := {}
var _moments: Array = []           # 一瞬の出来事 [[秒, 場所], ...]
var _pend: Array = []
var _follow := {}
var _vis_at := {}
var _body_at := {}
var _top := {}
var _up := {}
var _state_of := {}

# ---- 全員の画面：人形 ----
var people: Array = []             # [{"node", "slot", "sit"}, ...]（来た順）
var _seen_state := {"sit": 0, "stand": 0, "doubt": 0.0}
var _pointed := false
var _later: Array = []             # [[残りの秒, 関数], ...]（一人ずつ、ずらして動かす）
var _kind := 0
var _place_t := 0.0
var _warm := false
var _placed := Transform3D()
var _slots: Array = []


# 見物人の来る依頼か（最初の一本は、講師が一つずつ教えている間なので、来ない）
func _on() -> bool:
	return game.get("beats") != null and game.beats.active() and not bool(game.production.job().get("debut", false))


# 「ばれる前に、カット！」の台本か（出来事でも来る・ばれると帰る）
func _full() -> bool:
	return game.beats.keeps_rolling()


func _live() -> bool:
	return _on() and game.state == game.S.TAKE and not game.replaying


# ---- ホスト：数える ----

func hook_take_start() -> void:
	sat = []
	now = []
	_marks = []
	_names = {}
	_told = {}
	_acted = {}
	_clouds = []
	_scene = -1
	_entered = -1
	_held = false
	busted = false
	doubt = 0.0
	_sent = {}
	if _on():
		for i in (game.beats.list() as Array).size():
			sat.append([])
		_send("")


func _physics_process(delta: float) -> void:
	if not Net.is_host() or not _live() or sat.is_empty():
		return
	var beats: Node = game.beats
	if beats.holding:
		if not _held:
			_held = true
			_bank(_scene, bool(beats.lit[_scene]) if _scene >= 0 else false)
		return
	if beats.scene < 0:
		return
	if _held or int(beats.entered) != _entered:
		if not _held and _scene >= 0 and _scene != int(beats.scene):
			_bank(_scene, bool(beats.lit[_scene]))          # 長回しの台本：止めずに、次の場面へ進んだ
		_begin(int(beats.scene))
	_tick += delta
	if _tick < STEP:
		return
	var dt := _tick
	_tick = 0.0
	_watch(dt)
	if not _full():
		return
	if bool(beats.lit[_scene]) and not busted and "script" not in now and (not _redo or _acted_out()):
		now.append("script")
		_send("ok")
	_suspect(dt)


# 場面に入った（回し直した・もう一度）。ばれたあとの「もう一度」では、はじめから集まり直す
func _begin(scene: int) -> void:
	if scene != _scene or busted:
		now = []
	_redo = scene == _scene and (busted or (_redo and "script" not in now))
	_scene = scene
	_entered = int(game.beats.entered)
	_held = false
	busted = false
	doubt = 0.0
	why = ""
	_hist = []
	_switch = {}
	_moments = []
	_pend = []
	_follow = {}
	_vis_at = {}
	_body_at = {}
	_top = {}
	_up = {}
	_state_of = {}
	_ride = {}
	_story = -10.0
	_send("")


# 撮り直しの芝居が終わった：出ている全員が立ち位置に着いて、だれかが映っている
func _acted_out() -> bool:
	var seen := false
	for a: Node3D in game.beats.present():
		if not a.beat_arrived():
			return false
		seen = seen or _sees(a.chest_pos(), a.stand_in if a.stand_in != null else a)
	return seen


# カット：撮れた場面の人は座る（確定）。撮れていなければ、立ったまま待つ
func _bank(scene: int, lit: bool) -> void:
	doubt = 0.0
	why = ""
	if scene < 0 or not lit:
		_send("")
		return
	sat[scene] = [] if busted else now.duplicate()
	now = []
	busted = false
	_send("clap" if not (sat[scene] as Array).is_empty() else "")


func hook_take_cut() -> void:
	if sat.is_empty() or (game.takes as Array).is_empty():
		return
	var index: int = game.takes.size() - 1
	var passed: Array = game.takes[index]["passed"]
	if not _held and _scene >= 0 and _scene < passed.size():
		_bank(_scene, bool(passed[_scene]))
	now = []
	_by_take[index] = {"sat": sat.duplicate(true), "marks": _marks.duplicate(true), "names": _names.duplicate()}
	_send("")


func hook_new_job() -> void:
	_by_take.clear()
	sat = []


func hook_return_office() -> void:
	_by_take.clear()
	sat = []


# 座った人の数（場面の番号と、来た理由）：精算の行の並びと同じ順
func rows(index: int) -> Array:
	var out: Array = []
	var got: Array = (_by_take.get(index, {}) as Dictionary).get("sat", [])
	for i in got.size():
		if not (got[i] as Array).is_empty():
			out.append([i, got[i]])
	return out


func hook_fee_lines(index: int) -> Array:
	var out: Array = []
	for row: Array in rows(index):
		var names := PackedStringArray()
		for key: String in row[1]:
			var title := _title(key, _by_take[index]["names"])
			if title != "":
				names.append(title)
		var n: int = (row[1] as Array).size()
		out.append(["野次馬%d人%s" % [n, "" if names.is_empty() else "（%s）" % "・".join(names)], n * COINS])
	return out


func _is_craft(key: String) -> bool:
	return CRAFT.has(key) or key.begins_with("on:")


func _title(key: String, names: Dictionary) -> String:
	if key.begins_with("on:"):
		return "%sの目線" % str(names.get(key, "物"))
	return str(NAMES.get(key, ""))


# 試写会：撮り方が決まったコマで、依頼主が気づく。フィルムのコマに、撮り方の名前が入る（features/premiere.gd）
func hook_premiere_cues(index: int) -> Array:
	var out: Array = []
	var data: Dictionary = _by_take.get(index, {})
	var said := {}
	for mark: Array in data.get("marks", []):
		var key := str(mark[1])
		if said.has(key) or key not in (data["sat"][int(mark[2])] as Array):
			continue
		said[key] = true
		var line: String = str(CRAFT[key]) if CRAFT.has(key) else CRAFT_ON % str((data["names"] as Dictionary).get(key, "物"))
		out.append([float(mark[0]) + 0.15, line, "happy" if key in ["track", "switch"] else "wow", "shot:%s" % _title(key, data["names"])])
	return out


func _add(key: String) -> void:
	if busted or key in now or now.size() - (1 if "script" in now else 0) >= (PER_SCENE - 1 if _full() else CRAFT_ONLY):
		return
	if key in (OWN.get(str(game.beats.list()[_scene].get("rule", "")), []) as Array):
		return
	if _is_craft(key):
		for i in sat.size():
			if i != _scene and key in (sat[i] as Array):
				return          # その撮り方は、もう見せた
	elif not _full():
		return
	elif now.filter(func(k: String) -> bool: return k != "script" and not _is_craft(k)).size() >= EVENTS:
		return
	now.append(key)
	if _is_craft(key):
		_marks.append([float(game.take_t), key, _scene])
	_send("oh")


func _send(say: String, at: Vector3 = Vector3.INF) -> void:
	var sit := 0
	for list: Array in sat:
		sit += list.size()
	var data := {"sit": sit, "stand": now.size(), "doubt": snappedf(doubt, 0.1)}
	if say == "" and data == _sent:
		return
	_sent = data.duplicate()
	data["say"] = say
	if at != Vector3.INF:
		data["at"] = at
	game.host_ev("onlookers", [data])


# ---- ホスト：カメラと出来事 ----

func _cam() -> Dictionary:
	return _hist.back()


# その点が、そのときのカメラの画面のどこに映るか（-1〜1。後ろ・画面の外は INF）
func _spot(at: Vector3, shot: Dictionary) -> Vector2:
	var p: Vector3 = (shot["x"] as Transform3D).affine_inverse() * at
	if p.z > -0.1:
		return Vector2.INF
	var high := tan(deg_to_rad(float(shot["fov"])) * 0.5) * -p.z
	var out := Vector2(p.x / (high * 16.0 / 9.0), p.y / high)
	return out if absf(out.x) <= 1.0 and absf(out.y) <= 1.0 else Vector2.INF


func _in_shot(at: Vector3, shot: Dictionary) -> bool:
	return _spot(at, shot) != Vector2.INF


func _sees(at: Vector3, body: Node3D) -> bool:
	return _in_shot(at, _cam()) and bool(game.production.notes._seen(at, (body as CollisionObject3D).get_rid()))


func _watch(dt: float) -> void:
	var t: float = game.take_t
	var film: Node3D = game.program_camera()
	var shot := {"t": t, "pid": int(film.pid), "x": film.view_cam.global_transform.orthonormalized(), "fov": float(film.view_cam.fov)}
	if not _hist.is_empty() and int(_cam()["pid"]) != int(shot["pid"]):
		# カメラを切り替えた：前のカメラの動きは捨てる（切り替えを、振った・引いたと見まちがえない）
		_switch = {"t": t, "from": _cam()}
		_hist = []
		_follow = {}
		_pend = []
	_hist.append(shot)
	while _hist.size() > 1 and t - float(_hist[0]["t"]) > KEEP:
		_hist.pop_front()
	var moving := _things(dt)
	for thing: Array in moving:
		_see_thing(t, thing)
	_sudden(t)
	if not _riding():
		_check_pull(t)
	_check_switch(t, moving)
	_check_ride(t, dt, moving)
	_moments = _moments.filter(func(m: Array) -> bool: return t - float(m[0]) <= CUT_NEAR)


# いま動いている、目を引く物：[見分ける名前, 種類（run・walk・roll）, 場所, 体]
func _things(dt: float) -> Array:
	var out: Array = []
	for a: Node3D in game.beats.present():
		var body: Node3D = a.stand_in if a.stand_in != null else a
		var at: Vector3 = a.chest_pos()
		var key := "a%d" % int(a.aid)
		var was: Array = _body_at.get(key, [at, 0.0])
		var speed := lerpf(float(was[1]), Vector2(at.x - was[0].x, at.z - was[0].z).length() / dt, 0.35)
		_body_at[key] = [at, speed]
		if speed >= WALK and not (a.st == a.St.BEAT_GO and int(a._beat_leg) != 1):          # やり直しで印へ戻っている間は、芝居ではない
			out.append([key, "run" if speed >= RUN else "walk", at, body])
	for p: Node3D in game.props.values():
		if p.absent or p.holder != 0 or p.stored_in != 0 or p.kind in ["mark", "truck"]:
			continue
		var v: Vector3 = p.linear_velocity
		var h: Vector3 = p.half
		if maxf(h.x, maxf(h.y, h.z)) >= ROLL_SIZE and Vector2(v.x, v.z).length() >= game.beats.CHASE_SPEED and p.angular_velocity.length() >= game.beats.CHASE_SPIN:
			out.append(["p%d" % int(p.pid), "roll", p.center_global(), p])
	return out


func _see_thing(t: float, thing: Array) -> void:
	var key: String = thing[0]
	var kind: String = thing[1]
	var at: Vector3 = thing[2]
	if not _sees(at, thing[3]):
		if _follow.has(key) and t - float(_follow[key]["t"]) > 0.3:
			_follow.erase(key)
		return
	if kind != "walk":
		_add(kind)
	# 引いて見せる：さっきまで画面の外にいた物が、入ってきた
	if kind == "roll" and t - float(_vis_at.get(key, -10.0)) > 0.4:
		_hope_pull(t, at, true)
	_vis_at[key] = t
	# 追う：相手を画面の中に入れたまま、カメラの向きか場所が、ついて行く（何かに貼ったカメラは、貼った物に運ばれているだけなので、別に数える）
	if _riding():
		return
	var shot := _cam()
	var ahead: Vector3 = -(shot["x"] as Transform3D).basis.z
	var from: Vector3 = (shot["x"] as Transform3D).origin
	if not _follow.has(key):
		_follow[key] = {"t": t, "ahead": ahead, "from": from, "at": at}
	var f: Dictionary = _follow[key]
	f["t"] = t
	var turn := Vector2(ahead.x, ahead.z).angle_to(Vector2(f["ahead"].x, f["ahead"].z))
	var went: float = (at - (f["at"] as Vector3)).length()
	if went >= TRACK_WENT and (absf(turn) >= TRACK_TURN or from.distance_to(f["from"]) >= TRACK_MOVE):
		_add("track")


# 一瞬の出来事：落ちた・倒れた・ぺちゃんこ・飛び込んだ（爆発は、合図が届いた時）
func _sudden(t: float) -> void:
	for a: Node3D in game.beats.present():
		var body: Node3D = a.stand_in if a.stand_in != null else a
		var stunts: Node = game.hooks.feature("stunts")
		var down: bool = a.is_flat() or (stunts != null and "peer_id" in body and (stunts.downs as Dictionary).has(int(body.peer_id)))
		_edge(t, "f%d" % int(a.aid), down, "hit", a.chest_pos(), body)
		_edge(t, "d%d" % int(a.aid), a.in_pit() != null, "dive", a.chest_pos(), body)
	for p: Node3D in game.props.values():
		if p.absent or p.holder != 0 or p.immovable or p.stored_in != 0 or p.kind in ["mark", "truck"] or p.get("taped") == true:
			_top.erase(p.pid)
			_up.erase(p.pid)
			continue
		var c: Vector3 = p.center_global()
		var top := maxf(float(_top.get(p.pid, c.y)), c.y)
		_top[p.pid] = top
		if top - c.y >= DROP_M:
			_top[p.pid] = c.y
			_moment(t, "fall", c, p)
		var h: Vector3 = p.half
		if h.y < 0.45 or h.y < minf(h.x, h.z) * 1.3:
			continue          # 丸い物・四角い箱は、倒れたとは言わない
		var up: float = p.global_basis.y.normalized().y
		if up >= 0.85:
			_up[p.pid] = t
		elif up < 0.5 and _up.has(p.pid):
			if t - float(_up[p.pid]) <= TOPPLE_SEC:
				_moment(t, "topple", c, p)
			_up.erase(p.pid)


func _edge(t: float, key: String, on: bool, kind: String, at: Vector3, body: Node3D) -> void:
	if on and not bool(_state_of.get(key, on)):
		_moment(t, kind, at, body)
	_state_of[key] = on


func _moment(t: float, kind: String, at: Vector3, body: Node3D) -> void:
	if body != null and not _sees(at, body):
		return
	if body == null and not _in_shot(at, _cam()):
		return
	_moments.append([t, at])
	_add(kind)
	_hope_pull(t, at)


# ほかの仕組みが見つけた出来事（映っている時だけ知らせて来る）：飴ガラスが割れた "crash"・煙から人が現れた "emerge"
func note(kind: String, at: Vector3) -> void:
	if _live() and not _hist.is_empty() and not game.take_held():
		_moment(float(game.take_t), kind, at, null)


# 引いて見せる：少し前の画角では画面の外だった事が、引いたので見えた。引き終わるまで、少し待って決める
# entered：動いて画面に入ってきた物（さっきまで映っていなかったと分かっているので、場所は比べない。引くのと転がり込むのが重なってよい）
func _hope_pull(t: float, at: Vector3, entered: bool = false) -> void:
	var best := {}
	for shot: Dictionary in _hist:
		if (entered or not _in_shot(at, shot)) and (best.is_empty() or float(shot["fov"]) <= float(best["fov"])):
			best = shot
	if not best.is_empty():
		_pend.append([t, best])


func _check_pull(t: float) -> void:
	_pend = _pend.filter(func(p: Array) -> bool: return t - float(p[0]) <= PULL_WAIT)
	var shot := _cam()
	for p: Array in _pend:
		var was: Dictionary = p[1]
		var x: Transform3D = was["x"]
		var back := ((shot["x"] as Transform3D).origin - x.origin).dot(x.basis.z)
		if float(shot["fov"]) - float(was["fov"]) < PULL_FOV and back < PULL_BACK:
			continue
		for a: Node3D in game.beats.present():
			if _in_shot(a.chest_pos(), shot):
				_add("pull")
				_pend = []
				return


# 切り替える：出来事の瞬間に、ちがう向き（か、ちがう大きさ）のカメラへ替えた
func _check_switch(t: float, moving: Array) -> void:
	if _switch.is_empty():
		return
	if t - float(_switch["t"]) > CUT_NEAR:
		_switch = {}
		return
	var points: Array = _moments.map(func(m: Array) -> Vector3: return m[1])
	for thing: Array in moving:
		if str(thing[1]) != "walk" and _in_shot(thing[2], _switch["from"]) and _sees(thing[2], thing[3]):
			points.append(thing[2])        # 動きの途中で替えて、つなぐ
	for at: Vector3 in points:
		if not _in_shot(at, _cam()):
			continue
		var a: Vector3 = ((_switch["from"]["x"] as Transform3D).origin - at)
		var b: Vector3 = ((_cam()["x"] as Transform3D).origin - at)
		var ratio := maxf(a.length(), b.length()) / maxf(0.1, minf(a.length(), b.length()))
		if a.angle_to(b) >= CUT_TURN or ratio >= CUT_RATIO:
			_add("switch")
			_switch = {}
			return


func _tape() -> Node:
	return game.hooks.feature("tape_cam")


# 採用中のカメラが、動く物に貼ってある（貼った物に運ばれる）か、落ちて転がっている途中か
func _riding() -> bool:
	var tape := _tape()
	return tape != null and tape.key(game.program_camera()) not in ["", "top"]


# 貼ったカメラ：貼った物と一緒に動いていて、芝居が映っている（回るカメラは、映ったり外れたりしてよい）
func _check_ride(t: float, dt: float, moving: Array) -> void:
	var tape := _tape()
	var film: Node3D = game.program_camera()
	var key: String = tape.key(film) if tape != null else ""
	if key == "" or _hist.size() < 2:
		return
	var event := not _moments.is_empty() or key == "drop"          # 落ちて転がる絵は、それだけで見もの
	var seen := event
	for thing: Array in moving:
		if _sees(thing[2], thing[3]):
			seen = true
			event = event or str(thing[1]) != "walk"
	for a: Node3D in game.beats.present():
		var body: Node3D = a.stand_in if a.stand_in != null else a
		seen = seen or _sees(a.chest_pos(), body) or _sees(body.vis.head_pos(), body)
	if seen:
		_story = t
	var last: Dictionary = _hist[-2]
	var x: Transform3D = _cam()["x"]
	var was: Transform3D = last["x"]
	var gap := maxf(t - float(last["t"]), 0.001)
	var goes := x.origin.distance_to(was.origin) / gap >= RIDE_MOVE or Quaternion(x.basis).angle_to(Quaternion(was.basis)) / gap >= RIDE_TURN
	if t - _story > RIDE_SEEN or not (event if key == "top" else goes):
		return
	_ride[key] = float(_ride.get(key, 0.0)) + dt
	if float(_ride[key]) >= (0.2 if key == "top" else RIDE_SEC):
		_names[key] = tape.name_of(film)
		_add(key)


# 中心の合図：爆発（出来事・隠す煙）、演出効果（隠す煙）、演技（通行人のふり）
func hook_core_event(n: String, a: Array) -> void:
	if n not in ["burst", "stage_fx", "perform"] or not Net.is_host() or not _live() or _hist.is_empty() or game.take_held():
		return
	var t: float = game.take_t
	match n:
		"perform":
			_acted[int(a[0])] = t
		"burst":
			_clouds.append([a[0], t + 2.0, 1.8])
			_moment(t, "burst", a[0], null)
		"stage_fx":
			if str(a[1]) in SMOKY:
				_clouds.append([(a[4] as Vector3) + Vector3.UP, t + 4.0, 1.5])


# ---- ホスト：疑い ----

func _suspect(dt: float) -> void:
	if busted:
		return
	var lit: bool = "script" in now
	var seen := exposed()
	why = "" if seen.is_empty() else str(seen[0])
	var was := doubt
	if seen.is_empty():
		doubt = maxf(0.0, doubt - dt / CALM_SEC)
	else:
		doubt = minf(1.0 if lit else DOUBT_BEFORE, doubt + dt / DOUBT_SEC)
		if why == "crew" and lit and not _told.has(int(seen[1])):
			_told[int(seen[1])] = true
			game.beats._tell(int(seen[1]), "映っている！ Z の演技で、通行人のふり", true)
	if doubt >= 1.0:
		busted = true
		now = []
		doubt = 0.0
		_send("aww", seen[2])
	elif was < 0.3 and doubt >= 0.3:
		_send("hm", seen[2])
	elif was < 0.6 and doubt >= 0.6:
		_send("hmm", seen[2])
	else:
		_send("")


# いま映っている裏側 [種類, 人の番号, 場所]（無ければ空）
func exposed() -> Array:
	var notes: RefCounted = game.production.notes
	for who: int in game.players:
		var pl: Node3D = game.players[who]
		if notes._acting(pl) or float(game.take_t) - float(_acted.get(who, -100.0)) <= PRETEND_SEC:
			continue
		for at: Vector3 in [pl.vis.chest_pos(), pl.vis.head_pos()]:
			if notes._seen(at, pl.get_rid()) and not _hidden(at):
				return ["crew", who, at]
	var shot := _cam()
	var eye: Vector3 = (shot["x"] as Transform3D).origin
	for p: Node3D in game.props.values():
		if p.absent or p.stored_in != 0 or int(p.pid) == int(shot["pid"]):
			continue
		var tool: bool = p.kind in GEAR
		if not tool and not bool(p.one_sided):
			continue
		var at: Vector3 = p.center_global()
		if not _in_shot(at, shot):
			continue
		var kind := "gear"
		if tool:
			var tall: float = float(p.half.y) / (eye.distance_to(at) * tan(deg_to_rad(float(shot["fov"])) * 0.5))
			if tall < GEAR_TALL:
				continue
		else:
			if p.global_basis.y.normalized().y < 0.6:
				continue          # 倒れている板は、ただの板
			var face: float = p.global_basis.z.normalized().dot((eye - at).normalized())
			if p.kind == "standin" and face < SIDE:
				kind = "side" if face > BACK else "back"
			elif face < BACK:
				kind = "back"
			else:
				continue
		if notes._seen(at, p.get_rid()) and not _hidden(at):
			return [kind, 0, at]
	return []


# 煙や爆発の向こうにあって、見えない
func _hidden(at: Vector3) -> bool:
	var eye: Vector3 = (_cam()["x"] as Transform3D).origin
	for c: Array in _clouds:
		if float(game.take_t) < float(c[1]) and Geometry3D.get_closest_point_to_segment(c[0], eye, at).distance_to(c[0]) <= float(c[2]):
			return true
	return false


# ---- 全員の画面：人形 ----

func hook_events() -> Array:
	return ["onlookers"]


func hook_event(_n: String, a: Array) -> void:
	_apply(a[0])


func hook_sync(who: int) -> void:
	if multiplayer.is_server() and who != multiplayer.get_unique_id() and not _sent.is_empty():
		var data := _sent.duplicate()
		data["say"] = ""
		game.ev.rpc_id(who, "onlookers", [data])


func _apply(data: Dictionary) -> void:
	var say := str(data.get("say", ""))
	var sit := int(data["sit"])
	var total := sit + int(data["stand"])
	var fresh := total == 0 and int(_seen_state["sit"]) + int(_seen_state["stand"]) > 0 and say != "aww"
	_seen_state = data
	if fresh:
		_pointed = false
	# 立っている人から、うしろの順に帰る
	var gone := 0
	while people.size() > total:
		var one: Dictionary = people.pop_back()
		_send_home(one, say == "aww", 0.45 * float(gone) + randf_range(0.0, 0.15))          # 一人、また一人と帰る
		gone += 1
	while people.size() < total:
		_come()
	for i in people.size():
		var node: Node3D = people[i]["node"]
		if i < sit and not bool(people[i]["sit"]):
			people[i]["sit"] = true
			_soon(0.2 + 0.32 * float(i % 4) + randf_range(0.0, 0.12), func() -> void:
				if is_instance_valid(node):
					node.seated = true)
		node.lean = clampf(0.15 + 0.22 * float(int(data["stand"])), 0.0, 1.0) * (0.6 if i < sit else 1.0)
		node.doubt = clampf(float(data["doubt"]) * 1.4 * (0.75 + 0.5 * fposmod(float(i) * 0.37, 1.0)), 0.0, 1.0)
	match say:
		"oh", "ok", "clap":
			var there := 0
			for i in people.size():
				if not bool(people[i]["here"]):
					continue          # まだ歩いている人は、着いてから驚く（_process）
				there += 1
				var node: Node3D = people[i]["node"]
				_soon(0.05 * float(i) + randf_range(0.0, 0.12), func() -> void:
					if is_instance_valid(node):
						node.hop())
			if there > 0:
				_voice("applause" if say == "clap" else "crowd_oh", -8.0 if say == "clap" else 0.0)
			if say == "ok" and game.get("hud") != null:
				game.hud.show_toast("OK！ まだ回っている（%s でカット）" % Keybinds.label("cut"), game.hud.GREEN, 3.0)
		"hm":
			_voice("crowd_hm", 0.0)
		"hmm":
			_voice("crowd_hm", 3.0)
			if data.has("at") and not people.is_empty():
				# 一人が、モニターを指さす（何が変なのかは、モニターを見れば分かる）
				people[0]["node"].point_at(_screen())
				_pointed = true
		"aww":
			_voice("crowd_aww", 3.0)
			if game.get("hud") != null:
				game.hud.show_toast("ばれた！ 立ち見の人が帰った（2 で、この場面をもう一度）", game.hud.YELLOW, 3.5)


func _voice(sound: String, db: float) -> void:
	if DisplayServer.get_name() != "headless":
		Sfx.play(sound, _screen(), db)


func _soon(wait: float, what: Callable) -> void:
	_later.append([wait, what])


func _monitor() -> Node3D:
	return game.production.get("monitor_prop") if game.get("production") != null else null


func _screen() -> Vector3:
	var m := _monitor()
	return m.global_transform * Vector3(0, 1.7, 0.2) if m != null else Vector3.ZERO


# モニターの前の、立ち位置（真ん中は、操作する人のために空けておく）。壁の向こう・床の無い所は外す
func _find_slots() -> void:
	var m := _monitor()
	_slots = []
	if m == null:
		return
	_placed = m.global_transform
	var space := m.get_world_3d().direct_space_state
	var face: Vector3 = m.global_basis.z
	var base := atan2(face.x, face.z)
	for ring: Array in [[2.5, [24.0, 48.0, 72.0]], [3.3, [16.0, 34.0, 52.0, 70.0]], [4.1, [12.0, 26.0, 40.0, 54.0]]]:
		for deg: float in ring[1]:
			for side: float in [-1.0, 1.0]:
				var way := base + deg_to_rad(deg * side)
				var at: Vector3 = m.global_position + Vector3(sin(way), 0.0, cos(way)) * float(ring[0])
				var wall := PhysicsRayQueryParameters3D.create(m.global_position + Vector3(0, 1.4, 0), at + Vector3(0, 1.4, 0), 1)
				if not space.intersect_ray(wall).is_empty():
					continue
				var floor_ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.4, 0), at - Vector3(0, 1.2, 0), 1)
				var hit := space.intersect_ray(floor_ray)
				if hit.is_empty():
					continue
				_slots.append(hit.position)


func _slot(i: int) -> Vector3:
	if _slots.is_empty():
		_find_slots()
	if _slots.is_empty():
		return _screen()
	var at: Vector3 = _slots[i % _slots.size()]
	return at + Vector3(sin(float(i) * 7.1), 0.0, cos(float(i) * 4.3)) * 0.16


# 軽トラのほうから、歩いてくる
func _door(i: int) -> Vector3:
	var truck: Node3D = game.truck
	var at: Vector3 = truck.global_position + Vector3(sin(float(i) * 2.1) * 1.2, 0.0, 2.4 + 0.5 * float(i % 3))
	at.y = _slot(0).y
	return at


func _come() -> void:
	var i := people.size()
	var node: Node3D = Onlooker.new()
	add_child(node)
	node.setup(_kind)
	_kind += 1
	var from := _door(_kind)
	from = _slot(i) + (from - _slot(i)).limit_length(COME_FROM)
	node.global_position = from
	node.pace = maxf(node.pace * 1.7, HURRY)
	node.goal = _slot(i)
	node.watch = _screen()
	people.append({"node": node, "slot": i, "sit": false, "here": false})


func _send_home(one: Dictionary, sad: bool, wait: float) -> void:
	var node: Node3D = one["node"]
	node.gone.connect(node.queue_free)
	var to := _door(int(one["slot"]) + 3)
	_soon(wait, func() -> void:
		if is_instance_valid(node):
			node.seated = false
			if sad:
				node.slump()
			node.leave(to))


func _process(delta: float) -> void:
	for job: Array in _later:
		job[0] = float(job[0]) - delta
	for job: Array in _later.filter(func(j: Array) -> bool: return float(j[0]) <= 0.0):
		(job[1] as Callable).call()
	_later = _later.filter(func(j: Array) -> bool: return float(j[0]) > 0.0)
	if people.is_empty() and get_child_count() == 0:
		if not _warm and _on() and int(game.production.phase) == 4:
			_warm = true
			Onlooker.warm()          # 人形の形を、現場に着いた時に作っておく（本番中に固まらないように）
		return
	var here: bool = game.get("production") != null and int(game.production.phase) == 4
	var watching: bool = game.state in [game.S.TAKE, game.S.RESULT] and not game.replaying
	if not here or game.state == game.S.REPLAY or game.replaying:
		_clear()          # 帰り道・試写会・見返し：いない
		return
	if not watching:
		while not people.is_empty():
			_send_home(people.pop_back(), false, randf_range(0.0, 0.8))
		return
	for i in people.size():
		if not bool(people[i]["here"]) and people[i]["node"].arrived():
			people[i]["here"] = true
			if not bool(people[i]["sit"]):
				people[i]["node"].hop()
				_voice("crowd_oh", -7.0)
	# モニターを動かしたら、ついて行く
	_place_t -= delta
	if _place_t <= 0.0:
		_place_t = 0.5
		var m := _monitor()
		if m != null and (m.global_position.distance_to(_placed.origin) > 0.4 or m.global_basis.z.angle_to(_placed.basis.z) > 0.3):
			_find_slots()
			for one: Dictionary in people:
				one["node"].goal = _slot(int(one["slot"]))
				one["node"].watch = _screen()


func _clear() -> void:
	people = []
	_later = []
	for child: Node in get_children():
		child.queue_free()
