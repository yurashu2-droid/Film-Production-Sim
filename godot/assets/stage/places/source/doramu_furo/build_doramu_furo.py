import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path[:0] = [os.path.join(HERE, "..", "dougu"), os.path.join(HERE, "..", "doramu_yama")]
from kan import *

start()
random.seed(4)
R = random.uniform
RED, SOOT, BRICK, ASH = mat("aka", "#c4503a", .55), mat("susu", "#3d3836"), mat("renga", "#a9654a"), mat("hai", "#a8a399")
WOOD, WOOD2, CUT = mat("wood", "#b98148"), mat("wood2", "#7e5433"), mat("koguchi", "#e2bd85")
WATER, SKY, SKY2, WHITE = mat("yu", "#58b5a8", .25), mat("sora", "#5b9bcb"), mat("sora2", "#9cc9de"), mat("shiro", "#f0ead8")
GREEN, BAMBOO, EMBER = mat("kame", "#5f9a4c"), mat("take", "#d3b45c"), mat("hi_okibi", "#ff7a2a", .6, 0, 2.5)
DX, DY, H = -.20, -.10, .30                      # 缶の真ん中と、れんがの高さ


def rope(c, r, axis="x", k=2, m=WHITE):
    """なわの巻き（axis の向きの棒に巻く）"""
    rot = {"x": (0, 90, 0), "z": (0, 0, 0), "y": (90, 0, 0)}[axis]
    return [lathe([(r - .004, -.03), (r + .008, -.02), (r + .008, .02), (r - .004, .03)], m, 6, c, rot, name="nawa")]


def bamboo(a, b, r, joints):
    """竹：ふしのある棒"""
    a, b = V(a), V(b)
    L = (b - a).length
    pr = [(r * 1.05, 0)]
    for i in range(1, joints + 1):
        z = L * (i - .35 + .1 * math.sin(i * 2.1)) / joints
        pr += [(r * .97, z - .018), (r * 1.22, z), (r * .97, z + .018)]
    pr += [(r, L)]
    o = lathe(pr, BAMBOO, 7, name="take")
    o.data.transform(Matrix.Translation(a) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4())
    return o


def log(a, b, r, n=7):
    a, b = V(a), V(b)
    o = lathe([(r, 0), (r * 1.02, (b - a).length)], WOOD2, n, rot=(0, 0, R(0, 50)), name="maki")
    paint(o, CUT, lambda c, q: abs(q.z) > .9)
    o.data.transform(Matrix.Translation(a) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4())
    return o


# --- かまど：れんがをコの字に4段。手前があいている
for s in (-1, 1):
    box((DX + s * .27, DY - .01, H / 2 - .004), (.10, .60, H - .012), ASH, 0)               # 目地
box((DX, DY + .27, H / 2 - .004), (.56, .10, H - .012), ASH, 0)
for k in range(4):
    z = .037 + k * .074
    e = .055 if k % 2 else -.05
    for s in (-1, 1):
        for i in range(3):
            y0 = [-.33, -.115 + e, .105 + e][i]
            y1 = [-.127 + e, .093 + e, .33][i]
            o = box((DX + s * .27 + R(-.006, .006), DY + (y0 + y1) / 2, z), (.128, y1 - y0, .063), BRICK, 0, (0, 0, R(-2, 2)))
            if random.random() < .16:
                paint(o, SOOT, lambda c, q: True)
    for i in range(2):
        box((DX - .1 + .2 * i + e * .5, DY + .275, z), (.19, .125, .063), BRICK, 0, (0, 0, R(-2, 2)))
box((DX, DY - .285, H - .012), (.62, .075, .024), SOOT, .003)                               # 口の上の鉄の板
for x in (-.1, .1):
    box((DX + x, DY, H - .008), (.03, .56, .02), SOOT, 0)                                   # 缶を受ける鉄の棒
box((DX + .33, DY - .40, .035), (.20, .11, .066), BRICK, 0, (0, 0, 24))                     # ころがったれんが
# 灰と、まきと、おき火
rs = []
for k, z in ((1, 0), (.82, .035), (.35, .06)):
    rs.append([(DX + (.20 + .05 * math.sin(i * 2.3)) * k * math.cos(i * .7854), DY - .20 + (.36 + .04 * math.sin(i * 1.7)) * k * math.sin(i * .7854), z) for i in range(8)])
loft(rs, ASH, name="hai")
for a, b, r in (((-.13, -.72, .075), (.02, .05, .10), .042), ((.10, -.66, .07), (-.05, .08, .11), .038), ((-.02, -.60, .135), (.03, .1, .16), .035)):
    log((DX + a[0], DY + a[1], a[2]), (DX + b[0], DY + b[1], b[2]), r)
for x, y, r in ((-.11, -.30, .035), (.0, -.36, .040), (.10, -.29, .034), (-.05, -.18, .045), (.08, -.14, .04), (-.02, -.37, .04), (.10, -.36, .035)):
    ball((DX + x, DY + y, min(.06, .025 + r)), r, EMBER, 1, (1, 1, 1), name="hi_oki")

# --- 缶と湯
LEVEL = .055
o = kan(RED, SOOT, [(205, .73, .035, .2)], WHITE, LEVEL, floor=WATER)
paint(o[0], SOOT, lambda c, q: c.z < .315 and q.z > -.9 and math.hypot(c.x, c.y) > .1)       # すす
o += drip(WHITE, -5, [(-.5, 0, .56), (0, .5, .72)]) + drip(SKY2, -2, [(-.4, .15, .62)])
for i in range(N):                                                                          # すすの、なめ上がったあと
    h = [.10, .05, .108, .03, .08, .108, .06][i % 7]
    rg = []
    for z, u in ((.30, .5), (.325, .46), (.335 + h * .6, .30), (.345 + h * 1.3, .07)):
        l, m_ = (i + .06 - u) * ST, (i + .06 + u * .85) * ST
        rg.append([on(l, z, .004), on(m_, z, .004), on(m_, z, -.008), on(l, z, -.008)])
    o.append(loft(rg, SOOT, name="susu"))
W = .88 - LEVEL
for r, a0, a1 in ((.19, 20, 120), (.235, 150, 260), (.18, 215, 300)):                       # 湯の波
    A = [math.radians(a0 + (a1 - a0) * i / 5) for i in range(6)]
    wd = [.001, .009, .012, .012, .009, .001]
    rg = [[((r - w) * math.cos(t), (r - w) * math.sin(t), z) for z in (W - .004, W + .004)] + [((r + w) * math.cos(t), (r + w) * math.sin(t), z) for z in (W + .004, W - .004)] for t, w in zip(A, wd)]
    o.append(loft(rg, SKY2, name="nami"))
put(o, (DX, DY, H), (0, 0, 6))

# --- かめのおもちゃ（ふちにあごをのせて、いい湯）
K = [lathe([(.10, -.02), (.135, .015), (.128, .04)], BAMBOO, 10, name="kora"), lathe([(.128, .035), (.112, .078), (.07, .108), (.02, .118)], GREEN, 10, name="kora")]
for a in range(5):                                                                          # こうらの模様
    t = math.radians(a * 72 + 36)
    K.append(move(lathe([(.030, 0), (.022, .012)], WATER, 5), (0, 0, 0), (0, 46, 0)))
    move(K[-1], (.099, 0, .076))
    move(K[-1], rot=(0, 0, math.degrees(t)))
K.append(tube([(0, -.09, .03), (0, -.15, .07), (0, -.185, .11)], [.045, .042, .045], BAMBOO, 8))
K.append(ball((0, -.205, .145), .072, BAMBOO, 2, (1.05, 1.08, .92)))
for s in (-1, 1):
    K.append(ball((s * .036, -.258, .163), .022, WHITE, 1))
    K.append(box((s * .036, -.277, .158), (.026, .012, .009), SOOT, 0, (0, s * 8, 0)))       # 目を細めている
    K.append(ball((s * .050, -.252, .126), .015, RED, 1, (1, .6, .8)))                      # ほてった頬
    K.append(tube([(s * .10, -.07, .02), (s * .155, -.11, .035), (s * .185, -.15, .015)], [.026, .032, .018], BAMBOO, 6))
K.append(tube([(-.022, -.266, .124), (0, -.274, .114), (.022, -.266, .124)], .007, SOOT, 4))
T = [box((0, 0, .012), (.115, .085, .022), WHITE, .006), box((.003, -.004, .033), (.105, .078, .020), WHITE, .006), box((.03, -.002, .023), (.018, .092, .046), RED, .003)]
K += put(T, (0, -.195, .205), (4, 0, 9))                                                    # 頭の、たたんだ手ぬぐい
put(K, (DX + .015, DY - .035, H + W + .008), (0, 0, 14))

# --- 木のふた：左に立てかけ
L = []
for i in range(5):
    x0, x1 = -.30 + .12 * i + .002, -.30 + .12 * (i + 1) - .002
    h0, h1 = math.sqrt(max(.305 ** 2 - x0 * x0, .05 ** 2)), math.sqrt(max(.305 ** 2 - x1 * x1, .05 ** 2))
    pts = [(x0, -h0), (x1, -h1), (x1, h1), (x0, h0)]
    if i in (1, 3, 2):
        m = (x0 + x1) / 2
        hm = math.sqrt(.305 ** 2 - m * m)
        pts = [(x0, -h0), (m, -hm), (x1, -h1), (x1, h1), (m, hm), (x0, h0)]
    L.append(prism(pts, .026, CUT if i == 1 else WOOD, name="futa"))
for z in (-.13, .13):
    L.append(box((0, -.026, z), (.50, .03, .05), WOOD2, .006))
L.append(tube(curve([(0, -.006, -.08), (0, -.085, -.05), (0, -.085, .05), (0, -.006, .08)], 2), .012, WOOD2, 5))
put(L, (0, 0, .30))
put(L, (0, 0, 0), (-15, 0, 0))
put(L, (DX - .462, DY - .02, .008), (0, 0, -78))

# --- まきの山（左）と、火吹き竹
for x, z, r in ((-1.52, .066, .065), (-1.385, .063, .062), (-1.25, .067, .066), (-1.115, .061, .06), (-1.45, .156, .062), (-1.315, .155, .062), (-1.18, .154, .06), (-1.38, .245, .06), (-1.245, .244, .058)):
    y = R(-.03, .03)
    log((x + R(-.005, .005), -.02 + y, z), (x, .46 + y, z), r, 6)
bamboo((DX - .42, DY - .62, .027), (DX - .325, DY - .30, .285), .020, 3)

# --- 踏み台（右。2段）
for x, z, h in ((.33, .54, .54), (.65, .27, .27)):
    for y in (-.36, .16):
        box((x, y, (h - .035) / 2), (.27, .035, h - .035), WOOD2, .004)
    for i in (-1, 1):
        box((x + i * .077, -.10, z - .018), (.148, .62, .036), WOOD if i > 0 else CUT, .006)
box((.205, -.10, .30), (.022, .50, .08), WOOD, .003)
box((.473, -.10, .40), (.022, .52, .10), WOOD, .003)
# --- すのこ（右手前）と、おけと、げた
SX, SY = 1.20, -.44
for x in (-.30, .30):
    box((SX + x, SY, .025), (.055, .92, .05), WOOD2, .004)
for i in range(7):
    box((SX, SY - .40 + .1333 * i, .062), (.80 + R(-.02, .02), .102, .026), WOOD if i % 3 else CUT, .005, (0, 0, R(-.8, .8)))
O = [lathe([(.115, 0), (.14, .125), (.122, .125), (.104, .02)], CUT, 11, name="oke")]
for z in (.025, .085):
    r = .115 + .2 * z
    O.append(lathe([(r - .002, z), (r + .009, z), (r + .012, z + .018), (r, z + .018)], WOOD2, 11, name="taga"))
O += [box((0, 0, .15), (.05, .03, .07), CUT, .004)] and [ball((.03, .0, .055), .055, SKY2, 1, (1.1, .9, .7), name="sekken")]
put(O, (SX + .20, SY + .22, .075), (0, 0, 20))
for i, x in enumerate((-.23, -.08)):
    G = [box((0, 0, .045), (.10, .23, .022), WOOD, .006), box((0, -.055, .018), (.085, .022, .036), WOOD2, 0), box((0, .055, .018), (.085, .022, .036), WOOD2, 0)]
    G += [tube([(s * .040, .04, .05), (s * .030, -.02, .085), (0, -.07, .054)], .010, RED, 5) for s in (-1, 1)]
    put(G, (SX + x, SY - .22 - .03 * i, .075), (0, 0, 10 - 16 * i))

# --- 竹ざお。足はペンキの缶にコンクリートで立ててある
PY, TOPZ = .80, 2.16
for x, h, lean in ((-1.50, 2.30, .04), (1.50, 2.24, -.03)):
    m = SKY if x < 0 else RED
    lathe([(.145, 0), (.145, .24), (.152, .25), (.152, .265), (.132, .265), (.130, .235)], m, 10, (x, PY, 0), name="penkikan")
    lathe([(.133, .20), (.133, .245), (.05, .262)], ASH, 10, (x, PY, 0), name="konkuri")
    lathe([(.147, .08), (.147, .17)], WHITE, 10, (x, PY, 0))
    bamboo((x, PY, .05), (x + lean, PY, h), .030, 6)


def bar(x):                                                                                 # 横ざおの、たわみ
    return TOPZ - .045 * (1 - (x / 1.6) ** 2)


pts, rr = [], []
for i in range(9):
    x = -1.64 + 3.28 * i / 8
    for d, k in ((-.02, 1), (0, 1.22), (.02, 1)):
        pts.append((x + d, PY - .055, bar(x)))
        rr.append(.024 * k)
tube(pts, rr, BAMBOO, 6, "yokozao")
for x in (-1.462, 1.472):
    rope((x, PY - .055, bar(x)), .034, "x")
    rope((x, PY - .02, bar(x)), .036, "z")

# --- 目かくしの布：撮影の空の絵の、切れはし。すじごとに、丘・かすみ・雲・空の高さを決めて作る
X0, X1, NC = -1.36, .92, 30


def fold(x, t):                                                                             # 布のひだ（下へいくほど大きい）
    return PY - .055 + (.012 + .035 * t) * math.sin(x * 9.5 + .8) + .012 * math.sin(x * 21) * t


def bump(x, cs):
    return max([0] + [h * math.sqrt(max(0, 1 - ((x - c) / w) ** 2)) for c, w, h in cs])


def bands(i, x):
    top = bar(x) - .075 - .030 * abs(math.sin((x - X0) / (X1 - X0) * math.pi * 6))
    bot = .50 + [.0, .05, .02, .07, -.02, .03][i % 6] + (.16 if i > NC - 4 else 0) + (.06 if i in (9, 10) else 0)
    hill = max(bot + .05, .80 + .13 * math.sin(x * 2.1 + .4) + .035 * math.sin(x * 6))
    haze = hill + .16
    base = 1.17 + .02 * math.sin(x * 7)
    c1 = bump(x, [(-1.02, .30, .26), (-.72, .32, .50), (-.38, .30, .38), (-.08, .25, .20)])
    c2 = bump(x, [(.56, .20, .16), (.76, .22, .27), (.98, .2, .16)])
    c = max(c1, c2)
    sh = min(c * .55, .075 + .05 * abs(math.sin(x * 8.5)))
    return [bot, hill, haze, base, base + sh, base + c, max(base + c, 1.80 + .03 * math.sin(x * 4)), top]


bm = bmesh.new()
faces = []
xs = [X0 + (X1 - X0) * i / NC for i in range(NC + 1)]
bd = [[max(b, .3) for b in bands(i, x)] for i, x in enumerate(xs)]


def at(i, z, d):
    t = min(1, max(0, (2.1 - z) / 1.6))
    return bm.verts.new((xs[i], fold(xs[i], t) + d, z))


for d in (-.006, .006):
    g = [[at(i, z, d) for z in bd[i]] for i in range(NC + 1)]
    faces.append(g)
mats = [GREEN, WHITE, SKY2, ASH, WHITE, SKY2, SKY]
fm = []
for s, g in enumerate(faces):
    for i in range(NC):
        for k in range(7):
            q = [g[i][k], g[i + 1][k], g[i + 1][k + 1], g[i][k + 1]]
            if s:
                q.reverse()
            fm.append((bm.faces.new(q), mats[k] if s == 0 else CUT))
F, B = faces
for i in range(NC):
    fm.append((bm.faces.new((F[i + 1][0], F[i][0], B[i][0], B[i + 1][0])), CUT))
    fm.append((bm.faces.new((F[i][7], F[i + 1][7], B[i + 1][7], B[i][7])), CUT))
for k in range(7):
    fm.append((bm.faces.new((F[0][k + 1], F[0][k], B[0][k], B[0][k + 1])), CUT))
    fm.append((bm.faces.new((F[NC][k], F[NC][k + 1], B[NC][k + 1], B[NC][k])), CUT))
used = []
for f, m in fm:
    if m not in used:
        used.append(m)
    f.material_index = used.index(m)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0008)
o = obj(bm, used[0], "nuno")
for m in used[1:]:
    o.data.materials.append(m)
for i in range(7):                                                                          # 布をつるす、ひもの輪
    x = X0 + .03 + (X1 - X0 - .06) * i / 6
    zt = bar(x)
    y = fold(x, 0)
    tube([(x, y - .010, zt - .13), (x, PY - .092, zt), (x, PY - .055, zt + .036), (x, PY - .018, zt), (x, y + .010, zt - .13), (x, y - .010, zt - .13)], .008, WHITE, 4, "himo")
box((-1.05, fold(-1.05, .55) - .012, 1.05), (.17, .02, .15), RED, .004, (0, 12, 0))         # つぎあて
# --- 干した手ぬぐい（青い水玉）
for x, w, za, zb, m, m2 in ((1.20, .30, 1.42, 1.62, WHITE, SKY),):
    zt = bar(x) + .030
    yy = PY - .055
    pr = [(yy - .034 - .02, za), (yy - .040, (za + zt) / 2), (yy - .034, zt - .03), (yy, zt + .004), (yy + .034, zt - .03), (yy + .04, zb)]
    k = 5
    rg = []
    for i in range(k + 1):
        xx = x - w / 2 + w * i / k
        s = .014 * (-1) ** i
        out = [(xx, y + (s if z < zt - .1 else 0), z) for y, z in pr]
        rg.append(out + [(xx, y + (s if z < zt - .1 else 0) + (.010 if y < yy - .001 else -.010 if y > yy + .001 else 0), z - (.010 if abs(y - yy) < .001 else 0)) for y, z in reversed(pr)])
    t = loft(rg, m, name="tenugui")
    for dz in (.0, 1):
        z = za + .05 + dz * .52
        paint(t, m2, lambda c, q: c.z < za + .02)
    for i, (a, z) in enumerate(((-.09, .10), (.03, .16), (.10, .07), (-.04, .28), (.09, .31), (-.10, .43), (.02, .46))):
        lathe([(.026, 0), (.026, .030)], m2, 7, (x + a, yy - .026 - .02 * (1 - z / .5), za + z), (90, 0, 0), name="mizutama")
save(HERE, "doramu_furo")
