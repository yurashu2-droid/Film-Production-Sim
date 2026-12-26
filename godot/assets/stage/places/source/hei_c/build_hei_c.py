"""塀 c：花の透かしブロック2つと、つた。  python dougu/bl.py hei_c/build_hei_c.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "hei_a"))
from hei_buhin import *                                               # noqa: E402,F403

start()
C = colors()
GA, GB, GC, STEM = mat("ha_a", "#4F8A3C"), mat("ha_b", "#3A6E35"), mat("ha_c", "#86B04A"), mat("tsuru", "#7A5136")
rnd = random.Random(23)
# 5・6段目（z=1.30〜1.80）を通して抜き、透かしを入れる
A, B = (-1.0, -.5), (0.0, .5)
wall(C, rnd, hole=(-1.0, .5, 1.30, 1.80), clip=True, hage=0, kake={(-1, 8, 2): (2, .10), (1, 4, 1): (1, .10)})
box((-.25, 0, 1.55), (.5, CORE * 2, .5), C["me"], 0, name="shin")
for s in (-1, 1):
    for z, k in ((1.30, 0), (1.55, 1)):
        block(-.5, 0, z, z + H, s, C["ac"[k]], .004 * k)
for x in (-.75, .25):                                                 # 花の形に抜いたブロック
    b = box((x, 0, 1.55), (.485, .33, .485), C["c"], 0, name="sukashi")
    cut(b, *[lathe([(.082, -.3), (.082, .3)], C["b"], 6, (x + .115 * math.cos(math.radians(a)), 0, 1.55 + .115 * math.sin(math.radians(a))), (90, 0, 0)) for a in (90, 162, 234, 306, 18)])
    for s in (-1, 1):
        lathe([(.046, 0), (.030, .022)], C["b"], 8, (x, s * .163, 1.55), (90 if s < 0 else -90, 0, 0), name="sukashi")

# つた：右の根元から正面を上がり、笠木を越えて裏へ垂れる
def ha(p, n, a, r, m):
    """葉：中が高い、とがった形。p 付け根、n 面の向き、a 葉先の角度（面の中、下が 0）。"""
    n = V(n).normalized()
    u = V((1, 0, 0)) if abs(n.x) < .9 else V((0, 1, 0))
    w = n.cross(u).normalized()
    if w.z > 0 or (abs(w.z) < .1 and w.y * n.y > 0):
        w = -w
    d = w * math.cos(a) + u * math.sin(a)
    e = n.cross(d)
    pts = [(0, .0), (.55, .48), (1.25, 0), (.55, -.48)]
    q = [V(p) + n * .002 + (d * i + e * j) * r for i, j in pts]
    q[2] += n * r * .10
    top = V(p) + n * (.002 + r * .26) + d * r * .5
    bm = bmesh.new()
    v = [bm.verts.new(x) for x in q]
    t = bm.verts.new(top)
    for i in range(4):
        bm.faces.new((v[i], v[(i + 1) % 4], t))
    obj(bm, m, "ha")

YF = -.172
stems = [
    [(1.62, YF, .0), (1.55, YF, .7), (1.70, YF, 1.4), (1.52, YF, 2.1), (1.60, YF, 2.76), (1.58, .0 - .205, 2.86), (1.55, 0, 2.95), (1.50, .205, 2.86), (1.45, -YF, 2.4), (1.60, -YF, 1.7), (1.48, -YF, 1.25)],
    [(1.55, YF, .7), (1.25, YF, 1.15), (1.08, YF, 1.7), (.85, YF, 2.15), (.55, YF, 2.45), (.10, YF, 2.62), (-.35, YF, 2.55)],
    [(1.52, YF, 2.1), (1.15, YF, 2.45), (.95, YF, 2.76), (.92, .0 - .205, 2.86), (.85, 0, 2.95), (.75, .205, 2.86), (.80, -YF, 2.35), (.68, -YF, 1.95)],
]
for k, st in enumerate(stems):
    p = [V(q) for q in st]
    tube(p, [.026 * (1 - .65 * i / len(p)) for i in range(len(p))], STEM, 3, "tsuru")
    f = curve(st, 4 if k == 0 else 5)
    for i, q in enumerate(f):
        if i < 3 or rnd.random() < .12:
            continue
        up = q.z > 2.83
        n = (0, 0, 1) if up and abs(q.y) < .16 else (0, -1 if q.y < 0 else 1, .5 if up else .12)
        dens = 2 if q.z > 2.35 else 1
        for _ in range(dens):
            o = V((rnd.uniform(-.13, .13), rnd.uniform(-.008, .008), rnd.uniform(-.06, .06) if not up else 0))
            c = q + o
            ha(c, n, rnd.uniform(-1.0, 1.0), rnd.uniform(.14, .20), rnd.choices((GA, GB, GC), (5, 3, 2 if q.z < 2.4 else 4))[0])
save(HERE, "hei_c")
