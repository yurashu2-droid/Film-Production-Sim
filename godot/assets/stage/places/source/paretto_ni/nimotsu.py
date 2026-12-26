"""荷物4つで共用する部品（荷台・段ボール・木箱・帯）。ほかの3つの build もここを読む。"""
import os, random, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

R = random.Random(7)


def iro():
    g = {}
    for k, h in dict(ki="#CB9C5F", ki2="#B98549", ki3="#D9B47C", ki_k="#8A5E36", kage="#33292A", dan="#C7995F", dan2="#B58450", dan3="#D6B07A",
                     fuchi="#8E653B", tape="#E9D9AE", sumi="#2D333F", tetsu="#5B6673", ao="#2F6F9A", aka="#B8412F", cream="#EDE6D2", midori="#4e777c").items():
        g[k] = mat(k, h, .5 if k == "tetsu" else .8)
    return g


def place(fn, loc=(0, 0, 0), rot=(0, 0, 0)):
    """fn の中で作った部品を、まとめて回して置く。作った部品の並びを返す。"""
    old = set(bpy.data.objects)
    fn()
    new = [o for o in bpy.data.objects if o not in old]
    for o in new:
        move(o, loc, rot)
    return new


def strip(pts, wdir, w, t, m, name="strip", close=False):
    """幅 w・厚み t の帯を、点の並びに沿わせる。wdir は幅の向き。"""
    p = [V(q) for q in pts]
    n, wd, rings = len(p), V(wdir).normalized(), []
    for i, q in enumerate(p):
        a = p[(i - 1) % n] if close or i else q
        b = p[(i + 1) % n] if close or i < n - 1 else q
        nn = (b - a).normalized().cross(wd).normalized()
        rings.append([q + wd * w / 2 + nn * t / 2, q - wd * w / 2 + nn * t / 2, q - wd * w / 2 - nn * t / 2, q + wd * w / 2 - nn * t / 2])
    o = loft(rings + ([rings[0]] if close else []), m, not close, name=name)
    if close:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bm.to_mesh(o.data)
        bm.free()
    return o


def band(x, obs, m, w=.03, t=.006, axis=0):
    """x（axis=1 なら y）の所で荷を輪切りにして、外側を1周する帯をぴんと張る。"""
    no = V((1, 0, 0)) if axis == 0 else V((0, 1, 0))
    k = 1 - axis
    ps = []
    for o in obs:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        r = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=no * x, plane_no=no)
        ps += [(round(v.co[k], 4), round(v.co.z, 4)) for v in r["geom_cut"] if isinstance(v, bmesh.types.BMVert)]
        bm.free()
    ps = sorted(set(ps))

    def half(q):
        h = []
        for p in q:
            while len(h) > 1 and (h[-1][0] - h[-2][0]) * (p[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0]) <= 1e-5:
                h.pop()
            h.append(p)
        return h[:-1]
    h = half(ps) + half(ps[::-1])
    g = [h[0]]
    for q in h[1:]:
        if (V(q) - V(g[-1])).length > .03:
            g.append(q)
    c = V((sum(q[0] for q in g) / len(g), sum(q[1] for q in g) / len(g)))
    out = []
    for q in g:
        q = V(q) + (V(q) - c).normalized() * .003
        out.append((x, q.x, q.y) if axis == 0 else (q.x, x, q.y))
    return strip(out, no, w, t, m, "obi", True), out


def pallet(g, iro_=("ki", "ki2", "ki3"), nuke=(), oya="ki2"):
    """荷台 1.2 × 0.8 × 0.144。下の板3・角材9・渡し3・上の板5。すき間は本当に開いている。nuke の番の上の板は作らない。"""
    for y in (-.345, 0, .345):
        box((R.uniform(-.004, .004), y, .011), (1.2, .1, .022), g[oya], 0, name="shita")
        for x in (-.53, 0, .53):
            box((x + R.uniform(-.008, .008), y, .0615), (.135, .095, .080), g[R.choice(iro_)], 0, name="kaku")
    for x in (-.53, 0, .53):
        box((x, 0, .111), (.1, .79, .023), g[oya], 0, name="watashi")
    for i, y in enumerate((-.34, -.17, 0, .17, .34)):
        if i not in nuke:
            box((R.uniform(-.006, .006), y, .133), (1.195, .118, .022), g[R.choice(iro_)], .005, (0, 0, R.uniform(-.4, .4)), name="ita%d" % i)


ARROW = [(-.022, -.075), (.022, -.075), (.022, .015), (.055, .015), (0, .08), (-.055, .015), (-.022, .015)]
GLASS = [(-.04, -.075), (.04, -.075), (.04, -.06), (.008, -.05), (.008, -.01), (.045, .025), (.05, .08), (-.05, .08), (-.045, .025), (-.008, -.01), (-.008, -.05), (-.04, -.06)]
CAM = [(-.08, -.06), (.03, -.06), (.03, -.02), (.08, -.05), (.08, .035), (.03, .005), (.03, .03), (-.08, .03)]


def ro(r, n=8, c=(0, 0)):
    return [(c[0] + r * math.cos(2 * math.pi * (i + .5) / n), c[1] + r * math.sin(2 * math.pi * (i + .5) / n)) for i in range(n)]


def mark(poly, side, w, d, a, z, m, k=1.0, rot=0, depth=.006, name="shirushi"):
    """箱（底の真ん中が原点）の横の面に、刷った印を付ける。a は外から見て右へ、rot は面の中での傾き（度）。"""
    c, s = math.cos(math.radians(rot)), math.sin(math.radians(rot))
    o = prism([((x * c - y * s) * k + a, (x * s + y * c) * k + z) for x, y in poly], depth, m, (0, -(d if side in ("mae", "ushiro") else w) / 2, 0), name=name)
    return move(o, rot=(0, 0, {"mae": 0, "migi": 90, "ushiro": 180, "hidari": 270}[side]))


def carton(g, w, d, h, m="dan", crush=(), tape="tape", lift=(0, 0), peel=0, dent=(), hand=()):
    """段ボール箱。crush は (右左, 前後, 上下, 大きさ) のつぶれた角、lift は2枚のふたの浮き（度）、peel は浮いたテープの高さ、
    dent は (面, 深さ) のへこみ・ふくらみ、hand は手掛けの穴を付ける面。"""
    ft = .009
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = V((v.co.x * w, v.co.y * d, (v.co.z + .5) * (h - ft)))
    tops = {}
    for sx, sy, sz, r in crush:
        v = min(bm.verts, key=lambda v: (v.co - V((sx * w / 2, sy * d / 2, (h if sz > 0 else 0)))).length)
        n = bmesh.ops.bevel(bm, geom=[v], offset=r, segments=1, affect="VERTICES", profile=.5)["faces"]
        p = bmesh.ops.poke(bm, faces=[f for f in n if len(f.verts) == 3])
        for q in p["verts"]:
            q.co -= V((sx, sy, sz)) * r * .16
        if sz > 0:
            tops[sx, sy] = r
    nn = {"mae": (0, -1, 0), "ushiro": (0, 1, 0), "migi": (1, 0, 0), "hidari": (-1, 0, 0), "ue": (0, 0, 1)}
    bm.normal_update()
    for side, off in dent:
        f = max(bm.faces, key=lambda f: f.normal.dot(V(nn[side])) * f.calc_area())
        bmesh.ops.poke(bm, faces=[f], offset=off)
    obj(bm, g[m], "hako")
    # 上のふた2枚（つぶれた角は、ふたも切れている）
    for i, sy in enumerate((-1, 1)):
        a, b = d / 2 + .002, .005
        r0, r1 = tops.get((-1, sy), .012), tops.get((1, sy), .012)
        p = [(-w / 2, 0), (w / 2, 0), (w / 2, a - b - r1), (w / 2 - r1, a - b), (-w / 2 + r0, a - b), (-w / 2, a - b - r0)]
        o = prism([(x, y) for x, y in p], ft, g[m], name="futa")
        move(o, rot=(90, 0, 0))                                          # (x, z) → (x, -y…)
        o.data.transform(Matrix.Diagonal((1, 1 if o.data.vertices[2].co.y > 0 else -1, 1, 1)))
        move(o, rot=(lift[i], 0, 0), about=(0, a - b, 0))
        if sy < 0:
            o.data.transform(Matrix.Diagonal((1, -1, 1, 1)))
        move(o, loc=(0, sy * b, h - ft / 2))
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(o.data)
        bm.free()
    if tape:
        z = h + .003
        e = [(w / 2 - .01, 0, z), (w / 2 + .003, 0, h - .012), (w / 2 + .003, 0, h - .11)]
        if peel:
            e = [(w / 2 - .12, 0, z), (w / 2 - .03, 0, z + peel * .55), (w / 2 + .055, 0, z + peel), (w / 2 + .10, 0, z + peel * .7)]
        strip([(-w / 2 - .003, 0, h - .10), (-w / 2 - .003, 0, h - .012), (-w / 2 + .01, 0, z)] + e, (0, 1, 0), .062, .005, g[tape], "tape")
    for s in hand:
        mark([(-.055, -.018), (.055, -.018), (.068, 0), (.055, .018), (-.055, .018), (-.068, 0)], s, w, d, 0, h * .72, g["kage"], name="te")


def crate(g, w, d, h, n=4, iro_=("ki", "ki2", "ki3"), waku="ki2", lid=True, naname=("mae", "ushiro"), nuke=(), soko=True, core=.0, deck=4, bevel=.006):
    """木箱。板の面4つ（すき間つき）＋外の枠＋ななめの骨＋足＋ふた。(w, d, h) は枠の外まで。
    nuke は抜く板 (面, 番)。core は中の暗い箱を内側へどれだけ引っこめるか。None なら作らない。"""
    t, f, a = .018, .022, .075
    z0, z1 = .05, h - (.024 if lid else 0)
    for x in (-w / 2 + .12, w / 2 - .12):
        box((x, 0, .025), (.09, d - .05, .05), g["ki_k"], 0, name="ashi")
    if soko:
        box((0, 0, z0 + .01), (w - 2 * f, d - 2 * f, .02), g["ki_k"], 0, name="soko")
    for side, W, D in (("mae", w, d), ("ushiro", w, d), ("migi", d, w), ("hidari", d, w)):
        def men():
            H = (z1 - z0) / n
            for i in range(n):
                if (side, i) not in nuke:
                    box((R.uniform(-.002, .002), -D / 2 + f + t / 2, z0 + H * (i + .5)), (W - 2 * f - .002, t, H - .012), g[R.choice(iro_)], 0, (0, R.uniform(-.25, .25), 0), name="ita_%s%d" % (side, i))
            for x in (-1, 1):
                box((x * (W / 2 - a / 2 - (0 if side in ("mae", "ushiro") else f + .001)), -D / 2 + f / 2, (z0 + z1) / 2), (a, f, z1 - z0), g[waku], bevel if side == "mae" else 0, name="waku")
            for z in (z0 + a / 2, z1 - a / 2):
                box((0, -D / 2 + f / 2, z), (W - 2 * a - (0 if side in ("mae", "ushiro") else 2 * f), f, a), g[waku], bevel if side == "mae" else 0, name="waku")
            if side in naname:
                L, Q = W - 2 * a, z1 - z0 - 2 * a
                s = 1 if side == "mae" else -1
                an = math.atan2(Q, L)
                e = a * .8 / 2 / math.sin(an)                               # ななめの骨は、両端を枠に当てて切る
                prism([(s * -L / 2, z0 + a), (s * (-L / 2 + e * .9), z0 + a), (s * L / 2, z1 - a - e * .5), (s * L / 2, z1 - a), (s * (L / 2 - e * .9), z1 - a), (s * -L / 2, z0 + a + e * .5)],
                      f * .9, g[waku], (0, -D / 2 + f / 2, 0), name="naname")
        place(men, rot=(0, 0, {"mae": 0, "migi": 90, "ushiro": 180, "hidari": 270}[side]))
    if core is not None:
        q = 2 * (f + t + core) + .004
        box((0, 0, (z0 + z1) / 2), (w - q, d - q, z1 - z0 + .004), g["kage"], 0, name="naka")
    if lid:
        futa(g, w, d, deck, iro_, waku, z1)


def futa(g, w, d, deck, iro_, waku, z):
    """ふた：y に並ぶ板（x に長い）。下に桟2本。z はふたの下の面。"""
    H = (d + .02) / deck
    for i in range(deck):
        box((R.uniform(-.006, .006), -d / 2 - .01 + H * (i + .5), z + .012), (w + .02, H - .008, .024), g[R.choice(iro_)], .005, name="futa")
