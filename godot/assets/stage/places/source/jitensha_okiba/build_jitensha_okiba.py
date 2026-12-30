"""自転車置き場。原点は床のまん中、正面 -Y。4台分のうち3台＋「車輪だけ残った」1台分"""
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *

start()
TETSU, GIN = mat("tetsu", "#2F4650", .55), mat("gin", "#AEB6B8", .45)
GOMU, KAWA = mat("gomu", "#2A2C33"), mat("kawa", "#6A4632")
NAMI, NAMI2 = mat("nami", "#7FAF9C", .6), mat("nami_usui", "#D9CFA8", .6)
KI = mat("ki", "#B98350")
AKA, AO, MIDORI, KIN = mat("aka", "#B8432F"), mat("ao", "#2F6A96"), mat("midori", "#7D9455"), mat("kiiro", "#E3B14A")
SHIRO, KUMA = mat("shiro", "#EFE7D2"), mat("momo", "#D98C7A")
BLK = GOMU


def torus(R, r, m, n=18, k=5, c=(0, 0, 0), a0=0, a1=360, sq=1):
    """x を軸にした輪（a0〜a1 度。0 = +Y、90 = +Z）"""
    bm = bmesh.new()
    full = a1 - a0 >= 360
    rs = []
    for i in range(n if full else n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        rs.append([bm.verts.new((r * sq * math.cos(2 * math.pi * (j + .5) / k), (R + r * math.sin(2 * math.pi * (j + .5) / k)) * math.cos(a), (R + r * math.sin(2 * math.pi * (j + .5) / k)) * math.sin(a))) for j in range(k)])
    for i in range(n):
        a, b = rs[i], rs[(i + 1) % len(rs)]
        for j in range(k):
            bm.faces.new((a[j], a[(j + 1) % k], b[(j + 1) % k], b[j]))
    if not full:
        bm.faces.new(rs[0]); bm.faces.new(rs[-1])
    return obj(bm, m, "wa", c)


def wheel(c, RR=.325):
    o = [torus(RR - .02, .022, GOMU, 18, 6, c), torus(RR - .047, .012, GIN, 18, 4, c)]
    for i in range(5):
        a = math.radians(36 * i + 9)
        d = V((0, math.cos(a), math.sin(a))) * (RR - .045)
        o.append(tube([V(c) - d, V(c) + d], .0045, GIN, 3))
    o.append(lathe([(.028, -.045), (.028, .045)], GIN, 7, c, (0, 90, 0)))
    return o


def bike(at, yaw, lean, col, style):
    """前が +Y。車輪の中心は y = ±.53"""
    o = []
    T = lambda p, r, m=col, n=6, k=None: o.append(tube(curve(p, k) if k else p, r, m, n))
    F, B, H = (0, .53, .325), (0, -.53, .325), .325
    o += wheel(F) + wheel(B)
    bb, st, hd = (0, -.08, .30), (0, -.27, .74), (0, .33, .82)
    if style == "mama":                                               # またぎやすい、垂れた骨
        T([(0, .37, .70), (0, .22, .44), (0, .02, .31), bb], .024, k=2)
        T([(0, .355, .76), (0, .20, .55), (0, -.0, .42), (0, -.155, .47)], .017, k=2)
    else:
        T([(0, .37, .66), bb], .022)
        T([(0, .345, .76), (0, -.245, .68)], .020)
    T([bb, st], .020)
    for s in (-1, 1):
        T([(.02 * s, -.10, .30), (.055 * s, B[1], H)], .011, n=5)
        T([(.02 * s, -.235, .66), (.055 * s, B[1], H)], .010, n=5)
        T([(.03 * s, .395, .60), (.055 * s, F[1] - .03, .42), (.055 * s, F[1], H)], .013, n=5)
    T([(0, .405, .58), hd], .026)
    T([hd, (0, .31, .93)], .014, GIN)
    # ハンドル
    w = .27
    T([(-w, .06, .97), (-w * .9, .20, .985), (-w * .45, .31, .94), (0, .33, .92), (w * .45, .31, .94), (w * .9, .20, .985), (w, .06, .97)], .012, GIN, 5, 2)
    for s in (-1, 1):
        T([(w * s, .10, .975), (w * s * 1.01, .0, .965)], .020, BLK)
    # サドル
    T([st, (0, -.285, .82)], .013, GIN)
    sd = loft([[(-.012, y0, z) for y0, z in ((-.10, .80), (-.10, .835))] and [(x * wd, y, z) for x, z in ((-1, .825), (-.6, .858), (.6, .858), (1, .825), (.5, .80), (-.5, .80))] for y, wd in ((-.40, .085), (-.36, .105), (-.26, .075), (-.15, .035), (-.11, .022))], KAWA, name="sadoru")
    o.append(sd)
    # 泥よけ・荷台・チェーンの覆い・ペダル・スタンド・ライト
    o.append(torus(.352, .012, col if style == "mama" else GIN, 9, 4, B, 20, 205, 3))
    o.append(torus(.352, .012, col if style == "mama" else GIN, 7, 4, F, 45, 190, 3))
    for x in (-.07, .07, 0):
        T([(x, -.32, .70), (x, -.80, .70)], .009, GIN, 4)
    for y in (-.36, -.56, -.78):
        o.append(box((0, y, .70), (.16, .018, .018), GIN, 0))
    for s in (-1, 1):
        T([(.065 * s, -.62, .70), (.058 * s, B[1], H)], .008, GIN, 4)
    o.append(prism([(-.60, .27), (-.12, .20), (.0, .22), (.03, .30), (-.02, .38), (-.14, .40), (-.60, .37), (-.63, .32)], .022, SHIRO if style == "mama" else GIN, (0, 0, 0)))
    move(o[-1], rot=(0, 0, 90)); move(o[-1], loc=(.055, 0, 0))
    T([(-.108, -.08, .30), (.108, -.08, .30)], .012, GIN)
    for s in (-1, 1):
        x = .1 * s
        T([(x, -.08, .30), (x, -.08 + .13 * s, .30 - .09 * s)], .010, GIN, 4)
        o.append(box((x + .05 * s, -.08 + .13 * s, .30 - .09 * s), (.09, .07, .025), BLK, 0))
    T([(-.055, -.50, .33), (-.13, -.62, .008)], .010, GIN, 5)
    o.append(lathe([(.02, 0), (.045, .05), (.045, .065)], GIN, 7, (0, .40, .70), (-90, 0, 0)))
    o.append(lathe([(.036, 0), (.036, .006)], KIN, 7, (0, .464, .70), (-90, 0, 0)))
    o.append(box((0, -.838, .55), (.05, .02, .06), AKA, 0))
    o.append(box((0, -.812, .55), (.03, .04, .03), GIN, 0))
    extra = {"a": tripod, "b": atama, "c": pan}[at]()
    o += extra
    for q in o:
        move(q, rot=(0, lean, 0))
        move(q, rot=(0, 0, yaw))
        move(q, loc=POS[at])


def basket(c, w, d, h, m):
    o = []
    x, y, z = c
    for k, zz in ((.82, z), (.92, z + h * .5), (1, z + h)):
        W, D = w / 2 * k, d / 2 * k
        P = [(x - W, y - D, zz), (x + W, y - D, zz), (x + W, y + D, zz), (x - W, y + D, zz)]
        for a, b in zip(P, P[1:] + P[:1]):
            o.append(tube([a, b], .008 if k == 1 else .006, m, 4))
    for i in range(5):
        t = -1 + .5 * i
        for s in (-1, 1):
            o.append(tube([(x + t * w / 2 * .82, y + s * d / 2 * .82, z), (x + t * w / 2, y + s * d / 2, z + h)], .006, m, 3))
            if i in (1, 2, 3):
                o.append(tube([(x + s * w / 2 * .82, y + t * d / 2 * .82, z), (x + s * w / 2, y + t * d / 2, z + h)], .006, m, 3))
    o.append(box((x, y, z), (w * .8, d * .8, .012), m, 0))
    return o


def tripod():                                                         # 前かごに、たたんだ三脚
    o = basket((0, .57, .74), .36, .28, .24, GIN)
    o.append(box((0, .43, .75), (.05, .20, .03), GIN, 0))
    top = V((-.05, .50, 1.40))
    for a, b in (((-.06, .62, .75), 0), ((.05, .62, .75), 1), ((.0, .52, .75), 2)):
        a = V(a)
        m = a.lerp(top, .5)
        o += [tube([a, m], .013, GIN, 5), tube([m, top], .021, BLK, 5), lathe([(.026, -.02), (.026, .02)], AKA, 6, m)]
    o += [box(top + V((0, 0, .02)), (.10, .10, .07), BLK, .012), box(top + V((0, 0, .066)), (.14, .10, .03), GIN, .006)]
    o.append(tube([top + V((0, 0, .03)), top + V((.10, -.20, -.04))], .010, GIN, 5))
    o.append(tube([top + V((.10, -.20, -.04)), top + V((.14, -.28, -.07))], .018, BLK, 6))
    return o


def atama():                                                          # 荷台に、着ぐるみのくまの頭（うしろ向きの人の顔のように、こちらを見る）
    c = V((0, -.62, .99))
    h = ball(c, .30, KUMA, 2, (1.05, .92, .93))
    paint(h, SHIRO, lambda q, n: (q.x - c.x) ** 2 + ((q.z - c.z + .09) * 1.25) ** 2 < .017 and q.y < c.y)
    o = [h, ball(c + V((0, -.235, -.075)), .115, SHIRO, 1, (1.15, .75, .85)), ball(c + V((0, -.325, -.035)), .042, BLK, 1, (1.2, .7, .8))]
    for s in (-1, 1):
        o.append(ball(c + V((.21 * s, .02, .23)), .10, KUMA, 1, (1, .55, 1)))
        o.append(ball(c + V((.21 * s, -.035, .23)), .06, SHIRO, 1, (1, .4, 1)))
        o.append(lathe([(.062, 0), (.062, .02), (.05, .028)], SHIRO, 9, c + V((.115 * s, -.225, .065)), (76, 0, 24 * s)))
        o.append(lathe([(.028, 0), (.028, .01)], BLK, 7, c + V((.115 * s, -.225, .062)) + V((math.sin(math.radians(24 * s)), -math.cos(math.radians(24)), .1)) * .026, (76, 0, 24 * s)))
    o.append(tube([c + V((-.05, -.312, -.115)), c + V((0, -.318, -.13)), c + V((.05, -.312, -.115))], .008, BLK, 4))
    # 荷ひも（黒いゴム）が、頭の上をこえて荷台の両わきへ
    P = [V((-.08, -.60, .70))] + [c + V((.325 * math.cos(math.radians(a)), .03, .29 * math.sin(math.radians(a)))) for a in (205, 170, 135, 100, 70, 40, 10, -25)] + [V((.08, -.60, .70))]
    o.append(tube(P, .013, KIN, 5))
    o.append(box((0, -.62, .715), (.34, .34, .025), KI, .006))
    return o


def pan():                                                            # サドルに、食パンの袋をかぶせてある
    o = []
    rg = []
    for y, w, zt in ((-.46, .02, .845), (-.43, .10, .875), (-.36, .128, .90), (-.26, .10, .895), (-.15, .062, .885), (-.08, .045, .875)):
        rg.append([(x * w, y, zz) for x, zz in ((-1, .79), (-1, zt - .03), (-.55, zt), (.55, zt), (1, zt - .03), (1, .79))])
    b = loft(rg, SHIRO, name="fukuro")
    paint(b, AO, lambda q, n: q.y > -.13 or q.y < -.44)
    o.append(b)
    o.append(lathe([(.018, 0), (.012, .02), (.05, .07), (.03, .072)], AO, 6, (0, -.455, .84), (70, 0, 0)))    # しばった口
    p = prism([(-.05, -.05), (.05, -.05), (.05, .015), (.065, .03), (.055, .055), (-.055, .055), (-.065, .03), (-.05, .015)], .012, KI)
    move(p, rot=(-90, 0, 0)); move(p, loc=(0, -.31, .899))
    q = prism([(-.036, -.037), (.036, -.037), (.036, .038), (-.036, .038)], .012, KIN)
    move(q, rot=(-90, 0, 0)); move(q, loc=(0, -.31, .903))
    o += [p, q]
    o += basket((0, .57, .74), .34, .26, .22, KAWA)
    o.append(box((0, .43, .75), (.05, .20, .03), GIN, 0))
    return o


POS = {"a": (-1.38, .02, 0), "b": (-.47, .06, 0), "c": (.46, -.06, 0)}
bike("a", 180, 3, AKA, "hima")
bike("b", 2, -3, AO, "mama")
bike("c", 183, 3.5, MIDORI, "mama")

# ---------- 車輪止め：床のレールと、輪をはさむ山形の管 ----------
SLOT = (-1.38, -.47, .46, 1.36)
for y in (.36, .80):
    box((0, y, .025), (3.7, .06, .05), TETSU, .01)
for x in SLOT:
    for s in (-1, 1):
        tube([(x + .085 * s, .36, .04), (x + .085 * s, .40, .34), (x + .085 * s, .50, .44), (x + .085 * s, .66, .44), (x + .085 * s, .76, .34), (x + .085 * s, .80, .04)], .015, KIN, 5)
# 4つ目：車輪だけが、鎖でつながれて残っている
for q in wheel((0, 0, .325)):
    move(q, rot=(0, -10, 4)); move(q, loc=(1.36, .585, 0))
tube(curve([(1.45, .76, .28), (1.40, .62, .10), (1.30, .53, .06), (1.24, .57, .16), (1.30, .66, .30), (1.44, .75, .32)], 2), .014, KAWA, 5)
box((1.27, .52, .10), (.03, .07, .08), KIN, .006, (0, 20, 0))
box((1.30, .60, .012), (.30, .22, .02), KAWA, .004, (0, 0, 20))

# ---------- 屋根：後ろの柱が前へ曲がって腕になる ----------
def zr(y):
    return 2.10 + (1.2 - y) * .13                                     # 屋根板の下
for x in (-1.80, 0, 1.80):
    box((x, 1.02, .04), (.22, .22, .08), GIN, .02)
    tube([(x, 1.02, .04), (x, 1.02, 1.66), (x, .93, 1.90), (x, .72, zr(.72) - .10), (x, -1.12, zr(-1.12) - .09)], .038, TETSU, 7)
    tube([(x, 1.02, 1.32), (x, .10, zr(.10) - .10)], .022, TETSU, 6)
for y in (1.06, .40, -.36, -1.10):
    box((0, y, zr(y) - .032), (3.92, .055, .064), KI, .008, (-7.4, 0, 0))
tube([(-1.80, 1.02, .62), (1.80, 1.02, .62)], .02, TETSU, 6)
tube([(-1.80, 1.02, 1.10), (1.80, 1.02, 1.10)], .02, TETSU, 6)


def nami(x0, x1, y0, y1, m, lift=0, p=.18, kake=None):
    bm = bmesh.new()
    n = int(round((x1 - x0) / p * 2))
    a = []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        h = (.034 if i % 2 else 0) + lift
        ya = y0 + (kake(x) if kake else 0)
        a.append([bm.verts.new(q) for q in ((x, ya, zr(ya) + h), (x, y1, zr(y1) + h), (x, y1, zr(y1) + h + .012), (x, ya, zr(ya) + h + .012))])
    for p_, q in zip(a, a[1:]):
        for j in range(4):
            bm.faces.new((p_[j], p_[(j + 1) % 4], q[(j + 1) % 4], q[j]))
    bm.faces.new(a[0]); bm.faces.new(a[-1])
    return obj(bm, m, "namiita")
nami(-2.0, -.62, -1.25, 1.22, NAMI)
nami(-.74, .74, -1.25, 1.22, NAMI2, .013)
nami(.62, 2.0, -1.22, 1.22, NAMI, .0, kake=lambda x: .16 if x > 1.75 else (.07 if x > 1.6 else 0))
box((1.1, .10, zr(.10) + .062), (.62, .07, .03), KI, .006, (-7.4, 0, 6))
b = ball((-1.0, .62, zr(.62) + .125), .10, AKA, 1)                    # 屋根に載ったままのボール
paint(b, SHIRO, lambda q, n: abs(q.x + 1.0) < .03)

# 後ろの板べい（低い所だけ。すき間あり、1枚欠け）
for i in range(17):
    x = -1.72 + i * .215
    if i in (12,):
        continue
    h = 1.22 + .05 * math.sin(i * 2.3)
    box((x, 1.049, .16 + h / 2), (.185, .028, h), KI if i % 5 != 3 else NAMI2, 0, (0, .8 * math.sin(i * 5), 0))
# 絵の札：自転車（前のふちから下げる）
yk = -1.17
for x in (-.22, .22):
    tube([(x, -1.12, zr(-1.12) - .02), (x, yk, 2.28)], .008, TETSU, 4)
box((0, yk, 2.14), (.62, .03, .30), AO, .01)
for s in (-1, 1):
    f = yk - .018 if s < 0 else yk + .018
    for x in (-.15, .15):
        w = torus(.075, .012, SHIRO, 12, 4)
        move(w, rot=(0, 0, 90), loc=(x, f, 2.10))
    for a, b in (((-.15, 2.10), (-.05, 2.20)), ((-.05, 2.20), (.10, 2.20)), ((.15, 2.10), (.09, 2.235)), ((.10, 2.20), (0, 2.10)), ((0, 2.10), (-.15, 2.10)), ((0, 2.10), (-.065, 2.23)), ((-.10, 2.235), (-.03, 2.235)), ((.09, 2.235), (.14, 2.245))):
        tube([(a[0], f, a[1]), (b[0], f, b[1])], .010, SHIRO, 4)
# 空気入れ（右の柱ぎわ）
lathe([(.032, .03), (.032, .46)], AKA, 8, (1.62, .90, 0))
box((1.62, .90, .017), (.20, .09, .034), TETSU, .008)
tube([(1.62, .90, .45), (1.62, .90, .62)], .009, GIN, 5)
tube([(1.51, .90, .62), (1.73, .90, .62)], .016, GOMU, 6)
tube(curve([(1.64, .88, .06), (1.72, .72, .03), (1.84, .80, .20), (1.78, .97, .30)], 2), .010, GOMU, 4)
save(HERE, "jitensha_okiba")
