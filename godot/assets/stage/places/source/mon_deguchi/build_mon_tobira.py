"""会社の車の出口の門：扉1枚。  python dougu/bl.py mon_deguchi/build_mon_tobira.py
原点は蝶番の軸の床。+x へ伸びる。前後（±y）は同じ形。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
FR, BAR, RED, CRE = mat("frame", "#3B6167"), mat("bar", "#4E777C"), mat("red", "#A83A2B"), mat("cream", "#CFC6AE")
GOLD, INK = mat("gold", "#D8A03A", .5), mat("ink", "#2C3540", .6)
X0, X1, ZM, ZT = .055, 3.995, .92, 2.30


def dan(a, z0, b, z1, w, t, m, name):
    """(a, z0) から (b, z1) へ渡る平たい棒"""
    d = V((b - a, 0, z1 - z0))
    return box(((a + b) / 2, 0, (z0 + z1) / 2), (d.length, t, w), m, .008, (0, -math.degrees(math.atan2(d.z, d.x)), 0), name=name)


# 枠
for x in (X0 + .045, X1 - .045):
    box((x, 0, 1.285), (.09, .09, 2.33), FR, .014, name="waku")
for z, h in ((.165, .09), (ZM, .08), (ZT, .08)):
    box(((X0 + X1) / 2, 0, z), (X1 - X0 - .16, .08, h), FR, .012, name="waku")
for z in (.39, 2.20):                                                 # 蝶番（帯と筒）
    soft(lathe([(.044, -.082), (.044, .082)], INK, 10, (0, 0, z), name="chou"), 50)
    box((.30, 0, z), (.56, .098, .075), INK, .01, name="chou")
    for x in (.24, .50):
        for s in (-1, 1):
            lathe([(.018, .044), (.012, .056)], GOLD, 6, (x, 0, z), (90 * -s, 0, 0), name="byou")

# まん中の輪と巻き枠
CX, CZ, RR = 2.03, 1.61, .56
soft(tube([(CX + RR * math.cos(i * math.tau / 24), 0, CZ + RR * math.sin(i * math.tau / 24)) for i in range(25)], .036, INK, 6, "wa"), 50)
d = lathe([(.39, -.032), (.41, -.018), (.41, .018), (.39, .032)], GOLD, 20, (0, 0, 0), (90, 0, 0), name="maki")
cut(d, *[lathe([(.098, -.2), (.098, .2)], INK, 8, (math.cos(a) * .245, 0, math.sin(a) * .245), (90, 0, 0)) for a in [math.pi / 2 + i * math.tau / 5 for i in range(5)]])
move(d, (CX, 0, CZ))
lathe([(.085, -.049), (.10, -.03), (.10, .03), (.085, .049)], RED, 10, (CX, 0, CZ), (90, 0, 0), name="maki")
for i in range(5):                                                    # 巻き枠と輪をつなぐ腕（穴と穴の間の向き）
    a = math.pi / 2 + (i + .5) * math.tau / 5
    dan(CX + .39 * math.cos(a), CZ + .39 * math.sin(a), CX + .55 * math.cos(a), CZ + .55 * math.sin(a), .05, .04, INK, "maki")

# 縦棒。輪の所で切れる。上は桟をつきぬけて、とがる
n = 13
for i in range(n):
    x = X0 + .09 + (X1 - X0 - .18) * (i + 1) / (n + 1)
    k = abs(x - CX)
    segs = [(ZM + .02, ZT)]
    if k < RR:
        h = math.sqrt(RR * RR - k * k)
        segs = [(ZM + .02, CZ - h), (CZ + h, ZT)]
    for a, b in segs:
        if b - a > .03:
            box((x, 0, (a + b) / 2), (.038, .038, b - a), BAR, 0, name="bou")
    lathe([(.030, ZT + .035), (.034, ZT + .07), (.006, 2.45)], GOLD if i % 4 == 2 else BAR, 4, (x, 0, 0), name="saki")
# 筋かい：蝶番の下から、先の上へ
sl = math.atan2(ZT - ZM, X1 - X0 - .18)
p0, p1 = (X0 + .08, ZM + .03), (X1 - .08, ZT - .03)
g = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
c = (CX * 1.0, p0[1] + (CX - p0[0]) * math.tan(g))
for s, (px, pz) in ((-1, p0), (1, p1)):
    t = V((s * math.cos(g), s * math.sin(g)))
    o = V((c[0] - CX, c[1] - CZ))
    l = -o.dot(t) + math.sqrt(max(0, o.dot(t) ** 2 - o.length_squared + RR * RR))
    dan(px, pz, c[0] + t.x * l, c[1] + t.y * l, .065, .062, FR, "suji")

# 波板：4枚。1枚だけ色ちがいの張りかえ
Z0_, Z1_ = .20, .89
e = [X0 + .08 + (X1 - X0 - .16) * i / 4 for i in range(5)]
for j, (a, b) in enumerate(zip(e, e[1:])):
    m, k, y0 = (CRE if j == 2 else RED), 10, .006 if j == 2 else 0
    pts = [(a + (b - a) * i / k, (.024 if i % 2 else -.024)) for i in range(k + 1)]
    bm = bmesh.new()
    vs = [[bm.verts.new((x, y + t, z)) for x, y in pts for z in (Z0_, Z1_)] for t in (-.005, .005)]
    for i in range(k):
        q = 2 * i
        bm.faces.new((vs[0][q], vs[0][q + 2], vs[0][q + 3], vs[0][q + 1]))
        bm.faces.new((vs[1][q + 1], vs[1][q + 3], vs[1][q + 2], vs[1][q]))
    r = [(0, 1), (1, 2 * k + 1), (2 * k + 1, 2 * k), (2 * k, 0)]
    for u, v in ((0, 1), (2 * k + 1, 2 * k)):
        bm.faces.new((vs[0][u], vs[0][v], vs[1][v], vs[1][u]))
    for i in range(k):
        for w in (0, 1):
            q = 2 * i + w
            bm.faces.new((vs[0][q], vs[1][q], vs[1][q + 2], vs[0][q + 2]))
    obj(bm, m, "nami")
for x in e[1:-1]:
    box((x, 0, .545), (.05, .075, .70), FR, .008, name="nami_osae")
box(((X0 + X1) / 2, 0, .545), (X1 - X0 - .16, .066, .035), FR, 0, name="nami_osae")

# かんぬき（両面）
for s in (-1, 1):
    box((3.80, s * .034, 1.30), (.34, .030, .17), INK, .006, name="kannuki")
soft(lathe([(.026, 3.56), (.026, 4.03)], GOLD, 8, (0, 0, 1.30), (0, 90, 0), name="kannuki"), 50)
box((3.61, 0, 1.30), (.035, .098, .035), GOLD, .006, name="kannuki")
box((3.61, 0, 1.235), (.035, .06, .15), RED, .008, name="kannuki")
for s in (-1, 1):
    box((3.80, s * .046, 1.30), (.20, .008, .045), GOLD, 0, name="kannuki")

# 先の下の車輪（道の側へ転がる向き）
for x in (3.62, 3.74):
    box((x, 0, .095), (.018, .05, .09), INK, .004, name="wa_ashi")
lathe([(.045, -.028), (.055, -.018), (.055, .018), (.045, .028)], INK, 12, (3.68, 0, .055), (0, 90, 0), name="sharin")
lathe([(.016, -.07), (.016, .07)], GOLD, 6, (3.68, 0, .058), (0, 90, 0), name="sharin")
save(HERE, "mon_tobira")
