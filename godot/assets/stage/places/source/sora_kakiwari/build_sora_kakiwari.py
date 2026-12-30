import os, sys, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa
from mathutils.geometry import delaunay_2d_cdt
R = random.Random(4)
start()
S1, S2, S3, S4 = mat("sora1", "#2E6DB4"), mat("sora2", "#4C92D0"), mat("sora3", "#7DB9E2"), mat("sora4", "#B0D9EC")
HAZE, WHITE = mat("kasumi", "#E3ECE9"), mat("shiro", "#FCF9F0")
C1, C2 = mat("kumo1", "#C9D6E6"), mat("hai", "#A3B0C2")
FAR, NEAR = mat("oka1", "#8DB9B4"), mat("oka2", "#6FA36C")
WOOD, CARD, DARK = mat("ki", "#D3A668"), mat("danboru", "#A97747"), mat("sumi", "#343B4A")
GOLD = mat("kin", "#F6C546", .28, .15)

# ---------- 絵（x, z の平面で、下から順に重ねる）
def scallop(p, bulge=.35, k=5, close=True):
    """点の間を、外へふくらむ弧でつなぐ（右まわりに並べる）"""
    out, n = [], len(p)
    for i in range(n if close else n - 1):
        a, b = V(p[i]), V(p[(i + 1) % n])
        d = b - a
        nn = V((-d.y, d.x))
        for j in range(k):
            t = j / k
            out.append(tuple(a + d * t + nn * bulge * 4 * t * (1 - t)))
    return out if close else out + [tuple(p[-1])]

def circ(x, z, r, n=11, sx=1.0, a=.2):
    return [(x + r * sx * math.cos(a + 2 * math.pi * i / n), z + r * math.sin(a + 2 * math.pi * i / n)) for i in range(n)]

def line(p, w):
    q = []
    for a, b in zip(p, p[1:]):
        a, b = V(a), V(b)
        d = (b - a).normalized()
        s = V((-d.y, d.x)) * w / 2
        a, b = a - d * w * .3, b + d * w * .3
        q.append([tuple(a - s), tuple(b - s), tuple(b + s), tuple(a + s)])
    return q

def wave(z, amp, f, ph):
    return [(x * .72 - 9, z + amp * math.sin(f * (x * .72) + ph) + amp * .5 * math.sin(2.3 * f * x * .72 + ph * 2)) for x in range(0, 26)]

def under(top):
    return [(-9, -1)] + top + [(9, -1)][:1]

L = []                                                                 # (形, 色)
# 太陽のまわりの明るみ
SUN = (4.02, 5.55)
L.append((circ(*SUN, 1.12, 20), S3))
# 入道雲：塊ごとに 影 → 中間 → 日なた（日は右上の太陽から）
BODY = scallop([(-6.9, 1.75), (-6.75, 2.45), (-5.95, 2.75), (-5.6, 3.35), (-4.75, 3.5), (-4.6, 4.05), (-4.0, 4.35), (-4.05, 5.25), (-3.5, 5.55), (-3.45, 6.3), (-2.7, 6.95),
                (-1.45, 7.05), (-.55, 6.6), (-.3, 5.95), (.35, 5.55), (.3, 4.75), (.95, 4.3), (.95, 3.65), (1.75, 3.45), (2.1, 2.85), (2.95, 2.6), (3.3, 1.75)], .2)
L.append((BODY, C1))
def lump(x, z, w, h, n=6, seed=0, sh=True):
    """もくもくの一塊。上はでこぼこの山、下はなだらか。右上ほど明るい"""
    r = random.Random(seed)
    def blob(cx, cz, w, h, b, low):
        up = [(cx + w * math.cos(math.pi * (1 - i / n)) * (1 if 0 < i < n else 1.0), cz + h * math.sin(math.pi * i / n) * r.uniform(.9, 1.1)) for i in range(n + 1)]
        a = scallop(up, b, 2, False)
        return a + [(cx + w * .55, cz - h * low), (cx + w * .05, cz - h * low * .55), (cx - w * .5, cz - h * low * 1.05)]
    if sh:
        L.append((blob(x - .13 * w, z - .16 * h, w * 1.02, h * 1.02, .2, .5), C2))
    L.append((blob(x, z, w, h, .2, .42), HAZE))
    L.append((blob(x + .14 * w, z + .12 * h, w * .78, h * .82, .2, .16), WHITE))
lump(-2.05, 5.95, 1.3, 1.12, 6, 1, False)
lump(-.55, 5.0, .92, 1.0, 5, 2)
lump(-3.2, 4.55, .95, 1.12, 5, 3)
lump(-1.7, 3.95, 1.35, 1.42, 6, 4)
lump(.55, 3.3, 1.0, 1.0, 5, 11)
lump(-4.75, 2.6, 1.15, .98, 6, 5)
lump(1.85, 2.2, 1.25, .85, 5, 6)
lump(-2.6, 2.3, 1.55, 1.2, 7, 7)
lump(-6.05, 1.98, .72, .5, 4, 8)
lump(-.1, 2.1, 1.05, .85, 5, 9)
# 雲の底：かすみへ溶ける、よこ長の帯
L.append((scallop([(-7.0, 1.2), (-6.7, 1.95), (-5.2, 2.05), (-3.9, 1.9), (-2.2, 2.1), (-.4, 1.9), (1.2, 2.08), (2.9, 1.9), (3.7, 1.2)], .09, 4), C1))
L.append((scallop([(-7.4, .8), (-7.0, 1.62), (-5.0, 1.78), (-2.9, 1.58), (-.6, 1.76), (1.7, 1.6), (3.6, 1.66), (4.4, .8)], .06, 4), HAZE))
# 小さな雲
for x, z, s in ((-6.75, 4.95, 1.0), (2.75, 4.05, .8)):
    L.append((scallop([(x - .95 * s, z - .18 * s), (x - .55 * s, z + .16 * s), (x + .1 * s, z + .3 * s), (x + .65 * s, z + .12 * s), (x + 1.0 * s, z - .18 * s)], .16, 4), C1))
    L.append((scallop([(x - .6 * s, z - .04 * s), (x - .35 * s, z + .17 * s), (x + .15 * s, z + .29 * s), (x + .6 * s, z + .13 * s), (x + .8 * s, z - .04 * s)], .16, 4), WHITE))
# 右の雲：左半分は塗ってあり、右半分は下描きのまま
RC = [(4.75, 2.35), (4.9, 2.95), (5.45, 3.2), (5.65, 3.85), (6.35, 4.2), (6.95, 3.85), (7.1, 3.25), (7.6, 2.95), (7.75, 2.35)]
L.append((scallop(RC, .2), C1))
L.append((scallop([(5.1, 2.6), (5.15, 2.95), (5.6, 3.2), (5.85, 3.75), (6.35, 4.05), (6.85, 3.8), (6.6, 2.6)], .2), WHITE))
# 丘
hill1 = [(-9, -1)] + [(-9, 1.25)] + scallop([(-8.2, 1.3), (-6.4, 1.62), (-4.6, 1.2), (-2.6, 1.0), (-.6, 1.28), (1.2, 1.05), (3.2, 1.35), (5.2, 1.72), (7.2, 1.35), (9, 1.2)], .06, 4, False) + [(9, -1)]
L.append((hill1, FAR))
hill2 = [(-9, -1), (-9, .95)] + scallop([(-8, .92), (-5.6, .62), (-3.9, .5)], .05, 4, False) + scallop([(-3.9, .5), (-3.55, .56), (-3.2, .58), (-2.8, .52)], .45, 4, False) + \
    scallop([(-2.7, .5), (.4, .74), (3.0, .5), (5.4, .86), (9, .7)], .05, 5, False) + [(9, -1)]
L.append((hill2, NEAR))
L.append(([(-.6, -1), (.1, .2), (.38, .32), (.42, .42), (.2, .52), (.22, .6), (.5, .74), (.6, .74), (.4, .6), (.42, .53), (.75, .42), (.78, .3), (.62, .18), (.5, -1)], HAZE))     # 丘の道
for x, z, r in ((-6.9, .98, .2), (-6.6, .93, .15), (3.0, .62, .19), (3.32, .62, .15), (4.65, .8, .17)):                   # 木立
    L.append((circ(x, z, r, 8), FAR if z < .7 else NEAR))
# 描きかけ：はけの帯ごとに、絵の具が尽きていく
def stroke_edge(x0, slope, amp, seed):
    q, r, z = [(9.5, -1)], random.Random(seed), -.2
    while z < 7.6:                                                     # はけの1往復：毛先の3本の段
        h = r.uniform(.42, .6)
        x = x0 + slope * (z / 7) + r.uniform(-amp, amp)
        e = r.uniform(.05, .16)
        q += [(x - e, z + .01), (x - e + .05, z + h * .3), (x + .02, z + h * .32), (x, z + h * .7), (x - e * .5, z + h * .72), (x - e * .6, z + h - .01)]
        z += h
    return q + [(9.5, 7.8)]
for x0, sl, am, s, c in ((5.32, .1, .2, 3, S4), (5.84, .08, .19, 5, C2), (6.32, .05, .2, 8, CARD), (6.78, .0, .2, 13, WHITE)):
    L.append((stroke_edge(x0, sl, am, s), c))
for x, z, h, c in ((5.62, 3.3, .5, S4), (6.17, 4.55, .62, C2), (6.75, 2.1, .7, CARD)):            # たれ
    L.append(([(x, z), (x + .06, z), (x + .06, z - h), (x + .03, z - h - .05), (x, z - h)], c))
SK = []
SK += line(scallop([(6.72, 4.28), (7.05, 3.85), (7.2, 3.2), (7.68, 2.9), (7.8, 2.3)], .2, 5, False) + [(6.6, 2.3)], .05)     # 雲
SK += line(scallop([(6.7, 3.35), (6.98, 3.1), (7.1, 2.65)], .2, 4, False), .04)
SK += line([(6.6, 1.42), (7.0, 1.4), (7.5, 1.3), (8.1, 1.22)], .05) + line([(6.6, .84), (7.2, .86), (8.1, .74)], .05)         # 丘
L += [(q, DARK) for q in SK]

def inside(p, q):
    x, z = p
    r = False
    for (ax, az), (bx, bz) in zip(q, q[1:] + q[:1]):
        if (az > z) != (bz > z) and x < (bx - ax) * (z - az) / (bz - az) + ax:
            r = not r
    return r

# ---------- 板
XE = [-8, -6.5, -5, -3.333, -1.667, 0, 1.667, 3.333, 5, 6.5, 8]
YE = [-1.6, -.5, 0, 0, 0, 0, 0, 0, 0, -.5, -1.6]
ZE = [.1 + 1.15 * i for i in range(7)]
def yat(x):
    for i in range(10):
        if x <= XE[i + 1] or i == 9:
            return YE[i] + (YE[i + 1] - YE[i]) * (x - XE[i]) / (XE[i + 1] - XE[i])

def painted(poly, off, sh, step, name, ura=WOOD, back=.035):
    """形 poly（凸でなくてよい）を、絵の色で塗り分けた一枚の板にする"""
    lo = [min(q[k] for q in poly) for k in (0, 1)]
    hi = [max(q[k] for q in poly) for k in (0, 1)]
    bands = [(under(wave(z + sh, .10, .8, i * 2.1)), c) for i, (z, c) in enumerate(((5.65, S2), (4.35, S3), (3.05, S4), (1.95, HAZE)))]
    cols = [S1, S2, S3, S4, HAZE]
    if step:
        bands = [(b, cols[max(0, cols.index(c) + step) if c != HAZE else 4]) for b, c in bands]
    lay = [(s, c) for s, c in bands + L if max(q[0] for q in s) > lo[0] and min(q[0] for q in s) < hi[0] and max(q[1] for q in s) > lo[1] and min(q[1] for q in s) < hi[1]]
    vs, es = [V(q) for q in poly], [(i, (i + 1) % len(poly)) for i in range(len(poly))]
    for s, _ in lay:                                                   # 板の外の線は、四角で切って捨てる
        for a, b in zip(s, s[1:] + s[:1]):
            t0, t1, ok = 0.0, 1.0, True
            for k in (0, 1):
                d = b[k] - a[k]
                for lim, sg in ((lo[k] - .3, 1), (hi[k] + .3, -1)):
                    f, g = sg * (a[k] - lim), sg * d
                    if abs(g) < 1e-9:
                        ok &= f >= 0
                    elif g > 0:
                        t0 = max(t0, -f / g)
                    else:
                        t1 = min(t1, -f / g)
            if ok and t0 < t1:
                a_, d_ = V(a), V(b) - V(a)
                vs += [a_ + d_ * t0, a_ + d_ * t1]
                es.append((len(vs) - 2, len(vs) - 1))
    v2, _, f2, *_ = delaunay_2d_cdt(vs, es, [], 0, 1e-4)
    bm = bmesh.new()
    bv, mats = {}, []
    for f in f2:
        c = sum((v2[i] for i in f), V((0, 0))) / len(f)
        if not inside(c, poly):
            continue
        col = S2 if step > 0 else S1
        for s, m in lay:
            if inside(c, s):
                col = m
        if col not in mats:
            mats.append(col)
        for i in f:
            if i not in bv:
                bv[i] = bm.verts.new((v2[i].x, yat(v2[i].x) - off, v2[i].y))
        fc = bm.faces.new([bv[i] for i in f])
        fc.material_index = mats.index(col)
        fc.normal_update()
        if fc.normal.y > 0:
            fc.normal_flip()
    # 同じ色の三角をまとめて減らす
    bmesh.ops.dissolve_limit(bm, angle_limit=.01, verts=bm.verts[:], edges=bm.edges[:], delimit={"MATERIAL"})
    # ふちを後ろへのばし、裏板でふさぐ
    mats.append(WOOD)
    be = [e for e in bm.edges if e.is_boundary]
    r = bmesh.ops.extrude_edge_only(bm, edges=be)["geom"]
    nv = [g for g in r if isinstance(g, bmesh.types.BMVert)]
    for v in nv:
        v.co.y = yat(v.co.x) + back
    for f in [g for g in r if isinstance(g, bmesh.types.BMFace)]:
        f.material_index = len(mats) - 1
    k = bmesh.ops.contextual_create(bm, geom=[e for e in bm.edges if e.is_boundary])
    mats.append(ura)
    for f in k["faces"]:
        f.material_index = len(mats) - 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o

STEP = {(0, 3): 1, (7, 5): 1, (6, 2): 1, (1, 4): 1}
URA = {(1, 1): FAR, (1, 2): FAR, (4, 4): HAZE, (5, 1): CARD, (7, 3): S4, (8, 0): CARD, (3, 5): CARD, (6, 4): CARD, (0, 5): HAZE}      # 前の作品の板の使い回し
G = .008
for i in range(10):
    for j in range(6):
        if i == 9 and j >= 4:                                          # まだ張っていない2枚
            continue
        a, b, c, d = XE[i] + G, XE[i + 1] - G, ZE[j] + G, ZE[j + 1] - G
        painted([(a, c), (b, c), (b, d), (a, d)], R.choice((0, .006, .014)), R.uniform(-.13, .13), STEP.get((i, j), 0), "ita_%d%d" % (i, j), URA.get((i, j), WOOD))
# 板の上にはみ出した雲の頭（切りぬき）
CX, zc = [], 7.012
for a, b in zip(BODY, BODY[1:] + BODY[:1]):
    if a[1] > zc:
        CX.append(a)
    if (a[1] > zc) != (b[1] > zc):
        CX.append((a[0] + (b[0] - a[0]) * (zc - a[1]) / (b[1] - a[1]), zc))
painted(CX, 0, 0, 0, "kirinuki")

# ---------- 骨
def beam(a, b, w, d, m=WOOD, side=None, name="kaku"):
    """a から b への角材。w = 横の幅、d = もう一方の厚み"""
    a, b = V(a), V(b)
    t = (b - a).normalized()
    s = V(side).normalized() if side else (V((1, 0, 0)) if abs(t.x) < .5 else V((0, 0, 1)))
    s = (s - t * s.dot(t)).normalized()
    u = t.cross(s)
    return loft([[p + s * w / 2 * i + u * d / 2 * j for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for p in (a, b)], m, name=name)
for i, (x, y) in enumerate(zip(XE, YE)):
    x2 = x + (.05 if i == 0 else -.05 if i == 10 else 0)
    beam((x2, y + .15, 0), (x2, y + .15, 7.0 + (.12 if i in (3, 6) else -.06 if i == 5 else 0)), .11, .13, WOOD if i % 4 else CARD, name="tate")
for j, z in enumerate(ZE):
    z = z + (.0 if j else -.045)
    for i in range(10):
        if YE[i] == YE[i + 1] and i not in (2, 5):
            continue
        n = {2: 5, 5: 8}.get(i, i + 1)
        beam((XE[i], YE[i] + .062, z), (XE[n], YE[n] + .062, z), .10, .055, CARD, name="yoko")
beam((-2.1, .062, 7.0), (-2.1, .062, 7.22), .09, .05, name="yoko")
beam((-2.75, .062, 6.95), (-2.75, .062, 7.12), .09, .05, name="yoko")
for a, b in (((-6.5, 1.2), (-5, 3.6)), ((0, 3.5), (-1.667, 1.2)), ((5, 3.6), (3.333, 6.9))):
    beam((a[0], yat(a[0]) + .235, a[1]), (b[0], yat(b[0]) + .235, b[1]), .10, .05, CARD, side=(0, 0, 1), name="sujikai")

def bag(x, y, z=0, r=0, m=C1):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.08)
    for v in bm.verts:
        k = 1 - .35 * max(0, abs(v.co.x) - .55)
        v.co = V((v.co.x * .34, v.co.y * .20 * k, max(-.62, v.co.z) * .15 * k + .093))
    obj(bm, m, "sunabukuro", (x, y, z), (0, 0, r))
    p = V((x, y, z + .1)) + V((math.cos(math.radians(r)), math.sin(math.radians(r)), 0)) * .32
    box(p, (.12, .16, .10), DARK, 0, (0, 0, r), name="sunabukuro")

ATARI = []
for x, top, foot, bags in ((-6.5, 5.0, 2.45, 2), (-3.333, 5.6, 2.5, 3), (6.5, 5.0, 2.4, 2)):
    y = yat(x) + .15
    sx = x + .11
    beam((sx, y + .02, top + .1), (sx, foot, .12), .10, .10, name="tsukkai")
    beam((x, y - .02, .06), (x, foot + .1, .06), .12, .12, CARD, name="nedai")
    t = .52
    beam((sx + .06, y - .02, top * .45), (sx + .06, y + (foot - y) * .62, top * .45), .05, .11, CARD, side=(1, 0, 0), name="tsukkai")
    box((sx - .02, foot - .02, .15), (.28, .22, .10), WOOD, 0, name="nedai")
    for k in range(bags):
        bag(x + (-.05, .03, -.02)[k], foot - .42, .112 + .15 * k, (12, -14, 8)[k], C1 if k != 1 else HAZE)
    ATARI.append((x, y, top, foot))

# ---------- はりぼてのキリン（頭でつっぱる）
KX = 1.667
def ring(c, t, rx, rz, n=8):
    t = V(t).normalized()
    s = V((1, 0, 0))
    u = t.cross(s).normalized()
    return [V(c) + s * rx * math.cos(2 * math.pi * (i + .5) / n) + u * rz * math.sin(2 * math.pi * (i + .5) / n) for i in range(n)]
def body(spec, m=GOLD, name="kirin", n=8):
    return loft([ring((KX + dx, y, z), t, a, b, n) for dx, y, z, t, a, b in spec], m, name=name)
D = body([(0, 2.42, 1.80, (0, -1, .1), .14, .16), (0, 2.34, 1.80, (0, -1, .1), .27, .30), (0, 2.08, 1.82, (0, -1, .15), .32, .36), (0, 1.78, 1.90, (0, -1, .3), .33, .38), (0, 1.52, 2.0, (0, -1, .5), .28, .34), (0, 1.36, 2.12, (0, -1, .8), .17, .22)])
N = body([(0, 1.62, 2.0, (0, -.5, 1), .22, .30), (0, 1.40, 2.45, (0, -.45, 1), .18, .23), (0, 1.20, 2.95, (0, -.4, 1), .155, .19), (0, 1.0, 3.45, (0, -.38, 1), .145, .17), (0, .82, 3.95, (0, -.36, 1), .135, .155), (0, .70, 4.35, (0, -.3, 1), .13, .15)])
H = body([(0, .92, 4.46, (0, -1, -.25), .10, .12), (0, .80, 4.45, (0, -1, -.25), .18, .20), (0, .62, 4.40, (0, -1, -.3), .19, .20), (0, .46, 4.32, (0, -1, -.35), .13, .14), (0, .32, 4.27, (0, -1, -.3), .135, .125), (0, .215, 4.25, (0, -1, -.3), .11, .10)])
for o, k in ((D, 3), (N, 5)):
    for p in o.data.polygons:
        i = p.index % 8
        j = p.index // 8
        if len(p.vertices) == 4 and (i * 3 + j * 5) % 8 in (0, 3, 5):
            if len(o.data.materials) == 1:
                o.data.materials.append(CARD)
            p.material_index = 1
paint(H, CARD, lambda c, n: c.y < .33)
for s in (-1, 1):
    for y0, y1, z0 in ((1.62, 1.48, 1.85), (2.22, 2.40, 1.75)):
        x = KX + s * .19
        tube([(x, y0, z0), (x + s * .03, (y0 + y1) / 2 + .03, 1.0), (x + s * .05, y1, .30)], [.12, .08, .07], GOLD, 6, "kirin")
        tube([(x + s * .05, y1, .32), (x + s * .055, y1, .10)], [.085, .11], CARD, 6, "kirin")
    tube([(KX + s * .08, .74, 4.55), (KX + s * .10, .77, 4.82)], .028, GOLD, 5, "kirin")
    ball((KX + s * .10, .77, 4.84), .055, CARD, 1, name="kirin")
    loft([ring((KX + s * .14, .84, 4.52), (s, .2, .25), .001 + .04, .05, 5), ring((KX + s * .30, .88, 4.60), (s, .2, .25), .05, .08, 5), ring((KX + s * .42, .90, 4.60), (s, .2, .25), .01, .02, 5)], GOLD, name="kirin")
    ball((KX + s * .165, .60, 4.46), .075, WHITE, 1, name="kirin")
    ball((KX + s * .225, .585, 4.455), .035, DARK, 1, name="kirin")
beam((KX, 1.72, 2.3), (KX, .88, 4.42), .05, .10, CARD, name="kirin")                    # たてがみ
tube([(KX, 2.40, 1.88), (KX, 2.52, 1.6), (KX, 2.50, 1.25)], [.035, .025, .03], GOLD, 5, "kirin")
ball((KX, 2.50, 1.18), .07, CARD, 1, (1, 1, 1.6), name="kirin")
box((KX, 1.94, .055), (.95, 1.25, .11), WOOD, 0, name="kirindai")
bag(KX + .02, 1.95, .11, 5); bag(KX - .05, 1.93, .27, -12, HAZE)
beam((KX - .5, .235, 4.25), (KX + .5, .235, 4.25), .20, .06, CARD, side=(0, 0, 1), name="ate")       # 頭の当て木（たて木に釘）

# まだ張っていない板：裏に立てかけ
q = box((0, 0, .575), (1.45, .035, 1.15), WOOD, 0, name="yobi")
move(q, (4.18, .44, .004), (12, 0, 0))
q = box((0, 0, .575), (1.45, .035, 1.15), WHITE, 0, name="yobi")
move(q, (4.30, .50, .0), (13, 0, 2))

# ---------- 太陽の中華なべ
sx, sz = SUN
wok = lathe([(.66, 0), (.70, .012), (.70, .04), (.62, .10), (.50, .17), (.33, .235), (.14, .265)], GOLD, 16, (sx, -.012, sz), (90, 0, 0), name="taiyou")
for a in (155,):                                                       # 片手の耳
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    e = V((c, 0, s)); g = V((-s, 0, c)); o = V((sx, -.045, sz))
    tube([o + e * .64 + g * .2, o + e * .78 + g * .19, o + e * .88 + g * .1, o + e * .88 - g * .1, o + e * .78 - g * .19, o + e * .64 - g * .2], .034, DARK, 6, "taiyou")
a = math.radians(-38)
e = V((math.cos(a), 0, math.sin(a))); o = V((sx, -.05, sz))
tube([o + e * .60, o + e * .92], .045, DARK, 6, "taiyou")
tube([o + e * .90, o + e * 1.0, o + e * 1.32, o + e * 1.38], [.05, .062, .07, .045], CARD, 7, "taiyou")
for a in (20, 75, 115, 200, 262, 300):                                 # 曲げ釘
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    o = V((sx, 0, sz)); e = V((c, 0, s))
    tube([o + e * .745 + V((0, .03, 0)), o + e * .745 + V((0, -.07, 0)), o + e * .63 + V((0, -.085, 0))], .017, DARK, 4, "taiyou")

# ---------- 右の前：足場
PZ = 1.42
for x in (5.45, 6.75):
    for s, yb, yt in ((1, -1.95, -1.62), (-1, -1.12, -1.44)):
        for dx in (-.21, .21):
            beam((x + dx, yb, 0), (x + dx * .8, yt, PZ + .22), .06, .05, WOOD, name="kyatatsu")
        for k, z in enumerate((.34, .70, 1.06, 1.36)):
            y = yb + (yt - yb) * z / (PZ + .22)
            box((x, y, z), (.42, .09, .045), CARD, 0, name="kyatatsu")
    box((x, -1.53, PZ + .225), (.42, .28, .05), CARD, .01, name="kyatatsu") if x > 9 else None
box((6.10, -1.53, PZ - .017), (2.0, .30, .055), WOOD, 0, (0, 0, 1), name="watari")
def can(x, y, z, m, r=.13, h=.27, tilt=None, k=C2):
    o = [lathe([(r, 0), (r, h * .93), (r * 1.06, h * .94), (r * 1.06, h), (r * .92, h), (r * .92, h * .90)], k, 8, name="kan"),
         lathe([(r * .93, h * .84), (r * .93, h * .925)], m, 8, name="kan"),
         box((r * .98, 0, h * .72), (.05, .10, h * .5), m, 0, name="kan")]
    move(o[2], rot=(0, 0, -75))
    for q in o:
        if tilt:
            move(q, (0, 0, r * 1.06), (90, 0, tilt))
        move(q, (x, y, z))
for x, y, m in ((5.02, -1.62, S1), (5.98, -1.80, S3), (6.36, -1.72, C2), (7.32, -1.74, CARD)):          # 使った順：青 → 水色 → 灰色 → 段ボール色
    can(x, y, 0, m)
can(6.02, -1.33, 0, S1, tilt=25)
can(6.42, -1.52, PZ + .005, CARD, .11, .22)
beam((6.42, -1.50, PZ + .12), (6.56, -1.56, PZ + .46), .035, .035, WOOD, name="hake")
# 長靴（青く塗られた）
for x, r in ((5.80, 8), (6.06, -16)):
    A = [loft([ring((0, 0, z), (0, 0, 1), a, b, 7) for z, a, b in ((.03, .075, .09), (.14, .068, .08), (.30, .085, .09), (.36, .09, .095))], S1, name="nagagutsu"),
         loft([ring((0, y, z), (0, -1, 0), a, b, 7) for y, z, a, b in ((.09, .075, .06, .05), (.0, .085, .08, .065), (-.13, .075, .085, .058), (-.21, .06, .055, .04))], S1, name="nagagutsu"),
         loft([ring((0, 0, z), (0, 0, 1), .097, .102, 7) for z in (.335, .375)], S3, name="nagagutsu"),
         box((0, -.05, .015), (.17, .31, .03), DARK, .008, name="nagagutsu")]
    for q in A:
        move(q, (x, -1.50, PZ + .005), (0, 0, r))
# ローラー：段ボール色の、最後のひと塗りの所に立てかけ
ry = yat(6.92)
beam((7.02, -1.93, 0), (6.92, ry - .16, 2.62), .045, .045, WOOD, name="roller")
tube([(6.92, ry - .16, 2.58), (6.92, ry - .15, 2.74), (6.70, ry - .10 + .03, 2.76), (6.70, ry - .09, 2.88)], .014, DARK, 5, "roller")
lathe([(.055, -.17), (.075, -.15), (.075, .15), (.055, .17)], CARD, 9, (6.86, yat(6.86) - .078, 2.90), (0, 90, 18 - 36.2), name="roller")
tube([(6.70, ry - .09, 2.88), (6.72, yat(6.72) - .08, 2.90)], .014, DARK, 5, "roller")
bag(-7.55, -1.62, 0, 35)
box((-7.55, -1.42, .04), (.12, .3, .08), WOOD, 0, name="nedai")

# ---------- 当たり
def bx(c, s, r=None):
    f = lambda v: "Vector3(%s)" % ", ".join("%.3g" % (q + 0) for q in v)
    return '["box", %s, %s%s]' % (f((c[0], c[2], -c[1])), f((s[0], s[2], s[1])), ", " + f(r) if r else "")
A = [bx((0, .1, 3.52), (10, .24, 7.04))]
for i in (0, 1, 8, 9):
    dx, dy = XE[i + 1] - XE[i], YE[i + 1] - YE[i]
    A.append(bx(((XE[i] + XE[i + 1]) / 2, (YE[i] + YE[i + 1]) / 2 + .1, 3.5), (math.hypot(dx, dy), .22, 7), (0, math.degrees(math.atan2(dy, dx)), 0)))
A.append(bx((6.10, -1.535, .72), (1.9, .82, 1.44)))
for x, y, t, f in ATARI:                                               # つっかい棒：かたむけた角材
    ln = math.hypot(f - y, t)
    A.append(bx((x + .08, (y + f) / 2, t / 2), (.22, .16, ln), (math.degrees(math.atan2(f - y, t)), 0, 0)))
A.append(bx((KX, 1.93, 1.12), (.95, 1.25, 2.24)))
open(os.path.join(HERE, "atari.txt"), "w", encoding="utf-8").write("\n".join(A) + "\n")
for o in bpy.context.scene.objects:
    for v in o.data.vertices:
        v.co.z = max(0, v.co.z)
n = {}
for o in bpy.context.scene.objects:
    o.data.calc_loop_triangles()
    k = o.name.split(".")[0].split("_")[0]
    n[k] = n.get(k, 0) + len(o.data.loop_triangles)
print(n)
save(HERE, "sora_kakiwari")
