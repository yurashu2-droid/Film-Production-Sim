import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from kyoutsuu import *
start()
BODY, SHADE, BLUE = mat("body", "#E9E4D2"), mat("shade", "#BDB9A8"), mat("ao", "#4E777C")
DARK, STEEL, RUST = mat("dark", "#2F333C"), mat("steel", "#8D979E", .45), mat("sabi", "#A5602F")
RED, RED2, FUR = mat("aka", "#B8322F"), mat("aka2", "#8F2530"), mat("kegawa", "#FAF6E8")
GOLD, FOAM, FOAM2 = mat("kin", "#E0A530", .4), mat("awa", "#FFFFFF"), mat("awa2", "#CBE6F0")


def rr(w, d, z, c=.05, y0=0):
    """角の丸い四角の輪（16 点。辺のまん中 4 点 + 角）。"""
    p = []
    for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        a, b = (sx * w, sy * (d - c)), (sx * (w - c), sy * d)
        q = [a, (sx * (w - c * .3), sy * (d - c * .3)), b]
        if sx * sy < 0:
            q.reverse()
        p += q
        if sy == 1 and sx == 1:
            p.append((0, d))
        elif sx == -1 and sy == 1:
            p.append((-w, 0))
        elif sx == -1:
            p.append((0, -d))
        else:
            p.append((w, 0))
    return [(x, y + y0, z) for x, y in p]


def circ(r, z, y0, ref):
    out = []
    for x, y, _ in ref:
        a = math.atan2(y - y0, x)
        out.append((r * math.cos(a), y0 + r * math.sin(a), z))
    return out


ref = rr(.29, .27, 0)
HY = -.05
body = loft([rr(.275, .255, .05), rr(.275, .255, .11), rr(.29, .27, .12), rr(.29, .27, .13), rr(.295, .275, .46), rr(.29, .27, .80), rr(.29, .27, .815), rr(.30, .28, .82), rr(.30, .28, .885), rr(.28, .26, .905),
             circ(.215, .905, HY, ref), circ(.20, .885, HY, ref), circ(.19, .60, HY, ref)], BODY, name="dou")
paint(body, SHADE, lambda c, n: c.z < .125 or .80 < c.z < .819)
paint(body, STEEL, lambda c, n: c.z < .9 and c.z > .55 and math.hypot(c.x, c.y - HY) < .212)
paint(body, BLUE, lambda c, n: .82 < c.z < .884 and abs(n.z) < .3 and c.y < -.2)
# 操作の台（後ろ）とつまみ、二つ折りのふた
box((0, .215, .935), (.56, .11, .08), BLUE, .015, name="dai")
for x, s in ((-.19, .034), (-.08, .034)):
    lathe([(s, 0), (s, .012), (s * .75, .03)], FUR, 8, (x, .165, .94), (90, 0, 0), name="tsumami")
    box((x + .004, .133, .95), (.008, .006, .03), RED, 0, (0, 25, 0))
box((.12, .158, .94), (.20, .012, .035), DARK, 0)
for i in range(3):
    box((.06 + i * .06, .150, .94), (.03, .008, .02), (FOAM2, GOLD, FOAM2)[i], 0)
# ふた：台のうしろのちょうつがいから立つ。前の半分は手前へ折れて垂れる
box((0, .265, 1.085), (.50, .022, .23), BODY, .008, (-6, 0, 0), name="futa")
box((0, .238, 1.100), (.49, .020, .185), SHADE, .008, (-13, 0, 0), name="futa2")
soft(tube([(-.24, .268, 1.186), (.24, .268, 1.186)], .014, STEEL, 6))
box((0, .213, 1.045), (.13, .018, .024), BLUE, 0, (-13, 0, 0))
for x in (-.17, .17):
    box((x, .272, .97), (.06, .03, .035), STEEL, 0)
# 足：3本はゴム足、右手前だけ取れて本をかませてある
for x, y in ((-.22, -.2), (-.22, .2), (.22, .2)):
    lathe([(.035, 0), (.03, .055)], DARK, 8, (x, y, 0), name="ashi")
box((.21, -.20, .014), (.16, .13, .028), RED, 0, (0, 0, 8))
box((.215, -.195, .040), (.14, .12, .026), GOLD, 0, (0, 0, -9))
# 前の板の継ぎ目・さび・へこみの当て
box((0, -.268, .20), (.46, .012, .010), SHADE, 0)
prism([(-.27, .13), (-.12, .13), (-.15, .16), (-.17, .155), (-.20, .20), (-.235, .185), (-.27, .25)], .006, RUST, (0, -.273, 0))
prism([(-.10, .13), (.06, .13), (.03, .16), (-.02, .148), (-.05, .175)], .006, RUST, (.17, -.271, 0))
# 横と後ろ：取っ手の穴、裏の板とねじ、排水のホース
for s in (-1, 1):
    box((s * .293, .02, .62), (.012, .16, .05), DARK, 0)
box((0, .276, .47), (.44, .014, .54), SHADE, 0, name="ura")
for x in (-.19, .19):
    for z in (.24, .70):
        lathe([(.012, 0), (.008, .008)], STEEL, 5, (x, .282, z), (-90, 0, 0))
for i in range(4):
    box((0, .285, .55 + i * .035), (.22, .008, .012), DARK, 0)
hp = curve([(.12, .27, .25), (.13, .318, .22), (.22, .315, .32), (.295, .285, .42), (.302, .20, .30), (.301, .10, .10), (.298, -.02, .024)], 3)
tube(hp, [.018 if i % 2 else .0145 for i in range(len(hp))], STEEL, 5, "hoosu")
lathe([(.03, 0), (.03, .02)], DARK, 8, (.12, .276, .25), (-90, 0, 0))
# 王様のマント：中から前へあふれて、すそが垂れている
prof = curve([(-.02, .74), (-.07, .885), (-.15, .945), (-.24, .945), (-.300, .90), (-.312, .78), (-.306, .60), (-.312, .42), (-.306, .27)], 6)
LX, RX = -.245, .070


def cloth(u, v):
    k = v * (len(prof) - 1)
    i = min(int(k), len(prof) - 2)
    y, z = prof[i].lerp(prof[i + 1], k - i)
    w = min(1, max(0, (v - .25) / .4))
    x = LX + (RX - LX) * (.5 + (u - .5) * (.80 + .32 * w)) + .025 * w * v
    fold = math.cos(u * 10 * math.pi) * (.004 + .013 * w)
    if v < .45:
        z += fold * (1 - w) * 1.5
    return (x, y + fold * w - .004, z - (.05 * u + .02 * math.sin(u * 7)) * w * v)


def th(u, v):
    return .034 if v > .84 or u > .95 else .014


sheet(cloth, 10, 13, th, lambda i, j: FUR if j >= 11 or i == 9 else (RED if i % 2 else RED2), "manto")


def spot(u, v, s=1.0):
    e = 1e-3
    p = V(cloth(u, v))
    n = (V(cloth(u + e, v)) - V(cloth(u - e, v))).cross(V(cloth(u, v + e)) - V(cloth(u, v - e))).normalized()
    if n.y > 0 or (v < .4 and n.z < 0):
        n = -n
    n = V((0, -1, 0)) if v > .4 else n
    prism([(-.004 * s, .017 * s), (.004 * s, .017 * s), (.010 * s, -.010 * s), (0, -.018 * s), (-.010 * s, -.010 * s)], .012, DARK, p + n * .018,
          (0, 0, 0) if v > .4 else (-60, 0, 0), name="kuroten")


for i in range(5):
    spot(.09 + i * .195, .935)
for v in (.80, .70, .60, .50):
    spot(.95, v)
# えりと金のとめ具（ふちにひっかかっている）
fur = curve([(-.20, -.02, .885), (-.12, .055, .93), (.0, .075, .945), (.11, .03, .93), (.155, -.07, .925), (.135, -.15, .92)], 3)
tube(fur, [.030 + .009 * (i % 2) for i in range(len(fur))], FUR, 5, "eri")
for i in (3, 9, 12, 14):
    q = fur[i]
    box(q + V((0, -.012, .031)), (.014, .026, .016), DARK, 0)
lathe([(.032, 0), (.034, .012), (.018, .022)], GOLD, 8, (.135, -.160, .935), (35, 0, 0), name="tomegu")
ball((.135, -.173, .953), .012, RED, 1)
# 泡：中からもりあがり、右のふちを越えて前へ流れ、床にもたまる
A = [(.07, -.02, .93, .085, 0), (-.05, -.0, .92, .075, 1), (.0, .02, .985, .062, 0), (.15, -.0, .93, .06, 0), (.10, -.10, .95, .06, 1), (-.14, -.03, .925, .055, 0),
     (.20, -.10, .925, .05, 0), (.23, -.18, .915, .052, 0), (.235, -.265, .895, .045, 1), (.215, -.285, .83, .038, 0), (.245, -.283, .775, .028, 0), (.223, -.284, .725, .018, 1),
     (-.24, .03, .92, .04, 1), (.04, .03, 1.03, .030, 1)]
for i, (x, y, z, r, k) in enumerate(A):
    ball((x, y, z), r, FOAM2 if k else FOAM, 2 if r > .0605 else 1, (1, 1, .85), (i * 31, i * 17, i * 47), "awa")
for i, (x, y, r, k) in enumerate([(-.24, -.285, .042, 0), (-.17, -.30, .034, 1), (-.275, -.235, .028, 0)]):
    ball((x, y, r * .55), r, FOAM2 if k else FOAM, 1, (1, 1, .55), (0, 0, i * 40), "awa")
ticket((.192, -.2785, .60), (0, -1, 0), -7)
save(HERE, "sodai_sentaku")
