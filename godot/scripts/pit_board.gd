extends RefCounted
## 穴の役を付けた、平たい板（段ボール板など）。床に敷いても、中へは入れない。
## 立てて使う、舞台の「切り出し」：表に、地面と穴の絵（cast_dress.gd）。その後ろにしゃがむと、
## 撮影カメラからは、穴から頭だけ出ているように見える。横や後ろから見れば、板の後ろにしゃがんでいるだけ。
## 立っているのは本物の板なので、大岩がぶつかると押されてずれて（倒されれば寝て）、隠れている人が丸見えになる。
const THIN := 0.06            # 厚みの半分が、これより薄ければ「板」（m）
const TOP := Vector2(0.4, 1.15)   # 立てた板の、上のふちの高さ（m）。低いと隠れず、高いと頭が出ない
const REACH := Vector2(0.1, 1.4)  # 板の後ろの、どこまでを「隠れている」とするか（板からの距離 m）
const WIDE := 2.09            # 絵の幅（板の幅の何倍か。両わきに、石の切り出しがはみ出す）


static func is_board(p: Node3D) -> bool:
	var h: Vector3 = p.half
	return minf(h.x, minf(h.y, h.z)) < THIN and h.x + h.y + h.z - maxf(h.x, maxf(h.y, h.z)) > 0.2


# 絵のある側の向き（物から見て）。side は cast_dress.gd の face（役を付けた人が見ていた側）
static func normal_local(p: Node3D, side: int) -> Vector3:
	var h: Vector3 = p.half
	if h.y <= h.x and h.y <= h.z:
		return Vector3.UP
	if h.z <= h.x:
		return Vector3.FORWARD if side == 2 else Vector3.BACK
	return Vector3.LEFT if side == 3 else Vector3.RIGHT


static func _normal(p: Node3D, flow: Node) -> Vector3:
	return p.global_basis.orthonormalized() * normal_local(p, int(flow.cast_face.get(p.pid, 0)))


# 立っているか（寝かせた板・倒れた板は、隠れられない）
static func stands(p: Node3D, flow: Node) -> bool:
	return absf(_normal(p, flow).y) < 0.5


# そこ（足もと）は、立てた板の後ろか
static func behind(p: Node3D, flow: Node, at: Vector3) -> bool:
	var n := _normal(p, flow)
	if absf(n.y) >= 0.5:
		return false
	n = Vector3(n.x, 0.0, n.z).normalized()
	var across := n.cross(Vector3.UP)
	var b: Basis = p.global_basis
	var h: Vector3 = p.half
	var c: Vector3 = p.center_global()
	var top: float = c.y + absf(b.x.y) * h.x + absf(b.y.y) * h.y + absf(b.z.y) * h.z - at.y
	if top < TOP.x or top > TOP.y:
		return false
	var to := at - c
	var wide: float = (absf(b.x.dot(across)) * h.x + absf(b.y.dot(across)) * h.y + absf(b.z.dot(across)) * h.z) * WIDE
	var deep := -to.dot(n)
	return deep > REACH.x and deep < REACH.y and absf(to.dot(across)) < wide + 0.1


# その目から、絵のある側が見えているか
static func faces(p: Node3D, flow: Node, eye: Vector3) -> bool:
	return _normal(p, flow).dot((eye - p.center_global()).normalized()) > 0.2
