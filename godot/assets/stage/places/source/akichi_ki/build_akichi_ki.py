"""空き地の大きな木と、秘密基地（2回目）。 python dougu/bl.py x_akichi_ki/build_akichi_ki.py"""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
from mathutils import noise                                           # noqa: E402
from mathutils.bvhtree import BVHTree                                 # noqa: E402

start()
R = random.Random(7)
BARK, BARK2, BARK3 = mat("bark", "#7E5A40", .9), mat("bark2", "#5A3F33", .9), mat("bark3", "#A67C55", .9)
LEAF = [mat("leaf1", "#B3C447", .85), mat("leaf2", "#84A53A", .85), mat("leaf3", "#547A31", .85), mat("leaf4", "#35562B", .9)]
W, W2 = mat("wood", "#D3A667"), mat("wood2", "#A8845F")
MIDORI, KIN, AKA, AO = mat("midori", "#3F8E86"), mat("kin", "#EBBA3E", .6), mat("aka", "#D0523F", .6), mat("ao", "#4CA5CC", .5)
SHIRO, TETSU, KURO, DAI = mat("shiro", "#EFE5CC", .6), mat("tetsu", "#93A7AA", .5), mat("kuro", "#33343D", .6), mat("daidai", "#E8853A", .6)
S, C, PI = math.sin, math.cos, math.pi
F = 2.3                                                               # 基地の床の上の面
Z = V((0, 0, 1))


def U(a, b):
    return R.uniform(a, b)


def beam(a, b, w, h, m, bev=.012, up=(0, 0, 1), name="beam"):
    """a から b へ渡す角材。w 横、h は up の向きの厚み。"""
    a, b = V(a), V(b)
    d = (b - a).normalized()
    u = V(up)
    u = (u - d * u.dot(d)).normalized()
    o = box((0, 0, 0), ((b - a).length, w, h), m, bev, name=name)
    mt = Matrix((d, u.cross(d), u)).transposed().to_4x4()
    mt.translation = (a + b) / 2
    o.data.transform(mt)
    return o


def corr(o, ax, n, w, z0, z1, m, amp=.022, top=None):
    """波板。o から ax の向きへ幅 w、z0〜z1。山が n 個。"""
    ax = V(ax)
    nn = V((0, 0, 1)).cross(ax)
    bm = bmesh.new()
    k, th = n * 2, .012
    f, g = [], []
    for i in range(k + 1):
        p = V((o[0], o[1], 0)) + ax * (w * i / k) + nn * (amp if i % 2 else -amp)
        t = z1 + (top(i / k) if top else 0)
        f.append((bm.verts.new((p.x, p.y, z0)), bm.verts.new((p.x, p.y, t))))
        p = p + nn * th
        g.append((bm.verts.new((p.x, p.y, z0)), bm.verts.new((p.x, p.y, t))))
    for i in range(k):
        bm.faces.new((f[i][0], f[i + 1][0], f[i + 1][1], f[i][1]))
        bm.faces.new((g[i][0], g[i][1], g[i + 1][1], g[i + 1][0]))
        for q in (0, 1):
            bm.faces.new((f[i][q], g[i][q], g[i + 1][q], f[i + 1][q]))
    for i in (0, k):
        bm.faces.new((f[i][0], f[i][1], g[i][1], g[i][0]))
    return obj(bm, m, "corr")


def nail(p, rot, r=.018):
    lathe([(r, 0), (r * .66, .012)], TETSU, 5, p, rot, name="nail")


def frame(c, ang=0.0, tilt=0.0, roll=0.0):
    """置く場所の行列。ang は z のまわり（度。0 で正面が -Y のまま）、tilt は後ろ（+Y）へ倒す角、roll は横に傾ける角。"""
    r = lambda a, x: Matrix.Rotation(math.radians(a), 4, x)
    return Matrix.Translation(V(c)) @ r(ang, "Z") @ r(roll, "Y") @ r(-tilt, "X")


def put(mt, fn):
    """fn の中で原点に作った部品を、まとめて mt へ置く。"""
    old = set(bpy.data.objects)
    fn()
    for o in [o for o in bpy.data.objects if o not in old]:
        o.data.transform(mt)


def loop(c, u, v, a, b, r, m, n=9, sides=3, name="himo"):
    """だ円の輪に巻いたひも（管）。中心 c、軸 u・v、半径 a・b。"""
    c, u, v = V(c), V(u), V(v)
    return tube([c + u * a * C(2 * PI * i / n) + v * b * S(2 * PI * i / n) for i in range(n + 1)], r, m, sides, name)


# ---------------------------------------------------------------- 幹（縦の筋 8 本）
NT = 24
prof = [(0, .74), (.22, .65), (.6, .58), (1.2, .54), (1.9, .52), (2.5, .55), (2.95, .56), (3.25, .42), (3.46, .16)]


def lerp_r(z):
    for (a, p), (b, q) in zip(prof, prof[1:]):
        if z <= b:
            return p + (q - p) * (z - a) / (b - a)
    return prof[-1][1]


aj = [U(-.055, .055) for _ in range(NT)]                              # 筋の間隔は、ばらばらに
amp = [U(.75, 1.2) for _ in range(8)]
rings = []
zs = (0, .12, .30, .5, .74, 1.0, 1.28, 1.58, 1.9, 2.2, 2.5, 2.75, 2.98, 3.25, 3.46)
for j, z0 in enumerate(zs):
    rg = []
    zj = 0 if j in (0, 14) else .40 * min(zs[j + 1] - z0, z0 - zs[j - 1])
    for i in range(NT):
        z = z0 + U(-zj, zj)                                           # 高さもばらして、面のつなぎ目を横一列にしない
        r = lerp_r(z)
        a = 2 * PI * i / NT + .13 * z + aj[i]
        k = 1 + (1.14, 1.05, .90)[i % 3] * amp[i // 3] * .92 - .92 * amp[i // 3]
        q = r * (1 + (k - 1) * (1 if z < 2.9 else .5)) + U(-.012, .012)
        rg.append((q * C(a) + .02 * S(z), q * S(a) + max(0, z - 1.6) * .06, z))
    rings.append(rg)
trunk = loft(rings, BARK, name="trunk")
for m in (BARK2, BARK3, LEAF[2]):
    trunk.data.materials.append(m)
for p in trunk.data.polygons:
    j, i = divmod(p.index, NT)
    if j >= len(rings) - 1:
        continue
    k, c = i % 3, p.center
    if k == 0:                                                        # 峰（ところどころ切れる）
        p.material_index = 2 if noise.noise(V((i * 3.7, j * .55, 1.3))) < .28 else 0
    elif k == 2:                                                      # 溝
        p.material_index = 1
    q = math.degrees(math.atan2(c.y, c.x)) - 80                       # 裏がわを、根もとからはい上がる苔
    if abs(q) < 80 and c.z < 1.62 * math.exp(-(q / 42) ** 2) + .45 * noise.noise(V((i * 2.3, 4.1, 0))) - (.28 if k == 0 else 0):
        p.material_index = 3
uro = [(.17 * S(2 * PI * i / 10), 1.27 + .24 * C(2 * PI * i / 10) + (.03 if i in (1, 4, 6) else 0)) for i in range(10)]
cut(trunk, prism(uro, .62, KURO, (0, -.62, 0)))
tb = BVHTree.FromPolygons([v.co.copy() for v in trunk.data.vertices], [list(p.vertices) for p in trunk.data.polygons])


def on_trunk(ang, z):
    """幹の表の点と、外向き。ang は度（-90 が正面、90 が裏）。"""
    d = V((C(math.radians(ang)), S(math.radians(ang)), 0))
    p, n, _, _ = tb.ray_cast(d * 3 + Z * z, -d)
    return p, d


tube([V((x * 1.12, -.585 - (.03 if i % 3 else .0), 1.27 + (z - 1.27) * 1.08)) for i, (x, z) in enumerate(uro + uro[:1])], .058, BARK3, 6, "uro")
ball((-.055, -.47, 1.115), .07, AKA, 1, name="tama")
ball((.065, -.43, 1.105), .06, AO, 1, name="tama")


# ---------------------------------------------------------------- 根
def root(ang, ln, w):
    d0, s = math.radians(ang), 1 if R.random() < .5 else -1
    pr = [(.36, .62), (.62, .40), (.92, .20), (.45 + ln * .62, .09), (ln + .45, .02)]
    pts = []
    for i, (r, z) in enumerate(pr):
        a = d0 + s * .13 * S(i * 1.5)
        pts.append(V((r * C(a), r * S(a), z)))
    pts = curve(pts, 2)
    m = len(pts) - 1
    rs, n = [], 8
    for i, p in enumerate(pts):
        t = i / m
        r = w * (1 - t) ** .8 + .028
        f = (pts[min(i + 1, m)] - pts[max(i - 1, 0)]).normalized()
        sd = V((-f.y, f.x, 0)).normalized()
        up = sd.cross(f) * -1 if sd.cross(f).z < 0 else sd.cross(f)
        rg = []
        for j in range(n):
            b = 2 * PI * (j + .5) / n
            q = r * (1.16 if j in (1, 4) else .93) * (1 + U(-.05, .05))
            v = p + sd * C(b) * q * .86 + up * S(b) * q * 1.1
            rg.append(V((v.x, v.y, max(v.z, 0 if S(b) < 0 else .012))))
        rs.append(rg)
    o = loft(rs, BARK, name="root")
    paint(o, BARK2, lambda c, q: q.z < -.15)
    for p in o.data.polygons:
        if p.index < m * n and p.index % n in (1, 4) and p.normal.z > .1:
            o.data.materials.append(BARK3) if len(o.data.materials) < 3 else None
            p.material_index = 2
    if 20 < ang < 150:                                                # 裏の根の付け根にも苔
        paint(o, LEAF[2], lambda c, q: q.z > .30 and c.xy.length < .92 + .25 * noise.noise(c * 3))
    return o


for a, ln, w in ((-150, 1.25, .25), (-78, .74, .20), (-15, 1.10, .24), (32, 1.30, .25), (84, .42, .17), (142, 1.22, .25), (193, .92, .21)):
    root(a, ln * U(.94, 1.1), w)


# ---------------------------------------------------------------- 枝
def limb(pts, r0, r1, n=6, k=2, saki=True):
    p = curve(pts, k)
    m = len(p) - 1
    rr = [(r0 + (r1 - r0) * (i / m) ** .8) * (1 + U(-.05, .05)) for i in range(m + 1)]
    big = n == 9                                                      # 太い枝は、幹と同じ縦の筋
    t = [(p[min(i + 1, m)] - p[max(i - 1, 0)]).normalized() for i in range(m + 1)]
    u = t[0].orthogonal().normalized()
    rs = []
    for i, q in enumerate(p):
        u = (u - t[i] * u.dot(t[i])).normalized()
        w = t[i].cross(u)
        rs.append([q + (u * C(2 * PI * j / n + i * .05) + w * S(2 * PI * j / n + i * .05)) * rr[i] * ((1.12, 1.03, .92)[j % 3] if big else 1) for j in range(n)])
    o = loft(rs, BARK, name="eda")
    o.data.materials.append(BARK2)
    o.data.materials.append(BARK3)
    for f in o.data.polygons:
        if f.index >= m * n:
            f.material_index = 2
        elif big:
            j = f.index % n % 3
            f.material_index = (2 if f.normal.z > -.25 and noise.noise(f.center * 1.3) < .25 else 0) if j == 0 else 1 if j == 2 else 0
        else:
            f.material_index = 1 if f.normal.z < -.3 else 2 if f.normal.dot(V((.6, -.5, .6))) > .62 else 0
    return o


limb([(-.14, .08, 2.45), (-.75, .18, 3.45), (-1.35, .34, 4.5), (-1.6, .32, 5.6), (-1.55, .3, 6.7)], .47, .15, 9, 3)      # 左の太い枝
limb([(-.80, .18, 3.5), (-1.7, .04, 4.22), (-2.6, -.1, 4.5), (-3.2, -.17, 5.05), (-3.25, -.12, 5.8)], .30, .09, 9, 3)     # ぶらんこの枝
limb([(.14, .10, 2.45), (.62, .26, 3.5), (1.02, .47, 4.5), (1.05, .5, 5.6), (.55, .5, 7.2)], .44, .13, 9, 3)             # 右の太い枝
limb([(1.0, .44, 4.35), (1.9, .4, 5.1), (2.75, .2, 5.5), (3.0, .12, 6.1)], .21, .08)
limb([(1.06, .5, 5.4), (1.6, .2, 6.2), (1.95, .2, 6.9)], .16, .07)
limb([(.7, .3, 3.75), (.75, 1.1, 4.7), (.5, 2.0, 5.4), (.5, 2.3, 6.1)], .22, .08)
limb([(-1.3, .32, 4.4), (-1.55, 1.2, 5.1), (-1.88, 1.95, 5.7)], .18, .07)
limb([(-1.6, .32, 5.6), (-1.0, -.4, 6.05), (-.7, -1.0, 6.75)], .13, .06)
limb([(1.05, .47, 5.2), (1.5, -.35, 5.75), (1.75, -.95, 6.3)], .13, .06)
limb([(1.9, .4, 5.1), (2.2, 1.1, 5.2), (2.25, 1.6, 5.5)], .11, .05)
limb([(-1.58, .32, 5.7), (-1.2, .8, 6.5), (-.9, 1.15, 7.1)], .12, .05)
limb([(.45, .12, 2.0), (.78, .30, 2.45), (.92, .43, 2.95)], .09, .035)                                                   # 幹から出た若い枝


def kobu(p, d, r, ln):                                                # 切り落とした枝のあと
    d = V(d).normalized()
    u = d.orthogonal().normalized()
    w = d.cross(u)
    o = loft([[V(p) + d * h + (u * C(2 * PI * j / 9) + w * S(2 * PI * j / 9)) * q * (1.08 if j % 3 == 0 else .97) for j in range(9)] for h, q in ((-.10, r * 1.45), (ln * .45, r * 1.08), (ln, r * 1.12), (ln, r * .86), (ln - .012, r * .82))], BARK, name="kobu")
    for f in o.data.polygons:
        if f.index >= 27:
            o.data.materials.append(W) if len(o.data.materials) < 2 else None
            f.material_index = 1


for a, z, r, ln, up in ((-168, 1.72, .15, .15, .35), (62, 1.42, .11, .10, .2), (162, 2.62, .12, .13, .5)):
    p, d = on_trunk(a, z)
    kobu(p, d + Z * up, r, ln)
kobu((1.32, .30, 4.78), (.7, -.8, .25), .10, .12)
for i, z in enumerate((.86, .98, 1.09, 1.22, 1.32)):                  # 背くらべの傷
    p, d = on_trunk(-30, z)
    box(p + d * .004, (.05, .17 + .05 * (i % 2), .02), W, 0, (0, 0, -30), name="kizu")


def kusa(x, y, s, n=5):                                               # 根もとの草
    for i in range(n):
        a = 2 * PI * i / n + U(-.4, .4)
        q, h, w = V((x + .05 * C(a), y + .05 * S(a), 0)), s * U(.65, 1.1), .022
        t = q + V((C(a), S(a), 0)) * h * U(.25, .55) + Z * h
        bm = bmesh.new()
        b = [bm.verts.new(q + V((C(a + g), S(a + g), 0)) * w) for g in (0, 2.1, 4.2)]
        tp = bm.verts.new(t)
        for g in range(3):
            bm.faces.new((b[g], b[(g + 1) % 3], tp))
        bm.faces.new(b)
        obj(bm, LEAF[i % 2 + 1], "kusa")


for a, r, s in ((-118, .84, .24), (-46, .92, .20), (9, .74, .28), (60, .86, .22), (112, .80, .30), (168, .80, .20), (-172, 1.02, .16)):
    kusa(r * C(math.radians(a)), r * S(math.radians(a)), s)


# ---------------------------------------------------------------- 葉：暗い芯と、5枚ひと組の葉の束
RL = random.Random(21)
CL = [(.15, .60, 7.30, 1.42), (-1.60, .35, 6.92, 1.26), (-2.88, -.05, 6.12, 1.00), (1.80, .30, 6.98, 1.18), (2.92, .15, 6.08, .95), (.45, 2.20, 6.42, 1.28),
      (-1.72, 1.95, 5.98, 1.08), (-.70, -.98, 7.02, .98), (1.72, -.90, 6.66, .84), (2.15, 1.55, 5.75, .88), (.95, .45, 3.05, .32), (-3.45, -.22, 5.12, .42)]
SZ = .76                                                              # 塊の上下のつぶれ


def inside(p, i, k):
    return any(j != i and V(((p.x - x) / r, (p.y - y) / r, (p.z - z) / (r * SZ))).length < k for j, (x, y, z, r) in enumerate(CL))


def clump(ci, dens=78):
    x, y, z, r = CL[ci]
    c, small = V((x, y, z)), r < .5
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1 if small else 2, radius=1)
    for v in bm.verts:
        q = v.co * r * (.78 + noise.noise(v.co * 1.9 + V((ci * 3.1, 0, 0))) * .26)
        v.co = c + V((q.x, q.y, q.z * SZ))
    vs = [v.co.copy() for v in bm.verts]
    fs = [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free()
    tree = BVHTree.FromPolygons(vs, fs)
    col, nor = [3] * len(fs), []
    for f in fs:
        n = (vs[f[1]] - vs[f[0]]).cross(vs[f[2]] - vs[f[0]]).normalized()
        nor += [n] * 3
    pts, n_all = [], round(dens * r * r) if not small else 24
    for _ in range(n_all):                                            # かたよらないように、いくつか試して一番あいた所へ
        best, bd = None, -1
        for _ in range(7):
            d = V((RL.gauss(0, 1), RL.gauss(0, 1), RL.gauss(0, 1))).normalized()
            h = tree.ray_cast(c + d * r * 3, -d)
            if h[0] is None:
                continue
            m = min(((h[0] - q[0]).length for q in pts), default=9)
            if m > bd:
                best, bd = (h[0], d), m
        pts.append(best)
    for p, d in pts:
        if inside(p, ci, .80) or (d.z < .1 and not small and noise.noise(p * 1.3) > .42):
            continue
        ne = p - d * .02                                              # 付け根は芯の中
        if RL.random() < .12:                                         # とび出す束
            p = p + d * .11
        g = V([RL.uniform(-1, 1) for _ in range(3)])
        n = (V((d.x, d.y, d.z * 1.2)) + g * .33).normalized()
        s = n.orthogonal().normalized()
        t = n.cross(s)
        down = (n * n.z - Z)                                          # 葉は下り坂の向きへ長く、重なって垂れる
        down = down.normalized() if down.length > .05 else V((0, 0, 0))
        ph, k = RL.uniform(0, 6.28), (.74 if small else 1.20) * RL.uniform(.90, 1.16)
        v = n.z + .16 * (p.z - 6.5) + RL.uniform(-.16, .16)
        cc = 0 if v > .62 else 1 if v > .08 else 2 if v > -.55 or RL.random() < .7 else 3
        soft_n = ((p - V((.1, .4, 5.6))).normalized() * .5 + d).normalized()
        for j in range(5):
            a = ph + j * 1.2566 + RL.uniform(-.2, .2)
            e, q = s * C(a) + t * S(a), t * C(a) - s * S(a)
            ln = RL.uniform(.27, .34) * k * (1 + .30 * e.dot(down))
            wd = ln * RL.uniform(.30, .37)
            tip = p + e * ln + n * RL.uniform(.0, .07) - Z * RL.uniform(.03, .08)
            mid = p + e * ln * .50 + n * .055
            b = len(vs)
            vs += [ne, mid - q * wd - n * .045, tip, mid + q * wd - n * .045]
            for f in ((b, b + 1, b + 2), (b, b + 2, b + 3)):
                fn = (vs[f[1]] - vs[f[0]]).cross(vs[f[2]] - vs[f[0]]).normalized()
                if fn.dot(n) < 0:
                    f, fn = f[::-1], -fn
                fs.append(f)
                col.append(min(3, cc + (1 if j == 4 and RL.random() < .4 else 0)))
                nor += [(fn * .55 + soft_n * .6).normalized()] * 3
    me = bpy.data.meshes.new("happa")
    me.from_pydata(vs, [], fs)
    for m in LEAF:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", col)
    me.polygons.foreach_set("use_smooth", [True] * len(fs))
    me.normals_split_custom_set(nor)
    o = bpy.data.objects.new("happa", me)
    bpy.context.scene.collection.objects.link(o)
    return len(fs)


print("葉の三角", sum(clump(i) for i in range(len(CL))))

# ---------------------------------------------------------------- 基地の床
Y0, Y1 = -.4, -2.8
nb = 9
for i in range(nb):                                                   # 床板（x 方向）
    w = (Y0 - Y1) / nb
    y = Y0 - w * (i + .5)
    x0 = -1.4 + U(-.03, .03)
    if i == 3:
        box(((x0 - .2) / 2, y, F - .025), (-.2 - x0, w - .02, .05), W2, 0, name="yuka")
        box((.61, y, F - .025), (1.58, w - .02, .05), W, 0, name="yuka")
    else:
        box(((x0 + 1.4) / 2, y, F - .025), (1.4 - x0, w - .02, .05), (W, W2, W, W, W2, W, W, W2, W)[i], 0, name="yuka")
for x in (-1.05, 0, 1.05):                                            # 根太（y 方向）
    beam((x, -.42, F - .10), (x, -2.76, F - .10), .09, .11, W2, 0)
beam((-1.38, -2.35, F - .215), (1.38, -2.35, F - .215), .13, .13, W2, .02)     # 前の梁
beam((-1.2, -.52, F - .215), (1.2, -.52, F - .215), .13, .13, W2, 0)         # 幹に打った梁
for x in (-.32, .30):
    lathe([(.045, 0), (.045, .03), (.025, .04)], TETSU, 6, (x, -.585, F - .215), (90, 0, 0), name="bolt")
for sx in (-1, 1):                                                    # 幹の横から梁をかかえる短い板
    beam((sx * .42, -.30, 1.45), (sx * 1.0, -.52, F - .27), .10, .09, W2, 0)
# 床の縁の板（寄せ集め。下の端はのこぎりで切ったまま）
xs = [-1.40, -.72, -.05, .80, 1.41]
for i, (a, b) in enumerate(zip(xs, xs[1:])):
    n, h = (5, 4, 6, 4)[i], U(.17, .25)
    lo = [(a + .012 + (b - a - .024) * j / n, F - h - (.05 if j % 2 else -.02) + U(-.012, .012)) for j in range(n + 1)]
    prism(lo + [(b - .012, F - .004), (a + .012, F - .004)], .035, (MIDORI, W, AKA, W2)[i], (0, -2.803, 0), (0, U(-.8, .8), 0), name="fuchi")
    for x in (a + .10, b - .10):
        nail((x, -2.8195, F - .07), (90, 0, 0))
for (a, b), h, m in (((-2.79, -2.12), .22, W), ((-2.10, -1.56), .17, MIDORI)):
    beam((-1.398, a, F - h / 2 - .012), (-1.398, b, F - h / 2 - .02), .034, h, m, 0, name="fuchi")


def prop(foot, top, z0, r, fork):                                     # つっかい棒（またのある丸太）
    f, t = V((*foot, z0)), V(top)
    k = f.lerp(t, .72)
    p = curve([f, f.lerp(t, .38) + V((.05, .03, 0)), k], 3)
    o = paint(tube(p, [r * (1 + U(-.06, .06)) * (1.12 - .2 * i / 6) for i in range(7)], BARK, 8, "tsukkai"), W, lambda c, n: abs(n.z) > .9)
    paint(o, BARK2, lambda c, n: abs(n.z) < .9 and n.dot(V((.8, .6, 0))) > .75)
    paint(o, BARK3, lambda c, n: abs(n.z) < .9 and n.dot(V((-.75, -.65, 0))) > .8)
    for v in o.data.vertices:                                         # 足もとは地面に平らに
        v.co.z = max(v.co.z, z0) if v.co.z < z0 + .06 else v.co.z
    for s, h in ((-1, .05), (1, .09)):
        e = t + V((fork * s, 0, h))
        paint(tube([k - V((0, 0, .08)), k.lerp(e, .5) + V((s * .05, 0, 0)), e], [r * .8, r * .68, r * .42], BARK, 6, "tsukkai"), W, lambda c, n: n.z > .8)


prop((-1.1, -2.5), (-.98, -2.35, 2.05), 0, .115, .17)
box((1.0, -2.5, .10), (.42, .22, .20), TETSU, .02, (0, 0, 8), name="block")      # 長さが足りず、ブロックで上げ底
box((1.0, -2.5, .225), (.30, .24, .05), W, .01, (0, 0, -6), name="block")
prop((1.0, -2.5), (.94, -2.35, 2.05), .25, .105, .16)
for i, z in enumerate((.96, 1.02, 1.08, 1.14)):                       # 折れて縛った所
    lathe([(.120, 0), (.128, .028), (.120, .056)], W, 8, (-1.022, -2.413, z), (U(-5, 5), U(-5, 5), 0), name="nawa")
tube([(-1.06, -2.52, 1.08), (-1.10, -2.57, .98), (-1.09, -2.58, .84)], [.016, .016, .022], W, 4, "nawa")
beam((-1.17, -2.44, .62), (-1.10, -2.40, 1.52), .035, .07, W2, .006, (1, 0, 0), "soegi")      # 添え木

# ---------------------------------------------------------------- 手すり
RY = -2.74
for x, h, m in ((-1.36, .78, W2), (.02, .70, W), (1.36, 1.0, W2)):
    box((x, RY, F - .1 + h / 2), (.08, .08, h + .2), m, .012, name="tesuri")
Y_L = RY + .065                                                       # 古いはしごを横にした手すり
for z in (.24, .64):
    beam((-1.34, Y_L, F + z), (1.33, Y_L, F + z - .015), .05, .085, KIN, .012, name="hashigo")
for i in range(8):
    x = -1.15 + i * .325
    beam((x, Y_L, F + .24), (x, Y_L, F + .64), .03, .045, KIN if i != 5 else W, 0, (0, 1, 0), "hashigo")
for z, m, h in ((.13, W2, .10), (.34, MIDORI, .15), (.62, W, .13)):  # 左の手すり
    beam((-1.38, -1.50, F + z), (-1.38, -2.78, F + z + .03), .035, h, m, 0)
# 鍋ぶたの盾
lathe([(.245, 0), (.25, .02), (.21, .045), (.09, .075), (.03, .078)], TETSU, 14, (.47, -2.700, F + .36), (90, 0, 0), name="nabebuta")
lathe([(.022, 0), (.022, .03), (.045, .04), (.045, .06), (.03, .072)], KURO, 7, (.47, -2.775, F + .36), (90, 0, 0), name="nabebuta")
loop((.47, -2.70, F + .625), (0, 1, 0), (0, 0, 1), .045, .07, .010, SHIRO, 7, 3)
# 干したタオル（横木をまたぐ）
tw, n = [], 5
for i in range(n + 1):
    x = -.80 + .46 * i / n
    wv = .018 * S(i * 2.3)
    ln = .42 + .02 * S(i * 1.7)
    path = [(-2.632 + wv * .4, F + .42), (-2.632, F + .62), (-2.644, F + .672), (-2.712, F + .674), (-2.722, F + .60), (-2.722 - .012 + wv, F + .60 - ln * .40), (-2.722 - .012 + wv * 1.3, F + .60 - ln * .52), (-2.73 + wv * 1.5, F + .60 - ln * .78), (-2.73 + wv * 1.6, F + .60 - ln * .90), (-2.73 + wv * 1.7, F + .60 - ln)]
    tw.append(path)
bm = bmesh.new()
f = [[bm.verts.new((-.80 + .46 * i / n + (.012 if j > 5 and i == n else 0), y, z)) for j, (y, z) in enumerate(p)] for i, p in enumerate(tw)]
for i in range(n):
    for j in range(9):
        bm.faces.new((f[i][j], f[i + 1][j], f[i + 1][j + 1], f[i][j + 1]))
bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.012)
paint(obj(bm, SHIRO, "taoru"), AKA, lambda c, n: c.y < -2.70 and (F + .60 - .42 * .53 < c.z < F + .60 - .42 * .38 or F + .60 - .42 * .91 < c.z < F + .60 - .42 * .77))

# ---------------------------------------------------------------- 小屋の骨
PX, YB, YF, HT = 1.35, -.585, -1.50, 2.30
for sx, y, m in ((-1, YB, W2), (1, YB, W), (-1, YF, W), (1, YF, W2)):
    box((sx * PX, y, F + HT / 2 - .06), (.085, .085, HT + .12), m, .012, name="hashira")
for y in (YB, YF):
    beam((-1.46, y, F + HT + .04), (1.46, y, F + HT + .04), .085, .085, W2)
beam((-1.35, YB + .045, F + 1.13), (1.35, YB + .045, F + 1.13), .05, .08, W2, 0)
for sx in (-1, 1):                                                    # 前の柱の火打ち
    beam((sx * 1.33, YF, F + 1.92), (sx * .96, YF, F + HT + .02), .05, .06, W, 0, (0, 1, 0))
# 後ろの壁：板・波板・看板（外が表。中から見えるのは裏の桟）
yw = YB - .045
wz0, wz1 = F + 1.25, F + 1.80                                         # 古い窓
for i, (h, m) in enumerate(((2.02, W), (2.24, W2), (1.93, W), (2.16, W2))):
    x, w = -1.21 + i * .205, .19
    if i < 3:
        box((x, yw, (F + wz0) / 2), (w, .035, wz0 - F), m, .006, (0, U(-.6, .6), 0), name="kabe")
        box((x, yw, (wz1 + F + h) / 2), (w, .035, F + h - wz1), m, .006, name="kabe")
    else:
        box((x, yw, F + h / 2), (w, .035, h), m, .008, (0, U(-1, 1), 0), name="kabe")
for a, b in (((-1.33, wz0), (-.68, wz0)), ((-1.33, wz1), (-.68, wz1))):
    beam((a[0], yw + .015, a[1]), (b[0], yw + .015, b[1]), .15, .06, MIDORI, .01, name="mado")
for x in (-1.285, -.72):
    beam((x, yw + .015, wz0), (x, yw + .015, wz1), .06, .13, MIDORI, 0, (0, 1, 0), "mado")
beam((-1.0, yw + .015, wz0), (-1.0, yw + .015, wz1), .03, .05, MIDORI, 0, (0, 1, 0), "mado")
beam((-1.26, yw + .015, (wz0 + wz1) / 2 + .03), (-.74, yw + .015, (wz0 + wz1) / 2 + .03), .05, .03, MIDORI, 0, name="mado")
corr((-.42, yw - .01, 0), (1, 0, 0), 6, .84, F + .02, F + 2.12, TETSU, .02, lambda t: -.10 * t)
beam((-.44, yw + .035, F + 1.62), (.44, yw + .035, F + 1.60), .04, .09, W2, 0)     # 波板を押さえる板（外）
box((.86, yw, F + 1.12), (.90, .035, 2.10), W, .008, (0, 1.2, 0), name="kanban")
box((.86, yw + .021, F + 1.12), (.84, .010, 2.02), SHIRO, .003, (0, 1.2, 0), name="kanban")
for a, b in (((.46, .18), (1.26, 2.06)), ((.46, .12), (1.26, .12)), ((.46, 2.08), (1.26, 2.08))):
    beam((a[0], yw - .03, F + a[1]), (b[0], yw - .03, F + b[1]), .03, .07, W2, 0)
ys = yw + .028                                                        # 看板の表の絵：さかさまのアイス（後ろへ回ると見える）
prism([(.62, F + 1.05), (.62, F + .55), (.70, F + .40), (1.02, F + .40), (1.10, F + .55), (1.10, F + 1.05)], .016, AKA, (0, ys, 0), name="ice")
prism([(.62, F + .84), (.62, F + .55), (.70, F + .40), (1.02, F + .40), (1.10, F + .55), (1.10, F + .74), (.98, F + .86), (.86, F + .74), (.74, F + .88)], .034, AO, (0, ys, 0), name="ice")
prism([(.80, F + 1.05), (.92, F + 1.05), (.92, F + 1.42), (.80, F + 1.42)], .016, KIN, (0, ys, 0), name="ice")
# 中がわ：宝の地図と、座ぶとん
put(Matrix.Translation(V((.69, yw - .013, F + 1.64))) @ Matrix.Rotation(math.radians(-4), 4, "Y") @ Matrix.Diagonal((.74, 1, .80, 1)), lambda: (
    prism([(-.30, -.20), (-.06, -.215), (.29, -.20), (.31, .19), (.05, .205), (-.29, .20)], .012, SHIRO, (0, -.008, 0), name="chizu"),
    prism([(-.20, -.12), (-.08, -.15), (.03, -.10), (.02, .02), (-.08, .10), (-.21, .05)], .008, KIN, (0, -.017, 0), name="chizu"),
    [box((x, -.017, z), (.045, .008, .018), KURO, 0, (0, q, 0), name="chizu") for x, z, q in ((-.10, -.03, -25), (-.02, .05, -40), (.07, .10, -5), (.15, .05, 45))],
    [box((.20, -.017 - .004 * (q > 0), -.05), (.12, .008, .026), AKA, 0, (0, q, 0), name="chizu") for q in (45, -45)],
    [box((x, -.016, .185), (.07, .010, .03), AO, 0, (0, x * 80, 0), name="chizu") for x in (-.24, .25)]))
for (x, y, z, q), m in (((.62, -1.03, F + .030, 14), AO), ((.66, -1.01, F + .096, -8), AKA)):
    o = box((0, 0, 0), (.46, .46, .085), m, .04, name="zabuton")
    for v in o.data.vertices:
        k = max(abs(v.co.x), abs(v.co.y)) / .23
        v.co.z *= 1.12 - .45 * k * k * (abs(v.co.x * v.co.y) > .02)
    o.data.transform(frame((x, y, z), q))
# 左の壁：古い戸
xd = -PX - .01
box((xd, -1.04, F + .97), (.045, .84, 1.90), MIDORI, .012, (1.5, 0, 0), name="to")
for z, h in ((.50, .62), (1.36, .72)):
    box((xd, -1.04, F + z), (.062, .60, h), SHIRO if z > 1 else W, .010, (1.5, 0, 0), name="to")
box((xd, -1.04, F + 1.36), (.080, .035, .72), MIDORI, 0, (1.5, 0, 0), name="to")
box((xd, -1.04, F + 1.36), (.074, .60, .035), MIDORI, 0, (1.5, 0, 0), name="to")
ball((xd - .05, -1.40, F + .92), .045, KIN, 1, name="nob")
box((xd - .028, -1.40, F + .92), (.03, .03, .03), KIN, 0, name="nob")
for z, m in ((2.06, W2), (2.22, W)):
    beam((xd, YB - .02, F + z), (xd, YF + .02, F + z - .02), .03, .13, m, .008)
# 右の壁：腰板、窓、洗濯板のはね上げ戸
xr = PX + .050
for i, m in enumerate((W, W2, W, W)):
    beam((xr, YB + .03 + .02 * (i % 2), F + .10 + i * .205), (xr, YF - .02 - .03 * (i % 2), F + .10 + i * .205 + U(-.015, .015)), .03, .185, m, .008)
for z, m in ((1.98, W), (2.18, W2)):
    beam((xr, YB + .04, F + z), (xr, YF - .04, F + z), .03, .17, m, .008)
hx, hz, an = xr + .02, F + 1.90, math.radians(52)                     # 洗濯板
dn, nm = V((S(an), 0, -C(an))), V((C(an), 0, S(an)))
bp = V((hx, -1.04, hz))
box((xr + .012, -1.04, hz + .005), (.05, .50, .05), W2, 0, name="sentaku")
beam(bp, bp + dn * .74, .52, .035, W2, .012, nm, "sentaku")
for i in range(6):
    q = bp + dn * (.14 + i * .085) + nm * .018
    beam(q - V((0, .20, 0)), q + V((0, .20, 0)), .045, .03, SHIRO, 0, nm, "sentaku")
e = bp + dn * .66
beam((xr, -.80, F + .84), e + V((0, .24, 0)) - nm * .015, .025, .025, W, 0)

# ---------------------------------------------------------------- 屋根：ひっくり返した子ども用プール
CX, CY, AX, AY, ZR = 0, -1.30, 1.60, 1.25, F + HT + .08
nr = 20


def pool(t, k=1.0, z=0.0):
    a = 2 * PI * t
    sag = -.05 * max(0, C(a - 4.0)) + .03 * S(3 * a)
    return V((CX + AX * k * C(a), CY + AY * k * S(a), ZR + z + sag))


def teppen(t, k, z):                                                  # 天井の布：ふちは輪に、まん中は平ら
    p = pool(t, k, z)
    return p if k > .9 else V((p.x, p.y, ZR + z))


WA = [(.155, -.055), (.155, .055), (.095, .124), (-.095, .124), (-.155, .055), (-.155, -.055), (-.095, -.124), (.095, -.124)]     # 輪の切り口（上下の輪とは、ふちだけで触れる）
RV = []
for j, (m, k) in enumerate(((AO, 1.0), (SHIRO, .985), (AO, .965))):
    bm = bmesh.new()
    rs = []
    for i in range(nr):
        a = 2 * PI * i / nr
        c, n = pool(i / nr, k, .145 + j * .245), V((C(a) / AX, S(a) / AY, 0)).normalized()
        rr = (.72 if (j, i) in ((2, 5), (2, 6)) else 1) * (.96 if i % 2 else 1.03)             # 少しへこんだ所
        rs.append([bm.verts.new(c + n * x * rr + Z * z) for x, z in WA])
    RV.append([[v.co.copy() for v in r] for r in rs])
    for i in range(nr):
        p, q = rs[i], rs[(i + 1) % nr]
        for s in range(8):
            bm.faces.new((p[s], q[s], q[(s + 1) % 8], p[(s + 1) % 8]))
    obj(bm, m, "pool")
bm = bmesh.new()                                                      # 底（いまは天井）
top, bot = [], []
for k, z, g in ((.93, .70, top), (.55, .74, top), (.93, .55, bot), (.80, .47, bot)):
    g.append([bm.verts.new(teppen(i / nr, k, z)) for i in range(nr)])
for g in (top, bot):
    for a, b in zip(g, g[1:]):
        for i in range(nr):
            bm.faces.new((a[i], a[(i + 1) % nr], b[(i + 1) % nr], b[i]))
    bm.faces.new(g[-1])
for i in range(nr):
    bm.faces.new((top[0][i], top[0][(i + 1) % nr], bot[0][(i + 1) % nr], bot[0][i]))
obj(bm, AO, "pool")


def facet(j, i):
    """輪 j の i 番めの、いちばん外の面：まん中・横の向き・外向き。"""
    a, b, c, d = RV[j][i][0], RV[j][i][1], RV[j][(i + 1) % nr][1], RV[j][(i + 1) % nr][0]
    u = ((d + c) - (a + b)).normalized()
    n = u.cross((b + c) - (a + d)).normalized()
    return (a + b + c + d) / 4, u, n


def on_pool(j, i, poly, m, th=.014, off=0.0, name="e"):
    c, u, n = facet(j, i)
    o = prism(poly, th, m, name=name)
    o.data.transform(Matrix.Translation(c + n * (th / 2 - .004 + off)) @ Matrix((u, -n, n.cross(u))).transposed().to_4x4())
    return o


FISH = [(-.15, .005), (-.08, .048), (.02, .052), (.07, .015), (.13, .05), (.115, 0), (.13, -.05), (.07, -.015), (.02, -.052), (-.08, -.045)]
for i, m in ((11, KIN), (13, SHIRO), (15, KIN), (17, SHIRO), (19, KIN), (2, SHIRO), (8, KIN)):
    on_pool(0, i, FISH, m, name="sakana")
    on_pool(0, i, [(-.105 + .014 * C(q), .012 + .014 * S(q)) for q in [2 * PI * w / 5 for w in range(5)]], KURO, .012, .010, "sakana")
for r in (12, -38):                                                   # つぎ当て（黄色いテープ）
    q = math.radians(r)
    on_pool(1, 17, [(x * C(q) - z * S(q), x * S(q) + z * C(q)) for x, z in ((-.17, -.04), (.17, -.04), (.17, .04), (-.17, .04))], KIN, .014, .008 if r > 0 else 0, name="tape")
c, u, n = facet(2, 13)
lathe([(.05, 0), (.05, .02), (.028, .03), (.028, .07), (.036, .075), (.03, .09)], KIN, 7, c - n * .01, (90, 0, math.degrees(math.atan2(n.x, -n.y))), name="sen")

# プールの底の絵（中から見上げると、たこと目が合う）
zc = ZR + .455


def flat(poly, z, m, th=.012):
    poly = [(.02 + x * .98, -3.02 - y) for x, y in poly]
    bm = bmesh.new()
    a, b = [bm.verts.new((x, y, z)) for x, y in poly], [bm.verts.new((x, y, z + th)) for x, y in poly]
    bm.faces.new(a), bm.faces.new(b)
    for i in range(len(a)):
        bm.faces.new((a[i], a[(i + 1) % len(a)], b[(i + 1) % len(a)], b[i]))
    return obj(bm, m, "tako")


def disc(x, y, rx, ry, n, z, m, th=.012):
    return flat([(x + rx * C(2 * PI * i / n), y + ry * S(2 * PI * i / n)) for i in range(n)], z, m, th)


disc(0, -1.06, .36, .28, 14, zc - .015, AKA, .08)
for i in range(6):
    x = -.36 + i * .144
    d = (i - 2.5) * .10
    flat([(x - .065, -1.20), (x + .065, -1.20), (x + d + .05, -1.44 + abs(d) * .5), (x + d * 1.6, -1.53 + abs(d) * .7), (x + d - .05, -1.42 + abs(d) * .5)], zc - .008, AKA, .16)
for s, px in ((-1, .03), (1, -.02)):
    disc(s * .15, -1.06, .105, .11, 10, zc - .028, SHIRO, .02)
    disc(s * .15 + px, -1.08, .048, .052, 8, zc - .040, KURO, .02)
disc(0, -1.23, .06, .05, 8, zc - .028, KIN, .02)
tube([(.66, -1.75, zc + .10), (.67, -1.76, zc - .16)], .008, KURO, 4, "sen")      # 栓がぶら下がる
lathe([(.05, 0), (.04, .05), (.012, .06)], KURO, 8, (.67, -1.76, zc - .21), name="sen")
for x, y in ((-1.35, YF), (1.35, YF), (-1.18, YB), (1.18, YB)):       # 梁に縛るひも
    q = pool((math.atan2((y - CY) / AY, x / AX) / (2 * PI)) % 1)
    d = V((.72 if x > 0 else -.72, .7 if y > CY else -.7, 0))
    q = V((q.x * .97, y, ZR))
    loop(q + V((0, 0, .11)), d, Z, .22, .22, .014, W, 8)


# ---------------------------------------------------------------- 屋根の上のシャチの浮き輪（頭がふちから落ちかけ）
def shachi():
    pr = [(-.90, .045, .05, -.03), (-.80, .15, .13, -.01), (-.60, .235, .215, .0), (-.28, .285, .27, .015), (.05, .28, .265, .02), (.36, .21, .20, .05), (.62, .12, .125, .11), (.82, .06, .075, .17)]
    n = 12
    b = loft([[(x, ry * C(2 * PI * (i + .5) / n), zc_ + rz_ * S(2 * PI * (i + .5) / n)) for i in range(n)] for x, ry, rz_, zc_ in pr], KURO, name="shachi")
    paint(b, SHIRO, lambda c, q: q.z < (-.55 if c.x < .1 else -.72))
    # 背びれ・尾びれ・胸びれ（空気の入ったまくらの厚み）
    for poly, y0, y1 in (([(-.20, .24), (.20, .24), (.26, .60), (.17, .59), (-.02, .46)], .062, .02),):
        bm = bmesh.new()
        a = [[bm.verts.new((x, s * (y0 + (y1 - y0) * (z - .24) / .36), z)) for x, z in poly] for s in (-1, 1)]
        bm.faces.new(a[0]), bm.faces.new(a[1])
        for i in range(5):
            bm.faces.new((a[0][i], a[0][(i + 1) % 5], a[1][(i + 1) % 5], a[1][i]))
        obj(bm, KURO, "shachi")
    for s in (-1, 1):
        for poly, z, th, m, rot in (([(.70, 0), (.90, 0), (1.08, s * .30), (.98, s * .34), (.80, s * .17)], .175, .06, KURO, 0),
                                    ([(-.44, s * .20), (-.20, s * .22), (-.10, s * .50), (-.20, s * .56), (-.36, s * .44)], -.09, .06, KURO, -16)):
            bm = bmesh.new()
            a = [[bm.verts.new((x, y, z + h + abs(y) * math.tan(math.radians(rot)))) for x, y in poly] for h in (-th / 2, th / 2)]
            bm.faces.new(a[0]), bm.faces.new(a[1])
            for i in range(5):
                bm.faces.new((a[0][i], a[0][(i + 1) % 5], a[1][(i + 1) % 5], a[1][i]))
            obj(bm, m, "shachi")
        # 目の上の白い丸と、目
        tb2 = BVHTree.FromPolygons([v.co.copy() for v in b.data.vertices], [list(p.vertices) for p in b.data.polygons])
        for cx, cz, rx, rz_, m, off in ((-.45, .070, .135, .072, SHIRO, .010), (-.655, .005, .040, .040, SHIRO, .010), (-.662, -.002, .021, .021, KURO, .017)):
            bm = bmesh.new()
            ring = []
            for i in range(9):
                q = 2 * PI * i / 9
                x, zz = cx + rx * C(q), cz + rz_ * S(q) + .25 * rz_ * C(q)
                h = tb2.ray_cast(V((x, s * 2, zz)), V((0, -s, 0)))
                ring.append(bm.verts.new(h[0] + h[1] * off))
            lo = [bm.verts.new(v.co - V((0, s * .03, 0))) for v in ring]
            bm.faces.new(ring), bm.faces.new(lo)
            for i in range(9):
                bm.faces.new((ring[i], ring[(i + 1) % 9], lo[(i + 1) % 9], lo[i]))
            obj(bm, m, "shachi")
        loop((-.10, s * .10, .285), (1, 0, 0), (0, s * .45, 1), .10, .07, .016, DAI, 8, 5, "totte")      # つかまる取っ手
    lathe([(.035, 0), (.035, .015), (.018, .02), (.018, .045)], SHIRO, 6, (.30, 0, .24), (0, 8, 0), name="shachi")


SM = Matrix.Translation(V((.17, -2.27, ZR + 1.09))) @ Matrix.Rotation(math.radians(42), 4, "Z") @ Matrix.Rotation(math.radians(-13), 4, "Y") @ Matrix.Rotation(math.radians(7), 4, "X") @ Matrix.Scale(1.08, 4)
put(SM, shachi)
for x, ry, rz_, zz in ((-.30, .30, .285, .012), (.30, .245, .24, .045)):       # くくるひも：胴を回って、輪の下へ
    loop(SM @ V((x, 0, zz)), SM.to_3x3() @ V((0, 1, 0)), SM.to_3x3() @ Z, ry, rz_, .013, W, 12, 4)
    f = SM @ V((x, -ry * .97, zz - rz_ * .25))
    q = pool((math.atan2((f.y - CY) / AY, (f.x - CX) / AX) / (2 * PI)) % 1)
    n = V(((q.x - CX) / AX ** 2, (q.y - CY) / AY ** 2, 0)).normalized()
    tube(curve([f, q + n * .178 + Z * .66, q + n * .188 + Z * .39, q + n * .180 + Z * .13, q + n * .10 - Z * .035, q - n * .10 - Z * .02], 2), .013, W, 4, "himo")

# ---------------------------------------------------------------- 旗ざお兼、荷あげの滑車
fx, fy = -1.47, -2.75
tube([(fx, fy, F - .22), (fx - .01, fy, 4.0), (fx - .07, fy - .02, 5.75)], [.027, .025, .019], TETSU, 6, "sao")
ball((fx - .07, fy - .02, 5.77), .05, KIN, 1, name="sao")
for z in (F + .10, F + .56, F + .61):
    loop((-1.415, -2.745, z), (1, 0, 0), (0, 1, 0), .098, .062, .013, W, 8)
fl = []
for i in range(6):
    t = i / 5
    x, w = fx - .06 - t * 1.05, .30 * (1 - t * .82)
    y = fy - .02 + .10 * S(t * 5.2)
    z = 5.38 - .10 * t - .04 * S(t * 5)
    fl.append([(x, y - .008, z - w), (x, y - .008, z + w), (x, y + .008, z + w), (x, y + .008, z - w)])
loft(fl, KIN, name="hata")
for s in (-1, 1):                                                     # 旗の印：星
    st = [(.12 * (1 if i % 2 == 0 else .48) * S(PI * i / 5), .12 * (1 if i % 2 == 0 else .48) * C(PI * i / 5)) for i in range(10)]
    prism(st, .012, AO, (fx - .34, fy + .068 + s * .012, 5.33), (0, 0, -8), name="hoshi")
beam((fx + .07, fy, 3.50), (-2.02, fy, 3.56), .06, .07, W2, .008, name="ude")
beam((fx - .02, fy, 3.10), (-1.84, fy, 3.52), .045, .05, W, 0, (0, 1, 0), "ude")
for z in (3.50, 3.12):
    loop((fx - .005, fy, z), (1, 0, 0), (0, 1, 0), .055, .055, .014, W, 7)
wx, wz = -1.93, 3.34
lathe([(.092, -.026), (.092, -.016), (.074, -.010), (.074, .010), (.092, .016), (.092, .026)], KIN, 10, (wx, fy, wz), (90, 0, 0), name="kassha")
for s in (-1, 1):
    beam((wx, fy + s * .036, wz - .03), (wx, fy + s * .036, wz + .20), .012, .04, TETSU, 0, (1, 0, 0), "kassha")
lathe([(.02, -.05), (.02, .05)], TETSU, 6, (wx, fy, wz), (90, 0, 0), name="kassha")
bx, bz = wx - .084, 1.02                                              # つり下げバケツ
tube([(bx, fy, bz + .44), (bx, fy, wz)] + [(wx - .084 * C(a), fy, wz + .084 * S(a)) for a in (.7, 1.57, 2.44)] + [(wx + .084, fy, wz), (-1.60, -2.60, 2.62), (-1.41, -2.52, F + .60)], .012, W, 5, "rope")
loop((-1.38, -2.52, F + .635), (1, 0, 0), Z, .034, .085, .014, W, 7)
tube([(-1.41, -2.51, F + .60), (-1.43, -2.50, F + .44), (-1.425, -2.49, F + .30)], .011, W, 4, "rope")


def baketsu():
    lathe([(.125, 0), (.170, .29), (.182, .295), (.182, .32), (.158, .32), (.118, .03)], DAI, 11, name="baketsu")
    lathe([(.1475, .125), (.1545, .17)], SHIRO, 11, name="baketsu")
    tube([(.172 * C(a), 0, .30 + .15 * S(a)) for a in [PI * i / 7 for i in range(8)]], .011, TETSU, 5, "baketsu")
    box((.03, .02, .28), (.13, .03, .20), AO, 0, (8, 14, 10), name="hon")
    box((.02, -.04, .27), (.13, .025, .19), AKA, 0, (-6, 4, 16), name="hon")
    box((.022, -.0485, .335), (.07, .008, .045), SHIRO, 0, (-6, 4, 16), name="hon")


put(frame((bx, fy, bz), 25, 0, 0), baketsu)

# ---------------------------------------------------------------- 望遠鏡（ラップの芯。右前の柱の上）
p0, p1 = V((1.12, -2.50, F + 1.03)), V((1.63, -3.01, F + 1.13))
tube([p0, p0.lerp(p1, .55)], .036, W, 8, "boen")
tube([p0.lerp(p1, .45), p1], .050, SHIRO, 8, "boen")
tube([p1, p1.lerp(p0, .12)], .061, AKA, 8, "boen")
tube([p0, p0.lerp(p1, .07)], .047, KURO, 8, "boen")
tube([p0.lerp(p1, .43), p0.lerp(p1, .50)], .055, AKA, 8, "boen")
q = p0.lerp(p1, .47)
for s in (-1, 1):
    beam((1.36 + s * .03, RY + s * .03, F + .84), q + V((s * .052, s * .052, .05)), .03, .035, W, 0, (1, -1, 0))
loop(q + V((0, 0, -.02)), (.707, .707, 0), Z, .078, .075, .012, W, 8)

# ---------------------------------------------------------------- 糸電話：基地の角の柱から、坂の下の杭へ
box((5.0, -2.92, .62), (.09, .09, 1.24), W2, .012, (0, 0, 9), name="kui")
for (x, y, z) in ((1.36, RY - .088, F + .66), (5.00, -3.012, 1.05)):
    lathe([(.055, 0), (.055, .13), (.048, .135)], TETSU, 8, (x - .065, y, z), (0, 90, 0), name="kan")
    lathe([(.058, .04), (.058, .09)], AKA, 8, (x - .065, y, z), (0, 90, 0), name="kan")
tube(curve([(1.42, RY - .088, F + .66), (3.2, -2.93, F - .46), (4.94, -3.012, 1.05)], 4), .009, SHIRO, 3, "ito")
lathe([(.05, 0), (.035, .03)], AKA, 6, (5.00, -2.92, 1.235), name="kui")
box((-.95, -.87, F + .16), (.50, .34, .32), W, .012, (0, 0, 6), name="hako")     # 木箱のつくえ
for z in (.09, .23):
    box((-.95, -1.04, F + z), (.46, .03, .06), W2, 0, (0, 0, 6), name="hako")
for i, m in enumerate((AKA, SHIRO, AO)):                              # 漫画の束
    box((-1.05, -.87, F + .335 + i * .03), (.17, .24, .03), m, 0, (0, 0, 8 - i * 11), name="hon")
lathe([(.07, 0), (.07, .13), (.04, .15)], KIN, 8, (-.80, -.85, F + .32), name="kan")

# ---------------------------------------------------------------- 上り口の坂
AN = math.radians(32.2)
RX0, RX1 = 1.38, 1.38 + F / math.tan(AN)
YC, T, C1 = -2.15, .065, C(AN)


def rz(x):
    return (RX1 - x) * math.tan(AN)


mid_x = 3.05
for i, y in enumerate((-.40, 0, .40)):                                # 板3列、まん中でつなぐ
    for a, b, m in ((RX0, mid_x + (.16, -.22, .05)[i], (W, W2, W)[i]), (mid_x + (.16, -.22, .05)[i] + .012, RX1, (W2, MIDORI, W)[i])):
        dz, th = U(-.008, 0), T / C1
        if b == RX1:
            pl = [(a, rz(a) + dz), (b, 0), (b - th / math.tan(AN), 0), (a, rz(a) - th)]
        else:
            pl = [(a, rz(a) + dz), (b, rz(b) + dz), (b, rz(b) - th), (a, rz(a) - th)]
        prism(pl, .385, m, (0, YC + y, 0), bevel=.008, name="saka")
d, u = V((C1, 0, -S(AN))), V((S(AN), 0, C1))
for i in range(9):                                                    # すべり止め
    x = RX0 + .28 + i * .375
    c = V((x, YC + U(-.02, .02), rz(x) + .010))
    sk = U(-.02, .02)
    beam(c - V((sk, .56, -sk * .6)), c + V((sk, .56, -sk * .6)), .055, .035, (W2, W)[i in (2, 7)], 0, u, "sanzan")
for x in (1.62, mid_x - .02, 4.1):                                    # 裏の横木
    c = V((x, YC, rz(x) - T / C1 - .03))
    beam(c - V((0, .58, 0)), c + V((0, .58, 0)), .13, .06, W2, 0, u, "ura")
hx_ = mid_x - .02                                                     # まん中の馬（脚2本と横木）
zt = rz(hx_) - T / C1 - .06
for s in (-1, 1):
    beam((hx_ + .05, YC + s * .62, 0.045), (hx_, YC + s * .46, zt + .02), .08, .08, W, .01, (1, 0, 0), "uma")
    box((hx_ + .05, YC + s * .62, .02), (.16, .14, .04), W2, .008, name="uma")
beam((hx_ + .02, YC - .54, .42), (hx_ + .02, YC + .54, .52), .035, .09, W2, 0, (0, 0, 1), "uma")


def kibako(m=W):                                                      # すかしの木箱（板 3 段）
    box((0, 0, .14), (.40, .30, .25), W2, 0, name="hako")
    for z in (.05, .14, .23):
        for y in (-.16, .16):
            box((0, y, z), (.45, .022, .075), m, 0, name="hako")
        for x in (-.212, .212):
            box((x, 0, z), (.022, .30, .075), m, 0, name="hako")


put(frame((3.50, -2.12, -.0125), 6), kibako)
put(frame((3.46, -2.17, .241), -9), lambda: kibako(MIDORI))

# ---------------------------------------------------------------- 古タイヤのぶらんこ
SX, SY = -2.62, -.10
bm = bmesh.new()
n1, pf = 16, [(.335, -.055), (.335, .055), (.30, .095), (.215, .085), (.20, .05), (.20, -.05), (.215, -.085), (.30, -.095)]
tilt = Matrix.Rotation(math.radians(24), 3, "Z")
rs = []
for i in range(n1):
    a = 2 * PI * i / n1
    rs.append([bm.verts.new(V((SX, SY, .837)) + tilt @ V((r * (1 if q > 1 or i % 2 else .965) * C(a), y, r * (1 if q > 1 or i % 2 else .965) * S(a)))) for q, (r, y) in enumerate(pf)])
for i in range(n1):
    p, q = rs[i], rs[(i + 1) % n1]
    for s in range(8):
        bm.faces.new((p[s], q[s], q[(s + 1) % 8], p[(s + 1) % 8]))
obj(bm, KURO, "taiya")
tube([(SX, SY, 1.17), (SX, SY, 4.45)], .024, W, 6, "rope")
tl = [V((SX, SY, 1.10)) + tilt @ V((0, .125 * C(a), .075 * S(a))) for a in [2 * PI * i / 8 for i in range(9)]]
tube(tl, .024, W, 5, "rope")
for z, r in ((1.20, .05), (1.92, .045)):
    ball((SX, SY, z), r, W, 1, name="rope")
for dx in (-.028, .028):                                              # 枝に巻いた所
    loop((SX + dx, SY, 4.50), (0, 1, 0), Z, .20, .20, .026, W, 9)


# ---------------------------------------------------------------- 裏：子どもたちの持ち物
def jitensha():                                                       # 前が -x、右の面が +y
    fr, bk, r = V((-.46, 0, .23)), V((.46, 0, .23)), .20
    for c in (fr, bk):
        tube([c + V((r * C(a), 0, r * S(a))) for a in [2 * PI * i / 12 for i in range(13)]], .030, KURO, 5, "jiten")
        for i in range(3):
            q = V((C(i * 1.047 + .3), 0, S(i * 1.047 + .3))) * r
            tube([c - q, c + q], .006, SHIRO, 3, "jiten")
        lathe([(.03, -.045), (.03, .045)], TETSU, 6, c, (90, 0, 0), name="jiten")
    bb, st, hd, ht = V((.10, 0, .21)), V((.22, 0, .52)), V((-.33, 0, .60)), V((-.37, 0, .47))
    for a, b, q in ((bb, st, .021), (bb, ht, .026), (st - V((.02, 0, .06)), hd - V((0, 0, .04)), .021), (ht - V((.008, 0, .02)), hd + V((.02, 0, .07)), .024)):
        tube([a, b], q, AKA, 6, "jiten")
    for s in (-1, 1):
        tube([bb + V((0, s * .02, 0)), bk + V((0, s * .040, 0))], .013, AKA, 5, "jiten")
        tube([st + V((-.02, s * .015, -.05)), bk + V((0, s * .040, 0))], .013, AKA, 5, "jiten")
        tube([ht + V((0, s * .02, 0)), ht + V((-.02, s * .042, -.05)), fr + V((0, s * .042, 0))], .014, AKA, 5, "jiten")
        tube([hd + V((.02, 0, .07)), hd + V((.0, s * .09, .12)), hd + V((.06, s * .22, .13))], .013, TETSU, 5, "jiten")
        tube([hd + V((.055, s * .20, .13)), hd + V((.085, s * .29, .13))], .022, DAI, 6, "jiten")
        box(bb + V((s * .07, s * .075, s * .05)), (.09, .05, .022), KURO, 0, name="jiten")
        tube([bb, bb + V((s * .07, s * .05, s * .05))], .010, TETSU, 4, "jiten")
    lathe([(.055, -.008), (.055, .008)], TETSU, 9, bb + V((0, .035, 0)), (90, 0, 0), name="jiten")
    tube([st - V((.01, 0, .03)), st + V((.02, 0, .07))], .014, TETSU, 5, "jiten")
    loft([[(-.10, -.025, .585), (-.10, .025, .585), (-.10, .02, .625), (-.10, -.02, .625)], [(.04, -.05, .58), (.04, .05, .58), (.04, .045, .635), (.04, -.045, .635)],
          [(.13, -.08, .585), (.13, .08, .585), (.13, .07, .655), (.13, -.07, .655)], [(.18, -.06, .60), (.18, .06, .60), (.18, .05, .65), (.18, -.05, .65)]], KURO, loc=(.13, 0, -.005), name="jiten")
    lathe([(.095, .43), (.125, .64), (.112, .64), (.085, .45)], SHIRO, 8, (-.52, 0, 0), name="jiten")       # 前かご
    tube([(-.35, 0, .55), (-.44, 0, .54)], .016, TETSU, 5, "jiten")
    tube([(-.44, 0, .44), (-.46, 0, .23)], .010, TETSU, 4, "jiten")
    for c, a0, a1 in ((fr, 40, 165), (bk, 15, 150)):                  # どろよけ
        rs = []
        for i in range(5):
            a = math.radians(a0 + (a1 - a0) * i / 4)
            q = V((C(a), 0, S(a)))
            rs.append([c + q * .243 + V((0, -.045, 0)), c + q * .243 + V((0, .045, 0)), c + q * .253 + V((0, .045, 0)), c + q * .253 + V((0, -.045, 0))])
        loft(rs, AKA, name="jiten")


BX, BY = .24, .90
put(frame((BX, BY, 0), 3) @ Matrix.Rotation(math.radians(10), 4, "X"), jitensha)


def randoseru(m):
    box((0, 0, .15), (.25, .15, .28), m, .025, name="kaban")
    prism([(-.13, .30), (-.13, .07), (-.10, .03), (-.05, .015), (.05, .015), (.10, .03), (.13, .07), (.13, .30)], .022, m, (0, -.088, 0), name="kaban")
    loft([[(x, -.098, .29), (x, -.06, .322), (x, .04, .322), (x, .078, .29), (x, .07, .27), (x, -.08, .27)] for x in (-.13, .13)], m, name="kaban")
    box((0, -.104, .05), (.05, .014, .045), KIN, 0, name="kaban")
    box((0, -.102, .20), (.20, .010, .012), W, 0, name="kaban")
    for s in (-1, 1):
        tube([(s * .06, .07, .28), (s * .09, .115, .20), (s * .09, .10, .08), (s * .07, .07, .03)], .016, m, 4, "kaban")


put(frame((-.87, .17, .032), 80, 14, -5), lambda: randoseru(AKA))
put(frame((.84, .15, .035), 98, 16, 6), lambda: randoseru(MIDORI))


def ami(a, b, rad):                                                   # 虫とり網：幹に立てかける
    a, b = V(a), V(b)
    d = (b - a).normalized()
    o = V((b.x, b.y, 0)).normalized()                                 # 外向き
    s = d.cross(o).normalized()
    o = s.cross(d).normalized()
    c = b + d * rad
    tube([a, b], .016, W, 5, "ami")
    tube([c + (d * -C(q) + s * S(q)) * rad for q in [2 * PI * i / 12 for i in range(13)]], .013, DAI, 5, "ami")
    rs = []
    for k, off, dz in ((1.0, 0, 0), (.86, .12, -.02), (.55, .26, -.09), (.16, .36, -.19)):
        rs.append([c + o * off * .55 + Z * dz * 1.2 + (d * -C(q) + s * S(q)) * rad * k for q in [2 * PI * i / 10 for i in range(10)]])
    loft(rs, SHIRO, name="ami")


ami((-.83, 1.02, .008), (-.47, .60, 1.42), .17)


def mushikago():
    box((0, 0, .015), (.28, .20, .03), DAI, .006, name="kago")
    box((0, 0, .19), (.28, .20, .03), DAI, .006, name="kago")
    for x in (-.125, -.0625, 0, .0625, .125):
        for y in (-.088, .088):
            box((x, y, .10), (.014, .014, .16), SHIRO, 0, name="kago")
    for y in (-.03, .03):
        for x in (-.13, .13):
            box((x, y, .10), (.014, .014, .16), SHIRO, 0, name="kago")
    tube([(-.10, 0, .20), (-.07, 0, .27), (.07, 0, .27), (.10, 0, .20)], .012, KIN, 5, "kago")
    loft([[(-.10, y, .03) for y in (-.03, .03)] + [(-.10, .02, .05), (-.10, -.02, .05)], [(0, -.05, .03), (0, .05, .03), (0, .03, .085), (0, -.03, .085)], [(.08, -.02, .03), (.08, .02, .03), (.08, .015, .06), (.08, -.015, .06)]], KURO, name="kago")


put(frame((-1.30, .62, 0), 70), mushikago)

save(HERE, "akichi_ki", wake=("happa",))
