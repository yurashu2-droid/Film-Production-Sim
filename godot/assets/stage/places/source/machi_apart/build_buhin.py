"""街の建物の共通の部品（machi_apart・machi_zakkyo・machi_kanban に同じ物を置く）。
座標は「はしからはしまで」で書く。物は全部 L に入り、with At(...) の中で作った物は、まとめて回して置ける。"""
import math, os, random, sys
sys.dont_write_bytecode = True
for d_ in ("../dougu", "../../dougu"):
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), d_))
from kit import *
import kit
import bmesh, bpy
from mathutils import Vector as V

C, ALL = {}, []


def colors(**kw):
    start()
    for k, v in dict(mado_kurai="#2F4766", shiro="#EDE9DC", kuro="#3B4047", **kw).items():
        C[k] = mat(k, v, rough=.25 if k == "mado_kurai" else .8)
    C["hi"] = mat("hi", "#FFD98A", emit=1.2)


def keep(o):
    ALL.append(o)
    return o


class At:
    """中で作った物を、原点のまわりに回して（z → 度）loc へ置く。90 で +X の横の面、-90 で -X の横の面、180 で裏。"""
    def __init__(s, loc, z=0, rot=None):
        s.loc, s.rot = loc, rot or (0, 0, z)

    def __enter__(s):
        s.n = len(ALL)

    def __exit__(s, *a):
        for o in ALL[s.n:]:
            move(o, s.loc, s.rot)


def B(x0, x1, y0, y1, z0, z1, c, bv=0, name="box"):
    return keep(box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), C[c], bv, name=name))


def P(poly, y0, y1, c, name="ita"):
    """正面から見た形 (x, z) を、y0..y1 の厚みに。"""
    return keep(prism(poly, y1 - y0, C[c], (0, (y0 + y1) / 2, 0), name=name))


def S(poly, x0, x1, c, name="yoko"):
    """横から見た形 (y, z) を、x0..x1 の長さに。"""
    return keep(prism(poly, x1 - x0, C[c], ((x0 + x1) / 2, 0, 0), (0, 0, 90), name=name))


def T(pts, r, c, n=6, name="kuda"):
    return keep(tube(pts, r, C[c], n, name))


def bar(p, q, w, h, c, name="bou"):
    """2点をつなぐ角棒。w は横幅、h は縦の太さ。"""
    p, q = V(p), V(q)
    t = (q - p).normalized()
    s = t.cross(V((0, 0, 1)))
    s = V((1, 0, 0)) if s.length < .01 else s.normalized()
    u = s.cross(t)
    return keep(loft([[a + s * w / 2 * i + u * h / 2 * j for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a in (p, q)], C[c], name=name))


def slab(pts, th, c, name="yane"):
    return keep(loft([[(x, y, z + d) for x, y, z in pts] for d in (0, th)], C[c], name=name))


def arc(cx, cz, rx, rz, a0, a1, k=8):
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / k)), cz + rz * math.sin(math.radians(a0 + (a1 - a0) * i / k))) for i in range(k + 1)]


def disc(x, z, r, y0, y1, c, k=10, name="maru"):
    return P(arc(x, z, r, r, 360 / k / 2, 360 + 360 / k / 2, k)[:-1], y0, y1, c, name)


def knob(p, n, r, h, c, k=6, r2=None):
    """向き n へ出っぱる、短い丸い台。"""
    q = V((0, 0, 1)).rotation_difference(V(n).normalized())
    o = lathe([(r, -h * .5), (r2 or r, h)], C[c], k, name="ibo")
    o.data.transform(q.to_matrix().to_4x4())
    return keep(move(o, p))


def skin(x0, x1, z0, z1, y, t, holes, c):
    """正面の皮（厚み t）。holes=(x0,x1,z0,z1) を抜いた1枚の板。"""
    xs = sorted({x0, x1, *[h[0] for h in holes], *[h[1] for h in holes]})
    zs = sorted({z0, z1, *[h[2] for h in holes], *[h[3] for h in holes]})
    bm, vs, fs = bmesh.new(), {}, []

    def g(i, j):
        if (i, j) not in vs:
            vs[i, j] = bm.verts.new((xs[i], y, zs[j]))
        return vs[i, j]

    for i in range(len(xs) - 1):
        for j in range(len(zs) - 1):
            a, b = (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
            if not any(h[0] < a < h[1] and h[2] < b < h[3] for h in holes):
                fs.append(bm.faces.new((g(i, j), g(i + 1, j), g(i + 1, j + 1), g(i, j + 1))))
    r = bmesh.ops.extrude_face_region(bm, geom=fs)
    bmesh.ops.translate(bm, vec=(0, t, 0), verts=[q for q in r["geom"] if isinstance(q, bmesh.types.BMVert)])
    bmesh.ops.dissolve_limit(bm, angle_limit=.01, verts=bm.verts, edges=bm.edges)
    return keep(obj(bm, C[c], "kawa"))


def frame(x0, x1, z0, z1, y, c="shiro", w=.11, d=.09, sill=True, top=True):
    """穴のふちの枠。y は壁の面。外へ d 出て、壁へ 2 cm 食いこむ。"""
    e = .02
    if top:
        B(x0 - w, x1 + w, y - d - .02, y + e, z1, z1 + w, c)
    B(x0 - w, x0, y - d, y + e, z0 - .01, z1 + .01, c)
    B(x1, x1 + w, y - d, y + e, z0 - .01, z1 + .01, c)
    if sill:
        B(x0 - w - .05, x1 + w + .05, y - d - .08, y + e, z0 - .12, z0, c)


def glass(x0, x1, z0, z1, y, t, c="mado_kurai", v=1, h=0, bars="shiro", cur=None, w=.07):
    """穴の奥（壁の面 y、深さ t）のガラスと桟。v・h は縦・横の桟の数。cur は片寄せのカーテン（-で左、+で右、幅の割合）。"""
    k = y + t
    B(x0 - .01, x1 + .01, k - .04, k + .02, z0 - .01, z1 + .01, c, name="garasu_")
    for i in range(v):
        x = x0 + (x1 - x0) * (i + 1) / (v + 1)
        B(x - w / 2, x + w / 2, k - .11, k - .03, z0 - .01, z1 + .01, bars)
    for i in range(h):
        z = z0 + (z1 - z0) * (i + 1) / (h + 1)
        B(x0 - .01, x1 + .01, k - .1, k - .03, z - w / 2, z + w / 2, bars)
    if cur:
        a = (x1 - x0) * abs(cur)
        q0, q1 = (x0, x0 + a) if cur < 0 else (x1 - a, x1)
        B(q0 - .01 if cur < 0 else q0, q1 if cur < 0 else q1 + .01, k - .058, k - .03, z0 + .05, z1 + .01, "shiro")


def hood(x0, x1, z, y, c="tile", d=.5, drop=.18, th=.07):
    """窓や戸の上の小さなひさし。壁の面 y から d 出る。両はしに三角の腕。"""
    slab([(x0, y + .02, z), (x1, y + .02, z), (x1, y - d, z - drop), (x0, y - d, z - drop)], th, c, "hisashi")
    for x in (x0 + .06, x1 - .12):
        S([(y + .02, z - .34), (y + .02, z + .02), (y - d * .8, z - drop * .8 + .02)], x, x + .06, c)


def rail(x0, x1, y, z0, z1, step=.4, c="kuro", mid=True):
    B(x0, x1, y - .045, y + .045, z1 - .08, z1, c)
    if mid:
        B(x0, x1, y - .03, y + .03, z0 + .1, z0 + .16, c)
    n = max(round((x1 - x0) / step), 1)
    for i in range(n + 1):
        x = x0 + (x1 - x0 - .06) * i / n
        B(x, x + .06, y - .025, y + .025, z0 - .02, z1 - .07, c)


def flatwin(x, z, w, h, c="shiro", v=1, g="mado_kurai", hd=None, cur=None, k=1.0):
    """横・裏の面の窓（面は y = 0、-Y が外）。枠を外へ 0.14 出し、ガラスは 2 cm。k は出っぱりの倍率。"""
    x0, x1, z0, z1 = x - w / 2, x + w / 2, z - h / 2, z + h / 2
    B(x0 - .1, x1 + .1, -.16 * k, .02, z1, z1 + .11, c)
    B(x0 - .1, x0, -.14 * k, .02, z0 - .01, z1 + .01, c)
    B(x1, x1 + .1, -.14 * k, .02, z0 - .01, z1 + .01, c)
    B(x0 - .16, x1 + .16, -.22 * k, .02, z0 - .12, z0, c)
    B(x0 - .01, x1 + .01, -.03, .02, z0 - .01, z1 + .01, g)
    for i in range(v):
        q = x0 + (x1 - x0) * (i + 1) / (v + 1)
        B(q - .035, q + .035, -.1 * k, -.02, z0 - .01, z1 + .01, c)
    if cur:
        a = w * abs(cur)
        q0, q1 = (x0 - .01, x0 + a) if cur < 0 else (x1 - a, x1 + .01)
        B(q0, q1, -.05, -.02, z0 + .04, z1 + .01, "shiro")
    if hd:
        hood(x0 - .2, x1 + .2, z1 + .34, 0, hd, .45, .15)


def aircon(x, y, z, body="hai", w=.78, h=.58, d=.32, feet=.08):
    """室外機。y は背中の面、-Y へ d 出る。"""
    B(x, x + w, y - d, y + .01, z + feet, z + feet + h, body, 0, "kuro_")
    disc(x + w * .38, z + feet + h / 2, h * .38, y - d - .03, y - d + .02, "kuro", 8)
    B(x + w * .38 - .035, x + w * .38 + .035, y - d - .05, y - d, z + feet + h * .1, z + feet + h * .9, body)
    if feet:
        for q in (x + .08, x + w - .16):
            B(q, q + .08, y - d + .02, y - .02, z - .01, z + feet + .01, "kuro")


def pot(x, y, z, h=.5, leaf="midori", c="aka", r=.16):
    keep(lathe([(r * .7, z), (r, z + .26), (r * .9, z + .25)], C[c], 6, (x, y, 0), name="hachi"))
    for i, a in enumerate((30, 200)):
        q = math.radians(a)
        keep(move(lathe([(.03, .2), (.12, .2 + h * .5), (.01, .2 + h)], C[leaf], 4, name="ha"), (x, y, z), (22 * math.sin(q), 22 * math.cos(q), a)))


def weld(o):
    """重なった点をつなぐ（輪にした loft のとじ目）。"""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0005)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()
    return o


def out(here, name, lo, hi):
    """範囲を確かめて、書き出す。"""
    m0, m1 = [9e9] * 3, [-9e9] * 3
    for o in ALL:
        for v in o.data.vertices:
            for j in range(3):
                m0[j], m1[j] = min(m0[j], v.co[j]), max(m1[j], v.co[j])
                if v.co[j] < lo[j] - .001 or v.co[j] > hi[j] + .001:
                    o["hami"] = 1
    print("範囲", [round(q, 2) for q in m0], [round(q, 2) for q in m1])
    if os.environ.get("KAZU"):                          # どの部品に三角形を使っているか
        n = {}
        for o in ALL:
            k = o.name.split(".")[0]
            n[k] = n.get(k, 0) + sum(len(p.vertices) - 2 for p in o.data.polygons)
        print(sorted(n.items(), key=lambda q: -q[1])[:25])
    print("はみ出し", [(o.name, [round(q, 2) for q in o.data.vertices[0].co]) for o in ALL if o.get("hami")][:12] or "なし")
    save(here, name)
