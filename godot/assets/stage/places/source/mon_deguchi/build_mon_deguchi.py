"""会社の車の出口の門：動かない所。  python dougu/bl.py mon_deguchi/build_mon_deguchi.py
-Y が会社の中、+Y が道。扉は x = ±4.04・y = 0 の軸で、道の側へ開く。"""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "hei_a"))
from hei_buhin import *                                               # noqa: E402,F403

start()
C = colors()
RED, GOLD, HI = mat("red", "#A83A2B"), mat("gold", "#D8A03A", .5), mat("hi", "#FFE9B0", .4, emit=2.2)
INK, YEL, ORG, WHI = mat("ink", "#2C3540", .6), mat("duck", "#EFC03A", .5), mat("bill", "#DE7430", .5), mat("white", "#EFEADB")
R = random.Random(11)


# ---- 塀（hei_a と同じ積み方）
def hei(x0, x1, kake={}):
    box(((x0 + x1) / 2, 0, 1.445), (x1 - x0, CORE * 2, 2.89), C["me"], 0, name="shin")
    box(((x0 + x1) / 2, 0, .03), (x1 - x0, .37, .06), C["cap"], 0, name="ne")
    for s in (-1, 1):
        for r in range(11):
            z, x, n = Z0 + r * H, x0 - (W / 2 if r % 2 else 0), 0
            while x < x1 - .02:
                a, b = max(x, x0), min(x + W, x1)
                if b - a > .05:
                    m = (C["t"] if R.random() < .72 else C["u"]) if r < 3 else C[R.choices("abc", (6, 3, 2))[0]]
                    block(a, b, z, z + H, s, m, 0 if r < 3 else R.uniform(-.007, .008), kake.get((s, r, n)))
                x += W
                n += 1
        for i in range(3):                                            # 塗りのはげ
            x, z, q = x0 + .5 + (x1 - x0 - 1) * (i + R.random()) / 3, R.choice((.125, .235, .365, .61, .735)), R.uniform(.06, .13)
            x = x0 + round((x - x0) / .25) * .25 + .125
            prism([(q * R.uniform(.55, 1.2) * math.cos(t * .9), .048 * R.uniform(.5, 1.1) * math.sin(t * .9)) for t in range(7)], .02, C["b"], (x, s * (FACE - .003), z), name="hage")
    k = 4 if x1 - x0 > 3.3 else 3
    e = [x0] + [x0 + (x1 - x0) * i / k + R.uniform(-.08, .08) for i in range(1, k)] + [x1]
    for a, b in zip(e, e[1:]):                                        # 笠木
        t = R.uniform(-.006, .006)
        pr = [(-.185, 2.795), (.185, 2.795), (.20, 2.825), (.20, 2.865), (.05, 2.935 + t), (-.05, 2.935 + t), (-.20, 2.865), (-.20, 2.825)]
        loft([[(a + (.008 if a > x0 else 0), y, z) for y, z in pr], [(b - (.008 if b < x1 else 0), y, z) for y, z in pr]], C["cap"], name="kasagi")
    for s in (-1, 1):                                                 # 水抜き
        soft(lathe([(.035, .10), (.035, .195), (.024, .195), (.024, .15)], C["cap"], 8, ((x0 + x1) / 2 + .3 * s, 0, .30), (90 if s < 0 else -90, 0, 0), name="mizu"))


hei(-7.85, -4.40, {(-1, 7, 5): (0, .10), (1, 5, 2): (3, .10), (-1, 4, 2): (2, .09)})
hei(4.40, 7.67, {(-1, 9, 3): (2, .10), (1, 7, 1): (1, .10), (1, 3, 4): (0, .08)})


# ---- 門柱：道の側の内角（x 3.98〜4.11、y > -0.07）を欠いた L 字の石を積む
def ell(s, g, x0=3.98, x1=4.40, y=.25, c=.03):
    p = [(x0 + g, -y + g + c), (x0 + g + c, -y + g), (x1 - g - c, -y + g), (x1 - g, -y + g + c), (x1 - g, y - g - c), (x1 - g - c, y - g),
         (4.11 + g + c, y - g), (4.11 + g, y - g - c), (4.11 + g, -.07 - g), (x0 + g, -.07 - g)]
    return [(s * a, b) for a, b in p]


def ishi(s, z0, z1, m, g=0.0, **k):
    b = .014
    loft([[(x, y, z) for x, y in ell(s, g + e, **k)] for z, e in ((z0, b), (z0 + b, 0), (z1 - b, 0), (z1, b))], m, name="hashira")


for s in (-1, 1):
    ishi(s, 0, .12, C["cap"])
    dan = [(.12, .46, "u"), (.46, .80, "t"), (.80, 1.24, "a"), (1.24, 1.66, "c"), (1.66, 2.10, "a"), (2.10, 2.52, "c" if s > 0 else "b")]
    for i, (a, b, m) in enumerate(dan):
        ishi(s, a, b, C[m], .012 if i % 2 else .004)
    # 笠石は内側へ出さない。扉の上端（2.45）より上なので欠きは要らない
    box((s * 4.19, 0, 2.575), (.42, .50, .11), C["cap"], .02, name="kasa")
    box((s * 4.21, 0, 2.70), (.46, .58, .14), C["a"], .025, name="kasa")
    box((s * 4.21, 0, 2.84), (.46, .64, .14), C["cap"], .035, name="kasa")
    for z in (.39, 2.20):                                             # 蝶番の受け
        for d in (-.105, .105):
            box((s * 4.10, 0, z + d), (.20, .06, .04), INK, .006, name="uke")
        box((s * 4.13, 0, z), (.05, .10, .30), INK, .008, name="uke")
        lathe([(.018, -.13), (.018, .14)], INK, 6, (s * 4.04, 0, z), name="jiku")
    for y in (-1, 1):                                                 # 反射板
        lathe([(.075, 0), (.075, .018), (.055, .026)], GOLD, 10, (s * 4.26, y * .238, 1.45), (90 if y < 0 else -90, 0, 0), name="hansha")
        lathe([(.052, .02), (.052, .034), (.02, .044)], RED, 10, (s * 4.26, y * .238, 1.45), (90 if y < 0 else -90, 0, 0), name="hansha")

# ぶつけた角の、塗りなおし（会社の側）
prism([(-.09, -.09), (.06, -.12), (.10, -.02), (.07, .09), (-.04, .11), (-.10, .04)], .02, C["b"], (-4.28, -.247, 1.02), name="nuri")

# ---- アーチ
XE = 3.985
q = lambda x: 1 - (x / 4.0) ** 2
zb = lambda x: 3.80 + .24 * q(x)
zt = lambda x: 4.26 + .28 * q(x)


def obi(a, b, m, y, dz0, dz1, k, name, f0=None, f1=None):
    """アーチに沿う帯。y は半分の厚み、下のふちから dz0、上のふちから dz1"""
    f0, f1 = f0 or zb, f1 or zt
    rs = []
    for i in range(k + 1):
        x = a + (b - a) * i / k
        rs.append([(x, -y, f0(x) + dz0), (x, y, f0(x) + dz0), (x, y, f1(x) + dz1), (x, -y, f1(x) + dz1)])
    return loft(rs, m, name=name)


obi(-XE, XE, INK, .045, .01, -.01, 20, "hone")
e = [-3.97 + 7.94 * i / 8 for i in range(9)]
for i, (a, b) in enumerate(zip(e, e[1:])):
    obi(a + .007, b - .007, C["t"] if i == 7 else RED, .075, .03, -.03, 3, "aka")
obi(-XE, XE, GOLD, .11, -.02, .04, 20, "fuchi", zb, zb)
obi(-XE, XE, GOLD, .11, -.04, .02, 20, "fuchi", zt, zt)

xs = [1.06 + .39 * i for i in range(8)]
KIRE = {(-1, 1, 3, 0), (1, 1, 5, 1), (-1, -1, 6, 1)}                    # 切れた電球（面、左右、番号、上下）
for y in (-1, 1):
    for s in (-1, 1):
        for i, x in enumerate(xs):
            for j in (0, 1):
                if i % 2 != j and i not in (0, 7):                     # 上下に互いちがい（両はしは2つ）
                    continue
                z = (zb(x) + .115) if j == 0 else (zt(x) - .115)
                lathe([(.05, .07), (.034, .10)], GOLD, 6, (s * x, 0, z), (90 if y < 0 else -90, 0, 0), name="ukezara")
                on = (y, s, i, j) not in KIRE
                lathe([(.026, .095), (.060, .135), (.054, .175), (.022, .20)], HI if on else INK, 6, (s * x, 0, z), (90 if y < 0 else -90, 0, 0), name="hi" if on else "kire")

for s in (-1, 1):                                                     # 足
    for y in (-.19, .19):
        box((s * 4.03, y, 3.50), (.075, .06, 1.20), INK, .008, name="ashi")
        box((s * 4.09, y, 2.925), (.20, .13, .03), INK, .006, name="ashi")
        lathe([(.022, 0), (.014, .02)], GOLD, 6, (s * 4.14, y, 2.938), name="byou")
    for z in (3.66, 4.06):
        box((s * 4.03, 0, z), (.06, .36, .06), INK, .006, name="ashi")
    tube([(s * 4.03, -.18, 3.04), (s * 4.03, .18, 3.62)], .014, INK, 5, "ashi")
    tube([(s * 4.03, .18, 3.04), (s * 4.03, -.18, 3.62)], .014, INK, 5, "ashi")
    lathe([(.055, 0), (.075, .04), (.075, .075), (.03, .13)], GOLD, 8, (s * 4.03, -.19, 4.09), name="nigiri")
    lathe([(.055, 0), (.075, .04), (.075, .075), (.03, .13)], GOLD, 8, (s * 4.03, .19, 4.09), name="nigiri")
    box((s * 4.02, 0, 4.03), (.07, .15, .50), INK, .01, name="ashi")

# 控えの棒（左だけ）
tube([(-4.04, 0, 4.22), (-5.35, 0, 2.97)], .024, INK, 6, "hikae")
box((-5.36, 0, 2.945), (.22, .20, .03), INK, .006, name="hikae")

# 電気の線とスイッチの箱（左の門柱、会社の側）
tube([(-4.05, -.07, 3.86), (-4.07, -.236, 3.70), (-4.07, -.236, 3.04), (-4.11, -.345, 2.90), (-4.11, -.345, 2.76), (-4.20, -.305, 2.62), (-4.29, -.262, 2.44), (-4.29, -.262, 1.95)], .014, INK, 5, "sen")
box((-4.29, -.285, 1.86), (.17, .10, .24), C["t"], .012, name="hako")
box((-4.29, -.345, 1.87), (.035, .05, .09), RED, .006, rot=(-24, 0, 0), name="hako")
box((-4.29, -.26, 2.28), (.07, .035, .03), GOLD, 0, name="hako")

# ---- 撮影機の印（両面同じ。レンズは -X を向く）
mae_cam = set(bpy.data.objects)
box((0, 0, 4.03), (.62, .30, .08), INK, .012, name="cam")
box((.06, 0, 4.29), (.70, .36, .46), WHI, .045, name="cam")
for y in (-1, 1):                                                     # 横腹のふたと、ハンドル
    lathe([(.155, .17), (.155, .20), (.135, .21)], C["t"], 12, (.12, 0, 4.30), (90 if y < 0 else -90, 0, 0), name="cam")
    lathe([(.05, .20), (.05, .235)], GOLD, 8, (.12, 0, 4.30), (90 if y < 0 else -90, 0, 0), name="cam")
    box((.19, y * .235, 4.235), (.20, .025, .045), GOLD, .006, rot=(0, 43, 0), name="cam")
    lathe([(.028, .22), (.028, .31)], RED, 6, (.258, 0, 4.17), (90 if y < 0 else -90, 0, 0), name="cam")
    box((-.20, y * .185, 4.29), (.07, .02, .34), RED, .006, name="cam")
lathe([(.13, .28), (.13, .40), (.105, .40), (.105, .50), (.12, .50), (.21, .68), (.19, .68), (.09, .52)], INK, 10, (0, 0, 4.31), (0, -90, 0), name="cam")
lathe([(.088, .50), (.06, .545), (.01, .555)], C["t"], 10, (0, 0, 4.31), (0, -90, 0), name="cam")


def makiwaku(x, z, r, m, rot):
    d = lathe([(r - .02, -.055), (r, -.035), (r, .035), (r - .02, .055)], m, 16, (0, 0, 0), (90, 0, 0), name="cam")
    cut(d, *[lathe([(r * .235, -.2), (r * .235, .2)], INK, 7, (math.cos(a) * r * .59, 0, math.sin(a) * r * .59), (90, 0, 0)) for a in [i * math.tau / 5 for i in range(5)]])
    move(d, (x, 0, z), (0, rot, 0))
    lathe([(.05, -.10), (.05, .10)], RED, 8, (x, 0, z), (90, 0, 0), name="cam")
    return d


makiwaku(-.16, 4.71, .215, GOLD, 8)
makiwaku(.27, 4.685, .195, GOLD, 30)
box((-.16, 0, 4.60), (.05, .07, .22), INK, .006, name="cam")
box((.27, 0, 4.60), (.05, .07, .18), INK, .006, name="cam")

for o in set(bpy.data.objects) - mae_cam:
    move(o, (0, 0, -.145), about=(0, 0, 3.99), scale=(1.3, 1.2, 1.3))

# ---- 左の門柱：石の玉
box((-4.27, 0, 2.935), (.34, .32, .07), C["c"], .015, name="tama")
lathe([(.145, 2.965), (.15, 3.0), (.085, 3.05), (.08, 3.14), (.13, 3.19)], C["c"], 10, (-4.27, 0, 0), name="tama")
b = ball((-4.285, 0, 3.40), .25, C["a"], 2, name="tama")
paint(b, C["c"], lambda c, n: n.z > .55)
paint(b, C["b"], lambda c, n: n.z < -.45)

# ---- 右の門柱：ゴムのあひる。原点は底のまん中、前は -Y
AT, YAW, DS = V((4.56, -.02, 2.925)), -20, 1.14
before = set(bpy.data.objects)
N = 16
prof = [(.00, .20, -.27, .27, 0), (.03, .29, -.36, .36, 0), (.13, .345, -.42, .42, .01), (.25, .35, -.42, .46, .04), (.36, .315, -.37, .51, .11), (.45, .25, -.29, .55, .20), (.51, .17, -.22, .44, .20), (.54, .08, -.16, .16, .05)]
rs = []
for z, rx, f, bk, up in prof:
    ring = []
    for i in range(N):
        a = math.tau * (i + .5) / N
        x, y = math.cos(a), math.sin(a)
        pinch = 1 - .55 * max(0, y) ** 2 * min(1, z / .36)              # 尾へ細く
        yy = y * (bk if y > 0 else -f)
        ring.append((x * rx * pinch, yy, z + up * max(0, y) ** 3))
    rs.append(ring)
body = loft(rs, YEL, name="ahiru")
paint(body, GOLD, lambda c, n: c.z < .085)
HC = V((0, -.13, .74))
ball(HC, .255, YEL, 2, (1, 1, .97), name="ahiru")
for s in (-1, 1):
    # 羽：胴の面に沿わせた、先が3つに割れた形
    HA = [(-.23, .30), (-.17, .17), (.02, .12), (.17, .16), (.24, .215), (.20, .25), (.31, .29), (.24, .325), (.32, .40), (.12, .405), (-.12, .385)]
    bm = bmesh.new()
    wr = []
    for k, h in ((1.0, -.01), (.99, .05), (.72, .085)):
        w = []
        for y, z in HA:
            y, z = .03 + (y - .03) * k, .28 + (z - .28) * k
            ok, at, _, _ = body.ray_cast(V((s * 2, y, z)), V((-s, 0, 0)))
            assert ok
            w.append(bm.verts.new((at.x + s * (h + max(0, y - .08) * .22), y, z)))
        wr.append(w)
    for a, b in zip(wr, wr[1:]):
        for i in range(len(HA)):
            j = (i + 1) % len(HA)
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(wr[0])
    bm.faces.new(wr[2])
    obj(bm, YEL, "ahiru")
    e = V((s * .125, -.330, .80))
    d = (e - HC).normalized()
    rz, rx = math.degrees(math.atan2(d.x, -d.y)), 90 - math.degrees(math.asin(d.z))
    pos = HC + d * .238
    lathe([(.082, -.02), (.082, .016), (.066, .028)], INK, 10, pos, (rx, 0, rz), name="ahiru")
    lathe([(.070, .0), (.070, .034), (.045, .046)], WHI, 10, pos, (rx, 0, rz), name="ahiru")
    m = Euler((math.radians(rx), 0, math.radians(rz))).to_matrix()
    lathe([(.030, .03), (.030, .054), (.018, .060)], INK, 7, pos + m @ V((-s * .012, .012 if s < 0 else -.014, 0)), (rx, 0, rz), name="ahiru")
# くちばし：上と下。先が反る
up = [(.0, .155, .055, 0), (.10, .150, .045, -.006), (.19, .125, .030, .004), (.245, .07, .016, .018)]
loft([[(x * w, -.335 - y, .70 + dz + z) for x, z in ((-1, 0), (-.6, h), (0, h * 1.25), (.6, h), (1, 0), (.55, -.016), (-.55, -.016))] for y, w, h, dz in up], ORG, name="ahiru")
loft([[(x * w * .85, -.325 - y * .82, .655 - y * .22 + z) for x, z in ((-1, .014), (1, .014), (.6, -h * .8), (-.6, -h * .8))] for y, w, h, _ in up], ORG, name="ahiru")
box((0, -.36, .677), (.22, .10, .05), RED, 0, name="ahiru")
# 背中の空気栓と、穴をふさいだ × の当て（道の側から見える）
lathe([(.055, 0), (.055, .02), (.03, .03), (.03, .06), (.045, .065), (.045, .085)], C["t"], 8, (.0, .20, .475), (-14, 0, 0), name="ahiru")
ok, at, nn, _ = body.ray_cast(V((-.06, 2, .21)), V((0, -1, 0)))
kao = V((-.17, 1, .10)).normalized().to_track_quat("-Y", "Z").to_euler()
for r in (45, -45):
    o = box((0, 0, 0), (.30, .05, .06), WHI, 0, rot=(0, r, 0), name="ahiru")
    move(o, at, tuple(math.degrees(k) for k in kao))
duck = [o for o in bpy.data.objects if o not in before]
for o in duck:
    move(o, AT, (0, 3, YAW), scale=(DS, DS, DS))
# 笠石と塀の笠木の段差をうめる、角材2本
for y in (-.13, .13):
    box((4.62, y, 2.94), (.70, .09, .05), C["c"], .008, rot=(0, 2, 0), name="ahiru_dai")
# 綱：胴をひと回りして、アーチの足へ
wa = []
for i in range(17):
    d = V((math.cos(i * math.tau / 16), math.sin(i * math.tau / 16), 0))
    z = 3.27 + .015 * math.sin(i * math.tau / 8)
    best = None
    for o in duck:                                                    # 羽の上も通る
        ok, at, _, _ = o.ray_cast(V((AT.x, AT.y, z)) + d * 2, -d)
        if ok and (best is None or (at - AT).dot(d) > (best - AT).dot(d)):
            best = at
    wa.append(best + d * .012)
tube(wa, .022, WHI, 5, "tsuna")
for y in (-.19, .19):
    k = min(wa, key=lambda p: (p - V((4.03, y, 3.27))).length)
    tube([k, V((4.03, y, 3.30))], .018, WHI, 5, "tsuna")
    box((4.03, y, 3.30), (.092, .078, .07), WHI, .01, name="tsuna")
print("あひるの内側のはし", min(v.co.x for o in duck for v in o.data.vertices))

bad = [(o.name, tuple(round(k, 3) for k in v.co)) for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices if abs(v.co.x) < 3.979 and v.co.z < 3.7]
print("空ける所に出た点", len(bad), bad[:6])
save(HERE, "mon_deguchi")
