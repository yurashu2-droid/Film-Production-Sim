import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from kyoutsuu import *
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt
start()
CREAM, BLUE, PIPE = mat("kiji", "#E6DDC4"), mat("shima", "#7FA3AC"), mat("fuchi", "#4E777C")
CREAM2, BLUE2 = mat("kiji_hekomi", "#CFC3A4"), mat("shima_hekomi", "#658990")
STAIN, DARK, STEEL, WOOL = mat("shimi", "#C7AE79"), mat("dark", "#2F333C"), mat("steel", "#9AA5AC", .4), mat("wata", "#F7F3E6")
W, L, T = .50, 1.955, .17
# 横から見た芯の線（下の端 → 上の端）。まん中が後ろへ落ち、上の端は少し手前へもどる
mid = curve([(0, -.315, .075), (0, -.170, .40), (0, .015, .84), (0, .085, 1.28), (0, .060, 1.62), (0, .075, 1.885)], 16)
acc = [0]
for a, b in zip(mid, mid[1:]):
    acc.append(acc[-1] + (b - a).length)
L = acc[-1]
print("芯の長さ", round(L, 3))


def at(s):
    s = min(max(s, 0), L)
    i = max(k for k in range(len(acc) - 1) if acc[k] <= s)
    p = mid[i].lerp(mid[i + 1], (s - acc[i]) / (acc[i + 1] - acc[i]))
    j, k = max(i - 2, 0), min(i + 3, len(mid) - 1)
    t = (mid[k] - mid[j]).normalized()
    return p, V((0, -t.z, t.y))


def P(u, s, d):
    p, n = at(s)
    lean = .03 * (s / L) ** 2 - .012                       # 上へいくほど少し右へかたむく
    q = p + n * d + V((u + lean, 0, -.03 * (u / W) * (s / L) - .052))
    q.z = max(q.z, .013 if d else .0)                      # 下の端は重さでつぶれて、床にぺたりと座る
    return q


# 大の字の形（右半分。下から時計と反対まわり）。左は少し変えて写す
half = [(.0, .60), (.055, .40), (.10, .22), (.155, .155), (.265, .17), (.285, .235), (.245, .30), (.215, .50), (.180, .74), (.165, .98), (.185, 1.12),
        (.30, 1.20), (.375, 1.285), (.435, 1.33), (.44, 1.42), (.385, 1.455), (.315, 1.43), (.20, 1.385), (.085, 1.38), (.080, 1.43), (.140, 1.50), (.155, 1.60), (.115, 1.70), (.0, 1.745)]
left = [(-u * (1.0 if s < 1.1 else .97), s + (.05 if u > .28 and 1.1 < s < 1.5 else .0) + (.03 if s < .3 else 0)) for u, s in half[1:-1]]
man = [Vector(q) for q in half + left[::-1]]


def inset(poly, d):
    out, n = [], len(poly)
    for i in range(n):
        a, b, c = poly[i - 1], poly[i], poly[(i + 1) % n]
        n1, n2 = (b - a).normalized(), (c - b).normalized()
        n1, n2 = Vector((-n1.y, n1.x)), Vector((-n2.y, n2.x))
        m = (n1 + n2).normalized()
        out.append(b + m * min(d / max(m.dot(n1), .55), d * 1.5))
    return out


def inside(p, poly):
    r = False
    for a, b in zip(poly, poly[1:] + poly[:1]):
        if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x:
            r = not r
    return r


def dist(p, poly):
    best = 9
    for a, b in zip(poly, poly[1:] + poly[:1]):
        t = min(max((p - a).dot(b - a) / (b - a).length_squared, 0), 1)
        best = min(best, (p - a.lerp(b, t)).length)
    return best


EDGE = .036
core = inset(man, EDGE)
C = .045
rect = [Vector(q) for q in [(-W + C, 0), (W - C, 0), (W, C), (W, L - C), (W - C, L), (-W + C, L), (-W, L - C), (-W, C)]]
SX = [-.455, -.345, -.235, -.125, -.04, .04, .125, .235, .345, .455]
ROWS = [L * i / 9 for i in range(1, 9)]


def skin(bm, side, body, ms):
    vs, es = [], []

    def loop(poly):
        k = len(vs)
        vs.extend(poly)
        es.extend((k + i, k + (i + 1) % len(poly)) for i in range(len(poly)))

    def line(a, b):
        es.append((len(vs), len(vs) + 1))
        vs.extend((Vector(a), Vector(b)))
    loop(rect)
    if body:
        loop(man)
        loop(core)
    for x in SX:
        line((x, 0), (x, L))
    for y in ROWS:
        line((-W, y), (W, y))
    v2, _, f2, _, _, _ = delaunay_2d_cdt(vs, es, [], 0, 1e-5)
    out = []
    for p in v2:
        d = T / 2
        rim = min(W - abs(p.x), p.y, L - p.y)
        if rim > .02:
            d += .012 if min(abs(p.y - r) for r in ROWS) > .01 else .004
        if body and inside(p, man):
            d -= .062 * min(1, dist(p, man) / EDGE)
        out.append(bm.verts.new(P(p.x, p.y, d * side)))
    for f in f2:
        c = sum((v2[i] for i in f), Vector((0, 0))) / len(f)
        if not inside(c, rect):
            continue
        k = sum(c.x > x for x in SX) % 2
        deep = body and inside(c, man)
        q = bm.faces.new([out[i] for i in f])
        q.material_index = (2 if deep else 0) + k
    return


bm = bmesh.new()
skin(bm, 1, True, None)
skin(bm, -1, False, None)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
e = [q for q in bm.edges if len(q.link_faces) == 1]
r = bmesh.ops.bridge_loops(bm, edges=e)
for f in r["faces"]:
    f.material_index = 1
o = obj(bm, CREAM, "matto")
for m in (BLUE, CREAM2, BLUE2):
    o.data.materials.append(m)
# ふちのパイピング（表と裏）
rim = [(-W + C, 0), (0, 0), (W - C, 0), (W, C)] + [(W, y) for y in ROWS[::1]] + [(W, L - C), (W - C, L), (0, L), (-W + C, L), (-W, L - C)] + [(-W, y) for y in ROWS[::-1]] + [(-W, C)]
for s in (1, -1):
    q = [P(u, v, s * T / 2) for u, v in rim]
    q = [V((a.x, a.y, max(a.z, .0095))) for a in q]
    tube(q + [q[0], q[1]], .013, PIPE, 4, "fuchidori")
# 横の持ち手（左右に2つずつ。右下の1つはちぎれて垂れる）
for sx, s in ((1, .62), (1, 1.38), (-1, .52), (-1, 1.30)):
    a, b = P(sx * W, s - .11, 0), P(sx * W, s + .11, 0)
    o2 = V((sx * .024, 0, 0))
    if (sx, s) == (1, .62):
        tube([b - o2 * .3, b + o2, b + o2 * 1.1 + V((0, -.01, -.09)), b + o2 * .5 + V((0, -.03, -.19))], .011, PIPE, 4, "mochite")
    else:
        tube([a - o2 * .3, a + o2, b + o2, b - o2 * .3], .011, PIPE, 4, "mochite")
# 裂け目と、飛び出したばね（右の肩の上）
c, n = at(1.665)
q = P(.315, 1.665, T / 2 + .012)
star = [(.075, .01), (.03, .03), (.02, .075), (-.012, .03), (-.07, .035), (-.03, -.004), (-.05, -.055), (-.004, -.028), (.04, -.06), (.03, -.012)]
tilt = math.degrees(math.atan2(n.z, -n.y))
prism([(x * 1.45, z * 1.45) for x, z in star], .02, WOOL, q, (-tilt, 0, 0), name="wata")
prism([(x * 1.05, z * 1.05) for x, z in star], .02, DARK, q + n * .004, (-tilt, 0, 0), name="ana")
bp = curve([q - n * .02, q + n * .10, q + n * .20 + V((.015, 0, .025)), q + n * .285 + V((.05, 0, .09))], 10)
pts = []
for i, p in enumerate(bp):
    t = (bp[min(i + 1, len(bp) - 1)] - bp[max(i - 1, 0)]).normalized()
    a = V((1, 0, 0))
    a = (a - t * a.dot(t)).normalized()
    b = t.cross(a)
    w = 2 * math.pi * i / 7
    pts.append(p + (a * math.cos(w) + b * math.sin(w)) * (.046 + .010 * i / len(bp)))
tube(pts, .0095, STEEL, 5, "bane")
# とじボタン（へこみをよけて）と、はがれかけの当て布
for u, s in ((-.40, .42), (.40, .42), (-.40, .84), (.40, .84), (-.40, 1.10), (.40, 1.10), (0, .20), (-.18, 1.80)):
    lathe([(.022, -.012), (.020, .008), (.008, .014)], PIPE, 6, P(u, s, T / 2 + .009), (math.degrees(math.atan2(-at(s)[1].y, at(s)[1].z)), 0, 0), name="botan")
for (u, s, w, h, r) in ((-.30, .60, .15, .17, 9),):
    t = math.degrees(math.atan2(at(s)[1].z, -at(s)[1].y))
    o = box((0, 0, 0), (w, .016, h), STAIN, 0, (0, r, 0), name="atenuno")
    for a, b in ((-1, .6), (1, .6), (-1, -.5), (1, -.5), (.5, 1), (-.5, 1), (.5, -1), (-.5, -1)):
        k = abs(a) == 1
        copy(box((a * w * .5, -.010, b * h * .5), (.03 if k else .008, .008, .008 if k else .03), PIPE, 0, name="nuime"), rot=(-t, 0, 0), loc=P(u, s, T / 2 + .010))
        bpy.data.objects.remove(bpy.data.objects["nuime"])
    move(o, rot=(-t, 0, 0), loc=P(u, s, T / 2 + .010))
ticket(P(-.315, 1.60, T / 2 + .0052), at(1.575)[1], 6)
save(HERE, "sodai_matto")
