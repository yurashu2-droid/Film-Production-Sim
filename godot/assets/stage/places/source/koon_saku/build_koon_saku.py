import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
for q in ("dougu", "koon", "taiya_a"):
    sys.path.insert(0, os.path.join(HERE, "..", q))
from kit import *                                                     # noqa: E402,F403

from koon_buhin import koon                                           # noqa: E402

start()
koon(-1.69, .02, 7)
koon(1.68, -.02, 86, (.012, .016), 2)
BLUE, NAVY, CREAM, GOLD, YEL, BLK, PINK = mat("hat", "#3F7FA8"), mat("hat_edge", "#2F5F80"), mat("dot", "#F2E6C0"), mat("tassel", "#E9B53A"), mat("bar_y", "#EDB62F"), mat("hole", "#2B2D33"), mat("trim", "#D9688A")
H, R = .90, .232
hat = []
S = 8
def on(u, z, out=0.0, i=0):
    """とんがり帽子の面 i の上の点。u は面の横（m）、z は高さ、out は外へ。"""
    a = 2 * math.pi * i / S - math.pi / 2
    c = math.cos(math.pi / S)
    n = V((math.cos(a), math.sin(a), R * c / H)).normalized()
    p = V((math.cos(a), math.sin(a), 0)) * (R * c * (1 - z / H)) + V((-math.sin(a), math.cos(a), 0)) * u
    return p + V((0, 0, z)) + n * out
hat.append(lathe([(R, 0), (R * (1 - .84 / H), .84)], BLUE, S, name="hat"))
# すその波形のかざり（1面に2山）
for i in range(S):
    bm = bmesh.new()
    w = (R + .004) * math.sin(math.pi / S)
    lo = [on(u * w, 0.0, .016, i) for u in (-1, 1)]
    up = [on(u * w * .97, z, .010, i) for u, z in ((1, .035), (.5, .085), (0, .04), (-.5, .085), (-1, .035))]
    bm.faces.new([bm.verts.new((q.x, q.y, max(q.z, 0))) for q in lo + up])
    hat.append(obj(bm, PINK, "trim"))
    if hat[-1].data.polygons[0].normal.dot(on(0, 0, 1, i) - on(0, 0, 0, i)) < 0:
        hat[-1].data.flip_normals()
# 水玉（厚みのある六角の紙）
for i in range(S):
    for z, r in (((.205, .058), (.49, .036)) if i % 2 else ((.355, .047), (.125, .030))):
        bm = bmesh.new()
        v = [[bm.verts.new(on(r * k * math.cos(j * math.pi / 3 + .3), z + r * k * math.sin(j * math.pi / 3 + .3), o, i)) for j in range(6)] for k, o in ((1.08, -.006), (1, .007))]
        bm.faces.new(v[1])
        for j in range(6):
            bm.faces.new((v[0][j], v[0][(j + 1) % 6], v[1][(j + 1) % 6], v[1][j]))
        hat.append(obj(bm, CREAM, "dot"))
# 紙の合わせ目（うしろ）
hat.append(tube([on(.012, .09, .003, 4), on(.004, .84, .003, 4)], .008, NAVY, 3, name="seam"))
# 房：短冊が開いて垂れる
hat.append(lathe([(.030, .815), (.030, .875), (.012, .90)], PINK, 6, name="knot"))
for j in range(7):
    a = j * math.tau / 7 + .2
    d, l = V((math.cos(a), math.sin(a), 0)), .075 + .02 * (j % 3)
    top = .985 if j % 2 else .955
    hat.append(tube([V((0, 0, .885)), d * .035 + V((0, 0, top)), d * (l + .015) + V((0, 0, top - .035 - .02 * (j % 3)))], [.012, .023, .010], GOLD, 3, name="tassel"))
# 風で飛ばないように、ガムテープで床に留めてある（右わき）
for o in hat:
    move(o, (.02, .015, 0), (0, 0, 9))
    for v in o.data.vertices:                                         # 上へいくほど、少しかしぐ
        v.co.x += .035 * v.co.z / H
bm = bmesh.new()                                                      # 斜面から床へ折れるテープ
rows = [[(x, y, z) for y in (-.03, .035)] for x, z in ((.205, .085), (.236, .085), (.262, .012), (.325, .010), (.325, 0), (.250, 0))]
vs = [[bm.verts.new(q) for q in w] for w in rows]
for a, b in zip(vs, vs[1:]):
    bm.faces.new((a[0], a[1], b[1], b[0]))
obj(bm, mat("tape", "#B9BEC2"), "tape")
# 棒：両はしの輪が、とがった先に入って引っかかる
def ring(c, r, tilt):
    n, vs = 8, []
    for q, z in ((r, -.013), (r + .020, -.013), (r + .020, .013), (r, .013)):
        vs.append([(q * math.cos(2 * math.pi * (i + .5) / n), q * math.sin(2 * math.pi * (i + .5) / n), z) for i in range(n)])
    return loft(vs + vs[:1], BLK, False, c, (0, tilt, 0), name="ring")
def bar(a, b, ra, rb):
    a, b = V(a), V(b)
    d = (b - a).normalized()
    t = -math.degrees(math.asin(d.z))
    ring(a, ra, t); ring(b, rb, t)
    p, q = a + d * (ra + .008), b - d * (rb + .008)
    n = 7
    o = tube([p.lerp(q, k / n) - V((0, 0, .014 * math.sin(math.pi * k / n))) for k in range(n + 1)], .019, YEL, 6, name="bar")
    x0, L = p.x, q.x - p.x
    paint(o, BLK, lambda c, _: int((c.x - x0) / L * n) % 2 == 1)
bar((-1.688, .02, .612), (.035, .015, .600), .063, .091)
bar((.038, .015, .640), (1.682, -.02, .612), .080, .063)
save(HERE, "koon_saku")
