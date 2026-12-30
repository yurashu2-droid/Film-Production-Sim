"""ハリボテのビル 3棟（biru_a れんが / biru_b コンクリート / biru_c 藍タイル）。
    TO=600 python dougu/bl.py biru/build_biru.py [a b c]
壁の面 y=-.54、軒と屋上の前ふち y=-.60、出っぱり y>=-.72、後ろ y=.60、屋上 z=1.75、柵の上 z=2.20"""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

W, YW, TOP = .90, -.54, 1.75
CX, ZS, ZH = .53, .82, 1.52          # 窓の真ん中 x、窓台、窓の上
C = {}
_box = box


def box(c, size, m, bevel=.008, rot=(0, 0, 0), taper=(1, 1), name="box"):
    """小さい部品・見えにくい部品は面取りなし（三角形を減らす）"""
    return _box(c, size, m, bevel if bevel > .0055 and min(size) > .035 else 0, rot, taper, name)


def colors(d):
    for k, h in d.items():
        C[k] = mat(k, h, .45 if k in ("mado", "kanban", "iron") else .8)


def blocks(name, rows, bw, gap, u0, u1, hole, to, ms, shift=.5, lift=.008, seed=1, skip=()):
    """れんが・タイル：1つずつ、ふちを落とした薄い箱。rows=[(z0,z1)..]、hole(z0,z1)=空ける幅の並び、to(u,z,d)=置く面"""
    rnd, bm = random.Random(seed), bmesh.new()
    for r, (z0, z1) in enumerate(rows):
        u = u0 - (bw * shift if r % 2 else 0)
        while u < u1 - .001:
            segs = [(max(u, u0), min(u + bw, u1))]
            for h0, h1 in hole(z0, z1):
                segs = [q for a, b in segs for q in ((a, min(b, h0)), (max(a, h1), b)) if q[1] - q[0] > .028]
            mi = rnd.choices(range(len(ms)), [5] + [2] * (len(ms) - 1))[0]
            for a, b in segs:
                if (r, round((u - u0) / bw)) in skip:
                    continue
                g, e = gap / 2, .005
                ga, gb = (0 if a <= u0 + .001 else g), (0 if b >= u1 - .001 else g)
                p = [(a + ga, z0 + g), (b - gb, z0 + g), (b - gb, z1 - g), (a + ga, z1 - g)]
                q = [(a + ga + e, z0 + g + e), (b - gb - e, z0 + g + e), (b - gb - e, z1 - g - e), (a + ga + e, z1 - g - e)]
                lo, hi = [bm.verts.new(to(*v, -.004)) for v in p], [bm.verts.new(to(*v, lift)) for v in q]
                for f in [hi] + [(lo[i], lo[(i + 1) % 4], hi[(i + 1) % 4], hi[i]) for i in range(4)]:
                    bm.faces.new(f).material_index = mi
            u += bw
    o = obj(bm, ms[0], name)
    for m in ms[1:]:
        o.data.materials.append(m)
    return o


def rows(z0, z1, n):
    h = (z1 - z0) / n
    return [(z0 + i * h, z0 + i * h + h) for i in range(n)]


def none(a, b):
    return []


front = lambda u, z, d: (u, YW - d, z)                                 # noqa: E731


def side(s):
    return lambda u, z, d: (s * (W - .009 + d), u, z)


def line(a, b, w, m, d=None, bevel=0, up=(0, 1, 0)):
    """a から b への角材。w=(幅, 厚み)"""
    a, b = V(a), V(b)
    t = (b - a).normalized()
    y = V(up)
    y = (y - t * y.dot(t)).normalized()
    x = y.cross(t)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        c = v.co.copy()
        v.co = (a + b) / 2 + x * c.x * w[0] + y * c.y * w[1] + t * c.z * (b - a).length
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect="EDGES", profile=.5)
    return obj(bm, m, "bar")


def arch(cx, r, z0, zc, n=12):
    return [(cx - r, z0), (cx + r, z0)] + [(cx + r * math.cos(math.pi * i / n), zc + r * math.sin(math.pi * i / n)) for i in range(n + 1)]


def rect(cx, hw, z0, z1):
    return [(cx - hw, z0), (cx + hw, z0), (cx + hw, z1), (cx - hw, z1)]


def sil(poly, x=0, z=0, k=1.0):
    """窓の中の影絵。ガラスのすぐ手前に、はり付けた薄い板"""
    return prism([(x + a * k, z + b * k) for a, b in poly], .009, C["dark"], (0, -.4785, 0), name="kage")


def disc(cx, cz, r, n=10):
    return [(cx + r * math.cos(2 * math.pi * i / n), cz + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


CAT = [(-.085, 0), (.075, 0), (.085, .06), (.06, .13), (.035, .17), (.05, .215), (.047, .285), (.02, .262), (-.015, .262),
       (-.043, .285), (-.047, .215), (-.03, .17), (-.07, .10)]


def pot(x, z, kind):
    sil([(-.06, 0), (.06, 0), (.075, .10), (.09, .10), (.09, .13), (-.09, .13), (-.09, .10), (-.075, .10)], x, z)
    if kind == "leaf":
        for a, l in ((-58, .20), (-28, .29), (2, .34), (32, .27), (62, .19)):
            q = math.radians(a)
            t, n = V((math.sin(q), math.cos(q))), V((math.cos(q), -math.sin(q)))
            p = [V((0, .11)), t * l * .5 + n * .036 + V((0, .11)), t * l + V((0, .11)), t * l * .5 - n * .036 + V((0, .11))]
            sil([tuple(v) for v in p], x, z)
    else:
        sil([(-.045, .12), (.045, .12), (.05, .34), (.03, .40), (-.03, .40), (-.05, .34)], x, z)
        sil([(.04, .20), (.13, .20), (.13, .33), (.09, .33), (.09, .245), (.04, .245)], x, z)
        sil([(-.04, .17), (-.12, .17), (-.12, .27), (-.085, .27), (-.085, .21), (-.04, .21)], x, z)


def curtain(cx, hw, z0, z1, s):
    """片側に寄せて、ひもでしばったカーテン"""
    sil([(cx + s * a, b) for a, b in [(hw, z0), (hw, z1), (.02, z1), (.05, z1 - .16), (hw - .085, z0 + .27), (hw - .09, z0 + .22), (hw - .13, z0)]])


def panes(polys, m, w=.03):
    """ガラス（mado）。穴より少し大きく、壁の厚みの中にはさむ"""
    for cx, z0, z1, hw in polys:
        box((cx, -.468, (z0 + z1) / 2), (hw * 2 + .03, .014, z1 - z0 + .03), C["mado"], 0, name="mado")


def tape(c, size, rot=(0, 0, 0)):
    return box(c, size, C["tape"], 0, rot, name="tape")


def shell(k, wall, edge, holes, seed):
    """3棟に共通の骨組み：正面の壁、下の塗り残し、横板、屋上、後ろの骨"""
    rnd = random.Random(seed)
    ply, wood, dark = C["ply"], C["wood"], C["dark"]
    jag = [((W - .008) * (1 - i / 6), .33 + (rnd.random() * .09 if i % 2 else -rnd.random() * .06)) for i in range(13)]
    w = prism([(.008 - W, 1.70), (W - .008, 1.70)] + jag, .08, wall, (0, -.50, 0), name="kabe")
    cut(w, *[prism(p, .3, edge, (0, -.5, 0)) for p in holes])
    # 下は塗っていないベニヤ。下書きの線と継ぎ目
    for x in (-.45, .45):
        box((x, -.495, .215), (.896, .06, .43), ply, .004)
    for z in (.10, .20):
        box((-.12, -.5255, z), (1.0, .003, .007), dark, 0)
    for i in range(5):
        box((-.55 + i * .2, -.5255, .15 if i % 2 else .245), (.007, .003, .10 if i % 2 else .09), dark, 0)
    tape((0, -.5265, .16), (.055, .005, .26), (0, 3, 0))
    tape((.62, -.5265, .30), (.20, .005, .05), (0, -24, 0))
    tape((.62, -.5275, .30), (.20, .005, .05), (0, 38, 0))
    # 横：ベニヤ。前の方だけ塗ってある
    for s in (-1, 1):
        box((s * .879, -.04, .85), (.024, .92, 1.70), ply, 0)
        n = 9
        e = [(-.17 + (.05 if i % 2 else -.05) + rnd.random() * .05, 1.69 - 1.33 * i / n) for i in range(n + 1)]
        q = prism([(-.541, .34), (-.541, 1.69)] + e, .012, wall, (s * .887, 0, 0), (0, 0, 90), name="nuri")
        for y, z in ((.02, .5), (.02, 1.2), (.36, .3), (.36, 1.45)):
            lathe([(.012, 0), (.008, .004)], C["iron"], 4, (s * .8905, y, z), (0, 90 * s, 0))
        line((s * .8955, .22, .16), (s * .8955, .22, 1.60), (.006, .008), dark, up=(0, 1, 0))       # 板の継ぎ目
        tape((s * .8925, .22, 1.02), (.006, .17, .055), (4 * s, 0, 0))
        tape((s * .8925, .22, .42), (.006, .15, .055), (-7 * s, 0, 0))
    # 屋上：同じ高さの板を敷く（上の面は z=1.75 ちょうど）
    xs, ys = [-.835, -.42, 0, .42, .835], [-.50, -.13, .24, .60]
    for i in range(4):
        for j in range(3):
            m = ply if (i, j) == (3, 2) else C["roof" if (i + j) % 2 else "roof2"]
            box(((xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2, 1.72), (xs[i + 1] - xs[i], ys[j + 1] - ys[j], .06), m, .004, name="yuka")
    for s in (-1, 1):
        box((s * .8675, .05, 1.72), (.065, 1.10, .06), edge, .004, name="kasagi")
    # 後ろ：板と角材の骨、筋かい、重し
    box((0, .41, .86), (1.74, .02, 1.70), ply, 0)
    for z in (.62, 1.18):
        box((0, .4225, z), (1.66, .006, .008), dark, 0)
    for x in (-.865, -.29, .29, .865):
        box((x, .555, .845), (.07, .07, 1.69), wood, 0)
    for x in (-.5775, 0, .5775):
        for z in (.03, 1.655):
            box((x, .51, z), (.515, .18, .06), wood, .005)
    s = 1 if k != "b" else -1
    line((s * -.83, .505, .10), (s * -.33, .505, 1.58), (.06, .035), wood)
    line((s * .83, .505, .10), (s * .33, .505, 1.58), (.06, .035), wood)
    for a in (-1, 1):
        for z, d in ((.18, .80), (1.50, .357)):
            lathe([(.014, 0), (.011, .010)], C["iron"], 6, (a * d, .521, z), (-90, 0, 0))
        tape((a * .29, .592, 1.60 if a > 0 else .55), (.085, .006, .06), (0, 5 * a, 0))
        tape((a * .29, .592, .95), (.084, .006, .05), (0, -6 * a, 0))
    for n, (x, z, r) in enumerate(((-.10, .125, 3), (.115, .125, -5), (.0, .228, 6), (-.60 * s, .125, -3))[:4 if k == "c" else 3]):
        fukuro(x, z, r)


def fukuro(x, z, r):
    """重しの土のう：口をしばった、つぶれた袋"""
    b = ball((x, .505, z), .1, C["white"], 2, (1.18, .78, .68), (0, r, 0))
    for v in b.data.vertices:
        v.co.z = max(v.co.z, z - .068)
    box((x, .505, z), (.026, .165, .145), C["dark"], .004, (0, r, 0))
    lathe([(.012, 0), (.026, .035)], C["white"], 6, (x + .105, .505, z + r * -.002), (0, 80, 0))


def ring(c, r, w, m, n=16, k=4):
    """正面を向いた輪"""
    p = [V((c[0] + r * math.cos(2 * math.pi * i / n), c[1], c[2] + r * math.sin(2 * math.pi * i / n))) for i in range(n)]
    bm = bmesh.new()
    rs = []
    for i, q in enumerate(p):
        d = (q - V(c)).normalized()
        rs.append([bm.verts.new(q + d * w * math.cos(2 * math.pi * (j + .5) / k) + V((0, 1, 0)) * w * math.sin(2 * math.pi * (j + .5) / k)) for j in range(k)])
    for i in range(n):
        for j in range(k):
            a, b = rs[i], rs[(i + 1) % n]
            bm.faces.new((a[j], a[(j + 1) % k], b[(j + 1) % k], b[j]))
    return obj(bm, m, "ring")


def cage(c, r, m, bulge, spokes=12, rings=(1, .66), w=.0055):
    """扇風機の前かご。真ん中がふくらむ"""
    x, y, z = c
    for q in rings:
        ring((x, y - bulge * (1 - q * q), z), r * q, w * (1.6 if q == 1 else 1), m, 16, 3)
    for i in range(spokes):
        a = 2 * math.pi * i / spokes
        tube([(x + r * q * math.cos(a), y - bulge * (1 - q * q), z + r * q * math.sin(a)) for q in (1, .66, .2)], w * .8, m, 3)
    lathe([(r * .27, 0), (r * .27, .008), (r * .2, .014)], m, 10, (x, y - bulge * .93, z), (90, 0, 0))


def blades(c, r, m, n=4):
    x, y, z = c
    for i in range(n):
        a = 360 / n * i + 20
        o = prism([(.0, -.02), (r * .5, -.06 * r / .15), (r, -.045 * r / .15), (r * .97, .05 * r / .15), (r * .4, .035)], .008, m, name="hane")
        move(o, rot=(16, 0, 0))
        move(o, loc=c, rot=(0, a, 0))
    lathe([(r * .24, 0), (r * .2, .03)], m, 8, (x, y + .012, z), (90, 0, 0))


def build_a():
    colors(dict(ply="#DDBB7E", wood="#B07E48", tape="#CDD3D2", dark="#2D303C", iron="#7C8791", white="#E6DABD", mado="#F6D27A",
                brick="#B9523C", brick2="#9A3F33", roof="#8C8F86", roof2="#7B7F79", mortar="#D9A183"))
    st, r = C["white"], .25
    zc = ZH - r
    shell("a", C["mortar"], st, [arch(s * CX, r, ZS, zc) for s in (-1, 1)] + [disc(0, 1.16, .165, 16)], 3)

    def hole(z0, z1):
        out = []
        for s in (-1, 1):
            q, t = .285, max(z0, zc)
            if z1 > ZS - .06 and t < zc + q:
                h = q if z0 < zc else math.sqrt(max(0, q * q - (z0 - zc) ** 2))
                out.append((s * CX - h, s * CX + h))
        d = max(z0 - 1.16, 1.16 - z1, 0)
        if d < .19:
            h = math.sqrt(.19 ** 2 - d * d)
            out.append((-h, h))
        return out
    R = rows(.42, 1.62, 12)
    blocks("renga", R, .225, .013, -W, W, hole, front, [C["brick"], C["brick2"]], seed=4, skip=((0, 1), (0, 2), (0, 5), (1, 5), (0, 7), (0, 8)))
    for s in (-1, 1):
        blocks("renga_yoko", R, .225, .013, -.544, -.25 - .02 * s, none, side(s), [C["brick"], C["brick2"]], seed=6 + s, skip=((0, 1), (1, 1), (5, 1), (8, 1)))
    # 軒：笠木の帯と、歯のような持ち送り
    box((0, -.55, 1.72), (1.80, .10, .06), st, .005)
    box((0, -.555, 1.675), (1.80, .06, .035), st, .004)
    for i in range(9):
        box((-.8 + i * .2, -.558, 1.632), (.085, .05, .055), st, 0)
    panes([(s * CX, ZS, ZH, r) for s in (-1, 1)], st)
    for s in (-1, 1):
        x = s * CX
        # まわりの石：輪石を1つずつ。かなめ石は大きく
        for i in range(7):
            a0, a1 = [math.pi * (i + q) / 7 for q in (.04, .96)]
            r1 = .335 if i != 3 else .365
            p = [(r * math.cos(a0), r * math.sin(a0)), (r1 * math.cos(a0), r1 * math.sin(a0)), (r1 * math.cos(a1), r1 * math.sin(a1)), (r * math.cos(a1), r * math.sin(a1))]
            prism(p, .05 if i != 3 else .07, st, (x, -.535, zc), bevel=.006 if i == 3 else 0)
        for t in (-1, 1):
            for z0, z1 in ((ZS, .975), (.985, 1.12), (1.13, zc)):
                w = .075 if z0 != .985 else .05
                box((x + t * (r + w / 2), -.535, (z0 + z1) / 2), (w, .05, z1 - z0), st, .004)
        box((x, -.555, ZS - .025), (.68, .10, .05), st, .007)
        for t in (-1, 1):
            box((x + t * .24, -.565, ZS - .075), (.06, .055, .055), st, .006, taper=(1.2, 1.2))
        box((x, -.497, (ZS + ZH) / 2), (.028, .022, ZH - ZS), st, 0)
        box((x, -.497, zc - .02), (.50, .024, .034), st, 0)
    pot(-CX - .01, ZS + .002, "leaf")
    sil(CAT, CX + .115, ZS + .002, 1.15)
    sil([(.0, .0), (.0, .02), (-.10, .02), (-.135, .05), (-.13, .10), (-.15, .10), (-.158, .045), (-.11, .0)], CX + .05, ZS + .002, 1.0)
    curtain(CX, r, ZS, ZH, -1)
    # 換気扇 = 扇風機の前かご
    ring((0, -.545, 1.16), .182, .024, st, 16, 4)
    lathe([(.18, 0), (.18, .01)], C["dark"], 12, (0, -.47, 1.16), (90, 0, 0))
    blades((0, -.525, 1.16), .135, C["tape"])
    lathe([(.018, 0), (.018, .07)], C["iron"], 6, (0, -.47, 1.16), (90, 0, 0))
    cage((0, -.565, 1.16), .165, C["iron"], .055)
    for a in (45, 135, 225, 315):
        q = math.radians(a)
        box((.176 * math.cos(q), -.574, 1.16 + .176 * math.sin(q)), (.075, .006, .03), C["tape"], 0, (0, -a, 0))
    # 後ろ：扇風機の胴と首が、そのまま突き出している
    lathe([(.085, 0), (.085, .07), (.05, .11)], C["white"], 10, (0, .415, 1.16), (-90, 0, 0))
    soft(tube(curve([(0, .47, 1.10), (0, .48, .95), (0, .50, .80)], 3), .02, C["white"], 6))
    box((0, .50, .80), (.52, .05, .06), C["wood"], .004)
    tape((0, .5275, .80), (.07, .008, .085))
    soft(tube(curve([(.05, .50, 1.12), (.14, .49, 1.02), (.10, .48, .90), (.20, .50, .72), (.255, .53, .60)], 3), .008, C["dark"], 5))
    # 手すり壁
    box((0, .5635, 1.95), (1.80, .059, .41), C["mortar"], 0)
    blocks("tesuri", rows(1.75, 2.14, 3), .26, .013, -W, W, none, lambda u, z, d: (u, .533 - d, z), [C["brick"], C["brick2"]], seed=9, skip=((1, 5),))
    for x in (-.45, .45):
        box((x, .56, 2.17), (.90, .08, .06), st, 0)
    # 手すり壁の後ろは、発泡の裏板を角材でとめただけ
    box((0, .595, 1.95), (1.70, .008, .34), C["ply"], 0)
    for x in (-.5, .1, .62):
        tape((x, .5975, 2.05), (.06, .004, .16), (0, x * 20, 0))


def build_b():
    colors(dict(ply="#DDBB7E", wood="#B07E48", tape="#4FA98A", dark="#2D303C", iron="#6F7A82", white="#EEE4CC", mado="#F6D27A",
                conc="#8FA08F", conc2="#758678", roof="#A3A79B", red="#CF4F41"))
    C["roof2"] = C["conc2"]
    hw = .25
    shell("b", C["conc2"], C["conc2"], [rect(s * CX, hw, ZS, ZH) for s in (-1, 1)], 8)

    def hole(z0, z1):
        return [(s * CX - hw - .02, s * CX + hw + .02) for s in (-1, 1)] if z1 > ZS + .02 and z0 < ZH - .02 else []
    # 型枠の跡のある、大きなコンクリートの面
    R = [(.41, .80), (.80, 1.17), (1.17, 1.54), (1.54, 1.64)]
    blocks("conc", R, .60, .012, -W, W, hole, front, [C["conc"]], 0, .008)
    for s in (-1, 1):
        blocks("conc_yoko", R, .34, .012, -.544, -.204, none, side(s), [C["conc"]], 0)
    for x, z in [(x, z) for x in (-.82, -.38, -.22, .22, .38, .82) for z in (.50, .70)] + [(s * .85, z) for s in (-1, 1) for z in (.90, 1.07, 1.27, 1.44)] + [(-.2, 1.27), (.2, 1.44), (-.2, 1.44), (.2, 1.27)]:
        lathe([(.013, 0), (.013, .003)], C["dark"], 5, (x, -.5465, z), (90, 0, 0))
    # 雨だれと、ひびを埋めた跡
    for x, z, l in ((-.71, .77, .17), (-.62, .77, .10), (.36, .77, .13), (.70, .77, .20), (-.12, 1.62, .15), (.10, 1.62, .09), (.86, 1.62, .13), (-.87, 1.62, .20)):
        prism([(-.016, 0), (.016, 0), (.009, -l), (-.007, -l * .9)], .006, C["conc2"], (x, -.549, z))
    pts = [(-.17, 1.40), (-.10, 1.33), (-.13, 1.25), (-.05, 1.16), (-.06, 1.08)]
    for p, q in zip(pts, pts[1:]):
        line((p[0], -.549, p[1]), (q[0], -.549, q[1]), (.018, .007), C["conc2"])
    # 軒：厚いひさしの帯と、水切り
    box((0, -.55, 1.715), (1.80, .10, .07), C["conc"], .006)
    box((0, -.555, 1.66), (1.80, .05, .045), C["conc2"], .004)
    panes([(s * CX, ZS, ZH, hw) for s in (-1, 1)], None)
    for s in (-1, 1):
        x = s * CX
        for t in (-1, 1):
            box((x + t * (hw + .005), -.53, (ZS + ZH) / 2), (.045, .055, ZH - ZS + .05), C["iron"], .004)
            box((x + t * hw / 2 - t * .004, -.497, ZS + .02), (hw, .022, .035), C["iron"], 0)
        box((x, -.53, ZH + .01), (.55, .055, .04), C["iron"], .004)
        box((x + .012, -.497, (ZS + ZH) / 2), (.034, .026, ZH - ZS), C["iron"], 0)           # 引き違いの、まん中の枠
        box((x, -.555, ZS - .025), (.62, .09, .05), C["conc"], .006)
        # しまの日よけ：上は壁、前はたれ
        n, aw = 6, .60
        for i in range(n):
            a = x - aw / 2 + aw * i / n
            m = C["red"] if i % 2 == 0 else C["white"]
            b = a + aw / n
            loft([[(q, -.542, 1.615), (q, -.542, 1.590), (q, -.695, 1.475), (q, -.715, 1.490)] for q in (a, b)], m, name="hiyoke")
            prism([(a, 1.489), (a, 1.43), (a + .025, 1.408), (b - .025, 1.408), (b, 1.43), (b, 1.489)], .012, m, (0, -.709, 0))
        for t in (-1, 1):
            line((x + t * .285, -.54, 1.40), (x + t * .285, -.70, 1.472), (.012, .012), C["iron"], up=(1, 0, 0))
    # 左の窓：途中まで上げたブラインドと鉢。右の窓：カーテンと、つり下げの明かり
    for i in range(5):
        box((-CX, -.480, ZH - .035 - i * .046), (.485, .012, .027), C["dark"], 0, (0, 0 if i < 4 else 3, 0))
    line((-CX + .19, -.480, ZH), (-CX + .19, -.480, ZS + .14), (.008, .008), C["dark"])
    pot(-CX - .11, ZS + .035, "cactus")
    curtain(CX, hw, ZS, ZH, 1)
    curtain(CX, hw, ZS, ZH, -1)
    line((CX - .05, -.480, ZH), (CX - .05, -.480, 1.30), (.010, .008), C["dark"])
    sil([(-.025, .09), (.025, .09), (.10, 0), (-.10, 0)], CX - .05, 1.22)
    sil([(-.07, 0), (.07, 0), (.095, .05), (.075, .12), (.03, .145), (.015, .175), (-.015, .175), (-.03, .145), (-.07, .125), (-.13, .15), (-.14, .13), (-.09, .06)], CX - .05, ZS + .035, .9)
    ring((CX - .03, -.4785, ZS + .145), .075, .009, C["dark"], 10, 4)          # やかんの取っ手
    # 室外機 = 段ボール箱に、ざる
    z, y = .73, -.610
    bx = box((0, y, z), (.40, .14, .30), C["white"], .008)
    paint(bx, C["wood"], lambda c, n: n.y > .5 or abs(n.x) > .5)
    for t in (-1, 1):
        line((t * .15, -.54, .566), (t * .15, -.70, .566), (.03, .03), C["iron"], up=(0, 0, 1))
        line((t * .15, -.545, .47), (t * .15, -.68, .56), (.018, .018), C["iron"], up=(1, 0, 0))
        tape((t * .198, y - .02, z + .10), (.010, .12, .045))
    zx, zz = -.05, .735
    g = C["tape"]
    for r, yy in ((.125, -.686), (.10, -.700), (.068, -.708)):           # ざる：ふちと、編んだ輪
        ring((zx, yy, zz), r, .011 if r == .125 else .0065, g, 14, 3)
    lathe([(.120, 0), (.120, .004)], C["dark"], 14, (zx, -.679, zz), (90, 0, 0))
    for i in range(14):
        a = 2 * math.pi * i / 14
        tube([(zx + r * math.cos(a), yy, zz + r * math.sin(a)) for r, yy in ((.125, -.686), (.10, -.700), (.03, -.712))], .0045, g, 3)
    lathe([(.036, 0), (.03, .008)], g, 8, (zx, -.709, zz), (90, 0, 0))
    for t in (-1, 1):
        ring((zx + t * .140, -.686, zz), .018, .006, g, 8)                # ざるの持ち手
    for i in range(4):
        box((.150, -.6815, .66 + i * .045), (.06, .006, .014), C["dark"], 0)
    soft(tube(curve([(.12, -.60, .87), (.12, -.60, .96), (.05, -.57, 1.03), (.05, -.566, 1.20), (.05, -.566, 1.45), (.05, -.560, 1.66)], 3), .02, C["white"], 6))
    for zz in (1.12, 1.36, 1.56):
        box((.05, -.565, zz), (.075, .055, .03), C["iron"], .003)
    # 後ろ：管の残りを、巻いて引っかけてある
    for q in (0, .022):
        ring((-.58, .445 + q, 1.05), .11 - q, .016, C["white"], 12, 3)
    lathe([(.012, 0), (.012, .10)], C["iron"], 6, (-.58, .415, 1.145), (-90, 0, 0))
    # 細い鉄のさく
    ir = C["iron"]
    for z in (1.83, 2.187):
        box((0, .56, z), (1.80, .026, .026), ir, .003)
    for i in range(13):
        x = -.882 + i * .147
        w = .036 if i % 6 == 0 else .016
        box((x, .56, 1.965), (w, w, .45), ir, 0)
        if i % 6 == 0:
            box((max(-.865, min(.865, x)), .56, 1.756), (.07, .07, .014), ir, 0)
        elif i % 2 == 1:
            ring((x + (.0735 if i < 12 else 0), .56, 2.10), .045, .007, ir, 8, 3)
            line((x + .0735, .56, 2.14), (x + .0735, .56, 2.18), (.012, .012), ir)
    tape((-.441, .56, 1.98), (.03, .03, .07))


def build_c():
    colors(dict(ply="#DDBB7E", wood="#B07E48", tape="#CDD3D2", dark="#23253A", iron="#8593A6", mado="#F6D27A", kanban="#F58FA3",
                tile="#34508F", tile2="#4870B4", roof="#7D8798", yellow="#EDB93F", white="#ECE6D6"))
    C["roof2"] = C["iron"]
    hw = .25
    shell("c", C["iron"], C["dark"], [rect(s * CX, hw, ZS, ZH) for s in (-1, 1)], 12)

    def hole(z0, z1):
        return [(s * CX - hw - .02, s * CX + hw + .02) for s in (-1, 1)] if z1 > ZS + .02 and z0 < ZH - .02 else []
    R = rows(.40, 1.60, 9)
    blocks("tile", R, .15, .011, -W, W, hole, front, [C["tile"], C["tile2"]], 0, seed=21, skip=((0, 2), (0, 3), (0, 8), (1, 8), (0, 10), (6, 11)))
    for s in (-1, 1):
        blocks("tile_yoko", R, .15, .011, -.544, -.244, none, side(s), [C["tile"], C["tile2"]], 0, seed=30 + s, skip=((0, 1), (1, 1), (5, 1)))
    # 軒：黄色い線の入った、二段の帯
    box((0, -.55, 1.72), (1.80, .10, .06), C["dark"], .006)
    box((0, -.560, 1.675), (1.80, .06, .032), C["yellow"], .004)
    box((0, -.550, 1.63), (1.80, .05, .06), C["dark"], .005)
    panes([(s * CX, ZS, ZH, hw) for s in (-1, 1)], None)
    wh = C["white"]
    for s in (-1, 1):
        x = s * CX
        for t in (-1, 1):
            box((x + t * (hw + .012), -.535, (ZS + ZH) / 2), (.05, .06, ZH - ZS + .07), wh, 0)
        box((x, -.535, ZH + .012), (.574, .06, .05), wh, .006)
        box((x, -.56, ZS - .025), (.62, .10, .05), wh, .007)
        box((x, -.497, 1.30), (.50, .024, .03), wh, 0)
        box((x, -.497, 1.41), (.028, .022, .21), wh, 0)
    # 左の窓：ブラインドを、ねこが下からのぞく。右の窓：カーテンと鉢
    for i in range(9):
        k = i - 5
        box((-CX, -.480, ZH - .035 - i * .046), (.485, .012, .027), C["dark"], 0, (0, k * 2.0 if k > 0 else 0, 0))
    sil(CAT, -CX + .10, ZS + .002, .95)
    curtain(CX, hw, ZS, ZH, -1)
    pot(CX + .10, ZS + .002, "leaf")
    # 縦長の看板：箱の面だけ kanban。絵は湯気の立つカップと、波と、矢印
    kx, kz = 0, 1.16
    box((kx, -.610, kz), (.30, .13, .80), C["dark"], .010)
    box((kx, -.678, kz), (.252, .012, .752), C["kanban"], 0, name="kanban")
    for z in (.88, 1.44):
        box((kx, -.55, z), (.36, .05, .04), C["iron"], .004)
    y = -.686
    sg = lambda p, m, x=0, z=0: prism([(kx + x + a, z + b) for a, b in p], .008, m, (0, y, 0))        # noqa: E731
    dk = C["dark"]
    sg([(-.07, .10), (.07, .10), (.055, .015), (.03, 0), (-.03, 0), (-.055, .015)], dk, -.012, 1.16)
    sg([(-.085, 0), (.085, 0), (.06, -.018), (-.06, -.018)], dk, -.012, 1.152)
    ring((kx + .062, y, 1.215), .026, .009, dk, 8)
    for x in (-.045, -.012, .021):
        p = [(x + .010 * math.sin(i * 1.5), 1.28 + i * .022) for i in range(6)]
        sg([(a - .006, b) for a, b in p] + [(a + .006, b) for a, b in reversed(p)], wh)
    sg([(math.sin(math.pi * i / 5) * (.045 if i % 2 == 0 else .02), math.cos(math.pi * i / 5) * (.045 if i % 2 == 0 else .02)) for i in range(10)], C["yellow"], 0, 1.465)
    for j, m in ((0, wh), (1, dk)):
        p = [(-.10 + i * .025, 1.075 - j * .045 + (.012 if i % 2 else -.012)) for i in range(9)]
        sg([(a, b + .009) for a, b in p] + [(a, b - .009) for a, b in reversed(p)], m)
    sg([(-.022, .13), (.022, .13), (.022, .065), (.06, .065), (0, 0), (-.06, .065), (-.022, .065)], dk, 0, .82)
    # 室外機 = 洗面器。右の窓の下
    z, y0, bx = .625, -.62, CX
    b = box((bx, y0, z), (.44, .14, .26), wh, .008)
    paint(b, C["wood"], lambda c, n: n.y > .5 or abs(n.x) > .5)
    for t in (-1, 1):
        line((bx + t * .16, -.54, .485), (bx + t * .16, -.69, .485), (.03, .03), C["iron"], up=(0, 0, 1))
        tape((bx + t * .218, y0 - .01, z + .07), (.010, .12, .045))
    cx = bx - .07
    ye = C["yellow"]
    lathe([(.082, .0), (.108, -.024), (.120, -.024), (.120, -.030), (.102, -.030), (.078, -.006)][::1], ye, 14, (cx, -.684, z), (-90, 0, 0), name="senmenki")
    lathe([(.084, 0), (.084, .003)], C["dark"], 14, (cx, -.688, z), (90, 0, 0))
    blades((cx, -.700, z), .072, ye)
    for a in (0, 60, 120):
        q = math.radians(a)
        line((cx - .118 * math.cos(q), -.7135, z - .118 * math.sin(q)), (cx + .118 * math.cos(q), -.7135, z + .118 * math.sin(q)), (.008, .006), C["iron"])
    for i in range(4):
        box((bx + .135, -.6915, z - .07 + i * .045), (.09, .006, .015), C["dark"], 0)
    # 看板の電気：箱の裏から板をつき抜けて、後ろの延長コードへ
    box((0, .50, 1.05), (.52, .05, .06), C["wood"], .004)
    box((0, .54, 1.05), (.20, .04, .055), wh, .005)
    for x in (-.055, .0, .055):
        box((x, .562, 1.05), (.022, .006, .03), C["dark"], 0)
    tape((-.05, .5345, 1.05), (.03, .058, .064))
    soft(tube(curve([(.09, .54, 1.05), (.16, .54, .98), (.13, .49, .80), (.20, .50, .60), (.10, .47, .45), (.12, .415, .36)], 4), .009, ye, 5))
    box((.03, .576, 1.05), (.05, .035 * .8, .035), C["dark"], .003)
    # 鉄のさくと物干しひも
    ir = C["iron"]
    for x in (-.88, 0, .88):
        box((x, .565, 1.975), (.036, .036, .45), ir, .003)
        box((max(-.865, min(.865, x)), .56, 1.756), (.07, .07, .014), ir, 0)
    for z in (1.86, 1.96):
        box((0, .572, z), (1.80, .018, .018), ir, 0)
    for i in range(1, 10):
        if i != 5:
            box((-.88 + i * .176, .572, 1.86), (.012, .012, .20), ir, 0)
    f = lambda x: 2.165 - .035 * (1 - ((abs(x) - .44) / .44) ** 2)                                     # noqa: E731
    xs = [-.88, -.75, -.6, -.44, -.28, -.13, 0, .13, .28, .44, .6, .75, .88]
    tube([(x, .546, f(x)) for x in xs], .006, wh, 5)
    for x in (-.88, 0, .88):
        box((x, .553, 2.165), (.0395, .062, .022), wh, 0)                  # 結び目
    cl = [(-.70, 0), (-.52, 0), (-.18, 1), (.17, 0), (.33, 0), (.50, 1), (.72, 1)]
    for x, k in cl:
        for t in (-1, 1):
            line((x + t * .010, .546, f(x) + .024), (x - t * .003, .546, f(x) - .034), (.011, .020), ye if k else ir)
    prism([(-.73, f(-.73) - .012), (-.49, f(-.49) - .012), (-.485, 1.90), (-.55, 1.885), (-.62, 1.90), (-.735, 1.885)], .008, wh, (0, .546, 0), name="tenugui")
    prism([(-.732, 1.945), (-.487, 1.945), (-.487, 1.965), (-.732, 1.965)], .011, C["tile2"], (0, .546, 0))
    # 靴下のかたほう
    prism([(.14, f(.17) - .010), (.20, f(.17) - .010), (.20, 1.99), (.255, 1.965), (.25, 1.93), (.165, 1.93), (.14, 1.96)], .010, C["kanban"] if 0 else ye, (0, .546, 0))
    prism([(.30, f(.33) - .010), (.36, f(.33) - .010), (.36, 1.99), (.415, 1.965), (.41, 1.93), (.325, 1.93), (.30, 1.96)], .010, ye, (0, .546, 0))


def check(name):
    P = [v.co for o in bpy.context.scene.objects if o.type == "MESH" for v in o.data.vertices]
    lo, hi = [min(p[i] for p in P) for i in range(3)], [max(p[i] for p in P) for i in range(3)]
    print("RANGE", name, [round(q, 4) for q in lo], [round(q, 4) for q in hi], "屋上の上に出る最小の y", round(min(p.y for p in P if p.z > TOP + .0005), 4))
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            for v in o.data.vertices:
                p = v.co
                bad = abs(p.x) > W + .0005 or p.y < -.7205 or p.y > .6005 or p.z < -.0005 or p.z > 2.2005 or (p.z > TOP + .0005 and p.y < .5195)
                if bad:
                    print("はみ出し", o.name, [round(q, 3) for q in p])
                    break


a = sys.argv[sys.argv.index("--") + 1:] or ["a", "b", "c"]
for k in a:
    start()
    C.clear()
    globals()["build_" + k]()
    check(k)
    save(HERE, "biru_" + k)
