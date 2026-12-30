"""昭和の商店街（正面だけの街）2回目。 python dougu/bl.py x_bl_shoten/build_bl_shoten.py
-Y が正面。通りぬけ（x ±0.78、y -1.3〜1.45、z〜2.3）には何も出さない。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
import random
random.seed(4)
R = random.Random(11)
start()
CREAM, CREAM_D = mat("cream", "#E6D8B4"), mat("cream_d", "#D2BE93")
TEAL, TEAL_D = mat("teal", "#2F8079"), mat("teal_d", "#235E59")
RED, RED_D = mat("red", "#C24A3E"), mat("red_d", "#9A382F")
BROWN, BROWN_D, TIMB = mat("brown", "#80543A"), mat("brown_d", "#5E3D2C"), mat("timber", "#B07C46")
PLY, PLY2 = mat("ply", "#D6AE74"), mat("ply2", "#BF9560")
BLUE, BLUE_L = mat("kawara", "#566F8C"), mat("kawara_l", "#7089A3")
NAVY, WHITE, YEL = mat("navy", "#2C3244"), mat("white", "#EEECE2"), mat("yellow", "#E6B33E")
GREEN, ORG, METAL = mat("green", "#5B9549"), mat("orange", "#E2853A"), mat("metal", "#8D98A3", .45)
GLOW = mat("glow", "#FFE3A0", emit=.9)
ATARI, KAZU, _seen = [], [], set()


def kugiri(name):
    """ここまでに増えた三角形を数える。"""
    n = 0
    for o in bpy.context.scene.objects:
        if o.type == "MESH" and o.name not in _seen:
            _seen.add(o.name)
            n += sum(len(p.vertices) - 2 for p in o.data.polygons)
    KAZU.append((name, n))


# ------------------------------------------------------------ 道具
def hit(c, s, rot=None):
    ATARI.append((c, s, rot))


def bx(x0, x1, y0, y1, z0, z1, m, b=0.0, name="box"):
    return box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), m, b, name=name)


def beam(p, q, w, h, m, b=0.0, name="beam"):
    """p から q へ渡す角材。w は水平の幅、h はもう一方の厚み。"""
    p, q = V(p), V(q)
    d = (q - p).normalized()
    u = V((0, 0, 1)).cross(d) if abs(d.z) < .999 else V((1, 0, 0))
    u.normalize()
    o = box((0, 0, 0), (w, h, (q - p).length), m, b, name=name)
    o.data.transform(Matrix.Translation((p + q) / 2) @ Matrix((u, d.cross(u), d)).transposed().to_4x4())
    return o


def ring(c, r, t, m, n=10, k=5, axis="y"):
    a = [2 * math.pi * i / n for i in range(n + 1)]
    f = (lambda u, v: (c[0] + u, c[1], c[2] + v)) if axis == "y" else (lambda u, v: (c[0], c[1] + u, c[2] + v)) if axis == "x" else (lambda u, v: (c[0] + u, c[1] + v, c[2]))
    return tube([f(r * math.cos(q), r * math.sin(q)) for q in a], t, m, k)


def disc(c, r, th, m, n=10, name="disc"):
    """正面を向いた円板。c は裏の面のまん中。"""
    return lathe([(r, 0), (r, th)], m, n, c, (90, 0, 0), name=name)


def slab(poly, x0, x1, m, name="slab"):
    """(y, z) の形を x0〜x1 に伸ばす。"""
    return loft([[(x, y, z) for y, z in poly] for x in (x0, x1)], m, name=name)


def siding(x0, x1, z0, z1, h, ops, y=-.03):
    """下見板。段ごとに目地の場所・高さ・出が少しずつちがい、色の違う板が混ざる。"""
    n = round((z1 - z0) / h)
    h = (z1 - z0) / n
    for i in range(n):
        z = z0 + i * h
        k = x0 + (x1 - x0) * R.uniform(.3, .7)
        seg = [(x0, k - .004), (k + .004, x1)]
        for a, b, c, d in ops:
            if z < d - .03 and z + h > c + .03:
                seg = [s for l, r in seg for s in ((l, min(r, a)), (max(l, b), r)) if s[1] - s[0] > .03]
        for l, r in seg:
            q = R.random()
            box(((l + r) / 2, y + R.uniform(-.006, .006), z + h / 2 + R.uniform(-.006, .006)), (r - l, .035, h + .035), TIMB if q < .2 else BROWN_D if q < .38 else BROWN, 0, (-5, 0, 0), name="shitami")


def frame(x0, x1, z0, z1, m, t=.09, y0=-.10, y1=.01, sill=True):
    bx(x0 - t, x0, y0, y1, z0 - t, z1 + t, m)
    bx(x1, x1 + t, y0, y1, z0 - t, z1 + t, m)
    bx(x0, x1, y0, y1, z1, z1 + t, m)
    if sill:
        bx(x0 - t - .06, x1 + t + .06, y0 - .07, y1, z0 - t - .02, z0, m)
    else:
        bx(x0, x1, y0, y1, z0 - t, z0, m)


def lattice(x0, x1, z0, z1, m, nx, nz, y=-.02, t=.03):
    for i in range(1, nx):
        x = x0 + (x1 - x0) * i / nx
        bx(x - t / 2, x + t / 2, y - .015, y + .035, z0 - .01, z1 + .01, m)
    for i in range(1, nz):
        z = z0 + (z1 - z0) * i / nz
        bx(x0 - .01, x1 + .01, y - .01, y + .03, z - t / 2, z + t / 2, m)


def awning(x0, x1, zt, zb, y1, n, a, b, drop=.2, y0=0.0):
    """布の日よけ。まん中が少したるみ、ふちの垂れは1枚ずつ丸い。"""
    w = (x1 - x0) / n
    for i in range(n):
        x, m = x0 + w * i, (a, b)[i % 2]
        loft([[(x, y, z), (x + w, y, z), (x + w, y, z - .025), (x, y, z - .025)]
              for y, z in ((y0, zt), (y0 + (y1 - y0) * .5, (zt + zb) / 2 - .06), (y1, zb))], m, name="hiyoke")
        dz = R.uniform(-.012, .012)
        prism([(x, zb), (x + w, zb), (x + w, zb - drop * .6), (x + w * .72, zb - drop + dz), (x + w * .28, zb - drop + dz), (x, zb - drop * .6)], .025, m, (0, y1 + .005, 0), name="hiyoke")
    beam((x0, y1 + .03, zb - .035), (x1, y1 + .03, zb - .035), .04, .04, METAL)
    for x in (x0 + .05, x1 - .05):
        beam((x, y0, zb - .16), (x, y1 + .03, zb - .05), .035, .035, METAL)


def tiles(x0, x1, ye, ze, yr, zr, ms, n, rows, r=.062, th=.05, lift=.045, skip=(), tilt=None, under=TIMB, k2=.25):
    """正面へ下る瓦屋根。野地板、段ちがいの平瓦（1枚ずつ色と高さが少し違う）、先が太い丸瓦、軒の丸。"""
    L = math.hypot(yr - ye, zr - ze)
    dy, dz = (yr - ye) / L, (zr - ze) / L
    P = lambda x, u, h: V((x, ye + dy * u - dz * h, ze + dz * u + dy * h))
    loft([[P(x, 0.03, -.06), P(x, 0.03, .01), P(x, L, .01), P(x, L, -.06)] for x in (x0 + .01, x1 - .01)], under, name="nojiita")
    w, d = (x1 - x0) / n, L / rows
    for i in range(n):
        for j in range(rows):
            m = ms[1] if R.random() < k2 else ms[0]
            q = R.uniform(-.006, .006)
            a, b = x0 + i * w, x0 + (i + 1) * w
            loft([[P(x, j * d - (.02 if j == 0 else .03), q), P(x, j * d - (.02 if j == 0 else .03), th + lift + q), P(x, (j + 1) * d, th + q), P(x, (j + 1) * d, q)] for x in (a, b)], m, name="hirakawara")
    for i in range(1, n):
        x = x0 + i * w
        for j in range(rows):
            if (i, j) in skip:
                continue
            m = ms[1] if R.random() < k2 else ms[0]
            q = R.uniform(-.006, .008)
            rs = []
            for u, k, h in ((j * d - .05, 1.12, th + .03), ((j + 1) * d - .02, .95, th - .005)):
                rs.append([P(x + r * k * c, u, h + q + r * k * s * 1.15) for c, s in ((1, 0), (.62, .8), (-.62, .8), (-1, 0))])
            loft(rs, m, name="marugawara")
        s = R.uniform(.94, 1.08)
        c = P(x, -.035, th + .055)
        o = lathe([(r * 1.25 * s, 0), (r * 1.25 * s, .05)], ms[1] if R.random() < k2 else ms[0], 7, c, (90, 0, 0), name="nokimaru")
        if tilt == i:
            move(o, (0, 0, -.045), (0, 10, 0), c)
    return P


def ridge(x0, x1, y, z, m, m2, sag=.035, k=5):
    """のし瓦2段と、上の丸い瓦。まん中が少し下がる。"""
    st = [(x0 + (x1 - x0) * i / k, z - sag * (1 - (2 * i / k - 1) ** 2)) for i in range(k + 1)]
    loft([[(x, y - .13, h - .08), (x, y - .13, h + .05), (x, y + .13, h + .05), (x, y + .13, h - .08)] for x, h in st], m, name="noshi")
    loft([[(x, y - .10, h + .04), (x, y - .10, h + .12), (x, y + .10, h + .12), (x, y + .10, h + .04)] for x, h in st], m2, name="noshi")
    loft([[(x, y - .085, h + .115), (x, y - .055, h + .19), (x, y + .055, h + .19), (x, y + .085, h + .115)] for x, h in st], m, name="munemaru")


ONI = [(-.20, 0), (.20, 0), (.24, .10), (.17, .20), (.19, .30), (.09, .43), (-.09, .43), (-.19, .30), (-.17, .20), (-.24, .10)]


def globe(c, r, cols, rot=(0, 0, 0), n=12):
    """ふくらませたボール。cols(i, j) が i ばんめのたて帯の色。"""
    o = lathe([(max(.02, math.sin(a)) * r, -math.cos(a) * r) for a in (.36, .95, math.pi / 2, math.pi - .95, math.pi - .36)], WHITE, n, name="ball")
    names, idx = [], []
    for p in o.data.polygons:
        q = p.center
        i = round((math.atan2(q.y, q.x) / (2 * math.pi) % 1) * n) % n
        m = cols(i, (1 if -.8 < q.z / r < .8 else 0))
        if m not in names:
            names.append(m)
        idx.append(names.index(m))
    o.data.materials.clear()
    for m in names:
        o.data.materials.append(m)
    o.data.polygons.foreach_set("material_index", idx)
    return move(o, c, rot)


BEACH = lambda i, j: (RED, RED, WHITE, YEL, YEL, WHITE, BLUE, BLUE, WHITE, ORG, ORG, WHITE)[i] if j else WHITE
SUIKA = lambda i, j: NAVY if i % 3 == 0 else GREEN
HAGE = lambda i, j: BEACH(i, j) if i in (7, 8, 9, 10) else SUIKA(i, j)   # 正面の塗りがはげて、地が見える


def sock(c, rot=(0, 0, 0), k=1.0):
    """なす＝丸めた古い靴下。しまの口ゴムと、つま先の当て布。"""
    pr = [(-.05, 0, .055), (.05, 0, .09), (.18, .01, .09), (.28, .06, .08), (.32, .19, .06), (.32, .28, .064)]
    o = tube([(x * k, 0, z * k) for x, z, r in pr], [r * k for _, _, r in pr], NAVY, 6, name="sock")
    paint(o, WHITE, lambda p, n: p.z > .20 * k)
    paint(o, RED, lambda p, n: .12 * k < p.z <= .20 * k)
    paint(o, YEL, lambda p, n: p.x < .0)
    return move(o, c, rot)


def bat(c, rot):
    """だいこん＝白く塗ったバット。にぎりの木の色と玉がそのまま。葉は布。"""
    o = lathe([(.05, 0), (.08, .03), (.08, .38), (.035, .62), (.03, .8), (.055, .82), (.05, .85)], WHITE, 6, name="bat")
    paint(o, TIMB, lambda p, n: p.z > .6)
    for i in range(3):
        a = i * 2.1
        q = prism([(-.03, 0), (.03, 0), (.06, .16), (0, .27)], .012, GREEN, (0, 0, .78))
        move(move(q, rot=(22 * math.sin(a), 22 * math.cos(a), 0), about=(0, 0, .78)), c, rot)
    return move(o, c, rot)


def crate(x0, x1, y0, y1, z, tilt, m=TIMB):
    """前へ傾けた木箱。返す関数は、箱の中の (x, y, 底からの高さ) を場所に直す。"""
    w, d = x1 - x0, y1 - y0
    c = V(((x0 + x1) / 2, (y0 + y1) / 2, z))
    ps = [box((0, 0, .03), (w, d, .06), m, 0), box((0, -d / 2, .045), (w, .035, .10), m, 0), box((0, -d / 2 - .004, .145), (w + .012, .035, .075), PLY2 if m == TIMB else m, 0), box((0, d / 2, .09), (w, .035, .18), m, 0)]
    ps += [box((s * w / 2, 0, .085), (.035, d + .03, .17), BROWN, 0) for s in (-1, 1)]
    for p in ps:
        move(p, c, (tilt, 0, 0))
    M = Matrix.Translation(c) @ Euler((math.radians(tilt), 0, 0)).to_matrix().to_4x4()
    return lambda x, y, h: M @ V((x - c.x, y - c.y, h))


def pile(f, x0, x1, y0, y1, r, m, nx, odd=None, hm=.06, T=9):
    """ボールの山：1段目は格子、2段目は間に乗る。"""
    dx, dy, k = (x1 - x0 - 2 * r) / (nx - 1), y1 - y0 - 2 * r, 0
    for lv in range(2):
        for i in range(nx - lv):
            for j in range(2 - lv):
                p = f(x0 + r + dx * (i + lv * .5), y0 + r + dy * (j + lv * .5), hm + r * .8 + lv * r * 1.05)
                q = r * R.uniform(.94, 1.04)
                soft(lathe([(q * .72, -q * .78), (q, -.08 * q), (q * .82, q * .55), (q * .34, q * .92)], odd if odd and k in (4, nx * 2 + 1) else m, 6, p, (T, 0, k * 31), name="ball"), 60)
                k += 1


def card(p, pic, m, kind=0):
    """値札。絵だけ。"""
    a = R.uniform(-6, 6)
    beam(p, (p[0], p[1], p[2] + .28), .02, .02, TIMB)
    box((p[0], p[1] - .015, p[2] + .36), (.26, .02, .2), pic, 0, (0, a, 0), name="nefuda")
    c = (p[0], p[1] - .024, p[2] + .36)
    if kind == 0:
        disc(c, .062, .014, m, 8)
    elif kind == 1:                                                                             # 細長い実
        prism([(-.08, -.03), (.0, -.05), (.08, -.01), (.09, .04), (.0, .02), (-.07, .02)], .02, m, (c[0], c[1] - .005, c[2]))
    else:                                                                                       # ふた山
        for q in (-.045, .045):
            disc((c[0] + q, c[1], c[2] - .01), .045, .014, m, 7)


def sandbag(c, a=0, m=None):
    ball((c[0], c[1], c[2] + .1), .2, m or CREAM, 1, (1.25, .8, .5), (0, 0, a), name="suna")
    box((c[0], c[1], c[2] + .185), (.16, .05, .05), RED, 0, (0, 0, a))


def aim(o, p, d):
    """+Z 向きに作った物を、p に置いて d の向きへ。"""
    o.data.transform(Matrix.Translation(V(p)) @ V(d).to_track_quat("Z", "Y").to_matrix().to_4x4())
    return o


def lamp(p, at, k=1.0, m=None):
    """作業灯：かさ・玉・取っ手。p が付け根、at を照らす。"""
    d = V(at) - V(p)
    aim(lathe([(.045 * k, -.05 * k), (.06 * k, .03 * k), (.17 * k, .20 * k)], m or METAL, 9, name="tou"), p, d)
    aim(lathe([(.15 * k, .185 * k), (.15 * k, .215 * k)], GLOW, 9, name="tou"), p, d)


def cable(pts, k=3, t=.014):
    return tube(curve(pts, k), t, NAVY, 3, name="sen")


def wire(a, b, sag, t=.014, k=7):
    a, b = V(a), V(b)
    f = lambda u: a.lerp(b, u) - V((0, 0, sag * 4 * u * (1 - u)))
    tube([f(i / k) for i in range(k + 1)], t, NAVY, 3, name="sen")
    return f


def panels(x0, x1, z0, z1, y, ops=(), w=.9, h=1.8, out=.012):
    """書割の裏の板の割り付け。幅 0.9 × 高さ 1.8、板の間 2 cm。同じ色は3枚続けない。"""
    past = []
    for r in range(max(1, math.ceil((z1 - z0) / h - .1))):
        a0, a1 = z0 + r * h, min(z1, z0 + (r + 1) * h)
        if a1 - a0 < .12:
            continue
        for i in range(max(1, math.ceil((x1 - x0) / w - .1))):
            b0, b1 = x0 + i * w, min(x1, x0 + (i + 1) * w)
            if x1 - b1 < .15:
                b1 = x1
            q = R.random()
            m = PLY if q < .55 else PLY2 if q < .85 else CREAM_D
            if past[-2:] == [m, m]:
                m = PLY2 if m == PLY else PLY
            past.append(m)
            o = bx(b0 + .01, b1 - .01, y - .012, y + out * R.uniform(.8, 1.25), a0 + .01, a1 - .01, m, name="ita")
            for c in ops:
                if c[0] < b1 and c[1] > b0 and c[2] < a1 and c[3] > a0:
                    cut(o, bx(c[0], c[1], y - 1, y + 1, c[2], c[3], m))


def post(x, z1, z0=0, y=.062, m=None):
    bx(x - .045, x + .045, y, y + .09, z0, z1, m or TIMB, name="hashira")


def rail(x0, x1, z, m=None, y=.145):
    bx(x0, x1, y, y + .075, z - .045, z + .045, m or TIMB, name="nuki")


def namikata(i0, i1, z0, z1, x, m, dx=.035, y0=.05, p=.071):
    """横の壁の波トタン。山と谷が y の方向に並び、外（-X）を向く。i0〜i1 は山の番号（当て板も同じ山に重なる）。"""
    zig = [(x - (dx if i % 2 else 0), y0 + p * i) for i in range(i0, i1 + 1)]
    pts = zig + [(x + .03, zig[-1][1]), (x + .03, zig[0][1])]
    return loft([[(a, b, z) for a, b in pts] for z in (z0, z1)], m, name="totan")


# ============================================================ 1. 八百屋（左）  x -7 .. -2.3：重くて低い、急な瓦屋根
X0, X1 = -7, -2.3
WA = (-6.55, -4.95, 3.25, 4.10)
# 骨：柱、胴差し
for a, b in ((X0, X0 + .16), (X1 - .16, X1)):
    bx(a, b, -.09, .1, .10, 4.80, BROWN, .018, name="hashira")
    bx(a - .02, b + .02 if b < X1 else b, -.12, .12, 0, .11, METAL, name="soseki")
bx(X0, X1, -.12, .1, 2.42, 2.64, BROWN, .02, name="dozashi")
# 2階の壁
cut(bx(X0 + .02, X1 - .02, .035, .065, 2.62, 4.90, TIMB, name="ply"), bx(WA[0], WA[1], -1, 1, WA[2], WA[3], TIMB))
siding(X0 + .16, X1 - .16, 2.62, 4.82, .315, [WA])
# 直しのトタン（青い波板を当てて、くぎで留めた）
box((-3.24, -.078, 2.99), (1.16, .018, .46), BLUE, 0, (-4, 2.5, 0), name="patch")
for i in range(5):
    box((-3.72 + i * .24, -.092, 2.99 + (i - 2) * -.0105), (.07, .02, .455), BLUE_L if i == 3 else BLUE, 0, (-4, 2.5, 0), name="patch")
# 横の返し：正面の1枚だけでなく、0.5 m の奥行きがある
for i in range(7):
    z = 2.62 + i * .315
    box((X0 + .03, .285, z + .157), (.03, .39, .345), TIMB if i in (1, 5) else BROWN_D if i == 3 else BROWN, 0, (0, 5, 0), name="yokoita")
bx(X0 + .005, X0 + .09, .43, .52, 2.6, 4.84, TIMB, name="hashira")
for x in (X0 + .06, X1 - .12):
    slab([(.06, 4.76), (.46, 4.76), (.46, 4.88), (.15, 5.10), (.06, 5.02)], x - .02, x + .02, CREAM_D, name="tsuma")
bx(X1 - .14, X1 - .10, .06, .46, 2.6, 4.80, PLY2, name="ply")
# 瓦屋根：45度。軒先 (y -0.78, z 4.22) → 棟 (0.15, 5.15)
kaya = tiles(-7.10, -2.44, -.78, 4.22, .15, 5.15, (BLUE, BLUE_L), 13, 3, skip=((7, 2),), tilt=4)
loft([[(x, .12, 5.12), (x, .15, 5.18), (x, .58, 4.86), (x, .55, 4.80)] for x in (-7.09, -2.45)], BLUE, name="ushiroyane")
ridge(-7.04, -2.50, .15, 5.20, BLUE, BLUE_L, .035)
for x in (-7.10, -2.47):
    prism([(a * .9, b) for a, b in ONI], .13, BLUE_L if x < -5 else BLUE, (x, .15, 5.06), (0, 0, 90), 0, name="oni")
    disc((x + (-.03 if x < -5 else .03), .19, 5.27), .075, .08, BLUE, 8)
for i in range(10):                                                                             # 垂木の鼻
    x = -6.84 + i * .463
    if abs(x + 4.19) > .12:
        beam((x, -.74, 4.155), (x, .02, 4.915), .065, .09, BROWN, name="taruki")
bx(-7.06, -2.46, -.16, -.05, 4.62, 4.74, BROWN_D, name="keta")
# 樋
tube([(-7.12, -.875, 4.185), (-4.7, -.875, 4.165), (-2.38, -.875, 4.145)], .06, METAL, 6, name="toi")
for x in (-6.4, -5.0, -3.1):
    bx(x - .02, x + .02, -.94, -.72, 4.215, 4.24, METAL)
tube([(-2.42, -.87, 4.14), (-2.42, -.87, 4.0), (-2.42, -.20, 3.78), (-2.42, -.15, 3.68), (-2.42, -.15, .22), (-2.42, -.27, .10)], .045, METAL, 6, name="toi")
for z in (.8, 2.2, 3.5):
    bx(-2.48, -2.36, -.17, -.06, z, z + .04, BROWN_D)
awning(X0 + .1, X1 - .03, 3.02, 2.56, -1.27, 12, GREEN, WHITE, .2)
# 2階の窓：明かりと、髪の広がった人の影。欄干の台は日よけのすぐ上
frame(*WA, TIMB, .08, -.10, .09)
bx(WA[0], WA[1], 0, .05, WA[2], WA[3], GLOW, name="shoji")
lattice(*WA, BROWN_D, 4, 3)
prism([(x * .9, z * .88) for x, z in ((-.34, 0), (-.3, .3), (-.1, .4), (-.09, .47), (-.27, .43), (-.3, .62), (-.2, .82), (0, .87), (.2, .8), (.29, .6), (.25, .43), (.09, .47), (.1, .4), (.3, .3), (.34, 0))], .012, NAVY, (-5.36, -.005, 3.25), name="kage")
for i in range(5):                                                                              # 戸袋
    x = -4.835 + i * .076
    bx(x, x + .070, -.155 - .008 * (i % 2), -.03, 3.18, 4.12, TIMB if i in (1, 4) else BROWN, name="tobukuro")
bx(-4.87, -4.42, -.20, -.02, 4.10, 4.17, BROWN_D, name="tobukuro")
bx(-4.86, -4.44, -.18, -.03, 3.12, 3.19, BROWN_D, name="tobukuro")
bx(-6.76, -4.86, -.38, -.05, 3.045, 3.085, TIMB, name="rankan")                                  # 欄干
for x in (-6.70, -5.80, -4.90):
    bx(x - .03, x + .03, -.36, -.30, 3.07, 3.62, BROWN_D, name="rankan")
    ball((x, -.33, 3.64), .042, BROWN_D, 1, name="rankan")
    beam((x, -.03, 2.90), (x, -.33, 3.06), .05, .06, BROWN_D, name="rankan")
for z in (3.16, 3.535):
    bx(-6.74, -4.86, -.35, -.31, z, z + .045, TIMB, name="rankan")
for x in (-6.72, -4.90):
    bx(x - .02, x + .02, -.33, -.06, 3.53, 3.575, TIMB, name="rankan")
for i in range(11):
    x = -6.55 + i * .15
    if not -6.46 < x < -5.80 and abs(x + 5.80) > .05:
        bx(x - .012, x + .012, -.342, -.318, 3.19, 3.55, TIMB, name="rankan")
# 干した布団：欄干をまたぐ。赤と白の市松
N, xs = 5, [-6.52 + .68 * i / 5 for i in range(6)]
rs = []
for i, x in enumerate(xs):
    s = (0, .02, -.01, .015, -.015, 0)[i]
    out = [(-.24, 3.30 + s), (-.245, 3.56), (-.33, 3.645), (-.425, 3.56), (-.445, 3.32), (-.43, 3.06 + s)]
    inn = [(-.375, 3.07 + s), (-.385, 3.32), (-.365, 3.55), (-.33, 3.585), (-.295, 3.55), (-.285, 3.31 + s)]
    rs.append([(x, y, z) for y, z in out + inn])
fu = loft(rs, WHITE, name="futon")
fu.data.materials.append(RED)
for p in fu.data.polygons:
    if len(p.vertices) == 4 and abs(p.normal.x) < .9:
        i = min(int((p.center.x + 6.52) / .136), 4)
        j = 0 if p.center.z > 3.6 else 1 if p.center.z > 3.44 else 2 if p.center.z > 3.19 else 3
        p.material_index = (i + j + (1 if p.center.y > -.33 else 0)) % 2
# 看板のにんじん＝逆さに吊った工事のコーン（反射の白帯と四角い台が残っている）
co = lathe([(.05, 0), (.10, .25), (.15, .48), (.20, .70), (.25, .93), (.29, 1.08)], ORG, 10, name="cone")
paint(co, WHITE, lambda p, n: .26 < p.z < .47 or .71 < p.z < .92)
move(co, (-4.14, -.62, 2.92), (0, 6, 0))
box((-4.03, -.62, 4.00), (.66, .58, .06), ORG, .015, (0, 6, 0), name="cone")
for z, x in ((3.42, -4.10), (3.86, -4.05)):
    beam((x, -.45, z), (x, -.02, z), .06, .06, METAL)
    bx(x - .10, x + .10, -.085, -.04, z - .10, z + .10, METAL)
for a in range(7):                                                                              # 葉＝緑の布を束ねた物。軒と樋の前へ伸びる
    move(prism([(-.045, 0), (.045, 0), (.08, .24), (0, .46), (-.08, .24)], .025, GREEN, name="happa"), (-4.03, -.900 - .012 * (a % 2), 3.985), (12 - 8 * (a % 2), (a - 3) * 17, 0))
# 物干し：左右の腕木、竿、しゃつ、手ぬぐい、片方だけの靴下
for x in (-3.62, -2.62):
    beam((x, .05, 3.94), (x, -.60, 4.04), .05, .05, TIMB)
tube([(-3.74, -.55, 4.06), (-2.52, -.55, 4.06)], .025, YEL, 6)
prism([(-.17, 0), (.17, 0), (.17, .36), (.3, .3), (.36, .43), (.14, .6), (.06, .56), (-.06, .56), (-.14, .6), (-.36, .43), (-.3, .3), (-.17, .36)], .04, WHITE, (-3.34, -.55, 3.47), (0, 2, 0), name="shatsu")
prism([(-.13, 0), (.13, .02), (.13, .56), (-.13, .56)], .03, RED, (-2.90, -.55, 3.51), name="tenugui")
sock((-2.80, -.55, 3.82), (0, 0, 0), .8)
# 屋根の上のアンテナ
tube([(-6.2, .15, 5.28), (-6.2, .15, 6.14)], .025, METAL, 5, name="antena")
for w, z in ((.62, 5.72), (.52, 5.85), (.43, 5.97), (.34, 6.08)):
    beam((-6.2 - w / 2, .15, z - w * .04), (-6.2 + w / 2, .15, z + w * .04), .03, .03, METAL, name="antena")
wire((-6.2, .15, 5.95), (-6.98, .30, 4.96), .06, .010, 4)

# ---- 中：奥行 1.6 m の店
D = 1.55
bx(X0 + .06, X1 - .06, D, D + .035, 0, 2.55, CREAM, name="oku")
bx(X0 + .06, X1 - .06, D + .03, D + .065, 0, 2.60, BROWN, name="ply")
bx(X0 + .06, X1 - .08, D - .02, D + .01, 0, 1.0, CREAM_D, name="koshi")
bx(X0 + .06, X1 - .08, D - .035, D + .01, 1.0, 1.06, BROWN, name="koshi")
for x, s in ((X0 + .02, 1), (X1 - .09, -1)):
    bx(x, x + .05, .06, D + .06, 0, 2.58, PLY, name="ply")
    a = x + (.045 if s > 0 else -.015)
    bx(a, a + .02, .10, D, 0, 2.52, CREAM, name="kabe")
bx(X0 + .02, X1 - .02, .06, D + .06, 2.55, 2.60, PLY, name="ply")
for y in (.5, 1.05):
    bx(X0 + .07, X1 - .09, y, y + .08, 2.46, 2.56, BROWN, name="hari")
for z in (1.66, 2.10):                                                                          # 棚2段
    bx(X0 + .1, -3.4, 1.27, 1.55, z, z + .045, TIMB, name="tana")
    for x in (-6.6, -5.0, -3.6):
        beam((x, 1.54, z - .22), (x, 1.32, z), .04, .04, BROWN, name="tana")
k = 0
for z, xs in ((1.70, (-6.7, -6.42, -6.16, -5.55, -5.28, -4.72, -4.44, -4.16, -3.66)), (2.14, (-6.55, -6.2, -5.75, -5.45, -4.85, -4.3, -4.02))):
    for x in xs:
        h = R.uniform(.19, .30)
        m = (RED, TEAL, YEL, ORG, BLUE, WHITE, GREEN)[(k * 3 + 1) % 7]
        if k % 4 == 3:
            box((x, 1.42, z + h * .4), (.24, .16, h * .8 + .01), m, 0, (0, 0, R.uniform(-8, 8)), name="hako")
        else:
            lathe([(.09, 0), (.09, h * .72), (.05, h * .86), (.05, h)], m, 5, (x, 1.42, z), name="bin")
        k += 1
for i, (x, y, z, a) in enumerate(((-6.55, 1.24, .16, 4), (-6.52, 1.26, .48, -8), (-6.58, 1.22, .80, 6), (-5.95, 1.28, .16, -5), (-5.92, 1.27, .48, 7))):   # 段ボール
    box((x, y, z + .001), (.55, .40, .32), PLY2, 0, (0, 0, a), name="danboru")
    box((x, y, z + .008), (.10, .41, .325), CREAM_D, 0, (0, 0, a), name="danboru")
# 台：段の骨と、傾けた箱
hy = [(-1.24, -.62, .40), (-.60, .02, .80), (.04, .62, 1.12)]
XR = -3.24
for y0, y1, z in hy:
    for x in (-6.75, -5.3, -3.9, XR - .06):
        bx(x - .035, x + .035, y0 + .02, y0 + .09, 0, z, BROWN, name="dai")
        bx(x - .035, x + .035, y1 - .09, y1 - .02, 0, z + .08, BROWN, name="dai")
    bx(X0 + .2, XR, y0, y0 + .04, z - .12, z, TIMB, name="dai")
    bx(X0 + .2, XR, y0 + .04, y1, z - .04, z, TIMB, name="dai")
bx(X0 + .22, XR - .02, -1.2, -1.18, .06, .3, TEAL, name="makuita")
for i in range(5):                                                                              # 前の幕板の、色の違う板
    x = X0 + .30 + i * .72
    bx(x, x + .60, -1.215, -1.195, .10, .27, (TEAL_D, TEAL, TEAL_D, TEAL_D, TEAL)[i], name="makuita")
rows = [[(-6.78, -5.42), (-5.38, -4.35), (-4.31, -3.3)], [(-6.78, -5.75), (-5.71, -4.3), (-4.26, -3.3)], [(-6.78, -5.1), (-5.06, -3.94), (-3.90, -3.3)]]
F = [[crate(a, b, y0 + .03, y1 - .03, z + .043, 9) for a, b in r] for r, (y0, y1, z) in zip(rows, hy)]
# 前の段：みかん＝ピンポン玉（塗り忘れが白い）／なす＝靴下／トマト＝赤い玉
pile(F[0][0], -6.74, -5.46, -1.18, -.68, .145, ORG, 4, WHITE)
for x, y, h, r in ((-5.28, -1.0, .15, 14), (-4.93, -1.05, .15, -6), (-5.26, -.8, .17, -4), (-4.88, -.80, .15, 6), (-5.08, -.93, .31, 8)):
    sock(F[0][1](x, y, h - .035), (9, 0, r), .95)
pile(F[0][2], -4.27, -3.34, -1.18, -.68, .145, RED, 3)
# まん中の段：すいか＝塗ったビーチボール（まん中の1つは塗りがはげて、しま模様が出ている）
for i, x in enumerate((-5.42, -4.98, -4.55)):
    globe(F[1][1](x, -.3, .27), .225, (SUIKA, HAGE, SUIKA)[i], (8, (6, -14, 9)[i], (0, 0, 24)[i]))
globe(F[1][1](-5.2, -.24, .62), .225, SUIKA, (-10, 20, 40))
pile(F[1][0], -6.74, -5.79, -.53, -.05, .145, YEL, 3)
for x, r in ((-4.02, 8), (-3.56, -10)):                                                          # かぼちゃ＝ボウリングの玉（指の穴つき）
    c = F[1][2](x, -.3, .25)
    soft(ball(c, .2, TEAL, 2), 60)
    for a, e in ((-.045, .09), (.05, .09), (0, .01)):
        d = V((a * 3 + r * .01, -.82, e * 3 + .3)).normalized()
        ball(c + d * .185, .034, NAVY, 1)
# 奥の段
globe(F[2][0](-6.45, .32, .3), .25, SUIKA, (0, 10, 10))
globe(F[2][0](-5.93, .32, .3), .25, SUIKA, (0, -12, 50))
globe(F[2][0](-5.4, .32, .28), .24, HAGE, (0, 25, -20))
pile(F[2][1], -5.02, -3.98, .1, .56, .155, GREEN, 3)
for i in range(2):
    sock(F[2][2](-3.70 + i * .27, .25, .135), (9, 0, 76 + i * 9), .9)
# 右前：バケツに差したバット（だいこん）
lathe([(.2, 0), (.27, .42), (.29, .42), (.29, .46), (.25, .46)], BLUE, 10, (-2.88, -.93, 0), name="baketsu")
for x, y, a, b in ((-2.94, -.98, 6, -9), (-2.80, -.96, 4, 10), (-2.88, -.84, -9, 0), (-2.98, -.86, -7, -14), (-2.76, -.84, -8, 14)):
    bat((x, y, .1), (a, b, 0))
card(F[0][0](-6.1, -.67, .1), WHITE, ORG)
card(F[0][1](-4.86, -.67, .1), YEL, NAVY, 1)
card(F[0][2](-3.62, -.67, .1), WHITE, RED)
card(F[1][1](-4.4, -.03, .1), WHITE, GREEN)
card(F[1][2](-3.80, -.03, .1), YEL, TEAL, 2)
card(F[2][1](-4.52, .57, .1), WHITE, GREEN, 2)
# 帳場とレジ（台が切れた右はしの奥）
for i in range(4):
    bx(-3.10 + i * .155, -2.955 + i * .155, .16, .19, .05, .88, TIMB if i != 2 else PLY2, name="choba")
bx(-3.12, -2.46, .18, .72, 0, .91, BROWN, name="choba")
bx(-3.17, -2.42, .12, .76, .90, .95, TIMB, .012, name="choba")
slab([(.26, .94), (.60, .94), (.60, 1.26), (.48, 1.26), (.44, 1.14), (.28, 1.02)], -2.98, -2.58, RED, name="reji")
bx(-2.94, -2.62, .50, .575, 1.25, 1.34, WHITE, name="reji")
bx(-2.90, -2.66, .492, .505, 1.27, 1.32, NAVY, name="reji")
for i in range(4):
    for j in range(2):
        box((-2.92 + i * .093, .325 + j * .075, 1.056 + j * .055), (.055, .045, .03), WHITE if (i + j) % 3 else YEL, 0, (37, 0, 0), name="reji")
bx(-2.96, -2.60, .245, .27, .95, 1.01, METAL, name="reji")
beam((-2.58, .48, 1.08), (-2.50, .48, 1.08), .035, .035, METAL)
beam((-2.51, .48, 1.07), (-2.51, .40, 1.22), .03, .03, METAL)
ball((-2.51, .395, 1.23), .035, YEL, 1)
# ゴム手袋のバナナ：縄に4房
tube([(X0 + .1, .05, 2.42), (-6.0, .05, 2.375), (-4.9, .05, 2.43)], .014, BROWN_D, 4, name="nawa")
HAND = [(-.065, 0), (.065, 0), (.072, -.10), (.13, -.17), (.115, -.20), (.072, -.17), (.074, -.31), (.044, -.315), (.040, -.20), (.034, -.20), (.032, -.34), (.002, -.34), (0, -.20), (-.006, -.20), (-.010, -.33), (-.040, -.325), (-.040, -.19), (-.046, -.19), (-.054, -.29), (-.080, -.28), (-.076, -.10)]
for k, x in enumerate((-6.28, -5.70, -5.12)):
    z = 2.35 + .012 * (k % 2)
    tube([(x, .05, z + .07), (x, .05, z - .06)], .012, NAVY, 4, name="nawa")
    lathe([(.055, 0), (.055, .04)], NAVY, 7, (x, .05, z - .09), name="wagomu")
    for i, (a, y) in enumerate(((-21, .10), (1, .02), (21, .075))):
        g = prism([(u * 1.18, w * 1.18) for u, w in HAND] if i != 1 else [(-u * 1.18, w * 1.18) for u, w in HAND][::-1], .045, YEL, name="tebukuro")
        move(g, (x, y, z - .05), (R.uniform(-9, 3), a, R.uniform(-10, 10)))
# ばね秤（吊り）と裸電球
tube([(-3.62, .0, 2.5), (-3.62, .0, 2.20)], .012, NAVY, 4, name="nawa")
disc((-3.62, .025, 2.12), .145, .05, METAL, 12, name="hakari")
disc((-3.62, -.02, 2.12), .12, .016, WHITE, 12, name="hakari")
beam((-3.62, -.036, 2.09), (-3.55, -.036, 2.20), .012, .022, RED)
for a in (-1, 1):
    tube([(-3.62, 0, 2.0), (-3.62 + a * .17, 0, 1.80)], .010, METAL, 3)
lathe([(.10, 0), (.19, .05), (.20, .07)], METAL, 9, (-3.62, 0, 1.76), name="hakari")
for x, y in ((-4.62, .22), (-6.45, .85), (-2.9, .85)):
    tube([(x, y, 2.56), (x, y, 2.32)], .012, NAVY, 4, name="sen")
    lathe([(.18, 0), (.05, .1), (.03, .13)], TEAL_D, 8, (x, y, 2.22), name="kasa")
    ball((x, y, 2.215), .07, GLOW, 1, name="tama")

# ---- 左の横：波トタンと当て板、縦樋、積んだ箱
XS = X0 - .02
bx(XS + .0, XS + .05, .06, 1.61, 0, 2.6, PLY2, name="ply")
namikata(0, 22, .02, 2.6, XS - .005, METAL)
namikata(7, 14, .04, 1.18, XS - .018, BROWN)
namikata(15, 22, 1.24, 2.45, XS - .018, BLUE)
bx(XS - .10, XS + .04, .04, 1.63, 2.56, 2.66, TIMB, name="mikiri")
for y, z in ((.58, 1.05), (1.0, 1.05), (.60, .2), (1.02, .2), (1.14, 2.35), (1.56, 2.35), (1.13, 1.4), (1.56, 1.4)):
    box((XS - .042, y, z), (.05, .035, .035), YEL, 0)
tube([(-7.10, -.86, 4.18), (-7.10, -.84, 4.05), (-7.12, -.20, 3.80), (-7.12, -.03, 3.68), (-7.12, -.03, .22), (-7.12, -.18, .10)], .045, METAL, 6, name="toi")
for z in (1.0, 2.5, 3.5):
    bx(-7.17, -6.97, -.05, -.01, z, z + .04, BROWN_D)
for i, (z, a) in enumerate(((0, 3), (.262, -4), (.524, 2))):                                      # 木箱3段
    c = (-7.13, -.38, z + .126)
    box(c, (.30, .42, .25), BROWN_D, 0, (0, 0, a), name="kibako")
    for h in (-.075, .035):
        box((c[0], c[1], c[2] + h), (.32, .44, .085), (TIMB, PLY2, TIMB)[i], 0, (0, 0, a), name="kibako")
    if i < 2:
        box((c[0], c[1], c[2] + .125), (.31, .43, .03), TIMB, 0, (0, 0, a), name="kibako")
for y, m in ((-.50, WHITE), (-.38, ORG), (-.26, WHITE)):
    soft(lathe([(.05, -.08), (.095, -.01), (.08, .05), (.03, .085)], m, 6, (-7.13, y, .83), name="ball"), 60)
tube([(-7.22, .22, .25), (-7.10, .30, 1.45)], .018, TIMB, 5, name="hoki")                        # ほうき
loft([[(-7.26 - .02, .12, 0), (-7.26 + .05, .12, 0), (-7.26 + .05, .32, 0), (-7.28, .32, 0)], [(-7.24, .19, .28), (-7.19, .19, .28), (-7.19, .25, .28), (-7.24, .25, .28)]], YEL, name="hoki")
kugiri("yaoya")

# ============================================================ 2. 中華そば屋（まん中）  x -2.3 .. 2.3：高くて奥に深い
X0, X1 = -2.3, 2.3
PK = (.12, 5.87)
EL, ER = (-2.44, 4.66), (2.44, 4.78)                                                            # 大屋根の左右の軒先
YF, YB = -.80, .44


def roof(t, e):
    """大屋根の線。棟から軒へ、少したるむ。"""
    return PK[0] + (e[0] - PK[0]) * t, PK[1] + (e[1] - PK[1]) * t - .085 * 4 * t * (1 - t)


def roof_z(x):
    e = EL if x < PK[0] else ER
    return roof((x - PK[0]) / (e[0] - PK[0]), e)[1]


ST = (0, .25, .5, .75, 1)


def strip(e, y0, y1, h0, h1, m, st=ST, name="yane"):
    q = [roof(t, e) for t in st]
    return loft([[(x, y0, z + h0), (x, y1, z + h0), (x, y1, z + h1), (x, y0, z + h1)] for x, z in q], m, name=name)


# ---- 1階：柱を前に残して、壁は 0.4 m 奥
POSTS = (-2.23, -.88, .88, 2.23)
for x in POSTS:
    bx(x - .07, x + .07, -.14, 0, .06, 2.82, BROWN, .016, name="hashira")
    box((x, -.07, .04), (.20, .20, .08), METAL, .015, taper=(.86, .86), name="soseki")
bx(X0, X1, -.17, 0, 2.80, 3.00, BROWN, .02, name="dashigeta")
for x in (-2.23, -1.55, -.88, .88, 1.55, 2.23):                                                 # 腕木
    slab([(-.27, 2.72), (-.27, 2.81), (0, 2.81), (0, 2.66), (-.18, 2.66)], x - .05, x + .05, BROWN_D, name="udegi")
WY = .40
DW = (-.80, .80, -.1, 2.50)
W1, MR = (-2.02, -1.0, 1.05, 2.2), (1.45, 1.66, .34)
a = bx(X0, X1, WY, WY + .05, 0, 2.86, CREAM, name="kabe")
cut(a, bx(*DW[:2], 0, 1, *DW[2:], CREAM), lathe([(MR[2], 0), (MR[2], .4)], CREAM, 12, (MR[0], WY + .2, MR[1]), (90, 0, 0)))
cut(bx(X0, X1, WY + .045, WY + .08, 0, 2.86, PLY, name="ply"), bx(*DW[:2], 0, 1, *DW[2:], PLY))
bx(X0, X1, -.15, WY + .08, 2.82, 2.87, PLY2, name="nokiura")                                     # 軒裏（裏からは棚になる）
for x in (X0, X1 - .045):
    bx(x, x + .045, -.02, WY + .02, 0, 2.84, CREAM_D, name="kabe")
for x in (-1.5, 0, 1.5):
    bx(x - .035, x + .035, -.02, WY + .02, 2.75, 2.83, BROWN, name="neda")
for a, b in ((X0 + .045, -.88), (.88, X1 - .045)):                                              # 赤い腰板
    n = round((b - a) / .22)
    w = (b - a) / n
    for i in range(n):
        bx(a + i * w + .006, a + (i + 1) * w - .006, WY - .028 - R.uniform(0, .018), WY + .01, .16, .92, RED_D if R.random() < .28 else RED, name="koshi")
    bx(a, b, WY - .012, WY + .01, .10, .95, RED_D, name="koshi")
    bx(a, b, WY - .065, WY + .01, .92, .99, BROWN, name="koshi")
    bx(a, b, WY - .07, WY + .02, 0, .16, METAL, name="koshi")
for x in (-1, 1):                                                                               # 戸口の枠
    bx(x * .80, x * .89, WY - .06, WY + .10, 0, 2.60, BROWN, .012, name="waku")
bx(-.89, .89, WY - .07, WY + .10, 2.50, 2.60, BROWN, .012, name="waku")
bx(*W1[:2], WY - .012, WY + .01, *W1[2:], GLOW, name="mado")                                     # 左：明かりの窓と、その前へ寄せた戸
frame(*W1, BROWN, .06, WY - .045, WY + .01, False)
bx(-1.76, -.90, .30, .345, .03, 2.12, TIMB, name="to")
bx(-1.67, -.99, .288, .30, .86, 2.02, METAL, name="to")
for x in (-1.50, -1.33, -1.16):
    bx(x - .014, x + .014, .275, .30, .8, 2.06, TIMB, name="to")
for z in (1.20, 1.62):
    bx(-1.74, -.92, .272, .30, z, z + .035, TIMB, name="to")
bx(-1.67, -.99, .285, .30, .14, .7, BROWN, name="to")
bx(-1.04, -1.0, .265, .29, 1.0, 1.24, NAVY, name="to")
bx(-2.20, -.80, .27, .37, 2.12, 2.18, BROWN_D, name="to")
bx(-2.20, -.80, .27, .37, 0, .035, BROWN_D, name="to")
disc((MR[0], WY + .05, MR[1]), MR[2] - .005, .022, GLOW, 12, name="mado")                         # 右：丸窓
ring((MR[0], WY - .005, MR[1]), MR[2], .045, RED, 12, 5)
for q in (-.11, .11):
    bx(MR[0] + q - .014, MR[0] + q + .014, WY - .015, WY + .035, MR[1] - .33, MR[1] + .33, BROWN_D, name="mado")
bx(MR[0] - .33, MR[0] + .33, WY - .01, WY + .035, MR[1] - .015, MR[1] + .015, BROWN_D, name="mado")
SH = (1.06, 1.80, .10, .41, .84, 1.23)                                                          # 見本の棚
bx(SH[0], SH[1], SH[2], SH[3], SH[4], SH[4] + .05, BROWN_D, name="mihon")
bx(SH[0] - .04, SH[1] + .04, SH[2] - .05, SH[3], SH[5] - .05, SH[5], BROWN_D, name="mihon")
bx(SH[0], SH[1], SH[3] - .06, SH[3] - .03, SH[4], SH[5], GLOW, name="mihon")
for x in (SH[0], SH[1] - .035):
    for y in (SH[2], SH[3] - .06):
        bx(x, x + .035, y, y + .035, 0 if y < .2 else SH[4], SH[5] - .02, BROWN_D, name="mihon")
for i, (m, c) in enumerate(((RED, YEL), (WHITE, RED), (BLUE, GREEN))):
    x = SH[0] + .15 + i * .22
    lathe([(.04, 0), (.085, .07), (.095, .11)], m, 7, (x, .21, SH[4] + .045), name="donburi")
    lathe([(.08, 0), (.05, .04)], c, 6, (x, .21, SH[4] + .15), name="donburi")
# のれん（なるとの絵）
tube([(-.92, -.12, 2.755), (.92, -.12, 2.755)], .024, TIMB, 6, name="noren")
for i in range(4):
    x, y = -.57 + i * .38, -.12
    prism([(-.18, .43), (.18, .43), (.185, .0), (.06, .025), (-.06, -.01), (-.185, .02)], .02, NAVY, (x, y, 2.33), (R.uniform(-4, 4), 0, 0), name="noren")
    disc((x, y - .005, 2.54), .125, .02, WHITE, 10, name="noren")
    tube([(x + .012 * t * math.cos(t * .9), y - .025, 2.54 + .012 * t * math.sin(t * .9)) for t in (1, 2.6, 4, 5.4, 6.8, 8)], .016, RED, 3, name="noren")
# 下屋（赤い瓦のひさし）と垂木
tiles(X0 + .03, X1 - .03, -.94, 2.88, -.13, 3.45, (RED, RED_D), 14, 2, .058, .045, .04, tilt=9, k2=.33)
for i in range(9):
    x = -2.14 + i * .535
    beam((x, -.90, 2.835), (x, -.12, 3.385), .06, .08, BROWN, name="taruki")
bx(X0 + .03, X1 - .03, -.80, -.72, 2.80, 2.89, BROWN_D, name="keta")
for x in (-2.23, -.88, .88, 2.23):                                                              # ひさしの桁を受ける方杖
    beam((x, -.10, 2.42), (x, -.75, 2.82), .07, .07, BROWN, name="hozue")
bx(X0 + .02, X1 - .02, -.235, -.12, 3.50, 3.575, BROWN_D, name="mikiri")
bx(X0 + .03, X1 - .03, -.27, -.14, 3.43, 3.51, RED_D, name="noshi")
# 赤提灯
for x in (-1.22, 1.22):
    y, z = -.62, 2.08
    tube([(x, y, z + .50), (x, y, 3.07)], .014, NAVY, 4, name="sen")
    o = lathe([(.09, .03), (.18, .08), (.215, .16), (.225, .27), (.215, .38), (.18, .46), (.09, .51)], RED, 10, (x, y, z), name="chochin")
    for h, r in ((.20, .229), (.33, .229)):
        lathe([(r, 0), (r, .018)], RED_D, 10, (x, y, z + h), name="chochin")
    lathe([(.10, 0), (.10, .05)], NAVY, 8, (x, y, z), name="chochin")
    lathe([(.10, 0), (.10, .05)], NAVY, 8, (x, y, z + .49), name="chochin")
    disc((x, y - .205, z + .27), .085, .03, WHITE, 8, name="chochin")

# ---- 2階：出桁の上、1階の柱より前
FY = -.15
xs = (2.3, 1.7, 1.1, .6, PK[0], -.5, -1.1, -1.7, -2.3)
W2 = (.76, 1.84, 3.74, 4.50)
pol = [(X0, 2.98), (X1, 2.98)] + [(x, roof_z(x) + .01) for x in xs]
a = prism(pol, .04, CREAM, (0, FY + .02, 0), name="kabe")
b = prism(pol, .03, PLY, (0, FY + .053, 0), name="ply")
for o, m in ((a, CREAM), (b, PLY)):
    cut(o, bx(W2[0], W2[1], -1, 1, W2[2], W2[3], m))
for x in (X0 + .07, X1 - .07):
    bx(x - .07, x + .07, FY - .07, FY + .07, 2.98, 4.74, BROWN, .014, name="hashira")
bx(.27, .37, FY - .05, FY + .02, 3.5, 4.78, BROWN, name="hashira")
bx(X0, X1, FY - .09, FY + .03, 4.74, 4.88, BROWN, .014, name="keta")
beam((PK[0], FY - .02, 4.86), (PK[0], FY - .02, 5.86), .12, .09, BROWN, name="tsuka")
for s, x in ((-1, -1.06), (1, 1.22)):                                                           # 妻の、小さな短い束
    beam((x, FY - .01, 4.86), (x, FY - .01, roof_z(x) - .02), .09, .06, BROWN, name="tsuka")
for i in range(4):                                                                              # 妻の換気のよろい板
    box((.70, FY - .02, 5.07 + i * .075), (.52, .02, .085), BROWN_D if i % 2 else TIMB, 0, (24, 0, 0), name="gara")
for x in (.42, .98):
    bx(x - .03, x + .03, FY - .05, FY + .01, 5.01, 5.36, BROWN, name="gara")
for z in (5.0, 5.34):
    bx(.39, 1.01, FY - .055, FY + .01, z, z + .045, BROWN, name="gara")
# 大屋根：妻が正面。軒を深く出して、影を落とす
for e in (EL, ER):
    strip(e, YF, YB, -.01, .07, TIMB, name="nojiita")
    for y0, y1, k in ((YF - .02, -.18, 0), (-.18, YB + .02, 1)):
        for r in range(4):
            p, q = roof(r / 4, e), roof((r + 1) / 4, e)
            s = .05 if r < 3 else .03
            loft([[(p[0], y0, p[1] + .06), (p[0], y1, p[1] + .06), (p[0], y1, p[1] + .115), (p[0], y0, p[1] + .115)],
                  [(q[0] + (.03 if e is ER else -.03), y0, q[1] + .06), (q[0] + (.03 if e is ER else -.03), y1, q[1] + .06), (q[0] + (.03 if e is ER else -.03), y1, q[1] + .115 + s), (q[0] + (.03 if e is ER else -.03), y0, q[1] + .115 + s)]],
                 RED_D if (r + k * 2 + (e is EL)) % 4 == 1 else RED, name="hirakawara")
    for y in (-.74, -.36, .02, .38):
        q = [roof(t, e) for t in ST]
        loft([[(x, y - .062, z + .10), (x, y - .038, z + .195), (x, y + .038, z + .195), (x, y + .062, z + .10)] for x, z in q], RED, name="marugawara")
    strip(e, YF - .055, YF - .005, -.17, .05, WHITE, name="hafu")
    strip(e, YF - .085, YF - .05, -.02, .055, CREAM_D, name="hafu")
    L = math.hypot(e[0] - PK[0], e[1] - PK[1])
    n = round(L / .27)
    for i in range(1, n + 1):                                                                   # 軒の丸が並んで、輪郭が波になる
        x, z = roof((i - .15) / n, e)
        disc((x, YF - .0, z + .125), .075 * R.uniform(.92, 1.08), .075, RED_D if R.random() < .3 else RED, 6, name="nokimaru")
    for t in (.36, .70, .96):                                                                   # 母屋の鼻
        x, z = roof(t, e)
        bx(x - .05, x + .05, YF + .03, FY + .02, z - .125, z + .0, BROWN, name="moya")
bx(PK[0] - .06, PK[0] + .06, YF + .03, FY + .02, PK[1] - .17, PK[1], BROWN, name="moya")
tube([(PK[0], YF - .02, PK[1] + .17), (PK[0], YB + .04, PK[1] + .17)], .10, RED, 7, name="munemaru")
prism([(a * .85, b * .8) for a, b in ONI], .10, RED_D, (PK[0], YF - .05, PK[1] + .03), (0, 0, 0), .012, name="oni")
disc((PK[0], YF - .095, PK[1] + .20), .06, .03, YEL, 8, name="oni")
prism([(-.10, 0), (.10, 0), (.15, -.14), (.10, -.27), (0, -.36), (-.10, -.27), (-.15, -.14)], .05, WHITE, (PK[0], YF - .06, PK[1] - .06), (0, 0, 0), 0, name="gegyo")
ring((PK[0], YF - .09, PK[1] - .22), .062, .022, TEAL, 8, 4)
# 大きなどんぶりの看板。めん＝黄色いホース
BC = V((-.98, FY + .006, 3.62))
fl = lambda x, y: (x, y * .62 if y < 0 else 0)                                                  # うしろ半分は平ら（半分だけの張りぼて）
H = 14
HR = lambda r, z: [(*fl(r * math.cos(2 * math.pi * i / H), r * math.sin(2 * math.pi * i / H)), z) for i in range(H)]
loft([HR(r, z) for r, z in ((.32, 0), (.34, .1), (.55, .2), (.74, .42), (.80, .6))], WHITE, loc=BC, name="bowl")
loft([HR(r, z) for r, z in ((.80, .6), (.87, .64), (.90, .82))], RED, loc=BC, name="bowl")
loft([HR(r, z) for r, z in ((.82, .8), (.82, .86))], ORG, loc=BC, name="soup")
for i in range(5):                                                                              # ふちの下の、ひし形の柄
    a = -math.pi * (i + 1) / 6
    p = V((.755 * math.cos(a), .755 * math.sin(a) * .62, .44))
    ball(BC + p, .075, (BLUE, RED)[i % 2], 1, (1.1, .5, .8), (0, 0, math.degrees(math.atan2(math.sin(a), math.cos(a) * .62)) + 90))
top = BC + V((.12, -.3, 1.36))
for i in range(4):
    x = -.2 + i * .13
    tube(curve([BC + V((x * 1.9 - .05, -.3, .84)), BC + V((x * 1.3 + .02, -.35, 1.1)), top + V((x * .8, -.02, .06)), top + V((x * .8, .14, -.03)), BC + V((x * 1.4 + .05, -.16, .84))], 2), .05, YEL, 4, name="men")
for dy in (0, .1):                                                                             # はし＝赤く塗った角材
    beam(top + V((-.42, dy, -.12)), top + V((.86, dy, .22)), .05, .055, RED, name="hashi")
bx(top.x + .42, top.x + .48, top.y, FY + .01, top.z + .08, top.z + .13, METAL)
lathe([(.2, 0), (.2, .05)], WHITE, 10, BC + V((-.48, -.24, .92)), (50, -14, 0), name="naruto")
ring(BC + V((-.48, -.29, .95)), .08, .022, RED, 8, 4)
ball(BC + V((.52, -.2, .9)), .17, WHITE, 1, (1, .8, .7))
ball(BC + V((.52, -.3, .94)), .11, ORG, 1)
for x in (-1.25, -.71):                                                                         # 看板を下から受ける金具
    beam((x, FY + .01, 3.60), (x, FY - .24, 3.64), .06, .05, METAL)
# 2階の出窓：鼻の長い人の影
B0, B1, BZ0, BZ1, BY = .64, 1.96, 3.66, 4.58, -.47
bx(B0 - .05, B1 + .05, BY - .05, FY + .01, BZ0 - .09, BZ0, BROWN_D, .012, name="demado")
for x in (B0 + .12, B1 - .12):
    slab([(FY + .01, BZ0 - .30), (FY + .01, BZ0 - .07), (BY + .02, BZ0 - .07), (BY + .02, BZ0 - .13)], x - .035, x + .035, BROWN, name="demado")
for x in (B0, B1 - .07):
    bx(x, x + .07, BY, BY + .07, BZ0 - .02, BZ1 + .04, BROWN, name="demado")
    bx(x, x + .07, FY - .06, FY + .01, BZ0 - .02, BZ1 + .16, BROWN, name="demado")
bx(B0, B1, BY - .01, BY + .06, BZ1 - .02, BZ1 + .06, BROWN, name="demado")
bx(B0 + .07, B1 - .07, BY, BY + .06, BZ0 - .01, BZ0 + .05, BROWN, name="demado")
lattice(B0 + .07, B1 - .07, BZ0 + .05, BZ1 - .02, TIMB, 3, 2, BY + .03, .030)
bx(B0 + .07, B1 - .07, FY - .035, FY - .015, BZ0, BZ1 + .1, GLOW, name="shoji")
for x in (B0 + .022, B1 - .042):
    bx(x, x + .02, BY + .06, FY - .05, BZ0, BZ1, GLOW, name="shoji")
    bx(x - .012, x + .032, BY + .05, FY - .04, 4.10, 4.14, TIMB, name="shoji")
loft([[(x, BY - .13, BZ1 + .05), (x, BY - .13, BZ1 + .11), (x, FY + .01, BZ1 + .30), (x, FY + .01, BZ1 + .24)] for x in (B0 - .10, B1 + .10)], RED_D, name="koyane")
for i in range(7):
    x = B0 - .04 + i * (B1 - B0 + .08) / 6
    loft([[(x + .045 * c, y, z + .045 * s) for c, s in ((1, 0), (.6, .9), (-.6, .9), (-1, 0))] for y, z in ((BY - .16, BZ1 + .10), (FY, BZ1 + .295))], RED, name="koyane")
prism([(x * 1.02, z * 1.02) for x, z in ((-.32, 0), (-.3, .3), (-.06, .4), (-.06, .47), (-.17, .53), (-.38, .73), (-.35, .79), (-.17, .70), (-.05, .77), (-.05, .84), (.05, .84), (.05, .77), (.15, .72), (.21, .6), (.17, .5), (.06, .47), (.06, .4), (.3, .3), (.32, 0))], .012, NAVY, (1.34, FY - .10, BZ0 - .005), name="kage")
for q, (x, y, z, a) in enumerate(((1.98, WY, 2.36, 4), (-1.95, FY, 3.86, -6))):                 # はがれたしっくい。下の木ずりが見える
    prism([(-.2, -.12), (.02, -.17), (.2, -.08), (.16, .06), (.22, .15), (-.02, .19), (-.12, .1), (-.23, .08)], .012, BROWN_D, (x, y - .004, z), (0, a, 0), name="hage")
    for h in (-.08, 0, .08):
        bx(x - .14, x + .13, y - .02, y, z + h - .025, z + h + .025, TIMB, name="hage")
# 湯気の管：壁から出て、下屋の先をかわして上がる。湯気＝針金に刺した綿
PXX, PYY = 2.02, -1.09
tube([(PXX, WY + .02, 1.95), (PXX, -.30, 1.95), (PXX, -.45, 2.06), (PXX, -.50, 2.18), (PXX, -.98, 2.55), (PXX, PYY, 2.72), (PXX, PYY, 3.60)], .10, METAL, 7, name="kan")
lathe([(.17, 0), (.17, .1)], METAL, 8, (PXX, WY, 1.95), (90, 0, 0), name="kan")
for z in (2.90, 3.42):
    lathe([(.13, 0), (.13, .06)], METAL, 8, (PXX, PYY, z), name="kan")
beam((PXX, -.30, 2.02), (PXX, -.06, 2.68), .04, .04, BROWN_D)
beam((PXX, PYY + .06, 2.93), (PXX, -.80, 2.93), .05, .05, METAL)
for i in range(3):
    a = i * 2.1
    bx(PXX - .01 + .09 * math.cos(a), PXX + .01 + .09 * math.cos(a), PYY - .01 + .09 * math.sin(a), PYY + .01 + .09 * math.sin(a), 3.55, 3.74, METAL)
lathe([(.21, 0), (.02, .13)], METAL, 8, (PXX, PYY, 3.72), name="kan")
wi = curve([(PXX, PYY, 3.82), (PXX + .12, PYY, 4.08), (PXX - .04, PYY - .01, 4.38), (PXX + .14, PYY, 4.80)], 3)
tube(wi, .014, NAVY, 3, name="harigane")
for k, r in ((2, .13), (4, .17), (6, .22), (9, .16)):
    ball(wi[k], r, WHITE, 1, (1.2, .8, .85), (k * 20, 0, k * 33), name="wata")
    ball(wi[k] + V((r * .8, .02, r * .35)), r * .6, WHITE, 1, (1.1, .8, .9), (k * 9, 0, k * 13), name="wata")

# ---- 土間（通りぬけ）：横の壁、天井、配膳口、品書き
TY0, TY1 = WY + .06, 1.45
HO = (.60, 1.30, 1.00, 1.80)
for s in (-1, 1):
    a = bx(s * .83, s * .87, TY0, TY1, 0, 2.55, PLY, name="ply")
    b = bx(s * .815, s * .835, TY0, TY1 - .02, 1.0, 2.52, CREAM, name="kabe")
    if s < 0:
        for o, m in ((a, PLY), (b, CREAM)):
            cut(o, bx(-2, 2, *HO, m))
    n = 6
    w = (TY1 - .06 - TY0) / n
    for i in range(n):
        bx(s * (.808 - .006 * (i % 2)), s * .835, TY0 + i * w + .004, TY0 + (i + 1) * w - .004, .0, 1.0, (TIMB, BROWN, TIMB, TIMB, BROWN, TIMB)[(i + (s > 0) * 2) % 6], name="koshi")
    bx(s * .80, s * .84, TY0, TY1 - .06, .97, 1.03, BROWN_D, name="koshi")
    bx(s * .79, s * .87, TY1 - .08, TY1, 0, 2.60, BROWN, .012, name="waku")
bx(-.88, .88, TY0, TY1 + .01, 2.52, 2.56, PLY2, name="tenjo")
bx(-.87, .87, TY1 - .08, TY1, 2.50, 2.60, BROWN, .012, name="waku")
bx(-.84, .84, .92, 1.0, 2.44, 2.53, BROWN, name="hari")
tube([(0, .96, 2.46), (0, .96, 2.42)], .012, NAVY, 4, name="sen")
lathe([(.15, 0), (.05, .07), (.03, .09)], TEAL_D, 8, (0, .96, 2.375), name="kasa")
ball((0, .96, 2.37), .055, GLOW, 1, name="tama")
# 配膳口：台板と、奥の浅い箱（寸胴、丼、湯気）
bx(-.90, -.782, HO[0] - .05, HO[1] + .05, .955, 1.0, TIMB, name="dai")
for y in (HO[0] - .03, HO[1]):
    bx(-.85, -.80, y, y + .03, HO[2], HO[3] + .03, BROWN_D, name="waku")
bx(-.85, -.80, HO[0] - .03, HO[1] + .03, HO[3], HO[3] + .04, BROWN_D, name="waku")
bx(-1.52, -.84, .52, 1.38, .92, .96, PLY2, name="hako")
bx(-1.52, -.84, .52, 1.38, 1.95, 1.99, PLY2, name="hako")
bx(-1.52, -1.48, .52, 1.38, .95, 1.96, PLY, name="hako")
for y in (.52, 1.34):
    bx(-1.49, -.86, y, y + .04, .95, 1.96, PLY, name="hako")
bx(-1.485, -1.47, .58, 1.32, 1.0, 1.92, CREAM_D, name="hako")
bx(-1.475, -1.455, .70, 1.20, 1.48, 1.86, GLOW, name="hako")
bx(-1.46, -1.445, .93, .97, 1.46, 1.88, BROWN, name="hako")
for x in (-1.46, -.96):
    for y in (.58, 1.30):
        bx(x - .03, x + .03, y - .03, y + .03, 0, .94, TIMB, name="ashi")
lathe([(.19, 0), (.20, .03), (.20, .40), (.215, .40), (.215, .43)], METAL, 10, (-1.18, .86, .955), name="zundo")
lathe([(.17, 0), (.17, .02)], ORG, 10, (-1.18, .86, 1.375), name="zundo")
for s in (-1, 1):
    ring((-1.18 + s * .21, .86, 1.24), .05, .014, METAL, 6, 4, axis="z")
beam((-1.13, .83, 1.30), (-1.02, .72, 1.72), .025, .02, TIMB)
wi = [(-1.24, .90, 1.38), (-1.20, .92, 1.58), (-1.28, .90, 1.82)]
tube(wi, .010, NAVY, 3, name="harigane")
ball((-1.24, .97, 1.60), .10, WHITE, 1, (1, .9, .8), (20, 10, 30), name="wata")
soft(ball(wi[2], .14, WHITE, 2, (1, 1, .75), name="wata"), 60)
for i in range(4):
    lathe([(.045, 0), (.09, .055), (.10, .075)], (WHITE, RED, WHITE, RED)[i], 8, (-.98, 1.18, .955 + i * .05), name="donburi")
# 品書き：絵だけの札3枚
for i, (y, m) in enumerate(((.70, YEL), (.98, WHITE), (1.26, YEL))):
    bx(.803, .82, y - .11, y + .11, 1.48 + .02 * (i % 2), 1.86 + .02 * (i % 2), m, name="fuda")
    z = 1.62 + .02 * (i % 2)
    e = lambda pts, c, d=.0: move(prism(pts, .014, c, name="fuda"), (.799 - d, y, z), (0, 0, 90))
    if i == 0:
        e([(-.08, .06), (.08, .06), (.05, -.03), (-.05, -.03)], RED)
        for q in (-.04, 0, .04):
            e([(q - .008, .06), (q + .008, .06), (q + .008, .15), (q - .008, .15)], ORG)
    elif i == 1:
        for q in (-.05, .04, .13):
            e([(-.07, q), (.07, q), (.045, q + .05), (0, q + .065), (-.045, q + .05)], ORG)
    else:
        e([(-.04, -.06), (.04, -.06), (.04, .08), (.015, .13), (.015, .18), (-.015, .18), (-.015, .13), (-.04, .08)], GREEN)

# ---- 店先：長いす、岡持ち、ビールの箱、のぼり、丸ポスト
bx(-2.02, -1.0, -.74, -.42, .40, .46, TIMB, .015, name="isu")
for x in (-1.90, -1.12):
    bx(x - .04, x + .04, -.71, -.45, 0, .41, BROWN, name="isu")
bx(-1.90, -1.12, -.60, -.56, .14, .20, BROWN, name="isu")
bx(-1.92, -1.50, -.71, -.44, .455, .93, METAL, .015, name="okamochi")
bx(-1.88, -1.54, -.722, -.70, .5, .86, WHITE, name="okamochi")
disc((-1.71, -.715, .68), .09, .02, RED, 8, name="okamochi")
tube([(-1.90, -.575, .92), (-1.90, -.575, 1.13), (-1.52, -.575, 1.13), (-1.52, -.575, .92)], .022, BROWN, 5, name="okamochi")
for z in (0, .27):
    s = z * .15
    bx(1.10 - s, 1.56 - s, -.60, -.24, z, z + .272, YEL, .015, name="biru")
    bx(1.15 - s, 1.51 - s, -.612, -.58, z + .15, z + .22, NAVY, name="biru")
for i in range(4):
    lathe([(.045, 0), (.045, .16), (.02, .24), (.022, .28)], (BROWN, GREEN)[i % 2], 6, (1.18 + (i % 2) * .2, -.50 + (i // 2) * .16, .53), name="biru")
NX, NY = -2.12, -1.10                                                                           # のぼり
box((NX, NY, .055), (.24, .24, .11), METAL, .02, name="nobori")
tube([(NX, NY, .08), (NX, NY, 2.46)], .018, TIMB, 6, name="nobori")
beam((NX - .02, NY, 2.38), (NX + .46, NY, 2.38), .025, .025, TIMB, name="nobori")
wv = [(.0, .82), (.03, 1.1), (-.02, 1.45), (.02, 1.85), (0, 2.12), (0, 2.37)]
loft([[(NX + .025, NY + d - .008, z), (NX + .235, NY - d * .8 - .008, z + .004), (NX + .445, NY + d - .008, z), (NX + .445, NY + d + .008, z), (NX + .235, NY - d * .8 + .008, z + .004), (NX + .025, NY + d + .008, z)] for d, z in wv], RED, name="nobori")
for s in (-1, 1):
    y = NY + s * .014
    prism([(-.13, .0), (.13, .0), (.10, -.10), (.05, -.15), (-.05, -.15), (-.10, -.10)], .04, WHITE, (NX + .235, y, 1.62), name="nobori")
    for q in (-.06, 0, .06):
        prism([(q - .014, 0), (q + .014, 0), (q + .018, .17), (q - .010, .17)], .034, YEL, (NX + .235, y, 1.64), name="nobori")
    prism([(-.15, -.02), (.15, -.02), (.15, .02), (-.15, .02)], .05, WHITE, (NX + .235, y - .008, 2.20), name="nobori")
    prism([(-.15, -.02), (.15, -.02), (.15, .02), (-.15, .02)], .05, WHITE, (NX + .235, y - .008, 1.02), name="nobori")
QX, QY = 2.42, -1.02                                                                            # 丸ポスト
lathe([(.20, 0), (.20, .09), (.175, .12), (.175, .95), (.19, .97), (.19, 1.02), (.175, 1.04), (.175, 1.10), (.23, 1.13), (.225, 1.18), (.17, 1.27), (.07, 1.33), (.03, 1.345)], RED, 10, (QX, QY, 0), name="posuto")
bx(QX - .09, QX + .09, QY - .185, QY - .15, 1.045, 1.085, NAVY, name="posuto")
bx(QX - .075, QX + .075, QY - .182, QY - .15, .42, .74, RED_D, name="posuto")
bx(QX + .035, QX + .055, QY - .19, QY - .17, .56, .60, YEL, name="posuto")
kugiri("chuka")

# ============================================================ 3. 床屋（右）  x 2.3 .. 7：平たい看板建築に、くぼんだ戸と出窓
X0, X1 = 2.3, 7
DC = (2.62, 3.52, -.1, 2.35)                                                                    # 戸のくぼみ
BA = (4.10, 6.36, -.34, .90, 2.36)                                                              # 出窓 x0 x1 y z0 z1
E1, E2 = (3.1, 3.95, 3.56, 4.06), (5.2, 6.05, 3.56, 4.06)
ar = [(4.6 + 1.25 * math.cos(t), 4.54 + .42 * math.sin(t)) for t in [math.pi * i / 6 for i in range(7)]]
# 右のはしは、塗るのをやめた所（色の板のふちがぎざぎざ、地のベニヤが出る）
pol = [(X0, 0), (6.72, 0), (6.9, .3), (6.70, .6), (6.86, 1.0), (6.72, 1.4), (6.95, 1.9), (7, 2.4), (7, 4.36), (6.3, 4.36), (6.3, 4.54)] + ar[1:-1] + [(2.9, 4.54), (2.9, 4.36), (X0, 4.36)]
IN = (BA[0] + .08, BA[1] - .08, .90, 2.34)
a, b = prism(pol, .035, TEAL, (0, .0175, 0), name="kabe"), prism(pol, .03, PLY, (0, .05, 0), name="ply")
for o, m in ((a, TEAL), (b, PLY)):
    for l, r, z0, z1 in (DC, IN, E1, E2):
        cut(o, bx(l, r, -1, 1, z0, z1, m))
bx(X1 - .4, X1, .02, .066, 0, 2.6, PLY, name="ply")
# 付け柱と、2段の軒蛇腹
for x in (X0, 6.46):
    bx(x + .0, x + .22, -.13, .01, .30, 4.06, TEAL_D, .014, name="hashira")
    bx(x + .05, x + .17, -.145, -.10, .55, 2.75, TEAL, name="hashira")
    bx(x + .05, x + .17, -.145, -.10, 3.20, 3.95, TEAL, name="hashira")
    bx(x - .02, x + .24, -.17, .02, 0, .32, WHITE, .02, name="hashira")
    bx(x - .02, x + .24, -.17, .02, 4.03, 4.18, WHITE, .02, name="hashira")
    bx(x - .01, x + .23, -.15, .01, 2.90, 3.10, WHITE, .015, name="hashira")
bx(X0 - .02, X1 - .02, -.155, .02, 4.17, 4.245, WHITE, name="jabara")
bx(X0 - .05, X1 + .03, -.225, .02, 4.235, 4.31, WHITE, name="jabara")
for i in range(17):                                                                             # 蛇腹の下の歯
    x = 2.62 + i * .235
    bx(x, x + .10, -.125, .0, 4.10, 4.18, CREAM_D if i % 6 == 4 else WHITE, name="jabara")
bx(2.52, 6.46, -.08, .0, 2.98, 3.07, WHITE, name="obi")
for a, b, s in ((X0, 2.92, 0), (2.88, 3.35, 1), (5.85, 6.32, 1), (6.28, X1, 0)):                 # 段々のふち
    bx(a, b, -.09, .1, 4.33 + .19 * s, 4.42 + .19 * s, WHITE, name="fuchi")
tube([(x, .0, z + .02) for x, z in ar], .065, WHITE, 6, name="fuchi")
for x in (2.9, 6.3):
    bx(x - .04, x + .04, -.09, .1, 4.36, 4.59, WHITE, name="fuchi")
prism([(3.45, 4.36), (5.75, 4.36), (5.6, 4.62), (5.2, 4.80), (4.6, 4.87), (4.0, 4.80), (3.6, 4.62)], .03, TEAL_D, (0, -.01, 0), name="kagami")
# 戸のくぼみ：横に青と白のタイル、床はそのまま踏み段
RY = .45


def tile_wall(x, face):
    """市松のタイル。1枚の板の面を色分け。face は向き（±1）。"""
    bm = bmesh.new()
    ys, zs = [.0, .215, .43], [.05 + .285 * i for i in range(9)]
    v = [[bm.verts.new((x, y, z)) for z in zs] for y in ys]
    for i in range(2):
        for j in range(8):
            bm.faces.new((v[i][j], v[i + 1][j], v[i + 1][j + 1], v[i][j + 1]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.03)
    o = obj(bm, WHITE, "tairu")
    paint(o, BLUE, lambda p, n: abs(n.x) > .9 and (int(p.y / .215) + int((p.z - .05) / .285)) % 2 == 0)
    paint(o, CREAM_D, lambda p, n: abs(n.x) > .9 and p.y > .215 and 1.20 < p.z < 1.47)
    return o


for x, f in ((DC[0] - .012, 1), (DC[1] + .012, -1)):
    tile_wall(x, f)
    bx(x - .05 * f, x - .012 * f, .05, RY + .05, 0, 2.42, PLY, name="ply")
bx(DC[0] - .05, DC[1] + .05, .02, RY + .05, 2.33, 2.38, CREAM, name="tenjo")
bx(DC[0] - .06, DC[1] + .06, RY + .02, RY + .055, 0, 2.42, PLY2, name="ply")
for a, b in ((DC[0] - .10, DC[0] + .0), (DC[1] - .0, DC[1] + .10)):
    bx(a, b, -.09, .03, .05, 2.45, WHITE, .012, name="waku")
bx(DC[0] - .14, DC[1] + .14, -.12, .03, 2.35, 2.47, WHITE, .015, name="waku")
bx(DC[0] - .06, DC[1] + .10, -.46, RY + .03, 0, .06, METAL, .015, name="fumidan")
bx(DC[0] + .12, DC[1] - .12, -.38, -.05, .055, .078, RED_D, name="matto")
bx(DC[0], DC[1], RY - .04, RY + .03, .05, 2.35, BROWN, name="to")
DM = (DC[0] + DC[1]) / 2
prism([(DM - .30, .95), (DM + .30, .95), (DM + .30, 1.9), (DM + .16, 2.05), (DM - .16, 2.05), (DM - .30, 1.9)], .02, NAVY, (0, RY - .046, 0), name="to")
for k in ((-.21, -.11, .22, .12), (-.03, .01, .28, .24)):
    prism([(DM + k[0], 1.05), (DM + k[1], 1.05), (DM + k[2], 1.88), (DM + k[3], 1.88)], .012, BLUE, (0, RY - .057, 0), name="to")
bx(DM - .34, DM + .34, RY - .065, RY - .03, .24, .72, TIMB, name="to")
beam((DM + .37, RY - .11, .95), (DM + .37, RY - .11, 1.3), .035, .035, YEL)
for z in (.97, 1.28):
    beam((DM + .37, RY - .11, z), (DM + .37, RY, z), .03, .03, YEL)
beam((DM - .16, RY, 2.24), (DM - .16, RY - .14, 2.24), .02, .02, METAL)                          # 鈴
lathe([(.065, 0), (.045, .06), (.015, .08)], YEL, 8, (DM - .16, RY - .13, 2.15), name="suzu")
ball((DM, .16, 2.30), .07, GLOW, 1, name="tama")
# 出窓：台、タイル、窓台、柱、庇。中は奥行 0.75 m の浅い箱
x0, x1, by = BA[0], BA[1], BA[2]
bx(x0, x1, by, .01, .08, .82, TEAL_D, name="demado")
bx(x0 - .01, x1 + .01, by - .02, .01, 0, .10, NAVY, name="demado")
n = 8
w = (x1 - x0) / n
for r in range(2):
    for i in range(n):
        if (i, r) == (6, 0):                                                                    # 1枚抜けて、紺の下地が見える
            bx(x0 + i * w + .03, x0 + (i + 1) * w - .03, by - .010, by + .01, .16, .42, NAVY, name="tairu")
            continue
        box((x0 + (i + .5) * w, by - .012, .285 + r * .345), (w - .02, .045, .325), BLUE if (i + r) % 5 == 2 else WHITE, 0, (0, 4 if (i, r) == (3, 1) else 0, 0), name="tairu")
for x in (x0, x1):
    for r in range(2):
        bx(x - .015, x + .015, by + .02, -.02, .13 + r * .345, .45 + r * .345, BLUE if r == (x == x1) else WHITE, name="tairu")
bx(x0 - .07, x1 + .07, by - .09, .01, .82, .90, WHITE, .018, name="madodai")
bx(x0 - .08, x1 + .08, by - .11, .01, 2.36, 2.47, WHITE, .018, name="hisashi")
bx(x0 - .04, x1 + .04, by - .06, .01, 2.46, 2.53, TEAL_D, name="hisashi")
MX = 5.16
for x in (x0, x1 - .08):
    bx(x, x + .08, by, by + .08, .88, 2.38, WHITE, name="waku")
    bx(x, x + .08, -.06, .02, .88, 2.38, WHITE, name="waku")
    bx(x + .02, x + .06, by + .07, -.05, 2.02, 2.07, WHITE, name="waku")
bx(MX - .04, MX + .04, by, by + .08, .88, 2.38, WHITE, name="waku")
bx(x0 + .07, x1 - .07, by + .015, by + .06, 2.02, 2.07, WHITE, name="waku")
for x in (4.45, 4.80, 5.56, 5.92):
    bx(x - .015, x + .015, by + .02, by + .05, 2.06, 2.37, WHITE, name="waku")
bx(IN[0] - .05, IN[1] + .05, .40, .44, .84, 2.42, PLY2, name="hako")                             # 中の箱
bx(IN[0] - .02, IN[1] + .02, .375, .405, .90, 2.36, NAVY, name="oku")
bx(IN[0] - .05, IN[1] + .05, .03, .42, .84, .905, PLY, name="hako")
bx(IN[0] - .05, IN[1] + .05, .03, .42, 2.34, 2.40, PLY, name="hako")
for s, x in ((1, IN[0]), (-1, IN[1])):
    bx(x - .05 * s, x - .01 * s, .05, .43, .86, 2.39, PLY, name="hako")
    bx(x - .015 * s, x + .005 * s, .02, .38, .90, 2.35, TEAL_D, name="hako")
bx(IN[0], IN[1], .345, .38, .90, 1.34, TEAL, name="oku")
bx(IN[0], IN[1], .33, .38, 1.33, 1.38, CREAM_D, name="oku")
disc((4.80, .378, 1.78), .27, .02, BLUE_L, 12, name="kagami")                                    # 丸鏡
ring((4.80, .355, 1.78), .27, .035, WHITE, 12, 5)
prism([(4.66, 1.62), (4.72, 1.62), (4.92, 1.94), (4.86, 1.94)], .012, WHITE, (0, .352, 0), name="kagami")
for i, (m, h) in enumerate(((GREEN, .15), (RED, .11), (YEL, .17), (WHITE, .12))):                # びんの棚
    lathe([(.035, 0), (.035, h * .65), (.015, h * .8), (.015, h)], m, 6, (4.30 + i * .11, .30, 1.375), name="bin")
bx(4.22, 5.06, .24, .36, 1.345, 1.38, WHITE, name="tana")
CX = 5.62                                                                                       # 床屋の椅子
lathe([(.17, 0), (.15, .03), (.06, .06), (.06, .26)], METAL, 8, (CX, .10, .90), name="isu")
bx(CX - .23, CX + .23, -.12, .28, 1.14, 1.26, RED, .025, name="isu")
box((CX, .27, 1.53), (.44, .10, .54), RED, .025, (-8, 0, 0), name="isu")
box((CX, .30, 1.90), (.26, .08, .17), RED_D, .02, (-8, 0, 0), name="isu")
beam((CX, .29, 1.78), (CX, .30, 1.88), .05, .04, METAL)
for s in (-1, 1):
    bx(CX + s * .27 - .035, CX + s * .27 + .035, -.10, .22, 1.40, 1.46, WHITE, name="isu")
    bx(CX + s * .27 - .02, CX + s * .27 + .02, .0, .05, 1.18, 1.42, METAL, name="isu")
    beam((CX + s * .20, .02, 1.20), (CX + s * .29, .02, 1.20), .04, .03, METAL)
bx(CX - .14, CX + .14, -.20, -.10, .99, 1.02, METAL, name="isu")
beam((CX, .06, 1.0), (CX, -.14, 1.0), .06, .03, METAL)
tube([(5.50, .10, 2.36), (5.50, .10, 2.26)], .012, NAVY, 4, name="sen")
ball((5.50, .10, 2.22), .085, GLOW, 1, name="tama")
n = 4                                                                                           # 左だけ、下半分のカーテン
w = (MX - .04 - x0 - .08) / n
for i in range(n):
    x = x0 + .08 + i * w
    loft([[(x, by + .05, z), (x + w * .5, by + .085, z), (x + w, by + .05, z), (x + w, by + .065, z), (x + w * .5, by + .10, z), (x, by + .065, z)] for z in (.905 + .015 * (i % 2), 1.36)], CREAM if i % 2 else WHITE, name="katen")
beam((x0 + .06, by + .06, 1.365), (MX, by + .06, 1.365), .025, .025, YEL)
for x, m, s, st in ((4.62, RED, 1, 1.30), (6.10, YEL, 2, .90)):                                  # かつらを着けた風船の頭
    y, z = by + .20, 1.62 if s == 1 else 1.30
    ball((x, y, z), .15, CREAM, 1, (.9, .75, 1.15), name="atama")
    lathe([(.05, 0), (.03, z - .10 - st)], CREAM, 6, (x, y + .01, st), name="atama")
    lathe([(.09, 0), (.09, .03)], BROWN, 8, (x, y + .01, st - (.0 if s == 2 else .02)), name="atama")
    ball((x, y, z + .14), .19, m, 1, (1.05, .85, .55 + .15 * s), name="katsura")
    for q in (-.13, .13):
        ball((x + q, y, z - .02), .08, m, 1, (.8, .9, 1.5), name="katsura")
bx(4.45, 4.79, by + .12, by + .28, 1.26, 1.30, WHITE, name="tana")                               # 赤い頭の小棚
for x in (4.47, 4.77):
    bx(x - .012, x + .012, by + .18, by + .21, .90, 1.27, METAL, name="tana")
awning(3.98, 6.42, 2.96, 2.63, -.95, 8, RED, WHITE, .17)
# 三色の棒
PX, PY, n, hN = 3.80, -.24, 12, 6
po = loft([[(PX + .125 * math.cos(2 * math.pi * i / n + .40 * j), PY + .125 * math.sin(2 * math.pi * i / n + .40 * j), 1.12 + .168 * j) for i in range(n)] for j in range(hN + 1)], WHITE, name="sign")
po.data.materials.append(RED)
po.data.materials.append(BLUE)
for p in po.data.polygons:
    if len(p.vertices) == 4:
        k = sorted({v % n for v in p.vertices})
        p.material_index = (1, 1, 0, 2, 2, 0)[(k[0] if k[1] - k[0] == 1 else n - 1) % 6]
for z in (1.0, 2.12):
    lathe([(.16, 0), (.16, .12)], METAL, 10, (PX, PY, z), name="sign")
ball((PX, PY, 2.3), .13, GLOW, 1, name="sign")
lathe([(.05, 0), (.13, .12)], METAL, 8, (PX, PY, .89), name="sign")
for z in (1.06, 2.18):
    beam((PX, PY, z), (PX, .02, z), .07, .07, METAL)
# 2階＝顔：まぶた（日よけ）の下がった目と、大きなひげの看板
for k, (a, b, c, d) in enumerate((E1, E2)):
    frame(a, b, c, d, WHITE, .07, -.09, .01)
    bx(a, b, -.018, .01, c, d, GLOW, name="mado")
    for i in range(2 + k * 2):
        box(((a + b) / 2, -.035, d - .045 - .08 * i), (b - a, .012, .085), CREAM, 0, (25, 0, 0), name="mabuta")
    ball(((a + b) / 2 + .1, -.02, c + .15), .13, NAVY, 1, (1, .25, 1), name="hitomi")
mu = [(0, .16), (.16, .26), (.42, .24), (.66, .06), (.86, .02), (1.0, .16), (1.12, .26), (1.1, .06), (.92, -.16), (.62, -.24), (.3, -.2), (0, -.06)]
prism([(x * .92, z * .9) for x, z in mu + [(-x, z) for x, z in mu[::-1][1:-1]]], .13, NAVY, (4.575, -.18, 3.27), (0, -2, 0), name="hige")
for x in (4.2, 4.95):
    beam((x, 0, 3.31), (x, -.15, 3.31), .06, .06, METAL)
# 屋根の上の、はさみの看板
SC = V((4.6, -.05, 5.16))
for s in (-1, 1):
    y = SC.y + s * .024
    prism([(-.07, 0), (.07, 0), (.075, .5), (.0, .78), (-.06, .5)], .046, METAL, (SC.x, y, SC.z - .02), (0, s * 24, 0), .008, name="hasami")
    beam((SC.x, y, SC.z + .03), (SC.x - s * .17, y, SC.z - .24), .046, .11, RED, name="hasami")
    ring((SC.x - s * .27, y, SC.z - .36), .17, .045, RED, 10, 5)
ball(SC + V((0, -.06, 0)), .06, YEL, 1)
beam((SC.x, .03, 4.6), (SC.x, .03, SC.z), .06, .06, TIMB)
# 袖看板：くしの絵
SX, SY0, SY1, SZ0, SZ1 = 6.57, -.80, -.24, 2.98, 3.86
bx(SX - .06, SX + .06, SY0, SY1, SZ0, SZ1, TEAL_D, .018, name="sode")
for s in (-1, 1):
    bx(SX + s * .055, SX + s * .068, SY0 + .05, SY1 - .05, SZ0 + .05, SZ1 - .05, WHITE, name="sode")
    y = (SY0 + SY1) / 2
    bx(SX + s * .06, SX + s * .085, y - .16, y - .09, SZ0 + .15, SZ1 - .15, RED, name="kushi")
    for i in range(7):
        z = SZ0 + .15 + i * .087
        bx(SX + s * .06, SX + s * .083, y - .10, y + .16 - .03 * (i == 4), z, z + (.055 if i in (0, 6) else .04), RED, name="kushi")
for z in (3.16, 3.68):
    beam((SX, SY1 - .02, z), (SX, -.10, z), .05, .05, METAL)
# 植木鉢と、タオル干し
for x, y, m, s in ((4.42, -.66, RED, 1.0), (4.86, -.70, YEL, .88)):
    lathe([(.12 * s, 0), (.18 * s, .28 * s), (.2 * s, .28 * s), (.2 * s, .34 * s)], ORG, 8, (x, y, 0), name="hachi")
    ball((x, y, .46 * s), .21 * s, GREEN, 1, (1, 1, .9), name="hachi")
    for q in range(4):
        ball((x + .15 * s * math.cos(q * 1.6 - 2), y + .15 * s * math.sin(q * 1.6 - 2), (.56 + .04 * (q % 2)) * s), .055, m, 1, name="hachi")
for x in (5.62, 6.24):
    for s in (-1, 1):
        beam((x, -.72 + s * .16, .003), (x, -.72, 1.06), .03, .03, METAL, name="hoshi")
    beam((x, -.80, .50), (x, -.64, .50), .025, .025, METAL, name="hoshi")
tube([(5.56, -.72, 1.05), (6.30, -.72, 1.05)], .018, METAL, 5, name="hoshi")
tube([(5.60, -.80, .50), (6.26, -.80, .50)], .012, METAL, 4, name="hoshi")
for i, (m, h, g) in enumerate(((WHITE, .52, .40), (BLUE_L, .44, .50), (WHITE, .50, .36), (RED, .42, .46))):
    x = 5.68 + i * .145
    a, b, t = 1.05 - h, 1.05 - g, .022
    sec = [(-.765, a), (-.742, 1.045), (-.72, 1.064), (-.698, 1.045), (-.675, b), (-.655, b), (-.672, 1.06), (-.72, 1.108), (-.768, 1.06), (-.787, a)]
    slab(sec, x - .062, x + .062, m, name="taoru")


# ============================================================ 電柱と、電球のつらなり
EX, EY = 6.72, -.98
lathe([(.13, 0), (.12, 2.0), (.09, 6.08)], BROWN, 8, (EX, EY, 0), name="denchu")
lathe([(.2, 0), (.25, .34), (.23, .34)], YEL, 10, (EX, EY, 0), name="denchu")                      # 根もと＝バケツに立てて石こうで固めた
lathe([(.22, 0), (.10, .03)], WHITE, 9, (EX, EY, .335), name="denchu")
for z, w in ((5.75, .52), (5.4, .4)):
    beam((EX - w, EY - .1, z), (EX + .24, EY - .1, z), .07, .08, TIMB, name="denchu")
    for x in (EX - w + .06, EX - w * .45, EX + .16):
        lathe([(.05, 0), (.035, .12)], WHITE, 5, (x, EY - .1, z + .035), name="denchu")
for i in range(5):                                                                              # 足場のくぎ
    s = 1 if i % 2 else -1
    beam((EX, EY, 1.9 + i * .42), (EX + s * .24, EY, 1.9 + i * .42), .03, .03, METAL, name="denchu")
lathe([(.19, 0), (.19, .5), (.1, .56)], METAL, 9, (EX - .26, EY + .02, 4.5), name="denchu")
beam((EX, EY, 4.7), (EX - .2, EY, 4.7), .08, .08, METAL)
tube(curve([(EX, EY, 4.0), (EX - .3, EY - .08, 4.22), (EX - .62, EY - .12, 4.06)], 3), .028, METAL, 4, name="denchu")
lathe([(.22, 0), (.06, .13), (.04, .18)], TEAL, 8, (EX - .62, EY - .12, 3.9), name="kasa")
ball((EX - .62, EY - .12, 3.9), .09, GLOW, 1, name="tama")
wire((EX - .46, EY - .1, 5.87), (PK[0] + .02, -.86, PK[1] + .02), .35)
wire((EX - .34, EY - .1, 5.52), (2.44, -.80, 4.76), .20)
BP = [(-6.9, -1.21, 3.0), (-2.30, -1.22, 3.20), (2.30, -1.22, 3.20), (EX, EY - .1, 3.22)]
beam((-6.9, 0, 3.0), (-6.9, -1.24, 3.0), .05, .05, TIMB)
for x in (-2.30, 2.30):
    beam((x, -.10, 3.18), (x, -1.24, 3.18), .055, .055, TIMB)
    beam((x, -.16, 2.90), (x, -.62, 3.17), .04, .04, METAL)
k = 0
for (a, b), s, f0 in zip(zip(BP, BP[1:]), (.24, .16, .30), (.5, .36, .5)):
    f = wire(a, b, s)
    for i in range(6):
        p = f((i + f0) / 6)
        if k != 8:                                                                              # 1つ無くて、1つ切れている
            lathe([(.028, -.06), (.028, .01)], NAVY, 4, p, name="tama")
            lathe([(.03, -.2), (.075, -.13), (.03, -.05)], METAL if k == 13 else GLOW, 5, p, name="tama")
        k += 1
kugiri("tokoya")

# ============================================================ 4. うしろと右の横：書割の裏、種明かし
D2 = D + .065                                                                                   # 八百屋の箱の背
# ---- 骨と板
panels(-6.92, -2.42, 2.66, 4.46, .065, [WA], h=1.8)
for x in (-6.90, -4.72, -3.55, -2.52):
    post(x, 4.9, 2.6)
rail(-6.92, -2.44, 3.12)
rail(-6.92, -2.44, 4.50, BROWN)
beam((-3.50, .17, 3.15), (-2.56, .17, 4.45), .05, .09, BROWN, name="sujikai")
panels(-6.94, -2.34, .0, 2.58, D2, h=1.8)
for x in (-6.90, -5.60, -4.05, -2.42):
    post(x, 2.58, 0, D2 - .005)
rail(-6.94, -2.38, 1.30, BROWN, D2 + .07)
G2 = FY + .068                                                                                  # 中華の2階の裏
panels(-2.28, 2.28, 2.90, 4.72, G2, [W2], w=.912)
for x, z in ((-2.20, 4.72), (-.72, 5.35), (.36, 5.72), (2.12, 4.76)):
    post(x, z, 2.85, G2)
rail(-2.28, 2.28, 4.78, BROWN, G2 + .06)
rail(-2.28, 2.28, 3.30, None, G2 + .06)
beam((-.66, G2 + .10, 3.36), (.30, G2 + .10, 4.72), .05, .09, BROWN, name="sujikai")
WB = WY + .08                                                                                   # 中華の1階の裏
panels(.90, 2.28, 0, 2.82, WB, w=.70)
panels(-2.28, -1.54, 0, 2.82, WB, w=.74)
for x in (.98, 2.22, -2.22, -1.60):
    post(x, 2.82, 0, WB)
rail(.92, 2.28, 1.42, BROWN, WB + .07)
for y in (.98, 1.39):                                                                           # 土間の横壁の骨（右は裏から丸見え）
    bx(.865, .945, y - .04, y + .04, 0, 2.54, TIMB, name="hashira")
beam((.90, 1.36, .25), (.90, .56, 2.35), .05, .08, BROWN, name="sujikai")
beam((.86, 1.41, 2.50), (2.22, .54, 2.62), .06, .08, TIMB, name="sujikai")
BX = (IN[0] - .05, IN[1] + .05, .84, 2.42)                                                      # 床屋の裏
panels(3.60, 6.88, 0, 4.30, .065, [BX, E2, (E1[0], E1[1], E1[2], E1[3])], w=.82, h=2.15)
panels(2.32, 3.60, 2.42, 4.30, .065, [E1], w=.64)
for x, z0, z1 in ((2.36, 0, 4.36), (3.66, 0, 4.50), (4.60, 2.42, 4.90), (5.80, 2.42, 4.52), (6.82, 0, 4.36)):
    post(x, z1, z0)
rail(2.33, 6.88, 2.62)
rail(2.33, 6.88, 4.24, BROWN)
bx(BX[0] - .02, BX[1] + .02, .05, .48, .76, .84, TIMB, name="uke")
for x in (4.30, 6.20):
    beam((x, .42, .80), (x, .08, .30), .07, .07, BROWN, name="uke")
rail(BX[0] - .02, BX[1] + .02, 1.60, BROWN, .43)
beam((4.66, .17, 2.68), (5.74, .17, 4.18), .05, .09, BROWN, name="sujikai")
# 人形（つっかい）：壁の高い所から、床の角材の先へ。砂袋の重り
for i, (x, y0, z, y) in enumerate(((-7.16, .30, 4.2, 2.35), (-4.65, D2 + .04, 2.5, 2.48), (-2.24, G2 + .06, 4.6, 2.38), (2.30, .10, 4.3, 2.42), (4.90, .13, 3.9, 2.35), (6.74, .13, 3.8, 2.40))):
    ya = D2 - .02 if x == -4.65 else 1.60 if i == 0 else .50 if i == 2 else .08
    beam((x, ya, .05), (x, y + .07, .05), .10, .10, TIMB, .012, name="ningyo")
    beam((x, y0, z), (x, y - .05, .1), .09, .09, TIMB, .012, name="ningyo")
    if i > 2:
        zz = z * .42
        beam((x + .06, .46 if i == 4 else .12, zz), (x + .06, y0 + (y - .05 - y0) * (1 - zz / z) + .03, zz), .05, .10, BROWN, name="ningyo")
    sx = -7.08 if i == 0 else x
    sandbag((sx, y - .28, .1), 85 + i * 9 - 4 * (i == 0), CREAM_D if i % 3 == 1 else None)
    if i % 2:
        sandbag((sx + .03, y - .36, .28), 70)
bx(-7.20, -6.93, .24, .36, 4.02, 4.22, TIMB, name="uke")
# 塗りのためしと、向きの印
for x, y, z, w, h, m, r in ((-6.1, D2 + .012, 2.05, .5, .30, GREEN, 6), (-5.93, D2 + .012, 1.86, .4, .13, GREEN, -4), (1.62, WB + .012, 2.25, .5, .34, RED, 3), (1.52, WB + .012, 1.98, .34, .14, RED, -8), (6.3, .078, 3.25, .7, .28, TEAL, 4)):
    prism([(-w / 2, -h / 2), (w * .3, -h / 2), (w * .42, -h * .2), (w * .55, -h * .1), (w * .4, h * .15), (w * .5, h / 2), (-w * .4, h / 2), (-w * .55, h * .1)], .018, m, (x, y, z), (0, r, 0), name="tameshi")
YA = [(-.05, -.22), (.05, -.22), (.05, .03), (.14, .03), (0, .24), (-.14, .03), (-.05, .03)]
for x, y, z, a in ((-4.95, D2 + .012, 2.05, -3), (4.05, .078, 3.05, 0)):
    prism(YA, .020, RED, (x, y, z), (0, a, 0), name="shirushi")
prism([(-.10, -.09), (.10, -.09), (0, .10)], .020, NAVY, (-3.00, D2 + .012, 2.12), (0, 5, 0), name="shirushi")
disc((5.55, .457, 2.02), .11, .020, NAVY, 10, name="shirushi")
bx(3.92, 4.10, .066, .088, 2.02, 2.20, NAVY, name="shirushi")
# ---- 影の正体（左）：棒にモップと、赤い布
MX0 = -5.36
bx(MX0 - .23, MX0 + .23, .06, .5, 2.59, 2.65, BROWN, name="mop")
tube([(MX0, .32, 2.62), (MX0, .32, 3.98)], .022, TIMB, 6, name="mop")
lathe([(.12, 0), (.12, .06)], RED, 8, (MX0, .32, 3.92), name="mop")
for i in range(9):
    a = i * math.pi / 4.5
    d = V((math.cos(a), math.sin(a) * .6, 0))
    c0 = V((MX0, .32, 3.94))
    tube([c0, c0 + d * .2 + V((0, 0, .04)), c0 + d * .28 + V((0, 0, -.18)), c0 + d * (.25 + .03 * (i % 2)) + V((0, 0, -.38 - .06 * (i % 3)))], .06, CREAM, 3, name="mop")
prism([(-.34, 0), (-.32, .32), (-.08, .44), (.08, .44), (.32, .32), (.34, 0)], .1, RED, (MX0, .32, 3.10), name="mop")
# 夕明かりの正体：床から立てた作業灯
SX0, SYY = -4.98, 2.08
for i in range(3):
    a = i * 2.094 + .5
    beam((SX0, SYY, .62), (SX0 + .24 * math.cos(a), SYY + .24 * math.sin(a), .01), .03, .03, NAVY, name="dai")
tube([(SX0, SYY, .55), (SX0, SYY, 3.42)], .022, METAL, 5, name="dai")
lathe([(.04, 0), (.04, .10)], NAVY, 6, (SX0, SYY, 1.6), name="dai")
beam((SX0 + .14, SYY + .18, 3.24), (-5.78, 1.02, 3.60), .04, .04, METAL, name="dai")
lathe([(.05, 0), (.05, .12)], RED, 6, (SX0, SYY, 3.28), name="dai")
box((SX0 + .16, SYY + .20, 3.14), (.10, .10, .20), CREAM, 0, name="dai")                         # つり合いの重り
lamp((-5.80, 1.0, 3.62), (-5.80, .06, 3.70), 1.25)
# 影の正体（右）：ほうきの柄に、やかんと軍手。1階の屋根裏の板の上
YX, YY, Z0 = 1.34, .20, 2.86
bx(YX - .20, YX + .20, YY - .14, YY + .14, Z0, Z0 + .06, TIMB, name="yakan")
tube([(YX, YY, Z0 + .03), (YX, YY, 4.18)], .025, TIMB, 6, name="yakan")
lathe([(.14, 0), (.21, .08), (.2, .18), (.13, .27), (.05, .28), (.05, .34), (.02, .35)], YEL, 9, (YX, YY, 4.10), name="yakan")
tube([(YX - .16, YY, 4.20), (YX - .30, YY, 4.28), (YX - .38, YY, 4.40)], [.05, .035, .028], YEL, 6, name="yakan")
tube(curve([(YX - .14, YY, 4.28), (YX - .14, YY, 4.50), (YX + .14, YY, 4.50), (YX + .14, YY, 4.28)], 2), .018, NAVY, 4, name="yakan")
beam((YX - .34, YY, 3.90), (YX + .34, YY, 3.92), .04, .04, TIMB, name="yakan")
prism([(-.3, 0), (-.3, .3), (-.08, .4), (.08, .4), (.3, .3), (.3, 0)], .08, BLUE, (YX, YY, 3.54), name="yakan")
for x in (YX - .36, YX + .36):
    ball((x, YY, 3.88), .075, WHITE, 1, (.7, .7, 1.2), name="yakan")
lamp((1.98, .22, 3.42), (1.5, -.12, 3.95), .9)
beam((1.99, .22, 3.40), (2.10, .02, 3.34), .035, .035, METAL)
for x, a in ((3.50, 4.05), (5.62, 4.05)):                                                       # 床屋の2つの目の灯
    lamp((x, .50, 3.62), (x, .06, 3.80), .8)
    beam((x + .02, .50, 3.58), (x + .02, .14, 3.36), .03, .03, METAL)
rail(2.33, 6.88, 3.34)
# 黒い線は、ぜんぶ床の巻き枠へ
RX, RYY = 3.25, 1.95
lathe([(.21, 0), (.21, .03), (.11, .04), (.11, .15), (.21, .16), (.21, .19)], ORG, 10, (RX, RYY, .02), (0, 0, 0), name="makiwaku")
lathe([(.16, 0), (.16, .10)], NAVY, 9, (RX, RYY, .065), name="makiwaku")
bx(RX - .13, RX + .13, RYY - .14, RYY + .14, 0, .03, NAVY, name="makiwaku")
cable([(-5.0, 2.10, 3.30), (-4.96, 2.13, 1.6), (-4.90, 2.16, .5), (-4.75, 2.18, .06), (-4.55, 2.20, .032), (-3.2, 2.42, .032), (-1.0, 2.30, .032), (1.2, 2.42, .032), (RX - .10, RYY + .05, .10)], 2)
cable([(1.99, .24, 3.40), (2.12, .36, 3.05), (2.18, .60, 2.70), (2.14, .62, .6), (2.18, .72, .07), (2.30, .9, .032), (2.7, 1.5, .032), (RX - .05, RYY - .05, .10)], 2)
cable([(5.62, .52, 3.58), (4.6, .20, 3.40), (3.60, .52, 3.50), (3.56, .55, 2.4), (3.58, .60, .6), (3.52, .80, .07), (3.4, 1.2, .032), (RX, RYY, .10)], 2)
# めんの正体：2階の裏に掛けたホースの巻きと、つなぎ口
for i in range(2):
    ring((-1.55, G2 + .07 + i * .075, 3.56), .27 - .02 * (i % 2), .038, YEL, 10, 4)
beam((-1.55, G2, 3.80), (-1.55, G2 + .24, 3.84), .07, .07, BROWN)
tube(curve([(-1.29, G2 + .08, 3.60), (-1.26, G2 + .09, 4.0), (-1.15, G2 + .08, 4.35), (-1.10, FY - .02, 4.58)], 3), .038, YEL, 4, name="hosu")
tube(curve([(-1.80, G2 + .12, 3.44), (-1.90, .20, 2.98), (-1.90, .50, 2.90), (-1.88, .60, 2.4), (-1.90, .62, 1.62)], 2), .038, YEL, 5, name="hosu")
lathe([(.035, -.2), (.055, -.12), (.055, 0)], TEAL, 7, (-1.90, .62, 1.66), name="hosu")
# はしご：1階の屋根裏の板へ立てかける
LX = 1.60
for s in (-.2, .2):
    beam((LX + s, 1.655, .016), (LX + s, .32, 3.42), .05, .08, YEL, name="hashigo")
for i in range(9):
    t = (i + .8) / 9.6
    beam((LX - .2, 1.655 - 1.335 * t, 3.41 * t), (LX + .2, 1.655 - 1.335 * t, 3.41 * t), .04, .04, METAL, name="hashigo")
# すいかの正体：塗る前のビーチボールの箱、塗りかけの大玉、ペンキ
crate(-6.80, -5.45, 1.80, 2.42, .006, 0, PLY)
for x, y, z, r in ((-6.44, 2.10, .30, 10), (-5.82, 2.10, .30, 70), (-6.14, 2.11, .72, 130)):
    globe((x, y, z), .27, BEACH, (20, r, r))
lathe([(.2, 0), (.17, .1), (.17, .3), (.22, .42)], METAL, 9, (-3.5, 2.02, 0), name="taru")
globe((-3.5, 2.02, .78), .42, lambda i, j: SUIKA(i, j) if i in (6, 7, 8, 9, 10, 11) else BEACH(i, j), (0, 12, 255))
for x, y, m in ((-2.96, 2.26, GREEN), (-2.78, 1.92, NAVY)):
    lathe([(.13, 0), (.13, .27), (.14, .27), (.14, .3)], METAL, 9, (x, y, 0), name="penki")
    lathe([(.115, 0), (.115, .02)], m, 9, (x, y, .29), name="penki")
    prism([(-.05, .28), (.06, .28), (.07, .16), (.02, .19), (0, .1), (-.05, .17)], .016, m, (x, y + .13, 0), name="penki")
beam((-2.96, 2.24, .24), (-3.04, 2.38, .58), .035, .035, TIMB)
# 作業台：ペンキ、水筒、湯のみ、丸めた布
bx(3.62, 4.58, 1.36, 1.88, .70, .75, TIMB, .012, name="sagyo")
for x in (3.70, 4.50):
    for y in (1.42, 1.82):
        bx(x - .035, x + .035, y - .035, y + .035, 0, .71, BROWN, name="sagyo")
bx(3.66, 4.54, 1.42, 1.82, .24, .28, PLY2, name="sagyo")
for x, y, z, m in ((3.82, 1.55, .745, TEAL), (4.06, 1.70, .275, RED)):
    lathe([(.11, 0), (.11, .22), (.12, .22), (.12, .245)], METAL, 8, (x, y, z), name="penki")
    lathe([(.095, 0), (.095, .02)], m, 8, (x, y, z + .235), name="penki")
lathe([(.07, 0), (.07, .20), (.05, .235), (.05, .30), (.045, .30)], RED, 8, (4.38, 1.56, .745), name="suito")
lathe([(.072, 0), (.072, .06)], WHITE, 8, (4.38, 1.56, .82), name="suito")
for x, y in ((4.20, 1.48), (4.12, 1.66)):
    lathe([(.03, 0), (.04, .07)], BLUE_L, 7, (x, y, .745), name="yunomi")
tube([(3.74, 1.73, .82), (4.44, 1.76, .82)], .075, CREAM, 6, name="nuno")
for i, (y, z) in enumerate(((.66, .121), (.895, .121), (.78, .303))):                             # 丸めた幕と箱馬
    tube([(5.10 + .1 * i, y, z), (6.50 + .06 * i, y, z)], .12, (RED, CREAM, BLUE)[i], 8, name="maku")
bx(5.55, 6.10, 1.30, 1.80, 0, .5, PLY, .015, name="hakouma")
bx(5.55, 6.10, 1.29, 1.81, .22, .28, TIMB, name="hakouma")
# ---- 右の横：塗りかけの板（緑 → 白い下塗り → 素のベニヤに、窓の下書き）
bx(6.90, 6.94, .04, 1.05, 0, 4.0, PLY, name="yokoita")
bx(6.83, 6.91, .97, 1.05, 0, 4.0, TIMB, name="hashira")
ZZ = [(.60, 0), (.68, .35), (.58, .7), (.66, 1.1), (.55, 1.6), (.67, 2.0), (.57, 2.5), (.64, 3.0), (.52, 3.5), (.58, 4.0)]
slab([(.045, 0)] + ZZ + [(.045, 4.0)], 6.93, 6.952, WHITE, name="nuri")
slab([(.04, 0.0)] + [(y - .20 - .04 * (i % 3), z) for i, (y, z) in enumerate(ZZ)] + [(.04, 4.0)], 6.94, 6.966, TEAL, name="nuri")
for a, b, c, d in ((.74, .98, 1.55, 1.57), (.74, .98, 2.25, 2.27), (.74, .76, 1.55, 2.27), (.96, .98, 1.55, 2.27), (.85, .87, 1.55, 2.27), (.74, .98, 1.90, 1.92)):
    bx(6.93, 6.950, a, b, c, d, NAVY, name="shitagaki")
for y, z in ((.80, 1.36), (.94, 1.30), (.87, 1.42)):
    lathe([(.055, 0), (.055, .02)], RED, 6, (6.932, y, z), (0, 90, 0), name="hana")
    lathe([(.02, 0), (.02, .03)], YEL, 5, (6.932, y, z), (0, 90, 0), name="hana")
bx(6.90, 6.94, .04, 1.05, 3.99, 4.03, TIMB, name="yokoita")
# 脚立：上に塗料の皿とローラー
for y in (.52, 1.00):
    beam((7.23, y, .003), (7.13, y, 1.46), .035, .045, YEL, name="kyatatsu")
    beam((6.99, y, .003), (7.09, y, 1.46), .03, .035, METAL, name="kyatatsu")
for i in range(4):
    z = .30 + i * .30
    bx(7.19 - z * .069 - .03, 7.24 - z * .069 + .0, .52, 1.0, z, z + .03, YEL, name="kyatatsu")
bx(7.02, 7.20, .47, 1.05, 1.44, 1.49, YEL, .01, name="kyatatsu")
box((7.11, .66, 1.505), (.16, .26, .05), METAL, 0, name="sara")
box((7.11, .66, 1.52), (.13, .22, .03), TEAL, 0, name="sara")
tube([(7.04, .90, 1.518), (7.18, .90, 1.518)], .035, TEAL, 7, name="rora")
beam((7.11, .90, 1.52), (7.13, 1.12, 1.56), .025, .025, RED, name="rora")

# ============================================================ 当たり 28（中心、幅・奥行・高さ）
XB = lambda x0, x1, y0, y1, z0, z1: hit(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0))
XB(-6.84, -2.58, -1.25, -.60, 0, .64)                                                           # 前の台とバケツ
XB(-6.84, -2.40, -.60, .72, 0, 1.22)                                                            # 中・奥の台と帳場
XB(-7.00, -2.30, D - .02, D2 + .10, 0, 2.62)                                                    # 八百屋の奥
XB(-7.18, -6.92, .03, D2 + .02, 0, 2.62)                                                        # 左の横
XB(-2.42, -2.28, -.10, D2, 0, 2.62)                                                             # 八百屋と中華の仕切り
XB(-7.00, 2.30, -.19, .15, 2.82, 4.80)                                                          # 2階
XB(-7.30, -6.98, -.60, -.16, 0, .92)                                                            # 左の木箱
XB(-2.30, -.80, -.14, .50, 0, 2.82)                                                             # 中華の左
XB(.80, 2.60, -.14, .50, 0, 2.82)                                                               # 中華の右と、床屋の左の柱
XB(-1.52, -.80, .50, 1.45, 0, 2.55)                                                             # 配膳口の箱
XB(.80, .94, .50, 1.45, 0, 2.55)                                                                # 土間の右の壁
XB(-2.02, -1.00, -.75, -.42, 0, .92)                                                            # 長いすと岡持ち
XB(1.08, 1.58, -.62, -.23, 0, .62)                                                              # ビールの箱
XB(2.22, 2.62, -1.22, -.82, 0, 1.34)                                                            # ポスト
XB(2.30, 3.54, -.15, .15, 2.42, 4.35)                                                           # 床屋の戸の上
XB(2.56, 3.60, .41, .56, 0, 2.42)                                                               # 床屋の戸
XB(3.52, 7.00, -.14, .46, 0, 4.35)                                                              # 床屋の壁と中の箱
XB(3.64, 6.42, -.38, -.10, 0, 2.52)                                                             # 出窓と三色の棒
XB(5.56, 6.30, -.88, -.56, 0, 1.10)                                                             # タオル干し
XB(EX - .13, EX + .13, EY - .13, EY + .13, 0, 6.0)                                              # 電柱
for x, y in ((-2.24, .50), (2.30, .50), (4.90, .46), (6.74, .10)):                              # 人形
    XB(x - .08, x + .10, y, 2.45, 0, 1.2)
hit((LX, 1.10, 1.45), (.46, .10, 3.1), (math.degrees(math.atan2(1.335, 3.41)), 0, 0))           # はしご
XB(-7.20, -2.66, 1.74, 2.46, 0, 1.0)                                                            # 裏の箱、大玉、ペンキ
XB(3.60, 4.60, 1.35, 1.89, 0, .86)                                                              # 作業台
XB(6.88, 7.14, .04, 1.08, 0, 4.0)                                                               # 右の横と脚立
kugiri("ura")


def chiratsuki(eps=.0045, out=.0058, times=4):
    """同じ向きの面が 5 mm 未満で重なってちらつく所を探し、小さい方の部品の面を 6 mm 手前へ出す。"""
    from mathutils.bvhtree import BVHTree
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    size = []
    for o in obs:
        c = [[v.co[i] for v in o.data.vertices] for i in range(3)]
        size.append(sum((max(q) - min(q)) for q in c))
    for t in range(times):
        vs, fs, own = [], [], []
        for k, o in enumerate(obs):
            b = len(vs)
            vs += [v.co.copy() for v in o.data.vertices]
            o.data.calc_loop_triangles()
            for q in o.data.loop_triangles:
                fs.append(tuple(b + i for i in q.vertices))
                own.append(k)
        tree, todo = BVHTree.FromPolygons(vs, fs), {}
        for i, f in enumerate(fs):
            a, b, c = [vs[k] for k in f]
            n = (b - a).cross(c - a)
            if n.length < 4e-4:
                continue
            n.normalize()
            for u, v in ((1 / 3, 1 / 3), (.15, .15), (.7, .15), (.15, .7), (.45, .45), (.1, .45), (.45, .1), (.04, .04), (.92, .04), (.04, .92)):
                p = a + (b - a) * u + (c - a) * v
                if n.z < -.9 and p.z < .02:
                    continue
                for q, m, j, d in tree.find_nearest_range(p, eps):
                    if own[j] != own[i] and m.dot(n) > .999 and ((q - p) - n * (q - p).dot(n)).length < 2e-4 and tree.ray_cast(p + n * (eps + .001), n, .05)[0] is None:
                        k = i if (size[own[i]], own[i]) < (size[own[j]], own[j]) else j
                        o = own[k]
                        e = todo.setdefault((o, tuple(round(x, 2) for x in n), round(p.dot(n), 2)), (n.copy(), vs[fs[k][0]].dot(n)))
        for (o, _, _), (n, h) in todo.items():
            for v in obs[o].data.vertices:
                if abs(v.co.dot(n) - h) < .0012:
                    v.co += n * out
        print("ちらつき", t, len(todo))
        if not todo:
            break


chiratsuki()
with open(os.path.join(HERE, "atari.txt"), "w", encoding="utf-8", newline="\n") as fp:
    g = lambda v: "%.2f" % (v if abs(v) > .004 else 0)
    for c, s, r in ATARI:
        fp.write('["box", Vector3(%s, %s, %s), Vector3(%s, %s, %s)%s]\n' % (g(c[0]), g(c[2]), g(-c[1]), g(s[0]), g(s[2]), g(s[1]), ", Vector3(%s, %s, %s)" % (g(r[0]), g(r[2]), g(-r[1])) if r else ""))
print("当たり", len(ATARI), " 内わけ", KAZU, sum(k for _, k in KAZU))
save(HERE, "bl_shoten")
