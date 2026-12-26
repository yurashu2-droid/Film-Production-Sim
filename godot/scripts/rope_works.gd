extends Node
## 結んだロープの、道すじ・形・見た目（contraptions.gd が作って持つ）。結ぶ・切る・引く、を決めるのは contraptions.gd。
##   道すじ（info）：動かない所（端・滑車・手）を順に並べ、間に物があれば角に掛ける（rope_wrap.gd）。張りの計算は、これを使う
##   形：張っていれば道すじどおり、たるんでいれば垂れて物に乗る（rope_line.gd）。火・狙い・切る所は、この形の上で数える
##   見た目：3本よりのロープ（rope_skin.gd）と、物に合わせた結び目（rope_knot.gd）
## 全員がそれぞれの画面で計算する。送るのは、結んだ所・長さ・つかんでいる人だけ

const Line := preload("res://scripts/rope_line.gd")
const Wrap := preload("res://scripts/rope_wrap.gd")
const Knot := preload("res://scripts/rope_knot.gd")
const RopeSkin := preload("res://scripts/rope_skin.gd")
const WHEEL_R := 0.085            # 滑車の車に巻くロープの、中心からの距離
const TIGHT := 0.03               # たるみがこれより少なければ、張っている（m）
const FREE := -1                  # 端の物の番号：どこにも結んでいない
const LIFT := 0.03                # 結ぶ所は、面からこれだけ外（ロープの太さの分）

var rig: Node
var game: Node
var infos := {}                   # 線の名前 → 道すじ
var lines := {}                   # 線の名前 → 形（rope_line.gd）
var hand_at := {}                 # つかんでいる人 → つかんだ所の、いまの場所（つかんだ瞬間は離れている。手元へ寄ってくる）
var _bends := {}                  # 線の名前 → {sig, at, list}
var _skins := {}
var _knots := {}                  # 線の名前＋端 → {sig, node, pid, job}
var _frays := {}
var _frame := 0


static func is_free(end: Array) -> bool:
	return int(end[0]) == FREE


# ---- 道すじ ----

# 切れたロープは、両端から垂れた2本として扱う
func parts_of(id: int, row: Dictionary) -> Array:
	if not bool(row["cut"]):
		return [[str(id), row]]
	var s := clampf(float(row["fire"]), 0.0, float(row["len"]))
	var via: Array = row["via"]
	var side := clampi(int(row.get("side", 0)), 0, via.size())
	var back := via.slice(clampi(int(row.get("side_b", side)), 0, via.size()))
	back.reverse()
	var loose := [FREE, Vector3.ZERO]
	return [["%da" % id, {"a": row["a"], "b": loose, "via": via.slice(0, side), "len": s, "cut": false, "fire": -1.0, "burnt": row.get("burnt", false)}],
		["%db" % id, {"a": row["b"], "b": loose, "via": back, "len": float(row["len"]) - s, "cut": false, "fire": -1.0, "burnt": row.get("burnt", false)}]]


func _anchors(row: Dictionary, holds: Array) -> Array:
	var out: Array = [{"k": "end", "end": row["a"], "at": rig._end_at(row["a"])}]
	var via: Array = row["via"]
	for i in via.size() + 1:
		for h: Dictionary in holds:
			if int(h["span"]) == i:
				out.append({"k": "hand", "who": int(h["who"]), "s": float(h["s"]), "at": h["at"]})
		if i < via.size():
			out.append({"k": "via", "pid": int(via[i]), "at": rig._wheel(int(via[i]))})
	if is_free(row["b"]):
		if out[out.size() - 1]["k"] != "hand" or float(row["len"]) - float(out[out.size() - 1]["s"]) > 0.05:
			out.append({"k": "free"})
	else:
		out.append({"k": "end", "end": row["b"], "at": rig._end_at(row["b"])})
	return out


func _skip_of(row: Dictionary) -> Array[RID]:
	var skip: Array[RID] = []
	if game.cargo_kit != null and game.cargo_kit.rope != null:
		skip.append((game.cargo_kit.rope as RigidBody3D).get_rid())
	for pid: int in row["via"]:
		var p: Variant = game.props.get(rig._cz.via_pid(pid) if pid < 0 and rig._crane() != null else pid)
		if p is RigidBody3D:
			skip.append((p as RigidBody3D).get_rid())
	return skip


# 滑車の向こう側に結んだ物は、こちら側のロープの邪魔をしない（同じ滑車の下で、吊った人と重りがすれ違えるように）
func _span_skip(anch: Array, i: int, skip: Array[RID]) -> Array[RID]:
	var out := skip
	for k: int in [0, anch.size() - 1]:
		if anch[k]["k"] != "end" or k == i or k == i + 1:
			continue
		var pid := int(anch[k]["end"][0])
		if pid == int(anch[anch.size() - 1 - k].get("end", [0])[0]):
			continue
		var p: Variant = game.props.get(pid) if pid > 0 else null
		if p is RigidBody3D:
			if out == skip:
				out = skip.duplicate()
			out.append((p as RigidBody3D).get_rid())
	return out


# その線の、いまの道すじ。rounds＝角を求める回数（新しく張るときは、多く）
func info_of(key: String, row: Dictionary, rounds: int = 1) -> Dictionary:
	var anch := _anchors(row, rig.holds_on(key))
	var sig := ""
	for one: Dictionary in anch:
		sig += str(one["k"]) + str(one.get("pid", one.get("who", ""))) + "/"
	var spans := anch.size() - 1
	var b: Dictionary = _bends.get(key, {})
	if b.get("sig", "") != sig:
		var fresh: Array = []
		for i in spans:
			fresh.append([])
		b = {"sig": sig, "list": fresh, "at": [], "t": 0}
		_bends[key] = b
	var skip := _skip_of(row)
	var space: PhysicsDirectSpaceState3D = (game as Node3D).get_world_3d().direct_space_state
	# 動いていない線は、ときどき確かめるだけ
	var still: bool = (b["at"] as Array).size() == anch.size() and rounds == 1
	for i in anch.size():
		if not still:
			break
		still = not anch[i].has("at") or (anch[i]["at"] as Vector3).distance_squared_to(b["at"][i]) < 0.000004
	b["t"] = int(b["t"]) + 1
	if not still:
		b["at"] = anch.map(func(one: Dictionary) -> Vector3: return one.get("at", Vector3.ZERO))
	if not still or int(b["t"]) % 10 == 0:
		for turn in rounds:
			var moved := false
			for i in spans:
				if anch[i + 1]["k"] != "free":
					moved = Wrap.solve(space, game, anch[i]["at"], anch[i + 1]["at"], b["list"][i], _span_skip(anch, i, skip)) or moved
			if not moved:
				break
			if Net.is_host() and not rig._playback and key != "?":
				rig._changed()          # 角の掛かり方が変わった：全員に知らせる
	var paths: Array = []
	var runs: Array = []
	var route: Array = [anch[0]]
	var total := 0.0
	var used := 0.0
	for i in spans:
		var to: Dictionary = anch[i + 1]
		var path := PackedVector3Array([anch[i]["at"]])
		if to["k"] != "free":
			for c: Array in b["list"][i]:
				var at := Wrap.place(c, game)
				path.append(at)
				route.append({"k": "bend", "pid": int(c[0]), "at": at})
			path.append(to["at"])
			total += Line.length_of(path)
		route.append(to)
		paths.append(path)
		if to["k"] != "via":
			var upto: float = float(to["s"]) if to["k"] == "hand" else float(row["len"])
			if row.has("loose"):
				upto = used + total * float(row["loose"]) + 0.05          # 結んでいる途中：束から、要る分だけ出る
			runs.append({"route": route, "path": total, "len": maxf(upto - used, 0.01), "first": runs[-1]["last"] + 1 if not runs.is_empty() else 0, "last": i, "free": to["k"] == "free"})
			used = upto
			total = 0.0
			route = [to]
	return {"anch": anch, "paths": paths, "runs": runs, "skip": skip}


# 角の掛かり方：全員へ送る分（ホスト）・受け取った分・別の名前の線へ引き継ぐ分
func bends() -> Dictionary:
	var out := {}
	for key: String in _bends:
		if (_bends[key]["list"] as Array).any(func(one: Array) -> bool: return not one.is_empty()):
			out[key] = [_bends[key]["sig"], (_bends[key]["list"] as Array).duplicate(true)]
	return out


func take_bends(data: Dictionary) -> void:
	_bends.clear()
	for key: String in data:
		_bends[key] = {"sig": data[key][0], "list": (data[key][1] as Array).duplicate(true), "at": [], "t": 0}


func copy_bends(from: String, to: String) -> void:
	if _bends.has(from):
		_bends[to] = {"sig": _bends[from]["sig"], "list": (_bends[from]["list"] as Array).duplicate(true), "at": [], "t": 0}


# 端 a から s（m）の所までに、滑車をいくつ通っているか
func vias_before(key: String, row: Dictionary, s: float) -> int:
	var info := info_of(key, row)
	var run := 0.0
	var count := 0
	for i in range(1, (info["anch"] as Array).size()):
		var one: Dictionary = info["anch"][i]
		run += Line.length_of(info["paths"][i - 1])
		if one["k"] == "hand":
			run = float(one["s"])
		if one["k"] == "via" and run <= s:
			count += 1
	return count


# どこにも結んでいない端が、滑車まで引かれてきた：滑車から抜ける（ホスト）
func host_run_out() -> void:
	for key: String in infos:
		var last: Dictionary = infos[key]["runs"][-1]
		var route: Array = last["route"]
		if not bool(last["free"]) or route.size() < 2 or route[route.size() - 2]["k"] != "via" or float(last["len"]) - float(last["path"]) > 0.05:
			continue
		var row: Dictionary = rig.rows.get(key.to_int(), {})
		if row.is_empty() or key.begins_with("p"):
			continue
		if key.ends_with("a"):
			row["side"] = int(row["side"]) - 1
		elif key.ends_with("b"):
			row["side_b"] = int(row["side_b"]) + 1
		else:
			(row["via"] as Array).pop_back()
		rig._changed()


# 爆風：たるんだロープが、吹き飛ばされて暴れる
func blast(from: Vector3, reach: float) -> void:
	for line: Line in lines.values():
		line.blast(from, reach)


# 新しく張るときの、道すじの長さ
func measure(key: String, row: Dictionary) -> float:
	var info := info_of(key, row, 10)
	var total := 0.0
	for r: Dictionary in info["runs"]:
		total += float(r["path"])
	return total


# 描いている形（まだ無ければ、道すじ）
func shape(key: String, row: Dictionary) -> PackedVector3Array:
	var line: Line = lines.get(key)
	if line != null and line.full.size() >= 2:
		return line.full
	var out := PackedVector3Array()
	for path: PackedVector3Array in info_of(key, row)["paths"]:
		for i in path.size():
			if out.is_empty() or out[out.size() - 1].distance_squared_to(path[i]) > 0.000001:
				out.append(path[i])
	if out.size() < 2:
		out.append(out[0] + Vector3(0, -0.05, 0))
	return out


# ---- 毎コマ（全員の画面） ----

# つかんだ所を、手元へ寄せる
func reach(delta: float) -> void:
	for who: int in hand_at.keys():
		if not rig.holds.has(who):
			hand_at.erase(who)
	for who: int in rig.holds:
		var pl: Node3D = game.players.get(who)
		if pl == null:
			continue
		var hand: Vector3 = game.rope_grab.hand_point(pl)
		var line: Line = lines.get(str(rig.holds[who][0]))
		if not hand_at.has(who):
			hand_at[who] = line.at(float(rig.holds[who][1])) if line != null and line.full.size() >= 2 else hand
		var far: float = (hand_at[who] as Vector3).distance_to(hand)
		# 近くまで来たら、手と一緒に動く
		hand_at[who] = hand if far < 0.12 or far > 4.0 else (hand_at[who] as Vector3).move_toward(hand, (3.0 + (pl as CharacterBody3D).velocity.length()) * delta)


# 引く計算の前：全部の道すじ
func look(all: Dictionary) -> void:
	_frame += 1
	infos.clear()
	for key: String in all:
		infos[key] = info_of(key, all[key])


# 引いたあと：形を進める
func move(delta: float, all: Dictionary) -> void:
	for key: String in all:
		var row: Dictionary = all[key]
		if not infos.has(key):
			infos[key] = info_of(key, row)
		if not lines.has(key):
			lines[key] = _born(key, row)
		_step(delta, key, row)
	for key: String in lines.keys():
		if not all.has(key):
			forget(key)


func forget(key: String) -> void:
	lines.erase(key)
	_bends.erase(key)
	for table: Dictionary in [_skins, _frays]:
		if table.has(key):
			(table[key] as Node).queue_free()
			table.erase(key)
	for tail: String in ["|a", "|b"]:
		_drop_knot(key + tail)


# 新しい線：切れた元のロープがあれば、その形を引き継いで、切り口をはねさせる
func _born(key: String, row: Dictionary) -> Line:
	var line := Line.new()
	var tail := key.right(1)
	if tail != "a" and tail != "b":
		# つなぎ変えた線：前の形を、そのまま引き継ぐ [前の線の名前, どこから, どこまで（0＝先まで）, 向きが逆か]
		var from: Array = row.get("from", [])
		if not from.is_empty() and lines.has(from[0]) and (lines[from[0]] as Line).full.size() >= 2:
			var was: PackedVector3Array = lines[from[0]].full
			if float(from[2]) > 0.0:
				was = Line.cut_out(was, float(from[1]), float(from[2]))
			if bool(from[3]):
				was = was.duplicate()
				was.reverse()
			line.seed(was)
		elif row.has("path"):
			line.seed(row["path"])          # 床の切れ端だった形
			row.erase("path")
		return line
	var mother: Line = lines.get(key.left(-1))
	if mother == null or mother.full.size() < 2:
		return line
	var full := mother.full
	var whole := Line.length_of(full)
	var s := clampf(float(row["len"]), 0.0, whole)
	var path := Line.cut_out(full, 0.0, s) if tail == "a" else Line.cut_out(full, whole - s, whole)
	if tail == "b":
		path.reverse()
	var n := path.size()
	var way := (path[maxi(n - 4, 0)] - path[n - 1]).normalized()
	line.seed(path, way * 0.055 + Vector3(randf_range(-0.02, 0.02), 0.035, randf_range(-0.02, 0.02)))
	return line


func _step(delta: float, key: String, row: Dictionary) -> void:
	var info: Dictionary = infos[key]
	var anch: Array = info["anch"]
	var paths: Array = info["paths"]
	var list: Array = []
	var gaps: Array = []
	# 滑車の車に巻く：前後の点から、車に触れる所を求める
	var enter := {}
	for i in range(1, anch.size() - 1):
		if anch[i]["k"] != "via":
			continue
		var before: PackedVector3Array = paths[i - 1]
		var after: PackedVector3Array = paths[i]
		var c: Vector3 = anch[i]["at"]
		var p := before[before.size() - 2]
		var q: Vector3 = after[1] if after.size() > 1 else c + Vector3(0, -1.0, 0) - Vector3(p.x - c.x, 0, p.z - c.z).normalized() * 0.1
		enter[i] = _round_wheel(c, p, q, _axle(int(anch[i]["pid"])))
		_swivel(int(anch[i]["pid"]), p - c, q - c, delta)
	for r: Dictionary in info["runs"]:
		var slack := float(r["len"]) - float(r["path"])
		var free: bool = r["free"]
		var tight: bool = not free and slack <= TIGHT
		var weigh := 0.0
		if not free and not tight:
			for i in range(int(r["first"]), int(r["last"]) + 1):
				weigh += _loose_share(paths[i])
		for i in range(int(r["first"]), int(r["last"]) + 1):
			var path: PackedVector3Array = (paths[i] as PackedVector3Array).duplicate()
			if enter.has(i):
				path[0] = enter[i][2]
			var one := {"from": path[0], "to": null, "len": 0.0, "path": path, "tight": false}
			if path.size() < 2:
				# ぶら下がった端
				one["len"] = maxf(slack, 0.04)
			else:
				if enter.has(i + 1):
					path[path.size() - 1] = enter[i + 1][0]
				one["to"] = path[path.size() - 1]
				one["len"] = Line.length_of(path)
				if tight or free:
					one["tight"] = true
				else:
					one["len"] = float(one["len"]) + slack * _loose_share(paths[i]) / maxf(weigh, 0.0001)
			list.append(one)
			if i < anch.size() - 2:
				gaps.append(enter[i + 1][1] if enter.has(i + 1) else PackedVector3Array())
	var space: PhysicsDirectSpaceState3D = (game as Node3D).get_world_3d().direct_space_state
	(lines[key] as Line).step(delta, list, gaps, space, info["skip"])


# たるみの行き先：横に長い区間ほど、垂れやすい
static func _loose_share(path: PackedVector3Array) -> float:
	var d := path[path.size() - 1] - path[0]
	return Vector2(d.x, d.z).length() + 0.08 * d.length() + 0.01


# 滑車の軸の向き（世界）
func _axle(pid: int) -> Vector3:
	var p: Node3D = game.props.get(pid) if pid > 0 else null
	return p.global_basis.z if p != null else Vector3.BACK


# 車（中心 c）に、p から来て q へ抜けるロープ。[触れ始める所, 巻いている間の点, 離れる所]
static func _round_wheel(c: Vector3, from: Vector3, to: Vector3, axle: Vector3) -> Array:
	var p := from - c
	var q := to - c
	var out := -(p.normalized() + q.normalized())
	var way := (to - from).normalized()
	if out.length() < 0.06:
		out = Vector3.UP - way * way.y
		if out.length() < 0.06:
			out = Vector3.RIGHT
	out = out.normalized()
	var u := (to - from)
	u -= out * u.dot(out)
	if u.length() < 0.03:
		u = axle.cross(out)
		if u.length() < 0.1:
			u = Vector3.RIGHT.cross(out)
	u = u.normalized()
	var angles: Array[float] = []
	for v: Vector3 in [p, q]:
		var flat := Vector2(v.dot(u), v.dot(out))
		var d := flat.length()
		var best := PI * 0.5
		if d > WHEEL_R * 1.02:
			var mid := flat.angle()
			var open := acos(WHEEL_R / d)
			best = mid + open if sin(mid + open) >= sin(mid - open) else mid - open
		angles.append(wrapf(best, -PI * 0.5, PI * 1.5))
	var put := func(a: float) -> Vector3: return c + (u * cos(a) + out * sin(a)) * WHEEL_R
	var mids := PackedVector3Array()
	var steps := int(absf(angles[1] - angles[0]) / 0.4)
	for i in range(1, steps + 1):
		mids.append(put.call(lerpf(angles[0], angles[1], float(i) / float(steps + 1))))
	return [put.call(angles[0]), mids, put.call(angles[1])]


# 滑車の車は、ロープの来る向きへ首を振る
func _swivel(pid: int, p: Vector3, q: Vector3, delta: float) -> void:
	var prop: Node3D = game.props.get(pid) if pid > 0 else null
	if prop == null:
		return
	var neck: Node3D = rig._bit(prop, "Swivel")
	if neck == null:
		return
	var flat := prop.global_basis.inverse() * (q - p)
	flat.y = 0.0
	if flat.length() < 0.15:
		return
	var want := atan2(-flat.z, flat.x)
	# 裏表は同じ形なので、近い方へ回す
	want = neck.rotation.y + wrapf(want - neck.rotation.y, -PI * 0.5, PI * 0.5)
	neck.rotation.y = lerpf(neck.rotation.y, want, 1.0 - exp(-delta * 12.0))


# ---- 描く ----

func show_all(all: Dictionary) -> void:
	for key: String in all:
		var line: Line = lines.get(key)
		if line == null or line.full.size() < 2:
			continue
		var row: Dictionary = all[key]
		var fresh := not _skins.has(key)
		if fresh:
			var made := RopeSkin.new()
			made.top_level = true
			add_child(made)
			_skins[key] = made
		var skin: RopeSkin = _skins[key]
		# 物は、形を決めたあとに動いている：端を、いまの場所へそろえる
		var pts := line.full
		var da: Vector3 = rig._end_at(row["a"]) - pts[0]
		var free := is_free(row["b"])
		var db: Vector3 = Vector3.ZERO if free else rig._end_at(row["b"]) - pts[pts.size() - 1]
		var shift := da.length_squared() > 0.000002 or db.length_squared() > 0.000002
		if line.dirty or fresh or shift:
			line.dirty = false
			if shift and da.length() < 1.0 and db.length() < 1.0:
				pts = pts.duplicate()
				var n := pts.size() - 1
				for i in n + 1:
					var t := float(i) / float(n)
					pts[i] += da * (1.0 - t) * (1.0 - t) + db * t * t
			skin.show_line(pts)
			skin.shiver(line.buzz, line.buzz_t)
		var hot := float(row["fire"])
		skin.fire(hot if hot >= 0.0 else -10.0, 1.0 - float(row.get("burn", 0.0)) / float(rig.BURN_SEC) if hot >= 0.0 else 0.0)
		skin.scorch(0.0, 0.07 if bool(row.get("burnt", false)) and free else 0.0)
		_show_fray(key, pts, free)
		_show_knot(key + "|a", row["a"], pts, false)
		_show_knot(key + "|b", row["b"], pts, true)


func _show_fray(key: String, pts: PackedVector3Array, on: bool) -> void:
	if not on:
		if _frays.has(key):
			(_frays[key] as Node).queue_free()
			_frays.erase(key)
		return
	if not _frays.has(key):
		var made := Knot.fray(Vector3.ZERO, Vector3.UP, 0.07)
		made.top_level = true
		add_child(made)
		_frays[key] = made
	var n := pts.size()
	(_frays[key] as Node3D).global_transform = Knot.facing(pts[n - 1], pts[n - 1] - pts[maxi(n - 3, 0)])


func _drop_knot(name_of: String) -> void:
	if _knots.has(name_of):
		(_knots[name_of]["node"] as Node).queue_free()
		_knots.erase(name_of)


func _show_knot(name_of: String, end: Array, pts: PackedVector3Array, last: bool) -> void:
	if is_free(end) or rig.end_in_hand(end):
		_drop_knot(name_of)
		return
	var pid := int(end[0])
	var worn: bool = rig._worn(pid)
	var sig := "%d %s %s" % [pid, worn, (end[1] as Vector3).snappedf(0.004)]
	var have: Dictionary = _knots.get(name_of, {})
	if have.get("sig", "") != sig:
		_drop_knot(name_of)
		var n := pts.size()
		var toward := (pts[maxi(n - 3, 0)] - pts[n - 1]) if last else (pts[mini(2, n - 1)] - pts[0])
		var node := _tie(pid, end[1], worn, toward.normalized())
		node.top_level = true
		add_child(node)
		have = {"sig": sig, "node": node, "pid": pid, "worn": worn, "end": end}
		_knots[name_of] = have
	var node: Node3D = have["node"]
	if worn:
		node.global_transform = Transform3D(Basis.IDENTITY, rig._end_at(end))
	elif pid != 0:
		var p: Node3D = game.props.get(pid)
		if p != null:
			node.global_transform = p.global_transform
			node.visible = p.is_visible_in_tree()


func _tie(pid: int, at: Vector3, worn: bool, toward: Vector3) -> Node3D:
	if worn:
		return Knot.ball(Vector3.ZERO, toward if toward != Vector3.ZERO else Vector3.UP, Vector3.DOWN)
	var prop: RigidBody3D = game.props.get(pid) if pid != 0 else null
	if prop != null:
		var back := prop.global_basis.inverse()
		var down := back * Vector3.DOWN
		if not (prop.kind in ["pulley", "harness"]):
			var round_it := Knot.round_prop(prop, at, down)
			if round_it != null:
				return round_it
			var n := _surface(prop.global_transform * at, toward)
			if n != Vector3.ZERO and prop.kind != "crane_tower":
				return Knot.ring_bolt(at, back * n, down)
		return Knot.ball(at, back * toward, down)
	var normal := _surface(at, toward)
	if normal == Vector3.ZERO:
		return Knot.ball(at, toward, Vector3.DOWN)
	var post := Knot.round_post((game as Node3D).get_world_3d().direct_space_state, at, normal)
	return post if post != null else Knot.ring_bolt(at, normal, Vector3.DOWN)


# その点のすぐ下にある面の向き（無ければ ZERO）
func _surface(at: Vector3, toward: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = (game as Node3D).get_world_3d().direct_space_state
	var best := Vector3.ZERO
	var near := INF
	for way: Vector3 in [toward, Vector3.UP, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3(1, 0, 1).normalized(), Vector3(-1, 0, 1).normalized(), Vector3(1, 0, -1).normalized(), Vector3(-1, 0, -1).normalized()]:
		if way == Vector3.ZERO:
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + way * 0.05, at - way * 0.12, 1 | 2))
		if hit.is_empty() or (hit["normal"] as Vector3) == Vector3.ZERO:
			continue
		var d := at.distance_to(hit["position"])
		if d < near:
			near = d
			best = hit["normal"]
	return best
