extends RefCounted
## 結んだロープ1本の、いまの形（全員がそれぞれの画面で計算する。送らない）。contraptions.gd が、毎コマ区間を渡す。
##   ・区間＝動かない所（端・滑車・手）の間。張っていれば、決まった道すじに沿う。たるんでいれば、ひもの計算で垂れて、床や物に乗る
##   ・切れた・離した端は、はねて落ちる。長さは変わらない（滑車に掛かっていた分は、引かれて抜ける）
##   ・落ち着いたら止まる（つないだ物が動くまで、何も計算しない）

const SEG := 0.11                 # 節の間隔の目安（m）
const THICK := 0.024              # 線の半径
const ROUNDS := 12                # 長さをそろえる計算の回数
const DAMP := 0.985               # 空中での勢いの残り方
const RUB := 0.35                 # 床をこすったとき、1コマに残る勢い
const HITS := 1 | 2               # 当たる相手：床・壁と、置いてある物

var spans: Array = []             # [{pts, old, rest}]
var arcs: Array = []              # 区間と区間の間に入る点（滑車の車に巻いた分）
var full := PackedVector3Array()  # つないだ全部（描く・狙う・火の場所に使う）
var asleep := false
var dirty := true                 # 描き直す
var buzz := 0.0                   # 張った瞬間の震え（m）
var buzz_t := 0.0
var _still := 0
var _ends: Array = []
var _was_taut: Array = []


static func length_of(pts: PackedVector3Array) -> float:
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	return total


# 折れ線の上に、n 個の点を等しい間隔で置く
static func spread(path: PackedVector3Array, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(n)
	var total := length_of(path)
	var seg := 0
	var run := 0.0
	var span := path[0].distance_to(path[1])
	for i in n:
		var want := total * float(i) / float(n - 1)
		while seg < path.size() - 2 and run + span < want:
			run += span
			seg += 1
			span = path[seg].distance_to(path[seg + 1])
		out[i] = path[seg].lerp(path[seg + 1], clampf((want - run) / maxf(span, 0.0001), 0.0, 1.0))
	return out


# 折れ線の、道のり a から b までを切り出す
static func cut_out(path: PackedVector3Array, a: float, b: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var run := 0.0
	for i in path.size() - 1:
		var d := path[i].distance_to(path[i + 1])
		var from := run
		run += d
		if run < a or d < 0.00001:
			continue
		if out.is_empty():
			out.append(path[i].lerp(path[i + 1], clampf((a - from) / d, 0.0, 1.0)))
		if run >= b:
			out.append(path[i].lerp(path[i + 1], clampf((b - from) / d, 0.0, 1.0)))
			return out
		out.append(path[i + 1])
	if out.size() < 2:
		var p: Vector3 = path[path.size() - 1] if out.is_empty() else out[0]
		return PackedVector3Array([p, p + Vector3(0, -0.01, 0)])
	return out


# 前の形（切れる前・持ち替える前のロープ）を引き継ぐ。kick＝切り口（末尾）がはねる速さ（m/コマ）
func seed(path: PackedVector3Array, kick: Vector3 = Vector3.ZERO) -> void:
	full = path
	spans = []
	arcs = []
	if path.size() < 2:
		return
	var n := maxi(3, ceili(length_of(path) / SEG) + 1)
	var pts := spread(path, n)
	var old := pts.duplicate()
	for i in n:
		var k := float(i) / float(n - 1)
		old[i] = pts[i] - kick * k * k
	spans = [{"pts": pts, "old": old, "rest": 0.0}]
	wake()


func wake() -> void:
	asleep = false
	_still = 0


# list の1つ＝{from, to（無ければ、ぶら下がった端）, len, path（角を回る道すじ）, tight（張っているか）}
# gaps＝区間の間の、滑車に巻いた点。list.size() - 1 個
func step(delta: float, list: Array, gaps: Array, space: PhysicsDirectSpaceState3D, skip: Array[RID]) -> void:
	if list.is_empty():
		return
	if spans.size() != list.size():
		_split(list, space, skip)
	# 何も動いていなければ、計算しない
	var ends: Array = []
	for one: Dictionary in list:
		ends.append([one["from"], one.get("to"), float(one["len"])])
	if asleep:
		var same := ends.size() == _ends.size()
		for i in ends.size():
			if not same:
				break
			same = (ends[i][0] as Vector3).distance_squared_to(_ends[i][0]) < 0.000002 and absf(float(ends[i][2]) - float(_ends[i][2])) < 0.002 \
				and (ends[i][1] == null) == (_ends[i][1] == null) and (ends[i][1] == null or (ends[i][1] as Vector3).distance_squared_to(_ends[i][1]) < 0.000002)
		if same:
			return
		wake()
	_ends = ends
	arcs = gaps
	var most := 0.0
	for i in list.size():
		most = maxf(most, _step_span(delta, spans[i], list[i], i, space, skip))
	if buzz > 0.0002:
		buzz *= exp(-delta * 5.0)
		buzz_t += delta * 95.0
		most = maxf(most, 0.01)
	else:
		buzz = 0.0
	_still = _still + 1 if most < 0.0011 else 0
	if _still > 18:
		asleep = true
	_join()


func _join() -> void:
	full = PackedVector3Array()
	for i in spans.size():
		var pts: PackedVector3Array = spans[i]["pts"]
		full.append_array(pts if i == 0 or not full.is_empty() and full[full.size() - 1].distance_squared_to(pts[0]) > 0.000001 else pts.slice(1))
		if i < arcs.size():
			full.append_array(arcs[i])
	dirty = true


# 区間の数が変わった：いまの形を、新しい区間へ分け直す
func _split(list: Array, space: PhysicsDirectSpaceState3D = null, skip: Array[RID] = []) -> void:
	var total := 0.0
	for one: Dictionary in list:
		total += float(one["len"])
	var have := length_of(full) if full.size() >= 2 else 0.0
	var was := full
	var keep: Dictionary = spans[0] if spans.size() == 1 and list.size() == 1 else {}
	spans = []
	_was_taut = []
	var run := 0.0
	for one: Dictionary in list:
		var l := float(one["len"])
		var n := maxi(3, ceili(l / SEG) + 1)
		var pts := PackedVector3Array()
		if have > 0.05:
			pts = spread(cut_out(was, have * run / maxf(total, 0.001), have * (run + l) / maxf(total, 0.001)), n)
		else:
			var path: PackedVector3Array = one["path"]
			pts = spread(path if path.size() >= 2 else _hang(path[0], l, space, skip), n)
		spans.append({"pts": pts, "old": pts.duplicate(), "rest": 0.0})
		_was_taut.append(false)
		run += l
	if not keep.is_empty():
		spans[0] = keep


# 前の形が無い、ぶら下がった端の、最初の形：まっすぐ下へ。床に届いたら、残りは床の上に輪を描いて寝る（床の下へは伸ばさない）
func _hang(from: Vector3, l: float, space: PhysicsDirectSpaceState3D, skip: Array[RID]) -> PackedVector3Array:
	var out := PackedVector3Array([from])
	var end := from + Vector3(0.02, -l, 0.01)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, HITS, skip)) if space != null else {}
	if hit.is_empty():
		out.append(end)
		return out
	var foot := (hit["position"] as Vector3) + Vector3(0, THICK, 0)
	out.append(foot)
	var left := l - from.distance_to(foot)
	var turn := fposmod(from.x * 7.3 + from.z * 3.1, TAU)       # 輪の向き（場所で決める：どの画面でも同じ）
	var r := 0.2
	var mid := foot + Vector3(cos(turn), 0, sin(turn)) * r
	var a := turn + PI
	while left > 0.0:
		var bit := minf(left, 0.08)
		a += bit / r
		r += bit * 0.03
		out.append(mid + Vector3(cos(a), 0, sin(a)) * r)
		left -= bit
	return out


func _step_span(delta: float, sp: Dictionary, one: Dictionary, index: int, space: PhysicsDirectSpaceState3D, skip: Array[RID]) -> float:
	var pts: PackedVector3Array = sp["pts"]
	var old: PackedVector3Array = sp["old"]
	var l := maxf(float(one["len"]), 0.02)
	var need := maxi(3, ceili(l / SEG) + 1)
	if absf(float(need - pts.size())) > float(pts.size()) * 0.3 + 1.0:
		# 長さが大きく変わった：節を置き直す（勢いは引き継ぐ）
		var push := PackedVector3Array()
		for i in pts.size():
			push.append(pts[i] - old[i])
		var was_n := pts.size()
		pts = spread(pts, need)
		old = pts.duplicate()
		for i in need:
			old[i] = pts[i] - push[clampi(int(round(float(i) / float(need - 1) * float(was_n - 1))), 0, was_n - 1)]
	var n := pts.size()
	var rest := l / float(n - 1)
	var from: Vector3 = one["from"]
	var taut: PackedVector3Array = one["path"] if bool(one["tight"]) else PackedVector3Array()
	while _was_taut.size() <= index:
		_was_taut.append(false)
	if taut.size() >= 2:
		var want := spread(taut, n)
		var off := 0.0
		for i in n:
			off = maxf(off, pts[i].distance_squared_to(want[i]))
		if not bool(_was_taut[index]):
			_was_taut[index] = true
			# ぴんと張った瞬間：震える（勢いよく張るほど大きい）
			buzz = clampf(buzz + sqrt(off) * 0.12, 0.0, 0.03)
			buzz_t = 0.0
		var k := 0.45 if off > 0.0004 else 1.0
		for i in n:
			old[i] = pts[i]
			pts[i] = pts[i].lerp(want[i], k)
		pts[0] = from
		pts[n - 1] = one["to"]
		sp["pts"] = pts
		sp["old"] = old
		return sqrt(off)
	_was_taut[index] = false
	# ---- ひもの計算 ----
	var tied: bool = one.get("to") != null
	var to: Vector3 = one["to"] if tied else Vector3.ZERO
	var last := n - 2 if tied else n - 1
	var start := pts.duplicate()
	var fall := Vector3(0, -9.8 * delta * delta, 0)
	for i in range(1, last + 1):
		var p := pts[i]
		var go := (p - old[i]) * DAMP
		if go.length_squared() > 0.09:
			go = go.normalized() * 0.3
		pts[i] = p + go + fall
		old[i] = p
	pts[0] = from
	if tied:
		pts[n - 1] = to
	for round_no in ROUNDS:
		for s in n - 1:
			var i := s if round_no % 2 == 0 else n - 2 - s
			var d := pts[i + 1] - pts[i]
			var dist := d.length()
			if dist < 0.00001 or (dist <= rest and dist >= rest * 0.82):
				continue
			var fix := d * ((dist - (rest if dist > rest else rest * 0.82)) / dist)
			if i == 0:
				pts[1] -= fix
			elif i + 1 > last:
				pts[i] += fix
			else:
				pts[i] += fix * 0.5
				pts[i + 1] -= fix * 0.5
		# 折れ曲がりすぎない（太いロープは、小さくは曲がらない）
		for i in n - 2:
			var across := pts[i + 2] - pts[i]
			var gap := across.length()
			if gap >= rest * 1.35 or gap < 0.00001:
				continue
			var open := across * ((gap - rest * 1.35) / gap) * 0.5
			if i > 0:
				pts[i] += open
			if i + 2 <= last:
				pts[i + 2] -= open
	# つないだ端から、そこまでのロープの長さより遠くへは行かない（長いロープでも、伸びて見えない）
	for i in range(1, last + 1):
		var reach := rest * float(i)
		var d := pts[i] - from
		if d.length_squared() > reach * reach:
			pts[i] = from + d.normalized() * reach
		if tied:
			reach = rest * float(n - 1 - i)
			d = pts[i] - to
			if d.length_squared() > reach * reach:
				pts[i] = to + d.normalized() * reach
	# 床・壁・物に当てる
	var most := 0.0
	if space != null:
		for i in range(1, last + 1):
			var a := start[i]
			var b := pts[i]
			var move := b - a
			var dist := move.length()
			if dist > 0.012:
				var q := PhysicsRayQueryParameters3D.create(a, b + move / dist * THICK, HITS, skip)
				var hit := space.intersect_ray(q)
				if not hit.is_empty():
					var normal: Vector3 = hit["normal"]
					b = (hit["position"] as Vector3) + normal * THICK
					old[i] = b - (move - normal * move.dot(normal)) * RUB
			var probe := PhysicsRayQueryParameters3D.create(b + Vector3(0, 0.06, 0), b + Vector3(0, -THICK, 0), HITS, skip)
			var under := space.intersect_ray(probe)
			if not under.is_empty() and (under["normal"] as Vector3).y > 0.4:
				b = (under["position"] as Vector3) + (under["normal"] as Vector3) * THICK
				var slide := b - a
				slide.y = 0.0
				# 床の上：少しの引きでは動かない。動いても、すぐ止まる
				if slide.length() < 0.0016:
					b = Vector3(a.x, b.y, a.z)
					slide = Vector3.ZERO
				old[i] = b - slide * RUB
			if b.y < -40.0:
				b.y = -40.0
				old[i] = b
			pts[i] = b
			most = maxf(most, a.distance_squared_to(b))
	sp["pts"] = pts
	sp["old"] = old
	return sqrt(most)


# 爆風で吹き飛ばす
func blast(from: Vector3, reach: float) -> void:
	for sp: Dictionary in spans:
		var pts: PackedVector3Array = sp["pts"]
		var old: PackedVector3Array = sp["old"]
		for i in pts.size():
			var d := pts[i] - from
			var dist := d.length()
			if dist < reach:
				old[i] = pts[i] - (d.normalized() + Vector3(0, 0.7, 0)).normalized() * 0.16 * (1.0 - dist / reach)
		sp["old"] = old
	wake()


# 道のり s（m）の所
func at(s: float) -> Vector3:
	var run := 0.0
	for i in full.size() - 1:
		var d := full[i].distance_to(full[i + 1])
		if run + d >= s or i == full.size() - 2:
			return full[i].lerp(full[i + 1], clampf((s - run) / maxf(d, 0.0001), 0.0, 1.0))
		run += d
	return full[0] if not full.is_empty() else Vector3.ZERO
