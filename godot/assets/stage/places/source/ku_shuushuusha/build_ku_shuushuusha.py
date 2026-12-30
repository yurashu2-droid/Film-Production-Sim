"""区のごみ収集車。  python dougu/bl.py ku_shuushuusha/build_ku_shuushuusha.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
from mathutils import Quaternion                                      # noqa: E402

start()
SHIRO = mat("shiro", "#EEF0EC", .55)
MIDORI = mat("midori", "#2F7D4F", .55)
FUKA = mat("midori_fuka", "#225A3C", .6)
TETSU = mat("tetsu", "#93A0A7", .45)
SUMI = mat("sumi", "#272B36", .6)
OKU = mat("oku", "#4A545F", .7)
AKA = mat("aka", "#C5483B", .6)
KI = mat("ki", "#E5AE3E", .55)
KUMA = mat("kuma", "#A56C3B", .9)
KINARI = mat("kinari", "#EAD9AE", .8)
KEN = mat("kenban", "#FBF6E6", .4)
HI_AKA = mat("hi_aka", "#E8402F", .4, emit=.9)


# ---- 道具の足し ----
def aim(o, p0, d):
    """+Z 向きに作った物を、p0 から d の向きへ置く。"""
    q = V((0, 0, 1)).rotation_difference(V(d).normalized())
    o.data.transform(Matrix.Translation(V(p0)) @ q.to_matrix().to_4x4())
    return o


def bou(p0, p1, prof, m, n=8, name="bou"):
    """p0 から p1 への、回して作った棒。prof は (半径, 0〜1 の位置)。"""
    p0, p1 = V(p0), V(p1)
    L = (p1 - p0).length
    return aim(lathe([(r, t * L) for r, t in prof], m, n, name=name), p0, p1 - p0)


def pipe(p0, p1, r, m, n=8, name="pipe"):
    return bou(p0, p1, [(r, 0), (r, 1)], m, n, name)


def wa(pts, sec, nrm, m, closed=True, name="wa"):
    """平らな道すじ pts に沿う縁。sec は (外へのずれ, 面からの高さ) の並び。"""
    p, nrm = [V(q) for q in pts], V(nrm).normalized()
    c = sum(p, V()) / len(p)
    n = len(p)
    rings = []
    for i in range(n):
        a = (p[i] - p[i - 1]).normalized() if closed or i else None
        b = (p[(i + 1) % n] - p[i]).normalized() if closed or i < n - 1 else None
        a, b = a or b, b or a
        oa, ob = a.cross(nrm), b.cross(nrm)
        o = (oa + ob).normalized()
        o /= max(.5, o.dot(oa))
        rings.append((p[i], o))
    if sum((q - c).dot(o) for q, o in rings) < 0:
        rings = [(q, -o) for q, o in rings]
    rs = [[q + o * u + nrm * h for u, h in sec] for q, o in rings]
    if closed:
        rs.append(rs[0])
    o = loft(rs, m, not closed, name=name)
    if closed:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(o.data)
        bm.free()
    return o


def kado(x0, x1, z0, z1, c):
    """角を落とした四角。"""
    return [(x0 + c, z0), (x1 - c, z0), (x1, z0 + c), (x1, z1 - c), (x1 - c, z1), (x0 + c, z1), (x0, z1 - c), (x0, z0 + c)]


def yoko(poly, x0, x1, m, bevel=0., name="yoko"):
    """(y, z) の形を x0〜x1 に厚くする。"""
    return prism(poly, abs(x1 - x0), m, ((x0 + x1) / 2, 0, 0), (0, 0, 90), bevel, name)


def hisashi(c, nrm, r, dep, m, a0=5, a1=175, k=7, t=.02, name="hisashi"):
    """丸い灯の、まぶたのような日よけ。"""
    nrm = V(nrm).normalized()
    X = V((1, 0, 0))
    U = nrm.cross(X)
    if U.z < 0:
        U = -U
    rs = []
    for i in range(k):
        a = math.radians(a0 + (a1 - a0) * i / (k - 1))
        d = X * math.cos(a) + U * math.sin(a)
        e = dep * (.45 + .55 * math.sin(a))
        rs.append([V(c) + d * r - nrm * .03, V(c) + d * (r + t) - nrm * .03, V(c) + d * (r + t) + nrm * (e - .015), V(c) + d * r + nrm * e])
    return loft(rs, m, name=name)


def ha(c, u, v, s, m, nrm, h=.012, name="ha"):
    """区のしるし（葉っぱ1枚）の小さい物。平らな面用。"""
    c, u, v, nrm = V(c), V(u), V(v), V(nrm)
    pts = [(-.5, 0), (-.34, .20), (-.08, .30), (.2, .22), (.5, 0), (.2, -.22), (-.08, -.30), (-.34, -.20)]
    r = [[c + (u * a + v * b) * s + nrm * k for a, b in pts] for k in (-.004, h)]
    loft(r, m, name=name)
    e = [c + (u * a + v * b) * s for a, b in ((-.78, -.02), (-.45, -.02), (-.45, .035), (-.78, .05))]
    loft([[q + nrm * k for q in e] for k in (-.004, h)], m, name=name)


# ==== 車台 ====
for s in (-1, 1):
    box((s * .38, -.12, .64), (.10, 5.3, .16), OKU, .012, name="shadai")
for y in (-1.25, -.35, .55, 2.2):
    box((0, y, .64), (.72, .10, .10), OKU, 0, name="hari")
for y in (-.95, 0, .85, 1.55):                                         # 荷箱を持ち上げる受け（すき間は向こうが見える）
    for s in (-1, 1):
        box((s * .38, y, .83), (.13, .12, .26), TETSU, 0, name="uke")
pipe((0, -1.3, .52), (0, 1.25, .44), .04, TETSU, 6)
ball((0, 1.25, .42), .14, OKU, 1)
YF, YR, R = -2.13, 1.24, .42
for y in (YF, YR):
    pipe((-.9, y, R), (.9, y, R), .05, OKU, 8)
    for s in (-1, 1):
        box((s * .38, y, .50), (.07, .52, .045), SUMI, 0, name="bane")
        box((s * .38, y, .515), (.10, .11, .15), OKU, 0, name="bane")
        for d in (-.23, .23):
            box((s * .38, y + d, .53), (.05, .05, .10), OKU, 0, name="bane")


def tire(s, y, x0, x1, dual):
    """外の面 x1。山は1つおきに低く（溝）、まん中に回る溝。"""
    n, w = 20, x1 - x0
    g = .035
    mizo = [(R, w / 2 - g, 1), (R - .045, w / 2 - g, 0), (R - .045, w / 2 + g, 0), (R, w / 2 + g, 1)] if dual else [(R + .006, w / 2, 1)]
    prof = [(.24, 0, 0), (.36, -.012, 0), (R, .035, 1)] + mizo + [(R, w - .035, 1), (.36, w + .012, 0), (.27, w - .005, 0), (.245, w - .10, 0)]
    rs = []
    for r, z, lug in prof:
        q = [r - (.022 if lug and i % 4 > 1 else 0) for i in range(n)]
        rs.append([(s * (x0 + z), y + q[i] * math.sin(2 * math.pi * (i + .5) / n), R - q[i] * math.cos(2 * math.pi * (i + .5) / n)) for i in range(n)])
    lo = min(v[2] for q in rs for v in q)
    move(loft(rs, SUMI, name="tire"), (0, 0, -lo))
    f = s * (x1 - .10)
    aim(lathe([(.25, -.02), (.25, .012), (.20, .03), (.15, -.02 if dual else .02), (.10, .0 if dual else .04), (.085, .075)], SHIRO, 12, name="sharin"), (f, y, R), (s, 0, 0))
    for i in range(5):
        a = 2 * math.pi * i / 5
        aim(lathe([(.022, 0), (.016, .03)], TETSU, 5, name="nejiwa"), (f + s * .01, y + .175 * math.cos(a), R + .175 * math.sin(a)), (s, 0, 0))


for s in (-1, 1):
    tire(s, YF, .74, 1.02, False)
    tire(s, YR, .60, 1.02, True)
    rs = []                                                            # 後ろの泥よけ
    for i in range(9):
        a = math.radians(18 + 144 * i / 8)
        rs.append([(s * x, YR + q * math.cos(a), R + q * math.sin(a)) for x, q in ((.60, .475), (1.05, .475), (1.05, .505), (.60, .505))])
    loft(rs, FUKA, name="doroyoke")
    box((s * .52, YR, .905), (.26, .08, .04), OKU, 0, name="doroyoke_ude")
    box((s * .41, YR, .81), (.05, .08, .22), OKU, 0, name="doroyoke_ude")
    box((s * .50, -.64, .66), (.20, .30, .05), OKU, 0, name="tsuri")

# 横の守り棒・道具箱・燃料
for s in (-1, 1):
    for z in (.42, .60):
        pipe((s * .96, -1.32, z), (s * .96, .66, z), .024, SHIRO, 5)
    for y in (-1.1, .50):
        box((s * .96, y, .55), (.05, .06, .40), OKU, 0, name="mamori")
        box((s * .68, y, .70), (.58, .05, .05), OKU, 0, name="mamori_ude")
soft(aim(lathe([(.10, 0), (.15, .03), (.15, .60), (.10, .63)], TETSU, 12, name="nenryou"), (-.70, -.95, .53), (0, 1, 0)))
for y in (-.8, -.5):
    aim(lathe([(.158, 0), (.158, .04)], SUMI, 12), (-.70, y, .53), (0, 1, 0))
box((.70, -.72, .54), (.36, .56, .26), FUKA, 0, name="dougubako")
box((.885, -.72, .62), (.02, .16, .035), KI, .005)

# ==== 運転台 ====
RING = [(.58, -2.86, .99), (.70, -2.94, 1.035), (1.20, -2.95, 1.045), (1.33, -2.87, 1.035), (2.12, -2.99, .985), (2.30, -2.95, .965), (2.42, -2.76, .84)]
YB = -1.42


def fsurf(z, k):
    for a, b in zip(RING, RING[1:]):
        if a[0] <= z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            return a[k] + (b[k] - a[k]) * t


def cabring(z, yf, w, yb, r=.17, rb=.07):
    p = []
    for cx, cy, q, a0 in ((w - r, yf + r, r, 0), (-(w - r), yf + r, r, -90), (-(w - rb), yb - rb, rb, 180), (w - rb, yb - rb, rb, 90)):
        for a in ((0, 30, 60, 90) if q == r else (0, 90)):
            t = math.radians(a0 - a) if q == r else math.radians(a0 - a)
            p.append((cx + q * math.cos(t), cy + q * math.sin(t), z))
    return p


cab = loft([cabring(z, yf, w, YB if z < 2.4 else -1.52) for z, yf, w in RING], SHIRO, name="unten")
paint(cab, MIDORI, lambda c, n: c.z < 1.21)
cut(cab, loft([cabring(z, fsurf(z, 1) + .06, fsurf(z, 2) - .06, YB - .06, .12, .04) for z in (1.14, 1.33, 2.12, 2.28)], OKU))
MAEW = kado(-.80, .80, 1.42, 2.06, .09)
YOKOW = [(-2.62, 1.42), (-1.84, 1.42), (-1.76, 1.50), (-1.76, 1.98), (-1.84, 2.06), (-2.68, 2.06), (-2.76, 1.98), (-2.70, 1.50)]
cut(cab, prism(MAEW, .3, SHIRO, (0, -2.93, 0)), yoko(YOKOW, -1.2, 1.2, SHIRO), box((0, -2.92, .95), (.92, .26, .42), SUMI, .0))
cut(cab, prism(kado(-.62, .62, 1.55, 2.02, .06), .3, SHIRO, (0, YB, 0)))          # 後ろの窓
for s in (-1, 1):
    cut(cab, aim(lathe([(.51, 0), (.51, .5)], SUMI, 16), (s * .66, YF, R + .02), (s, 0, 0)))
    for y in (-2.79, -1.60):                                             # 戸の継ぎ目
        cut(cab, box((s * 1.03, y, 1.42), (.09, .018, 1.50), SUMI, 0))
    cut(cab, box((s * 1.0, -2.195, 2.17), (.09, 1.19, .018), SUMI, 0))
    yz = [(s * fsurf(z, 2), y, z) for y, z in YOKOW]
    wa(yz, [(-.012, -.05), (-.012, .014), (.032, .014), (.032, -.03)], (s, 0, .06), SUMI, name="wakuyoko")
    yoko([(-2.66, 1.44), (-1.80, 1.44), (-1.80, 1.66), (-2.69, 1.62)], s * .965, s * .985, TETSU, name="sage_garasu")      # 半分下げたガラス
    box((s * 1.055, -1.78, 1.27), (.03, .17, .045), SUMI, .01, name="totte")
    # 前の泥よけの縁
    rs = []
    for i in range(11):
        a = math.radians(4 + 172 * i / 10)
        rs.append([(s * x, YF + q * math.cos(a), R + .02 + q * math.sin(a)) for x, q in ((1.0, .50), (1.075, .50), (1.075, .555), (1.0, .575))])
    loft(rs, FUKA, name="fuchi")
wa([(x, fsurf(z, 1), z) for x, z in MAEW], [(-.012, -.05), (-.012, .016), (.04, .016), (.04, -.03)], (0, -1, .15), SUMI, name="wakumae")
# まぶたのような日よけ（まん中が少し下がる）
rs = []
for i in range(11):
    x = -.93 + 1.86 * i / 10
    q = 1 - (x / .93) ** 2
    y0 = -2.95 + (.10 if abs(x) > .9 else 0)
    rs.append([(x, y0, 2.24), (x, y0 - .10 - .16 * q ** .5, 2.15 - .035 * q), (x, y0 - .10 - .16 * q ** .5, 2.115 - .035 * q), (x, y0, 2.15)])
loft(rs, MIDORI, name="mabuta")
for x, a in ((-.42, 24), (.30, 24)):                                     # ふき取り棒
    p = V((x, fsurf(1.38, 1) - .03, 1.38))
    q = V((x + .30, fsurf(1.58, 1) - .035, 1.60))
    pipe(p, q, .011, SUMI, 5)
    pipe(q - V((.20, 0, -.04)), q + V((.17, 0, -.05)), .014, SUMI, 5)
    aim(lathe([(.03, -.02), (.022, .03)], SUMI, 6), p, (0, -1, 0))
# 中
box((0, -2.72, 1.32), (1.80, .28, .20), SUMI, .03, name="daishi")
for s in (-1, 1):
    box((s * .45, -1.90, 1.24), (.62, .55, .20), FUKA, .05, name="isu")
    box((s * .45, -1.63, 1.58), (.62, .14, .66), FUKA, .05, (-8, 0, 0), name="isu")
    box((s * .45, -1.60, 1.95), (.30, .11, .16), FUKA, .04, (-8, 0, 0), name="isu")
pipe((.45, -2.62, 1.34), (.45, -2.42, 1.52), .022, SUMI, 6)
c, n = V((.45, -2.42, 1.52)), V((0, .67, .74))
wa([c + V((math.cos(t), 0, 0)) * .19 + n.cross(V((1, 0, 0))) * math.sin(t) * .19 for t in [2 * math.pi * i / 12 for i in range(12)]], [(-.015, -.015), (-.015, .015), (.015, .015), (.015, -.015)], n, SUMI, name="hando")
pipe(c - V((.185, 0, 0)), c + V((.185, 0, 0)), .015, SUMI, 5)

# 鏡
for s in (-1, 1):
    for z in (1.98, 1.50):
        tube([(s * .97, -2.84, z), (s * 1.10, -2.95, z), (s * 1.19, -2.95, z - .02 if z > 1.7 else z + .02)], .014, SUMI, 6)
    pipe((s * 1.19, -2.95, 1.44), (s * 1.19, -2.95, 2.02), .016, SUMI, 6)
    box((s * 1.19, -2.925, 1.77), (.19, .07, .36), SUMI, .025, (0, 0, s * 8), name="kagami")
    box((s * 1.185, -2.888, 1.77), (.15, .012, .31), TETSU, 0, (0, 0, s * 8), name="kagami")

# 前の顔
for i in range(4):
    box((0, -2.915, .77 + i * .09), (.94, .05, .038), TETSU, 0, name="koushi")
wa([(x, -2.945, z) for x, z in kado(-.46, .46, .74, 1.16, .05)], [(-.005, -.04), (-.005, .022), (.035, .022), (.045, -.03)], (0, -1, 0), SHIRO, name="koushiwaku")
for s in (-1, 1):
    c = V((s * .715, -2.94, .985))
    aim(lathe([(.175, -.05), (.175, .035), (.155, .055), (.135, .035), (.135, .01)], TETSU, 16, name="raito"), c, (0, -1, 0))
    soft(aim(lathe([(.138, .0), (.128, .035), (.085, .065), (.02, .078)], KINARI, 12, name="raito"), c, (0, -1, 0)))
    hisashi(c, (0, -1, 0), .172, .13, FUKA, 12, 168)
    box((s * .80, -2.945, .74), (.20, .06, .075), KI, .015, name="wink")
    # 前の足もと
    box((s * .80, -2.93, .50), (.5, .14, .12), OKU, .02)
rs = []
for i, (x, y) in enumerate([(-1.05, -2.72), (-1.045, -2.90), (-.93, -3.03), (-.5, -3.09), (.5, -3.09), (.93, -3.03), (1.045, -2.90), (1.05, -2.72)]):
    rs.append([(x, y, .60), (x, y, .40), (x * .97, y + .06, .37), (x * .90, y + .15, .40), (x * .90, y + .15, .62), (x * .97, y + .04, .63)])
loft(rs, SHIRO, name="bampa")
for s in (-1, 1):
    box((s * .36, -2.90, .52), (.10, .34, .10), OKU, .01)
    box((s * .62, -3.075, .50), (.09, .05, .25), SUMI, .015, (0, 0, s * 4))
box((-.30, -3.095, .49), (.36, .025, .17), KEN, .006, name="fuda")
ha((-.27, -3.108, .49), (1, 0, .25), (-.25, 0, 1), .17, MIDORI, (0, -1, 0))

# くまのぬいぐるみ（安全帽。ひもで縛られている）
KX, KY = .06, -3.0
soft(ball((KX, KY, .775), .135, KUMA, 2, (1, .85, 1.15)))
soft(ball((KX, KY - .055, .765), .10, KINARI, 1, (.9, .75, 1.05)))
H = V((KX + .015, KY - .02, 1.02))
soft(ball(H, .128, KUMA, 2, (1.08, .92, .95), (0, 6, 0)))
soft(ball(H + V((.002, -.105, -.03)), .058, KINARI, 1, (1.1, .75, .85)))
ball(H + V((.002, -.150, -.012)), .018, SUMI, 1, (1.3, .8, .9))
for s in (-1, 1):
    ball(H + V((s * .052, -.113, .02)), .016, SUMI, 1)
    aim(lathe([(.05, -.02), (.05, .012), (.03, .022)], KUMA, 8), H + V((s * .125, .0, .055)), (0, -1, 0))
    soft(tube([(KX + s * .10, KY - .01, .87), (KX + s * .17, KY - .04, .80), (KX + s * .19, KY - .08, .72)], [.045, .05, .042], KUMA, 7))
    soft(tube([(KX + s * .07, KY, .685), (KX + s * .10, KY - .09, .665), (KX + s * .12, KY - .165, .665)], [.05, .055, .05], KUMA, 7))
    aim(lathe([(.056, -.02), (.056, .012), (.036, .024)], KINARI, 8), (KX + s * .12, KY - .165, .675), (s * .1, -1, .15))
h = lathe([(.165, .0), (.165, .014), (.137, .016), (.128, .07), (.09, .118), (.03, .135)], KI, 12, name="boushi")
move(h, scale=(1, 1.06, 1), rot=(4, -7, 0), loc=H + V((0, .0, .052)))
b = loft([[(x, y * q, z * q + .004) for x, q in ((-.02, .98), (.02, .98), (.02, 1.08), (-.02, 1.08))] for y, z in ((-.146, .02), (-.136, .072), (-.096, .120), (-.03, .138), (.03, .138), (.096, .120), (.136, .072), (.146, .02))], SHIRO, name="boushi")
move(b, rot=(4, -7, 0), loc=H + V((0, 0, .052)))
for z in (.755, .865):                                                   # 締めたひも（格子の桟へ）
    k = .118 if z > .8 else .150
    tube([(KX - .30, -2.92, .77 if z < .8 else .86), (KX - .21, KY - .03, z), (KX - .13, KY - k + .02, z), (KX, KY - k - .012, z), (KX + .13, KY - k + .02, z), (KX + .21, KY - .03, z), (KX + .30, -2.92, .77 if z < .8 else .86)], .019, AKA, 6, "himo")
for x in (-.30, .30):                                                   # 桟に巻いた結び目
    for z in (.77, .86):
        box((KX + x, -2.915, z), (.05, .075, .06), AKA, 0, name="himo")
for s in (-1, 1):                                                       # きちんとした、ちょう結び
    q = V((KX, KY - .145, .865))
    loft([[q + V((s * x, 0, h)), q + V((s * x, -.022, h)), q + V((s * x, -.022, -h)), q + V((s * x, 0, -h))] for x, h in ((0, .012), (.045, .036), (.075, .030))], AKA, name="chou")
    pipe(q, q + V((s * .035, -.012, -.085)), .010, AKA, 4)
# 屋根の上：お知らせの音楽を流すラッパ
box((-.30, -2.25, 2.43), (.20, .26, .06), OKU, .015)
bou((-.30, -2.12, 2.54), (-.30, -2.62, 2.565), [(.045, 0), (.05, .18), (.028, .24), (.035, .5), (.065, .78), (.115, .97), (.115, 1), (.095, .99), (.03, .66)], KI, 12, "rappa")
box((-.30, -2.20, 2.48), (.04, .10, .10), OKU, .008)

# ==== 荷箱（ふくらんだ胴と、骨の輪） ====
Y0, Y1, ZC = -1.13, 1.76, 1.765
P = 3.4


def hako(y, d=0., n=20):
    t = (y - (Y0 + Y1) / 2) / ((Y1 - Y0) / 2)
    b = 1 - abs(t) ** 2.4
    w, h = .875 + .085 * b + d, .785 + .045 * b + d
    p = []
    for i in range(n):
        a = 2 * math.pi * (i + .5) / n
        c, s = math.cos(a), math.sin(a)
        k = (abs(c) ** P + abs(s) ** P) ** (-1 / P)
        p.append((w * k * c, y, ZC + h * k * s))
    return p


dou = loft([hako(Y0, -.05)] + [hako(Y0 + .04 + (Y1 - Y0 - .04) * i / 8) for i in range(9)], MIDORI, name="dou")
HONE = [-1.02, -.52, .98, 1.50]
for y in HONE:
    loft([hako(y - .05, -.02), hako(y - .038, .034), hako(y + .038, .034), hako(y + .05, -.02)], SHIRO, name="hone")
for z, m in ((1.02, FUKA),):                                             # 胴の下のふち
    for s in (-1, 1):
        box((s * .76, .3, 1.06), (.10, 2.6, .05), FUKA, 0, name="shitafuchi")
# 胴の前の面の補強
for x in (-.45, 0, .45):
    box((x, Y0 - .005, ZC), (.07, .06, 1.20), FUKA, .015)
for a, m, dz in ((-.22, AKA, 0), (-.10, KI, .03), (.02, SUMI, -.03)):       # 運転台から来る油の管
    tube(curve([(a, -1.44, 1.32 + dz), (a, -1.33, 1.16 + dz), (a + .05, -1.22, 1.14 + dz), (a + .05, -1.10, 1.30 + dz)], 4), .022, m, 6)

# 大きな葉っぱ1枚
from mathutils.bvhtree import BVHTree                                    # noqa: E402
bm = bmesh.new()
bm.from_mesh(dou.data)
KI_ = BVHTree.FromBMesh(bm)


def hada(s, y, z, up):
    h = KI_.ray_cast(V((s * 3, y, z)), V((-s, 0, 0)))
    return h[0] + h[1] * (up if h[1].x * s > 0 else -up)


def shiru(s, rows, m, up=.02):
    """rows: (y, z) の格子。胴の面に沿わせる。"""
    a = [[hada(s, y, z, up) for y, z in r] for r in rows]
    b = [[hada(s, y, z, -.012) for y, z in r] for r in rows]
    k = len(rows[0])
    return loft([a[i] + b[i][::-1] for i in range(len(a))], m, name="ha_ookii") if k else None


def lw(t):
    return .40 * (math.sin(math.pi * min(1, t) ** .72)) ** .82 * (1 - .12 * t)


for s in (-1, 1):
    C, A = V((.24, 1.70)), math.radians(24)
    U, W = V((math.cos(A), math.sin(A))), V((-math.sin(A), math.cos(A)))
    L = 1.18
    ax = lambda t: C + U * (t - .5) * L + W * .05 * math.sin(math.pi * t)
    for q in (-1, 1):
        rows = []
        for i in range(10):
            t = i / 9
            w = max(lw(t), .022)
            # 葉のふちに、浅い切れこみを3つ
            if i in (3, 5, 7):
                w *= .86
            rows.append([ax(t) + W * q * (.018 + (w - .018) * j / 2) + U * .10 * (j / 2) * math.sin(math.pi * t) for j in range(3)])
        shiru(s, rows, SHIRO)
        for t in (.24, .46, .66):                                         # 葉脈
            w = lw(t) * .70
            a, b = ax(t), ax(t) + W * q * w + U * .17
            d = (b - a).normalized()
            e = V((-d.y, d.x))
            shiru(s, [[a + (b - a) * k + e * h * (1 - .6 * k) for h in (-.016, .016)] for k in (.0, .5, 1)], MIDORI, .032)
    shiru(s, [[ax(0) - U * .20 * k - W * .05 * k * k + W * h for h in (-.026, .026)] for k in (1, .5, -.1)], SHIRO)

# ==== +X がわ：ほうきとちりとり ====
for z in (1.22, 2.06):
    box((.985, -.77, z), (.035, .56, .05), TETSU, 0, name="kake")
    for y in (-1.02, -.52):
        box((.945, y, z), (.10, .06, .07), TETSU, 0, name="kake")
pipe((1.035, -.90, .98), (1.035, -.90, 2.42), .02, KUMA, 7)
loft([[(1.035 + a * r, -.90 + b * q, z) for a, b in ((1, .5), (.5, 1), (-.5, 1), (-1, .5), (-1, -.5), (-.5, -1), (.5, -1), (1, -.5))] for z, r, q in ((.70, .045, .15), (.86, .045, .12), (1.06, .032, .04))], KINARI, name="houki")
aim(lathe([(.036, 0), (.036, .05)], AKA, 8), (1.035, -.90, 1.03), (0, 0, 1))
for y in (-.90, -.67):
    for z in (1.22, 2.06):
        box((1.02, y, z), (.06, .075, .03), SUMI, 0, name="kake")
pipe((1.03, -.67, 1.42), (1.03, -.67, 2.20), .016, TETSU, 6)
loft([[(1.018, y0, z), (1.018, y1, z), (1.018 + d, y1, z), (1.018 + d, y0, z)] for z, y0, y1, d in ((1.14, -.79, -.555, .02), (1.40, -.775, -.57, .055), (1.44, -.72, -.62, .05))], AKA, name="chiritori")

# ==== -X がわ：手袋を干したひも ====
for y in (-1.02, -.52):
    aim(lathe([(.018, 0), (.018, .125), (.03, .13), (.03, .15)], TETSU, 5), (-.89, y, 1.98), (-1, 0, 0))
himo = curve([(-1.02, -1.02, 1.98), (-1.02, -.77, 1.93), (-1.02, -.52, 1.98)], 4)
tube(himo, .009, KINARI, 5)
TE = [(-.05, 0), (.05, 0), (.052, -.09), (.095, -.075), (.105, -.105), (.06, -.15), (.062, -.235), (.036, -.24), (.03, -.18), (.022, -.25), (-.006, -.25), (-.01, -.18), (-.022, -.245), (-.048, -.235), (-.056, -.14)]
for y, m, r in ((-.92, KINARI, 4), (-.775, KI, -3), (-.63, KINARI, 6)):
    z = 1.945 if y == -.775 else 1.955
    o = prism(TE, .028, m, name="tebukuro")
    o.data.transform(Matrix.Translation((-1.02, y, z)) @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Rotation(math.radians(r), 4, "Y") @ Matrix.Diagonal((.95, 1, 1.25, 1)))
    box((-1.02, y, z - .002), (.045, .022, .06), AKA, .004, name="sentakubasami")

# ==== 後ろ（投げ入れ口） ====
SL = .278


def ky(z):
    """後ろの面（口のある平らな面）の y。"""
    return 2.96 - (z - .80) * SL


NM = V((0, 1, SL)).normalized()


def kp(x, z, h=0.):
    return V((x, ky(z), z)) + NM * h


KAO = [(1.72, .80), (2.10, .46), (2.72, .42), (2.91, .56), (2.96, .80), (ky(1.95), 1.95), (2.42, 2.52), (2.28, 2.66), (1.72, 2.66)]
kao = yoko(KAO, -1.035, 1.035, SHIRO, .045, "kao")
bm = bmesh.new()
bm.from_mesh(kao.data)
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 1.9), plane_no=(0, 0, 1))
bm.to_mesh(kao.data)
bm.free()
for v in kao.data.vertices:                                              # 上ほど細く
    if v.co.z > 1.9:
        v.co.x *= 1 - .09 * (v.co.z - 1.9) / .76
MW = .83


def kuchi():
    """口の形（にっこり）。下のふちは、まん中が低く両はしが上がる。"""
    lo = [(MW * t, .915 + .27 * abs(t) ** 2.2) for t in (-.94, -.75, -.5, -.25, 0, .25, .5, .75, .94)]
    return lo + [(MW, 1.27), (MW, 1.80), (MW - .10, 1.90), (-MW + .10, 1.90), (-MW, 1.80), (-MW, 1.27)]


cut(kao, prism(kuchi(), 1.02, OKU, (0, 2.50, 0)))
wa([kp(x, z) for x, z in kuchi()], [(-.01, -.06), (-.01, .06), (.025, .10), (.095, .10), (.135, .055), (.135, -.03)], NM, MIDORI, name="kuchibiru")
# 下あごを緑に
paint(kao, MIDORI, lambda c, n: c.z < .72)

# 上くちびる＝押しこみ板
rs = []
for i in range(13):
    t = -1 + 2 * i / 12
    x = .93 * t
    zb = 1.53 + .15 * t * t
    rs.append([kp(x, zq, h) for zq, h in ((zb + .03, .07), (zb - .015, .12), (zb + .01, .19), (zb + .085, .215), (zb + .15, .165), (2.02, .125), (2.05, .06))])
loft(rs, AKA, name="uwakuchi")
for x in (-.62, 0, .62):
    box(kp(x, 1.86, .15), (.06, .05, .28), SUMI, 0, (15.5, 0, 0), name="itahone")
box(kp(0, 1.985, .135), (1.72, .06, .06), OKU, .012, (15.5, 0, 0))
# 油圧の棒（まん中に2本）
for s in (-1, 1):
    a, b = V((s * .27, 2.55, 2.50)), kp(s * .27, 1.94, .18)
    box((s * .27, 2.47, 2.50), (.14, .16, .10), OKU, .015)
    m = a + (b - a) * .60
    soft(bou(a, m, [(.055, 0), (.055, .9), (.065, .92), (.065, 1)], TETSU, 10))
    pipe(m, b, .030, SHIRO, 8)
    aim(lathe([(.045, -.05), (.045, .05)], SUMI, 8), b, (1, 0, 0))

# 赤いランプ（目）
ME = V((0, .93, .375)).normalized()
for s in (-1, 1):
    c = V((s * .655, 2.42 + (2.52 - 2.29) * .374, 2.285))
    aim(lathe([(.175, -.06), (.175, .03), (.15, .05), (.125, .03)], SUMI, 14, name="me"), c, ME)
    soft(aim(lathe([(.135, .0), (.128, .05), (.085, .085), (.02, .10)], HI_AKA, 12, name="hi_me"), c, ME))
    hisashi(c, ME, .178, .15, MIDORI, 8, 172)
    # 下の灯
    box((s * .80, ky(.72) - .015, .685), (.24, .07, .12), SUMI, .015)
    box((s * .855, ky(.72) + .025, .685), (.10, .03, .085), HI_AKA, .012, name="hi_shita")
    box((s * .745, ky(.72) + .025, .685), (.085, .03, .085), KI, .012)
    # つかまり棒
    g = [kp(s * 1.0, 1.20, -.02), kp(s * 1.0, 1.22, .10), kp(s * 1.0, 1.28, .13), kp(s * 1.0, 1.82, .13), kp(s * 1.0, 1.88, .10), kp(s * 1.0, 1.90, -.03)]
    soft(tube(g, .024, KI, 8, "tsukamari"))
box((0, ky(.72) - .022, .66), (.36, .03, .18), KEN, .006, name="fuda")
ha((.02, ky(.72) - .008, .66), (-1, 0, .25), (.25, 0, 1), .17, MIDORI, (0, 1, 0))
# 足をのせる段
box((0, 2.80, .335), (1.90, .42, .05), TETSU, .012, name="dan")
for i in range(10):
    box((-.855 + i * .19, 3.018, .335), (.19, .03, .065), KI if i % 2 else SUMI, 0, name="danfuchi")
for x in (-.7, 0, .7):
    box((x, 2.66, .40), (.06, .12, .14), OKU, .01)
for x in (-.6, -.2, .2, .6):
    box((x, 2.80, .363), (.26, .05, .012), OKU, .0)

# 横腹：ちょうつがい、持ち上げる棒、操作の箱
for s in (-1, 1):
    yoko([(1.80, 1.02), (1.90, .84), (2.15, .62), (2.66, .58), (2.76, .68), (2.78, .92), (2.72, 1.02)], s * 1.02, s * 1.055, MIDORI, .008, "yokoita")
    aim(lathe([(.12, -.03), (.12, .03), (.07, .05)], OKU, 10), (s * .985, 1.93, 2.38), (s, 0, 0))
    a, b = V((s * 1.02, 1.52, 1.30)), V((s * 1.045, 2.20, 2.02))
    m = a + (b - a) * .62
    pipe(a, m, .045, TETSU, 8)
    pipe(m, b, .024, SHIRO, 6)
    for q in (a, b):
        aim(lathe([(.06, -.10), (.06, .045)], OKU, 8), q, (s, 0, 0))
    yoko([(2.30, 2.18), (2.36, 2.18), (2.36, 2.24), (2.30, 2.24)], s * .96, s * 1.03, OKU)
box((1.055, 2.46, 1.42), (.07, .20, .34), OKU, .015, name="sousa")
for z, m in ((1.52, MIDORI), (1.42, KI), (1.31, AKA)):
    aim(lathe([(.034, 0), (.034, .02), (.022, .032)], m, 8), (1.088, 2.46, z), (1, 0, 0))
# -X がわ：葉っぱの札
box((-1.035, 2.42, 1.42), (.025, .34, .34), MIDORI, .01)
ha((-1.047, 2.42, 1.42), (0, 1, .4), (0, -.4, 1), .24, SHIRO, (-1, 0, 0))

# ==== のみこまれたグランドピアノ（鍵盤が歯） ====
TILT = math.radians(48)
VD, ND = V((0, -math.cos(TILT), math.sin(TILT))), V((0, math.sin(TILT), math.cos(TILT)))      # 鍵の長さの向き・鍵の上の面の向き
PW = .79


def pp(x, v, n):
    """ピアノの上の点。機械に押されて、両はしが上へ反っている（笑った口）。"""
    return V((x, 2.875, 1.005)) + VD * v + ND * n + V((0, -.05, .235)) * abs(x / PW) ** 2.2


def ita(x0, x1, v0, v1, n0, n1, m, k=10, name="piano"):
    return loft([[pp(x0 + (x1 - x0) * i / k, v, n) for v, n in ((v0, n0), (v1, n0), (v1, n1), (v0, n1))] for i in range(k + 1)], m, name=name)


ita(-PW, PW, -.035, .95, -.20, -.035, SUMI)                               # 鍵盤の台
ita(-PW, PW, -.05, -.014, -.12, .0, SUMI)                              # 前のふち
NK = 15
KW = (2 * PW - .06) / NK
KL = .36
for i in range(NK):
    x0 = -PW + .03 + KW * i
    g = .011
    d = {3: -.022, 10: -.018}.get(i, 0)                                   # 押されたままの鍵
    a, b = x0 + g, x0 + KW - g
    if i == 12:                                                          # 浮いた鍵
        d = .03
    rs = [[pp(x, v, n + d) for x, n in ((a, -.04), (b, -.04), (b, h - .008), (b - .012, h), (a + .012, h), (a, h - .008))] for v, h in ((-.02, .03), (.004, .05), (KL, .05))]
    paint(loft(rs, KEN, name="shirokagi"), SUMI, lambda c, n: abs(n.x) > .8)
    if i % 7 in (0, 1, 3, 4, 5) and i < NK - 1:
        c = x0 + KW
        loft([[pp(x, v, n) for x, n in ((c - .027, .02), (c + .027, .02), (c + .020, h), (c - .020, h))] for v, h in ((.185, .06), (.205, .10), (KL, .10))], SUMI, name="kurokagi")
for s in (-1, 1):                                                       # 両はしの木口
    a, b = sorted((s * (PW - .022), s * (PW + .035)))
    ita(a, b, -.045, .95, -.20, .13, SUMI, 1)
ita(-PW + .04, PW - .04, KL + .004, KL + .035, -.03, .16, SUMI)               # ふたの立ち上がり
ita(-PW + .04, PW - .04, KL + .03, KL + .055, .06, .10, AKA)                  # フェルト
ita(-PW + .04, PW - .04, KL + .05, .95, -.04, .03, KI)                      # 金の鉄板
for i in range(11):                                                     # 弦
    x = -.62 + i * .124
    pipe(pp(x, KL + .045, .033), pp(x * .9, .93, .033), .008, TETSU, 4)
# 折れてはみ出した足（つまようじのように）
a, b = V((-.22, 2.36, 1.40)), V((-.80, 3.20, 1.46))
bou(a, b, [(.085, 0), (.095, .40), (.068, .44), (.10, .49), (.10, .54), (.055, .60), (.075, .68), (.045, .82), (.068, .86), (.068, .90), (.03, .93)], SUMI, 10, "ashi")
d = (b - a).normalized()
bou(a + d * .93, a + d * 1.03, [(.045, 0), (.05, 1)], KI, 8, "ashi")
aim(lathe([(.048, -.022), (.055, -.012), (.055, .012), (.048, .022)], KI, 10, name="korokoro"), a + d * 1.07, d.cross(V((0, 0, 1))))

save(HERE, "ku_shuushuusha")
