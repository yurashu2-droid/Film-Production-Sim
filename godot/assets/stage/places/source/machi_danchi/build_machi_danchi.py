"""街：5階建ての団地。1戸だけ、ベランダを緑の幕にして「空を飛ぶ場面」を撮っている。
    python dougu/bl.py machi_danchi/build_machi_danchi.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "machi_koba"))
from build_machi_kyoutsuu import *                                    # noqa: E402,F403

hajime("#DDB4AA", "#E6DFCB", "mado_kurai shiro kuro hi aka hai ao midori kiiro uma")
R = random.Random(5)
U = ((-7.95, -4.7), (-4.7, -1.4), (1.2, 4.6), (4.6, 7.95))
F = (2.8, 5.6, 8.4, 11.2)
OKU, MAE = 3.6, 4.5                                                   # 奥の壁／ベランダの先

dou = B(-8, 8, -OKU, 4.5, 0, 14.2, "kabe")
kai = B(-1.4, 1.2, -MAE, -1.0, 0, 16.0, "obi", .04)
B(-1.58, 1.38, -4.66, -.82, 15.98, 16.25, "kuro", .05)

# ------------------------------------------------ 窓（奥の壁・階段室・横）
HYO = {11.2: ("futon_k", "rail", "sudare", "wash"), 8.4: ("wash", "hi", "plain_s", "green"),
       5.6: ("sun", "futon_a", "rail", "plain"), 2.8: ("plain", "ac", "sudare", "rail")}
tools = []
for f in (0,) + F:
    for i, (x0, x1) in enumerate(U):
        kind = HYO[f][i] if f else "plain"
        a, b = x0 + .5, x1 - .5
        z0, z1 = f + .12, f + 2.15
        if f == 0:
            z0, z1 = .9, 2.2
        if kind == "green":
            continue
        tools.append(hole("F", rect(a, b, z0, z1), OKU, .2, to=.1))
        RG("F", rect(a, b, z0, z1, -.01), rect(a, b, z0, z1, .09), OKU - .03, OKU + .06, "shiro")
        for k in (1, 2) if b - a > 2.3 else (1,):
            u = a + (b - a) * k / (3 if b - a > 2.3 else 2)
            W("F", u - .05, u + .05, OKU - .21, OKU - .1, z0, z1, "shiro")
        if kind == "hi":                                                # 灯りは、引き戸1枚ぶん
            W("F", a + .02, a + (b - a) / 3, OKU - .21, OKU - .17, z0, z1, "hi")
            W("F", a + (b - a) * .72, b, OKU - .21, OKU - .17, z0, z1, "shiro")
        elif R.random() < .45:
            k = R.uniform(.25, .45)
            W("F", *((a, a + (b - a) * k) if R.random() < .5 else (b - (b - a) * k, b)), OKU - .21, OKU - .17, z0, z1, "shiro")
for f in "LR":
    for z in F:
        tools.append(hole(f, rect(.95, 2.05, z + .9, z + 1.9), 8.0, .2))
        mado(f, .95, 2.05, z + .9, z + 1.9, 8.0, w=.09, out=.05, sd=.05, depth=.2, curtain=(-1, .4) if (f, z) in (("L", 5.6), ("R", 8.4)) else None)
horu([dou], tools)
tools = []
for f in F:                                                           # 階段室の縦の窓：踊り場ごとに
    tools.append(hole("F", rect(-.72, .52, f + .35, f + 1.95), MAE, .25, side="obi"))
    mado("F", -.72, .52, f + .35, f + 1.95, MAE, w=.09, out=.1, bars=(1, 2), depth=.25)
tools.append(hole("F", rect(-.75, .55, -.3, 2.2), MAE, .6, "kuro", "obi"))
horu([kai], tools)
W("F", -1.35, 1.15, MAE - .02, 5.5, 2.38, 2.54, "kuro", .03)              # 入口のひさし
for u in (-1.2, 1.0):
    TU("F", [(u, MAE, 1.75), (u, 5.35, 2.42)], .05, "kuro", 4)
for u in (-1.38, 1.18):                                               # 階段室の両はしの筋
    W("F", u - .09, u + .09, MAE - .05, MAE + .06, .01, 15.95, "obi")
W("F", -1.4, 1.2, MAE - .05, MAE + .06, 14.3, 14.55, "kabe")
RG("F", arc(-.1, 15.25, .3, .3, 0, 360, 10)[:-1], arc(-.1, 15.25, .42, .42, 0, 360, 10)[:-1], MAE - .05, MAE + .08, "shiro")       # 時計
disc("F", -.1, 15.25, .33, MAE - .05, MAE + .03, "shiro", 10)
W("F", -.13, -.07, MAE, MAE + .06, 15.22, 15.46, "kuro")
W("F", -.12, .08, MAE, MAE + .06, 15.22, 15.28, "kuro")

# ------------------------------------------------ 屋上のふち
paint(B(-8.0, 8.0, -4.55, 4.5, 14.18, 14.34, "kabe"), C["hai"], lambda c, n: n.z > .9)
for x0, x1 in ((-8.12, -1.42), (1.22, 8.12)):
    B(x0, x1, -4.68, -4.3, 14.32, 14.62, "kuro", .04)
B(-8.12, 8.12, 4.2, 4.62, 14.32, 14.62, "kuro")
for s in (-1, 1):
    B(*sorted((s * 7.75, s * 8.12)), -4.35, 4.25, 14.32, 14.61, "kuro")
W("B", -8.05, 8.05, 4.4, 4.58, 6.9, 7.1, "obi")

# ------------------------------------------------ ベランダ
for s in (-1, 1):
    B(*sorted((s * 7.86, s * 8.03)), -4.5, -3.4, 0, 14.2, "kabe")
for x in (-4.7, 4.6):                                                 # 戸ざかいの壁
    B(x - .06, x + .06, -4.44, -3.55, 0, 14.2, "kabe")


def teita(x0, x1, f, gap=False):
    """板の手すり壁と笠木"""
    W("F", x0 + .1, x1 - .1, 4.4, 4.5, f + .16 if f else 0, f + 1.02, "kabe")
    W("F", x0 + .07, x1 - .07, 4.36, 4.55, f + 1.0, f + 1.1, "obi")
    n = 3
    for i in range(1, n):
        u = x0 + (x1 - x0) * i / n
        W("F", u - .05, u + .05, 4.38, 4.525, f + .05, f + 1.02, "obi")


for f in (0,) + F:
    for i, (x0, x1) in enumerate(U):
        kind = HYO[f][i] if f else "plain"
        if f:
            B(x0 - .02, x1 + .02, -4.56, -3.5, f - .14, f + .08, "obi")        # 床板
        if kind in ("rail", "wash"):
            rail("F", x0 + .08, x1 - .08, 4.46, f + .08, f + 1.12, .55)
            W("F", x0 + .08, x1 - .08, 4.44, 4.48, f + .2, f + .25, "kuro")
        elif kind != "sun":
            teita(x0, x1, f)
        if kind == "sun":                                              # 勝手に囲ったサンルーム
            W("F", x0 + .1, x1 - .1, 4.38, 4.46, f + .05, f + 2.42, "mado_kurai")
            W("F", x0 + .07, x1 - .07, 4.36, 4.52, f + .05, f + .75, "shiro")
            W("F", x0 + .07, x1 - .07, 4.36, 4.53, f + 1.7, f + 1.8, "shiro")
            for k in range(5):
                u = x0 + .08 + k * (x1 - x0 - .28) / 4
                W("F", u, u + .12, 4.36, 4.54, f + .05, f + 2.42, "shiro")
            loft([[(x0 - .02, -3.55, z + .16), (x1 + .02, -3.55, z + .16), (x1 + .02, -4.78, z), (x0 - .02, -4.78, z)] for z in (f + 2.36, f + 2.46)], C["ao"])
            W("F", x0 + 1.95, x0 + 2.6, 4.42, 4.6, f + 1.05, f + 1.6, "hai")                                # 突き出た換気扇
            disc("F", x0 + 2.27, f + 1.32, .2, 4.58, 4.64, "kuro", 8)
        if kind.startswith("futon"):                                   # 布団
            c, d = ("kiiro", .06) if kind == "futon_k" else ("aka", -.1)
            u0, u1 = x0 + .45, x0 + 2.2
            loft([[(u, -4.5 - o, z) for u in (u0, u1)][::1] + [(u1, -4.5 - o - t, z), (u0, -4.5 - o - t, z)] for o, t, z in ((.02, .1, f + .22 + d), (.03, .15, f + .5), (.0, .16, f + .95), (-.02, .15, f + 1.17))], C[c])
            W("F", u0 - .015, u1 + .015, 4.5, 4.69, f + .55, f + .76, "shiro")
            loft([[(u0, -4.3, z), (u1, -4.3, z), (u1, -4.66, z), (u0, -4.66, z)] for z in (f + 1.09, f + 1.21)], C[c])
            W("F", x0 + 2.35, x0 + 2.95, 4.36, 4.6, f + .62, f + 1.17, "shiro")                            # 枕
        if kind == "sudare":                                           # すだれ：下のはしが少し傾く
            P = []
            for k in range(6):
                P.append(W("F", x0 + .5, x1 - 1.0, 4.52, 4.56, f + 1.2 + k * .235, f + 1.405 + k * .235, "kiiro"))
            for u in (x0 + .85, x1 - 1.35):
                P.append(W("F", u - .025, u + .025, 4.49, 4.58, f + 1.2, f + (3.02 if f > 11 else 2.72), "uma"))
            for o in P:
                move(o, rot=(0, 1.5 if x0 > 0 and f > 5 else -1, 0), about=((x0 + x1) / 2, -4.54, f + 2.6))
        if kind == "wash":
            TU("F", [(x0 + .05, 4.3, f + 2.05), (x1 - .03, 4.3, f + 2.05)], .035, "kuro", 4)
            u = x0 + .35
            for c, w, h in (("shiro", .55, .75), ("ao", .45, .6), ("shiro", .7, .5), ("aka", .42, .8)) if f > 9 else (("ao", .5, .85), ("shiro", .5, .7), ("shiro", .9, .95), ("kiiro", .4, .55)):
                W("F", u, u + w, 4.27, 4.33, f + 2.08 - h, f + 2.08, c)
                u += w + .1
        if kind in ("ac", "plain") and f:
            W("F", x1 - 1.15, x1 - .3, 3.8, 4.2, f + .62, f + 1.42, "hai")
            disc("F", x1 - .82, f + 1.05, .24, 4.18, 4.22, "kuro", 8)
            for u in (x1 - 1.05, x1 - .4):
                W("F", u - .04, u + .04, 3.85, 4.15, f + .05, f + .65, "kuro")
        if kind == "ac":                                               # 鉢の列とパラボラ
            for k, c in ((0, "midori"), (1, "midori"), (2, "aka")):
                u = x0 + .5 + k * .5
                W("F", u - .13, u + .13, 4.38, 4.62, f + 1.08, f + 1.28, "uma")
                ball((u, -4.5, f + 1.42), .21, C[c], 1, (1, .8, 1))
# たてどい
for x in (-7.62, -1.58, 1.4, 7.6):
    TU("F", [(x, 3.72, 14.2), (x, 3.72, .1)], .06, "hai", 5)
lathe([(.09, 0), (.34, .14)], C["shiro"], 8, (3.95, -4.72, 6.6), (62, 0, 25))    # パラボラ
T([(3.95, -4.46, 6.55), (3.95, -4.76, 6.62)], .04, "kuro", 4)

# ------------------------------------------------ 緑の撮影部屋と、飛ぶ役の人形（笑い）
f, x0, x1 = 8.4, 4.6, 7.95
s = []
for i in range(13):                                                   # 上の階から張った緑の幕
    s.append((x0 + .16 + i * .248, 4.36 - (.09 if i % 2 else 0)))
loft([[(u, -o, z) for u, o in s] + [(s[-1][0], -4.18, z), (s[0][0], -4.18, z)] for z in (f + 1.0, f + 2.52)], C["midori"], name="maku")
W("F", x0 + .02, x1 - .06, 4.16, 4.42, f + 2.44, f + 2.56, "kuro")
for u in (5.0, 6.3, 7.5):
    W("F", u - .07, u + .07, 4.14, 4.46, f + 2.36, f + 2.68, "kiiro")
s = []
for i in range(15):                                                   # 手すりを越えて垂れる緑の幕（ひだ）
    s.append((4.9 + i * .19, 4.6 + (.1 if i % 2 else 0)))
loft([[(u + k * (u - 6.2), -o - e, z) for u, o in s] + [(u + k * (u - 6.2), -4.52 - e, z) for u in (7.56, 4.9)] for z, e, k in ((f - 1.0, .05, .05), (f + .3, .02, .02), (f + 1.12, 0, 0))], C["midori"], name="maku")
W("F", 4.9, 7.56, 4.3, 4.68, f + 1.08, f + 1.16, "midori")
for u in (5.35, 6.95):                                                # 洗濯ばさみのような大きな留め具
    W("F", u - .09, u + .09, 4.28, 4.76, f + 1.0, f + 1.25, "kiiro")
# つり竿：上の階のベランダから
for x in (5.35, 7.05):
    B(x - .06, x + .06, -5.3, -3.8, 11.22, 11.34, "kuro")
    T([(x, -5.2, 11.25), (x + .05, -5.12, 10.05)], .035, "kuro", 3)
Y = -5.08


def karada(pts, c, n=8, sq=1.0):
    return tube([(x, Y + dy, z) for x, dy, z in pts], [p for p in sq], C[c], n)


ushiro = [(5.0, 0, 9.62), (5.25, 0, 9.66), (5.75, 0, 9.72), (6.35, 0, 9.86), (6.72, 0, 9.98)]
karada(ushiro, "kiiro", 8, (.2, .34, .37, .38, .24))
for dy, z1, z2 in ((-.17, 9.5, 9.12), (.14, 9.78, 9.86)):                # 脚（開いて、あいだに緑を見せる）
    karada([(5.35, dy, 9.65), (4.75, dy, z1), (4.2, dy, z2)], "kiiro", 6, (.2, .18, .15))
    karada([(4.24, dy, z2 + .0), (4.05, dy, z2 - .04)], "uma", 6, (.11, .1))
    box((3.98, Y + dy, z2 - .02), (.16, .24, .42), C["aka"], 0, (0, 12, 0))
karada([(6.5, -.2, 9.9), (7.05, -.24, 9.82), (7.6, -.2, 10.0)], "kiiro", 6, (.17, .14, .13))   # 前へのばした腕
ball((7.72, Y - .2, 10.04), .16, C["shiro"], 1)
karada([(6.5, .14, 9.8), (6.85, .2, 9.42), (6.45, .1, 9.3)], "kiiro", 6, (.15, .13, .12))
ball((7.08, Y, 10.2), .33, C["uma"], 2, (1, .95, 1.05))
nabe = lathe([(.37, 0), (.37, .3), (.27, .4)], C["hai"], 12, (7.04, Y, 10.27), (0, -14, 0))   # 頭になべ
T([(6.72, Y, 10.4), (6.4, Y, 10.42)], .045, "kuro", 4)
disc("F", 7.2, 10.17, .095, -Y + .27, -Y + .34, "shiro", 8)
disc("F", 7.23, 10.17, .05, -Y + .32, -Y + .36, "kuro", 6)
for x, z in ((5.6, 9.78), (6.1, 9.84), (6.5, 9.95)):                    # 寝間着のしま
    lathe([(.4, -.05), (.4, .05)], C["shiro"], 8, (x, Y, z), (0, 78, 0))
# マント：風呂敷（うしろへなびく）
G, cols, rows = [], 6, 4
for i in range(cols + 1):
    t = i / cols
    G.append([(6.75 - t * 2.45, Y + (j / rows - .5) * (.42 + .36 * t) + .03 * math.sin(i * 2), 10.26 + .62 * t * (1.25 - .5 * t) + .11 * math.sin(i * 1.7) + (.12 if j in (0, rows) else .2) * (-1 if j in (0, rows) else 1) * (.5 + t)) for j in range(rows + 1)])
bm = bmesh.new()
vs = [[[bm.verts.new((x, y, z + d)) for x, y, z in g] for g in G] for d in (0, .05)]
for a in range(2):
    for i in range(cols):
        for j in range(rows):
            bm.faces.new((vs[a][i][j], vs[a][i + 1][j], vs[a][i + 1][j + 1], vs[a][i][j + 1]))
fuchi = [(i, 0) for i in range(cols)] + [(cols, j) for j in range(rows)] + [(i, rows) for i in range(cols, 0, -1)] + [(0, j) for j in range(rows, 0, -1)]
for (i, j), (k, l) in zip(fuchi, fuchi[1:] + fuchi[:1]):
    bm.faces.new((vs[0][i][j], vs[0][k][l], vs[1][k][l], vs[1][i][j]))
obj(bm, C["aka"], "mant")
karada([(6.62, 0, 10.0), (6.72, 0, 10.02)], "aka", 8, (.3, .3))
# 風を送る大きな扇風機と、撮影の灯り（となりのベランダの手すりに）
u, z = 2.55, 10.35
W("F", u - .28, u + .28, 4.3, 4.72, f + 1.06, f + 1.2, "kuro")
T([(u, -4.5, f + 1.15), (u, -4.5, z)], .06, "kuro", 5)
lathe([(.62, -.1), (.68, 0), (.62, .1)], C["ao"], 12, (u + .14, -4.62, z), (0, 84, -42))
lathe([(.52, .08), (.52, .13)], C["hai"], 12, (u + .14, -4.62, z), (0, 84, -42))
lathe([(.14, -.3), (.18, .02), (.1, .2)], C["aka"], 8, (u + .14, -4.62, z), (0, 84, -42))
for k in range(4):
    a = math.radians(20 + 90 * k)
    o = prism([(.08, -.1), (.46, -.2), (.5, .12), (.1, .08)], .03, C["shiro"], (0, 0, 0), (90, 0, math.degrees(a)))
    move(o, loc=(0, 0, .15))
    move(o, loc=(u + .14, -4.62, z), rot=(0, 84, -42))

# ------------------------------------------------ 屋上：アンテナの林・水槽・鯉のぼり
for i, (x, h) in enumerate(((-7.2, 16.1), (-6.0, 15.5), (-4.2, 16.7), (-2.7, 15.7), (2.2, 15.4), (3.5, 16.3), (7.3, 15.8))):
    P = [T([(x, -3.0, 14.3), (x, -3.0, h)], .05, "kuro", 4)]
    yoko = i % 3
    for j in range(3 + (i % 2)):
        w = .62 - .1 * j
        P.append(B(x - w, x + w, -3.04, -2.96, h - .12 - j * .28, h - .04 - j * .28, "kuro") if yoko != 1 else B(x - .1 - w * .8, x - .1 + w * .8, -3.04, -2.96, h - .12 - j * .24, h - .04 - j * .24, "hai"))
    B(x - .22, x + .22, -3.22, -2.78, 14.3, 14.5, "hai")
    for o in P:
        move(o, rot=(0, 8 if i == 3 else R.uniform(-1.5, 1.5), R.uniform(-25, 25)), about=(x, -3.0, 14.4))
    if i in (2, 5):
        for d in ((-1.1, 1.2), (1.1, 1.0)):
            T([(x, -3.0, h - 1.0), (x + d[0], -3.0 + d[1], 14.3)], .02, "kuro", 3)
B(-6.2, -3.4, .4, 2.6, 14.9, 16.2, "shiro", .06)                         # 水槽
for x in (-6.0, -4.8, -3.6):
    B(x - .1, x + .1, .5, 2.5, 14.3, 14.92, "kuro")
    B(x - .05, x + .05, .36, 2.64, 14.95, 16.15, "hai")
hashigo((-3.38, 1.5, 14.35), (-3.38, 1.5, 16.35), .45, "kuro", axis=(0, 1, 0))
T([(4.9, -4.0, 14.3), (4.9, -4.0, 17.55)], .08, "shiro", 6)
B(4.68, 5.12, -4.22, -3.78, 14.3, 14.75, "kuro")
ball((4.9, -4.0, 17.55), .15, C["kiiro"], 1)
for z, n, c, w in ((17.1, 2.2, "kuro", .32), (16.35, 1.85, "aka", .28), (15.65, 1.5, "ao", .25)):
    sag = lambda t: -.32 * t * t * n / 2 + .06 * math.sin(t * 7)
    rs = []
    for t, k in ((0, .95), (.18, 1.1), (.5, .95), (.8, .6), (.88, .5)):
        rs.append([(5.02 + n * t, -4.0 + .55 * w * k * math.cos(q), z + sag(t) + w * k * math.sin(q)) for q in [2 * math.pi * (i + .5) / 6 for i in range(6)]])
    loft(rs, C[c], name="koi")
    e = 5.02 + n * .86
    zz = z + sag(.86)
    PO("F", [(e, zz + .12), (e, zz - .12), (e + n * .2, zz - .42), (e + n * .13, zz - .06), (e + n * .2, zz + .26)], 3.96, 4.04, c)
    T([(4.88, -4.0, z), (5.04, -4.0, z)], .05, "kuro", 4)
    RG("F", arc(5.02 + n * .16, z + .06, .05, .05, 0, 360, 8)[:-1], arc(5.02 + n * .16, z + .06, .13, .13, 0, 360, 8)[:-1], 4.0 + .3 * w, 4.0 + .66 * w, "shiro")
    for t in (.34, .5, .66):
        PO("F", [(5.02 + n * t, z + sag(t) + w * .5), (5.02 + n * t - .12, z + sag(t)), (5.02 + n * t, z + sag(t) - w * .5), (5.02 + n * t + .07, z + sag(t))], 4.0 + .2 * w, 4.0 + .58 * w, "shiro")

# ------------------------------------------------ 横の面：号棟の印のかわりの鳥の絵、ひびの直し跡
TORI = [(-1.0, .05), (-.55, .1), (-.75, .75), (-.1, .3), (.35, .35), (.62, .62), (.88, .5), (1.12, .36), (.85, .28), (.6, -.05), (.1, -.4), (-.45, -.32), (-.95, -.5)]
for f, s in (("L", 1), ("R", -1)):
    disc(f, -1.7, 11.9, 1.35, 7.9, 8.05, "shiro", 16)
    PO(f, [(-1.7 + s * a, 11.85 + b) for a, b in TORI], 8.0, 8.1, "aka")
    W(f, -1.7 + s * .66 - .05, -1.7 + s * .66 + .05, 8.05, 8.12, 12.26, 12.36, "kuro")
    for z in F:
        W(f, -3.6, 4.55, 7.9, 8.03, z - .14, z + .04, "obi")
    TU(f, [(3.4, 8.06, 14.1), (3.4, 8.06, .1)], .07, "hai", 5)
    for z in (1.5, 4.5, 7.5, 10.5, 13.4):
        W(f, 3.28, 3.52, 7.95, 8.13, z, z + .1, "kuro")
HIBI = {"L": ([(-3.2, 5.4), (-2.6, 4.9), (-2.7, 4.4), (-1.9, 3.8), (-1.95, 3.2)], [(2.7, 11.0), (2.45, 10.2), (2.75, 9.6), (2.5, 8.8)]),
        "R": ([(-.2, 8.2), (-.7, 7.6), (-.5, 7.0), (-1.3, 6.3), (-1.2, 5.75)], [(2.75, 5.4), (2.4, 4.7), (2.7, 4.0)])}
for f, ls in HIBI.items():
    for l in ls:
        for (a, b), (c, d) in zip(l, l[1:]):
            n = V((c - a, d - b)).normalized()
            p = V((-n.y, n.x)) * .075
            e = n * .05
            PO(f, [(a - e.x + p.x, b - e.y + p.y), (a - e.x - p.x, b - e.y - p.y), (c + e.x - p.x, d + e.y - p.y), (c + e.x + p.x, d + e.y + p.y)], 7.95, 8.025 + R.uniform(0, .015), "obi")
# 裏：窓と、外の廊下のかわりの帯
for u in (-5.5, 0, 5.5):
    for z in (1.5, 7.0 - 2.85, 9.7, 12.4):
        W("B", u - .75, u + .75, 4.45, 4.58, z - .55, z + .55, "shiro")
        W("B", u - .63, u + .63, 4.5, 4.6, z - .43, z + .43, "mado_kurai")
        W("B", u - .04, u + .04, 4.55, 4.63, z - .43, z + .43, "shiro")
TU("B", [(2.8, 4.58, 14.2), (2.8, 4.58, .1)], .08, "hai", 5)

muki()
shiraberu("machi_danchi")
save(HERE, "machi_danchi")
