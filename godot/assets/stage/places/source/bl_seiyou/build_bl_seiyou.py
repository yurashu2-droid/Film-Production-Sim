"""西洋の石の街角（正面だけ）・2回目。石1個＝切り分けた卵パック1枚。
左：木の骨のパン屋　中：石の門と時計の塔と丸い小塔　右：しっくいの家と露台　裏：一面の卵パックと、仕入れ先のにわとり"""
import os, sys, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
R = random.Random(11)
SA, SBB, SC, SD = mat("stone_a", "#B9AF9B"), mat("stone_b", "#A09C91"), mat("stone_c", "#C9B997"), mat("stone_dk", "#7F7A70")
MO, PULP = mat("mortar", "#6E655A"), mat("pulp", "#C4A384")
PLA, TIM = mat("plaster", "#EBDDB9"), mat("timber", "#6A4632")
WD, PLY = mat("wood", "#B57F47"), mat("ply", "#DDB37A")
ROOF, BRK, RED = mat("roof", "#B4543C"), mat("brick", "#8F4032"), mat("red", "#C0453F")
TEAL, GRN, GDK = mat("teal", "#2F827B"), mat("green", "#4FA35B"), mat("green_dk", "#37744A")
NV, YEL, WH = mat("navy", "#2D3444", .5), mat("yellow", "#E6A83F"), mat("white", "#F2EFE6")
GLOW = mat("glow", "#FFD98A", emit=.8)
STONES = (SA, SBB, SC, SD, PULP)
pi, cos, sin = math.pi, math.cos, math.sin


def ALL():
    return set(bpy.data.objects)


def B(x0, x1, y0, y1, z0, z1, m, bev=0, **k):
    return box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), m, bev, **k)


def beam(p, q, w, d, m, name="beam"):
    """p から q への角材。d は y がわの太さ（y に沿う材では x がわ）。"""
    p, q = V(p), V(q)
    t = (q - p).normalized()
    a = V((0, 1, 0)) if abs(t.y) < .3 else V((1, 0, 0))
    u = a.cross(t).normalized()
    a = t.cross(u).normalized()
    M = Matrix((u, a, t)).transposed().to_4x4()
    M.translation = (p + q) / 2
    o = box((0, 0, 0), (w, d, (q - p).length), m, 0, name=name)
    o.data.transform(M)
    return o


def ngon(r, n, a0=0.0):
    return [(r * cos(a0 + 2 * pi * k / n), r * sin(a0 + 2 * pi * k / n)) for k in range(n)]


def board(poly, y0, y1, m, holes=(), edge=None, back=PLY, name="board"):
    """板（xz の形）。holes は (x0,x1,z0,z1) の穴。裏は塗っていないベニヤ。"""
    o = prism(poly, y1 - y0, m, (0, (y0 + y1) / 2, 0), name=name)
    for a, b, c, d in holes:
        cut(o, B(a, b, y0 - .2, y1 + .2, c, d, edge or m))
    return paint(o, back, lambda c, n: n.y > .5) if back else o


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def yz(poly, w, m, x, name="corbel", bevel=0):
    """横から見た形 (y, z) を、x の幅 w に厚くした板。"""
    return prism(poly, w, m, (x, 0, 0), (0, 0, 90), bevel=bevel, name=name)


def quoin(corner, wx, wy, sx, z0, z1, m, out=.06, t=.035):
    """建物の角を回る石（上から見て L 形）。corner=(x,y) の角、sx=+1 は右の角。"""
    cx, cy = corner

    def ring(c, z):
        p = [(-out + c, -wx + c), (-out + c, out - c), (wy - c, out - c), (wy - c, -t), (t, -t), (t, -wx + c)]           # (y, x)
        return [(cx + sx * b, cy + a, z) for a, b in p]
    return loft([ring(.022, z0), ring(0, z0 + .022), ring(0, z1 - .022), ring(.022, z1)], m, name="quoin")


# ================= 石積み（石1個＝卵パック1枚） =================
def pack(nu, nv, keep):
    """升目を、大小の四角で埋める。(i, j, 幅, 高さ) の並び。"""
    free = {(i, j) for i in range(nu) for j in range(nv) if keep(i, j)}
    kinds = [((2, 2), 3), ((3, 2), 4.5), ((4, 2), 4), ((5, 2), 1.2), ((3, 3), 1.8), ((4, 3), 1.2), ((2, 3), 1), ((2, 1), .8), ((3, 1), 1.6), ((4, 1), 1.2), ((1, 2), .4), ((1, 1), .02)]
    out, last = [], None
    for j in range(nv):
        for i in range(nu):
            if (i, j) not in free:
                continue
            run = 0
            while (i + run, j) in free:
                run += 1
            c = [(k, w * (.25 if k == last else 1) * (.08 if run - k[0] == 1 else 1)) for k, w in kinds if all((i + a, j + b) in free for a in range(k[0]) for b in range(k[1]))]
            k = last = R.choices([q[0] for q in c], [q[1] for q in c])[0]
            free -= {(i + a, j + b) for a in range(k[0]) for b in range(k[1])}
            out.append((i, j, *k))
    return out


def tone(u, v):
    if v < .30:
        return 3
    q = R.random() + .28 * sin(1.7 * u + 2.3 * v)
    return 0 if q < .46 else 1 if q < .76 else 2 if q < 1.0 else 3


def muki(F, core, mi=None):
    """面を、core から見て外向きにそろえる。"""
    for f in F:
        if mi is not None:
            f.material_index = mi
        f.normal_update()
        if f.normal.dot(f.calc_center_median() - core) < 0:
            f.normal_flip()


def stone(bm, u0, u1, v0, v1, place, mi, nu=1, nv=1, k=0.0, d=None, gap=.018, cap=.24, kado=4):
    """1個の石。k は卵のいぼの高さ（0 は平ら＝ふたの所）。"""
    d = d or R.uniform(.035, .085)
    c, g = R.uniform(.022, .038), gap / 2
    u0, u1, v0, v1 = u0 + g, u1 - g, v0 + g, v1 - g
    cu, cv, w, h = (u0 + u1) / 2, (v0 + v1) / 2, u1 - u0, v1 - v0
    P = [(u + R.uniform(-.007, .007), v + R.uniform(-.007, .007)) for u, v in ((u0, v0), (u1, v0), (u1, v1), (u0, v1))]
    if R.random() < .34 and w > .3:                                        # すり減った角
        q, e = R.randrange(4), R.uniform(.045, .085)
        su, sv = (1 if P[q][0] < cu else -1), (1 if P[q][1] < cv else -1)
        a, b = (P[q][0], P[q][1] + sv * e), (P[q][0] + su * e * 1.2, P[q][1])
        P[q:q + 1] = [a, b] if q in (0, 2) else [b, a]
    tu, tv = R.uniform(-.016, .016), R.uniform(-.014, .014)

    def lift(u, v):
        return d + tu * (u - cu) / w + tv * (v - cv) / h

    def ins(u, v):
        return (u - math.copysign(c, u - cu), v - math.copysign(c, v - cv))
    rings = [[bm.verts.new(place(u, v, -.02)) for u, v in P], [bm.verts.new(place(u, v, lift(u, v) * .5)) for u, v in P],
             [bm.verts.new(place(*ins(u, v), lift(*ins(u, v)))) for u, v in P]]
    n, F = len(P), []
    for a, b in zip(rings, rings[1:]):
        F += [bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])) for i in range(n)]
    F.append(bm.faces.new(rings[2]))
    muki(F, V(place(cu, cv, -.03)), mi)
    if k:
        pu, pv = (w - 2 * c) / nu, (h - 2 * c) / nv
        for i in range(nu):
            for j in range(nv):
                x, z = u0 + c + (i + .5) * pu, v0 + c + (j + .5) * pv
                maru = ((-1, -1), (1, -1), (1, 1), (-1, 1)) if kado == 4 else [(a * 1.10, b * 1.10) for a, b in ngon(1, kado, pi / kado)]
                q = [[bm.verts.new(place(x + a * pu * s, z + b * pv * s, lift(x, z) + o)) for a, b in maru] for s, o in ((.42, -.006), (cap, k))]
                muki([bm.faces.new((q[0][e], q[0][(e + 1) % kado], q[1][(e + 1) % kado], q[1][e])) for e in range(kado)] + [bm.faces.new(q[1])], V(place(x, z, lift(x, z) - .02)), mi)


def done(bm, mats, name):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def ishi(u0, v0, nu, nv, pu, pv, place, keep=lambda i, j: True, flat=lambda u, v: False, bare=(), plain=.5):
    """石積みの面。bare は、塗り残した石にする升目。"""
    bm = bmesh.new()
    for i, j, a, b in pack(nu, nv, keep):
        x0, x1, z0, z1 = u0 + i * pu, u0 + (i + a) * pu, v0 + j * pv, v0 + (j + b) * pv
        cu, cv = (x0 + x1) / 2, (z0 + z1) / 2
        nude = any(i <= p < i + a and j <= q < j + b for p, q in bare)
        near = math.hypot(cu - 2.7, cv - 1.2) < 1.15 and plain < 1
        k = .050 if nude else 0 if flat(cu, cv) or R.random() < (.30 if near else plain) else R.choice((.028, .034)) if near else R.choice((.016, .020, .024))
        stone(bm, x0, x1, z0, z1, place, 4 if nude else tone(cu, cv), a, b, k, d=R.uniform(.030, .058) if flat(cu, cv) else None, cap=.24 if near or nude else .31, kado=8 if nude else 6 if near else 4)
    return done(bm, STONES, "ishi")


def FRONT(y0):
    return lambda u, v, o: (u, y0 - o, v)


def SIDE(x0, s):
    return lambda u, v, o: (x0 + s * o, u, v)


# ================= 小さな道具 =================
def casing(x, z0, z1, w, y0, y1, t, m, sill=None, head=None):
    """窓・戸の穴のまわりの枠。穴の内側の面までが枠の厚み＝くぼみになる。"""
    a, b = x - w / 2, x + w / 2
    B(a - t, a, y0, y1, z0 - .02, z1 + .02, m)
    B(b, b + t, y0, y1, z0 - .02, z1 + .02, m)
    B(a - t - .02, b + t + .02, y0 - .025, y1, z1, z1 + (head or t), m)
    B(a - t - .04, b + t + .04, y0 - .06, y1, z0 - (sill or t), z0, m)


def window(x, z0, z1, w, y, frame, cols=2, rows=2, glass=NV, curtain=None):
    paint(B(x - w / 2 - .02, x + w / 2 + .02, y - .02, y + .03, z0 - .02, z1 + .02, glass, name="pane"), PLY, lambda c, n: n.y > .5)
    if curtain:                                                        # 左右にしぼったカーテン
        for q in (-1, 1):
            k = [(q * w * a, z0 + (z1 - z0) * b) for a, b in ((.47, .02), (.47, .98), (.10, .98), (.20, .72), (.36, .48), (.30, .02))]
            prism(k if q > 0 else k[::-1], .016, curtain, (x, y - .025, 0), name="curtain")
    f, H = .055, z1 - z0
    for a in (x - w / 2, x + w / 2 - f):
        B(a, a + f, y - .07, y, z0, z1, frame)
    for c in (z0, z1 - f):
        B(x - w / 2, x + w / 2, y - .075, y, c, c + f, frame)
    for k in range(1, cols):
        a = x - w / 2 + w * k / cols
        B(a - .02, a + .02, y - .055, y, z0, z1, frame)
    for k in range(1, rows):
        c = z0 + H * k / rows
        B(x - w / 2, x + w / 2, y - .05, y, c - .02, c + .02, frame)


def shutter(x, z0, z1, w, y, rot=0, m=TEAL, slats=4):
    """鎧戸：枠と、ななめの羽板。"""
    f = .055
    q = [B(x - w / 2 + .01, x + w / 2 - .01, y - .025, y + .015, z0 + .01, z1 - .01, GDK)]
    q += [B(a, a + f, y - .06, y + .01, z0, z1, m) for a in (x - w / 2, x + w / 2 - f)]
    zm = z0 + (z1 - z0) * .5
    q += [B(x - w / 2, x + w / 2, y - .065, y + .005, c, c + f, m) for c in (z0, zm - f / 2, z1 - f)]
    for a, b in ((z0 + f, zm - f / 2), (zm + f / 2, z1 - f)):
        for k in range(slats):
            z = a + (b - a) * (k + .5) / slats
            bm, h = bmesh.new(), (b - a) / slats * .5                         # 羽板は厚みの無い板
            muki([bm.faces.new([bm.verts.new((x + u * (w / 2 - f + .01), y - .036 + v * .022, z + v * h)) for u, v in ((-1, -1), (-1, 1), (1, 1), (1, -1))])], V((x, y + 1, z)))
            q.append(done(bm, (m,), "slat"))
    for o in q:
        move(o, rot=(0, rot, 0), about=(x, y, z1))
    return q


def flower(c, r, m):
    bm = bmesh.new()
    q = [bm.verts.new((r * a, r * b, .5 * r * k)) for k, (a, b) in enumerate(((1, .2), (-.2, 1), (-1, -.2), (.2, -1)))]
    for z, k in ((r, 1), (-r, -1)):
        t = bm.verts.new((0, 0, z * 1.1))
        for i in range(4):
            bm.faces.new((q[i], q[(i + 1) % 4], t)[::k])
    return obj(bm, m, "flower", c)


def pot(x, y, z, s=1.0, fl=RED):
    lathe([(.10 * s, 0), (.15 * s, .20 * s), (.17 * s, .20 * s), (.17 * s, .26 * s)], YEL if fl is RED else RED, 7, (x, y, z), name="pot")
    lathe([(.13 * s, .2 * s), (.21 * s, .32 * s), (.16 * s, .43 * s), (.05 * s, .47 * s)], GDK, 6, (x, y, z), name="bush")
    for k in range(5):
        q = k * 1.7 + x
        flower((x + .14 * s * cos(q), y + .14 * s * sin(q), z + (.42 + .05 * (k % 2)) * s), .08 * s, fl)


def hanabako(x0, x1, y, z, n):
    """窓の下の花箱。"""
    B(x0, x1, y - .22, y, z - .17, z, WD, .012, name="hanabako")
    for x in (x0 + .12, x1 - .12):
        beam((x, y + .02, z - .34), (x, y - .17, z - .16), .04, .04, TIM)
    m = n + 1
    loft([[(x0 + .03 + (x1 - x0 - .06) * k / m, y - .11 + a * r, z + .01 + b * r) for a, b in ngon(1, 6)] for k, r in enumerate([.05] + [R.uniform(.09, .14) for _ in range(m - 1)] + [.05])], GDK, name="hedge")
    for k in range(n):
        flower((x0 + (x1 - x0) * (k + .7) / (n + .4), y - .19 + .07 * (k % 2), z + .065 + .03 * (k % 3)), .075, (RED, WH, YEL)[k % 3])


def leaf(p, s, rz, tilt):
    """ビニールひもの結び目：とがった平たい葉。"""
    bm = bmesh.new()
    o = [bm.verts.new(q) for q in ((0, 0, .1 * s), (.42 * s, 0, -.35 * s), (0, 0, -1.1 * s), (-.42 * s, 0, -.35 * s))]
    f = bm.verts.new((0, -.18 * s, -.4 * s))
    for i in range(4):
        bm.faces.new((o[i], o[(i + 1) % 4], f))
    return obj(bm, R.choice((GRN, GRN, GDK)), "leaf", p, (tilt[0], tilt[1], rz))


def fukuro(x, y, z, rz=0, s=1.0, m=None, mark=True):
    """口をしばった粉の袋。麦の穂の印。"""
    old = ALL()
    o8 = ((-1, -.55), (-.62, -1), (.62, -1), (1, -.55), (1, .55), (.62, 1), (-.62, 1), (-1, .55))
    loft([[(sx * w + dx, sy * d, h) for sx, sy in o8] for w, d, h, dx in ((.19, .12, 0, 0), (.245, .175, .07, .01), (.235, .17, .24, -.01), (.19, .13, .36, 0), (.06, .05, .425, .01), (.13, .055, .52, .02))], m or WH, name="fukuro")
    lathe([(.066, .405), (.074, .425), (.066, .445)], NV, 7, (.01, 0, 0), name="fukuro")
    if mark:
        beam((0, -.176, .07), (0, -.176, .22), .014, .012, YEL, "fukuro")
        for k in range(3):
            for q in (-1, 1):
                prism([(0, 0), (.035, .022), (.05, .06), (.012, .045)], .014, YEL, (0, -.176, .10 + .045 * k), name="fukuro") if q > 0 else prism([(0, 0), (-.012, .045), (-.05, .06), (-.035, .022)], .014, YEL, (0, -.176, .10 + .045 * k), name="fukuro")
    for o in ALL() - old:
        move(o, (x, y, z), (0, 0, rz), scale=(s, s, s))


def knob(x, y, z):
    lathe([(.02, 0), (.05, .04), (.02, .07)], YEL, 6, (x, y, z), (90, 0, 0), name="knob")


def sandbag(x, y, z=0, rz=0):
    oct8 = ((-1, -.6), (-.6, -1), (.6, -1), (1, -.6), (1, .6), (.6, 1), (-.6, 1), (-1, .6))
    loft([[(sx * w, sy * d, h) for sx, sy in oct8] for w, d, h in ((.24, .14, 0), (.30, .19, .07), (.20, .10, .15))], WH, loc=(x, y, z), rot=(0, 0, rz), name="sandbag")
    box((x, y, z + .085), (.09, .40, .15), NV, 0, (0, 0, rz), name="strap")


def tamago(x, y, z, rot=(0, 0, 0)):
    lathe([(.03, -.095), (.075, -.04), (.07, .02), (.025, .09)], WH, 6, (x, y, z), rot, name="tamago")


def lantern(x, y, z, wall):
    """壁の灯：腕木から下がる六角の灯。wall は壁の面の y。"""
    beam((x, wall + .02, z + .20), (x, y - .03, z + .20), .035, .035, NV)
    beam((x, wall + .01, z + .03), (x, y + .10, z + .20), .028, .028, NV)
    B(x - .05, x + .05, wall - .025, wall + .02, z - .03, z + .27, NV)
    lathe([(.02, .02), (.02, .15)], NV, 4, (x, y, z + .06), name="lant")
    lathe([(.11, 0), (.09, .04), (.02, .10)], NV, 6, (x, y, z + .02), name="lant")
    lathe([(.055, -.20), (.09, .03)], YEL, 6, (x, y, z), name="lant")
    for k in range(6):
        a = pi * 2 * (k + .5) / 6
        beam((x + .058 * cos(a), y + .058 * sin(a), z - .21), (x + .094 * cos(a), y + .094 * sin(a), z + .03), .014, .014, NV)
    lathe([(.02, -.26), (.06, -.23), (.065, -.19)], NV, 6, (x, y, z), name="lant")


def kubomi(bm, g, a, b, s, hi, mid, lo):
    """卵を入れるへこみ1つ：角がとがり、辺がくぼむ。面の並び（最後が底）。g(u, v, y) は点。"""
    P = [(a, b), (a + 1, b), (a + 1, b + 1), (a, b + 1)]
    q = [g(*p, hi) for p in P]
    e = [g((P[k][0] + P[(k + 1) % 4][0]) / 2, (P[k][1] + P[(k + 1) % 4][1]) / 2, mid) for k in range(4)]
    t = [g(a + u, b + v, lo) for u, v in ((s, s), (1 - s, s), (1 - s, 1 - s), (s, 1 - s))]
    F = []
    for k in range(4):
        n = (k + 1) % 4
        F += [(q[k], e[k], t[k]), (e[k], t[n], t[k]), (e[k], q[n], t[n])]
    out = []
    for f in F + [tuple(t)]:
        f = bm.faces.new(f)
        f.normal_update()
        if f.normal.y < 0:
            f.normal_flip()
        out.append(f)
    return out


def carton(nx, nz, c, m, naka, h=.088):
    """卵パック1枚。xz の面に立て、まん中が原点。naka=False はコップの底のがわ（-y 向き）、True は卵を入れるがわ（+y 向き）。"""
    bm = bmesh.new()
    x0, z0 = -nx * c / 2, -nz * c / 2
    if naka:
        vs = {}

        def g(u, v, y):
            k = (round(u, 3), round(v, 3), y)
            if k not in vs:
                vs[k] = bm.verts.new((x0 + u * c, y, z0 + v * c))
            return vs[k]
        for i in range(nx):
            for j in range(nz):
                kubomi(bm, g, i, j, .27, .05, .015, -h)
        return done(bm, (m,), "carton")
    P = [[bm.verts.new((sx * q, y, sz * r)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for q, r, y in ((-x0, -z0, .012), (-x0, -z0, 0))]
    muki([bm.faces.new(P[0]), bm.faces.new(P[1])] + [bm.faces.new((P[0][k], P[0][(k + 1) % 4], P[1][(k + 1) % 4], P[1][k])) for k in range(4)], V((0, .006, 0)))
    for i in range(nx):
        for j in range(nz):
            q = [[bm.verts.new((x0 + (i + .5) * c + a * c, y, z0 + (j + .5) * c + b * c)) for a, b in ngon(rr, 8, pi / 8)] for rr, y in ((.47, .001), (.40, -h * .55), (.21, -h))]
            F = [bm.faces.new((u[k], u[(k + 1) % 8], v[(k + 1) % 8], v[k])) for u, v in zip(q, q[1:]) for k in range(8)]
            muki(F + [bm.faces.new(q[2])], V((x0 + (i + .5) * c, .01, z0 + (j + .5) * c)))
    return done(bm, (m,), "carton")


def loaf(x, y, z, l, r, rot=(0, 90, 0)):
    lathe([(r * .5, -l / 2), (r, -l * .28), (r, l * .28), (r * .5, l / 2)], YEL, 6, (x, y, z), rot, name="loaf")


# ================= 門（x -2.1〜1.9、まん中 -0.1） =================
CX = -.1
PU, PV = 4 / 21, 4.22 / 22


def gkeep(i, j):
    x0, x1, z0, z1 = -2.1 + i * PU - CX, -2.1 + (i + 1) * PU - CX, j * PV - 1.7, (j + 1) * PV - 1.7
    dx = 0 if x0 < 0 < x1 else min(abs(x0), abs(x1))
    return dx > 1.23 if z0 < 0 else math.hypot(dx, z0) > 1.24


N = 14
hole = [(CX + 1.22 * cos(pi * k / N), 1.7 + 1.22 * sin(pi * k / N)) for k in range(N + 1)]
board([(1.9, 0), (1.9, 4.22), (-2.1, 4.22), (-2.1, 0), (CX - 1.22, 0)] + hole[::-1] + [(CX + 1.22, 0)], 0, .08, MO, name="mejiita")
ishi(-2.1, 0, 21, 22, PU, PV, FRONT(0), gkeep, flat=lambda u, v: v > 3.4 and abs(u - CX) < .5 or v > 3.9, bare=[(1, 13)], plain=.66)
for s in (-1, 1):                                                      # 脇石と迫元
    z = 0
    for k, h in enumerate((.46, .40, .44, .40)):
        w = .50 if k % 2 == 0 else .38
        a, b = sorted((CX + s * 1.2, CX + s * (1.2 + w)))
        B(a, b, -.24 - .015 * (k % 2), .04, z, z + h - .014, (SD, SBB, SA, SBB)[k], .035, name="wakiishi")
        z += h
    a, b = sorted((CX + s * 1.17, CX + s * 1.80))
    B(a, b, -.30, .04, 1.69, 1.86, SC, .03, name="hakumoto")
    lathe([(.17, 0), (.17, .12), (.13, .38), (.15, .44), (.10, .52), (.03, .56)], SD, 8, (CX + s * 1.52, -.42, 0), name="kurumadome")
for k in range(11):                                                    # 迫石
    a0, a1 = [math.radians(5.4) + (pi - 2 * math.radians(5.4)) * (k + e) / 11 for e in (.01, .99)]
    key = k == 5
    r1 = 1.76 if key else 1.66 + .055 * (k % 2) - .055 * ((k + 1) % 2)
    c = [(r * cos(a), 1.7 + r * sin(a)) for r, a in ((1.2, a0), (r1, a0), (r1, a1), (1.2, a1))]
    d = .38 if key else .29 + .02 * (k % 2)
    prism(c, d, SC if key else (SA, SBB)[k % 2], (CX, .04 - d / 2, 0), bevel=.028, name="hakuishi")
arc = [(cos(pi * k / N), sin(pi * k / N)) for k in range(N + 1)]        # 内張り：手前は灰色、奥は塗り残し
prof, prou = [[(r, 0)] + [(r * a, 1.7 + r * b) for a, b in arc] + [(-r, 0)] for r in (1.2, 1.25)]
jag = [.36 + R.uniform(-.09, .09) for _ in prof]
n = len(prof)
for y0, y1, m in (([.04] * n, jag, SBB), (jag, [.72] * n, PLY)):
    bm = bmesh.new()
    g = [[bm.verts.new((CX + p[0], yy[k], p[1])) for k, p in enumerate(pr)] for pr, yy in ((prof, y0), (prof, y1), (prou, y1), (prou, y0))]
    for a in range(4):
        for k in range(n - 1):
            bm.faces.new((g[a][k], g[a][k + 1], g[(a + 1) % 4][k + 1], g[(a + 1) % 4][k]))
    bm.faces.new([g[a][0] for a in range(4)])
    bm.faces.new([g[a][-1] for a in range(4)])
    obj(bm, m, "lining")
x = CX - 1.17                                                          # 敷石
for k, w in enumerate((.52, .44, .50, .40, .48)):
    B(x, x + w - .02, -.30 + .04 * (k % 2), .70, 0, .028, (SBB, SA)[k % 2], name="shikiishi")
    x += w


def shield(k, y, m):
    p = [(-.30, .32), (0, .37), (.30, .32), (.29, -.02), (.17, -.24), (0, -.36), (-.17, -.24), (-.29, -.02)]
    prism([(x * k, z * k) for x, z in p], .12, m, (CX, y, 3.84), name="shield")


HEN = [(-.17, .02), (-.20, .16), (-.09, .07), (.03, .08), (.06, .17), (.12, .19), (.19, .12), (.13, .08), (.13, -.03), (.05, -.12), (.03, -.22), (-.03, -.22), (-.02, -.12), (-.11, -.09)]
shield(1.10, -.21, YEL)                                                # 盾の紋：かんむりのにわとり
shield(.93, -.25, RED)
prism(HEN, .05, WH, (CX, -.315, 3.81), name="crest")
prism([(.04, .16), (.03, .28), (.07, .23), (.09, .29), (.11, .23), (.15, .27), (.14, .16)], .05, YEL, (CX, -.315, 3.81), name="crown")
for x in [-2.0 + .36 * k for k in range(10)]:                          # 持ち送り
    if abs(x - CX) > .46 and x < 1.3:
        yz([(.02, 3.94), (-.10, 3.97), (-.15, 4.06), (-.28, 4.11), (-.28, 4.23), (.02, 4.23)], .17, SBB, x)
x = -2.14
for k, w in enumerate((.78, .66, .74, .60, .66)):                      # 笠石
    B(x, x + w - .012, -.34 - .015 * (k % 2), .22, 4.22, 4.36, (SA, SC, SA, SBB, SA)[k], .025, name="kasaishi")
    x += w
B(-2.06, -1.38, -.32, -.10, 4.34, 4.60, SBB, .02, name="kyouheki")          # 胸壁のぎざぎざ
for a, b, h in ((-2.06, -1.82, 4.88), (-1.62, -1.38, 4.84)):
    B(a, b, -.32, -.10, 4.58, h, SA, .02, name="kyouheki")
    B(a - .035, b + .035, -.36, -.06, h - .02, h + .08, SC, .025, name="kyouheki")
prism([(-.20, 0), (.20, 0), (.20, -1.05), (0, -.85), (-.20, -1.05)], .03, TEAL, (-1.86, -.21, 3.66), name="banner")
prism([(0, -.28), (.10, -.42), (0, -.56), (-.10, -.42)], .03, YEL, (-1.86, -.23, 3.66), name="banner")
beam((-2.12, -.21, 3.67), (-1.60, -.21, 3.67), .05, .05, NV)
for x in (-2.06, -1.66):
    beam((x, -.21, 3.67), (x, -.02, 3.67), .04, .04, NV)

# ================= 時計の塔 =================
T0, T1, TY, TB, TZ, TT, ZC = -1.25, 1.05, -.12, .62, 4.30, 5.74, 5.03
old = ALL()
board(rect(T0, T1, TZ, TT), TY, TY + .06, MO, name="mejiita")
pu, pv = (T1 - T0) / 12, (TT - 4.36) / 8


def tkeep(i, j):
    x0, x1, z0, z1 = T0 + i * pu - CX, T0 + (i + 1) * pu - CX, 4.36 + j * pv - ZC, 4.36 + (j + 1) * pv - ZC
    return math.hypot(0 if x0 < 0 < x1 else min(abs(x0), abs(x1)), 0 if z0 < 0 < z1 else min(abs(z0), abs(z1))) > .50


ishi(T0, 4.36, 12, 8, pu, pv, FRONT(TY), tkeep, flat=lambda u, v: math.hypot(u - CX, v - ZC) < .95, bare=[(9, 7)], plain=.6)
for s, x in ((-1, T0), (1, T1)):                                        # 側面。左には鐘の窓
    holes = [(.10, .42, 4.72, 5.34)] if s < 0 else []
    o = board(rect(TY + .02, TB, TZ, TT), 0, .05, MO, holes, back=PLY)
    move(o, rot=(0, 0, 90 if s > 0 else -90))
    if s < 0:                                                           # (u, y) → 左の面：u は y の向きにそろえる
        for v in o.data.vertices:
            v.co.y = -v.co.y
        o.data.flip_normals()
    move(o, (x, 0, 0))
    q = (TB - TY) / 4
    ishi(TY, 4.36, 4, 8, q, pv, SIDE(x, s), lambda i, j, s=s, q=q: s > 0 or not (TY + (i + 1) * q > .10 and TY + i * q < .42 and 4.36 + (j + 1) * pv > 4.74 and 4.36 + j * pv < 5.36), plain=1 if s > 0 else .5)
    for k in range(6):                                                  # 角の柱
        w = .26 if k % 2 else .19
        quoin((x, TY), w, w + .04, s, 4.35 + k * .232, 4.35 + (k + 1) * .232 - .008, (SC, SA)[k % 2], out=.10)
for a, b, c, d in ((.04, .11, 4.66, 5.40), (.41, .48, 4.66, 5.40), (.04, .48, 4.62, 4.72), (.04, .48, 5.33, 5.42)):
    B(T0 - .11, T0 + .075, a, b, c, d, SC, name="kanemado")
for k in range(3):
    box((T0 - .02, .26, 4.80 + k * .11), (.09, .32, .02), TEAL, 0, (0, -34, 0), name="haita")
lathe([(.14, 0), (.13, .03), (.10, .20), (.05, .24)], RED, 8, (T0 + .20, .26, 4.98), name="kane")       # 鐘＝伏せた植木鉢
beam((T0 + .20, .06, 5.30), (T0 + .20, .50, 5.30), .04, .04, WD)
beam((T0 + .20, .26, 5.30), (T0 + .20, .26, 5.20), .03, .03, NV)
for y in (.07, .49):
    B(T0 + .02, T0 + .24, y - .02, y + .02, 5.27, 5.33, WD)
B(T0 - .20, T1 + .20, TY - .22, TB + .14, TT + .04, TT + .13, SA, .025, name="jabara")
B(T0 - .14, T1 + .14, TY - .16, TB + .08, TT - .03, TT + .05, SC, name="jabara")
for k in range(8):
    x = T0 + .02 + (T1 - T0 - .04) * k / 7
    yz([(TY, 5.56), (TY - .10, 5.60), (TY - .13, 5.74), (TY, 5.74)], .11, SBB, x)
RZ = TT + .13                                                          # 屋根：反りのある四角すい。裏はまっすぐ切ったベニヤ
tier = [(1.44, -.50, 0), (1.10, -.32, .19), (.80, -.13, .43), (.46, .08, .68), (.10, .24, .88)]
for k, (p, q) in enumerate(zip(tier, tier[1:])):
    ring = lambda hw, yf, z: [(CX - hw, yf, RZ + z), (CX + hw, yf, RZ + z), (CX + hw, .50, RZ + z), (CX - hw, .50, RZ + z)]     # noqa: E731
    o = loft([ring(p[0] + .035, p[1] - .035, p[2] - .03), ring(p[0] + .035, p[1] - .035, p[2] + .015), ring(q[0], q[1], q[2] + .01)], (TEAL, GDK)[k % 2], name="yane")
    paint(o, PLY, lambda c, n: n.y > .7)
for s in (-1, 1):                                                      # 角のむね
    for p, q in zip(tier, tier[1:]):
        beam((CX + s * p[0], p[1], RZ + p[2] + .03), (CX + s * q[0], q[1], RZ + q[2] + .03), .07, .07, TEAL)
VX = .30                                                               # 風見鶏：段ボールの切り抜き
lathe([(.12, 0), (.07, .05), (.09, .12), (.03, .17)], YEL, 7, (CX, VX, RZ + .84), name="finial")
beam((CX, VX, RZ + .90), (CX, VX, 7.0), .03, .03, NV)
beam((CX - .30, VX, 6.90), (CX + .30, VX, 6.90), .028, .028, NV)
prism([(0, .09), (.13, 0), (0, -.09)], .03, RED, (CX + .28, VX, 6.90), name="ya")
prism([(0, 0), (.12, .07), (.12, -.07)], .03, RED, (CX - .36, VX, 6.90), name="ya")
o = prism([(x * .98, z * .84) for x, z in HEN], .035, PULP, (CX, VX, 7.085), name="kazamidori")
prism([(.05, .14), (.055, .20), (.085, .165), (.11, .205), (.13, .16), (.15, .12)], .046, RED, (CX, VX, 7.065), name="kazamidori")
for o in ALL() - old:
    if o.name.startswith("kazamidori"):
        move(o, rot=(0, 7, 0), about=(CX, VX, 6.9))
YC = TY - .16                                                           # 時計：紙皿（ひだのついたふち）
prism(ngon(.635, 24), .10, MO, (CX, TY - .035, ZC), name="tokeiana")
B(CX - .03, CX + .03, YC + .066, YC + .12, ZC - .03, ZC + .03, WD, name="tokeiana")
for k in range(12):
    a0, a1 = [2 * pi * (k + e) / 12 for e in (.02, .98)]
    prism([(r * cos(a), r * sin(a)) for r, a in ((.60, a0), (.725, a0), (.725, a1), (.60, a1))], .20, (SA, SC)[k % 2], (CX, TY - .10, ZC), name="tokeiwa")


def dish(rad, y, w):
    n = 20
    return [(CX + rad * (1 + w * (k % 2)) * cos(2 * pi * k / n), y - w * .5 * (k % 2), ZC + rad * (1 + w * (k % 2)) * sin(2 * pi * k / n)) for k in range(n)]


old2 = ALL()
loft([dish(.38, YC + .07, 0), dish(.58, YC - .02, .05), dish(.60, YC - .035, .05), dish(.42, YC + .035, 0)], WH, name="plate")
for k in range(12):
    a = pi * k / 6
    s = .035 if k % 3 == 0 else .02
    box((CX + .335 * sin(a), YC + .032, ZC + .335 * cos(a)), (s * 1.3, .03, s * 3.2), RED if k % 3 == 0 else NV, 0, (0, math.degrees(a), 0))
fk = prism([(-.022, -.10), (.022, -.10), (.018, .16), (.06, .22), (.06, .36), (.034, .36), (.030, .25), (.013, .25), (.013, .36), (-.013, .36), (-.013, .25), (-.030, .25), (-.034, .36), (-.06, .36), (-.06, .22), (-.018, .16)], .022, NV, (CX, YC - .01, ZC), name="fork")
move(fk, rot=(0, 52, 0), about=(CX, YC, ZC), scale=(1.15, 1, 1.15))
sp = prism([(-.02, -.08), (.02, -.08), (.018, .10), (.055, .15), (.06, .21), (.03, .26), (-.03, .26), (-.06, .21), (-.055, .15), (-.018, .10)], .022, NV, (CX, YC - .035, ZC), name="spoon")
move(sp, rot=(0, -58, 0), about=(CX, YC, ZC), scale=(1.1, 1, 1.1))
lathe([(.045, 0), (.045, .09), (.02, .115)], RED, 8, (CX, YC + .045, ZC), (90, 0, 0), name="pin")
for o in ALL() - old2:
    move(o, scale=(.92, 1, .92), about=(CX, YC, ZC))
B(T0 + .02, T1 - .02, TY + .06, TY + .15, ZC - .06, ZC + .06, WD)
for s in (-1, 1):
    box((CX + s * .16, TY + .155, ZC), (.10, .02, .42), YEL, 0, (0, s * 12, 0))
for o in ALL() - old:
    move(o, rot=(0, 1.1, 0), about=(CX, 0, 4.36))

# ================= 丸い小塔（中心 1.78, .02） =================
UX, UY = 1.78, .02


def fan(r, z, a0=180, a1=360, n=10):
    return [(UX + r * cos(math.radians(a0 + (a1 - a0) * k / n)), UY + r * sin(math.radians(a0 + (a1 - a0) * k / n)), z) for k in range(n + 1)]


cone = [(.17, 2.18), (.26, 2.38), (.29, 2.39), (.40, 2.57), (.45, 2.58), (.53, 2.78)]
for k in range(0, 6, 2):                                               # 段のついた台
    loft([fan(*cone[k]), fan(cone[k + 1][0], cone[k + 1][1] - .05), fan(*cone[k + 1])], (SD, SBB, SA)[k // 2], name="shoutou")
loft([fan(.08, 1.98), fan(.165, 2.04), fan(.18, 2.13), fan(.12, 2.21)], SC, name="shoutou")
loft([fan(.43, 2.76), fan(.43, 4.30)], MO, name="shoutou")
o = loft([fan(.43, 4.20, 165, 375), fan(.43, 4.90, 165, 375)], MO, name="shoutou")
paint(o, PLY, lambda c, n: n.y > .9)


def ROUND(u, v, o):
    return (UX + (.43 + o) * cos(u / .46), UY + (.43 + o) * sin(u / .46), v)


bm = bmesh.new()
z = 2.78
for j, h in enumerate((.40, .44, .36, .46, .40)):
    a0, a1 = (182, 358) if z < 4.1 else (168, 372)
    n = 5 + (j % 2)
    if z > 4.1:
        n += 1
    edges = [a0] + [a0 + (a1 - a0) * (k + R.uniform(-.14, .14)) / n for k in range(1, n)] + [a1]
    for e0, e1 in zip(edges, edges[1:]):
        u0, u1 = math.radians(e0) * .46, math.radians(e1) * .46
        slit = j in (1,) and e0 < 284 < e1 or j == 3 and e0 < 318 < e1
        if slit:                                                       # 矢狭間：左右の石のあいだの紺の溝
            um = math.radians(284 if j == 1 else 318) * .46
            u0, u1 = min(u0, um - .12), max(u1, um + .12)
            stone(bm, u0, um - .035, z, z + h, ROUND, 2, d=.055)
            stone(bm, um + .035, u1, z, z + h, ROUND, 2, d=.055)
            stone(bm, um - .05, um + .05, z + .03, z + h - .03, ROUND, 5, d=.012, gap=0)
        else:
            stone(bm, u0, u1, z, z + h, ROUND, tone((u0 + u1) * 2, z), 2, 2, R.choice((0, 0, .026)), d=R.uniform(.03, .055))
    z += h
done(bm, STONES + (NV,), "shoutou")
for r0, r1, za, zb, m in ((.50, .55, 4.80, 4.86, SBB), (.57, .57, 4.86, 4.96, SC)):
    paint(loft([fan(r0, za, 165, 375, 12), fan(r1, zb, 165, 375, 12)], m, name="shoutou"), PLY, lambda c, n: n.y > .9)
for a in range(195, 360, 30):
    q = math.radians(a)
    box((UX + .50 * cos(q), UY + .50 * sin(q), 4.76), (.10, .12, .10), SA, 0, (0, 0, a + 90), name="shoutou")
cone = [(.66, 4.95), (.47, 5.28), (.51, 5.27), (.31, 5.62), (.35, 5.61), (.03, 6.14)]
for k in range(0, 6, 2):
    o = loft([fan(cone[k][0], cone[k][1] - .02, 165, 375, 12), fan(*cone[k], 165, 375, 12), fan(*cone[k + 1], 165, 375, 12)], (TEAL, GDK, TEAL)[k // 2], name="shoutou_yane")
    paint(o, PLY, lambda c, n: n.y > .9)
lathe([(.03, 0), (.065, .05), (.065, .09), (.02, .14)], YEL, 7, (UX, UY - .02, 6.08), name="finial")
beam((UX, UY - .02, 6.15), (UX, UY - .02, 6.50), .022, .022, NV)
prism([(0, 0), (.30, -.05), (.20, -.10), (.32, -.17), (0, -.20)], .018, RED, (UX, UY - .02, 6.49), name="kohata")

# ================= パン屋（x -6.9〜-2.1） =================
L0, L1, LM, J = -6.9, -2.1, -4.45, -.36                                # J は2階の前の面
bx0, bx1, by = -6.42, -4.36, -.62                                      # 出窓
board(rect(L0, L1, 0, 2.69), 0, .05, PLA, [(bx0 + .015, bx1 - .015, .90, 2.11), (-3.74, -2.78, -.1, 2.34)])
x = L0 - .03                                                           # 腰石
for k, w in enumerate((.60, .86, .52, .78, .40)):
    b = min(x + w, -3.80)
    B(x, b - .014, -.18 - .02 * (k % 2), .03, 0, (.40, .34, .43, .37, .40)[k], (SD, SBB, SD, SBB, SA)[k], .03, name="koshiishi")
    x += w
B(-2.70, L1 + .02, -.19, .03, 0, .41, SD, .03, name="koshiishi")
for x, w in ((-6.80, .2), (-4.02, .17), (-2.2, .2)):
    B(x - w / 2, x + w / 2, -.12, .02, .32, 2.62, TIM, .012)
B(L0 - .02, L1 + .02, -.15, .06, 2.50, 2.72, TIM, .02)
beam((-4.28, -.05, 1.30), (-4.10, -.05, 2.52), .09, .10, TIM)
for k in range(8):                                                     # 根太の頭
    x = -6.72 + k * .645
    B(x - .08, x + .08, J - .13, .14, 2.60, 2.78, TIM, .015)
B(bx0 - .06, bx1 + .06, by - .06, .14, .82, .94, TIM, .015)
loft([[(a, b, z) for a, b in ((bx0 + i, y), (bx1 - i, y), (bx1 - i, .01), (bx0 + i, .01))] for i, y, z in ((.3, -.12, .50), (0, by, .83))], TEAL, name="bay")
for x in (-6.0, -5.39, -4.78):                                         # 出窓を受ける腕木
    yz([(-.02, .42), (-.16, .42), (-.30, .60), (-.56, .74), (-.56, .84), (-.02, .84)], .09, TIM, x)
paint(B(bx0 + .006, bx1 - .006, .12, .16, .88, 2.14, NV), PLY, lambda c, n: n.y > .5)         # 店の中：奥の板とわきの板
for x in (bx0 + .02, bx1 - .02):
    B(x - .02, x + .02, .02, .14, .90, 2.12, WD)
B(bx0, bx1, .02, .14, 2.08, 2.12, WD)
for x in (bx0, bx1 - .08):
    B(x, x + .08, by, by + .08, .92, 2.12, TEAL)
    B(x + .02, x + .06, by + .05, .0, 1.68, 1.73, TEAL)
    B(x + .015, x + .065, by + .05, .0, 2.02, 2.12, TEAL)
B(bx0, bx1, by, by + .08, 2.0, 2.12, TEAL)
for k in (1, 2):
    x = bx0 + (bx1 - bx0) * k / 3
    B(x - .025, x + .025, by + .01, by + .06, .92, 2.02, TEAL)
B(bx0, bx1, by + .015, by + .055, 1.70, 1.75, TEAL)
o = loft([[(a, b, z) for a, b in ((bx0 + i, y), (bx1 - i, y), (bx1 - i, .01), (bx0 + i, .01))] for i, y, z in ((-.10, by - .12, 2.10), (-.10, by - .12, 2.15), (.1, -.06, 2.44))], TIM, name="bayroof")
for k in range(3):                                                     # 出窓の瓦
    y0, y1 = by - .17 + k * .22, by - .17 + (k + 1) * .22 + .05
    n = 8 - (k % 2)
    for c in range(n):
        w = (bx1 - bx0 + .26 - k * .11) / n
        x = (bx0 + bx1) / 2 + (c - (n - 1) / 2) * w
        beam((x, y0, 2.158 + k * .094), (x, y1, 2.257 + k * .094), .035, w - .012, R.choice((ROOF, ROOF, BRK)), "kawara")
B(bx0 + .05, bx1 - .05, -.30, .13, 1.36, 1.41, WD)                     # 中の棚
for x, y, l, r in ((-6.05, -.36, .42, .15), (-5.55, -.38, .40, .16), (-4.75, -.36, .44, .15), (-5.1, -.28, .36, .14)):
    loaf(x, y, .94 + r * .80, l, r)
for x, r in ((-6.0, .11), (-5.42, .12), (-4.78, .11)):
    loaf(x, -.14, 1.41 + r * .80, .30, r)
beam((-5.38, -.20, 2.12), (-5.38, -.20, 1.94), .02, .02, NV)           # 店の灯
lathe([(.13, 0), (.10, .05), (.03, .10)], RED, 8, (-5.38, -.20, 1.86), name="mise")
lathe([(.05, -.05), (.08, 0), (.05, .03)], GLOW, 6, (-5.38, -.20, 1.86), name="mise")
casing(-3.26, .137, 2.30, .88, -.13, .11, .14, TIM, sill=.10)                     # 戸（壁の奥）
B(-3.72, -2.80, .04, .09, .10, 2.32, TEAL)
paint(B(-3.72, -2.80, .088, .118, .10, 2.32, PLY), PLY, lambda c, n: True)
casing(-3.26, 1.25, 2.10, .54, 0, .05, .06, TEAL)
window(-3.26, 1.25, 2.10, .54, .055, WH, 2, 2)
B(-3.56, -2.96, .01, .05, .34, 1.02, TEAL, .015)
B(-3.46, -3.06, -.01, .03, .44, .92, TEAL, .015)
knob(-2.90, .04, 1.12)
B(-3.92, -2.60, -.56, 0, 0, .12, SA, .03)
lantern(-4.02, -.36, 2.16, -.12)
prism([(-2.69, 1.12), (-2.48, 1.06), (-2.29, 1.15), (-2.29, 1.52), (-2.40, 1.63), (-2.55, 1.57), (-2.69, 1.66)], .02, SC, (0, -.004, 0), name="ate")     # しっくいが落ちて見えるれんが
for k in range(5):
    for a, b in (((-2.685, -2.53), (-2.52, -2.34)) if k % 2 == 0 else ((-2.62, -2.45), (-2.44, -2.30)))[:1 if k == 4 else 2]:
        B(a, b, -.032, .01, 1.12 + k * .092, 1.20 + k * .092, (BRK, ROOF)[(k + (a > -2.5)) % 2], name="renga")
board([(L0, 2.78), (L1, 2.78), (L1, 4.42), (LM, 6.14), (L0, 4.42)], J, J + .05, PLA, [(-5.10, -4.04, 3.21, 4.25), (LM - .28, LM + .28, 4.59, 5.13)])      # 2階と三角の壁
for x, w in ((L0 + .11, .2), (-5.66, .15), (-3.48, .15), (L1 - .11, .2)):
    B(x - w / 2, x + w / 2, J - .12, J + .02, 2.98, 4.36, TIM, .012)
B(L0 - .03, L1 + .03, J - .17, J + .03, 2.765, 3.0, TIM, .025)
B(L0 - .02, L1 + .02, J - .15, J + .03, 4.30, 4.48, TIM, .02)
for a, b in (((-6.68, 3.05), (-5.74, 4.28)), ((-5.74, 3.05), (-6.68, 4.28)), ((-3.38, 4.28), (-2.36, 3.05))):
    beam((a[0], J - .045, a[1]), (b[0], J - .045, b[1]), .14, .11, TIM)
B(LM - .08, LM + .08, J - .11, J + .02, 5.3, 6.02, TIM)
B(-5.60, -3.28, J - .13, J + .02, 5.18, 5.32, TIM, .012)
for s in (-1, 1):
    beam((LM + s * .78, J - .045, 4.44), (LM + s * .46, J - .045, 5.25), .12, .11, TIM)
    beam((LM + s * .85, J - .04, 5.30), (LM + s * .06, J - .04, 5.70), .10, .10, TIM)
    beam((LM + s * 1.75, J - .04, 4.42), (LM + s * 1.35, J - .04, 4.98), .11, .10, TIM)
casing(LM, 4.62, 5.10, .50, J - .08, J + .12, .07, TIM)
window(LM, 4.62, 5.10, .50, J + .10, WH, 2, 1, GLOW)                # 屋根裏だけ灯がともる
casing(-4.57, 3.24, 4.22, 1.0, J - .08, J + .15, .08, TIM)
window(-4.57, 3.24, 4.22, 1.0, J + .13, WH, 2, 2, curtain=PLA)
shutter(-5.38, 3.22, 4.24, .38, J - .02)
shutter(-3.76, 3.22, 4.24, .38, J - .03, -7)                           # 片方だけ、ちょうつがいが外れかけ
hanabako(-5.18, -3.96, J - .08, 3.18, 8)


def roof(xe, ze, xr, zr, n, y0, y1, cols):
    """段に重ねた瓦と野地板、破風の板と波飾り。"""
    a, b = V((xe, 0, ze)), V((xr, 0, zr))
    t = (b - a).normalized()
    u = V((-t.z, 0, t.x)) if t.x > 0 else V((t.z, 0, -t.x))
    L, my = (b - a).length, V((0, (y0 + y1) / 2, 0))
    beam(a + u * .03 + my, b + u * .03 + my, .04, y1 - y0 - .06, PLY, "noji")
    w = (y1 - y0) / cols
    for k in range(n):
        e = [y0 + c * w for c in range(cols + 1)] if k % 2 == 0 else [y0] + [y0 + (c + .5) * w for c in range(cols)] + [y1]
        for c, (p, q) in enumerate(zip(e, e[1:])):
            if (k, c) == (3, 3) and t.x > 0:                                 # 1枚ぬけて板が見える
                continue
            m = V((0, (p + q) / 2, 0))
            slip = -.10 if (k, c) == (2, 3) and t.x > 0 else 0
            beam(a + t * (L * k / n - .04 + slip) + u * (.118 + R.uniform(0, .012)) + m, a + t * (L * (k + 1) / n + .05 + slip) + u * .075 + m, .05, q - p - .010, BRK if R.random() < .27 else ROOF, "kawara")
    f = V((0, y0 - .02, 0))
    beam(a - t * .06 + f, b + f, .20, .06, TIM, "hafu")
    for k in range(11):                                                 # 波飾り
        p = a + t * (L * (k + .5) / 11) - u * .09
        q = [(p + t * (.125 * cos(pi * i / 5)) - u * (.11 * sin(pi * i / 5))) for i in range(6)]
        prism([(v.x, v.z) for v in q], .045, ROOF, (0, y0 - .045, 0), name="nami")


roof(-7.08, 4.27, LM, 6.12, 7, J - .34, .98, 6)
roof(-2.06, 4.40, LM, 6.12, 7, J - .34, .98, 6)
B(LM - .12, LM + .12, J - .40, 1.0, 6.14, 6.27, BRK, .02)
prism([(-.09, .10), (-.13, -.10), (0, -.36), (.13, -.10), (.09, .10)], .08, TIM, (LM, J - .42, 6.02), name="kegyo")
lathe([(.03, -.03), (.065, .02), (.065, .07), (.02, .12)], RED, 7, (LM, J - .30, 6.28), name="tama")
B(-6.16, -5.72, .02, .44, 4.9, 6.24, BRK, name="entotsu")                      # 煙突
for z in (5.62, 5.95):
    B(-6.18, -5.70, .0, .46, z, z + .09, ROOF, name="entotsu")
B(-6.23, -5.65, -.05, .51, 6.20, 6.32, SBB, .02, name="entotsu")
for x, h in ((-6.05, .30), (-5.82, .23)):
    lathe([(.09, 0), (.07, h - .05), (.095, h - .05), (.095, h)], ROOF, 8, (x, .23, 6.31), name="entotsu")
KX = -6.15                                                             # 荷揚げ：梁・滑車・縄・小麦袋
beam((KX, .30, 4.66), (KX, -1.10, 4.66), .10, .10, TIM)
beam((KX, J, 4.22), (KX, -.84, 4.64), .08, .07, TIM)
lathe([(.09, -.03), (.06, -.012), (.06, .012), (.09, .03)], NV, 10, (KX, -.96, 4.50), (0, 90, 0), name="kassha")
for s in (-1, 1):
    B(KX + s * .034 - .008, KX + s * .034 + .008, -.99, -.93, 4.47, 4.63, NV)
beam((KX - .0, -1.02, 4.50), (KX, -1.02, 4.02), .025, .025, YEL)
beam((KX, -.90, 4.50), (KX, J - .13, 3.62), .02, .02, YEL)
box((KX, J - .09, 3.60), (.16, .14, .045), NV, 0)
fukuro(KX, -1.02, 3.54, 14, 1.0)
# --- 左の横
move(board([(0, 0), (.93, 0), (.93, 2.70), (0, 2.70)], 0, .05, PLA), rot=(0, 0, 90))
o = bpy.context.scene.collection.objects[-1]
o.data.transform(Matrix.Translation((L0 + .05, .02, 0)))
o = move(board([(J + .02, 2.75), (.95, 2.75), (.95, 4.36), (J + .02, 4.36)], 0, .05, PLA), rot=(0, 0, 90))
o.data.transform(Matrix.Translation((L0 + .05, 0, 0)))
for o in list(bpy.context.scene.collection.objects)[-2:]:              # 外（-x）がしっくい、中がベニヤ
    for p in o.data.polygons:
        p.material_index = 0 if p.normal.x < .5 else 1


def LS(y0, y1, z0, z1, m, out=.10, bev=0, inn=.02):
    return B(L0 - out, L0 + inn, y0, y1, z0, z1, m, bev, name="yoko")


LS(.80, .96, 0, 2.60, TIM, .11)
LS(-.02, .95, 2.50, 2.72, TIM, .13)
LS(-.02, .92, 1.20, 1.34, TIM, .09)
beam((L0 - .035, .06, 1.36), (L0 - .035, .78, 2.50), .12, .11, TIM)
beam((L0 - .030, .78, 1.36), (L0 - .030, .06, 2.50), .12, .10, TIM)
LS(J + .02, .97, 2.72, 2.96, TIM, .13)
LS(J + .02, .97, 4.20, 4.36, TIM, .12)
LS(.80, .96, 2.96, 4.20, TIM, .11)
LS(.10, .22, 2.96, 4.20, TIM, .10)
beam((L0 - .035, -.30, 2.98), (L0 - .035, .10, 4.18), .11, .10, TIM)
q = shutter(0, 3.18, 4.02, .50, 0)                                     # 閉めた小窓
for o in q:
    o.data.transform(Matrix.Translation((L0 - .015, .51, 0)) @ Matrix.Rotation(-pi / 2, 4, "Z"))
LS(.20, .82, 3.08, 3.18, SA, .13)
KY0, KY1 = .14, .80                                                     # パン焼き窯
B(-7.25, L0 + .02, KY0, KY1, 0, .60, BRK, .02, name="kama")
for z in (.13, .29, .45):
    B(-7.262, L0, KY0 - .012, KY1 + .012, z, z + .022, MO, name="kama")
B(-7.28, L0, KY0 - .03, KY1 + .03, .58, .66, SBB, .02, name="kama")
ym, rr = (KY0 + KY1) / 2, (KY1 - KY0) / 2
o = loft([[(xx, ym + r * cos(pi * k / 8), .65 + r * 1.55 * sin(pi * k / 8)) for k in range(9)] for xx, r in ((-7.20, rr - .05), (-7.16, rr), (L0, rr))], PLA, name="kama")
loft([[(xx, ym + r * cos(pi * k / 6), .67 + r * 1.35 * sin(pi * k / 6)) for k in range(7)] for xx, r in ((-7.225, .20), (-7.15, .20))], SD, name="kama")
loft([[(xx, ym + r * cos(pi * k / 6), .675 + r * 1.35 * sin(pi * k / 6)) for k in range(7)] for xx, r in ((-7.235, .14), (-7.15, .14))], NV, name="kama")
loft([[(xx, ym + r * cos(pi * k / 6), .68 + r * 1.2 * sin(pi * k / 6)) for k in range(7)] for xx, r in ((-7.243, .10), (-7.15, .10))], GLOW, name="kama")
lathe([(.075, 1.05), (.065, 2.30)], NV, 8, (-7.09, ym + .12, 0), name="kan")
lathe([(.12, 2.30), (.13, 2.34), (.03, 2.46)], NV, 8, (-7.09, ym + .12, 0), name="kan")
B(-7.11, L0, ym + .10, ym + .14, 1.92, 1.96, NV)
for j, n in enumerate((4, 3, 2)):                                      # 薪
    for k in range(n):
        y = -.43 + .138 * (k + j / 2)
        o = lathe([(.070, -.16), (.074, .16)], TIM, 7, (-7.09 + R.uniform(-.015, .015), y, .068 + j * .112), (0, 90, 0), name="maki")
        paint(o, PLY, lambda c, n: abs(n.x) > .8)
# --- 看板と店先
SGX = -2.62                                                            # 吊り看板：三日月のパン
beam((SGX, J, 3.86), (SGX, -1.42, 3.86), .06, .06, NV)
tube(curve([(SGX, J - .02, 3.30), (SGX, J - .30, 3.40), (SGX, -.95, 3.62), (SGX, -1.12, 3.85)], 3), .022, NV, 5, name="ude")
B(SGX - .08, SGX + .08, J - .14, J, 3.2, 3.95, NV)
pts, rr = [], []
for k in range(15):
    a = math.radians(200 + 140 * k / 14)
    pts.append((SGX + .50 * cos(a), -1.18, 3.42 + .40 * sin(a)))
    rr.append((.05 + .15 * sin(pi * k / 14)) * (1.12 if k % 2 else .84))
tube(pts, rr, YEL, 7, name="croissant")
for s in (-1, 1):
    beam((SGX + s * .36, -1.18, 3.18), (SGX + s * .10, -1.18, 3.85), .025, .025, NV)
beam((SGX - .14, -1.18, 3.85), (SGX + .14, -1.18, 3.85), .04, .04, NV)
lathe([(.22, 0), (.29, .22), (.29, .42), (.23, .64)], WD, 10, (-4.20, -.92, 0), name="barrel")
for z in (.13, .46):
    lathe([(.285, 0), (.298, .07)], NV, 10, (-4.20, -.92, z), name="hoop")
lathe([(.20, 0), (.27, .16), (.25, .17), (.18, .05)], PLY, 8, (-4.20, -.92, .63), name="basket")
for k, a in enumerate((-16, 8, 26, -4)):
    loaf(-4.27 + .05 * k, -.97 + .08 * (k % 2), .98, .62, .055, (12 * (k % 2) - 8, a, 0))
fukuro(-2.44, -.44, 0, -6, 1.15, PLA)
fukuro(-6.10, -.45, 0, 8, 1.0)                                         # 粉の袋の山
fukuro(-5.56, -.50, 0, -14, .95, PLA)

# ================= 右の家（x 1.9〜7.0） =================
H0, H1, D = 1.9, 7.0, 4.28
QU, QV, WX, WW = 5.1 / 27, 2.74 / 14, 5.98, .92
ANA = {4: (2, 5), 5: (2, 5), 6: (2, 5), 7: (3, 5), 8: (3, 4)}           # にわとりの穴（段：左の升, 右の升）


def hkeep(i, j):
    x0, x1, z0, z1 = H0 + i * QU, H0 + (i + 1) * QU, j * QV, (j + 1) * QV
    door = x1 > 3.70 and x0 < 4.86 and z0 < 2.60
    win = x1 > WX - WW / 2 - .02 and x0 < WX + WW / 2 + .02 and z1 > 1.02 and z0 < 2.04
    return not (door or win or x1 > 6.86 or j in ANA and ANA[j][0] <= i <= ANA[j][1])


ana = [(H0 + a * QU, H0 + (b + 1) * QU, j * QV - .001, (j + 1) * QV + .001) for j, (a, b) in ANA.items()]
board(rect(H0, H1, 0, 2.76), 0, .08, MO, [(3.70, 4.86, -.1, 2.60), (WX - WW / 2 - .05, WX + WW / 2 + .05, .97, 2.09)] + ana, edge=PULP, name="mejiita")
HX = H0 + 4 * QU                                                       # にわとりのまん中
ishi(H0, 0, 27, 14, QU, QV, FRONT(0), hkeep, bare=[(1, 6), (6, 8), (24, 12)], plain=.62)
xa, xb, xc, xd = [H0 + k * QU for k in (2, 3, 6, 5)]                    # 穴のふち：破れて手前へめくれた紙
za, zb, zc, zd = [k * QV for k in (4, 7, 9, 8)]
fuchi = [(xa, za), (xc, za), (xc, zd), (xd, zd), (xd, zc), (xb, zc), (xb, zb), (xa, zb)]
pts = []
for p, q in zip(fuchi, fuchi[1:] + fuchi[:1]):
    n = max(2, round(math.dist(p, q) / .085))
    pts += [V((p[0] + (q[0] - p[0]) * k / n, 0, p[1] + (q[1] - p[1]) * k / n)) for k in range(n)]
bm = bmesh.new()
mc = V(((xa + xc) / 2, 0, (za + zc) / 2))
o0 = [bm.verts.new((p.x, .0, p.z)) for p in pts]
o1 = [bm.verts.new(p + (mc - p).normalized() * R.uniform(.02, .055) + V((0, -.075 + R.uniform(-.012, .012), 0))) for p in pts]
for k in range(len(pts)):
    n = (k + 1) % len(pts)
    bm.faces.new((o0[k], o0[n], o1[n], o1[k]))
    if R.random() < .8:
        m = (o1[k].co + o1[n].co) / 2
        bm.faces.new((o1[k], o1[n], bm.verts.new(m + (m - mc).normalized() * R.uniform(-.01, .06) + V((0, -R.uniform(.03, .07), 0)))))
done(bm, (PULP,), "yabure")
z = 0                                                                  # 右の角石（1階）
for k, h in enumerate((.44, .38, .42, .38, .40, .36, .36)):
    quoin((H1, 0), .40 if k % 2 else .27, .42 if k % 2 else .54, 1, z, z + h - .010, (SD, SA, SC, SBB, SC, SA, SC)[k], out=.095)
    z += h
for k, (y, z) in enumerate(((-1.56, 0), (-1.13, .16), (-.70, .32))):   # 石段
    B(3.12, 5.44, y, 0, z, z + .165, (SA, SC, SA)[k], .025, name="ishidan")
for x in (3.08, 5.48):                                                 # 石段の袖壁
    yz([(-1.45, 0), (-1.45, .20), (-.10, .72), (.02, .72), (.02, 0)], .16, SBB, x, name="sode")
    yz([(-1.49, .19), (-1.49, .25), (-.12, .78), (.02, .78), (.02, .71), (-.11, .71)], .21, SA, x, name="sode")
    lathe([(.05, 0), (.055, .03), (.09, .09), (.085, .15), (.03, .20)], SC, 8, (x, -1.40, .23), name="sode")
B(3.5, 3.72, -.17, .09, .48, 2.60, SA, .02, name="hashira")                  # 戸の柱とまぐさ
B(4.84, 5.06, -.17, .09, .48, 2.60, SA, .02, name="hashira")
for x in (3.61, 4.95):
    B(x - .14, x + .14, -.20, .0, .48, .66, SBB, .015, name="hashira")
    B(x - .14, x + .14, -.21, .0, 2.38, 2.50, SC, .015, name="hashira")
B(3.40, 5.16, -.23, .10, 2.50, 2.75, SBB, .025, name="magusa")
prism([(-.09, 0), (.09, 0), (.13, .27), (-.13, .27)], .12, SC, (D, -.22, 2.49), bevel=.015, name="magusa")
B(3.70, 4.86, .06, .12, .46, 2.6, TIM)                                 # 戸（壁の奥）
B(3.70, 4.86, -.02, .10, .46, .51, SD)
B(3.70, 3.75, -.01, .08, .48, 2.55, TIM); B(4.81, 4.86, -.01, .08, .48, 2.55, TIM)
B(3.70, 4.86, -.01, .08, 2.12, 2.19, TIM)
for x in (4.012, 4.548):
    B(x - .262, x + .262, .015, .07, .50, 2.13, RED, .012)
    for a, b in ((.62, 1.06), (1.20, 2.02)):
        B(x - .185, x + .185, -.008, .03, a, b, RED, .014)
for s in (-1, 1):
    knob(D + s * .08, .02, 1.14)
B(D - .018, D + .018, .005, .04, .50, 2.12, TIM)
window(D, 2.19, 2.50, 1.06, .075, WH, 4, 1)
for x in (3.30, 5.26):
    lantern(x, -.34, 2.20, -.06)
casing(WX, 1.02, 2.04, WW, -.12, .14, .13, SA, sill=.13, head=.05)     # 1階の窓：石の抱きと扇形の迫石
window(WX, 1.02, 2.04, WW, .13, WH, 2, 2, curtain=PLA)
for k in range(5):
    a, b = [WX - .62 + 1.24 * (k + e) / 5 for e in (.02, .98)]
    c = [(a, 2.08), (b, 2.08), (WX + (b - WX) * 1.18, 2.33 + (.05 if k == 2 else 0)), (WX + (a - WX) * 1.18, 2.33 + (.05 if k == 2 else 0))]
    prism(c, .20 + (.04 if k == 2 else 0), (SA, SBB, SC, SBB, SA)[k], (0, -.06, 0), bevel=.018, name="mado_haku")
B(H0, H1 + .09, -.16, .05, 2.74, 2.83, SBB, name="jabara")                  # 胴蛇腹（右の角を回る）
B(H0, H1 + .12, -.21, .035, 2.82, 2.92, SC, .02, name="jabara")
SM, RW = (2.62, 3.36, 4.32, .56), (6.08, 3.34, 4.30, .50)               # 2階の小窓：左・右
P2 = [(H0 + .02, 2.88), (H1, 2.88), (H1, 4.88), (6.35, 4.88), (6.35, 5.24), (5.68, 5.24), (5.68, 5.60), (3.22, 5.60), (3.22, 5.24), (2.55, 5.24), (2.55, 4.88), (H0 + .02, 4.88)]
board(P2, 0, .05, PLA, [(x - w / 2 - .03, x + w / 2 + .03, a - .03, b + .03) for x, a, b, w in (SM, RW, (D, 3.09, 4.60, 1.14))])
z = 2.92
for k, h in enumerate((.42, .36, .40, .36, .40)):
    quoin((H1, 0), .30 if k % 2 else .20, .22 if k % 2 else .36, 1, z, z + h - .008, (SA, SBB, SC, SA, SBB)[k], out=.06)
    z += h
for x, a, b, w in (SM, RW):
    casing(x, a, b, w, -.075, .12, .075, SA, sill=.08)
    window(x, a, b, w, .10, WH, 2, 3)
casing(D, 3.07, 4.60, 1.14, -.08, .12, .09, SA, sill=.05)
window(D, 3.07, 4.60, 1.14, .10, WH, 2, 3, curtain=RED)
for x in (3.40, 5.16):
    shutter(x, 3.07, 4.60, .38, -.03, slats=5)
for x, r in ((5.63, 0), (6.53, 4)):
    shutter(x, 3.32, 4.32, .24, -.09, r)
hanabako(5.80, 6.38, -.09, 3.24, 5)
prism([(3.42, 4.70), (5.14, 4.70), (5.14, 4.78), (4.28, 5.03), (3.42, 4.78)], .10, PLA, (0, -.04, 0), name="hafukazari")       # 露台の戸の上の三角
B(3.36, 5.20, -.24, .02, 4.68, 4.76, SA, .015, name="hafukazari")
for s in (-1, 1):
    beam((D + s * .92, -.12, 4.76), (D - s * .02, -.12, 5.03), .08, .25, SA, "hafukazari")
lathe([(.10, 0), (.07, .04), (.02, .05)], RED, 8, (D, -.09, 4.84), (90, 0, 0), name="hafukazari")
for a, b in ((2.30, 3.34), (5.22, H1 - .01)):                           # 歯飾りと軒の蛇腹
    n = round((b - a) / .22)
    for k in range(n):
        x = a + (b - a) * (k + .5) / n
        B(x - .052, x + .052, -.14, .01, 4.74, 4.85, SC, name="hakazari")
    B(a - .06, b + (.10 if b > 6 else 0), -.10, .02, 4.68, 4.75, SA, name="hakazari")
B(2.10, 3.36, -.24, .14, 4.84, 4.97, SA, .025, name="noki")
B(5.20, H1 + .12, -.24, .14, 4.84, 4.97, SA, .025, name="noki")
for a, b, z in ((2.48, 3.28, 5.22), (5.62, 6.42, 5.22), (3.14, 5.76, 5.58)):
    B(a, b, -.15, .14, z - .02, z + .10, SA, .025, name="noki")
    B(a + .06, b - .06, -.09, .035, z - .08, z - .01, SC, name="noki")
prism(ngon(.235, 14), .10, SA, (4.45, -.03, 5.31), name="round")
prism(ngon(.165, 14), .12, NV, (4.45, -.03, 5.31), name="round")
B(4.425, 4.475, -.115, -.05, 5.14, 5.48, WH); B(4.28, 4.62, -.11, -.05, 5.285, 5.335, WH)
lathe([(.13, 0), (.09, .06), (.05, .09), (.13, .18), (.12, .28), (.03, .36)], SC, 8, (4.45, 0, 5.66), name="ball")
for x in (2.88, 6.02):
    lathe([(.09, 0), (.05, .05), (.09, .13), (.02, .24)], SC, 7, (x, 0, 5.31), name="ball")
prism([(2.24, 2.95), (2.62, 2.90), (3.00, 2.97), (2.96, 3.14), (2.78, 3.24), (2.42, 3.22), (2.26, 3.12)], .03, SC, (0, -.002, 0), name="ate")     # しっくいの落ちた所のれんが
for k in range(3):
    for c in range(3 if k < 2 else 2):
        a = 2.34 + .10 * (k % 2) + c * .185
        B(a, a + .17, -.03, 0, 2.965 + k * .085, 3.035 + k * .085, (BRK, ROOF)[(k + c) % 2], name="renga")
# --- 露台
B(3.02, 5.62, -1.22, .02, 2.92, 3.06, SA, .03, name="rodai")
B(3.10, 5.54, -1.12, .02, 2.86, 2.93, SBB, name="rodai")
for x in (3.30, 4.28, 5.34):
    if x == 4.28:
        yz([(-.20, 2.90), (-.20, 2.74), (-.40, 2.80), (-.86, 2.84), (-.86, 2.90)], .14, SBB, x)
    else:
        yz([(0, 2.90), (0, 2.43), (-.10, 2.43), (-.16, 2.55), (-.28, 2.70), (-.60, 2.74), (-.94, 2.80), (-.94, 2.90)], .16, SBB, x)
for a, b in (((3.08, -1.16), (5.56, -1.16)), ((3.08, -1.16), (3.08, 0)), ((5.56, -1.16), (5.56, 0))):
    side = b[0] == a[0]
    beam((*a, 3.94), (*b, 3.94), .06, .08, NV)
    beam((*a, 3.16), (*b, 3.16), .035, .035, NV)
    n = 5 if side else 12
    for k in range(side, n + (not side)):
        x, y = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
        if k in (0, n) and not side:
            B(x - .032, x + .032, y - .032, y + .032, 3.04, 3.98, NV)
            lathe([(.03, 0), (.055, .05), (.02, .10)], YEL, 6, (x, y, 3.97), name="tama")
        else:
            lathe([(.015, 3.04), (.015, 3.94)], NV, 4, (x, y, 0), name="bar")
for k in range(4):                                                     # 手すりの S 字の飾り
    x0, s = 3.08 + 2.48 * (2 + 3 * k) / 12, 1 if k % 2 else -1
    c = curve([(x0 + s * .10, -1.168, 3.70), (x0 + s * .02, -1.168, 3.76), (x0 - s * .07, -1.168, 3.68), (x0, -1.168, 3.52), (x0 + s * .07, -1.168, 3.38), (x0 - s * .01, -1.168, 3.30), (x0 - s * .09, -1.168, 3.36)], 2)
    tube(c, .014, NV, 3, name="esu")
for x, f in ((3.42, RED), (3.95, WH), (4.75, YEL), (5.24, RED)):
    pot(x, -.92, 3.06, 1.05, f)
pot(3.44, -.92, .32, 1.0, WH)
pot(5.16, -.46, .48, 1.2, RED)
VPX = 6.72                                                             # つた（緑のビニールひも）
lathe([(.18, 0), (.26, .34), (.29, .34), (.29, .44)], RED, 9, (VPX, -.46, 0), name="pot")
lathe([(.26, .42), (.22, .54), (.06, .60)], GDK, 7, (VPX, -.46, 0), name="bush")
vines = [
    [(VPX, -.46, .4), (VPX - .02, -.28, 1.0), (VPX + .05, -.20, 1.8), (VPX - .08, -.20, 2.45), (6.45, -.30, 2.86), (6.05, -.34, 2.98), (5.72, -.42, 3.06), (5.62, -.70, 3.5), (5.60, -.98, 3.8), (5.45, -1.22, 3.98), (4.9, -1.22, 3.88), (4.3, -1.23, 4.0), (3.7, -1.22, 3.90), (3.05, -1.21, 3.99), (3.02, -.7, 3.96), (3.0, -.2, 4.05), (3.06, -.12, 4.4), (3.25, -.20, 4.72), (3.7, -.28, 4.80)],
    [(VPX - .08, -.20, 2.45), (6.90, -.14, 3.0), (6.84, -.12, 3.7), (6.70, -.13, 4.35), (6.35, -.13, 4.55), (5.9, -.12, 4.52), (5.55, -.12, 4.60), (5.3, -.18, 4.64)],
    [(5.28, -1.2, 3.95), (5.24, -1.27, 3.4), (5.30, -1.26, 2.80), (5.22, -1.26, 2.45)],
    [(4.62, -1.2, 3.92), (4.66, -1.27, 3.4), (4.60, -1.27, 2.95)],
    [(3.2, -1.2, 3.96), (3.16, -1.27, 3.3), (3.24, -1.26, 2.62)],
]
for i, v in enumerate(vines):
    c = curve(v, 2) if i > 1 else [V(q) for q in v]
    tube(c, .026, GDK, 3, name="vine")
    L = 0
    for a, b in zip(c, c[1:]):
        L += (b - a).length
        while L > .150:
            L -= .150
            p = a.lerp(b, R.random())
            side = -1.1 < p.y < -.35 and p.z > 3.1 and (p.x < 3.1 or p.x > 5.55)
            leaf(p + V((0, -.015, 0)), R.uniform(.17, .27), (-90 if p.x < 4 else 90) if side else R.uniform(-25, 25), (R.uniform(-30, 5), R.uniform(-50, 50)))
    if i > 1:                                                          # ひもの先はさけている
        for s in (-1, 0, 1):
            beam(v[-1], V(v[-1]) + V((s * .05, -.01, -.20 - .03 * s)), .022, .008, GRN)
for (x, y, z), n, r in (((VPX, -.50, .62), 9, .20), ((5.58, -1.22, 3.92), 11, .24), ((3.06, -1.22, 3.92), 9, .20), ((3.17, -.17, 4.60), 7, .16), ((6.55, -.24, 2.80), 8, .20)):       # 茂み
    ball((x, y, z), r * .62, GDK, 1, (1, .7, .8), name="shigemi")
    for k in range(n):
        a, b = 2.4 * k, R.uniform(.25, .9)
        leaf((x + r * b * cos(a), y - .02 - .07 * (1 - b), z + r * b * sin(a) * .8 + .05), R.uniform(.20, .30), R.uniform(-35, 35), (R.uniform(-35, -5), R.uniform(-45, 45)))
# --- 右の横
o = move(board(rect(0, .93, 0, 2.76), 0, .06, MO), rot=(0, 0, 90))      # (u,y)→ 外は +x
o.data.transform(Matrix.Translation((H1, .02, 0)))
o2 = move(board(rect(0, .93, 2.74, 4.88), 0, .05, PLA), rot=(0, 0, 90))
o2.data.transform(Matrix.Translation((H1, .02, 0)))
for o in (o, o2):
    for p in o.data.polygons:
        p.material_index = 1 if p.normal.x < -.5 else 0
ishi(0, 0, 5, 14, .19, QV, SIDE(H1, 1), lambda i, j: i > 1, bare=[(3, 9)], plain=.55)
B(H1 - .045, H1 + .09, .04, .97, 2.74, 2.83, SBB, name="jabara")
B(H1 - .06, H1 + .12, .04, .98, 2.82, 2.92, SC, name="jabara")
B(H1 - .06, H1 + .12, .13, .98, 4.84, 4.97, SA, name="noki")
B(H1 - .035, H1 + .07, .83, .957, 2.92, 4.84, SA, name="hashira")
q = shutter(0, 3.40, 4.30, .44, 0)                                     # 閉めた鎧戸
for o in q:
    o.data.transform(Matrix.Translation((H1 + .02, .58, 0)) @ Matrix.Rotation(pi / 2, 4, "Z"))
B(H1 - .02, H1 + .10, .32, .84, 3.31, 3.40, SA)
lathe([(.045, .10), (.045, 2.74)], NV, 7, (H1 + .075, .88, 0), name="toi")       # 縦樋
for z in (.55, 1.5, 2.4):
    B(H1 + .01, H1 + .125, .81, .95, z, z + .04, NV)
ZW, YW = .43, .46                                                      # 立てかけた荷車の車輪
o = [prism([(r * cos(2 * pi * (k + e) / 12), r * sin(2 * pi * (k + e) / 12)) for r, e in ((.42, 0), (.42, 1), (.345, 1), (.345, 0))], .055, TIM, name="wheel") for k in range(12)]
o += [beam((.05 * cos(pi * k / 4), 0, .05 * sin(pi * k / 4)), (.37 * cos(pi * k / 4), 0, .37 * sin(pi * k / 4)), .04, .035, WD, "wheel") for k in range(8)]
o.append(lathe([(.075, -.04), (.075, .04)], TIM, 8, (0, 0, 0), (90, 0, 0), name="wheel"))
for q in o:
    q.data.transform(Matrix.Translation((H1 + .092, YW, ZW)) @ Matrix.Rotation(pi / 2, 4, "Z") @ Matrix.Rotation(math.radians(0), 4, "X"))

# ================= 穴の巣箱と、にわとり =================
def oval(y, z, w, h):
    return [(w * cos(2 * pi * (k + .5) / 10), y, z + h * sin(2 * pi * (k + .5) / 10)) for k in range(10)]


def niwatori(loc, rz, s):
    old = ALL()
    loft([oval(-.30, .20, .06, .07), oval(-.24, .20, .15, .15), oval(-.08, .17, .21, .18), oval(.12, .19, .20, .18), oval(.26, .25, .14, .14), oval(.33, .30, .06, .08)], WH, name="hen")
    lathe([(.14, .22), (.10, .36), (.105, .46), (.05, .54)], WH, 8, (0, -.20, 0), name="hen")
    prism([(-.10, .50), (-.08, .60), (-.03, .56), (0, .63), (.04, .56), (.09, .58), (.07, .50)], .035, RED, (0, -.21, 0), (0, 0, 90), name="comb")
    lathe([(.045, 0), (.005, .10)], YEL, 4, (0, -.28, .44), (90, 0, 0), name="beak")
    box((0, -.31, .375), (.04, .05, .09), RED, 0)
    for q in (-1, 1):
        box((q * .092, -.25, .47), (.025, .05, .055), NV, 0)
        prism([(-.16, .24), (.05, .27), (.20, .20), (.12, .10), (-.06, .08)], .05, PLA, (q * .20, .05, 0), (0, 0, 90), name="wing")
    for q in range(5):                                                 # 尾羽
        o = prism([(-.03, 0), (.03, 0), (.06, .22), (0, .31), (-.06, .22)], .022, (NV, WH)[q % 2], name="tail")
        move(o, (0, .012 * (q % 2), 0), (0, -56 + 28 * q, 0))
        move(o, (0, .27, .27), (-38, 0, 0))
    for o in ALL() - old:
        move(o, loc, (0, 0, rz), scale=(s, s, s))


NZ = 4 * QV                                                            # 巣箱の床
for a, b, c, d, e, f, m in ((2.20, 3.12, .08, .34, NZ - .05, NZ, PLY), (2.20, 3.12, .08, .34, 1.79, 1.83, PLY), (2.20, 2.24, .08, .34, NZ, 1.79, TIM), (3.08, 3.12, .08, .34, NZ, 1.79, TIM)):
    B(a, b, c, d, e, f, m, name="subako")
o = board(rect(2.20, 3.12, NZ - .05, 1.83), .33, .36, TIM, name="subako")
t = prism(ngon(.235, 10), .4, PLY, (HX, .345, NZ + .34))
cut(o, t)
paint(o, PLY, lambda c, n: n.y > .5)
for x in (2.32, 3.0):
    yz([(.08, NZ - .05), (.08, NZ - .42), (.14, NZ - .42), (.33, NZ - .10), (.33, NZ - .05)], .05, WD, x, name="subako")
for k in range(16):                                                    # わら
    a = 2 * pi * k / 16
    r = .26 + R.uniform(-.03, .03)
    p = V((HX + r * cos(a), .08 + r * .82 * sin(a), NZ + .03 + R.uniform(0, .05)))
    t = V((-sin(a), .82 * cos(a), R.uniform(-.25, .25))) * R.uniform(.11, .17)
    beam(p - t, p + t, .035, .035, (YEL, PLY)[k % 2], "wara")
for k, x in enumerate((-.27, -.14, -.04, .07, .16, .29)):
    beam((HX + x, .02, NZ + .035), (HX + x + R.uniform(-.09, .09), -.13 - R.uniform(0, .05), NZ - R.uniform(-.03, .09)), .022, .018, (YEL, PLY)[k % 2], "wara")
niwatori((HX, .15, NZ + .05), 7, 1.05)
tamago(HX + .29, -.01, NZ + .085, (70, 20, 0))
tamago(HX - .28, .0, NZ + .085, (60, -30, 0))
beam((HX + .16, .24, 1.80), (HX + .16, .24, 1.70), .02, .02, NV)            # 暖める灯
lathe([(.12, 0), (.10, .05), (.03, .10)], RED, 8, (HX + .16, .24, 1.62), name="hiyoko")
lathe([(.05, -.05), (.075, -.01), (.05, .02)], GLOW, 6, (HX + .16, .24, 1.62), name="hiyoko")
tube([(HX + .16, .24, 1.82), (HX + .16, .27, 1.95), (3.0, .29, 2.10), (3.42, .28, 2.05)], .012, NV, 4, name="cord")
o = carton(2, 2, .20, PULP, False)                                       # 落ちかけの1枚（ぬっていない、コップの底のがわ）
o.data.transform(Matrix.Translation((2.36, -.13, .50)) @ Matrix.Rotation(math.radians(20), 4, "Y") @ Matrix.Rotation(math.radians(-6), 4, "X"))
box((2.255, -.145, .735), (.07, .02, .26), YEL, 0, (4, -14, 0), name="tape")
o = carton(3, 2, .17, PULP, True)                                        # 床に落ちた1枚：卵がまだ入っている
T = Matrix.Translation((2.64, -.62, .089)) @ Matrix.Rotation(math.radians(-20), 4, "Z")
o.data.transform(T @ Matrix.Rotation(math.radians(90), 4, "X"))
for x, y in ((-.17, .085), (.17, -.085)):
    o = lathe([(.022, 0), (.048, .035), (.060, .075), (.044, .122), (.015, .142)], WH, 7, (x, y, -.087), (3, 2, 0), name="tamago")
    o.data.transform(T)

# ================= 街灯 =================
LX, LY = -1.75, -1.34
lathe([(.21, 0), (.21, .10), (.13, .18), (.10, .55), (.06, .62), (.05, 2.55), (.09, 2.60), (.04, 2.68)], NV, 8, (LX, LY, 0), name="lamp")
lathe([(.075, 1.52), (.085, 1.56), (.075, 1.60)], YEL, 8, (LX, LY, 0), name="lamp")
beam((LX - .24, LY, 2.40), (LX + .24, LY, 2.40), .04, .04, NV)
lathe([(.10, 0), (.19, .40)], YEL, 6, (LX, LY, 2.67), name="glass")
for k in range(6):
    a = pi * 2 * (k + .5) / 6
    beam((LX + .105 * cos(a), LY + .105 * sin(a), 2.66), (LX + .195 * cos(a), LY + .195 * sin(a), 3.09), .025, .025, NV)
lathe([(.25, 0), (.22, .07), (.12, .19), (.04, .22), (.04, .27), (.07, .31), (.02, .37)], NV, 6, (LX, LY, 3.06), name="lamptop")

# ================= 裏：一面の卵パック =================
def ura(x0, x1, z0, z1, ok, c=.25, y=.08):
    """目地板の裏に貼った、3×2 ますの卵パック。角が高く、辺がくぼみ、中がへこむ。"""
    bm = bmesh.new()
    j = 0
    while z0 + j * (2 * c + .02) < z1 - .1:
        i = 0
        while x0 + i * (3 * c + .02) < x1 - .1:
            X, Z = x0 + i * (3 * c + .02), z0 + j * (2 * c + .02)
            i += 1
            cells = [(a, b) for a in range(3) for b in range(2) if X + (a + 1) * c < x1 + .03 and Z + (b + 1) * c < z1 + .03 and ok(X + a * c, X + (a + 1) * c, Z + b * c, Z + (b + 1) * c)]
            if not cells or R.random() < .035:
                continue
            tome = True
            tw, m, dy = R.uniform(-.018, .018), 0 if R.random() < .74 else 1, R.uniform(0, .012)
            near = Z < 2.2
            vs = {}

            def g(a, b, o, X=X, Z=Z, tw=tw, dy=dy, vs=vs):
                k = (round(a, 3), round(b, 3), o)
                if k not in vs:
                    vs[k] = bm.verts.new((X + a * c - tw * (b * c - c), y + dy + o, Z + b * c + tw * (a * c - 1.5 * c)))
                return vs[k]
            for a, b in cells:
                if near:
                    F = kubomi(bm, g, a, b, .27, .095, .062, .010)
                    for f in F:
                        f.material_index = m
                    F[-1].material_index = 2
                    if tome:                                           # のりづけ：1か所だけ板まで届く
                        v = F[-1].verts
                        bm.faces.new((v[0], v[1], bm.verts.new((v[0].co + v[2].co) / 2 - V((0, .035, 0)))))
                        tome = False
                else:
                    q, t = [g(*p, .085) for p in ((a, b), (a + 1, b), (a + 1, b + 1), (a, b + 1))], [g(a + u, b + v, .010) for u, v in ((.3, .3), (.7, .3), (.7, .7), (.3, .7))]
                    F = [bm.faces.new(f) for f in [(q[k], q[(k + 1) % 4], t[(k + 1) % 4], t[k]) for k in range(4)] + [tuple(t)]]
                    for f in F:
                        f.material_index = m
                        f.normal_update()
                        if f.normal.y < 0:
                            f.normal_flip()
                    F[-1].material_index = 2
                    if tome:
                        v = F[-1].verts
                        bm.faces.new((v[0], v[1], bm.verts.new((v[0].co + v[2].co) / 2 - V((0, .035, 0)))))
                        tome = False
        j += 1
    return done(bm, (PULP, SA, SBB), "tamagopack")


def gok(a, b, c, d):
    x = 0 if a < CX < b else min(abs(a - CX), abs(b - CX))
    z = max(0, c - 1.7)
    return math.hypot(x, z) > 1.27


ura(-2.09, 1.89, .02, 4.20, gok)
ura(1.92, 6.90, .02, 2.72, lambda a, b, c, d: not (b > 3.70 and a < 4.86 and c < 2.60 or b > WX - WW / 2 - .16 and a < WX + WW / 2 + .16 and d > .85 and c < 2.15 or b > 2.18 and a < 3.14 and d > .74 and c < 1.85))
SY = .18                                                               # 桟の手前の面


def stud(x, z0, z1, y=SY):
    B(x - .045, x + .045, y, y + .10, z0, z1, WD, name="san")


def rail(x0, x1, z, y=SY - .035):
    B(x0, x1, y, y + .09, z - .045, z + .045, WD, name="san")


for x in (-6.0, -3.92, -2.6, -2.16):
    stud(x, 0, 2.70, .05 if x > -5 else .16)
    stud(x, 2.76, 4.55 if x < -5 or x > -3 else 5.45, J + .16)
stud(-5.30, 2.76, 5.30, J + .16)
rail(L0 + .05, L1, 4.45, J + .06); rail(-5.6, -3.3, 5.24, J + .045); rail(-4.2, L1, .60, .05); rail(L0 + .05, -4.2, .60, .05); rail(-4.3, L1, 2.45, .11)
B(L0 + .05, L1, J + .01, .97, 2.70, 2.79, PLY)                         # 2階の床板
B(L0 + .05, L1, .88, .97, 2.58, 2.70, WD)
B(-6.85, -6.75, .86, .96, 0, 2.60, WD, name="san")                      # 2階の床を受ける柱と、方杖
for x in (-4.16, -2.24):
    beam((x, .06, 1.92), (x, .92, 2.66), .09, .08, WD)
for x in (-6.72, -2.28):
    B(x - .05, x + .05, J + .02, .94, 4.28, 4.40, WD, name="san")
    beam((x, .90, 2.74), (x, .90, 4.34), .09, .09, WD)
beam((LM, J + .02, 6.02), (LM, .94, 6.02), .10, .12, WD)
beam((-6.72, .90, 4.30), (-2.28, .90, 4.30), .09, .08, WD)
beam((LM, .90, 2.74), (LM, .90, 5.98), .09, .09, WD)
for s in (-1, 1):
    beam((LM + s * 2.2, .90, 4.32), (LM + s * .1, .90, 5.86), .09, .07, WD)
for x in (-1.98, -1.42, 1.22, 1.80):
    stud(x, 0, 4.22)
stud(-.62, 3.0, 4.22); stud(.42, 3.0, 4.22)
for z in (.52, 1.40, 2.30):
    rail(-2.08, -1.36, z)
    rail(1.16, 1.88, z)
for z in (3.32, 4.10):
    rail(-2.08, 1.88, z)
for x in (T0 + .12, T1 - .12):
    stud(x, 4.34, TT, TY + .07)
    stud(x, 4.2, TT, .52)
    beam((x, -.02, 4.36), (x, .60, 4.36), .08, .08, WD)
beam((T0 + .1, .58, 4.4), (T1 - .1, .58, 5.70), .08, .06, WD)
B(UX - .40, UX + .46, .09, .13, 4.10, 4.94, PLY); stud(UX, 3.9, 6.0, .14)     # 小塔の裏の支え
for x in (1.95, 3.45, 5.12, 6.88):
    stud(x, 0, 4.88 if x in (1.95, 6.88) else 5.55)
stud(5.40, 0, 2.8)
for z in (.40, 2.24):
    rail(H0 + .02, 3.62, z)
    rail(4.95, H1 - .06, z)
rail(H0 + .02, H1 - .02, 2.86, .08); rail(H0 + .02, 3.60, 3.55, .10); rail(H0 + .02, H1 - .02, 4.76, .08); rail(4.95, 5.80, 3.55, .10)
for y in (.86,):
    stud(H1 - .10, 0, 4.84, y)
rail(3.2, 5.7, 5.3, .08)
B(H1 - .15, H1 - .05, .18, .94, 2.80, 2.90, WD)
B(H1 - .15, H1 - .05, .18, .94, 4.70, 4.80, WD)
ATARI = []
for i, (x, z, y1) in enumerate(((-6.0, 3.9, 2.1), (-3.92, 3.9, 2.1), (-1.98, 3.95, 2.5), (1.80, 3.95, 2.5), (3.45, 4.6, 2.3), (6.80, 4.5, 2.1))):     # 三角の支えと砂袋
    yt = J + .24 if x < -3 else SY + .08
    B(x - .05, x + .05, .16 if x > -3 else .06, y1, 0, .09, WD)
    beam((x + .065, yt, z), (x + .065, y1 - .12, .06), .09, .08, WD)
    ym = yt + (y1 - .12 - yt) * (z - 1.35) / (z - .06)
    beam((x + .065, .10, 1.35), (x + .065, ym, 1.35), .08, .06, WD)
    sandbag(x + .02, y1 - .40, .085, 80 + i * 7)
    ang = math.degrees(math.atan2(y1 - .12 - yt, z - .06))
    yc = y1 - .12 - (1.23 - .06) * math.tan(math.radians(ang))
    ATARI.append('["box", Vector3(%.2f, 1.23, %.2f), Vector3(0.12, 2.70, 0.10), Vector3(%.1f, 0, 0)]' % (x + .065, -yc, ang))
beam((T0 + .16, .60, 5.3), (-1.90, 2.40, .06), .08, .08, WD)
for p, q in (((3.74, .15, .62), (4.82, .15, .62)), ((3.74, .15, 2.02), (4.82, .15, 2.02)), ((3.80, .15, .66), (4.76, .15, 1.98))):      # 戸の裏の桟
    beam(p, q, .12, .06, PLY)
for s in (-.22, .22):                                                  # はしご
    beam((-5.1 + s, 1.55, .003), (-5.1 + s, .853, 3.4), .07, .05, WD)
for k in range(9):
    t = (k + .8) / 9.6
    beam((-5.32, 1.55 - .697 * t, 3.4 * t), (-4.88, 1.55 - .697 * t, 3.4 * t), .045, .045, PLY)
lathe([(.17, 0), (.17, .30), (.15, .30), (.15, .25)], SBB, 10, (-3.05, .62, 0), name="can")         # 灰色の塗料と、ローラー
beam((-3.05, .54, .22), (-3.12, .10, 1.25), .03, .03, PLY)
lathe([(.06, -.14), (.06, .14)], SA, 8, (-3.05, .56, .27), (0, 90, 0), name="roller")
beam((5.12, .24, 2.98), (5.12, .54, 2.98), .04, .04, NV)               # ビニールひもの巻き
lathe([(.03, 0), (.18, 0), (.18, .16), (.03, .16)], GRN, 10, (5.12, .34, 2.98), (-90, 0, 0), name="spool")
tube(curve([(5.29, .42, 2.96), (5.30, .46, 2.3), (5.42, .50, 1.7), (5.32, .55, 1.45)], 2), .02, GRN, 4, name="vine")
for x, z, a in ((-1.70, .95, 14), (2.62, 2.30, -10), (6.70, .60, 8), (1.52, 2.72, -20)):          # 押さえのテープ
    box((x, .17, z), (.09, .02, .40), YEL, 0, (0, a, 0), name="tape")
PX, PY = 2.55, 1.55                                                    # 仕入れた卵パックの山
for k in range(8):
    box((PX + R.uniform(-.03, .03), PY + R.uniform(-.03, .03), k * .062 + .031), (.70, .70, .064), SA if k in (2, 5) else PULP, 0, (0, 0, R.uniform(-9, 9)), taper=(.90, .90), name="tray")
top = 8 * .062
for i in range(4):
    for j in range(4):
        box((PX - .255 + .17 * i, PY - .255 + .17 * j, top + .030), (.14, .14, .07), PULP, 0, taper=(.4, .4), name="tray")
for x, y in ((-.17, -.17), (0, -.17), (.17, 0), (-.17, .17), (0, 0), (.17, .17)):
    tamago(PX + x, PY + y, top + .11, (8, 6, 0))
lathe([(.12, 0), (.20, .05), (.19, .055), (.11, .02)], WH, 10, (2.10, 2.05, 0), name="plate")      # えさ皿
lathe([(.10, .01), (.04, .06)], YEL, 6, (2.10, 2.05, 0), name="feed")
print("\n".join(ATARI))
if __name__ == "__main__":
    save(HERE, "bl_seiyou")
