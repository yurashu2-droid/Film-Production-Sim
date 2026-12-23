"""止まれの標識。字のかわりに白い手のひら。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
import random
start()
RED, WHITE, IRON, STEEL = mat("red", "#BE3F33"), mat("white", "#EFEBE0"), mat("iron", "#4A5663", .5), mat("steel", "#9AA5AC", .5)
CON, CON2, PAPER, YEL, BLUE = mat("concrete", "#B4AFA2"), mat("concrete2", "#8F8B80"), mat("paper", "#E2D3AE"), mat("yellow", "#E0AE3C"), mat("blue", "#4F8FA8")
TOP = 2.395
# 柱：まん中から少し曲がっている
pts = [V(p) for p in ((0, .02, .06), (0, .02, .75), (.012, .02, 1.25), (.036, .02, 1.72), (.030, .02, 2.12), (0, .02, 2.70))]
tube(pts, .036, STEEL, 8, "hashira")
lathe([(.040, 0), (.034, .02)], IRON, 8, (0, .02, 2.695), name="futa")


def at(z):
    for a, b in zip(pts, pts[1:]):
        if a.z <= z <= b.z:
            return a.lerp(b, (z - a.z) / (b.z - a.z))


# 台：コンクリート。角が1つ欠けている
lathe([(.245, 0), (.245, .10), (.205, .135)], CON, 8, (0, 0, 0), name="dai")
o = bpy.context.scene.objects[-1]
for v in o.data.vertices:
    v.co.y *= .53
    if v.co.x < -.12 and v.co.y < 0 and v.co.z > .05:
        v.co += V((.045, .02, -.035))
paint(o, CON2, lambda c, n: c.x < -.08 and c.y < -.02 and c.z > .03)
lathe([(.058, .12), (.046, .15)], IRON, 8, (0, .02, 0), name="ne")


# 八角の板：白いふちと赤い面。右下の角が、何かに当たって後ろへ曲がっている
def oct8(r):
    return [(r * math.cos(math.pi / 8 + i * math.pi / 4), r * math.sin(math.pi / 8 + i * math.pi / 4)) for i in range(8)]


def ita(polys, y0, y1, m, name):
    """面の外まわり（同じ点数の輪、外から内へ）を、正面 y0・裏 y1 の板にする。"""
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new((x, y0, z)) for x, z in polys])
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, vec=(0, y1 - y0, 0), verts=[g for g in r["geom"] if isinstance(g, bmesh.types.BMVert)])
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(.27, 0, -.27), plane_no=(1, 0, -1), dist=1e-5)
    o = obj(bm, m, name)
    for v in o.data.vertices:
        d = (v.co.x - v.co.z - .54) / 1.4142
        if d > 0:
            v.co.y += d * .9
    return move(o, (0, 0, TOP), (0, 1.5, 0))


R = .45 / math.cos(math.pi / 8)
ita(oct8(R), -.052, -.030, WHITE, "ita_shiro")
ita(oct8(R * .92), -.058, -.045, RED, "ita_aka")
ita(oct8(R * .985), -.036, -.0265, STEEL, "ita_ura")
# 手のひら：1枚の形
te = [(-.105, -.235), (.095, -.235), (.125, -.13), (.225, -.02), (.262, .055), (.228, .088), (.178, .055), (.128, .005),
      (.130, .175), (.108, .200), (.078, .178), (.066, .045), (.056, .235), (.030, .262), (.002, .238), (-.004, .050),
      (-.022, .222), (-.048, .246), (-.074, .220), (-.072, .036), (-.100, .150), (-.124, .170), (-.146, .145), (-.142, -.10)]
move(prism(te, .014, WHITE, name="te"), (-.03, -.060, TOP - .02), (0, 1.5, 0))
# 裏：横の骨2本と、柱をはさむ金具
for z in (TOP + .20, TOP - .20):
    p = at(z)
    box((0, -.018, z), (.56, .026, .05), IRON, 0, (0, 1.5, 0))
    box((p.x, .040, z), (.125, .052, .036), IRON, .006, name="kanagu")
    for s in (-1, 1):
        lathe([(.013, 0), (.010, .014)], YEL, 5, (p.x + s * .049, .064, z), (-90, 0, 0))


# 貼り紙のはがれた跡：柱に巻きついた、ぎざぎざの紙
def hari(z0, a0, a1, up, dn, m, r=.0395):
    n = len(up)
    bm = bmesh.new()
    g = []
    for k, rr in enumerate((r, r - .006)):
        for zz in (up, dn):
            row = []
            for i, dz in enumerate(zz):
                a = math.radians(a0 + (a1 - a0) * i / (n - 1))
                p = at(z0 + dz)
                row.append(bm.verts.new((p.x + rr * math.cos(a), p.y + rr * math.sin(a), z0 + dz)))
            g.append(row)
    ou, od, iu, idn = g
    for i in range(n - 1):
        for a, b in ((ou, od), (od, idn), (idn, iu), (iu, ou)):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    for i in (0, n - 1):
        bm.faces.new((ou[i], od[i], idn[i], iu[i]))
    return obj(bm, m, "hari")


hari(1.47, 200, 360, (.09, .10, .06, .09, .04), (-.10, -.05, -.09, -.03, -.08), PAPER)
hari(1.50, 225, 310, (.03, .045, .03), (-.03, -.02, -.045), RED, .042)
hari(1.24, 170, 290, (.03, .05, .02, .04), (-.02, -.04, -.03, -.01), YEL)
# 自転車の鍵：柱に巻いて、台の上に置き去り（自転車はもう無い）
L = []
for i in range(9):
    a = math.radians(-75 + 330 * i / 8)
    L.append((.02 + .115 * math.cos(a), .02 + .075 * math.sin(a), .149 + .012 * math.sin(a)))
L = [(x, max(-.095, min(.10, y)), z) for x, y, z in L]
tube(L, .0125, BLUE, 5, "kagi_himo")
box((.012, -.062, .150), (.095, .045, .055), YEL, .008, (0, 8, 0), name="kagi")
save(HERE, "tomare")
