"""事務所の正面の壁（両面）。 python dougu/bl.py sha_omote/build_sha_omote.py
単位 m、-Y が正面（広場）、+Y が中、床は z = 0、原点は正面の壁のまん中の床。
高さ 2.75 より上へ出る部品は、最後に名前をまとめて ue_ にする（ゲームがそこだけ消せるように）。"""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
R = random.Random(7)
rnd = R.uniform
S, C, PI = math.sin, math.cos, math.pi

P1, P2, P3 = mat("shikkui", "#E6D9BB", .85), mat("shikkui_furui", "#D3C29C", .9), mat("shikkui_naka", "#EDE2C6", .85)
P4, P5, P6 = mat("aomidori", "#4E8288", .55), mat("aomidori_koi", "#3A666D", .6), mat("zouge", "#F4EDDA", .7)
P7, P8, P9 = mat("ki", "#9A6B3F"), mat("ki_koi", "#6E4C33"), mat("ki_akarui", "#C7A06B")
P10, P11 = mat("aka", "#97392B", .7), mat("renga", "#B4664A", .9)
P12, P13, P14 = mat("tetsu", "#40474D", .5), mat("gin", "#AAB2B6", .45), mat("karashi", "#DDAE45", .55)
P18, P22, P24 = mat("kaijuu", "#6FA84E", .8), mat("ishi", "#ABA595", .9), mat("ao", "#5A7DB2", .5)
TSUTA = mat("tsuta", "#4F7C46", .8)
HI = mat("hi_akari", "#FFE0A0", .5, emit=1.6)
GL = mat("garasu", "#BFD8E4", .1)

SEC = []


def sec(name):
    SEC.append([name, len(bpy.context.scene.objects)])


# ================================================================ 形の道具
def bx(x0, x1, y0, y1, z0, z1, m, b=0, rot=(0, 0, 0), name="b"):
    return box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), m, b, rot, name=name)


def plate(poly, y, th, m, name="ita", bevel=0):
    """(x, z) の形の板。前の面が y、厚みは奥へ th。"""
    return prism(poly, th, m, (0, y + th / 2, 0), name=name, bevel=bevel)


def disc(x, y, z, r, th, m, n=12, name="maru"):
    """正面向きの円盤。前の面が y。"""
    return lathe([(r, 0), (r, th)], m, n, (x, y + th, z), (90, 0, 0), name=name)


def ring(x, y, z, r0, r1, th, m, n=16, name="wa", a0=0, a1=360):
    """正面向きの輪（前の面が y）。a0-a1 で切り取った弧も。"""
    full = a1 - a0 >= 360
    bm = bmesh.new()
    k = n if full else n + 1
    rs = []
    for i in range(k):
        a = math.radians(a0 + (a1 - a0) * i / n)
        rs.append([bm.verts.new((x + q * C(a), yy, z + q * S(a))) for q, yy in ((r0, y), (r1, y), (r1, y + th), (r0, y + th))])
    for i in range(n):
        a, b = rs[i], rs[(i + 1) % k]
        for j in range(4):
            bm.faces.new((a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]))
    if not full:
        bm.faces.new(rs[0])
        bm.faces.new(rs[-1])
    return obj(bm, m, name)


def sheet(front, back, m, name="nuno"):
    """点の升目 2 枚（表と裏）から、厚みのある布を作る。"""
    bm = bmesh.new()
    ni, nj = len(front), len(front[0])
    A = [[bm.verts.new(p) for p in r] for r in front]
    B = [[bm.verts.new(p) for p in r] for r in back]
    for i in range(ni - 1):
        for j in range(nj - 1):
            bm.faces.new((A[i][j], A[i + 1][j], A[i + 1][j + 1], A[i][j + 1]))
            bm.faces.new((B[i][j], B[i][j + 1], B[i + 1][j + 1], B[i + 1][j]))
    e = [(i, 0) for i in range(ni)] + [(ni - 1, j) for j in range(1, nj)] + [(i, nj - 1) for i in range(ni - 2, -1, -1)] + [(0, j) for j in range(nj - 2, 0, -1)]
    for (i, j), (k, q) in zip(e, e[1:] + e[:1]):
        bm.faces.new((A[i][j], B[i][j], B[k][q], A[k][q]))
    return obj(bm, m, name)


def frame(x0, x1, z0, z1, w, y0, y1, m, b=0, name="waku", wt=None, wb=None):
    """開き x0..x1・z0..z1 のまわりに、幅 w の額。"""
    wt, wb = wt or w, wb or w
    bx(x0 - w, x1 + w, y0, y1, z1, z1 + wt, m, b, name=name)
    bx(x0 - w, x1 + w, y0, y1, z0 - wb, z0, m, b, name=name)
    bx(x0 - w, x0, y0, y1, z0, z1, m, b, name=name)
    bx(x1, x1 + w, y0, y1, z0, z1, m, b, name=name)


def pane(poly, y):
    o = plate(poly, y, .01, GL, "garasu")
    return o


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def star(cx, cz, r, k=.42, n=5, a=90):
    return [(cx + (r if i % 2 == 0 else r * k) * C(math.radians(a + 180 / n * i)), cz + (r if i % 2 == 0 else r * k) * S(math.radians(a + 180 / n * i))) for i in range(2 * n)]


def ngon(cx, cz, rx, rz=None, n=12, a=0):
    rz = rz or rx
    return [(cx + rx * C(2 * PI * (i + .5) / n + a), cz + rz * S(2 * PI * (i + .5) / n + a)) for i in range(n)]


KATA = [(.02, .40), (.15, .29), (.19, .04), (.44, .09), (.62, 0), (.84, .13), (1, .17), (.95, .48), (.82, .56), (.86, .79), (.66, .98), (.49, .87), (.31, 1), (.22, .73), (.06, .68)]


def jag(x0, x1, z0, z1, fx=0, fz=0, sw=0):
    """はがれた漆喰の、ふぞろいな形（裏返し・縦横の入れかえで使い回す）。"""
    q = [(b, a) if sw else (a, b) for a, b in KATA]
    return [(x0 + (x1 - x0) * (1 - a if fx else a), z0 + (z1 - z0) * (1 - b if fz else b)) for a, b in q]


def inside(p, poly):
    c = False
    for (x0, z0), (x1, z1) in zip(poly, poly[1:] + poly[:1]):
        if (z0 > p[1]) != (z1 > p[1]) and p[0] < (x1 - x0) * (p[1] - z0) / (z1 - z0) + x0:
            c = not c
    return c


def wall(x0, x1, z0, z1, holes, y0=-.12, y1=.12, name="kabe"):
    """穴のあいた壁を1つの立体で。holes = (x0, x1, z0, z1)。穴の内側の面も張る。"""
    xs = sorted({x0, x1, *[min(max(h[i], x0), x1) for h in holes for i in (0, 1)]})
    zs = sorted({z0, z1, *[min(max(h[i], z0), z1) for h in holes for i in (2, 3)]})
    solid = lambda i, j: 0 <= i < len(xs) - 1 and 0 <= j < len(zs) - 1 and not any(
        h[0] <= (xs[i] + xs[i + 1]) / 2 <= h[1] and h[2] <= (zs[j] + zs[j + 1]) / 2 <= h[3] for h in holes)
    bm, V_ = bmesh.new(), {}
    v = lambda i, y, j: V_.setdefault((i, y, j), None) or V_.__setitem__((i, y, j), bm.verts.new((xs[i], y, zs[j]))) or V_[(i, y, j)]
    for i in range(len(xs) - 1):
        for j in range(len(zs) - 1):
            if not solid(i, j):
                continue
            for y in (y0, y1):
                bm.faces.new((v(i, y, j), v(i + 1, y, j), v(i + 1, y, j + 1), v(i, y, j + 1)))
            for di, dj, a, b in ((-1, 0, (i, j), (i, j + 1)), (1, 0, (i + 1, j), (i + 1, j + 1)), (0, -1, (i, j), (i + 1, j)), (0, 1, (i, j + 1), (i + 1, j + 1))):
                if not solid(i + di, j + dj):
                    bm.faces.new((v(a[0], y0, a[1]), v(b[0], y0, b[1]), v(b[0], y1, b[1]), v(a[0], y1, a[1])))
    o = obj(bm, P1, name)
    return paint(o, P3, lambda c, n: c.y > y1 - .001)


def hage(w, poly):
    """漆喰のはがれ：本当に 3.5 cm 彫って、奥にれんがを見せる。"""
    cut(w, prism(poly, .10, P2, (0, -.135, 0)))
    x0, x1 = min(p[0] for p in poly), max(p[0] for p in poly)
    z0, z1 = min(p[1] for p in poly), max(p[1] for p in poly)
    row, z = 0, z0
    while z < z1:
        x = x0 - .23 + .115 * (row % 2)
        while x < x1:
            pts = [(x + a * .2, z + b * .07) for a in (.1, .5, .9) for b in (.2, .8)]
            if sum(inside(p, poly) for p in pts) >= 2 and R.random() > .025:
                bx(x, x + .2, -.108 + rnd(-.004, .006), -.075, z, z + .072, P11, name="renga")
            x += .213
        z += .084
        row += 1


# ================================================================ 壁
sec("壁と腰")
WIN = [(-5.95, -4.75), (-3.8, -2.6), (2.6, 3.8), (4.75, 5.95)]
WZ0, WZ1 = 3.55, 4.60
UK, DE = (-6.35, -4.95, 1.20, 2.25), (2.70, 4.85, 1.20, 2.25)
wl = wall(-7.12, -2.18, 0, 2.75, [UK])
wr = wall(2.18, 7.12, 0, 2.75, [DE])
wu = wall(-7.12, 7.12, 2.75, 6.50, [(a, b, WZ0, WZ1) for a, b in WIN] + [(-2.18, 2.18, 2.74, 2.80)])
hage(wu, jag(1.20, 2.12, 3.24, 3.93))
hage(wu, jag(-6.58, -6.10, 4.98, 5.78, 1, 0, 1))
hage(wu, jag(3.96, 4.56, 3.98, 4.62, 1, 1))
hage(wr, jag(4.95, 5.23, 1.24, 2.12, 0, 1, 1))
plate([(6.10, 5.28), (6.34, 5.18), (6.58, 5.24), (6.57, 5.62), (6.44, 5.66), (6.46, 5.92), (6.14, 5.96), (6.18, 5.60), (6.08, 5.56)], -.128, .02, P2, "nurinaoshi")    # こてで塗り直したあと
# 入口の木の枠（手あかで明るくなった所つき）
for s in (-1, 1):
    a, b = sorted((s * 2.15, s * 2.20))
    bx(a, b, -.135, .15, 0, 2.745, P7, name="waki")
bx(-2.24, 2.24, -.14, .155, 2.751, 2.835, P7, name="kamoi")

# 腰：石の地覆、青緑のれんが、見切り
KOSHI = [(-6.62, -4.62), (2.45, 6.62)]
for a, b in KOSHI:
    x = a
    while x < b - .05:                                                  # 地覆は石を並べる
        w = min(rnd(.62, .95), b - x)
        w = b - x if b - x - w < .3 else w
        bx(x + .004, x + w - .004, -.18 - rnd(0, .008), -.10, 0, .165, P22, .012, name="jifuku")
        x += w
    bx(a, b, -.128, -.10, .16, 1.135, P5, name="meji")
    for r in range(7):
        z = .172 + r * .137
        x = a - .17 * (r % 2) - rnd(0, .05)
        while x < b - .02:
            w = .34 + rnd(-.05, .04)
            p, q = max(x, a) + .006, min(x + w, b) - .006
            if q - p > .05 and not (a > 0 and 2.66 < (p + q) / 2 < 4.88 and z > .98) and not (a > 0 and 2.62 < p < 4.90 and z > .97):
                k = R.random()
                if k > .04:
                    bx(p, q, -.142 - rnd(0, .012), -.115, z, z + .125, P5 if k < .13 else P4, name="koshi")
                else:                                                   # 欠けて、中の赤いれんがが見える
                    bx(p, q, -.134, -.115, z, z + .125, P11, name="koshi")
            x += w + .004
    for p, q in ([(a, b)] if a < 0 else [(a, 2.60), (4.95, b)]):
        bx(p, q, -.17, -.10, 1.13, 1.20, P6, .012, name="mikiri")
bx(-4.70, -2.42, -.128, -.10, 0, 1.135, P5, name="meji")               # 戸の後ろ（見えないので板だけ）

# ================================================================ 柱型
sec("柱型と蛇腹")


def reel(x, y, z, r, th, m, hole, hub, n=16, k=5, both=False, a0=0):
    """フィルムのリールの印。前の面が y。"""
    disc(x, y, z, r, th, m, n, "reel")
    ys = [(y - .012, .02)] + ([(y + th - .008, .02)] if both else [])
    for yy, t in ys:
        for i in range(k):
            a = 2 * PI * i / k + a0
            disc(x + r * .58 * C(a), yy, z + r * .58 * S(a), r * .23, t, hole, 7, "reel")
        disc(x, yy, z, r * .16, t, hub, 6, "reel")


for s in (-1, 1):
    X = lambda a, b: sorted((s * a, s * b))
    # 両端の太い柱型：横へ 8 cm まわりこむ。まん中に、くぼみのある帯
    for z0, z1 in ((.25, 2.75), (2.75, 6.14)):
        a, b = X(6.62, 7.17)
        bx(a, b, -.22, .118, z0, z1, P6, name="hashira")
        for p, q in ((6.62, 6.74), (7.08, 7.185)):
            a, b = X(p, q)
            bx(a, b, -.26, -.20 if q < 7 else .118, z0, z1, P6, .012, name="hashira")
    a, b = X(6.59, 7.23)
    bx(a, b, -.29, .118, 0, .25, P22, .02, name="dai")
    bx(a, b, -.275, .118, .25, .33, P6, .012, name="dai")
    for z0, z1, d in ((2.60, 2.745, 0), (5.96, 6.14, .015)):
        a, b = X(6.60 - d, 7.215 + d)
        bx(a, b, -.28 - d, .118, z0, z1, P6, .015, name="atama")
    for z0, z1 in ((1.32, 1.40), (3.30, 3.38), (4.98, 5.06)):           # 帯の間をつなぐ横木
        a, b = X(6.70, 7.10)
        bx(a, b, -.25, -.20, z0, z1, P6, name="hashira")
    reel(s * 6.91, -.262, 5.50, .245, .05, P14, P12, P12, 14)
    # 入口の両わき
    a, b = X(2.17, 2.45)
    bx(a, b, -.20, -.10, .25, 2.745, P6, .012, name="hashira")
    bx(a, b, -.20, -.10, 2.745, 2.93, P6, 0, name="hashira")
    a, b = X(2.14, 2.48) if s > 0 else X(2.17, 2.48)
    bx(max(a, 2.155) if s > 0 else a, b if s > 0 else min(b, -2.155), -.235, -.10, 0, .26, P22, .015, name="dai")
    a, b = X(2.165, 2.47)
    bx(a, b, -.225, -.10, 2.50, 2.56, P6, .01, name="atama")
    a, b = X(2.17, 2.45)
    bx(a, b, -.17, -.10, 3.17, 4.66, P6, .012, name="hashira")
    a, b = X(2.13, 2.49)
    bx(a, b, -.20, -.10, 4.64, 4.74, P6, .012, name="atama")
    a, b = X(2.14, 2.48)
    bx(a, b, -.195, -.10, 3.17, 3.27, P6, .012, name="atama")

# 胴蛇腹（1階と2階の間の帯）
for z0, z1, d, x, m in ((2.92, 2.965, .235, 7.192, P6), (2.965, 3.115, .276, 7.196, P5), (3.115, 3.18, .30, 7.205, P5)):
    bx(-x, x, -d, -.10, z0, z1, m, .01 if m is P5 else 0, name="doujabara")
    for s in (-1, 1):
        a, b = sorted((s * 7.10, s * x))
        bx(a, b, -.11, .118, z0, z1, m, name="doujabara")
bx(-7.19, 7.19, -.285, -.10, 3.175, 3.195, P6, name="doujabara")
# 軒蛇腹 3 段と、歯飾り
for z0, z1, d, x in ((6.14, 6.245, .22, 7.24), (6.245, 6.365, .235, 7.25), (6.365, 6.50, .40, 7.34)):
    bx(-x, x, -d, -.10, z0, z1, P6, .012 if d > .3 else 0, name="nokijabara")
    for s in (-1, 1):
        a, b = sorted((s * 7.10, s * x))
        bx(a, b, -.11, .118, z0, z1, P6, name="nokijabara")
bx(-7.32, 7.32, -.355, -.10, 6.325, 6.372, P4, name="nokijabara")
for i in range(71):
    x = -7.2 + .206 * i
    if i == 51:
        continue
    bx(x - .05, x + .05, -.335, -.22, 6.235, 6.335, P1, 0, (0, 8 if i == 52 else 0, 0), name="ha")

# ================================================================ 2階の窓
sec("2階の窓")
for i, (a, b) in enumerate(WIN):
    frame(a + .015, b - .015, WZ0 + .015, WZ1 - .015, .10, -.19, -.105, P7, .012, name="gaku")
    c = (a + b) / 2
    bx(c - .73, c + .73, -.275, -.10, 3.42, 3.49, P6, .014, name="madodai")
    for s in (-1, 1):
        plate([(c + s * .55 - .05, 3.42), (c + s * .55 + .05, 3.42), (c + s * .55 + .03, 3.28), (c + s * .55 - .03, 3.28)], -.225, .12, P6, "uke")
    bx(c - .72, c + .72, -.225, -.10, 4.66, 4.735, P7 if i in (0, 3) else P6, .012, name="kasagi")
    frame(a + .01, b - .01, WZ0 + .01, WZ1 - .01, .085, .10, .15, P7, name="naka_gaku")
    bx(c - .74, c + .74, .10, .27, 3.455, 3.50, P7, .01, name="naka_dai")
    bx(a - .04, b + .04, .10, .15, WZ1 + .06, WZ1 + .12, P7, name="naka_gaku")


def sash(x0, x1, z0, z1, y, m, w=.055, t=.045, v=(), h=()):
    """ガラス戸の木の枠（w 幅、t 厚み）。v・h は桟の位置。"""
    bx(x0, x1, y, y + t, z0, z0 + w * 1.2, m, name="san")
    bx(x0, x1, y, y + t, z1 - w, z1, m, name="san")
    for p, q in ((x0, x0 + w), (x1 - w, x1)):
        bx(p, q, y, y + t, z0 + w, z1 - w, m, name="san")
    for x in v:
        bx(x - .017, x + .017, y + .006, y + t - .006, z0 + w, z1 - w, m, name="san")
    for z in h:
        bx(x0 + w, x1 - w, y + .006, y + t - .006, z - .017, z + .017, m, name="san")


def curtain(x0, x1, z0, z1, y, m, n, amp=.03, tie=None, th=.012):
    """ひだのあるカーテン。tie = (高さ, 寄せる x, 残る幅の割合)"""
    zs = [z1, z1 - .06] + ([tie[0] + .12, tie[0], tie[0] - .12] if tie else [(z0 + z1) / 2]) + [z0]
    F, B = [], []
    for z in zs:
        k = 1.0
        if tie:
            k = 1 - (1 - tie[2]) * max(0, 1 - abs(z - tie[0]) / (.5 if z > tie[0] else .35)) ** .8
        r, q = [], []
        for j in range(2 * n + 1):
            x = x0 + (x1 - x0) * j / (2 * n)
            if tie:
                x = tie[1] + (x - tie[1]) * k
            yy = y + amp * (1 if j % 2 else -1) * (.6 if z == z1 else 1)
            r.append((x, yy, z))
            q.append((x, yy + th, z))
        F.append(r)
        B.append(q)
    return sheet(F, B, m)


# 窓1：上げ下げ窓。赤いカーテンを半分しめて、下の戸を少し上げてある
a, b = WIN[0]
sash(a - .008, b + .008, 4.05, WZ1 + .008, -.02, P7, v=[(a + b) / 2])
sash(a - .008, b + .008, 3.72, 4.27, .023, P7)
pane(rect(a + .04, b - .04, 4.09, 4.56), .0)
pane(rect(a + .04, b - .04, 3.77, 4.23), .05)
tube([(a - .02, .16, 4.63), (b + .02, .16, 4.63)], .012, P14, 6)
curtain(a, a + .66, 3.50, 4.63, .175, P10, 6)
curtain(b - .30, b, 3.50, 4.63, .175, P10, 3, tie=(3.92, b, .42))
bx(b - .16, b + .01, .14, .225, 3.90, 3.94, P14, name="tome")

# 窓2：両開きが外へいっぱいに開いて、からしのカーテンがふくらむ
a, b = WIN[1]
for s, x, ang in ((1, a + .02, -76), (-1, b - .02, 118)):
    n0 = set(bpy.context.scene.objects)
    p, q = (x, x + .57) if s > 0 else (x - .57, x)
    sash(p, q, WZ0 + .02, WZ1 - .02, -.175, P7, .05, .04, h=[4.24])
    pane(rect(p + .03, q - .03, WZ0 + .05, WZ1 - .04), -.16)
    for o in set(bpy.context.scene.objects) - n0:
        move(o, rot=(0, 0, ang), about=(x, -.175, 0))
    for z in (3.72, 4.42):
        lathe([(.02, -.045), (.02, .045)], P14, 6, (x - s * .012, -.192, z), name="choutsugai")
tube([(a - .02, .10, 4.565), (b + .02, .10, 4.565)], .012, P14, 6)
F, B = [], []
hida = [rnd(.5, 1.3) for _ in range(9)]
for i, (z, y, w, dx) in enumerate(((4.57, .10, .30, 0), (4.40, -.03, .33, .0), (4.18, -.25, .40, .03), (3.96, -.42, .47, .08), (3.78, -.51, .52, .11), (3.68, -.47, .54, .10))):
    r, q = [], []
    for j in range(9):                                                  # 風をはらんで、すそが遅れてはね上がる
        x = -2.66 + dx - w * (1 - j / 8)
        yy = y + (.024 if j % 2 else -.024) * hida[j] * (1 + .35 * i) - .05 * S(PI * j / 8) * (i > 1)
        zz = z + (.035 * S(j * 1.9) - .05 * (j / 8 - .5)) * (i / 5) ** 2
        r.append((x, yy, zz))
        q.append((x, yy + .012, zz - .006))
    F.append(r)
    B.append(q)
sheet(F, B, P14)
curtain(a, a + .20, 3.52, 4.56, .16, P14, 2)

# 窓3：右上が割れたガラスに、フィルムのつぎ当て
a, b = WIN[2]
sash(a - .008, b + .008, WZ0 - .008, WZ1 + .008, .0, P7)
gx0, gx1, gz0, gz1 = a + .04, b - .04, WZ0 + .05, WZ1 - .04
pane([(gx0, gz0), (gx1, gz0), (gx1, 3.98), (3.52, 4.06), (3.45, 4.22), (3.28, 4.30), (3.16, gz1), (gx0, gz1)], .022)


def film(p, q, y, w=.13):
    """2点を結ぶフィルムの帯。"""
    d = V((q[0] - p[0], q[1] - p[1]))
    L = d.length
    d /= L
    nn = V((-d.y, d.x))
    pt = lambda s, t: (p[0] + d.x * s + nn.x * t, p[1] + d.y * s + nn.y * t)
    plate([pt(0, -w / 2), pt(L, -w / 2), pt(L, w / 2), pt(0, w / 2)], y, .012, P12, "film")
    n = max(2, round(L / .13))
    for i in range(n):
        s = L * (i + .5) / n
        plate([pt(s - .04, -.034), pt(s + .04, -.034), pt(s + .04, .034), pt(s - .04, .034)], y - .007, .012, P9 if i % 3 else P6, "film")


film((3.06, 4.60), (3.36, 3.94), -.006)
film((3.30, 3.98), (3.56, 4.60), -.020)
film((3.44, 4.58), (3.84, 3.90), -.034)
plate(ngon(2.93, 3.84, .10, n=9), .008, .018, P6, "ate")
plate(star(2.93, 3.84, .07), .001, .012, P10, "ate")

# 窓4：灯りのついた日よけに、監督の影
a, b = WIN[3]
sash(a - .008, b + .008, WZ0 - .008, WZ1 + .008, .0, P7)
pane(rect(a + .04, b - .04, WZ0 + .05, WZ1 - .04), .018)
bx(a + .02, b - .02, .160, .172, 3.72, 4.63, HI, name="hiyoke")
bx(a + .02, b - .02, .176, .19, 3.72, 4.63, P6, name="hiyoke")
bx(a, b, .15, .20, 3.685, 3.725, P7, name="hiyoke")
tube([(a - .02, .18, 4.65), (b + .02, .18, 4.65)], .03, P6, 8)
tube([(b - .2, .175, 3.70), (b - .2, .175, 3.60)], .006, P12, 4)
ball((b - .2, .175, 3.59), .02, P7, 1)
KAGE = [(4.90, 3.70), (4.93, 3.86), (5.03, 3.95), (5.17, 3.99), (5.18, 4.05), (5.11, 4.10), (5.09, 4.20), (5.11, 4.29),      # 肩、首、頭の後ろ
        (5.00, 4.30), (4.98, 4.38), (5.08, 4.47), (5.23, 4.51), (5.24, 4.555), (5.275, 4.555), (5.285, 4.51), (5.41, 4.46), (5.47, 4.38), (5.43, 4.31),  # ベレー帽
        (5.42, 4.25), (5.49, 4.195), (5.43, 4.17), (5.44, 4.13), (5.40, 4.08), (5.32, 4.05), (5.33, 3.99), (5.46, 3.94), (5.54, 3.84), (5.56, 3.70)]    # 鼻、あご、胸
plate(KAGE, .145, .012, P8, "kage")
plate([(5.47, 4.175), (5.47, 4.12), (5.57, 4.10), (5.80, 3.97), (5.85, 3.97), (5.85, 4.36), (5.80, 4.36), (5.57, 4.20)], .145, .012, P8, "kage")     # 拡声器
plate([(5.48, 3.72), (5.62, 3.71), (5.73, 3.98), (5.68, 4.10), (5.60, 4.13), (5.56, 4.00), (5.42, 3.92)], .145, .012, P8, "kage")                      # 腕

# ================================================================ 1階：切符売り場の受付窓
sec("受付窓")
x0, x1, z0, z1 = UK
frame(x0 + .015, x1 - .015, z0 + .015, z1 - .015, .115, -.185, -.10, P8, .014, name="uke_waku")
bx(x0 - .11, x1 + .11, -.33, -.10, 1.135, 1.205, P7, .014, name="uke_dai")
for x in (-6.2, -5.65, -5.1):
    plate([(x - .035, 1.14), (x + .035, 1.14), (x + .025, .90), (x - .025, .90)], -.28, .17, P8, "uke_ude")
bx(x0, x1, -.10, .32, 1.17, 1.206, P7, name="uke_naka")                 # 中の台
# 小部屋の箱（中から見ると、木の戸棚）
bx(x0 - .09, x1 + .09, .31, .345, 1.12, 2.33, P5, name="uke_ura")
for a, b, c, d in ((x0 - .09, x0 - .03, 1.12, 2.33), (x1 + .03, x1 + .09, 1.12, 2.33), (x0 - .09, x1 + .09, 2.27, 2.33), (x0 - .09, x1 + .09, 1.12, 1.18)):
    bx(a, b, .11, .32, c, d, P7, name="uke_hako")
for k in range(4):                                                      # 引き出しの面（中の側）
    x = x0 - .02 + k * .362
    bx(x, x + .335, .335, .368, 1.18, 1.62, P7, 0, name="uke_hikidashi")
    bx(x, x + .335, .335, .368, 1.65, 2.26, P7, 0, name="uke_hikidashi")
    for z in (1.40, 1.95):
        ball((x + .17, .375, z), .022, P14, 1)
# ガラス：声の穴の金の輪、下に半月の口
hm = [(-5.65 + .20 * C(a), 1.20 + .17 * S(a)) for a in [PI * i / 8 for i in range(8, -1, -1)]]
pane([(x0 + .02, 1.20)] + hm + [(x1 - .02, 1.20), (x1 - .02, 2.23), (x0 + .02, 2.23)], -.02)
ring(-5.65, -.035, 1.20, .195, .235, .04, P14, 8, a0=0, a1=180)
ring(-5.65, -.04, 1.72, .115, .155, .05, P14, 14)
for i in range(6):
    a = PI * i / 3
    disc(-5.65 + .065 * C(a), -.03, 1.72 + .065 * S(a), .018, .03, P14, 6)
ring(-5.65, -.03, 1.72, .05, .115, .02, P13, 12)
bx(-5.665, -5.635, -.035, .02, 1.86, 2.23, P8, name="san")
for x in (-6.10, -5.20):
    bx(x - .015, x + .015, -.035, .02, 1.206, 2.23, P8, name="san")
# 券の巻き（色ちがい3つ）と、口から外へ垂れた券
tube([(-6.32, .13, 1.98), (-5.75, .13, 1.98)], .012, P13, 6)
for x, r, m in ((-6.18, .115, P10), (-6.02, .09, P6), (-5.87, .13, P14)):
    lathe([(r, -.055), (r, .055)], m, 12, (x, .13, 1.98), (0, 90, 0))
    lathe([(.04, -.065), (.04, .065)], P9, 8, (x, .13, 1.98), (0, 90, 0))
path = [(.02, 1.90), (.0, 1.60), (.02, 1.30), (-.06, 1.222), (-.32, 1.222), (-.355, 1.18), (-.35, .98), (-.375, .78), (-.355, .60)]
xs = [-5.87, -5.86, -5.80, -5.74, -5.72, -5.72, -5.73, -5.72, -5.74]
sheet([[(x - .05, y, z), (x + .05, y, z)] for x, (y, z) in zip(xs, path)], [[(x - .05, y + .008, z + .008), (x + .05, y + .008, z + .008)] for x, (y, z) in zip(xs, path)], P14)
for z in (1.10, .92, .74):
    bx(-5.785, -5.665, -.372, -.35, z - .006, z + .006, P8, name="ken")
# 呼び鈴、小さい灯り、棚の人形
lathe([(.075, 0), (.075, .015), (.065, .03), (.05, .07), (.015, .09)], P14, 10, (-5.18, -.22, 1.205))
ball((-5.18, -.22, 1.30), .014, P12, 1)
tube([(-5.12, .315, 2.05), (-5.12, .18, 2.12), (-5.12, .12, 2.08)], .012, P14, 6)
lathe([(.11, 0), (.035, .09)], P10, 10, (-5.12, .12, 2.0))
lathe([(.05, -.015), (.05, .03)], HI, 8, (-5.12, .12, 1.98))
bx(-6.33, -5.30, .22, .32, 1.56, 1.585, P7, name="tana")
for x, h, m in ((-6.24, .12, P10), (-6.17, .15, P24), (-6.10, .11, P14), (-6.03, .14, P6)):
    bx(x - .03, x + .03, .235, .315, 1.58, 1.58 + h, m, name="hon")
# まねき人形のかわりに、受付の帽子
lathe([(.13, 0), (.13, .02), (.09, .03), (.09, .09), (.08, .10)], P5, 10, (-5.55, .27, 1.585))
bx(-5.64, -5.46, .165, .19, 1.605, 1.63, P14, name="boushi")
# ブリキの小ひさし
F = [[(x0 - .16 + (x1 - x0 + .32) * j / 14, y, z + (.014 if j % 2 else 0)) for j in range(15)] for y, z in ((-.12, 2.455), (-.30, 2.40), (-.46, 2.32))]
sheet(F, [[(x, y, z - .014) for x, y, z in r] for r in F], P13)
for x in (x0 - .10, x1 + .10):
    tube([(x, -.13, 2.29), (x, -.40, 2.33)], .012, P12, 5)
    tube([(x, -.13, 2.12), (x, -.40, 2.325)], .012, P12, 5)

# ================================================================ 1階：出窓と、小さな町
sec("出窓")
x0, x1 = 2.62, 4.93
bx(x0 - .03, x1 + .03, -.468, -.10, 1.08, 1.20, P7, .016, name="de_dai")
bx(x0 + .02, x1 - .02, -.44, -.10, 1.00, 1.08, P8, .012, name="de_dai")
for x in (2.86, 3.775, 4.69):
    plate([(0, 0), (.30, 0), (.27, -.06), (.10, -.14), (.05, -.27), (0, -.30)], -.04, .08, P7, "de_ude")
    move(bpy.context.scene.objects[-1], rot=(0, 0, -90))
    move(bpy.context.scene.objects[-1], loc=(x, -.12, 1.01))
bx(x0, x1, -.45, -.10, 2.25, 2.33, P7, .012, name="de_atama")
for x in (x0 + .035, 3.40, 4.15, x1 - .035):                              # 前の縦桟
    bx(x - .035, x + .035, -.45, -.385, 1.20, 2.25, P7, .01, name="de_san")
for x in (x0 + .035, x1 - .035):
    bx(x - .03, x + .03, -.16, -.10, 1.20, 2.25, P7, name="de_san")
bx(x0 + .07, x1 - .07, -.44, -.40, 1.96, 1.995, P7, name="de_san")
for a, b in ((x0 + .06, 3.375), (3.425, 4.125), (4.175, x1 - .06)):
    pane(rect(a, b, 1.19, 2.26), -.425)
for x in (x0 + .03, x1 - .04):
    bx(x, x + .01, -.39, -.15, 1.19, 2.26, GL, name="garasu")
loft([[(x0 - .07, -.10, 2.33), (x0 - .07, -.49, 2.33), (x1 + .07, -.49, 2.33), (x1 + .07, -.10, 2.33)],
      [(x0 - .07, -.10, 2.37), (x0 - .07, -.49, 2.36), (x1 + .07, -.49, 2.36), (x1 + .07, -.10, 2.37)],
      [(x0 + .10, -.10, 2.50), (x0 + .10, -.17, 2.50), (x1 - .10, -.17, 2.50), (x1 - .10, -.10, 2.50)]], P5, name="de_yane")
for i in range(6):
    x = x0 + .30 + i * .345
    tube([(x, -.17, 2.503), (x, -.49, 2.365)], .014, P5, 4)
bx(2.72, 4.83, -.38, .10, 1.195, 1.225, P2, name="machi_ji")               # 町の地面
bx(2.735, 4.815, -.30, -.20, 1.215, 1.233, P12, name="michi")
for i in range(7):
    bx(2.80 + i * .30, 2.92 + i * .30, -.258, -.242, 1.23, 1.238, P6, name="michi")


def house(x, y, w, d, h, wallm, roofm, z=1.225, roof=.6, rot=0):
    o = [bx(x - w / 2, x + w / 2, y - d / 2, y + d / 2, z, z + h, wallm, name="ie")]
    r = w * .5 * roof + .02
    o.append(prism([(x - w / 2 - .02, z + h), (x + w / 2 + .02, z + h), (x, z + h + r)], d + .04, roofm, (0, y, 0), name="ie"))
    for sx in (-1, 1):
        o.append(bx(x + sx * w * .23 - w * .1, x + sx * w * .23 + w * .1, y - d / 2 - .007, y - d / 2 + .01, z + h * .45, z + h * .8, HI if R.random() < .5 else P12, name="ie"))
    for q in o:
        if rot:
            move(q, rot=(0, rot, 0), about=(x + w / 2, y, z))
    return o


house(3.03, -.06, .24, .20, .17, P6, P11)
house(3.30, -.09, .20, .18, .27, P14, P5)
house(3.55, -.04, .26, .20, .14, P1, P24)
house(4.60, -.05, .24, .20, .20, P6, P10, rot=-14)
house(4.40, -.10, .15, .15, .12, P24, P11, rot=17)
# 町の塔（れんがの時計塔）
bx(2.72, 2.87, -.12, .03, 1.225, 1.66, P11, name="tou")
bx(2.70, 2.89, -.14, .05, 1.64, 1.68, P6, name="tou")
lathe([(.12, 0), (.012, .20)], P4, 4, (2.795, -.045, 1.68))
disc(2.795, -.135, 1.55, .05, .02, P6, 10)
# 町であばれるブリキのロボ。片手で家を持ち上げている
rx, ry = 4.02, -.06
for s in (-1, 1):
    bx(rx + s * .08 - .055, rx + s * .08 + .055, ry - .11, ry + .06, 1.225 + (.05 if s > 0 else 0), 1.285 + (.05 if s > 0 else 0), P12, .01, name="robo")
    bx(rx + s * .08 - .035, rx + s * .08 + .035, ry - .04, ry + .03, 1.27 + (.05 if s > 0 else 0), 1.44, P13, name="robo")
bx(rx - .16, rx + .16, ry - .10, ry + .09, 1.42, 1.70, P13, .018, name="robo")
bx(rx - .11, rx + .11, ry - .112, ry - .09, 1.47, 1.62, P5, name="robo")
for i, m in enumerate((P10, P14, P10)):
    disc(rx - .065 + i * .065, ry - .125, 1.575, .02, .02, m, 6)
bx(rx - .08, rx + .08, ry - .119, ry - .10, 1.49, 1.52, P14, name="robo")
bx(rx - .045, rx + .045, ry - .04, ry + .04, 1.69, 1.74, P12, name="robo")
bx(rx - .12, rx + .12, ry - .09, ry + .08, 1.73, 1.92, P13, .018, (0, 6, 0), name="robo")
for s in (-1, 1):
    disc(rx + .005 + s * .055, ry - .105, 1.84 - s * .006, .038, .03, HI, 8)
    disc(rx + .005 + s * .055, ry - .112, 1.84 - s * .006, .016, .03, P12, 6)
bx(rx - .06, rx + .07, ry - .098, ry - .07, 1.765, 1.785, P12, name="robo")
tube([(rx + .01, ry, 1.91), (rx + .02, ry, 1.99)], .008, P12, 5)
ball((rx + .02, ry, 2.0), .022, P10, 1)
tube([(rx - .15, ry, 1.63), (rx - .27, ry - .03, 1.70), (rx - .30, ry - .06, 1.88)], .03, P13, 6)
bx(rx - .36, rx - .24, ry - .12, ry, 1.86, 1.90, P12, name="robo")
house(rx - .30, ry - .06, .19, .16, .12, P6, P11, 1.885, rot=10)
tube([(rx + .15, ry, 1.63), (rx + .26, ry - .05, 1.58), (rx + .29, ry - .13, 1.48)], .03, P13, 6)
ball((rx + .29, ry - .14, 1.47), .04, P12, 1)
# それを撮っている、小さな三脚のカメラ
for q in (0, 120, 240):
    a = math.radians(q + 20)
    tube([(3.32, -.33, 1.47), (3.32 + .09 * C(a), -.33 + .045 * S(a), 1.222)], .008, P9, 4)
bx(3.25, 3.37, -.365, -.295, 1.46, 1.54, P12, .008, (0, -14, 0), name="kamera")
tube([(3.36, -.33, 1.515), (3.42, -.33, 1.53)], .022, P14, 6)
for x, r in ((3.27, .038), (3.335, .032)):
    lathe([(r, -.012), (r, .012)], P13, 8, (x, -.33, 1.568), (90, 0, 0))
# 中の側：窓台と額
bx(2.66, 4.89, .09, .28, 1.15, 1.20, P7, .012, name="naka_dai")
frame(2.71, 4.84, 1.21, 2.24, .085, .10, .15, P7, name="naka_gaku")

# ================================================================ 1階：ポスターの飾り窓
sec("飾り窓")
frame(5.33, 6.37, 1.28, 2.20, .09, -.215, -.10, P8, .014, name="po_waku")
bx(5.32, 6.38, -.138, -.10, 1.27, 2.21, P5, name="po_ura")
bx(5.21, 6.49, -.245, -.10, 2.275, 2.33, P8, .012, name="po_atama")
bx(5.21, 6.49, -.235, -.10, 1.145, 1.20, P8, .012, name="po_dai")
pane(rect(5.32, 6.38, 1.27, 2.21), -.198)


def poster(x, bg):
    """幅 .46・高さ .80 の絵の台紙。左下の角を返す。"""
    bx(x, x + .48, -.146, -.13, 1.335, 2.155, P6, name="e")
    bx(x + .025, x + .455, -.153, -.14, 1.44, 2.13, bg, name="e")
    bx(x + .06, x + .42, -.153, -.14, 1.365, 1.41, P10, name="e")
    return lambda pts: [(x + .025 + a * .43, 1.44 + b * .69) for a, b in pts]


def efude(pts, y, m):
    """切り絵の1色。y が前の面、奥は台紙まで。"""
    plate(pts, y, -.142 - y, m, "e")


q = poster(5.355, P24)                                                   # 1枚目：町をまたぐ、大きすぎる鶏
efude(q([(.62, .55), (1, .62), (1, .86), (.70, .95)]), -0.158, P14)
efude(q([(0, 0), (1, 0), (1, .20), (.88, .20), (.88, .30), (.72, .30), (.72, .16), (.56, .16), (.56, .26), (.40, .26), (.40, .12), (.24, .12), (.24, .33), (.08, .33), (.08, .18), (0, .18)]), -0.158, P12)
for a, b in ((.12, .24), (.44, .18), (.76, .22), (.82, .22), (.18, .24)):
    efude(q([(a, b), (a + .035, b), (a + .035, b + .045), (a, b + .045)]), -0.164, P14)
for a in (.38, .62):
    efude(q([(a - .02, .40), (a + .02, .40), (a + .02, .12), (a + .10, .07), (a, .09), (a - .09, .07), (a - .02, .12)]), -0.170, P14)
efude(q([(.06, .74), (.20, .62), (.30, .58), (.42, .56), (.54, .66), (.60, .86), (.70, .92), (.80, .86), (.80, .62), (.72, .44), (.54, .34), (.34, .35), (.18, .46), (.12, .58)]), -0.176, P6)
efude(q([(.60, .86), (.58, .95), (.65, .92), (.68, .99), (.73, .93), (.79, .97), (.80, .86), (.70, .90)]), -0.182, P10)
efude(q([(.78, .86), (.95, .79), (.79, .77)]), -0.182, P14)
efude(q([(.74, .77), (.80, .77), (.78, .67)]), -0.182, P10)
efude(ngon(*q([(.735, .83)])[0], .013, n=6), -0.183, P12)
efude(q([(.26, .58), (.46, .55), (.52, .46), (.36, .43)]), -0.182, P2)
q = poster(5.875, P5)                                                    # 2枚目：銭湯の上の円盤。湯船が吸い上げられる
efude(q([(.36, .72), (.64, .72), (.92, .20), (.08, .20)]), -0.158, P14)
efude(q([(0, 0), (1, 0), (1, .14), (0, .14)]), -0.164, P12)
efude(q([(.12, .10), (.88, .10), (.88, .22), (.12, .22)]), -0.170, P1)
efude(q([(.02, .21), (.20, .28), (.36, .30), (.50, .38), (.64, .30), (.80, .28), (.98, .21)]), -0.176, P11)
efude(q([(.80, .20), (.90, .20), (.89, .52), (.81, .52)]), -0.163, P11)
efude(q([(.42, .10), (.58, .10), (.58, .19), (.42, .19)]), -0.176, P10)
efude(q([(.38, .56), (.62, .56), (.58, .46), (.42, .46)]), -0.170, P9)
efude(ngon(*q([(.5, .575)])[0], .028, n=8), -0.176, P6)
efude(ngon(*q([(.5, .80)])[0], .19, .055, 12), -0.170, P13)
efude(ngon(*q([(.5, .87)])[0], .085, .07, 10), -0.164, P18)
for a in (.20, .40, .60, .80):
    efude(ngon(*q([(a, .785)])[0], .016, n=6), -0.177, HI)
for a, b in ((.12, .93), (.86, .95), (.90, .68), (.08, .60)):
    efude(ngon(*q([(a, b)])[0], .012, n=4, a=PI / 4), -0.158, P6)


def dama(x, y, z, k=1.0, dead=False, rot=(90, 0, 0)):
    """電球。根元は面から 1 cm 中。"""
    lathe([(.054 * k, -.012), (.026 * k, .055 * k)], P13 if dead else HI, 5, (x, y, z), rot, name="dama")


for x in (5.50, 5.85, 6.20):
    dama(x, -.215, 2.245, .8)
    dama(x, -.215, 1.235, .8)

# ================================================================ 大戸 2 枚（開けっぱなし）
sec("大戸と日よけ")


def door(x0, x1, y0, y1, m, frm, peel, zt=2.745, kakure=-9):
    """縦板の引き戸。前の面 y0。peel：足元の塗りがはげて出る色"""
    n = 10
    w = (x1 - x0) / n
    for i in range(n):
        zb = rnd(.26, .62)
        f = y0 + .022 + rnd(0, .008)
        a, b = x0 + w * i + .004, x0 + w * (i + 1) - .004
        if b < kakure:                                                  # 前の戸に隠れる板は作らない
            continue
        bx(a, b, f, y1, .02, zb, peel, name="to")
        bx(a, b, f, y1, zb, zt, m, name="to")
    bx(x0 + .01, x1 - .01, y0 + .04, y1 - .005, .03, zt - .01, P8, name="to")
    for a, b, c, d in ((x0, x0 + .15, .02, zt), (x1 - .15, x1, .02, zt), (x0 + .15, x1 - .15, .02, .22), (x0 + .15, x1 - .15, 1.22, 1.38), (x0 + .15, x1 - .15, zt - .17, zt)):
        bx(a, b, y0, y0 + .03, c, d, frm, .008, name="to")
    for c, d in ((.22, 1.22), (1.38, zt - .17)) if kakure < -8 else ():  # Z の筋交い
        A, B = V((x0 + .15, c)), V((x1 - .15, d))
        e = (B - A).normalized()
        k = V((-e.y, e.x)) * .07
        s, t = .07 * e.x / e.y, .07 / e.x
        plate([(A.x, A.y), (A.x + .07 / e.y * 1, A.y), (B.x, B.y - .07 / e.x), (B.x, B.y), (B.x - .07 / e.y, B.y), (A.x, A.y + .07 / e.x)], y0 + .004, .03, frm, "to")
    for z in (.12, 1.30, zt - .085):
        bx(x0 - .006, x1 + .006, y0 - .012, y1 + .006, z - .03, z + .03, P12, name="tetsu")
        for x in (x0 + .07, (x0 + x1) / 2, x1 - .07)[0 if kakure < -8 else 2:]:
            lathe([(.018, 0), (.010, .012)], P13, 6, (x, y0 - .011, z), (90, 0, 0))


door(-4.62, -2.36, -.275, -.195, P4, P4, P7, kakure=-2.7)
door(-4.82, -2.56, -.375, -.295, P7, P7, P8)
# 外の戸の手すり金具と、手で明るくなった板
bx(-2.695, -2.575, -.383, -.36, .90, 1.20, P9, name="teaka")
bx(-2.695, -2.575, -.383, -.36, 1.42, 1.74, P9, name="teaka")
tube([(-2.635, -.375, 1.05), (-2.635, -.44, 1.08), (-2.635, -.44, 1.52), (-2.635, -.375, 1.55)], .017, P12, 6)
tube([(-2.43, -.275, 1.05), (-2.43, -.335, 1.08), (-2.43, -.335, 1.52), (-2.43, -.275, 1.55)], .015, P12, 6)
# 外の戸：木を切りぬいた大きなリールの印（はげた塗り）
o = plate(ngon(-3.52, 1.97, .46, n=18), -.394, .034, P6, "to_reel")
cut(o, *[prism(ngon(-3.52 + .275 * C(q), 1.97 + .275 * S(q), .118, n=9), .2, P6, (0, -.38, 0)) for q in [PI / 2 + 2 * PI * i / 5 for i in range(5)]])
disc(-3.52, -.402, 1.97, .085, .03, P10, 10)
disc(-3.52, -.408, 1.97, .032, .03, P12, 6)
for q in (200, 236):                                                     # 塗りのはげ
    q = math.radians(q)
    plate(ngon(-3.52 + .40 * C(q), 1.97 + .40 * S(q), .045, .025, 5, q), -.3995, .02, P9, "to_reel")
# レール、滑車、吊り金具、下の小車
bx(-4.84, 2.46, -.405, -.385, 2.90, 2.935, P12, name="rail")
bx(-4.84, 2.46, -.405, -.12, 2.925, 2.94, P12, name="rail")
bx(-4.84, 2.46, -.245, -.225, 2.90, 2.935, P12, name="rail")
for x in (-4.835, 2.44):
    bx(x - .012, x + .012, -.41, -.12, 2.84, 2.94, P12, name="rail")
for i in range(8):
    x = -4.4 + i * .95
    bx(x - .025, x + .025, -.40, -.10, 2.905, 2.955, P12, name="rail")
for x, y in ((-4.35, -.335), (-3.0, -.335), (-4.12, -.235), (-2.80, -.235)):
    bx(x - .035, x + .035, y - .045, y - .03, 2.66, 2.90, P12, name="tsuri")
    lathe([(.075, -.022), (.075, .022)], P13, 10, (x, y - .055, 2.868), (90, 0, 0))
    lathe([(.025, -.03), (.025, .03)], P12, 6, (x, y - .055, 2.868), (90, 0, 0))
for x, y in ((-4.5, -.335), (-2.75, -.335)):
    lathe([(.055, -.02), (.055, .02)], P13, 8, (x, y - .055, .058), (90, 0, 0))


# ================================================================ 日よけ
def awning(xa, xb, yo, step, torn=False, first=0):
    n = round((xb - xa) / step)
    zi, zo, yi = 2.90, 2.58, -.14
    w = (xb - xa) / n
    zc = lambda x, s: zi + (zo - zi) * s - (.045 + .018 * S(x * 2.3 + 1)) * S(PI * s)
    for i in range(n):
        F, B = [], []
        a, b = xa + w * i, xa + w * (i + 1)
        dz = rnd(-.018, .018)
        rag = torn and i == n - 1
        for s in (0, .3, .65, 1):
            r = [(x, yi + (yo - yi) * s, zc(x, s)) for x in (a, (a + b) / 2, b)]
            F.append(r)
            B.append([(x, y + (.010 if s == 1 else 0), z - (.012 if s < 1 else .010)) for x, y, z in r])
        lo = (.115, .165 + dz, .115)
        if rag:                                                         # 端の1枚はほつれている
            lo = (.115, .06, .17)
        sway = [-.012 * S(x * 5.1) - .008 for x in (a, (a + b) / 2, b)]
        F.append([(x, yo + q, zo - k) for x, q, k in zip((a, (a + b) / 2, b), sway, lo)])
        B.append([(x, yo + q + .012, zo - k) for x, q, k in zip((a, (a + b) / 2, b), sway, lo)])
        sheet(F, B, P4 if (i + first) % 2 else P6, "hiyoke_nuno")
    for y, z, r in ((yo + .018, zo - .022, .020), (yi + .02, zi + .02, .026)):
        tube([(xa - .03, y, z), (xb + .03, y, z)], r, P12, 6)
    ribs = [xa + .02, xb - .02] + ([(xa + xb) / 2 + .33] if xb - xa > 3 else [])
    for x in ribs:
        tube([(x, yi, zi - .045)] + [(x, yi + (yo - yi) * s, zc(x, s) - .035) for s in (.3, .65)] + [(x, yo + .02, zo - .03)], .015, P12, 5)
        tube([(x, -.13, 2.36), (x, yi + (yo - yi) * .72, zc(x, .72) - .035)], .015, P12, 5)
        bx(x - .035, x + .035, -.145, -.10, 2.29, 2.43, P12, name="kanagu")
    return zc


awning(-6.60, -4.87, -1.25, .288, first=1)
awning(2.60, 6.55, -1.30, .304, torn=True)
tube([(6.50, -1.312, 2.50), (6.515, -1.32, 2.33), (6.49, -1.31, 2.24)], .006, P4, 4)      # ほつれた糸
# 巻き取りのひも：先の棒から、柱型の留め金へ
for x, xk, yo in ((-6.57, -6.68, -1.25), (6.50, 6.68, -1.30)):
    tube(curve([(x, yo + .02, 2.56), ((x + xk) / 2, yo * .62, 2.02), (xk, -.29, 1.62)], 4), .008, P9, 5)
    bx(xk - .012, xk + .012, -.30, -.25, 1.54, 1.70, P12, name="tome")
    tube([(xk, -.30, 1.67), (xk + .03, -.30, 1.60), (xk, -.31, 1.52), (xk - .03, -.30, 1.60), (xk, -.30, 1.67)], .012, P9, 5)
    tube([(xk - .01, -.30, 1.55), (xk - .02, -.295, 1.40), (xk + .01, -.295, 1.26)], .008, P9, 5)

# ================================================================ 入口のガラスのひさし（扇の骨）
sec("ひさし")
NQ = 12
rim = [(2.36 * -C(PI * i / NQ), -.27 - .72 * S(PI * i / NQ) ** .8, 3.12 - .17 * S(PI * i / NQ) ** .8) for i in range(NQ + 1)]
tube(rim, .020, P12, 6)
sheet([[(x, y - .012, z + .045), (x, y - .012, z - .055)] for x, y, z in rim], [[(x * .994, y + .006, z + .045), (x * .994, y + .006, z - .055)] for x, y, z in rim], P5, "hisashi")
tube([(x, y - .012, z - .055) for x, y, z in rim], .015, P14, 5)
tube([(x, y - .010, z + .045) for x, y, z in rim], .012, P14, 5)
for i in range(1, NQ, 2):
    x, y, z = rim[i]
    tube([(x * .16, -.28, 3.115), (x, y, z)], .015, P12, 5)
for i in range(1, NQ, 2):                                               # 骨の先の小さい電球
    x, y, z = rim[i]
    lathe([(.024, 0), (.046, -.05), (.018, -.10)], HI, 7, (x, y + .01, z - .055), name="dama")
    plate([(x - .05, z + .05), (x + .05, z + .05), (x, z + .16)], y - .016, .02, P14, "hisashi")
bm = bmesh.new()
top = [bm.verts.new((p[0], p[1] + .01, p[2] + .006)) for p in rim]
bot = [bm.verts.new((p[0], p[1] + .01, p[2] - .004)) for p in rim]
ct, cb = bm.verts.new((0, -.27, 3.126)), bm.verts.new((0, -.27, 3.116))
for i in range(NQ):
    bm.faces.new((ct, top[i], top[i + 1]))
    bm.faces.new((cb, bot[i + 1], bot[i]))
    bm.faces.new((top[i], bot[i], bot[i + 1], top[i + 1]))
bm.faces.new((ct, top[-1], bot[-1], cb))
bm.faces.new((ct, cb, bot[0], top[0]))
obj(bm, GL, "garasu")
for s in (-1, 1):                                                       # つり棒
    p = rim[NQ // 2 + s * 3]
    tube([(s * 2.31, -.17, 3.98), (p[0], p[1] + .01, p[2])], .013, P12, 5)
    disc(s * 2.31, -.195, 3.98, .055, .035, P12, 8)
    lathe([(.028, -.03), (.028, .03)], P14, 6, tuple((V((s * 2.31, -.17, 3.98)) * .25 + V((p[0], p[1] + .01, p[2])) * .75)), (0, 0, 0))

# ================================================================ 社名の面と、電球の枠
sec("社名")
bx(-5.85, 5.85, -.17, -.115, 4.975, 5.925, P10, name="shamei")
for z0, z1 in ((4.80, 4.985), (5.915, 6.10)):
    bx(-6.03, 6.03, -.27, -.10, z0, z1, P8, .016, name="sha_waku")
for s in (-1, 1):
    a, b = sorted((s * 5.84, s * 6.03))
    bx(a, b, -.268, -.10, 4.97, 5.93, P8, .016, name="sha_waku")
for z in (4.985, 5.888):                                                 # 内の金の細縁
    bx(-5.84, 5.84, -.225, -.165, z, z + .027, P14, name="sha_fuchi")
for s in (-1, 1):
    a, b = sorted((s * 5.813, s * 5.84))
    bx(a, b, -.225, -.165, 5.0, 5.90, P14, name="sha_fuchi")
for z in (4.79, 6.085):                                                  # 外のへり
    bx(-6.05, 6.05, -.245, -.10, z - .005, z + .025, P14, name="sha_fuchi")
for sx in (-1, 1):                                                       # 四隅の扇
    for sz in (-1, 1):
        cx, cz = sx * 5.97, 5.45 + sz * .585
        a0 = {(1, 1): 180, (-1, 1): 270, (-1, -1): 0, (1, -1): 90}[(sx, sz)]
        pts = [(cx, cz)] + [(cx + (.33 if k % 2 == 0 else .27) * C(math.radians(a0 + 11.25 * k)), cz + (.33 if k % 2 == 0 else .27) * S(math.radians(a0 + 11.25 * k))) for k in range(9)]
        plate(pts, -.30, .06, P14, "ougi", bevel=.006)
        disc(cx - sx * .055, -.318, cz - sz * .055, .062, .05, P12, 8)
peri, W, H = [], 5.935 * 2, 1.115
L = 2 * (W + H)
for i in range(84):
    d = L * (i + .5) / 84
    if d < W:
        p = (-5.935 + d, 6.0075)
    elif d < W + H:
        p = (5.935, 6.0075 - (d - W))
    elif d < 2 * W + H:
        p = (5.935 - (d - W - H), 4.8925)
    else:
        p = (-5.935, 4.8925 + (d - 2 * W - H))
    if min(abs(p[0] - 5.97), abs(p[0] + 5.97)) < .24 and abs(abs(p[1] - 5.45) - .585) < .24:
        continue                                                        # 扇の飾りの所
    if i == 38:                                                         # 1個だけ、線で垂れている
        tube([(p[0], -.265, p[1]), (p[0] + .01, -.31, p[1] - .02), (p[0] + .015, -.31, p[1] - .10)], .007, P12, 4)
        dama(p[0] + .015, -.31, p[1] - .09, 1, False, (165, 0, 10))
        continue
    dama(p[0], -.27, p[1], 1, i in (7, 23, 24, 51, 70))
# 看板灯
for x in (-4.4, -1.9, 1.9, 4.4):
    d = rnd(-5, 5)
    tube(curve([(x, -.39, 6.42), (x, -.62, 6.50), (x, -.82, 6.47), (x, -.875, 6.36)], 4), .018, P12, 6)
    disc(x, -.42, 6.42, .05, .04, P12, 8)
    lathe([(.165, 0), (.155, .02), (.07, .13), (.035, .17)], P12, 10, (x, -.86, 6.21), (28, 0, d))
    lathe([(.13, -.010), (.13, .012)], HI, 10, (x, -.863, 6.21), (28, 0, d))

# ================================================================ てっぺん：カチンコの看板
sec("てっぺん")
bx(-1.50, 1.50, -.25, -.09, 6.98, 7.72, P12, .02, name="kachinko")
bx(-1.42, 1.42, -.10, -.06, 7.02, 7.70, P9, name="kachinko")             # 裏はベニヤ
for x in (-1.0, 0, 1.0):
    bx(x - .04, x + .04, -.07, -.02, 7.0, 7.70, P7, name="kachinko")
plate([(.35, 7.12), (.86, 7.16), (.84, 7.52), (.32, 7.48)], -.068, .02, P2, "kachinko")
bx(-1.42, 1.42, -.262, -.24, 7.60, 7.625, P6, name="kachinko")            # 前の白い線
bx(-1.42, 1.42, -.262, -.24, 7.29, 7.31, P6, name="kachinko")
for x in (-.52, .52):
    bx(x - .011, x + .011, -.262, -.24, 7.05, 7.60, P6, name="kachinko")
plate(star(0, 7.325, .23), -.285, .05, P14, "kachinko")
for x in (-.98, .98):                                                    # 白い線のわきの、チョークの絵：月と、やしの木のかわりに山
    if x < 0:
        a = [(x + .10 * C(t), 7.45 + .10 * S(t)) for t in [math.radians(q) for q in range(60, 301, 30)]]
        b = [(x + .048 + .08 * C(t), 7.45 + .078 * S(t)) for t in [math.radians(q) for q in range(285, 74, -35)]]
        plate(a + b, -.262, .02, P6, "kachinko")
    else:
        plate([(x - .22, 7.36), (x + .22, 7.36), (x + .09, 7.54), (x + .03, 7.46), (x - .06, 7.57)], -.262, .02, P6, "kachinko")
    bx(x - .24, x + .24, -.262, -.24, 7.16, 7.185, P6, name="kachinko")
    bx(x - .24, x + .10, -.262, -.24, 7.10, 7.12, P6, name="kachinko")


def bar(z, L=3.0, h=.225, k=1):
    """しまの棒。左の端が x = -1.5、下の面が z。"""
    o = [bx(-1.5, -1.5 + L, -.27, -.05, z, z + h, P12, .012, name="kachinko")]
    n = 7
    w = L / (n * 2)
    for i in range(n):
        x = -1.5 + w * (2 * i + .5)
        s = .09 * k
        p = [(x - s, z - .006), (x + w - s, z - .006), (x + w + s, z + h + .006), (x + s, z + h + .006)]
        p = [(min(max(a, -1.495), -1.505 + L), b) for a, b in p]
        o.append(prism(p, .24, P6, (0, -.16, 0), name="kachinko"))
    return o


bar(7.712, h=.235)
for o in bar(7.96, 3.08, k=-1):
    move(o, rot=(0, -12, 0), about=(-1.42, -.16, 7.96))
disc(-1.42, -.295, 7.95, .095, .27, P14, 10)
disc(-1.42, -.31, 7.95, .035, .30, P12, 6)
for z in (7.80, 8.08):
    lathe([(.022, 0), (.022, .02)], P13, 6, (-1.30, -.268, z), (90, 0, 0))
for x in (-1.1, 1.1):                                                    # 鉄の骨
    bx(x - .04, x + .04, -.10, -.02, 6.49, 7.62, P12, name="hone")
    bx(x - .10, x + .10, -.17, .05, 6.70, 6.79, P13, name="hone")
    tube([(x, -.04, 7.55), (x, .68, 7.09)], .03, P12, 5)
    bx(x - .09, x + .09, .60, .76, 7.06, 7.17, P12, name="hone")
bx(-1.35, 1.35, -.11, -.03, 6.88, 6.96, P12, name="hone")
for x in (-1.1, 0, 1.1):
    tube([(x - .55 * (x < 1), -.06, 6.92), (x if x else .0, -.06, 6.60)] if x > -1 else [(x, -.06, 6.60), (x + .55, -.06, 6.92)], .022, P12, 5)
# 旗ざお（左）
tube([(-6.3, -.62, 6.18), (-6.3, -.62, 8.52)], [.034, .024], P12, 6)
ball((-6.3, -.62, 8.55), .055, P14, 1)
for z in (6.23, 6.44):
    bx(-6.33, -6.27, -.64, -.38, z - .02, z + .02, P12, name="udegane")
F, B = [], []
for j in range(8):
    s = j / 7
    y = -.62 + .075 * S(s * 3 * PI) * (.35 + s)
    zz = 8.46 - .05 * s * s
    r = [(-6.28 + .76 * s, y, zz - .48 * t * (1 - .06 * s)) for t in (0, .5, 1)]
    F.append(r)
    B.append([(x, yy + .012, z) for x, yy, z in r])
sheet(F, B, P10, "hata")
disc(-5.93, -.72, 8.21, .115, .17, P14, 12, "hata")
# 拡声器（右）
tube([(5.9, -.62, 6.18), (5.9, -.62, 7.22)], .032, P12, 6)
for z in (6.23, 6.44):
    bx(5.87, 5.93, -.64, -.38, z - .02, z + .02, P12, name="udegane")
n0 = set(bpy.context.scene.objects)
o = lathe([(.05, -.24), (.11, -.21), (.11, -.02), (.06, 0), (.08, .16), (.16, .36), (.37, .54), (.385, .575), (.35, .575), (.14, .39), (.06, .28)], P13, 12, name="kakusei")
paint(o, P10, lambda c, n: (c.z > .3 and n.z > .3 and math.hypot(c.x, c.y) < .33) or c.z > .565)
paint(o, P12, lambda c, n: n.z > .9 and math.hypot(c.x, c.y) < .08)
for o in set(bpy.context.scene.objects) - n0:
    move(o, rot=(0, 0, 0))
    move(o, rot=(101, 0, -62), loc=(5.9, -.62, 7.30))
box((5.9, -.62, 7.26), (.09, .10, .16), P12, .01, name="kakusei")

# ================================================================ 撮影機の吊り看板（右の柱から）
sec("吊り看板")
bx(6.98, 8.36, -.255, -.205, 4.895, 4.95, P12, name="tsuri_ude")
bx(6.93, 7.02, -.32, -.20, 4.45, 5.02, P12, .012, name="tsuri_ude")
tube(curve([(7.0, -.23, 5.62), (7.35, -.23, 5.20), (8.05, -.23, 4.94)], 5), .018, P12, 6)
tube(curve([(7.0, -.23, 4.50), (7.10, -.23, 4.74), (7.34, -.23, 4.90)], 5), .018, P12, 6)
ball((8.355, -.23, 4.922), .045, P14, 1)
disc(7.0, -.31, 5.62, .05, .12, P12, 8)
cy = -.23
for x, z, r, a0 in ((7.62, 4.55, .235, .3), (8.06, 4.51, .195, .9)):
    reel(x, cy - .045, z, r, .09, P13, P12, P14, 14, both=True, a0=a0)
    ring(x, cy - .06, z, r - .03, r + .008, .12, P14, 14)
    for k in range(3):                                                  # 鎖
        zz = z + r + (4.90 - z - r) * (k + .5) / 3
        h = (4.90 - z - r) / 3 * .75
        tube([(x, cy + (.018 if k % 2 else 0), zz + h), (x + (.0 if k % 2 else .018), cy, zz), (x, cy - (.018 if k % 2 else 0), zz - h), (x - (0 if k % 2 else .018), cy, zz), (x, cy + (.018 if k % 2 else 0), zz + h)], .008, P13, 4)
bx(7.45, 8.12, -.31, -.15, 3.82, 4.36, P4, .022, name="kamera_kan")
for y0, y1 in ((-.322, -.30), (-.16, -.138)):
    ring(7.76, y0, 4.09, .15, .185, .022, P14, 14)
    disc(7.76, y0 + .004, 4.09, .15, .014, P6, 12)
    plate(star(7.76, 4.09, .10), y0 - (.004 if y0 < -.2 else -.013), .013, P10, "kamera_kan")
    for z in (3.875, 4.29):
        bx(7.50, 8.07, y0 + .004, y0 + .018, z, z + .022, P6, name="kamera_kan")
tube([(8.10, cy, 4.14), (8.24, cy, 4.14)], [.075, .075], P12, 10)
tube([(8.23, cy, 4.14), (8.36, cy, 4.14)], [.09, .125], P12, 10)
tube([(8.345, cy, 4.14), (8.372, cy, 4.14)], [.10, .10], HI, 10)
bx(7.37, 7.46, cy - .05, cy + .05, 4.18, 4.29, P12, .01, name="kamera_kan")
tube([(7.98, cy - .07, 3.95), (7.98, cy - .13, 3.95)], .02, P14, 6)
tube([(7.98, cy - .12, 3.95), (8.03, cy - .12, 3.86)], .012, P12, 5)
plate([(7.62, 3.83), (7.94, 3.83), (7.84, 3.76), (7.72, 3.76)], cy - .05, .10, P12, "kamera_kan")

# ================================================================ 物語：席を立たずに水やり
sec("水やり")
HX, HY, HZ = -3.35, -1.04, 3.62                                          # じょうろの取っ手をつかむ所
tube([(-3.35, .45, 3.68), (-3.35, -.70, 3.93)], .025, P7, 6)
tube([(-3.35, -.215, 3.48), (-3.35, -.205, 3.81)], .022, P9, 6)             # 窓台に立てた、二またの木の受け
for q in (-1, 1):
    tube([(-3.35, -.205, 3.70), (-3.35 + q * .05, -.20, 3.79), (-3.35 + q * .055, -.20, 3.88)], .017, P9, 5)
# 着ぐるみの手（3本指。中は棒と詰め物）
hand = [(-.46, 3.875, .075, .075), (-.52, 3.888, .15, .14), (-.60, 3.905, .145, .13), (-.70, 3.925, .175, .14), (-.82, 3.925, .195, .145), (-.93, 3.89, .175, .125), (-1.0, 3.85, .11, .08)]
soft(loft([[(HX + a * C(2 * PI * j / 10), y + b * S(2 * PI * j / 10) * .25, z + b * S(2 * PI * j / 10)) for j in range(10)] for y, z, a, b in hand], P18, name="te"), 40)
soft(loft([[(HX + a * C(2 * PI * j / 10), y + b * S(2 * PI * j / 10) * .2, z + b * S(2 * PI * j / 10)) for j in range(10)] for y, z, a, b in ((-.462, 3.872, .12, .11), (-.44, 3.87, .15, .14), (-.45, 3.872, .175, .165), (-.52, 3.888, .175, .165), (-.53, 3.89, .15, .14))], P14, name="te"), 40)
lathe([(.118, 0), (.118, .012)], P12, 10, (HX, -.448, 3.872), (90, 0, 0), name="te")
for x, dx in ((-.125, -.035), (0, 0), (.125, .035)):
    p = curve([(HX + x, -.90, 3.90), (HX + x + dx, -1.08, 3.86), (HX + x + dx, -1.15, 3.70), (HX + x + dx * .6, -1.10, 3.575), (HX + x + dx * .4, -1.02, 3.545)], 3)
    soft(tube(p, [.066] * 4 + [.068] * 5 + [.062, .056, .050, .036][:len(p) - 9], P18, 8, "te"), 45)
    q = V(p[-4])
    lathe([(.030, 0), (.024, .03), (.006, .075)], P14, 6, tuple(q + V((0, -.045, 0))), (118, 0, 0), name="tsume")
p = curve([(HX + .15, -.74, 3.88), (HX + .25, -.86, 3.80), (HX + .20, -.98, 3.70), (HX + .12, -1.0, 3.66)], 3)
soft(tube(p, [.055, .06, .062, .062, .06, .056, .052, .046, .04, .03][:len(p)], P18, 8, "te"), 45)
for x, y in ((-.09, -.72), (.06, -.80), (-.03, -.62)):                   # 縫い目のぶち
    disc_ = lathe([(.035, 0), (.03, .012)], TSUTA, 6, (HX + x, y, 3.925 + math.sqrt(max(0, 1 - (x / .19) ** 2)) * .135 - .004), (0, 0, 0))
# 青いじょうろ
n0 = set(bpy.context.scene.objects)
lathe([(.175, 0), (.19, .02), (.185, .12), (.17, .30), (.175, .325)], P24, 12)
lathe([(.196, .03), (.196, .055)], P14, 12)
lathe([(.176, .315), (.172, .335)], P5, 12)
loft([[(.0 + .17 * C(a), .17 * S(a), z) for a in [math.radians(q) for q in range(90, 271, 30)]] for z in (.32, .345)], P24)
tube([(-.15, 0, .07), (-.30, 0, .20), (-.45, 0, .30)], [.05, .036, .028], P24, 7)
move(lathe([(.03, 0), (.075, .06), (.078, .075), (.045, .092)], P14, 10), rot=(0, -58, 0), loc=(-.44, 0, .295))
tube(curve([(-.15, 0, .32), (-.13, 0, .47), (0, 0, .545), (.13, 0, .47), (.165, 0, .29)], 3), .017, P24, 6)
K = 1.16
for o in set(bpy.context.scene.objects) - n0:
    move(o, scale=(K, K, K))
    move(o, rot=(0, -44, 0), loc=(HX, HY, HZ - .545 * K), about=(0, 0, .545 * K))
a = math.radians(-44)
rel = V((-.52 * K, 0, (.345 - .545) * K))
MX, MZ = HX + rel.x * C(a) + rel.z * S(a), HZ - rel.x * S(a) + rel.z * C(a)
print("じょうろの口", round(MX, 3), round(MZ, 3))
for dx, dy, r, sd in ((0, 0, .017, 0), (-.13, .05, .011, .3), (.12, -.04, .011, .6)):          # 水：切れない線と、下へ行くほど丸い粒
    x1, z1 = MX - .80 + dx, 1.12                                        # 落ちる所（植え込みの上）。放物線
    fall = lambda t: V((MX + .02 + (x1 - MX - .02) * t, HY - .06 * t + dy * (.3 + t), MZ + .01 - (MZ + .01 - z1) * (.10 * t + .90 * t * t)))
    tube([fall(k / 9) for k in range(10)], [r * (.8 + .5 * k / 9) for k in range(10)], P13, 5, "mizu")
    for t in ((.34, .55, .72, .86, .96) if sd == 0 else (.45 + sd * .1, .70 + sd * .1, .90)):
        c, d = fall(t), fall(t + .02) - fall(t)
        o = ball((0, 0, 0), (.026 + .026 * t) * (1 if sd == 0 else .75), P24 if sd == 0 else P13, 1, (1, 1, 2.1 - 1.0 * t), name="mizu")
        o.data.transform(Matrix.Translation(c) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())

# ================================================================ つた（西の柱型から軒へ）
sec("つた")


def leaf(p, n, s, spin):
    """葉1枚：裏が平ら、表のまん中が高い菱形。n は面の向き。"""
    n = V(n).normalized()
    u = V((0, 0, -1)) - n * V((0, 0, -1)).dot(n)
    u = (Matrix.Rotation(spin, 3, n) @ u).normalized()
    w = n.cross(u)
    p = V(p) + u * .42 * s - n * .05 * s                                    # 葉のつけ根が、つるの中
    bm = bmesh.new()
    v = [bm.verts.new(p + u * a * s + w * b * s + n * c * s) for a, b, c in ((-.45, 0, .06), (.05, .52, .0), (1.0, 0, .12), (.05, -.52, .0), (.15, 0, .30))]
    for i in range(4):
        bm.faces.new((v[i], v[(i + 1) % 4], v[4]))
    bm.faces.new((v[3], v[2], v[1], v[0]))
    return obj(bm, TSUTA, "tsuta")


def vine(pts, dens, s0, s1, n=(0, -1, 0)):
    p = curve(pts, 2)
    tube(p, .014, P8, 4, "tsuru")
    L = sum((a - b).length for a, b in zip(p, p[1:]))
    for k in range(int(L * dens)):
        i = R.randrange(len(p) - 1)
        c = p[i].lerp(p[i + 1], R.random())
        c.z = max(c.z, .24)
        nn = V(n) + V((rnd(-.5, .5), 0, rnd(-.1, .5)))
        leaf(c, nn, rnd(s0, s1) * 1.05, rnd(-1.9, 1.9))


vine([(-7.02, -.30, .0), (-6.95, -.275, .9), (-7.08, -.275, 1.8), (-6.92, -.275, 2.45), (-7.0, -.30, 2.72)], 18, .12, .17)
vine([(-7.0, -.31, 2.70), (-6.98, -.34, 3.0), (-7.0, -.28, 3.5), (-6.86, -.28, 4.2), (-6.98, -.28, 4.9), (-6.80, -.28, 5.6), (-6.9, -.31, 6.05), (-6.85, -.42, 6.35)], 18, .12, .18)
vine([(-6.95, -.29, 5.9), (-6.55, -.43, 6.36), (-6.0, -.43, 6.43), (-5.45, -.43, 6.38), (-5.0, -.43, 6.42)], 23, .11, .17)
vine([(-6.55, -.42, 6.38), (-6.5, -.29, 6.10), (-6.35, -.16, 5.85), (-6.42, -.15, 5.4), (-6.28, -.15, 4.95), (-6.32, -.15, 4.65)], 24, .09, .15)
vine([(-5.6, -.43, 6.38), (-5.55, -.44, 6.20), (-5.6, -.45, 6.02)], 26, .09, .14)

# ================================================================ 室外機（窓3と窓4の間。映画の缶で高さを合わせてある）
sec("室外機")
bx(3.97, 4.62, -.60, -.24, 3.30, 3.76, P6, .02, name="shitsugai")
disc(4.21, -.615, 3.53, .185, .03, P12, 12)
ring(4.21, -.63, 3.53, .175, .205, .035, P13, 12)
for i in range(3):
    a = PI * i / 3 + .3
    tube([(4.21 - .18 * C(a), -.628, 3.53 - .18 * S(a)), (4.21 + .18 * C(a), -.628, 3.53 + .18 * S(a))], .007, P13, 4)
disc(4.21, -.638, 3.53, .035, .03, P13, 6)
for z in (3.42, 3.50, 3.58, 3.66):
    bx(4.45, 4.58, -.608, -.59, z - .014, z + .014, P13, name="shitsugai")
for x in (4.06, 4.53):
    bx(x - .02, x + .02, -.62, -.10, 3.245, 3.285, P12, name="shitsugai")
    tube([(x, -.58, 3.25), (x, -.29, 3.12)], .014, P12, 5)
for x, k in ((4.09, 0), (4.50, 1)):
    lathe([(.075, 0), (.075, .025)], P13 if k else P10, 10, (x, -.42, 3.28))
tube(curve([(4.60, -.38, 3.42), (4.70, -.34, 3.38), (4.70, -.20, 3.42), (4.66, -.11, 3.62)], 3), .022, P2, 6)

# ================================================================ 中の面
sec("中の面")
for a, b in ((-6.86, -2.21), (2.21, 6.86)):                                # 1階：青緑の腰板
    bx(a, b, .11, .150, 0, 1.105, P4, name="koshiita")
    bx(a, b, .11, .165, 0, .12, P5, name="habaki")
    bx(a, b, .11, .175, 1.10, 1.15, P7, .008, name="mikiri")
    n = 8
    for i in range(1, n):
        x = a + (b - a) * i / n
        bx(x - .03, x + .03, .14, .163, .11, 1.105, P4, name="koshiita")
# 1階の東：出勤の札の棚
bx(5.35, 6.25, .11, .19, 1.38, 2.02, P7, .012, name="fuda")
bx(5.40, 6.20, .18, .196, 1.43, 1.97, P8, name="fuda")
for r in range(3):
    z = 1.44 + r * .178
    bx(5.40, 6.20, .185, .235, z, z + .035, P7, name="fuda")
    for c in range(6):
        if (r, c) in ((1, 4), (2, 1)):
            continue
        x = 5.425 + c * .13
        bx(x, x + .10, .198, .212, z + .02, z + .13 + (.03 if (r + c) % 4 == 0 else 0), (P6, P6, P14, P6, P4)[(r * 2 + c) % 5], name="fuda")
# 1階の西：上着掛け（赤いガウン、麦わら帽子、丸めたロープ）
bx(-4.55, -2.75, .11, .15, 1.88, 1.98, P7, .01, name="kake")
for i in range(5):
    x = -4.40 + i * .37
    tube([(x, .14, 1.93), (x, .23, 1.91), (x, .25, 1.96)], .014, P14, 5)
F = [[(-4.03 + dx + w * (j / 6 - .5), .175 + d * (1 - (j / 3 - 1) ** 2) + (.018 if j % 2 else 0), z) for j in range(7)] for z, w, d, dx in ((1.93, .10, .04, 0), (1.84, .40, .10, 0), (1.55, .42, .13, -.01), (1.22, .50, .12, .01), (.92, .58, .11, .0))]
sheet(F, [[(x, y + .02, z) for x, y, z in r] for r in F], P10, "gaun")
for dx in (-.21, .21):
    tube([(-4.03 + dx * .8, .25, 1.80), (-4.03 + dx * 1.25, .27, 1.50), (-4.03 + dx * 1.2, .27, 1.22)], [.06, .062, .075], P10, 7, "gaun")
bx(-4.24, -3.82, .29, .325, 1.38, 1.43, P14, name="gaun")
move(lathe([(.24, 0), (.24, .018), (.13, .03), (.125, .12), (.08, .15)], P9, 12), rot=(-78, 0, 0), loc=(-3.29, .17, 1.84))
move(lathe([(.135, .028), (.133, .055)], P10, 12), rot=(-78, 0, 0), loc=(-3.29, .17, 1.84))
for k in range(3):
    ring(-2.92, .20 + .025 * k, 1.72 - .012 * k, .15, .185, .03, P2 if k % 2 else P9, 12)
# 2階：柱、上の桁、絵コンテ、赤い糸、時計
for x in (-4.3, -2.3, 2.3, 4.3):
    bx(x - .07, x + .07, .10, .20, 3.18, 6.32, P7, name="naka_hashira")
bx(-6.86, 6.86, .10, .24, 6.30, 6.498, P8, name="naka_keta")
bx(-6.86, 6.86, .10, .155, 3.19, 3.33, P7, name="naka_habaki")
bx(-2.24, 2.24, .10, .145, 5.02, 5.08, P7, name="naka_nageshi")
bx(-1.95, 1.95, .11, .135, 3.95, 4.98, P9, .01, name="konte_ban")
pins = []
for i in range(8):
    c, r = i % 4, i // 4
    cx, cz, t = -1.42 + c * .94 + rnd(-.03, .03), 4.72 - r * .48, rnd(-6, 6)
    if i == 6:
        t = -24
        cz -= .05
    n0 = set(bpy.context.scene.objects)
    bx(cx - .23, cx + .23, .13, .145, cz - .165, cz + .165, P6, name="konte")
    f = lambda pts: [(cx - a, cz + b) for a, b in pts]                      # 中から見て正しい向き
    y = .1455
    bx(cx - .205, cx + .205, .14, .150, cz - .10, cz + .14, (P24, P14, P5, P2)[(i * 3) % 4], name="konte")
    art = {0: [([(-.2, -.10), (.2, -.10), (.06, .06), (0, 0), (-.08, .09)], P12)],
           1: [([(-.03, -.10), (.03, -.10), (.03, .02), (-.03, .02)], P12), (ngon(0, .05, .035, n=7), P12)],
           2: [([(-.16, -.10), (-.06, -.10), (-.06, .06), (-.16, .06)], P11), ([(.02, -.10), (.16, -.10), (.16, .0), (.02, .0)], P14)],
           3: [(ngon(.03, .02, .085, .07, 8), P10), (ngon(-.12, -.05, .025, n=6), P12)],
           4: [([(-.18, -.10), (.0, -.10), (-.02, .10), (-.16, .10)], P18), (ngon(.12, -.06, .025, n=6), P6)],
           5: [([(-.2, -.10), (.2, -.10), (.2, -.05), (-.2, -.02)], P8), (ngon(.1, .07, .04, n=8), P6)],
           6: [(star(0, .02, .10), P10)],
           7: [([(-.05, -.10), (.09, -.10), (.09, .08), (-.05, .12)], P13), ([(-.18, -.10), (-.10, -.10), (-.10, .0), (-.18, .0)], P10)]}[i]
    for pts, m in art:
        prism([(cx - a, cz + b) for a, b in pts], .012, m, (0, .152, 0), name="konte")
    for q in (-.145,):
        bx(cx - .15, cx + .13, .14, .149, cz + q, cz + q + .014, P12, name="konte")
    ball((cx, .152, cz + .15), .016, P10, 1)
    for o in set(bpy.context.scene.objects) - n0:
        move(o, rot=(0, t, 0), about=(cx, .15, cz + .15))
    pins.append((cx, .163, cz + .15))
tube([pins[0], pins[1], pins[5], pins[2], pins[3], pins[7]], .006, P10, 4)
disc(-3.30, .115, 5.42, .24, .06, P7, 14)
disc(-3.30, .165, 5.42, .205, .02, P6, 14)
for i in range(4):
    a = PI / 2 * i
    disc(-3.30 + .165 * C(a), .17, 5.42 + .165 * S(a), .014, .022, P12, 5)
tube([(-3.30, .192, 5.42), (-3.37, .192, 5.50)], .012, P12, 4)
tube([(-3.30, .192, 5.42), (-3.27, .192, 5.57)], .008, P12, 4)
# 2階の東：額に入れた最初の1本の絵（大きな丸と小さな人）
bx(2.85, 3.95, .11, .16, 5.15, 6.05, P8, .014, name="gaku_e")
bx(2.92, 3.88, .15, .168, 5.22, 5.98, P4, name="gaku_e")
for pts, m, k in ((ngon(3.45, 5.62, .24, n=14), P14, 1), ([(2.92, 5.22), (3.88, 5.22), (3.88, 5.40), (3.5, 5.46), (2.92, 5.36)], P8, 2), (ngon(3.18, 5.545, .036, n=7), P6, 3), ([(3.15, 5.38), (3.21, 5.38), (3.215, 5.52), (3.145, 5.52)], P10, 3)):
    prism(pts, .012, m, (0, .166 + .006 * k, 0), name="gaku_e")

# ================================================================ まとめ
obs = list(bpy.context.scene.objects)
bpy.context.view_layer.update()
SEC.append(["", len(obs)])
tot = 0
for (k, a), (_, b) in zip(SEC, SEC[1:]):
    t = 0
    for o in obs[a:b]:
        o.data.calc_loop_triangles()
        t += len(o.data.loop_triangles)
    tot += t
    print("  %-12s %6d" % (k, t))
print("  合計", tot)
if os.environ.get("KUWASHIKU"):
    d = {}
    for o in obs:
        k = o.name.split(".")[0]
        d[k] = d.get(k, 0) + len(o.data.loop_triangles)
    print(sorted(d.items(), key=lambda q: -q[1])[:40])
for o in obs:
    zs = [v.co.z for v in o.data.vertices]
    if o.name.startswith("garasu"):
        continue
    if max(zs) > 2.76 or o.name.startswith("mizu"):
        if min(zs) < 2.25 and not o.name.startswith("mizu"):
            print("2.75 をまたぐ", o.name, round(min(zs), 2), round(max(zs), 2))
        o.name = "ue_" + o.name
save(HERE, "sha_omote", wake=("ue", "garasu"))
open(os.path.join(HERE, "atari.txt"), "w").close()
