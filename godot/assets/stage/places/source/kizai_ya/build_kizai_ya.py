"""機材置き場の屋根と棚。原点は黄色い枠のまん中、-Y が正面。
    python dougu/bl.py kizai_ya/build_kizai_ya.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
CREAM, TEAL, PIPE = mat("cream", "#E9DCBC"), mat("teal", "#3F858A"), mat("pipe", "#98A3A8", .5, .2)
INK, RED, YEL = mat("ink", "#2B333D"), mat("red", "#BF4334"), mat("yellow", "#DFA93A")
WOOD, DWOOD, GREEN = mat("wood", "#BD8A52"), mat("dwood", "#7A5136"), mat("green", "#6E9A4B")
SAND, GLASS, HI = mat("sand", "#A79773"), mat("glass", "#7FC0CF", .2), mat("hi_denkyu", "#FFE2A0", .5, 0, 2.2)
GRAY = mat("gray", "#5B6872")


def roof_z(x, y):
    """布の面。棟は y=0、骨（x=-2.2, 0, 2.2）の間でたるむ。"""
    k = abs(y) / 2.42
    z = 3.66 - .56 * k
    sag = math.sin(math.pi * min(1, abs(x) / 2.2)) * (.085 + .02 * (x < 0)) * math.sin(math.pi * min(1, k * 1.02)) ** .8
    return z - sag


def sheet(xs, ys, fn, t, m, name):
    bm = bmesh.new()
    a = [[bm.verts.new((x, y, fn(x, y))) for y in ys] for x in xs]
    b = [[bm.verts.new((x, y, fn(x, y) - t)) for y in ys] for x in xs]
    nx, ny = len(xs), len(ys)
    for i in range(nx - 1):
        for j in range(ny - 1):
            bm.faces.new((a[i][j], a[i + 1][j], a[i + 1][j + 1], a[i][j + 1]))
            bm.faces.new((b[i][j], b[i][j + 1], b[i + 1][j + 1], b[i + 1][j]))
    for i in range(nx - 1):
        for j in (0, ny - 1):
            bm.faces.new((a[i][j], a[i + 1][j], b[i + 1][j], b[i][j]))
    for j in range(ny - 1):
        for i in (0, nx - 1):
            bm.faces.new((a[i][j], a[i][j + 1], b[i][j + 1], b[i][j]))
    return obj(bm, m, name)


# ---- 布の屋根：縞の布。1枚だけ赤い布で継いである
N = 14
W = 4.9 / N
xs = [-2.45 + W * i for i in range(N + 1)]
ys = [-2.42, -1.8, -1.1, -.45, 0, .45, 1.1, 1.8, 2.42]
cloth = sheet(xs, ys, roof_z, .025, CREAM, "nuno")
paint(cloth, TEAL, lambda c, n: int((c.x + 2.45) / W) % 2 == 0)
paint(cloth, RED, lambda c, n: 4.02 < (c.x + 2.45) / W < 4.98 or 4.02 < (c.x + 2.45) / W < 6.98 and -1.75 < c.y < -.5)
for s in (-1, 1):
    for i in range(N):                                                # 垂れ
        x = xs[i] + W / 2
        z0 = roof_z(x, 2.42)
        d = .30 if i % 2 else .27
        if s < 0 and i == 10:
            d = .15                                                   # ちぎれて短い1枚
        m = RED if i == 4 else TEAL if i % 2 == 0 else CREAM
        prism([(-W / 2, 0), (W / 2, 0), (W / 2, -d * .7), (0, -d), (-W / 2, -d * .7)], .022, m, (x, s * 2.418, z0 - .003), name="tare")

# ---- パイプの骨
def pipe(a, b, r=.032, m=PIPE, n=8):
    return soft(tube([a, b], r, m, n, "pipe"), 50)

def clamp(p, ax="z"):
    box(p, (.11, .11, .09) if ax == "z" else (.09, .11, .11) if ax == "x" else (.11, .09, .11), YEL, 0, name="clamp")

for x in (-2.2, 2.2):
    for y in (-2.05, 2.05):
        pipe((x, y, .05), (x, y, 3.13), .038)
        clamp((x, y, 3.05))
        s = -1 if y > 0 else 1
        pipe((x, y, 2.45), (x, y + s * .55, 3.02), .022)               # 筋かい
        pipe((x, y, 2.45), (x - math.copysign(.6, x), y, 3.02), .022)
        clamp((x, y, 2.45))
    pipe((x, -2.3, 3.03), (x, 2.3, 3.03))
    pipe((x, 0, 3.0), (x, 0, 3.6))
    clamp((x, 0, 3.05), "y")
for y in (-2.05, 2.05):
    pipe((-2.42, y, 3.06), (2.42, y, 3.06))
pipe((-2.44, 0, 3.585), (2.44, 0, 3.585), .035)
for x in (-2.2, 0, 2.2):
    for s in (-1, 1):
        pipe((x, 0, 3.585), (x, s * 2.36, 3.045), .026)
    clamp((x, 0, 3.585), "x")

# ---- 柱の足：長靴をはかせてある（1本だけ怪獣の足）
def boot(x, y, m, sole, a):
    g = [lathe([(.10, .06), (.095, .16), (.115, .40), (.125, .41), (.125, .44), (.06, .44)], m, 10, name="boot"),
         loft([[(q[0] * .088 * k, dy + 0, .07 + (q[1] + 1) * .5 * h) for q in [(math.cos(math.pi * (i + .5) / 4), math.sin(math.pi * (i + .5) / 4)) for i in range(8)]]
               for dy, k, h in ((.09, 1.05, .16), (-.04, 1.1, .16), (-.14, 1.12, .13), (-.21, .9, .09), (-.235, .55, .06))], m, name="boot"),
         box((0, -.065, .035), (.225, .35, .07), sole, .02, name="boot"),
         lathe([(.129, .33), (.131, .37)], sole, 10, name="boot")]
    for o in g:
        move(o, (x, y, 0), (0, 0, a))

boot(-2.2, -2.05, RED, INK, -14)
boot(2.2, 2.05, RED, INK, 160)
boot(-2.2, 2.05, YEL, INK, 200)
# 怪獣の足
lathe([(.15, .0), (.165, .08), (.13, .22), (.12, .40), (.09, .43)], GREEN, 9, (2.2, -2.05, 0), name="kaiju")
for k in (-1, 0, 1):
    x, y = 2.2 + .105 * k, -2.05 - .13 + abs(k) * .03
    ball((x, y, .07), .075, GREEN, 1, (.85, 1.3, .9), (0, 0, k * 18), "kaiju")
    lathe([(.035, 0), (.004, .10)], CREAM, 6, (x + k * .03, y - .075, .06), (84, 0, k * 18), name="kaiju")
for a, z in ((200, .28), (330, .33), (255, .18)):
    q = math.radians(a)
    ball((2.2 + .125 * math.cos(q), -2.05 + .125 * math.sin(q), z), .032, YEL, 1, name="kaiju")

# ---- 横断幕のように垂らしたケーブルと、いっしょに干した物
def droop(x0, x1, d, y, m, r, z=3.02, k=6):
    return [V((x0 + (x1 - x0) * i / k, y, z - d * (1 - (2 * i / k - 1) ** 2))) for i in range(k + 1)]

for (x0, x1, d, y, m, r) in ((-2.12, -.55, .36, -2.13, INK, .022), (-.55, .95, .30, -2.13, INK, .022), (.95, 2.12, .40, -2.13, INK, .022),
                             (-1.5, .3, .22, -2.18, YEL, .018), (.3, 1.75, .25, -2.18, YEL, .018)):
    soft(tube(droop(x0, x1, d, y, m, r), r, m, 6, "cable"), 60)
for x in (-.55, .95, .3, -1.5, 1.75):                                  # はりにしばるひも
    soft(lathe([(.05, -.018), (.05, .018)], RED, 8, (x, -2.07, 3.04), (0, 90, 0), name="himo"))
    box((x, -2.13, 3.02), (.045, .10, .05), RED, 0, name="himo")
for x0, x1, d, y in ((-2.12, .2, .30, 2.13), (.2, 2.12, .26, 2.13)):
    soft(tube(droop(x0, x1, d, y, TEAL, .022), .022, TEAL, 6, "cable"), 60)
box((.2, 2.12, 3.03), (.05, .09, .07), RED, 0, name="himo")

def hang(poly, x, y, z, m, r=0):
    prism(poly, .03, m, (x, y, z), (0, r, 0), 0, "hosu")
    box((x, y, z + .01), (.026, .05, .075), WOOD, 0, name="hosu")

SOCK = [(-.05, .0), (.05, .0), (.05, -.17), (.16, -.20), (.17, -.27), (.10, -.30), (-.03, -.28), (-.05, -.2)]
hang(SOCK, -1.82, -2.13, 2.735, CREAM, 4)
prism([(-.052, -.03), (.052, -.03), (.052, -.075), (-.052, -.075)], .036, RED, (-1.82, -2.13, 2.735), (0, 4, 0), name="hosu")
hang([(-x, z) for x, z in SOCK], -1.08, -2.13, 2.69, TEAL, -5)
hang([(-.07, 0), (.07, 0), (.085, -.12), (.17, -.10), (.175, -.15), (.08, -.22), (.075, -.33), (.035, -.33), (.022, -.23), (-.022, -.23), (-.035, -.35), (-.075, -.33), (-.09, -.18)],
     1.55, -2.13, 2.625, GREEN, 3)                                     # 怪獣の手ぶくろ

# ---- 棟から下げた作業灯
soft(tube([(0, -.05, 3.56), (0, -.05, 3.36)], .012, INK, 6))
lathe([(.035, .30), (.05, .24), (.16, .16), (.17, .13), (.03, .15)], TEAL, 10, (0, -.05, 3.08), name="lamp")
ball((0, -.05, 3.19), .06, HI, 1, (1, 1, 1.2), name="hi")

# ---- 棚（x = 2.12〜2.74、y = -1.72〜+1.72）
X0, X1, XM = 2.15, 2.71, 2.43
for y in (-1.70, .52, 1.70):
    for x in (X0, X1):
        box((x, y, 1.26), (.05, .05, 2.52), GRAY, 0, name="tana")
    for z in ((.16, 2.44) if y > 1 else (.16, .78, 1.38, 1.96, 2.44)):
        box((XM, y, z - .035), (.58, .04, .05), GRAY, 0, name="tana")
pipe((XM - .24, 1.70, .2), (XM + .24, 1.70, 2.4), .012, n=6)
pipe((XM - .24, -1.70, .2), (XM + .24, -1.70, 1.35), .012, n=6)
for z in (.16, .78, 1.38, 1.96):
    for x, m in ((2.29, WOOD), (2.57, WOOD if z != .78 else CREAM)):
        box((x, -.59, z), (.265, 2.28, .04), m, .006, name="tana")
box((XM, 1.11, .16), (.58, 1.20, .04), DWOOD, .006, name="tana")
box((XM, 0, 2.46), (.60, 3.46, .04), DWOOD, .006, name="tana")


def case(x, y, z, sx, sy, sz, m, a=0, mark=True):
    """レンズの箱。帯の金具と、両側に丸い印。"""
    g = [box((0, 0, sz / 2), (sx, sy, sz), m, .02, name="hako"), box((0, 0, sz * .66), (sx + .012, sy + .012, .025), PIPE, 0, name="hako")]
    for s in (-1, 1):
        g.append(box((s * (sx / 2 + .012), 0, sz * .66), (.03, .07, .09), YEL, 0, name="hako"))
        if mark:
            g.append(lathe([(sz * .2, -.012), (sz * .17, .012)], CREAM, 8, (s * sx / 2, -sy * .30, sz * .33), (0, 90 * s, 0), name="hako"))
    for o in g:
        move(o, (x, y, z - .004), (0, 0, a))


def coil(x, y, z, r, m, rot=(0, 90, 0), n=2.5, t=.027):
    """巻いたケーブル。"""
    pts = []
    for i in range(int(n * 9) + 1):
        a = 2 * math.pi * i / 9
        q = r * (1 - .07 * (i // 9)) + .008 * math.sin(i * 2.3)
        pts.append((q * math.cos(a), q * math.sin(a), (i / 9 / n - .5) * .12))
    o = soft(tube(pts, t, m, 5, "maki"), 80)
    move(o, (0, 0, 0), rot)
    move(o, (x, y, z))
    b = box((0, 0, 0), (.09, .06, .17), RED if m is not RED else CREAM, 0, name="maki")
    move(b, (r * .93, 0, 0))
    move(b, (0, 0, 0), rot)
    move(b, (x, y, z))


# 1段目：大きなケース2つと砂袋
case(XM, -1.28, .18, .50, .70, .44, TEAL, 2)
case(XM, -.50, .18, .50, .68, .36, INK, -3, False)
for z, m, y in ((.18, SAND, .20), (.33, RED, .18)):
    box((XM, y, z + .08), (.46, .42, .16), m, .06, (0, 0, 4), name="suna")
# 2段目：レンズの箱、裸のレンズ、フィルムの缶
case(XM, -1.42, .80, .40, .36, .30, RED, -4)
case(XM + .02, -1.0, .80, .38, .34, .34, WOOD, 5)
soft(lathe([(.10, 0), (.10, .10), (.085, .11), (.085, .24), (.12, .27), (.12, .40), (.10, .40), (.10, .385)], INK, 12, (XM + .02, -.58, .796), name="lens"), 30)
lathe([(.121, .31), (.121, .335)], YEL, 12, (XM + .02, -.58, .796), name="lens")
lathe([(.098, .375), (.05, .395)], GLASS, 12, (XM + .02, -.58, .796), name="lens")
for i, m in enumerate((PIPE, YEL, PIPE, TEAL)):
    lathe([(.19, 0), (.19, .055)], m, 12, (XM + .015 * (i % 2), .12, .797 + i * .054), name="kan")
# 3段目：ケーブルを立てて並べる
for y, r, m in ((-1.42, .21, INK), (-1.02, .20, YEL), (-.62, .21, RED), (-.18, .19, TEAL), (.22, .20, INK)):
    coil(XM + .05 * math.sin(y * 9), y, 1.40 + r + .026, r, m)
# 4段目：拡声器、段ボール、ヘルメット
box((XM, -1.35, 2.09), (.46, .52, .22), WOOD, .01, (0, 0, 4), name="dan")
box((XM, -1.35, 2.203), (.47, .09, .012), CREAM, 0, (0, 0, 4), name="dan")
lathe([(.05, 0), (.06, .14), (.10, .24), (.18, .34), (.18, .355), (.05, .25)], RED, 10, (XM, -.80, 1.98 + .175), (90, 0, 60), name="mega")
lathe([(.062, -.03), (.062, .05)], CREAM, 10, (XM, -.80, 1.98 + .175), (90, 0, 60), name="mega")
box((XM + .05, -.77, 2.05), (.04, .05, .16), INK, .008, name="mega")
lathe([(.18, .02), (.175, .09), (.13, .155), (.05, .185)], YEL, 10, (XM, -.25, 1.98), name="met")
lathe([(.215, 0), (.19, .03)], YEL, 12, (XM, -.25, 1.98), name="met")
case(XM, .24, 1.98, .36, .36, .26, TEAL, 8)
# いちばん上：巻いた幕と丸めた紙
for x, r, m, y0, y1 in ((2.27, .085, CREAM, -1.75, .95), (2.45, .10, TEAL, -1.5, 1.25), (2.62, .075, SAND, -1.72, 1.6)):
    soft(tube([(x, y0, 2.482 + r), (x, y1, 2.482 + r)], r, m, 8, "maku"))
    for y in (y0 + .4, y1 - .4):
        lathe([(r + .008, -.03), (r + .008, .03)], RED, 8, (x, y, 2.482 + r), (90, 0, 0), name="maku")
# 縦の所：たたんだ三脚3本と、毛のマイク
def tripod(x, y, h, a, b):
    g = []
    for k in range(3):
        q = 2 * math.pi * k / 3 + .4
        c, s = math.cos(q), math.sin(q)
        g += [tube([(c * .075, s * .075, .03), (c * .06, s * .06, h * .5)], .017, PIPE, 5, "san"), tube([(c * .06, s * .06, h * .46), (c * .045, s * .045, h)], .027, INK, 5, "san"),
              box((c * .075, s * .075, .02), (.06, .06, .04), INK, 0, name="san")]
    g += [lathe([(.075, h - .02), (.085, h + .05), (.05, h + .07), (.05, h + .13)], INK, 8, name="san"), box((0, 0, h + .16), (.12, .16, .07), GRAY, 0, name="san"),
          tube([(0, .05, h + .14), (.02, .16, h - .25)], .014, YEL, 6, "san")]
    for o in g:
        move(o, (x, y, .18), (a, b, 0))

tripod(2.40, .74, 1.62, 1, 2)
tripod(2.52, 1.04, 1.48, -2, -2)
tripod(2.36, 1.30, 1.66, 2, 1)
soft(tube([(2.60, 1.52, .18), (2.60, 1.56, 1.72)], .018, YEL, 6, "maiku"))
o = ball((2.60, 1.565, 1.92), .10, SAND, 1, (1, 1, 2.1), name="maiku")
for v in o.data.vertices:                                             # 毛羽
    if v.index % 3 == 0:
        c = V((2.60, 1.565, v.co.z)); v.co += (v.co - c) * .28
for x in (X0 - .02, X1 + .02):                                        # 倒れ止めの綱
    soft(tube([(x, .5, 1.18), (x, 1.1, 1.10), (x, 1.72, 1.18)], .014, RED, 5, "tsuna"))
# 棚の妻に下げたケーブル
box((XM, -1.735, 2.30), (.62, .03, .07), WOOD, .006, name="kake")
box((XM - .04, -1.775, 2.30), (.05, .10, .04), PIPE, .006, name="kake")
coil(XM - .04, -1.80, 2.10, .19, YEL, (90, 0, 0), 2.5, .022)
save(HERE, "kizai_ya")
