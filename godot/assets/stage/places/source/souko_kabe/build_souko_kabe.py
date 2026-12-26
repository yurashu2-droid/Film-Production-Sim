"""倉庫の建物（壁・柱・屋根の内側）2回目。  python dougu/bl.py x_souko_kabe/build_souko_kabe.py
壁を層にした：腰壁（手前）→ 笠木の棚 → すじかい → 胴縁 → 波板（0.33 m 奥）。壁の道具は「棚のすき間の壁」ごとにまとめてある。"""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
R = random.Random(11)
CREAM, SAGE, METAL = mat("cream", "#DCD2B5"), mat("sage", "#A9B39F"), mat("metal", "#A3AFB4", .5)
TEAL, TEALD = mat("teal", "#2F7E7C"), mat("teal_dk", "#25605E")
BLOCK, MORT = mat("block", "#BDB6A5"), mat("mortar", "#85817A")
RED, REDD = mat("steel_red", "#C4583F", .6), mat("red_dk", "#8F4A36", .7)
YEL, NAVY, DOOR, WOOD = mat("yellow", "#EBB93C"), mat("navy", "#2C303C"), mat("door", "#6C93A8"), mat("wood", "#B98A55")
BLUE, GREEN, WHITE = mat("bluesheet", "#2C76C6", .5), mat("green", "#5E9A58"), mat("white", "#ECE8DC", .6)
GLASS, FRP = mat("glass", "#DDF0F6", .3, 0, .9), mat("frp", "#CFE0C2", .5, 0, .25)

X, Y, EAVE, RIDGE = 17.0, 12.0, 6.40, 8.60
CF, CD = -.28, .10                                                       # 波板の手前の面、折れの深さ
FR = [-34 / 3, -17 / 3, 0, 17 / 3, 34 / 3]                               # 骨組みの並ぶ x
PUR = [.80, 2.35, 3.90, 5.45, 7.00, 8.55, 10.10, 11.65]                  # 母屋の |y|
HID = {"N": [(-12.2, -5.0), (5.0, 12.2)], "S": [(-10.8, -3.6), (3.4, 10.6)], "E": [], "W": []}      # 荷棚の裏（作りこまない）


def rz(y): return RIDGE - (RIDGE - EAVE) * abs(y) / Y                    # 屋根の高さ
def hid(s, a): return any(p < a < q for p, q in HID[s])


def at(side, a, i, z):
    """壁の座標：a 壁に沿って、i 内がわへ、z 高さ"""
    return V({"N": (a, Y - i, z), "S": (a, -Y + i, z), "E": (X - i, a, z), "W": (-X + i, a, z)}[side])


IN = {"N": V((0, -1, 0)), "S": V((0, 1, 0)), "E": V((-1, 0, 0)), "W": V((1, 0, 0))}
YAW = {"N": 0, "S": 180, "E": -90, "W": 90}


class On:
    """壁の1か所の前。この中では「右が +X、手前が -Y、壁の内側の面が y = 0」で作る"""
    def __init__(self, side, a, i=0, z=0, turn=0):
        self.m = Matrix.Translation(at(side, a, i, z)) @ Matrix.Rotation(math.radians(YAW[side] + turn), 4, "Z")

    def __enter__(self):
        self.b = set(bpy.data.objects)

    def __exit__(self, *e):
        for o in set(bpy.data.objects) - self.b:
            o.data.transform(self.m)


class Turn(On):
    """作った物を loc へ、rot 度まわして置く"""
    def __init__(self, loc, rot=(0, 0, 0)):
        self.m = Matrix.Translation(V(loc)) @ Euler([math.radians(q) for q in rot]).to_matrix().to_4x4()


class Stand(Turn):
    """Turn と同じ。最後に、いちばん低い点を床へ合わせる"""
    def __exit__(self, *e):
        os_ = set(bpy.data.objects) - self.b
        lo = min((self.m @ v.co).z for o in os_ for v in o.data.vertices)
        for o in os_:
            o.data.transform(Matrix.Translation((0, 0, -lo)) @ self.m)


def wb(side, a0, a1, i0, i1, z0, z1, m, bevel=0, name="ita"):
    da, di, dz = abs(a1 - a0), i1 - i0, z1 - z0
    return box(at(side, (a0 + a1) / 2, (i0 + i1) / 2, (z0 + z1) / 2), (da, di, dz) if side in "NS" else (di, da, dz), m, bevel, name=name)


def B(x0, x1, i0, i1, z0, z1, m, bevel=0, name="ita", rot=(0, 0, 0)):
    return box(((x0 + x1) / 2, -(i0 + i1) / 2, (z0 + z1) / 2), (x1 - x0, i1 - i0, z1 - z0), m, bevel, rot, name=name)


def P(x, i, z): return V((x, -i, z))


def plate(poly, x, i0, i1, z, m, name="katachi", bevel=0):
    return prism(poly, i1 - i0, m, (x, -(i0 + i1) / 2, z), bevel=bevel, name=name)


def disk(x, i, z, r, th, m, n=10, name="maru", tilt=0):
    return lathe([(r, 0), (r, th)], m, n, (x, -i, z), (90 + tilt, 0, 0), name=name)


def rod(p, q, r, m, n=6, name="bou"): return tube([p, q], r, m, n, name)


def nut(p, d, r, h, m, name="byou"):
    """6角の頭（裏は無い）。p は付く面の点、d は出る向き"""
    d = V(d)
    u = d.orthogonal().normalized()
    w = d.cross(u)
    k = lambda r, h: [V(p) + d * h + (u * math.cos(math.pi * j / 3) + w * math.sin(math.pi * j / 3)) * r for j in range(6)]
    a, b = k(r, -.004), k(r * .8, h)
    return skin([([a[j], a[(j + 1) % 6], b[(j + 1) % 6], b[j]], m) for j in range(6)] + [(b, m)], name, d)


def ngon(r, n=10, rr=None, t=.5):
    return [((rr or r) * math.cos(2 * math.pi * (k + t) / n), r * math.sin(2 * math.pi * (k + t) / n)) for k in range(n)]


def beam(p, q, w, h, m, up=(0, 0, 1), bevel=0, name="beam"):
    """p から q への角棒。h は up がわの太さ"""
    p, q = V(p), V(q)
    d = q - p
    o = box((0, 0, 0), (d.length, w, h), m, bevel, name=name)
    x = d.normalized()
    y = V(up).cross(x).normalized()
    o.data.transform(Matrix.Translation((p + q) / 2) @ Matrix((x, y, x.cross(y))).transposed().to_4x4())
    return o


def skin(quads, name, toward):
    """(点の並び, 色) の面を1つの物に。向きは toward の方"""
    bm, ms = bmesh.new(), []
    for ps, m in quads:
        if m not in ms:
            ms.append(m)
        f = bm.faces.new([bm.verts.new(p) for p in ps])
        f.material_index = ms.index(m)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.0004)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=.0004)
    bm.normal_update()
    for f in bm.faces:
        if f.normal.dot(toward) < 0:
            f.normal_flip()
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in ms:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def decal(x, i, z, poly, m, name="e"):
    """面から浮かせて貼る、厚みの無い絵（On の中で使う）"""
    return skin([([P(x + u, i, z + v) for u, v in poly], m)], name, V((0, -1, 0)))


def ring(x, i, z, r, t, m, n=10, k=4, name="wa", tilt=(90, 0, 0)):
    """太さ t の輪（正面を向く）"""
    bm = bmesh.new()
    rs = [[bm.verts.new(((r + t * math.cos(2 * math.pi * j / k)) * math.cos(2 * math.pi * a / n), (r + t * math.cos(2 * math.pi * j / k)) * math.sin(2 * math.pi * a / n),
                         t * math.sin(2 * math.pi * j / k))) for j in range(k)] for a in range(n)]
    for a in range(n):
        for j in range(k):
            bm.faces.new((rs[a][j], rs[(a + 1) % n][j], rs[(a + 1) % n][(j + 1) % k], rs[a][(j + 1) % k]))
    return obj(bm, m, name, (x, -i, z), tilt)


def profile(a0, a1, pitch, extra=()):
    """波板の折れ目：[(位置, 深さ 0/1)]。extra の位置にも切れ目を足す"""
    pts, k = [], math.floor(a0 / pitch) - 1
    while k * pitch < a1 + pitch:
        pts += [((k + f) * pitch, d) for f, d in ((0, 0), (.38, 0), (.5, 1), (.88, 1))]
        k += 1

    def dep(a):
        for (p, d), (q, e) in zip(pts, pts[1:]):
            if p <= a <= q:
                return d + (e - d) * (a - p) / (q - p)
        return 0
    s = sorted({round(p, 4) for p, _ in pts if a0 < p < a1} | {a0, a1} | {e for e in extra if a0 < e < a1})
    return [(a, dep(a)) for a in s]


# ================================================================ 壁の面
NW = [(-16.2, -14.2, 2), (12.2, 15.6, 3)]
SW = [(-10.6, -6.4, 4), (-4.9, -.75, 4), (.75, 4.9, 4), (6.4, 10.6, 4)]
WW = [(-7.2, -4.8, 2), (3.7, 7.0, 3)]
EW = [(-2.9, 1.0, 3), (3.0, 6.4, 3)]
Z0, Z1 = 4.45, 5.40
WIN = {"N": NW, "S": SW, "W": WW, "E": EW}
BAY = (-8.74, -4.26)                                                     # 搬入口（枠の外まで）
UKE = (-1.98, .58)                                                       # 受付窓
TSU = (3.42, 4.68)                                                       # 通用口
SHED = {"E": (-11.2, 9.4), "S": (-14.6, 14.0), "W": (-10.2, 9.6), "N": ()}      # 光を通す波板


def wave(side, holes):
    L = (X if side in "NS" else Y) + .38
    holes = holes + [(a, b, Z0, Z1) for a, b, _ in WIN[side]]
    pr = profile(-L, L, .90, [e for h in holes for e in h[:2]] + ([0.0] if side in "EW" else []))
    top = (lambda a: rz(a) + .09) if side in "EW" else (lambda a: 6.455)
    frp = {math.floor(a / .9) for a in SHED[side]}
    tone, q, sabi = {}, [], []
    for (a, d), (b, e) in zip(pr, pr[1:]):
        c = (a + b) / 2
        cuts = [(z0, z1) for h0, h1, z0, z1 in holes if h0 - .001 < c < h1 + .001]
        last = None
        for row, (z0, z1) in enumerate(((1.62, 3.70), (3.70, 5.77), (5.77, None))):
            iv = [(z0, z1)]
            for c0, c1 in cuts:
                nv = []
                for u, v in iv:
                    w = 99 if v is None else v
                    if c1 <= u or c0 >= w:
                        nv.append((u, v))
                        continue
                    if c0 > u + .01:
                        nv.append((u, c0))
                    if c1 < w - .01:
                        nv.append((c1, v))
                iv = nv
            t = R.random()
            key = (0 if row == 1 and hid(side, c) and hid(side, c + .9) and hid(side, c - .9) else row, math.floor(c / 1.8))
            m = tone.setdefault(key, (CREAM if t < .76 else BLOCK if t < .92 else SAGE) if row < 2 else (SAGE if t < .8 else CREAM))
            if row == 1 and math.floor(c / .9) in frp:
                m = FRP
            for u, v in iv:
                if u == 3.70 and last and abs(last[0][2].z - 3.70) < .001 and last[1] is m:      # 下の段とひと続きにする
                    q.pop()
                    u = 1.62 if last[0][0].z < 2 else last[0][0].z
                last = ([at(side, a, CF - CD * d, u), at(side, b, CF - CD * e, u), at(side, b, CF - CD * e, top(b) if v is None else v), at(side, a, CF - CD * d, top(a) if v is None else v)], m)
                q.append(last)
                f = lambda a: 1.66 + .20 * max(0, math.sin(a * 1.15 + ord(side)) - .35)
                if row == 0 and u == 1.62 and not hid(side, c) and f(a) + f(b) > 3.40:      # すその、さび（所々に、なだらかな山）
                    h0, h1 = f(a), f(b)
                    sabi.append(([at(side, a, CF - CD * d + .007, 1.66), at(side, b, CF - CD * e + .007, 1.66), at(side, b, CF - CD * e + .007, h1), at(side, a, CF - CD * d + .007, h0)], REDD))
    skin(q, "namiita", IN[side])
    skin(sabi, "sabi", IN[side])


def brick(q, side, pts, face, back, m):
    """ブロック1つ：手前の面を少し小さくした台形"""
    ca, cz = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
    wa, wz = max(p[0] for p in pts) - min(p[0] for p in pts), max(p[1] for p in pts) - min(p[1] for p in pts)
    ka, kz = 1 - .044 / wa, 1 - .044 / wz
    f = [(ca + (a - ca) * ka, cz + (z - cz) * kz) for a, z in pts]
    q.append(([at(side, a, face, z) for a, z in f], m))
    for k in range(len(pts)):
        n = (k + 1) % len(pts)
        q.append(([at(side, *pts[k][:1], back, pts[k][1]), at(side, pts[n][0], back, pts[n][1]), at(side, f[n][0], face, f[n][1]), at(side, f[k][0], face, f[k][1])], m))


def koshi(side, runs, holes=()):
    """腰壁：ブロック4段。runs は (始まり, 終わり, 面の i)、holes は (a0, a1, z0)"""
    q, J = [], .03
    for r0, r1, face in runs:
        for k in range(4):
            z0, z1 = k * .4, (k + 1) * .4
            segs = [(r0, r1)]
            for h0, h1, hz in holes:
                if z1 > hz + .01:
                    segs = [s for a, b in segs for s in ((a, min(b, h0)), (max(a, h1), b)) if s[1] - s[0] > .02]
            for s0, s1 in segs:
                q.append(([at(side, a, face - .022, z) for a, z in ((s0, z0), (s1, z0), (s1, z1), (s0, z1))], MORT))
                a = s0 - R.uniform(.1, .9)
                while a < s1 - .02:
                    w = R.uniform(.92, 1.10)
                    b0, b1 = max(a, s0), min(a + w, s1) - J
                    a += w
                    if b1 - b0 < .09:
                        continue
                    t, near = R.random(), side == "E" and min(abs((b0 + b1) / 2 - e) for e in BAY) < 1.3
                    m = (TEAL if t < .74 else TEALD if t < (.80 if near else .90) else BLOCK if t < .97 else MORT) if k < 3 else (BLOCK if t < .82 else SAGE)
                    e0, e1 = z0 + (0 if k == 0 else J / 2), z1 - J / 2
                    p = [(b0, e0), (b1, e0), (b1, e1), (b0, e1)]
                    if hid(side, (b0 + b1) / 2) or (side == "W" and -4.4 < b0 and b1 < 1.2):
                        q.append(([at(side, u, face, z) for u, z in p], m))
                        continue
                    if R.random() < .07 and b1 - b0 > .5:                  # 角の欠け
                        c, g = R.uniform(.09, .15), R.uniform(.08, .13)
                        p = [(b0, e0), (b1, e0), (b1, e1 - g), (b1 - c, e1), (b0, e1)] if R.random() < .5 else [(b0 + c, e0), (b1, e0), (b1, e1), (b0, e1), (b0, e0 + g)]
                    brick(q, side, p, face + R.uniform(-.008, .008), face - .022, m)
        # 笠木：手前に張り出すふた。物の置ける棚になる
        a = r0
        while a < r1 - .01:
            b = r1 if hid(side, a + .3) and r1 - a < 9 and not any(a < p[0] < r1 for p in HID[side]) else min(a + R.uniform(1.9, 3.0), r1)
            b = r1 if r1 - b < .6 else b
            if not any(h0 - .01 < a + .02 < h1 for h0, h1, hz in holes if hz < 1.5):
                for h0, h1, hz in holes:
                    if a < h0 < b:
                        b = h0
                o = R.uniform(-.008, .008)
                wb(side, a, b - .012, -.29, face + .07 + o if face > .01 else .02, 1.60, 1.68 + o * .5, BLOCK, 0, "kasagi")
            else:
                b = next(h1 for h0, h1, hz in holes if h0 - .01 < a + .02 < h1)
            a = b
        # 床の縁石
        if face > .01:
            a = r0
            while a < r1 - .1:
                b = min(a + R.uniform(1.2, 2.4), r1)
                gap = [h for h in holes if h[2] < .1 and a < h[1] and b > h[0]]
                if gap:
                    if a >= gap[0][0] - .05:
                        a = gap[0][1]
                        continue
                    b = gap[0][0]
                if not hid(side, (a + b) / 2):
                    wb(side, a, b - .05, face - .03, .16, 0, .10 + R.uniform(-.012, .012), BLOCK, 0, "fuchi_ishi")
                a = b
    skin(q, "koshikabe", IN[side])


koshi("N", [(-X, X, .05)], [(-2.86, 2.86, 0)])
koshi("S", [(-X, X, .05)])
koshi("E", [(-Y, Y, .05)], [(*BAY, 0), (*UKE, .8), (*TSU, 0)])
koshi("W", [(-Y, -4.6, .05), (-4.6, 10.6, 0.0), (10.6, Y, .05)])
q = []                                                                 # 東の外がわの腰（荷さばき場から見える所だけ）
R3 = random.Random(7)
for r0, r1, R_ in ((-Y - .38, BAY[0], R), (BAY[1], UKE[0] - .06, R), (UKE[1] + .06, TSU[0], R3), (TSU[1], Y + .38, R3)):
    q.append(([at("E", a, -.352, z) for a, z in ((r0, 0), (r1, 0), (r1, 1.64), (r0, 1.64))], MORT))
    for k in range(4):
        a = r0
        while a < r1 - .1:
            b = min(a + R_.uniform(.9, 1.3), r1)
            q.append(([at("E", u, -.362, z) for u, z in ((a, k * .41), (b - .03, k * .41), (b - .03, k * .41 + .38), (a, k * .41 + .38))], (TEAL if R_.random() < .85 else TEALD) if k < 2 else BLOCK))
            a = b
skin(q, "soto_koshi", V((1, 0, 0)))
wb("E", UKE[0] - .06, UKE[1] + .06, -.362, -.345, 0, .80, TEAL, 0, "soto_koshi")
for y in (-4.6, 10.6):                                                  # 面の段のところの控え
    wb("W", y - .09, y + .09, -.03, .075 if y < 0 else .05, 0, 1.6, BLOCK, .015, "hikae")
wave("N", [(-2.72, 2.72, 0, 4.2)])
wave("S", [])
wave("W", [(-.95, .95, 6.0, 7.9)])
wave("E", [(*BAY, 0, 3.7), (UKE[0], UKE[1], 0, 2.45), (TSU[0], TSU[1], 0, 2.2)])

# 胴縁（波板を留める横の骨。柱より沈んだ色）
for s, L, cut in (("N", X, (-2.86, 2.86)), ("S", X, None), ("W", Y, None), ("E", Y, BAY)):
    for z in (2.75, 3.70, 5.72):
        for a, b in ([(-L, cut[0]), (cut[1], L)] if cut and z < 3.8 else [(-L, L)]):
            wb(s, a, b, -.272, -.19, z - .05, z + .05, REDD, 0, "dobuchi")
for z in (6.65, 7.55):                                                  # 妻の三角の所
    e = (RIDGE - .3 - z) * Y / (RIDGE - EAVE)
    wb("E", -e, e, -.272, -.19, z - .05, z + .05, REDD, 0, "dobuchi")
    wb("W", -e, -1.0, -.29, -.19, z - .05, z + .05, REDD, 0, "dobuchi")
    wb("W", 1.0, e, -.29, -.19, z - .05, z + .05, REDD, 0, "dobuchi")


# ================================================================ 柱
def hcol(side, a, h, front=.36, foot=2):
    """H形の柱（板3枚）。foot 2 = 根巻き・底板・ボルト、1 = 根巻きだけ、0 = なし"""
    z0 = {2: .47, 1: .45, 0: 0}[foot]
    wb(side, a - .16, a + .16, front - .04, front, z0, h, RED, 0, "hashira")
    wb(side, a - .16, a + .16, -.274, -.24, z0, h, RED, 0, "hashira")
    wb(side, a - .02, a + .02, -.25, front - .04, z0, h, REDD, 0, "hashira_web")
    if foot == 2:
        for z in (2.75, 3.70):                                     # 胴縁を受けるひれ
            wb(side, a - .145, a + .145, -.25, front - .04, z - .015, z + .015, RED, 0, "hire")
        wb(side, a - .28, a + .28, -.07, .45, 0, .45, BLOCK, .035, "nemaki")
        wb(side, a - .24, a + .24, -.03, .42, .445, .475, REDD, 0, "soko_ita")
        for u in (-.2, .2):
            nut(at(side, a + u, .30, .475), (0, 0, 1), .04, .05, METAL, "bolt")
    elif foot:
        wb(side, a - .28, a + .28, -.07, front + .06 if front > .1 else 0, 0, .45, BLOCK, 0, "nemaki")


for x in FR:
    hcol("S", x, 6.05, foot=1 if abs(abs(x) - 17 / 3) < .1 else 2)
    if x:
        hcol("N", x, 6.05, foot=0)
for y in (-9.1, -3.9, 2.0, 7.4):
    hcol("E", y, rz(y) - .2)
hcol("W", -8.0, rz(8) - .2)
for y in (-2.7, 2.7, 8.0):
    hcol("W", y, rz(y) - .2, 0.0, 1)
for sx in (-1, 1):                                                     # すみの柱
    for sy in (-1, 1):
        box((sx * 16.93, sy * 11.93, 3.05), (.34, .34, 6.1), RED, 0, name="sumi_bashira")
        if (sx, sy) != (-1, 1):
            box((sx * 16.90, sy * 11.90, .225), (.50, .50, .45), BLOCK, .03, name="nemaki")
for s in "NS":                                                         # 軒の桁（H形）
    wb(s, -X - .3, X + .3, -.28, .10, 6.27, 6.31, RED, 0, "noki_geta")
    wb(s, -X - .3, X + .3, -.28, .10, 6.05, 6.09, RED, 0, "noki_geta")
    wb(s, -X - .3, X + .3, -.11, -.07, 6.09, 6.27, REDD, 0, "noki_geta")


def suji(side, a0, a1, z0=1.72, z1=5.95):
    """X のすじかい：丸棒、まん中のしめ金、端の三角の板"""
    i = -.06
    for k, (p, q) in enumerate((((a0, z0), (a1, z1)), ((a0, z1), (a1, z0)))):
        d = i + .055 * k
        rod(at(side, p[0], d, p[1]), at(side, q[0], d, q[1]), .025, REDD, 6, "sujikai")
        e = [at(side, p[0] + (q[0] - p[0]) * t, d, p[1] + (q[1] - p[1]) * t) for t in (.40, .47)]
        rod(e[0], e[1], .05, NAVY, 6, "shimegane")
    for a, sa in ((a0, 1), (a1, -1)):
        for z, sz in ((z0, 1), (z1, -1)):
            d = i + (.055 if sa != sz else 0)
            pts = [(a - sa * .25, z - sz * .06), (a + sa * .20, z - sz * .06), (a - sa * .25, z + sz * .40)]
            loft([[at(side, u, j, v) for u, v in pts] for j in (d - .05, d - .012)], RED, name="suji_ita")


suji("E", -11.70, -9.36), suji("E", 7.66, 11.70)
suji("S", -16.70, -11.59), suji("S", 11.59, 16.70)
suji("W", 8.26, 11.70, 2.9)


# ================================================================ 窓
def window(side, a0, a1, n, beni=-1, aki=-1, bou=True):
    w = (a1 - a0) / n
    wb(side, a0 - .09, a1 + .09, -.40, .02, Z1, Z1 + .09, TEAL, 0, "mado_waku")
    wb(side, a0 - .13, a1 + .13, -.40, .02 if side == "W" and a0 > 0 else .10, Z0 - .07, Z0, TEAL, 0, "mizukiri")
    for a in (a0, a1):
        wb(side, a - .09 if a == a0 else a, a if a == a0 else a + .09, -.40, .02, Z0, Z1, TEAL, 0, "mado_waku")
    for k in range(1, n):
        wb(side, a0 + w * k - .04, a0 + w * k + .04, -.36, -.24, Z0, Z1, TEALD, 0, "mado_san")
    for k in range(n):
        u0, u1 = a0 + w * k + .02, a0 + w * (k + 1) - .02
        if k == beni:
            wb(side, u0, u1, -.27, -.235, Z0, Z1 - .02, WOOD, 0, "mado_beniya")
            beam(at(side, u0 + .1, -.225, Z0 + .15), at(side, u1 - .1, -.225, Z1 - .2), .05 if side in "NS" else .10, .10 if side in "NS" else .05, WOOD, name="mado_beniya")
        elif k == aki:                                                  # 1枚だけ、外へ開いている
            M = Matrix.Rotation(math.radians(-25), 4, "X")
            f = lambda u, z: at(side, (u0 + u1) / 2, 0, Z1 - .03) + Matrix.Rotation(math.radians(YAW[side]), 4, "Z") @ (Matrix.Translation((0, .33, 0)) @ M @ V((u, 0, z)))
            h, g = Z1 - Z0 - .08, (u1 - u0) / 2 - .02
            skin([([f(-g, 0), f(g, 0), f(g, -h), f(-g, -h)], GLASS)], "mado_glass", IN[side])
            for p, r in (((-g, 0), (-g, -h)), ((g, 0), (g, -h)), ((-g, -h), (g, -h))):
                beam(f(*p), f(*r), .05, .05, TEALD, name="mado_aki")
            rod(f(0, -h), at(side, (u0 + u1) / 2, -.2, Z0 + .01), .014, METAL, 4, "tsukkae")
        else:
            skin([([at(side, u, -.35, z) for u, z in ((u0 - .02, Z0), (u1 + .02, Z0), (u1 + .02, Z1), (u0 - .02, Z1))], GLASS)], "mado_glass", IN[side])
    if bou:
        for z in (Z0 + .32, Z0 + .64):
            rod(at(side, a0 - .02, -.06, z), at(side, a1 + .02, -.06, z), .016, METAL, 4, "koshi_bou")
    # 雨水のたれた跡
    q = []
    for a, sa in ((a0 - .05, -1), (a1 + .05, 1)):
        h = R.uniform(.25, .72)
        q.append(([at(side, a - .05, CF + .008, Z0 - .06), at(side, a + .05, CF + .008, Z0 - .06), at(side, a + .02 * sa, CF + .008, Z0 - .06 - h)], REDD))
    if not (side == "W" and a0 > 0):
        skin(q, "tare", IN[side])


for s, k, kw in (("N", 0, {"bou": 0}), ("N", 1, {"bou": 0}), ("S", 0, {"beni": 2}), ("S", 1, {}), ("S", 2, {"aki": 1}), ("S", 3, {}), ("W", 0, {}), ("W", 1, {}), ("E", 0, {}), ("E", 1, {"beni": 0})):
    window(s, *WIN[s][k], **kw)


# ================================================================ トラス（柱に載り、母屋を受ける）
def rf(y): return rz(y) - .26                                            # 上の弦の真ん中（母屋の下）


for x in FR:
    zb = 6.11
    beam((x, -11.8, zb), (x, 11.8, zb), .16, .13, RED, name="gen_shita")
    for s in (-1, 1):
        beam((x, s * 11.8, rf(11.8)), (x, 0, rf(0)), .16, .13, RED, name="gen_ue")
        box((x, s * 11.62, 6.13), (.05, .7, .26), RED, 0, name="gusset")
        lo, up = [8.55, 5.45, 2.35], [10.1, 7.0, 3.9, .0]
        for k, y in enumerate(lo):                                      # ななめ材
            for u in up[k:k + 2]:
                beam((x, s * y, zb), (x, s * u, rf(u)), .06, .08, RED, name="naname")
    box((x, 0, rf(0) - .06), (.03, .6, .34), RED, 0, name="gusset")
for s, sx in (("W", -1), ("E", 1)):                                    # 妻の壁の登り梁と、波板との間のふさぎ板
    for t in (-1, 1):
        beam((sx * (X + .08), t * 12.2, rf(12.2)), (sx * (X + .08), 0, rf(0)), .32, .13, RED, name="nobori")
        skin([([at(s, t * a, -.262, rz(a) + dz) for a, dz in ((12.2, -.22), (0, -.22), (0, .05), (12.2, .05))], METAL)], "mendo", IN[s])
for s in "NS":
    skin([([at(s, a, -.262, z) for a, z in ((-17.3, 6.30), (17.3, 6.30), (17.3, 6.42), (-17.3, 6.42))], METAL)], "mendo", IN[s])

# 北の戸の上：まん中の柱を抜いたかわりの、太い梁
for z, d, h, m in ((5.36, .30, .05, RED), (5.68, .05, .6, REDD), (6.00, .30, .05, RED)):
    wb("N", -5.6, 5.6, .19 - d / 2, .19 + d / 2, z - h / 2, z + h / 2, m, 0, "magusa")
for a in (-4.6, -3.45, -2.3, -1.15, 0, 1.15, 2.3, 3.45, 4.6):
    wb("N", a - .02, a + .02, .07, .32, 5.38, 5.98, RED, 0, "magusa_rib")

# ================================================================ 屋根
HX, HY, HRX, HRY = -8.55, 5.45, 1.75, 1.36                                # 爆発の穴
SKY = [(-1, .80, 7.00), (1, .80, 3.90)]                                  # 明かり取り（南・北）
SX0, SX1 = -4.0, 9.0


def rw(x, k):
    t = (x - HX) / (HRX * k)
    return HRY * k * math.sqrt(max(0, 1 - t * t))


jit = {}
def J2(x, k):
    return jit.setdefault((round(x, 3), k), R.uniform(.72, 1.15))


for sy in (-1, 1):
    ex = [SX0, SX1] + ([HX - HRX, HX + HRX, HX - HRX * 1.3, HX + HRX * 1.3] if sy > 0 else [])
    pr, q, tone = profile(-X - .4, X + .4, .93, ex), [], {}
    sk = [h for h in SKY if h[0] == sy][0]
    for (a, d), (b, e) in zip(pr, pr[1:]):
        c = (a + b) / 2
        col = lambda r: tone.setdefault((r, math.floor(c / 1.86)), R.choice([METAL] * 11 + [CREAM, SAGE, SAGE]))
        full = [((0, 0), (6.2, 6.2), col(0)), ((6.2, 6.2), (12.4, 12.4), col(1))]
        if SX0 - .001 < c < SX1 + .001:
            full = [((0, 0), (sk[1],) * 2, col(0)), ((sk[2],) * 2, (12.4, 12.4), col(1))]
        if sy > 0 and abs(c - HX) < HRX * 1.3:
            o0, o1 = [HY - rw(x, 1.3) * J2(x, 0) for x in (a, b)], [HY + rw(x, 1.3) * J2(x, 1) for x in (a, b)]
            full = [((0, 0), o0, METAL), (o1, (12.4, 12.4), METAL)]
            if abs(c - HX) < HRX:
                i0, i1 = [HY - rw(x, 1) * J2(x, 2) for x in (a, b)], [HY + rw(x, 1) * J2(x, 3) for x in (a, b)]
                full += [(o0, i0, NAVY), (i1, o1, NAVY)]
            else:
                full.append((o0, o1, NAVY))
        for (u0, u1), (v0, v1), m in full:
            q.append(([V((x, sy * y, rz(y) + .07 * k)) for x, y, k in ((a, u0, d), (b, u1, e), (b, v1, e), (a, v0, d))], m))
    skin(q, "yaneita", V((0, 0, -1)))
    for y in PUR:                                                       # 母屋
        z, XX = rz(y) - .085, X + .27
        if sy > 0 and y == HY:                                          # 爆発で切れて、上へめくれた1本
            box(((-XX + HX - 1.75) / 2, y, z), (XX + HX - 1.75, .10, .17), RED, 0, name="moya")
            box(((XX + HX + 1.6) / 2, y, z), (XX - HX - 1.6, .10, .17), RED, 0, name="moya")
            tube([(HX - 1.8, y, z), (HX - 1.35, y, z + .1), (HX - 1.05, y - .1, z + .42), (HX - 1.0, y - .2, z + .8)], [.085, .08, .07, .03], RED, 5, "moya_magari")
            tube([(HX + 1.65, y, z), (HX + 1.2, y, z - .06), (HX + .85, y + .06, z - .3)], [.085, .08, .05], RED, 5, "moya_magari")
        else:
            box((0, sy * y, z), (2 * XX, .10, .17), RED, 0, name="moya")
    # 明かり取りの桟とふち
    _, y0, y1 = sk
    for y in (y0, y1):
        beam((SX0 - .08, sy * y, rz(y) + .02), (SX1 + .08, sy * y, rz(y) + .02), .18, .32, TEAL, name="ten_fuchi")
    n = 9
    for k in range(n + 1):
        x = SX0 + (SX1 - SX0) * k / n
        w = .14 if k in (0, n) else .07
        beam((x, sy * y0, rz(y0) + .01), (x, sy * y1, rz(y1) + .01), w, .14 if k in (0, n) else .09, TEAL, name="ten_san")
        if k < n:
            x1 = SX0 + (SX1 - SX0) * (k + 1) / n
            skin([([V((u, sy * v, rz(v) + .03)) for u, v in ((x, y0), (x1, y0), (x1, y1), (x, y1))], GLASS)], "akari", V((0, 0, -1)))
beam((-X - .27, 0, RIDGE - .035), (X + .27, 0, RIDGE - .035), .34, .07, METAL, name="mune_ita")

# 穴のふち：外へめくれた波板
N = 15
for k in range(N):
    t0, t1 = 2 * math.pi * (k + R.uniform(-.1, .1)) / N, 2 * math.pi * (k + R.uniform(.8, 1.15)) / N
    tm, h, o = (t0 + t1) / 2, R.uniform(.5, 1.0), R.uniform(.05, .30)
    f = lambda t, k, up: V((HX + HRX * k * math.cos(t), HY + HRY * k * math.sin(t), rz(HY + HRY * k * math.sin(t)) + up))
    a, b = f(t0, 1.26, -.012), f(t1, 1.26, -.012)
    c, d = f(t0 + .06, 1.02, h * .5), f(t1 - .06, 1.02, h * .5)
    tip = f(tm + R.uniform(-.1, .1), 1.02 + o, h)
    skin([([a, b, d, c], NAVY if k % 4 == 0 else METAL), ([c, d, tip], REDD if k % 4 == 1 else CREAM)], "mekure", V((0, 0, -1)))
q = []                                                                 # 爆発のすす：穴から四方へ、先の丸い筋
for k in range(9):
    t, l = math.radians(40 * k + R.uniform(-12, 12)), .30 + .55 * R.random()
    e, u = V((math.cos(t), math.sin(t), 0)), V((-math.sin(t), math.cos(t), 0))
    p0 = V((HX + HRX * 1.18 * e.x, HY + HRY * 1.18 * e.y, 0))
    ps = [p0 + u * .34, p0 - u * .34, p0 + e * l * .6 - u * .17, p0 + e * l - u * .05, p0 + e * l * .92 + u * .07, p0 + e * l * .5 + u * .20]
    q.append(([V((p.x, p.y, rz(p.y) - .013)) for p in ps], NAVY))
skin(q, "susu", V((0, 0, -1)))


# ブルーシート：母屋に縄でしばっただけ。雨水がたまってふくらみ、1つの角は外れて垂れている
def tarp(u, v):
    x, y = HX - 2.15 + 4.4 * u, HY + .15 + 2.5 * v
    z = rz(y) - .24 - .72 * (math.sin(math.pi * u) * math.sin(math.pi * v)) ** .8 - .10 * math.sin(math.pi * u) * (1 - v)
    z += .05 * math.sin(9.5 * (u + .6 * v)) * math.sin(math.pi * v) * (1 - math.sin(math.pi * u) * .6)       # しわ
    k = max(0, 1 - math.hypot(u, v) / .55)                              # 外れた角
    return V((x + .55 * k, y + .15 * k, z - .55 * k + .07 * math.sin(15 * u + 4 * v) * (1 - .5 * v)))


G = 9
def tarp2(u, v):
    """シートの、面を割ったあとの本当の表面"""
    u, v = min(max(u, 0), .9999) * G, min(max(v, 0), .9999) * G
    i, j = int(u), int(v)
    s, t, f = u - i, v - j, lambda a, b: tarp((i + a) / G, (j + b) / G)
    return f(0, 0) * (1 - s) + f(1, 0) * (s - t) + f(1, 1) * t if s >= t else f(0, 0) * (1 - t) + f(0, 1) * (t - s) + f(1, 1) * s


skin([([tarp((i + a) / G, (j + b) / G) for a, b in t], BLUE) for i in range(G) for j in range(G)
      for t in (((0, 0), (1, 0), (1, 1)), ((0, 0), (1, 1), (0, 1)))], "bluesheet", V((0, 0, -1)))
for u, v, p in ((1, 0, (HX + 2.5, 5.45, rz(5.45) - .16)), (1, 1, (HX + 2.6, 8.55, rz(8.55) - .16)), (0, 1, (HX - 2.3, 8.55, rz(8.55) - .16)),
                (.5, 1, (HX + .1, 8.55, rz(8.55) - .16)), (1, .5, (HX + 2.88, 7.0, rz(7) - .16)), (0, .6, (HX - 2.72, 7.0, rf(7.0) - .02))):
    q, p = tarp(u, v), V(p)
    tube([q + (q - p).normalized() * .06, q + (p - q) * .5 - V((0, 0, .03)), p], .022, YEL, 5, "nawa")
    ball(p, .055, YEL, 1, name="musubi")
q = tarp(0, 0)                                                          # 外れた角の縄は、ぶら下がる
tube([q + V((0, 0, .05)), q + V((.02, -.03, -.1)), q + V((-.03, -.02, -.24))], .022, YEL, 5, "nawa")
ball(q + V((-.03, -.02, -.25)), .05, YEL, 1, name="musubi")
for u, v in ((.5, .97), (.97, .5), (.97, .97), (.03, .97), (.97, .03), (.25, .97), (.75, .97), (.03, .6)):        # はと目
    c = tarp2(u, v) - V((0, 0, .014))
    e, f = (tarp(min(1, u + .02), v) - tarp(u - .02, v)).normalized(), (tarp(u, min(1, v + .02)) - tarp(u, v - .02)).normalized()
    skin([([c + (e * math.cos(t) + f * math.sin(t)) * .055 for t in [math.pi * k / 3 for k in range(6)]], WHITE)], "hatome", V((0, 0, -1)))
for u, v, du, dv, a, m in ((.36, .42, .066, .085, .22, METAL), (.70, .62, .045, .062, -.3, WOOD)):                # 四角い当て布
    n = 4
    f = lambda s, t: tarp2(u + du * (s * math.cos(a) - t * math.sin(a)), v + dv * (s * math.sin(a) + t * math.cos(a)) * 1.5) - V((0, 0, .018))
    skin([([f(-1 + 2 * (i + s) / n, -1 + 2 * (j + t) / n) for s, t in tri], m) for i in range(n) for j in range(n) for tri in (((0, 0), (1, 0), (1, 1)), ((0, 0), (1, 1), (0, 1)))], "atenuno", V((0, 0, -1)))

# 天井のあかり：母屋から鎖で下げる（6 m より上。位置はゲームの光と同じ）
for k, (x, y) in enumerate(((-14.2, 3.9), (-14.2, -3.9), (-8.5, -3.9), (-2.8, 8.55), (2.8, 8.55), (2.8, -8.55), (14.2, 3.9), (14.2, -3.9))):
    zl = 6.12
    tube([(x, y, rz(y) - .13), (x, y, zl + .4)], .025, NAVY, 4, "lamp_kusari")
    lathe([(.34, 0), (.30, .05), (.12, .28), (.09, .42)], TEAL, 8, (x, y, zl), name="lamp_kasa")
    lathe([(.25, -.04), (.27, .02)], GLASS if k != 6 else NAVY, 8, (x, y, zl), name="lamp_tama")

# ================================================================ くり返し使う道具
def tiger(x0, x1, z1, i0, i1, n, slope, name="kado_hogo"):
    """黄と黒の、ななめの帯の板"""
    h = z1 / n
    e = lambda k, s: 0 if k == 0 else z1 if k == n else max(0, min(z1, k * h + s * slope / 2))
    for k in range(n):
        plate([(x0, e(k, 1)), (x1, e(k, -1)), (x1, e(k + 1, -1)), (x0, e(k + 1, 1))], 0, i0, i1, 0, YEL if k % 2 == 0 else NAVY, name)


def saku(w, bend=-1, h=.72, i=.38):
    """腰の高さの柵"""
    n = max(1, round(w / 1.1))
    xs = [-w / 2 + w * k / n for k in range(n + 1)]
    for k, x in enumerate(xs):
        dx = .12 if k == bend else 0                                    # フォークに当てられて曲がった1本
        tube([P(x, i, .02), P(x, i, .30), P(x + dx, i + .02 * (dx > 0), h + .05)], .045, YEL, 6, "saku")
        B(x - .10, x + .10, i - .08, i + .08, 0, .025, NAVY, 0, "saku_ashi")
    for z in (.40, h):
        tube([P(xs[0] - .08, i, z), P(0, i + .01, z - (.015 if bend >= 0 else 0)), P(xs[-1] + .08, i, z)], .04, YEL, 6, "saku")


def pallet(x, i, lean, turn=0, m2=None):
    """立てたパレット（手前が荷を載せる面）。i は足もとの奥の面"""
    with Stand(P(x, i, 0), (-lean, turn, 0)):
        for u in (-.50, 0, .50):
            B(u - .045, u + .045, .022, .10, 0, 1.1, WOOD, 0, "pallet")
        for k in range(5):
            z = .075 + k * .2375
            if k == 3 and m2:                                           # 1枚だけ割れて短い
                B(-.55, .10, .10, .125, z - .07, z + .07, WOOD, 0, "pallet", (0, 3, 0))
            else:
                B(-.55, .55, .10, .125, z - .07, z + .07, WOOD, 0, "pallet")
        for z in (.075, 1.025):
            B(-.55, .55, 0, .022, z - .07, z + .07, WOOD, 0, "pallet")


def can(x, i, z, m, turn=0, fine=True):
    """一斗缶"""
    with Turn(P(x, i, z), (0, 0, turn)):
        B(-.12, .12, -.12, .12, 0, .35, METAL, 0, "kan")
        B(-.124, .124, -.124, .124, .09, .25, m, 0, "kan_obi")
        if fine:
            tube([P(-.06, 0, .345), P(-.05, 0, .385), P(.05, 0, .385), P(.06, 0, .345)], .011, NAVY, 3, "kan_te")


def fire(side, a, sign=1):
    """消火器：台に立ち、上の波板に炎の絵の札"""
    with On(side, a):
        B(-.20, .20, .05, .43, 0, .09, NAVY, 0, "shoka_dai")
        p = P(0, .23, .09)
        lathe([(.12, 0), (.14, .04), (.14, .46), (.05, .56), (.05, .62)], RED, 9, p, name="shoka")
        lathe([(.146, .2), (.146, .34)], CREAM, 9, p, name="shoka_obi")
        beam(p + V((0, .06, .60)), p + V((0, -.12, .70)), .05, .04, NAVY, name="shoka_te")
        tube([p + V((0, 0, .6)), p + V((.15, 0, .56)), p + V((.19, 0, .3)), p + V((.13, 0, .10))], .022, NAVY, 5, "shoka_hose")
        if sign:
            B(-.24, .24, -.285, -.17, 1.84, 2.42, RED, 0, "shoka_fuda")
            plate([(-.13, -.2), (.13, -.2), (.17, -.02), (.09, .06), (.06, .22), (-.05, .08), (-.09, .1), (-.17, -.04)], 0, -.172, -.155, 2.13, YEL, "e_honoo")


def kami(x, i, z, w, h, turn, m, pin=RED):
    """掲示の紙：1枚の面と、びょう"""
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    r = lambda u, v: (u * c - v * s, u * s + v * c)
    decal(x, i, z, [r(-w / 2, -h / 2), r(w / 2, -h / 2), r(w / 2, h / 2), r(-w / 2, h / 2)], m, "kami")
    u, v = r(0, h / 2 - .035)
    nut(P(x + u, i, z + v), (0, -1, 0), .02, .014, pin)


# ================================================================ 東の壁：この建物の顔
# ---- 搬入口（門の柱 → まぐさ → 巻き上げたシャッターの箱）
for a0, a1, k in ((-4.60, -4.26, 1), (-8.74, -8.40, -1)):
    with On("E", (a0 + a1) / 2):                                        # H形の柱。開口に向いた側はくぼんで、保護の板がはまる
        B(-.17, .17, .26, .30, 0, 3.5, TEALD, 0, "mon_hashira")
        B(-.17, .17, -.38, -.34, 0, 3.5, TEALD, 0, "mon_hashira")
        B(-.03 - .06 * k, .03 - .06 * k, -.34, .26, 0, 3.5, TEALD, 0, "mon_hashira")
        for z in (1.78, 2.65):
            B(-.165, .165, -.34, .26, z, z + .04, TEAL, 0, "mon_hire")
        tiger(*((-.20, .17) if k > 0 else (-.17, .20)), 1.72, .30, .335, 7, .30 * k)
        x = .14 * k                                                     # 開口に向いた側面の帯
        n, h = 7, 1.72 / 7
        for j in range(n):
            e = lambda q, s: 0 if q == 0 else 1.72 if q == n else q * h + s * .13
            loft([[(x + d, -i, z) for i, z in ((-.345, e(j, 1)), (.264, e(j, -1)), (.264, e(j + 1, -1)), (-.345, e(j + 1, 1)))] for d in (-.012, .012)], NAVY if j % 2 else YEL, name="kado_hogo")
        c = -.075 * k                                                   # 開口の中へは出さない
        tube([P(c - .18, .42, 0), P(c - .18, .42, 1.02), P(c - .10, .42, 1.14), P(c + .10, .42, 1.14), P(c + .18, .42, 1.02), P(c + .18, .42, 0)], .055, YEL, 7, "mamori_saku")
        for x in (c - .18, c + .18):
            B(x - .062, x + .062, .35, .495, 0, .03, NAVY, 0, "saku_ashi")
            for z in (.34, .74):
                rod(P(x, .42, z), P(x, .42, z + .13), .061, NAVY, 7, "saku_obi")
wb("E", *BAY, -.38, .34, 3.50, 3.54, TEALD, 0, "magusa_e")
wb("E", *BAY, -.38, .34, 3.74, 3.78, TEALD, 0, "magusa_e")
wb("E", *BAY, -.02, .04, 3.54, 3.74, TEAL, 0, "magusa_e")
for a in (-8.62, -7.93, -7.22, -6.5, -5.78, -5.07, -4.38):
    wb("E", a - .02, a + .02, .04, .32, 3.54, 3.74, TEALD, 0, "magusa_e")
wb("E", -8.42, -4.58, -.16, -.08, 3.44, 3.52, METAL, 0, "shutter_suso")
wb("E", -8.42, -4.58, -.20, -.04, 3.40, 3.445, NAVY, 0, "shutter_suso")
box_p = [(0, 3.80), (.40, 3.80), (.475, 3.90), (.475, 4.24), (.35, 4.42), (0, 4.42)]
loft([[at("E", a, i, z) for i, z in box_p] for a in (-8.70, -6.95, -5.6, -4.32)], METAL, name="shutter_bako")
for a in (-7.7, -6.5, -5.3):
    loft([[at("E", a + e, .01 + i * 1.03, 4.11 + (z - 4.11) * 1.06) for i, z in box_p] for e in (-.045, .045)], NAVY, name="shutter_obi")
for a in (-8.74, -4.29):
    wb("E", a - .03, a + .03, -.38, .49, 3.76, 4.46, TEALD, .012, "shutter_mimi")
rod(at("E", -4.26, .32, 4.10), at("E", -4.08, .32, 4.10), .13, NAVY, 10, "kusari_kuruma")
for d in (0, .10):                                                     # シャッターを上げるくさり
    rod(at("E", -4.14, .27 + d, 4.10), at("E", -4.14, .27 + d, 1.45), .013, NAVY, 4, "kusari")
rod(at("E", -4.14, .262, 1.45), at("E", -4.14, .378, 1.45), .015, NAVY, 4, "kusari")

# 束ねたビニールののれん（北の門柱の前。開口の外）
with On("E", -4.43):
    B(-.26, .16, .30, .36, 3.34, 3.42, METAL, 0, "noren_rail")
    for j, (x, i) in enumerate(((-.21, .372), (-.145, .40), (-.08, .372), (-.015, .405), (.05, .38), (.115, .40))):
        n = lambda z: .30 if z == 2.42 else 1.0 if z > 2.42 else .30 + .62 * (2.42 - z) / .5
        ps = [(z, -.05 + (x + .05) * n(z), .045 if z != 2.42 else .02) for z in (3.40, 2.75, 2.42, 1.92 + .05 * (j % 3))]
        skin([([P(ps[k][1] - ps[k][2], i, ps[k][0]), P(ps[k][1] + ps[k][2], i, ps[k][0]), P(ps[k + 1][1] + ps[k + 1][2], i, ps[k + 1][0]), P(ps[k + 1][1] - ps[k + 1][2], i, ps[k + 1][0])], FRP) for k in range(3)], "noren", V((0, -1, 0)))
    lathe([(.085, 0), (.095, .04), (.085, .08)], WOOD, 7, P(-.05, .385, 2.38), name="noren_nawa")

with On("E", -3.9):                                                    # 合図の灯（柱の前）
    B(-.10, .10, .36, .47, 2.30, 2.92, NAVY, .015, "shingo")
    for z, m in ((2.77, RED), (2.61, MORT), (2.45, GREEN)):
        disk(0, .465, z, .06, .018, m, 8, "shingo_tama")
        arc = [math.pi * k / 4 for k in range(5)]
        loft([[P(.085 * math.cos(t), i, z + .08 * math.sin(t)) for t in arc] + [P(.07 * math.cos(t), i, z + .065 * math.sin(t)) for t in arc[::-1]] for i in (.465, .497)], NAVY, name="shingo_hisashi")
    tube([P(.04, .40, 2.90), P(.04, .40, 3.55), P(.19, .34, 3.66), P(.19, -.26, 3.72)], .016, NAVY, 5, "densen")

with On("E", -9.10):                                                   # 角の丸い鏡（柱から腕）
    tube([P(0, .34, 2.95), P(.10, .42, 2.95), P(.42, .33, 2.90)], .025, NAVY, 5, "kagami_ude")
    disk(.42, .28, 2.87, .37, .07, YEL, 12, "kagami_fuchi", 8)
    lathe([(.335, 0), (.24, .05), (.02, .085)], METAL, 12, P(.42, .345, 2.86), (98, 0, 0), name="kagami")

with On("E", -3.02):                                                   # つり下げた、トラックの絵の印
    B(-.52, .52, -.19, -.13, 2.52, 3.22, YEL, .015, "e_kanban")
    T = [(-.42, -.2), (.42, -.2), (.42, .02), (.26, .2), (.1, .2), (.1, -.08), (.04, -.08), (.04, .26), (-.42, .26)]
    plate(T, 0, -.132, -.112, 2.86, NAVY, "e_kuruma")
    for x in (-.25, .27):
        disk(x, -.115, 2.65, .1, .016, CREAM, 8, "e_sharin")
    for x in (-.40, .40):
        rod(P(x, -.16, 3.20), P(x, -.16, 3.72), .012, NAVY, 4, "kusari")
        B(x - .02, x + .02, -.20, -.14, 3.68, 3.76, NAVY, 0, "kagi")

# ---- 受付窓：壁をくりぬいた小部屋。受付にすわっているのは、売れ残りの招き猫
with On("E", (UKE[0] + UKE[1]) / 2):
    skin([([P(x, -.55, z) for x, z in ((-1.2, .82), (1.2, .82), (1.2, 2.42), (-1.2, 2.42))], CREAM)], "uke_oku", V((0, -1, 0)))
    for x0, x1 in ((-1.28, -1.2), (1.2, 1.28)):
        B(x0, x1, -.55, .09, .80, 2.40, TEALD, 0, "uke_waku")
    B(-1.28, 1.28, -.55, .09, 2.40, 2.48, TEALD, 0, "uke_waku")
    B(-1.34, 1.34, -.548, .24, .80, .88, WOOD, .018, "uke_dai")
    for x in (-.95, .95):                                               # 台の腕木
        loft([[P(x + e, i, z) for i, z in ((.03, .80), (.21, .80), (.03, .52))] for e in (-.025, .025)], TEALD, name="uke_ude")
    # 引き違いの窓：2枚とも左へ寄せてある
    for x0, i in ((-1.18, -.10), (-1.02, -.03)):
        for u0, u1, w0, w1 in ((0, .055, 0, 1), (1.045, 1.10, 0, 1), (.055, 1.045, 0, .04), (.055, 1.045, .96, 1), (.055, 1.045, .44, .475)):
            B(x0 + u0, x0 + u1, i - .02, i + .02, .885 + 1.505 * w0, .885 + 1.505 * w1, TEAL, 0, "uke_mado")
    for k, (h, m, t) in enumerate(((.31, RED, 0), (.26, DOOR, 0), (.31, YEL, 0), (.24, TEAL, -13))):      # 綴じ込み
        B(-1.10 + .10 * k, -1.012 + .10 * k, -.50, -.28, .88, .88 + h, m, 0, "tojikomi", (0, t, 0))
        B(-1.085 + .10 * k, -1.027 + .10 * k, -.285, -.274, .98, 1.06, WHITE, 0, "tojikomi_fuda", (0, t, 0))
    disk(.27, -.544, 2.08, .19, .029, NAVY, 12, "tokei")
    disk(.27, -.52, 2.08, .165, .012, WHITE, 12, "tokei")
    for p in ([(-.012, -.02), (.012, -.02), (.075, .085), (.055, .10)], [(-.01, -.03), (.0, -.03), (-.10, .10), (-.12, .085)]):
        decal(.27, -.498, 2.08, p, NAVY, "hari")
    tube([P(1.02, -.38, .88), P(1.06, -.40, 1.18), P(.92, -.30, 1.40)], .016, NAVY, 5, "takujou")      # 卓の灯
    lathe([(.09, 0), (.10, .03)], NAVY, 8, P(1.02, -.38, .88), name="takujou")
    with Turn(P(.86, -.26, 1.30), (0, 22, 0)):
        lathe([(.15, 0), (.11, .09), (.04, .14)], YEL, 8, name="takujou_kasa")
        lathe([(.10, -.025), (.115, .01)], GLASS, 8, name="takujou_tama")
    lathe([(.065, 0), (.07, .03), (.07, .20), (.045, .24), (.045, .30), (.02, .31)], RED, 8, P(.28, -.42, .88), name="mahoubin")
    lathe([(.052, 0), (.055, .06), (.03, .065)], WHITE, 7, P(.14, .06, .88), name="yunomi")
    lathe([(.075, 0), (.07, .02)], NAVY, 8, P(-.30, .12, .88), name="yobirin")                          # 呼び鈴
    lathe([(.065, .02), (.05, .06), (.015, .075), (.012, .10)], YEL, 8, P(-.30, .12, .88), name="yobirin")
    # 受付の招き猫
    with Turn(P(.55, -.22, .88), (0, 0, -8)):
        lathe([(.14, 0), (.185, .07), (.175, .17), (.12, .30)], WHITE, 9, name="neko")
        ball((0, 0, .42), .185, WHITE, 1, (1.08, .92, .86), name="neko")
        for s in (-1, 1):
            prism([(-.055, 0), (.055, 0), (.015 * s, .12)], .05, WHITE, (s * .125, 0, .515), (0, s * 14, 0), name="neko_mimi")
            plate([(-.030, -.008), (-.014, .028), (.014, .028), (.030, -.008)], s * .072, .10, .172, .435, NAVY, "neko_me")
        plate([(-.020, .014), (.020, .014), (0, -.014)], 0, .12, .182, .388, RED, "neko_hana")
        lathe([(.145, .275), (.15, .315)], RED, 9, name="neko_kubiwa")
        ball((0, -.155, .27), .04, YEL, 1, name="neko_suzu")
        tube([(-.13, -.04, .20), (-.24, -.10, .32), (-.23, -.12, .52)], [.05, .05, .058], WHITE, 6, "neko_te")
        lathe([(.205, .515), (.20, .53), (.165, .60), (.08, .655), (.01, .665)], YEL, 10, name="anzenbo")
        B(-.10, .10, .13, .25, .512, .528, YEL, 0, "anzenbo_tsuba")
    # 波板のひさし
    pr = profile(-1.42, 1.42, .355)
    zh = lambda i: 2.82 - (i + .28) * .30
    skin([([P(a, -.28, zh(-.28) + .035 * d), P(b, -.28, zh(-.28) + .035 * e), P(b, .45, zh(.45) + .035 * e), P(a, .45, zh(.45) + .035 * d)], SAGE) for (a, d), (b, e) in zip(pr, pr[1:])], "hisashi", V((0, 0, 1)))
    B(-1.42, 1.42, .33, .38, zh(.36) - .06, zh(.36), TEALD, 0, "hisashi_keta")
    for x in (-1.25, 0, 1.25):
        beam(P(x, -.285, zh(-.28) - .035), P(x, .44, zh(.44) - .035), .05, .06, TEALD, name="hisashi_ude")
    for x in (-1.25, 1.25):
        beam(P(x, -.02, 2.46), P(x, .34, zh(.34) - .06), .04, .04, TEALD, name="hisashi_tsuppa")

# ---- 通用口
with On("E", (TSU[0] + TSU[1]) / 2):
    B(-.56, .56, -.42, -.36, .04, 2.14, TEAL, 0, "tobira")
    for z0, z1 in ((.55, .60), (1.98, 2.03)):
        B(-.50, .50, -.36, -.345, z0, z1, TEALD, 0, "tobira_san")
    B(-.52, .52, -.36, -.342, .08, .42, METAL, 0, "keri_ita")
    B(.12, .40, -.36, -.335, 1.28, 1.82, TEALD, 0, "tobira_mado")
    decal(.26, -.328, 1.55, [(-.10, -.23), (.10, -.23), (.10, .23), (-.10, .23)], GLASS, "tobira_mado")
    B(-.50, -.38, -.36, -.345, .90, 1.16, METAL, 0, "oshi_ita")
    lathe([(.022, 0), (.022, .05), (.05, .06), (.055, .09), (.03, .115)], YEL, 8, P(-.44, -.345, 1.02), (90, 0, 0), name="totte")
    for x0, x1 in ((-.64, -.56), (.56, .64)):
        B(x0, x1, -.42, .09, 0, 2.14, TEALD, 0, "tobira_waku")
    B(-.64, .64, -.42, .09, 2.14, 2.24, TEALD, 0, "tobira_waku")
    B(-.56, .56, -.42, .06, 0, .045, BLOCK, 0, "shikii")
    B(-.72, .72, .03, .36, 0, .08, BLOCK, .02, "fumi_ishi")
    # 非常口の印：走る人
    B(-.31, .31, -.12, -.01, 2.34, 2.66, GREEN, .012, "hijou")
    B(-.27, .27, -.012, .0, 2.37, 2.63, WHITE, 0, "hijou")
    for q in ([(-.02, .02), (.045, .04), (.02, -.035), (-.04, -.03)], [(-.04, -.02), (.0, -.03), (-.045, -.075), (-.12, -.075), (-.12, -.05), (-.06, -.045)],
              [(-.01, -.035), (.02, -.03), (.07, -.055), (.06, -.10), (.035, -.10), (.04, -.07)], [(.03, .035), (.045, .02), (.09, .0), (.12, .02), (.105, .035), (.085, .022)],
              [(-.02, .02), (.0, .035), (-.05, .045), (-.085, .01), (-.07, .0), (-.045, .022)]):
        decal(0, .006, 2.505, q, GREEN, "e_hito")
    decal(.045, .006, 2.575, ngon(.026, 8), GREEN, "e_hito")
    for x in (-.2, .2):
        B(x - .02, x + .02, -.29, -.10, 2.60, 2.72, NAVY, 0, "hijou_ude")

with On("E", 6.05):
    saku(1.9, 1)
with On("E", -10.62):
    saku(1.8)
with On("E", 10.35):
    pallet(-.02, .19, 7, 0, REDD)
    pallet(.10, .335, 7, -3)
with On("E", 11.35):
    can(-.13, .22, 0, TEAL, 4), can(.14, .24, 0, RED, -6), can(-.01, .22, .35, DOOR, 12)

# ---- 出入りの角：時計つきの打刻機と札差し、作業着
with On("E", -11.25):
    B(-.18, .18, .03, .21, 1.16, 1.56, METAL, .02, "dakoku")
    disk(0, .205, 1.43, .085, .017, WHITE, 10, "dakoku_tokei")
    decal(0, .2285, 1.43, [(-.008, -.01), (.008, -.01), (.006, .06), (-.006, .06)], NAVY, "hari")
    decal(0, .2285, 1.43, [(.010, -.008), (.05, -.006), (.05, .006), (.010, .008)], NAVY, "hari")
    B(-.11, .11, .20, .235, 1.21, 1.26, NAVY, 0, "dakoku_kuchi")
with On("E", -10.52):
    B(-.31, .31, .03, .065, .74, 1.58, TEALD, 0, "fudasashi")
    for r in range(3):
        B(-.29, .29, .06, .115, .78 + .26 * r, .86 + .26 * r, WOOD, 0, "fudasashi")
        for c in range(4):
            if (r, c) not in ((0, 2), (1, 0), (2, 3)):
                h = .17 + .025 * ((r * 3 + c * 5) % 3)
                decal(-.215 + .143 * c, .085, .82 + .26 * r, [(-.05, 0), (.05, 0), (.05, h - .02), (-.05, h)], (WHITE, YEL, WHITE, RED, WHITE)[(r * 4 + c) % 5], "fuda")
with On("E", -9.78):                                                   # 掛け棒と作業着
    B(-.42, .42, .10, .135, 1.98, 2.08, WOOD, 0, "kake_ita")
    for x in (-.36, .36):
        B(x - .025, x + .025, -.378, .105, 2.00, 2.05, NAVY, 0, "kake_ude")
    for x, m, m2, s in ((-.21, NAVY, YEL, 1), (.20, DOOR, WHITE, .93)):
        rod(P(x, .13, 2.0), P(x, .22, 2.04), .014, METAL, 5, "kugi")
        g = [(-.06, .0), (-.17, -.05), (-.23, -.42), (-.15, -.44), (-.125, -.26), (-.14, -.68), (.14, -.70), (.125, -.26), (.16, -.46), (.24, -.42), (.17, -.05), (.06, .0), (0, -.09)]
        plate([(u * s, v * s) for u, v in g], x, .13, .20, 2.01, m, "sagyogi", .008)
        B(x - .13 * s, x + .13 * s, .195, .207, 1.50, 1.545, m2, 0, "sagyogi_obi")
        B(x + .03, x + .11, .195, .207, 1.66, 1.75, m2, 0, "sagyogi_poke")
    lathe([(.14, 0), (.135, .03), (.10, .09), (.01, .115)], WHITE, 9, P(-.21, .13, 2.075), name="boushi")
    B(-.30, -.12, .22, .30, 2.075, 2.09, WHITE, 0, "boushi_tsuba")

for sg in (-1, 1):                                                     # 妻のがらり（棟の下）
    with On("E", sg * .72):
        B(-.36, .36, -.30, -.12, 6.72, 6.79, TEALD, 0, "garari"), B(-.36, .36, -.30, -.12, 7.61, 7.68, TEALD, 0, "garari")
        B(-.36, -.29, -.30, -.12, 6.79, 7.61, TEALD, 0, "garari"), B(.29, .36, -.30, -.12, 6.79, 7.61, TEALD, 0, "garari")
        for k in range(6):
            z = 6.85 + k * .135
            skin([([P(-.29, -.27, z + .09), P(.29, -.27, z + .09), P(.29, -.13, z - .02), P(-.29, -.13, z - .02)], NAVY if k == 2 else SAGE)], "garari_hane", V((0, -1, .5)))

# ================================================================ 南の壁
with On("S", -2.35):                                                   # 手洗い場
    rr = lambda w, i0, i1, z: [P(-w, i0, z), P(w, i0, z), P(w, i1, z), P(-w, i1, z)]
    loft([rr(.76, .03, .38, .64), rr(.86, .03, .46, .72), rr(.86, .03, .46, .92), rr(.79, .09, .40, .92), rr(.72, .12, .35, .74)], WHITE, name="nagashi")
    for x in (-.55, .55):
        B(x - .03, x + .03, .03, .09, .30, .70, TEALD, 0, "nagashi_ude")
        beam(P(x, .06, .34), P(x, .34, .67), .05, .05, TEALD, name="nagashi_ude")
    tube([P(-.1, .22, .66), P(-.1, .22, .44), P(-.02, .22, .38), P(.06, .22, .44), P(.06, .14, .50), P(.06, .13, .02)], .032, METAL, 6, "haisui")
    B(-.75, .75, .045, .075, 1.12, 1.20, SAGE, 0, "kyusui_ita")
    for x in (-.42, .38):                                               # 蛇口
        tube([P(x, .07, 1.16), P(x, .17, 1.17), P(x, .25, 1.15), P(x, .27, 1.05)], .026, METAL, 6, "jaguchi")
        rod(P(x, .15, 1.17), P(x, .15, 1.235), .014, METAL, 5, "jaguchi")
        B(x - .055, x + .055, .135, .165, 1.23, 1.255, YEL, 0, "jaguchi_te"), B(x - .015, x + .015, .095, .205, 1.231, 1.254, YEL, 0, "jaguchi_te")
    tube([P(-.42, .24, 1.15), P(-.40, .25, 1.02)], .008, RED, 4, "sekken_himo")                       # 網に入れた石けん
    ball(P(-.395, .25, .985), .05, YEL, 1, (1, .8, 1.2), name="sekken")
    B(-.72, .62, -.29, -.20, 1.78, 2.56, WOOD, .012, "kagami_waku")
    skin([([P(-.65, -.193, 1.85), P(.55, -.193, 1.85), P(.55, -.193, 2.49), P(-.65, -.193, 2.49)], METAL)], "kagami", V((0, -1, 0)))
    decal(-.2, -.185, 2.17, [(-.30, -.32), (-.18, -.32), (.16, .32), (.04, .32)], WHITE, "kagami_teri")
    decal(.05, -.185, 2.17, [(-.22, -.32), (-.18, -.32), (.16, .32), (.12, .32)], WHITE, "kagami_teri")
    for x, m in ((.44, RED), (.56, DOOR)):                              # 笠木の上のコップと歯ブラシ
        lathe([(.035, 0), (.045, .11)], m, 7, P(x, -.06, 1.675), name="koppu")
        rod(P(x + .01, -.06, 1.70), P(x + .04, -.05, 1.86), .008, WHITE, 4, "haburashi")
with On("S", -1.22):                                                   # 手ぬぐい
    rod(P(-.21, .13, 1.47), P(.21, .13, 1.47), .013, METAL, 5, "tenugui_bou")
    for x in (-.21, .21):
        rod(P(x, .04, 1.47), P(x, .14, 1.47), .013, METAL, 5, "tenugui_bou")
    skin([([P(-.15 + .1 * k, .141 + .012 * (k % 2), 1.482), P(-.05 + .1 * k, .141 + .012 * ((k + 1) % 2), 1.482), P(-.05 + .1 * k, .15 + .02 * ((k + 1) % 2), .99 + .02 * ((k + 1) % 2)), P(-.15 + .1 * k, .15 + .02 * (k % 2), .99 + .02 * (k % 2))], TEAL if k == 1 else WHITE) for k in range(3)], "tenugui", V((0, -1, 0)))
fire("S", -3.42, 1)

with On("S", 0):                                                       # 柱の扇風機
    zc = 3.28
    B(-.07, .07, .35, .40, zc - .22, zc + .12, NAVY, 0, "senpu_dai")
    disk(0, .36, zc, .10, .07, TEAL, 8, "senpu_moter")
    for k in range(4):
        with Turn(P(0, .435, zc), (0, 90 * k + 20, 0)):
            prism([(-.03, .04), (.05, .04), (.17, .19), (.10, .29), (-.03, .27)], .012, WHITE, (0, 0, 0), (0, 0, 12), name="senpu_hane")
    ring(0, .47, zc, .36, .014, METAL, 12, 3, "senpu_wa"), ring(0, .47, zc, .20, .010, METAL, 10, 3, "senpu_wa"), ring(0, .40, zc, .37, .014, METAL, 12, 3, "senpu_wa")
    for k in range(8):
        t = math.radians(45 * k)
        rod(P(.05 * math.cos(t), .482, zc + .05 * math.sin(t)), P(.36 * math.cos(t), .47, zc + .36 * math.sin(t)), .008, METAL, 3, "senpu_hone")
    disk(0, .43, zc, .06, .06, RED, 8, "senpu_maru")
    B(-.38, .38, .392, .408, zc - .012, zc + .012, METAL, 0, "senpu_hone"), B(-.012, .012, .392, .408, zc - .38, zc + .38, METAL, 0, "senpu_hone")
    tube([P(.05, .38, zc + .10), P(.13, .34, zc + .4), P(.13, .10, zc + .75), P(.13, -.05, zc + .9)], .014, NAVY, 5, "densen")

with On("S", .92):                                                     # 消火栓の箱
    B(-.42, .42, .03, .27, .28, 1.54, RED, .025, "shokasen")
    B(-.36, .36, .26, .29, .34, 1.48, RED, .01, "shokasen_tobira")
    ring(0, .295, .86, .20, .032, WHITE, 12, 4, "e_hose"), ring(0, .295, .86, .10, .030, WHITE, 9, 4, "e_hose")
    beam(P(.20, .30, .84), P(.24, .30, .60), .02, .05, WHITE, name="e_hose")
    B(-.31, -.26, .285, .32, 1.22, 1.38, NAVY, 0, "shokasen_te")
    B(-.14, .14, -.12, .02, 1.675, 1.80, RED, .01, "shokasen_dai")
    lathe([(.075, -.01), (.085, .05), (.06, .12), (.01, .15)], RED, 8, P(0, -.05, 1.80), name="shokasen_akari")
    tube([P(.10, -.10, 1.75), P(.30, -.16, 1.85), P(.30, -.16, 4.13)], .022, RED, 5, "kan")

with On("S", 2.42):                                                    # 掲示板
    B(-.80, .80, -.29, -.21, 1.80, 2.66, WOOD, 0, "keiji")
    skin([([P(-.74, -.202, 1.86), P(.74, -.202, 1.86), P(.74, -.202, 2.60), P(-.74, -.202, 2.60)], SAGE)], "keiji_ita", V((0, -1, 0)))
    for k, (x, z, w, h, t, m) in enumerate(((-.54, 2.33, .30, .40, 3, WHITE), (-.20, 2.42, .26, .20, -4, YEL), (.18, 2.28, .36, .42, -2, WHITE), (.55, 2.42, .22, .26, 6, DOOR), (-.50, 1.98, .34, .20, -3, CREAM), (-.13, 2.05, .24, .32, 5, WHITE), (.52, 2.06, .28, .34, -5, WHITE))):
        kami(x, -.194 + .0065 * (k % 2), z, w, h, t, m, RED if k % 2 else NAVY)
    d = -.180                                                          # 映画に使います、の絵（撮影機）
    decal(.16, d, 2.24, [(-.11, -.07), (.05, -.07), (.05, .05), (-.11, .05)], NAVY, "e_kamera")
    decal(.16, d, 2.24, [(.06, -.02), (.12, -.055), (.12, .035), (.06, .0)], NAVY, "e_kamera")
    decal(.09, d, 2.335, ngon(.04, 8), NAVY, "e_kamera"), decal(.175, d, 2.33, ngon(.032, 8), NAVY, "e_kamera")
    decal(-.54, d, 2.36, [(-.09, -.10), (.09, -.10), (.0, .10)], YEL, "e_chui")
    decal(-.54, d + .006, 2.34, [(-.01, -.05), (.01, -.05), (.014, .06), (-.014, .06)], NAVY, "e_chui")
    decal(-.13, d, 2.08, ngon(.07, 8), RED, "e_maru"), decal(.52, d, 2.10, [(-.09, -.06), (-.02, .05), (.02, -.01), (.05, .03), (.09, -.06)], TEAL, "e_yama")
    # 笠木の上のラジオ
    B(-.28, .10, -.17, .0, 1.675, 1.90, RED, .02, "radio")
    disk(-.17, -.005, 1.79, .07, .018, CREAM, 9, "radio"), B(-.06, .07, -.005, .012, 1.80, 1.86, CREAM, 0, "radio")
    disk(.0, -.005, 1.74, .022, .025, NAVY, 6, "radio"), rod(P(.06, -.12, 1.89), P(.30, -.14, 2.24), .007, METAL, 4, "radio")

# ケーブルラック（窓の下を端から端まで）
wb("S", -X, X, .035, .055, 4.12, 4.22, METAL, 0, "rack"), wb("S", -X, X, -.205, -.185, 4.12, 4.22, METAL, 0, "rack")
for a0, a1 in ((-16.6, -11.0), (-3.3, 3.2), (10.9, 16.7)):
    a = a0
    while a < a1:
        if min(abs(a - f) for f in FR) > .2:
            wb("S", a - .02, a + .02, -.19, .04, 4.13, 4.16, METAL, 0, "rack")
        a += .56
for a in (-14.2, -8.5, -2.2, 2.8, 8.5, 14.2):
    beam(at("S", a, -.285, 3.98), at("S", a, .02, 4.12), .05, .05, NAVY, name="rack_ude")
    wb("S", a - .025, a + .025, -.285, .05, 4.09, 4.125, NAVY, 0, "rack_ude")
for i, r, m, s in ((-.13, .032, NAVY, .05), (-.05, .024, GREEN, .075), (-.09, .022, NAVY, .03)):
    pts, a, k = [], -16.7, 0
    while a < 16.8:
        pts.append(at("S", a, i, 4.185 - (s if k % 2 else 0)))
        a, k = a + 2.0875, k + 1
    tube(pts, r, m, 4, "densen")

# 南西：分電の箱、パレット、緩衝材の巻き
with On("S", -15.85):
    B(-.48, .48, .03, .27, .44, 1.54, METAL, .025, "bunden")
    B(-.43, -.01, .26, .29, .49, 1.49, SAGE, .008, "bunden_futa"), B(.01, .43, .26, .29, .49, 1.49, SAGE, .008, "bunden_futa")
    plate([(-.03, .22), (.14, .22), (.05, .05), (.15, .05), (-.08, -.24), (-.01, -.03), (-.12, -.03)], -.22, .288, .302, 1.06, YEL, "e_inazuma")
    B(.05, .09, .285, .33, .90, 1.08, NAVY, 0, "bunden_totte")
    for x in (-.32, -.10):
        tube([P(x, .08, 1.52), P(x, .13, 1.60), P(x, .15, 1.75), P(x - .02, -.12, 2.0), P(x - .02, -.14, 4.15)], .034, METAL, 6, "kan")
    tube([P(.20, .08, 1.52), P(.20, .15, 1.62), P(.20, .15, 1.72), P(.24, -.14, 1.95), P(.24, -.14, 2.42), P(.34, -.14, 2.52), P(.66, -.14, 2.52), P(.76, -.14, 2.42), P(.76, -.14, 1.95), P(.76, .15, 1.72), P(.76, .10, 1.28)], .028, METAL, 6, "kan")
    B(.66, .86, .03, .15, 1.02, 1.30, METAL, .015, "switch"), B(.735, .785, .14, .20, 1.10, 1.22, RED, 0, "switch")
with On("S", -13.95):
    pallet(0, .19, 7), pallet(-.12, .335, 7, 2, REDD)
with On("S", -12.30):                                                  # 緩衝材の巻き
    for x in (-.60, .60):
        B(x - .025, x + .025, .03, .33, 1.08, 1.14, NAVY, 0, "maki_ude"), beam(P(x, .05, .80), P(x, .27, 1.09), .04, .04, NAVY, name="maki_ude")
    rod(P(-.68, .25, 1.16), P(.68, .25, 1.16), .03, METAL, 6, "maki_jiku")
    rod(P(-.52, .25, 1.16), P(.52, .25, 1.16), .19, WHITE, 10, "maki")
    skin([([P(-.52, .432, 1.17), P(.52, .432, 1.17), P(.52, .455, .86), P(-.52, .455, .84)], WHITE), ([P(-.52, .455, .84), P(.52, .455, .86), P(.50, .40, .60), P(-.30, .42, .66)], WHITE)], "maki_tare", V((0, -1, 0)))

# 南東：横に掛けたはしご、ホース、ほうき、柵
with On("S", 14.35):
    for z in (2.20, 2.54):
        B(-1.35, 1.35, .035, .085, z - .035, z + .035, METAL, 0, "hashigo")
    for k in range(9):
        x = -1.2 + .3 * k
        rod(P(x, .06, 2.20), P(x, .06, 2.54), .018, METAL, 5, "hashigo")
    for x in (-.95, .95):
        tube([P(x, -.20, 2.75), P(x, .12, 2.74), P(x, .14, 2.60), P(x, .06, 2.57)], .018, NAVY, 5, "kagi")
with On("S", 12.12):
    B(-.05, .05, -.29, -.19, 2.42, 2.78, NAVY, 0, "hose_kagi"), B(-.09, .09, -.20, .15, 2.44, 2.49, NAVY, 0, "hose_kagi")
    ring(0, .05, 2.20, .27, .045, YEL, 11, 5, "hose"), ring(.02, .11, 2.17, .29, .042, YEL, 11, 5, "hose")
    tube([P(-.27, .11, 2.10), P(-.31, .12, 1.95), P(-.27, .11, 1.80)], .04, YEL, 5, "hose"), rod(P(-.27, .11, 1.82), P(-.25, .11, 1.69), .03, METAL, 6, "hose_kuchi")
with On("S", 16.15):
    B(-.34, .34, .035, .065, 1.36, 1.46, WOOD, 0, "houki_ita")
    for x, m, m2, t in ((-.22, WOOD, YEL, 2), (.0, GREEN, GREEN, -1), (.22, WOOD, NAVY, -3)):
        with Stand(P(x, .17, 0), (-4, t, 0)):
            rod(P(0, .03, .30), P(0, .03, 1.60), .017, m, 5, "houki")
            prism([(-.05, .38), (-.14, .01), (.15, .0), (.05, .38)], .07, m2, P(0, .03, 0), name="houki_ho")
            B(-.06, .06, -.01, .07, .34, .40, RED, 0, "houki_o")
with On("S", 13.75):
    saku(2.6)

# ================================================================ 西の壁
FC = at("W", 0, 0, 6.95)                                                # 大きな換気扇
for z in (6.0, 7.9):
    wb("W", -1.03, 1.03, -.31, .11, z - .06, z + .06, TEAL, 0, "fan_waku")
for a in (-.97, .97):
    wb("W", a - .06, a + .06, -.31, .11, 6.06, 7.84, TEAL, 0, "fan_waku")
wb("W", -.93, .93, -.31, -.29, 6.03, 7.87, NAVY, 0, "fan_ura")
hoop = [[FC + V((d, r * math.cos(2 * math.pi * k / 14), r * math.sin(2 * math.pi * k / 14))) for k in range(14)] for d, r in ((-.2, .90), (.16, .90), (.16, .80), (-.2, .80))]
loft(hoop, METAL, cap=False, name="fan_wa")
for k in range(5):
    b = prism([(-.05, .1), (.05, .1), (.28, .70), (.02, .77), (-.16, .66)], .03, YEL if k == 0 else CREAM, name="fan_hane")
    move(b, rot=(0, 0, 16))
    b.data.transform(Matrix.Translation(FC) @ Matrix.Rotation(math.radians(72 * k + 10), 4, "X") @ Matrix.Rotation(math.radians(90), 4, "Z"))
lathe([(.17, 0), (.17, .1), (.09, .16)], RED, 10, FC + V((-.04, 0, 0)), (0, 90, 0), name="fan_jiku")
wb("W", -.85, .85, .145, .175, 6.915, 6.985, NAVY, 0, "fan_ami"), wb("W", -.035, .035, .145, .175, 6.1, 7.8, NAVY, 0, "fan_ami")
wb("W", -.05, .05, -.29, .17, 6.90, 7.0, NAVY, 0, "fan_ami")

with On("W", -10.15):                                                  # 工具の板
    B(-.95, .95, -.29, -.22, 1.78, 2.68, WOOD, 0, "kougu_ita")
    B(-.80, -.755, -.225, -.15, 1.90, 2.38, NAVY, 0, "kanazuchi"), plate([(-.14, 0), (.09, 0), (.13, .05), (.09, .11), (-.14, .11)], -.77, -.225, -.13, 2.36, METAL, "kanazuchi")
    plate([(-.02, .0), (.62, .15), (.62, .20), (-.02, .24)], -.48, -.225, -.195, 2.28, METAL, "nokogiri")
    plate([(-.14, .0), (.0, -.03), (.0, .24), (-.12, .20)], -.48, -.225, -.17, 2.29, RED, "nokogiri")
    plate([(-.03, -.24), (.03, -.24), (.03, .10), (.08, .16), (.07, .24), (.03, .18), (-.03, .18), (-.07, .24), (-.08, .16), (-.03, .10)], -.36, -.225, -.18, 2.02, METAL, "spana")
    plate([(-.025, -.17), (.025, -.17), (.025, .06), (.06, .11), (.05, .17), (.02, .13), (-.02, .13), (-.05, .17), (-.06, .11), (-.025, .06)], -.14, -.225, -.18, 2.05, METAL, "spana")
    for x, z, m in ((.30, 2.42, YEL), (.55, 2.42, NAVY), (.79, 2.42, BLUE)):          # 布テープの輪
        rod(P(x, -.23, z + .05), P(x, -.10, z + .06), .012, METAL, 4, "kugi")
        ring(x, -.16, z, .07, .035, m, 9, 4, "tape_wa")
    B(.12, .88, -.225, -.08, 2.0, 2.03, WOOD, 0, "kougu_dana")
    for x, m, h in ((.22, RED, .15), (.38, TEAL, .18), (.52, YEL, .13), (.70, WHITE, .17)):
        lathe([(.055, 0), (.055, h - .02), (.035, h)], m, 7, P(x, -.145, 2.025), name="bin")
    for k, (x, m) in enumerate(((-.42, DOOR), (-.14, RED), (.15, WHITE))):                    # 塗料の缶の山
        can(x, .24, 0, m, (4, -5, 3)[k])
    can(-.27, .23, .35, YEL, 8), can(.02, .25, .35, TEAL, -4)
    B(-.30, -.21, .20, .26, .73, .82, NAVY, 0, "hake", (0, 14, 0)), B(-.275, -.225, .21, .25, .81, 1.0, WOOD, 0, "hake", (0, 14, 0)), B(-.31, -.20, .18, .28, .70, .735, YEL, 0, "hake")
with On("W", -6.35):                                                   # たたんだ脚立（笠木にもたれる）
    with Stand(P(0, .40, 0), (-7.4, 0, 0)):
        for x0, x1 in ((-.27, -.19), (.27, .19)):
            beam((x0, 0, 0), (x1, 0, 2.16), .05, .07, METAL, up=(0, 1, 0), name="kyatatsu"), beam((x0 * .92, .09, .04), (x1, .06, 2.12), .045, .05, METAL, up=(0, 1, 0), name="kyatatsu")
        for k in range(6):
            z = .27 + .33 * k
            w = .27 - .08 * z / 2.16
            B(-w, w, -.02, .055, z, z + .035, METAL, 0, "kyatatsu_dan")
        B(-.23, .23, -.10, .06, 2.13, 2.19, YEL, .012, "kyatatsu_ten")
wb("W", 4.80, 4.90, -.29, -.02, 1.98, 2.24, RED, 0, "hijou_beru")
rod(at("W", 4.85, -.03, 2.11), at("W", 4.85, .02, 2.11), .14, RED, 10, "hijou_beru")
rod(at("W", 4.85, -.24, 2.2), at("W", 4.85, -.24, 3.7), .02, RED, 5, "kan")

# ================================================================ 北の大きな引き戸（映画の背景。静かに、厚く）
wb("N", -5.6, 5.6, -.38, .14, 4.33, 4.67, TEAL, .015, "to_mawari")          # レールを受ける横木
for s in (-1, 1):
    wb("N", s * 2.72, s * 2.90, -.38, .11, 0, 4.33, TEAL, .015, "to_mawari")
    wb("N", s * 2.90, s * 3.06, -.38, .14, 0, .5, BLOCK, .02, "to_nemaki")
wb("N", -3.75, 4.85, .13, .34, 4.595, 4.645, METAL, 0, "rail"), wb("N", -3.75, 4.85, .32, .34, 4.47, 4.595, METAL, 0, "rail")
for a in (-3.75, 4.85):
    wb("N", a - .04, a + .04, .13, .40, 4.44, 4.70, NAVY, 0, "rail_dome")
hp = [(.06, 4.99), (.46, 4.83), (.47, 4.76), (.45, 4.76), (.44, 4.80), (.06, 4.955)]          # レールの覆い
for a0, a1, m in ((-3.95, -1.62, METAL), (-1.60, 1.24, METAL), (1.26, 3.30, SAGE), (3.32, 5.05, METAL)):
    loft([[at("N", a, i, z) for i, z in hp] for a in (a0, a1)], m, name="rail_yane")
for a in (-3.6, -1.61, .55, 1.25, 3.31, 4.7):
    wb("N", a - .03, a + .03, .07, .13, 4.62, 4.96, NAVY, 0, "rail_ude")
    beam(at("N", a, .10, 4.93), at("N", a, .43, 4.79), .05, .04, NAVY, name="rail_ude")
wb("N", -2.86, 2.86, -.38, .10, 0, .02, METAL, 0, "shiki_rail"), wb("N", -2.86, 2.86, .13, .19, 0, .045, METAL, 0, "shiki_rail")
skin([([at("N", a, .02, z) for a, z in ((-2.72, 0), (2.72, 0), (2.72, 4.34), (-2.72, 4.34))], NAVY)], "to_ura", IN["N"])      # 板のすき間の奥

for s in (-1, 1):
    x0, x1 = (-2.735, -.012) if s < 0 else (.012, 2.735)
    nb, w = 7, (x1 - x0) / 7
    sabi, kizu = [], []
    for b in range(nb):
        m = TEAL if (s, b) == (1, 5) else WOOD if (s, b) == (-1, 1) else DOOR
        o, u0, u1 = R.uniform(-.007, .007), x0 + b * w + .008, x0 + (b + 1) * w - .008
        F, g = .195 + o, .014
        loft([[at("N", a, i, z) for a, z in ((u0 + e, .06 + e), (u1 - e, .06 + e), (u1 - e, 4.18 - e), (u0 + e, 4.18 - e))] for i, e in ((.12, 0), (F - g, 0), (F, g))], m, name="to_ita")
        if m is not TEAL:                                                 # すそのはげ：木と塗りの境目が板ごとにちがう
            c = (u0 + u1) / 2 + R.uniform(-.06, .06)
            h0 = .37 + .26 * R.random() ** 1.6
            h = [h0 + R.uniform(-.03, .03), h0 + R.uniform(-.05, .02), h0 + R.uniform(-.03, .09)]
            sabi.append(([at("N", a, F + .007, z) for a, z in ((u0 + g, .08), (u1 - g, .08), (u1 - g, h[2]), (c + .03, h[1] + .055), (c - .03, h[1]), (u0 + g, h[0]))], REDD if m is WOOD or R.random() < .35 else WOOD))
        if (s, b) in ((-1, 5), (1, 1), (1, 3), (-1, 3)):                    # 取っ手の高さの、こすれた縦すじ
            a, z, l = R.uniform(u0 + .08, u1 - .10), R.uniform(1.0, 1.35), R.uniform(.3, .55)
            kizu.append(([at("N", p, F + .007, q) for p, q in ((a, z), (a + .035, z + .05), (a + .05, z + l), (a + .015, z + l + .07))], BLOCK))
    skin(sabi, "to_hage", IN["N"])
    skin(kizu, "to_kizu", IN["N"])
    # 骨：外枠と中桟、ななめ
    for z in (2.0, 4.08):
        wb("N", x0, x1, .185, .268, z - .11, z + .11, CREAM, .014, "to_hone")
    wb("N", x0, x1, .185, .262, .06, .34, METAL, .010, "to_keri")            # 下は蹴り板（当てられてへこんだ鉄）
    skin([([at("N", x0 + u, .2685, z) for u, z in ((q, h), (q + l, h + .012), (q + l * .9, h + .032), (q + l * .1, h + .024))], MORT) for q, l, h in ((.32, .9, .17), (.75, 1.1, .235), (1.75, .55, .13))], "to_kosure", IN["N"])
    for x in (x0 + .10, x1 - .10):
        wb("N", x - .10, x + .10, .185, .272, .34, 4.19, CREAM, .014, "to_hone")
    i, o = (x1 - .2, x0 + .2) if s < 0 else (x0 + .2, x1 - .2)
    for z0, z1 in ((.40, 1.88), (2.12, 3.96)):
        beam(at("N", o, .226, z0), at("N", i, .226, z1), .07, .17, CREAM, bevel=.012, name="to_naname")
    for x, sx in ((x0, 1), (x1, -1)):                                     # 角の L 形の当て板とびょう
        for z, sz in ((.34, 1), (4.19, -1)):
            L = [(0, 0), (.34, 0), (.34, .15), (.15, .15), (.15, .38), (0, .38)]
            loft([[at("N", x + sx * u, j, z + sz * v) for u, v in L] for j in (.266, .286)], NAVY, name="to_ategane")
            for u, v in ((.27, .075), (.075, .075), (.075, .30)):
                nut(at("N", x + sx * u, .286, z + sz * v), IN["N"], .030, .018, METAL)
        nut(at("N", x + sx * .10, .272, 2.0), IN["N"], .036, .02, NAVY)
    for x in (x0 + .52, x1 - .52):                                       # 戸の車とつり金具
        wb("N", x - .09, x + .09, .264, .296, 3.72, 4.36, NAVY, 0, "tsuri")
        wb("N", x - .055, x + .055, .29, .375, 4.28, 4.34, NAVY, 0, "tsuri"), wb("N", x - .055, x + .055, .345, .375, 4.34, 4.72, NAVY, 0, "tsuri")
        rod(at("N", x, .20, 4.72), at("N", x, .28, 4.72), .115, METAL, 10, "kuruma"), rod(at("N", x, .26, 4.70), at("N", x, .385, 4.70), .03, NAVY, 6, "kuruma")
        for z in (3.80, 4.08):
            nut(at("N", x, .296, z), IN["N"], .030, .016, METAL)
    h = -.115 if s < 0 else .115
    tube([at("N", h, .265, .92), at("N", h, .36, .97), at("N", h, .36, 1.36), at("N", h, .265, 1.41)], .026, NAVY, 6, "totte")
# かんぬきと、くさりの錠
wb("N", -.36, .36, .30, .345, 1.62, 1.73, YEL, .012, "kannuki")
for a in (-.23, .23):
    wb("N", a - .035, a + .035, .268, .365, 1.58, 1.77, NAVY, 0, "kannuki_uke")
tube([at("N", -.115 + .23 * k / 4, .385, 1.12 - .17 * math.sin(math.pi * k / 4)) for k in range(5)], .013, METAL, 4, "kusari")      # 取っ手から取っ手へ、たるんだくさり
wb("N", -.06, .06, .36, .41, .80, .93, YEL, .012, "jou"), tube([at("N", x, .385, z) for x, z in ((-.035, .92), (-.035, .965), (.035, .965), (.035, .92))], .011, METAL, 5, "jou")

with On("N", -3.78):                                                   # 掛けた縄
    B(-.05, .05, -.385, -.19, 2.12, 2.42, NAVY, 0, "nawa_kagi"), B(-.02, .02, -.20, .0, 2.20, 2.24, NAVY, 0, "nawa_kagi")
    ring(0, -.13, 2.01, .22, .034, WOOD, 10, 4, "nawa_wa"), ring(.012, -.07, 1.99, .235, .032, WOOD, 10, 4, "nawa_wa"), ring(-.01, -.01, 2.0, .215, .03, WOOD, 10, 4, "nawa_wa")
fire("N", 3.72)
with On("N", 14.75):                                                   # 巻いた背景布
    for x, h, m, m2, t in ((-.30, 2.6, DOOR, WHITE, 2), (-.05, 3.05, SAGE, CREAM, -1), (.22, 2.85, RED, YEL, -3)):
        with Stand(P(x, .37, 0), (-8.5, t, 0)):
            rod(P(0, 0, 0), P(0, 0, h), .09, m, 8, "maki_nuno"), rod(P(0, 0, h - .01), P(0, 0, h + .05), .055, WOOD, 6, "maki_shin")
            for z in (.6, h - .5):
                rod(P(0, 0, z), P(0, 0, z + .06), .097, m2, 8, "maki_himo")

# ================================================================ 屋根の穴の雨水 → ホース → バケツ → 金魚
BX, BY = -13.55, 11.74
hose = curve([(-8.50, 6.85, 6.27), (-8.75, 7.0, 6.17), (-9.6, 7.5, 6.20), (-11.33, 8.30, 6.225), (-12.4, 9.7, 6.16), (-13.35, 11.35, 6.10), (BX, 11.76, 5.92)], 2)
hose += curve([(BX, 11.80, 5.4), (BX + .03, 11.80, 3.8), (BX - .02, 11.80, 2.3), (BX, 11.80, 1.75), (BX + .02, 11.80, 1.0), (BX + .03, 11.80, .55), (BX + .03, 11.79, .20)], 2)
tube(hose, .042, GREEN, 6, "ame_hose")
lathe([(.05, 0), (.05, .08), (.13, .20)], METAL, 8, (-8.5, 6.85, 6.22), name="ame_kuchi")
tube([(-11.33, 8.18, 6.17), (-11.40, 8.24, 6.27), (-11.33, 8.32, 6.29), (-11.26, 8.38, 6.27), (-11.33, 8.44, 6.17)], .016, YEL, 4, "hose_dome")
for z in (5.72, 3.70, 2.75):                                          # 胴縁にしばった所
    beam((BX - .01, 12.24, z), (BX - .01, 11.77, z), .05, .03, NAVY, name="hose_dome")
    rod((BX - .01, 11.80, z - .04), (BX - .01, 11.80, z + .04), .058, YEL, 6, "hose_dome")
tarai = lathe([(.17, 0), (.20, .26), (.222, .27), (.222, .30), (.198, .30), (.19, .20)], BLUE, 14, name="tarai")
move(tarai, (BX - .12, BY, 0), scale=(1.8, 1, 1))
skin([([(BX - .12 + .345 * math.cos(math.pi * k / 7 + .22), BY + .192 * math.sin(math.pi * k / 7 + .22), .225) for k in range(14)], FRP)], "mizu", V((0, 0, 1)))
for u in (-1, 1):                                                      # 両はしの持ち手
    tube([(BX - .12 + u * .365, BY - .07, .285), (BX - .12 + u * .455, BY - .05, .27), (BX - .12 + u * .455, BY + .05, .27), (BX - .12 + u * .365, BY + .07, .285)], .016, BLUE, 5, "tarai_te")
for x, y, t, m in ((-.30, -.06, 20, RED), (-.10, .03, 205, RED), (-.21, .10, 100, WHITE), (.02, -.085, 172, RED)):
    with Turn((BX + x, BY + y, .226), (0, 0, t)):
        loft([[(u, r * math.cos(q) * .8, .008 + r * math.sin(q) * .7) for q in [math.pi * 2 * k / 5 for k in range(5)]] for u, r in ((-.065, .010), (-.02, .038), (.03, .034), (.07, .012))], m, name="kingyo")
        skin([([(-.06, 0, .012), (-.13, .05, .012), (-.11, 0, .012), (-.13, -.05, .012)], m)], "kingyo_o", V((0, 0, 1)))
with On("N", -14.25):                                                  # たも網と、手描きの魚の札
    rod(P(-.10, .30, .004), P(-.17, .135, 1.42), .014, WOOD, 5, "tamo"), ring(-.18, .12, 1.56, .13, .012, METAL, 9, 3, "tamo", (82, 0, 0))
    lathe([(.125, 0), (.08, .06), (.01, .09)], WHITE, 8, P(-.18, .12, 1.56), (-98, 0, 0), name="tamo_ami", cap=False)
    kami(.30, .072, 1.14, .40, .28, -4, WHITE)
    decal(.30, .079, 1.12, [(-.12, .0), (-.07, .045), (.0, .055), (.05, .015), (.11, .06), (.10, .0), (.11, -.055), (.05, -.012), (.0, -.05), (-.07, -.04)], RED, "e_sakana")
    decal(.23, .086, 1.135, ngon(.010, 5), WHITE, "e_sakana")

save(HERE, "souko_kabe", wake=("akari",))
