extends Node3D
## 野次馬（近所の人）の人形 1 体。見た目と動きだけ。いつ来て、いつ沸いて、いつ帰るかは、呼ぶ側が決める。
##
## 使い方（呼ぶ側は preload する）：
##   var o: Node3D = Onlooker.new();  add_child(o);  o.setup(3)
##   o.global_position = 出る所;  o.goal = 立つ所;  o.watch = 画面の真ん中
##   o.lean = 0.8（前のめり）/ o.doubt = 1.0（首かしげ）/ o.seated = true（腰を下ろす。歩いている途中なら、着いてから）
##   o.hop()（おおっ）/ o.point_at(場所)（指さす）/ o.slump()（なーんだ）/ o.leave(帰る所) → gone の合図
##
## 作り：骨の入ったメッシュ 1 枚（体・髪・服・持ち物の全部）と、足もとの丸い影 1 枚。材質は全員で共通。
##   形は種類ごとに 1 回だけ作って使い回す（static）。はじめての時に固まらせたくなければ、先に warm() を呼ぶ。
##   setup に 8〜15 を渡すと、同じ種類の色ちがいになる。
##   影は落とさない：層を外しても、影だけは映画のカメラに映ってしまうため（ほかの「制作班だけに見える物」と同じ）。
## 体の前は +Z（cast_visual.gd と同じ）。左手は +X。
signal gone

const KINDS := 8
const CREW_LAYER := 1 << 11          # 映画には映らない層（film_camera.gd と同じ番号）

# 骨。親子は付けず、全部を体の座標で置く（毎コマ、こちらで計算するため）
enum { HIPS, CHEST, HEAD, UARM_L, FARM_L, UARM_R, FARM_R, THIGH_L, SHIN_L, FOOT_L, THIGH_R, SHIN_R, FOOT_R, PROP, FLAP, MOUTH, LIDS, BONES }
const ANKLE := 0.055                 # くるぶしの高さ

# 種類ごとの寸法（m）。hip＝股の高さ、fx＝足の開き（片側）、sh＝肩（横・高さ）、neck＝首、arm＝上腕・前腕、
# hunch＝もともとの猫背、pace＝歩く速さ、busy＝物を持つ手（0 左・1 右・-1 なし）、carry＝その手の場所（腕の長さを 1 として）、
# hang＝持ち方（crook ひじに掛ける・hand 提げる・chest わきに抱える・cane 杖）、
# flap＝揺れる物の [付いている骨, 付け根, 長さ]、sit＝座り方（0 体育座り・1 あぐら）、wide＝体の幅
const BODY := [
	{"name": "買い物かごのおばあちゃん", "hip": 0.30, "fx": 0.075, "waist": 0.42, "sh": Vector2(0.135, 0.635), "neck": 0.685, "arm": Vector2(0.135, 0.15),
		"head": Vector3(0.158, 0.155, 0.150), "hunch": 0.24, "pace": 0.72, "busy": 0, "carry": Vector3(-0.35, -0.50, 0.62), "hang": "crook",
		"flap": [HEAD, Vector3(0, 0.965, -0.075), -0.07], "sit": 0, "wide": 0.24},
	{"name": "スーツの会社員", "hip": 0.475, "fx": 0.075, "waist": 0.60, "sh": Vector2(0.142, 0.845), "neck": 0.925, "arm": Vector2(0.185, 0.20),
		"head": Vector3(0.140, 0.162, 0.142), "hunch": 0.05, "pace": 1.25, "busy": 0, "carry": Vector3(0.14, -0.96, 0.04), "hang": "hand",
		"flap": [HIPS, Vector3(0, 0.52, -0.11), 0.12], "sit": 1, "wide": 0.22},
	{"name": "ランドセルの子ども", "hip": 0.215, "fx": 0.062, "waist": 0.29, "sh": Vector2(0.112, 0.455), "neck": 0.495, "arm": Vector2(0.10, 0.115),
		"head": Vector3(0.160, 0.150, 0.152), "hunch": 0.0, "pace": 1.55, "busy": -1, "carry": Vector3.ZERO, "hang": "",
		"flap": [CHEST, Vector3(0, 0.485, -0.085), 0.2], "sit": 0, "wide": 0.20},
	{"name": "エプロンの店の人", "hip": 0.365, "fx": 0.105, "waist": 0.50, "sh": Vector2(0.222, 0.765), "neck": 0.820, "arm": Vector2(0.165, 0.185),
		"head": Vector3(0.162, 0.158, 0.158), "hunch": 0.02, "pace": 1.0, "busy": -1, "carry": Vector3.ZERO, "hang": "",
		"flap": [HIPS, Vector3(0, 0.505, -0.215), 0.18], "sit": 1, "wide": 0.32},
	{"name": "ジャージで走っていた人", "hip": 0.455, "fx": 0.078, "waist": 0.565, "sh": Vector2(0.144, 0.806), "neck": 0.875, "arm": Vector2(0.175, 0.19),
		"head": Vector3(0.130, 0.150, 0.138), "hunch": 0.04, "pace": 1.75, "busy": -1, "carry": Vector3.ZERO, "hang": "",
		"flap": [CHEST, Vector3(0.085, 0.86, -0.115), 0.26], "sit": 1, "wide": 0.21},
	{"name": "配達の人", "hip": 0.405, "fx": 0.088, "waist": 0.525, "sh": Vector2(0.172, 0.770), "neck": 0.840, "arm": Vector2(0.17, 0.185),
		"head": Vector3(0.148, 0.150, 0.142), "hunch": 0.03, "pace": 1.3, "busy": 0, "carry": Vector3(0.62, -0.72, 0.34), "hang": "chest",
		"flap": [HIPS, Vector3(-0.12, 0.47, -0.13), 0.1], "sit": 1, "wide": 0.25},
	{"name": "杖のおじいちゃん", "hip": 0.345, "fx": 0.080, "waist": 0.46, "sh": Vector2(0.138, 0.700), "neck": 0.755, "arm": Vector2(0.155, 0.175),
		"head": Vector3(0.138, 0.158, 0.146), "hunch": 0.46, "pace": 0.62, "busy": 1, "carry": Vector3(0.10, -0.66, 0.50), "hang": "cane",
		"flap": [HIPS, Vector3(-0.10, 0.42, -0.125), 0.16], "sit": 1, "wide": 0.22},
	{"name": "ネギの買い物袋の主婦", "hip": 0.350, "fx": 0.085, "waist": 0.49, "sh": Vector2(0.150, 0.725), "neck": 0.780, "arm": Vector2(0.16, 0.175),
		"head": Vector3(0.148, 0.150, 0.146), "hunch": 0.04, "pace": 0.98, "busy": 0, "carry": Vector3(0.24, -0.93, 0.06), "hang": "hand",
		"flap": [HIPS, Vector3(0, 0.50, -0.15), 0.16], "sit": 0, "wide": 0.27},
]
const CANE := 0.47                   # 杖の長さ
const HOP_CROUCH := 0.17             # hop：縮む秒
const HOP_AIR := 0.27                # hop：宙にいる秒
const HOP_END := 0.95
const SLUMP_UP := 0.25               # slump：背伸びの秒（このあと、がくっと落ちる）
const SLUMP_END := 0.72
const POINT_TIME := 1.5
const SHADE_Y := 0.022               # 足もとの影の高さ：会社の庭の舗装は、当たりの床より少し高く描かれていて、低いと埋もれる
const NEAR := 0.13                   # これより近ければ、着いている（m）

static var _meshes: Dictionary = {}  # 種類と色 → ArrayMesh
static var _skins: Dictionary = {}   # 種類 → Skin
static var _felt: StandardMaterial3D
static var _shade_mesh: ArrayMesh
static var _shade_mat: StandardMaterial3D

# ---- 呼ぶ側が決める物 ----
var goal := Vector3.INF              # ここへ歩いて行く（ワールド座標。決めなければ、今いる所に立つ）
var watch := Vector3.INF             # 着いたら、ここへ体と顔を向ける（ワールド座標）
var lean := 0.0                      # 前のめり 0〜1
var doubt := 0.0                     # 首かしげ 0〜1
var seated := false                  # 腰を下ろす
var pace := 1.0                      # 歩く速さ（m/秒）。setup が種類ごとに決める。急がせたい時は、setup のあとに書きかえる

# ---- 体 ----
var _k := 0
var _d: Dictionary = {}
var _sk: Skeleton3D
var _shade: MeshInstance3D
var _rng := RandomNumberGenerator.new()
var _fresh := true
var _at := Vector3.ZERO              # 前のコマで、自分が居た所
var _yaw := 0.0
var _yaw_v := 0.0
var _leg := 0.3                      # くるぶしから股まで
var _arm := 0.3

# ---- 人ごとのちがい（_dice で決める）----
var _size := 1.0
var _quick := 1.0                    # 動きの速さ
var _lag := 0.1                      # 反応の遅れ（秒）
var _side := 1.0                     # 首をかしげる側
var _tip := 0.5                      # 前のめりの時、つま先で立つ割合
var _knee_hands := false             # 前のめりの時、太ももに手をつく
var _chin := false                   # 首かしげの時、あごに手（false は腕組み）
var _breath := 3.0
var _phase := 0.0

# ---- 目標を追う値（x＝今、y＝勢い）----
var _lean_b := Vector2.ZERO          # 体
var _lean_h := Vector2.ZERO          # 頭（体より少し遅れる）
var _doubt_b := Vector2.ZERO
var _doubt_h := Vector2.ZERO
var _sit := Vector2.ZERO
var _droop := Vector2.ZERO           # がっくり
var _squash := Vector2.ZERO          # つぶれ（-）・伸び（+）
var _nod := Vector2.ZERO             # 頭の上下の向き
var _turn := Vector2.ZERO            # 頭の左右の向き
var _tilt := Vector2.ZERO            # 頭の横倒し
var _spine := Vector2.ZERO           # 背中の前後
var _sway := Vector2.ZERO            # 体重をかける側
var _peek := Vector2.ZERO            # 前の人をよけて、横へのぞく
var _push := Vector2.ZERO            # 歩き出し・止まる時の、体の前後の倒れ
var _look := Vector2.ZERO            # よそ見
var _p3: Array[Vector3] = []         # 手（左・右）・持ち物の先・揺れ物の先
var _v3: Array[Vector3] = []
var _now := 0.0
var _seen_lean := 0.0                # 反応し終わった目標
var _seen_doubt := 0.0
var _wait_lean := -1.0
var _wait_doubt := -1.0
var _sway_to := 0.0
var _sway_in := 1.0
var _peek_to := 0.0
var _peek_in := 0.5
var _look_to := 0.0
var _look_in := 2.0
var _sit_on := false                 # いま、座ろうとしている（座っている）

# ---- 一回だけの動きの時計（負＝動いていない）----
var _hop_t := -1.0
var _hop_wait := 0.0
var _hop_high := 0.12
var _hop_landed := true
var _slump_t := -1.0
var _slump_wait := 0.0
var _sulk := 0.0                     # がっくりのあと、立ち直るまでの秒
var _point_t := -1.0
var _point_to := Vector3.ZERO
var _point_arm := 0
var _leaving := false
var _leave_to := Vector3.ZERO
var _gone_sent := false

# ---- 歩き ----
class Foot:
	var side := 1.0
	var st := 0                      # 0 地面・1 振っている・2 そろえる一歩
	var at := Vector3.ZERO           # 地面に着いている所（ワールド）
	var from := Vector3.ZERO
	var cur := Vector3.ZERO
	var t := 0.0
	var w := 0.0
	var span := 0.5
	var tsw := 0.3
	var up := 0.0
	var up0 := 0.0
	var dur := 0.2
	var t_st := 0.0
	var vl := 0.0
	var pitch := 0.0

var _feet: Array[Foot] = []
var _moving := false
var _prep := 0.0                     # 歩き出す前に待っている・沈んでいる秒
var _prep_wait := 0.0
var _speed := 0.0                    # 出したい速さ
var _v := 0.0                        # 実際に進んだ速さ（ならした値）
var _dir := Vector3(0, 0, 1)
var _jolt := Vector3.ZERO            # 速さの変わり方（持ち物が遅れて振れる）
var _phi := 0.0                      # 2 歩で 1 周。左足は 0、右足は 0.5 で着く
var _run := 0.0
var _hip := 0.3
var _stride := 0.0                   # 歩いている度合い 0〜1
var _cane_at := Vector3.ZERO         # 杖の先（ワールド）
var _cane_from := Vector3.ZERO
var _cane_t := 1.0


# ===================================================================== 呼ぶ側が使う物

# 全部の種類の形を、先に作っておく（はじめて出す時に、画面が一瞬止まらないように）
static func warm() -> void:
	for i in KINDS * 2:
		_mesh_of(i % KINDS, floori(float(i) / KINDS))


func setup(kind: int) -> void:
	for c in [_sk, _shade]:
		if c != null:
			remove_child(c)
			c.queue_free()
	_k = posmod(kind, KINDS)
	_d = BODY[_k]
	_sk = Skeleton3D.new()
	_sk.name = "Body"
	for i in BONES:
		_sk.add_bone("b%d" % i)
		_sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, _rest(_d, i)))
	_sk.reset_bone_poses()
	add_child(_sk)
	var mi := MeshInstance3D.new()
	mi.name = "Doll"
	mi.mesh = _mesh_of(_k, posmod(floori(float(kind) / KINDS), 2))
	mi.skin = _skins[_k]
	mi.material_override = _felt
	mi.layers = CREW_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sk.add_child(mi)
	mi.skeleton = NodePath("..")
	_shade = MeshInstance3D.new()
	_shade.name = "Shade"
	_shade.mesh = _shade_disc()
	_shade.material_override = _shade_mat
	_shade.layers = CREW_LAYER
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shade)
	_leg = float(_d.hip) - ANKLE
	_arm = _d.arm.x + _d.arm.y
	_feet = [Foot.new(), Foot.new()]
	_feet[1].side = -1.0
	_p3 = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
	_v3 = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	_fresh = true
	_dice(hash([kind, get_instance_id()]))


func arrived() -> bool:
	return not _moving and _to_goal() < NEAR


# 「おおっ」
func hop() -> void:
	if _hop_t >= 0.0 and _hop_t < HOP_CROUCH + HOP_AIR:
		return
	_hop_t = 0.0
	_hop_wait = _rng.randf_range(0.0, 0.16)
	_hop_high = _rng.randf_range(0.10, 0.15) * (1.25 if _k == 2 else (0.6 if _k == 0 or _k == 6 else 1.0))
	_hop_landed = false


# 1.5 秒ほど、その場所を指さす
func point_at(at: Vector3) -> void:
	_point_to = at
	_point_t = 0.0
	var busy: int = _d.busy
	if busy >= 0:
		_point_arm = 1 - busy
	else:
		var here := global_position if is_inside_tree() else position
		_point_arm = 0 if (Basis(Vector3.UP, -_yaw) * (at - here)).x > 0.0 else 1


# 「なーんだ」
func slump() -> void:
	_slump_t = 0.0
	_slump_wait = _rng.randf_range(0.0, 0.10)


# 帰る。slump の途中なら、終わってから。座っていたら、立ってから
func leave(to: Vector3) -> void:
	_leaving = true
	_leave_to = to
	_gone_sent = false


# ===================================================================== 毎コマ

func _process(delta: float) -> void:
	if _sk == null or not is_inside_tree() or delta <= 0.0:
		return
	var dt := minf(delta, 0.05)
	_now += dt
	if _fresh or global_position.distance_to(_at) > 0.6:
		_drop_here()
	_think(dt)
	_travel(dt)
	_step(dt)
	_pose(dt)
	_at = global_position


# goal までの、床の上の遠さ（goal を決めていなければ 0）
func _to_goal() -> float:
	if not goal.is_finite():
		return 0.0
	var here := global_position if is_inside_tree() else position
	return Vector2(goal.x - here.x, goal.z - here.z).length()


# 人ごとのちがい。同じ種類が並んでも、そろって動かない
func _dice(from: int) -> void:
	_rng.seed = from
	_size = _rng.randf_range(0.965, 1.035)
	_quick = _rng.randf_range(0.86, 1.16)
	_lag = _rng.randf_range(0.02, 0.30)
	_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_tip = _rng.randf_range(0.35, 1.0)
	_knee_hands = _rng.randf() < 0.45
	_chin = _rng.randf() < 0.45 or int(_d.busy) >= 0
	_breath = _rng.randf_range(2.6, 4.0)
	_phase = _rng.randf_range(0.0, 20.0)
	pace = float(_d.pace) * _rng.randf_range(0.92, 1.1)
	_sway_to = _side * _rng.randf_range(0.3, 1.0)
	_sway_in = _rng.randf_range(0.6, 4.0)
	_look_in = _rng.randf_range(1.0, 6.0)
	_peek_to = _rng.randf_range(-1.0, 1.0)


# はじめて出た時・遠くへ移された時：足を、今いる所にそろえる
func _drop_here() -> void:
	_fresh = false
	_at = global_position
	_yaw = atan2(global_basis.z.x, global_basis.z.z)
	_yaw_v = 0.0
	_v = 0.0
	_speed = 0.0
	_moving = false
	_prep = 0.0
	_prep_wait = _rng.randf_range(0.0, 0.25)
	_hip = _d.hip
	for f in _feet:
		f.st = 0
		f.up = 0.0
		f.pitch = 0.0
		f.at = _rest_foot(f)
		f.cur = f.at
	_cane_at = _cane_spot()
	_cane_t = 1.0
	for i in 4:
		_p3[i] = Vector3.INF
		_v3[i] = Vector3.ZERO


# 目標への反応と、ひまな時のしぐさ。目標が跳ねた時だけ、少し遅れてから、逆へ一度引いて動き出す（予備動作）
func _think(dt: float) -> void:
	var want_lean := clampf(lean, 0.0, 1.0)
	if absf(want_lean - _seen_lean) < 0.12:
		_seen_lean = want_lean
		_wait_lean = -1.0
	elif _wait_lean < 0.0:
		_wait_lean = _lag * _rng.randf_range(0.6, 1.3)
	else:
		_wait_lean -= dt
		if _wait_lean < 0.0:
			var jump := want_lean - _seen_lean
			_seen_lean = want_lean
			_lean_h.y -= 5.5 * jump          # 首を引く
			_lean_b.y -= 3.2 * jump
	var want_doubt := clampf(maxf(doubt, 0.9 if _point_t >= 0.0 else 0.0), 0.0, 1.0)
	if absf(want_doubt - _seen_doubt) < 0.12:
		_seen_doubt = want_doubt
		_wait_doubt = -1.0
	elif _wait_doubt < 0.0:
		_wait_doubt = _lag * _rng.randf_range(0.4, 1.1)
	else:
		_wait_doubt -= dt
		if _wait_doubt < 0.0:
			_doubt_h.y -= 4.5 * (want_doubt - _seen_doubt)
			_seen_doubt = want_doubt
	# 座る：歩いている途中なら、着いてから。立つ所が変わったら、一度立って歩く
	var sit_now := seated and not _leaving and not _moving and _to_goal() < NEAR
	if sit_now != _sit_on:
		_sit_on = sit_now
		_sit.y += -1.6 if sit_now else 1.2     # 座る前に伸び上がる・立つ前に沈む
	# 体重をかける足をかえる（間はまちまち）
	_sway_in -= dt
	if _sway_in < 0.0:
		_sway_in = _rng.randf_range(1.8, 6.5)
		_sway_to = -signf(_sway_to) * _rng.randf_range(0.25, 1.0)
	# 前のめりの間は、前の人をよけて、のぞく所をかえる
	_peek_in -= dt
	if _peek_in < 0.0:
		_peek_in = _rng.randf_range(0.7, 2.4)
		_peek_to = _rng.randf_range(-1.0, 1.0)
	_look_in -= dt
	if _look_in < 0.0:
		if _look_to != 0.0 or _seen_lean > 0.4:
			_look_to = 0.0
			_look_in = _rng.randf_range(2.5, 8.0)
		else:
			_look_to = _rng.randf_range(0.3, 0.6) * (1.0 if _rng.randf() < 0.5 else -1.0)
			_look_in = _rng.randf_range(0.5, 1.1)
	if _hop_t >= 0.0:
		if _hop_wait > 0.0:
			_hop_wait -= dt
		else:
			_hop_t += dt
			if not _hop_landed and _hop_t >= HOP_CROUCH + HOP_AIR:
				_hop_landed = true
				_squash.y -= 3.4                 # 着地でつぶれる
				_nod.y += 5.0                    # 頭は遅れて下がる
			if _hop_t > HOP_END:
				_hop_t = -1.0
	if _slump_t >= 0.0:
		if _slump_wait > 0.0:
			_slump_wait -= dt
		else:
			var before := _slump_t
			_slump_t += dt
			if before < SLUMP_UP and _slump_t >= SLUMP_UP:
				_squash.y -= 2.6
				_sulk = 2.2
			if _slump_t > SLUMP_END:
				_slump_t = -1.0
	elif _sulk > 0.0 and not _leaving:
		_sulk -= dt
	if _point_t >= 0.0:
		_point_t += dt
		if _point_t > POINT_TIME:
			_point_t = -1.0


# 場所と向き
func _travel(dt: float) -> void:
	if _leaving and _slump_t < 0.0 and _sit.x < 0.12:
		goal = _leave_to
	var here := global_position
	var to := goal - here if goal.is_finite() else Vector3.ZERO
	var rise := to.y
	to.y = 0.0
	var d := to.length()
	var may := _sit.x < 0.12 and not _sit_on and _slump_t < 0.0
	var far := d > 0.55 or (_leaving and d > NEAR)
	if _moving and (not may or d < 0.012):
		_moving = false
		_prep = 0.0
		_prep_wait = _rng.randf_range(0.0, 0.3)
		_speed = 0.0
	elif not _moving and may and d > NEAR:
		_prep += dt
		if _prep > _prep_wait + 0.17:
			_moving = true
			_prep = 0.0
			_push.y += 1.2                       # 沈んでから、前へ倒れて歩き出す
	elif not _moving:
		_prep = 0.0
	# 向き：歩いている間は進む方へ、着いたら画面へ
	var face := _yaw
	if far and (_moving or _prep > _prep_wait):
		face = atan2(to.x, to.z)
	elif not _leaving and watch.is_finite():
		var w := watch - here
		if Vector2(w.x, w.z).length() > 0.05:
			face = atan2(w.x, w.z)
	var off := wrapf(face - _yaw, -PI, PI)
	var turn := _spring(Vector2(0.0, _yaw_v), off, 1.25 * _quick, 0.82, dt)
	_yaw += turn.x
	_yaw_v = clampf(turn.y, -7.0, 7.0)
	if _moving:
		var top := pace
		if _leaving and _droop.x > 0.25:
			top *= 0.75                              # とぼとぼ
		else:                                        # 遠い間は小走り、近づいたら歩く
			top = lerpf(pace, maxf(pace * 1.3, 1.25), smoothstep(1.5, 4.5, d))
		var want := minf(top, sqrt(2.0 * 2.2 * d) + 0.05)
		if far:
			want *= clampf(cos(off) * 1.3, 0.12, 1.0)      # 向き直ってから進む
		_speed = move_toward(_speed, want, (3.2 if want > _speed else 6.0) * dt)
		var go := minf(_speed * dt, d)
		here += to / maxf(d, 0.0001) * go
		here.y += rise * clampf(go / maxf(d, 0.0001), 0.0, 1.0)
	elif goal.is_finite() and d < NEAR:
		here.y = move_toward(here.y, goal.y, dt)
	global_transform = Transform3D(Basis(Vector3.UP, _yaw), here)
	if _leaving and not _gone_sent and may and goal == _leave_to and d < NEAR:
		_gone_sent = true
		gone.emit()


# ===================================================================== 足（着いている足は動かさない。拍子は進んだ距離で進める）

func _rest_foot(f: Foot) -> Vector3:
	return global_position + Basis(Vector3.UP, _yaw) * Vector3(float(_d.fx) * _size * f.side, 0.0, 0.012 * f.side)


func _step(dt: float) -> void:
	var p := global_position
	var mv := p - _at
	mv.y = 0.0
	var v0 := _v
	var dir0 := _dir
	_v = lerpf(_v, mv.length() / dt, 1.0 - exp(-14.0 * dt))
	if mv.length() > 0.0004:
		var nd := mv.normalized()
		_dir = nd if _dir.dot(nd) < -0.2 else (_dir + (nd - _dir) * (1.0 - exp(-12.0 * dt))).normalized()
	_jolt = ((_dir * _v - dir0 * v0) / dt).limit_length(9.0)
	var leg := _leg * _size
	var vn := _v / sqrt(9.8 * leg)
	_run = smoothstep(0.66, 0.92, vn)
	var step_len := leg * (0.45 + 0.95 * vn)
	var hc := minf(0.56 * leg, 0.6 * step_len)          # 着いている間に、足が腰の下を動く長さの半分
	var duty := clampf(hc / step_len, 0.2, 0.62)
	var going := _v > 0.12
	var dphi := mv.length() / (2.0 * step_len) if going else 0.0
	_phi += dphi
	_stride = lerpf(_stride, clampf(vn / 0.5, 0.0, 1.0) if going else 0.0, 1.0 - exp(-9.0 * dt))
	var acc := (_v - v0) / dt
	var cycle := 2.0 * step_len / maxf(_v, 0.2)
	var left := Basis(Vector3.UP, _yaw) * Vector3(1, 0, 0)
	var lift := leg * lerpf(0.19, 0.34, _run)
	var h0 := ANKLE * _size + leg * 0.985
	var reach := leg * 0.985
	var hip_to := h0
	var down_any := false
	for i in 2:
		var f := _feet[i]
		var o := _feet[1 - i]
		var side := left * (float(_d.fx) * _size * lerpf(0.9, 0.62, _run) * f.side)
		var pitch := 0.0
		var up := 0.0
		if not going and f.st == 1:                       # 振っている途中で止まった：すぐ下ろす
			f.st = 2
			f.t = 0.0
			f.dur = 0.13
			f.from = f.cur
			f.up0 = f.up
		var u := fposmod(_phi + (0.0 if i == 0 else 0.5), 1.0)
		if f.st == 2:
			f.t += dt
			var k := clampf(f.t / f.dur, 0.0, 1.0)
			var e := k * k * (3.0 - 2.0 * k)
			var there := _rest_foot(f)
			f.cur = f.from.lerp(there, e)
			up = f.up0 * (1.0 - e) + leg * 0.13 * sin(PI * k)
			pitch = 0.35 * sin(PI * k) * (1.0 - k)
			if k >= 1.0:
				f.st = 0
				f.at = there
				f.up0 = 0.0
				f.t_st = 0.0
		elif going:
			var gap := Vector2(f.at.x - p.x - side.x, f.at.z - p.z - side.z).length()
			if f.st == 0:
				f.t_st += dt
				var due := u >= duty and f.t_st >= 0.06
				if (due and (o.st == 0 or _run > 0.2)) or gap > 0.86 * reach:
					f.st = 1
					f.from = f.at
					f.w = 0.0
					f.vl = _v
					f.up0 = f.up
					f.span = clampf(1.0 - u, 0.15, 0.8) if u >= duty else 0.3
					f.tsw = f.span * cycle
			else:
				var rw := maxf(dphi / f.span, dt / f.tsw)
				if _v < 0.6 * f.vl:
					rw = maxf(rw, dt / 0.15)
				f.w = minf(1.0, f.w + rw)
				if f.w >= 1.0:
					f.st = 0
					f.t_st = 0.0
					f.up0 = 0.0
					_phi += (1.0 - u) if u > 0.5 else -u           # 拍子を、実際に着いた時に合わせ直す
					f.at = f.cur
			if f.st == 1:
				var land := p + _dir * (_v * (1.0 - f.w) * f.tsw + hc) + side
				var lat := (land - p).dot(left) * f.side           # 左右の足が入れちがわないように
				if lat < 0.035:
					land += left * (f.side * (0.035 - lat))
				var e2 := f.w * f.w * (3.0 - 2.0 * f.w)
				f.cur = f.from.lerp(land, e2)
				up = maxf(lift * sin(PI * pow(f.w, 0.72)), f.up0 * (1.0 - f.w))
				pitch = lerpf(0.75, -0.30, smoothstep(0.0, 0.85, f.w))
			else:
				f.cur = f.at
				var k2 := clampf(f.t_st / maxf(duty * cycle, 0.05), 0.0, 1.0)
				var heel := smoothstep(0.55, 1.0, k2) * (0.0 if acc < -4.0 else 1.0)
				pitch = lerpf(-0.30 * (1.0 - _run), 0.0, clampf(k2 * 5.0, 0.0, 1.0)) + 0.6 * heel
				up = 0.085 * _size * sin(maxf(pitch, 0.0)) * heel + 0.045 * _size * sin(maxf(-pitch, 0.0))
		else:
			f.cur = f.at
			var rest := _rest_foot(f)
			var off := Vector2(f.at.x - rest.x, f.at.z - rest.z).length()
			var o_busy := o.st == 2 and o.t < 0.65 * o.dur
			if off > 0.045 and not o_busy and _hop_t < 0.0 and not _sit_on and (off > 0.1 or absf(_yaw_v) < 0.4):
				f.st = 2
				f.t = 0.0
				f.from = f.at
				f.up0 = 0.0
				f.dur = (0.17 if off > 0.12 else 0.24) / _quick
		if f.st == 0:
			down_any = true
			var q := p + side
			var dxz := Vector2(f.at.x - q.x, f.at.z - q.z).length()
			hip_to = minf(hip_to, ANKLE * _size + sqrt(maxf(0.0, reach * reach - dxz * dxz)))
		f.cur.y = p.y
		f.up = up
		f.pitch = pitch
	if going and _run > 0.0:                              # 走り：着いて沈み、宙で一番高く
		var touch := ANKLE * _size + sqrt(maxf(0.0, reach * reach - hc * hc))
		var sp := fposmod(_phi * 2.0, 1.0)
		var d2 := minf(2.0 * duty, 0.98)
		var run_h := touch - 0.10 * leg * sin(PI * sp / d2) if sp < d2 else touch + 0.12 * leg * sin(PI * (sp - d2) / (1.0 - d2))
		hip_to = lerpf(hip_to if down_any else touch, minf(run_h, hip_to) if down_any else run_h, _run)
	_hip = lerpf(_hip, clampf(hip_to, h0 - 0.35 * leg, h0 + 0.12 * leg) / _size, 1.0 - exp(-34.0 * dt))
	_push = _spring(_push, clampf(acc * 0.075, -0.30, 0.26), 1.9, 0.42, dt)
	if _d.hang == "cane":
		_step_cane(dt)


# 杖：先を地面についたまま歩き、離れたら、つき直す
func _cane_spot() -> Vector3:
	return global_position + Basis(Vector3.UP, _yaw) * (Vector3(-0.17, 0.0, lerpf(0.19, 0.30, clampf(_sit.x, 0.0, 1.0))) * _size) + _dir * (_v * 0.16)


func _step_cane(dt: float) -> void:
	var there := _cane_spot()
	if _cane_t >= 1.0:
		if Vector2(there.x - _cane_at.x, there.z - _cane_at.z).length() > (0.17 if _moving else 0.06):
			_cane_t = 0.0
			_cane_from = _cane_at
	else:
		_cane_t = minf(1.0, _cane_t + dt / 0.24)
		var e := _cane_t * _cane_t * (3.0 - 2.0 * _cane_t)
		_cane_at = _cane_from.lerp(there, e)
	_cane_at.y = global_position.y


# ===================================================================== 姿勢

func _pose(dt: float) -> void:
	var q := _quick
	var live := 1.0 - clampf(_droop.x, 0.0, 1.0)
	var still := 1.0 - _stride
	# --- 目標を追う。体・頭・首の横倒しは、かたさをずらして、少しずつ遅れて付いてくる
	_lean_b = _spring(_lean_b, _seen_lean * live * (0.25 + 0.75 * still), 1.55 * q, 0.62, dt)
	_lean_h = _spring(_lean_h, _seen_lean * live, 1.25 * q, 0.50, dt)
	_doubt_b = _spring(_doubt_b, _seen_doubt * live, 1.7 * q, 0.70, dt)
	_doubt_h = _spring(_doubt_h, _seen_doubt * live, 1.45 * q, 0.42, dt)
	var sat := _sit.x
	_sit = _spring(_sit, 1.0 if _sit_on else 0.0, 1.15 * q, 0.80, dt)
	if sat < 0.93 and _sit.x >= 0.93 and _sit.y > 0.2:
		_squash.y -= 1.7                                 # どすん
	var fallen := _slump_t >= SLUMP_UP or (_slump_t < 0.0 and _sulk > 0.0)
	_droop = _spring(_droop, (0.62 if _leaving and _slump_t < 0.0 else 1.0) if fallen else 0.0, 3.1 if fallen else 0.9, 0.42 if fallen else 0.9, dt)
	_sway = _spring(_sway, _sway_to, 0.55 * q, 0.75, dt)
	_peek = _spring(_peek, _peek_to, 0.85 * q, 0.7, dt)
	_look = _spring(_look, _look_to, 1.6 * q, 0.75, dt)
	var ln := _lean_b.x
	var lh := _lean_h.x
	var db := _doubt_b.x
	var dh := _doubt_h.x
	var ln01 := clampf(ln, 0.0, 1.0)
	var s := clampf(_sit.x, -0.25, 1.08)
	var s01 := clampf(s, 0.0, 1.0)
	var dr := _droop.x
	# 座って見ている間：左右にゆっくり揺れる。頭は、体より少し遅れる（人ごとに拍がちがう）
	var rock_t := TAU * (_now + _phase) / (_breath * 1.15)
	var rock := sin(rock_t) * s01 * (1.0 - clampf(db, 0.0, 1.0))
	var rock_late := sin(rock_t - 0.8) * s01 * (1.0 - clampf(db, 0.0, 1.0))
	# --- 息：吸うのは速く、吐くのはゆっくり
	var b := fposmod((_now + _phase) / _breath, 1.0)
	var air := 0.5 - 0.5 * cos(PI * b / 0.4) if b < 0.4 else 0.5 + 0.5 * cos(PI * (b - 0.4) / 0.6)
	# --- おおっ：縮む → 跳ねる → つぶれる
	var crouch := 0.0
	var high := 0.0
	var hands_up := 0.0
	var toes := 0.0
	var stretch := 0.0
	if _hop_t >= 0.0 and _hop_wait <= 0.0:
		var air_t := (_hop_t - HOP_CROUCH) / HOP_AIR
		if air_t < 0.0:
			crouch = sin(PI * 0.5 * smoothstep(0.0, 1.0, _hop_t / HOP_CROUCH))
			stretch = -0.11 * crouch
		elif air_t < 1.0:
			high = 4.0 * air_t * (1.0 - air_t) * _hop_high
			hands_up = smoothstep(0.0, 0.35, air_t)
			toes = 1.0 - air_t
			stretch = 0.12 * (1.0 - 2.0 * air_t) if air_t < 0.5 else 0.05 * (2.0 * air_t - 1.0)
		else:
			var after := (_hop_t - HOP_CROUCH - HOP_AIR) / (HOP_END - HOP_CROUCH - HOP_AIR)
			crouch = 0.75 * (1.0 - smoothstep(0.0, 0.55, after))
			hands_up = 1.0 - smoothstep(0.15, 0.9, after)
		if _stride > 0.4:
			high = 0.0
	# --- なーんだ：背伸び → がくっ
	var reach_up := 0.0
	if _slump_t >= 0.0 and _slump_t < SLUMP_UP and _slump_wait <= 0.0:
		reach_up = smoothstep(0.0, 0.75, _slump_t / SLUMP_UP)
		stretch += 0.075 * reach_up
	var dip := smoothstep(0.0, 1.0, (_prep - _prep_wait) / 0.17) if _prep > _prep_wait else 0.0
	_squash = _spring(_squash, 0.0, 3.0, 0.34, dt)
	var sq := clampf(_squash.x + stretch, -0.24, 0.20)
	var scl := Vector3(1.0 - 0.55 * sq, 1.0 + sq, 1.0 - 0.55 * sq) * _size
	_sk.scale = scl

	# --- 腰
	var ph := TAU * _phi + PI * 0.5                       # sin(ph)＝1 で、左足がいちばん前
	var gait := _stride
	var tip := _tip * ln01 * still * (1.0 - s01) * (0.4 if _k == 6 else 1.0)
	var hip: float = _d.hip
	var hy := _hip + 0.05 * tip + 0.03 * reach_up * (1.0 - s01) + 0.004 * air
	hy -= _leg * (0.26 * crouch + 0.13 * dip + 0.07 * clampf(ln, 0.0, 1.2) + 0.26 * dr)
	hy = lerpf(hy, 0.115 if _k != 3 else 0.15, s) + high * (1.0 if s01 < 0.5 else 0.45) / scl.y
	var back := 0.75 * _leg                                # 座る時は、足を残して、おしりを後ろへ下ろす
	var sway := (_sway.x * 0.022 - _side * 0.026 * db) * still * (1.0 - s01)
	var hips := Transform3D(Basis.IDENTITY, Vector3(sway + 0.020 * sin(ph) * gait * (1.0 - _run), hy, -(0.085 * ln + 0.02 * dr) * (1.0 - s01) - back * s01))
	hips.basis = Basis.from_euler(Vector3(
		0.32 * ln * (1.0 - 0.6 * s01) + 0.06 * dr - 0.12 * s01 + 0.10 * crouch + 0.4 * _push.x,
		-0.20 * sin(ph) * gait,
		_sway.x * 0.045 * still * (1.0 - s01) + 0.06 * sin(ph) * gait * (1.0 - _run) + 0.045 * rock))
	# --- 背中
	var peek := _peek.x * ln * (0.7 + 0.3 * still)
	var pt := 0.0
	var pt_yaw := 0.0
	var pt_dir := Vector3.FORWARD
	if _point_t >= 0.0:
		var rest_t := 1.0 - smoothstep(POINT_TIME - 0.28, POINT_TIME, _point_t)
		pt = smoothstep(0.0, 0.10, _point_t) * rest_t
		pt_dir = Basis(Vector3.UP, -_yaw) * (_point_to - global_position) / _size
		pt_yaw = clampf(atan2(pt_dir.x, pt_dir.z), -0.9, 0.9) * 0.45 * smoothstep(0.08, 0.28, _point_t) * rest_t
	var bend: float = _d.hunch * (1.0 - 0.35 * ln) + 0.66 * ln - 0.13 * db + 0.60 * dr - 0.27 * reach_up + 0.05 * _stride + 0.12 * _run + _push.x + 0.10 * crouch + 0.10 * s01 - 0.022 * air - 0.10 * dip
	_spine = _spring(_spine, bend, 3.4, 0.62, dt)
	var chest := hips * Transform3D(Basis.from_euler(Vector3(
		_spine.x,
		0.24 * sin(ph) * gait + pt_yaw + 0.10 * db * _side,
		-_sway.x * 0.05 * still + 0.13 * peek + 0.11 * _side * db + 0.055 * rock)), Vector3(0, float(_d.waist) - hip, 0))
	# --- 頭：前のめりでも、顔は画面のほうを向いたまま。曲がり角では、頭が先に向く
	var head := Transform3D(Basis.IDENTITY, chest * Vector3(0, float(_d.neck) - float(_d.waist), 0.075 * lh + 0.03 * dr))
	var look_pitch := 0.0
	var look_yaw := 0.0
	if watch.is_finite() and not _leaving and _to_goal() < 1.2:
		var w := Basis(Vector3.UP, -_yaw) * (watch - global_position)
		look_pitch = -clampf(atan2(w.y - head.origin.y * _size - 0.12, Vector2(w.x, w.z).length()), -0.5, 0.6)
		look_yaw = clampf(atan2(w.x, w.z), -1.0, 1.0)
	elif _moving or _prep > 0.0:
		var ahead := goal - global_position
		look_yaw = clampf(wrapf(atan2(ahead.x, ahead.z) - _yaw, -PI, PI), -0.8, 0.8)
	_nod = _spring(_nod, look_pitch * live + 0.10 * lh - 0.10 * db + 1.18 * dr - 0.46 * reach_up + 0.10 * crouch - 0.16 * hands_up + 0.05 * sin(2.0 * ph - 1.2) * gait, 2.7 * q, 0.48, dt)
	_turn = _spring(_turn, look_yaw * live * 0.9 + _look.x * still * live + pt_yaw * 0.7 - 0.10 * dh * _side, 2.0 * q, 0.70, dt)
	_tilt = _spring(_tilt, -_side * 0.60 * dh + 0.20 * peek + 0.05 * _sway.x * still + 0.05 * sin(ph - 0.9) * gait + 0.12 * dr * _side + 0.07 * rock_late, 2.2 * q, 0.55, dt)
	head.basis = Basis(Vector3.UP, _turn.x) * Basis(Vector3.RIGHT, _nod.x) * Basis(Vector3(0, 0, 1), _tilt.x)
	_sk.set_bone_pose(HIPS, hips)
	_sk.set_bone_pose(CHEST, chest)
	_sk.set_bone_pose(HEAD, head)
	# 顔：口の両端は、首かしげとがっくりの時だけ下がる。まぶたは、のぞき込むと上がり、疑うと下がる
	var glum := clampf(maxf(dr, dh * 0.8), 0.0, 1.0)
	var wide_eyed := clampf(maxf(hands_up, lh * 0.6), 0.0, 1.0)
	_sk.set_bone_pose(MOUTH, Transform3D(head.basis, head * Vector3(0, -0.026 * glum + 0.006 * wide_eyed, 0)))
	_sk.set_bone_pose(LIDS, Transform3D(head.basis, head * Vector3(0, 0.011 * wide_eyed - 0.007 * glum, 0)))

	# --- 足
	var inv := Basis(Vector3.UP, -_yaw)
	var cross: bool = int(_d.sit) == 1
	var fx: float = _d.fx
	var down := smoothstep(0.35, 1.0, s01)
	for i in 2:
		var f := _feet[i]
		var sd := f.side
		var foot := inv * (f.cur - global_position) / scl
		var pitch := f.pitch
		var lift := f.up / scl.y
		if down > 0.0:                                   # 座る：体育座り（足は前）か、あぐら（足は内へ組む）
			var there := Vector3(0.062 * sd, 0.0, 0.70 * _leg - back)
			if cross:
				there = Vector3(-0.050 * sd, 0.0, (0.52 if i == 0 else 0.78) * _leg - back)
			foot = foot.lerp(there, down)
			lift += 0.03 * sin(PI * down) + (0.012 if cross else 0.0) * s01
		if high > 0.0 and s01 < 0.5:
			lift += high * 0.92 / scl.y
			pitch += 0.75 * toes
		if f.st == 0 and _stride < 0.3:                  # つま先立ち
			var heel := 0.62 * tip + 0.45 * reach_up * (1.0 - s01)
			pitch += heel
			lift += 0.075 * sin(heel)
		var pole := Vector3(0.12 * sd, 0, 1).lerp(Vector3(1.0 * sd, 0.42, 0.35) if cross else Vector3(0.10 * sd, 1.0, 0.4), s01)
		var up_bone := THIGH_L if i == 0 else THIGH_R
		var end := _limb(up_bone, hips * Vector3(fx * sd, 0, 0), Vector3(foot.x, ANKLE + lift, foot.z), _leg * 0.5, _leg * 0.5, pole)
		_sk.set_bone_pose(up_bone + 2, Transform3D(Basis(Vector3.UP, sd * lerpf(0.13, 0.75 if cross else 0.10, s01)) * Basis(Vector3.RIGHT, pitch), end))

	# --- 腕：手の行き先を決めて、少し遅れて追わせる
	var busy: int = _d.busy
	var hang: String = _d.hang
	var sh_up: float = float(_d.sh.y) - float(_d.waist)
	var shrug := 0.030 * reach_up + 0.012 * db - 0.036 * dr + 0.004 * air + 0.012 * hands_up
	for i in 2:
		var sd := 1.0 - 2.0 * i
		var held := busy == i
		var sh := chest * Vector3((float(_d.sh.x) - 0.024 * dr) * sd, sh_up + shrug, 0.028 * dr + 0.012 * ln)
		var swing := -sin(ph) * sd * gait                  # 腕は、足と逆に振る
		var off: Vector3 = _d.carry if held else Vector3(0.17, -0.94, 0.05)
		off.z += swing * (0.34 + 0.16 * _run) * (0.30 if held else 1.0)
		if not held:
			off = off.lerp(Vector3(0.20, -0.52, 0.34 + 0.42 * swing), _run)
			off.y += absf(swing) * 0.05
			off = off.lerp(Vector3(0.26, -0.84, -0.34), ln01 * (0.0 if _knee_hands else 0.9))
		elif s01 < 0.5 and hang != "chest":
			off += Vector3(0.10, 0.05, -0.12) * ln01
		var hand := sh + chest.basis * (Vector3(off.x * sd, off.y, off.z) * _arm)
		if held and hang != "chest":                      # 提げた物は、体が傾いても下へ
			hand = hand.lerp(sh + Vector3(off.x * sd, off.y, off.z) * _arm, 0.65)
		var pole := chest.basis * (Vector3(0.95 * sd, -0.35, -0.25) if held and hang == "crook" else Vector3(0.55 * sd, -0.15, -0.8))
		if not held:
			if _knee_hands and s01 < 0.5:                 # 太ももに手をつく
				hand = hand.lerp(hips * Vector3((fx + 0.015) * sd, -0.16 * _leg, 0.11), clampf(ln * 1.1, 0.0, 1.0) * still)
				pole = pole.lerp(Vector3(1.0 * sd, 0.1, -0.5), ln01)
			# 座る：ひざを抱える・ひざに手を置く
			hand = hand.lerp(hips.origin + (Vector3(0.17 * sd, 0.075, 0.42 * _leg) if cross else Vector3(0.035 * sd, 0.12, 0.62 * _leg)), smoothstep(0.4, 1.0, s01))
			pole = pole.lerp(Vector3(0.9 * sd, -0.2, -0.3), s01)
		elif hang == "hand":
			hand = hand.lerp(Vector3((float(_d.sh.x) + 0.13) * sd, 0.27, hips.origin.z + 0.10), s01)
		elif hang == "crook":
			hand = hand.lerp(Vector3(0.03 * sd, 0.27, hips.origin.z + 0.30), s01)
		# 首かしげ：腕を組む・あごに手
		var dbt := clampf(db, 0.0, 1.0) * live
		if dbt > 0.001 and not held:
			var fold := chest * Vector3(-0.055 * sd, sh_up - (0.125 if i == 0 else 0.155), float(_d.wide) * 0.55 + (0.055 if i == 0 else 0.035))
			if _chin and i == (1 - busy if busy >= 0 else 1):
				fold = head * Vector3(0.035 * sd, 0.012, float(_d.head.z) + 0.030)
			hand = hand.lerp(fold, dbt)
			pole = pole.lerp(chest.basis * Vector3(0.9 * sd, -0.75, 0.25), dbt)
		# おおっ：両手が上がる
		if hands_up > 0.0:
			var throw := Vector3(0.52 * sd, 0.10, 0.46) if not held else Vector3(off.x * sd * 1.3, off.y + 0.24, off.z + 0.10)
			hand = hand.lerp(sh + chest.basis * (throw * _arm), hands_up * (0.85 if not held else 0.7))
			pole = pole.lerp(Vector3(0.9 * sd, -0.8, -0.1), hands_up)
		if crouch > 0.0 and _hop_t < HOP_CROUCH and not held:
			hand += Vector3(0.03 * sd, 0.0, -0.10) * crouch * (1.0 - s01)
		# がくっ：腕はだらりと下がる（体が傾いても、真下へ）
		var limp := clampf(dr, 0.0, 1.0) * (1.0 - 0.35 * gait)
		if limp > 0.0 and (not held or hang == "hand" or hang == "crook"):
			var drop := sh + Vector3((off.x if held else 0.02) * sd, -0.985 if hang != "crook" or not held else off.y - 0.12, (off.z if held else 0.06) + 0.10 * swing) * _arm
			if s01 > 0.5:
				drop = Vector3(hand.x, minf(hand.y, 0.10), hand.z)
			hand = hand.lerp(drop, limp)
		# 指さす：一度引いてから、突き出す
		var mine := pt > 0.0 and i == _point_arm
		if mine:
			var ang := ((pt_dir - sh).normalized() + Vector3(0.24 * sd, 0.05, 0.0)).normalized()
			var jab := 0.055 * maxf(0.0, sin((_point_t - 0.50) * TAU / 0.42)) if _point_t > 0.50 and _point_t < 1.1 else 0.0
			var pull := sh + (ang * 0.22 + Vector3(0.25 * sd, -0.20, -0.18)) * _arm
			hand = hand.lerp(pull.lerp(sh + ang * _arm * (1.16 - jab), smoothstep(0.12, 0.27, _point_t)), pt)
			pole = pole.lerp(Vector3(0.7 * sd, -0.7, -0.2), pt)
		if held and hang == "cane":                       # 杖：先を地面についたまま、手を乗せる
			pole = Vector3(0.6 * sd, -0.75, -0.45)
			var tip_at := inv * (_cane_at - global_position) / scl
			tip_at.y = (0.06 * sin(PI * _cane_t) if _cane_t < 1.0 else 0.0) + high / scl.y
			hand.y = maxf(hand.y, 0.30)
			hand = tip_at + (hand - tip_at).normalized() * CANE
			_sk.set_bone_pose(PROP, Transform3D(_aim(tip_at - hand), hand))
			_p3[i] = hand
			_v3[i] = Vector3.ZERO
		else:
			_chase(i, hand, (6.5 if mine else 4.4) * q, 0.52, dt, 0.10)
		var up_bone := UARM_L if i == 0 else UARM_R
		var long_arm := 1.0 + 0.18 * pt * smoothstep(0.12, 0.27, _point_t) if mine else 1.0
		var wrist := _limb(up_bone, sh, _p3[i], float(_d.arm.x) * long_arm, float(_d.arm.y) * long_arm, pole, long_arm)
		if held and hang == "chest":                      # 荷物の箱：わきに抱える
			_sk.set_bone_pose(PROP, Transform3D(chest.basis * Basis(Vector3(0, 0, 1), 0.10 * sd), chest * Vector3((float(_d.sh.x) + 0.085) * sd, sh_up - 0.205, 0.045)))
		elif held and hang != "cane":                     # 提げた物は、手に遅れて振れる。かごは、曲げたひじに掛ける
			var pivot := wrist if hang == "hand" else _sk.get_bone_pose(up_bone + 1).origin.lerp(wrist, 0.45)
			var under := pivot + Vector3(0, -0.20, 0)
			_v3[2] -= inv * _jolt * (0.55 * dt)
			_chase(2, under, 1.7, 0.20, dt, 0.12)
			_sk.set_bone_pose(PROP, Transform3D(_aim((_p3[2] - pivot).lerp(Vector3(0, -0.20, 0), 0.8 * s01)), pivot))
	if busy < 0:
		_sk.set_bone_pose(PROP, chest)

	# --- 揺れる物（結びひも・ランドセル・手ぬぐい・髪）：付け根に遅れて付いてくる
	var fl: Array = _d.flap
	var on: Transform3D = [hips, chest, head][int(fl[0])]
	var root_at: Vector3 = on * ((fl[1] as Vector3) - _rest(_d, int(fl[0])))
	var long: Vector3 = on.basis * Vector3(0, -float(fl[2]), 0)
	_v3[3] -= inv * _jolt * (0.30 * dt)
	_chase(3, root_at + long, 3.0, 0.24, dt, long.length() * 0.55)
	_sk.set_bone_pose(FLAP, Transform3D(Basis(Quaternion(long.normalized(), (_p3[3] - root_at).normalized())) * on.basis, root_at))

	# --- 足もとの影：跳ねている間は小さく
	var wide: float = float(_d.wide) * _size * (1.0 - 1.6 * high) * 1.4
	_shade.position = Vector3(hips.origin.x * _size, SHADE_Y, (hips.origin.z * 0.6 + 0.02) * _size)
	_shade.scale = Vector3(wide, 1.0, wide * (0.95 + 0.35 * s01))


# 2 本の骨を、行き先へ届かせる。上の骨と、そのすぐ次の骨を置いて、届いた先を返す
func _limb(bone: int, a: Vector3, to: Vector3, l1: float, l2: float, pole: Vector3, stretch := 1.0) -> Vector3:
	var d := to - a
	var dist := clampf(d.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.999)
	var dir := d.normalized() if d.length_squared() > 0.000001 else Vector3.DOWN
	var side := pole - dir * pole.dot(dir)
	side = side.normalized() if side.length_squared() > 0.0001 else Vector3(0, 0, 1)
	var ca := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var mid := a + dir * (l1 * ca) + side * (l1 * sqrt(1.0 - ca * ca))
	var end := a + dir * dist
	var long := Vector3(1.0, stretch, 1.0)
	_sk.set_bone_pose(bone, Transform3D(_aim(mid - a) * Basis.from_scale(long), a))
	_sk.set_bone_pose(bone + 1, Transform3D(_aim(end - mid) * Basis.from_scale(long), mid))
	return end


# 休みの向き（真下）を、この向きへ
static func _aim(dir: Vector3) -> Basis:
	var n := dir.normalized()
	if n.y > 0.9999:
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.DOWN, n))


# 点を、ばねで追わせる。far より離れたら、引きずる
func _chase(i: int, to: Vector3, hz: float, damp: float, dt: float, far: float) -> void:
	if not _p3[i].is_finite():
		_p3[i] = to
		_v3[i] = Vector3.ZERO
	var w := TAU * hz
	var n := maxi(1, ceili(dt * 90.0))
	var h := dt / n
	var p := _p3[i]
	var v := _v3[i]
	for _s in n:
		v += ((to - p) * w * w - v * 2.0 * damp * w) * h
		p += v * h
	var gap := p - to
	if gap.length() > far:
		p = to + gap.normalized() * far
	_p3[i] = p
	_v3[i] = v


# x＝今、y＝勢い
static func _spring(s: Vector2, to: float, hz: float, damp: float, dt: float) -> Vector2:
	var w := TAU * hz
	var n := maxi(1, ceili(dt * 90.0))
	var h := dt / n
	for _s in n:
		s.y += ((to - s.x) * w * w - s.y * 2.0 * damp * w) * h
		s.x += s.y * h
	return s


# ===================================================================== 形（種類ごとに 1 回だけ作る）

static func _rest(d: Dictionary, bone: int) -> Vector3:
	var knee: float = (float(d.hip) + ANKLE) * 0.5
	var sh: Vector2 = d.sh
	var arm: Vector2 = d.arm
	match bone:
		HIPS: return Vector3(0, d.hip, 0)
		CHEST: return Vector3(0, d.waist, 0)
		HEAD, MOUTH, LIDS: return Vector3(0, d.neck, 0)
		UARM_L: return Vector3(sh.x, sh.y, 0)
		FARM_L: return Vector3(sh.x, sh.y - arm.x, 0)
		UARM_R: return Vector3(-sh.x, sh.y, 0)
		FARM_R: return Vector3(-sh.x, sh.y - arm.x, 0)
		THIGH_L: return Vector3(d.fx, d.hip, 0)
		SHIN_L: return Vector3(d.fx, knee, 0)
		FOOT_L: return Vector3(d.fx, ANKLE, 0)
		THIGH_R: return Vector3(-d.fx, d.hip, 0)
		SHIN_R: return Vector3(-d.fx, knee, 0)
		FOOT_R: return Vector3(-d.fx, ANKLE, 0)
		FLAP: return d.flap[1]
	return Vector3.ZERO                                    # 持ち物は、付け根を原点にして作る


static func _mesh_of(k: int, tone: int) -> ArrayMesh:
	if _felt == null:
		_felt = StandardMaterial3D.new()
		_felt.vertex_color_use_as_albedo = true
		_felt.vertex_color_is_srgb = true                 # 色は、見たままの色（sRGB）で書いてある
		_felt.roughness = 1.0
		_felt.metallic_specular = 0.12
	if not _skins.has(k):
		var skin := Skin.new()
		for i in BONES:
			skin.add_bind(i, Transform3D(Basis.IDENTITY, -_rest(BODY[k], i)))
		_skins[k] = skin
	var key := k * 2 + tone
	if not _meshes.has(key):
		var m := Mold.new()
		m.d = BODY[k]
		match k:
			0: _make_grandma(m, tone)
			1: _make_office(m, tone)
			2: _make_child(m, tone)
			3: _make_shop(m, tone)
			4: _make_runner(m, tone)
			5: _make_courier(m, tone)
			6: _make_grandpa(m, tone)
			7: _make_mother(m, tone)
		_meshes[key] = m.done()
	return _meshes[key]


static func _shade_disc() -> ArrayMesh:
	if _shade_mesh != null:
		return _shade_mesh
	_shade_mat = StandardMaterial3D.new()
	_shade_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shade_mat.vertex_color_use_as_albedo = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [Vector2(0.0, 0.62), Vector2(0.55, 0.46), Vector2(1.0, 0.0)]     # 半径・濃さ
	var n := 12
	for r in 2:
		var near: Vector2 = rings[r]
		var wide: Vector2 = rings[r + 1]
		for j in n:
			var a0 := TAU * j / n
			var a1 := TAU * (j + 1) / n
			for e: Array in [[a0, near], [a1, wide], [a0, wide], [a0, near], [a1, near], [a1, wide]]:
				var ring: Vector2 = e[1]
				st.set_color(Color(0.004, 0.004, 0.008, ring.y))      # ほぼ黒。暗い舗装の上でも沈んで見えるように
				st.add_vertex(Vector3(sin(e[0]) * ring.x, 0, cos(e[0]) * ring.x))
	_shade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shade_mesh = st.commit()
	return _shade_mesh


# 形を足していく型。点は「輪」の列で渡し、輪と輪の間に面を張る。面の表裏と法線は、最後に自分で決める
class Mold:
	var d: Dictionary
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var bs := PackedInt32Array()
	var ws := PackedFloat32Array()
	var ix := PackedInt32Array()

	# rows＝輪の列、cols＝輪ごとの色、wfn＝点 → [骨, 重み, …]
	func skin(rows: Array, cols: Array, wfn: Callable, cap0 := true, cap1 := true) -> void:
		var n: int = rows[0].size()
		var first := vs.size()
		var pts := PackedVector3Array()
		var col := PackedColorArray()
		for r in rows.size():
			for p: Vector3 in rows[r]:
				pts.append(p)
				col.append(cols[mini(r, cols.size() - 1)])
		var tri := PackedInt32Array()
		for r in rows.size() - 1:
			for j in n:
				var a := r * n + j
				var b := r * n + (j + 1) % n
				tri.append_array([a, b, b + n, a, b + n, a + n])
		for e in 2:
			if not (cap0 if e == 0 else cap1):
				continue
			var r0 := 0 if e == 0 else rows.size() - 1
			var mid := Vector3.ZERO
			for p: Vector3 in rows[r0]:
				mid += p / n
			pts.append(mid)
			col.append(cols[mini(r0, cols.size() - 1)])
			var c := pts.size() - 1
			for j in n:
				var a := r0 * n + j
				var b := r0 * n + (j + 1) % n
				tri.append_array([a, c, b] if e == 0 else [a, b, c])
		var g := Vector3.ZERO
		for p in pts:
			g += p / pts.size()
		var vol := 0.0
		for t in range(0, tri.size(), 3):
			vol += (pts[tri[t]] - g).dot((pts[tri[t + 1]] - g).cross(pts[tri[t + 2]] - g))
		# 同じ場所の点は、法線をまとめる（色の境目で、面が割れて見えないように）
		var weld := {}
		for t in range(0, tri.size(), 3):
			var a := tri[t]
			var b := tri[t + 1]
			var c := tri[t + 2]
			if vol > 0.0:                                 # Godot の面は時計回りが表
				var x := b
				b = c
				c = x
			var fn := (pts[c] - pts[a]).cross(pts[b] - pts[a])
			if fn.length_squared() < 1e-14:
				continue
			ix.append_array([first + a, first + b, first + c])
			for i: int in [a, b, c]:
				var key := (pts[i] * 5000.0).round()
				weld[key] = (weld.get(key, Vector3.ZERO) as Vector3) + fn
		for i in pts.size():
			var p := pts[i]
			vs.append(p)
			ns.append((weld.get((p * 5000.0).round(), Vector3.UP) as Vector3).normalized())
			var h := 0.975 + 0.05 * fposmod(sin(p.dot(Vector3(127.1, 311.7, 74.7))) * 4375.5, 1.0)     # フェルトの、わずかなむら
			cs.append(Color(col[i].r * h, col[i].g * h, col[i].b * h))
			var w: Array = wfn.call(p)
			for j in 4:
				bs.append(int(w[j * 2]) if j * 2 < w.size() else 0)
				ws.append(float(w[j * 2 + 1]) if j * 2 < w.size() else 0.0)

	# 輪郭を回した形。prof＝[高さ, 横, 奥行き, 前後のずれ, 角ばり（2＝丸）, 色]
	func turned(prof: Array, seg: int, wfn: Callable, cap0 := true, cap1 := true, x := 0.0) -> void:
		var rows := []
		var cols := []
		for r: Array in prof:
			var row := PackedVector3Array()
			for j in seg:
				row.append(ring_point(r, TAU * j / seg) + Vector3(x, 0, 0))
			rows.append(row)
			cols.append(r[5])
		skin(rows, cols, wfn, cap0, cap1)

	static func ring_point(r: Array, ang: float) -> Vector3:
		var c := sin(ang)
		var z := cos(ang)
		var e: float = 2.0 / float(r[4])
		return Vector3(float(r[1]) * signf(c) * pow(absf(c), e), r[0], float(r[3]) + float(r[2]) * signf(z) * pow(absf(z), e))

	# 輪郭の表面の点。ang は 0 が正面、+ が左（+X）
	static func on(prof: Array, y: float, ang: float, out := 0.0) -> Vector3:
		var r: Array = prof[0]
		for i in prof.size() - 1:
			var a: Array = prof[i]
			var b: Array = prof[i + 1]
			if y >= a[0] and y <= b[0] and b[0] > a[0]:
				var t: float = (y - float(a[0])) / (float(b[0]) - float(a[0]))
				r = [y, lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t), lerpf(a[4], b[4], t)]
				break
			if y > b[0]:
				r = b
		return ring_point([y, float(r[1]) + out, float(r[2]) + out, r[3], r[4]], ang)

	# 表面に沿う板（前掛け・上着の裾・えりなど）。lo・hi は、向き → 高さ
	func shell(prof: Array, a0: float, a1: float, na: int, lo: Callable, hi: Callable, ny: int, out: float, col: Color, wfn: Callable, flare := 0.0) -> void:
		var rows := []
		for i in na + 1:
			var a := lerpf(a0, a1, float(i) / na)
			var row := PackedVector3Array()
			var y0: float = lo.call(a)
			var y1: float = hi.call(a)
			for j in ny + 1:
				var t := float(j) / ny
				row.append(on(prof, lerpf(y0, y1, t), a, out + flare * (1.0 - t)))
			row.append(on(prof, y1, a, -0.012))
			row.append(on(prof, y0, a, -0.012 + flare))
			rows.append(row)
		skin(rows, [col], wfn)

	# 帯（ひも・線・口）。pts に沿って、outs の向きへ厚みを付ける
	func band(pts: Array, outs: Array, wide: float, thick: float, col: Color, wfn: Callable, taper := 1.0) -> void:
		var rows := []
		for i in pts.size():
			var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var o: Vector3 = outs[mini(i, outs.size() - 1)]
			var s: Vector3 = t.cross(o).normalized()
			o = s.cross(t).normalized()
			s *= wide * 0.5 * lerpf(1.0, taper, float(i) / (pts.size() - 1))
			var p: Vector3 = pts[i]
			rows.append(PackedVector3Array([p + s + o * thick, p - s + o * thick, p - s - o * 0.008, p + s - o * 0.008]))
		skin(rows, [col], wfn)

	func tube(pts: Array, rad: Array, seg: int, cols: Array, wfn: Callable) -> void:
		var rows := []
		var side := Vector3.RIGHT
		for i in pts.size():
			var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			side = side - t * side.dot(t)
			side = side.normalized() if side.length() > 0.05 else t.cross(Vector3(0.3, 0.5, 0.8)).normalized()
			var up := t.cross(side)
			var row := PackedVector3Array()
			for j in seg:
				var a := TAU * j / seg
				row.append((pts[i] as Vector3) + (side * cos(a) + up * sin(a)) * float(rad[mini(i, rad.size() - 1)]))
			rows.append(row)
		skin(rows, cols, wfn)

	# つぶした球。floor_y を渡すと、そこで平らに切って、下を sole の色にする（靴）
	func blob(c: Vector3, r: Vector3, seg: int, lat: int, col: Color, wfn: Callable, turn := Basis.IDENTITY, floor_y := -9.0, sole := Color.BLACK) -> void:
		var rows := []
		var cols := []
		for i in lat + 1:
			var f := -PI * 0.5 + PI * i / lat
			var row := PackedVector3Array()
			for j in seg:
				var a := TAU * (j + 0.5 * (i % 2)) / seg
				var k := cos(f) if i > 0 and i < lat else 0.0
				var p := c + turn * (Vector3(sin(a) * k, sin(f), cos(a) * k) * r)
				p.y = maxf(p.y, floor_y)
				row.append(p)
			rows.append(row)
			cols.append(sole if floor_y > -8.0 and i <= 1 else col)
		skin(rows, cols, wfn, false, false)

	# 角を落とした箱
	func box(c: Vector3, half: Vector3, cut: float, col: Color, wfn: Callable, turn := Basis.IDENTITY, top := 1.0) -> void:
		var rows := []
		for l: Vector2 in [Vector2(-1, 1), Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1)]:
			var y: float = l.x * (half.y - cut * (1.0 - l.y))
			var k := 1.0 if l.x < 0.0 else top
			var x: float = half.x * k - cut * l.y
			var z: float = half.z * k - cut * l.y
			var row := PackedVector3Array()
			for q: Vector2 in [Vector2(x - cut, z), Vector2(x, z - cut), Vector2(x, -z + cut), Vector2(x - cut, -z), Vector2(-x + cut, -z), Vector2(-x, -z + cut), Vector2(-x, z - cut), Vector2(-x + cut, z)]:
				row.append(c + turn * Vector3(q.x, y, q.y))
			rows.append(row)
		skin(rows, [col], wfn)

	# 小さな板（金具・札）
	func chip(c: Vector3, half: Vector3, col: Color, wfn: Callable) -> void:
		var rows := []
		for y: float in [-half.y, half.y]:
			rows.append(PackedVector3Array([c + Vector3(-half.x, y, -half.z), c + Vector3(half.x, y, -half.z), c + Vector3(half.x, y, half.z), c + Vector3(-half.x, y, half.z)]))
		skin(rows, [col], wfn)

	func done() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = vs
		a[Mesh.ARRAY_NORMAL] = ns
		a[Mesh.ARRAY_COLOR] = cs
		a[Mesh.ARRAY_BONES] = bs
		a[Mesh.ARRAY_WEIGHTS] = ws
		a[Mesh.ARRAY_INDEX] = ix
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return mesh


# ---- 骨への付け方 ----
static func _w(bone: int) -> Callable:
	return func(_p: Vector3) -> Array: return [bone, 1.0]


# 高さ lo より下は low、hi より上は high。間はなだらかに
static func _w2(low: int, high: int, lo: float, hi: float) -> Callable:
	return func(p: Vector3) -> Array:
		var t := smoothstep(lo, hi, p.y)
		return [low, 1.0 - t, high, t]


static func _w_trunk(d: Dictionary) -> Callable:
	return _w2(HIPS, CHEST, float(d.waist) - 0.07, float(d.waist) + 0.09)


# スカート・上着の裾：腰から下は、左右の太ももに少しずつ引かれる
static func _w_skirt(d: Dictionary, pull: float) -> Callable:
	var hip: float = d.hip
	return func(p: Vector3) -> Array:
		var t := pull * (1.0 - smoothstep(hip - 0.10, hip + 0.05, p.y))
		var l := smoothstep(-0.09, 0.09, p.x)
		return [HIPS, 1.0 - t, THIGH_L, t * l, THIGH_R, t * (1.0 - l)]


# ---- どの人にも使う部品 ----
static func _dark(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k)


# どの向きでも同じ高さ
static func _flat(y: float) -> Callable:
	return func(_a: float) -> float: return y


# 頭の輪郭（下から上へ）。jaw は + で下ぶくれ、- で頭でっかち
static func _skull(d: Dictionary, col: Color, p := 2.2, jaw := 0.0) -> Array:
	var r: Vector3 = d.head
	var out := []
	for i in 8:
		var f := -PI * 0.5 + PI * i / 7.0
		var y := sin(f)
		var k := maxf(pow(maxf(cos(f), 0.0), 0.80), 0.10) * (1.0 - jaw * y)
		out.append([float(d.neck) + 0.93 * r.y + y * r.y, r.x * k, r.z * k, 0.012, p, _dark(col, lerpf(0.80, 1.0, smoothstep(-1.0, -0.35, y)))])
	return out


# 点の目・重いまぶた・平らな口（ゲームのキャラの顔の決まりを、いちばん簡単にした物）。口は、両端がほんの少し上がっている
static func _face(m: Mold, skull: Array, skin: Color, mid: float, apart := 0.42) -> void:
	var ink := Color("2b2528")
	for s: float in [-1.0, 1.0]:
		var e := Mold.on(skull, mid, apart * s, 0.0)
		m.blob(e, Vector3(0.0165, 0.021, 0.008), 6, 3, ink, _w(HEAD))
		m.blob(e + Vector3(0, 0.021, 0.0), Vector3(0.026, 0.0115, 0.013), 5, 3, _dark(skin, 0.74), _w(LIDS), Basis(Vector3(0, 0, 1), -0.06 * s))
	var pts := []
	var outs := []
	var far := absf(Mold.on(skull, mid - 0.062, 0.32).x)
	for i in 5:
		var a := lerpf(-0.32, 0.32, i / 4.0)
		pts.append(Mold.on(skull, mid - 0.064 + 0.075 * a * a, a, -0.001))
		outs.append(Vector3(sin(a), 0, cos(a)))
	m.band(pts, outs, 0.011, 0.004, ink, func(p: Vector3) -> Array:
		var t := clampf(p.x * p.x / (far * far), 0.0, 1.0)
		return [HEAD, 1.0 - t, MOUTH, t])


# 髪・頭巾・帽子の山：頭の表面から、向きごとの生えぎわ line と厚み thick でふくらませる。
# peak を渡すと、てっぺんまで行かず、その高さで止める（帽子・はち巻きの下に出る髪、耳から後ろだけの髪）
static func _hair(m: Mold, skull: Array, line: Callable, thick: Callable, rows: int, seg: int, col: Color, wfn: Callable, under := 0.72, peak := -1.0) -> void:
	var top: float = skull[-1][0]
	var c := Vector3(0, (float(skull[0][0]) + top) * 0.5, 0.01)
	var out := []
	var cols := []
	var last := rows + 1 if peak < 0.0 else rows + 2
	for r in last + 1:
		var t := clampf(float(r - 1) / rows, 0.0, 1.0)
		var row := PackedVector3Array()
		for j in seg:
			var a := TAU * j / seg
			var ang := wrapf(a, -PI, PI)
			var y := lerpf(line.call(ang), top - 0.004, sin(t * PI * 0.5)) if peak < 0.0 else lerpf(line.call(ang), peak, t)
			var p := Mold.on(skull, y, a)
			var n := (p - c).normalized()
			row.append(p + n * (-0.012 if r == 0 or r > rows + 1 else float(thick.call(ang, t))))
		out.append(row)
		cols.append(_dark(col, lerpf(under, 1.0, smoothstep(0.0, 0.45, t))))
	m.skin(out, cols, wfn, false, peak < 0.0)


# つば（前だけ）
static func _brim(m: Mold, skull: Array, y: float, long: float, half: float, col: Color, drop: float) -> void:
	var rows := []
	for i in 8:
		var a := lerpf(-half, half, i / 7.0)
		var e := maxf(cos(a / half * PI * 0.5), 0.0)
		var p := Mold.on(skull, y, a, 0.004)
		var q := Mold.on(skull, y, a, 0.012 + long * pow(e, 0.6)) + Vector3(0, -drop * e, 0)
		rows.append(PackedVector3Array([p + Vector3(0, 0.012, 0), q + Vector3(0, 0.006, 0), q - Vector3(0, 0.006, 0), p - Vector3(0, 0.008, 0)]))
	m.skin(rows, [col], _w(HEAD))


# 腕（休みの姿勢では、まっすぐ下）。cut＝そでの長さ（腕の長さを 1 として）
static func _arms(m: Mold, r0: float, r1: float, sleeve: Color, cuff: Color, skin: Color, cut := 0.80, hand := 0.046) -> void:
	var d := m.d
	var la: float = d.arm.x
	var all: float = la + float(d.arm.y)
	var y: float = d.sh.y
	var end := all * cut
	for i in 2:
		var s := 1.0 - 2.0 * i
		var x: float = float(d.sh.x) * s
		var up := UARM_L if i == 0 else UARM_R
		var w := _w2(up + 1, up, y - la - 0.035, y - la + 0.035)
		if cut < 0.75:                                      # 半そで・腕まくり：下から素の腕が出る
			m.turned([[y - all + 0.02, r1 * 0.72, r1 * 0.72, 0, 2.0, _dark(skin, 0.95)], [y - la, r1 * 0.80, r1 * 0.80, 0, 2.0, skin], [y - end + 0.03, r1 * 0.80, r1 * 0.80, 0, 2.0, _dark(skin, 0.75)]], 6, w, false, false, x)
		var prof := [[y - end + 0.012, r1 * 0.80, r1 * 0.80, 0, 2.0, _dark(cuff, 0.55)],
			[y - end, r1 * 1.10, r1 * 1.10, 0, 2.0, _dark(cuff, 0.85)],
			[y - end + 0.032, r1 * 1.12, r1 * 1.12, 0, 2.0, cuff],
			[y - end + 0.034, r1 * 1.02, r1 * 1.02, 0, 2.0, _dark(sleeve, 0.86)]]
		if end > la + 0.05:
			prof.append([y - la, lerpf(r0, r1, 0.62), lerpf(r0, r1, 0.62), 0, 2.0, sleeve])
		prof.append([y - la * 0.34, r0, r0, 0, 2.0, sleeve])
		prof.append([y + r0 * 0.12, r0 * 0.84, r0 * 0.88, 0, 2.0, sleeve])
		prof.append([y + r0 * 0.50, r0 * 0.40, r0 * 0.44, 0, 2.0, sleeve])
		m.turned(prof, 7, w, false, true, x)
		var tip := Vector3(x, y - all, 0)
		m.blob(tip + Vector3(0, -0.004, 0), Vector3(hand * 0.82, hand * 1.12, hand), 6, 4, skin, _w(up + 1))
		m.blob(tip + Vector3(-0.012 * s, 0.014, hand * 0.92), Vector3(0.018, 0.030, 0.020), 4, 3, skin, _w(up + 1), Basis(Vector3.RIGHT, -0.5))


# 脚と靴。hem＝ズボンの裾の高さ
static func _legs(m: Mold, r0: float, r1: float, cloth: Color, hem: float, sock: Color, shoe: Color, sole: Color, foot := Vector3(0.060, 0.054, 0.112)) -> void:
	var d := m.d
	var hip: float = d.hip
	var knee := (hip + ANKLE) * 0.5
	for i in 2:
		var s := 1.0 - 2.0 * i
		var up := THIGH_L if i == 0 else THIGH_R
		var x: float = float(d.fx) * s
		var w := _w2(up + 1, up, knee - 0.035, knee + 0.035)
		if hem > ANKLE + 0.03:                              # 半ズボン：すねと靴下が見える
			m.turned([[ANKLE - 0.01, r1 * 0.62, r1 * 0.66, 0, 2.0, _dark(sock, 0.9)], [minf(knee, hem) - 0.004, r1 * 0.70, r1 * 0.74, 0, 2.0, sock], [hem + 0.05, r1 * 0.78, r1 * 0.80, 0, 2.0, _dark(sock, 0.7)]], 6, w, false, false, x)
		var prof := [[hem + 0.016, r1 * 0.78, r1 * 0.78, 0, 2.0, _dark(cloth, 0.45)], [hem, r1 * 1.05, r1 * 1.08, 0, 2.0, _dark(cloth, 0.80)]]
		if hem < knee - 0.02:
			prof.append([knee, lerpf(r0, r1, 0.62), lerpf(r0, r1, 0.62), 0.004, 2.0, cloth])
		prof.append([hip - 0.055, r0, r0, 0, 2.0, cloth])
		prof.append([hip + 0.02, r0 * 0.9, r0 * 0.9, 0, 2.0, cloth])
		m.turned(prof, 7, w, false, false, x)
		m.blob(Vector3(x, 0.036, foot.z * 0.34), foot, 8, 5, shoe, _w(up + 2), Basis.IDENTITY, 0.002, sole)


# 体の表面に沿うひも。from・to は [向き, 高さ]
static func _cord(m: Mold, prof: Array, from: Vector2, to: Vector2, n: int, wide: float, col: Color, wfn: Callable, thick := 0.004) -> void:
	var pts := []
	var outs := []
	for i in n + 1:
		var q := from.lerp(to, float(i) / n)
		pts.append(Mold.on(prof, q.y, q.x))
		outs.append(Vector3(sin(q.x), 0.0, cos(q.x)))
	m.band(pts, outs, wide, thick, col, wfn)


# ===================================================================== 8 種類

# 0 買い物かごのおばあちゃん：低くて丸い。白いおだんご、毛糸の上着、長いスカート、ひじに掛けたかご
static func _make_grandma(m: Mold, tone: int) -> void:
	var d := m.d
	var neck: float = d.neck
	var skin := Color("bda7ae")
	var hair := Color("dcd8d0")
	var knit := Color("7a5a78") if tone == 0 else Color("5f7566")
	var skirt := Color("57515f") if tone == 0 else Color("6b5a4c")
	var trunk := _w_trunk(d)
	_legs(m, 0.055, 0.050, Color("8d8078"), 0.075, Color("c8bfae"), Color("6d5348"), Color("3a302c"))
	m.turned([[0.125, 0.12, 0.11, 0, 2.0, _dark(skirt, 0.4)], [0.105, 0.205, 0.185, -0.005, 2.0, _dark(skirt, 0.78)], [0.20, 0.190, 0.170, -0.006, 2.0, skirt], [0.31, 0.172, 0.155, -0.010, 2.1, skirt], [0.42, 0.14, 0.125, 0, 2.1, skirt]], 12, _w_skirt(d, 0.72), true, false)
	var body := [[0.325, 0.150, 0.135, -0.008, 2.1, _dark(knit, 0.45)], [0.300, 0.190, 0.172, -0.012, 2.1, _dark(knit, 0.70)], [0.345, 0.190, 0.172, -0.012, 2.1, _dark(knit, 0.82)], [0.348, 0.180, 0.162, -0.012, 2.1, knit], [0.45, 0.168, 0.150, -0.012, 2.1, knit], [0.56, 0.160, 0.138, -0.014, 2.2, knit], [0.635, 0.138, 0.118, -0.012, 2.3, knit], [0.685, 0.080, 0.078, 0.0, 2.1, _dark(knit, 0.8)]]
	m.turned(body, 12, trunk, true, false)
	m.shell(body, -2.75, 2.75, 10, _flat(0.640), func(a: float) -> float: return 0.700 - 0.02 * cos(a), 1, 0.012, Color("e2dccd"), _w(CHEST), 0.018)
	_arms(m, 0.056, 0.043, knit, _dark(knit, 0.8), skin, 0.80, 0.051)
	var skull := _skull(d, skin, 2.1, 0.10)
	m.turned(skull, 12, _w(HEAD), false, true)
	_face(m, skull, skin, neck + 0.135, 0.40)
	_hair(m, skull, func(a: float) -> float: return neck + (0.225 if absf(a) < 0.5 else (0.165 if absf(a) < 1.2 else 0.052)), func(a: float, t: float) -> float: return 0.020 + 0.010 * absf(sin(a * 4.0 + t)), 4, 12, hair, _w(HEAD))
	m.blob(Vector3(0, neck + 0.325, -0.090), Vector3(0.082, 0.066, 0.076), 8, 5, _dark(hair, 0.93), _w(FLAP), Basis(Vector3.RIGHT, -0.5))
	m.band([Vector3(-0.125, neck + 0.300, -0.108), Vector3(0.125, neck + 0.352, -0.108)], [Vector3(0, 0, -1)], 0.015, 0.012, Color("a8483f"), _w(FLAP))
	# かご：みかん・大根
	var straw := Color("b98d52")
	var w := _w(PROP)
	var y := -0.245
	m.turned([[y, 0.098, 0.066, 0, 3.4, _dark(straw, 0.6)], [y + 0.012, 0.108, 0.074, 0, 3.4, _dark(straw, 0.8)], [y + 0.060, 0.120, 0.084, 0, 3.2, straw], [y + 0.062, 0.120, 0.084, 0, 3.2, _dark(straw, 0.80)], [y + 0.085, 0.124, 0.087, 0, 3.2, _dark(straw, 0.80)], [y + 0.087, 0.124, 0.087, 0, 3.2, straw], [y + 0.128, 0.134, 0.095, 0, 3.0, straw], [y + 0.128, 0.120, 0.082, 0, 3.0, _dark(straw, 0.7)], [y + 0.095, 0.112, 0.076, 0, 3.0, _dark(straw, 0.35)]], 10, w)
	var arc := []
	var outs := []
	for i in 7:
		var a := lerpf(-PI * 0.5, PI * 0.5, i / 6.0)
		arc.append(Vector3(sin(a) * 0.125, y + 0.11 + cos(a) * 0.150, 0))
		outs.append(Vector3(sin(a), cos(a), 0))
	m.band(arc, outs, 0.026, 0.008, _dark(straw, 0.85), w)
	m.blob(Vector3(0.045, y + 0.135, 0.02), Vector3(0.040, 0.036, 0.040), 6, 4, Color("d08a3c"), w)
	m.blob(Vector3(0.000, y + 0.130, -0.03), Vector3(0.038, 0.034, 0.038), 6, 4, Color("c77d35"), w)
	m.tube([Vector3(-0.045, y + 0.09, 0.01), Vector3(-0.075, y + 0.20, 0.01), Vector3(-0.09, y + 0.245, 0.01)], [0.030, 0.027, 0.012], 6, [Color("e6e2d4")], w)
	m.tube([Vector3(-0.088, y + 0.235, 0.01), Vector3(-0.115, y + 0.31, 0.015), Vector3(-0.15, y + 0.34, 0.02)], [0.012, 0.018, 0.004], 5, [Color("6f8a4c")], w)


# 1 スーツの会社員：細くて背が高い。肩の四角い上着、切れ込みの入った裾、七三の頭、書類かばん
static func _make_office(m: Mold, tone: int) -> void:
	var d := m.d
	var neck: float = d.neck
	var skin := Color("a8b096")
	var suit := Color("475064") if tone == 0 else Color("5d5148")
	var shirt := Color("e0dbcf")
	var hair := Color("403a3d")
	var trunk := _w_trunk(d)
	_legs(m, 0.066, 0.052, _dark(suit, 0.88), 0.055, shirt, Color("3a2f2c"), Color("221d1c"), Vector3(0.056, 0.050, 0.125))
	var body := [[0.42, 0.115, 0.085, 0, 2.3, _dark(suit, 0.7)], [0.52, 0.128, 0.092, 0, 2.3, suit], [0.60, 0.122, 0.088, 0, 2.3, suit], [0.72, 0.142, 0.098, -0.004, 2.5, suit], [0.82, 0.158, 0.100, -0.006, 2.7, suit], [0.868, 0.150, 0.092, -0.004, 2.6, suit], [0.900, 0.098, 0.074, 0, 2.2, _dark(suit, 0.95)], [0.915, 0.06, 0.055, 0, 2.0, _dark(suit, 0.7)]]
	m.turned(body, 12, trunk, true, false)
	# 上着の裾：後ろの真ん中が割れて、左右の板がひらく
	var tail := [[0.38, 0.132, 0.098, 0, 2.3], [0.60, 0.120, 0.086, 0, 2.3]]
	for s: float in [-1.0, 1.0]:
		m.shell(tail, s * PI * 0.985, s * 0.22, 7, func(a: float) -> float: return 0.385 + 0.035 * (1.0 - smoothstep(0.2, 0.9, absf(a))), _flat(0.60), 2, 0.012, suit, _w_skirt(d, 0.38), 0.020)
	m.band([Vector3(0, 0.60, -0.092), Vector3(0, 0.72, -0.104), Vector3(0, 0.84, -0.106)], [Vector3(0, 0, -1)], 0.007, 0.002, _dark(suit, 0.72), trunk)
	# えり：白いシャツが、上着の上から少しのぞく
	m.turned([[0.885, 0.080, 0.070, 0.0, 2.1, _dark(shirt, 0.8)], [0.945, 0.072, 0.066, 0.006, 2.1, shirt], [0.945, 0.058, 0.054, 0.006, 2.1, _dark(shirt, 0.6)]], 12, _w(CHEST), false, true)
	m.shell([[0.86, 0.104, 0.082, 0, 2.2], [0.93, 0.080, 0.072, 0, 2.2]], 0.55, TAU - 0.55, 10, _flat(0.862), _flat(0.925), 1, 0.010, _dark(suit, 0.86), _w(CHEST), 0.018)
	m.shell(body, -0.30, 0.30, 4, func(a: float) -> float: return 0.70 + 0.55 * absf(a), _flat(0.90), 2, 0.004, shirt, trunk)
	m.band([Vector3(0, 0.905, 0.078), Vector3(0, 0.80, 0.100), Vector3(0, 0.70, 0.100)], [Vector3(0, 0, 1)], 0.030, 0.012, Color("8a433c") if tone == 0 else Color("4c6272"), trunk, 1.35)
	_arms(m, 0.052, 0.041, suit, shirt, skin, 0.84, 0.050)
	var skull := _skull(d, skin, 2.3, 0.02)
	m.turned(skull, 14, _w(HEAD), false, true)
	_face(m, skull, skin, neck + 0.130, 0.42)
	_hair(m, skull, func(a: float) -> float: return neck + 0.225 - 0.075 * smoothstep(0.6, 1.3, absf(a)) - 0.075 * smoothstep(1.5, 2.4, absf(a)), func(a: float, t: float) -> float: return 0.016 + 0.017 * smoothstep(0.15, 0.75, t) + 0.010 * t * (1.0 if a > 0.35 or a < -2.4 else -0.6), 5, 14, hair, _w(HEAD), 0.62)
	# かばん
	var w := _w(PROP)
	var hide := Color("6a4a35") if tone == 0 else Color("3f3b40")
	m.box(Vector3(0, -0.150, 0), Vector3(0.034, 0.082, 0.128), 0.014, hide, w, Basis.IDENTITY, 0.92)
	m.box(Vector3(0, -0.112, 0), Vector3(0.039, 0.046, 0.130), 0.010, _dark(hide, 0.82), w)
	m.chip(Vector3(0, -0.150, 0), Vector3(0.042, 0.012, 0.014), Color("c0a465"), w)
	m.band([Vector3(0, -0.075, -0.045), Vector3(0, -0.022, -0.036), Vector3(0, -0.022, 0.036), Vector3(0, -0.075, 0.045)], [Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)], 0.022, 0.008, _dark(hide, 0.75), w)


# 2 ランドセルの子ども：小さい。背中がほとんどランドセル。黄色い帽子、半ズボン、たて笛
static func _make_child(m: Mold, tone: int) -> void:
	var d := m.d
	var neck: float = d.neck
	var skin := Color("c48f76")
	var shirt := Color("90a7ae") if tone == 0 else Color("b7a97f")
	var pants := Color("4b566b") if tone == 0 else Color("5b5547")
	var bag := Color("93403a") if tone == 0 else Color("35383f")
	var cap := Color("d8b24a")
	var trunk := _w_trunk(d)
	_legs(m, 0.060, 0.062, pants, 0.128, Color("e4dfd3"), Color("6f7f8a") if tone == 0 else Color("8a4a42"), Color("d8d2c4"), Vector3(0.055, 0.048, 0.093))
	var body := [[0.165, 0.105, 0.090, 0, 2.2, _dark(pants, 0.8)], [0.225, 0.122, 0.104, 0, 2.2, pants], [0.268, 0.120, 0.102, 0, 2.2, pants], [0.262, 0.130, 0.112, 0.002, 2.2, _dark(shirt, 0.75)], [0.30, 0.128, 0.110, 0.004, 2.2, shirt], [0.38, 0.120, 0.100, 0, 2.2, shirt], [0.455, 0.106, 0.086, 0, 2.3, shirt], [0.495, 0.062, 0.058, 0, 2.0, _dark(shirt, 0.8)]]
	m.turned(body, 12, trunk, true, false)
	_arms(m, 0.046, 0.044, shirt, shirt, skin, 0.44, 0.045)
	var skull := _skull(d, skin, 2.15, 0.06)
	m.turned(skull, 12, _w(HEAD), false, true)
	_face(m, skull, skin, neck + 0.118, 0.42)
	_hair(m, skull, func(a: float) -> float: return neck + (0.178 if absf(a) < 0.7 else (0.130 if absf(a) < 1.2 else 0.050)), func(a: float, _t: float) -> float: return 0.016 + 0.010 * absf(sin(a * 4.0)), 2, 12, Color("4c3a33"), _w(HEAD), 0.8, neck + 0.198)
	# 帽子：丸い山と、ぐるりのつば（後ろは短い）
	_hair(m, skull, func(a: float) -> float: return neck + 0.188 - 0.012 * cos(a), func(_a: float, t: float) -> float: return 0.026 + 0.022 * sin(t * PI * 0.5), 4, 12, cap, _w(HEAD), 0.85)
	var rows := []
	for i in 13:
		var a := TAU * i / 12.0
		var long := 0.034 + 0.040 * smoothstep(-0.2, 1.0, cos(a))
		var y: float = neck + 0.186 - 0.012 * cos(a)
		var p := Mold.on(skull, y, a, 0.020)
		var q := Mold.on(skull, y, a, 0.026 + long) + Vector3(0, -0.024, 0)
		rows.append(PackedVector3Array([p + Vector3(0, 0.014, 0), q + Vector3(0, 0.005, 0), q - Vector3(0, 0.005, 0), p - Vector3(0, 0.006, 0)]))
	m.skin(rows, [_dark(cap, 0.93)], _w(HEAD), false, false)
	m.shell(skull, 0.0, TAU, 12, func(a: float) -> float: return neck + 0.194 - 0.012 * cos(a), func(a: float) -> float: return neck + 0.214 - 0.012 * cos(a), 1, 0.032, Color("4b566b"), _w(HEAD))
	# ランドセル
	var w := _w(FLAP)
	var z := -0.148
	m.box(Vector3(0, 0.352, z), Vector3(0.112, 0.118, 0.062), 0.020, _dark(bag, 0.82), w, Basis.IDENTITY, 0.97)
	m.box(Vector3(0, 0.374, z - 0.012), Vector3(0.120, 0.108, 0.064), 0.026, bag, w)
	for s: float in [-1.0, 1.0]:
		m.band([Vector3(0.080 * s, 0.292, z - 0.076), Vector3(0.080 * s, 0.455, z - 0.076)], [Vector3(0, 0, -1)], 0.007, 0.002, _dark(bag, 1.35), w)
		m.band([Vector3(0.066 * s, 0.455, -0.095), Vector3(0.070 * s, 0.490, -0.03), Vector3(0.072 * s, 0.462, 0.070), Vector3(0.076 * s, 0.37, 0.104), Vector3(0.088 * s, 0.29, 0.085), Vector3(0.108 * s, 0.27, 0.0), Vector3(0.10 * s, 0.27, -0.09)], [Vector3(0, 0.3, -1), Vector3(0, 1, 0), Vector3(0, 0.6, 1), Vector3(0, 0, 1), Vector3(0.6 * s, 0, 1), Vector3(s, 0, 0), Vector3(s, 0, -0.4)], 0.028, 0.012, _dark(bag, 0.9), _w(CHEST))
	m.chip(Vector3(0, 0.262, z - 0.066), Vector3(0.020, 0.013, 0.012), Color("cdb98a"), w)
	m.tube([Vector3(0.062, 0.44, z), Vector3(0.082, 0.56, z - 0.004), Vector3(0.090, 0.605, z - 0.006), Vector3(0.091, 0.61, z - 0.006), Vector3(0.099, 0.655, z - 0.008)], [0.017, 0.017, 0.017, 0.021, 0.013], 6, [Color("e4dcc4"), Color("e4dcc4"), Color("e4dcc4"), Color("6b4636"), Color("6b4636")], w)


# 3 エプロンの店の人：横に大きい。白い頭巾、背中で交差するひもと大きな結び目、まくった袖、おたま
static func _make_shop(m: Mold, tone: int) -> void:
	var d := m.d
	var neck: float = d.neck
	var skin := Color("b8ab72")
	var shirt := Color("8d9aa0") if tone == 0 else Color("a08a72")
	var apron := Color("3b4d66") if tone == 0 else Color("7b3f3a")
	var cord := Color("ddd5c2")
	var cloth := Color("a8503f") if tone == 0 else Color("47637d")
	var pants := Color("55504d")
	var trunk := _w_trunk(d)
	_legs(m, 0.092, 0.068, pants, 0.060, Color("cfc7b5"), Color("d9d3c5"), Color("7d766b"), Vector3(0.072, 0.060, 0.125))
	var body := [[0.285, 0.170, 0.150, 0, 2.2, _dark(pants, 0.75)], [0.350, 0.215, 0.190, 0.006, 2.2, pants], [0.415, 0.226, 0.202, 0.012, 2.2, pants], [0.405, 0.236, 0.210, 0.012, 2.2, _dark(shirt, 0.7)], [0.46, 0.238, 0.214, 0.016, 2.2, shirt], [0.55, 0.234, 0.206, 0.014, 2.2, shirt], [0.66, 0.224, 0.176, 0.0, 2.3, shirt], [0.75, 0.206, 0.142, -0.008, 2.4, shirt], [0.80, 0.142, 0.108, -0.004, 2.2, shirt], [0.825, 0.085, 0.080, 0, 2.0, _dark(shirt, 0.75)]]
	m.turned(body, 12, trunk, true, false)
	# 前掛け：前から横まで回りこむ。後ろは開いて、ひもだけ
	var wrap := [[0.20, 0.236, 0.212, 0.014, 2.2], [0.505, 0.237, 0.211, 0.015, 2.2]]
	m.shell(wrap, -1.9, 1.9, 8, _flat(0.205), _flat(0.505), 2, 0.014, apron, _w_skirt(d, 0.45), 0.016)
	m.shell(body, -0.62, 0.62, 4, _flat(0.48), _flat(0.725), 2, 0.013, apron, trunk)
	m.shell(wrap, -0.45, 0.45, 2, _flat(0.345), _flat(0.435), 1, 0.030, _dark(apron, 1.22), _w_skirt(d, 0.45))
	for s: float in [-1.0, 1.0]:
		_cord(m, body, Vector2(s * 0.52, 0.715), Vector2(s * 0.95, 0.803), 2, 0.030, cord, _w(CHEST), 0.012)
		_cord(m, body, Vector2(s * 0.95, 0.803), Vector2(s * (PI + 0.62), 0.505), 6, 0.032, cord, trunk, 0.012)
	_cord(m, body, Vector2(1.8, 0.505), Vector2(TAU - 1.8, 0.505), 6, 0.034, cord, trunk, 0.014)
	# 結び目
	var k := Vector3(0, 0.505, -0.212)
	var w := _w(FLAP)
	m.chip(k, Vector3(0.021, 0.021, 0.017), _dark(cord, 0.88), w)
	for s: float in [-1.0, 1.0]:
		m.blob(k + Vector3(0.068 * s, 0.012, -0.004), Vector3(0.060, 0.032, 0.018), 6, 3, cord, w, Basis(Vector3(0, 0, 1), 0.32 * s))
		m.band([k + Vector3(0.008 * s, -0.01, -0.004), k + Vector3(0.040 * s, -0.09, -0.018), k + Vector3(0.062 * s, -0.175, -0.010)], [Vector3(0, 0, -1)], 0.030, 0.006, cord, w, 1.3)
	_arms(m, 0.074, 0.058, shirt, _dark(shirt, 0.88), skin, 0.46, 0.064)
	var skull := _skull(d, skin, 2.3, 0.12)
	m.turned(skull, 12, _w(HEAD), false, true)
	_face(m, skull, skin, neck + 0.125, 0.42)
	# 三角の頭巾：後ろに結び目
	_hair(m, skull, func(a: float) -> float: return neck + (0.212 - 0.115 * smoothstep(0.6, 2.4, absf(a))), func(a: float, t: float) -> float: return 0.016 + 0.014 * t + 0.004 * absf(sin(a * 3.0)), 4, 12, cloth, _w(HEAD), 0.86)
	m.shell(skull, -1.9, 1.9, 6, func(a: float) -> float: return neck + (0.200 - 0.115 * smoothstep(0.6, 2.4, absf(a))), func(a: float) -> float: return neck + (0.224 - 0.115 * smoothstep(0.6, 2.4, absf(a))), 1, 0.024, cord, _w(HEAD))
	m.shell(skull, PI - 1.0, PI + 1.0, 4, func(a: float) -> float: return neck + 0.030 + 0.085 * absf(a - PI), _flat(neck + 0.150), 1, 0.014, _dark(cloth, 0.86), _w(HEAD), 0.014)
	var n := Vector3(0, neck + 0.120, -0.180)
	m.blob(n, Vector3(0.024, 0.020, 0.018), 5, 3, _dark(cloth, 0.75), _w(HEAD))
	for s: float in [-1.0, 1.0]:
		m.band([n, n + Vector3(0.050 * s, -0.010, -0.018), n + Vector3(0.088 * s, -0.050, -0.016)], [Vector3(0, 0.3, -1)], 0.036, 0.007, cloth, _w(HEAD), 1.35)
	# おたま（右手）
	var h := Vector3(-float(d.sh.x), float(d.sh.y) - float(d.arm.x) - float(d.arm.y), 0)
	var steel := Color("9a9b9c")
	m.tube([h + Vector3(0, 0.0, -0.06), h + Vector3(0, -0.012, 0.05), h + Vector3(0, -0.030, 0.17)], [0.0085], 5, [Color("6b4a35"), steel, steel], _w(FARM_R))
	m.blob(h + Vector3(0, -0.052, 0.195), Vector3(0.040, 0.028, 0.040), 6, 3, steel, _w(FARM_R))


# 4 ジャージで走っていた人：細い。はち巻きの上で爆発した髪、わきの白線、首のタオル（はしは背中へ）
static func _make_runner(m: Mold, tone: int) -> void:
	var d := m.d
	var neck: float = d.neck
	var skin := Color("b5785c")
	var suit := Color("3f7467") if tone == 0 else Color("7f4458")
	var line := Color("e5e0d3")
	var towel := Color("ebe5d6")
	var hair := Color("4a362d")
	var trunk := _w_trunk(d)
	_legs(m, 0.066, 0.050, suit, 0.066, line, Color("d8d2c5"), Color("a5563c"), Vector3(0.060, 0.055, 0.125))
	var body := [[0.395, 0.108, 0.088, 0, 2.2, _dark(suit, 0.75)], [0.47, 0.128, 0.102, 0, 2.2, suit], [0.520, 0.120, 0.095, 0, 2.2, suit], [0.505, 0.133, 0.106, 0, 2.2, _dark(suit, 0.62)], [0.545, 0.133, 0.106, 0, 2.2, _dark(suit, 0.80)], [0.547, 0.142, 0.112, 0, 2.2, suit], [0.65, 0.142, 0.110, -0.004, 2.3, suit], [0.76, 0.148, 0.104, -0.006, 2.4, suit], [0.825, 0.130, 0.092, -0.004, 2.3, suit], [0.875, 0.072, 0.068, 0, 2.0, suit]]
	m.turned(body, 12, trunk, true, false)
	_cord(m, body, Vector2(1.75, 0.735), Vector2(TAU - 1.75, 0.735), 8, 0.020, line, _w(CHEST), 0.004)      # 背中の白い線
	_arms(m, 0.050, 0.040, suit, _dark(suit, 0.75), skin, 0.84, 0.050)
	var la: float = d.arm.x
	var all: float = la + float(d.arm.y)
	var knee: float = (float(d.hip) + ANKLE) * 0.5
	var hip: float = d.hip
	for i in 2:                                             # そでと脚の、外側の白い線
		var s := 1.0 - 2.0 * i
		var up := UARM_L if i == 0 else UARM_R
		var o := Vector3(float(d.sh.x) * s, d.sh.y, 0)
		m.band([o + Vector3(0.044 * s, 0.022, 0), o + Vector3(0.046 * s, -la * 0.5, 0), o + Vector3(0.043 * s, -la, 0), o + Vector3(0.040 * s, -all * 0.76, 0)], [Vector3(s, 0, 0)], 0.026, 0.006, line, _w2(up + 1, up, o.y - la - 0.035, o.y - la + 0.035))
		var tup := THIGH_L if i == 0 else THIGH_R
		var x: float = float(d.fx) * s
		m.band([Vector3(x + 0.050 * s, hip + 0.02, 0), Vector3(x + 0.064 * s, hip - 0.055, 0), Vector3(x + 0.056 * s, knee, 0.003), Vector3(x + 0.052 * s, 0.075, 0)], [Vector3(s, 0, 0)], 0.026, 0.005, line, _w2(tup + 1, tup, knee - 0.035, knee + 0.035))
	var skull := _skull(d, skin, 2.2, 0.0)
	m.turned(skull, 12, _w(HEAD), false, true)
	_face(m, skull, skin, neck + 0.120, 0.42)
	# はち巻きと、その上下の髪
	_hair(m, skull, func(a: float) -> float: return neck + (0.200 if absf(a) < 0.8 else 0.070 + 0.02 * absf(sin(a * 4.0))), func(a: float, _t: float) -> float: return 0.016 + 0.006 * absf(sin(a * 5.0)), 4, 12, hair, _w(HEAD))
	m.shell(skull, 0.0, TAU, 12, func(a: float) -> float: return neck + 0.178 - 0.012 * cos(a), func(a: float) -> float: return neck + 0.214 - 0.012 * cos(a), 1, 0.024, Color("b5503f") if tone == 0 else Color("d6b65a"), _w(HEAD))
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var wild := 0.62 if i % 2 == 0 else 0.80
		var root := Vector3(sin(a) * 0.070, neck + 0.225, cos(a) * 0.070)
		var dir := Vector3(sin(a) * wild, 1.0, cos(a) * wild - 0.18).normalized()
		m.tube([root - dir * 0.03, root + dir * 0.040, root + dir * (0.100 + 0.022 * (i % 3))], [0.050, 0.048, 0.006], 5, [_dark(hair, 0.85), hair, _dark(hair, 1.15)], _w(HEAD))
	# タオル：首に巻いて、はしを左の肩から背中へ
	var ring := []
	for i in 9:
		var a := lerpf(0.35, TAU - 0.35, i / 8.0)
		ring.append(Vector3(sin(a) * 0.100, 0.878 + 0.012 * cos(a), cos(a) * 0.088 - 0.004))
	m.tube(ring, [0.026, 0.034, 0.036, 0.036, 0.036, 0.036, 0.036, 0.034, 0.026], 5, [towel], _w(CHEST))
	var fw := func(p: Vector3) -> Array:
		var t := 1.0 - smoothstep(0.80, 0.88, p.y)
		return [CHEST, 1.0 - t, FLAP, t]
	m.band([Vector3(0.080, 0.895, -0.075), Vector3(0.086, 0.862, -0.122), Vector3(0.088, 0.75, -0.132), Vector3(0.090, 0.632, -0.128)], [Vector3(0, 1, -0.5), Vector3(0, 0.3, -1), Vector3(0, 0, -1), Vector3(0, 0, -1)], 0.088, 0.011, towel, fw)
	m.band([Vector3(0.050, 0.662, -0.140), Vector3(0.130, 0.662, -0.140)], [Vector3(0, 0, -1)], 0.014, 0.003, Color("6f8fa0"), _w(FLAP))
	m.band([Vector3(-0.036, 0.885, 0.080), Vector3(-0.050, 0.80, 0.108), Vector3(-0.052, 0.715, 0.112)], [Vector3(0, 0.4, 1), Vector3(0, 0, 1), Vector3(0, 0, 1)], 0.066, 0.012, towel, _w(CHEST))


# 5 配達の人：角ばった体。帽子、肩の色ちがいの上着、光る帯、わきに抱えた段ボール箱
static func _make_courier(m: Mold, tone: int) -> void:
	var d := m.d
	var neck: float = d.neck
	var skin := Color("9daab0")
	var coat := Color("a2673d") if tone == 0 else Color("56704f")
	var yoke := _dark(coat, 0.66)
	var pants := Color("4a453f")
	var trunk := _w_trunk(d)
	_legs(m, 0.076, 0.060, pants, 0.060, Color("cfc7b5"), Color("453b36"), Color("26211f"), Vector3(0.067, 0.060, 0.125))
	var body := [[0.345, 0.130, 0.105, 0, 2.6, _dark(pants, 0.75)], [0.425, 0.160, 0.126, 0, 2.6, pants], [0.470, 0.156, 0.122, 0, 2.6, pants], [0.448, 0.172, 0.136, 0, 2.7, _dark(coat, 0.62)], [0.490, 0.170, 0.134, 0, 2.7, _dark(coat, 0.85)], [0.492, 0.177, 0.140, 0, 2.7, coat], [0.60, 0.177, 0.136, 0, 2.8, coat], [0.680, 0.178, 0.128, -0.004, 2.9, coat], [0.681, 0.180, 0.130, -0.004, 2.9, yoke], [0.755, 0.172, 0.116, -0.006, 2.8, yoke], [0.808, 0.122, 0.092, -0.004, 2.4, yoke], [0.840, 0.080, 0.076, 0, 2.1, yoke]]
	m.turned(body, 12, trunk, true, false)
	_cord(m, body, Vector2(0.0, 0.585), Vector2(TAU, 0.585), 12, 0.030, Color("d9d6c4"), trunk, 0.005)
	m.shell([[0.80, 0.100, 0.086, 0, 2.2], [0.88, 0.090, 0.082, 0, 2.2]], 0.5, TAU - 0.5, 10, _flat(0.806), _flat(0.868), 1, 0.012, coat, _w(CHEST), 0.012)
	_arms(m, 0.060, 0.050, coat, yoke, skin, 0.82, 0.055)
	m.box(Vector3(-0.115, 0.440, -0.128), Vector3(0.046, 0.042, 0.026), 0.012, Color("3f3a38"), _w(FLAP))      # 腰の小物入れ
	var skull := _skull(d, skin, 2.9, 0.04)
	m.turned(skull, 12, _w(HEAD), false, true)
	_face(m, skull, skin, neck + 0.115, 0.44)
	_hair(m, skull, func(a: float) -> float: return neck + (0.19 if absf(a) < 1.1 else 0.070), func(a: float, _t: float) -> float: return 0.014 + 0.006 * absf(sin(a * 4.0)), 2, 12, Color("6b5a48"), _w(HEAD), 0.8, neck + 0.200)
	# 帽子：山は前が高い。後ろは、留め具の所が半月に開いている
	_hair(m, skull, func(a: float) -> float: return neck + 0.186 - 0.010 * cos(a), func(a: float, t: float) -> float: return 0.022 + 0.030 * smoothstep(0.0, 0.7, t) * (1.0 + 0.45 * cos(a)), 4, 12, coat, _w(HEAD), 0.8)
	_brim(m, skull, neck + 0.190, 0.092, 1.15, yoke, 0.022)
	m.shell(skull, PI - 0.55, PI + 0.55, 4, _flat(neck + 0.190), func(a: float) -> float: return neck + 0.236 - 0.10 * (a - PI) * (a - PI), 1, 0.030, _dark(coat, 0.5), _w(HEAD))
	m.shell(skull, -0.42, 0.42, 4, _flat(neck + 0.212), _flat(neck + 0.258), 1, 0.044, Color("e0d9c6"), _w(HEAD))
	# 荷物
	var w := _w(PROP)
	var card := Color("b88f60")
	m.box(Vector3.ZERO, Vector3(0.080, 0.112, 0.150), 0.005, card, w)
	m.chip(Vector3.ZERO, Vector3(0.0815, 0.1135, 0.024), Color("d6c49a"), w)
	m.chip(Vector3(0.0805, 0.040, 0.092), Vector3(0.003, 0.034, 0.038), Color("e8e3d6"), w)


# 6 杖のおじいちゃん：腰が曲がっている。てっぺんは毛が無く、耳から後ろに白い毛。毛糸のベスト、腰の手ぬぐい、杖
static func _make_grandpa(m: Mold, tone: int) -> void:
	var d := m.d
	var neck: float = d.neck
	var skin := Color("c3b094")
	var vest := Color("7a5a3e") if tone == 0 else Color("56677a")
	var shirt := Color("cdc7b6")
	var pants := Color("6b675e") if tone == 0 else Color("5a5348")
	var trunk := _w_trunk(d)
	_legs(m, 0.070, 0.058, pants, 0.060, Color("cfc7b5"), Color("5c4636"), Color("2f2621"), Vector3(0.060, 0.053, 0.111))
	var body := [[0.285, 0.115, 0.100, 0, 2.2, _dark(pants, 0.75)], [0.365, 0.146, 0.124, 0, 2.2, pants], [0.430, 0.142, 0.120, 0, 2.2, pants], [0.405, 0.153, 0.132, 0, 2.2, _dark(vest, 0.55)], [0.440, 0.153, 0.132, 0, 2.2, _dark(vest, 0.74)], [0.442, 0.160, 0.138, -0.002, 2.2, vest], [0.54, 0.160, 0.136, -0.012, 2.2, vest], [0.64, 0.150, 0.126, -0.018, 2.3, vest], [0.700, 0.124, 0.104, -0.012, 2.3, vest], [0.728, 0.088, 0.082, -0.004, 2.1, _dark(vest, 0.8)], [0.755, 0.064, 0.062, 0, 2.0, shirt]]
	m.turned(body, 12, trunk, true, false)
	for y: float in [0.520, 0.600]:                          # ベストの編み目：背中の横じま
		_cord(m, body, Vector2(1.55, y), Vector2(TAU - 1.55, y), 6, 0.016, _dark(vest, 1.38), trunk, 0.003)
	m.shell([[0.71, 0.094, 0.086, 0, 2.1], [0.78, 0.078, 0.074, 0, 2.1]], 0.4, TAU - 0.4, 10, _flat(0.712), _flat(0.768), 1, 0.010, shirt, _w(CHEST), 0.016)
	_arms(m, 0.052, 0.044, shirt, _dark(shirt, 0.85), skin, 0.80, 0.052)
	var sy: float = d.sh.y
	for s: float in [-1.0, 1.0]:                             # ベストのそで口
		m.turned([[sy - 0.052, 0.060, 0.060, 0, 2.0, _dark(vest, 0.7)], [sy - 0.02, 0.064, 0.064, 0, 2.0, _dark(vest, 0.8)], [sy + 0.028, 0.040, 0.044, 0, 2.0, vest]], 7, _w(UARM_L if s > 0.0 else UARM_R), true, true, float(d.sh.x) * s)
	# 腰の手ぬぐい
	m.band([Vector3(-0.092, 0.438, -0.122), Vector3(-0.098, 0.37, -0.148), Vector3(-0.100, 0.275, -0.146)], [Vector3(0, 0, -1)], 0.072, 0.006, Color("dcd7c9"), _w(FLAP), 1.1)
	m.band([Vector3(-0.134, 0.305, -0.153), Vector3(-0.064, 0.305, -0.153)], [Vector3(0, 0, -1)], 0.014, 0.002, Color("5f7f96"), _w(FLAP))
	var skull := _skull(d, skin, 2.15, 0.03)
	m.turned(skull, 12, _w(HEAD), false, true)
	_face(m, skull, skin, neck + 0.130, 0.40)
	var white := Color("e6e2d8")
	_hair(m, skull, func(a: float) -> float: return neck + (0.180 if absf(a) < 1.1 else (0.115 if absf(a) < 1.6 else 0.050)), func(a: float, t: float) -> float: return -0.008 if absf(a) < 1.1 else 0.012 + 0.020 * sin(t * PI) + 0.008 * absf(sin(a * 4.0)), 3, 12, white, _w(HEAD), 0.85, neck + 0.205)
	for s: float in [-1.0, 1.0]:                             # 耳の上で跳ねた毛
		m.blob(Mold.on(skull, neck + 0.150, s * 1.72, 0.020), Vector3(0.036, 0.030, 0.050), 5, 3, white, _w(HEAD), Basis(Vector3(0, 0, 1), 0.7 * s))
	for i in 3:                                              # てっぺんの 3 本
		var x := (i - 1) * 0.022
		m.tube([Vector3(x * 0.6, neck + 0.300, -0.01), Vector3(x * 1.6, neck + 0.345, -0.03), Vector3(x * 3.0, neck + 0.358, -0.062)], [0.0055, 0.0045, 0.002], 4, [white], _w(HEAD))
	# 杖
	var w := _w(PROP)
	var wood := Color("6d4a30")
	m.tube([Vector3(0, -CANE, 0), Vector3(0, -CANE + 0.03, 0), Vector3(0, -CANE + 0.031, 0), Vector3(0, -0.01, 0)], [0.014, 0.014, 0.011, 0.012], 6, [Color("2f2a28"), Color("2f2a28"), wood, wood], w)
	m.tube([Vector3(0, -0.012, -0.058), Vector3(0, 0.008, -0.035), Vector3(0, 0.012, 0.01), Vector3(0, 0.002, 0.058)], [0.011, 0.016, 0.016, 0.012], 6, [_dark(wood, 0.85)], w)


# 7 ネギの買い物袋の主婦：大きなパーマ、下ぶくれの体、ひざ丈のスカート、サンダル、袋から飛び出したネギ
static func _make_mother(m: Mold, tone: int) -> void:
	var d := m.d
	var neck: float = d.neck
	var skin := Color("c9a09c")
	var top := Color("b36a55") if tone == 0 else Color("6d8a8d")
	var skirt := Color("5d684f") if tone == 0 else Color("6a566a")
	var hair := Color("6b433b") if tone == 0 else Color("3f3843")
	var apron := Color("e3dccb")
	var trunk := _w_trunk(d)
	_legs(m, 0.066, 0.056, _dark(skin, 0.9), 0.060, skin, Color("a9685c") if tone == 0 else Color("8a7a5c"), Color("4c3d38"), Vector3(0.060, 0.048, 0.109))
	var cone := [[0.235, 0.14, 0.12, 0, 2.0, _dark(skirt, 0.4)], [0.205, 0.232, 0.200, -0.006, 2.0, _dark(skirt, 0.78)], [0.28, 0.226, 0.194, -0.012, 2.0, skirt], [0.37, 0.206, 0.180, -0.016, 2.1, skirt], [0.47, 0.150, 0.132, -0.004, 2.1, skirt], [0.52, 0.135, 0.118, 0, 2.1, skirt]]
	m.turned(cone, 12, _w_skirt(d, 0.66), true, false)
	var body := [[0.470, 0.135, 0.115, 0, 2.1, _dark(top, 0.5)], [0.452, 0.172, 0.150, -0.006, 2.1, _dark(top, 0.75)], [0.495, 0.156, 0.134, -0.002, 2.1, top], [0.57, 0.150, 0.128, 0, 2.2, top], [0.66, 0.154, 0.128, 0.0, 2.2, top], [0.725, 0.136, 0.106, -0.004, 2.3, top], [0.780, 0.072, 0.070, 0, 2.0, _dark(top, 0.85)]]
	m.turned(body, 12, trunk, true, false)
	# 前掛け：後ろは、腰のひもと結び目
	m.shell(cone.slice(1), -1.0, 1.0, 7, _flat(0.235), _flat(0.465), 2, 0.010, apron, _w_skirt(d, 0.66), 0.006)
	_cord(m, body, Vector2(0.0, 0.505), Vector2(TAU, 0.505), 10, 0.030, apron, trunk, 0.008)
	var k := Vector3(0, 0.505, -0.142)
	for s: float in [-1.0, 1.0]:
		m.blob(k + Vector3(0.042 * s, 0.006, -0.004), Vector3(0.040, 0.022, 0.013), 5, 3, apron, _w(FLAP), Basis(Vector3(0, 0, 1), 0.3 * s))
		m.band([k + Vector3(0.006 * s, 0, -0.004), k + Vector3(0.026 * s, -0.07, -0.036), k + Vector3(0.040 * s, -0.150, -0.066)], [Vector3(0, 0, -1)], 0.022, 0.005, apron, _w(FLAP), 1.3)
	_arms(m, 0.056, 0.048, top, _dark(top, 0.8), skin, 0.56, 0.052)
	var skull := _skull(d, skin, 2.15, 0.12)
	m.turned(skull, 12, _w(HEAD), false, true)
	_face(m, skull, skin, neck + 0.110, 0.42)
	_hair(m, skull, func(a: float) -> float: return neck + (0.185 if absf(a) < 0.75 else (0.10 if absf(a) < 1.3 else 0.040)), func(a: float, t: float) -> float:
		var curl := cos(a * 7.0) * cos(t * 5.0 * PI)              # 1 点おきに出っぱる：くるくるの毛
		return 0.052 + 0.024 * absf(sin(a)) * (1.0 - 0.5 * t) + 0.024 * curl, 5, 14, hair, _w(HEAD), 0.78)
	# 買い物袋とネギ
	var w := _w(PROP)
	var bag := Color("ded6c2")
	m.turned([[-0.300, 0.052, 0.080, 0, 2.8, _dark(bag, 0.75)], [-0.285, 0.066, 0.100, 0, 2.8, _dark(bag, 0.9)], [-0.200, 0.070, 0.112, 0, 2.6, bag], [-0.120, 0.052, 0.096, 0, 2.4, bag], [-0.105, 0.046, 0.090, 0, 2.4, _dark(bag, 0.9)], [-0.125, 0.036, 0.078, 0, 2.4, _dark(bag, 0.45)]], 8, w)
	for s: float in [-1.0, 1.0]:
		m.band([Vector3(0, -0.115, 0.066 * s), Vector3(0, -0.03, 0.024 * s), Vector3(0, 0.004, 0.0)], [Vector3(0, 0.2, s)], 0.026, 0.005, _dark(bag, 0.88), w)
	var white := Color("e9e6d6")
	var green := Color("6f9150")
	for i in 2:
		var o := Vector3(0.008 - 0.022 * i, -0.17, -0.052 + 0.012 * i)
		var go := Vector3(0.05 + 0.03 * i, 0.30 - 0.03 * i, -0.125 + 0.02 * i)
		m.tube([o, o + go * 0.62, o + go * 0.64, o + go], [0.017, 0.017, 0.018, 0.020], 5, [white, white, green, green], w)
		m.tube([o + go * 0.97, o + go * 1.24 + Vector3(0.02, 0, -0.02), o + go * 1.36 + Vector3(0.055, -0.03, -0.055)], [0.019, 0.015, 0.003], 4, [green, _dark(green, 0.9)], w)
		m.tube([o + go * 0.97, o + go * 1.30 + Vector3(-0.03, 0, 0.0), o + go * 1.52 + Vector3(-0.050, 0, 0.012)], [0.017, 0.013, 0.003], 4, [_dark(green, 1.08), green], w)
