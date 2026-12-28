extends Node
## 仕掛け（連鎖して動く装置の部品）。滑車・押しボタン・点火トーチ・目覚まし時計・びっくりパンチが、仕掛けワゴン（features/rig_wagon.gd）に掛けてある。
## 本番は、役者をやりながら裏方をやるので、手が足りない。だから、カチンコが鳴ったら勝手に動く仕掛けを、準備のうちに組んでおく。
## 数字やキーで決めず、ゲームの中の物をつなぐ・切る・燃やす。組み合わせ方は決めない（プレイヤーが考える）。
##   ・結ぶ：ロープの束を持って、物・壁・柱・手すりを見て F で端を結ぶ。もう一方の物を見て F で結ぶ（そのときの長さで張る）。
##     途中で滑車を見て F なら、ロープは滑車に掛かって向きを変える（何個でも）。床には結ばない。
##     結んだロープは、引っぱるだけ（押さない）：重りをぶら下げる・台車を引く・倒れる物を支える。
##     束を持って、結んだロープを見て F でほどく（束に巻き戻る）。束の長さは、荷台のロープ・導火線と同じ1本（bomb_kit.gd の stock）
##     ロープは、物や壁の角に掛かる・たるむと垂れて床に寝る・切れるとはねて落ちる（道すじと形は rope_works.gd）
##   ・つかむ：手ぶらで、結んだロープを見て左クリック（features/rope_hands.gd）。歩けば引ける。物を見て F で、つかんだ所を結ぶ。
##     結び目のそばをつかむと、ほどけて、端を持つ。どこにも結んでいない端の番号は −1（rope_works.gd の FREE）
##   ・火：手ぶらで、結んだロープを見て F で火を付ける。少しして、そこで焼き切れる（重りが落ちる・引かれていた物が走り出す）。
##     燃えている導火線の先・燃えているロープ・点火トーチの炎が触れても、火が移る。爆発のそばのロープは、その場で切れる。はさみでも切れる
##   ・滑車（クランプ付き）：持って、壁・柱・物を見て F で、そこに留める（物に留めたら、その物と一緒に動く）。留めた滑車を見て F で外す
##   ・合図：鳴る物（押しボタン・目覚まし時計・仕掛けワゴン）から、だいだいのケーブルでつないだ装置へ、合図が走る（ケーブルの中を、こぶが進む。
##     着くまで SIGNAL_SPEED ぶん待つ）。つなぐ：鳴る物を持って装置を見て F（装置を持って鳴る物を見ても同じ。もう一度で外す）
##     装置は DEVICES：点火トーチ・目覚まし時計（針が動き出す）・びっくりパンチ・ライト（点く・消える）・送風機・爆弾（すぐ爆発する）
##   ・仕掛けワゴン：カチンコが鳴ると、つないだ装置へ合図が出る（rig_wagon.gd）。試しに動かす・元へ戻すのは rig_run.gd
##   ・押しボタン：上に物が載る・落ちてくる・人が踏む・手ぶらで F・パンチが当たる、で鳴る
##   ・びっくりパンチ：合図が来ると、箱からげんこつが飛び出して、正面（＋Z）の物・人を突き飛ばす。動かせない物を殴ると、箱の方が後ろへ飛ぶ
##   ・点火トーチ：合図が来ると（手ぶらで F でも）、先から数秒、本物の炎が出る。炎の先にある、結んだロープ・導火線の先・
##     こぼれた火薬・爆弾の口に火が移る
##   ・送風機（廃材置き場の大型送風機）：手ぶらで F で回す・止める。押しボタン・目覚まし時計とケーブルでつなぐと、鳴ったときに回る
##     （FAN_SEC 秒）。正面（＋Z）へ風が出て、軽い物を押し、風の筋が見える。名場面の「風を受ける」場面で使う（production_beats.gd の wind）
##   ・目覚まし時計：手ぶらで F を押すたびに、ねじを巻く（巻くほど長く。文字盤の赤い針が、残りを指す）。針が上に戻ると鳴って、
##     ケーブルでつないだ装置が動く。ケーブルで合図をもらうようにつないであれば、合図が来るまで針は止まって待つ（つないでいなければ、巻いたらすぐ動く）
##   ・ハーネス（features/harness.gd）：人に着ける帯。ロープの端をハーネスに結ぶと、着けた人が引かれる（吊り上がる・ぶら下がる）
##   ・吊りクレーン（features/crane_tower.gd）：腕と塔に付いた滑車にも、ロープを掛けられる（通り道の番号が負の数）
## 決めるのはホスト。ロープの張り（引く力）は、ホストが毎コマ計算する（ハーネスを着けた人の体だけは、その人の画面でも同じ式で引く）。
## 結び目・長さ・燃えている所・留めた滑車・ケーブル・炎は、"rig" の合図で全員へ配る（本番中は記録にも残り、見返しでも焼き切れる・鳴る・燃える）
## 何段続けて動いたかは、合図と一緒に「段」を渡して数える（rig_run.gd の step。鳴らした人の手は 0 段目）
const Prop := preload("res://scripts/prop.gd")
const VfxFire := preload("res://vfx/vfx_fire.gd")
const PropShapes := preload("res://scripts/prop_shapes.gd")
const Wagon := preload("res://scripts/features/rig_wagon.gd")
const Works := preload("res://scripts/rope_works.gd")

const CREW_LAYER := 1 << 11
const CABLE_COLOR := Color("f07a24")                 # ケーブルの色（部品のコンセントと同じ、だいだい）
const CABLE_R := 0.017
const KNOT := 0.02                                   # 結ぶときに足す、ゆるみ
const BURN_SEC := 1.6                                # 火が付いてから、焼き切れるまで
const FLAME_SEC := 3.0                               # 点火トーチの炎が出ている長さ
const FLAME_REACH := 0.45                            # 炎の先から、これだけの所まで火が移る
const SPREAD := 0.1                                  # 燃えている所・導火線の先から、これだけの所まで火が移る
const BLAST_CUT := 1.6                               # 爆発（力1）で、その場で切れるロープの距離
const AIM := 0.08                                    # 結んだロープを狙う太さ（視線からの離れ）
const PART_AIM := 0.22                               # 滑車・ボタン・トーチを狙う太さ
const SIGNAL_SPEED := 9.0                            # 合図がケーブルを走る速さ（m/秒。目で追える速さ）
const SIGNAL_MIN := 0.18                             # 合図が着くまでの、短い方の限り（秒）
const SIGNAL_MAX := 1.1                              # 　〃　　　　　　　、長い方の限り
const BETA := 0.25                                   # ロープの伸びを、1コマにこれだけの割合で戻す
const MAX_PULL := 40.0                               # 1コマに加える引きの上限（N・s）
const PRESS_MASS := 0.3                              # ボタンを押せる、いちばん軽い物（kg）
const PRESS_GAP := 0.5                               # 押してから、次に押せるまで（秒）
const REEL_SPEED := 1.1                              # たぐって張る速さ（m/秒）
const HAND_MASS := 22.0                              # ロープをつかんで立っている人の、踏んばる重さ（kg）。宙に浮くと、ハーネスと同じ PERSON_MASS
const HAND_GRIP := 0.2                               # 立っている人が、1コマにこれより弱い横の引きには動かない（m/秒）
const HAND_PULL := 12.0                              # 手で引ける力の上限（1コマの N・s。70kg くらいまで持ち上がる）
const HAND_GIVE := 0.45                              # 参加者の画面：つかんで歩くとき、ロープがこれだけ伸びるまでは足を止めない（物が遅れてついて来る分）
const HAND_BETA := 0.07                              # 手で引くときは、伸びをゆっくり戻す（つかんだ瞬間に、重りが跳ね上がらない）
const HAND_JAM := 0.35                               # 手は、滑車（ロープの次の点）に、これより近くへは引き寄せられない
const GUEST_LAG := 0.6                               # 参加者の体が、ロープの先からこれより遅れたら「ついて来ていない」（つかえている）
# 部品（仕掛けワゴンの掛け場所の順。rig_wagon.gd の SLOTS）
const KIT := ["pulley", "pulley", "buzzer", "buzzer", "igniter", "igniter", "timer", "punch", "punch"]
# 部品の作り方 [ラベル, 素材（assets/production/rig）, 重さ]
const PARTS := {
	"pulley": ["滑車", "rig_pulley", 1.2],
	"buzzer": ["押しボタン", "rig_button", 1.5],
	"igniter": ["点火トーチ", "rig_torch", 0.8],
	"timer": ["目覚まし時計", "rig_timer", 1.0],
	"punch": ["びっくりパンチ", "rig_punch", 6.0],
}
const TRIGGERS := ["buzzer", "timer", "rig_wagon"]   # 鳴ると、ケーブルでつないだ装置へ合図が出る物
const DEVICES := ["igniter", "timer", "punch", "spot", "scrap_fan"]      # 合図が来ると動く装置（ほかに、爆弾）
const FAN_KIND := "scrap_fan"                        # 送風機（production_scrap.gd の大型送風機）
const FAN_SEC := 12.0                                # ケーブルの合図で回る秒数（手ぶらの F は、止めるまで回る）
const WIND_REACH := 7.5                              # 風の届く距離
const WIND_CONE := 0.5                               # 風の広がり（ラジアン。正面からこの角度の内側）
const FAN_PUSH := 10.0                               # 風が軽い物（4kg まで）を押す力
const FAN_SAIL := 6.0                                # 面の広い物ほど、強く押される（段ボールの街は、すべって飛んでいく）
const WIND_STEP := 5.0                               # 目覚まし時計：F 1回で巻ける秒数
const WIND_MAX := 60.0                               # 目覚まし時計：巻ける上限（針が1周）
const WHEEL_AT := Vector3(0, 0.12, 0)                # 滑車の車の中心（物から見た位置）。ロープはここを通る
const CLAMP_AT := Vector3(-0.14, 0.32, 0)            # 滑車のクランプの口（物から見た位置。−X を向く）
const PULLEY_TALL := 0.52
const TORCH_HEAD := Vector3(0, 0.62, 0)              # トーチの炎が出る所
# びっくりパンチ：げんこつは +Z へ飛ぶ
const GLOVE_AT := Vector3(0, 0.27, 0.20)             # げんこつの付け根（Glove の支点）
const GLOVE_TIP := 0.28                              # 付け根から、げんこつの先まで
const PUNCH_REACH := 0.9                             # 飛び出す長さ
const PUNCH_WIND := 0.16                             # 溜め（いったん引っ込む）
const PUNCH_OUT := 0.07                              # 伸びきるまで
const PUNCH_HOLD := 0.22                             # 伸びたまま、びよんと震える
const PUNCH_BACK := 0.75                             # ゆっくり戻る
const PUNCH_SPEED := 6.5                             # 殴られた軽い物が飛ぶ速さ（m/秒）
const PLUGS := {                                     # ケーブルの差し込み口（物から見た位置）
	"buzzer": Vector3(0, 0.033, -0.19), "timer": Vector3(0, 0.095, -0.09), "igniter": Vector3(0.065, 0.395, -0.103),
	"punch": Vector3(0, 0.12, -0.26), "rig_wagon": Vector3(0, 0.72, 0.36), "spot": Vector3(0, 0.12, 0.1), "scrap_fan": Vector3(0, 0.1, -0.2),
}
const PUNCH_FORCE := 95.0                            # 1発の勢い（N・s）。重い物ほど動かない
const PUNCH_FULL := 0.45                             # 伸びきる所から、これだけ手前までは、勢いがそのまま乗る
const PUNCH_WEAK := 0.16                             # 伸びきった所での、勢いの割合
const SHOVE_SEC := 0.12                              # 当たってから、げんこつが押し続ける時間（上に物が載っていても、だるま落としのように抜ける）

var game: Node
var parts: Array = []                                # 備品（物）
var rows: Dictionary = {}                            # 結んだロープ：番号 → {a, b, via, len, fire, burn, cut, …}
var holds: Dictionary = {}                           # ロープをつかんでいる人 → [線の名前, 端 a からの道のり, 手前にある滑車の数]（features/rope_hands.gd）
var works: Works                                     # 道すじ・形・見た目
var pending: Dictionary = {}                         # 結んでいる途中（参加者のID → {a, via}）
var mounts: Dictionary = {}                          # 留めた滑車：物のID → [留めた先の物のID（0＝壁など）, 留めた先から見た置き方]
var wires: Dictionary = {}                           # ケーブル：ボタンの物のID → [装置の物のID, ...]
var flames: Dictionary = {}                          # 炎が出ているトーチ：物のID → 残り秒
var timers: Dictionary = {}                          # 巻いてある目覚まし時計：物のID → 鳴るまでの残り秒
var ticking: Dictionary = {}                         # 合図をもらって、針が動いている時計：物のID → 何段目か
var _signals: Array = []                             # ホスト：ケーブルを走っている合図 [装置の物のID, 着くまでの秒, 何段目か]
var _punching: Dictionary = {}                       # ホスト：溜めているパンチ（物のID → 飛び出すまでの秒）
var _shoving: Array = []                             # ホスト：げんこつが押している物 [物, 向き, 速さ, 残り秒]
var _cool: Dictionary = {}                           # ホスト：次に打てるまでの秒（パンチ）
var _spot_was: Dictionary = {}                       # ホスト：合図で消したライトの、もとの明るさ
var fans: Dictionary = {}                            # 回っている送風機：物のID → 残り秒（負＝止めるまで回る）
var rang: Dictionary = {}                            # ホスト：鳴った押しボタン・時計（物のID → テイクの時刻）。採点が見る（production_beats.gd の ring）
var _gusts: Dictionary = {}                          # 送風機の物のID → 風の筋（粒）
var _next := 1
var _pressed: Dictionary = {}                        # ホスト：ボタンが押されているか（物のID → 次に押せるまでの秒。負＝離れている）
var _rolling: Dictionary = {}                        # ホスト：引かれて転がしている台車（物のID → [元の摩擦, 残り秒]）
var _before_take := {}
var _live := {}
var _playback := false
var _send_t := 0.0
var _dirty := false
var _was_held := false                               # ホスト：前のコマで、場転でフィルムを止めていたか
var _hz: Node                                        # ハーネス（features/harness.gd）。無ければ null
var _cz: Node                                        # 吊りクレーン（features/crane_tower.gd）。無ければ null
var _guests: Dictionary = {}                         # ホスト：ロープの端にいる参加者の、ロープに沿った速さの見積もり（張りの名前 → {端の番号: 速さ}）
# 見た目
var _cables: MultiMeshInstance3D
var _sparks: Dictionary = {}                         # ロープの番号 → 火花
var _fx: Dictionary = {}                             # トーチの物のID → 炎
var _pulses: Array = []                              # ケーブルの中を走る、こぶ [鳴った物, 装置, 進んだ秒, 着くまでの秒]
var _paths: Dictionary = {}                          # ケーブルの道すじの控え（"鳴る物:装置" → [端, 端, 点の列]）
var _gloves: Dictionary = {}                         # 飛び出しているげんこつ（物のID → [始まってからの秒, 届く長さ]）
var _lit: Dictionary = {}                            # 光っているボタンの輪（物のID → 残り秒）
var _shake: Dictionary = {}                          # 鳴っている時計（物のID → 残り秒）
var _arms: MultiMeshInstance3D                       # パンチの、伸び縮みする腕（ひし形の柵）
var _lumps: MultiMeshInstance3D
var _mark: MeshInstance3D


func setup() -> void:
	for i in KIT.size():
		var at: Transform3D = Wagon.home() * Wagon.slot_at(i)
		parts.append(spawn_part(KIT[i], at.origin, at.basis.get_euler().y))
	works = Works.new()
	works.name = "RopeWorks"
	works.rig = self
	works.game = game
	add_child(works)
	_cables = _tubes(CABLE_COLOR, CABLE_R, 0.0)
	_lumps = _tubes(Color("ffd23f"), CABLE_R, 1.6)
	_arms = _tubes(Color("9aa3b5"), 0.013, 0.0)
	# 狙った所の目印（制作班にだけ見える）
	_mark = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.05
	ring.outer_radius = 0.07
	ring.rings = 12
	ring.ring_segments = 6
	_mark.mesh = ring
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.6, 1.0, 0.75)
	mat.no_depth_test = true
	_mark.material_override = mat
	_mark.layers = CREW_LAYER
	_mark.visible = false
	add_child(_mark)
	if Net.is_host() and game.production != null:
		for p: RigidBody3D in parts:
			game.production._home_layout[p.pid] = p.get_state()


# 部品を1つ作る（全員の画面で、同じ順に。物のIDがそろう）。事務所の見本（features/rig_sample.gd）も、ここで作る
func spawn_part(kind: String, pos: Vector3, yaw: float) -> RigidBody3D:
	return game.stage._register(build_part(game.stage, kind), pos, yaw)


# 部品の体（見た目と当たり判定）だけを作る（登録はしない。当たり判定の確認でも使う）
static func build_part(stage: Node3D, kind: String) -> RigidBody3D:
	var spec: Array = PARTS[kind]
	var p: RigidBody3D = Prop.new()
	p.kind = kind
	p.label = str(spec[0])
	p.mass = float(spec[2])
	var root: Node3D = (load("res://assets/production/rig/%s.glb" % spec[1]) as PackedScene).instantiate()
	p.visual = root
	p.add_child(root)
	var box: AABB = stage.merged_aabb(root)
	p.center = box.get_center()
	p.half = box.size * 0.5
	p.hold_min = maxf(1.1, p.half.z + 0.95)
	PropShapes.build(p, kind)
	return p


func _tubes(color: Color, radius: float, glow: float) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = 1.0
	tube.radial_segments = 6
	tube.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	tube.material = mat
	mm.mesh = tube
	mm.instance_count = 1024
	mm.visible_instance_count = 0
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-600, -100, -600), Vector3(1200, 300, 1200))
	mmi.top_level = true
	add_child(mmi)
	return mmi


# ---- 場所の計算 ----

func _prop(pid: int) -> RigidBody3D:
	var p: Variant = game.props.get(pid)
	return p if p is RigidBody3D and not p.absent else null


# ロープの端の場所。端は [物のID（0＝壁など、−1＝どこにも結んでいない）, 物から見た位置（0なら世界の位置）]
func _end_at(end: Array) -> Vector3:
	var pid := int(end[0])
	if pid <= 0:
		return end[1]
	if _worn(pid):
		return _hz.attach_at(pid)          # 着けているハーネス：その人の背中の輪
	var p := _prop(pid)
	return p.global_transform * (end[1] as Vector3) if p != null else end[1]


func _harness() -> Node:
	if _hz == null and game != null and game.get("hooks") != null:
		_hz = game.hooks.feature("harness")
	return _hz


# その物は、誰かが着けているハーネスか
func _worn(pid: int) -> bool:
	var hz := _harness()
	return pid != 0 and hz != null and (hz.worn as Dictionary).has(pid)


func _crane() -> Node:
	if _cz == null and game != null and game.get("hooks") != null:
		_cz = game.hooks.feature("crane_tower")
	return _cz


# 視線の先にある、吊りクレーンの滑車（通り道の番号。負の数）。見ていなければ 0
func _aim_guide(me: Node) -> int:
	var cz := _crane()
	var view := _view(me)
	if cz == null or view.is_empty():
		return 0
	var best := 0
	var best_off := INF
	for p: RigidBody3D in cz.cranes:
		if p.absent or p.pid == me.held:
			continue
		for k in (cz.GUIDES as Array).size():
			var c: Vector3 = cz.guide_at(p, k)
			var along := (c - (view[0] as Vector3)).dot(view[1])
			if along < 0.2 or not _reach_ok(me, c):
				continue
			var off := (c - (view[0] as Vector3) - (view[1] as Vector3) * along).length()
			if off < PART_AIM + 0.02 * along and off < best_off:
				best = cz.via_id(p.pid, k)
				best_off = off
	return best


# ロープが通る所：滑車の車の中心。負の数は、吊りクレーンの滑車
func _wheel(pid: int) -> Vector3:
	if pid < 0:
		return _crane().via_at(pid) if _crane() != null else Vector3.ZERO
	var p := _prop(pid)
	return p.global_transform * WHEEL_AT if p != null else Vector3.ZERO


# いま描いている、ロープの形（角に掛かる・垂れる分も入る）
func shape_of(id: int) -> PackedVector3Array:
	return works.shape(str(id), rows[id])


func _path(row: Dictionary) -> PackedVector3Array:
	for id: int in rows:
		if is_same(rows[id], row):
			return shape_of(id)
	return works.shape("?", row)


# いまある線の全部：線の名前 → 線。切れたロープは「番号a」「番号b」の2本、結んでいる途中は「p参加者の番号」
func ropes_now() -> Dictionary:
	var out := {}
	for id: int in rows:
		for part: Array in works.parts_of(id, rows[id]):
			out[part[0]] = part[1]
	for who: int in pending:
		var pl: Node = game.players.get(who)
		if pl == null or int(pl.held) == 0 or not game.props.has(int(pl.held)):
			continue
		var coil: RigidBody3D = game.props[int(pl.held)]
		out["p%d" % who] = {"a": pending[who]["a"], "b": [coil.pid, coil.center], "via": pending[who]["via"], "len": 0.0, "loose": 1.03, "fire": -1.0, "burn": 0.0, "cut": false}
	return out


# その線をつかんでいる手（端 a に近い順）
func holds_on(key: String) -> Array:
	var out: Array = []
	for who: int in holds:
		var pl: Node3D = game.players.get(who)
		if str(holds[who][0]) == key and pl != null:
			out.append({"who": who, "s": float(holds[who][1]), "span": int(holds[who][2]), "at": works.hand_at.get(who, game.rope_grab.hand_point(pl))})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["s"]) < float(y["s"]))
	return out


# その端は、束（まだ持っている途中）か。結び目を作らない
func end_in_hand(end: Array) -> bool:
	return int(end[0]) > 0 and _is_coil(game.props.get(int(end[0])))


static func _length(pts: PackedVector3Array) -> float:
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	return total


static func _point_at(pts: PackedVector3Array, s: float) -> Vector3:
	var left := s
	for i in pts.size() - 1:
		var d := pts[i].distance_to(pts[i + 1])
		if left <= d or i == pts.size() - 2:
			return pts[i].lerp(pts[i + 1], clampf(left / maxf(d, 0.0001), 0.0, 1.0))
		left -= d
	return pts[pts.size() - 1]


# その点に、いちばん近いロープの上の所 [道のり, 距離]
static func _nearest(pts: PackedVector3Array, q: Vector3) -> Array:
	var best := [0.0, INF]
	var run := 0.0
	for i in pts.size() - 1:
		var seg := pts[i + 1] - pts[i]
		var d := seg.length()
		var t := clampf((q - pts[i]).dot(seg) / maxf(d * d, 0.000001), 0.0, 1.0)
		var dist := q.distance_to(pts[i] + seg * t)
		if dist < float(best[1]):
			best = [run + d * t, dist]
		run += d
	return best


# 視線に、いちばん近いロープの上の所 [道のり, 視線からの離れ, 手前からの距離, 場所]
static func _nearest_ray(pts: PackedVector3Array, from: Vector3, dir: Vector3) -> Array:
	var best := [0.0, INF, 0.0, Vector3.ZERO]
	var run := 0.0
	for i in pts.size() - 1:
		var d := pts[i].distance_to(pts[i + 1])
		var steps := maxi(2, int(d / 0.05))
		for k in steps + 1:
			var t := float(k) / float(steps)
			var p := pts[i].lerp(pts[i + 1], t)
			var along := (p - from).dot(dir)
			if along < 0.2:
				continue
			var off := (p - from - dir * along).length()
			if off < float(best[1]):
				best = [run + d * t, off, along, p]
		run += d
	return best


# ---- 狙う（自分の画面） ----

func _view(me: Node) -> Array:
	var cam: Camera3D = me.get("cam")
	if cam == null:
		return []
	return [cam.global_position, -cam.global_basis.z]


func _reach_ok(me: Node, at: Vector3) -> bool:
	return at.distance_to(me.reach_base() + Vector3(0, 1.0, 0)) <= game.Player.REACH + 0.8


# 視線の先の面 {point, normal, pid（0＝壁など）}。持っている物と束はよける。何も無ければ {}
func _aim_surface(me: Node) -> Dictionary:
	var view := _view(me)
	if view.is_empty():
		return {}
	var skip: Array[RID] = []
	if me.held != 0 and game.props.has(me.held):
		skip.append((game.props[me.held] as CollisionObject3D).get_rid())
	skip.append(me.get_rid())
	var q := PhysicsRayQueryParameters3D.create(view[0], view[0] + (view[1] as Vector3) * 9.0, Prop.L_WORLD | Prop.L_PROP | Prop.L_THIN)
	q.exclude = skip
	var hit: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not _reach_ok(me, hit["position"]):
		return {}
	var node: Node = hit["collider"]
	while node != null and not ("pid" in node):
		node = node.get_parent()
	var pid := 0
	if node != null and node is RigidBody3D:
		if node.absent or node.kind in ["mark", "truck"]:
			return {}
		pid = int(node.pid)
	return {"point": hit["position"], "normal": hit["normal"], "pid": pid}


# 視線の先にある部品（滑車・ボタン・トーチ）。見ていなければ null
func _aim_part(me: Node, kinds: Array) -> RigidBody3D:
	var view := _view(me)
	if view.is_empty():
		return null
	var best: RigidBody3D = null
	var best_off := INF
	for p: RigidBody3D in parts:
		if p.absent or not (p.kind in kinds) or p.pid == me.held or _hung(p.pid):
			continue
		var c: Vector3 = p.center_global()
		var along := (c - (view[0] as Vector3)).dot(view[1])
		if along < 0.2 or not _reach_ok(me, c):
			continue
		# 遠くから見るほど、狙いの幅を広くする（三人称の視点は、体より後ろの高い所にある）
		var off := (c - (view[0] as Vector3) - (view[1] as Vector3) * along).length()
		if off < PART_AIM + 0.02 * along and off < best_off:
			best = p
			best_off = off
	# 送風機（廃材置き場の物。部品の一覧には入っていない）
	if "fan" in kinds:
		for p: Node in game.props.values():
			if p.kind != FAN_KIND or p.absent or p.pid == me.held:
				continue
			var c: Vector3 = p.center_global()
			var along := (c - (view[0] as Vector3)).dot(view[1])
			if along < 0.2 or not _reach_ok(me, c):
				continue
			var off := (c - (view[0] as Vector3) - (view[1] as Vector3) * along).length()
			if off < PART_AIM + 0.25 + 0.02 * along and off < best_off:
				best = p
				best_off = off
	# 仕掛けワゴン・ライト：狙っている物が、それ
	var aimed: Node = me.target
	if aimed != null and is_instance_valid(aimed) and "pid" in aimed and _hung(int(aimed.pid)):
		aimed = _wagon().wagon          # 掛けてある部品を見ているのは、ワゴンを見ているのと同じ
	if best == null and aimed != null and is_instance_valid(aimed) and aimed is RigidBody3D and aimed.kind in ["rig_wagon", "spot"] and aimed.kind in kinds:
		return aimed
	# 爆弾も装置（ケーブルの行き先）
	if "fx" in kinds and game.get("fx") != null and not game.fx.absent and game.fx.pid != me.held and me.target == game.fx:
		return game.fx
	return best


# 合図が来ると動く装置か（爆弾も）
func is_device(p: Node) -> bool:
	return p != null and (p.kind in DEVICES or p == game.get("fx"))


func _wagon() -> Node:
	return game.hooks.feature("rig_wagon") if game != null and game.get("hooks") != null else null


# 仕掛けワゴンに掛けたままの部品か
func _hung(pid: int) -> bool:
	var w := _wagon()
	return w != null and bool(w.in_slot(pid))


func _run() -> Node:
	return game.hooks.feature("rig_run") if game != null and game.get("hooks") != null else null


# その時計は、合図を待っているか（合図をもらうケーブルがつないであり、まだ来ていない）
func waiting(pid: int) -> bool:
	if ticking.has(pid):
		return false
	for bell: int in wires:
		if (wires[bell] as Array).has(pid):
			return true
	return false


func _aim_row(me: Node) -> Dictionary:
	var view := _view(me)
	if view.is_empty():
		return {}
	var best := {}
	for id: int in rows:
		if bool(rows[id]["cut"]):
			continue
		var hit := _nearest_ray(shape_of(id), view[0], view[1])
		if float(hit[1]) > AIM + 0.02 * float(hit[2]) or not _reach_ok(me, hit[3]):
			continue
		if best.is_empty() or float(hit[1]) < float(best["off"]):
			best = {"row": id, "s": hit[0], "off": hit[1], "point": hit[3]}
	return best


func _is_coil(p: Node) -> bool:
	return p != null and game.cargo_kit != null and game.cargo_kit.is_coil(p) and game.cargo_kit.coil_id(p) == 0


func _usable() -> bool:
	return game.production != null and not game.replaying and game.state in [game.S.PREP, game.S.COUNTDOWN, game.S.TAKE]


# 先に F を受ける仕組み（荷台のロープ・爆弾の道具）が、何かをするか。するなら、こちらは何もしない
func _others_busy(me: Node) -> bool:
	if game.cargo_kit != null and not (str(game.cargo_kit.f_action(me).get("do", "rope")) in ["rope"]):
		return true
	if game.bomb_kit != null and not (str(game.bomb_kit.f_action(me).get("do", "coil")) in ["coil", "scissors"]):
		return true
	return false


# いま F を押すと起きること。{"do": 種類, ...}。関係なければ {}
func f_action(me: Node) -> Dictionary:
	if me == null or me.operating != 0 or holds.has(int(me.peer_id)) or not _usable() or _others_busy(me):
		return {}
	var held: RigidBody3D = game.props.get(me.held) if me.held != 0 else null
	var mine: bool = pending.has(int(me.peer_id))
	if held != null and _is_coil(held):
		var row := _aim_row(me)
		if not row.is_empty() and not mine:
			row["do"] = "untie"
			return row
		var guide := _aim_guide(me)
		if guide != 0:
			# 吊りクレーンの滑車：結んでいる途中なら掛ける。最初の端なら、そこに結ぶ
			if mine:
				return {"do": "via", "pid": guide, "point": _wheel(guide), "name": _cz.guide_name(_cz.via_k(guide))}
			return {"do": "tie", "pid": _cz.via_pid(guide), "point": _wheel(guide), "name": _cz.guide_name(_cz.via_k(guide))}
		var pulley := _aim_part(me, ["pulley"])
		if pulley != null:
			return {"do": "via" if mine else "tie", "pid": pulley.pid, "point": _wheel(pulley.pid), "pulley": true}
		var worn_pid: int = _harness().aimed_harness(me) if _harness() != null else 0
		if worn_pid != 0:
			return {"do": "tie", "pid": worn_pid, "point": _end_at([worn_pid, Vector3.ZERO]), "worn": true}
		var at := _aim_surface(me)
		if at.is_empty() or (int(at["pid"]) == 0 and (at["normal"] as Vector3).y > 0.7):
			return {"do": "hold_rope"} if mine else {}
		if int(at["pid"]) == held.pid:
			return {}
		at["do"] = "tie"
		return at
	if held != null and held.kind == "pulley":
		var at := _aim_surface(me)
		if at.is_empty() or (int(at["pid"]) == 0 and (at["normal"] as Vector3).y > 0.7):
			return {}
		if _wagon() != null and (int(at["pid"]) == _wagon().wagon.pid or _hung(int(at["pid"]))):
			return {}          # ワゴンには、掛けて戻す（rig_wagon.gd）
		at["do"] = "mount"
		return at
	if held != null and (held.kind in TRIGGERS or is_device(held)):
		var rings: bool = held.kind in TRIGGERS
		var moves: bool = is_device(held)
		var kinds: Array = []
		if rings:
			kinds.append_array(["igniter", "timer", "punch", "spot", "fan", "fx"])
		if moves:
			kinds.append_array(["buzzer", "timer", "rig_wagon"])
		var other := _aim_part(me, kinds)
		if other == null:
			return {}
		# 両方とも時計なら、持っている方が鳴る方
		var from_held: bool = rings and is_device(other)
		return {"do": "wire", "bell": held.pid if from_held else other.pid, "dev": other.pid if from_held else held.pid, "point": other.center_global()}
	if held != null and game.bomb_kit != null and held == game.bomb_kit.scissors:
		var snip := _aim_row(me)
		if not snip.is_empty():
			snip["do"] = "cut"
		return snip
	if held != null:
		return {}
	var row := _aim_row(me)
	if not row.is_empty():
		row["do"] = "fire"
		return row
	var part := _aim_part(me, ["pulley", "buzzer", "igniter", "timer", "punch", "fan"])
	if part != null:
		if part.kind == FAN_KIND:
			return {"do": "fan", "pid": part.pid, "point": part.center_global()}
		if part.kind == "timer":
			return {"do": "wind", "pid": part.pid, "point": part.center_global()}
		if part.kind == "pulley" and mounts.has(part.pid):
			return {"do": "unmount", "pid": part.pid, "point": part.center_global()}
		if part.kind == "buzzer":
			return {"do": "press", "pid": part.pid, "point": part.center_global()}
		if part.kind == "igniter":
			return {"do": "light", "pid": part.pid, "point": part.global_transform * TORCH_HEAD}
		if part.kind == "punch":
			return {"do": "punch", "pid": part.pid, "point": part.center_global()}
	return {}


func hook_f(me: Node) -> bool:
	var act := f_action(me)
	match str(act.get("do", "")):
		"tie":
			if bool(act.get("pulley", false)):
				h_tie.rpc_id(1, int(act["pid"]), _wheel(int(act["pid"])), true)
			else:
				h_tie.rpc_id(1, int(act["pid"]), (act["point"] as Vector3) + (act.get("normal", Vector3.ZERO) as Vector3) * Works.LIFT, false)
		"via":
			h_via.rpc_id(1, int(act["pid"]))
		"untie":
			h_untie.rpc_id(1, int(act["row"]))
		"fire":
			h_fire.rpc_id(1, int(act["row"]), float(act["s"]))
		"cut":
			h_cut.rpc_id(1, int(act["row"]), float(act["s"]))
		"mount":
			h_mount.rpc_id(1, int(me.held), act["point"], act["normal"], int(act["pid"]))
		"unmount":
			h_unmount.rpc_id(1, int(act["pid"]))
		"wire":
			h_wire.rpc_id(1, int(act["bell"]), int(act["dev"]))
		"press":
			h_press.rpc_id(1, int(act["pid"]))
		"wind":
			h_wind.rpc_id(1, int(act["pid"]))
		"fan":
			h_fan.rpc_id(1, int(act["pid"]))
		"light":
			h_flame.rpc_id(1, int(act["pid"]))
		"punch":
			h_punch.rpc_id(1, int(act["pid"]))
		"hold_rope":
			game.hud.show_toast("ロープの先を結ぶ物（物・壁・柱・手すり）を見て F。束を手放すと、やめる", game.hud.YELLOW)
		_:
			return false
	return true


func hook_hud(me: Node, _label: String, _keys: String) -> Dictionary:
	var act := f_action(me)
	var put: String = ("\n" + str(game.hold_hint())) if me.held != 0 else ""
	_show_mark(act)
	match str(act.get("do", "")):
		"tie":
			if pending.has(int(me.peer_id)):
				return {"keys_all": "F もう一方の端を結ぶ" + put}
			var what: String = "滑車" if bool(act.get("pulley", false)) else ("ハーネス" if bool(act.get("worn", false)) else str(act.get("name", _label)))
			return {"label": what, "keys_all": "F ロープの端を結ぶ（仕掛け）" + put}
		"via":
			return {"label": str(act.get("name", "滑車")), "keys_all": "F 滑車にロープを掛ける" + put}
		"hold_rope":
			return {"keys_all": "ロープの先を結ぶ物を見て F" + put}
		"untie":
			return {"label": "結んだロープ", "keys_all": "F ほどく" + put}
		"fire":
			return {"label": "結んだロープ", "keys_all": "F 火を付ける（焼き切れる）"}
		"cut":
			return {"label": "結んだロープ", "keys_all": "F 切る" + put}
		"mount":
			return {"keys_all": "F 滑車をここに留める" + put}
		"unmount":
			return {"label": "滑車", "keys_all": "F 外す"}
		"wire":
			var on: bool = (wires.get(int(act["bell"]), []) as Array).has(int(act["dev"]))
			var bell := _prop(int(act["bell"]))
			if bell != null and bell.kind == "rig_wagon":
				return {"label": "仕掛けワゴン", "keys_all": ("F ケーブルを抜く" if on else "F つなぐ（カチンコが鳴ると動く）") + put}
			return {"keys_all": ("F ケーブルを抜く" if on else "F ケーブルでつなぐ") + put}
		"press":
			return {"label": "押しボタン", "keys_all": "F 押す\n左クリック 持つ"}
		"fan":
			return {"label": "送風機", "keys_all": ("F 止める" if fans.has(int(act["pid"])) else "F 回す") + "\n左クリック 持つ"}
		"wind":
			return {"label": "目覚まし時計", "keys_all": "F ねじを巻く（巻くほど長く）\n左クリック 持つ"}
		"light":
			return {"label": "点火トーチ", "keys_all": "F 炎を出す（ためし）\n左クリック 持つ"}
		"punch":
			return {"label": "びっくりパンチ", "keys_all": "F 打つ（ためし）\n左クリック 持つ"}
	return {}


func _show_mark(act: Dictionary) -> void:
	if _mark == null:
		return
	_mark.visible = act.has("point") and str(act.get("do", "")) in ["tie", "via", "untie", "fire", "cut", "mount"]
	if _mark.visible:
		_mark.global_position = act["point"]
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_mark.look_at(cam.global_position, Vector3.UP, true)
			_mark.rotate_object_local(Vector3.RIGHT, PI * 0.5)


# ---- ホスト：決める ----

func _host_ok() -> bool:
	return Net.is_host() and not _playback and _usable() and not _rewinding()


func _rewinding() -> bool:
	return _run() != null and _run().rewinding()


# 人の手で動かした：連鎖は、ここから数え直す
func _by_hand() -> void:
	if _run() != null:
		_run().fresh()


func _say(who: int, text: String, bad: bool) -> void:
	if who != 0:
		game.ev.rpc_id(who, "toast", [text, 1 if bad else 0])


func _holding_coil(who: int) -> bool:
	var pl: Node = game.players.get(who)
	return pl != null and pl.held != 0 and _is_coil(game.props.get(pl.held))


func _near(who: int, at: Vector3) -> bool:
	var pl: Node = game.players.get(who)
	return pl != null and at.distance_to(pl.reach_base() + Vector3(0, 1.0, 0)) <= game.Player.REACH + 1.5


func _stock() -> float:
	return float(game.bomb_kit.stock) if game.bomb_kit != null else 0.0


func _use(amount: float) -> void:
	if game.bomb_kit == null:
		return
	game.bomb_kit.stock = clampf(float(game.bomb_kit.stock) - amount, 0.0, float(game.bomb_kit.COIL_M))
	game.bomb_kit._dirty = true


# 端の記録：物なら、その物から見た位置
func _end_of(pid: int, at: Vector3) -> Array:
	if _worn(pid):
		return [pid, Vector3(0, 0.3, -0.3)]          # 脱いだあとは、ハーネスの背中の輪のあたり
	var p := _prop(pid)
	return [pid, p.global_transform.affine_inverse() * at] if p != null else [0, at]


# 束を持って F：端を結ぶ。結んでいる途中なら、もう一方を結んで張る
@rpc("any_peer", "call_local", "reliable")
func h_tie(pid: int, at: Vector3, on_wheel: bool) -> void:
	var who := Net.sender()
	if not _host_ok() or not at.is_finite() or not _holding_coil(who) or not _near(who, at):
		return
	if pid != 0 and _prop(pid) == null and not _worn(pid):
		return
	var end: Array = [pid, WHEEL_AT] if on_wheel and pid != 0 else _end_of(pid, at)
	if not pending.has(who):
		if _stock() < 0.3:
			_say(who, "束のロープを使い切った", true)
			return
		pending[who] = {"a": end, "via": []}
		_say(who, "結んだ。もう一方の端を結ぶ物を見て F（滑車を見て F なら、滑車に掛ける）", false)
		game.host_ev("sfx", ["fix", at])
		_changed()
		return
	var row := {"a": pending[who]["a"], "b": end, "via": (pending[who]["via"] as Array).duplicate(), "len": 0.0, "fire": -1.0, "burn": 0.0, "cut": false}
	if int(end[0]) == int(row["a"][0]) and row["via"].is_empty() and _end_at(end).distance_to(_end_at(row["a"])) < 0.15:
		pending.erase(who)
		_say(who, "結ぶのをやめた", false)
		_changed()
		return
	if host_add_row(row["a"], row["b"], row["via"], "p%d" % who) == 0:
		_say(who, "束のロープが足りない", true)
		game.ev.rpc_id(who, "sfx", ["ui_fail", null])
		return
	pending.erase(who)
	game.host_ev("sfx", ["fix", at])
	_say(who, "張った。手ぶらで見て F で火を付ける・束を持って見て F でほどく", false)
	_changed()


# ロープを1本張る（ホスト）。長さは、いまの道すじ＋結び目のゆるみ。束が足りなければ 0。like＝その線の道すじ（角の掛かり方）を引き継ぐ
func host_add_row(a: Array, b: Array, via: Array, like: String = "") -> int:
	var row := {"a": a, "b": b, "via": via.duplicate(), "len": 0.0, "fire": -1.0, "burn": 0.0, "cut": false}
	var id := _next
	if like != "":
		works.copy_bends(like, str(id))
		row["from"] = [like, 0.0, 0.0, false]
	var need: float = works.measure(str(id), row) + KNOT
	if need > _stock():
		works.forget(str(id))
		return 0
	row["len"] = need
	_use(need)
	rows[id] = row
	_next += 1
	_changed()
	return id


# 結んでいる途中のロープを、滑車に掛ける
@rpc("any_peer", "call_local", "reliable")
func h_via(pid: int) -> void:
	var who := Net.sender()
	var p := _prop(pid) if pid > 0 else null
	var guide: bool = pid < 0 and _crane() != null and _cz.via_ok(pid)
	if not _host_ok() or not (guide or (p != null and p.kind == "pulley")) or not pending.has(who) or not _near(who, _wheel(pid)):
		return
	var via: Array = pending[who]["via"]
	if not via.is_empty() and int(via[via.size() - 1]) == pid:
		return
	via.append(pid)
	game.host_ev("sfx", ["fix", _wheel(pid)])
	_changed()


@rpc("any_peer", "call_local", "reliable")
func h_untie(id: int) -> void:
	var who := Net.sender()
	if not _host_ok() or not rows.has(id) or not _holding_coil(who):
		return
	var row: Dictionary = rows[id]
	if not bool(row["cut"]) and not bool(row.get("scrap", false)):
		_use(-_own_len(row))
	game.host_ev("sfx", ["unfix", shape_of(id)[0]])
	rows.erase(id)
	_changed()


# 手ぶらで F：そこに火を付ける
@rpc("any_peer", "call_local", "reliable")
func h_fire(id: int, s: float) -> void:
	var who := Net.sender()
	if not _host_ok() or not rows.has(id) or not is_finite(s):
		return
	if not _near(who, _point_at(shape_of(id), s)):
		_say(who, "火が届かない。ロープに近づく", true)
		return
	_by_hand()
	host_ignite(id, s, true)


# はさみで切る
@rpc("any_peer", "call_local", "reliable")
func h_cut(id: int, s: float) -> void:
	var who := Net.sender()
	var pl: Node = game.players.get(who)
	if not _host_ok() or not rows.has(id) or not is_finite(s) or pl == null or game.bomb_kit == null or pl.held != game.bomb_kit.scissors.pid:
		return
	host_snap(id, s)


# そこに火を付ける（ホスト。どこからでも呼べる：手・導火線・トーチ・燃えているロープ）
func host_ignite(id: int, s: float, by_hand: bool = false) -> void:
	var row: Dictionary = rows.get(id, {})
	if row.is_empty() or bool(row["cut"]) or float(row["fire"]) >= 0.0:
		return
	_before_event()
	row["hand"] = by_hand
	row["fire"] = clampf(s, 0.0, float(row["len"]))
	row["burn"] = BURN_SEC
	game.host_ev("sfx", ["fuse", _point_at(shape_of(id), s)])
	_changed()


# そこで切れる（ホスト）
func host_snap(id: int, s: float) -> void:
	var row: Dictionary = rows.get(id, {})
	if row.is_empty() or bool(row["cut"]):
		return
	var pts := shape_of(id)
	s = clampf(s, 0.0, float(row["len"]))
	var side: int = works.vias_before(str(id), row, s)
	row["cut"] = true
	row.erase("reel")
	row["burnt"] = float(row["fire"]) >= 0.0
	row["fire"] = s
	row["burn"] = 0.0
	row["side"] = side
	row["side_b"] = side
	# つかんでいる人は、切れた自分の側を、そのままつかんでいる
	for who: int in holds:
		if str(holds[who][0]) != str(id):
			continue
		var at := float(holds[who][1])
		if at <= s:
			holds[who] = ["%da" % id, at, int(holds[who][2])]
		else:
			holds[who] = ["%db" % id, float(row["len"]) - at, (row["via"] as Array).size() - int(holds[who][2])]
	game.host_ev("sfx", ["unfix", _point_at(pts, s)])
	_changed()


# 滑車を持って F：見ている面（壁・柱・物）に留める
@rpc("any_peer", "call_local", "reliable")
func h_mount(pid: int, at: Vector3, normal: Vector3, onto: int) -> void:
	var who := Net.sender()
	var p := _prop(pid)
	if not _host_ok() or p == null or p.kind != "pulley" or p.holder != who or not at.is_finite() or not normal.is_finite() or not _near(who, at):
		return
	if onto != 0 and (_prop(onto) == null or onto == pid):
		return
	game.host_release(p)
	host_mount(p, at, normal.normalized(), _prop(onto) if onto != 0 else null)
	_say(who, "滑車を留めた。ロープの束を持って滑車を見て F で、ロープを掛ける（見て F で外す）", false)


# 滑車を、その面に留める（ホスト）。壁なら背を壁に付けて車が下、上向きの面なら立てて置く
func host_mount(p: RigidBody3D, at: Vector3, normal: Vector3, onto: RigidBody3D) -> void:
	var basis: Basis
	var pos: Vector3
	if absf(normal.y) < 0.7:
		var out := Vector3(normal.x, 0.0, normal.z).normalized()
		basis = Basis(out, Vector3.UP, out.cross(Vector3.UP))
		pos = at + out * -CLAMP_AT.x - Vector3(0, CLAMP_AT.y, 0)
	else:
		basis = Basis(Vector3.UP, p.global_rotation.y)
		pos = at + (Vector3.ZERO if normal.y > 0.0 else Vector3(0, -PULLEY_TALL, 0))
	var place := Transform3D(basis.orthonormalized(), pos)
	if onto != null:
		p.add_collision_exception_with(onto)
		onto.add_collision_exception_with(p)
		mounts[p.pid] = [onto.pid, onto.global_transform.affine_inverse() * place]
	else:
		mounts[p.pid] = [0, place]
	p.restore([place.origin, place.basis.get_rotation_quaternion(), true])
	game.host_ev("sfx", ["fix", at])
	_changed()


@rpc("any_peer", "call_local", "reliable")
func h_unmount(pid: int) -> void:
	var who := Net.sender()
	var p := _prop(pid)
	if not _host_ok() or p == null or not mounts.has(pid) or not _near(who, p.center_global()):
		return
	host_unmount(p)


func host_unmount(p: RigidBody3D) -> void:
	var m: Array = mounts.get(p.pid, [])
	if not m.is_empty() and int(m[0]) != 0 and _prop(int(m[0])) != null:
		var onto := _prop(int(m[0]))
		p.remove_collision_exception_with(onto)
		onto.remove_collision_exception_with(p)
	mounts.erase(p.pid)
	p.set_fixed(false)
	p.sleeping = false
	game.host_ev("sfx", ["unfix", p.global_position])
	_changed()


# ボタンと装置を、ケーブルでつなぐ・抜く
@rpc("any_peer", "call_local", "reliable")
func h_wire(bell: int, dev: int) -> void:
	var who := Net.sender()
	var b := _prop(bell)
	var d := _prop(dev)
	if not _host_ok() or b == null or d == null or b == d or not (b.kind in TRIGGERS) or not is_device(d):
		return
	if b.holder != who and d.holder != who:
		return
	var list: Array = wires.get(bell, [])
	if list.has(dev):
		list.erase(dev)
		_say(who, "ケーブルを抜いた", false)
	else:
		list.append(dev)
		_say(who, "つないだ。%sと、%s" % [{"buzzer": "ボタンが押される", "timer": "時計が鳴る"}.get(b.kind, "カチンコが鳴る"),
			{"igniter": "炎が出る", "timer": "時計の針が動き出す", "punch": "げんこつが飛び出す", "spot": "ライトが点く・消える", FAN_KIND: "風が出る"}.get(d.kind, "爆弾が爆発する")], false)
	wires[bell] = list
	ticking.erase(dev)
	game.host_ev("sfx", ["fix", d.global_position])
	_changed()


@rpc("any_peer", "call_local", "reliable")
func h_press(bell: int) -> void:
	var who := Net.sender()
	var b := _prop(bell)
	if not _host_ok() or b == null or b.kind != "buzzer" or not _near(who, b.center_global()):
		return
	host_ring(b)


# 手ぶらで F：びっくりパンチを、ためしに打つ
@rpc("any_peer", "call_local", "reliable")
func h_punch(pid: int) -> void:
	var who := Net.sender()
	var p := _prop(pid)
	if _host_ok() and p != null and p.kind == "punch" and _near(who, p.center_global()):
		_by_hand()
		host_punch(p)


# 手ぶらで F：送風機を回す・止める（回したら、止めるまで回る）
@rpc("any_peer", "call_local", "reliable")
func h_fan(pid: int) -> void:
	var who := Net.sender()
	var f := _prop(pid)
	if not _host_ok() or f == null or f.kind != FAN_KIND or not _near(who, f.center_global()):
		return
	if fans.has(pid):
		fans.erase(pid)
		game.host_ev("sfx", ["unfix", f.global_position])
		_changed()
	else:
		host_fan(f, -1.0)


# 送風機を回す（ホスト）。seconds が負なら、止めるまで回る
func host_fan(f: RigidBody3D, seconds: float) -> void:
	var was: bool = fans.has(f.pid)
	fans[f.pid] = seconds
	if not was:
		game.host_ev("sfx", ["wind", f.global_position])
	_changed()


# 送風機の風の出る所（羽根の真ん中）と向き（正面＝＋Z）
func fan_hub(f: Node3D) -> Vector3:
	var hub: Node3D = f.visual.find_child("fan_blade_rotation", true, false) if f.visual != null else null
	return hub.global_position if hub != null else f.center_global()


# その点に、その送風機の風が当たっているか（正面の、広がりの内側で、届く距離まで）
func in_wind(f: Node3D, point: Vector3) -> bool:
	var dir: Vector3 = f.global_basis.z.normalized()
	var rel: Vector3 = point - fan_hub(f)
	var along := rel.dot(dir)
	if along < 0.1 or along > WIND_REACH:
		return false
	return (rel - dir * along).length() <= 0.45 + along * tan(WIND_CONE)


# 手ぶらで F：目覚まし時計のねじを巻く（巻くたびに WIND_STEP 秒。針が1周まで）
@rpc("any_peer", "call_local", "reliable")
func h_wind(pid: int) -> void:
	var who := Net.sender()
	var t := _prop(pid)
	if not _host_ok() or t == null or t.kind != "timer" or not _near(who, t.center_global()):
		return
	timers[pid] = minf(float(timers.get(pid, 0.0)) + WIND_STEP, WIND_MAX)
	game.host_ev("rig_wind", [pid])
	_changed()


@rpc("any_peer", "call_local", "reliable")
func h_flame(pid: int) -> void:
	var who := Net.sender()
	var t := _prop(pid)
	if not _host_ok() or t == null or t.kind != "igniter" or not _near(who, t.center_global()):
		return
	_by_hand()
	host_flame(t)


# 鳴る（ホスト）：つないだ装置へ、合図が走り出す。depth＝何段目で鳴ったか（人の手・カチンコで鳴ったなら 0）
func host_ring(b: RigidBody3D, depth: int = 0) -> void:
	_before_event()
	if depth <= 0:
		_by_hand()
	_pressed[b.pid] = PRESS_GAP
	rang[b.pid] = float(game.take_t)
	game.host_ev("rig_ring", [b.pid])
	if depth > 0:
		_step(b.pid, depth, b.center_global())
	for dev: int in wires.get(b.pid, []):
		var d := _prop(dev)
		if d != null:
			_signals.append([dev, signal_sec(b, d), depth + 1])


# 合図がケーブルを走る時間
func signal_sec(b: Node3D, d: Node3D) -> float:
	return clampf(plug_at(b).distance_to(plug_at(d)) / SIGNAL_SPEED, SIGNAL_MIN, SIGNAL_MAX)


# 合図が着いた（ホスト）：装置が動く
func host_fire(d: RigidBody3D, depth: int) -> void:
	match str(d.kind):
		"igniter":
			host_flame(d)
		FAN_KIND:
			host_fan(d, FAN_SEC)
		"punch":
			host_punch(d)
		"spot":
			host_light(d)
		"timer":
			# 針が動き出す。巻いていなければ、その場で鳴る。段に数えるのは、鳴った時
			if float(timers.get(d.pid, 0.0)) <= 0.0:
				host_ring(d, depth)
			else:
				ticking[d.pid] = depth
				_changed()
			return
		_:
			if d == game.get("fx"):
				_blow(d)
	_step(d.pid, depth, d.center_global())


# ライト：点いていれば消える、消えていれば点く
func host_light(d: RigidBody3D) -> void:
	if int(d.level) > 0:
		_spot_was[d.pid] = int(d.level)
		d.level = 0
	else:
		d.level = int(_spot_was.get(d.pid, 2))
	game.host_ev("sfx", ["fix", d.beam_origin()])


# びっくりパンチ：溜めてから、飛び出す
func host_punch(p: RigidBody3D) -> void:
	if float(_cool.get(p.pid, 0.0)) > 0.0:
		return
	_before_event()
	_cool[p.pid] = PUNCH_WIND + PUNCH_OUT + PUNCH_HOLD + PUNCH_BACK
	_punching[p.pid] = PUNCH_WIND
	game.host_ev("rig_punch", [p.pid, _punch_reach(p)])


# げんこつが、どこまで伸びるか（動かない物に当たったら、そこまで）
func _punch_reach(p: RigidBody3D) -> float:
	var from: Vector3 = p.global_transform * (GLOVE_AT + Vector3(0, 0, GLOVE_TIP))
	var dir: Vector3 = p.global_basis.z.normalized()
	var q := PhysicsRayQueryParameters3D.create(from - dir * 0.1, from + dir * PUNCH_REACH, Prop.L_WORLD)
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
	return clampf(from.distance_to(hit["position"]), 0.05, PUNCH_REACH) if not hit.is_empty() else PUNCH_REACH


# 飛び出した瞬間：正面の物と人を突き飛ばす。動かない物（壁・固定した物）を殴ったら、箱の方が下がる
func _punch_hit(p: RigidBody3D) -> void:
	var dir: Vector3 = p.global_basis.z.normalized()
	var reach := _punch_reach(p)
	var from: Vector3 = p.global_transform * (GLOVE_AT + Vector3(0, 0, GLOVE_TIP * 0.5))
	var long := reach + GLOVE_TIP * 0.5
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 0.3, long)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(p.global_basis.orthonormalized(), from + dir * long * 0.5)
	q.collision_mask = Prop.L_PROP | Prop.L_CHAR
	q.exclude = [p.get_rid()]
	var solid := reach < PUNCH_REACH - 0.02
	var people: Array = []
	var seen := {}
	for hit: Dictionary in p.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var body: Object = hit["collider"]
		if seen.has(body):
			continue
		seen[body] = true
		if body is CharacterBody3D:
			if body.has_method("knock"):
				people.append(int(body.peer_id) if body.get("peer_id") != null else -(int((game.actors as Array).find(body)) + 1))
			continue
		if not (body is RigidBody3D) or not ("pid" in body) or body.absent or _hung(int(body.pid)):
			continue
		if body.kind == "buzzer":
			host_ring(body, _next_depth())
		if body.fixed or body.immovable:
			solid = true
			continue
		if body.holder != 0:
			game.host_release(body)
		if body.rider_of != 0:
			game.host_unload(body)
		var rb := body as RigidBody3D
		rb.sleeping = false
		# 伸びきる所では、もう勢いが無い：離して置いた物ほど、弱く当たる（こつんと押して、ドミノを倒す）
		var gap := long * _touch(q, rb)
		var push: float = minf(PUNCH_SPEED * rb.mass, PUNCH_FORCE) * clampf((long - gap) / PUNCH_FULL, PUNCH_WEAK, 1.0)
		var at: Vector3 = from + dir * clampf((rb.center_global() - from).dot(dir), 0.0, long)
		rb.apply_impulse((dir + Vector3(0, 0.18, 0)) * push, at - rb.global_position)
		_shoving.append([rb, dir, push / rb.mass, SHOVE_SEC])
	if solid and not p.fixed and p.holder == 0:
		p.sleeping = false
		p.apply_central_impulse((-dir + Vector3(0, 0.35, 0)) * p.mass * 3.6)
	game.host_ev("rig_hit", [p.pid, reach, people, dir, not seen.is_empty() or solid])


# げんこつの通り道の、どこで当たるか（0＝手前の端、1＝伸びきった所）
func _touch(way: PhysicsShapeQueryParameters3D, rb: RigidBody3D) -> float:
	var box := way.shape as BoxShape3D
	var local := way.transform.affine_inverse()
	var near := box.size.z * 0.5
	for c: Node in rb.get_children():
		var shape := c as CollisionShape3D
		if shape == null or shape.shape == null:
			continue
		var e := _extent(shape.shape)
		var b: AABB = (local * shape.global_transform) * AABB(-e, e * 2.0)
		if b.end.x < -box.size.x * 0.5 or b.position.x > box.size.x * 0.5 or b.end.y < -box.size.y * 0.5 or b.position.y > box.size.y * 0.5:
			continue
		near = minf(near, b.position.z)
	return clampf(near / box.size.z + 0.5, 0.0, 1.0)


# 当たり判定の形の、半分の大きさ
static func _extent(s: Shape3D) -> Vector3:
	if s is BoxShape3D:
		return (s as BoxShape3D).size * 0.5
	if s is SphereShape3D:
		return Vector3.ONE * (s as SphereShape3D).radius
	if s is CylinderShape3D:
		return Vector3((s as CylinderShape3D).radius, (s as CylinderShape3D).height * 0.5, (s as CylinderShape3D).radius)
	if s is CapsuleShape3D:
		return Vector3((s as CapsuleShape3D).radius, (s as CapsuleShape3D).height * 0.5, (s as CapsuleShape3D).radius)
	if s is ConvexPolygonShape3D:
		var far := Vector3.ZERO
		for v: Vector3 in (s as ConvexPolygonShape3D).points:
			far = far.max(v.abs())
		return far
	return Vector3.ONE * 0.1


# 1段すすんだ（連鎖を数える。rig_run.gd）
func _step(key: int, depth: int, at: Vector3) -> void:
	if _run() != null:
		_run().step(key, depth, at)


# 物がひとりでに動かした時の、何段目か（いま続いている連鎖の、次の段）
func _next_depth() -> int:
	return int(_run().next_depth()) if _run() != null else 1


# 準備中に、仕掛けが動き出す直前：試し運転の控えを取る（rig_run.gd。元へ戻せるように）
func _before_event() -> void:
	if _run() != null:
		_run().before_event()


func host_flame(t: RigidBody3D) -> void:
	if flames.has(t.pid):
		flames[t.pid] = FLAME_SEC
		return
	_before_event()
	flames[t.pid] = FLAME_SEC
	game.host_ev("sfx", ["whoosh_soft", t.global_transform * TORCH_HEAD])
	_changed()


# ケーブルの合図で、爆弾がすぐ爆発する（導火線がつないであれば、導火線に火が付く）
func _blow(bomb: RigidBody3D) -> void:
	var bk: Node = game.bomb_kit
	if bk == null or bomb.fuse >= 0.0:
		return
	var cord: Node3D = bk.bomb_cord()
	if cord != null:
		_light_cord(cord, 1)
		return
	if game.state == game.S.TAKE and not bomb.loaded():
		game.host_ev("toast", ["爆弾に合図が来た！ ……が、火薬が入っていない", 1])
		return
	if bomb.ignite(bomb.FUSE_SEC):
		game.host_ev("toast", ["爆弾に合図が来た！ 爆発する！", 1])


# 導火線の端に火を付ける（ホスト。bomb_kit.gd の h_light と同じ決まり。根元が爆弾につながっている側には付かない）
func _light_cord(cord: Node3D, end: int) -> void:
	var bk: Node = game.bomb_kit
	if cord.burning or (end == 0 and cord.a_body != null):
		return
	var at: Vector3 = cord.tip() if end == 1 else cord.root()
	cord.b_body = null
	if end == 0:
		cord.flip()
		if bk._rg() != null:
			bk._rg().host_flipped(0, cord.id)
	cord.burning = true
	cord.wake()
	game.host_ev("sfx", ["fuse", at])
	bk._broadcast(true)


# ---- ホスト：毎コマ ----

func _physics_process(delta: float) -> void:
	if game == null or game.production == null:
		return
	works.reach(delta)
	_reel(delta)
	works.look(ropes_now())
	if Net.is_host() and not _playback and not game.replaying:
		_host_tick(delta)
		_note_resume()
	elif not Net.is_host() and not game.replaying:
		_own_tick(delta)
	_tick_fire(delta)
	works.move(delta, ropes_now())


# 参加者の画面：自分が着けているハーネスに結んだロープ・自分がつかんでいるロープは、自分の体を、ここで引く（自分の体は、自分の画面で動かしているため）
func _own_tick(delta: float) -> void:
	var hz := _harness()
	var me: Node = game.local_player()
	if hz == null or me == null or not _usable():
		return
	var mine: int = hz.harness_of(int(me.peer_id))
	var held := str(holds[int(me.peer_id)][0]) if holds.has(int(me.peer_id)) else ""
	if mine == 0 and held == "":
		return
	for key: String in works.infos:
		var ends: Array = works.infos[key]["anch"]
		if key == held or (mine != 0 and ends.any(func(one: Dictionary) -> bool: return str(one["k"]) == "end" and int(one["end"][0]) == mine)):
			_pull(key, delta)


# 場転のあと、フィルムを回し直した瞬間：止めている間に結んだ・留めた・つないだ物を、見返しの記録に残し直す
# （止めている間の合図は記録されないので、そのままだと、見返しでは次の変化まで映らない）
func _note_resume() -> void:
	var held: bool = game.state == game.S.TAKE and game.take_held()
	if _was_held and not held and game.state == game.S.TAKE:
		game._rec_events.append([float(game.take_t), "rig", [snapshot()]])
		if _wagon() != null:
			_wagon().host_clap()          # 回し直しのカチンコでも、合図が出る
	_was_held = held


func _host_tick(delta: float) -> void:
	# 留めた滑車：留めた物と一緒に動く
	for pid: int in mounts.keys():
		var p := _prop(pid)
		var m: Array = mounts[pid]
		if p == null:
			mounts.erase(pid)
			_changed()
			continue
		if p.holder != 0 or not p.fixed:
			host_unmount(p)
			continue
		if int(m[0]) != 0:
			var onto := _prop(int(m[0]))
			if onto == null:
				host_unmount(p)
				continue
			p.global_transform = onto.global_transform * (m[1] as Transform3D)
	# 結んでいる途中：束を手放したら、やめる
	for who: int in pending.keys():
		if not _holding_coil(who):
			pending.erase(who)
			_changed()
	# ロープの端の物が無くなったら、ほどける
	for id: int in rows.keys():
		var row: Dictionary = rows[id]
		for end: Array in [row["a"], row["b"]]:
			if int(end[0]) > 0 and _prop(int(end[0])) == null and not _worn(int(end[0])):
				if not bool(row["cut"]) and not bool(row.get("scrap", false)):
					_use(-_own_len(row))
				rows.erase(id)
				_changed()
				break
	# 引く
	for key: String in works.infos:
		if not key.begins_with("p") and not _rewinding():
			_pull(key, delta)
	works.host_run_out()
	# 引かれていない台車は、もとの止まりやすさに戻す
	for pid: int in _rolling.keys():
		_rolling[pid][1] = float(_rolling[pid][1]) - delta
		var p := _prop(pid)
		if float(_rolling[pid][1]) <= 0.0:
			if p != null and p.holder == 0 and p.physics_material_override != null:
				p.physics_material_override.friction = float(_rolling[pid][0])
			if p != null and p.holder == 0:
				p.contact_monitor = bool(_rolling[pid][2])
			_rolling.erase(pid)
		elif p != null:
			_deck_grip(p, float(_rolling[pid][0]), delta)
	if not _rewinding():
		_host_fire(delta)
		_host_buttons(delta)
		_host_signals(delta)
	# 送風機：時間が来たら止まる。回っている間は、正面の軽い物を押す
	for pid: int in fans.keys():
		var f := _prop(pid)
		if float(fans[pid]) >= 0.0:
			fans[pid] = float(fans[pid]) - delta
		if f == null or (float(fans[pid]) < 0.0 and float(fans[pid]) > -0.5):
			fans.erase(pid)
			_changed()
			continue
		var dir: Vector3 = f.global_basis.z.normalized()
		for q: Node in game.props.values():
			if q == f or q.absent or q.holder != 0 or q.fixed or q.mass > 4.0 or not (q is RigidBody3D):
				continue
			if in_wind(f, q.center_global()):
				var reach: float = (q.center_global() - fan_hub(f)).dot(dir)
				var sail: float = maxf(1.0, maxf(q.half.x, q.half.z) * q.half.y * 4.0 * FAN_SAIL)
				(q as RigidBody3D).apply_central_force(dir * FAN_PUSH * sail * clampf(1.0 - reach / WIND_REACH, 0.15, 1.0))
				q.sleeping = false
	# 目覚まし時計：針が上に戻ったら鳴る
	for pid: int in timers.keys():
		var t := _prop(pid)
		if t != null and (waiting(pid) or _hung(pid)):
			continue          # 合図を待っている・ワゴンに掛けてある間は、針は止まっている
		timers[pid] = float(timers[pid]) - delta
		if t == null or float(timers[pid]) <= 0.0:
			var depth := int(ticking.get(pid, 1))
			timers.erase(pid)
			ticking.erase(pid)
			if t != null:
				host_ring(t, depth)
			_changed()
	_send_t -= delta
	if _dirty and _send_t <= 0.0:
		_broadcast()


# ケーブルを走っている合図と、溜めているパンチ
func _host_signals(delta: float) -> void:
	for i in range(_signals.size() - 1, -1, -1):
		_signals[i][1] = float(_signals[i][1]) - delta
	for row: Array in _signals.filter(func(one: Array) -> bool: return float(one[1]) <= 0.0):
		_signals.erase(row)
		var d := _prop(int(row[0]))
		if d != null:
			host_fire(d, int(row[2]))
	for pid: int in _cool.keys():
		_cool[pid] = float(_cool[pid]) - delta
		if float(_cool[pid]) <= 0.0:
			_cool.erase(pid)
	for i in range(_shoving.size() - 1, -1, -1):
		var row: Array = _shoving[i]
		row[3] = float(row[3]) - delta
		if not is_instance_valid(row[0]) or float(row[3]) <= 0.0 or row[0].holder != 0 or row[0].freeze:
			_shoving.remove_at(i)
			continue
		var rb := row[0] as RigidBody3D
		var along: float = rb.linear_velocity.dot(row[1])
		if along < float(row[2]):
			rb.linear_velocity += (row[1] as Vector3) * (float(row[2]) - along)
	for pid: int in _punching.keys():
		_punching[pid] = float(_punching[pid]) - delta
		if float(_punching[pid]) <= 0.0:
			_punching.erase(pid)
			if _prop(pid) != null:
				_punch_hit(_prop(pid))


# まだ何かが動いている途中か（連鎖が終わったかを見る。rig_run.gd）
func busy() -> bool:
	if not _signals.is_empty() or not _punching.is_empty() or not flames.is_empty() or not ticking.is_empty():
		return true
	for row: Dictionary in rows.values():
		if not bool(row["cut"]) and float(row["fire"]) >= 0.0:
			return true
	for cord: Node3D in (game.bomb_kit.cords.values() if game.bomb_kit != null else []):
		if cord.burning and cord.length > 0.02:
			return true
	return game.get("fx") != null and float(game.fx.fuse) >= 0.0


# ロープの張り：道すじが長さより伸びていれば、端の物（と、留めていない滑車）を、ロープの向きへ引く。押しはしない。
# 端がハーネスを着けた人なら、その人の体を引く（人の重さは harness.gd の PERSON_MASS）。
# 物を動かすのはホストだけ。人の体を動かすのは、その体を動かしている画面だけ（harness.gd の tug）：
#   ・ホストの画面：自分の体・雇った役者は、物と同じ式でいっしょに解く。参加者の体は、重さだけを数える（_pull_with_guests）
#   ・参加者の画面：自分の体だけを引く。ほかの物は、壁と同じ（届いた場所のまま）。ロープの先が動けば、体がついて行く
# 途中を人がつかんでいるロープは、手の所で区切って、区切りごとに解く（手の中は、すべらない）
func _pull(key: String, delta: float) -> void:
	var runs: Array = works.infos[key]["runs"]
	for i in runs.size():
		if not bool(runs[i]["free"]):
			_pull_run("%s#%d" % [key, i], runs[i], delta)


func _pull_run(name_of: String, run: Dictionary, delta: float) -> void:
	var route: Array = run["route"]
	var n := route.size()
	var by_hand: bool = str(route[0]["k"]) == "hand" or str(route[n - 1]["k"]) == "hand"
	var over := float(run["path"]) - float(run["len"])
	if by_hand and not Net.is_host():
		over -= HAND_GIVE
	if over <= 0.0:
		_guests.erase(name_of)
		return
	# 引かれる物ごとに、力の向きをまとめる：[体, 引く向き, 回す向き, 次の点までの長さ, 手でつかんでいるか]
	var items: Array = []
	var place := {}
	for i in n:
		var body: PhysicsBody3D = _anchor_body(route[i])
		var at: Vector3 = route[i]["at"]
		var dir := Vector3.ZERO
		var seg := INF
		for j: int in [i - 1, i + 1]:
			if j < 0 or j >= n:
				continue
			var to: Vector3 = (route[j]["at"] as Vector3) - at
			seg = minf(seg, to.length())
			dir += to.normalized()
		if body == null:
			continue
		if not place.has(body):
			place[body] = items.size()
			items.append([body, Vector3.ZERO, Vector3.ZERO, seg, str(route[i]["k"]) == "hand"])
		var it: Array = items[place[body]]
		it[1] = (it[1] as Vector3) + dir
		if body is RigidBody3D:
			it[2] = (it[2] as Vector3) + (at - _heart(body)).cross(dir)
	# この画面で動かしていない人（ホストから見た、参加者の体）
	var guests: Array = []       # items の番号
	var rate := 0.0
	var k_sum := 0.0
	var load_rate := 0.0         # 物だけの分（人を壁と見たとき、ロープがどれだけ引くか）
	var load_k := 0.0
	for i in items.size():
		var it: Array = items[i]
		var dir: Vector3 = it[1]
		if it[0] is CharacterBody3D:
			if not _hz.owns(it[0]):
				guests.append(i)
				continue
			rate -= (it[0] as CharacterBody3D).velocity.dot(dir)
			k_sum += dir.length_squared() / _person_mass(it)
			continue
		var rb := it[0] as RigidBody3D
		var v := rb.linear_velocity.dot(dir) + rb.angular_velocity.dot(it[2])
		var state := PhysicsServer3D.body_get_direct_state(rb.get_rid())
		var k := dir.length_squared() / maxf(rb.mass, 0.05)
		if state != null:
			k += (it[2] as Vector3).dot(state.inverse_inertia_tensor * (it[2] as Vector3))
		rate -= v
		k_sum += k
		load_rate -= v
		load_k += k
	var most := HAND_PULL if by_hand else MAX_PULL
	var fix := minf(over, 0.3) * (HAND_BETA if by_hand else BETA) / delta
	var lam := 0.0
	if guests.is_empty():
		_guests.erase(name_of)
		if k_sum <= 0.0:
			return
		lam = clampf((rate + fix) / k_sum, 0.0, most)
	else:
		lam = _pull_with_guests(name_of, items, guests, rate, k_sum, over, delta, most, fix)
	for i in items.size():
		var it: Array = items[i]
		if i in guests:
			continue
		if it[0] is CharacterBody3D:
			if bool(it[4]):
				_haul(it, lam, over, clampf(load_rate / load_k, 0.0, most) if load_k > 0.0 else 0.0)
			elif lam > 0.0:
				_hz.tug(it[0], (it[1] as Vector3) * (lam / float(_hz.PERSON_MASS)), it[1], over, float(it[3]))
			continue
		if lam <= 0.0:
			continue
		var rb := it[0] as RigidBody3D
		rb.sleeping = false
		rb.apply_central_impulse((it[1] as Vector3) * lam)
		rb.apply_torque_impulse((it[2] as Vector3) * lam)
		if rb.rolls:
			_roll(rb)


# 物の重心（世界）
func _heart(body: RigidBody3D) -> Vector3:
	var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
	return body.global_position + (state.center_of_mass if state != null else Vector3.ZERO)


# ロープから見た、その人の重さ。手でつかんで立っている人は、踏んばる
func _person_mass(it: Array) -> float:
	return HAND_MASS if bool(it[4]) and _on_feet(it[0]) else float(_hz.PERSON_MASS)


func _on_feet(body: CharacterBody3D) -> bool:
	return body.is_on_floor() or _stands(body)


# ロープが、つかんでいる人の体を引く。踏んばれる分は動かない。ロープが張りきっていたら、それより先へは歩けない
# load＝その人が動かないとしたら、つながっている物がロープを引く力。体の重さより強ければ、足が浮く（自分で歩いて引いた分では、浮かない）
func _haul(it: Array, lam: float, over: float, load: float) -> void:
	var body := it[0] as CharacterBody3D
	var way := (it[1] as Vector3).normalized()
	var dv := (it[1] as Vector3) * (lam / _person_mass(it))
	if float(it[3]) < HAND_JAM:
		dv = way * clampf(-body.velocity.dot(way), 0.0, maxf(dv.dot(way), 0.0))          # 手が滑車まで来た：ぶら下がる
	if _on_feet(body):
		if load * maxf((it[1] as Vector3).y, 0.0) <= HAND_MASS * float(_hz.GRAVITY) / float(Engine.physics_ticks_per_second):
			dv.y = minf(dv.y, 0.0)
		var side := Vector3(dv.x, 0.0, dv.z)
		var l := side.length()
		side = side * (maxf(0.0, l - HAND_GRIP) / l) if l > 0.0001 else Vector3.ZERO
		dv = Vector3(side.x, dv.y, side.z)
	body.velocity += dv
	# 動かない物を引いている・力の上限まで引いている：足が止まる（伸びるほど、ロープのほうへ戻される）
	var flat := Vector3(way.x, 0.0, way.z).normalized() if _on_feet(body) else way
	var back := 1.5 * clampf((over - 0.12) / 0.33, 0.0, 1.0)
	var now := body.velocity.dot(flat)
	if back > 0.0 and now < back:
		body.velocity += flat * (back - now) * clampf((over - 0.12) / 0.1, 0.0, 1.0)


# ホスト：ロープの端に、参加者の体がある。その体は参加者の画面が動かす（ロープの先に、ついて行く）ので、ここでは動かさない。
# 代わりに、その人の「ロープに沿った速さ」をホストが見積もって持っておき、重さのある物として、いっしょに解く
# （重りが軽ければ人が下がり、重ければ人が上がる、を決めるのはホスト。届く場所の遅れには頼らない）。
#   ・床に立っていて、引く力が体の重さより弱い間／上がりきった（JAM）／ついて来ていない（伸びが GUEST_LAG より大きい）：壁と同じ
#   ・それ以外：重さ PERSON_MASS の物。伸びの戻し（BETA）は入れない（参加者の場所は遅れて届くので、入れると粘って動かなくなる）
# 返すのは、物に加える引き（N・s）
func _pull_with_guests(name_of: String, items: Array, guests: Array, rate: float, k_sum: float, over: float, delta: float, most: float, fix: float) -> float:
	var fall := float(_hz.GRAVITY) * delta                     # 人が1コマで得る、落ちる速さ
	var as_wall := clampf((rate + fix) / k_sum, 0.0, most) if k_sum > 0.0 else 0.0
	var speeds: Dictionary = _guests.get(name_of, {})          # items の番号 → ロープに沿った速さ（滑車へ近づく向きが正）
	var free: Array = []
	var free_rate := 0.0
	var free_k := 0.0
	for i: int in guests:
		var it: Array = items[i]
		var up: float = (it[1] as Vector3).y
		var stands := _stands(it[0])
		var mass := _person_mass(it)
		var v := float(speeds.get(i, 0.0))
		if not stands:
			v -= fall * up
		elif v < 0.0:
			v = 0.0
		var jam: float = HAND_JAM if bool(it[4]) else float(_hz.JAM)
		var held: bool = float(it[3]) < jam or over > GUEST_LAG or (stands and v <= 0.0 and as_wall * maxf(up, 0.0) <= mass * fall)
		speeds[i] = 0.0 if held else v
		if not held:
			free.append(i)
			free_rate -= v
			free_k += 1.0 / mass
	_guests[name_of] = speeds
	if free.is_empty():
		return as_wall
	var lam := clampf((rate + free_rate) / (k_sum + free_k), 0.0, most)
	for i: int in free:
		speeds[i] = float(speeds[i]) + lam / _person_mass(items[i])
	return lam


# その人が、何かの上に立っているか（足もとの少し下まで、床か物がある）
func _stands(body: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(body.global_position + Vector3(0, 0.3, 0), body.global_position + Vector3(0, -0.12, 0), Prop.L_WORLD | Prop.L_PROP)
	q.exclude = [(body as CollisionObject3D).get_rid()]
	return not body.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# 引ける物（自由に動く物）。持っている・固定した・動かせない物は、引かれない（壁と同じ）。
# 着けているハーネスなら、着けている人の体。
# 参加者の画面では、自分の体のほかは、全部「壁と同じ」（物も、よその人も、届いた場所のまま。動かすのはホストや、その人の画面）
func _end_body(end: Array) -> PhysicsBody3D:
	if int(end[0]) <= 0:
		return null
	if _worn(int(end[0])):
		var body: CharacterBody3D = _hz.pull_body(int(end[0]))
		return body if body != null and (Net.is_host() or _hz.owns(body)) else null
	if not Net.is_host():
		return null
	var p := _prop(int(end[0])) if int(end[0]) != 0 else null
	if p == null or p.freeze or p.holder != 0 or p.immovable:
		return null
	return p


# 道すじの点で引かれる体：結んだ物・掛けた滑車・角を回っている物・つかんでいる人
func _anchor_body(one: Dictionary) -> PhysicsBody3D:
	match str(one["k"]):
		"end":
			return _end_body(one["end"])
		"via":
			return _via_body(int(one["pid"]))
		"bend":
			return _end_body([int(one["pid"]), Vector3.ZERO]) if int(one["pid"]) != 0 else null
		"hand":
			var body: CharacterBody3D = game.players.get(int(one["who"])) as CharacterBody3D
			return body if body != null and _harness() != null and (Net.is_host() or _hz.owns(body)) else null
	return null


# 滑車：留めてあれば、留めた先の物が引かれる。留めていなければ、滑車そのものが引かれる（動く滑車）
func _via_body(pid: int) -> PhysicsBody3D:
	if pid < 0:
		return _end_body([_cz.via_pid(pid), Vector3.ZERO]) if _crane() != null else null      # 吊りクレーンの滑車：クレーンごと引かれる
	if mounts.has(pid):
		var m: Array = mounts[pid]
		return _end_body([int(m[0]), Vector3.ZERO]) if int(m[0]) != 0 else null
	return _end_body([pid, Vector3.ZERO])


# 引かれている台車は、車輪で転がる（置いてある台車は、ふだん止まりやすくしてある）
func _roll(body: RigidBody3D) -> void:
	if body.physics_material_override == null:
		return
	if not _rolling.has(body.pid):
		_rolling[body.pid] = [body.physics_material_override.friction, 0.0, body.contact_monitor]
	body.contact_monitor = true          # 荷台に載っている物を知るため（_deck_grip）
	body.max_contacts_reported = maxi(body.max_contacts_reported, 16)
	body.physics_material_override.friction = 0.05
	_rolling[body.pid][1] = 0.6


# 転がしている台車は、体ごと摩擦を下げてある（車輪が回る代わり）。そのままだと荷台まで滑り、載せた物が置いていかれるので、
# 荷台の上の物とのあいだの摩擦だけ、もとの強さ（grip）で効かせる。急に引けば、滑って落ちる
func _deck_grip(cart: RigidBody3D, grip: float, delta: float) -> void:
	if cart.freeze or cart.holder != 0:
		return
	var state := PhysicsServer3D.body_get_direct_state(cart.get_rid())
	if state == null:
		return
	var done: Array = []
	for i in state.get_contact_count():
		var other: Object = state.get_contact_collider_object(i)
		if done.has(other) or absf(state.get_contact_local_normal(i).y) < 0.6 or not cart._can_ride(other, state.get_contact_local_position(i).y):
			continue
		done.append(other)
		var load := other as RigidBody3D
		var on := PhysicsServer3D.body_get_direct_state(load.get_rid())
		if on == null:
			continue
		var foot := Vector3(on.transform.origin.x, state.get_contact_local_position(i).y, on.transform.origin.z)
		var slip := state.get_velocity_at_local_position(foot - state.transform.origin) - on.linear_velocity
		slip.y = 0.0
		var hold := minf(grip, load.physics_material_override.friction if load.physics_material_override != null else 1.0)
		# 両方の重さから、滑りを止めるのに要る力。摩擦の上限まで
		var push := (slip / (1.0 / load.mass + 1.0 / cart.mass)).limit_length(hold * load.mass * state.total_gravity.length() * delta)
		load.sleeping = false
		load.apply_central_impulse(push)
		cart.apply_central_impulse(-push)
		var turn := clampf(state.angular_velocity.y - on.angular_velocity.y, -0.2, 0.2)
		load.angular_velocity += Vector3(0, turn, 0)


# 火：燃えている所は、時間がたつと焼き切れる。導火線の先・トーチの炎・燃えている所が触れたロープに、火が移る
func _host_fire(delta: float) -> void:
	var sources: Array = []          # 火のある所 [場所, 届く距離]
	for id: int in rows.keys():
		var row: Dictionary = rows[id]
		if bool(row["cut"]) or float(row["fire"]) < 0.0:
			continue
		row["burn"] = float(row["burn"]) - delta
		var pts := shape_of(id)
		sources.append([_point_at(pts, float(row["fire"])), SPREAD])
		if float(row["burn"]) <= 0.0:
			host_snap(id, float(row["fire"]))
			if not bool(row.get("hand", false)):
				_step(-1000 - id, _next_depth(), _point_at(pts, float(row["fire"])))
	var bk: Node = game.bomb_kit
	if bk != null:
		for cord: Node3D in bk.cords.values():
			if cord.burning and cord.length > 0.02:
				sources.append([cord.tip(), SPREAD])
	for pid: int in flames.keys():
		flames[pid] = float(flames[pid]) - delta
		var t := _prop(pid)
		if t == null or float(flames[pid]) <= 0.0:
			flames.erase(pid)
			_changed()
			continue
		var head: Vector3 = t.global_transform * TORCH_HEAD
		sources.append([head, FLAME_REACH])
		_torch_reach(head)
	for id: int in rows.keys():
		var row: Dictionary = rows[id]
		if bool(row["cut"]) or float(row["fire"]) >= 0.0:
			continue
		var pts := shape_of(id)
		for src: Array in sources:
			var hit := _nearest(pts, src[0])
			if float(hit[1]) <= float(src[1]):
				host_ignite(id, float(hit[0]))
				break


# トーチの炎：導火線の端・こぼれた火薬・爆弾の口に、火が移る
func _torch_reach(head: Vector3) -> void:
	var bk: Node = game.bomb_kit
	if bk == null:
		return
	for cord: Node3D in bk.cords.values():
		if cord.burning:
			continue
		if cord.tip().distance_to(head) <= FLAME_REACH:
			_light_cord(cord, 1)
		elif cord.root().distance_to(head) <= FLAME_REACH:
			_light_cord(cord, 0)
	bk._touch_spills(head, FLAME_REACH * 0.6, 0.0)
	var bomb: RigidBody3D = game.get("fx")
	if bomb != null and not bomb.absent and bomb.holder == 0 and bomb.mouth().distance_to(head) <= FLAME_REACH + 0.1 and bk.bomb_cord() == null:
		_blow(bomb)


# ボタン：上に物が載っている・人が乗っていると、押されている。押された瞬間に鳴る
func _host_buttons(delta: float) -> void:
	for p: RigidBody3D in parts:
		if p.kind != "buzzer":
			continue          # 載る・踏むで鳴るのは、押しボタンだけ
		var gap := float(_pressed.get(p.pid, -1.0))
		if gap > 0.0:
			_pressed[p.pid] = gap - delta
		if p.absent or p.holder != 0 or p.global_basis.y.y < 0.6 or _hung(p.pid):
			continue
		var by := _weighed(p)            # 0＝何も無い、1＝物、2＝人
		var down := by > 0
		var was := gap > -0.5            # 押されたまま（または、鳴ったすぐあと）
		if down and not was:
			host_ring(p, _next_depth() if by == 1 else 0)
		elif not down and gap <= 0.0:
			_pressed[p.pid] = -1.0
		elif down and gap <= 0.0:
			_pressed[p.pid] = 0.0        # 押されたまま：離れるまで、鳴らない


func _weighed(bell: RigidBody3D) -> int:
	var shape := BoxShape3D.new()
	shape.size = Vector3(bell.half.x * 1.5, 0.12, bell.half.z * 1.5)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(bell.global_basis.orthonormalized(), bell.global_transform * Vector3(0, bell.half.y * 2.0 + 0.03, 0))
	q.collision_mask = Prop.L_PROP | Prop.L_CHAR
	q.exclude = [bell.get_rid()]
	for hit: Dictionary in bell.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var body: Object = hit["collider"]
		if body is CharacterBody3D:
			return 2
		if body is RigidBody3D and "pid" in body and not body.absent and body.mass >= PRESS_MASS and body.holder == 0:
			return 1
	return 0


# ---- 同期と記録（"rig" の合図） ----

func snapshot() -> Dictionary:
	var p := {}
	for who: int in pending:
		p[who] = (pending[who] as Dictionary).duplicate(true)
	return {"rows": rows.duplicate(true), "holds": holds.duplicate(true), "bends": works.bends(), "pending": p, "mounts": mounts.duplicate(true), "wires": wires.duplicate(true), "flames": flames.duplicate(), "timers": timers.duplicate(), "ticking": ticking.duplicate(), "fans": fans.duplicate(), "next": _next}


func _changed() -> void:
	_dirty = true
	_send_t = minf(_send_t, 0.0)


func _broadcast() -> void:
	_dirty = false
	_send_t = 0.25
	game.host_ev("rig", [snapshot()])


func hook_events() -> Array:
	return ["rig", "rig_ring", "rig_punch", "rig_hit", "rig_wind"]


func hook_rec_events() -> Array:
	return ["rig", "rig_ring", "rig_punch", "rig_hit", "rig_wind"]


func hook_event(n: String, a: Array) -> void:
	if n == "rig":
		if not Net.is_host() or _playback or game.replaying:
			_apply(a[0])
	elif n == "rig_ring":
		_ring_seen(int(a[0]))
	elif n == "rig_punch":
		_gloves[int(a[0])] = [0.0, float(a[1])]
	elif n == "rig_hit":
		_hit_seen(int(a[0]), float(a[1]), a[2], a[3], bool(a[4]))
	elif n == "rig_wind":
		_wind_seen(int(a[0]))


func _apply(data: Dictionary) -> void:
	rows = (data.get("rows", {}) as Dictionary).duplicate(true)
	holds = (data.get("holds", {}) as Dictionary).duplicate(true)
	works.take_bends(data.get("bends", {}))
	pending = (data.get("pending", {}) as Dictionary).duplicate(true)
	mounts = (data.get("mounts", {}) as Dictionary).duplicate(true)
	wires = (data.get("wires", {}) as Dictionary).duplicate(true)
	flames = (data.get("flames", {}) as Dictionary).duplicate()
	timers = (data.get("timers", {}) as Dictionary).duplicate()
	ticking = (data.get("ticking", {}) as Dictionary).duplicate()
	fans = (data.get("fans", {}) as Dictionary).duplicate()
	_next = int(data.get("next", _next))


func hook_sync(who: int) -> void:
	if multiplayer.is_server() and who != multiplayer.get_unique_id():
		game.ev.rpc_id(who, "rig", [snapshot()])


# ホストが前の状態へ戻す（撮り直し・見返しの終わり）。束の長さも、戻した分だけ合わせる
func _restore(data: Dictionary) -> void:
	if data.is_empty():
		return
	var before := _in_use()
	_quiet()
	for pid: int in mounts.keys():
		if not (data.get("mounts", {}) as Dictionary).has(pid) and _prop(pid) != null:
			host_unmount(_prop(pid))
	_apply(data)
	holds.clear()
	_use(_in_use() - before)
	for pid: int in mounts:
		var m: Array = mounts[pid]
		var p := _prop(pid)
		var onto := _prop(int(m[0])) if int(m[0]) != 0 else null
		if p != null and onto != null:
			p.add_collision_exception_with(onto)
			onto.add_collision_exception_with(p)
	_broadcast()


# 走っている合図・溜めているパンチを、なかったことにする
func _quiet() -> void:
	_signals.clear()
	_shoving.clear()
	_punching.clear()
	_cool.clear()
	for p: RigidBody3D in parts:
		if p.kind == "buzzer":
			_pressed[p.pid] = 0.3          # 物が載ったまま戻っても、鳴り出さないように


# その物のケーブルを、全部抜く（ワゴンに掛けて戻した部品）
func host_unplug(pid: int) -> void:
	var had: bool = wires.has(pid)
	wires.erase(pid)
	for bell: int in wires:
		if (wires[bell] as Array).has(pid):
			(wires[bell] as Array).erase(pid)
			had = true
	timers.erase(pid)
	ticking.erase(pid)
	flames.erase(pid)
	if had:
		_changed()


# 試し運転の前へ戻す（ホスト。rig_run.gd）。戻すのは、仕掛けが動いて変わった所だけ：焼き切れたロープ・巻いてあった時計・炎・風。
# 動いたあとに、手で結んだ・ほどいた・つないだ・留めた分は、そのまま残す
func rewind(data: Dictionary) -> void:
	_quiet()
	var before := _in_use()
	var was: Dictionary = data.get("rows", {})
	for id: int in rows:
		if was.has(id) and not bool(was[id]["cut"]) and (bool(rows[id]["cut"]) or float(rows[id]["fire"]) >= 0.0):
			rows[id] = (was[id] as Dictionary).duplicate(true)
			rows[id]["fire"] = -1.0
	_use(_in_use() - before)
	flames.clear()
	ticking.clear()
	fans = (data.get("fans", {}) as Dictionary).duplicate()
	timers.clear()
	for pid: int in data.get("timers", {}):
		if waiting(pid):
			timers[pid] = float(data["timers"][pid])
	_broadcast()


func _in_use() -> float:
	var total := 0.0
	for row: Dictionary in rows.values():
		total += _own_len(row)
	return total


# その線の、ほんとうの長さ（たぐっている途中は、まだ長い）
func _own_len(row: Dictionary) -> float:
	return float(row.get("reel", row["len"]))


# 足りないロープを結んだとき：たぐって、ほんとうの長さまで縮める（つながった重りが、その分ゆっくり上がる）
func _reel(delta: float) -> void:
	for row: Dictionary in rows.values():
		if not row.has("reel"):
			continue
		row["len"] = move_toward(float(row["len"]), float(row["reel"]), REEL_SPEED * delta)
		if is_equal_approx(float(row["len"]), float(row["reel"])):
			row.erase("reel")


func hook_take_ready() -> void:
	_before_take = snapshot()


func hook_take_start() -> void:
	game._rec_events.append([0.0, "rig", [snapshot()]])


func hook_retake() -> void:
	if Net.is_host():
		_restore(_before_take)


func hook_playback(on: bool) -> void:
	if on:
		_live = snapshot()
		_playback = true
	else:
		_playback = false
		_pulses.clear()
		_gloves.clear()
		_shake.clear()
		_restore(_live)


# 帰社：ロープは全部ほどいて束へ戻し（焼けた分は戻らない）、滑車を外し、ケーブルを抜く。部品は置き場所へ戻る（production_flow.gd）
func hook_return_office() -> void:
	if not Net.is_host():
		return
	for p: RigidBody3D in parts:
		if mounts.has(p.pid):
			host_unmount(p)
	for row: Dictionary in rows.values():
		if not bool(row["cut"]) and not bool(row.get("scrap", false)):
			_use(-_own_len(row))
	rows.clear()
	holds.clear()
	pending.clear()
	wires.clear()
	flames.clear()
	timers.clear()
	ticking.clear()
	fans.clear()
	_quiet()
	_broadcast()


# 爆発：そばの結んだロープは、その場で切れる
func hook_core_event(n: String, a: Array) -> void:
	if n != "burst":
		return
	var pos: Vector3 = a[0]
	var reach := BLAST_CUT * maxf(float(a[1]) if a.size() > 1 else 0.0, 0.6)
	works.blast(pos, reach * 2.2)
	if not Net.is_host() or _playback or game.replaying:
		return
	for id: int in rows.keys():
		if bool(rows[id]["cut"]):
			continue
		var hit := _nearest(shape_of(id), pos)
		if float(hit[1]) <= reach:
			host_snap(id, float(hit[0]))


# ---- 全員の画面：見た目 ----

# 燃えている所の時計（全員の画面で進める。ホストの決めた状態が届くたびに、そろう）
func _tick_fire(delta: float) -> void:
	if Net.is_host() and not _playback and not game.replaying:
		return
	for row: Dictionary in rows.values():
		if not bool(row["cut"]) and float(row["fire"]) >= 0.0:
			row["burn"] = maxf(0.0, float(row["burn"]) - delta)
	for pid: int in flames.keys():
		flames[pid] = float(flames[pid]) - delta
		if float(flames[pid]) <= 0.0:
			flames.erase(pid)
	for pid: int in timers.keys():
		if not waiting(pid) and not _hung(pid):
			timers[pid] = maxf(0.0, float(timers[pid]) - delta)
	for pid: int in fans.keys():
		if float(fans[pid]) >= 0.0:
			fans[pid] = maxf(0.0, float(fans[pid]) - delta)


# 部品の、動く所（GLB の中の名前）
func _bit(p: Node, name_of: String) -> Node3D:
	if p.visual == null:
		return null
	var key := "bit_" + name_of
	if not p.has_meta(key):
		p.set_meta(key, p.visual.find_child(name_of, true, false))
	var found: Variant = p.get_meta(key)
	return found if is_instance_valid(found) else null


# 鳴った（全員の画面）：鳴った物が動き、つないだケーブルの中を、こぶが走り出す
func _ring_seen(pid: int) -> void:
	var b := _prop(pid)
	if b == null:
		return
	for dev: int in wires.get(pid, []):
		var d := _prop(dev)
		if d != null:
			_pulses.append([pid, dev, 0.0, signal_sec(b, d)])
	if b.kind == "rig_wagon":
		if _wagon() != null:
			_wagon().horn_seen()
		return
	if b.kind == "timer":
		Sfx.play("phone_ring", b.global_position)
		_shake[pid] = 1.5
		return
	Sfx.play("cue", b.global_position)
	_lit[pid] = 0.7
	# 深く沈んで、行きすぎて戻る
	var cap := _bit(b, "Cap")
	if cap != null:
		var rest: float = cap.get_meta("rest", cap.position.y)
		cap.set_meta("rest", rest)
		var tw := cap.create_tween()
		tw.tween_property(cap, "position:y", rest - 0.04, 0.05)
		tw.tween_property(cap, "position:y", rest + 0.012, 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_property(cap, "position:y", rest, 0.09)
	var body: Node3D = b.visual
	var sq := body.create_tween()
	sq.tween_property(body, "scale", Vector3(1.12, 0.78, 1.12), 0.05)
	sq.tween_property(body, "scale", Vector3(0.96, 1.08, 0.96), 0.1)
	sq.tween_property(body, "scale", Vector3.ONE, 0.12)


# ねじを巻いた：後ろのちょうねじが、ぐりっと回る
func _wind_seen(pid: int) -> void:
	var t := _prop(pid)
	if t == null:
		return
	Sfx.play("rig_wind", t.global_position)
	var key := _bit(t, "Key")
	if key != null:
		var tw := key.create_tween()
		tw.tween_property(key, "rotation:z", key.rotation.z + PI * 0.75, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var sq := (t.visual as Node3D).create_tween()
	sq.tween_property(t.visual, "scale", Vector3(1.05, 0.93, 1.05), 0.07)
	sq.tween_property(t.visual, "scale", Vector3.ONE, 0.13)


# げんこつが当たった（全員の画面）：自分が殴られたら、自分の体を飛ばす。雇った役者は、ホストが飛ばす
func _hit_seen(pid: int, reach: float, people: Array, dir: Vector3, touched: bool) -> void:
	var p := _prop(pid)
	if p == null:
		return
	Sfx.play("rig_punch", p.global_position)
	if touched:
		Sfx.play("thump", p.global_position)
		pop(p.global_transform * (GLOVE_AT + Vector3(0, 0, GLOVE_TIP + reach)), 0.5)
	if _playback or game.replaying:
		return
	var push := dir * 6.0 + Vector3(0, 3.4, 0)
	var me: Node = game.local_player()
	if me != null and int(me.peer_id) in people:
		me.knock(push)
	if Net.is_host():
		for who: int in people:
			if who < 0 and -who - 1 < (game.actors as Array).size():
				game.actors[-who - 1].knock(push)


# 漫画の、当たった印（とがった星がぱっと開いて消える。制作班にだけ見える。映画には映らない）
func pop(at: Vector3, size: float) -> void:
	var star := MeshInstance3D.new()
	star.mesh = _star_mesh()
	star.layers = CREW_LAYER
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star.top_level = true
	add_child(star)
	star.global_position = at
	var cam := get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_to(at) > 0.2:
		star.look_at(cam.global_position, Vector3.UP, true)
	star.rotate_object_local(Vector3.BACK, randf() * TAU)
	star.scale = Vector3.ONE * size * 0.2
	var tw := star.create_tween()
	tw.tween_property(star, "scale", Vector3.ONE * size, 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.07)
	tw.tween_property(star, "scale", Vector3(size * 0.02, size * 0.9, 1.0), 0.1)
	tw.tween_callback(star.queue_free)


static var _star: ArrayMesh


static func _star_mesh() -> ArrayMesh:
	if _star != null:
		return _star
	_star = ArrayMesh.new()
	for layer: Array in [[1.0, 0.0, Color("e8452c")], [0.72, 0.01, Color("ffd23f")], [0.4, 0.02, Color("fff6dc")]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 18:
			var far := (1.0 if i % 4 == 0 else 0.78) if i % 2 == 0 else 0.5
			var next := (1.0 if (i + 1) % 4 == 0 else 0.78) if (i + 1) % 2 == 0 else 0.5
			var a := TAU * float(i) / 18.0
			var b := TAU * float(i + 1) / 18.0
			var z := float(layer[1])
			st.add_vertex(Vector3(0, 0, z))
			st.add_vertex(Vector3(cos(b) * next, sin(b) * next, 0) * float(layer[0]) + Vector3(0, 0, z))
			st.add_vertex(Vector3(cos(a) * far, sin(a) * far, 0) * float(layer[0]) + Vector3(0, 0, z))
		st.commit(_star)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = layer[2]
		_star.surface_set_material(_star.get_surface_count() - 1, mat)
	return _star


func _process(delta: float) -> void:
	_show_fans(delta)
	if game == null or works == null:
		return
	works.show_all(ropes_now())
	_turn_wheels()
	_show_cables(delta)
	_show_dials(delta)
	_show_gloves(delta)
	for pid: int in _lit.keys():
		_lit[pid] = float(_lit[pid]) - delta
		var b := _prop(pid)
		var ring := _bit(b, "Ring") as MeshInstance3D if b != null else null
		if ring != null:
			ring.material_override = _glow_mat() if float(_lit[pid]) > 0.0 else null
		if float(_lit[pid]) <= 0.0:
			_lit.erase(pid)
	_show_sparks()
	_show_flames()


static var _glow: StandardMaterial3D


static func _glow_mat() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.albedo_color = Color("fff3c4")
		_glow.emission_enabled = true
		_glow.emission = Color("ffe27a")
		_glow.emission_energy_multiplier = 3.2
	return _glow


# ケーブルの差し込み口
func plug_at(p: Node3D) -> Vector3:
	if p == game.get("fx"):
		return p.global_transform * Vector3(0, 0.08, 0)
	return p.global_transform * (PLUGS.get(p.kind, Vector3(0, 0.05, 0)) as Vector3)


# ケーブルの道すじ：口から床へ垂れ、床を少しくねりながら這って、相手の口へ上がる
func _cable_path(b: Node3D, d: Node3D) -> PackedVector3Array:
	var a := plug_at(b)
	var z := plug_at(d)
	var key := "%d:%d" % [b.pid, d.pid]
	var old: Array = _paths.get(key, [])
	if not old.is_empty() and a.distance_squared_to(old[0]) < 0.0001 and z.distance_squared_to(old[1]) < 0.0001:
		return old[2]
	var flat := Vector3(z.x - a.x, 0.0, z.z - a.z)
	var span := flat.length()
	var side := flat.normalized().cross(Vector3.UP) if span > 0.01 else Vector3.RIGHT
	var steps := clampi(int(span / 0.1), 8, 90)
	var phase := float((int(b.pid) * 37 + int(d.pid) * 11) % 7)
	var wave := minf(0.2, span * 0.1)
	var space := b.get_world_3d().direct_space_state
	var pts := PackedVector3Array()
	var ground := minf(a.y, z.y)
	for i in steps + 1:
		var t := float(i) / float(steps)
		var p := a.lerp(z, t) + side * sin(t * PI) * sin(t * PI * 2.0 * maxf(1.0, span / 3.0) + phase) * wave
		if i % 3 == 0:
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, maxf(a.y, z.y) + 0.3, p.z), Vector3(p.x, minf(a.y, z.y) - 4.0, p.z), Prop.L_WORLD)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				ground = (hit["position"] as Vector3).y + CABLE_R
		var near_a := pow(maxf(0.0, 1.0 - t * span / 0.5), 2.0) if span > 0.3 else 1.0 - t
		var near_z := pow(maxf(0.0, 1.0 - (1.0 - t) * span / 0.5), 2.0) if span > 0.3 else t
		p.y = ground + (a.y - ground) * near_a + (z.y - ground) * near_z
		pts.append(p)
	_paths[key] = [a, z, pts]
	return pts


# ケーブルと、中を走る合図（飲みこんだ卵のように、こぶが進む。先で光る）
func _show_cables(delta: float) -> void:
	for i in range(_pulses.size() - 1, -1, -1):
		_pulses[i][2] = float(_pulses[i][2]) + delta
		if float(_pulses[i][2]) >= float(_pulses[i][3]):
			_pulses.remove_at(i)
	var cables: Array[Transform3D] = []
	var lumps: Array[Transform3D] = []
	for bell: int in wires:
		var b := _prop(bell)
		for dev: int in wires[bell]:
			var d := _prop(dev)
			if b == null or d == null:
				continue
			var pts := _cable_path(b, d)
			for i in pts.size() - 1:
				_seg(pts[i], pts[i + 1], cables)
			for row: Array in _pulses:
				if int(row[0]) != bell or int(row[1]) != dev:
					continue
				var total := _length(pts)
				var head := total * clampf(float(row[2]) / maxf(float(row[3]), 0.01), 0.0, 1.0)
				# 前がふくらみ、後ろへ細る（進む向きが分かる）
				for k in 9:
					var u := head - 0.045 * float(k)
					if u < 0.02:
						break
					var fat := 1.2 + 2.6 * sin(PI * pow((float(k) + 0.6) / 9.6, 0.6))
					_seg(_point_at(pts, u), _point_at(pts, u - 0.05), lumps, fat)
	_fill(_cables, cables)
	_fill(_lumps, lumps)


# 滑車の車：掛けたロープが動いた分だけ回る
func _turn_wheels() -> void:
	for key: String in works.infos:
		var info: Dictionary = works.infos[key]
		var anch: Array = info["anch"]
		var before := 0.0
		for i in range(1, anch.size() - 1):
			before += Works.Line.length_of(info["paths"][i - 1])
			if str(anch[i]["k"]) == "hand":
				before = 0.0
				continue
			var p := _prop(int(anch[i]["pid"])) if int(anch[i]["pid"]) > 0 else null
			var wheel := _bit(p, "Wheel") if p != null else null
			if wheel == null:
				continue
			var tag := "len_%s_%d" % [key, i]
			var slip: float = float(p.get_meta(tag, before)) - before       # 手前の側から、先の側へ動いた長さ
			p.set_meta(tag, before)
			if absf(slip) < 0.0005 or absf(slip) > 0.5:
				continue
			var way: PackedVector3Array = info["paths"][i - 1]
			var a := way[way.size() - 2] - way[way.size() - 1]
			var ahead: PackedVector3Array = info["paths"][i]
			var b: Vector3 = ahead[1] - ahead[0] if ahead.size() > 1 else Vector3.DOWN
			var rim := -(a.normalized() + b.normalized()).normalized() * 0.076
			var turn := signf(rim.cross(b.normalized() - a.normalized()).dot(wheel.global_basis.z))
			wheel.rotate_object_local(Vector3.BACK, turn * slip / 0.076)


# げんこつの場所：溜めて引っ込み → 飛び出して行きすぎ → 伸びたまま震え → かくかくと戻る
static func glove_push(t: float, reach: float) -> float:
	if t < PUNCH_WIND:
		return -0.075 * sin(t / PUNCH_WIND * PI * 0.5)
	t -= PUNCH_WIND
	if t < PUNCH_OUT:
		return lerpf(-0.075, reach * 1.04, 1.0 - pow(1.0 - t / PUNCH_OUT, 2.0))
	t -= PUNCH_OUT
	if t < PUNCH_HOLD:
		return reach * (1.0 + 0.05 * exp(-t * 12.0) * cos(t * 70.0))
	t -= PUNCH_HOLD
	var k := clampf(t / PUNCH_BACK, 0.0, 1.0)
	var notch := floorf(k * 5.0) / 5.0 + smoothstep(0.35, 1.0, fmod(k * 5.0, 1.0)) / 5.0
	return reach * (1.0 - minf(notch, 1.0))


# びっくりパンチ：げんこつと、伸び縮みする腕（ひし形の柵）
func _show_gloves(delta: float) -> void:
	var bars: Array[Transform3D] = []
	for pid: int in _gloves.keys():
		var p := _prop(pid)
		var row: Array = _gloves[pid]
		row[0] = float(row[0]) + delta
		var t := float(row[0])
		var glove := _bit(p, "Glove") if p != null else null
		if glove == null or t > PUNCH_WIND + PUNCH_OUT + PUNCH_HOLD + PUNCH_BACK:
			if glove != null:
				glove.position = glove.get_meta("rest", glove.position)
				glove.scale = Vector3.ONE
				p.visual.scale = Vector3.ONE
			_gloves.erase(pid)
			continue
		if not glove.has_meta("rest"):
			glove.set_meta("rest", glove.position)
		var push := glove_push(t, float(row[1]))
		glove.position = (glove.get_meta("rest") as Vector3) + Vector3(0, 0, push)
		if t < PUNCH_WIND:
			var k := t / PUNCH_WIND
			p.visual.scale = Vector3(1.0 + 0.1 * k, 1.0 - 0.13 * k, 1.0 - 0.08 * k)      # 縮こまる
			glove.scale = Vector3(1.0 + 0.08 * k, 1.0 + 0.08 * k, 1.0 - 0.15 * k)
		elif t < PUNCH_WIND + PUNCH_OUT:
			p.visual.scale = Vector3(0.94, 1.03, 1.1)                                     # 伸びる
			glove.scale = Vector3(0.86, 0.86, 1.35)
		else:
			var ease := exp(-(t - PUNCH_WIND - PUNCH_OUT) * 10.0)
			p.visual.scale = Vector3.ONE.lerp(Vector3(1.08, 0.95, 0.92), ease)
			glove.scale = Vector3.ONE.lerp(Vector3(1.22, 1.22, 0.74), ease)               # 当たってつぶれる
		if push > 0.04:
			var cells := 6
			var step := (push + 0.02) / float(cells)
			var high := sqrt(maxf(0.0009, 0.034 - step * step)) * 0.5
			for i in cells:
				var z0 := GLOVE_AT.z - 0.02 + step * float(i)
				for side: float in [-1.0, 1.0]:
					var from := Vector3(side * 0.016, GLOVE_AT.y - high * side, z0)
					var to := Vector3(side * 0.016, GLOVE_AT.y + high * side, z0 + step)
					_seg(p.global_transform * from, p.global_transform * to, bars)
	_fill(_arms, bars)


func _seg(a: Vector3, b: Vector3, out: Array[Transform3D], fat: float = 1.0) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var y := d / l
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	out.append(Transform3D(Basis(x * fat, y * l, z * fat), (a + b) * 0.5))


func _fill(mmi: MultiMeshInstance3D, list: Array[Transform3D]) -> void:
	var mm := mmi.multimesh
	var n := mini(list.size(), mm.instance_count)
	for i in n:
		mm.set_instance_transform(i, list[i])
	mm.visible_instance_count = n


# 目覚まし時計：赤い針が残りを指す（1周＝WIND_MAX 秒）。動いている間は、1秒ごとにこくっと揺れ、鳴る前の3秒は、震えがだんだん大きくなる。
# 鳴っている間は、つちがベルを打ち、体ごと跳ねる。点火トーチ：炎が出ている間は、コックが開く
func _show_dials(delta: float) -> void:
	var now := float(Time.get_ticks_msec()) * 0.001
	for p: RigidBody3D in parts:
		if p.absent:
			continue
		if p.kind == "igniter":
			var valve := _bit(p, "Valve")
			if valve != null:
				valve.rotation.z = lerp_angle(valve.rotation.z, PI * 0.5 if flames.has(p.pid) else 0.0, clampf(delta * 14.0, 0.0, 1.0))
			continue
		if p.kind != "timer":
			continue
		var left := float(timers.get(p.pid, 0.0))
		var hand := _bit(p, "Hand")
		if hand != null:
			hand.rotation.z = -TAU * left / WIND_MAX
		var hammer := _bit(p, "Hammer")
		var body: Node3D = p.visual
		var ring := float(_shake.get(p.pid, 0.0))
		if ring > 0.0:
			_shake[p.pid] = ring - delta
			var beat := signf(sin(now * TAU * 13.0))
			if hammer != null:
				hammer.rotation.z = beat * 0.43
			body.rotation.z = beat * 0.05
			body.position.y = absf(sin(now * TAU * 6.5)) * 0.05 * minf(1.0, ring)
			if ring - delta <= 0.0:
				_shake.erase(p.pid)
				body.rotation.z = 0.0
				body.position.y = 0.0
				if hammer != null:
					hammer.rotation.z = 0.0
			continue
		if left > 0.0 and not waiting(p.pid) and not _hung(p.pid):
			var whole := ceilf(left)
			var part := whole - left
			body.rotation.z = (0.05 if int(whole) % 2 == 0 else -0.05) * exp(-part * 9.0) * cos(part * 26.0)
			if left < 3.0:
				body.rotation.z += sin(now * 60.0) * 0.022 * (1.0 - left / 3.0)
			if float(p.get_meta("tick", -1.0)) != whole:
				p.set_meta("tick", whole)
				Sfx.play("rig_tick", p.global_position)
		elif body.rotation.z != 0.0:
			body.rotation.z = 0.0


# 燃えている所の火花（導火線と同じ形）
func _show_sparks() -> void:
	var want := {}
	for id: int in rows:
		var row: Dictionary = rows[id]
		if not bool(row["cut"]) and float(row["fire"]) >= 0.0:
			want[id] = _point_at(shape_of(id), float(row["fire"]))
	for id: int in _sparks.keys():
		if not want.has(id):
			(_sparks[id] as Node).queue_free()
			_sparks.erase(id)
	for id: int in want:
		if not _sparks.has(id):
			_sparks[id] = _spark()
		(_sparks[id] as Node3D).global_position = want[id]
		var light: OmniLight3D = (_sparks[id] as Node3D).get_child(1)
		light.light_energy = 2.4 + randf() * 1.6


func _spark() -> Node3D:
	var root := Node3D.new()
	root.top_level = true
	add_child(root)
	var ember := MeshInstance3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.05
	dot.height = 0.1
	ember.mesh = dot
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.86, 0.45)
	ember.material_override = glow
	root.add_child(ember)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.25)
	light.omni_range = 3.2
	light.light_energy = 3.0
	root.add_child(light)
	var sparks := CPUParticles3D.new()
	sparks.amount = 18
	sparks.lifetime = 0.35
	sparks.direction = Vector3.UP
	sparks.spread = 70.0
	sparks.initial_velocity_min = 0.8
	sparks.initial_velocity_max = 2.2
	sparks.gravity = Vector3(0, -5.0, 0)
	var bit := SphereMesh.new()
	bit.radius = 0.016
	bit.height = 0.032
	bit.radial_segments = 4
	bit.rings = 2
	bit.material = glow
	sparks.mesh = bit
	root.add_child(sparks)
	return root


# 送風機：羽根が回り、正面へ風の筋が流れる（白い細い筋の粒）
func _show_fans(delta: float) -> void:
	if game == null:
		return
	for pid: int in _gusts.keys():
		if not fans.has(pid) or _prop(pid) == null:
			(_gusts[pid] as CPUParticles3D).emitting = false
	for pid: int in fans:
		var f := _prop(pid)
		if f == null:
			continue
		var hub: Node3D = f.visual.find_child("fan_blade_rotation", true, false) if f.visual != null else null
		if hub != null:
			hub.rotate_object_local(Vector3.BACK, delta * 24.0)
		if not _gusts.has(pid) or not is_instance_valid(_gusts[pid]):
			_gusts[pid] = _gust()
		var g: CPUParticles3D = _gusts[pid]
		g.global_transform = Transform3D(f.global_basis.orthonormalized(), fan_hub(f))
		g.emitting = true


func _gust() -> CPUParticles3D:
	var g := CPUParticles3D.new()
	g.amount = 60
	g.lifetime = 0.7
	g.local_coords = false
	g.direction = Vector3.BACK
	g.spread = 16.0
	g.initial_velocity_min = 7.0
	g.initial_velocity_max = 10.0
	g.gravity = Vector3.ZERO
	g.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	g.emission_sphere_radius = 0.35
	g.particle_flag_align_y = true
	var streak := BoxMesh.new()
	streak.size = Vector3(0.03, 0.6, 0.03)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.85)
	streak.material = mat
	g.mesh = streak
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.25, Color(1, 1, 1, 1.0))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	g.color_ramp = fade
	mat.vertex_color_use_as_albedo = true
	g.top_level = true
	add_child(g)
	return g


# トーチの炎（vfx/vfx_fire.gd）
func _show_flames() -> void:
	for pid: int in _fx.keys():
		if not flames.has(pid) or _prop(pid) == null:
			var fx: Node = _fx[pid]
			if is_instance_valid(fx):
				fx.extinguish()
			_fx.erase(pid)
	for pid: int in flames:
		var t := _prop(pid)
		if t == null:
			continue
		if not _fx.has(pid) or not is_instance_valid(_fx[pid]):
			_fx[pid] = VfxFire.spawn(self, t.global_transform * TORCH_HEAD, 0.4, -1.0)
		(_fx[pid] as Node3D).global_position = t.global_transform * TORCH_HEAD
