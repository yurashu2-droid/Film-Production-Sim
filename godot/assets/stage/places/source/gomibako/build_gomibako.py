"""くずかごと、手作りのバスケットの輪。板は裏の棒で、かごの後ろのふちにしばってある。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
import random
start()
random.seed(4)
IRON, DARK, WOOD = mat("iron", "#3F6468", .5), mat("dark", "#2C313A"), mat("wood", "#A8713C")
CREAM, PAPER, RED = mat("cream", "#E9DDC2"), mat("paper", "#F1EEE4"), mat("red", "#C04A36")
BAG = mat("bag", "#5E6B78")
YEL, BLUE, TIN = mat("yellow", "#E0AE3C"), mat("blue", "#4F8FA8"), mat("tin", "#A9B2B8", .4)


def ring(r, z, t, h, m, n=12, name="wa", c=(0, 0)):
    bm = bmesh.new()
    rs = [[bm.verts.new((c[0] + a * math.cos(2 * math.pi * i / n), c[1] + a * math.sin(2 * math.pi * i / n), z + b)) for i in range(n)] for a, b in ((r - t, -h), (r, -h), (r, h), (r - t, h))]
    for a, b in zip(rs, rs[1:] + rs[:1]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    return obj(bm, m, name)


def kami(c, r, k=1):
    """丸めた紙。角ばったでこぼこ。"""
    o = ball((0, 0, 0), r, PAPER, k, name="kami")
    for v in o.data.vertices:
        v.co *= random.uniform(.80, 1.12)
    lo = min(v.co.z for v in o.data.vertices)
    return move(o, (c[0], c[1], c[2] - lo if c[2] == 0 else c[2]))


def kan(c, rot, m, h=.115):
    """つぶれた缶。胴がくびれて、口が少しずれている。"""
    n, rs = 6, []
    for r, z, dx in ((.026, 0, 0), (.033, .012, 0), (.026, h * .5, .012), (.033, h - .012, -.004), (.026, h, -.006)):
        rs.append([(dx + r * math.cos(2 * math.pi * i / n), r * (.75 if z == h * .5 else 1) * math.sin(2 * math.pi * i / n), z - h / 2) for i in range(n)])
    o = loft(rs, m, name="kan")
    paint(o, TIN, lambda p, q: abs(p.z) > h / 2 - .013)
    return move(move(o, rot=rot), c)


# ---- かご：下がすぼまった丸いかご。縦の平たい棒と、輪3本
H, R0, R1 = .60, .185, .24
for i in range(12):
    a = 2 * math.pi * (i + .5) / 12
    p = [V((r * math.cos(a), r * math.sin(a), z)) for r, z in ((R0, .035), (R1, H), )]
    tube(p, .0095, IRON, 3, "bou")
ring(R0 + .012, .035, .035, .022, IRON)
ring(R0 + .040, .32, .018, .013, IRON)
ring(R1 + .012, H, .034, .020, RED)
lathe([(R0 - .005, .022), (R0 - .005, .04)], DARK, 12, name="soko")
for i in range(3):
    a = 2 * math.pi * i / 3 + .5
    box((.165 * math.cos(a), .165 * math.sin(a), .014), (.05, .05, .028), DARK, 0, (0, 0, math.degrees(a)))
# ---- 中身：ごみ袋の上に、紙くずと缶
nn, rr = 9, []
for r, z in ((.13, .035), (.178, .12), (.178, .30), (.185, .42), (.12, .50), (.03, .52)):
    rr.append([(r * random.uniform(.93, 1.04) * math.cos(2 * math.pi * i / nn), r * random.uniform(.93, 1.04) * math.sin(2 * math.pi * i / nn), z + random.uniform(-.012, .012) * (z > .1)) for i in range(nn)])
loft(rr, BAG, name="fukuro")
kami((.10, -.06, .52), .068)
kami((-.06, -.11, .505), .062)
kan((-.02, .02, .555), (62, 20, 30), RED)
kan((-.13, .02, .51), (20, 50, 0), YEL)
kan((.05, .11, .51), (75, 0, 65), BLUE)
kan((.125, .055, .525), (12, -14, 0), YEL)
# かごのすき間から見える所にも1つ
kan((.03, -.186, .22), (0, 72, 8), RED)
kan((.172, -.03, .33), (70, 0, 80), YEL)
kami((-.13, -.115, .34), .062)
kami((-.05, .165, .25), .06)

# ---- 手作りのゴール：棒・板・輪・ひもの網
box((.015, .235, .63), (.045, .03, .66), WOOD, 0, (0, 2, 0))
for z in (.33, .595):
    ring(.040, z, .012, .013, YEL, 6, "shibari", (.012, .235))
move(prism([(-.185, -.125), (.17, -.135), (.19, .13), (-.175, .12)], .022, CREAM, name="ita"), (.02, .212, .868), (0, 3, 0))
q = (.02, .199, .868)                                                    # 板の赤い四角の印
for c, s in (((0, .048), (.15, .014)), ((0, -.048), (.15, .014)), ((-.068, 0), (.014, .11)), ((.068, 0), (.014, .11))):
    move(box((c[0], 0, c[1] - .01), (s[0], .006, s[1]), RED, 0), q, (0, 3, 0))
HY, HZ = .080, .800
ring(.108, HZ, .016, .009, RED, 12, "rinji", (.02, HY))
box((.02, .194, HZ), (.06, .03, .035), RED, 0)
for i in range(6):                                                        # 網：下で少しすぼまる、ひも6本と輪
    a = 2 * math.pi * i / 6
    s = 1 if i % 2 else -1
    tube([(.02 + .10 * math.cos(a), HY + .10 * math.sin(a), HZ), (.02 + .072 * math.cos(a + s * .5), HY + .072 * math.sin(a + s * .5), HZ - .13)], .0055, PAPER, 3, "ami")
ring(.088, HZ - .125, .010, .006, PAPER, 6, "ami_wa", (.02, HY))
# ---- 外した紙玉3つ
kami((-.20, -.235, 0), .052, 2)
kami((.045, -.262, 0), .048, 2)
kami((.252, -.13, 0), .050, 2)
save(HERE, "gomibako")
