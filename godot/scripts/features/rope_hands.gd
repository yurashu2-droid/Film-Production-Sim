extends Node
## 結んだロープを、手でつかむ・引く・結ぶ（仕掛けのロープ。contraptions.gd の rows）。
##   ・手ぶらで、ロープを見て左クリック＝つかむ。もう一度で離す。歩けば引ける：滑車に掛けたロープなら重りが上がり、台車に結んだロープなら台車が来る。
##     重すぎる物は、引く手がすべって抜ける。跳びながら重い物につながったロープをつかむと、体のほうが持ち上がる
##   ・結び目のそばをつかむと、ほどけて、その端を持つ（重りがぶら下がっている側の結び目は、ほどけない）
##   ・つかんだまま、物・壁・柱を見て F＝そこに結ぶ（端を持っていれば端を、途中を持っていればその所を）。滑車を見て F＝滑車に掛ける。
##     少し届かなければ、たぐって張る（つながっている重りが、その分上がる）
##   ・床の切れ端・切れて垂れているロープも、つかんで結び直せる（床の切れ端をつかむのは rope_grab.gd）
## 爆弾・荷台のロープは rope_grab.gd。だれが、どこをつかんでいるかは、仕掛けの状態（contraptions.gd の holds）に入れて、いっしょに配る
const Works := preload("res://scripts/rope_works.gd")
const Prop := preload("res://scripts/prop.gd")

const AIM := 0.07                 # 狙い：視線からロープまでの離れ
const KNOT_NEAR := 0.6            # 結び目からこの長さまでをつかんだら、ほどく
const END_NEAR := 0.3             # 垂れた端からこの長さまでをつかんだら、端を持つ
const HOT := 0.3                  # 燃えている所から、この長さまではつかめない
const HAUL := 1.2                 # 結ぶとき、これだけ足りなくても、たぐって結べる
const TAUT := 0.1                 # 動かない物どうしを結ぶとき、これだけは引っ張って届く
const SLIP := 0.55                # ロープがこれより張って伸びたら、手から抜ける（参加者は、遅れて届く分を足す）
const SLIP_SEC := 0.25
const STEP_SEC := 0.8             # つかんだ直後は、張ったロープのほうへ体が寄るまで待つ
const CREW_LAYER := 1 << 11

var game: Node
var rig: Node
var _slip: Dictionary = {}        # ホスト：手から抜けそうになっている秒
var _mark: MeshInstance3D


func setup() -> void:
	_mark = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.05
	ring.outer_radius = 0.068
	ring.rings = 12
	ring.ring_segments = 6
	_mark.mesh = ring
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.95, 0.6)
	mat.no_depth_test = true
	_mark.material_override = mat
	_mark.layers = CREW_LAYER
	_mark.visible = false
	add_child(_mark)


func _ready() -> void:
	process_physics_priority = -5          # 仕掛けのロープの計算より先に、手から抜けたかを見る


func _rig() -> Node:
	if rig == null and game != null and game.get("hooks") != null:
		rig = game.hooks.feature("contraptions")
	return rig


# その人が、結んだロープをつかんでいるか（rope_grab.gd の holding）
func holding(who: int) -> bool:
	return _rig() != null and (rig.holds as Dictionary).has(who)


func _chest(pl: Node3D) -> Vector3:
	return pl.global_position + Vector3(0, 1.0 + float(pl.neck), 0)


# ---- 狙う（自分の画面） ----

# 視線の先の、つかめる所。{key, s, point, off, knot（つかむと、ほどける）, hot}。無ければ {}
func aim(me: Node) -> Dictionary:
	if me == null or _rig() == null or me.operating != 0 or me.held != 0 or not rig._usable() or holding(int(me.peer_id)) or game.rope_grab.holding(int(me.peer_id)):
		return {}
	var cam: Camera3D = me.cam
	if cam == null:
		return {}
	var from: Vector3 = cam.global_position
	var dir: Vector3 = -cam.global_basis.z
	var wall := INF
	if me.target != null:
		wall = (me.target_hit - from).dot(dir) + 0.15          # 手前に物があれば、その物を持つほうが先
	var best := {}
	var all: Dictionary = rig.ropes_now()
	for key: String in all:
		if key.begins_with("p"):
			continue
		var row: Dictionary = all[key]
		var hit: Array = rig._nearest_ray(rig.works.shape(key, row), from, dir)
		if float(hit[1]) > AIM + 0.02 * float(hit[2]) or float(hit[2]) > wall or (hit[3] as Vector3).distance_to(_chest(me)) > game.Player.REACH + 0.6:
			continue
		if best.is_empty() or float(hit[1]) < float(best["off"]):
			best = {"key": key, "s": minf(float(hit[0]), float(row["len"])), "point": hit[3], "off": float(hit[1])}
	if best.is_empty():
		return {}
	var row: Dictionary = all[best["key"]]
	best["knot"] = _knot_at(str(best["key"]), row, float(best["s"])) != 0
	best["hot"] = float(row["fire"]) >= 0.0 and absf(float(row["fire"]) - float(best["s"])) < HOT
	return best


# その所は、ほどける結び目のそばか。1＝端 a / 2＝端 b / 0＝ちがう
func _knot_at(key: String, row: Dictionary, s: float) -> int:
	var whole := float(row["len"])
	if s <= KNOT_NEAR and s <= whole * 0.4:
		return 0 if _loaded(key, row["a"], true) else 1
	if not Works.is_free(row["b"]) and whole - s <= KNOT_NEAR and whole - s <= whole * 0.4:
		return 0 if _loaded(key, row["b"], false) else 2
	return 0


# その端に、重りがぶら下がっている（張って引いている）か。重みの掛かった結び目は、ほどけない（下ろすか、床に着けてから）
func _loaded(key: String, end: Array, first: bool) -> bool:
	var p: Variant = rig._prop(int(end[0])) if int(end[0]) > 0 else null
	if not (p is RigidBody3D) or p.fixed or p.immovable or p.holder != 0 or not rig.works.infos.has(key):
		return false
	var runs: Array = rig.works.infos[key]["runs"]
	var run: Dictionary = runs[0] if first else runs[-1]
	return not bool(run["free"]) and float(run["path"]) - float(run["len"]) > 0.0


# つかんだまま F を押すと起きること。{do: "tie" / "thread", pid, point, …}。何も見ていなければ {do: "none"}
func f_action(me: Node) -> Dictionary:
	if me == null or _rig() == null or not rig._usable():
		return {}
	var scrap := _scrap(me)
	if not holding(int(me.peer_id)) and scrap == 0:
		return {}
	var guide: int = rig._aim_guide(me) if scrap == 0 else 0
	if guide != 0:
		return {"do": "thread", "pid": guide, "point": rig._wheel(guide), "name": rig._cz.guide_name(rig._cz.via_k(guide))}
	var pulley: RigidBody3D = rig._aim_part(me, ["pulley"])
	if pulley != null:
		return {"do": "thread" if scrap == 0 else "tie", "pid": pulley.pid, "point": rig._wheel(pulley.pid), "name": "滑車"}
	var worn: int = rig._harness().aimed_harness(me) if rig._harness() != null else 0
	if worn != 0:
		return {"do": "tie", "pid": worn, "point": rig._end_at([worn, Vector3.ZERO]), "name": "ハーネス"}
	var at: Dictionary = rig._aim_surface(me)
	if at.is_empty() or (int(at["pid"]) == 0 and (at["normal"] as Vector3).y > 0.7):
		return {"do": "none"}
	at["do"] = "tie"
	at["point"] = (at["point"] as Vector3) + (at["normal"] as Vector3) * Works.LIFT
	return at


# どこにもつながっていない切れ端の、端をつかんでいるか（その切れ端の番号。ちがえば 0）
func _scrap(me: Node) -> int:
	var rg: Node = game.rope_grab
	var g: Dictionary = rg.grabs.get(int(me.peer_id), {})
	if g.is_empty() or int(g["kind"]) != rg.CORD:
		return 0
	var cord: Node3D = rg.cord_of(rg.CORD, int(g["id"]))
	if cord == null or cord.a_body != null or cord.b_body != null or cord.burning or rg.end_of(cord, float(g["s"])) < 0:
		return 0
	return int(g["id"])


# ---- 操作 ----

func hook_click(me: Node) -> bool:
	if me == null or _rig() == null:
		return false
	if holding(int(me.peer_id)):
		h_drop.rpc_id(1)
		return true
	var a := aim(me)
	if a.is_empty():
		return false
	if bool(a["hot"]) and me.get("vis") != null:
		me.vis.set_face("shock")
		me._face_t = 1.2
	h_hold.rpc_id(1, str(a["key"]), float(a["s"]))
	return true


func hook_f(me: Node) -> bool:
	var act := f_action(me)
	match str(act.get("do", "")):
		"tie":
			h_tie_here.rpc_id(1, int(act["pid"]), act["point"])
		"thread":
			h_thread.rpc_id(1, int(act["pid"]))
		"none":
			if not holding(int(me.peer_id)):
				return false
			game.hud.show_toast("結ぶ物・壁・柱を見て F", game.hud.YELLOW)
		_:
			return false
	return true


func hook_hud(me: Node, label: String, keys: String) -> Dictionary:
	if me == null or _rig() == null:
		return {}
	var act := f_action(me)
	if not act.is_empty():
		match str(act["do"]):
			"tie":
				return {"label": str(act.get("name", label if label != "" else "ロープ")), "keys_all": "F ここに結ぶ\n左クリック 離す"}
			"thread":
				return {"label": str(act["name"]), "keys_all": "F ロープを掛ける\n左クリック 離す"}
		return {"label": "ロープ", "keys_all": "左クリック 離す"} if holding(int(me.peer_id)) else {}
	var a := aim(me)
	if a.is_empty():
		return {}
	var add := "左クリック " + ("ほどいて持つ" if bool(a["knot"]) else "つかむ")
	return {"label": "結んだロープ", "keys_all": (keys + "\n" if label == "結んだロープ" and keys != "" else "") + add}


func _process(_delta: float) -> void:
	if _mark == null or game == null or _rig() == null:
		return
	var me: Node = game.local_player()
	var at := {}
	if me != null and not game.ui_blocking():
		at = f_action(me)
		if at.is_empty():
			at = aim(me)
	_mark.visible = at.has("point") and not bool(at.get("hot", false))
	if _mark.visible:
		_mark.global_position = at["point"]
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null and cam.global_position.distance_to(_mark.global_position) > 0.05:
			_mark.look_at(cam.global_position, Vector3.UP)
			_mark.rotate_object_local(Vector3.RIGHT, PI * 0.5)


# ---- ホスト：つかむ・離す ----

@rpc("any_peer", "call_local", "reliable")
func h_hold(key: String, s: float) -> void:
	if _rig() == null or not rig._host_ok() or not is_finite(s):
		return
	var who := Net.sender()
	var pl: Node3D = game.players.get(who)
	var all: Dictionary = rig.ropes_now()
	if pl == null or not all.has(key) or key.begins_with("p") or holding(who) or game.rope_grab.holding(who) or game._held_by(who) != null or pl.operating != 0:
		return
	var row: Dictionary = all[key]
	s = clampf(s, 0.0, float(row["len"]))
	var at: Vector3 = rig._point_at(rig.works.shape(key, row), s)
	if at.distance_to(_chest(pl)) > game.Player.REACH + 1.5:
		rig._say(who, "ロープに手が届かない", true)
		return
	if float(row["fire"]) >= 0.0 and absf(float(row["fire"]) - s) < HOT:
		rig._say(who, "あつっ！ 火のそばは、つかめない", true)
		game.ev.rpc_id(who, "sfx", ["ui_fail", null])
		return
	var id := _settle(key)
	if id == 0:
		return
	host_hold(who, id, s)
	game.host_ev("sfx", ["pickup", at])


# 切れて垂れている側を、1本のロープにする（もう片方の側も）。返すのは、その線の番号
func _settle(key: String) -> int:
	if key.is_valid_int():
		return key.to_int()
	var id := key.to_int()
	var found := 0
	for part: Array in rig.works.parts_of(id, rig.rows[id]):
		if float(part[1]["len"]) < 0.12:
			continue
		var row: Dictionary = part[1]
		row["scrap"] = true
		row["burn"] = 0.0
		row["from"] = [part[0], 0.0, 0.0, false]
		var made := _add(row, str(part[0]))
		for who: int in rig.holds:
			if str(rig.holds[who][0]) == str(part[0]):
				rig.holds[who][0] = str(made)
		if str(part[0]) == key:
			found = made
	rig.rows.erase(id)
	return found


func _add(row: Dictionary, like: String) -> int:
	var id: int = rig._next
	rig._next += 1
	if like != "":
		rig.works.copy_bends(like, str(id))
	rig.rows[id] = row
	rig._changed()
	return id


# 番号 id の線の、s（m）の所をつかむ。結び目のそばなら、ほどいて端を持つ（ホスト）
func host_hold(who: int, id: int, s: float) -> void:
	var row: Dictionary = rig.rows[id]
	var whole := float(row["len"])
	var knot := _knot_at(str(id), row, s)
	if knot == 1 and Works.is_free(row["b"]):
		# もう片方も、どこにも結んでいない：床の切れ端になる
		_to_scrap(who, id)
		return
	if knot == 1:
		# 向きを逆にして、ほどいた側を先（b）にする
		for other: int in rig.holds:
			if str(rig.holds[other][0]) == str(id):
				rig.holds[other] = [str(id), whole - float(rig.holds[other][1]), (row["via"] as Array).size() - int(rig.holds[other][2])]
		var back: Array = (row["via"] as Array).duplicate()
		back.reverse()
		var next := row.duplicate(true)
		next["a"] = row["b"]
		next["via"] = back
		next["from"] = [str(id), 0.0, 0.0, true]
		rig.rows.erase(id)
		var made := _add(next, "")
		for other: int in rig.holds:
			if str(rig.holds[other][0]) == str(id):
				rig.holds[other][0] = str(made)
		id = made
		row = next
	if knot != 0:
		row["b"] = [Works.FREE, Vector3.ZERO]
		row["len"] = rig._own_len(row)
		row.erase("reel")
		s = float(row["len"])
	elif Works.is_free(row["b"]) and whole - s <= END_NEAR:
		s = whole
	rig.holds[who] = [str(id), s, rig.works.vias_before(str(id), row, s) if knot == 0 else (row["via"] as Array).size()]
	_slip[who] = -STEP_SEC
	rig._changed()


func _to_scrap(who: int, id: int) -> void:
	var path: PackedVector3Array = rig.shape_of(id)
	var length := float(rig.rows[id]["len"])
	for other: int in rig.holds.keys():
		if str(rig.holds[other][0]) == str(id):
			rig.holds.erase(other)
	rig.rows.erase(id)
	rig._changed()
	var cord: int = game.bomb_kit.host_add_scrap(path, length)
	if cord == 0:
		return
	var rg: Node = game.rope_grab
	rg.grabs[who] = {"kind": rg.CORD, "id": cord, "s": 0.0, "at": path[0], "set": true, "near": false, "t": 0.0}
	rg._broadcast()


@rpc("any_peer", "call_local", "reliable")
func h_drop() -> void:
	if Net.is_host():
		host_drop(Net.sender())


func host_drop(who: int, text: String = "") -> void:
	if not holding(who):
		return
	rig.holds.erase(who)
	_slip.erase(who)
	if text != "":
		rig._say(who, text, true)
	rig._changed()


# ---- ホスト：結ぶ・滑車に掛ける ----

func _bodies(info: Dictionary) -> bool:
	for run: Dictionary in info["runs"]:
		for one: Dictionary in run["route"]:
			if one["k"] != "hand" and one["k"] != "free" and rig._anchor_body(one) != null:
				return true
	return false


# その形で結べるか（row の長さを直す）。少し足りないなら、たぐって張る：つながっている物が、足りない分だけ寄ってくる・上がる。
# 両方とも動かない物なら、たぐれない（結び目の分だけ許す）
func _fit(row: Dictionary) -> bool:
	var need: float = rig.works.measure("?", row)
	var have := float(row["len"])
	var moves := need > have and _bodies(rig.works.info_of("?", row))
	rig.works.forget("?")
	if need > have + (HAUL if moves else TAUT):
		return false
	if need > have:
		row["len"] = need
		if moves:
			row["reel"] = have
	return true


@rpc("any_peer", "call_local", "reliable")
func h_tie_here(pid: int, at: Vector3) -> void:
	if _rig() == null or not rig._host_ok() or not at.is_finite():
		return
	var who := Net.sender()
	if not rig._near(who, at) or (pid != 0 and rig._prop(pid) == null and not rig._worn(pid)):
		return
	var pulley: bool = pid != 0 and rig._prop(pid) != null and rig._prop(pid).kind == "pulley"
	var end: Array = [pid, rig.WHEEL_AT] if pulley else rig._end_of(pid, at)
	if not holding(who):
		_tie_scrap(who, end, at)
		return
	var hold: Array = rig.holds[who]
	var id := str(hold[0]).to_int()
	if not str(hold[0]).is_valid_int():
		id = _settle(str(hold[0]))
		hold = rig.holds[who]
	var row: Dictionary = rig.rows[id]
	var s := float(hold[1])
	rig.holds.erase(who)
	if Works.is_free(row["b"]) and s >= float(row["len"]) - 0.02:
		# 端を結ぶ
		var next := row.duplicate(true)
		next["b"] = end
		if not _fit(next) or (int(end[0]) == int(row["a"][0]) and (row["via"] as Array).is_empty() and rig._end_at(end).distance_to(rig._end_at(row["a"])) < 0.15):
			rig.holds[who] = hold
			rig._say(who, "ロープが届かない", true)
			game.ev.rpc_id(who, "sfx", ["ui_fail", null])
			return
		next["from"] = [str(id), 0.0, 0.0, false]
		rig.rows.erase(id)
		var made := _add(next, "")
		_move_holds(str(id), str(made), 0.0, INF, 0)
	else:
		# 途中を結ぶ：そこで、2本に分かれる
		var span := int(hold[2])
		row["len"] = rig._own_len(row)
		row.erase("reel")
		s = minf(s, float(row["len"]) - 0.05)
		var near := row.duplicate(true)
		near["b"] = end
		near["via"] = (row["via"] as Array).slice(0, span)
		near["len"] = maxf(s, 0.05)
		near["from"] = [str(id), 0.0, s, false]
		var far := row.duplicate(true)
		far["a"] = end
		far["via"] = (row["via"] as Array).slice(span)
		far["len"] = maxf(float(row["len"]) - s, 0.05)
		far["from"] = [str(id), s, float(row["len"]) + 10.0, false]
		if float(row["fire"]) >= 0.0:
			(far if float(row["fire"]) <= s else near)["fire"] = -1.0
			if float(row["fire"]) > s:
				far["fire"] = float(row["fire"]) - s
		if not _fit(near) or not _fit(far):
			rig.holds[who] = hold
			rig._say(who, "ロープが届かない", true)
			game.ev.rpc_id(who, "sfx", ["ui_fail", null])
			return
		rig.rows.erase(id)
		var a := _add(near, "")
		var b := _add(far, "")
		_move_holds(str(id), str(b), s, INF, span)
		_move_holds(str(id), str(a), 0.0, s, 0)
	game.host_ev("sfx", ["fix", at])
	rig._changed()


# 線を分けた・つなぎ変えたとき：ほかの人がつかんでいる所を、新しい線へ移す
func _move_holds(from: String, to: String, lo: float, hi: float, span: int) -> void:
	for who: int in rig.holds:
		var h: Array = rig.holds[who]
		if str(h[0]) == from and float(h[1]) >= lo and float(h[1]) <= hi:
			rig.holds[who] = [to, float(h[1]) - lo, maxi(int(h[2]) - span, 0)]


# 床の切れ端の端を結ぶ：結んだ所から垂れたロープになる
func _tie_scrap(who: int, end: Array, at: Vector3) -> void:
	var pl: Node = game.players.get(who)
	var id := _scrap(pl) if pl != null else 0
	if id == 0:
		return
	var rg: Node = game.rope_grab
	var cord: Node3D = rg.cord_of(rg.CORD, id)
	var path: PackedVector3Array = cord.pts.duplicate()
	if rg.end_of(cord, float(rg.grabs[who]["s"])) == 1:
		path.reverse()
	var length: float = cord.length
	for other: int in rg.grabs.keys():
		if int(rg.grabs[other]["kind"]) == rg.CORD and int(rg.grabs[other]["id"]) == id:
			rg.grabs.erase(other)
	rg._broadcast()
	game.bomb_kit.host_take(id)
	path[0] = at
	_add({"a": end, "b": [Works.FREE, Vector3.ZERO], "via": [], "len": length, "fire": -1.0, "burn": 0.0, "cut": false, "scrap": true, "path": path}, "")
	game.host_ev("sfx", ["fix", at])


@rpc("any_peer", "call_local", "reliable")
func h_thread(pid: int) -> void:
	if _rig() == null or not rig._host_ok():
		return
	var who := Net.sender()
	var p: RigidBody3D = rig._prop(pid) if pid > 0 else null
	var guide: bool = pid < 0 and rig._crane() != null and rig._cz.via_ok(pid)
	if not holding(who) or not (guide or (p != null and p.kind == "pulley")) or not rig._near(who, rig._wheel(pid)):
		return
	var hold: Array = rig.holds[who]
	var id := str(hold[0]).to_int()
	if not str(hold[0]).is_valid_int():
		id = _settle(str(hold[0]))
		hold = rig.holds[who]
	var row: Dictionary = rig.rows[id]
	var via: Array = row["via"]
	var span := int(hold[2])
	if (span > 0 and int(via[span - 1]) == pid) or (span < via.size() and int(via[span]) == pid):
		return
	var tail: bool = Works.is_free(row["b"]) and float(hold[1]) >= float(row["len"]) - 0.02
	var next := row.duplicate(true)
	(next["via"] as Array).insert(span, pid)
	rig.holds.erase(who)
	var need: float = rig.works.measure("?", next)
	rig.works.forget("?")
	if need > float(row["len"]) + HAUL * 0.5:
		rig.holds[who] = hold
		rig._say(who, "ロープが届かない", true)
		game.ev.rpc_id(who, "sfx", ["ui_fail", null])
		return
	via.insert(span, pid)
	for other: int in rig.holds:
		if str(rig.holds[other][0]) == str(id) and float(rig.holds[other][1]) > float(hold[1]):
			rig.holds[other][2] = int(rig.holds[other][2]) + 1
	if tail:
		rig.holds[who] = [str(id), float(hold[1]), span + 1]          # 端は、滑車の向こう側で持ったまま
	game.host_ev("sfx", ["fix", rig._wheel(pid)])
	rig._changed()


# ---- ホスト：毎コマ ----

func _physics_process(delta: float) -> void:
	if game == null or not Net.is_host() or _rig() == null or rig._playback or game.replaying or (rig.holds as Dictionary).is_empty():
		return
	var all: Dictionary = rig.ropes_now()
	for who: int in rig.holds.keys():
		var pl: Node3D = game.players.get(who)
		var key := str(rig.holds[who][0])
		var s := float(rig.holds[who][1])
		if pl == null or not all.has(key) or not rig._usable() or game._held_by(who) != null or pl.operating != 0 or pl.vehicle_riding() or float(pl.down) > 0.0:
			host_drop(who)
			continue
		var row: Dictionary = all[key]
		if float(row["fire"]) >= 0.0 and absf(float(row["fire"]) - s) < HOT * 0.6:
			host_drop(who, "あつっ！")
			game.ev.rpc_id(who, "sfx", ["ui_fail", null])
			continue
		var over := 0.0
		if rig.works.infos.has(key):
			for run: Dictionary in rig.works.infos[key]["runs"]:
				if (run["route"] as Array).any(func(one: Dictionary) -> bool: return one["k"] == "hand" and int(one["who"]) == who):
					over = maxf(over, float(run["path"]) - float(run["len"]))
		var limit := SLIP if bool(pl.is_local) else SLIP + float(rig.HAND_GIVE) + 0.35
		var t := float(_slip.get(who, 0.0))
		_slip[who] = t + delta if over > limit or t < 0.0 else 0.0
		if over > limit and t > SLIP_SEC:
			host_drop(who, "手がすべって、ロープが抜けた")
			game.host_ev("sfx", ["unfix", _chest(pl)])
