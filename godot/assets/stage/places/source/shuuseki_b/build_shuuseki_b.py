import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path[:0] = [os.path.join(HERE, "..", "dougu"), os.path.join(HERE, "..", "shuuseki_a")]
from fukuro import *                                                  # noqa: E402,F403

start()
WHITE, SHADE, WARM = mat("fukuro", "#DDE4E2", .5), mat("kage", "#A9B8BE", .5), mat("nakami", "#C9BEA0", .5)
SLATE, BLUE, NAVY = mat("koi", "#5A6B78", .55), mat("ami", "#2F6FC0"), mat("kon", "#2B3140")
IRON, GREEN = mat("tetsu", "#8B959B", .5), mat("midori", "#2F7D4F")
PINK, ROSE, CREAM = mat("usagi", "#D99A9A", .9), mat("momo", "#B5656C", .9), mat("kami", "#EFE8D4")
YEL, RED = mat("ki", "#F0C23A"), mat("aka", "#C4402F")
UX, UY, YAW = .80, .16, -7

U = []
def u(o): U.append(o); return o
def ring(rx, ry, y, z, n=12): return [(rx * math.cos(2 * math.pi * (i + .5) / n), y + ry * math.sin(2 * math.pi * (i + .5) / n), z) for i in range(n)]

# ---- うさぎの着ぐるみ（原点は、すわる箱のまん中の床。-Y を向く）
seat = u(box((0, .10, .17), (.50, .40, .34), GREEN, .012))               # 伏せた運搬箱
for s in (-1, 1):
    for z in (.10, .23):
        u(box((s * .252, .10, z), (.012, .28, .05), NAVY, 0)); u(box((s * .12, .302, z), (.17, .012, .05), NAVY, 0))
body = u(loft([ring(.23, .18, .10, .33), ring(.285, .235, .08, .42), ring(.285, .235, .08, .55), ring(.245, .20, .09, .69), ring(.19, .155, .10, .80), ring(.15, .13, .10, .87)], PINK))
paint(body, CREAM, lambda c, n: n.y < -.5 and abs(c.x) < .17 and c.z < .8)
legs = []
for s in (-1, 1):
    legs.append(u(tube(curve([(s * .115, .06, .43), (s * .110, -.16, .455), (s * .100, -.33, .44), (s * .105, -.385, .30), (s * .11, -.375, .10)], 2), [.115, .118, .115, .112, .115, .105, .098, .092, .10], PINK, 8)))
    f = u(ball((s * .125, -.45, .085), .115, CREAM, 2, (.98, 1.55, .80)))
    for v in f.data.vertices: v.co.z = max(0, v.co.z)
    for t in (-1, 1):
        u(tube([(s * .125 + t * .035, -.600, .125), (s * .125 + t * .035, -.622, .06)], .008, ROSE, 3))
    # 腕：ひざの上に、きちんとそろえた手
    u(tube(curve([(s * .205, .08, .745), (s * .335, -.02, .61), (s * .22, -.185, .605), (s * .105, -.27, .60)], 2), [.075, .085, .085, .082, .075, .068, .064], PINK, 7))
    u(ball((s * .083, -.285, .605), .078, CREAM, 1, (.95, 1.15, .72)))
    u(tube([(s * .155, -.232, .605), (s * .135, -.245, .605)], .078, ROSE, 7))
u(ball((0, .335, .45), .085, CREAM, 1))                                    # しっぽ
u(box((0, .295, .60), (.022, .02, .26), IRON, 0, (14, 0, 0)))            # 背中のチャック
u(box((.012, .278, .74), (.02, .02, .05), YEL, 0, (14, 12, 0)))
patch = u(box((.205, -.075, .53), (.13, .02, .12), YEL, .0, (0, 8, 50)))
for a in (-.05, .05):
    u(tube([(.205 + a * .65, -.09 + a * .76, .585), (.205 + a * .65, -.09 + a * .76, .62)], .006, NAVY, 3))
u(tube(ring(.158, .138, .10, .86, 10) + ring(.158, .138, .10, .86, 10)[:1], .02, ROSE, 4))        # 頭のかぶり口

H0 = len(U)
HC = V((0, .06, 1.10))
head = u(ball(HC, .275, PINK, 2, (1.10, .96, .92)))
for q in head.data.vertices:                                            # 使い古して、ほほがへこむ
    if q.co.x > .15 and q.co.z < 1.10: q.co.x -= .03
ht = BVHTree.FromPolygons([q.co.copy() for q in head.data.vertices], [q.vertices[:] for q in head.data.polygons])
u(tube([ht.ray_cast(HC, V((0, -math.cos(a), math.sin(a))))[0] for a in [math.radians(t) for t in range(60, 200, 14)]], .009, ROSE, 4))   # 頭の縫い目
for s in (-1, 1):
    u(ball(HC + V((s * .125, -.215, .025)), .070, CREAM, 2 if s < 0 else 2, (.9, .5, 1.12), (0, 0, s * 26)))
    u(ball(HC + V((s * .125 - .004, -.247, .018)), .042, NAVY, 1, (.85, .5, 1.15), (0, 0, s * 22)))
    u(ball(HC + V((s * .114, -.268, .040)), .013, WHITE, 1, (1, .6, 1)))
    u(ball(HC + V((s * .052, -.262, -.092)), .068, CREAM, 1, (1.05, .72, .82)))
    u(ball(HC + V((s * .205, -.165, -.085)), .045, ROSE, 1, (1, .45, .8), (0, 0, s * 48)))
    u(box(HC + V((s * .021, -.280, -.150)), (.038, .05, .07), WHITE, .005))
    for t in (-1, 1):
        u(tube([HC + V((s * .08, -.30, -.09 + t * .010)), HC + V((s * .27, -.27, -.095 + t * .045))], .005, NAVY, 3))
u(prism([(-.036, .02), (.036, .02), (.014, -.02), (-.014, -.02)], .07, ROSE, HC + V((0, -.295, -.052))))
# 耳：左はまっすぐ、右は芯が折れて、たれる
def ear(pts, w, up, nin):
    p = [V(q) for q in pts]
    out, inn = [], []
    for i, q in enumerate(p):
        t = (p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized()
        side = t.cross(V(up)).normalized()
        nn = side.cross(t).normalized()
        a, b = w[i], .030
        out.append([q + side * a * math.cos(j * math.pi / 4) + nn * b * math.sin(j * math.pi / 4) for j in range(8)])
        if 0 < i < len(p) - 1:
            inn.append([q + side * a * .55 + nn * .018 * nin, q + side * a * .55 + nn * .034 * nin, q - side * a * .55 + nn * .034 * nin, q - side * a * .55 + nn * .018 * nin])
    u(loft(out, PINK, name="mimi")); u(loft(inn, ROSE, name="mimi_naka"))
ear([(-.12, .07, 1.29), (-.135, .07, 1.40), (-.15, .07, 1.53), (-.155, .07, 1.64), (-.15, .07, 1.715)], [.05, .072, .085, .068, .025], (0, -1, 0), 1)
ear([(.12, .07, 1.29), (.14, .06, 1.42), (.175, .05, 1.525), (.265, .02, 1.53), (.325, .0, 1.42), (.335, -.01, 1.32)], [.05, .070, .080, .084, .066, .025], (0, -1, 0), 1)
u(tube([(.15, .015, 1.50), (.205, .0, 1.565), (.235, .02, 1.48)], .010, IRON, 4))     # 折れ目の針金の芯
tp, tn = ht.ray_cast(HC, V((.03, -.80, .58)))[:2]
for q in fuda_paper(YEL, RED, .19, .125):
    u(move(q, tp + tn * .005, (-math.degrees(math.atan2(tn.z, -tn.y)), 5, 0)))
for q in U[H0:]:
    move(q, (0, -.02, 0), (5, 4, 5), HC - V((0, 0, .2)))
for q in U:
    move(q, (UX, UY, 0), (0, 0, YAW))

# ---- 袋の山
IN = (SHADE, WARM, SHADE)
bags = [
    bag((-1.05, .26, 0), (.66, .62, .66), 21, WHITE, IN, (0, 4, 12), 0),
    bag((-.42, .30, 0), (.62, .60, .62), 22, SLATE, (), (0, -4, -8), 0),
    bag((-.80, -.33, 0), (.62, .52, .56), 23, WHITE, IN, (8, 0, 14), 0),
    bag((-.15, -.27, 0), (.56, .52, .50), 24, WHITE, IN, (8, 5, -10), 0),
    bag((-.78, .16, .46), (.64, .60, .56), 25, WHITE, IN, (6, -8, 30)),
    bag((.17, .30, 0), (.46, .50, .50), 26, WHITE, IN, (0, 3, 5), 0),
    bag((-.22, .16, .40), (.54, .52, .48), 27, WHITE, IN, (4, 12, -20)),
]
net((-.12, -.02), (3.1, 1.52), .130, bags + [body, seat] + legs, BLUE, NAVY, IRON, ((-1.46, 1.30), (-.70, .70)), 5, drop=1.4, pins=[
    ((1, 1), (1.08, -.02, .60), 1), ((.90, 1), (.83, -.13, .605), 1), ((.79, 1), (.57, -.05, .64), 1),
    ((1, .4), (1.10, -.42, .36), .75), ((1, 0), (1.10, -.62, .22), .7), ((.85, 0), (.75, -.68, .25), .7),
    ((0, 1), (-1.36, .56, .42), .7), ((.36, 1), (-.52, .52, .72), 1), ((0, 0), (-1.42, -.69, .06), .85), ((.24, 0), (-.80, -.70, .16), .85), ((.45, 0), (-.30, -.70, .10), .85)])

sign(-.42, .64, 1.74, IRON, CREAM, GREEN, BLUE, IRON, -2)

# ---- 旅じたくのふろしき包み
fx, fy = 1.33, -.33
b = loft([[(fx + r * math.cos(2 * math.pi * (i + .5) / 8) * (1.05 if i % 2 else .95), fy + r * math.sin(2 * math.pi * (i + .5) / 8), z) for i in range(8)] for r, z in ((.10, 0), (.145, .05), (.14, .13), (.08, .19), (.025, .215))], RED)
paint(b, CREAM, lambda c, n: int((math.atan2(c.y - fy, c.x - fx) + 3.15) / .785) % 3 == 0 and .03 < c.z < .16)
for s in (-1, 1):
    prism([(0, -.015), (.05, -.028), (.12, .03), (.06, .03), (0, .015)], .03, RED, (fx, fy, .215), (0, -20, 0 if s > 0 else 180))
save(HERE, "shuuseki_b")
