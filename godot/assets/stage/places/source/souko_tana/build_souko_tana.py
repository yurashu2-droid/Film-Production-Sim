"""パレット棚の1区画と、売れ残りの招き猫。 python dougu/bl.py souko_tana/build_souko_tana.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from neko import *                                                    # noqa: E402,F403

start()
C = colors()
DARK, ORANGE, YEL, RED, CREAM = C["dark"], C["orange"], C["yellow"], C["red"], C["white"]
BLUE, IRON = mat("blue", "#3F6F96", .55), mat("iron", "#87909A", .5)
CARD, CARD2 = mat("card", "#C1915A"), mat("card2", "#93683E")
WOOD, WOOD2 = mat("wood", "#D3A666"), mat("wood2", "#A97842")
P = .09                                                               # 柱の太さ
X, YF, YB, H = 1.8 - P / 2, -.50, .50, 4.7
LV = [1.25, 2.38, 3.51]                                               # 梁の上の面

# ---- 棚
for s in (-1, 1):
    for y in (YF, YB):
        box((s * X, y, H / 2), (P - .006, P, H), BLUE, .012 if y < 0 else 0, name="hashira")
        box((s * (X - .015), y + (.02 if y < 0 else -.02), .01), (.12, .14 - .02, .02), IRON, 0, name="ashi")
    if True:                                                          # 柱の差しこみ穴（前だけ）
        for z in (.86, 1.62, 2.75, 3.85, 4.45):
            box((s * X, YF - P / 2, z), (.026, .012, .075), DARK, 0, name="ana")
    zz = [.22, 1.16, 2.10, 3.04, 3.98]                                # 横の筋交い
    for i, z in enumerate(zz):
        box((s * X, 0, z), (.035, 1.0, .045), BLUE, 0, name="suji")
        if i < 4:
            a, b = (YF, YB) if i % 2 else (YB, YF)
            if (s, i) != (1, 1):
                L = math.hypot(1.0, .94)
                box((s * X, 0, z + .47), (.03, L - .05, .04), BLUE, 0, (math.degrees(math.atan2(.94, b - a)), 0, 0), name="suji")
            else:                                                     # 直した所：角材をしばってある
                box((s * X, 0, z + .47), (.05, 1.3, .07), WOOD, 0, (math.degrees(math.atan2(.94, b - a)), 0, 0), name="naoshi")
    # 足の保護（前の柱を囲むコの字。黄と黒）
    x = s * X
    box((x, YF + .015, .29), (P - .002, .125, .56), YEL, .02, name="hogo")
    for z in (.12, .29, .46):
        box((x, YF + .012, z), (P + .002, .133, .075), DARK, 0, name="hogo")
for i, z in enumerate(LV):
    for y in (YF, YB):
        box((0, y, z - .06), (2 * X - P + .01, .06, .12), ORANGE, .012 if y < 0 else 0, (0, .35 if i == 1 else 0, 0), name="hari")
    for s in (-1, 1):
        box((s * (X - P / 2 - .012), YF - .036, z - .06), (.05, .03, .2), ORANGE, 0, name="tome")
        box((s * (X - P / 2 - .012), YF - .052, z - .02), (.026, .014, .026), IRON, 0, name="tome")
    for a in (-1.1, -.37, .37, 1.1):
        box((a, 0, z - .016), (.07, .95, .032), IRON, 0, name="neda")

# ---- パレット
for i, z in enumerate([0] + LV):
    for s in (-1, 1):
        r = (1.5, -1.2, .8, -1.6, 1, -1, 0, 1.2)[i * 2 + (s > 0)]
        pallet(s * .815, 0, z, WOOD, WOOD2, 1.54, .98, rot=r, slab=i == 0)
B = [.13] + [z + .13 for z in LV]


def closed(x, y, z, w, d, h, rot=0, m=CARD, tape=True, skew=0):
    o = box((0, 0, h / 2), (w, d, h), m, 0, name="hako")
    if skew:
        for v in o.data.vertices:
            if v.co.z > h / 2:
                v.co.x += skew
                v.co.z -= .06 if v.co.x > 0 else 0
    z -= .003
    move(o, (x, y, z), (0, 0, rot))
    if tape:
        move(box((skew * .5, -d / 2, h * .74 - (.03 if skew else 0)), (.07, .012, h * .5), CREAM, 0, name="tepu"), (x, y, z), (0, 0, rot))
    return o


# ---- 床の段：木わくの中に3匹、つぶれかけの箱の上に4匹
z = B[0]
cx = -.84
for a, w in ((-.66, .07), (.66, .07)):
    for y in (-.40, .40):
        box((cx + a, y, z + .27), (.07, .05, .54), WOOD2, 0, name="kago")
for k, zz in enumerate((.08, .25, .43)):
    box((cx, -.44, z + zz), (1.42, .025, .115), WOOD, 0, (0, (.6, -.8, 1.4)[k], 0), name="kago")
    for a in (-.70, .70):
        box((cx + a, 0, z + zz), (.025, .86, .115), WOOD, 0, name="kago")
up = (0, .022)
cat(cx - .40, .02, z, .88, "white", 7, 1, .02, up, bell=True)
cat(cx + .06, .20, z + .12, .80, "black", -2, -1, .20, up)
closed(cx + .06, .20, z, .40, .36, .12, 0, tape=False)
cat(cx + .43, -.04, z, .80, "mike", -6, 1, .16, up, bell=True)
for x, y, r in ((-1.32, -.30, .10), (-.62, -.32, .09), (-1.05, -.33, .11), (-.30, -.30, .08)):       # はみ出た緩衝材
    ball((x, y, z + .47), r, CREAM, 1 if r > .1 else 0, (1.2, .8, .8), (20, 30, x * 90), "kansho")
closed(.46, -.05, z, .70, .80, .42, 2)
closed(1.20, -.02, z, .68, .84, .44, -3, CARD2, skew=.05)
for x, y, h, k, s, p, r in ((.27, -.22, .50, "gold", 1, .1, 3), (.68, -.14, .56, "white", -1, .22, -3), (1.10, -.20, .44, "mike", 1, 0, -4)):
    cat(x, y, z + (.42 if x < .9 else .415), h, k, r, s, p, up, tilt=3 if x > .9 else 0)
closed(1.44, -.2, z + .39, .30, .34, .22, 14, tape=False)

# ---- 2段目（目の高さ）：びっしり。まん中の1匹だけ後ろ向き
z = B[1]
for x, h, k, s, p, r in ((-1.30, .80, "mike", 1, .16, 5), (-.52, .85, "white", -1, .04, 2), (.26, .78, "gold", 1, .22, -2), (1.18, .84, "black", 1, .10, -5)):
    cat(x, .19, z, h, k, r, s, p, (0, 0), bell=k != "gold")
for x, h, k, s, p, r in ((-1.45, .47, "black", -1, .2, 3), (-.93, .52, "gold", 1, 0, 3), (-.40, .47, "mike", 1, .14, 2), (.10, .50, "mike", 1, .1, 176),
                         (.60, .53, "mike", -1, .24, -2), (1.06, .46, "gold", -1, .05, -3), (1.46, .50, "white", -1, .17, -4)):
    cat(x, -.29, z, h, k, r, s, p, (0, .008), bell=h > .51 and k != "gold")

tube(curve([(.10, -.45, z + .05), (.13, -.485, z + .06), (.17, -.485, z + .15), (.14, -.47, z + .22)], 1), [.03, .035, .035, .03], DARK, 5, "shippo")

# ---- 3段目：口の開いた段ボールからのぞく組と、大きな金
z = B[2]
dn = (0, -.022)
carton((-1.22, -.05, z), (.66, .78, .27), CARD, CARD2, "lrf", 2, (0, 0, .03), {"l": 60, "r": 20, "f": 78})
cat(-1.36, -.02, z + .02, .72, "white", 5, -1, .02, dn)
cat(-1.03, .06, z + .02, .64, "black", 2, 1, .18, dn)
carton((-.43, -.06, z), (.66, .76, .24), CARD2, CARD, "lf", -4, (.03, 0, .06), {"l": 35, "f": 70})
cat(-.45, .0, z + .02, .76, "mike", 3, 1, .1, dn, bell=True)
cat(.50, .10, z, .87, "gold", -2, 1, .16, dn, S8, coin=True)
cat(.02, -.27, z, .40, "white", 0, 1, .1, dn)
cat(1.10, .10, z, .70, "white", -4, -1, .22, dn, bell=True)
cat(1.42, -.28, z, .47, "mike", -6, -1, .0, dn)
cat(1.0, -.32, z, .42, "black", -4, 1, .2, dn)
for x, r in ((-1.18, .11), (-.68, .10), (-.22, .11)):
    ball((x, -.34, z + .24), r, CREAM, 0, (1.3, .8, .8), (10, 40, 50 + x * 80), "kansho")

# ---- いちばん上：積んだ箱と、大きな白
z = B[3]
closed(-1.30, .02, z, .62, .76, .46, 3)
closed(-.62, .0, z, .64, .80, .40, -4, CARD2)
cat(-1.40, -.08, z + .46, .52, "gold", 6, 1, .2, dn)
cat(-.62, -.08, z + .40, .60, "black", 3, 1, .06, dn, bell=True)
cat(.22, .02, z, 1.02, "white", 0, -1, .20, dn, S8, coin=True, bell=True)
cat(.95, .06, z, .78, "mike", -4, 1, .12, dn, bell=True)
closed(1.45, .10, z, .44, .60, .34, -5)
cat(1.46, -.02, z + .34, .50, "white", -8, -1, .1, dn)
save(HERE, "souko_tana")
