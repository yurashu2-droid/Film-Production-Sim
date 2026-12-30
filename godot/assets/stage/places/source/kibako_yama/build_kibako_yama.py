"""木箱3つ。わら／わに（箱が短すぎる）／魚。 python dougu/bl.py kibako_yama/build_kibako_yama.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "paretto_ni"))
from nimotsu import *                                                 # noqa: E402,F403

start()
g = iro()
g["wara"] = mat("wara", "#E3BE55")
g["wara2"] = mat("wara2", "#C0963A")
g["wani"] = mat("wani", "#5E9148")
g["wani2"] = mat("wani2", "#3F6B3B")
g["hara"] = mat("hara", "#D9D49A")
g["sakana"] = mat("sakana", "#6C9DB5")

# --- A：わらの箱（左下）。前の板が1枚割れて、わらが吹き出している
AT = ((-.51, .03, 0), (0, 0, 1.5))
place(lambda: crate(g, 1.0, 1.0, .80, 4, ("ki", "ki2", "ki"), "ki_k", nuke=(("mae", 1),), core=.05, naname=("ushiro",)), *AT)


def wareita():
    z, h = .05 + .7260 / 4 * 1.5, .168
    for s, e in ((-1, [(-.19, h / 2), (-.25, .02), (-.17, -.01), (-.23, -h / 2)]), (1, [(.24, -h / 2), (.18, -.03), (.26, .02), (.20, h / 2)])):
        prism([(s * .475, -s * -h / 2), (s * .475, s * -h / 2)] + e, .018, g["ki"], (0, -.468, z), (0, s * 2, 0), name="wareita")
    for x, r, q in ((-.15, .115, 20), (.02, .12, 70), (.17, .11, -30)):
        ball((x, -.425, z + r * .05), r, g["wara2"], 1, (1.2, .6, .95), (0, q, 0), name="wara_katamari")


def wara():
    """わら：塊の表に、向きのばらばらな棒を、鳥の巣のように重ねる。"""
    def ho(c, a, up, L, r=.009):
        d = V((math.cos(a), up, math.sin(a))) * L / 2
        tube([V(c) - d, V(c) + d], [r, r * .45], g["wara" if R.random() < .7 else "wara2"], 3, "wara")
    z = .05 + .726 / 4 * 1.5
    for i in range(62):
        x, h = -.21 + .43 * ((i * .618) % 1), R.uniform(-.075, .075)
        a = R.choice((R.uniform(-.5, .5), R.uniform(-1.0, 1.0), R.uniform(-2.0, -1.0)))
        ho((x, R.uniform(-.515, -.488) + abs(x) * .10 + abs(h) * .25, z + h - .01), a, R.uniform(-.22, .22), R.uniform(.12, .21))
    ball((.02, -.545, .022), .075, g["wara"], 1, (2.2, .55, .35), name="wara_yuka")
    for i in range(12):                                               # 床に落ちた分
        x = R.uniform(-.13, .13)
        ho((.02 + x, -.545 + R.uniform(-.03, .03), .038 - abs(x) * .1), 0, R.uniform(-.55, .55) if i % 3 else .1, R.uniform(.10, .19))


place(lambda: (wareita(), wara()), *AT)

# --- C：わにの箱（上）。前に空気穴3つ、左右に丸い穴
CX, CY, CW, CD, CH, CZ = -.41, .05, .80, .76, .725, .80
c = place(lambda: crate(g, CW, CD, CH, 3, ("ki3", "ki3", "ki"), "ki2", core=.045, naname=("ushiro",)), (CX, CY, CZ))
MZ = CZ + .36                                                         # わにの高さ


def ana(o, at, r, rot):
    cut(o, lathe([(r, -.06), (r, .06)], g["ki_k"], 10, at, rot))


for o in c:
    if o.name.startswith("ita_mae1"):
        for x in (-.21, .0, .21):
            ana(o, (CX + x, CY - CD / 2 + .03, MZ), .062, (90, 0, 0))
    if o.name.startswith("ita_migi"):
        ana(o, (CX + CW / 2 - .03, CY, MZ), .185, (0, 90, 0))
    if o.name.startswith("ita_hidari"):
        ana(o, (CX - CW / 2 + .03, CY, MZ - .03), .135, (0, 90, 0))
# 穴の奥：左とまん中は、わにの体。右は、こちらを見ている目
Y = CY - CD / 2 + .045
ball((CX - .10, Y + .045, MZ), .1, g["wani"], 1, (2.1, .35, 1.0), name="wani_karada")
ball((CX + .21, Y + .030, MZ), .066, g["hara"], 2, (1, .6, 1), name="me")
ball((CX + .222, Y - .008, MZ - .004), .03, g["kage"], 1, (.55, .4, 1.15), name="hitomi")


def wa(x, w, z0, z1, k=.72):
    """わにの口の輪切り（x の所の、半幅 w、下 z0、上 z1）。"""
    return [(x, a * w, z0 + (z1 - z0) * b) for a, b in ((-1, .12), (-k, 0), (k, 0), (1, .12), (1, .5), (k * .8, 1), (-k * .8, 1), (-1, .5))]


# 上あご（少し上を向く）・下あご・舌・歯・鼻
u = loft([wa(-.06, .155, .0, .15), wa(.10, .145, .0, .135), wa(.24, .112, .005, .10), wa(.34, .125, .0, .125), wa(.40, .095, .015, .10)], g["wani"], name="ue_ago")
paint(u, g["hara"], lambda c, n: n.z < -.6)
s = loft([wa(-.06, .145, -.085, .0), wa(.12, .13, -.085, -.005), wa(.26, .10, -.07, -.008), wa(.35, .10, -.055, -.01), wa(.385, .07, -.045, -.015)], g["hara"], name="shita_ago")
paint(s, g["wani"], lambda c, n: abs(n.y) > .75)
paint(s, g["aka"], lambda c, n: n.z > .8)
naka = [u]
for i, (x, w) in enumerate(((.07, .135), (.15, .122), (.235, .102), (.325, .112))):
    for y in (-1, 1):
        naka.append(lathe([(.017, .0), (.002, .05 if i % 2 else .066)], g["gun"] if "gun" in g else g["cream"], 4, (x, y * (w - .012), .012), (180, 0, 0), name="ha"))
for y in (-.055, .055):
    naka.append(ball((.352, y, .118), .032, g["wani2"], 1, (1.1, .9, .8), name="hana"))
for i, x in enumerate((.02, .11, .20)):
    naka.append(prism([(-.035, -.02), (.035, -.02), (.012, .028 - i * .005)], .05, g["wani2"], (x, 0, .135 - i * .013), name="uroko"))
for o in naka:
    move(o, rot=(0, -9, 0))
move(s, rot=(0, 9, 0))
for o in naka + [s]:
    move(o, (CX + CW / 2 - .02, CY, MZ - .02))
# しっぽ：左の穴から出て、手前へ曲がって上がる
p = curve([(CX - CW / 2 + .16, CY, MZ - .03), (-.90, .02, MZ - .055), (-.985, -.10, MZ - .03), (-1.01, -.24, MZ + .07), (-1.0, -.33, MZ + .20)], 2)
tube(p, [.108, .10, .092, .080, .066, .050, .034, .021, .008], g["wani"], 6, "shippo")
for i, r in ((1, .10), (2, .092), (3, .08), (4, .066), (5, .05), (6, .034)):
    t = (p[i + 1] - p[i - 1]).normalized()
    side = t.cross(V((0, 0, 1))).normalized()
    up = side.cross(t)
    a, b = p[i] + up * r * .7 - t * .036, p[i] + up * r * .7 + t * .036
    top = p[i] + up * (r + .036) + t * .012
    loft([[a - side * .014, b - side * .014, top], [a + side * .014, b + side * .014, top + side * .004]], g["wani2"], name="uroko")

# --- B：ふたのずれた箱（右下）。中は、わにのえさの魚
BT = ((.535, -.07, 0), (0, 0, -3))
place(lambda: crate(g, .90, .84, .64, 3, ("ki", "ki3", "ki2"), "midori", lid=False, core=None, naname=("mae", "ushiro")), *BT)
place(lambda: box((0, 0, .235), (.822, .762, .33), g["kage"], 0, name="naka"), *BT)


def futa_b():
    futa(g, .90, .84, 4, ("ki", "ki3", "ki"), "midori", .0)
    for x in (-.30, .30):
        box((x, 0, -.009), (.07, .74, .022), g["ki2"], 0, name="san")


place(futa_b, (.55, .105, .66), (0, 0, -13))


def uo(at, rot, k=1.0):
    def f():
        r = [[(a * w, b * h, z) for a, b in ((-1, 0), (-.5, .9), (.5, .9), (1, 0), (.5, -.9), (-.5, -.9))] for z, w, h in ((-.25, .085, .045), (-.10, .10, .052), (.05, .055, .032), (.13, .022, .018))]
        o = loft(r, g["sakana"], name="uo")
        paint(o, g["cream"], lambda c, n: n.x < -.55)
        prism([(-.02, .115), (.02, .115), (.095, .225), (.03, .195), (-.02, .185), (-.085, .235)], .014, g["sakana"], name="uo_o")
    for o in place(f, rot=rot):
        move(o, at, scale=(k, k, k))


uo((.22, -.27, .60), (12, -8, 25))
uo((.40, -.30, .565), (18, 22, -30), .95)
uo((.62, -.36, .55), (16, 30, 10), .9)
save(HERE, "kibako_yama")
