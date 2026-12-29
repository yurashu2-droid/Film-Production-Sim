extends RefCounted
## 物を、ばったり倒す・起こす動き（ホストだけ）。怪獣役の物を F で押した時に使う（production_main.gd の h_prop_action）。
## 接着剤で組んだ物は、留めてある物ぜんぶを、ひとまとまりのまま動かす。
## 倒れる時：ほんの少し手前へ揺り戻してから、足元のふちを軸に、だんだん速く倒れ、床で小さくはねる。
## 起きる時：床に付いたまま起き上がり、少し行きすぎてから止まる。
## 起きた後：組んだ怪獣は背が高くて足が細いので、足で踏ん張って立つ（起きた勢いだけで、また倒れてしまうため）。爆発・げんこつなどで大きく傾いたら、踏ん張りきれずに倒れる。
const FALL := 0.55
const RISE := 0.5
const FLAT := 0.6              # 高さが、幅のこの割合より低い物は、平たい
const TALL := 1.7              # 背がこれより高い物は、その分ゆっくり倒れる・起きる（大きい物ほど、時間がかかって見える。高さの平方根）
const SLOWEST := 1.8
const SWAY := 0.12             # 倒れる前の揺り戻しに使う割合
const SWAY_ANGLE := 0.07
const BRACE := 9.0             # 踏ん張る強さ（傾き 1 ラジアンあたり、毎秒の回る速さ）
const BRACE_CALM := 2.5        # ゆれが収まる速さ
const BRACE_MOST := 0.14       # これより傾いたら、踏ん張りきれない（ラジアン。約8度）
const BRACE_BACK := 0.06       # 撮り直しで立った形に戻ったら（傾きがこれより小さければ）、また踏ん張る
const PART_OFF := 0.35         # 部品がこれだけずれたら、組み直された事にして、忘れる（m）

var game: Node
var moves: Array = []          # 動いている途中 {bodies, from, pivot, axis, angle, floor, t, fall, foot}
var stands: Array = []         # 起き上がって、踏ん張っている組 {bodies, at（足から見た、部品の場所）, foot, on}


func _init(owner: Node) -> void:
	game = owner


func busy(prop: Node) -> bool:
	return moves.any(func(m: Dictionary) -> bool: return prop in m["bodies"])


# lead を、away の向きへ倒す（立っている時）か、起こす（倒れている時）。group＝いっしょに動く物（lead も含む）
func start(lead: Node3D, group: Array, away: Vector3) -> void:
	var up: Vector3 = lead.global_basis.y.normalized()
	var fall: bool = up.y >= 0.6
	var from: Array = group.map(func(b: Node3D) -> Transform3D: return b.global_transform)
	var boxes: Array = group.map(func(b: Node3D) -> AABB: return game.body_bounds(b))
	var ground := _lowest(boxes, from)
	var axis := Vector3.UP.cross(away) if fall else up.cross(Vector3.UP)
	if axis.length() < 0.05:
		axis = Vector3.UP.cross(away)          # まっさかさま：押した人の向こうへ回す
	# 倒れる軸は、床に付いている物の、倒れる側のふち。起きる時は、まん中（床に付いたまま起きる）
	var pivot := Vector3(lead.global_position.x, ground, lead.global_position.z)
	if fall:
		var reach := -INF
		for i in group.size():
			var corners := _corners(boxes[i], from[i])
			if corners.any(func(c: Vector3) -> bool: return c.y < ground + 0.1):
				for c: Vector3 in corners:
					if c.y < ground + 0.1:
						reach = maxf(reach, (c - pivot).dot(away))
		pivot += away * maxf(reach, 0.0)
	# 平たい物（フライパン・皿）は、横倒しだと、自分の重さで元へ戻ってしまう。裏返しまで、ひっくり返す
	var low: bool = group.size() == 1 and (boxes[0] as AABB).size.y < FLAT * minf((boxes[0] as AABB).size.x, (boxes[0] as AABB).size.z)
	var angle: float = (PI if low else PI * 0.5) if fall else up.angle_to(Vector3.UP)
	# 足になる物（起きた時に、いちばん下に来る物）が、まっすぐ立つ角度まで起こす。頭に合わせると、足の裏が浮いて、ぐらつく
	var foot: Node3D = lead
	if not fall and group.size() > 1:
		var spin := Basis(axis.normalized(), angle)
		var least := INF
		var k := 0
		for i in group.size():
			var y := _lowest([boxes[i]], [Transform3D(spin, pivot - spin * pivot) * (from[i] as Transform3D)])
			if y < least:
				least = y
				k = i
		foot = group[k]
		var own: Vector3 = (from[k] as Transform3D).basis.y.normalized()
		if (spin * own).angle_to(Vector3.UP) < 0.26 and own.cross(Vector3.UP).length() > 0.05:
			axis = own.cross(Vector3.UP)
			angle = own.angle_to(Vector3.UP)
	# 端から端までの長さ（立っていれば、背の高さ）
	var long := 0.0
	for i in group.size():
		for c: Vector3 in _corners(boxes[i], from[i]):
			long = maxf(long, (c - pivot).length())
	moves.append({"bodies": group, "boxes": boxes, "from": from, "slow": clampf(sqrt(long / TALL), 1.0, SLOWEST), "pivot": pivot, "axis": axis.normalized(), "angle": angle,
		"floor": ground, "t": 0.0, "fall": fall, "foot": foot})


func tick(delta: float) -> void:
	for s: Dictionary in stands.duplicate():
		_brace(s, delta)
	for m: Dictionary in moves.duplicate():
		if (m["bodies"] as Array).any(func(b: Variant) -> bool: return not is_instance_valid(b) or b.absent or b.holder != 0 or b.rider_of != 0):
			moves.erase(m)
			continue
		m["t"] = float(m["t"]) + delta
		var fall: bool = m["fall"]
		var u := clampf(float(m["t"]) / ((FALL if fall else RISE) * float(m["slow"])), 0.0, 1.0)
		var turn := float(m["angle"]) * _rise(u) if not fall else _fall(u, float(m["angle"]))
		_pose(m, turn)
		if u < 1.0:
			continue
		moves.erase(m)
		# 床で小さくはねる（あとは、物の重さにまかせる）
		var spin: Vector3 = (m["axis"] as Vector3) * (-0.9 / float(m["slow"]) if fall else 0.0)
		for b: RigidBody3D in m["bodies"]:
			b.angular_velocity = spin
			b.linear_velocity = spin.cross(b.global_transform * b.center_of_mass - (m["pivot"] as Vector3))
		if fall:
			game.host_ev("sfx", ["thump", (m["bodies"][0] as Node3D).global_position])
		elif (m["bodies"] as Array).size() > 1:
			var foot: Node3D = m["foot"]
			stands = stands.filter(func(s: Dictionary) -> bool: return not foot in s["bodies"])
			stands.append({"bodies": m["bodies"], "foot": foot, "on": true, "at": (m["bodies"] as Array).map(func(b: Node3D) -> Vector3: return foot.to_local(b.global_position))})


# 起き上がった組が、足の裏を軸に、まっすぐへ戻ろうとする。組ぜんぶを、ひとまとまりで回す
func _brace(s: Dictionary, delta: float) -> void:
	var bodies: Array = s["bodies"]
	if bodies.any(func(b: Variant) -> bool: return not is_instance_valid(b) or b.absent):
		stands.erase(s)
		return
	var foot: RigidBody3D = s["foot"]
	if busy(foot) or bodies.any(func(b: Node) -> bool: return b.holder != 0 or b.rider_of != 0 or b.freeze):
		return          # 運んでいる・固定している・倒している間は、何もしない
	for i in bodies.size():
		if foot.to_local((bodies[i] as Node3D).global_position).distance_to(s["at"][i]) > PART_OFF:
			stands.erase(s)
			return
	var up := foot.global_basis.y.normalized()
	var tilt := up.angle_to(Vector3.UP)
	s["on"] = tilt < (BRACE_MOST if s["on"] else BRACE_BACK)
	if not s["on"]:
		return
	var spin := foot.angular_velocity
	spin.y = 0.0
	if tilt < 0.004 and spin.length() < 0.02:
		return          # もう立っている。起こさない
	var push := (up.cross(Vector3.UP) * BRACE - spin * BRACE_CALM) * delta
	for b: RigidBody3D in bodies:
		b.sleeping = false
		b.angular_velocity += push
		b.linear_velocity += push.cross(b.global_transform * b.center_of_mass - foot.global_position)


func _pose(m: Dictionary, turn: float) -> void:
	var pivot: Vector3 = m["pivot"]
	var spin := Basis(m["axis"] as Vector3, turn)
	var move := Transform3D(spin, pivot - spin * pivot)
	var to: Array = (m["from"] as Array).map(func(t: Transform3D) -> Transform3D: return move * t)
	var lift := Vector3(0, float(m["floor"]) - _lowest(m["boxes"], to), 0)
	for i in to.size():
		var b: RigidBody3D = m["bodies"][i]
		b.global_transform = Transform3D((to[i] as Transform3D).basis, (to[i] as Transform3D).origin + lift)
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		b.sleeping = false


static func _fall(u: float, angle: float) -> float:
	if u < SWAY:
		return -SWAY_ANGLE * sin(u / SWAY * PI * 0.5)
	var k := (u - SWAY) / (1.0 - SWAY)
	return lerpf(-SWAY_ANGLE, angle, k * k)


static func _rise(u: float) -> float:
	var k := u - 1.0
	return 1.0 + 2.2 * k * k * k + 1.2 * k * k


static func _corners(box: AABB, at: Transform3D) -> Array:
	return range(8).map(func(i: int) -> Vector3: return at * box.get_endpoint(i))


static func _lowest(boxes: Array, at: Array) -> float:
	var low := INF
	for i in boxes.size():
		for c: Vector3 in _corners(boxes[i], at[i]):
			low = minf(low, c.y)
	return low
