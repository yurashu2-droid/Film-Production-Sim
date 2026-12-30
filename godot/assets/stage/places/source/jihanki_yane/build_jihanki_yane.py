"""自販機の小屋根と休み場。壁の面 y = +0.4。x -1.2〜1.2 の足もとは空ける。
MIHON=<保存先> を付けると、自販機のかわりの箱を足した .blend だけを別に出す（絵を撮る用。glb には入らない）"""
import os, sys, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *

start()
R = random.Random(4)
KI, KI2 = mat("ki", "#A9733D"), mat("ki_usui", "#C99A5E")
TETSU, GIN = mat("tetsu", "#2F4650", .55), mat("gin", "#AEB6B8", .5)
NAMI, NAMI2 = mat("nami", "#5E8A8A", .6), mat("nami_sabi", "#A5694A")
AO, SHIRO = mat("ao", "#3F7C78"), mat("shiro", "#EADFC4")
AKA, KIN = mat("aka", "#B2432F"), mat("kiiro", "#E0AE45")
KURO, MIDORI = mat("kuro", "#2A2C33"), mat("midori", "#7FA65A")
HI = mat("hi_denkyu", "#FFE2A0", .4, 0, 3)


def rail(a, b, w, m, bevel=.008, name="bou"):
    """a から b へ渡す角材（w = 幅, 厚み）"""
    a, b = V(a), V(b)
    d = b - a
    o = box((0, 0, 0), (w[0], w[1], d.length), m, bevel, name=name)
    z = d.normalized()
    x = z.orthogonal().normalized() if abs(z.x) > .9 else (V((1, 0, 0)) - z * z.x).normalized()
    if abs(z.x) > .9:
        x = V((0, 1, 0))
    y = z.cross(x).normalized()
    x = y.cross(z)
    o.data.transform(Matrix.Translation((a + b) / 2) @ Matrix((x, y, z)).transposed().to_4x4())
    return o


# ---------- 骨 ----------
def yz(y):                                                            # 屋根板の下の面の高さ
    return 2.72 + (y - .38) * .15
for s in (-1, 1):
    box((1.90 * s, .34, 1.34), (.09, .09, 2.68), KI, .012)
    box((1.90 * s, -1.30, 1.20), (.09, .09, 2.40), KI, .012)
    box((1.90 * s, -1.30, .05), (.17, .17, .10), GIN, .02)
    rail((1.90 * s, .38, yz(.38) - .05), (1.90 * s, -1.42, yz(-1.42) - .05), (.07, .10), KI)
    rail((1.90 * s, .30, 2.05), (1.90 * s, -.32, 2.55), (.05, .06), KI2)
    rail((1.90 * s, -1.30, 2.0), (1.47 * s, -1.30, 2.36), (.06, .05), KI2)
rail((0, .38, yz(.38) - .05), (0, -1.42, yz(-1.42) - .05), (.06, .09), KI)
box((0, .345, 2.60), (3.9, .07, .11), KI, .012)
box((0, -1.30, 2.375), (3.9, .08, .11), KI, .012)
box((0, -.48, yz(-.48) - .035), (3.9, .06, .06), KI2, .008)
# 自販機の上の灯り（蛍光灯）
box((0, -.62, 2.475), (1.5, .13, .06), GIN, .01)
tube([(-.70, -.62, 2.42), (.70, -.62, 2.42)], .025, HI, 6)
for s in (-1, 1):
    box((.72 * s, -.62, 2.43), (.05, .07, .08), KURO, .006)


# ---------- 波板 ----------
def nami(x0, x1, y0, y1, m, lift=0, p=.17, kake=None):
    bm = bmesh.new()
    n = int(round((x1 - x0) / p * 2))
    a = []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        h = (.032 if i % 2 else 0) + lift
        ya = y0 + (kake(x) if kake else 0)
        a.append([bm.verts.new(q) for q in ((x, ya, yz(ya) + h), (x, y1, yz(y1) + h), (x, y1, yz(y1) + h + .012), (x, ya, yz(ya) + h + .012))])
    for p_, q in zip(a, a[1:]):
        for j in range(4):
            bm.faces.new((p_[j], p_[(j + 1) % 4], q[(j + 1) % 4], q[j]))
    bm.faces.new(a[0]); bm.faces.new(a[-1])
    return obj(bm, m, "namiita")
nami(-2.0, .30, -1.46, .39, NAMI)
nami(.20, 2.0, -1.46, .39, NAMI2, .014, kake=lambda x: .10 if x > 1.7 else 0)
nami(-1.15, -.45, -.95, .10, SHIRO, .012)                              # 穴をふさいだ白い板
box((-.80, -.42, yz(-.42) + .066), (.80, .06, .03), KI2, .006, (8.5, 0, 4))

# ---------- 縞の布：前の梁から前へ張り出し、先が垂れる ----------
N = 11
W = 3.96 / N
for i in range(N):
    x0, x1 = -1.98 + i * W, -1.98 + (i + 1) * W
    m = AO if i % 2 == 0 else SHIRO
    if i == 8:
        m = AKA                                                       # 1枚だけ別の布で直した
    prof = [(-1.36, 2.470), (-1.52, 2.415), (-1.665, 2.385), (-1.685, 2.29)]
    bm = bmesh.new()
    vs = []
    for x, k in ((x0, 0), ((x0 + x1) / 2, 1), (x1, 0)):
        up = [V((x, y, z - .012 * k * (j in (1, 2)) - (.055 * k if j == 3 else 0))) for j, (y, z) in enumerate(prof)]
        dn = [p + V((0, .014, -.012)) for p in up]
        vs.append([bm.verts.new(p) for p in up + dn[::-1]])
    for a, b in zip(vs, vs[1:]):
        for j in range(8):
            bm.faces.new((a[j], a[(j + 1) % 8], b[(j + 1) % 8], b[j]))
    bm.faces.new(vs[0]); bm.faces.new(vs[-1])
    obj(bm, m, "nuno")
tube([(-1.98, -1.655, 2.372), (1.98, -1.655, 2.372)], .016, TETSU, 6)
for x in (-1.9, -.6, .6, 1.9):
    tube([(x, -1.33, 2.36), (x, -1.655, 2.372)], .013, TETSU, 5)

# ---------- 屋根のふちの電球の列と、飲み物の切り抜き看板 ----------
box((0, -1.435, 2.53), (3.96, .035, .09), AKA, .008)
for i in range(14):
    x = -1.82 + i * .28
    if abs(x) < .42:
        continue
    lathe([(.022, 0), (.022, .03)], KURO, 6, (x, -1.435, 2.572))
    lathe([(.024, 0), (.05, .035), (.046, .07), (.016, .095)], KURO if i == 11 else HI, 7, (x, -1.435, 2.597))
# 看板：しずくの付いた缶とストロー（字は無し）
yk = -1.455
for x in (-.16, .16):
    rail((x, -1.415, 2.50), (x, -1.415, 2.80), (.03, .03), KI)
prism([(-.36, 2.56), (.36, 2.56), (.38, 2.72), (.33, 2.88), (.20, 2.925), (-.20, 2.925), (-.33, 2.88), (-.38, 2.72)], .03, KIN, (0, yk, 0), bevel=.006)
prism([(-.30, 2.59), (.30, 2.59), (.32, 2.72), (.28, 2.85), (.17, 2.89), (-.17, 2.89), (-.28, 2.85), (-.32, 2.72)], .012, AO, (0, yk - .018, 0))
prism([(-.125, 2.615), (.045, 2.615), (.06, 2.635), (.06, 2.80), (.04, 2.825), (-.12, 2.825), (-.14, 2.80), (-.14, 2.635)], .012, AKA, (0, yk - .026, 0))
prism([(-.14, 2.68), (.06, 2.72), (.06, 2.77), (-.14, 2.73)], .012, SHIRO, (0, yk - .031, 0))
prism([(-.03, 2.82), (.0, 2.82), (.05, 2.87), (.13, 2.87), (.13, 2.888), (.04, 2.888)], .012, SHIRO, (0, yk - .031, 0))
for x, z in ((.16, 2.77), (.21, 2.67), (-.215, 2.71)):
    prism([(x, z + .045), (x + .025, z), (x, z - .02), (x - .025, z)], .012, SHIRO, (0, yk - .026, 0))


# ---------- 缶 ----------
def can(c, m, rot=(0, 0, 0), tsubure=0):
    if tsubure:                                                       # 踏まれた缶
        o = lathe([(.030, 0), (.036, .010), (.027, .028), (.038, .046), (.030, .056)], m, 7)
        o.data.transform(Matrix.Diagonal((1.15, .9, 1, 1)))
    else:
        o = lathe([(.026, 0), (.033, .010), (.033, .105), (.026, .118)], m, 7)
        paint(o, GIN, lambda q, n: q.z < .008 or q.z > .108)
    return move(o, c, rot)
COL = [AKA, AO, KIN, MIDORI, SHIRO]

# ---------- 左：空き缶のかご。的（ゴールの板と輪）つきなのに、缶はみんな外れて落ちている ----------
cx, cy = -1.60, -.02
for z, m in ((.05, TETSU), (.42, TETSU), (.78, TETSU)):
    pts = [(cx - .27, cy - .27), (cx + .27, cy - .27), (cx + .27, cy + .27), (cx - .27, cy + .27)]
    for a, b in zip(pts, pts[1:] + pts[:1]):
        rail((*a, z), (*b, z), (.022, .022), m, 0)
for i in range(5):
    q = -.27 + .135 * i
    for p in ((q, -.27), (q, .27), (-.27, q), (.27, q)):
        if i in (0, 4) and p[0] in (-.27, .27) and p[1] == q:
            continue
        k = .024 if abs(p[0]) == abs(p[1]) else .012
        box((cx + p[0], cy + p[1], .39), (k, k, .78), TETSU, 0)
box((cx, cy, .055), (.54, .54, .02), GIN, 0)
box((cx, cy - .29, .56), (.32, .02, .30), SHIRO, .006)                # 絵の札：缶と矢印
prism([(-.09, -.09), (-.01, -.09), (0, -.075), (0, .075), (-.01, .09), (-.09, .09), (-.10, .075), (-.10, -.075)], .01, AO, (cx - .01, cy - .304, .56))
prism([(.045, .09), (.085, .09), (.085, -.01), (.12, -.01), (.065, -.09), (.01, -.01), (.045, -.01)], .01, AKA, (cx + .02, cy - .304, .56))
for i, (x, y, z, r) in enumerate(((-.12, -.10, .064, (0, 0, 0)), (.10, .05, .095, (90, 0, 35)), (-.02, .13, .095, (90, 0, -60)))):
    can((cx + x, cy + y, z), COL[i], r)
box((cx, .34, 1.15), (.06, .06, 2.0), KI2, .008)                     # 的の柱（壁ぎわ。上は後ろの梁へ）
rail((cx, .34, 2.1), (cx, .345, 2.58), (.06, .06), KI2)
box((cx, .296, 1.62), (.66, .03, .48), SHIRO, .012)
for x, z, w, h in ((0, .10, .28, .025), (0, -.10, .28, .025), (-.13, 0, .025, .22), (.13, 0, .025, .22)):
    box((cx + x, .276, 1.60 + z), (w, .016, h), AKA, 0)
ring = [(cx + .15 * math.cos(math.radians(a)), .085 + .15 * math.sin(math.radians(a)), 1.44) for a in range(0, 360, 45)]
for a, b in zip(ring, ring[1:] + ring[:1]):
    tube([a, b], .013, AKA, 5)
box((cx, .254, 1.44), (.10, .06, .06), AKA, 0)
for i in range(8):                                                    # 網
    a = math.radians(45 * i)
    b = math.radians(45 * i + 45 * (1 if i % 2 else -1))
    tube([(cx + .15 * math.cos(a), .085 + .15 * math.sin(a), 1.44), (cx + .09 * math.cos(b), .085 + .09 * math.sin(b), 1.24)], .006, SHIRO, 4)
for x, y, r, t, c in ((-1.50, -.52, 20, 1, 0), (-1.78, -.62, 70, 1, 3), (-1.36, -.70, 130, 0, 2), (-1.68, -.83, 10, 1, 1), (-1.30, -.40, 0, 1, 4), (-1.86, -.42, 200, 0, 0)):
    can((x, y, 0 if t else .031), COL[c], (0, 0, r) if t else (90, 0, r), t)

# ---------- 左前：飲み物のケースを重ねた腰かけ ----------
def case(c, rot, m):
    x0, y0, z0 = c
    os_ = [box((x * .19, y * .14, .15), (.04, .04, .30), m, 0) for x in (-1, 1) for y in (-1, 1)]
    for z, h in ((.03, .06), (.15, .05), (.27, .06)):
        os_ += [box((0, y * .15, z), (.42, .02, h), m, 0) for y in (-1, 1)] + [box((x * .20, 0, z), (.02, .30, h), m, 0) for x in (-1, 1)]
    os_.append(box((0, 0, .02), (.40, .30, .02), m, 0))
    for o in os_:
        move(o, c, (0, 0, rot))
case((-1.62, -1.14, 0), 8, KIN)
z = .30
o = box((-1.62, -1.14, z + .035), (.44, .33, .07), AKA, .025, (0, 0, 14))    # 座ぶとん
for k in (-1, 1):
    can((-1.62 + .10 * k, -1.14, .03), COL[(k + 5) % 5])

# ---------- 右：丸いす・灰皿がわりの缶 ----------
sx, sy = 1.58, -1.02
lathe([(.15, .41), (.175, .43), (.18, .47), (.15, .495)], AKA, 12, (sx, sy, 0))
lathe([(.155, .385), (.155, .415)], GIN, 12, (sx, sy, 0))
box((sx + .03, sy - .02, .4955), (.05, .22, .008), GIN, 0, (0, 0, 25))
for a in (45, 135, 225, 315):
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    tube([(sx + .10 * c, sy + .10 * s, .40), (sx + .17 * c, sy + .17 * s, .004)], .013, GIN, 6)
for z, r in ((.17, .143),):
    P = [(sx + r * math.cos(math.radians(a)), sy + r * math.sin(math.radians(a)), z) for a in (45, 135, 225, 315)]
    for a, b in zip(P, P[1:] + P[:1]):
        tube([a, b], .009, GIN, 4)
lathe([(.10, 0), (.105, .02), (.105, .30), (.112, .31), (.112, .33), (.095, .33), (.09, .29)], NAMI2, 10, (1.80, -.62, 0))
paint(bpy.context.scene.objects[-1], KIN, lambda q, n: .02 < q.z < .28 and abs(n.z) < .3)
for i, (x, y, a) in enumerate(((0, 0, 20), (.04, .03, -30), (-.04, .02, 15))):
    tube([(1.80 + x, -.62 + y, .27), (1.80 + x + .03 * math.sin(math.radians(a)), -.62 + y, .355)], .011, SHIRO, 5)

# ---------- 右の壁：ガチャガチャ2段 ----------
gx, gy = 1.55, .13
for x in (-1, 1):
    for y in (-.12, .16):
        box((gx + .21 * x, gy + y, .27), (.035, .035, .54), TETSU, 0)
box((gx, gy + .02, .30), (.42, .30, .025), TETSU, 0)
case_ = 0
for n, (z0, m) in enumerate(((.54, AKA), (1.07, KIN))):
    z1 = z0 + .51
    box((gx, gy + .02, z0 + .12), (.50, .40, .24), m, .02)            # 下の箱
    box((gx, gy + .02, z1 - .025), (.50, .40, .05), m, .015)          # ふた
    box((gx, gy + .20, z0 + .36), (.46, .03, .26), SHIRO, 0)          # 奥
    for x in (-1, 1):
        box((gx + .232 * x, gy + .02, z0 + .36), (.03, .38, .28), m, 0)
    R2 = [(-.15, -.08), (-.03, -.10), (.10, -.07), (.16, .06), (.03, .05), (-.10, .07)]
    for i, (x, y) in enumerate(R2 + [(-.08, -.03), (.06, -.03)]):
        zz = z0 + .295 if i < 6 else z0 + .368
        b = lathe([(.02, -.055), (.05, -.035), (.06, 0), (.05, .035), (.02, .055)], COL[(i * 2 + n) % 5], 7, (gx + x, gy + y, zz), (R.uniform(-30, 30), R.uniform(-30, 30), 0))
        paint(b, SHIRO, lambda q, k, zz=zz: q.z > zz + .005)
    lathe([(.075, 0), (.075, .02), (.06, .03)], GIN, 10, (gx - .06, gy - .18, z0 + .13), (90, 0, 0))        # つまみ
    box((gx - .06, gy - .218, z0 + .13), (.11, .03, .028), KURO, 0, (0, 35, 0))
    box((gx + .13, gy - .18, z0 + .08), (.12, .03, .11), KURO, .006)  # 取り出し口
b = box((gx, gy + .02, 1.595), (.40, .34, .04), GIN, .01)
box((gx, .345, 1.0), (.12, .07, 1.0), KI2, 0)

if os.environ.get("MIHON"):
    for x, m in ((-.52, mat("a", "#2F62A0")), (.52, mat("b", "#C23A35"))):
        box((x, 0, .95), (.95, .8, 1.9), m, .02)
        box((x - .06, -.40, 1.35), (.7, .03, .8), mat("c", "#DDE6E8"), 0)
    box((0, .52, 1.2), (9, .24, 2.4), mat("d", "#E0CFA4"), 0)
    bpy.ops.wm.save_as_mainfile(filepath=os.environ["MIHON"])
else:
    save(HERE, "jihanki_yane")
