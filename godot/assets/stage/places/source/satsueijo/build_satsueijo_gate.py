"""大手の撮影所の正門。 python dougu/bl.py satsueijo/build_satsueijo_gate.py"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from iro import *                                                     # noqa: F403
CREAM, CREAM2, RED, RED2, GOLD, GOLD2, STONE, DARK, STEEL, LAMP = iro("CREAM CREAM2 RED RED2 GOLD GOLD2 STONE DARK STEEL LAMP")
KADO = ("hashira", "sode", "hashira_fuchi", "hari_fuchi", "ishizue", "dai", "zou")
_box = box


def box(c, size, m, bevel=0, rot=(0, 0, 0), taper=(1, 1), name="box"):
    """面取りは、大きく見える部品だけに残す（遠くから見る物なので）。"""
    return _box(c, size, m, bevel if name in KADO else 0, rot, taper, name)


SP, RISE = 3.0, 3.0                                                   # アーチの立ち上がりの高さ、ふくらみ
el = lambda a, o=0: ((4 + o) * math.cos(a), SP + (RISE + o) * math.sin(a))
top = lambda x: SP + RISE * math.sqrt(max(0, 1 - (x / 4) ** 2))
# ---- アーチの壁
N = 16
prism([(4.3, SP)] + [el(PI * i / N, .1) for i in range(N + 1)] + [(-4.3, SP), (-4.3, 7.0), (4.3, 7.0)], 1.3, CREAM, (0, .5, 0), name="arch")
K = 13                                                                # くさび石
for i in range(K):
    a, b = PI * i / K, PI * (i + 1) / K
    h = .62 if i != K // 2 else .95
    prism([el(a), el(b), el(b, h), el(a, h)], 1.7, GOLD if i == K // 2 else (CREAM2 if i % 2 else CREAM), (0, .5, 0), bevel=.05, name="kusabi")
for i in range(17):                                                   # 電球の列
    x, z = el(PI * (i + .5) / 17, .82)
    if abs(x) > .7 and z < 6.75:
        ball((x, -.2, z), .13, LAMP, 1, name="tama")
box((0, .5, 7.1), (8.6, 1.9, .3), RED, .05, name="hari")
box((0, .5, 7.32), (8.6, 2.1, .16), GOLD, .04, name="hari_fuchi")
# てっぺんの飾り：段々の台とフィルムの輪、両わきに星
for w, z, h in ((5.6, 7.55, .3), (3.8, 7.83, .28)):
    box((0, .5, z), (w, 1.0, h), CREAM, .05, name="dan")
disc((0, .3, 7.55), 1.42, .5, RED, 20)
reel((0, .0, 7.55), 1.28, .4, GOLD, GOLD2, DARK, n=20)
for s in (-1, 1):
    star((s * 2.05, -.05, 7.72), .5, GOLD, .16)

# ---- 両わきの柱と、赤い壁のくぼみ
for s in (-1, 1):
    X = s * 5.5
    box((X, .7, .35), (3.2, 2.6, .7), STONE, .06, name="ishizue")
    for i in range(6):
        box((X, .7, .7 + .5 + i), (2.9, 2.2, 1.0), CREAM if i % 2 else CREAM2, .05, name="hashira")
    box((X, .7, 6.82), (3.2, 2.5, .26), GOLD, .05, name="hashira_fuchi")
    box((X, .7, 7.1), (2.9, 2.2, .34), RED, .05)
    box((X, .7, 7.4), (2.1, 1.6, .34), CREAM, .06)
    prism([(-1.12, 1.4), (1.12, 1.4), (1.12, 5.4), (.8, 6.0), (.35, 6.3), (-.35, 6.3), (-.8, 6.0), (-1.12, 5.4)], .16, GOLD, (X, -.42, 0), name="kubomi_fuchi")
    prism([(-.98, 1.4), (.98, 1.4), (.98, 5.35), (.7, 5.88), (.3, 6.14), (-.3, 6.14), (-.7, 5.88), (-.98, 5.35)], .16, RED, (X, -.47, 0), name="kubomi")
    # 像の台
    box((X, -1.2, .25), (2.7, 1.6, .5), STONE, .05)
    box((X, -1.15, .9), (2.2, 1.3, .9), CREAM, .05, name="dai")
    box((X, -1.15, 1.42), (2.5, 1.5, .18), GOLD, .04, name="dai")
    prism([(-.75, -.24), (.75, -.24), (.75, .24), (-.75, .24)], .1, RED, (X, -1.82, .92))
    star((X, -1.88, .92), .2, GOLD, .06)
    # 旗
    bar((s * 6.1, .9, 7.4), (s * 6.1, .9, 8.92), .06, GOLD, 6, "hatazao")
    ball((s * 6.1, .9, 8.9), .1, GOLD, 1)
    n = 5                                                             # 三角の長い旗。竿の側に金の帯
    fl = [[(s * 6.1 + x, .9 + .16 * math.sin(x * 5) * min(1, x * 2) + q, 8.4 + k * .4 * (1 - x / 2.0) - .08 * x) for q, k in ((-.03, 1), (.03, 1), (.03, -1), (-.03, -1))] for x in (0, .3, .6, .95, 1.35, 1.8)]
    loft(fl[1:], RED2, name="hata")
    loft(fl[:2], GOLD, name="hata")


# ---- 袖の壁と投光器の台
for s in (-1, 1):
    X = s * 7.95
    box((X, .75, .3), (2.1, 1.9, .6), STONE, .05)
    for i in range(3):
        box((X, .75, .6 + .4 + i * .8), (1.9, 1.5, .8), CREAM2 if i % 2 else CREAM, .05, name="sode")
    box((X, .75, 3.12), (2.1, 2.0, .26), RED, .05)
    box((X, .45, 3.35), (1.5, 1.3, .22), DARK, .04, name="toukou_dai")
    # 投光器：台・叉・胴。空の内側へ向く
    rot = Matrix.Rotation(math.radians(s * -28), 3, "Y") @ Matrix.Rotation(math.radians(28), 3, "X")
    c = V((X, .45, 4.35))
    lathe([(.42, 0), (.36, .16)], STEEL, 8, (X, .45, 3.44))
    for q in (-1, 1):
        box((X + q * .72, .45, 4.0), (.1, .3, .9), STEEL, .02, name="mata")
        bar((X + q * .4, .45, 4.35), (X + q * .8, .45, 4.35), .1, GOLD2, 6)
    box((X, .45, 3.6), (1.54, .3, .12), STEEL, .02)
    for prof, m in (([(.32, -.55), (.5, -.35), (.56, .1), (.62, .55)], DARK), ([(.68, .45), (.68, .62)], GOLD), ([(.56, .6), (.5, .67)], LAMP)):
        o = lathe(prof, m, 10, name="toukouki")
        o.data.transform(Matrix.Translation(c) @ rot.to_4x4())

# ---- 閉じた金の格子（左右の2枚。蝶番で柱に）
gy = .45
for s in (-1, 1):
    pts = [(s * x, gy, top(x) - .16) for x in (3.85, 3.6, 3.1, 2.4, 1.6, .8, .06)]
    tube([(s * 3.85, gy, .15)] + pts + [(s * .06, gy, .15), (s * 3.85, gy, .15)][:1], .08, GOLD, 4, name="koushi_waku")
    for z in (.3, 1.5):
        bar((s * 3.85, gy, z), (s * .06, gy, z), .08, GOLD, 4)
    box((s * 1.95, gy, .9), (3.7, .06, 1.15), RED, .0, name="koshi_ita")
    for i in range(8):
        x = .5 + i * .45
        bar((s * x, gy, 1.5), (s * x, gy, top(x) - .15), .04, GOLD, 4, "koushi")
        if i % 2:
            box((s * x, gy, 2.05), (.2, .12, .2), GOLD2, 0, (0, 45, 0))
    for x in (1.0, 1.95, 2.9):
        box((s * x, gy - .05, .9), (.5, .06, .5), GOLD, 0, (0, 45, 0), name="hishi")
    for z in (.7, 2.4):
        box((s * 3.98, gy, z), (.34, .24, .3), GOLD2, .03, name="chou")
r, f, h = reel((0, gy - .1, 3.5), 1.3, .3, GOLD, GOLD2, RED, n=20)
bar((0, gy, .15), (0, gy, 5.8), .1, GOLD2)
box((0, gy - .27, 3.5), (.05, .06, 2.62), DARK, 0, name="awase")
disc((0, gy + .12, 3.5), .55, .16, GOLD, 10)
disc((0, .57, 7.7), .8, .14, GOLD, 12)


# ---- 金の像：映写機を肩にかついだ立像（右の像の頭にだけハト）
def zou(s):
    g = []
    A = g.append
    oc = lambda z, rx, ry, dx=0, dy=0: [(dx + rx * math.cos(PI * (i + .5) / 4), dy + ry * math.sin(PI * (i + .5) / 4), z) for i in range(8)]
    A(box((0, 0, .09), (1.5, 1.05, .18), GOLD2, .04, name="zou"))
    for q, dy in ((-1, .1), (1, -.12)):                               # 足は少し開き、片方を前へ
        A(loft([oc(.15, .2, .3, q * .34, dy - .06), oc(.32, .16, .2, q * .33, dy), oc(1.0, .2, .22, q * .28, dy), oc(1.85, .27, .27, q * .19, 0)], GOLD, name="zou"))
    A(loft([oc(1.65, .44, .3), oc(1.95, .4, .28), oc(2.2, .36, .25), oc(2.75, .62, .36), oc(3.02, .68, .32), oc(3.16, .3, .22)], GOLD, name="zou"))
    A(loft([oc(1.92, .45, .33), oc(2.12, .43, .31)], GOLD2, name="obi"))
    A(loft([oc(3.05, .17, .17), oc(3.28, .15, .15), oc(3.36, .24, .25, -.02, -.02), oc(3.62, .27, .3, -.02, -.02), oc(3.82, .2, .22, -.02), oc(3.88, .08, .1, -.02)], GOLD, name="atama"))
    A(box((-.02, -.28, 3.6), (.5, .14, .13), GOLD2, .03))             # 顔は、ひさしの一本線だけ
    A(tube([(-.58, 0, 2.92), (-1.0, -.02, 2.42), (-.42, -.2, 2.1)], [.2, .15, .12], GOLD, 6, "ude"))
    A(tube([(.58, 0, 2.9), (1.0, -.3, 2.6), (.92, -.4, 3.2)], [.2, .16, .13], GOLD, 6, "ude"))
    p = []                                                            # 映写機
    P = p.append
    P(box((0, 0, 0), (1.05, .5, .52), GOLD, .05, name="zou"))
    P(tube([(.5, 0, .02), (.78, 0, .02), (.8, 0, .02), (1.05, 0, .02)], [.14, .14, .2, .24], GOLD2, 8, "renzu"))
    for x, z, r_ in ((-.36, .62, .42), (.42, .56, .36)):
        a = lathe([(r_, -.09), (r_, .09)], GOLD, 10, rot=(90, 0, 0))
        cut(a, *[lathe([(r_ * .24, -1), (r_ * .24, 1)], GOLD2, 4, (r_ * .56 * math.sin(2 * PI * i / 4), 0, r_ * .56 * math.cos(2 * PI * i / 4)), (90, 0, 0)) for i in range(4)])
        P(move(a, (x, 0, z)))
        P(move(lathe([(r_ * .2, -.14), (r_ * .2, .14)], GOLD2, 6, rot=(90, 0, 0)), (x, 0, z)))
    for o in p:
        move(o, (.78, -.05, 3.42), (0, -8, -42))
        A(o)
    if s > 0:                                                         # ハト
        A(loft([oc(0, .05, .1, 0, .02), oc(.1, .13, .24), oc(.24, .11, .17, 0, -.05), oc(.36, .07, .08, 0, -.14), oc(.47, .07, .08, 0, -.16), oc(.52, .03, .03, 0, -.16)], STEEL, loc=(-.02, 0, 3.86), name="hato"))
        A(box((-.02, .3, 3.99), (.14, .3, .05), DARK, 0, (-12, 0, 0)))
        A(box((-.02, -.28, 4.27), (.05, .12, .05), LAMP, 0))
    for o in g:
        move(o, (s * 5.38, -1.12, 1.5), scale=(s, 1, 1))


zou(-1)
zou(1)
kazu()
save(HERE, "satsueijo_gate")
