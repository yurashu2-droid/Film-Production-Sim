"""発泡スチロールの神殿柱。家電の緩衝材を4段積み、正面だけ丸く削って石の色に塗った物。
    python dougu/bl.py column/build_column.py"""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
random.seed(5)
STONE, SHADE, LITE = mat("stone", "#C2AF8E", .9), mat("shade", "#97835F", .95), mat("lite", "#D8C8A6", .9)
FOAM, DENT = mat("foam", "#F3F6F8", .85), mat("dent", "#B9CAD8", .9)
GOLD, KRAFT, DEEP = mat("gold", "#DDA63A", .5), mat("kraft", "#B98350", .9), mat("deep", "#7F95A8", .95)
TAPE, WOOD, INK, RED = mat("tape", "#4C8FC4", .6), mat("wood", "#D9AE6C", .85), mat("ink", "#343A45", .6), mat("red", "#D2503F", .6)


def chip(host, c, r, n=8, squash=(1, 1, 1), size=.012):
    """かどを、でこぼこの玉で欠く。切り口は白い発泡スチロールで、粒が半分うまっている。"""
    t = ball((0, 0, 0), r, FOAM, 1, squash, (random.random() * 90, 20, 40))
    for v in t.data.vertices:
        v.co = v.co * random.uniform(.82, 1.1) + V(c)
    cut(host, t)
    i = [m.name for m in host.data.materials].index("foam")
    fs = [p for p in host.data.polygons if p.material_index == i and (p.center - V(c)).length < r * 1.15 and p.area > 1e-5]
    put, tries = [], 0
    while fs and len(put) < n and tries < 400:
        tries += 1
        f = random.choices(fs, [p.area for p in fs])[0]
        vs = [host.data.vertices[k].co for k in f.vertices]
        w = [random.random() + .15 for _ in vs]
        q = sum((v * k for v, k in zip(vs, w)), V()) / sum(w)
        if abs(q.x) > .279 - size or abs(q.y) > .279 - size or q.z > 1.80 - size:
            continue
        if all((q - o).length > size * 1.7 for o in put):
            put.append(q)
            ball(q + f.normal * size * .15, size * random.uniform(.8, 1.2), FOAM, 1, name="tsubu")


# ---- 柱の胴：緩衝材の段。正面は溝を彫って塗り、後ろは箱に入っていた時の四角いまま
N, BACK = 7, .20


def radius(z):
    t = max(0, (z - .22) / 1.2)
    return .212 - .034 * t ** 1.6


def drum(z0, z1):
    h, ch = z1 - z0, .009
    mid = [z0 + h * .3, z0 + h * .68]                                   # 塗りのはみ出しが、ぎざぎざになる高さ
    if z0 < .25:
        mid = [.275, z0 + h * .62]
    elif z1 > 1.38:
        mid = [z0 + h * .42, 1.385]
    elif z0 < .53:
        mid = []
    zs = [z0, z0 + ch] + mid + [z1 - ch, z1]
    rings, kind = [], []
    for k, z in enumerate(zs):
        e = .010 if k in (0, len(zs) - 1) else 0
        r = radius(z) - e
        d = 0 if z < .25 or z > 1.40 else .026
        p, kind = [], []
        for i in range(N):
            for u, dd, kd in ((0, 0, STONE), (.2, 0, STONE), (.38, d, SHADE), (.82, d, STONE)):
                a = math.pi * (1 + (i + u) / N)
                p.append(((r - dd) * math.cos(a), (r - dd) * math.sin(a), z))
                kind.append(kd)
        j1, j2 = random.uniform(.0, .085), random.uniform(.0, .085)
        b, c = BACK - e, .022
        p += [(r, 0, z), (r, .012 + j1, z), (r, b - c, z), (r - c, b, z), (-r + c, b, z), (-r, b - c, z), (-r, .012 + j2, z)]
        kind += [STONE, FOAM, FOAM, FOAM, FOAM, FOAM, STONE]
        rings.append(p)
    o = loft(rings, FOAM, name="drum")
    for m in (STONE, SHADE):
        o.data.materials.append(m)
    ix = {"foam": 0, "stone": 1, "shade": 2}
    n = len(kind)
    for k, f in enumerate(o.data.polygons):
        if k < n * (len(zs) - 1):
            f.material_index = ix[kind[k % n].name]
    return o


def rrect(w, h, c, cx=0, cz=0):
    x, z = w / 2, h / 2
    return [(cx + a, cz + b) for a, b in ((-x + c, -z), (x - c, -z), (x, -z + c), (x, z - c), (x - c, z), (-x + c, z), (-x, z - c), (-x, -z + c))]


def hole(poly, depth, m=DENT, y=None):
    """後ろの面から depth だけ彫る道具"""
    return prism(poly, .3, m, (0, (BACK if y is None else y) - depth + .15, 0))


CX, CY, CR = 0, .030, .046                                             # 芯（布を巻いてあった紙の筒）
# 下：引き出しのように段のついた、ふつうの緩衝材
A = drum(.215, .52)
cut(A, hole(rrect(.30, .20, .02, 0, .372), .05), hole(rrect(.13, .13, .02, -.05, .372), .10), hole(rrect(.05, .254, .012, .095, .372), .085))
# 二段目：前半分だけ。後ろは無くて、芯がむき出し
B = drum(.52, .84)
cut(B, box((0, .215, .68), (.6, .38, .4), FOAM, 0))
for z in (.60, .735):
    cut(B, box((0, .025, z), (.5, .012, .008), DENT, 0, (0, 5 if z < .7 else -4, 0)))    # 切った時の、のこぎりの跡
chip(B, (.105, -.175, .845), .068, 5, size=.013)
move(B, (.004, -.003, 0), (0, 0, 1.5))
# 三段目：テレビの形のくぼみ
C = drum(.84, 1.215)
tz = 1.0
ant = []
for s in (-1, 1):
    q = [(s * .008, tz + .08), (s * .034, tz + .08), (s * .098, tz + .176), (s * .074, tz + .19)]
    cut(C, hole(q[::s], .055))
for s in (-1, 1):
    cut(C, hole([(s * .07, tz - .08), (s * .10, tz - .08), (s * .118, tz - .135), (s * .095, tz - .135)][::-s], .055))
cut(C, hole(rrect(.296, .20, .03, 0, tz), .075))
cut(C, hole(rrect(.175, .145, .035, .042, tz), .115, DEEP))
for z in (tz + .042, tz - .012):
    cut(C, hole([(-.098 + .021 * math.cos(a * math.pi / 4), z + .021 * math.sin(a * math.pi / 4)) for a in range(8)], .10))
cut(C, hole(rrect(.044, .012, .002, -.098, tz - .058), .09))
chip(C, (-.085, -.175, 1.215), .078, 5, size=.013)
move(C, (-.005, .002, 0), (0, 0, -1.5))
# 四段目：リモコンが入ったまま
D = drum(1.215, 1.44)
cut(D, hole(rrect(.066, .176, .012, .092, 1.325), .045))
cut(D, hole([(.092 + .045 * math.cos(a * math.pi / 4), 1.29 + .03 * math.sin(a * math.pi / 4)) for a in range(8)], .03))
move(D, (.004, 0, 0), (0, 0, 1))
box((.095, .172, 1.323), (.050, .034, .158), INK, .007, (0, 0, 1), name="remote")
ball((.095, .189, 1.382), .010, RED, 1, (1, .5, 1))
for i in range(6):
    box((.083 + .024 * (i % 2), .190, 1.350 - .024 * (i // 2)), (.015, .008, .013), (GOLD if i == 5 else FOAM), 0)
box((.095, .190, 1.272), (.032, .008, .018), TAPE, 0)

# 芯の筒。台座から柱頭のてっぺんまで通っている
lathe([(CR, .05), (CR, 1.78)], KRAFT, 10, (CX, CY, 0), name="shin")
sp = [(CX + CR * math.cos(math.pi * (k + .5) / 5), CY + CR * math.sin(math.pi * (k + .5) / 5), .50 + k * .034) for k in range(11)]
tube(sp, .0045, WOOD, 3, "maki")                                       # 紙の筒の、ななめの継ぎ目
# 芯を発泡スチロールに留める青いテープ
def band(z, w=.045):
    r = CR + .004
    pts = [(-.13, .0305)] + [(CX + r * math.cos(a), CY + r * math.sin(a)) for a in [math.pi * (1 - i / 6) for i in range(7)]] + [(.135, .0305)]
    out = pts + [(x, y - .006) for x, y in reversed(pts)]
    o = prism(out, w, TAPE, name="tape")
    for v in o.data.vertices:
        v.co = V((v.co.x, v.co.z, z + v.co.y))
    o.data.flip_normals()
    return o
band(.665)
# つっかい棒：三段目の後ろが落ちないように
box((-.135, .150, .680), (.034, .034, .330), WOOD, 0, (0, 3, 0), name="tsukkai")
# 段の継ぎ目をまたぐテープ（白い所だけ）
for s, y, z, t in ((1, .150, 1.215, 8), (-1, .145, 1.215, -10)):
    box((s * (radius(z) + .001), y, z), (.007, .042, .12), TAPE, 0, (t, 0, 0), name="tape")
box((0, .2005, 1.222), (.046, .007, .085), TAPE, 0, (0, 9, 0), name="tape")

# ---- 台座
base = box((0, 0, .056), (.55, .55, .084), STONE, .010, name="plinth")
paint(base, FOAM, lambda c, n: n.y > .3)


def key(pts, w):
    """直角に曲がる線を、太さ w の1つの形に"""
    L, R = [], []
    P = [V((x, z)) for x, z in pts]
    for i, p in enumerate(P):
        a = (p - P[i - 1]).normalized() if i else (P[1] - p).normalized()
        b = (P[i + 1] - p).normalized() if i < len(P) - 1 else a
        na, nb = V((-a.y, a.x)), V((-b.y, b.x))
        o = na * w / 2 if (na - nb).length < .01 else (na + nb) * w / 2
        L.append(p + o)
        R.append(p - o)
    return [tuple(q) for q in L + R[::-1]]


for i in range(5):                                                      # 雷文を彫る
    x0 = -.235 + i * .096
    prism(key([(x0, .031), (x0, .083), (x0 + .068, .083), (x0 + .068, .048), (x0 + .034, .048), (x0 + .034, .064)], .0105), .03, SHADE, (0, -.275, 0), name="kizami%d" % i)
for o in [o for o in bpy.context.scene.objects if o.name.startswith("kizami")]:
    cut(base, o)
board = box((0, 0, .012), (.56, .56, .024), WOOD, 0, name="ita")      # 倒れないためのベニヤ
paint(board, STONE, lambda c, n: n.y < -.3)
chip(base, (.27, -.27, .105), .10, 5, size=.014)
tor = lathe([(.228, .094), (.255, .112), (.255, .134), (.228, .152), (.213, .158), (.213, .172), (.236, .184), (.236, .204), (.205, .222)], STONE, 16, name="base")
paint(tor, SHADE, lambda c, n: .150 < c.z < .176)
paint(tor, FOAM, lambda c, n: c.y > .075 + .05 * math.sin(c.z * 130))

# ---- 柱頭
neck = lathe([(.178, 1.425), (.200, 1.437), (.200, 1.455), (.174, 1.467)], GOLD, 14, name="neck")
paint(neck, FOAM, lambda c, n: c.y > .06)
bell = lathe([(.168, 1.45), (.176, 1.60), (.212, 1.715)], SHADE, 14, name="bell")
paint(bell, FOAM, lambda c, n: c.y > .055)


def leaf(ang, z, w, h, r0, out, m=LITE):
    """葉。根元は鐘形に差しこみ、先は外へ巻いて垂れる。真ん中のすじが山になる。"""
    prof = [(0, 0, .62), (.010, .30, 1.0), (.016, .42, .74), (.026, .66, .98), (.050, .88, .66), (.050 + out * .75, 1.0, .62), (.050 + out, .86, .22)]
    F, K = [], []
    for y, t, ww in prof:
        F.append([(s * w / 2 * ww, -y - (.012 if s == 0 else 0) + (.012 if abs(s) == 1 else 0) , t * h) for s in (-1, 0, 1)])
        K.append([(x * .93, p + .014, q - (.012 if t > .85 else 0)) for x, p, q in F[-1]])
    o = loft([f + k[::-1] for f, k in zip(F, K)], m, name="leaf")
    paint(o, STONE, lambda c, n: c.x > 0 and n.y < .2)
    return _place(o, ang, z, r0)


def _place(o, ang, z, r0):
    o.data.transform(Matrix.Rotation(math.radians(ang), 4, "Z") @ Matrix.Translation((0, -r0, z)))
    return o


for a in (-45, 45):                                                     # 上の段
    leaf(a, 1.50, .125, .135, .172, .035)
leaf(0, 1.50, .125, .175, .172, .045)
for a in (-68, -23, 23, 68):                                            # 下の段（1枚は取れて、つまようじだけ）
    if a != 23:
        leaf(a, 1.462, .135, .135, .176, .050)
scar = lathe([(.046, -.006), (.036, .012)], FOAM, 7, (0, 0, 0), (90, 0, 0))
move(scar, scale=(1, 1, 1.25))
_place(scar, 23, 1.515, .172)
for dx, dz in ((-.012, .015), (.014, -.012)):
    _place(tube([(dx, .02, dz), (dx, -.058, dz + .012)], .0042, WOOD, 5, "youji"), 23, 1.515, .172)
for i in range(4):
    _place(ball((random.uniform(-.026, .026), -.013, random.uniform(-.036, .036)), .010, FOAM, 1), 23, 1.515, .172)

ab = []
for k in range(4):                                                      # まわりがへこんだ天板
    q = math.pi / 2 * k
    for a, r in ((-.225, .262), (-.13, .222), (0, .212), (.13, .222), (.225, .262)):
        ab.append((a * math.cos(q) + r * math.sin(q), -(-a * math.sin(q) + r * math.cos(q))))
ab = [(x, y) for x, y in ab]
def slab(k, z0, z1, m, ch):
    return loft([[(x * s, y * s, z) for x, y in ab] for s, z in ((k - ch, z0), (k, z0 + .012), (k, z1 - .010), (k - ch, z1))], m, name="tenban")
low = loft([[(x * k, y * k, z) for x, y in ab] for k, z in ((.86, 1.695), (.92, 1.738))], SHADE, name="tenban")
top = slab(1.0, 1.735, 1.80, STONE, .035)
for o in (low, top):
    paint(o, FOAM, lambda c, n: c.y > .05 and n.z < .5 or c.y > .2)
cut(top, lathe([(.055, 1.74), (.055, 1.9)], DENT, 10, (CX, CY, 0)))
chip(top, (-.258, -.262, 1.785), .098, 5, size=.013)


def volute(x, y, ang):
    """渦巻き。帯を巻いた形を1枚で"""
    n, P, Q = 14, [], []
    for i in range(n):
        t = i / (n - 1)
        a, r = math.radians(100 - 560 * t), .068 * (1 - t) + .014
        th = .010 * (1 - t) + .005
        P.append((r * math.cos(a), r * math.sin(a)))
        Q.append(((r - th * 1.3) * math.cos(a), (r - th * 1.3) * math.sin(a)))
    s = 1 if x > 0 else -1
    P, Q = [(s * a, b) for a, b in P], [(s * a, b) for a, b in Q]
    disc = lathe([(.062, -.022), (.062, .012)], SHADE, 10, (0, 0, 0), (90, 0, 0), name="uzu_ura")
    sp = prism(P + Q[::-1], .05, LITE, name="uzu")
    eye = ball((0, -.018, 0), .019, GOLD, 1, (1, .7, 1))
    for o in (disc, sp, eye):
        o.data.transform(Matrix.Translation((x, y, 1.668)) @ Matrix.Rotation(math.radians(ang), 4, "Z"))


volute(.180, -.180, 28)
volute(-.180, -.180, -28)
for k in range(5):                                                      # 真ん中の花
    a = 2 * math.pi * k / 5 + math.pi / 2
    ball((.027 * math.cos(a), -.216, 1.754 + .027 * math.sin(a)), .019, LITE, 1, (1, .75, 1))
ball((0, -.225, 1.754), .016, GOLD, 1)

# 台の上にこぼれた粒
for x, y in ((.232, -.165), (.246, -.12), (-.235, .215)):
    ball((x, y, .104), .011, FOAM, 1, name="tsubu")

fuda(-.075, 1.335, "ushiro")
save(HERE, "column")
