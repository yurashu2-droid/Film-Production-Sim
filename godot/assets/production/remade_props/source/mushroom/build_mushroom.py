"""巨大キノコ：傘が、本物の雨傘。前は赤く塗って水玉、後ろは青い雨傘のまま。
    python dougu/bl.py mushroom/build_mushroom.py"""
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
from mathutils.bvhtree import BVHTree                                 # noqa: E402

start()
RED, BLUE, LINE = mat("red", "#D2493C"), mat("blue", "#3F7DB4"), mat("line", "#A9D0E2")
WHITE, STEM, STEM2 = mat("white", "#F3EDDC"), mat("stem", "#EBD9B0"), mat("stem2", "#D9C08F")
CARD, WOOD, STEEL = mat("card", "#B98550"), mat("wood", "#D9B27C"), mat("steel", "#8A97A3", .45)
TAPE, DARK, GREEN = mat("tape", "#C9D0D3"), mat("dark", "#2F3440"), mat("green", "#6FA35A")
sin, cos, pi, rad = math.sin, math.cos, math.pi, math.radians
TILT = 7
R, H, Z0, TH = .423, .392, .562, rad(101)                              # 傘の半径・深さ・まん中の高さ・骨の終わり
RIBS = [rad(22.5 + 45 * i) for i in range(8)]                         # 真正面と真後ろは布の面
OFF = 1                                                               # 布の外れた骨（右の後ろ寄り）


def dome(a, th, off=0.0):
    """骨の上の点。off だけ内側。"""
    r, h = R - off, H - off
    return V((r * sin(th) * cos(a), r * sin(th) * sin(a), Z0 + h * cos(th)))


def solid(grid, thick, m_of, wrap, inner, edge, name):
    """点の格子（行 × 列）を、裏側の格子 thick と縫い合わせて厚みのある布・殻にする。"""
    bm = bmesh.new()
    ms, idx = [], {}

    def slot(m):
        if m.name not in idx:
            idx[m.name] = len(ms)
            ms.append(m)
        return idx[m.name]
    A = [[bm.verts.new(p) for p in r] for r in grid]
    B = [[bm.verts.new(p) for p in r] for r in thick]
    nr, nc = len(A), len(A[0])
    for i in range(nr - 1):
        for j in range(nc if wrap else nc - 1):
            k = (j + 1) % nc
            bm.faces.new((A[i][j], A[i][k], A[i + 1][k], A[i + 1][j])).material_index = slot(m_of(i, j))
            bm.faces.new((B[i][j], B[i + 1][j], B[i + 1][k], B[i][k])).material_index = slot(inner)
    e = slot(edge)
    for i in (0, nr - 1):
        for j in range(nc if wrap else nc - 1):
            k = (j + 1) % nc
            bm.faces.new((A[i][j], A[i][k], B[i][k], B[i][j])).material_index = e
    if not wrap:
        for j in (0, nc - 1):
            for i in range(nr - 1):
                bm.faces.new((A[i][j], A[i + 1][j], B[i + 1][j], B[i][j])).material_index = e
    o = obj(bm, ms[0], name)
    for m in ms[1:]:
        o.data.materials.append(m)
    return o


# ---- 傘の布 -------------------------------------------------------------
TS = [0, .20, .40, .58, .74, .86, 1]
NU, NT = 4, len(TS) - 1


def cloth(off):
    rows = []
    for i in range(NT + 1):
        t = TS[i]
        row = []
        for p in range(8):
            for q in range(NU):
                u = q / NU
                a = RIBS[p] + u * pi / 4
                front = max(0, -sin(RIBS[p] + pi / 8))                 # 1 = 真正面の面（綿を詰めてふくらむ）
                s = sin(pi * u)
                th = .045 + (TH - .045) * t
                th -= s * t ** 5 * (.17 - .10 * front)                 # ふちは骨と骨の間で持ち上がる
                d = min(abs((a - RIBS[OFF] + pi) % (2 * pi) - pi) / (pi / 4), 1)
                th -= .30 * (1 - d) ** 1.0 * t ** 4                    # 外れた骨の所は、布がめくれる
                chord = cos(pi / 8) / cos(u * pi / 4 - pi / 8)
                k = 1 + (chord - 1) * (1.25 - 1.15 * front) + .035 * s * front
                v = dome(a, th, off)
                v.x *= k
                v.y *= k
                v.z += .012 * s * front * sin(pi * t)
                row.append(v)
        rows.append(row)
    return rows


OUT, INN = cloth(0), cloth(.007)
zig = [(.03, .3), (.03, .44), (.12, .50), (.03, .57), (.15, .63), (.05, .69), (.16, .76), (.07, .82), (.13, .88), (.06, .93), (.10, 1.2)]


def side_tool():
    """横から見て、ぎざぎざに終わる赤い塗り。(y, z) の形を x に長くのばす。"""
    o = prism([(-1, .3)] + zig + [(-1, 1.2)], 2, BLUE)
    o.data.transform(Matrix(((0, -1, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1))))
    return o


whole = solid(OUT, INN, lambda i, j: RED, True, BLUE, BLUE, "cloth_front")
bv = BVHTree.FromPolygons([v.co.copy() for v in whole.data.vertices], [list(p.vertices) for p in whole.data.polygons])
cut(whole, side_tool(), op="INTERSECT")
back = solid(OUT, INN, lambda i, j: LINE if i == NT - 2 else BLUE, True, BLUE, BLUE, "cloth_back")
cut(back, side_tool())
UMB = [whole, back]


def decal(az, th, pts, m, h=.011, sink=.004, rim=None, name="dot", mid=False):
    """傘の面にそわせて貼った、厚みのある紙。pts は面の上の (横, 縦)。"""
    a = rad(az)
    c = V((0, 0, Z0))
    d = (dome(a, rad(th)) - c).normalized()
    at, n, _, _ = bv.ray_cast(c + d * 1.0, -d)
    x = V((0, 0, 1)).cross(n).normalized()
    y = n.cross(x)

    def on(p, k, up):
        q = at + (x * p[0] + y * p[1]) * k
        g = bv.ray_cast(q + n * .12, -n)[0]
        return (g if g else q) + n * up
    o = loft([[on(p, 1, -sink) for p in pts], [on(p, 1, h * .7) for p in pts], [on(p, .88, h) for p in pts]] + ([[on(p, .45, h * 1.15) for p in pts]] if mid else []), m, name=name)
    if rim:
        paint(o, rim, lambda c_, n_: abs(n_.dot(n)) < .5)
    UMB.append(o)
    return o, at, n, x, y


def disc(r, n=10, w=0):
    return [(r * (1 + .05 * sin(3 * i + w)) * cos(2 * pi * i / n + w), r * (1 + .05 * sin(3 * i + w)) * sin(2 * pi * i / n + w)) for i in range(n)]


for i, (az, th, r) in enumerate([(-100, 58, .092), (-58, 72, .066), (-140, 74, .070), (-66, 34, .056), (-150, 38, .058), (-24, 47, .074),
                                 (-176, 63, .056), (-84, 87, .040), (-22, 82, .045), (-108, 22, .036), (-120, 90, .034)]):
    decal(az, th, disc(r, 11 if r > .06 else 9, i), WHITE, rim=CARD, mid=r > .068)

# はがれかけの水玉：上の端のテープ1枚で、ぶら下がっている（右の横）
_, at, n, x, y = decal(24, 52, [(-.022, -.028), (.022, -.028), (.024, .034), (-.020, .034)], TAPE, .009)
peel = lathe([(.060, 0), (.060, .009), (.050, .012)], WHITE, 10)
paint(peel, CARD, lambda c, q: q.z < .5)
out = (n * .95 + y * .2).normalized()                                   # 円の面の向き。下が浮く
down = (-y * .93 + n * .22).normalized()
z_ = x.cross(down).normalized()
if z_.dot(n) < 0:
    z_ = -z_
peel.data.transform(Matrix.Translation(at - y * .024 + n * .004 + down * .052) @ Matrix((x, z_.cross(x), z_)).transposed().to_4x4())
UMB.append(peel)

# 破れをふさいだテープ（後ろ）
for rot_ in (38, -50):
    c, s = cos(rad(rot_)), sin(rad(rot_))
    decal(132, 55, [(c * px - s * pz, s * px + c * pz) for px, pz in ((-.062, -.017), (0, -.018), (.060, -.016), (.055, 0), (.062, .017), (0, .018), (-.058, .016), (-.064, 0))], TAPE, .006 if rot_ > 0 else .010, name="patch")

# ---- 骨 ---------------------------------------------------------------
SHAFT, HUB = .012, .655
for i, a in enumerate(RIBS):
    end = TH + (.02 if i != OFF else .06)
    # 布と同じ高さで折れるので、布を突き抜けない。外れた骨だけ、先が外へ出る
    pts = [dome(a, .045 + (TH - .045) * t - (.30 * t ** 4 if i == OFF and t < .9 else 0), .0135) for t in TS[:-1]] + [dome(a, end, .009 if i != OFF else -.004)]
    UMB.append(tube(pts, .0068, STEEL, 4, "rib"))
    UMB.append(ball(pts[-1], .013, STEEL if i == OFF else DARK, 1, name="rib_tip"))
    UMB.append(tube([V((.02 * cos(a), .02 * sin(a), HUB)), dome(a, rad(60), .012)], .0055, STEEL, 4, "stretcher"))
UMB.append(lathe([(.028, HUB - .055), (.028, HUB - .035), (.021, HUB - .03), (.032, HUB - .004), (.032, HUB + .012)], DARK, 6, name="runner"))
TOP = .9995 / cos(rad(TILT)) + .00               # 石突きの先。下で高さを合わせる
UMB.append(tube([(0, 0, .19), (0, 0, .955)], SHAFT, STEEL, 6, "shaft"))
UMB.append(lathe([(.050, .938), (.046, .957), (.018, .966), (.016, .982)], RED, 7, name="cap_washer"))
tip = lathe([(.0115, .975), (.0115, .995), (.006, 1.004)], STEEL, 6, name="ferrule")
UMB.append(tip)
# J の字の持ち手
HK = .068
hook = [(0, 0, .235), (0, 0, .20), (0, 0, .15)] + [(0, HK - HK * cos(rad(q)), .125 - HK * sin(rad(q))) for q in range(0, 181, 30)] + [(0, 2 * HK + .004, .175)]
UMB.append(tube(hook, .019, LINE, 6, "handle"))
# 閉じるひも（後ろの面のふちから下がる）
rim = OUT[NT][1 * NU + NU // 2 + 0]                                    # 真後ろの面のまん中
b = V((rim.x, rim.y, rim.z))
strap = loft([[b + V((sx * w, dy + t, dz)) for sx, t in ((-1, -.004), (1, -.004), (1, .004), (-1, .004))]
              for w, dy, dz in ((.017, -.004, .02), (.017, .004, -.01), (.018, .014, -.06), (.018, .008, -.10), (.011, .004, -.118))], LINE, name="strap")
snap = lathe([(.010, 0), (.010, .005), (.006, .008)], STEEL, 6, (b.x, b.y + .012, b.z - .088), (-90, 0, 0), name="snap")
UMB += [strap, snap]
# 柱：柄を角材にテープで巻きつける
UMB.append(box((.0335, 0, .245), (.043, .043, .45), WOOD, .005, name="post"))
for z in (.285, .36, .435):
    UMB.append(box((.021, 0, z), (.076, .053, .030), TAPE, .006, (0, 3 if z != .36 else -5, 0), name="tape"))
for o in UMB:
    move(o, rot=(TILT, 0, 0), about=(0, 0, .03))
hi = max(v.co.z for v in tip.data.vertices)
lift = V((0, -sin(rad(TILT)), cos(rad(TILT)))) * ((1.0 - hi) / cos(rad(TILT)))
for v in tip.data.vertices:                                           # 高さをちょうど 1.000 に
    if v.co.z > 1.0 - .03 and v.co.z > hi - .012:
        v.co += lift

# ---- 軸（張り子の殻。後ろは開いている） ---------------------------------
PROF = [(.024, .182), (.075, .210), (.16, .202), (.26, .170), (.35, .150), (.45, .148), (.59, .180)]
NC = 11
JAG = [0, 9, -5, 8, -7, 7, -4, 4]


def shell(off):
    g = []
    for i, (z, r) in enumerate(PROF):
        w = 112 + JAG[i]
        row = []
        for j in range(NC):
            f = -1 + 2 * j / (NC - 1)
            a = rad(-90 + f * w)
            rr = r * (1 + (.028 if j % 2 else -.018)) - off
            row.append(V((rr * cos(a), -(z - .03) * math.tan(rad(TILT)) + rr * sin(a), z)))
        g.append(row)
    return g


stalk = solid(shell(0), shell(.014), lambda i, j: STEM2 if (i * 5 + j * 3) % 11 in (0, 4) or i == 0 else STEM, False, CARD, CARD, "stalk")


def frill(up):
    g = []
    for i, (z, r) in enumerate([(.418, .146), (.405, .192), (.355, .238), (.322, .240)]):
        row = []
        for j in range(15):
            f = -1 + 2 * j / 14
            a = rad(-90 + f * 108)
            wv = (.014 if j % 2 else -.010) * i / 3
            rr = r + wv - (0 if up else .010)
            row.append(V((rr * cos(a), -(z - .03) * math.tan(rad(TILT)) + rr * sin(a), z + (0 if up else -.008) - (.016 if j % 2 else 0) * (i == 3))))
        g.append(row)
    return g


solid(frill(1), frill(0), lambda i, j: WHITE if i < 2 else STEM, False, STEM2, STEM2, "frill")


def former(z, r, yb):
    """段ボールの中板。殻と柱をつなぐ。"""
    cy = -(z - .03) * math.tan(rad(TILT))
    arc = [(r * cos(rad(q)), cy + r * sin(rad(q))) for q in range(-205, 26, 23)]
    arc = [(px, min(py, yb)) for px, py in arc]
    return loft([[(px, py, z + h) for px, py in arc] for h in (0, .012)], CARD, name="former")


former(.45, .137, .035)
former(.20, .170, -.030)

# ---- 台 -----------------------------------------------------------------
YB = .035
base = lathe([(.280, 0), (.280, .023), (.273, .030)], WOOD, 14, (0, YB, 0), name="base")
cut(base, box((0, YB + .10, .030), (.6, .007, .012), CARD, 0))          # ベニヤの継ぎ目
box((.074, .135, .150), (.036, .030, .335), WOOD, 0, (45, 0, 0), name="brace")
box((.070, .262, .045), (.085, .035, .034), WOOD, .005, name="cleat")
box((.070, -.006, .050), (.034, .085, .044), WOOD, 0, name="foot")
for p, r_ in (((.093, .185, .105), (0, 90, 0)), ((.093, .062, .225), (0, 90, 0)), ((.0855, -.03, .05), (0, 90, 0)), ((.10, .262, .061), (0, 0, 0)), ((.04, .262, .061), (0, 0, 0))):
    lathe([(.009, -.004), (.008, .005)], STEEL, 6, p, r_, name="screw")
# 重しのブロック（頭が重いので）
blk = box((-.138, .200, .083), (.185, .095, .110), STEEL, .007, (0, 0, 12), name="block")
cut(blk, *[move(box((-.138 + q, .200, .10), (.058, .052, .14), DARK, 0), rot=(0, 0, 12), about=(-.138, .200, 0)) for q in (-.042, .042)])


# 段ボールの草。前だけ緑、裏は段ボールのまま。後ろの木の当て木で立つ
def grass(cx, ang, w, hs, name):
    n_ = len(hs)
    top = []
    for i, h in enumerate(hs):
        x0 = -w / 2 + w * i / n_
        top += [(x0 + w / n_ * (.50 + .30 * sin(i * 2.3 + cx * 9)), h), (x0 + w / n_ * .98, h * .62)]
    poly = [(-w / 2, 0), (-w / 2, hs[0] * .45)] + top + [(w / 2, 0)]
    a = rad(ang)
    r = .274
    o = prism(poly, .012, CARD, (r * sin(a), YB - r * cos(a), 0), (0, 0, ang), name=name)
    nrm = V((sin(a), -cos(a), 0))
    paint(o, GREEN, lambda c, q: q.dot(nrm) > .5)
    box((.245 * sin(a), YB - .245 * cos(a), .034), (.06, .052, .016), WOOD, 0, (0, 0, ang), name="grass_block")


grass(-1, -58, .25, (.085, .13, .095, .12, .075), "grass_l")
grass(0, -10, .23, (.07, .10, .075, .105, .065), "grass_m")
grass(1, 74, .22, (.08, .12, .145, .09), "grass_r")

# 子キノコ：飲み物にさす紙の傘
kx, ky = .203, -.216
box((.182, -.189, .011), (.085, .15, .020), WOOD, 0, (0, 0, 39), name="tongue")
lathe([(.030, .012), (.035, .04), (.023, .10), (.020, .150)], STEM, 6, (kx, ky, 0), name="kid_stalk")
tube([(kx, ky, .13), (kx, ky, .243)], .005, WOOD, 5, "kid_pick")
n16 = 12
kid = loft([[(kx + r * k(i) * cos(2 * pi * i / n16), ky + r * k(i) * sin(2 * pi * i / n16), z) for i in range(n16)]
            for r, z, k in ((.018, .150, lambda i: 1), (.070, .136, lambda i: 1 if i % 2 else .90), (.074, .144, lambda i: 1 if i % 2 else .90),
                            (.063, .176, lambda i: 1 if i % 2 else .94), (.040, .208, lambda i: 1 if i % 2 else .96), (.008, .224, lambda i: 1))], RED, name="kid_cap")
paint(kid, WHITE, lambda c, q: q.z < -.2)
for q, el in ((-100, .5), (-20, .55), (-165, .5), (70, .5)):
    a = rad(q)
    d = V((cos(a) * .86, sin(a) * .86, el)).normalized()
    lathe([(.0165, -.012), (.0165, .003), (.010, .006)], WHITE, 6, (kx + .055 * cos(a), ky + .055 * sin(a), .183), tuple(math.degrees(e) for e in V((0, 0, 1)).rotation_difference(d).to_euler()), name="kid_dot")

# ---- 真ん中を合わせる ----------------------------------------------------
ob = [o for o in bpy.context.scene.objects if o.type == "MESH"]
co = [v.co for o in ob for v in o.data.vertices]
lo, hi = [V([f(c[i] for c in co) for i in range(3)]) for f in (min, max)]
print("大きさ", [round(q, 3) for q in hi - lo], "ずれ", [round(q, 3) for q in (hi + lo) / 2], "床", round(lo.z, 4))
for o in ob:
    move(o, loc=(-(hi.x + lo.x) / 2, -(hi.y + lo.y) / 2, 0))
fuda(0, .74, "ushiro")
save(HERE, "mushroom")
