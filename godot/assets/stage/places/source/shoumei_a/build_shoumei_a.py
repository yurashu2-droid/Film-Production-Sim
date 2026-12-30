"""撮影用の古い大きな照明。熱い灯体で、だれかがするめをあぶっている。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
from math import sin, cos, pi, radians as rad

start()
TEAL, INK, IRON, STEEL = mat("teal", "#4E777C"), mat("ink", "#2C3440"), mat("iron", "#5B6572", .5), mat("steel", "#AEB6BB", .45)
RED, YEL, SAND, CORD = mat("red", "#B8432F"), mat("yellow", "#E0A93A"), mat("sand", "#B08A58"), mat("cord", "#D0673A")
CREAM, IKA = mat("cream", "#E9DDBE"), mat("ika", "#D99A5B")
HI = mat("hi", "#FFE9B0", emit=1.0)


def objs():
    return set(bpy.context.scene.objects)


def put(before, *steps):
    for o in objs() - before:
        for k in steps:
            move(o, **k)


# ---- 三脚：受け筒から3本の脚、まん中の筒へつなぐ支え棒 ----
FEET = [(-90 + 8, .70), (30, .70), (150, .70)]
lathe([(.045, .30), (.045, 1.12)], IRON, 8)
lathe([(.075, .98), (.085, 1.0), (.085, 1.08), (.06, 1.12)], TEAL, 8)
lathe([(.062, .40), (.062, .46)], INK, 8)
lathe([(.03, 1.1), (.03, 1.66)], STEEL, 8)
lathe([(.05, 1.10), (.05, 1.17)], INK, 8)
tube([(.04, 0, 1.135), (.15, 0, 1.135)], .012, STEEL, 6)                  # しめるつまみ
box((.16, 0, 1.135), (.03, .03, .10), RED, .008)
FT = []
for a, r in FEET:
    c, s = cos(rad(a)), sin(rad(a))
    FT.append((c, s, r))
    top, foot = V((c * .07, s * .07, 1.04)), V((c * (r - .02), s * (r - .02), .035))
    box(((top + foot) / 2), (.05, .032, (foot - top).length), IRON, .008, rot=tuple(math.degrees(q) for q in (top - foot).normalized().to_track_quat('Z', 'Y').to_euler()))
    tube([(c * .05, s * .05, .43), top.lerp(foot, .60)], .013, STEEL, 6)
    lathe([(.05, 0), (.045, .035), (.03, .05)], RED, 7, (c * (r - .045), s * (r - .045), 0))

# ---- 砂袋：手前の脚と、右の脚に、またがって掛かる ----
for (c, s, r), t, k in ((FT[0], .72, 1), (FT[1], .74, .9)):
    b = objs()
    for sd in (-1, 1):
        box((0, sd * .085, -.10), (.24, .10, .24), SAND, .04, taper=(.85, .45), rot=(sd * 12, 0, 0))
    box((0, 0, .02), (.10, .16, .05), RED, .012)
    p = V((c * .07, s * .07, 1.04)).lerp(V((c * (r - .02), s * (r - .02), .035)), t)
    put(b, dict(scale=(k, k, k)), dict(rot=(0, 0, math.degrees(math.atan2(s, c)))), dict(loc=p + V((0, 0, .03))))

# ---- U字のうで ----
b = objs()
YK = .345
prism([(-YK - .02, -.36), (YK + .02, -.36), (YK + .02, .05), (YK - .02, .05), (YK - .02, -.32), (-YK + .02, -.32), (-YK + .02, .05), (-YK - .02, .05)], .07, IRON)
lathe([(.055, -.44), (.055, -.35)], INK, 8)
for sd in (-1, 1):
    tube([(sd * .26, 0, 0), (sd * (YK + .035), 0, 0)], .028, STEEL, 8)
    lathe([(.065, 0), (.065, .03), (.05, .04)], RED if sd > 0 else INK, 6, (sd * (YK + .02), 0, 0), (0, 90 * sd, 0))
yoke = dict(loc=(0, .03, 2.02))
put(b, yoke)

# ---- 灯体（正面 -Y） ----
b = objs()
SQ = lambda w, h, y, c=.07: [(-w + c, y, -h), (w - c, y, -h), (w, y, -h + c), (w, y, h - c), (w - c, y, h), (-w + c, y, h), (-w, y, h - c), (-w, y, -h + c)]
loft([SQ(.25, .22, -.24), SQ(.27, .24, -.20), SQ(.27, .24, .12), SQ(.20, .175, .25), SQ(.17, .15, .27)], TEAL)
loft([SQ(.292, .262, -.27), SQ(.292, .262, -.20)], INK)                    # 前の枠
loft([SQ(.262, .232, -.285, .06), SQ(.262, .232, -.265, .06)], STEEL)
lathe([(.205, 0), (.205, .03), (.175, .045)], INK, 12, (0, -.275, 0), (90, 0, 0))
lathe([(.168, 0), (.168, .035), (.115, .058), (.05, .066)], HI, 12, (0, -.28, 0), (90, 0, 0), name="hi_lens")
for r in (.115,):
    lathe([(r + .012, 0), (r + .006, .012), (r - .012, .012)], CREAM, 12, (0, -.331, 0), (90, 0, 0), cap=False)
for y in (-.13, -.05, .03, .11):                                       # 放熱のひれ
    box((0, y, .255), (.42, .028, .085), INK, .008, taper=(.86, 1))
    for sd in (-1, 1):
        box((sd * .272, y, .05), (.035, .028, .26), INK, .006) if abs(y - .03) > .05 and abs(y + .05) > .05 else None
box((0, -.01, .30), (.34, .34, .018), STEEL, 0)                          # ひれの上の網の受け
tube(curve([(0, .20, .20), (0, .30, .26), (0, .36, .16), (0, .30, .04), (0, .25, .02)], 3), .018, RED, 6)   # 持ち手
box((.10, .275, -.06), (.07, .03, .10), INK, .006)                        # 後ろのスイッチ
box((.10, .295, -.045), (.03, .02, .035), RED, .004)
box((-.272, -.05, -.12), (.012, .15, .12), CREAM, .003, rot=(8, 0, 0))      # 横の当て板
for dy, dz in ((-.055, -.04), (.055, .04)):
    ball((-.281, -.05 + dy, -.12 + dz), .011, STEEL, 1)


def tobira(w, h, name):
    """遮光板1枚。下のふちが蝶番"""
    prism([(-w / 2, 0), (w / 2, 0), (w / 2 + .05, h), (-w / 2 - .05, h)], .014, INK)
    prism([(-w / 2 + .03, .03), (w / 2 - .03, .03), (w / 2 + .012, h - .035), (-w / 2 - .012, h - .035)], .018, IRON)
    for x in (-w * .3, w * .3):
        tube([(x - .04, 0, 0), (x + .04, 0, 0)], .016, STEEL, 6)


for w, h, lean, roll, at in ((.46, .17, 62, 0, (0, -.275, .25)), (.46, .22, 50, 180, (0, -.275, -.25)), (.40, .24, 48, 90, (.28, -.275, 0)), (.40, .24, 62, -90, (-.28, -.275, 0))):
    q = objs()
    tobira(w, h, "t")
    put(q, dict(rot=(lean, 0, 0)), dict(rot=(0, roll, 0)), dict(loc=at))

TILT = dict(rot=(9, 0, 0))                                             # 少し下を向く
put(b, TILT, dict(loc=(0, .03, 2.02)))

# ---- するめ：灯りの右前の遮光板に、洗濯ばさみで ----
b = objs()
prism([(-.03, 0), (.03, 0), (.075, -.06), (.085, -.22), (.05, -.26), (-.05, -.26), (-.085, -.22), (-.075, -.06)], .014, IKA)
prism([(0, .055), (.10, -.045), (.05, -.05), (0, -.03), (-.05, -.05), (-.10, -.045)], .016, IKA)
for i, x in enumerate((-.05, -.025, 0, .025, .05)):
    L = .13 + (.03 if i in (1, 3) else 0)
    tube([(x, 0, -.25), (x * 1.3, -.012, -.25 - L * .6), (x * 1.5 + .01, .012, -.25 - L)], [.011, .009, .005], IKA, 4)
for z in (-.10, -.17):
    box((0, -.008, z), (.10, .008, .012), RED, 0)
for x in (-.028, .028):
    box((x, -.004, -.225), (.02, .014, .02), INK, 0)
box((0, 0, .055), (.028, .05, .09), YEL, .005)
put(b, dict(rot=(0, 6, 18)), dict(loc=(.465, -.415, 1.93)))

# ---- 電線：灯体の後ろ → 柱 → 左の脚 → 床のうず ----
c, s, r = FT[2]
leg = lambda t: V((c * .07, s * .07, 1.04)).lerp(V((c * (r - .02), s * (r - .02), .035)), t) + V((.0, .035, .02))
tube(curve([(-.06, .30, 1.93), (-.07, .42, 1.75), (-.05, .22, 1.45), (-.04, .07, 1.25), leg(.12), leg(.4), leg(.7), leg(.93), (-.55, .46, .016)], 3), .015, CORD, 6)
for t in (.3, .62):
    box(leg(t) + V((0, -.02, -.012)), (.05, .09, .045), CREAM, .006, rot=(0, 34, 150))
sp = [(-.42 + (.13 + .018 * i / 5) * cos(rad(90 + i * 40)), .56 + (.13 + .010 * i / 5) * sin(rad(90 + i * 40)) * .95 - .0, .016 + .0011 * i) for i in range(28)]
tube([(-.55, .46, .016), (-.50, .60, .016)] + sp, .015, CORD, 5)
e = V(sp[-1])
box((e.x + .02, e.y - .02, .035), (.10, .055, .055), INK, .01, rot=(0, 0, 60))

save(HERE, "shoumei_a")
