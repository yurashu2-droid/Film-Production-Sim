"""広場のベンチ。脚は鋳物のフィルムのリール。2つのリールをフィルムがつなぐ（横の貫）"""
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *

start()
IRON, IRON2 = mat("tetsu", "#2F4650", .55), mat("tetsu_aka", "#4E777C", .6)
KI, KI2, KI3 = mat("ki", "#C08A4E"), mat("ki_koi", "#A9733D"), mat("ki_atarashii", "#DDB273")
KURO, SHIRO, KIN = mat("kuro", "#2A2C33"), mat("shiro", "#EADFC4"), mat("kin", "#C39A4A", .5)


def disc(r, d, m, n=16, name="reel"):
    p = lambda q, k, c=(0, 0): [(c[0] + q * math.cos(2 * math.pi * (i + .5) / k), c[1] + q * math.sin(2 * math.pi * (i + .5) / k)) for i in range(k)]
    return p(r, n), p


for s in (-1, 1):
    X = .585 * s
    for k in (-1, 1):                                                 # リールの両がわの円板。穴は素通し
        pts, p = disc(.215, 0, IRON)
        o = prism(pts, .022, IRON2 if k == s else IRON, name="reel")
        for i in range(5):
            q = math.radians(90 + 72 * i)
            cut(o, prism(p(.054, 7, (.128 * math.cos(q), .128 * math.sin(q))), .1, KURO))
        move(o, rot=(0, 0, 90))
        move(o, loc=(X + .06 * k, -.03, .225))
    lathe([(.075, -.055), (.075, .055)], KURO, 10, (X, -.03, .225), (0, 90, 0))      # 巻いたフィルムの芯
    lathe([(.035, 0), (.035, .02), (.02, .03)], KIN, 6, (X + s * .065, -.03, .225), (0, 90 * s, 0))
    box((X, -.03, .022), (.20, .40, .044), IRON, .014)                # 台座
    # 座の受け、背の柱、ひじ掛け
    box((X, -.03, .4), (.05, .52, .036), IRON, .008)
    tube([(X, .13, .10), (X, .205, .40), (X, .235, .55), (X, .30, .93)], .025, IRON, 6)
    tube(curve([(X, -.26, .40), (X, -.30, .54), (X, -.27, .65), (X, -.10, .675), (X, .12, .66), (X, .252, .67)], 2), .021, IRON, 6)
    lathe([(.044, -.03), (.044, .03)], KIN, 8, (X, -.285, .60), (0, 90, 0))

# 座の板：1枚だけ新しい板に直した
for i, (y, m) in enumerate(((-.262, KI), (-.152, KI2), (-.042, KI), (.068, KI3), (.172, KI))):
    w = 1.6 if i != 3 else 1.55
    box((0 if i != 3 else .02, y, .433), (w, .096, .034), m, .009, (0, 0, .5 if i == 3 else 0))
    for s in (-1, 1):
        lathe([(.012, 0), (.007, .006)], IRON, 5, (.585 * s, y, .449))
# 背の板。いちばん上はカチンコの拍子木
box((0, .213, .60), (1.6, .032, .10), KI, .009, (-10, 0, 0))
box((0, .233, .725), (1.6, .032, .10), KI2, .009, (-10, 0, 0))
top = V((0, .257, .872))
q = math.radians(-10)
box(top, (1.6, .040, .13), KURO, .010, (-10, 0, 0))
for i in range(6):
    x = -.66 + i * .264
    for f in (-1, 1):
        prism([(x - .095, -.056), (x - .02, -.056), (x + .055, .056), (x - .02, .056)], .008, SHIRO, top + V((0, f * .0195 * math.cos(q), f * .0195 * math.sin(q))), (-10, 0, 0))
box((-.797, .257, .872), (.03, .055, .115), KIN, .006, (-10, 0, 0))

# 2つのリールをつなぐフィルム（貫）。まん中がゆるんで垂れる
def film(z):
    return .225 + .075 - .11 * (1 - (z / .52) ** 2)
N = 8
bm = bmesh.new()
ring = []
for i in range(N + 1):
    x = -.55 + 1.10 * i / N
    z = film(x)
    ring.append([bm.verts.new((x, y, z + h)) for y, h in ((-.10, 0), (.04, 0), (.04, .014), (-.10, .014))])
for a, b in zip(ring, ring[1:]):
    for j in range(4):
        bm.faces.new((a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]))
bm.faces.new(ring[0]); bm.faces.new(ring[-1])
obj(bm, KURO, "film")
for i in range(1, N - 1):
    x = -.55 + 1.10 * (i + .5) / N
    a = math.degrees(math.atan2(film(x + .05) - film(x - .05), .1))
    box((x, -.03, (film(x - .068) + film(x + .068)) / 2 + .007), (.085, .078, .022), SHIRO, 0, (0, -a, 0))
save(HERE, "nobori_bench")
