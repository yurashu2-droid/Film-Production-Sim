"""空き地の物置：引退した貨車（作り直し）。  python dougu/bl.py x_akichi_kasha/build_akichi_kasha.py
環境変数 ARA=<出す.blend>  見えない面を捨てる前の形だけを、そこへ書いて終わる（早い。浮いた部品の確かめ用）"""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
R = random.Random(11)
U = R.uniform
ITAA, ITAB, ITAC = mat("itaA", "#914F39"), mat("itaB", "#A9654A"), mat("itaC", "#6F3D34")
KIJI, SHIRAKI = mat("kiji", "#C39A68"), mat("shiraki", "#DDBF8B")
TETSU, TETSU2 = mat("tetsu", "#3D4450", .6), mat("tetsu2", "#5E6B75", .55)
YANE, YANE2, SABI = mat("yane", "#7F8F8E"), mat("yane2", "#697B80"), mat("sabi", "#C9743C")
MIDORI, AI, SHIRO = mat("midori", "#35897F"), mat("ai", "#2F6697"), mat("shiro", "#EFE6CF")
AKA, KIN, KUSA = mat("aka", "#CC4638"), mat("kin", "#EDB93C", .5), mat("kusa", "#6FA23F")
MIZU, HIKARI = mat("mizu", "#A5D8E6", .25), mat("hikari", "#FFF0A8", .5, 0, 1.6)

_seen = set()


def kazu(label):
    """区切りごとの三角形の数を出す。"""
    n = 0
    for o in bpy.context.scene.objects:
        if o.type == "MESH" and o.name not in _seen:
            _seen.add(o.name)
            n += sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("三角形 %-10s %d" % (label, n))


# ================================================================ 自分の道具
FRONT, BACK = (lambda s, t, d: (s, -d, t)), (lambda s, t, d: (s, d, t))
LEFT, RIGHT = (lambda s, t, d: (-d, s, t)), (lambda s, t, d: (d, s, t))


def multi(o, idx, mats):
    for m in mats[1:]:
        o.data.materials.append(m)
    for p, i in zip(o.data.polygons, idx):
        p.material_index = i
    return o


def plank(fn, s0, s1, t0, t1, d0, d1, col, chips=(), inner=None, c=.017, tilt=0.0, bare=None, name="ita"):
    """板1枚。外の上下の角を落とす。塗りのはげは、面の中を切り分けて木地の色にする（重ねない）。
    chips： ("b"下から | "t"上から, 左, 右, 深さ m)、("l"左の端 | "r"右の端, 長さ)"""
    inner, bare = inner or KIJI, bare or KIJI
    H0, H1 = t0 + c, t1 - c
    h = H1 - H0
    ln = max(.01, s1 - s0)
    L = next((q[1] for q in chips if q[0] == "l"), 0)
    Rr = next((q[1] for q in chips if q[0] == "r"), 0)
    lb = s0 + L * U(.75, 1.2) if L else s0
    lt = s0 + L * U(.75, 1.2) if L else s0
    rb = s1 - Rr * U(.75, 1.2) if Rr else s1
    rt = s1 - Rr * U(.75, 1.2) if Rr else s1
    lm = [(lb + (lt - lb) * f + L * k, H0 + h * f) for f, k in ((U(.15, .45), U(-.05, .38)), (U(.55, .85), -U(-.08, .34)))] if L else []
    rm = [(rb + (rt - rb) * f - Rr * k, H0 + h * f) for f, k in ((U(.15, .45), -U(-.05, .34)), (U(.55, .85), U(-.08, .38)))] if Rr else []
    lo, hi, polys = [s0], [s1], []
    lowb, topb = [], []
    path = [(lb, H0)]
    if L:
        lo.append(lb)
        polys.append(([(s0, H0), (lb, H0), *lm, (lt, H1), (s0, H1)], bare))
        lowb.append((s0, lb))
        topb.append((s0, lt))
    for _, a, b, dp in sorted(q for q in chips if q[0] == "b"):
        w, dp = b - a, min(dp, h * .86)
        q = [(a, H0), (a + w * U(.04, .10), H0 + dp * U(.35, .6)), (a + w * U(.18, .30), H0 + dp), (a + w * U(.42, .56), H0 + dp * U(.55, .85)), (a + w * U(.66, .74), H0 + dp * U(.2, .45)), (a + w * U(.86, .94), H0 + dp * U(.3, .5)), (b, H0)]
        path += q
        lo += [a, b]
        lowb.append((a, b))
        polys.append((q, bare))
    path.append((rb, H0))
    if Rr:
        lo.append(rb)
        polys.append(([(s1, H0), (rb, H0), *rm, (rt, H1), (s1, H1)], bare))
        lowb.append((rb, s1))
        topb.append((rt, s1))
    lo.append(s1)
    path += rm + [(rt, H1)]
    if Rr:
        hi.append(rt)
    for _, a, b, dp in sorted((q for q in chips if q[0] == "t"), reverse=True):
        w, dp = b - a, min(dp, h * .86)
        q = [(b, H1), (b - w * U(.05, .12), H1 - dp * U(.4, .7)), (b - w * U(.28, .42), H1 - dp), (b - w * U(.52, .64), H1 - dp * U(.4, .6)), (b - w * U(.80, .92), H1 - dp * U(.25, .5)), (a, H1)]
        path += q
        hi += [b, a]
        topb.append((a, b))
        polys.append((q, bare))
    path.append((lt, H1))
    if L:
        hi.append(lt)
    hi.append(s0)
    path += lm[::-1]
    path = [p for i, p in enumerate(path) if i == 0 or p != path[i - 1]]
    polys.insert(0, (path, col))
    bm, vs = bmesh.new(), {}

    def v(s, t, d):
        k = (round(s, 5), round(t, 5), round(d, 5))
        if k not in vs:
            vs[k] = bm.verts.new(fn(s, t + (tilt * ((s - s0) / ln - .5) if d > d0 else 0), d))   # 傾けるのは表だけ（中のすき間から光がもれない）
        return vs[k]
    mats, idx = [], []

    def face(q, m):
        r = []
        for x in q:
            if x not in r:
                r.append(x)
        if len(r) < 3:
            return
        if m not in mats:
            mats.append(m)
        bm.faces.new(r)
        idx.append(mats.index(m))
    for q, m in polys:
        face([v(s, t, d1) for s, t in q], m)
    for p, q in zip(lo, lo[1:]):
        m = bare if any(a - 1e-6 <= p and q <= b + 1e-6 for a, b in lowb) else col
        face([v(p, t0, d1 - c), v(q, t0, d1 - c), v(q, H0, d1), v(p, H0, d1)], m)
    for q, p in zip(hi, hi[1:]):
        m = bare if any(a - 1e-6 <= p and q <= b + 1e-6 for a, b in topb) else col
        face([v(p, t1, d1 - c), v(q, t1, d1 - c), v(q, H1, d1), v(p, H1, d1)], m)
    face([v(s, t0, d1 - c) for s in lo] + [v(s1, t0, d0), v(s0, t0, d0)], col)
    face([v(s, t1, d1 - c) for s in hi] + [v(s0, t1, d0), v(s1, t1, d0)], col)
    face([v(s0, t0, d0), v(s1, t0, d0), v(s1, t1, d0), v(s0, t1, d0)], inner)
    for s, m in ((s0, bare if L else col), (s1, bare if Rr else col)):
        face([v(s, t0, d0), v(s, t0, d1 - c), v(s, H0, d1), v(s, H1, d1), v(s, t1, d1 - c), v(s, t1, d0)], m)
    return multi(obj(bm, mats[0], name), idx, mats)


def beam(a, b, w, h, m, up=(0, 0, 1), bevel=0, name="hari"):
    """a から b へ渡す角材。w 横、h は up 向きの厚み。"""
    a, b = V(a), V(b)
    t = (b - a).normalized()
    s = t.cross(V(up)).normalized()
    u = s.cross(t)
    o = box((0, 0, 0), (w, h, (b - a).length), m, bevel, name=name)
    o.data.transform(Matrix.Translation((a + b) / 2) @ Matrix((s, u, t)).transposed().to_4x4())
    if Matrix((s, u, t)).determinant() < 0:
        o.data.flip_normals()
    return o


def aim(o, p, d):
    """z の向きに作った物を、点 p から d の向きへ。"""
    o.data.transform(Matrix.Translation(V(p)) @ V((0, 0, 1)).rotation_difference(V(d).normalized()).to_matrix().to_4x4())
    return o


def torus(c, rr, r, m, n=14, k=5, rot=(0, 0, 0), name="wa"):
    """輪。軸は z。"""
    bm = bmesh.new()
    g = [[bm.verts.new(((rr + r * math.cos(6.2832 * j / k)) * math.cos(6.2832 * i / n), (rr + r * math.cos(6.2832 * j / k)) * math.sin(6.2832 * i / n), r * math.sin(6.2832 * j / k))) for j in range(k)] for i in range(n)]
    for i in range(n):
        for j in range(k):
            bm.faces.new((g[i][j], g[(i + 1) % n][j], g[(i + 1) % n][(j + 1) % k], g[i][(j + 1) % k]))
    return obj(bm, m, name, c, rot)


def tuft(x, y, z, n=5, h=.2, m=None, lean=(0, 0)):
    """草ひと株。葉は三角の錐。"""
    bm = bmesh.new()
    for i in range(n):
        a = 6.2832 * (i + R.random() * .6) / n
        hh, w = h * U(.65, 1.1), h * .13
        d = V((math.cos(a), math.sin(a), 0))
        s = V((-d.y, d.x, 0))
        b = d * h * .1
        tip = bm.verts.new(b + d * hh * .5 + V((lean[0], lean[1], hh)))
        q = [bm.verts.new(p) for p in (b + s * w - V((0, 0, .03)), b - s * w - V((0, 0, .03)), b + d * w * 1.3 - V((0, 0, .03)))]
        for f in ((q[0], q[1], tip), (q[1], q[2], tip), (q[2], q[0], tip)):
            bm.faces.new(f)
    return obj(bm, m or KUSA, "kusa", (x, y, z))


def byou(p, n, r=.026, m=None):
    """びょうの頭（四角いすい台）。"""
    return aim(lathe([(r, -.004), (r * .55, .02)], m or TETSU, 4, name="byou"), p, n)


def zr(y):
    """屋根の上の面の高さ。"""
    return 3.30 - .56 * (abs(y) / 1.56) ** 2.2


def kata(y):
    """屋根の傾き（度）。y のところで寝かせる物に使う。"""
    return -math.copysign(math.degrees(math.atan(.56 * 2.2 / 1.56 * (abs(y) / 1.56) ** 1.2)), y)


def arc(x0, x1, up, thick, m, half=1.53, n=8, name="yane"):
    ys = [-half + 2 * half * i / n for i in range(n + 1)]
    sec = [(y, zr(y) + up) for y in ys] + [(y, zr(y) + up - thick) for y in reversed(ys)]
    return loft([[(x, y, z) for y, z in sec] for x in (x0, x1)], m, name=name)


def nuno(P, off, m, name="nuno", col=None):
    """布・シート。P[i][j] は表の点、off は裏への厚みの向き。col(i, j) で升ごとの色。"""
    bm = bmesh.new()
    n, k = len(P), len(P[0])
    A = [[bm.verts.new(p) for p in r] for r in P]
    B = [[bm.verts.new(V(p) + V(off)) for p in r] for r in P]
    mats, idx = [m], []

    def face(q, c):
        if c not in mats:
            mats.append(c)
        bm.faces.new(q)
        idx.append(mats.index(c))
    for i in range(n - 1):
        for j in range(k - 1):
            c = col(i, j) if col else m
            face((A[i][j], A[i + 1][j], A[i + 1][j + 1], A[i][j + 1]), c)
            face((B[i][j], B[i][j + 1], B[i + 1][j + 1], B[i + 1][j]), c)
    rim = [(i, 0) for i in range(n)] + [(n - 1, j) for j in range(1, k)] + [(i, k - 1) for i in range(n - 2, -1, -1)] + [(0, j) for j in range(k - 2, 0, -1)]
    for a, b in zip(rim, rim[1:] + rim[:1]):
        c = col(min(a[0], b[0], n - 2), min(a[1], b[1], k - 2)) if col else m
        face((A[a[0]][a[1]], A[b[0]][b[1]], B[b[0]][b[1]], B[a[0]][a[1]]), c)
    return multi(obj(bm, m, name), idx, mats)


def nami(w, l, m, amp=.016, pitch=.12, name="namiita"):
    """波板。原点が真ん中、山は y の向きに走り、z が表。"""
    n = max(2, round(w / pitch) * 2)
    xs = [-w / 2 + w * i / n for i in range(n + 1)]
    sec = [(x, amp if i % 2 else -amp) for i, x in enumerate(xs)]
    sec += [(x, z - .010) for x, z in reversed(sec)]
    return loft([[(x, y, z) for x, z in sec] for y in (-l / 2, l / 2)], m, name=name)


def toi(a, b, r, m, name="toi"):
    """半分の丸の雨どい。"""
    a, b = V(a), V(b)
    k = [math.pi + math.pi * i / 4 for i in range(5)]
    sec = [(r * math.cos(q), r * math.sin(q)) for q in k] + [(r * .78 * math.cos(q), r * .78 * math.sin(q)) for q in reversed(k)]
    return loft([[p + V((0, y, z)) for y, z in sec] for p in (a, b)], m, name=name)


def pail(x, y, z, r, h, m, tilt=(0, 0, 0), te=True, n=8):
    o = lathe([(r * .74, 0), (r, h * .90), (r * 1.09, h * .90), (r * 1.09, h), (r * .90, h), (r * .68, h * .15)], m, n, name="baketsu")
    q = [o]
    if te:
        q.append(tube([(-r, 0, h * .95), (-r * .75, -r * .72, h * .80), (0, -r * 1.10, h * .66), (r * .75, -r * .72, h * .80), (r, 0, h * .95)], .010, TETSU, 4))
    for p in q:
        move(p, (x, y, z), tilt)
    return o


def chochin(x, y, z, s=1.0, n=8, m=None, band=None):
    m, band = m or SHIRO, band or AKA
    o = lathe([(.075, -.21), (.085, -.165), (.16, -.075), (.16, .075), (.085, .165), (.075, .21)], m, n, name="chochin")
    paint(o, TETSU, lambda c, q: abs(c.z) > .165)
    paint(o, band, lambda c, q: .08 < abs(c.z) < .165)
    return move(o, (x, y, z), scale=(s, s, s))


def hachi(x, y, z, s=1.0, m=None, n=7):
    return lathe([(.075 * s, 0), (.10 * s, .13 * s), (.125 * s, .13 * s), (.125 * s, .18 * s), (.09 * s, .165 * s)], m or SABI, n, (x, y, z), name="hachi")


# ================================================================ 足回り
MX = (-3.55, -2.55, -1.45, -.2, 1.0, 2.25, 3.35)
for i, x in enumerate(MX):
    l = 2.70 + U(-.08, .06) if i in (1, 5) else U(2.72, 2.88)
    box((x, U(-.02, .02), .06), (.24, l, .12), [KIJI, ITAC, ITAC, KIJI, ITAC, ITAC, KIJI][i], .014, (0, 0, U(-3, 3)), name="makuragi")
for y in (-.55, .55):
    prism([(-.06, 0), (.06, 0), (.015, .03), (.035, .06), (.035, .085), (-.035, .085), (-.035, .06), (-.015, .03)], 7.55, TETSU2, (-.075, y, .12), (0, 0, 90), name="rail")
    box((-3.77, y, .265), (.17, .15, .15), SABI, .02, name="kurumadome")
    beam((-3.70, y, .24), (-3.50, y, .20), .10, .06, SABI, name="kurumadome")
    box((0, y, .245), (6.9, .14, .10), TETSU, 0, name="daiwaku")
for s in (-1, 1):
    box((0, s * 1.34, .265), (7.0, .12, .17), TETSU, 0, name="daiwaku")
    box((0, s * 1.345, .188), (7.0, .16, .025), TETSU2, 0, name="daiwaku_fuchi")
    box((s * 3.44, 0, .265), (.12, 2.56, .17), TETSU, 0, name="daiwaku")
box((0, 0, .29), (6.8, 2.6, .03), TETSU, 0, name="yukashita")
for i in range(16):                                                   # 床板（奥行の向き）
    w = 6.72 / 16
    box((-3.36 + w * (i + .5), 0, .327), (w - .02, 2.48, .046), [KIJI, KIJI, SHIRAKI, KIJI, ITAB, KIJI, KIJI, SHIRAKI][(i * 5 + 1) % 8], 0, name="yuka")

for sy in (-1, 1):
    for x in (-2.45, 2.35):                                           # 軸箱守・軸箱・板ばね
        prism([(-.40, .33), (-.30, .20), (-.14, .04), (-.10, .04), (-.10, .22), (.10, .22), (.10, .04), (.14, .04), (.30, .20), (.40, .33)], .04, TETSU, (x, sy * 1.42, 0), name="jikubakomori")
        box((x, sy * 1.465, .12), (.21, .09, .17), SABI, .02, name="jikubako")
        lathe([(.062, 0), (.062, .022), (.035, .032)], TETSU2, 7, (x, sy * 1.505, .125), (sy * -90, 0, 0), name="jikubako_futa")
        for k, l in enumerate((.95, .80, .62, .42)):
            st = [-l / 2 + l * i / 4 for i in range(5)]
            zc = [.214 + .024 * (3 - k) + .050 * (q / .475) ** 2 for q in st]
            loft([[(x + q, sy * 1.455, z), (x + q, sy * 1.515, z), (x + q, sy * 1.515, z + .022), (x + q, sy * 1.455, z + .022)] for q, z in zip(st, zc)], TETSU2, name="itabane")
        box((x, sy * 1.485, .255), (.075, .085, .115), TETSU, .012, name="itabane_obi")
        for q in (-.465, .465):
            box((x + q, sy * 1.455, .335), (.055, .12, .075), SABI, 0, name="itabane_tsuri")
for s in (-1, 1):                                                     # 連結器（上から見た形を厚くした物）
    box((s * 3.60, 0, .265), (.26, .17, .15), SABI, .015, name="renketsu")
    o = prism([(-.21, 0), (.21, 0), (.21, .19), (.12, .32), (.03, .28), (.08, .14), (-.07, .14), (-.15, .32), (-.21, .28)], .26, SABI, bevel=.0, name="renketsu_te")
    o.data.transform(Matrix.Translation((s * 3.68, 0, .265)) @ Matrix.Rotation(math.radians(90 * -s), 4, "Z") @ Matrix.Rotation(math.radians(-90), 4, "X"))
kazu("足回り")

# ================================================================ 板の壁
DI, DO, EI, EO = 1.24, 1.30, 3.36, 3.42
ZB = [.35 + .235 * i for i in range(11)]


def kabe(fn, side, bays, d0, d1, chips=(), new=(), tsugi=(), rows=range(10), hage=()):
    """side 名前。bays 区画（柱から柱）。chips {(区画, 段): はげ}、new 新しい継ぎ板、tsugi {(区画, 段): 継ぎ目の割合}
    hage (区画, 下の段, 左, 右)：板の合わせ目をまたぐ、すり切れ"""
    chips, tsugi = {k: list(v) for k, v in dict(chips).items()}, dict(tsugi)
    for b, i, l, r in hage:
        chips.setdefault((b, i), []).append(("t", l, r, U(.045, .085)))
        chips.setdefault((b, i + 1), []).append(("b", l + (r - l) * U(.05, .2), r + (r - l) * U(-.15, .12), U(.06, .11)))
    for b, (a0, a1) in enumerate(bays):
        for i in rows:
            col = ITAC if i < 2 else ITAB if R.random() < .30 else ITAA
            q = [(a0 + U(0, .012), a1 - U(0, .012))]
            if (b, i) in tsugi:
                m = a0 + (a1 - a0) * tsugi[b, i]
                q = [(q[0][0], m), (m, q[0][1])]
            for j, (s0, s1) in enumerate(q):
                c = SHIRAKI if (side, b, i, j) in new else col if j == 0 or i < 2 else {ITAA: ITAB, ITAB: ITAA}[col]
                plank(fn, s0, s1, ZB[i], ZB[i + 1], d0, d1 + U(0, .013), c, [p for p in chips.get((b, i), ()) if p[0] in "lr" and (p[0] == "l") == (j == 0) or p[0] in "bt" and s0 < p[1] and p[2] < s1] if c is not SHIRAKI else (),
                      inner=ITAB if R.random() < .16 else KIJI, tilt=U(-.007, .007))


F0, F1, W0, W1 = -3.42, -.99, -2.75, -1.65                             # 正面の左。窓の穴は 5～7 段め
kabe(FRONT, "mae", [(F0, F1)], DI, DO, {
    (0, 0): [("r", .30)], (0, 1): [("r", .17)], (0, 2): [("l", .16)], (0, 3): [("r", .34)], (0, 4): [("r", .15)]},
    new={("mae", 0, 0, 0)}, tsugi={(0, 0): .46, (0, 3): .66, (0, 8): .38}, rows=(0, 1, 2, 3, 4, 8, 9), hage=((0, 1, -3.05, -2.45), (0, 8, -2.0, -1.45)))
kabe(FRONT, "mae2", [(F0, W0), (W1, F1)], DI, DO, {(0, 5): [("l", .13)], (1, 6): [("r", .12)]}, rows=(5, 6, 7), hage=((1, 5, -1.50, -1.18),))
kabe(FRONT, "migi", [(1.04, 3.42)], DI, DO)                            # 戸のうしろ（中から見える）
BX = (-3.42, -2.25, -.80, .90, 2.20, 3.42)
kabe(BACK, "ura", list(zip(BX, BX[1:])), DI, DO, {
    (0, 0): [("l", .28)], (0, 1): [("l", .15)], (1, 0): [("r", .35)], (1, 1): [("r", .18)], (1, 4): [("l", .17)],
    (3, 4): [("l", .20)], (3, 5): [("l", .34)], (4, 0): [("r", .4)], (4, 1): [("r", .22)], (4, 2): [("r", .12)], (4, 8): [("l", .2)]},
    new={("ura", 1, 6, 0)}, tsugi={(0, 2): .62, (1, 1): .4, (3, 3): .55, (4, 7): .42, (3, 8): .35},
    hage=((0, 0, -2.95, -2.45), (3, 0, 1.15, 1.80), (4, 5, 2.55, 3.10), (1, 2, -1.75, -1.25)))
YL, YR = (-1.30, .30, 1.30), (-1.30, .0, 1.30)
kabe(LEFT, "hidari", list(zip(YL, YL[1:])), EI, EO, {
    (0, 0): [("l", .34)], (0, 1): [("l", .18)], (1, 0): [("r", .3)], (1, 7): [("r", .16)], (0, 7): [("l", .14)]},
    new={("hidari", 0, 3, 0)}, tsugi={(0, 5): .58, (0, 8): .3}, hage=((0, 0, -.75, -.15), (1, 2, .50, 1.0)))
kabe(RIGHT, "migite", list(zip(YR, YR[1:])), EI, EO, {
    (0, 0): [("l", .35)], (1, 0): [("r", .3)], (1, 1): [("r", .16)]}, tsugi={(0, 6): .45, (1, 4): .6}, hage=((0, 6, -1.12, -.65),))


def yw(z):
    """妻の板の、高さ z での幅の半分（屋根の下の面まで）。"""
    return min(1.30, 1.56 * (max(0, 3.262 - z) / .56) ** (1 / 2.2))


for sx in (-1, 1):                                                    # 屋根の下の丸い所も、横板 3 段
    for k, (z0, z1, m) in enumerate(((2.70, 2.93, ITAA), (2.93, 3.14, ITAB), (3.14, 3.26, ITAA))):
        rr = [(yw(z), z) for z in [z0 + (z1 - z0) * f for f in ((0, .35, .7, 1) if k == 0 else (0, .5, 1) if k == 1 else (0, .6))]]
        prism([(-y, z) for y, z in rr] + ([(0, 3.262)] if k == 2 else []) + [(y, z) for y, z in reversed(rr)], .06 + .008 * (k % 2), m, (sx * 3.39, 0, 0), (0, 0, 90), name="tsuma")
kazu("板の壁")

# ================================================================ 骨
for sx in (-1, 1):
    for sy in (-1, 1):
        box((sx * 3.435, sy * 1.335, 1.53), (.135, .135, 2.36), TETSU, .012, name="sumi")
        box((sx * 3.435, sy * 1.345, .46), (.19, .16, .22), TETSU, .02, name="sumi_ashi")
for x in (-.995, 1.04):                                               # 戸口の柱
    box((x, -1.32, 1.52), (.09, .16, 2.34), TETSU, .01, name="toguchi")
box((.02, -1.30, 2.68), (2.10, .13, .07), ITAC, 0, name="kamoi")
box((.02, -1.345, .345), (2.10, .20, .035), TETSU2, .008, name="shikii")
beam((-3.38, -1.375, .40), (-1.04, -1.375, 1.36), .09, .07, TETSU, (0, 1, 0), name="sujikai")
for x, z, a in ((-3.27, .47, 0), (-1.12, 1.33, 0)):                   # 筋交いの先の当て板
    box((x, -1.40, z), (.20, .03, .20), TETSU, 0, (0, -22, 0), name="ateita")
    for dx, dz in ((-.05, -.03), (.05, .03)):
        byou((x + dx, -1.415, z + dz), (0, -1, 0), .022, TETSU2)
for x in BX[1:-1]:
    box((x, 1.33, 1.525), (.085, .14, 2.35), TETSU, 0, name="hone")
    box((x, 1.40, .46), (.17, .03, .20), TETSU, 0, name="ateita")
    byou((x, 1.415, .50), (0, 1, 0), .022, TETSU2)
beam((3.38, 1.37, .42), (2.24, 1.37, 2.62), .08, .06, TETSU, (0, 1, 0), name="sujikai")
for sx, y in ((-1, .30), (1, .0)):
    box((sx * 3.455, y, 1.70), (.09, .085, 2.75 if sx < 0 else 2.72), TETSU, 0, name="hone")
    box((sx * 3.50, y, .46), (.03, .17, .20), TETSU, 0, name="ateita")
for z in (.62, 1.45, 2.45):
    byou((-3.435, -1.4025, z), (0, -1, 0))
    byou((-.995, -1.40, z), (0, -1, 0), .022)
    byou((-3.5025, -1.335, z + .05), (-1, 0, 0))
    byou((-3.5025, 1.335, z + .05), (-1, 0, 0))
for sy in (-1, 1):                                                    # 軒桁と、垂木の鼻
    box((0, sy * 1.27, 2.79), (6.86, .09, .18), ITAC, 0, name="nokigeta")
    for i in range(13):
        x = -3.3 + .55 * i + U(-.03, .03)
        y1 = 1.36 if (sy, i) == (1, 4) else 1.505
        beam((x, sy * 1.25, zr(1.25) - .088), (x, sy * y1, zr(y1) - .088), .075, .072, SHIRAKI, name="taruki")
kazu("骨")

# ================================================================ 屋根
W = 7.06 / 7
for i in range(7):
    o = arc(-3.53 + W * i, -3.53 + W * (i + 1), [0, .008, 0, .007, .001, .009, 0][i], .05, [YANE, YANE, YANE2, SABI, YANE, YANE2, YANE][i], half=1.53)
    paint(o, ITAB, lambda c, n: n.z < -.3)
for i in range(1, 7):
    x, bm = -3.53 + W * i, bmesh.new()                                # はぜ（三角の山のすじ）
    g = [[bm.verts.new((x + dx, y, zr(y) + up)) for dx, up in ((-.05, -.006), (0, .045), (.05, -.006))] for y in [-1.535 + 3.07 * k / 8 for k in range(9)]]
    for a, b in zip(g, g[1:]):
        for k in (0, 1):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    for r in (g[0], g[-1]):
        bm.faces.new(r)
    o = obj(bm, SABI if i == 3 else YANE2 if i == 5 else YANE, "yane_tsugi")
    if sum(p.normal.z for p in o.data.polygons) < 0:
        o.data.flip_normals()
for sy in (-1, 1):
    box((0, sy * 1.535, 2.742), (7.04, .036, .095), TETSU2, 0, name="noki_fuchi")
for sx in (-1, 1):                                                    # 白い破風板
    a, b = sorted((sx * 3.50, sx * 3.61))
    if sx < 0:
        arc(a, b, .035, .15, SHIRO, 1.565, 10, name="hafu")
    else:                                                             # 右は、欠けた所にさびた鉄の当て
        for y0, y1, m, up, t in ((-1.565, .52, SHIRO, .035, .15), (.52, .98, SABI, .022, .12), (.98, 1.565, SHIRO, .035, .15)):
            k = max(2, round((y1 - y0) / .31))
            ys = [y0 + (y1 - y0) * i / k for i in range(k + 1)]
            sec = [(y, zr(y) + up) for y in ys] + [(y, zr(y) + up - t) for y in reversed(ys)]
            loft([[(x, y, z) for y, z in sec] for x in (a, b)], m, name="hafu")
for x in (-2.3, -1.15, 0, 1.15, 2.3):                                 # 中の丸い骨
    arc(x - .035, x + .035, -.046, .07, KIJI, 1.235, 6, name="yane_hone")
for x, y in ((-.12, -.42), (2.35, -.46)):                              # きのこ形の換気筒
    o = lathe([(.18, -.06), (.13, .025), (.12, .10), (.235, .095), (.21, .14), (.08, .185)], YANE2 if x < 0 else SABI, 10, (x, y, zr(y)), name="kankitou")
    for v in o.data.vertices:                                         # すそは屋根の傾きに沿わせる
        if v.co.z < zr(y) - .05:
            v.co.z = zr(v.co.y) - .015


def koke(cx, cy, rx, ry, k=10):
    """苔の盛り（2段）。軒より外は、下へたれる。"""
    bm, rs = bmesh.new(), []
    q0 = [U(.78, 1.2) for _ in range(k)]
    for f, up in ((1, -.012), (.88, .050), (.60, .056), (.44, .105)):
        rs.append([])
        for i in range(k):
            a = 6.2832 * i / k
            y = cy + ry * f * q0[i] * math.sin(a)
            z = zr(y) + up if abs(y) < 1.54 else zr(1.54) + up - (abs(y) - 1.54) * 1.4
            rs[-1].append(bm.verts.new((cx + rx * f * q0[i] * math.cos(a), y, z)))
    for a, b in zip(rs, rs[1:]):
        for i in range(k):
            bm.faces.new((a[i], a[(i + 1) % k], b[(i + 1) % k], b[i]))
    bm.faces.new(rs[-1])
    o = obj(bm, KUSA, "koke")
    if sum(p.normal.z * p.area for p in o.data.polygons) < 0:
        o.data.flip_normals()
    return o


koke(-2.05, -1.10, 1.00, .50, 11)
koke(.62, -1.18, .52, .36, 9)
koke(-1.9, .95, .75, .42, 9)
for x, y, h in ((-2.75, -1.32, .24), (-2.38, -1.46, .32), (-1.95, -1.25, .36), (-1.55, -1.45, .26), (-1.2, -1.30, .24), (.42, -1.38, .26), (.85, -1.28, .30), (-1.7, 1.15, .24), (3.0, -1.36, .18)):
    tuft(x, y, zr(y) + .045, 6, h)
for x, y, h in ((-2.12, -1.36, .32), (.62, -1.40, .27)):              # たんぽぽ
    tube([(x, y, zr(y)), (x - .02, y - .04, zr(y) + h)], .010, KUSA, 3)
    ball((x - .02, y - .04, zr(y) + h), .055, KIN, 1, (1, 1, .6))
B0 = V((-.62, -1.20, zr(1.20) + .115))                                 # とどかなくなったボール
soft(paint(ball(B0, .135, SHIRO, 2), AKA, lambda c, n: abs((c - B0).normalized().dot(V((.5, -.3, .8)).normalized())) < .28), 60)
tuft(-.62, -1.42, zr(1.42), 7, .16)

SX = [.25 + 1.70 * i / 7 for i in range(8)]                           # 裏のブルーシート：屋根から雨どいの外へたらす
P = []
for i, x in enumerate(SX):
    r = []
    for y in (.20, .52, .85, 1.15, 1.42, 1.670):
        r.append((x + U(-.02, .02), y - (.06 * (i % 2) if y < .3 else 0), zr(y) + (.024 if y < 1.6 else .070) + U(0, .022)))
    r.append((x + U(-.02, .02), 1.676 + .024 * (i % 2), [2.44, 2.56, 2.40, 2.50, 2.33, 2.52, 2.42, 2.55][i]))
    P.append(r)
nuno(P, (0, -.004, -.014), AI, "sheet")
for (x, y), m in (((.70, .75), TETSU), ((1.50, 1.05), TETSU)):        # 重しの古タイヤ
    torus((x, y, zr(y) + .105), .215, .088, m, 10, 6, (kata(y), 0, 8), "taiya")
box((1.08, .36, zr(.36) + .072), (.39, .19, .10), SHIRO, .012, (kata(.36), 0, 14), name="omoshi")

toi((-3.56, 1.600, 2.722), (3.56, 1.600, 2.682), .045, TETSU2)          # 裏の雨どい
for x in (-3.0, -1.0, 2.2, 3.3):
    box((x, 1.590, 2.660), (.03, .12, .022), TETSU, 0, name="toi_kanagu")
    box((x, 1.540, 2.690), (.03, .03, .08), TETSU, 0, name="toi_kanagu")
tube([(3.58, 1.60, 2.68), (3.64, 1.47, 2.46), (3.64, 1.43, 1.25), (3.93, 1.14, .95)], .037, TETSU2, 6, name="tatedoi")
for z in (2.2, 1.45):
    box((3.57, 1.40, z), (.17, .10, .03), TETSU, 0, name="toi_kanagu")
toi((-3.54, -1.60, 2.46), (-1.18, -1.60, 2.715), .045, TETSU2)         # 正面のは、左がはずれて下がっている
box((-1.25, -1.585, 2.668), (.03, .13, .022), TETSU, 0, name="toi_kanagu")
tube([(-3.05, -1.54, 2.74), (-3.05, -1.60, 2.475)], .009, TETSU, 4, name="toi_harigane")
tuft(-2.72, -1.60, 2.530, 5, .17)                                      # どいの中にも草
tuft(-1.62, -1.60, 2.655, 5, .13)
kazu("屋根まわり")

# ================================================================ 正面の左：突き上げ窓・拡声器・車輪・猫よけの水
for z in (1.525, 2.23):
    box((-2.2, -1.345, z), (1.24, .11, .075), SHIRAKI, .008, name="mado")
for x in (W0, W1):
    box((x, -1.345, 1.878), (.075, .11, .64), SHIRAKI, .008, name="mado")
for x in (-2.42, -1.98):
    tube([(x, -1.275, 1.52), (x + (.03 if x > -2 else 0), -1.275, 1.88), (x, -1.275, 2.235)], .015, TETSU, 5, name="mado_bou")
for x in (-2.62, -1.78):                                              # 戸の蝶番
    box((x, -1.40, 2.315), (.08, .05, .085), TETSU, 0, name="choutsugai")
HA, HB = V((-2.2, -1.405, 2.315)), V((-2.2, -2.045, 1.868))            # 突き上げ戸（波板に、裏は木の桟）
dn = (HB - HA).normalized()
up_ = V((1, 0, 0)).cross(dn)
up_ = up_ if up_.z > 0 else -up_
MT = Matrix.Translation((HA + HB) / 2) @ Matrix((V((1, 0, 0)), -dn, up_)).transposed().to_4x4()
ln = (HB - HA).length
L0 = set(bpy.data.objects)
o = nami(1.26, ln + .04, YANE, .017, .125, "tsukiage")
o.data.transform(Matrix.Translation((0, 0, .030)))
paint(o, SABI, lambda c, n: abs(c.x - .40) < .035 or -.52 < c.x < -.44)
for y in (-.30, .28):
    box((0, y, -.006), (1.18, .085, .045), SHIRAKI, 0, name="tsukiage_san")
for x in (-.55, .55):
    box((x, 0, -.004), (.08, ln - .02, .041), SHIRAKI, 0, name="tsukiage_san")
for o in set(bpy.data.objects) - L0:
    o.data.transform(MT)
box((-2.2, -1.42, 1.405), (1.32, .24, .038), SHIRAKI, .008, (0, 0, 0), name="tana_soto")
for x in (-2.70, -1.70):
    prism([(-1.29, 1.39), (-1.29, 1.17), (-1.33, 1.17), (-1.50, 1.36), (-1.50, 1.39)], .05, ITAC, (x, 0, 0), (0, 0, 90), name="tana_uke")
tube([(-2.02, -1.47, 1.42), (-1.96, -1.955, 1.905)], .019, KIJI, 5, name="tsukkai")
tube([(-1.99, -1.32, 1.52), (-2.0, -1.46, 1.43)], .008, TETSU, 3, name="tsukkai_himo")
hachi(-2.62, -1.43, 1.42, 1.15)
tuft(-2.62, -1.43, 1.58, 7, .24)
hachi(-2.33, -1.42, 1.42, .9, AI)
tuft(-2.33, -1.42, 1.54, 5, .15)
o = lathe([(.055, 0), (.055, .15), (.048, .15), (.045, .10)], AKA, 8, (-1.72, -1.42, 1.424), name="kan")
paint(o, SHIRO, lambda c, n: .03 < c.z - 1.424 < .12 and abs(n.z) < .3 and c.x > -1.70)

PX, PY = -3.655, -1.17                                                # 拡声器：角の柱に抱かせた角材の先に 2 つ
box((PX, PY, 2.80), (.075, .075, 1.24), SHIRAKI, .008, name="kakusei_hashira")
for z in (2.30, 2.58):
    box((-3.575, -1.225, z), (.25, .20, .045), TETSU2, 0, name="kakusei_kanagu")


def rappa(p, d, l, r, neck):
    d = V(d).normalized()
    o = lathe([(.042, 0), (.050, l * .14), (.075, l * .50), (r * .72, l * .84), (r, l), (r * .94, l * 1.02), (r * .62, l * .82), (.055, l * .48)], SHIRO, 10, name="rappa")
    paint(o, TETSU, lambda c, n: n.z > .25 and c.z < l * .995 and math.hypot(c.x, c.y) < r * .86)
    aim(o, p, d)
    aim(lathe([(.055, -.12), (.068, -.10), (.068, .0), (.05, .02)], TETSU2, 8, name="rappa_ne"), p, d)
    beam(V(p) - d * .05, neck, .04, .04, TETSU2, (0, 0, 1) if abs(d.z) < .9 else (0, 1, 0), name="rappa_ude")


rappa((PX - .02, PY - .13, 3.215), (-.22, -1, -.10), .36, .185, (PX, PY, 3.25))
rappa((PX - .12, PY + .06, 2.985), (-1, .42, -.12), .30, .150, (PX, PY, 3.00))
tube([(PX - .01, PY - .05, 3.16), (PX - .045, PY - .045, 2.96), (PX - .042, PY - .045, 2.36), (-3.52, -1.42, 2.26), (-3.30, -1.40, 2.33), (-3.10, -1.37, 2.20)], .011, TETSU, 4, name="kakusei_sen")
box((-3.10, -1.36, 2.02), (.27, .14, .36), YANE2, .02, name="hako_denki")   # 線の行き先：電気の箱
box((-3.10, -1.445, 2.03), (.21, .03, .28), YANE, .008, name="hako_denki")
aim(lathe([(.062, -.02), (.062, .012), (.045, .022)], SHIRO, 8, name="hako_denki"), (-3.10, -1.462, 2.10), (0, -1, 0))
box((-3.10, -1.465, 1.96), (.05, .03, .035), AKA, 0, name="hako_denki")
tube([(-3.10, -1.37, 1.85), (-3.08, -1.38, 1.70), (-2.92, -1.40, 1.60), (-2.76, -1.415, 1.62), (-2.66, -1.36, 1.60), (-2.62, -1.22, 1.58)], .011, TETSU, 4, name="kakusei_sen")

tube([(-1.16, -1.36, 2.55), (-1.16, -1.93, 2.60)], .020, TETSU, 5, name="chochin_ude")
tube([(-1.16, -1.36, 2.30), (-1.16, -1.72, 2.575)], .015, TETSU, 4, name="chochin_ude")
tube([(-1.16, -1.87, 2.60), (-1.16, -1.87, 2.44)], .010, TETSU, 4, name="chochin_ude")
chochin(-1.16, -1.87, 2.22, 1.12, 9)
box((-1.16, -1.34, 2.42), (.09, .10, .42), TETSU, 0, name="chochin_ude")

o = lathe([(.46, 0), (.46, .035), (.41, .05), (.40, .11), (.34, .12), (.33, .07), (.13, .07), (.11, .13)], SABI, 12, name="sharin")
paint(o, TETSU, lambda c, q: .395 < math.hypot(c.x, c.y) and c.z > .04 or math.hypot(c.x, c.y) < .12)
move(o, (-3.12, -1.62, .433), (78, 0, 0))
box((-3.12, -1.86, .035), (.34, .10, .07), SHIRAKI, 0, (0, 0, 5), name="sharin_dome")
tuft(-3.52, -1.70, .03, 7, .26)
tuft(-2.70, -1.52, .03, 6, .20)
for i in range(9):                                                    # 猫よけの水：ずらりと並べる（1本だけ倒れている）
    x, h, m = -2.52 + .165 * i + U(-.012, .012), U(.88, 1.14), [SHIRO, AKA, MIDORI][(i * 2) % 3]
    o = lathe([(.064, 0), (.064, .20 * h), (.026, .275 * h), (.031, .285 * h), (.031, .325 * h)], MIZU, 6, name="mizu")
    paint(o, m, lambda c, q: c.z > .282 * h)
    paint(o, SHIRO, lambda c, q: .20 * h < c.z < .282 * h)
    move(o, (x, -1.74 + U(-.035, .035), 0) if i != 6 else (x + .12, -1.92, .056), (0, 0, U(0, 40)) if i != 6 else (90, 0, 62))
kazu("正面の左")

# ================================================================ 引き戸（右へ寄せてある。町内会が塗りなおした緑）
X0, X1 = .95, 3.30
L0 = set(bpy.data.objects)
for i in range(7):
    w = (X1 - X0) / 7
    ch = {0: [("l", .42), ("t", 1.0, 1.3, .10)], 1: [("l", .16)], 2: [("t", 1.55, 1.85, .12), ("l", .22)], 3: [("l", .09)], 4: [("b", 1.75, 2.1, .1)], 5: [("l", .13)], 6: [("l", .30), ("t", 1.7, 2.0, .1)]}[i]
    plank(lambda s, t, d: (t, -d, s), .38, 2.62, X0 + w * i, X0 + w * (i + 1), 1.425, 1.468 + U(0, .006), MIDORI, ch, c=.013, name="to")
for z in (.50, 1.46, 2.50):
    box(((X0 + X1) / 2, -1.478, z), (X1 - X0 + .02, .034, .115), TETSU, 0, name="to_obi")
beam((1.05, -1.476, .56), (3.20, -1.476, 1.40), .09, .028, TETSU, (0, 1, 0), name="to_suji")
beam((3.20, -1.476, 1.52), (1.05, -1.476, 2.44), .09, .028, TETSU, (0, 1, 0), name="to_suji")
for z in (.50, 1.46, 2.50):
    for x in (1.05, 3.20):
        byou((x, -1.494, z), (0, -1, 0), .024, TETSU2)
o = nami(.70, .56, YANE2, .013, .117, "tsugiate")                     # 右下の、波板のつぎ当て
o.data.transform(Matrix.Translation((2.86, -1.512, .86)) @ Euler((math.radians(90), math.radians(-5), 0)).to_matrix().to_4x4())
for dx, dz in ((-.30, -.20), (.30, -.24), (-.28, .22), (.32, .20)):
    byou((2.86 + dx, -1.512, .86 + dz), (0, -1, 0), .026, SABI)
tube([(1.09, -1.47, 1.62), (1.09, -1.57, 1.64), (1.09, -1.57, 1.92), (1.09, -1.47, 1.94)], .021, SHIRO, 6, name="totte")
box((1.06, -1.490, 1.20), (.22, .05, .07), TETSU2, 0, name="kakegane")
tube([(1.055, -1.52, 1.19), (1.055, -1.535, 1.24), (1.125, -1.535, 1.24), (1.125, -1.52, 1.19)], .010, TETSU2, 4, name="joumae")
box((1.09, -1.532, 1.135), (.115, .055, .11), KIN, .012, name="joumae")
for x in (1.35, 2.90):                                                # つり車
    aim(lathe([(.062, 0), (.062, .036)], SABI, 8, name="sha"), (x, -1.445, 2.685), (0, -1, 0))
    box((x, -1.492, 2.60), (.075, .026, .24), SABI, 0, name="sha_ude")
for o in set(bpy.data.objects) - L0:                                  # 古い戸なので、ほんの少し右が下がる
    move(o, rot=(0, .45, 0), about=((X0 + X1) / 2, 0, 2.62))
box((1.20, -1.42, 2.672), (4.55, .05, .055), TETSU, 0, name="to_rail")
for x in (-1.0, .15, 2.12, 3.42):
    box((x, -1.365, 2.672), (.07, .09, .055), TETSU, 0, name="to_rail_ashi")

# ================================================================ 板の坂
RL, RA, RY = .96, math.degrees(math.atan2(.35, .96)), -1.42
for i, (x, w, e) in enumerate(((-.62, .40, 0), (-.20, .42, .05), (.22, .40, 0), (.62, .38, .03))):
    move(box((0, 0, 0), (w, 1.02 - e, .045), [SHIRAKI, KIJI, SHIRAKI, SHIRAKI][i], 0, name="saka"), (x, RY - RL / 2, .150), (RA, 0, 0))
for q in (.2, .5, .8):
    move(box((0, 0, 0), (1.6, .05, .03), ITAB, 0, name="saka_san"), (0, RY - RL * q, .35 * (1 - q) + .012), (RA, 0, 0))
for x in (-.55, .55):
    prism([(RY, 0), (RY, .30), (RY - .79, 0)], .08, ITAC, (x, 0, 0), (0, 0, 90), name="saka_uke")
kazu("戸と坂")

# ================================================================ 左のはし：はしご・手ぶれーき・つぎ当て
for y in (-.98, -.50):
    tube([(-3.40, y, .72), (-3.655, y, .72), (-3.655, y, 2.62), (-3.40, y, 2.62)], .023, TETSU, 5, name="hashigo")
for z in (.95, 1.28, 1.61, 1.94, 2.27, 2.58):
    a = .07 if z == 1.61 else 0                                       # 1段だけ曲がっている
    tube([(-3.655, -.98, z), (-3.655, -.76, z - a), (-3.655, -.50, z)] if a else [(-3.655, -.98, z), (-3.655, -.50, z)], .020, SABI if a else TETSU, 5, name="hashigo")
BY, BZ = .82, 1.72
tube([(-3.60, BY, .30), (-3.60, BY, BZ)], .028, TETSU2, 6, name="buree")
box((-3.52, BY, BZ), (.22, .15, .17), TETSU, .02, name="buree")
box((-3.51, BY, .95), (.20, .09, .05), TETSU, 0, name="buree")
box((-3.54, BY, .30), (.18, .13, .12), TETSU, .012, name="buree")
tube([(-3.60, BY, BZ), (-3.745, BY, BZ)], .036, TETSU, 6, name="buree")
torus((-3.72, BY, BZ), .27, .030, AKA, 12, 5, (0, 90, 0), "buree_wa")
for a in (20, 80, 140):
    q = V((0, math.cos(math.radians(a)), math.sin(math.radians(a)))) * .265
    tube([V((-3.72, BY, BZ)) - q, V((-3.72, BY, BZ)) + q], .017, AKA, 4, name="buree_wa")
o = nami(.52, .44, MIDORI, .013, .104, "tsugiate")
o.data.transform(Matrix.Translation((-3.448, -.10, 1.30)) @ Matrix(((0, 0, -1), (-1, 0, 0), (0, 1, 0))).to_4x4() @ Matrix.Rotation(math.radians(6), 4, "Z"))
for dy, dz in ((-.21, .15), (.20, .18), (-.19, -.19)):
    byou((-3.452, -.10 + dy, 1.30 + dz), (-1, 0, 0), .024, SABI)
kazu("左のはし")

# ================================================================ 裏の見せ場
for i in range(6):                                                    # 古い裏戸（閉めたまま）
    w = 1.56 / 6
    plank(lambda s, t, d: (t, d, s), .42, 2.46, -.73 + w * i, -.73 + w * (i + 1), 1.30, 1.352 + U(0, .012), [ITAC, ITAB, ITAC, ITAC, ITAB, ITAC][i], {1: [("l", .30)], 2: [("l", .14)], 4: [("l", .22), ("t", 1.0, 1.3, .1)]}.get(i, ()), c=.013, name="urado")
for z in (.62, 2.26):
    box((.05, 1.372, z), (1.54, .035, .12), KIJI, 0, name="urado_san")
beam((-.62, 1.370, .70), (.72, 1.370, 1.24), .11, .032, KIJI, (0, 1, 0), name="urado_san")
box((.05, 1.40, 2.52), (1.72, .06, .06), TETSU, 0, name="urado_rail")
box((.68, 1.380, 1.02), (.06, .07, .20), TETSU2, .01, name="urado_te")
# 掲示板：迷い猫の紙がいちばん大きい（その猫は、中の獅子の口で寝ている）
box((.08, 1.405, 1.66), (1.10, .12, .78), MIDORI, 0, name="keiji")
for x in (-.50, .66):
    box((x, 1.445, 1.66), (.07, .10, .86), ITAC, 0, name="keiji_waku")
box((.08, 1.445, 1.25), (1.20, .10, .06), ITAC, 0, name="keiji_waku")
move(box((0, 0, 0), (1.42, .26, .035), YANE, 0, name="keiji_yane"), (.08, 1.50, 2.125), (-20, 0, 0))
for x in (-.50, .66):
    box((x, 1.445, 2.09), (.06, .13, .05), ITAC, 0, name="keiji_waku")


def kami(x, z, w, h, m, r):
    return box((x, 1.468, z), (w, .018, h), m, 0, (0, r, 0), name="kami")


kami(-.02, 1.70, .36, .46, SHIRO, 3)
for poly, m, e in (([(-.115, -.06), (.115, -.06), (.135, .03), (.10, .10), (-.10, .10), (-.135, .03)], SABI, .010),
                   ([(-.13, .06), (-.03, .10), (-.115, .175)], SABI, .010), ([(.13, .06), (.03, .10), (.115, .175)], SABI, .010),
                   ([(-.055, -.06), (.055, -.06), (.055, .0), (0, .04), (-.055, .0)], SHIRO, .017),
                   ([(-.085, .035), (-.03, .035), (-.03, .050), (-.085, .050)], TETSU, .017), ([(.03, .035), (.085, .035), (.085, .050), (.03, .050)], TETSU, .017),
                   ([(-.13, -.17), (.13, -.17), (.13, -.125), (-.13, -.125)], AKA, .010)):
    o = prism(poly, .012, m, name="kami_e")
    move(o, (-.02, 1.477 + e - .006, 1.72), (0, 3, 0))
kami(.31, 1.80, .19, .25, KIN, -5)
aim(lathe([(.06, -.01), (.06, .008)], AKA, 8, name="kami_e"), (.31, 1.478, 1.81), (0, 1, 0))
kami(.52, 1.70, .16, .22, SHIRO, 4)
prism([(-.05, -.05), (.05, -.05), (0, .06)], .016, MIDORI, (.52, 1.479, 1.70), name="kami_e")
kami(.38, 1.46, .26, .18, MIZU, 3)
kami(-.34, 1.44, .18, .24, SHIRO, -7)
prism([(-.05, -.06), (.05, -.06), (.05, .06), (-.05, .06)], .016, AI, (-.34, 1.479, 1.45), (0, -7, 0), name="kami_e")

# はっぴの物干し
tube([(-3.50, 1.60, 2.06), (-2.2, 1.60, 2.035), (-.72, 1.60, 2.055)], .024, SHIRAKI, 6, name="monohoshi")
for x in (-3.42, -.80):
    beam((x, 1.36, 2.02), (x, 1.68, 2.02), .05, .05, TETSU, name="monohoshi_ude")
    beam((x, 1.38, 1.80), (x, 1.60, 2.00), .035, .035, TETSU, name="monohoshi_ude")


def happi(cx, m, rz, sway, s=1.0, mae=False):
    """竿にそでを通した、はっぴ。mae=True は前（えりが下まで通り、まん中が開いている）がこちら向き。"""
    L = set(bpy.data.objects)
    rr = []
    for z, w, y in ((.03, .235, 0), (-.05, .235, 0), (-.34, .24, sway * .3), (-.49, .247, sway * .6), (-.565, .25, sway * .7), (-.605, .252, sway * .76), (-.66, .255, sway * .84), (-.78, .262, sway)):
        rr.append([(-w, y, z), (-w * .4, y + .034, z), (w * .3, y + .016, z), (w, y + .028, z), (w, y - .028, z), (-w * .1, y - .03, z)])
    o = loft(rr, m, name="happi")
    paint(o, SHIRO, lambda c, n: (-.565 < c.z < -.49 or -.66 < c.z < -.605) and abs(n.z) < .7)
    for q in (-1, 1):                                                 # 四角くて深いそで
        o = loft([[(q * x, y, z) for y, z in ((-.024, .032), (.026, .032), (.034 + sway * .3, z1), (-.02 + sway * .3, z1))] for x, z1 in ((.21, -.415), (.45, -.40))], m, name="happi")
    yb = sway * .30 + .034
    if mae:
        for q in (-1, 1):
            nuno([[(q * (a + e), y + .012, z) for a, y, z in ((.035, .036, .036), (.045, .040, -.30), (.060, .040 + sway * .8, -.62), (.075, .036 + sway, -.785))] for e in (0, .062)], (0, -.03, 0), SHIRO, "happi_eri")
        nuno([[(e * f, y, z) for f, y, z in ((.035, .034, .036), (.045, .040, -.30), (.060, .042 + sway * .8, -.62), (.075, .037 + sway, -.785))] for e in (-1, 1)], (0, -.02, 0), TETSU, "happi_naka")
    else:                                                             # 背の印：白い丸に、赤いひし形
        aim(lathe([(.120, -.03), (.120, .002)], SHIRO, 12, name="happi_in"), (0, yb, -.27), (0, 1, 0))
        prism([(-.070, 0), (0, -.085), (.070, 0), (0, .085)], .03, AKA, (0, yb - .004, -.27), name="happi_in")
        prism([(-.10, .036), (.10, .036), (.07, -.030), (-.07, -.030)], .084, SHIRO, (0, .006, 0), name="happi_eri")
    for o in set(bpy.data.objects) - L:
        move(o, (cx, 1.60, 2.045), (0, 0, rz), scale=(s, s, s))


happi(-2.83, AI, 5, .05, .92)
happi(-2.05, AKA, -5, -.01, .80, True)
happi(-1.42, AI, 4, .07, .62)
nuno([[(-1.06 + .075 * i, 1.63 + .012 * ((i + j) % 2), z) for j, z in enumerate((2.085, 1.98, 1.90, 1.72, 1.64, 1.50))] for i in range(3)], (0, -.05, 0), SHIRO, "tenugui", lambda i, j: AI if j in (1, 3) else SHIRO)

for z, y, x0, x1, r in ((2.474, 1.478, -.62, 3.38, .034), (2.415, 1.480, -.95, 3.05, .030)):      # 長い竹 2 本
    n = 6
    xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
    pts, rr = [], []
    for i, x in enumerate(xs):
        k = r * (1.06 - .05 * i)
        z1 = z - .012 * math.sin(math.pi * i / n)
        if 0 < i < n:
            pts += [(x - .012, y, z1), (x, y, z1), (x + .012, y, z1)]
            rr += [k, k * 1.28, k]
        else:
            pts.append((x, y, z1))
            rr.append(k)
    tube(pts, rr, SHIRAKI, 6, name="take")
for x in (.90, 2.20):
    box((x, 1.44, 2.375), (.05, .16, .03), TETSU, 0, name="take_kagi")
    box((x, 1.525, 2.42), (.05, .025, .12), TETSU, 0, name="take_kagi")
# 赤い水桶の掛け板
box((2.83, 1.40, 1.36), (1.10, .05, .13), SHIRAKI, 0, name="mizuoke_ita")
for x in (2.48, 2.83, 3.18):
    box((x, 1.47, 1.40), (.035, .12, .035), TETSU, 0, name="mizuoke_kagi")
    pail(x, 1.555, 1.085 + (.0 if x != 2.83 else -.012), .128, .24, AKA, (0, 0, 180 + U(-8, 8)))
# 縁台
for x in (-2.86, -1.50):
    box((x, 1.86, .10), (.17, .40, .20), ITAC, .012, (0, 0, U(-4, 4)), name="endai")
    box((x, 1.86, .296), (.17, .36, .20), KIJI, .012, (0, 0, U(-4, 4)), name="endai")
for i, y in enumerate((1.765, 1.94)):
    box((-2.18 + .03 * i, y, .424), (1.72, .165, .06), [SHIRAKI, KIJI][i], .012, name="endai")
# 外した輪軸
AY = 1.98
tube([(1.40, AY, .305), (2.80, AY, .305)], .050, TETSU2, 8, name="rinjiku")
for x, q in ((1.55, 1), (2.65, -1)):
    o = lathe([(.305, 0), (.305, .025), (.268, .035), (.262, .10), (.22, .105), (.205, .06), (.10, .06), (.085, .125)], SABI, 12, name="rinjiku")
    paint(o, TETSU, lambda c, n: math.hypot(c.x, c.y) > .255 or c.z > .11)
    aim(o, (x - q * .05, AY, .305), (-q, 0, 0))
    aim(lathe([(.10, 0), (.10, .02), (.06, .05)], TETSU, 8, name="rinjiku"), (x + q * .05 - q * .01, AY, .305), (q, 0, 0))
for q in (-1, 1):
    prism([(-.09, 0), (.09, 0), (.09 * q, .13)], .12, SHIRAKI, (2.60, AY + q * .30, 0), (0, 0, 90), name="hadome")
tuft(1.85, 2.02, .03, 7, .34)
tuft(2.42, 1.86, .03, 6, .24)
kazu("裏")

# ================================================================ 中：まん中の奥、棚の上の獅子頭
SZ, SK, SC, SR = .84, 1.12, V((.50, .69, .84)), -6                     # 棚の高さ、獅子の大きさ、置く所、向き
box((.50, .77, SZ - .035), (1.36, .94, .07), SHIRAKI, .012, name="shishidana")
box((.50, .315, SZ - .06), (1.36, .05, .12), KIJI, 0, name="shishidana")
for x in (-.02, 1.02):
    beam((x, 1.24, .42), (x, .46, SZ - .06), .08, .08, KIJI, name="shishidana_ude")
    box((x, 1.215, .60), (.10, .05, .48), KIJI, 0, name="shishidana_ude")
XS = [-.40 + 1.80 * i / 9 for i in range(10)]                          # うしろの緑の布（静かに 1 枚だけ）
nuno([[(x, 1.200 + .014 * (i % 2), z + (.015 * (i % 2) if z < 1 else -.012 * (i % 3)) ) for z in (2.24, 2.02, 1.0, .82, .72)] for i, x in enumerate(XS)], (0, .012, 0), MIDORI, "shishi_nuno", lambda i, j: SHIRO if j == 2 else MIDORI)
tube([(-.46, 1.205, 2.24), (1.46, 1.205, 2.24)], .022, KIJI, 5, name="shishi_nuno")
for x in (-.36, 1.36):
    box((x, 1.22, 2.24), (.05, .07, .07), TETSU, 0, name="shishi_nuno")
L0 = set(bpy.data.objects)
UP = .235                                                             # 口の開き


def ring(y, w, z0, z1, c, u=0):
    z0, z1 = z0 + u, z1 + u
    return [(-w, y, z0 + c), (-w + c, y, z0), (w - c, y, z0), (w, y, z0 + c), (w, y, z1 - c), (w - c, y, z1), (-w + c, y, z1), (-w, y, z1 - c)]


loft([ring(.38, .34, .26, .74, .12, UP), ring(.20, .47, .22, .92, .16, UP), ring(-.04, .47, .22, .92, .17, UP), ring(-.17, .44, .24, .70, .10, UP), ring(-.42, .43, .24, .57, .11, UP), ring(-.56, .36, .27, .50, .09, UP)], AKA, name="shishi")
loft([ring(.25, .33, .0, .13, .04), ring(-.30, .39, .0, .14, .05), ring(-.52, .33, .03, .14, .04)], AKA, name="shishi_ago")
box((0, .10, .30), (.66, .06, .46), TETSU, 0, name="shishi_kuchi")
box((0, .24, .30), (.60, .26, .50), TETSU, 0, name="shishi_kuchi")
loft([[(x * k_, y, .125 + z) for x, z in ((-1, 0), (1, 0), (.8, .045), (0, .030), (-.8, .045))] for y, k_ in ((.05, .30), (-.42, .30), (-.62, .20))], ITAC, name="shishi_shita")
for x in (-.31, -.186, -.062, .062, .186, .31):
    box((x, -.505 + abs(x) * .16, .235 + UP), (.105, .06, .10), KIN, 0, name="shishi_ha")
for x in (-.30, .30):
    box((x, -.455, .165), (.10, .06, .10), KIN, 0, name="shishi_ha")
for s in (-1, 1):
    lathe([(.195, 0), (.195, .06), (.155, .10)], KIN, 10, (s * .215, -.12, .67 + UP), (78, 0, s * 8), name="shishi_me")
    ball((s * .225, -.19, .68 + UP), .155, HIKARI, 2, (1, .72, 1), name="shishi_me")
    lathe([(.066, 0), (.054, .035)], TETSU, 8, (s * .225 - .035 * s, -.286, .660 + UP), (90, 0, 0), name="shishi_me")
    tube([(s * .03, -.19, .79 + UP), (s * .15, -.24, .885 + UP), (s * .33, -.19, .94 + UP), (s * .50, -.05, 1.08 + UP)], [.040, .072, .064, .014], KIN, 5, name="shishi_mayu")
    ball((s * .105, -.535, .515 + UP), .125, AKA, 1, (1.05, .8, .78), name="shishi_hana")
    lathe([(.040, -.02), (.034, .02)], TETSU, 7, (s * .118, -.606, .492 + UP), (98, 0, s * 12), name="shishi_hana")
    tube(curve([(s * .20, -.555, .44 + UP), (s * .33, -.520, .475 + UP), (s * .43, -.42, .56 + UP), (s * .455, -.33, .52 + UP)], 2), [.030, .034, .036, .034, .030, .022, .014], KIN, 5, name="shishi_hige")
    lathe([(.09, 0), (.14, .10), (.10, .26), (.01, .38)], AKA, 6, (s * .42, .14, .74 + UP), (-10, s * 62, 0), name="shishi_mimi")
    lathe([(.09, 0), (.09, .02)], KIN, 6, (s * .432, -.30, .40 + UP), (0, s * 90, 0), name="shishi_hoo")
ball((0, -.10, .90 + UP), .08, KIN, 1, name="shishi_tama")
for i in range(9):                                                    # たてがみ
    a = math.radians(-28 + 236 * i / 8)
    lathe([(.10, 0), (.125, .13), (.02, .36 + .07 * (i % 2))], SHIRO, 4, (.37 * math.cos(a), .24, .60 + UP + .26 * math.sin(a)), (34, math.degrees(math.pi / 2 - a) * .66, 0), name="shishi_ke")
for o in set(bpy.data.objects) - L0:
    move(o, SC, (0, 0, SR), scale=(SK, SK, SK))

# 追い払われたはずの猫。獅子の舌の上で寝ている
L0 = set(bpy.data.objects)
o = loft([[(x, w * math.cos(a), max(0, .12 * h * (1 + math.sin(a)))) for a in [6.2832 * i / 8 for i in range(8)]] for x, w, h in ((-.25, .05, .5), (-.20, .115, .90), (-.06, .135, 1.02), (.10, .125, .95), (.20, .08, .7))], SHIRO, name="neko")
paint(o, SABI, lambda c, q: -.17 < c.x < -.03 and c.z > .09)
HX, HY, HZ = .13, -.135, .115
o = ball((HX, HY, HZ), .105, SHIRO, 2, (1.12, .95, .90), name="neko")
paint(o, SABI, lambda c, q: c.z > HZ + .02 and c.x > HX + .01 or c.z > HZ + .055)
for s in (-1, 1):
    lathe([(.044, 0), (.004, .085)], SABI, 4, (HX + s * .066, HY + .005, HZ + .066), (0, s * 16, 0), name="neko_mimi")
    tube([(HX + s * .070, HY - .086, HZ + .006), (HX + s * .045, HY - .095, HZ - .006), (HX + s * .020, HY - .097, HZ + .006)], .0085, TETSU, 3, name="neko_me")
    box((HX + s * .06, HY - .03, .020), (.05, .12, .04), SHIRO, .012, name="neko_te")
ball((HX, HY - .104, HZ - .018), .014, AKA, 1, name="neko_hana")
tube(curve([(-.20, .02, .06), (-.26, -.10, .055), (-.24, -.22, .040), (-.235, -.285, -.03), (-.225, -.305, -.13), (-.17, -.315, -.20)], 2), [.036] * 9 + [.030, .018], SABI, 6, name="neko_o")
NM = Matrix.Translation(SC) @ Matrix.Rotation(math.radians(SR), 4, "Z") @ Matrix.Scale(SK, 4) @ Matrix.Translation((-.01, -.32, .155)) @ Matrix.Scale(.80, 4)
for o in set(bpy.data.objects) - L0:
    o.data.transform(NM)
kazu("獅子と猫")

# ---- 天井：提灯の列、裸電球
tube([(-3.36, .95, 2.91), (-2.6, .95, 2.86), (-1.6, .95, 2.83), (-.6, .95, 2.86), (1.2, .95, 2.90), (3.36, .95, 2.95)], .011, TETSU, 4, name="sen")
for i, x in enumerate((-2.55, -1.6, -.65)):
    chochin(x, .95, (2.665, 2.637, 2.665)[i], .95, 7, AKA if i % 2 else SHIRO, AKA)
tube([(0, -.25, 3.27), (0, -.25, 2.93)], .011, TETSU, 4, name="sen")
lathe([(.036, 0), (.045, .06), (.02, .10)], TETSU, 6, (0, -.25, 2.86), name="denkyu")
ball((0, -.25, 2.81), .068, HIKARI, 1, (1, 1, 1.2), name="denkyu")
# ---- 紅白の幕（奥の壁の左だけ。右の端がたくれている）
n = 11
P = []
for i in range(n + 1):
    x = -3.22 + 2.55 * i / n
    zt = 2.46 - .05 * math.sin(math.pi * i / n) - (.10 if i == n else 0)
    zb = 1.40 + [0, .02, -.01, .02, 0, .01, .03, .01, .05, .12, .24, .38][i]
    P.append([(x - (.05 if i == n else 0), 1.205 - .022 * (i % 2), z) for z in (zt, (zt + zb) / 2, zb)])
nuno(P, (0, .012, 0), SHIRO, "maku", lambda i, j: AKA if i % 2 else SHIRO)
for x, z in ((-3.20, 2.46), (-1.95, 2.42), (-.72, 2.38)):
    box((x, 1.215, z), (.05, .07, .05), TETSU, 0, name="maku_kugi")
# ---- 左：棚と荷、太鼓、神輿の棒、いす
for y in (-1.18, 0, 1.18):
    for x in (-3.31, -2.76):
        box((x, y, 1.35), (.06, .06, 2.0), ITAC, 0, name="tana")
for z in (.95, 1.62, 2.28):
    box((-3.035, 0, z), (.64, 2.46, .05), KIJI, 0, name="tana")
for x, y, z, w, d, h, r, m in ((-3.02, -.80, .975, .50, .55, .40, 3, SABI), (-3.00, .80, 1.645, .48, .62, .36, -6, SABI), (-3.02, .15, 2.305, .5, .70, .30, 5, SABI), (-3.0, .70, .35, .52, .60, .42, -4, SABI), (-3.0, -.55, .35, .54, .72, .34, 3, YANE2), (-3.02, -.85, 2.305, .46, .42, .24, -4, KIJI)):
    box((x, y, z + h / 2), (w, d, h), m, .012, (0, 0, r), name="hako")
    if m is SABI:
        box((x, y, z + h / 2), (w + .012, .09, h + .012), SHIRO, 0, (0, 0, r), name="hako_tepu")
for i in range(3):                                                    # 重ねた座布団
    box((-3.02, .42, 1.009 + .069 * i), (.52, .54, .075), [MIDORI, AKA, AI][i], .022, (0, 0, U(-6, 6)), name="zabuton")
DX = lathe([(.10, 0), (.17, .06), (.18, .18), (.13, .30), (.05, .36)], AKA, 9, (-2.99, -.48, 1.645), name="daruma")
aim(lathe([(.105, -.06), (.095, .03)], SHIRO, 8, name="daruma"), (-2.86, -.48, 1.85), (1, 0, .18))
ball((-2.828, -.45, 1.865), .024, TETSU, 1, name="daruma")
for i, (y, h, m) in enumerate(((-1.02, .30, YANE2), (-.88, .24, AI), (-.76, .28, KIN))):
    lathe([(.06, 0), (.06, h * .8), (.035, h * .9), (.035, h)], m, 7, (-2.98, y, 1.645), name="bin")
TX, TY, TZ = -2.33, .50, 1.12                                         # 太鼓。打つ面は戸口を向く
o = lathe([(.31, -.34), (.335, -.31), (.41, -.10), (.41, .10), (.335, .31), (.31, .34)], AKA, 14, (TX, TY, TZ), (0, 90, 0), name="taiko")
paint(o, SHIRO, lambda c, q: abs(q.x) > .95)
paint(o, TETSU, lambda c, q: .315 < abs(c.x - TX) < .339)
for i in range(10):
    a = 6.2832 * (i + .5) / 10
    byou((TX + .305, TY + .328 * math.cos(a), TZ + .328 * math.sin(a)), (.35, math.cos(a), math.sin(a)), .024, KIN)
for x in (TX - .22, TX + .22):
    beam((x, TY - .40, .35), (x, TY + .20, .95), .07, .07, SHIRAKI, name="taiko_dai")
    beam((x, TY + .40, .35), (x, TY - .20, .95), .07, .07, SHIRAKI, name="taiko_dai")
for q in (-1, 1):
    box((TX, TY + q * .30, .43), (.58, .06, .06), SHIRAKI, 0, name="taiko_dai")
for y in (-.10, .06):                                                 # ばち
    tube([(TX - .1 + y, TY + .02 + y, TZ + .408), (TX + .30 + y, TY - .10 + y, TZ + .370)], .018, SHIRAKI, 5, name="bachi")
for i, (x0, x1) in enumerate(((-1.72, -2.52), (-1.55, -2.38))):       # 神輿の担ぎ棒
    a, b = V((x0, 1.02 + .06 * i, .35)), V((x1, 1.13, 2.48 - .12 * i))
    tube([a, b], .046, ITAC, 7, name="mikoshi")
    d = (b - a).normalized()
    tube([b - d * .22, b + d * .01], .056, KIN, 7, name="mikoshi")
    tube([a + d * .0, a + d * .16], .056, KIN, 7, name="mikoshi")
for i in range(2):                                                    # 立てかけた折りたたみいす
    x = -2.42 - .10 * i
    box((x, -.80, .80), (.045, .48, .54), [AI, MIDORI][i], .01, (0, -9, 0), name="isu")
    tube([(x + .06, -1.04, .345), (x - .10, -1.04, 1.32), (x - .10, -.56, 1.32), (x + .06, -.56, .345)], .019, SHIRO, 5, name="isu")
kazu("中の左")
# ---- 右：長持ち、のぼり、コーン、綱、大うちわ
box((2.72, .42, .77), (1.14, 1.24, .70), ITAC, .025, name="nagamochi")
box((2.72, .42, 1.13), (1.20, 1.30, .075), ITAB, .015, name="nagamochi_futa")
box((2.72, .42, .385), (1.18, 1.28, .07), TETSU, 0, name="nagamochi_ashi")
for y in (.02, .82):
    box((2.72, y, .77), (1.165, .08, .69), TETSU, 0, name="nagamochi_obi")
box((2.135, .42, .92), (.05, .20, .17), KIN, .01, name="nagamochi_jo")
for i in range(4):                                                    # はっぴの束
    box((2.62, .22, 1.20 + .062 * i), (.50, .40, .066), [AI, AI, AKA, AI][i], .018, (0, 0, U(-5, 5)), name="taba")
box((2.62, .22, 1.425), (.52, .10, .012), SHIRO, 0, (0, 0, 3), name="taba")
lathe([(.14, 0), (.20, .09), (.21, .16), (.19, .16), (.13, .03)], SABI, 8, (2.70, .78, 1.165), name="kago")
for dx, dy, dz, c in ((-.07, .0, .15, AKA), (.08, .05, .15, SHIRO), (.0, -.09, .16, AKA), (.01, .01, .25, SHIRO)):
    ball((2.70 + dx, .78 + dy, 1.165 + dz), .088, c, 1, name="tama")
for y, c, x in ((1.14, AKA, 2.46), (1.17, KIN, 2.70), (1.15, MIDORI, 2.22)):   # 巻いたのぼり
    tube([(x, y - .02, .35), (x + .12, 1.20, 2.66)], .021, SHIRAKI, 5, name="nobori")
    tube([(x + .040, y - .02, 1.22), (x + .11, 1.165, 2.50)], [.050, .062], c, 6, name="nobori")
UX, UY, UZ = 3.315, .15, 2.02                                         # 壁の大うちわ
o = prism([(-.10, -.27), (-.27, -.14), (-.34, .04), (-.30, .20), (-.17, .29), (0, .315), (.17, .29), (.30, .20), (.34, .04), (.27, -.14), (.10, -.27)], .035, SHIRO, name="uchiwa")
move(o, (UX, UY, UZ), (0, 0, 90))
aim(lathe([(.165, .0), (.165, .026)], AKA, 12, name="uchiwa"), (UX, UY, UZ + .03), (-1, 0, 0))
for a in (-52, -26, 0, 26, 52):                                       # 骨
    q = V((0, math.sin(math.radians(a)), math.cos(math.radians(a))))
    beam(V((UX - .019, UY, UZ - .27)) + q * .06, V((UX - .019, UY, UZ - .27)) + q * (.52 if a == 0 else .46 if abs(a) < 30 else .33), .012, .010, KIJI, (1, 0, 0), name="uchiwa")
tube([(UX + .01, UY, UZ - .22), (UX + .01, UY, UZ - .66)], .024, SHIRAKI, 5, name="uchiwa")
box((3.345, UY, UZ + .28), (.05, .05, .05), TETSU, 0, name="uchiwa")
for i in range(3):                                                    # 重ねた三角コーン
    lathe([(.17, 0), (.13, .10), (.035, .52)], SHIRO if i == 1 else SABI, 7, (2.18, -.74, .375 + .10 * i), name="cone")
box((2.18, -.74, .362), (.40, .40, .03), SABI, 0, (0, 0, 12), name="cone")
for i in range(3):                                                    # つな引きの綱
    torus((2.86 + .02 * i, -.74, .40 + .092 * i), .28 - .01 * i, .056, SHIRO, 10, 5, name="tsuna")
tube([(2.60, -.62, .58), (2.50, -.45, .50), (2.48, -.32, .39), (2.36, -.28, .39)], .052, SHIRO, 5, name="tsuna")
kazu("中の右")

# ================================================================ 右わき：後から足した波板のひさし
H0, H1, XA, XB = 2.62, 2.40, 3.50, 5.18


def zh(x):
    return H0 + (H1 - H0) * (x - XA) / (XB - XA)


def yanenami(y0, y1, x0, x1, m, up, rot):
    n = round((y1 - y0) / .115)
    n += n % 2
    ys = [y0 + (y1 - y0) * i / n for i in range(n + 1)]
    sec = [(y, .022 if i % 2 else -.022) for i, y in enumerate(ys)]
    sec += [(y, z - .012) for y, z in reversed(sec)]
    o = loft([[(x, y, zh(x) + .06 + up + z) for y, z in sec] for x in (x0, x1)], m, name="hisashi")
    return move(o, rot=(0, 0, rot), about=((x0 + x1) / 2, (y0 + y1) / 2, 0))


yanenami(-1.42, -.40, XA + .04, XB, YANE, .014, .8)
yanenami(-.50, .52, XA + .04, XB + .05, SABI, 0, 0)
yanenami(.42, 1.34, XA + .04, XB - .05, YANE2, .016, -1)
box((XA + .03, -.05, H0 - .02), (.08, 2.66, .10), SHIRAKI, 0, name="hisashi_uke")
beam((5.02, -1.44, zh(5.02) - .03), (5.02, 1.38, zh(5.02) - .03), .08, .11, SHIRAKI, name="hisashi_keta")
for y in (-1.2, 0, 1.2):
    beam((XA + .02, y, zh(XA)), (5.14, y, zh(5.14)), .06, .07, SHIRAKI, name="hisashi_taruki")
box((5.02, -1.25, 1.16), (.095, .095, 2.32), SHIRAKI, .01, name="hashira")
tube([(5.05, 1.25, .08), (5.01, 1.25, 2.36)], .038, TETSU2, 7, name="hashira")   # こちらは鉄の管
for x, y in ((5.02, -1.25), (5.05, 1.25)):
    box((x, y, .055), (.27, .27, .11), YANE, .018, name="hashira_ishi")
beam((5.02, -1.23, 1.84), (5.02, -.74, 2.34), .055, .065, SHIRAKI, name="hozue")
beam((5.00, -1.25, 1.90), (4.52, -1.22, 2.42), .055, .065, SHIRAKI, name="hozue")
box((4.32, -.22, zh(4.32) + .135), (.40, .19, .12), SHIRO, .015, (0, 7.5, 12), name="omoshi")
# 作業の台
for y in (-1.02, .57):
    for x in (3.68, 4.12):
        box((x, y, .36), (.075, .075, .72), SHIRAKI, 0, name="dai")
box((3.90, -.22, .745), (.66, 1.85, .06), KIJI, .010, name="dai")
box((3.90, -.22, .66), (.50, 1.66, .10), SHIRAKI, 0, name="dai")
box((3.90, -.22, .24), (.54, 1.66, .04), ITAB, 0, name="dai")
pail(3.86, .47, .775, .16, .29, MIDORI)
pail(3.88, -.45, .26, .18, .32, AKA)
box((3.90, .18, .40), (.42, .52, .27), KIJI, .01, (0, 0, 4), name="kibako")
box((3.90, .18, .41), (.435, .535, .07), ITAC, 0, (0, 0, 4), name="kibako")
lathe([(.15, 0), (.17, .04), (.14, .28), (.10, .32), (.11, .30), (.10, .24)], KUSA, 9, (3.92, -.60, .775), name="joro")
tube([(3.92, -.74, .835), (3.92, -.93, .985), (3.92, -1.10, 1.165)], [.035, .026, .022], KUSA, 6, name="joro")
lathe([(.022, 0), (.070, .07), (.064, .085)], SHIRO, 8, (3.92, -1.08, 1.145), (48, 0, 0), name="joro")
tube(curve([(3.92, -.68, 1.055), (3.92, -.60, 1.205), (3.92, -.42, 1.105), (3.92, -.45, .875)], 2), .017, KUSA, 5, name="joro")
hachi(3.84, .02, .775, 1.2)
hachi(3.84, .025, .85, 1.2)
hachi(4.05, .20, .775, 1.0)
tuft(4.05, .20, .91, 6, .20)
# 壁の自転車の輪、ホース、麦わら帽子
torus((3.585, .64, 1.60), .31, .028, TETSU, 14, 5, (0, 90, 0), "rin")
torus((3.585, .64, 1.60), .275, .014, SHIRO, 14, 3, (0, 90, 0), "rin")
tube([(3.42, .64, 1.60), (3.66, .64, 1.60)], .030, TETSU2, 6, name="rin")
for a in range(10, 180, 34):
    q = V((0, math.cos(math.radians(a)), math.sin(math.radians(a)))) * .275
    tube([V((3.585, .64, 1.60)) - q, V((3.585, .64, 1.60)) + q], .007, SHIRO, 3, name="rin")
box((3.50, -.86, 1.83), (.19, .10, .06), SHIRAKI, 0, name="kugi")
torus((3.52, -.86, 1.62), .23, .036, KIN, 12, 5, (0, 90, 0), "hosu")
torus((3.575, -.86, 1.605), .21, .034, KIN, 12, 5, (0, 90, 0), "hosu")
for y, z, r in ((-.33, 1.93, 0), (.20, 2.00, 14)):
    o = lathe([(.215, 0), (.205, .022), (.115, .030), (.105, .10), (.06, .125)], SHIRAKI, 11, name="mugiwara")
    paint(o, AKA if y < 0 else AI, lambda c, n: .035 < c.z < .09 and abs(n.z) < .6)
    aim(o, (3.435, y, z), (1, .0, .10))
# 雨水のドラム缶（雨どいの水を受ける）
DR = (3.97, 1.08)
lathe([(.27, 0), (.27, .28), (.295, .30), (.27, .32), (.27, .57), (.295, .59), (.27, .61), (.27, .87), (.285, .88), (.285, .90), (.25, .90), (.25, .80)], MIDORI, 10, (*DR, 0), name="dorum")
lathe([(.252, .78), (.252, .80)], MIZU, 10, (*DR, 0), name="dorum_mizu")
box((DR[0] + .14, DR[1] + .02, .915), (.30, .56, .035), KIJI, 0, (0, 0, 8), name="dorum_futa")
box((DR[0] + .17, DR[1] - .02, .972), (.19, .15, .085), YANE, .025, (0, 0, 20), name="dorum_ishi")
tube([(DR[0], DR[1] - .24, .16), (DR[0], DR[1] - .36, .16), (DR[0], DR[1] - .36, .10)], .02, KIN, 5, name="dorum_jaguchi")
# ほうきとスコップを立てた、ポリの桶
KX, KY = 4.74, 1.06
lathe([(.17, 0), (.21, .46), (.235, .46), (.235, .50), (.195, .50), (.17, .30)], MIZU, 9, (KX, KY, 0), name="oke")
for (dx, dy), (ex, ey), m, l, r in (((-.05, .02), (-.18, .10), KUSA, .55, .13), ((.04, -.02), (.12, .10), KIN, .46, .11)):
    a, b = V((KX + dx, KY + dy, .10)), V((KX + ex, KY + ey, 1.42 if m is KUSA else 1.30))
    d = (b - a).normalized()
    tube([a, b], .019, SHIRAKI, 5, name="houki")
    mm = ITAB if m is KUSA else KIN                                   # 穂先を上にして立ててある
    u = d.orthogonal().normalized()                                   # 穂は、先の広がる束を 9 本
    w = d.cross(u)
    for k in range(9):
        q = 6.2832 * k / 9 * 2
        f = (.25, .75, 1.0)[k % 3]
        out = u * math.cos(q) + w * math.sin(q) * .7
        tube([b - d * .08 + out * .012, b + d * l * .30 + out * r * .45 * f, b + d * l * U(.86, 1.04) + out * r * 1.05 * f], [.020, .032, .022], mm, 4, name="houki")
    tube([b + d * .04, b + d * .13], r * .52, AKA, 7, name="houki")
a, b = V((KX + .0, KY - .06, .06)), V((KX - .02, KY - .24, 1.22))
d = (b - a).normalized()
tube([a, b], .019, SHIRAKI, 5, name="sukoppu")
o = prism([(-.11, .0), (-.03, -.03), (.03, -.03), (.11, .0), (.125, .20), (0, .34), (-.125, .20)], .022, TETSU2, name="sukoppu")
aim(o, b, d)
# 伏せて立てかけた一輪車（台の手前の端に寄りかかる）
L0 = set(bpy.data.objects)


def saya(w0, w1, y0, y1, z):
    return [(-w0, z, y0), (w0, z, y0), (w1, z, y1), (-w1, z, y1)]


loft([saya(.14, .17, .26, .58, 0), saya(.23, .29, .10, .92, .24), saya(.20, .26, .13, .89, .24), saya(.12, .15, .28, .56, .03)], MIDORI, name="ichirin")
for s in (-1, 1):
    tube([(s * .035, -.035, .06), (s * .14, -.03, .30), (s * .19, -.03, .60), (s * .27, .06, 1.02), (s * .28, .12, 1.32)], .021, TETSU2, 6, name="ichirin")
    tube([(s * .278, .11, 1.22), (s * .281, .125, 1.36)], .030, AKA, 6, name="ichirin")
    tube([(s * .16, -.03, .44), (s * .20, -.17, .60), (s * .20, -.17, .72), (s * .20, -.03, .76)], .017, TETSU2, 5, name="ichirin")
torus((0, -.03, .195), .135, .055, TETSU, 11, 6, (0, 90, 0), "ichirin")
tube([(-.06, -.03, .195), (.06, -.03, .195)], .06, SABI, 7, name="ichirin")
for o in set(bpy.data.objects) - L0:
    move(o, (4.10, -1.41, .005), (-9, 0, 6))
# 閉じた脚立（角の柱に立てかけ）
L0 = set(bpy.data.objects)
for y, w in ((0, .20), (.10, .18)):
    for s in (-1, 1):
        beam((s * w, y * .4, 0), (s * w * .62, y, 1.60), .032, .055, YANE if y == 0 else YANE2, (0, 1, 0), name="kyatatsu")
    for k in range(5):
        f = .16 + .18 * k
        beam((-w * (1 - .38 * f), y * (.4 + .6 * f), 1.60 * f), (w * (1 - .38 * f), y * (.4 + .6 * f), 1.60 * f), .05, .025, YANE if y == 0 else YANE2, name="kyatatsu")
box((0, .05, 1.61), (.30, .17, .04), AKA, .008, name="kyatatsu")
for o in set(bpy.data.objects) - L0:
    move(o, (3.60, -1.72, .0), (-9, 0, 3))
kazu("ひさし")

# ================================================================ 足もとの草
for x, y, h in ((-3.80, -.95, .22), (-3.78, .62, .28), (-3.62, 1.55, .22), (1.45, -1.66, .24), (1.78, -1.58, .30), (2.95, -1.66, .24), (3.42, -1.62, .22), (5.24, 1.02, .24), (5.22, -1.42, .22), (-3.3, 1.60, .30), (-1.0, 1.62, .24), (.35, 1.58, .28), (1.05, 1.66, .22), (3.05, 1.62, .30), (4.36, 1.30, .26), (.62, -1.55, .16)):
    tuft(x, y, .03, 5, h)
for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:  # 坂の先・脚立の足は、床の高さで切りそろえる
    for v in o.data.vertices:
        v.co.z = max(v.co.z, 0)
kazu("草")
if os.environ.get("ARA"):
    bpy.ops.wm.save_as_mainfile(filepath=os.environ["ARA"], check_existing=False)
    sys.stdout.flush()
    os._exit(0)

# ================================================================ どこからも見えない面を捨てる（重なり・柱の裏・荷物の底）
from mathutils.bvhtree import BVHTree                                 # noqa: E402
vs, fs = [], []
OBS = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in OBS:
    b = len(vs)
    vs += [v.co.copy() for v in o.data.vertices]
    o.data.calc_loop_triangles()
    fs += [[b + i for i in t.vertices] for t in o.data.loop_triangles]
b = len(vs)
vs += [V((-20, -20, 0)), V((20, -20, 0)), V((20, 20, 0)), V((-20, 20, 0))]
fs.append([b, b + 1, b + 2, b + 3])
T = BVHTree.FromPolygons(vs, fs)
DIRS = [V((math.cos(i * 2.39996) * math.sqrt(1 - h * h), math.sin(i * 2.39996) * math.sqrt(1 - h * h), h)) for i in range(140) for h in [1 - 2 * (i + .5) / 140]]


def seen(me, tri):
    """この三角から外へ、0.45 m 先まで見通せる向きが1つでもあれば、見える面。"""
    q = [me.vertices[i].co for i in tri.vertices]
    n = (q[1] - q[0]).cross(q[2] - q[0])
    if n.length < 1e-9:
        return False
    n = n.normalized()
    c = (q[0] + q[1] + q[2]) / 3
    pts = [c] + [c.lerp(a, f) for a in q for f in (.92, .5)] + [c.lerp((a + b_) / 2, .92) for a, b_ in zip(q, q[1:] + q[:1])]
    for s in pts:
        s = s + n * .0015
        if s.z < 0:
            continue
        for d in DIRS:
            if d.dot(n) > .06:
                hit = T.ray_cast(s, d, 30)
                if hit[0] is None or hit[3] > .45 and hit[1].dot(d) < 0:   # 裏から抜けた時は、何かの中にいる
                    return True
    return False


gone = 0
for o in OBS:
    live = set()
    for t in o.data.loop_triangles:
        if t.polygon_index not in live and seen(o.data, t):
            live.add(t.polygon_index)
    dead = [p.index for p in o.data.polygons if p.index not in live]
    if dead:
        gone += len(dead)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[i] for i in dead], context="FACES")
        bm.to_mesh(o.data)
        bm.free()
        if not o.data.polygons:
            bpy.data.objects.remove(o)
print("捨てた面", gone)
save(HERE, "akichi_kasha")
