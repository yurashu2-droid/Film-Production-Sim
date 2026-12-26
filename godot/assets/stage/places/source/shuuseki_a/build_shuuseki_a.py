import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path[:0] = [os.path.join(HERE, "..", "dougu"), HERE]
from fukuro import *                                                  # noqa: E402,F403

start()
WHITE, SHADE, WARM = mat("fukuro", "#DDE4E2", .5), mat("kage", "#A9B8BE", .5), mat("nakami", "#C9BEA0", .5)
SLATE, BLUE, NAVY = mat("koi", "#5A6B78", .55), mat("ami", "#2F6FC0"), mat("kon", "#2B3140")
IRON, GREEN, LIME = mat("tetsu", "#8B959B", .5), mat("midori", "#2F7D4F"), mat("kimidori", "#A3C23C", .5)
ORANGE, CREAM, RED = mat("neko", "#DE8A3C"), mat("kami", "#EFE8D4"), mat("aka", "#B5483A")
BROWN, YEL = mat("bin", "#7A4A2A", .35), mat("ki", "#DDB23F")

# ---- 折りたたみの金網の箱 x -1.34..-.20  y -.30..+.56  高さ .74
x0, x1, y0, y1, H = -1.34, -.20, -.30, .56, .74
def bar(a, b, r=.0075, m=LIME, n=3): return tube([a, b], r, m, n, "kanaami")
for x in (x0, x1):
    for y in (y0, y1):
        box((x, y, H / 2 + .02), (.034, .034, H), LIME, 0)
        box((x, y, .02), (.06, .06, .04), NAVY, 0)
for z in (.08, H + .03):
    for y in (y0, y1):
        box(((x0 + x1) / 2, y, z), (x1 - x0, .028, .028), LIME, 0)
    for x in (x0, x1):
        box((x, (y0 + y1) / 2, z), (.028, y1 - y0, .028), LIME, 0)
box(((x0 + x1) / 2, (y0 + y1) / 2, .075), (x1 - x0, y1 - y0, .012), IRON, 0)      # 底板
for i in range(1, 9):
    x = x0 + (x1 - x0) * i / 9
    bar((x, y0, .08), (x, y0, H + .03))
for i in range(1, 7):
    y = y0 + (y1 - y0) * i / 7
    for x in (x0, x1):
        bar((x, y, .08), (x, y, H + .03))
for z in (.30, .53):
    bar((x0, y0 - .008, z), (x1, y0 - .008, z))
    for x, s in ((x0, -1), (x1, 1)):
        bar((x + s * .008, y0, z), (x + s * .008, y1, z))
for x, s in ((x0, -1), (x1, 1)):                                        # 横の面は、まん中のちょうつがいで折れる
    box((x, (y0 + y1) / 2, .42), (.03, .03, .68), LIME, 0)
    for z in (.25, .6):
        box((x + s * .012, (y0 + y1) / 2, z), (.03, .07, .06), IRON, 0)
# 後ろへはね上げたふた（少しゆがむ）
def lid(u, v): return (x0 + (x1 - x0) * u, y1 + .012 + .13 * v, H + .05 + v * (.60 + .05 * u))
for a, b in (((0, 0), (0, 1)), ((1, 0), (1, 1)), ((0, 1), (1, 1)), ((0, 0), (1, 0))):
    bar(lid(*a), lid(*b), .017, LIME, 4)
for i in range(1, 8):
    bar(lid(i / 8, 0), lid(i / 8, 1))
for v in (.33, .66):
    bar(lid(0, v), lid(1, v))
for u in (.2, .8):
    box((x0 + (x1 - x0) * u, y1 + .012, H + .045), (.09, .05, .05), IRON, 0)
tube([lid(.5, 1), V(lid(.5, 1)) + V((0, -.05, .015)), V(lid(.62, 1)) + V((0, -.05, .015)), lid(.62, 1)], .011, NAVY, 4)

# ---- 袋：箱の中・上・はみ出し
IN = (SHADE, WARM, SHADE)
bags = [
    bag((-1.03, .12, .085), (.54, .74, .70), 11, WHITE, IN, mimi=False),
    bag((-.50, .12, .085), (.54, .74, .66), 12, SLATE, (), mimi=False),
    bag((-1.02, .10, .60), (.60, .66, .56), 13, WHITE, IN, (4, -7, 20)),
    bag((-.50, .06, .58), (.58, .62, .52), 14, WHITE, IN, (8, 9, -12)),
    bag((.12, .24, 0), (.56, .56, .60), 15, WHITE, IN, (0, -5, 15), 0),
    bag((-.36, -.51, 0), (.50, .38, .46), 16, WHITE, IN, (7, 0, -8), 0),
]
net((-.52, .0), (2.5, 1.62), .132, bags + [solid(((x0 + x1) / 2, (y0 + y1) / 2, .39), (x1 - x0, y1 - y0, .80))], BLUE, NAVY, IRON, ((-1.46, 1.4), (-.70, .53)), 3, pins=[
    ((0, 1), (-1.38, .50, .82), 1), ((.5, 1), (-.62, .50, .92), 1), ((1, 1), (.44, .49, .30), 1),
    ((0, 0), (-1.45, -.45, .45), .7), ((.5, 0), (-.72, -.55, .55), .7), ((1, 0), (.42, -.30, .25), .8)])

# ---- 本の束と、びんのかご
CX, CY = .74, -.24
top = book_stack((CX, CY, 0), [(GREEN, .06), (RED, .075), (SLATE, .05), (YEL, .06), (RED, .045)], CREAM, WHITE, 5, .44, .34, 6)
book_stack((.74, .36, 0), [(CREAM, .07), (SLATE, .06), (GREEN, .07)], CREAM, WHITE, 8, .40, .30, -12)
bx, by = 1.235, -.26
for z in (.02, .13, .24):
    for s in (-1, 1):
        box((bx, by + s * .17, z + .02), (.44, .02, .055), RED, 0)
        box((bx + s * .21, by, z + .02), (.02, .34, .055), RED, 0)
for sx in (-1, 1):
    for sy in (-1, 1):
        box((bx + sx * .205, by + sy * .165, .145), (.04, .04, .29), RED, 0)
box((bx, by, .02), (.42, .33, .02), RED, 0)
R = random.Random(4)
for i in range(3):
    for j in range(2):
        m = (BROWN, GREEN, BROWN, SHADE, BROWN, GREEN)[i * 2 + j]
        h = (.40, .34, .30, .42, .36, .38)[i * 2 + j]
        p, t = (bx - .13 + .13 * i, by - .075 + .15 * j, .028), (R.uniform(-5, 5), R.uniform(-5, 5), 0)
        lathe([(.05, 0), (.052, h * .55), (.02, h * .76), (.024, h)], m, 6, p, t, name="bin")

sign(1.18, .52, 1.74, IRON, CREAM, GREEN, BLUE, IRON, 2.5)

# ---- 新聞を読むねこ（本の束にすわる。原点は束の上）
K = []
def k(o): K.append(o); return o
body = k(loft([[(r * math.cos(2 * math.pi * (i + .5) / 10), y + r * .92 * math.sin(2 * math.pi * (i + .5) / 10), z) for i in range(10)]
               for r, y, z in ((.11, .02, 0), (.145, .02, .05), (.14, .025, .14), (.112, .02, .24), (.08, .01, .31), (.07, 0, .35))], ORANGE))
paint(body, CREAM, lambda c, n: n.y < -.55 and abs(c.x) < .08)
paint(body, BROWN, lambda c, n: n.y > .3 and (.10 < c.z < .16 or .24 < c.z < .30))
hz = .435
head = k(ball((0, -.01, hz), .145, ORANGE, 2, (1.12, .92, .88)))
paint(head, CREAM, lambda c, n: c.y < -.06 and c.z < hz - .012 and abs(c.x) < .10)
paint(head, BROWN, lambda c, n: c.z > hz + .075 and abs(c.x) < .045 or c.y > .06 and abs(c.x) < .05)
for s in (-1, 1):
    k(loft([[(s * .035, -.02, hz + .09), (s * .145, -.02, hz + .045), (s * .10, .045, hz + .08)], [(s * .108, -.012, hz + .195)] * 1 + [(s * .118, -.012, hz + .19), (s * .112, -.002, hz + .19)]], ORANGE))
    k(loft([[(s * .062, -.029, hz + .10), (s * .122, -.029, hz + .075), (s * .095, -.012, hz + .09)], [(s * .105, -.022, hz + .165), (s * .111, -.022, hz + .16), (s * .108, -.014, hz + .16)]], RED))
    # 紙面へ落とした目：まぶた半分
    k(ball((s * .062, -.122, hz + .022), .036, CREAM, 1, (1, .5, 1)))
    k(ball((s * .057, -.140, hz + .008), .017, NAVY, 1, (1, .5, 1.1)))
    k(box((s * .062, -.139, hz + .045), (.078, .018, .022), ORANGE, 0, (12, s * -8, 0)))
    c = [(s * .062 + .052 * math.cos(q * math.pi / 4), -.160, hz + .010 + .046 * math.sin(q * math.pi / 4)) for q in range(9)]
    k(tube(c, .006, NAVY, 3))                                           # 老眼鏡
    k(tube([(s * .112, -.160, hz + .015), (s * .152, -.06, hz + .035), (s * .15, .01, hz + .04)], .006, NAVY, 3))
    for a in (-.012, .012):
        k(tube([(s * .03, -.140, hz - .035 + a * .3), (s * .19, -.13, hz - .035 + a * 2.2)], .0035, CREAM, 3))
    k(tube(curve([(s * .10, -.01, .275), (s * .19, -.07, .21), (s * .235, -.185, .235)], 2), [.05, .046, .042, .038, .036], ORANGE, 6))
    k(ball((s * .238, -.209, .245), .044, CREAM, 1, (1, .8, 1)))
    k(tube([(s * .09, -.03, .05), (s * .115, -.17, .04), (s * .12, -.215, .045)], [.06, .05, .04], ORANGE, 6))
    k(ball((s * .12, -.225, .052), .047, CREAM, 1, (.95, .8, 1.15)))
k(tube([(-.012, -.160, hz + .012), (.012, -.160, hz + .012)], .006, NAVY, 3))
k(ball((0, -.140, hz - .036), .045, CREAM, 1, (1.2, .6, .7)))
k(ball((0, -.166, hz - .022), .014, RED, 1, (1.3, .8, .9)))
k(tube(curve([(.06, .11, .04), (.2, .16, .0), (.262, .06, -.08), (.275, .0, -.19), (.33, -.03, -.23), (.36, -.04, -.18)], 2), [.036] * 8 + [.034, .032, .024], ORANGE, 6))
# 新聞：まん中で折れ、上がうしろへたおれる
def pg(u, v, off=0):
    x = u * .30
    y = -.245 - .055 * abs(u) + .035 * math.sin(abs(u) * 3) + (v - .5) * .13
    return V((x, y + off, .045 + v * .295 + .012 * abs(u) - (v - .5) * off * .4))
def cell(poly, m, s, h=.006):
    a, b = [pg(u, v, s * .002) for u, v in poly], [pg(u, v, s * h) for u, v in poly]
    k(loft([a, b], m, name="insatsu"))
us, vs = [-1, -.75, -.5, -.25, 0, .25, .5, .75, 1], [0, 1]
loop = lambda u: [pg(u, v, -.0025) for v in vs] + [pg(u, v, .0025) for v in reversed(vs)]
k(loft([loop(u) for u in us], CREAM, name="shinbun"))
def line(u0, u1, v, s, t=.035, m=SLATE):
    rs = []
    for u in [u0] + [q for q in us if u0 + .02 < q < u1 - .02] + [u1]:
        rs.append([pg(u, v, s * .0025), pg(u, v, s * .006), pg(u, v + t, s * .006), pg(u, v + t, s * .0025)])
    k(loft(rs, m, name="insatsu"))
# 外の面：一面の大きな魚の絵と、線だけの記事
line(.08, .92, .87, -1, .07, NAVY); line(-.92, -.08, .87, -1, .05)
line(.10, .92, .40, -1, .40, BLUE)
cell([(.16, .60), (.25, .69), (.5, .72), (.66, .60), (.5, .48), (.25, .51)], YEL, -1, .020)
cell([(.62, .60), (.84, .74), (.80, .60), (.84, .46)], YEL, -1, .018)
cell([(.25, .60), (.29, .635), (.33, .60), (.29, .565)], NAVY, -1, .026)
for v in (.27, .14): line(.10, .50, v, -1); line(.58, .92, v, -1)
for v in (.74, .65, .56): line(-.92, -.52, v, -1)
cell([(-.44, .53), (-.10, .53), (-.10, .79), (-.44, .79)], RED, -1)
cell([(-.38, .55), (-.27, .72), (-.16, .55)], CREAM, -1, .010)
for v in (.41, .27, .13): line(-.92, -.10, v, -1)
# 中の面（上からのぞくと見える）
line(-.90, -.12, .62, 1, .20)
line(.15, .85, .52, 1, .38, GREEN)
for o in K:
    move(o, (CX, CY + .03, top), (0, 0, -8), scale=(1.12,) * 3)

save(HERE, "shuuseki_a")
