"""sha_hako（事務所の、横と裏の壁・屋根。外と中の両面）
    python dougu/bl.py sha_hako/build_sha_hako.py      -> sha_hako.blend と sha_hako.glb
原点は事務所の正面の壁のまん中の床。-Y が正面、+Y が奥、+X が東。寸法のもとは minaoshi/sha_hako.md の「つなぎ目の表」。
部品の名前の頭：yane_ 屋根 ／ garasu 窓ガラス ／ ほかは普通"""
import math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
from kit import V, bmesh, bpy                                         # noqa: E402
start()
R = random.Random(23)
rnd = R.uniform
P1, P2, P3 = mat("P1", "#E6D9BB", .9), mat("P2", "#D3C29C", .9), mat("P3", "#EDE2C6", .9)
P4, P5, P6 = mat("P4", "#4E8288"), mat("P5", "#3A666D"), mat("P6", "#F4EDDA")
P7, P8, P9 = mat("P7", "#9A6B3F"), mat("P8", "#6E4C33"), mat("P9", "#C7A06B")
P10, P11, P12, P13 = mat("P10", "#97392B"), mat("P11", "#B4664A"), mat("P12", "#40474D", .6), mat("P13", "#AAB2B6", .5)
P15, P16, P17 = mat("P15", "#5E6E80"), mat("P16", "#9A5D4E"), mat("P17", "#97A6A4", .6)
P22, P23, P24 = mat("P22", "#ABA595", .9), mat("P23", "#E9C24E"), mat("P24", "#5A7DB2")
GARASU = mat("garasu", "#BFD8E4", .1)
sin, cos, pi = math.sin, math.cos, math.pi

# ================================================================ 道具
# 面の座標 (u, d, z)：u は面に沿う横、d は面から外へ出る長さ、z は上（屋根では軒からの坂の長さ）
E = lambda u, d, z: V((7.12 + d, u, z))            # 東の外
W = lambda u, d, z: V((-7.12 - d, u, z))           # 西の外
B = lambda u, d, z: V((u, 12.12 + d, z))           # 裏の外
S = lambda u, d, z: V((u, 4.32 + d, z))            # 段差の壁の外
EI = lambda u, d, z: V((6.88 - d, u, z))           # 中の面
WI = lambda u, d, z: V((-6.88 + d, u, z))
BI = lambda u, d, z: V((u, 11.88 - d, z))
SI = lambda u, d, z: V((u, 4.08 - d, z))
G = lambda x, y, z: V((x, y, z))
TH, PH, MH = math.atan(.455), math.atan(.17), math.atan(.25)
LF, LR = 2.55 / cos(TH), 7.45 / cos(PH)            # 坂の長さ
FS = lambda u, d, s: V((u, -.45 + s * cos(TH) - d * sin(TH), 6.5 + s * sin(TH) + d * cos(TH)))      # 手前の屋根の南
FN = lambda u, d, s: V((u, 4.65 - s * cos(TH) + d * sin(TH), 6.5 + s * sin(TH) + d * cos(TH)))      # 北
RE = lambda u, d, s: V((7.45 - s * cos(PH) + d * sin(PH), u, 5.0 + s * sin(PH) + d * cos(PH)))      # 奥の屋根の東
RW = lambda u, d, s: V((-7.45 + s * cos(PH) - d * sin(PH), u, 5.0 + s * sin(PH) + d * cos(PH)))     # 西
ME = lambda u, d, s: V((1.62 - s * cos(MH) + d * sin(MH), u, 6.82 + s * sin(MH) + d * cos(MH)))     # 越し屋根
MW = lambda u, d, s: V((-1.62 + s * cos(MH) - d * sin(MH), u, 6.82 + s * sin(MH) + d * cos(MH)))
fz = lambda y: 6.5 + .455 * min(y + .45, 4.65 - y)
rz = lambda x: 5.0 + .17 * (7.45 - abs(x))
BAG = {}


def lo(name, m, rings, cap=(1, 1), skip=()):
    """輪をつないだ形を、名前と色ごとの袋へ入れる。cap は初めと終わりのふた（埋まって見えない所は 0）、skip は作らない横の面。"""
    cap = (cap, cap) if isinstance(cap, bool) else cap
    vs, fs = BAG.setdefault((name, m.name), ([], []))
    k, n = len(vs), len(rings[0])
    for r in rings:
        vs.extend(tuple(p) for p in r)
    for a in range(len(rings) - 1):
        for i in range(n):
            if i in skip:
                continue
            j = (i + 1) % n
            fs.append((k + a * n + i, k + a * n + j, k + (a + 1) * n + j, k + (a + 1) * n + i))
    if cap[0]:
        fs.append(tuple(k + i for i in range(n)))
    if cap[1]:
        fs.append(tuple(k + (len(rings) - 1) * n + i for i in range(n)))


def omote(bm):
    """裏のふたを省いた形は、面の表裏が逆になる事がある。かたまりごとに、外を向いているか確かめて直す。"""
    left, bad = set(bm.faces), []
    while left:
        st, isl = [left.pop()], []
        while st:
            f = st.pop()
            isl.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g in left:
                        left.remove(g)
                        st.append(g)
        vs = {v for f in isl for v in f.verts}
        c = sum((v.co for v in vs), V((0, 0, 0))) / len(vs)
        if sum((f.calc_center_median() - c).dot(f.normal) * f.calc_area() for f in isl) < 0:
            bad += isl
    if bad:
        bmesh.ops.reverse_faces(bm, faces=bad)
    return len(bad)


def flush():
    for (name, mn), (vs, fs) in BAG.items():
        me = bpy.data.meshes.new(name)
        me.from_pydata(vs, [], fs)
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        omote(bm)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(MATS[mn])
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, me))
    BAG.clear()


def bx(f, name, m, u0, u1, d0, d1, z0, z1, ch=0, tp=0):
    """箱。d1 の側が見える面。ch はその角の面取り、tp は見える面のすぼまり（れんが・板の溝に）。"""
    q = lambda d, k: [f(u0 + k, d, z0 + k), f(u1 - k, d, z0 + k), f(u1 - k, d, z1 - k), f(u0 + k, d, z1 - k)]
    s = 1 if d1 > d0 else -1
    lo(name, m, [q(d0, 0), q(d1 - ch * s, 0), q(d1, ch)] if ch else [q(d0, 0), q(d1, tp)], (d0 >= 0 and not tp or d0 < -.05, 1))


def inset(p, k):
    """平らな形を k だけ内へ縮める。"""
    a = sum(p[i][0] * p[(i + 1) % len(p)][1] - p[(i + 1) % len(p)][0] * p[i][1] for i in range(len(p)))
    k = k if a > 0 else -k
    out = []
    for i in range(len(p)):
        a, b, c = V((*p[i - 1], 0)), V((*p[i], 0)), V((*p[(i + 1) % len(p)], 0))
        n1, n2 = V((-(b - a).y, (b - a).x, 0)).normalized(), V((-(c - b).y, (c - b).x, 0)).normalized()
        t = (n1 + n2) / max(.5, 1 + n1.dot(n2))
        out.append((b.x + t.x * k, b.y + t.y * k))
    return out


def po(f, name, m, pts, d0, d1, ch=0):
    """(u, z) の形を d0 から d1 まで厚くした板。"""
    r = [[f(u, d0, z) for u, z in pts]]
    if ch:
        r += [[f(u, d1 - ch, z) for u, z in pts], [f(u, d1, z) for u, z in inset(pts, ch)]]
    else:
        r += [[f(u, d1, z) for u, z in pts]]
    lo(name, m, r, (d0 >= .05 or d0 < -.045, 1))


def turn(pts, a, c=(0, 0)):
    a = math.radians(a)
    return [(c[0] + (x - c[0]) * cos(a) - (y - c[1]) * sin(a), c[1] + (x - c[0]) * sin(a) + (y - c[1]) * cos(a)) for x, y in pts]


def rect(u, z, w, h, a=0):
    return turn([(u - w / 2, z - h / 2), (u + w / 2, z - h / 2), (u + w / 2, z + h / 2), (u - w / 2, z + h / 2)], a, (u, z))


def ngon(u, z, r, n=12, r2=None, a0=.5):
    return [(u + r * cos(2 * pi * (i + a0) / n), z + (r2 or r) * sin(2 * pi * (i + a0) / n)) for i in range(n)]


def bar(name, m, p, q, a, b, up=(0, 0, 1)):
    """p から q への角材。a は幅、b は高さ。"""
    p, q = V(p), V(q)
    t = (q - p).normalized()
    s = t.cross(V(up)).normalized() if abs(t.dot(V(up))) < .99 else V((1, 0, 0))
    v = s.cross(t)
    lo(name, m, [[c + s * a / 2 * i + v * b / 2 * j for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for c in (p, q)])


def tb(name, m, pts, r, n=6):
    p = [V(q) for q in pts]
    rr = r if isinstance(r, (list, tuple)) else [r] * len(p)
    t = [(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized() for i in range(len(p))]
    u = t[0].orthogonal().normalized()
    rings = []
    for i, q in enumerate(p):
        u = (u - t[i] * u.dot(t[i])).normalized()
        w = t[i].cross(u)
        rings.append([q + (u * cos(2 * pi * (j + .5) / n) + w * sin(2 * pi * (j + .5) / n)) * rr[i] for j in range(n)])
    lo(name, m, rings)


def ax(name, m, c, d, prof, n=8):
    """c から向き d へ回した形。prof は (半径, d 向きの位置)。"""
    d = V(d).normalized()
    u = V((0, 0, 1)).cross(d).normalized() if abs(d.z) < .9 else V((1, 0, 0))
    w = d.cross(u)
    lo(name, m, [[V(c) + d * t + (u * cos(2 * pi * (i + .5) / n) + w * sin(2 * pi * (i + .5) / n)) * r for i in range(n)] for r, t in prof])


def clip(p, u0, u1, z0, z1):
    """形 p の、四角の中に入る所。"""
    for k, lim, s in ((0, u0, 1), (0, u1, -1), (1, z0, 1), (1, z1, -1)):
        out = []
        for a, b in zip(p, p[1:] + p[:1]):
            ia, ib = (a[k] - lim) * s >= 0, (b[k] - lim) * s >= 0
            if ia:
                out.append(a)
            if ia != ib:
                t = (lim - a[k]) / (b[k] - a[k])
                out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
        p = out
        if not p:
            return []
    q = [a for i, a in enumerate(p) if math.dist(a, p[i - 1]) > .004]
    return q if len(q) > 2 else []


# ================================================================ 壁（穴も、はがれた漆喰のくぼみも、本当に彫る）
def tool(f, u0, u1, d0, d1, z0, z1, m):
    a, b = f(u0, d0, z0), f(u1, d1, z1)
    return box((a + b) / 2, [abs(q) for q in (b - a)], m, 0, name="tool")


def ptool(f, pts, d0, d1, m):
    bm = bmesh.new()
    a, b = [[bm.verts.new(f(u, d, z)) for u, z in pts] for d in (d0, d1)]
    bm.faces.new(a)
    bm.faces.new(b)
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((a[i], a[j], b[j], b[i]))
    return obj(bm, m, "tool")


# はがれた漆喰：(面, 輪郭)。下のれんがが見える
PEEL = {"E": [[(1.05, 1.62), (1.55, 1.50), (2.35, 1.56), (2.62, 1.78), (2.45, 2.02), (2.58, 2.28), (2.05, 2.44), (1.72, 2.30), (1.30, 2.36), (1.18, 2.05)],
              [(9.72, 3.92), (10.05, 3.66), (10.62, 3.70), (10.92, 3.98), (10.80, 4.36), (10.35, 4.52), (10.12, 4.38), (9.86, 4.46)],
              [(3.42, 5.55), (3.72, 5.42), (4.10, 5.52), (4.12, 6.12), (3.86, 6.30), (3.58, 6.16), (3.62, 5.86)]],
        "W": [[(4.96, 3.62), (5.30, 3.42), (5.78, 3.50), (5.94, 3.86), (5.68, 4.16), (5.44, 4.06), (5.10, 4.22)],
              [(10.35, 1.52), (10.78, 1.42), (11.10, 1.66), (11.02, 2.10), (10.70, 2.26), (10.42, 2.02)]],
        "B": [[(5.18, 3.52), (5.70, 3.38), (6.25, 3.52), (6.38, 3.92), (6.05, 4.22), (5.62, 4.10), (5.30, 4.16)],
              [(-6.55, 1.62), (-6.15, 1.46), (-5.92, 1.72), (-5.98, 2.20), (-6.30, 2.36), (-6.50, 2.08)]]}
WIN_E = [(1.5, 2.7, 3.60, 4.65), (5.4, 6.6, 3.35, 4.20), (9.9, 11.1, 1.15, 2.35)]
WIN_W = [(1.4, 2.6, 3.85, 4.95), (6.25, 7.45, 2.80, 4.15), (8.75, 9.95, 2.80, 4.15)]
WIN_B = [(-4.6, -3.4, 3.55, 4.30), (3.4, 4.6, 3.55, 4.30)]
WIN_S = [(-5.6, -4.6, 5.68, 6.22), (4.6, 5.6, 5.68, 6.22)]
SIDE = [(.12, 0), (12.12, 0), (12.12, 5.0), (4.32, 5.0), (4.32, 6.66), (2.10, 7.67), (-.12, 6.66), (-.12, 6.5), (.12, 6.5)]


def wall(o, f, holes, peel, inn):
    for u0, u1, z0, z1 in holes:
        cut(o, tool(f, u0, u1, -.5, .3, z0, z1, P1))
    for p in peel:
        cut(o, ptool(f, p, -.035, .1, P16))
        paint(o, P2, lambda c, n, p=p: abs(n.dot(f(0, 1, 0) - f(0, 0, 0))) < .3 and any(
            abs((b[0] - a[0]) * ((c - f(0, 0, 0)).dot(f(1, 0, 0) - f(0, 0, 0)) - a[0]) * 0 + _far(c, f, a, b)) < .004 for a, b in zip(p, p[1:] + p[:1])))
    return o


def _far(c, f, a, b):
    """面のまん中 c が、線 a-b からどれだけ離れているか（線の外なら大きい数）。"""
    q = c - f(0, 0, 0)
    u, z, d = q.dot(f(1, 0, 0) - f(0, 0, 0)), q.z, q.dot(f(0, 1, 0) - f(0, 0, 0))
    if d < -.036:
        return 9
    t = ((u - a[0]) * (b[0] - a[0]) + (z - a[1]) * (b[1] - a[1])) / ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
    if not -.01 < t < 1.01:
        return 9
    return math.hypot(u - a[0] - (b[0] - a[0]) * t, z - a[1] - (b[1] - a[1]) * t)


east = wall(prism(SIDE, .24, P1, (7, 0, 0), (0, 0, 90), name="kabe_higashi"), E, WIN_E, PEEL["E"], EI)
cut(east, tool(E, 8.55, 9.45, -.07, .2, -.1, 2.05, P8), tool(EI, 8.55, 9.45, -.05, .2, -.1, 2.05, P8))      # 勝手口のくぼみ（外・中）
cut(east, ptool(E, ngon(2.1, 6.75, .35, 12), -.09, .1, P8))                                               # 妻の風抜き
paint(east, P3, lambda c, n: n.x < -.9 and c.x < 6.885)
west = wall(prism(SIDE, .24, P1, (-7, 0, 0), (0, 0, 90), name="kabe_nishi"), W, WIN_W, PEEL["W"], WI)
cut(west, ptool(W, ngon(2.1, 6.75, .35, 12), -.09, .1, P8))
paint(west, P3, lambda c, n: n.x > .9 and c.x > -6.885)
back = wall(prism([(-6.88, 0), (6.88, 0), (6.88, 5.107), (0, 6.2765), (-6.88, 5.107)], .24, P1, (0, 12, 0), name="kabe_ura"), B, WIN_B, PEEL["B"], BI)
cut(back, ptool(B, ngon(0, 5.10, .45, 12), -.5, .3, P1))
paint(back, P3, lambda c, n: n.y < -.9 and c.y < 11.885)
step = obj(bmesh.new(), P1, "x")
bpy.data.objects.remove(step)
step = loft([[(x, y, z) for y, z in ((4.08, 5.03), (4.32, 5.03), (4.32, 6.66), (4.08, 6.769))] for x in (-6.88, 6.88)], P1, name="kabe_dan")
for u0, u1, z0, z1 in WIN_S:
    cut(step, tool(S, u0, u1, -.5, .3, z0, z1, P1))
paint(step, P3, lambda c, n: n.y < -.9 and c.y < 4.09)

# はがれた所のれんが（段は 0.14、くぼみの底から少しずつ違う高さ）
for f, ps in ((E, PEEL["E"]), (W, PEEL["W"]), (B, PEEL["B"])):
    for p in ps:
        us, zs = [a[0] for a in p], [a[1] for a in p]
        r = math.floor(min(zs) / .16)
        while r * .16 < max(zs):
            u = min(us) - rnd(0, .3)
            while u < max(us):
                q = clip(inset(p, .012), u + .009, u + .36, r * .16 + .009, r * .16 + .151)
                if q:
                    po(f, "hagare", P11 if R.random() < .84 else P9, q, -.04, rnd(-.016, -.004))
                u += .369
            r += 1

# ================================================================ 腰・帯・柱型
def koshi(f, u0, u1, gap=()):
    """青緑のれんがの腰。gap の間は見切りを切る（窓台がある所）。"""
    bx(f, "koshi_ji", P5, u0, u1, -.01, .006, .15, 1.15)
    u = u0
    while u < u1 - .01:
        v = min(u1, u + rnd(.75, 1.05))
        v = u1 if u1 - v < .35 else v
        bx(f, "jifuku", P22, u, v, -.02, .06 - rnd(0, .008), 0, .17, ch=.016)
        u = v
    for r in range(7):
        z = .17 + r * .1371
        u = u0 - .17 * (r % 2) - rnd(0, .05)
        while u < u1:
            v = u + .34 + rnd(-.05, .04)
            a, b = max(u, u0), min(v, u1)
            if b - a > .05:
                k = R.random()
                if k < .03:
                    po(f, "koshi_renga", P11, [(a, z), (b, z), (b, z + .05), (a + (b - a) * .55, z + .08), (a, z + .137)], -.01, .014)
                else:
                    bx(f, "koshi_renga", P5 if k < .09 else P4, a, b, -.01, .03 - rnd(0, .010), z, z + .137, tp=.013)
            u = v
    cs = [u0] + [q for g in gap for q in g] + [u1]
    for a, b in zip(cs[::2], cs[1::2]):
        bx(f, "mikiri", P5, a, b, -.01, .05, 1.13, 1.20, ch=.014)


def ita(f, u0, u1):
    """青緑の板の腰（西と裏）。板の幅はふぞろい。"""
    bx(f, "jifuku", P22, u0, u1, -.02, .055, 0, .17, ch=.016)
    bx(f, "koshi_ji", P5, u0, u1, -.01, .006, .15, 1.15)
    u = u0
    while u < u1 - .01:
        v = min(u1, u + rnd(.42, .58))
        v = u1 if u1 - v < .2 else v
        bx(f, "koshi_ita", P5 if R.random() < .07 else P4, u, v, -.01, .026 - rnd(0, .008), .17, 1.135, tp=.012)
        u = v
    bx(f, "mikiri", P5, u0, u1, -.01, .05, 1.13, 1.20, ch=.014)


def obi(f, u0, u1):
    """胴蛇腹の続き。"""
    bx(f, "obi", P5, u0, u1, -.01, .08, 2.955, 3.18, ch=.02)
    bx(f, "obi", P6, u0, u1, -.01, .092, 2.92, 2.962, ch=.012)


def kado(f, u0, u1, top, out=0):
    """裏の角の柱型。out は、裏の面で外へ回る側（角にすき間を残さない）。"""
    for m, d, z0, z1, c, k in ((P22, .085, 0, .25, .02, .02), (P6, .055, .24, top - .22, .014, 0), (P6, .10, top - .24, top - .12, .02, .04), (P6, .075, top - .13, top, .01, .02)):
        a, b = (u0 - k if out >= 0 else -7.115 - d), (u1 + k if out < 0 else 7.115 + d if out > 0 else u1)
        bx(f, "kado", m, a, b, -.01, d, z0, z1, ch=c)


koshi(E, .12, 4.08)
koshi(E, 8.12, 8.46)
koshi(E, 9.54, 11.74, gap=((9.76, 11.24),))
bx(E, "koshi_ita", P4, 4.08, 8.12, -.01, .014, 0, 1.13)                                  # 自販機の後ろは平らに塗っただけ
bx(E, "koshi_ita", P5, 4.08, 8.12, -.01, .016, 1.135, 1.20)
koshi(W, .12, 1.32)
ita(W, 1.32, 10.86)
koshi(W, 10.86, 11.74)
koshi(B, 5.55, 6.72)
koshi(B, -6.72, -5.72)
ita(B, -4.58, 5.55)
for f in (E, W):
    kado(f, 11.74, 12.13, 4.98)
kado(B, 6.72, 7.12, 4.98, 1)
kado(B, -7.12, -6.72, 4.98, -1)
for a, b in ((.12, 3.99), (8.10, 11.74)):
    obi(E, a, b)
for a, b in ((.12, 6.10), (7.60, 8.60), (10.10, 11.74)):
    obi(W, a, b)
obi(B, -6.72, 6.72)

# 壁のむら（うすい板）：はね上がった泥の跡・軒からの雨の跡・窓台の下のたれ
def shimi(f, u0, u1, z, h, n=9):
    """z の線から h だけ広がる、ふちの波うつ形。h が負なら下へ。"""
    t = [(u0 + (u1 - u0) * i / n, z + h * (.42 + .58 * rnd(0, 1)) * min(1, 2.4 * min(i, n - i) / n + .12)) for i in range(n + 1)]
    q = []
    for a, b in zip(t, t[1:]):                                             # 段のついた、切り紙のようなふち
        q += [a, (b[0] - (b[0] - a[0]) * rnd(.15, .45), a[1] + (b[1] - a[1]) * .15)]
    po(f, "mura", P2, [(u0, z - .03 * (1 if h > 0 else -1)), (u1, z - .03 * (1 if h > 0 else -1)), t[-1]] + q[::-1], -.01, .007)


def tare(f, u, z, w, h):
    po(f, "mura", P2, [(u - w / 2, z), (u + w / 2, z), (u + w * .34, z - h * .5), (u + w * .10, z - h), (u - w * .14, z - h * .93), (u - w * .36, z - h * .45)], -.01, .008)


shimi(B, -2.50, 1.98, 1.21, .62, 13)
shimi(B, 2.40, 5.50, 1.21, .50, 9)
shimi(E, .70, 3.55, 1.21, .24, 8)
shimi(E, 4.45, 8.60, 4.98, -.46, 11)
shimi(E, 9.45, 11.70, 4.98, -.30, 7)
shimi(W, 1.40, 4.55, 1.21, .46, 9)
shimi(W, 5.10, 9.30, 1.21, .34, 11)
shimi(W, 5.0, 11.7, 4.98, -.34, 14)
for f, u, z, h in ((E, 1.45, 3.52, .30), (E, 2.72, 3.52, .40), (E, 5.44, 3.27, .52), (E, 6.50, 3.27, .34), (B, -4.62, 3.46, .24), (B, -3.42, 3.46, .27), (B, 3.44, 3.46, .27), (W, 1.36, 3.77, .52), (W, 2.60, 3.77, .36), (W, 7.42, 2.71, .60), (W, 8.80, 2.71, .42)):
    tare(f, u, z, .13, h)
# 裏の壁を3つに割る柱型と、東の段差の柱型（帯の上から。下は自販機の場所）
for a, b in ((-2.88, -2.54), (2.02, 2.36)):
    bx(B, "hashiragata", P6, a, b, -.01, .045, 1.19, 2.93, ch=.012)
    bx(B, "hashiragata", P6, a, b, -.01, .045, 3.17, rz((a + b) / 2) - .28, ch=.012)
    bx(B, "hashiragata", P6, a - .04, b + .04, -.01, .085, rz((a + b) / 2) - .30, rz((a + b) / 2) - .16, ch=.016)
bx(E, "hashiragata", P6, 4.02, 4.36, -.01, .05, 3.16, 6.30, ch=.014)
bx(E, "hashiragata", P6, 3.98, 4.40, -.01, .09, 6.22, 6.38, ch=.016)
bx(E, "hashiragata", P6, 3.98, 4.40, -.01, .10, 3.02, 3.20, ch=.02)
bx(W, "hashiragata", P6, 4.02, 4.36, -.01, .05, 3.16, 6.30, ch=.014)
bx(W, "hashiragata", P6, 3.98, 4.40, -.01, .09, 6.22, 6.38, ch=.016)


# ================================================================ 窓
def mado(f, g, u0, u1, z0, z1, wd=.09, side=True, bars=True, sill=True, name="mado"):
    """窓1つ。f は外の面、g は中の面の座標。額・窓台・障子（縦桟1と上の横桟）・ガラス・中の額。"""
    if side:
        for a, b in ((u0 - wd, u0 + .005), (u1 - .005, u1 + wd)):
            bx(f, name, P7, a, b, -.03, .07, z0 - .01, z1 + .01, ch=.014)
        bx(f, name, P7, u0 - wd - .04, u1 + wd + .04, -.03, .095, z1, z1 + wd + .01, ch=.016)
    if sill:
        bx(f, name, P6, u0 - wd - .05, u1 + wd + .05, -.10, .15, z0 - .075, z0 + .004, ch=.018)
        for u in (u0 + .06, u1 - .06):                                       # 窓台を受ける小さな持ち送り
            po(lambda a, d, z: f(u + d, a, z), name, P7, [(-.01, z0 - .07), (.10, z0 - .07), (.03, z0 - .20), (-.01, z0 - .20)], -.035, .035)
    s = .055
    for a, b, c, d in ((u0 - .01, u0 + s, z0, z1), (u1 - s, u1 + .01, z0, z1), (u0 + s, u1 - s, z0 - .01, z0 + s + .02), (u0 + s, u1 - s, z1 - s, z1 + .01)):
        bx(f, name, P7, a, b, -.16, -.095, c, d)
    if bars:
        um, zh = (u0 + u1) / 2, z0 + (z1 - z0) * .67
        bx(f, name, P7, um - .022, um + .022, -.15, -.10, z0 + s, z1 - s)
        bx(f, name, P7, u0 + s, u1 - s, -.147, -.103, zh - .018, zh + .018)
    bx(f, "garasu", GARASU, u0 + s - .012, u1 - s + .012, -.13, -.12, z0 + s, z1 - s + .012)
    w = .08
    for a, b, c, d in ((u0 - w, u0 + .005, z0 - .005, z1 + .005), (u1 - .005, u1 + w, z0 - .005, z1 + .005), (u0 - w - .02, u1 + w + .02, z1 - .003, z1 + w)):
        bx(g, name + "_naka", P7, a, b, -.03, .035, c, d, ch=.01)
    bx(g, name + "_naka", P6, u0 - w - .03, u1 + w + .03, -.08, .085, z0 - .055, z0 + .002, ch=.014)


for w in WIN_E:
    mado(E, EI, *w)
for w in WIN_W:
    mado(W, WI, *w)
for w in WIN_B:
    mado(B, BI, *w)

# 東の2階：半分閉じたよろい戸（左は閉じ、右は壁へ開いてある）
def yoroi(f, u0, u1, z0, z1, d0):
    for a, b, c, d in ((u0, u0 + .07, z0, z1), (u1 - .07, u1, z0, z1), (u0 + .07, u1 - .07, z0, z0 + .10), (u0 + .07, u1 - .07, z1 - .08, z1)):
        bx(f, "yoroido", P4, a, b, d0, d0 + .045, c, d, ch=.008)
    n = 8
    for i in range(n):
        z = z0 + .10 + (z1 - z0 - .18) * i / n
        h = (z1 - z0 - .18) / n
        lo("yoroido", P4 if i != 5 else P5, [[f(u, d, zz) for d, zz in ((d0 + .004, z + h + .01), (d0 + .016, z + h + .01), (d0 + .042, z - .005), (d0 + .030, z - .005))] for u in (u0 + .06, u1 - .06)])


yoroi(E, 1.50, 2.09, 3.61, 4.64, .045)
yoroi(E, 2.81, 3.41, 3.58, 4.61, .012)
for z in (3.78, 4.45):
    bx(E, "yoroido", P12, 1.44, 1.60, .06, .10, z - .02, z + .02)
    bx(E, "yoroido", P12, 2.74, 2.90, .04, .075, z - .02, z + .02)

# 東のまん中の窓：小さなトタンのひさし
lo("hisashi", P17, [[E(u, d, z) for d, z in ((-.02, 4.40), (-.02, 4.44), (.27, 4.345), (.27, 4.305))] for u in (5.22, 6.78)])
for i in range(7):
    u = 5.30 + .2333 * i
    lo("hisashi", P17, [[E(u + a, d, z + b) for a, b in ((-.03, -.01), (0, .022), (.03, -.01))] for d, z in ((0, 4.435), (.27, 4.345))])
for u in (5.32, 6.68):
    bar("hisashi", P8, E(u, .22, 4.33), E(u, -.01, 4.05), .04, .04)
# 東の奥の窓：鉄の格子
for i in range(6):
    u = 10.0 + .2 * i
    tb("koushi", P12, [E(u, .06, 1.22), E(u, .06, 2.40)], .012, 5)
for z in (1.30, 1.78, 2.28):
    bx(E, "koushi", P12, 9.84, 11.16, .05, .075, z - .015, z + .015)

# 裏の丸窓：十二角の枠と、斜めの桟2本
def wa(f, name, m, u, z, r0, r1, d0, d1, ch=.012, n=12):
    q = lambda r, d: [f(a, d, b) for a, b in ngon(u, z, r, n)]
    a, b, c, e, g, h = q(r1, d0), q(r1, d1 - ch), q(r1 - ch, d1), q(r0 + ch, d1), q(r0, d1 - ch), q(r0, d0)
    lo(name, m, [a, b, c, e, g, h, a], cap=False)


wa(B, "maru", P7, 0, 5.10, .435, .56, -.03, .085)
wa(B, "maru", P7, 0, 5.10, .39, .46, -.16, -.095, .008)
for a in (52, -52):
    po(B, "maru", P7, rect(0, 5.10, .84, .04, a), -.15 if a > 0 else -.146, -.10 if a > 0 else -.104)
po(B, "garasu", GARASU, ngon(0, 5.10, .41), -.13, -.12)
wa(BI, "maru_naka", P7, 0, 5.10, .44, .53, -.03, .035)

# 段差の壁の窓：小さな引き違い
for u0, u1, z0, z1 in WIN_S:
    for f, d, nm in ((S, .04, "danmado"), (SI, .03, "danmado_naka")):
        for a, b, c, e in ((u0 - .06, u0 + .005, z0, z1), (u1 - .005, u1 + .06, z0, z1), (u0 - .08, u1 + .08, z1 - .005, z1 + .06), (u0 - .09, u1 + .09, z0 - .06, z0 + .005)):
            bx(f, nm, P7, a, b, -.03, d + (.03 if c < z0 else 0), c, e, ch=.01)
    m = (u0 + u1) / 2
    for a, b, d in ((u0 - .005, m + .03, -.10), (m - .03, u1 + .005, -.15)):
        for q in ((a, a + .04, z0 - .005, z1 + .005), (b - .04, b, z0 - .005, z1 + .005), (a + .04, b - .04, z0 - .005, z0 + .045), (a + .04, b - .04, z1 - .04, z1 + .005)):
            bx(S, "danmado", P7, q[0], q[1], d - .04, d, q[2], q[3])
        bx(S, "garasu", GARASU, a + .035, b - .035, d - .025, d - .015, z0 + .04, z1 - .035)

# ================================================================ 東の付属
# 閉まった勝手口（外と中に同じ戸）
for f, k in ((E, 1), (EI, 0)):
    dd = -.07 if k else -.05
    for i in range(5):
        u = 8.55 + .18 * i
        bx(f, "katte", P7 if i != 3 else P9, u, u + .18, dd - .01, dd + .03 - .004 * (i % 2), 0 if k else .005, 2.05, tp=.007)
    for z in (.42, 1.72):
        bx(f, "katte", P8, 8.57, 9.43, dd, dd + .055, z - .06, z + .06, ch=.01)
    bar("katte", P8, f(8.66, dd + .035, .50), f(9.34, dd + .035, 1.64), .035, .10, up=f(0, 1, 0) - f(0, 0, 0))
    bx(f, "katte", P13, 8.62, 9.38, dd + .02, dd + .066, .06, .27, ch=.006)                     # 足もとの傷板
    tb("katte", P12, [f(9.32, dd + .02, 1.02), f(9.32, dd + .10, 1.02), f(9.32, dd + .10, 1.20), f(9.32, dd + .02, 1.20)], .014, 5)
    for a, b, c, e in ((8.46, 8.555, 0, 2.06), (9.445, 9.54, 0, 2.06), (8.42, 9.58, 2.05, 2.16)):
        bx(f, "katte", P8, a, b, -.03, .06 if k else .035, c, e, ch=.012)
bx(E, "katte", P22, 8.42, 9.58, -.02, .33, 0, .16, ch=.03)
lo("hisashi", P17, [[E(u, d, z) for d, z in ((-.02, 2.44), (-.02, 2.48), (.35, 2.32), (.35, 2.27))] for u in (8.30, 9.70)])
for i in range(6):
    u = 8.40 + .24 * i
    lo("hisashi", P17, [[E(u + a, d, z + b) for a, b in ((-.03, -.01), (0, .024), (.03, -.01))] for d, z in ((0, 2.475), (.35, 2.32))])
bx(E, "hisashi", P8, 8.32, 9.68, .30, .335, 2.215, 2.285)
for u in (8.40, 9.60):
    bar("hisashi", P8, E(u, .30, 2.25), E(u, -.01, 1.95), .05, .05)
    bar("hisashi", P8, E(u, .32, 2.27), E(u, -.01, 2.41), .05, .05)

# ブリキの煙突（壁を抜けて、軒を貫いて上へ）
ax("entotsu", P13, E(9.0, 0, 3.45), (1, 0, 0), [(.20, -.01), (.20, .02), (.15, .035)], 10)
tb("entotsu", P13, [E(9.0, -.02, 3.45), E(9.0, .08, 3.45), E(9.0, .16, 3.50), E(9.0, .18, 3.62), E(9.0, .18, 4.45)], .11, 8)
tb("entotsu", P13, [E(9.0, .18, 4.43), E(9.0, .18, 5.62)], .102, 8)
tb("yane_entotsu", P13, [E(9.0, .18, 5.60), E(9.0, .18, 6.06)], .11, 8)
tb("yane_entotsu", P12, [E(9.0, .18, 5.98), E(9.0, .18, 6.10)], .118, 8)
ax("yane_entotsu", P13, E(9.0, .18, 5.04), (0, 0, 1), [(.24, 0), (.13, .16)], 8)                 # 軒の雨仕舞い
for a in (0, 2.1, 4.2):
    p = E(9.0, .18, 6.09) + V((cos(a), sin(a), 0)) * .09
    bar("yane_entotsu", P12, p, p + V((0, 0, .11)), .02, .02)
ax("yane_entotsu", P13, E(9.0, .18, 6.18), (0, 0, 1), [(.21, 0), (.03, .10)], 8)
for z in (3.75, 4.42):
    ax("entotsu", P12, E(9.0, .18, z), (0, 0, 1), [(.122, -.02), (.122, .02)], 8)
    bx(E, "entotsu", P12, 8.98, 9.02, -.01, .08, z - .015, z + .015)
ax("entotsu", P13, EI(9.0, 0, 3.45), (-1, 0, 0), [(.17, -.01), (.17, .02), (.13, .035)], 10)        # 中は、ふさいだ丸ふた
ax("entotsu", P12, EI(9.0, .03, 3.45), (-1, 0, 0), [(.03, 0), (.02, .03)], 6)

# メーターと管
bx(E, "meter", P13, 3.58, 4.00, -.01, .15, 1.60, 2.16, ch=.03)
ax("meter", P6, E(3.79, .145, 1.98), (1, 0, 0), [(.115, 0), (.115, .015)], 10)
wa(E, "meter", P12, 3.79, 1.98, .10, .135, .13, .175, .01, 10)
po(E, "meter", P10, [(3.785, 1.96), (3.80, 1.96), (3.84, 2.04)], .155, .168)
bx(E, "meter", P12, 3.66, 3.92, .14, .158, 1.66, 1.78)
tb("meter", P12, [E(3.70, .07, 2.14), E(3.70, .07, 2.93)], .022, 6)
tb("meter", P12, [E(3.88, .07, 2.14), E(3.88, .07, 2.45), E(3.88, .045, 2.55), E(3.30, .045, 2.55), E(.62, .045, 2.55)], .018, 6)
tb("meter", P13, [E(3.79, .07, 1.62), E(3.79, .07, 1.30), E(3.79, .09, 1.24), E(3.79, .09, .10)], .028, 6)
for u in (3.0, 1.9, .9):
    bx(E, "meter", P12, u - .02, u + .02, -.01, .066, 2.525, 2.575)

# 換気口の笠
bx(E, "kanki", P17, 11.20, 11.62, -.01, .05, 3.42, 3.86, ch=.01)
lo("kanki", P17, [[E(u, d, z) for d, z in ((.0, 3.82), (.05, 3.84), (.24, 3.62), (.24, 3.52), (.0, 3.52))] for u in (11.24, 11.58)])
bx(E, "kanki", P12, 11.27, 11.55, .03, .21, 3.49, 3.53)

# 妻の風抜き（東西。丸い枠と羽根）
for f in (E, W):
    wa(f, "kazanuki", P6, 2.1, 6.75, .335, .44, -.03, .07, .015)
    for i in range(5):
        z = 6.50 + .125 * i
        h = math.sqrt(max(.01, .345 ** 2 - (z - 6.75) ** 2))
        lo("kazanuki", P7, [[f(u, d, zz) for d, zz in ((-.085, z + .06), (-.07, z + .07), (.0, z - .02), (-.015, z - .03))] for u in (2.1 - h, 2.1 + h)])

# 消えかけの大きな広告（リールと、流れるフィルム）
po(E, "koukoku", P2, [(.80, 4.98), (1.62, 4.92), (2.48, 4.97), (3.05, 4.90), (3.98, 4.96), (4.02, 5.36), (3.70, 5.32), (3.34, 5.48), (3.52, 5.86), (3.46, 6.20), (3.60, 6.33), (2.55, 6.30), (2.38, 6.18), (1.90, 6.18), (1.70, 6.32), (.92, 6.29), (.84, 5.92), (.96, 5.74), (.80, 5.48)], -.01, .007)
RU, RZ, RR = 1.62, 5.61, .60
fil = []
for i in range(13):                                                        # 帯の上の線と下の線
    t = i / 12
    u = RU + .10 + t * 2.24
    z = RZ - RR + .17 + .30 * t + .17 * sin(t * 6.6)
    fil.append((u, z))
up = [(u - .02, z + .17) for u, z in fil]
dn = [(u + .02, z - .17) for u, z in fil]
for i in range(12):
    if i == 11:
        q = [dn[i], (dn[i + 1][0] - .10, dn[i + 1][1] + .02), (up[i + 1][0] - .02, up[i + 1][1] - .14), (up[i + 1][0] - .14, up[i + 1][1] - .02), up[i]]
    else:
        q = [dn[i], dn[i + 1], up[i + 1], up[i]]
    po(E, "koukoku", P22, q, .0, .013)
for i in range(3, 12):
    a, b = V((*fil[i], 0)), V((*fil[i + 1], 0))
    ang = math.degrees(math.atan2(b.y - a.y, b.x - a.x))
    c = (a + b) / 2
    n = V((-(b - a).y, (b - a).x, 0)).normalized()
    for s in (-1, 1):
        q = c + n * s * .122
        po(E, "koukoku", P2, rect(q.x, q.y, .062, .036, ang), .008, .019)
    if i % 2:
        po(E, "koukoku", P9 if i not in (5, 9) else P4, rect(c.x + .09, c.y, .27, .155, ang), .008, .019)
po(E, "koukoku", P9, ngon(RU, RZ, RR, 16), .0, .016)
wa(E, "koukoku", P22, RU, RZ, RR - .07, RR + .012, .0, .021, .002, 16)
for i in range(5):
    a = 2 * pi * i / 5 + .35
    po(E, "koukoku", P2, ngon(RU + .33 * cos(a), RZ + .33 * sin(a), .145, 9), .008, .022)
po(E, "koukoku", P22, ngon(RU, RZ, .10, 8), .008, .022)
po(E, "koukoku", P1, [(1.98, 6.02), (2.12, 5.86), (2.30, 5.92), (2.26, 6.12), (2.06, 6.14)], .0, .027)           # はげて壁が出た所
po(E, "koukoku", P1, [(1.02, 5.10), (1.24, 5.04), (1.36, 5.18), (1.20, 5.30), (1.04, 5.26)], .0, .027)

# ================================================================ 西（静かな壁）
tb("nishikan", P13, [W(.98, -.02, 2.60), W(.98, .07, 2.60), W(9.05, .07, 2.60), W(9.05, .07, 2.42), W(9.05, -.02, 2.42)], .032, 6)
for u in (1.6, 3.0, 4.6, 6.0, 7.5, 8.6):
    bx(W, "nishikan", P12, u - .02, u + .02, -.01, .11, 2.555, 2.645)
tb("nishikan", P13, [W(3.28, .07, 2.60), W(3.28, .07, 1.72)], .026, 6)
bx(W, "nishimeter", P13, 3.08, 3.48, -.01, .14, 1.32, 1.80, ch=.025)
bx(W, "nishimeter", P12, 3.15, 3.41, .13, .15, 1.50, 1.70)
tb("nishimeter", P13, [W(3.28, .07, 1.34), W(3.28, .07, 1.24), W(3.28, .09, 1.18), W(3.28, .09, .02)], .026, 6)
# 立てたほうき
tb("houki", P7, [W(9.62, .22, .30), W(9.80, .010, 1.55)], .017, 6)
lo("houki", P9, [[W(9.62 + a * .10 - .02, .24 + b * .045, .0) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [W(9.61 + a * .075, .235 + b * .04, .22) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [W(9.625 + a * .025, .215 + b * .025, .36) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]])
bx(W, "houki", P10, 9.555, 9.665, .185, .27, .235, .27)

# ================================================================ 裏
# 打ち付けた古い戸
bx(B, "furudo", P5, -5.58, -4.72, -.01, .015, 0, 2.03)
for i in range(5):
    u = -5.58 + .172 * i
    bx(B, "furudo", P8 if i != 1 else P7, u, u + .172, -.01, .045 - .006 * (i % 2), .02, 2.03, tp=.009)
for a, b, c, d in ((-5.72, -5.57, 0, 2.06), (-4.73, -4.58, 0, 2.06), (-5.76, -4.54, 2.05, 2.19)):
    bx(B, "furudo", P7, a, b, -.02, .075, c, d, ch=.014)
bx(B, "furudo", P22, -5.70, -4.60, -.02, .30, 0, .12, ch=.025)
for k, (u, z, w, a, d) in enumerate(((-5.15, .72, 1.42, 24, .07), (-5.13, 1.52, 1.40, -19, .07), (-5.17, 1.12, 1.30, 3, .092))):
    po(B, "furudo", P9, rect(u, z, w, .16, a), d - .03, d + .025, ch=.008)
    for s in (-1, 1):
        for e in (-.035, .035):
            p = turn([(u + s * w * .43, z + e)], a, (u, z))[0]
            ax("furudo", P12, B(p[0], d + .02, p[1]), (0, 1, 0), [(.017, 0), (.010, .014)], 5)

lo("furudo", P17, [[B(u, d, z + t) for d, z in ((-.02, 2.50), (-.02, 2.545), (.40, 2.40), (.40, 2.355))] for u, t in ((-5.86, .03), (-4.40, -.07))])
for i in range(6):
    u = -5.74 + .244 * i
    t = .03 - .10 * (u + 5.86) / 1.46
    lo("furudo", P17, [[B(u + a, d, z + b + t) for a, b in ((-.03, -.01), (0, .026), (.03, -.01))] for d, z in ((0, 2.54), (.40, 2.40))])
bar("furudo", P8, B(-5.74, .33, 2.42), B(-5.74, -.01, 2.12), .05, .05)                         # 腕木は1本だけ残っている
bar("furudo", P8, B(-4.52, .16, 2.36), B(-4.56, -.01, 2.22), .05, .05)
for k in (-.02, .03):
    tb("furudo", P12, [B(-4.50 + k, .34, 2.34), B(-4.50 + k, .345, 2.26)], .006, 3)

# 台所の換気扇と油の筋
bx(B, "kankisen", P13, -3.62, -2.98, -.01, .06, 2.28, 2.74, ch=.012)
lo("kankisen", P13, [[B(u, d, z) for d, z in ((.0, 2.72), (.08, 2.72), (.31, 2.52), (.31, 2.40), (.0, 2.40))] for u in (-3.57, -3.03)])
for i in range(3):
    bx(B, "kankisen", P12, -3.52 + .17 * i, -3.52 + .17 * i + .13, .04, .29, 2.365, 2.41)
for u, w, z in ((-3.46, .085, 1.42), (-3.27, .12, 1.24), (-3.10, .06, 1.66)):
    po(B, "kankisen", P8, [(u - w * .55, 2.30), (u + w * .55, 2.30), (u + w * .40, 1.95), (u + w * .46, z + .16), (u + w * .10, z), (u - w * .25, z + .10), (u - w * .42, 1.9)], -.01, .010)

# 室外機2つ
for u0, u1, k in ((2.48, 3.36, 0), (3.60, 4.46, 1)):
    bx(B, "shitsugai", P6 if k else P13, u0, u1, .04, .40, .27, .91, ch=.022)
    c = u0 + .33
    ax("shitsugai", P12, B(c, .39, .59), (0, 1, 0), [(.262, 0), (.262, .022)], 12)
    for i in range(3):
        a = 120 * i + 25 * k
        po(B, "shitsugai", P13, turn([(c - .02, .59), (c + .05, .69), (c + .10, .80), (c - .03, .82), (c - .06, .70)], a, (c, .59)), .40, .418)
    ax("shitsugai", P6, B(c, .40, .59), (0, 1, 0), [(.065, 0), (.045, .035)], 8)
    wa(B, "shitsugai", P13, c, .59, .255, .285, .405, .44, .004, 12)
    for a in (0, 45, 90, 135):
        po(B, "shitsugai", P12, rect(c, .59, .53, .016, a), .425, .436)
    for z in (.42, .50, .58, .66, .74):
        bx(B, "shitsugai", P12, u1 - .17, u1 - .05, .39, .405, z, z + .035)
    for u in (u0 + .10, u1 - .10):
        bx(B, "shitsugai", P12, u - .025, u + .025, -.02, .43, .22, .275)
        bar("shitsugai", P12, B(u, .38, .23), B(u, .0, .02 + .02), .035, .035)
tb("shitsugai", P6, [B(3.34, .20, .50), B(3.45, .20, .50), B(3.48, .14, .60), B(3.48, .06, .80), B(3.48, .06, 2.05), B(3.48, -.02, 2.12)], .032, 6)
bx(B, "shitsugai", P6, 4.38, 4.52, -.01, .12, 1.0, 3.32, ch=.02)                             # 2階へ上がる管のおおい
bx(B, "shitsugai", P6, 4.36, 4.54, -.01, .135, 3.28, 3.42, ch=.025)
tb("shitsugai", P6, [B(4.42, .22, .70), B(4.52, .20, .72), B(4.49, .08, .86), B(4.46, .07, 1.05)], .028, 6)
for z in (1.5, 2.45):
    bx(B, "shitsugai", P13, 4.34, 4.56, -.01, .13, z - .02, z + .02)

# ガスのボンベ3本と、くさり
for i, u in enumerate((5.75, 6.12, 6.47)):
    h = (1.10, 1.16, 1.04)[i]
    ax("bonbe", P22, B(u, .25, 0), (0, 0, 1), [(.155, 0), (.17, .03), (.17, h - .16), (.13, h - .05), (.06, h)], 10)
    ax("bonbe", P12, B(u, .25, h - .01), (0, 0, 1), [(.04, 0), (.04, .07), (.06, .075), (.05, .11)], 6)
    ax("bonbe", P10, B(u, .25, h - .055), (0, 0, 1), [(.137, 0), (.115, .03), (.115, .10), (.10, .10)], 10)
    tb("bonbe", P11 if i < 2 else P12, [B(u, .25, h + .06), B(u, .20, h + .19), B(u + .06, .08, h + .23), B(6.12 + .10 * (i - 1), .05, 1.50)], .013, 5)
bx(B, "bonbe", P13, 5.92, 6.32, -.01, .09, 1.46, 1.62, ch=.015)
tb("bonbe", P13, [B(6.12, .04, 1.60), B(6.12, .04, 2.30), B(6.12, -.02, 2.34)], .022, 6)
tb("bonbe", P12, [B(5.50, -.02, .82), B(5.56, .22, .78), B(5.62, .39, .77), B(5.93, .43, .74), B(6.12, .435, .76), B(6.30, .43, .74), B(6.60, .39, .77), B(6.66, .22, .80), B(6.70, -.02, .83)], .012, 5)
bx(B, "bonbe", P22, 5.52, 6.70, -.02, .47, 0, .035, ch=.012)

# 物干し（腕金2本と竿）
for u in (-2.2, 1.6):
    bx(B, "monohoshi", P12, u - .06, u + .06, .07, .10, 2.94, 3.16)
    bar("monohoshi", P12, B(u, .06, 3.06), B(u, .52, 3.03), .035, .045)
    bar("monohoshi", P12, B(u, .06, 2.72), B(u, .40, 3.03), .03, .03)
    bx(B, "monohoshi", P12, u - .04, u + .04, -.01, .08, 2.66, 2.78)
    tb("monohoshi", P12, [B(u, .52, 3.03), B(u, .53, 3.10)], .018, 5)
tb("monohoshi", P13, [B(-2.48, .43, 3.075), B(-.3, .43, 3.045), B(1.86, .43, 3.075)], .022, 6)


def pin(u, z=3.06, m=P9, a=0):
    """洗濯ばさみ。"""
    for s in (-1, 1):
        po(lambda q, d, zz: B(u + d, q, zz), "pin", m, [(.43 + s * .008, z - .10), (.43 + s * .036, z - .09), (.43 + s * .032, z), (.43 + s * .045, z + .09), (.43 + s * .015, z + .06)], -.022, .022)


# 小物：しっぽ、軍手2つ、手ぬぐい
for i, (u, a) in enumerate(((1.02, 6), (1.34, -5))):
    g = [(-.055, 0), (.055, 0), (.06, -.12), (.115, -.13), (.13, -.21), (.095, -.25), (.065, -.20), (.062, -.30), (.03, -.345), (.0, -.30), (-.03, -.355), (-.065, -.31), (-.062, -.13)]
    g = [((x if i else -x) + u, z + 3.03) for x, z in g]
    po(B, "gunte", P23, turn(g, a, (u, 3.03)), .405, .455, ch=.012)
    bx(B, "gunte", P6, u - .063, u + .063, .398, .462, 2.985, 3.035)
    pin(u, m=P6)
lo("tenugui", P6, [[B(u, d, z) for u in (-1.98, -1.42)] + [B(u, d + .012, z) for u in (-1.42, -1.98)] for d, z in ((.385, 2.36), (.40, 2.62), (.402, 2.95), (.42, 3.075))])
lo("tenugui", P6, [[B(u, d, z) for u in (-1.98, -1.42)] + [B(u, d + .012, z) for u in (-1.42, -1.98)] for d, z in ((.43, 3.075), (.452, 3.0), (.47, 2.66), (.478, 2.20))])
for z in (2.28, 2.40):
    lo("tenugui", P4, [[B(u, d, zz) for u in (-1.985, -1.415)] + [B(u, d + .018, zz) for u in (-1.415, -1.985)] for d, zz in ((.471, z), (.468, z + .06))])
pin(-1.86, m=P6)
pin(-1.55)

# 干した熊の着ぐるみ（頭は無い）
KX = -.32


def sq(x, y, z, a, b, n=14, k=.75, dip=0, ph=0):
    """つぶれた丸の輪。dip は、まん中の下がり。"""
    out = []
    for i in range(n):
        t = 2 * pi * (i + ph) / n
        c, s = cos(t), sin(t)
        px = a * math.copysign(abs(c) ** k, c)
        out.append((x + px, y + b * math.copysign(abs(s) ** k, s), z - dip * max(0, 1 - (px / .30) ** 2)))
    return out


KB = [(3.10, .43, .035, 12.545, .17), (3.02, .47, .075, 12.54, .13), (2.86, .47, .125, 12.52, .03), (2.62, .455, .155, 12.50, 0), (2.36, .49, .178, 12.495, 0), (2.10, .545, .195, 12.49, 0), (1.93, .53, .19, 12.485, 0), (1.80, .44, .165, 12.485, 0), (1.74, .30, .11, 12.485, 0)]
lo("kuma", P7, [sq(KX, y, z, a, b, 18, dip=dp) for z, a, b, y, dp in KB])
po(B, "kuma", P8, ngon(KX, 2.90, .20, 12, .10), .50 - .06, .50 + .028)                        # 首の穴（暗い）
wa(lambda u, d, z: B(KX + (u - KX), d, 2.90 + (z - 2.90) * .55), "kuma", P9, KX, 2.90, .195, .265, .42, .555, .02, 12)
lo("kuma", P9, [[B(KX + .01 + r * .335 * cos(t), d + dz * sin(t), 2.20 + r * .37 * sin(t)) for t in [2 * pi * (i + .5) / 14 for i in range(14)]] for r, d, dz in ((1, .50, -.02), (.95, .553, -.03), (.66, .585, -.02), (.2, .593, 0))])
for s, sw in ((-1, .0), (1, .07)):
    tb("kuma", P7, [(KX + s * .38, 12.52, 2.93), (KX + s * .53, 12.51, 2.74), (KX + s * .60 + sw * .6, 12.52, 2.47), (KX + s * .60 + sw, 12.54, 2.22), (KX + s * .59 + sw * 1.2, 12.55, 2.10), (KX + s * .59 + sw * 1.2, 12.55, 2.02)], [.10, .125, .12, .125, .135, .08], 8)
    ax("kuma", P9, (KX + s * .59 + sw * 1.2, 12.65, 2.13), (0, 1, .1), [(.075, 0), (.06, .045)], 8)
    lx, dn = KX + s * .27, .06 if s > 0 else 0
    tb("kuma", P7, [(lx - s * .03, 12.485, 1.98), (lx, 12.49, 1.76), (lx + s * .01, 12.495, 1.56 - dn), (lx + s * .02, 12.50, 1.44 - dn), (lx + s * .025, 12.505, 1.38 - dn), (lx + s * .03, 12.51, 1.30 - dn), (lx + s * .035, 12.515, 1.24 - dn)],
       [.21, .19, .145, .168, .140, .165, .13], 9)                                         # 足首にしわがたまる
    z = 1.08 - dn
    lo("kuma", P7, [sq(lx + s * .035, 12.52, z + .20, .11, .09, 10, 1), sq(lx + s * .04, 12.53, z + .13, .155, .12, 10, 1), sq(lx + s * .05, 12.545, z, .170, .14, 10, 1), sq(lx + s * .055, 12.55, z - .12, .13, .11, 10, 1), sq(lx + s * .055, 12.55, z - .155, .07, .06, 10, 1)])
    ax("kuma", P9, (lx + s * .05, 12.665, z + .035), (0, 1, 0), [(.088, 0), (.068, .04)], 9)
    for a in (-1, 0, 1):
        ax("kuma", P9, (lx + s * .05 + a * .072, 12.645, z - .085 + abs(a) * .02), (0, 1, 0), [(.026, 0), (.018, .035)], 5)
    pin(KX + s * .34, 3.09, P6 if s > 0 else P9)
po(B, "kuma", P16, rect(KX - .34, 2.02, .20, .18, 14), .46, .553, ch=.008)                    # つぎ当て
for i in range(3):
    po(B, "kuma", P6, rect(KX - .42 + .07 * i, 2.105 + .018 * i, .012, .055, 14), .50, .561)
ax("kuma", P7, B(.66, .43, 2.80), (0, 0, 1), [(.05, -.13), (.12, -.07), (.14, .02), (.09, .11), (.03, .19), (.02, .26)], 9)     # しっぽ
pin(.66)

# 室外機の上の頭。こちらを向いて、風で乾かしている
HX, HY, HZ = 2.98, 12.40, 1.19
hd = ball((0, 0, 0), .31, P7, 2, (1.06, .90, .96), name="kuma_atama")
paint(hd, P9, lambda c, n: False)
move(hd, (HX, HY, HZ), (0, 6, 0))
lo("kuma_atama", P9, [[(HX + r * cos(t), HY + y, .905 + r * .0 + (1.0 if k else 0) * .0 + z) for t in [2 * pi * i / 12 for i in range(12)] for y in [r * .85 * sin(t)]] for k, (r, z) in enumerate(((.20, 0), (.225, .02), (.20, .05)))])


def kao(name, m, x, z, y, r, sq_, sub=1):
    o = ball((0, 0, 0), r, m, sub, sq_, name=name)
    return move(o, (HX, HY, HZ), (0, 6, 0)) if move(o, (x, y, z)) else o


kao("kuma_atama", P9, 0, -.075, .235, .135, (1.12, .62, .82), 2)
kao("kuma_atama", P12, 0, -.015, .305, .048, (1.25, .7, .85))
for s in (-1, 1):
    kao("kuma_atama", P12, s * .125, .075, .238, .040, (1, .7, 1.1))
    kao("kuma_atama", P6, s * .125 + .012, .093, .264, .012, (1, .8, 1))
    e = ax("kuma_atama", P7, V((HX + s * .235 + .03, HY - .03, HZ + .235 - s * .025)), (0, 1, 0), [(.085, -.045), (.115, -.02), (.115, .02), (.085, .045)], 10)
    ax("kuma_atama", P9, V((HX + s * .235 + .03, HY + .012, HZ + .235 - s * .025)), (0, 1, 0), [(.07, 0), (.055, .042)], 9)
tb("kuma_atama", P8, [(HX + x - .008, HY + y, HZ + z) for x, y, z in ((-.075, .285, -.10), (-.035, .312, -.125), (0, .318, -.128), (.035, .312, -.120), (.075, .285, -.088))], .009, 4)
# 耳の洗濯ばさみ
for s in (-1, 1):
    po(lambda q, d, z: V((HX + .285 + d + (z - 1.5) * .3, HY - .03 + q, z)), "kuma_atama", P23, [(s * .004, 1.44), (s * .050, 1.45), (s * .046, 1.54), (s * .060, 1.63), (s * .02, 1.60)], -.022, .022)

# しずくを受けるたらいと、水たまり
po(lambda u, d, z: V((u, z, d)), "garasu_mizu", GARASU, [(-.98, 12.28), (-.62, 12.20), (-.10, 12.22), (.30, 12.32), (.44, 12.50), (.26, 12.68), (-.28, 12.72), (-.78, 12.70), (-1.02, 12.52)], .002, .012)
q = [[(KX + r * cos(t), 12.455 + r * .82 * sin(t), z) for t in [2 * pi * i / 14 for i in range(14)]] for r, z in ((.24, .0), (.29, .20), (.31, .205), (.31, .225), (.275, .225), (.25, .13))]
lo("tarai", P13, q)
lo("tarai", P24, [[(KX + r * cos(t), 12.455 + r * .82 * sin(t), z) for t in [2 * pi * i / 14 for i in range(14)]] for r, z in ((.24, .10), (.262, .165))])

# ================================================================ 軒まわり（外の壁に付く物）
for f, us in ((E, (4.62, 5.92, 7.22, 8.52, 9.82, 11.12)), (W, (4.62, 5.92, 7.22, 8.52, 9.82, 11.12))):
    bx(f, "udegi", P8, 4.33, 12.10, -.06, -.02, 4.97, 5.10)                                  # 壁の上のすき間をふさぐ桁
    for u in us:
        po(lambda q, d, z, u=u, f=f: f(u + d, q, z), "udegi", P8, [(-.02, 4.99), (.29, 4.995), (.29, 4.93), (.20, 4.86), (-.02, 4.82)], -.045, .045)


def toi(f, u0, u1, d, z0, z1, name="yane_toi"):
    """半円どい。"""
    k = [(r * cos(a), r * sin(a)) for r, aa in ((.07, (0, -36, -72, -108, -144, -180)), (.055, (-180, -120, -60, 0))) for a in [math.radians(q) for q in aa]]
    lo(name, P13, [[f(u, d + a, z + b) for a, b in k] for u, z in ((u0, z0), (u1, z1))])
    n = max(2, round((u1 - u0) / 1.35))
    for i in range(n + 1):
        u = u0 + .06 + (u1 - u0 - .12) * i / n
        z = z0 + (z1 - z0) * (u - u0) / (u1 - u0)
        tb(name, P12, [f(u, d + .076, z + .004), f(u, d + .035, z - .072), f(u, d - .055, z - .055), f(u, d - .10, z + .03)], .012, 3)


def tate(f, pts, z1, z0=.10, brk=(), m=P13, foot=True):
    """縦どい。pts は上の曲がり（(u, d, z) の並び）。最後の (u, d) でまっすぐ下りる。"""
    u, d, _ = pts[-1]
    p = pts + [(u, d, z0 + .12)] + ([(u, d + .02, z0 + .04), (u, d + .13, z0 - .03)] if foot else [])
    tb("tatedoi", m, [f(*q) for q in p], .043, 6)
    for z in brk:
        ax("tatedoi", P12, f(u, d, z), (0, 0, 1), [(.055, -.018), (.055, .018)], 6)
        bx(f, "tatedoi", P12, u - .015, u + .015, -.01, d - .03, z - .014, z + .014)


toi(E, 4.36, 12.42, .41, 5.02, 4.97)
toi(W, 4.36, 12.42, .41, 4.97, 5.02)
tate(E, [(11.92, .41, 4.96), (11.92, .40, 4.83), (11.92, .30, 4.72), (11.92, .16, 4.58), (11.92, .15, 4.45)], 0, brk=(4.0, 2.75, 1.45, .45))
tate(W, [(4.72, .41, 4.96), (4.72, .40, 4.83), (4.72, .28, 4.72), (4.72, .125, 4.58), (4.72, .12, 4.45)], 0, brk=(3.95, 2.70, 1.40, .45))
ax("tatedoi", P13, E(11.92, .41, 4.90), (0, 0, 1), [(.05, -.05), (.075, .02), (.075, .06)], 7)
ax("tatedoi", P13, W(4.72, .41, 4.90), (0, 0, 1), [(.05, -.05), (.075, .02), (.075, .06)], 7)
# 正面の軒の水を受ける、横の壁のます と縦どい
for f, u in ((E, .45), (W, .50)):
    tb("tatedoi", P13, [f(u, -.03, 6.33), f(u, .10, 6.33), f(u, .13, 6.26)], .035, 6)
    lo("tatedoi", P13, [[f(u + a * w, .02 + (.5 + b * .5) * dd, z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for w, dd, z in ((.05, .13, 5.92), (.115, .22, 6.08), (.115, .22, 6.24), (.13, .235, 6.24), (.13, .235, 6.28))])
    tate(f, [(u, .125, 5.98)], 0, brk=(5.5, 4.35, 3.35, 2.70, 1.40, .45))

# ================================================================ 手前の棟の屋根
XF = 7.40
for f, k in ((FS, 0), (FN, 1)):
    n, SB = 9, -.03 if k else .035                                        # SB：正面の軒は y -0.45 より前へ出さない
    for i in range(n):                                                     # 裏の板（下の面が、つなぎ目の表の面）
        cs = [-7.36, -3.1 + rnd(-1.4, 1.4), 2.6 + rnd(-1.4, 1.4), 7.36]
        for a, b in zip(cs, cs[1:]):
            bx(f, "yane_ura", P9 if R.random() < .84 else P7, a, b, .035, .0, max(SB, LF * i / n), LF * (i + 1) / n, tp=.016)
    bx(f, "yane_noji", P8, -XF + .02, XF - .02, .028, .062, SB + .03, LF)
    for i in range(6):                                                     # 瓦の段
        s0, s1 = max(SB, LF * i / 6), LF * (i + 1) / 6
        lo("yane_kawara", P15, [[f(x, d, s) for s, d in ((s0, .05), (s1 + .02, .05), (s1 + .02, .066), (s0, .094))] for x in (-XF, XF)])
    for x0, x1, i0, i1, mm in (((-3.86, -2.40, 0, 4, P16), (2.10, 2.98, 2, 4, P17)) if not k else ((.42, 2.10, 0, 4, P16),)):
        for i in range(i0, i1):
            s0, s1 = SB - .004 if i == 0 else LF * i / 6 - .006, LF * (i + 1) / 6 - .004
            lo("yane_tsugi", mm, [[f(x, d, s) for s, d in ((s0, .05), (s1, .05), (s1, .073), (s0, .101))] for x in (x0, x1)])
    m = 36
    for i in range(m):                                                     # 丸瓦の筋
        x = -XF + .07 + (2 * XF - .14) * i / (m - 1)
        dz = rnd(-.008, .008)
        for j, (a, b) in enumerate(((SB + .01, .96), (.93, 1.90), (1.87, LF))):
            mm = P15
            if not k and (-3.85 < x < -2.45 and j < 2 or 2.15 < x < 2.95 and j == 1) or k and .45 < x < 2.05 and j != 2:
                mm = P16 if not (not k and x > 0) else P17
            if k and -3.95 < x < -2.45 and j < 2:                          # 直しかけの所は瓦が無い
                continue
            sh = .04 if i % 11 == 4 and j == 1 else 0
            r, dd = .068 + rnd(-.004, .004), .055 + dz + .008 * (2 - j)
            sec = [(-r, .0), (-r * .78, r * .70), (0, r), (r * .78, r * .70), (r, .0)]
            lo("yane_kawara", mm, [[f(x + p, dd + q, s) for p, q in sec] for s in (a - sh, b - sh)], (1, 0), (4,))
        if not k:
            ax("yane_nokisaki", P15 if not -3.85 < x < -2.45 else P16, f(x, .075, .060), f(0, 0, 1) - f(0, 0, 0), [(.080, -.008), (.082, .06)], 7)
    # 垂木
    for i in range(11):
        x = -6.6 + 1.32 * i
        bar("yane_taruki", P8, f(x, -.05, .50 if not k else .06), f(x, -.05, LF - .03), .10, .10, up=f(0, 1, 0) - f(0, 0, 0))
    # 破風の板（東西の端）
    for s in (-1, 1):
        lo("yane_hafu", P6, [[f(s * x, d, q) for d, q in ((-.11, SB), (.115, SB + .02), (.115, LF + .02), (-.11, LF + .02 + (-.05)))] for x in (7.36, 7.425)])
        lo("yane_hafu", P7, [[f(s * x, d, q) for d, q in ((.10, SB), (.135, SB), (.135, LF), (.10, LF))] for x in (7.33, 7.445)])
# 棟木と母屋（妻から頭が出る）
for y, z, h in ((2.10, 7.465, .17), (.92, 6.915, .15), (3.28, 6.915, .15)):
    bx(lambda u, d, q: G(q, u, d), "yane_munagi", P8, y - .07, y + .07, z - h / 2, z + h / 2, -7.33, 7.33)
# 棟の瓦
lo("yane_mune", P12, [[G(x, 2.1 + a, z) for a, z in ((-.19, 7.70), (.19, 7.70), (.15, 7.80), (-.15, 7.80))] for x in (-XF - .02, XF + .02)])
for i in range(12):
    x0 = -XF - .03 + (2 * XF + .06) * i / 12
    lo("yane_mune", P12, [[G(x, 2.1 + r * cos(a), 7.79 + r * .95 * sin(a)) for a in [pi * q / 5 for q in range(6)]] for x, r in ((x0, .098), (x0 + 1.236, .088))])
for s in (-1, 1):
    ax("yane_mune", P12, G(s * 7.40, 2.1, 7.745), (s, 0, 0), [(.155, -.03), (.155, .03), (.12, .05)], 10)
    ax("yane_mune", P15, G(s * 7.44, 2.1, 7.745), (s, 0, 0), [(.07, 0), (.045, .035)], 8)
    for t in (-1, 1):
        ax("yane_mune", P12, G(s * 7.40, 2.1 + t * .19, 7.65), (s, 0, 0), [(.075, -.025), (.075, .025), (.05, .04)], 8)
# 正面と裏の、壁と屋根のすき間（面戸）
lo("yane_mendo", P1, [[G(x, y, z) for y, z in ((-.115, 6.50), (.115, 6.50), (.115, 6.76), (-.115, 6.66))] for x in (-6.89, 6.89)])
# ずれた瓦2枚
for x, s, a in ((-3.15, 1.75, 14), (2.72, 1.35, -20)):
    po(lambda u, d, z: FS(x + (u * cos(math.radians(a)) - z * sin(math.radians(a))), d, s + u * sin(math.radians(a)) + z * cos(math.radians(a))), "yane_zure", P16, [(-.17, -.22), (.17, -.22), (.17, .22), (-.17, .22)], .10, .15, ch=.012)
# のったままのボール（南の軒の筋に引っかかる）
bl = ball((3.9, -.13, 6.86), .125, P10, 2, name="yane_ball")
paint(bl, P6, lambda c, n: abs(n.x) < .30)
# 直しかけ（北の面）：下地の板、瓦の束、金づち、寝かせたはしご
for i in range(4):
    bx(FN, "yane_naoshi", P9, -3.90 + rnd(-.05, .05), -2.50 + rnd(-.05, .05), .06, .112, .06 + .46 * i, .06 + .46 * i + .40, tp=.006)
for j in range(3):
    for i in range(3 - (j == 1)):
        bx(FN, "yane_naoshi", P15, -2.30 + .40 * j + rnd(-.03, .03), -1.96 + .40 * j + rnd(-.03, .03), .075 + .054 * i, .130 + .054 * i, 1.10, 1.48, ch=.012)
bar("yane_naoshi", P7, FN(-3.4, .125, .60), FN(-3.12, .125, .80), .03, .03)
bar("yane_naoshi", P12, FN(-3.17, .13, .86), FN(-3.06, .13, .71), .05, .05)
for x in (-4.42, -4.08):
    bar("yane_naoshi", P7, FN(x, .15, .12), FN(x, .15, 2.62), .05, .06)
for i in range(7):
    bar("yane_naoshi", P7, FN(-4.42, .15, .30 + .36 * i), FN(-4.08, .15, .30 + .36 * i), .035, .035)
# 北の軒どいと、奥の屋根へ落とす管
toi(lambda u, d, z: G(u, 4.65 + d, z), -7.36, 7.36, .07, 6.50, 6.47)
tb("yane_toi", P13, [G(7.20, 4.72, 6.44), G(7.20, 4.72, 6.30), G(7.20, 4.62, 6.16), G(7.20, 4.62, 5.30), G(7.20, 4.70, 5.20)], .038, 6)
bx(S, "yane_toi", P12, 7.10, 7.24, -.02, .34, 5.70, 5.73)

# れんがの煙突（高い口と低い口）と、鳥の巣
CX, CY = -4.8, 3.1
def renga(x, y, w, d, z0, z1, h=.125):
    n = round((z1 - z0) / h)
    r = []
    for i in range(n):
        a, b = z0 + (z1 - z0) * i / n, z0 + (z1 - z0) * (i + 1) / n
        k = rnd(-.006, .006)
        for z, e in ((a, -.012), (a + .018, k), (b - .018, k), (b, -.012)):
            r.append([(x + s * (w / 2 + e), y + t * (d / 2 + e), z) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    o = loft(r[:1] + [q for q in r[1:]], P11, name="yane_entotsu")
    paint(o, P16, lambda c, nn: abs(nn.z) < .3 and R.random() < .16)
    return o


renga(CX, CY, .46, .46, 7.0, 8.12)
renga(CX - .45, CY, .46, .46, 7.0, 7.62)
box((CX, CY, 8.17), (.60, .60, .11), P22, .02, name="yane_entotsu")
box((CX - .45, CY, 7.655), (.54, .56, .08), P22, .015, name="yane_entotsu")
for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
    bx(G, "yane_entotsu", P12, CX + s * .17 - .012, CX + s * .17 + .012, CY + t * .17 - .012, CY + t * .17 + .012, 8.20, 8.40)
lo("yane_entotsu", P13, [[(CX + s * a, CY + t * a, z) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a, z in ((.31, 8.375), (.31, 8.395), (.05, 8.50))])
ax("yane_su", P8, G(CX - .47, CY, 7.68), (0, 0, 1), [(.14, 0), (.22, .10), (.17, .115), (.12, .05)], 9)
for i in range(12):
    a = 2 * pi * i / 12 + rnd(-.1, .1)
    p = G(CX - .47 + .175 * cos(a), CY + .175 * sin(a), 7.70 + rnd(.02, .08))
    b = a + rnd(1.3, 1.9)
    q = V((cos(b), sin(b), rnd(-.1, .35))) * rnd(.12, .17)
    bar("yane_su", P8 if i % 3 else P9, p - q, p + q, .016, .016)
for a in (0, 2.1, 4.2):
    ax("yane_su", P6, G(CX - .47 + .055 * cos(a), CY + .055 * sin(a), 7.73), (0, 0, 1), [(.025, 0), (.045, .035), (.032, .075), (.01, .095)], 6)

# テレビのアンテナ（4度かたむいている）
AX = lambda t, h: V((5.0 + t + h * .07, 2.1 + h * .0, 7.72 + h))
tb("yane_antena", P13, [AX(0, -.02), AX(0, .86)], .018, 6)
bar("yane_antena", P13, AX(0, .78) + V((0, -.42, 0)), AX(0, .78) + V((0, .42, 0)), .022, .022)
for i in range(6):
    w = .45 - .05 * i
    y = V((0, -.40 + .16 * i, 0))
    bar("yane_antena", P13, AX(-w, .78) + y, AX(w, .78) + y, .013, .013)
for x, f in ((5.95, FS), (4.05, FN)):
    tb("yane_antena", P12, [AX(0, .55), f(x, .06, 1.55)], .006, 3)

# ================================================================ 奥の大屋根（トタン）と越し屋根
S1 = 6.27 / cos(PH)                                                       # 越し屋根の穴のふち（x 1.18）
for f in (RE, RW):
    n = 15
    for i in range(n):                                                     # 裏の板（奥の向きに張る）
        cs = [4.33, 8.1 + rnd(-1.9, 1.9), 12.42] if i % 3 else [4.33, 6.6 + rnd(-1, 1), 9.9 + rnd(-1, 1), 12.42]
        if f is RW and i == 4:                                             # 1枚ぬけていて、雨水をためた青いシートがたれている
            cs = [4.33, 6.25, 7.55, 9.8, 12.42]
        for a, b in zip(cs, cs[1:]):
            if a != 6.25:
                bx(f, "yane_ura2", P9 if R.random() < .82 else P7, a, b, .035, .0, S1 * i / n, S1 * (i + 1) / n, tp=.018)
            else:
                c, q = S1 * (i + .5) / n, S1 / n / 2
                lo("yane_sheet", P24, [[f((a + b) / 2 + .02 + (.56 * k) * cos(t), d, c + (q * .93 * k ** .6) * sin(t)) for t in [2 * pi * (h + .5) / 10 for h in range(10)]] for d, k in ((.022, 1), (-.05, 1.0), (-.17, .90), (-.27, .66), (-.31, .30))], (0, 1))
                po(f, "yane_ura2", P9, [(a - .01, c - q + .02), (a + .13, c - q + .03), (a + .05, c), (a + .19, c + q * .4), (a - .01, c + q - .02)], .03, .0)
                po(f, "yane_ura2", P9, [(b + .01, c - q + .02), (b - .06, c - q + .04), (b - .16, c + .02), (b - .04, c + q * .5), (b + .01, c + q - .02)], .03, .0)
    for a, b in ((4.33, 5.15), (11.45, 12.42)):
        for i in range(3):
            bx(f, "yane_ura2", P9, a, b, .035, .0, S1 + (LR - S1) * i / 3, S1 + (LR - S1) * (i + 1) / 3, tp=.012)
        bx(f, "yane_totan", P17, 4.30 if a < 6 else a, b if a < 6 else 12.45, .028, .0986, S1, LR)
    bx(f, "yane_totan", P17, 4.30, 12.45, .028, .0986, -.012, S1)
    bx(f, "yane_noji", P8, 4.34, 12.41, .033, .018, .01, S1 - .01)                       # 板のすき間から見える、暗い下地
    for i in range(14):                                                    # 継ぎ目の山
        u = 4.45 + .605 * i
        top = LR if u < 4.95 or u > 11.65 else 6.10 / cos(PH)
        lo("yane_totan", P17, [[f(u + a, d, s) for a, d in ((-.035, .09), (0, .133), (.035, .09))] for s in (-.015, top)])
    bx(f, "yane_totan", P17, 4.33, 12.44, .09, .107, 2.0, 2.06)
    bx(f, "yane_totan", P17, 4.33, 12.44, .09, .107, 4.1, 4.16)
    # 裏の端の破風
    lo("yane_hafu2", P6, [[f(u, d, s) for d, s in ((-.13, -.02), (.112, -.02), (.112, LR + .02), (-.13, LR - .02))] for u in (12.42, 12.475)])
for x in (-6.55, -5.0, -3.0, 3.0, 5.0, 6.55):                               # 母屋（裏へ頭が出る）
    z = rz(x) + .005
    lo("yane_moya", P8, [[G(x + a, y, z + b + abs(a) * 0 - (.17 * a * (1 if x > 0 else -1))) for a, b in ((-.05, -.085), (.05, -.085), (.05, .0), (-.05, .0))] for y in (4.33, 12.40)])
for s in (-1, 1):                                                          # 穴のふちの枠
    bx(lambda u, d, z: G(s * d, u, z), "yane_moya", P8, 5.10, 11.50, 1.30, 1.175, rz(1.24) - .10, 6.10)
for y0, y1 in ((5.05, 5.155), (11.445, 11.55)):
    bx(G, "yane_moya", P8, -1.18, 1.18, y0, y1, rz(1.18) - .09, 6.28 + .02)
bx(G, "yane_moya", P8, -.06, .06, 11.45, 12.42, rz(0) - .12, rz(0) - .0)
bx(G, "yane_moya", P8, -.06, .06, 4.33, 5.15, rz(0) - .12, rz(0) - .0)
# トタンの当て板
for f, u, s, w, h, a, m in ((RE, 6.1, 1.5, .95, .75, 6, P13), (RE, 10.3, 3.4, .70, 1.0, -7, P16), (RW, 10.2, 3.2, 1.05, .70, -5, P13), (RW, 11.4, 1.2, .60, .85, 8, P16)):
    po(f, "yane_ate", m, rect(u, s, w, h, a), .09, .14, ch=.006)
    for p in rect(u, s, w - .10, h - .10, a):
        ax("yane_ate", P12, f(p[0], .135, p[1]), f(0, 1, 0) - f(0, 0, 0), [(.018, 0), (.010, .012)], 5)
# 青いシート（西の面）と重し
bm = bmesh.new()
NU, NS = 7, 6
gd = [[[None] * (NS + 1) for _ in range(NU + 1)] for _ in range(2)]
for i in range(NU + 1):
    for j in range(NS + 1):
        u, s = 5.75 + 2.6 * i / NU, 1.90 + 2.05 * j / NS
        e = i in (0, NU) or j in (0, NS)
        u2, s2 = u + (rnd(-.06, .06) if e else 0), s + (rnd(-.06, .06) if e else 0)
        h = .150 + (.0 if e else .035 * (i % 3 == 1) + rnd(0, .015))
        gd[0][i][j] = bm.verts.new(RW(u2, h, s2))
        gd[1][i][j] = bm.verts.new(RW(u2, .10, s2))
for i in range(NU):
    for j in range(NS):
        for k in (0, 1):
            bm.faces.new((gd[k][i][j], gd[k][i + 1][j], gd[k][i + 1][j + 1], gd[k][i][j + 1]))
for a, b in [((i, j), (i + 1, j)) for i in range(NU) for j in (0, NS)] + [((i, j), (i, j + 1)) for j in range(NS) for i in (0, NU)]:
    bm.faces.new((gd[0][a[0]][a[1]], gd[0][b[0]][b[1]], gd[1][b[0]][b[1]], gd[1][a[0]][a[1]]))
obj(bm, P24, "yane_sheet")
nw = RW(0, 1, 0) - RW(0, 0, 0)
for u, s in ((6.30, 2.45), (7.70, 3.35)):                                   # 古タイヤ
    q = lambda r, h: [RW(u + r * cos(t), h, s + r * sin(t)) for t in [2 * pi * i / 12 for i in range(12)]]
    a = q(.30, .15)
    lo("yane_omoshi", P12, [a, q(.33, .20), q(.33, .28), q(.28, .33), q(.18, .33), q(.16, .26), q(.18, .15), a], cap=False)
for u, s, a in ((5.87, 3.72, 20), (8.17, 2.05, -15), (8.20, 3.75, 40), (5.90, 2.05, -30)):
    po(RW, "yane_omoshi", P11, rect(u, s, .24, .12, a), .13, .22, ch=.008)

# 越し屋根
for s in (-1, 1):
    f = lambda u, d, z, s=s: G(s * (1.36 + d), u, z)
    bx(f, "yane_koshi", P1, 5.0, 11.6, -.12, .0, 6.03, 6.20)
    bx(f, "yane_koshi", P7, 5.0, 11.6, -.13, .035, 6.18, 6.225, ch=.006)
    bx(f, "yane_koshi", P7, 5.0, 11.6, -.125, .012, 6.775, 6.90)
    for u in (5.0, 5.35, 6.825, 8.30, 9.775, 11.25, 11.6):
        bx(f, "yane_koshi", P7, max(5.0, u - .045), min(11.6, u + .045), -.125, .015, 6.20, 6.80)
    for a, b in ((5.04, 5.31), (11.29, 11.56)):
        bx(f, "yane_koshi", P1, a, b, -.115, -.005, 6.20, 6.80)
    bx(f, "garasu", GARASU, 5.37, 11.23, -.065, -.055, 6.215, 6.785)
for y in (5.0, 11.6):
    f = lambda u, d, z, y=y: G(u, y + (d if y > 6 else -d), z)
    po(f, "yane_koshi", P1, [(-1.36, 6.03), (1.36, 6.03), (1.36, 6.90), (0, 7.24), (-1.36, 6.90)], -.115, .005)
    for a in (-1, 1):
        bar("yane_koshi", P7, f(0, .02, 7.13), f(a * 1.5, .02, 6.76), .05, .10, up=(0, 1, 0))
    bx(f, "yane_koshi", P8, -.32, .32, -.01, .02, 6.34, 6.80)
    for i in range(4):
        z = 6.38 + .105 * i
        lo("yane_koshi", P7, [[f(u, d, zz) for d, zz in ((.008, z + .09), (.02, z + .10), (.05, z + .02), (.038, z + .01))] for u in (-.33, .33)])
ML = 1.62 / cos(MH)
for f in (ME, MW):
    # 手前の半分（TG）は、日の光を床へ落とすガラスの屋根。残りはトタン
    TG = (5.20, 9.10)
    for u0, u1 in ((4.80, TG[0]), (TG[1], 11.80)):
        for i in range(4):
            bx(f, "yane_koshi", P9, max(u0, 4.84), min(u1, 11.76), .03, .0, ML * i / 4, ML * (i + 1) / 4, tp=.010)
        bx(f, "yane_koshi", P15, u0, u1, .024, .068, -.02, ML)
    bx(f, "garasu", GARASU, TG[0], TG[1], .036, .046, -.02, ML)
    for k in range(6):
        u = TG[0] + (TG[1] - TG[0]) * k / 5
        bx(f, "yane_koshi", P7, u - .035, u + .035, .0, .085, -.02, ML, ch=.008)
    for v in (.0, ML * .5, ML - .06):
        bx(f, "yane_koshi", P7, TG[0], TG[1], .0, .07, v, v + .06)
    for i in range(16):
        u = 4.90 + .4533 * i
        if TG[0] - .05 < u < TG[1] + .05:
            continue
        lo("yane_koshi", P15, [[f(u + a, d, s) for a, d in ((-.04, .06), (0, .105), (.04, .06))] for s in (-.03, ML - .02)])
lo("yane_koshi", P12, [[G(a, y, z) for a, z in ((-.13, 7.245), (.13, 7.245), (.05, 7.30), (-.05, 7.30))] for y in (4.78, 11.82)])

# ================================================================ 中
def koshi_naka(g, u0, u1):
    bx(g, "koshi_naka", P5, u0, u1, -.01, .018, 0, 1.12)
    u = u0
    while u < u1 - .01:
        v = u + .40 if u1 - u > .60 else u1
        bx(g, "koshi_naka", P4 if R.random() > .06 else P5, u, v, .0, .029, .11, 1.085, tp=.008)
        u = v
    bx(g, "koshi_naka", P5, u0, u1, -.01, .036, .0, .12, ch=.008)
    bx(g, "koshi_naka", P7, u0, u1, -.01, .05, 1.075, 1.13, ch=.012)


koshi_naka(EI, .12, 8.45)
koshi_naka(EI, 9.55, 11.88)
koshi_naka(WI, .12, 11.88)
koshi_naka(BI, -6.88, 6.88)
for x in (-1, 1):                                                          # 隅の柱。y 4.2 は、ポスターを貼る高さより上だけ
    for y, z in ((.19, 0), (11.81, 0), (4.20, 2.62 if x < 0 else 4.30)):
        bx(G, "sumibashira", P7, x * 6.88 - (.12 if x > 0 else .01), x * 6.88 + (.01 if x > 0 else .12), y - .07, y + .07, z, 4.98 if y > 1 else 6.60)
        if z:
            po(lambda d, u, q, x=x, y=y: G(x * (6.88 - d), y + u, q), "sumibashira", P8, [(-.01, z + .02), (.13, z + .02), (.13, z - .06), (.05, z - .20), (-.01, z - .20)], -.06, .06)
# 敷桁と、それを受ける持ち送り・付け柱
bx(WI, "shikigeta", P8, 4.27, 11.88, -.01, .14, 4.30, 4.45, ch=.015)
bx(EI, "shikigeta", P8, 5.60, 11.88, -.01, .14, 4.30, 4.45, ch=.015)
for y in (5.6, 8.1, 10.6):
    bx(WI, "tsukebashira", P7, y - .07, y + .07, -.01, .055, 2.62, 4.31, ch=.012)
    po(lambda q, d, z, y=y: WI(y + d, q, z), "tsukebashira", P8, [(-.01, 4.31), (.13, 4.31), (.13, 4.24), (.05, 4.02), (-.01, 4.02)], -.055, .055)
for y in (8.1, 10.6):
    bx(EI, "tsukebashira", P7, y - .07, y + .07, -.01, .055, 2.72, 4.31, ch=.012)
    po(lambda q, d, z, y=y: EI(y + d, q, z), "tsukebashira", P8, [(-.01, 4.31), (.13, 4.31), (.13, 4.24), (.05, 4.02), (-.01, 4.02)], -.055, .055)
bx(WI, "nageshi", P7, 4.27, 11.88, -.01, .04, 2.54, 2.63, ch=.012)
bx(EI, "nageshi", P7, 9.62, 11.88, -.01, .04, 2.64, 2.73, ch=.012)
bx(BI, "nageshi", P7, -6.76, 6.76, -.01, .04, 3.405, 3.49, ch=.012)
bx(BI, "nageshi", P7, -6.88, 6.88, -.01, .05, 4.55 - .10, 4.55, ch=.012)
for x in (-2.35, 2.35):
    bx(BI, "tsukebashira", P7, x - .07, x + .07, -.01, .055, 3.48, 5.92, ch=.012)
for x in (-1.0, 1.0):
    bx(BI, "tsukebashira", P7, x - .05, x + .05, -.01, .045, 4.54, 6.06, ch=.01)
# 2階の床を受ける桟と、2階の巾木
for g in (EI, WI):
    bx(g, "neda_uke", P8, .13, 4.14, -.01, .07, 2.82, 2.944, ch=.01)
    bx(g, "habaki", P7, .13, 4.08, -.01, .014, 3.16, 3.33)
    bx(g, "mawaribuchi", P7, .13, 4.08, -.01, .05, 5.60, 5.70, ch=.012)
bx(SI, "mawaribuchi", P7, -6.84, 6.84, -.01, .045, 5.36, 5.44, ch=.012)
# 西の窓1つは、内から段ボールでふさぎかけ
po(WI, "danboru", P9, [(8.66, 2.86), (9.38, 2.84), (9.40, 3.70), (8.68, 3.74)], .035, .050)
po(WI, "danboru", P9, [(9.30, 2.87), (10.04, 2.88), (10.02, 3.42), (9.32, 3.36)], .052, .066)
for u, z, a in ((8.72, 3.72, 40), (9.36, 3.68, -35), (9.99, 3.40, -50), (8.70, 2.88, -40), (9.98, 2.92, 48)):
    po(WI, "danboru", P6, rect(u, z, .22, .055, a), .028, .074 if u > 9.2 and z < 3.6 else .057)
# 東の階段の上の額（段の上がりに沿う。絵は色の面）
def gaku(u, z, w, h, a, pic):
    po(EI, "gaku", P7, rect(u, z, w, h, a), -.01, .045, ch=.012)
    po(EI, "gaku", P6, rect(u, z, w - .09, h - .09, a), .03, .050)
    for m, p, d in pic:
        po(EI, "gaku", m, turn([(u - x * (w - .14) / 2, z + y * (h - .14) / 2) for x, y in p], a, (u, z)), .04, .052 + .005 * d)


FULL = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
gaku(7.98, 1.94, .46, .58, 2, [(P24, FULL, 1), (P23, ngon(.45, .55, .34, 8), 2), (P5, [(-1, -1), (1, -1), (1, -.45), (.3, -.05), (-.2, -.5), (-1, -.2)], 2)])
gaku(7.36, 2.36, .56, .42, -3, [(P23, FULL, 1), (P16, [(-.7, -1), (-.55, .1), (-.2, .75), (.2, .75), (.55, .1), (.7, -1)], 2), (P12, ngon(0, .15, .24, 8), 3)])
gaku(6.74, 2.80, .44, .54, 3, [(P5, FULL, 1), (P6, ngon(-.35, .5, .30, 8), 2), (P9, [(-1, -1), (1, -1), (1, -.55), (-1, -.4)], 2), (P16, [(-.15, -.5), (.45, -.55), (.4, .25), (.15, .5), (-.1, .25)], 3)])
gaku(4.93, 3.92, .58, .44, -2, [(P16, FULL, 1), (P23, ngon(0, -.25, .62, 10, .62), 2), (P5, [(-1, -1), (1, -1), (1, -.35), (-1, -.35)], 3)])
gaku(4.88, 3.42, .34, .34, 5, [(P24, FULL, 1), (P6, [(-.75, -.5), (.75, -.5), (0, .8)], 2)])

flush()


def matomeru(name):
    """重なったかたまりを1つの皮につなぎ、中にかくれた面を消す。
    半分かくれた小さな面が残ると、焼いた影でその面がまるごと黒くなるため（熊の顔とおなか）。"""
    bpy.ops.object.select_all(action="DESELECT")
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.split(".")[0] == name]
    for o in obs:
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="LOOSE")
    bpy.ops.object.mode_set(mode="OBJECT")
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.split(".")[0] == name]
    big = lambda o: -(o.dimensions.x * o.dimensions.y * o.dimensions.z)
    obs.sort(key=big)
    n = sum(len(q.vertices) - 2 for o in obs for q in o.data.polygons)
    h = cut(obs[0], *obs[1:], op="UNION")
    print("まとめ", name, "かたまり", len(obs), "三角形", n, "→", sum(len(q.vertices) - 2 for q in h.data.polygons), "色", [m.name for m in h.data.materials])


matomeru("kuma")
matomeru("kuma_atama")
save(HERE, "sha_hako", wake=("yane", "garasu"))
