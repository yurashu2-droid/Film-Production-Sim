"""大手の撮影棟（星2つ）。 python dougu/bl.py satsueijo/build_satsueijo_hall.py"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from iro import *                                                     # noqa: F403
CREAM, CREAM2, RED, RED2, GOLD, GOLD2, NAVY, BLUE, ROOF, ROOF2, STONE, DARK, STEEL, LAMP = iro(
    "CREAM CREAM2 RED RED2 GOLD GOLD2 NAVY BLUE ROOF ROOF2 STONE DARK STEEL LAMP")
KADO = ("kabe", "obi")
_box = box


def box(c, size, m, bevel=0, rot=(0, 0, 0), taper=(1, 1), name="box"):
    """面取りは、大きく見える部品だけに残す（遠くから見る物なので）。"""
    return _box(c, size, m, bevel if name in KADO else 0, rot, taper, name)


W, F, B, EAVE, TOP = 7.4, -9.5, 10.6, 7.0, 10.5                       # 壁の半幅・正面・背中・軒・屋根の頂き
R = (W * W + (TOP - EAVE) ** 2) / (2 * (TOP - EAVE))


def arc(off=0, n=14, hw=W):
    r, cz = R + off, TOP - R
    a = math.asin(min(1, hw / R))
    return [(r * math.sin(-a + 2 * a * i / n), cz + r * math.cos(-a + 2 * a * i / n)) for i in range(n + 1)]


def mado(c, r, m, n, a=0):
    """丸窓：金のふちと、一段へこんだガラス（1つの形）。"""
    o = lathe([(r, 0), (r, .24), (r * .76, .16)], GOLD, n, rot=(90, 0, 0), name="mado")
    paint(o, m, lambda c, n_: n_.y < -.9 and abs(c.x) < .01 and abs(c.z) < .01)
    return move(o, c, (0, 0, a))


# ---- 壁：高さ1 mの段を積む（面取りが横の継ぎ目になる）
box((0, (F + B) / 2, .3), (2 * W + .5, B - F + .5, .6), STONE, .06, name="kiso")
for i in range(6):
    z0 = .6 + i * .94
    box((0, (F + B) / 2, z0 + .47), (2 * W, B - F, .94), CREAM if i % 2 else CREAM2, .05, name="kabe")
box((0, (F + B) / 2, 6.62), (2 * W + .16, B - F + .16, .78), RED, .05, name="obi")
for z in (6.2, 7.0):
    box((0, (F + B) / 2, z), (2 * W + .36, B - F + .36, .13), GOLD, .03, name="obi_fuchi")

# ---- かまぼこ屋根：骨5本のあいだに板
ys = [F + .3 + i * (B - F - .6) / 6 for i in range(7)]
ring = lambda y: [(x, y, z) for x, z in arc()] + [(W, y, EAVE - .1), (-W, y, EAVE - .1)]
roof = loft([ring(y) for y in ys], ROOF, name="yane")
paint(roof, ROOF2, lambda c, n: (int((c.y - F) / 3.3) * 5 + int(c.x + 20)) % 3 == 0)
for y in ys[1:-1]:
    o, i_ = arc(.17, 7), arc(-.12, 7)
    loft([[(x, y - .13, z) for x, z in o + i_[::-1]], [(x, y + .13, z) for x, z in o + i_[::-1]]], ROOF2, name="yane_hone")
# 正面と背中の、屋根より高い壁（あいだに星の看板）
for y, t in ((F + .05, .5), (B - .1, .4)):
    prism(arc(.42, 12, 7.5) + [(7.95, 7.02), (-7.95, 7.02)], t, CREAM, (0, y, 0), name="tsuma")
    o, i_ = arc(.62, 12, 7.55), arc(.36, 12, 7.55)
    prism(o + i_[::-1], t + .26, RED, (0, y, 0), name="tsuma_fuchi")
y0 = F - .2
for x in (-3.55, 3.55):                                               # 正面の丸窓
    mado((x, y0 + .1, 8.25), .72, LAMP, 10)
    for q in (0, 90):
        box((x, y0 - .08, 8.25), (.08, .05, 1.04), GOLD2, 0, (0, q, 0))
poly = [(-2.35, -.75), (-1.95, -1.15), (1.95, -1.15), (2.35, -.75), (2.35, .75), (1.95, 1.15), (-1.95, 1.15), (-2.35, .75)]
prism([(x * 1.07, z * 1.12) for x, z in poly], .3, GOLD, (0, y0 - .06, 8.75), name="kanban_fuchi")
prism(poly, .3, RED, (0, y0 - .14, 8.75), name="kanban")
for x in (-1.08, 1.08):
    star((x, y0 - .33, 8.72), .92, GOLD, .22)

# ---- 角の柱、横の控え柱
for x in (-7.5, 7.5):
    for y in (F + .1, B - .1):
        box((x, y, 3.55), (1.0, 1.0, 7.1), CREAM, .07, name="kado")
        box((x, y, 7.42), (1.2, 1.2, .68), GOLD, 0, taper=(.94, .94), name="kado_boushi")
for sx in (-1, 1):
    for y in ys[1:-1]:
        box((sx * 7.55, y, 3.05), (.5, .6, 6.1), CREAM2, .05, name="hikae")
        box((sx * 7.6, y, .45), (.62, .8, .9), STONE, .05)
    for i in range(6):
        y = (ys[i] + ys[i + 1]) / 2
        mado((sx * 7.38, y, 4.75), .76, LAMP if (i, sx) in ((1, 1), (2, 1), (4, -1)) else NAVY, 8, sx * 90)

# ---- 大きな引き戸2枚：上のレールから車でぶら下がり、左右へ逃げる
box((0, F - .1, 2.95), (7.2, .4, 5.9), DARK, .0, name="toguchi")
box((0, F - .22, 6.0), (13.9, .62, .16), STEEL, .03, name="rail_hisashi")
box((0, F - .34, 5.8), (13.9, .12, .16), DARK, .02, name="rail")
box((0, F - .34, .05), (13.9, .3, .1), STEEL, .02, name="shita_rail")
for s in (-1, 1):
    x = s * 1.72
    box((x, F - .42, 2.89), (3.4, .16, 5.56), NAVY, .03, name="to")
    for q in (-1, 1):
        box((x + q * 1.58, F - .52, 2.89), (.22, .12, 5.56), BLUE, .02, name="to_waku")
        box((x + q * 1.1, F - .46, 5.76), (.16, .12, .34), STEEL, .02, name="tsuri")
    for z in (.25, 2.95, 5.55) if s < 0 else (2.95, 5.55):
        box((x, F - .52, z), (3.0, .12, .24), BLUE, .02, name="to_waku")
    bar((x - 1.45, F - .5, 3.1 if s < 0 else 5.45), (x + 1.45, F - .5, 5.45 if s < 0 else 3.1), .1, BLUE)
bar((-3.15, F - .5, .35), (-.3, F - .5, 2.9), .1, BLUE)
box((-.28, F - .62, 3.6), (.12, .16, 1.1), GOLD, .03, name="totte")
box((.28, F - .62, 3.6), (.12, .16, 1.1), GOLD, .03, name="totte")
# 笑える所：巨大な戸の中の、人ひとり用の戸だけに、金の日よけと赤いじゅうたん
hx, hy = 1.9, F - .55
HD = -.42
box((hx, hy, 1.72 + HD), (1.2, .2, 2.2), GOLD, .04, name="kodo_waku")
box((hx, hy - .06, 1.68 + HD), (.94, .2, 2.02), RED2, .02, name="kodo")
disc((hx, hy - .17, 2.12 + HD), .25, .06, LAMP, 10)
ball((hx + .33, hy - .2, 1.55 + HD), .07, GOLD, 1)
prism([(-.95, 0), (.95, 0), (.78, .42), (-.78, .42)], .8, RED2, (hx, hy - .35, 2.85 + HD), name="hiyoke")
box((hx, hy - .4, 2.84 + HD), (1.96, .84, .1), GOLD, .03, name="hiyoke_fuchi")
for i, (d, h) in enumerate(((.95, .19),)):
    box((hx, F - .24 - d / 2, h / 2), (1.9, d, h), STONE, .03, name="dan")
    box((hx, F - .27 - d / 2, h / 2 + .02), (1.1, d + .02, h), RED2, .02, name="juutan")
box((hx, -10.98 + .26, .025), (1.1, .52, .05), RED2, .01, name="juutan")
for sx in (-.78, .78):
    for y in (-10.35, -10.85):
        lathe([(.16, 0), (.05, .1), (.05, 1.0), (.09, 1.06)], GOLD, 5, (hx + sx * 1.3, y, 0), name="pole")
    tube([(hx + sx * 1.3, -10.35, .9), (hx + sx * 1.3, -10.6, .72), (hx + sx * 1.3, -10.85, .9)], .045, RED2, 4, name="rope")
for x in (-5.4, 5.4):                                                 # 戸を照らす灯り
    tube([(x, F, 4.9), (x, F - .55, 5.15), (x, F - .8, 4.95)], .06, DARK, 4)
    lathe([(.42, 0), (.16, .32), (.1, .4)], RED, 8, (x, F - .8, 4.6), name="kasa")
    lathe([(.3, -.05), (.3, .03)], LAMP, 6, (x, F - .8, 4.6), name="tama")

# ---- 屋根の換気の塔（まん中だけ高い）
for y, k in ((-4.9, .82), (.6, 1), (6.0, .82)):
    z = TOP - .3
    box((0, y, z + .5 * k), (2.0 * k, 2.2 * k, 1.0 * k), CREAM, .05, name="kanki")
    box((0, y, z + 1.25 * k), (1.7 * k, 1.9 * k, .6 * k), DARK, 0, name="kanki_ana")
    for j in range(1):
        box((0, y, z + (1.27 + .22 * j) * k), (1.86 * k, 2.06 * k, .07), CREAM2, 0, name="hane")
    box((0, y, z + 1.72 * k), (2.5 * k, 2.7 * k, .44 * k), RED, .04, taper=(.45, .45), name="kanki_yane")
    ball((0, y, z + 1.98 * k), .15, GOLD, 1)
# ---- 右の横：太い送風の管。背中：裏の搬出口
box((7.62, 6.95, 1.0), (.74, 1.8, 2.0), STEEL, .06, name="soufuuki")
disc((7.98, 6.95, 1.1), .62, .06, DARK, 10, (0, 0, 90))
box((7.68, 6.95, 2.95), (.5, .8, 1.9), STEEL, name="duct")
box((7.62, 6.95, 3.95), (.66, .96, .16), DARK, name="duct")
box((1.5, B + .05, 2.2), (4.2, .2, 3.6), NAVY, .04, name="ura_to")
for i in range(3):
    box((1.5, B + .15, 1.4 + i * 1.0), (4.2, .1, .14), BLUE, .02)
star((0, B + .16, 8.7), 1.05, GOLD, .22, (0, 0, 180))
kazu()
save(HERE, "satsueijo_hall")
