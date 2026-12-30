extends Node
## 楽屋の車（パン屋のバスだった車。拠点と撮影所にある）に入ると、役者の見た目が「ハリウッドの姿」に変わる。もう一度入ると戻る。
##   ・どの姿があるかは star_casts.gd の表。車と中の人の動きは star_bus.gd・star_ride.gd
##   ・決めるのはホスト（stars）。中の人（特技・名前）は変わらない。名簿の番号もそのままなので、名簿が届くと体がふだんの姿に戻る
##     → 届くたびに着せ直す（_apply）
##   ・入っている間、本人の画面は、車の前に置いたカメラに切り替わる（自分の登場を、自分で見られるように）
const Stars := preload("res://scripts/star_casts.gd")
const Bus := preload("res://scripts/star_bus.gd")
const Ride := preload("res://scripts/star_ride.gd")
const REACH := 2.7                 # 戸から、この距離（水平）まで
const LOOK := 0.80                 # 戸を見ている、とみなす向き（内積）

var game: Node
var stars := {}                    # 誰 → [ハリウッドの姿にしたキャラ（ふだんのタグ）…]
var _runs := {}                    # 誰 → {place, bus, ride, up, base, done}
var _films := {}                   # 見返しの中で車に入っている人：誰 → {place, bus, up, base}
var _cam: Camera3D


# ---- 車と戸 ----

func buses() -> Array:
	return get_tree().get_nodes_in_group("place_gakuya_sha").filter(func(b: Node) -> bool: return is_instance_valid(b) and (b as Node3D).is_visible_in_tree())


func _bus_at(at: Vector3) -> Node3D:
	for b: Node3D in buses():
		if b.global_position.distance_to(at) < 1.0:
			return b
	return null


func _door(place: Node3D) -> Vector3:
	return place.to_global(Bus.DOOR + Vector3(0, 0.75, 0))


# 目の前にある楽屋の車（無ければ null）
func _facing(me: Node) -> Node3D:
	if me == null or me.cam == null or int(me.held) != 0 or int(me.operating) != 0 or me.target != null or me.vehicle_riding():
		return null
	for b: Node3D in buses():
		var door := _door(b)
		var gap: Vector3 = door - me.global_position
		if Vector2(gap.x, gap.z).length() <= REACH and absf(gap.y) < 2.5 and (door - (me.cam as Camera3D).global_position).normalized().dot(-(me.cam as Camera3D).global_basis.z) > LOOK:
			return b
	return null


func _usable() -> bool:
	return game.production != null and not game.replaying and game.state in [game.S.PREP, game.S.COUNTDOWN, game.S.TAKE]


# 名簿に載っている、いまのキャラ（ふだんのタグ）
func cast_of(who: int) -> String:
	for member: Array in game._roster:
		if int(member[0]) == who:
			return str(game.PLAYER_CASTS[int(member[1])])
	return ""


func starred(who: int) -> bool:
	return cast_of(who) in (stars.get(who, []) as Array)


func running(who: int) -> bool:
	return _runs.has(who)


# ---- 自分の操作 ----

func hook_f(me: Node) -> bool:
	if not _usable():
		return false
	var place := _facing(me)
	if place == null:
		return false
	h_star.rpc_id(1, place.global_position)
	return true


func hook_hud(me: Node, _label: String, _keys: String) -> Dictionary:
	if me != null and running(int(me.peer_id)):
		return {"label": "", "keys_all": ""}
	if not _usable():
		return {}
	var place := _facing(me)
	if place == null:
		return {}
	if Bus.of(place).busy():
		return {"label": "楽屋", "keys_all": "使用中"}
	var mine := cast_of(int(me.peer_id))
	if Stars.up_of(mine) == "":
		return {"label": "楽屋", "keys_all": "ハリウッドの衣装は、まだカエル警察の分だけ"}
	return {"label": "楽屋", "keys_all": "F ふだんの姿に戻る" if starred(int(me.peer_id)) else "F ハリウッドの姿に着替える"}


# ---- ホスト：決める ----

@rpc("any_peer", "call_local", "reliable")
func h_star(at: Vector3) -> void:
	if not Net.is_host() or not _usable() or not at.is_finite():
		return
	var who := Net.sender()
	var pl: Node3D = game.players.get(who)
	var place := _bus_at(at)
	if pl == null or place == null or running(who) or Bus.of(place).busy() or Stars.up_of(cast_of(who)) == "":
		return
	if pl.vehicle_riding() or int(pl.operating) != 0 or game._held_by(who) != null or float(pl.down) > 0.0:
		return
	var suits: Node = game.hooks.feature("nininbaori")
	if suits != null and int(suits.suit_of(who)) != 0:
		return
	var gap: Vector3 = _door(place) - pl.global_position
	if Vector2(gap.x, gap.z).length() > REACH + 1.0:
		return
	game.host_ev("star", [who, place.global_position, not starred(who)])


func hook_events() -> Array:
	return ["star", "stars"]


func hook_rec_events() -> Array:
	return ["star"]


func hook_event(n: String, a: Array) -> void:
	match n:
		"star":
			_begin(int(a[0]), a[1], bool(a[2]))
		"stars":
			stars = (a[0] as Dictionary).duplicate(true)
			_apply()


func hook_sync(who: int) -> void:
	if not multiplayer.is_server() or who == multiplayer.get_unique_id():
		return
	# 着替えの最中の人は、着替え終わった姿で知らせる
	var now := stars.duplicate(true)
	for id: int in _runs:
		_mark(now, id, str(_runs[id]["base"]), bool(_runs[id]["up"]))
	game.ev.rpc_id(who, "stars", [now])


func hook_core_event(n: String, _a: Array) -> void:
	if n == "roster":
		_apply()


func hook_playback(_on: bool) -> void:
	_stop_all()


func hook_retake() -> void:
	_stop_all()


func hook_depart() -> void:
	_stop_all()


# ---- 全員：動かす ----

func _begin(who: int, at: Vector3, up: bool) -> void:
	var place := _bus_at(at)
	if place == null:
		return
	var bus: Node3D = Bus.of(place)
	bus.start(up)
	var pl: CharacterBody3D = game.players.get(who)
	if game.replaying:
		# 見返し：体は記録どおりに動く。車と、体の見え方だけを動かす
		var body := _film_body(who)
		if body != null:
			_films[who] = {"place": place, "bus": bus, "up": up, "base": Stars.base_of(str(body.vis.tag))}
		return
	if pl == null:
		return
	var ride := Ride.new()
	ride.begin(pl, place, bus)
	_runs[who] = {"place": place, "bus": bus, "ride": ride, "up": up, "base": cast_of(who), "done": false}
	if pl.is_local:
		if _cam == null:
			_cam = Camera3D.new()
			_cam.name = "StarCam"
			_cam.near = 0.05
			add_child(_cam)
		_cam.cull_mask = (pl.operator_cam as Camera3D).cull_mask
		_shoot(place, bus)
		_cam.make_current()


static func _mark(book: Dictionary, who: int, base: String, up: bool) -> void:
	var mine: Array = (book.get(who, []) as Array).duplicate()
	mine.erase(base)
	if up:
		mine.append(base)
	book[who] = mine


func _process(_delta: float) -> void:
	for who: int in _runs.keys():
		var run: Dictionary = _runs[who]
		var pl: CharacterBody3D = game.players.get(who)
		var bus: Node3D = run["bus"] if is_instance_valid(run["bus"]) else null
		if not bool(run["done"]) and (bus == null or bus.t < 0.0 or bus.t >= float(Bus.T[run["up"]]["swap"])):
			_swap(who)
		if pl == null or bus == null or bus.t < 0.0 or game.replaying or pl._vehicle_ride != run["ride"]:
			_end(who)
		elif pl.is_local:
			_shoot(run["place"], bus)
	if game.replaying:
		for who: int in _films.keys():
			_film(who)
	else:
		_apply()


# 見返しで動いている体（試写会では人形）
func _film_body(who: int) -> Node3D:
	return (game.replay_doubles as Dictionary).get(who, game.players.get(who))


# 見返しの体は、1コマ目の姿のまま動く（main.gd の replay_casts）ので、中で着替えた所で、ここで替える
func _film(who: int) -> void:
	var film: Dictionary = _films[who]
	var body := _film_body(who)
	if body == null or not is_instance_valid(film["bus"]):
		_films.erase(who)
		return
	var bus: Node3D = film["bus"]
	var want: String = Stars.up_of(film["base"]) if film["up"] else str(film["base"])
	if (bus.t < 0.0 or bus.t >= float(Bus.T[film["up"]]["swap"])) and body.has_method("set_cast") and str(body.vis.tag) != want and Stars.base_of(str(body.vis.tag)) == str(film["base"]):
		body.set_cast(want)
	if bus.t < 0.0:
		_films.erase(who)
		Ride.plain(body.vis)
	else:
		Ride.fit(body.vis, bus, (film["place"] as Node3D).to_local(body.global_position).z)


func _swap(who: int) -> void:
	_runs[who]["done"] = true
	_mark(stars, who, str(_runs[who]["base"]), bool(_runs[who]["up"]))
	_apply()


# 名簿どおりの体の人を、ハリウッドの姿にする（戻した人は、ふだんの体に）
func _apply() -> void:
	if game.replaying:
		return
	for who: int in game.players:
		var pl: Node = game.players[who]
		var base := cast_of(who)
		var now := str(pl.vis.tag)
		if base == "" or Stars.base_of(now) != base:
			continue
		var want := Stars.up_of(base) if starred(who) else base
		if now != want:
			pl.set_cast(want)


func _end(who: int) -> void:
	var run: Dictionary = _runs[who]
	if not bool(run["done"]):
		_swap(who)
	_runs.erase(who)
	var pl: CharacterBody3D = game.players.get(who)
	if pl == null:
		return
	var mine: bool = pl._vehicle_ride == run["ride"]
	if mine:
		(run["ride"] as RefCounted).call("finish", pl)
	if pl.is_local and _cam != null and _cam.current:
		if is_instance_valid(run["place"]):
			pl.aim_yaw = (run["place"] as Node3D).global_rotation.y       # 車のほう（自分の正面）を見て、手元に戻る
			pl.aim_pitch = -0.05
		pl.cam.make_current()


func _stop_all() -> void:
	for who: int in _films.keys():
		var body := _film_body(who)
		if body != null:
			Ride.plain(body.vis)
		if is_instance_valid(_films[who]["bus"]):
			_films[who]["bus"].stop()
	_films.clear()
	for who: int in _runs.keys():
		var bus: Variant = _runs[who]["bus"]
		if is_instance_valid(bus):
			bus.stop()
		_end(who)


# 本人の画面。前半は車の全体、戸が開いたら、足元から顔へ見上げる。
# 戻る時は、さっきまでの顔の高さで待っていて、だれもいないので、下を見る
func _shoot(place: Node3D, bus: Node3D) -> void:
	var t: float = bus.t
	var k: Dictionary = Bus.T[bus.up]
	var from := Vector3(-2.55, 1.30, 5.2)
	var to := Vector3(-1.55, 1.30, 0.6)
	var fov := 50.0
	if t >= float(k["kick"]) - 0.35:
		if bus.up:
			var rise := smoothstep(float(k["out"]) + 0.75, float(k["pose"]) + 0.35, t)
			from = Vector3(-2.75, 0.45, 4.75).lerp(Vector3(-2.62, 0.62, 4.45), smoothstep(float(k["kick"]), float(k["end"]), t))
			to = Vector3(-1.98, lerpf(0.42, 1.50, rise), lerpf(1.3, 2.1, rise))
			fov = lerpf(44.0, 47.0, rise)
		else:
			var drop := smoothstep(float(k["out"]) + 0.25, float(k["foot"]) + 0.25, t)
			from = Vector3(-2.6, 1.75, 4.75)
			to = Vector3(-1.98, lerpf(1.85, 0.75, drop), lerpf(1.2, 2.2, drop))
			fov = 44.0
	_cam.fov = fov
	_cam.global_position = place.to_global(from)
	_cam.look_at(place.to_global(to))
