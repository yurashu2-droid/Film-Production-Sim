extends Node
## 時間が止まって見える絵（2026-12-29 ユーザー「時間が止まっているような演出を、どう手持ちで再現するのか」）。
## カメラが人のまわりを回る場面（台本の "orbit"）で、「カメラだけが動いている」かを、画面の結果だけで見る。止め方は、何でもいい：
##   ・人：自分で動かずにいる・つるす・スロー光線を浴びる ／ 物：つるす・接着剤で1点だけ留める・落ちる所を光線で受ける・カメラの陰で持つ
## 台本の場面に書ける物（production_beats.gd の _rule_orbit が、ここへ聞く）：
##   "still": true … 映っている役が動いたら、回った角度を数え直す ／ "air": 数 … 宙に止まった物が、これだけ映っている
## 上乗せ（どの台本の "orbit" でも）：宙に止まった物 1つごと・宙に浮いた人・ぐるりと1周
const MOVING := 0.35                  # 人：胸がこの速さ（m/s）を超えたら、動いた
const DRIFT := 0.6                    # 物：これより遅ければ、止まって見える（光線の中を落ちる物は、ここに入る）
const LIT_DRIFT := 1.8                # スロー光線を浴びている物は、ここまで。爆風で飛んだ物が、光の中でゆっくり流れる
const FLOAT := 0.3                    # 物の底が、下の物から、これだけ離れていれば「宙」（m）
const MAN_FLOAT := 0.5                # 人の足が、床から、これだけ離れていれば「宙」
const SMOOTH := 0.12                  # 速さを、この秒数でならす（遠くの人の画面では、動きがとびとびに届く）
const LAP := 5.8                      # 1周（ラジアン。ぴったり閉じなくてよい）
const AIR_COINS := 30
const AIR_MAX := 6                    # 上乗せに数える、宙の物の数
const MAN_COINS := 90
const LAP_COINS := 150

var game: Node
var turned := 0.0                     # いまの場面で、カメラが回った角度
var _best := {}                       # この本番で、いちばん良かった時 {"air", "man", "turn"}
var _by_take := {}                    # テイクの番号 → _best
var _was := {}                        # 物・人 → [前の場所, ならした速さ]
var _aloft := {}                      # スロー光線の中で浮いて、まだ降りていない役
var _scene := -1
var _last := NAN


# いまの本番の場面が「回り込む」か
func _spec() -> Dictionary:
	var beats: Node = game.get("beats")
	if beats == null or not beats.active() or int(game.state) != int(game.S.TAKE):
		return {}
	var i: int = beats.scene
	var l: Array = beats.list()
	return l[i] if i >= 0 and i < l.size() and str((l[i] as Dictionary).get("rule", "")) == "orbit" else {}


func _physics_process(delta: float) -> void:
	if game == null or not Net.is_host():
		return
	if _spec().is_empty():
		_was.clear()
		_aloft.clear()
		_scene = -1
		return
	var beats: Node = game.beats
	if int(beats.scene) != _scene:
		_scene = beats.scene
		turned = 0.0
		_last = NAN
	for a: Node3D in beats.present():
		_track(a, a.chest_pos(), delta)
		_float_up(a)
	for p: Node3D in game.props.values():
		if not p.absent and p.stored_in == 0:
			_track(p, p.center_global(), delta)
	# 回った角度。人が動いた・切り替えたら、数え直す
	var mid: Vector3 = game.actors_mid()
	var cam: Vector3 = game.program_camera().global_position
	var ang := atan2(cam.x - mid.x, cam.z - mid.z)
	var step := 0.0 if is_nan(_last) else wrapf(ang - _last, -PI, PI)
	_last = ang
	if absf(step) > 0.3 or not moved().is_empty():
		turned = 0.0
	else:
		turned += step                      # 行って戻った分は、打ち消し合う（1周は、同じ向きに回り切る）
	_best["turn"] = maxf(float(_best.get("turn", 0.0)), absf(turned))
	if absf(step) > 0.002:                  # 回っている間に映っていた物だけ
		_best["air"] = maxi(int(_best.get("air", 0)), floating().size())
		_best["man"] = maxi(int(_best.get("man", 0)), _men())


func _track(key: Node3D, at: Vector3, delta: float) -> void:
	var w: Array = _was.get(key, [at, 0.0])
	var v := minf(at.distance_to(w[0]) / maxf(delta, 0.0001), 6.0)      # 一瞬で場所が変わった物の速さを、いつまでも引きずらない
	_was[key] = [at, lerpf(float(w[1]), v, minf(delta / SMOOTH, 1.0))]


func speed(key: Node3D) -> float:
	return float((_was.get(key, [Vector3.ZERO, 0.0]) as Array)[1])


# 動いてしまった役の名前
func moved() -> Array:
	return (game.beats.present() as Array).filter(func(a: Node3D) -> bool: return speed(a) > MOVING and not _drifting(a)).map(func(a: Node3D) -> String: return str(a.label))


# スロー光線を浴びて、宙にいる役（跳んだ・爆風で浮いた）：止まって見えるので、動いたうちに入れない（2026-12-29）。
# 一度浴びて浮いたら、降りるまで。光の帯は細く、いちばん高い所で少しはみ出す
func _drifting(a: Node3D) -> bool:
	return _aloft.has(a)


func _float_up(a: Node3D) -> void:
	var ray: Object = game.hooks.feature("slow_ray")
	var body: Node3D = a.stand_in if a.stand_in != null else a
	if not (body is CharacterBody3D) or (body as CharacterBody3D).is_on_floor():
		_aloft.erase(a)
	elif ray != null and (int(body.peer_id) in ray.players_in if a.stand_in != null else int(a.aid) in ray.actors_in):
		_aloft[a] = true


# 宙に止まって映っている物
func floating() -> Array:
	return game.props.values().filter(func(p: Node3D) -> bool: return is_floating(p) and game.beats._covers(p))


# 下の物から FLOAT より離れて、ほとんど動いていない（カメラ・台本のような、撮る道具は数えない）
func is_floating(p: Node3D) -> bool:
	if p.absent or p.stored_in != 0 or p.rider_of != 0 or p is VehicleBody3D or not _was.has(p) or speed(p) > (LIT_DRIFT if _lit(p) else DRIFT):
		return false
	if p in game.camera_switcher.cameras or p in game.spots or p == game.production.script_prop:
		return false
	var box: AABB = p.global_transform * AABB(p.center - p.half, p.half * 2.0)
	if box.position.y < FLOAT:
		return false
	return not _under(p, Vector3(box.get_center().x, box.position.y + 0.04, box.get_center().z), FLOAT + 0.04)


func _lit(p: Node3D) -> bool:
	var ray: Object = game.hooks.feature("slow_ray")
	return ray != null and int(p.pid) in ray.props_in


# 宙に浮いた役の人数
func _men() -> int:
	return (game.beats.present() as Array).filter(func(a: Node3D) -> bool:
		var body: Node3D = a.stand_in if a.stand_in != null else a
		return (speed(a) <= DRIFT or _drifting(a)) and not _under(body, body.global_position + Vector3(0, 0.05, 0), MAN_FLOAT + 0.05) and game.beats._shows(a.chest_pos(), [body.get_rid()] if body is CollisionObject3D else [])).size()


# すぐ下に、床か物があるか
func _under(body: Node3D, from: Vector3, deep: float) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * deep)
	if body is CollisionObject3D:
		q.exclude = [body.get_rid()]
	return not body.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---- 精算 ----

func hook_take_start() -> void:
	_best = {}


func hook_take_cut() -> void:
	if not (game.takes as Array).is_empty() and not _best.is_empty():
		_by_take[game.takes.size() - 1] = _best.duplicate()


func hook_new_job() -> void:
	_by_take.clear()


func hook_return_office() -> void:
	_by_take.clear()


func hook_fee_lines(index: int) -> Array:
	var got: Dictionary = _by_take.get(index, {})
	var out: Array = []
	var air := mini(int(got.get("air", 0)), AIR_MAX)
	if air > 0:
		out.append(["撮影技術：宙に止まった物を、%dつ映して回り込んだ" % air, AIR_COINS * air])
	if int(got.get("man", 0)) > 0:
		out.append(["撮影技術：宙に浮いた人のまわりを回り込んだ", MAN_COINS])
	if float(got.get("turn", 0.0)) >= LAP:
		out.append(["撮影技術：止まった人のまわりを、ぐるりと1周", LAP_COINS])
	return out
