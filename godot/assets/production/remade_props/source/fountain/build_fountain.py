"""噴水（ミニチュア）。水はビニールひも、段は金だらいと皿。種明かしは真後ろの点検口にまとめる。
    python dougu/bl.py fountain/build_fountain.py"""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
random.seed(5)
STONE, STONE2, JOINT = mat("stone", "#D9CDB4"), mat("stone2", "#C3B498"), mat("joint", "#6F6558")
POOL, AQUA, PALE, WHITE = mat("pool", "#2F86B8"), mat("aqua", "#5FC3DE", .5), mat("pale", "#A9E0EC", .5), mat("white", "#F4F7F3", .55)
WOOD, CARD, METAL = mat("wood", "#C79558"), mat("card", "#B88350"), mat("metal", "#97A5B0", .4)
TAPE, PINK = mat("tape", "#59B58A"), mat("pink", "#E0607E")
WATER, MID, TOP = .205, .572, .800                                     # 三つの水面の高さ


def P(a, r, z):
    """a 度（0 = 正面、180 = 真後ろ）、中心から r、高さ z。"""
    a = math.radians(a)
    return V((r * math.sin(a), -r * math.cos(a), z))


def back(c):
    """真後ろから何度はなれているか"""
    return abs(math.degrees(math.atan2(c.x, c.y)))


def wedge(a0, a1, r0, r1, z0, z1, m, bevel=.008, top=False):
    """輪に並べる石。外の面のふち（top なら上の面も）を面取り。"""
    bm = bmesh.new()
    v = {(i, j, k): bm.verts.new(P(a, r, z)) for i, a in enumerate((a0, a1)) for j, r in enumerate((r0, r1)) for k, z in enumerate((z0, z1))}
    for q in ([(0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0)], [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)], [(0, 0, 0), (0, 1, 0), (1, 1, 0), (1, 0, 0)],
              [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)], [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)], [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)]):
        bm.faces.new([v[k] for k in q])
    outer, up = {v[i, 1, k] for i in (0, 1) for k in (0, 1)}, {v[i, j, 1] for i in (0, 1) for j in (0, 1)}
    es = [e for e in bm.edges if set(e.verts) <= outer or (top and set(e.verts) <= up)]
    bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=1, affect="EDGES", profile=.5)
    return obj(bm, m, "stone")


def ribbon(pts, w, m, side, fold=.22):
    """ビニールひも1本。真ん中で折れた、うすい帯。w は点ごとの半分の幅。"""
    p = [V(q) for q in pts]
    s, rings = V(side).normalized(), []
    for i, q in enumerate(p):
        t = (p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized()
        u = (s - t * s.dot(t)).normalized()
        n = u.cross(t)
        if n.dot(V((q.x, q.y, .15))) < 0:
            n = -n
        h = w[i] * fold + .002
        rings.append([q - u * w[i], q + n * h, q + u * w[i], q + n * (h - .005)])
    return loft(rings, m, name="himo")


def fall(a, lip, z0, z1, w, reach, cols, tails=(-1, 0, 1)):
    """ふちを越えて落ちる水：1本の太い帯が、途中から細く裂けて、水面に広がる。"""
    s = P(a + 90, 1, 0)
    h = z0 - z1
    zs = z1 + h * random.uniform(.40, .58)
    ribbon([P(a, lip - .055, z0 - .035), P(a, lip - .008, z0 + .010), P(a, lip + .034, z0 - .010), P(a, lip + .052, zs - .015)],
           [w * .7, w, w * 1.05, w * .92], cols[0], s)
    for k, c in zip(tails, cols[1:]):
        d = k * w * (.60 if len(tails) == 3 else .52)
        e = k * w * random.uniform(1.15, 1.6)
        q = reach * random.uniform(.75, 1.15) * (1 if k else 1.25)
        if k == 0:                                                      # まん中はまっすぐ
            ribbon([P(a, lip + .053, zs + .02), P(a, lip + .066, z1 + .016), P(a, lip + .066 + q, z1 + .006)], [w * .36, w * .38, w * .10], c, s)
            continue
        ribbon([P(a, lip + .050 + .003 * (k == 0), zs + .02) + s * d, P(a, lip + .056, z1 + h * .2) + s * d * 1.25, P(a, lip + .066, z1 + .016) + s * (d + e) / 2, P(a, lip + .066 + q, z1 + .006) + s * e],
               [q_ * w * (1 if len(tails) == 3 else 1.35) for q_ in (.36, .40, .36, .10)], c, s)


# ---- 下の池：発泡スチロールの石を2段、上にふち石。真後ろ ±18 度は点検口 ----
G = 18
lathe([(.590, 0), (.590, .028), (.578, .036)], STONE2, 16)
N = 16                                                                  # 石のうしろの下地（目地の色）
rings = []
for i in range(N + 1):
    a = 180 + G + 1 + (360 - 2 * G - 2) * i / N
    rings.append([P(a, .535, .03), P(a, .556, .03), P(a, .556, .228), P(a, .535, .228)])
loft(rings, JOINT, name="shitaji")
A0, SP = 180 + G, 360 - 2 * G
n = 14
b0, b1 = A0 + SP * (n - 1.45) / n, A0 + SP - .5                       # 石が足りなくて、ベニヤでふさいだ所
for row, (z0, z1) in enumerate(((.034, .126), (.133, .226))):
    cuts = [0] + [(i + 1 if row == 0 else i + .55) / n for i in range(n - (row == 0))] + [1]
    for i, (p, q) in enumerate(zip(cuts, cuts[1:])):
        a0, a1 = A0 + SP * p + .5, min(A0 + SP * q - .5, b0 - 1)
        if row == 0 and i == len(cuts) - 2 or row == 1 and i >= len(cuts) - 3:
            continue                                                    # 札を貼るベニヤの場所
        w = wedge(a0, a1, .545, .582 + random.uniform(-.004, .003), z0, z1, STONE2 if (i * 5 + row * 3) % 7 in (0, 3) else STONE, .009)
        if back((P((a0 + a1) / 2, 1, 0))) < 45:
            paint(w, WHITE, lambda c, v: abs(v.z) < .3 and abs(v.dot(V((c.x, c.y, 0)).normalized())) < .5 and back(c) < G + 3)
wedge(b0, b1, .545, .584, .034, .226, WOOD, .004)
for a in (b0 + 2.5, b1 - 2.5):
    for z in (.055, .206):
        r = .584 * math.cos(math.radians((b1 - b0) / 2)) / math.cos(math.radians(a - (b0 + b1) / 2))
        lathe([(.008, -.004), (.008, .003), (.004, .005)], METAL, 4, P(a, r, z), (90, 0, (b0 + b1) / 2))
R = .6 / math.cos(math.radians(11.25))
for i in range(16):
    a = 22.5 * i
    wedge(a - 11.25 + .35, a + 11.25 - .35, .505, R - .0002, .226, .276 + (i * 7 % 5) * .0012, STONE2 if i in (2, 7, 13) else STONE, .010, True)

# 水面：しわのある青いシート
def sheet(r, z, dz, m=POOL, n=16):
    bm = bmesh.new()
    c, prev = bm.verts.new((0, 0, z)), None
    for j, k in enumerate((.42, .72, 1)):
        ring = [bm.verts.new(P(360 / n * (i + .5 * (j % 2)), r * k, z + (random.uniform(-dz, dz) if k < 1 else 0))) for i in range(n)]
        low = ring
        for i in range(n):
            if prev is None:
                bm.faces.new((c, ring[i], ring[(i + 1) % n]))
            else:
                o_ = i if j % 2 else (i + 1) % n
                a, b = (prev[i], prev[(i + 1) % n]), (ring[i], ring[(i + 1) % n])
                if j % 2:
                    bm.faces.new((a[0], b[0], a[1])); bm.faces.new((a[1], b[0], b[1]))
                else:
                    bm.faces.new((a[0], b[1], a[1])); bm.faces.new((a[0], b[0], b[1]))
        prev = ring
    d = [bm.verts.new((v.co.x, v.co.y, z - .012)) for v in prev]
    for i in range(n):
        bm.faces.new((prev[i], d[i], d[(i + 1) % n], prev[(i + 1) % n]))
    bm.faces.new(d)
    return obj(bm, m, "minamo")


sheet(.540, WATER, .005)

# ---- 柱と段。どれも、真後ろだけ塗り残し ----
def bare(o, m, w):
    return paint(o, m, lambda c, v: back(c) < w + 11 * math.sin(c.z * 210))


pillar = lathe([(.150, .19), (.150, .245), (.128, .262), (.100, .275), (.082, .305), (.102, .375), (.070, .455), (.066, .480), (.092, .492), (.092, .512), (.115, .530)], STONE, 12)
paint(pillar, STONE2, lambda c, v: .245 < c.z < .27 or .49 < c.z < .515)
bare(pillar, CARD, 38)
bowl = lathe([(.095, .500), (.200, .512), (.310, .548), (.364, .562), (.384, .584), (.388, .604), (.352, .606), (.335, .560)], STONE, 16)
paint(bowl, STONE2, lambda c, v: .583 < c.z < .60 and math.hypot(c.x, c.y) > .36)
bare(bowl, METAL, 36)
sheet(.343, MID, .003, n=12)
neck = lathe([(.080, .565), (.080, .592), (.052, .612), (.044, .640), (.064, .690), (.038, .745), (.060, .762), (.075, .775)], STONE, 10)
paint(neck, STONE2, lambda c, v: .59 < c.z < .615 or .745 < c.z < .765)
bare(neck, CARD, 34)
dish = lathe([(.070, .765), (.120, .772), (.188, .792), (.205, .822), (.202, .830), (.170, .810), (.150, .792)], STONE, 16)
paint(dish, STONE2, lambda c, v: math.hypot(c.x, c.y) > .17 and v.z < 0)
paint(dish, WHITE, lambda c, v: back(c) < 38)
paint(dish, PINK, lambda c, v: back(c) < 38 and math.hypot(c.x, c.y) > .18)                   # 皿の柄
sheet(.165, TOP, .002, n=8)
lathe([(.050, .79), (.046, .820), (.024, .835), (.034, .850), (.028, .862)], STONE, 8)

# 金だらいの取っ手（真後ろ）
tube(curve([(-.055, .335, .572), (-.055, .398, .562), (0, .405, .535), (.055, .398, .562), (.055, .335, .572)], 2), .008, METAL, 6)

# ---- 水：てっぺんで束ねて裂いた、ビニールひものポンポン ----
for i in range(10):
    a = 360 / 10 * i + random.uniform(-7, 7)
    f, r, s = random.uniform(.88, 1.0), random.uniform(.130, .150), P(a + 90, 1, 0)
    ribbon([P(a, .006, .850), P(a, .020, .850 + .13 * f), P(a, .066, .850 + .172 * f), P(a, .112, .850 + .125 * f), P(a, r + .004, TOP + .008)],
           [.008, .015, .023, .024, .006], (WHITE, PALE, AQUA)[i % 3], s)
for i in range(5):
    a = 72 * i + 20
    ribbon([P(a, .004, .855), P(a, .012, .96), P(a, .034, 1.029 - .006 * (i % 3))], [.008, .014, .004], (WHITE, PALE)[i % 2], P(a + 90, 1, 0))
lathe([(.022, .864), (.028, .872), (.022, .884)], PINK, 8)

for i in range(8):                                                     # 皿から金だらいへ
    a = 45 * i + 22.5 + random.uniform(-4, 4)
    fall(a, .205, .832, MID, random.uniform(.026, .036), .036, ((PALE, WHITE, AQUA, WHITE), (AQUA, PALE, WHITE, PALE), (WHITE, AQUA, PALE, AQUA))[i % 3], (-.85, .85))
for i in range(9):                                                     # 金だらいから池へ
    a = 40 * i + random.uniform(-4, 4)                                  # 真後ろは取っ手と仕掛けなので空ける
    fall(a, .388, .606, WATER, random.uniform(.048, .062), .045, ((AQUA, WHITE, PALE, WHITE), (PALE, AQUA, WHITE, AQUA), (WHITE, PALE, AQUA, PALE))[i % 3])
    k = random.uniform(0, 60)
    loft([[P(a, .468, 0) + V((q * math.cos(t), q * math.sin(t), z)) for j in range(7) for t in [math.radians(360 / 7 * j + k)] for q in [(.062 + .014 * (j % 2)) * g]] for z, g in ((WATER - .006, 1), (WATER + .0045, .95))], PALE, name="hamon")

# ---- 真後ろの点検口 ----
box((0, .33, .034), (.35, .44, .014), WOOD, 0)                          # 底板
for x in (-.160, .160):
    box((x, .545, .128), (.030, .036, .200), WOOD, 0)               # 口のわき柱
box((0, .30, .115), (.05, .05, .17), WOOD, 0)                       # 芯の角材
def reel(x, y, r, h, m, m2):
    """荷造りひもの玉。真ん中の穴からひもを引き出す。"""
    o = lathe([(r * .30, .025), (r * .30, 0), (r, .006), (r, h - .010), (r * .90, h), (r * .32, h), (r * .30, h - .03)], m, 8, (x, y, .040))
    for t in (28, -28):                                                 # 斜めに巻いた筋
        rr = [[], []]
        q = [V((x + (r + .002) * math.cos(b), y + (r + .002) * math.sin(b), .040 + h / 2 + math.sin(b + math.radians(t * 3)) * h * .34)) for b in [math.radians(45 * j + 22.5) for j in range(8)]]
        bm = bmesh.new()
        c = V((x, y, 0))
        vs = [[bm.verts.new(p + V((0, 0, e)) - (V((p.x, p.y, 0)) - c).normalized() * g) for p in q] for e, g in ((-.007, .006), (0, -.002), (.007, .006))]
        for A, B in ((0, 1), (1, 2), (2, 0)):
            for j in range(8):
                bm.faces.new((vs[A][j], vs[A][(j + 1) % 8], vs[B][(j + 1) % 8], vs[B][j]))
        obj(bm, m2, "maki")
    return o
reel(-.066, .472, .064, .105, AQUA, WHITE)
reel(.072, .462, .064, .105, WHITE, PALE)
tube(curve([(-.066, .472, .11), (-.064, .468, .165), (-.03, .42, .180), (-.012, .33, .196)], 2), .007, AQUA, 5)
tube(curve([(.072, .462, .11), (.070, .458, .165), (.04, .40, .180), (.012, .33, .196)], 2), .007, WHITE, 5)
# 水面から出て、柱の後ろを上がり、金だらいへ入る束
for x, m in ((-.011, AQUA), (.011, WHITE)):
    tube([(x, .30, WATER - .02), (x, .20, WATER + .035), (x, .160, .262), (x, .100, .305), (x, .112, .375), (x, .082, .455), (x, .092, .498), (x, .16, .518)], .010, m, 5)
for z, y, w in ((.350, .104, .15), (.462, .078, .11)):                 # 束を柱に留めるテープ
    box((0, y + .014, z), (w * .45, .006, .034), TAPE, 0)
    for s in (-1, 1):
        box((s * w * .34, y + .002, z), (w * .34, .006, .034), TAPE, 0, (0, 0, -s * 38))
# 点検口のふた：石の絵を塗った布を巻き上げて、洗濯ばさみで留めた
tube([(-.172, .571, .207), (-.06, .574, .203), (.06, .574, .206), (.172, .571, .202)], [.019, .021, .020, .019], STONE, 8)
for x in (-.10, .10):
    tube([(x * .55, .576, .2045), (x * .55 + .012, .576, .2045)], .0225, STONE2, 8)
    for s in (-1, 1):
        box((x, .5865 + s * .006, .232), (.026, .009, .110), PINK, 0, (-s * 5, 0, 0))
    box((x, .5865, .236), (.026, .014, .010), METAL, 0)

fuda(P((b0 + b1) / 2, .57, 0).x, .130, "ushiro")
save(HERE, "fountain")
