extends Node
## 夜の撮影（依頼の "night"）。1日目の紹介動画は夜に撮る（2026-11-13 ユーザー「紹介動画は夜でいいよ。ライトのチュートリアルも入れる」）。
##   ・ふつうに遊ぶ1日目は、撮影の途中で日が暮れる（同日「準備中にだんだん暗くなって、その時にライトをバズ山が教える」）：
##     2カット目までは昼。3カット目の用意に入ると、DUSK_SEC 秒かけて夕方 → 夜になる（時計ではなく、撮影の進みで暮れる。
##     ゆっくり覚えている人が、はじめから暗い中で撮ることにならないように。2026-12-24）。
##     昼の間は、日の光で顔が明るい（sunlit。judge.gd がライトを問わない）。だから、暗くなって初めてライトが要る。
##     暗くなると、講師がライトを教える（features/day1_guide.gd）。用意が先に全部済んだら、急いで暮れる（hurry）
##   ・そのほかの夜の依頼は、受けている間ずっと夜（2 秒かけて替える）
##   ・夕方から始まる依頼（"dusk"。屋上の逃走）：現場に着くと夕焼けで、役がそろうと日が暮れて、夜に撮る。暮れたら、昼には戻らない
##   ・昼 → 夕方（日が傾いて影が長くなり、空が橙）→ 夜（青い月明かり、空は紺）。目で見る現場も、撮影カメラの映像も同じ
##   ・顔の明るさの判定は、もとから光の当たり方（judge.gd の brightness）で決めている。夜はライトが要る、が見て分かる
##   ・見返し・上映では、撮った時の空に戻す（カットの間に日が暮れるので、昼のカットが夜に映っていた。2026-12-24）。
##     本番の記録（game._rec_events）に、暗さが変わるたびに "sky" を残して、流す時に同じ所で受け取る
## 舞台（stage.gd）の日の光と、拠点の空（production_flow.gd・production_look.gd）は書き換えず、元の値を覚えておいて掛け合わせる
## 全員の画面で、そろって届いている依頼・日にち・場面から決める（合図は要らない。少しのずれは、ゆっくり追うのでならす）
const BLEND_SEC := 2.0                # 夜の依頼で、昼 → 夜にかける秒数（急いで暮れる時も）
const Dust := preload("res://scripts/toon_dust.gd")
const DUST_DUSK := Color(0.72, 0.53, 0.47)      # 足もとの土煙の色（光を受けない絵なので、空に合わせて暗くする）
const DUST_NIGHT := Color(0.34, 0.37, 0.5)
const DUSK_SCENE := 2                 # 1日目：この番号の場面（3カット目）の用意に入ると、暮れ始める
const DUSK_SEC := 22.0                # 1日目：暮れ始めてから、夜になりきるまでの秒数
const NOTE_STEP := 0.04               # 暗さがこれだけ変わるたびに、本番の記録に残す
const DUSK_START := 0.4               # 夕方から始まる依頼："dusk" で着いた時の暗さ
const SET_SEC := 4.0                  # 場面のつづきの日暮れ（"sunset"）：昼から夜になりきるまでの秒数
const DARK := 0.8                     # これより暗ければ「暗くなった」（講師がライトを教える）
# 夕方（night = 0.5）
const DUSK_SUN := 0.75
const DUSK_SUN_COLOR := Color(1.0, 0.6, 0.36)
const DUSK_PITCH := -13.0             # 日の高さ（度）。低いほど影が長い
const DUSK_AMBIENT := 0.7
const DUSK_AMBIENT_COLOR := Color(0.95, 0.72, 0.62)
const DUSK_SKY := [Color("41558c"), Color("f0956a"), Color("9a7462"), Color("4c4242")]
const DUSK_SKY_ENERGY := 0.8
const DUSK_FOG := Color("c98f73")
# 夜（night = 1）
const SUN_ENERGY := 0.16              # 日の光（月明かり）の強さの倍率
const SUN_COLOR := Color(0.55, 0.66, 1.0)
const FILL_ENERGY := 0.35
const AMBIENT := 0.32                 # 環境光の倍率
const AMBIENT_COLOR := Color(0.42, 0.5, 0.78)
const NIGHT_SKY := [Color("0b1326"), Color("27304a"), Color("1c2130"), Color("0d1018")]
const SKY_ENERGY := 0.35
const FOG_COLOR := Color("1d2438")
const EYE := 2.4                      # 夜の現場で、裏方の目が慣れる：自分の目で見る時だけ、環境光をこの倍にする（撮影カメラの映像は暗いまま）

var game: Node
var force := false                    # 自動確認でも、1日目に日を暮れさせる
var hurry := false                    # 準備が先に済んだ：すぐ夜にする（講師が立てる）
var night := 0.0                      # 0 昼 〜 0.5 夕方 〜 1 夜
var _dusk := false                    # 1日目：暮れ始めた（撮り直しで場面が戻っても、昼には戻さない）
var _set := false                     # 場面のつづきで、日が暮れた（本番が終わるか、ほかの場面へ移るまで。撮り直しは、昼から）
var _set_at := -1                     #   〃 暮れた場面の番号
var _shown := -1.0                    # 見返しで見せる暗さ（-1＝見返しではない）
var _noted := -1.0                    # 本番の記録に残した、最後の暗さ（ホスト）
var _drawn := 0.0                     # いま画面に出している暗さ
var _base := {}                       # 元の値（はじめて暮れる時に覚える）
var _suns: Array = []
var _eye: Environment                 # 目が慣れた分だけ明るい、自分の目の空気


# いまの暗さの目当て（0 昼 〜 1 夜）
func goal() -> float:
	var flow: Node = game.get("production")
	if flow == null:
		return 0.0
	if _set:
		return 1.0
	if _first_day():
		# ふつうに遊ぶ1日目：撮影の進みで暮れる
		if int(flow.phase) >= 5:
			return 1.0          # 納品したあとも、その日は夜のまま
		return 1.0 if int(flow.phase) == 4 and (_dusk or hurry) else 0.0
	if bool(flow.job().get("night", false)) and int(flow.phase) >= 4:
		return 1.0
	if bool(flow.job().get("dusk", false)) and int(flow.phase) >= 4:
		return 1.0 if _dusk or int(flow.phase) >= 5 else DUSK_START
	return 0.0


func dark() -> bool:
	return night >= DARK


# 日の光で、顔が明るい（1日目の、暮れるまで）
func sunlit() -> bool:
	return _first_day() and int(game.production.phase) == 4 and not dark()


# ふつうに遊ぶ1日目（撮影の途中で日が暮れる日）か
func _first_day() -> bool:
	var flow: Node = game.get("production")
	return flow != null and int(flow.day) <= 1 and ((bool(flow.daily) and not _debug()) or force)


func _debug() -> bool:
	var start: Node = game.hooks.feature("start_day")
	return start != null and start.has_method("keeps_everything") and bool(start.keeps_everything())


func _exit_tree() -> void:
	Dust.shade(Color.WHITE)          # 土煙の色は、次に始めたゲームへも残る値なので、昼に戻しておく


func _process(delta: float) -> void:
	if game == null or game.get("production") == null:
		return
	var flow: Node = game.production
	if int(flow.phase) == 4 and bool(flow.job().get("dusk", false)) and int(flow.day) > 1:
		_dusk = _dusk or int(game.state) == int(game.S.TAKE) or _cast_ready()
	elif int(flow.day) > 1 or int(flow.phase) < 4:
		hurry = false
		_dusk = false
	elif not _dusk and int(flow.phase) == 4 and _first_day():
		var beats: Node = game.get("beats")
		_dusk = beats != null and bool(beats.active()) and maxi(int(beats.scene), int(beats.next_scene)) >= DUSK_SCENE
	var falls := _setting()
	if falls:
		_set_at = int(game.beats.scene)
	_set = int(game.state) == int(game.S.TAKE) and (falls or _set and int(game.beats.scene) == _set_at)
	# 1日目の日暮れは、ゆっくり。夜の依頼・急ぐ時・朝に戻る時は 2 秒で
	night = move_toward(night, goal(), delta / (SET_SEC if _set else (DUSK_SEC if _dusk and not hurry else BLEND_SEC)))
	if Net.is_host() and int(game.state) == int(game.S.TAKE) and absf(night - _noted) >= NOTE_STEP:
		_noted = night
		game._rec_events.append([float(game.take_t), "sky", [night]])
	if _shown >= 0.0 and int(game.state) != int(game.S.REPLAY):
		_shown = -1.0
	_draw(_shown if _shown >= 0.0 else night)
	_adapt()


# 日が暮れる「場面のつづき」の途中か（青春ものの締め。夕日の役の物が落ちたら、本当に暮れる。features/scene_more.gd の "sunset"）
func _setting() -> bool:
	var more: Node = game.hooks.feature("scene_more")
	return more != null and int(more.step) > 0 and not more.resting() and bool(more.beat(int(game.beats.scene)).get("sunset", false))


# 夕方から始まる依頼：主役と怪獣の役が決まった（＝もう撮れる）
func _cast_ready() -> bool:
	var beats: Node = game.get("beats")
	return beats != null and bool(beats.active()) and (beats.missing_cast() as Array).is_empty() and "monster" in (game.production.casting as Dictionary).values()


# 目が慣れる：2日目からの夜の現場は、足元と道具が見えるように、自分の目だけ少し明るくする。
# 1日目は、暗くて困る事がライトの練習なので、そのまま
func _adapt() -> void:
	var me: Node = game.local_player()
	if me == null or me.get("cam") == null or _base.is_empty():
		return
	var k := 0.0 if int(game.production.day) <= 1 else clampf((_drawn - 0.5) * 2.0, 0.0, 1.0)
	var cam: Camera3D = me.cam
	if k <= 0.0:
		if _eye != null and cam.environment == _eye:
			cam.environment = null
		return
	var env: Environment = _base["env"]
	if _eye == null:
		_eye = env.duplicate()
	_eye.ambient_light_color = env.ambient_light_color
	_eye.ambient_light_energy = env.ambient_light_energy * lerpf(1.0, EYE, k)
	_eye.fog_light_color = env.fog_light_color
	_eye.fog_light_energy = env.fog_light_energy
	if cam.environment == null:
		cam.environment = _eye


func _draw(k: float) -> void:
	if is_equal_approx(k, _drawn) or (_base.is_empty() and not _remember()):
		return
	_drawn = k
	_apply(k)


# ---- 見返し ----

func hook_events() -> Array:
	return ["sky"]


func hook_event(_n: String, a: Array) -> void:
	_shown = float(a[0])


func hook_take_start() -> void:
	_noted = night
	game._rec_events.append([0.0, "sky", [night]])


# 元の値を覚える（拠点の空ができてから）
func _remember() -> bool:
	var env: Environment = game.production.get("_world_environment")
	if env == null:
		return false
	_base["env"] = env
	_base["ambient"] = env.ambient_light_energy
	_base["ambient_color"] = env.ambient_light_color
	_base["fog"] = env.fog_light_color
	_base["fog_energy"] = env.fog_light_energy
	var sky_mat: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	if sky_mat != null:
		_base["sky"] = sky_mat
		_base["sky_cols"] = [sky_mat.sky_top_color, sky_mat.sky_horizon_color, sky_mat.ground_horizon_color, sky_mat.ground_bottom_color]
		_base["sky_mul"] = sky_mat.energy_multiplier
	_suns.clear()
	for child: Node in game.stage.get_children():
		if child is DirectionalLight3D:
			var l := child as DirectionalLight3D
			_suns.append([l, l.light_energy, l.light_color, l.rotation_degrees.x])
	return true


# 昼 → 夕方 → 夜 の 3 つの値の間
func _f3(day: float, dusk: float, nite: float, k: float) -> float:
	return lerpf(day, dusk, k * 2.0) if k < 0.5 else lerpf(dusk, nite, k * 2.0 - 1.0)


func _c3(day: Color, dusk: Color, nite: Color, k: float) -> Color:
	return day.lerp(dusk, k * 2.0) if k < 0.5 else dusk.lerp(nite, k * 2.0 - 1.0)


func _apply(k: float) -> void:
	var env: Environment = _base["env"]
	var amb: float = _base["ambient"]
	env.ambient_light_energy = _f3(amb, amb * DUSK_AMBIENT, amb * AMBIENT, k)
	env.ambient_light_color = _c3(_base["ambient_color"], DUSK_AMBIENT_COLOR, AMBIENT_COLOR, k)
	Dust.shade(_c3(Color.WHITE, DUST_DUSK, DUST_NIGHT, k))
	env.fog_light_color = _c3(_base["fog"], DUSK_FOG, FOG_COLOR, k)
	env.fog_light_energy = _f3(_base["fog_energy"], _base["fog_energy"], float(_base["fog_energy"]) * 0.5, k)
	if _base.has("sky"):
		var sky_mat: ProceduralSkyMaterial = _base["sky"]
		var cols: Array = _base["sky_cols"]
		sky_mat.sky_top_color = _c3(cols[0], DUSK_SKY[0], NIGHT_SKY[0], k)
		sky_mat.sky_horizon_color = _c3(cols[1], DUSK_SKY[1], NIGHT_SKY[1], k)
		sky_mat.ground_horizon_color = _c3(cols[2], DUSK_SKY[2], NIGHT_SKY[2], k)
		sky_mat.ground_bottom_color = _c3(cols[3], DUSK_SKY[3], NIGHT_SKY[3], k)
		var mul: float = _base["sky_mul"]
		sky_mat.energy_multiplier = _f3(mul, mul * DUSK_SKY_ENERGY, mul * SKY_ENERGY, k)
	for i in _suns.size():
		var s: Array = _suns[i]
		var l: DirectionalLight3D = s[0]
		if not is_instance_valid(l):
			continue
		var e: float = s[1]
		if i == 0:
			# いちばん強いもの（最初の 1 本）が日の光：夕方に傾いて橙になり、夜は低いまま青い月明かりになる
			l.light_energy = _f3(e, e * DUSK_SUN, e * SUN_ENERGY, k)
			l.light_color = _c3(s[2], DUSK_SUN_COLOR, SUN_COLOR, k)
			l.rotation_degrees.x = lerpf(float(s[3]), DUSK_PITCH, minf(k * 2.0, 1.0))
		else:
			l.light_energy = _f3(e, e, e * FILL_ENERGY, k)
			l.light_color = _c3(s[2], s[2], SUN_COLOR, k)
