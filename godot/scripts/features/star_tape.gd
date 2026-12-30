extends Node
## ハリウッドの姿（features/star_look.gd）は、小さい体を布テープで無理やり引きしめて作ってある。時間がたつと、はじけて元に戻る。
##   ・持つのは、だいたい1分半（LOAD）。立っているだけでも進み、走る・跳ぶ・ぶつかると早い
##   ・進み方は段で見せる（star_wrap.gd）：左腕 → 右腕と脚 → 腹が「ぼよん」→ 顔（ぶるぶる）→ 「ばちん！」と全部はじけて、小さい体が飛び出す
##   ・ぶるぶるしている時に、跳ぶ・決めポーズをすると、そこではじける（自分から、出来事にできる）
##   ・ゆるんできたら、養生テープを持った仲間が F で巻き直せる（本番中でも。自分で自分に巻いてもよい）
##   ・本番を回すたびに、お直し（巻き直し）が入る。準備中は、はじけない。はじけた人も、撮り直しでは元の姿から始まる
##   ・決めるのはホスト。段の合図（star_slip・star_pop・star_tight）は見返しにも載る
const Stars := preload("res://scripts/star_casts.gd")
const Wrap := preload("res://scripts/star_wrap.gd")
const Burst := preload("res://scripts/star_burst.gd")
const Scrap := preload("res://scripts/star_scrap.gd")
const Strip := preload("res://scripts/star_strip.gd")
const NeckStretch := preload("res://scripts/neck_stretch.gd")
const ROPES := {"06H": Color(0.86, 0.80, 0.68)}      # はじけた時に、体がひもにほどけるキャラと、ひもの色
const SPRINGS := ["04H"]             # ばねの首：はじけた時に、ボタンが飛び、出て来た小さい体の首が、びよんびよんゆれる
const GEMS := ["03H"]                # 石の頭：段が進むと、ひびが走り、はじけた時に、かけらになって飛び散る
# ほどけるひも：[向き（度。0＝前）, 高さ, 長さ, 横の速さ, 上の速さ, 残る秒]。乱数にせず、1本ずつ決める
const ROPE_THROW := [[12, 1.35, 0.85, 3.6, 3.2, 3.0], [52, 1.10, 0.70, 4.6, 2.2, 2.6], [96, 1.50, 0.80, 3.0, 4.4, 3.2], [140, 1.20, 0.65, 4.2, 2.6, 2.5],
	[188, 1.45, 0.90, 2.6, 4.9, 3.3], [226, 1.05, 0.70, 4.4, 2.0, 2.4], [268, 1.40, 0.80, 3.2, 4.0, 3.1], [312, 1.15, 0.75, 4.8, 2.4, 2.7], [338, 0.80, 0.60, 2.4, 5.4, 3.4]]
const LOAD := [0.0, 26.0, 44.0, 62.0, 77.0, 90.0]      # 段が進む負担（立っているだけなら、秒と同じ）。最後が、はじける所
const RUN := 0.7                   # 走っている間、足す分
const LAND := 1.6                  # 1回の着地
const HIT := 7.0                   # ぶつかった時
const WIND := 0.9                  # 巻き直しにかかる秒
const NEAR := 2.4                  # 仲間に巻ける近さ（m）
const HAT := 7                     # 頭に引っかかる1本（帯の番号）
const POSES := ["ACTION", "POSE"]  # ぶるぶるの時にすると、はじける動き（決めポーズ。POSE はロボット）
const NECK := 1.62                 # 頭の骨が無い体（はじけて戻ったロボット）で、頭とみなす所の下の端

var game: Node
var look: Node                     # 着替えの仕組み（star_look.gd）
var pace := 1.0                    # 進む速さ（確認用に速くする）
var tape := {}                     # 誰 → {level, load}（ハリウッドの姿の人だけ。load はホストだけが使う）
var pops := {}                     # 誰 → はじけてからの秒（小さい体の、伸び縮み）
var winds := {}                    # 誰 → 巻き直してからの秒
var filmed: Array = []             # この本番で、はじけた時刻
var _by_take := {}
var _popped := {}                  # この本番で、はじけた人 → ふだんのキャラ（撮り直しで、もう一度巻く）
var _cues := {}                    # 誰 → 決めの動きの、前のコマの位置（監督のカチンコが鳴る所を見る）
var _hats := {}                    # 誰 → [頭に引っかかったテープ, 残りの秒]
var _air := {}                     # 誰 → 落ちる速さ（着地を見る）
var _live := {}                    # 見返しに入る前の様子
var _shake := 0.0
var _tops := {}                    # キャラ → 頭の骨から、てっぺんまで


func _ready() -> void:
	look = game.hooks.feature("star_look") if game != null else null


# ---- その人の体 ----

# 見返しの間は、記録で動いている体（試写会では人形）
func _body(who: int) -> Node3D:
	if look == null:
		look = game.hooks.feature("star_look")
	return look._film_body(who) if game.replaying else game.players.get(who)


func _on(who: int) -> bool:
	var body := _body(who)
	return body != null and body.get("vis") != null and Wrap.has(str(body.vis.tag))


func level_of(who: int) -> int:
	return int(tape[who]["level"]) if tape.has(who) else 0


# ---- ホスト：進める ----

func _physics_process(delta: float) -> void:
	if game == null or not Net.is_host() or game.replaying or game.production == null:
		return
	if game.state not in [game.S.PREP, game.S.COUNTDOWN, game.S.TAKE]:
		return
	for who: int in game.players:
		var pl: CharacterBody3D = game.players[who]
		if not _on(who) or look.running(who):
			tape.erase(who)
			_air.erase(who)
			continue
		if not tape.has(who):
			tape[who] = {"level": 0, "load": 0.0}
		_wear_out(who, pl, delta)


func _wear_out(who: int, pl: CharacterBody3D, delta: float) -> void:
	var row: Dictionary = tape[who]
	var before: float = _air.get(who, pl.global_position.y)
	var fall := (before - pl.global_position.y) / maxf(delta, 0.001)
	_air[who] = pl.global_position.y
	var was_falling: float = float(row.get("fall", 0.0))
	row["fall"] = maxf(fall, was_falling * 0.8)
	var landed := was_falling > 2.6 and fall < 0.6
	var here := Vector2(pl.global_position.x, pl.global_position.z)
	var speed: float = here.distance_to(row.get("at", here)) / maxf(delta, 0.001)
	row["at"] = here
	if game.state == game.S.TAKE and game.beats != null and bool(game.beats.holding):
		return                               # 場面のあいだ（録画が止まっている）は、進まない
	row["load"] = float(row["load"]) + delta * pace * (1.0 + (RUN if speed > 3.4 and speed < 30.0 else 0.0)) + (LAND * pace if landed else 0.0)
	if float(pl.down) > 0.0 and not bool(row.get("hurt", false)):
		row["load"] = float(row["load"]) + HIT * pace
	row["hurt"] = float(pl.down) > 0.0
	var at := int(row["level"])
	# 現場の準備中は、最初のひとはじけまで（回す前に、台無しにしない）
	if game.state != game.S.TAKE and int(game.production.phase) == 4:
		row["load"] = minf(float(row["load"]), LOAD[2] - 0.5)
	if at < Wrap.LAST:
		if float(row["load"]) >= LOAD[at + 1]:
			game.host_ev("star_slip", [who, at + 1])
		return
	if (float(row["load"]) >= LOAD[Wrap.LAST + 1] or landed or str(pl.vis.current) in POSES) and _can_pop(who, pl):
		var held: RigidBody3D = game._held_by(who)
		if held != null:                     # 持っている物は、手から飛ぶ
			game.host_release(held)
			held.linear_velocity += Vector3(0, 4.0, 0) - pl.flat_forward() * -2.0
		game.host_ev("star_pop", [who])


# 車・着ぐるみの中・カメラをのぞいている間・倒れている間は、待つ
func _can_pop(who: int, pl: Node3D) -> bool:
	if pl.vehicle_riding() or int(pl.operating) != 0 or float(pl.down) > 0.0:
		return false
	var suits: Node = game.hooks.feature("nininbaori")
	return suits == null or int(suits.suit_of(who)) == 0


# ---- 養生テープを持って F：仲間（いなければ自分）のテープを巻き直す ----

func hook_f(me: Node) -> bool:
	var who := _mend(me)
	if who == 0:
		return false
	h_wrap.rpc_id(1, who)
	return true


func hook_hud(me: Node, _label: String, _keys: String) -> Dictionary:
	var who := _mend(me)
	if who == 0:
		return {}
	return {"keys_all": ("F 自分のテープを巻き直す" if who == int(me.peer_id) else "F 仲間のテープを巻き直す") + "\n" + str(game.hold_hint())}


# いま F で巻き直せる人（0＝いない）。目の前のゆるんだ仲間が先
func _mend(me: Node) -> int:
	if me == null or me.cam == null or game.replaying or game.input_locked or int(me.operating) != 0 or not _has_tape(int(me.peer_id)):
		return 0
	var best := 0
	var most := 0.55
	for who: int in game.players:
		if who == int(me.peer_id) or not _loose(who):
			continue
		var at: Vector3 = game.players[who].global_position
		var toward: float = (at + Vector3(0, 1.1, 0) - me.cam.global_position).normalized().dot(-(me.cam as Camera3D).global_basis.z)
		if at.distance_to(me.global_position) <= NEAR and toward > most:
			most = toward
			best = who
	return best if best != 0 else (int(me.peer_id) if _loose(int(me.peer_id)) else 0)


func _has_tape(who: int) -> bool:
	var held: Node = game._held_by(who) if Net.is_host() else game.props.get(int(game.players[who].held))
	return held != null and str(held.kind) == "tape"


func _loose(who: int) -> bool:
	return level_of(who) > 0 and _on(who) and not winds.has(who) and not look.running(who)


@rpc("any_peer", "call_local", "reliable")
func h_wrap(who: int) -> void:
	if not Net.is_host() or game.replaying or game.state not in [game.S.PREP, game.S.COUNTDOWN, game.S.TAKE]:
		return
	var by := Net.sender()
	if not game.players.has(by) or not game.players.has(who) or not _has_tape(by) or not _loose(who):
		return
	if game.players[by].global_position.distance_to(game.players[who].global_position) > NEAR + 1.0:
		return
	host_tighten(who)


# 巻き直す（本番の前のお直し・仲間のテープ）
func host_tighten(who: int) -> void:
	if tape.has(who) and (int(tape[who]["level"]) > 0 or float(tape[who]["load"]) > 3.0):
		game.host_ev("star_tight", [who])


# ---- 合図 ----

func hook_events() -> Array:
	return ["star_slip", "star_pop", "star_tight", "star_tape_set"]


func hook_rec_events() -> Array:
	return ["star_slip", "star_pop", "star_tight"]


func hook_event(n: String, a: Array) -> void:
	match n:
		"star_slip":
			_slip(int(a[0]), int(a[1]))
		"star_pop":
			_pop(int(a[0]))
		"star_tight":
			_tight(int(a[0]))
		"star_tape_set":
			_set_all(a[0])


func _state() -> Dictionary:
	var out := {}
	for who: int in tape:
		out[who] = int(tape[who]["level"])
	return out


func _set_all(levels: Dictionary) -> void:
	pops.clear()
	winds.clear()
	if not game.replaying:
		for who: int in levels:
			if not tape.has(who):
				tape[who] = {"level": 0, "load": LOAD[int(levels[who])]}
			tape[who]["level"] = int(levels[who])
	else:
		tape.clear()
		for who: int in levels:
			tape[who] = {"level": int(levels[who]), "load": 0.0}
	for who: int in game.players:
		var body := _body(who)
		if body != null and _on(who):
			var wrap: SkeletonModifier3D = Wrap.of(body.vis)
			wrap.set_level(level_of(who), true)
			wrap.winding(1.0)


func _slip(who: int, level: int) -> void:
	if not tape.has(who):
		tape[who] = {"level": 0, "load": LOAD[level]}
	tape[who]["level"] = level
	var body := _body(who)
	if body == null or not _on(who):
		return
	var at: Vector3 = body.global_position + Vector3(0, 1.2, 0)
	Sfx.play("tape_rip", at, 2.0)
	Wrap.of(body.vis).set_level(level)
	if Wrap.STIFF.has(str(body.vis.tag)):     # 板のねじが外れて、ぶら下がる
		_clank(at, -5.0)
	if str(body.vis.tag) in GEMS:              # 石に、ぴきっとひびが走る
		Sfx.play("bottle_break", at + Vector3(0, 0.8, 0), -13.0 + 2.5 * level)
	if body == game.local_player():
		_shake = maxf(_shake, 0.35 + 0.15 * level)


func _clank(at: Vector3, db: float) -> void:
	if Sfx.has_sound("robot_land"):
		Sfx.play("robot_land", at, db)


func _tight(who: int) -> void:
	if tape.has(who):
		tape[who]["level"] = 0
		tape[who]["load"] = 0.0
	var body := _body(who)
	if body == null or not _on(who):
		return
	winds[who] = 0.0
	Wrap.of(body.vis).set_level(0)
	Sfx.play("tape_rip", body.global_position + Vector3(0, 1.1, 0), -4.0)


func _pop(who: int) -> void:
	tape.erase(who)
	_air.erase(who)
	winds.erase(who)
	var body := _body(who)
	if body == null or not _on(who):
		return
	var base := Stars.base_of(str(body.vis.tag))
	var floor_y: float = body.global_position.y
	var mid: Vector3 = body.global_position + Vector3(0, 1.1, 0)
	var strips: Array = Wrap.of(body.vis).burst(game, floor_y)
	var hat: MeshInstance3D = strips.pop_at(HAT)          # 1本だけ、頭に引っかかって残る
	Burst.spawn(game, body.global_position, strips, who)
	if Wrap.STIFF.has(str(body.vis.tag)):     # 鉄の体：外側の板と前輪が、外れて飛ぶ
		Scrap.spawn(game, body.vis, floor_y)
		_clank(mid, 0.0)
	elif ROPES.has(str(body.vis.tag)):       # 毛ひもで組んだ筋肉とよろい：輪が抜けて飛び、ひもが、いっぺんにほどける
		Scrap.spawn(game, body.vis, floor_y)
		_unravel(body, floor_y)
	elif str(body.vis.tag) in GEMS:          # 石の頭が砕けて、コートのボタンが飛ぶ
		Scrap.spawn(game, body.vis, floor_y)
		Sfx.play("glass_break", mid + Vector3(0, 0.8, 0), 1.0)
	elif str(body.vis.tag) in SPRINGS:
		Scrap.spawn(game, body.vis, floor_y)
		Sfx.play("tape_boing", mid + Vector3(0, 0.8, 0), 3.0)
	hat.pin = _on_head.bind(body)
	hat.ball = _head_ball.bind(body)
	if _hats.has(who) and is_instance_valid(_hats[who][0]):
		_hats[who][0].let_go(Vector3(0.6, 0.5, 0.4), 1.5)
	_hats[who] = [hat, 5.0]
	Sfx.play("tape_burst", mid, 5.0)
	Sfx.play("whoosh", mid, 0.0)
	Sfx.play("crowd_oh", mid + Vector3(0, 0, 0.5), 0.0)
	if not game.replaying:                    # 見返しの体は、記録の姿に合わせて、自分で替わる（player.gd・premiere.gd の apply_state）
		look._mark(look.stars, who, base, false)
		look._apply()
		if game.state == game.S.TAKE:
			filmed.append(float(game.take_t))
			_popped[who] = base
		if body.get("is_local") == true:
			body.velocity.y = 6.4             # 小さい体が、上へ飛び出す
			_shake = 1.3
	pops[who] = 0.0


# ほどけた毛ひもが、体のまわりから四方へ飛んで、床にくたっと落ちる
func _unravel(body: Node3D, floor_y: float) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = ROPES[str(body.vis.tag)]
	paint.roughness = 1.0
	paint = Scrap.near_clear(paint)
	var face := Basis(Vector3.UP, body.vis.global_rotation.y)
	for i in ROPE_THROW.size():
		var row: Array = ROPE_THROW[i]
		var a := deg_to_rad(float(row[0]))
		var out := face * Vector3(sin(a), 0, cos(a))
		var at: Vector3 = body.global_position + out * 0.24
		var rope: MeshInstance3D = Strip.new()
		game.add_child(rope)
		rope.loose_rope(at + Vector3(0, float(row[1]) + float(row[2]) * 0.5, 0), at + Vector3(0, float(row[1]) - float(row[2]) * 0.5, 0), 0.036, paint, i)
		rope.ground(floor_y)
		rope.let_go(out * float(row[3]) + Vector3(0, float(row[4]), 0), float(row[5]))


# ---- 全員：見た目 ----

func _process(delta: float) -> void:
	if game == null or look == null:
		return
	for who: int in game.players:
		var body := _body(who)
		if body == null or body.get("vis") == null or not _on(who):
			continue
		var fresh: bool = body.vis.skel.get_node_or_null("StarWrap") == null
		var wrap: SkeletonModifier3D = Wrap.of(body.vis)
		if fresh:
			wrap.set_level(level_of(who), true)
			wrap.popped_out.connect(_boing.bind(body))
		if not game.replaying and look.running(who):
			tape.erase(who)                  # 楽屋の車に入った：次に着る時は、きっちり巻いた所から
	for who: int in winds.keys():
		winds[who] = float(winds[who]) + delta
		var body := _body(who)
		if body == null or not _on(who):
			winds.erase(who)
			continue
		var k := clampf(float(winds[who]) / WIND, 0.0, 1.0)
		Wrap.of(body.vis).winding(k)
		# ひと回りしながら、足元から順に、きゅっと細くなる
		body.vis._model.rotation.y = TAU * 2.0 * (1.0 - pow(1.0 - k, 2.2)) if k < 1.0 else 0.0
		if k >= 1.0:
			winds.erase(who)
	for who: int in pops.keys():
		pops[who] = float(pops[who]) + delta
		var body := _body(who)
		if body == null:
			pops.erase(who)
			continue
		body.vis.scale = _spring_out(float(pops[who]))
		_neck_out(body.vis, float(pops[who]))
		if float(pops[who]) > 0.75:
			pops.erase(who)
			body.vis.scale = Vector3.ONE
	_clappers()
	for who: int in _hats.keys():
		var row: Array = _hats[who]
		row[1] = float(row[1]) - delta
		if not is_instance_valid(row[0]) or float(row[1]) <= 0.0 or _body(who) == null:
			if is_instance_valid(row[0]):
				row[0].let_go(Vector3(0.6, 0.5, 0.4), 2.2)
			_hats.erase(who)
	_jolt(delta)


# 監督（SPRINGS）の中から出て来た小さい体：首だけが、しばらくびよんびよんする
func _neck_out(vis: Node3D, t: float) -> void:
	if not Stars.up_of(str(vis.tag)) in SPRINGS:
		return
	var lift: SkeletonModifier3D = vis.skel.get_node_or_null("PopNeck")
	if lift == null:
		lift = NeckStretch.new()
		lift.name = "PopNeck"
		lift.bone = vis.skel.find_bone("HEAD")
		vis.skel.add_child(lift)
	lift.rise = 0.62 * exp(-3.2 * t) * sin(18.0 * t) if t <= 0.75 else 0.0


# 決めの動きで、監督のカチンコが閉じた所で鳴らす（動きのデータの .345 の所。音の頭に 0.03 秒の無音があるので、その分早く。new04h/motions04h.py の SN）
func _clappers() -> void:
	for who: int in game.players:
		var body := _body(who)
		if body == null or body.get("vis") == null or not str(body.vis.tag) in SPRINGS or str(body.vis.current) != "cue" or body.vis.anim == null or not body.vis.anim.is_playing():
			_cues.erase(who)
			continue
		var at: float = body.vis.anim.current_animation_position / maxf(body.vis.anim.current_animation_length, 0.01)
		if float(_cues.get(who, at)) < 0.335 and at >= 0.335:
			Sfx.play("clapper", body.global_position + Vector3(0, 1.6, 0), -2.0)
		_cues[who] = at


# 頭のてっぺん（引っかかったテープの、付け根）
func _on_head(body: Node3D) -> Array:
	if not is_instance_valid(body) or body.get("vis") == null or not is_instance_valid(body.vis) or body.vis.skel == null:
		return [Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Vector3.UP]
	var skel: Skeleton3D = body.vis.skel
	var x := _head_at(skel)
	var top := _top_of(body.vis)
	var b := x.basis.orthonormalized()
	# 帽子のつばの上から、顔の前へ垂れる
	return [x * Vector3(0.06, top * 0.86, 0.34), (b.z * 0.9 - b.x * 0.3).normalized(), (b.x * 0.95 + b.z * 0.3).normalized(), -b.y]


func _head_ball(body: Node3D) -> Array:
	if not is_instance_valid(body) or body.get("vis") == null or not is_instance_valid(body.vis) or body.vis.skel == null:
		return [Vector3.ZERO, 0.0]
	var skel: Skeleton3D = body.vis.skel
	var x := _head_at(skel)
	var top := _top_of(body.vis)
	return [x * Vector3(0.0, top * 0.42, 0.08), top * 0.62 * x.basis.get_scale().y]


# 頭の置き方。頭の骨が無い体は、胴の骨から、顔の下の所を出す
static func _head_at(skel: Skeleton3D) -> Transform3D:
	var head := skel.find_bone("HEAD")
	if head >= 0:
		return skel.global_transform * skel.get_bone_global_pose(head)
	var body := skel.find_bone("BODY")
	var rest := skel.get_bone_global_rest(body)
	return skel.global_transform * skel.get_bone_global_pose(body) * rest.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(0, NECK, 0))


# 頭の骨から、てっぺんまで（素材の大きさで）
func _top_of(vis: Node3D) -> float:
	var skel: Skeleton3D = vis.skel
	if not _tops.has(vis.tag):
		var top := 0.0
		for m: MeshInstance3D in skel.find_children("*", "MeshInstance3D", false, false):
			if m.skin != null:
				top = maxf(top, m.get_aabb().end.y)
		var head := skel.find_bone("HEAD")
		_tops[vis.tag] = top - (skel.get_bone_global_rest(head).origin.y if head >= 0 else NECK)
	return float(_tops[vis.tag])


# 飛び出した小さい体：押しつぶされていた分、縦に長く伸びて → 横に広がって → 落ち着く
static func _spring_out(t: float) -> Vector3:
	var tall := 1.0 + 0.85 * exp(-6.0 * t) * cos(20.0 * t)
	return Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))


func _boing(part: String, body: Node3D) -> void:
	if part in ["arm_l", "arm_r", "belly", "head"] and is_instance_valid(body):
		Sfx.play("tape_boing", body.global_position + Vector3(0, 1.2, 0), 3.0 if part == "belly" else -1.0)


# 自分の画面：はじけるたびに、ぐらっとする
func _jolt(delta: float) -> void:
	if _shake <= 0.0:
		return
	_shake = maxf(_shake - delta * 2.6, 0.0)
	var me: Node3D = game.local_player()
	if me == null or me.cam == null:
		return
	var t := Time.get_ticks_msec() * 0.001
	me.cam.h_offset = sin(t * 41.0) * 0.035 * _shake
	me.cam.v_offset = cos(t * 53.0) * 0.045 * _shake


# ---- 撮影の流れ（ホスト） ----

func hook_sync(who: int) -> void:
	if multiplayer.is_server() and who != multiplayer.get_unique_id():
		game.ev.rpc_id(who, "star_tape_set", [_state()])


func hook_depart() -> void:
	_fresh()


# 拠点を出る時・本番を回す時：全員のテープを巻き直しておく
func _fresh() -> void:
	for who: int in tape:
		tape[who]["load"] = 0.0
		tape[who]["level"] = 0
	game.host_ev("star_tape_set", [_state()])


func hook_take_start() -> void:
	filmed = []
	_popped = {}
	_fresh()
	game._rec_events.append([0.0, "star_tape_set", [_state()]])


func hook_take_resume() -> void:
	game._rec_events.append([float(game.take_t), "star_tape_set", [_state()]])


func hook_take_cut() -> void:
	_by_take[(game.takes as Array).size() - 1] = filmed.duplicate()


func hook_premiere_cues(index: int) -> Array:
	var times: Array = _by_take.get(index, [])
	return [] if times.is_empty() else [[float(times[0]) + 0.5, "えっ……中から、別の人が出てきた！？", "wow"]]


func hook_retake_done() -> void:
	# はじけた人も、もう一度巻いてから始める
	if not _popped.is_empty():
		var stars: Dictionary = (look.stars as Dictionary).duplicate(true)
		for who: int in _popped:
			look._mark(stars, who, str(_popped[who]), true)
		game.host_ev("stars", [stars])
	_popped = {}
	_fresh()


func hook_new_job() -> void:
	_by_take.clear()
	_popped = {}
	filmed = []


func hook_playback(on: bool) -> void:
	if on:
		_live = {}
		for who: int in tape:
			_live[who] = (tape[who] as Dictionary).duplicate()
		return
	game.host_ev("star_tape_set", [_live.keys().reduce(func(out: Dictionary, who: int) -> Dictionary: out[who] = int(_live[who]["level"]); return out, {})])
	for who: int in _live:
		if tape.has(who):
			tape[who]["load"] = _live[who]["load"]
	_live = {}
