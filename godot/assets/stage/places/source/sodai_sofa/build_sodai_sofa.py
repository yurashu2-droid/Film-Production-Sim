import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from kyoutsuu import *
start()
GR, GR2, GR3 = mat("midori", "#5B8A5A"), mat("midori_kage", "#41694A"), mat("midori_aka", "#7BA56C")
WOOD, DARK, STEEL, WOOL = mat("ki", "#8A5A33"), mat("dark", "#2F333C"), mat("steel", "#A3ADB3", .4), mat("wata", "#F1E9D2")
PATCH, THREAD, RED, GRAY, NAVY = mat("atenuno", "#D98B3A"), mat("ito", "#F6EBCB"), mat("aka", "#C8473C"), mat("hai", "#B9BDB8"), mat("asa", "#B79A6B")


def pillow(c, size, m, puff, nx=4, ny=4, seam=None, dip=None, name="zabuton"):
    """ふくらんだ座布団。上がふくらみ、角が落ちる。"""
    w, d, h = size

    def f(u, v):
        x, y = u * 2 - 1, v * 2 - 1
        k = (1 - x ** 4) * (1 - y ** 4)
        z = puff * k - (dip(x, y) if dip else 0)
        return (c[0] + x * w / 2 * (1 - .05 * y * y), c[1] + y * d / 2 * (1 - .05 * x * x), c[2] + z)
    bm = bmesh.new()
    A = [[bm.verts.new(V(f(i / nx, j / ny)) + V((0, 0, h / 2))) for i in range(nx + 1)] for j in range(ny + 1)]
    lo = [bm.verts.new((v.co.x * 1.0, v.co.y, c[2] - h / 2)) for v in ([A[0][i] for i in range(nx)] + [A[j][nx] for j in range(ny)] + [A[ny][nx - i] for i in range(nx)] + [A[ny - j][0] for j in range(ny)])]
    up = [A[0][i] for i in range(nx)] + [A[j][nx] for j in range(ny)] + [A[ny][nx - i] for i in range(nx)] + [A[ny - j][0] for j in range(ny)]
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((A[j][i], A[j][i + 1], A[j + 1][i + 1], A[j + 1][i]))
    n = len(up)
    for i in range(n):
        bm.faces.new((up[i], lo[i], lo[(i + 1) % n], up[(i + 1) % n]))
    bm.faces.new(lo)
    ring = [v.co.copy() for v in up]
    o = obj(bm, m, name)
    if seam:
        tube(ring + ring[:2], .011, seam, 3, "fuchidori")
    return o


# 台：前の板・横・後ろ・底の麻布（ばねの下に見える）
box((0, -.36, .235), (1.42, .07, .19), GR2, .02, name="mae")
box((0, .33, .30), (1.42, .10, .34), GR2, 0, name="ushiro")
box((0, -.02, .165), (1.44, .66, .03), NAVY, 0, name="soko")
for x in (.09, .36, .60):
    box((x, -.02, .184), (.06, .60, .010), GR3, 0)
for y in (-.18, .10):
    box((.35, y, .190), (.68, .06, .010), GR3, 0)
box((-.005, -.02, .27), (.05, .66, .20), WOOD, 0)                    # まん中の仕切りの骨
# ひじ掛け：ふくらんだ巻き。右は布が裂けて綿が出ている
arm = [(-.09, .09), (.075, .09), (.075, .42), (.115, .47), (.12, .55), (.075, .615), (.0, .635), (-.075, .615), (-.115, .55), (-.11, .47), (-.09, .42)]
for s in (-1, 1):
    y0, y1 = -.415, .37
    loft([[(s * (.735 + x * k), y, .36 + (z - .36) * (1 - (1 - k) * .4)) for x, z in arm] for y, k in ((y0, .84), (y0 + .035, 1), (0, 1.0), (y1, 1.0))], GR, name="hiji")
    prism([(x * .62, .36 + (z - .36) * .74) for x, z in arm], .02, GR3, (s * .735, y0 - .004, 0), name="hiji_mae")
    lathe([(.018, 0), (.016, .008), (.006, .014)], WOOD, 6, (s * .735, y0 - .012, .545), (90, 0, 0), name="byou")
# 背：後ろへ少し寝て、まん中がへたる
bx = [-.70, -.62, -.36, -.06, 0, .06, .34, .60, .70]
top = [.875, .925, .935, .905, .865, .885, .900, .905, .845]
puf = [.0, .045, .065, .040, .0, .035, .055, .040, .0]


def back_ring(i):
    x, t, p = bx[i], top[i], puf[i]
    return [(x, .13 - p * .6, .36), (x, .155 - p, .52), (x, .195 - p, .72), (x, .245 - p * .7, t - .05), (x, .295, t), (x, .375, t - .02), (x, .42, t - .09), (x, .405, .60), (x, .385, .36)]


se = loft([back_ring(i) for i in range(len(bx))], GR, name="se")
paint(se, GR2, lambda c, n: n.y > .6)
tube([(0, .128, .36), (0, .152, .52), (0, .192, .72), (0, .242, .815), (0, .295, .868), (0, .375, .848)], .010, GR2, 4, "nuime")
for x, z, y in ((-.34, .66, .115), (.34, .64, .125)):
    lathe([(.026, -.02), (.024, .006), (.008, .014)], GR2, 7, (x, y, z), (80, 0, 0), name="botan")
box((0, .398, .60), (1.16, .012, .40), NAVY, 0, (2, 0, 0), name="ura")
for x in (-.5, -.17, .17, .5):
    box((x, .404, .785), (.04, .012, .02), STEEL, 0)
# 残った左の座布団：すわった跡がへこんでいる
box((-.355, -.05, .31), (.66, .58, .10), GR2, 0, name="seat_shita")
CT = .475


def dip(x, y):
    return .035 * max(0, 1 - (x * x + (y - .1) ** 2) * 1.6)


pillow((-.352, -.115, .415), (.635, .60, .10), GR, .050, 5, 4, GR3, dip)
# 右：座布団が無く、ばねが見える（1本は横にたおれ、1本はとび出す）
for x, y, h, tx, ty in ((.17, -.20, .19, .01, 0), (.36, -.22, .20, -.01, -.01), (.55, -.19, .18, .0, .01), (.17, .02, .20, .0, .0), (.37, .03, .37, .05, -.05), (.56, .03, .19, -.02, .0)):
    helix((x, y, .185), (x + tx, y + ty, .185 + h), .062, 3 if h < .3 else 5, .009, STEEL, 6, 3, .046 if h < .3 else .05)
box((.35, -.33, .335), (.66, .045, .03), WOOD, 0)                    # むき出しの骨
for i, x in enumerate((.10, .22, .47, .60)):                           # 骨に残った布の切れはし
    prism([(-.04, .02), (.045, .02), (.035, -.035), (.012, -.015), (-.01, -.06 - .01 * (i % 2)), (-.03, -.02)], .012, GR, (x, -.40, .325), (4, 0, 0), name="kire")
for x, y, r in ((.66, -.24, .045), (.05, -.27, .04), (.655, .06, .04)):
    ball((x, y, .20 + r * .5), r, WOOL, 1, (1.1, 1, .8), (x * 90, 0, y * 200), "wata")
prism([(-.07, .0), (-.02, .035), (.05, .028), (.085, -.005), (.04, -.035), (-.035, -.03)], .03, WOOL, (.735, -.13, .628), (90, 0, 78), name="wata")
# 足：左右の前と後ろ。右前だけ無くて、れんがを積んである
for x, y in ((-.66, -.33), (-.66, .32), (.66, .32)):
    lathe([(.026, 0), (.042, .10), (.042, .15)], WOOD, 6, (x, y, 0), name="ashi")
box((.65, -.32, .035), (.20, .11, .07), RED, 0, (0, 0, 6))
box((.655, -.325, .105), (.19, .10, .07), RED, 0, (0, 0, -8))
# 背の当て布：だいだい色、太い糸
o = [box((0, 0, 0), (.27, .016, .23), PATCH, 0, name="ate")]
for a, b, r in ((-.135, .07, 0), (-.135, -.01, 0), (-.135, -.08, 0), (.135, .06, 0), (.135, -.03, 0), (-.08, .115, 1), (.02, .115, 1), (.10, .115, 1), (-.06, -.115, 1), (.05, -.115, 1)):
    o.append(box((a, -.010, b), (.010, .008, .042) if r else (.042, .008, .010), THREAD, 0, name="ito"))
for q in o:
    move(q, rot=(-15, 0, 0))
    move(q, rot=(0, 13, 0))
    move(q, loc=(.36, .135, .735))


# テレビのリモコン 7つ（大きさも色も、ばらばら）
def rimo(loc, rz, m, L=.19, W=.052, rx=0, ry=0, big=RED):
    p = [box((0, 0, .013), (W, L, .026), m, 0, taper=(.86, .95), name="rimokon"),
         box((0, L * .36, .028), (W * .34, .018, .008), big, 0, name="botan")]
    key = THREAD if m in (DARK, WOOD) else DARK
    for r in range(2):
        for s in (-1, 1):
            p.append(box((s * W * .19, L * (.15 - r * .21), .028), (W * .24, .024, .007), key, 0, name="botan"))
    p.append(box((0, -L * .36, .028), (W * .5, .020, .007), PATCH if big is RED else RED, 0, name="botan"))
    for q in p:
        move(q, rot=(rx, ry, rz))
        move(q, loc=loc)


rimo((-.555, -.26, .496), 12, DARK, rx=6, ry=4)
rimo((-.455, -.21, .497), -7, GRAY, .21, .056, 4, 2)
rimo((-.345, -.235, .496), 5, THREAD, .17, .05, 5)
rimo((-.235, -.215, .497), -13, DARK, .22, .058, 4, -2, STEEL)
rimo((-.125, -.27, .490), 9, WOOD, .18, .054, 7, -7)
rimo((-.43, -.015, .482), 72, GRAY, .18, .05, 0, 0, PATCH)
rimo((-.20, .030, .53), 0, DARK, .19, .054, 68, 0)                      # 背とのすき間にささっている
for q in list(bpy.context.scene.objects):                               # 奥行をそろえる
    move(q, scale=(1, 1.09, 1), loc=(0, .014, 0))
ticket((-.36, -.4155, .245), (0, -1, 0), 5)
save(HERE, "sodai_sofa")
