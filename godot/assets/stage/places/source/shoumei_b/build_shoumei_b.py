"""手作りの照明：中華なべの反射板と、大きな提灯。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
from math import sin, cos, pi, radians as rad

start()
WOOD, DARK, INK, STEEL = mat("wood", "#C08A4E"), mat("dark", "#7D4F30"), mat("ink", "#2C3440"), mat("steel", "#C3CACD", .35, .2)
ROPE, STRAW, CORD = mat("rope", "#E3CF9E"), mat("straw", "#D9A441"), mat("cord", "#E9E4D6")
RED, BLUE, YEL, GREEN = mat("red", "#C8473C"), mat("blue", "#3F86B8"), mat("yellow", "#F0B93C"), mat("green", "#4F9A5B")
HI = mat("hi", "#FBE3AE", emit=.45)


def objs():
    return set(bpy.context.scene.objects)


def put(before, *steps):
    for o in objs() - before:
        for k in steps:
            move(o, **k)


def leg(a, r=.70, z0=1.12, over=.10):
    """脚1本の上と下の点（上は結び目を越えて反対がわへ少しつき出す）"""
    d = V((cos(rad(a)), sin(rad(a)), 0))
    foot, top = d * r, d * .045 + V((0, 0, z0))
    return foot, top + (top - foot).normalized() * over, d


# ---- 三脚：角材・古いほうき・野球のバット。縄で束ねる ----
f0, t0, d0 = leg(-90 + 14, .69)
L = (t0 - f0).length
b = objs()
box((0, 0, L / 2), (.055, .045, L), WOOD, .008)
box((0, 0, .03), (.066, .056, .06), RED, .006)
ax = (t0 - f0).normalized()
R = V((0, 0, 1)).rotation_difference(ax).to_euler()
R = tuple(math.degrees(q) for q in R)
put(b, dict(rot=R), dict(loc=f0 + V((0, 0, .022))))

f1, t1, d1 = leg(30, .66)                                                # ほうき：穂が足
b = objs()
L = (t1 - f1).length
lathe([(.021, .26), (.021, L)], DARK, 7)
loft([[(-.13, -.035, 0), (.13, -.035, 0), (.13, .035, 0), (-.13, .035, 0)], [(-.105, -.036, .14), (.105, -.036, .14), (.105, .036, .14), (-.105, .036, .14)], [(-.035, -.03, .30), (.035, -.03, .30), (.035, .03, .30), (-.035, .03, .30)]], STRAW)
for z, w in ((.155, .19), (.215, .135)):
    box((0, 0, z), (w + .012, .085, .02), RED, 0)
for x in (-.075, -.025, .025, .075):
    box((x, -.036, .06), (.008, .008, .10), DARK, 0)
put(b, dict(rot=(0, 0, -60)), dict(rot=tuple(math.degrees(q) for q in V((0, 0, 1)).rotation_difference((t1 - f1).normalized()).to_euler())), dict(loc=f1 + V((0, 0, .036))))

f2, t2, d2 = leg(150, .69)                                               # バット＋つぎ足しの棒
b = objs()
L = (t2 - f2).length
lathe([(.045, 0), (.052, .02), (.052, .20), (.045, .36), (.026, .58), (.024, .80), (.036, .815), (.036, .835)], YEL, 8)
lathe([(.018, .5), (.018, L)], DARK, 6, (.034, 0, 0))
for z in (.60, .74):
    lathe([(.062, z), (.062, z + .05)], ROPE, 7, (.012, 0, 0))
put(b, dict(rot=tuple(math.degrees(q) for q in V((0, 0, 1)).rotation_difference((t2 - f2).normalized()).to_euler())), dict(loc=f2 + V((0, 0, .03))))
for i, (z, r) in enumerate(((1.04, .125), (1.078, .115), (1.116, .118), (1.152, .108))):   # 縄の巻き
    lathe([(r - .015, -.02), (r, -.006), (r, .008), (r - .015, .02)], ROPE, 9, (0, 0, z), (4 if i % 2 else -4, 3, i * 9))
tube([(.09, -.08, 1.05), (.12, -.13, .98), (.11, -.12, .86)], [.013, .013, .010], ROPE, 5)
tube([(.08, -.09, 1.05), (.06, -.15, .97), (.08, -.15, .90)], [.013, .013, .010], ROPE, 5)
for a in (-76, 30, 150):                                                # 開き止めのひも
    p = [V((.60 * cos(rad(q)), .60 * sin(rad(q)), .19)) for q in (a, (a + (106 if a == -76 else 120 if a == 30 else 134)))]
    tube([p[0], (p[0] + p[1]) / 2 - V((0, 0, .05)), p[1]], .009, ROPE, 4)

# ---- 柱と、なべの裏の当て木 ----
box((0, .075, 1.60), (.06, .05, 1.36), WOOD, .008, rot=(-1.5, 0, 0))
CZ = 1.98
box((0, .085, CZ), (.34, .05, .075), DARK, .008, rot=(0, 7, 0))
# ---- 中華なべ（口が -Y、少し下を向く） ----
b = objs()
R0 = .46
pr = [(.10, .0), (.24, .035), (.36, .105), (.435, .19), (R0, .235)]
lathe(pr + [(R0 + .012, .245), (R0 - .008, .25)] + [(r - .012, z + .014) for r, z in pr[::-1]], STEEL, 14, cap=True)
for sd in (-1, 1):                                                     # 両手の耳
    tube([(sd * .445, -.09, .20), (sd * .53, -.085, .235), (sd * .56, 0, .245), (sd * .53, .085, .235), (sd * .445, .09, .20)], .018, INK, 6)
for x in (-.05, .05):
    lathe([(.022, 0), (.022, .018)], INK, 6, (x, 0, .012))                 # なべ底のねじ
put(b, dict(rot=(90, 0, 0)), dict(rot=(0, 6, 0)), dict(rot=(7, 0, 0)), dict(loc=(0, .055, CZ)))

# ---- 提灯：なべのふちを越える、曲げた物干しざおに下がる ----
LY = -.24
tube(curve([(0, .10, 2.10), (0, .10, 2.44), (0, .02, 2.555), (0, -.16, 2.575), (0, LY, 2.53), (0, LY, 2.44)], 3), .017, GREEN, 6)
for z in (2.16, 2.24):
    box((0, .09, z), (.09, .10, .035), ROPE, .008)
n = 7
RB = lambda t: .10 + .165 * sin(pi * t) ** .62
prof = []
for i in range(n + 1):                                                  # ひごの所がくびれる
    t = i / n
    prof.append((RB(t), -.23 + .46 * t))
    if i < n:
        prof.append(((RB(t) + RB(t + 1 / n)) / 2 + .020, -.23 + .46 * (t + .5 / n)))
lathe(prof, HI, 12, (0, LY, 1.97), name="hi_chouchin")
for i in range(1, n):                                                  # 竹ひご
    r, z = RB(i / n), -.23 + .46 * i / n
    lathe([(r + .006, z - .010), (r + .006, z + .010)], STRAW, 12, (0, LY, 1.97), cap=False)
for z, h in ((2.19, .055), (1.695, .055)):
    lathe([(.118, 0), (.118, h), (.09, h + .003)], INK, 10, (0, LY, z))
tube([(0, LY, 2.44), (0, LY, 2.24)], .010, INK, 5)
tube([(-.10, LY, 2.24), (-.06, LY, 2.34), (.06, LY, 2.34), (.10, LY, 2.24)], .010, INK, 5)
tube([(0, LY, 1.70), (0, LY, 1.61)], .012, RED, 5)
lathe([(.035, 0), (.03, .08), (.012, .10)], RED, 6, (0, LY, 1.53))          # 房


# ---- 洗濯ばさみと色の紙 ----
def basami(m):
    for sd in (-1, 1):
        box((0, sd * .013, .0), (.03, .016, .11), m, .003, rot=(sd * 6, 0, 0))
    lathe([(.014, -.02), (.014, .02)], INK, 6, (0, 0, .012), (0, 90, 0))


for ang, m, pm, w, h, open_ in ((128, RED, YEL, .30, .33, 18), (62, BLUE, RED, .28, .30, 30), (-38, YEL, GREEN, .32, .34, 12)):
    q = objs()
    # 紙：根もと (z=0) から外へ。角ばった折れとそり
    bm = bmesh.new()
    rows = [(0, 0, .36), (.35, .012, .9), (.7, -.018, 1), (1, .05, .96)]
    vs = []
    for sd in (0, .008):
        vs.append([[bm.verts.new((u * w * k, y + sd + (.02 if abs(u) > .4 else 0), t * h)) for u in (-.5, 0, .5)] for t, y, k in rows])
    for g, fl in ((vs[0], 0), (vs[1], 1)):
        for i in range(3):
            for j in range(2):
                bm.faces.new((g[i][j], g[i][j + 1], g[i + 1][j + 1], g[i + 1][j]))
    A, B_ = vs
    rim = [(0, 0), (0, 1), (0, 2), (1, 2), (2, 2), (3, 2), (3, 1), (3, 0), (2, 0), (1, 0)]
    for (i, j), (k, l) in zip(rim, rim[1:] + rim[:1]):
        bm.faces.new((A[i][j], A[k][l], B_[k][l], B_[i][j]))
    obj(bm, m)
    k0 = objs()
    basami(pm)
    put(k0, dict(loc=(0, .004, .0)))
    put(q, dict(rot=(open_, 0, 0)), dict(loc=(0, -.235, R0 - .005)), dict(rot=(0, 90 - ang, 0)), dict(rot=(7, 0, 0)), dict(loc=(0, .055, CZ)))

# ---- 電線：提灯 → 腕 → 柱 → 角材の脚 → 床の延長コード ----
lp = lambda t: t0.lerp(f0, t) + V((.045, .0, .02))
tube(curve([(.02, LY, 2.42), (.045, -.12, 2.60 - .012), (.05, .08, 2.52), (.055, .125, 2.2), (.06, .125, 1.7), (.10, .08, 1.3), (.13, -.02, 1.14), lp(.3), lp(.6), lp(.92), (.30, -.60, .022), (.42, -.50, .014)], 3), .012, CORD, 5)
sp = [(.44 + (.10 + .0016 * i) * cos(rad(-100 + i * 45)), -.42 + (.10 + .0016 * i) * sin(rad(-100 + i * 45)), .013 + .0008 * i) for i in range(13)]
tube(sp, .012, CORD, 4)
e = V(sp[-1])
box((.52, -.22, .025), (.20, .07, .05), CORD, .01, rot=(0, 0, 14))
tube([e, (.46, -.27, .03), (.47, -.235, .03)], .012, CORD, 5)
box((.55, -.213, .06), (.05, .045, .035), INK, .008, rot=(0, 0, 14))

# ---- 重し：つけもの石のかわりの、縄で縛った石 ----
b = objs()
KP = [(.11, 0), (.15, .04), (.15, .11), (.10, .16)]
lathe(KP, STEEL, 8)
for r in (0, 90):
    k = [(-.115, 0), (-.153, .04), (-.153, .11), (-.10, .165), (.10, .165), (.153, .11), (.153, .04), (.115, 0)]
    prism(k, .035, ROPE, rot=(0, 0, r + 22.5))
put(b, dict(rot=(0, 0, 20)), dict(loc=(-.02, .02, 0)))
tube([(-.02, .02, .17), (0, .02, .55), (0, .01, 1.05)], .012, ROPE, 5)

save(HERE, "shoumei_b")
