"""屋根つきの場所2つで共通の道具（丸太・渡し木・波板・電球のひも・当たりの書き出し）"""
import os, sys, math, random
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dougu"))
from kit import *
import kit


def rail(a, b, w, m, bevel=.008, name="bou"):
    """a から b へ渡す角材。w = (横幅, 厚み)"""
    a, b = V(a), V(b)
    z = (b - a).normalized()
    if abs(z.z) > .95:
        x = (V((1, 0, 0)) - z * z.x).normalized()
        y = z.cross(x)
    else:
        x = V((0, 0, 1)).cross(z).normalized()                          # 横幅は水平
        y = z.cross(x)
    o = box((0, 0, 0), (w[0], w[1], (b - a).length), m, bevel, name=name)
    o.data.transform(Matrix.Translation((a + b) / 2) @ Matrix((x, y, z)).transposed().to_4x4())
    return o


def maruta(a, b, r0, r1, m, kiri, rng, n=8, seg=4, yure=.012, name="maruta"):
    """丸太。少しだけ曲がり、切り口は明るい色"""
    a, b = V(a), V(b)
    d = (b - a).normalized()
    u = d.orthogonal().normalized()
    w = d.cross(u)
    ph = rng.random() * 6
    kr = [rng.uniform(.93, 1.07) for _ in range(n)]
    rings = []
    for i in range(seg + 1):
        t = i / seg
        c = a.lerp(b, t)
        if 0 < i < seg:
            c = c + (u * rng.uniform(-1, 1) + w * rng.uniform(-1, 1)) * yure
        r = r0 + (r1 - r0) * t
        rings.append([c + (u * math.cos(ph + 2 * math.pi * j / n) + w * math.sin(ph + 2 * math.pi * j / n)) * r * kr[j] for j in range(n)])
    o = loft(rings, m, name=name)
    paint(o, kiri, lambda c, nn: abs(nn.dot(d)) > .9)
    return o


def nami(x0, x1, y0, y1, zt, m, lift=0., p=.19, h=.045, t=.012, ny=1, ana=None, gizu=None, name="namiita"):
    """波板1枚。波は x にならび、筋は y に走る。zt(y) = いちばん高い面。ana(i, j) が真のます目は無い（穴）。gizu(x, y0かy1) ふちのずれ"""
    k = max(1, round((x1 - x0) / p))
    fr = [(0, 0), (.16, 1), (.50, 1), (.66, 0)]
    xs = [((i + f) / k, g) for i in range(k) for f, g in fr] + [(1, 0)]
    bm = bmesh.new()
    top, bot = {}, {}
    for i, (f, g) in enumerate(xs):
        x = x0 + (x1 - x0) * f
        for j in range(ny + 1):
            y = y0 + (y1 - y0) * j / ny + (gizu(x, j) if gizu else 0)
            z = zt(y) - h + g * h + lift
            top[i, j], bot[i, j] = (x, y, z), (x, y, z - t)
    vt, vb = {}, {}
    def g(d, s, q):
        if q not in d:
            d[q] = bm.verts.new(s[q])
        return d[q]
    cell = {(i, j) for i in range(len(xs) - 1) for j in range(ny) if not (ana and ana(i, j))}
    for i, j in cell:
        q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
        bm.faces.new([g(vt, top, c) for c in q])
        bm.faces.new([g(vb, bot, c) for c in q[::-1]])
        for (di, dj), (s, e) in {(0, -1): (0, 1), (1, 0): (1, 2), (0, 1): (2, 3), (-1, 0): (3, 0)}.items():
            if (i + di, j + dj) not in cell:
                bm.faces.new([g(vt, top, q[s]), g(vb, bot, q[s]), g(vb, bot, q[e]), g(vt, top, q[e])])
    return obj(bm, m, name)


def dome(prof, m, loc, rot=(0, 0, 0), n=8, name="dome"):
    return lathe(prof, m, n, loc, rot, name=name)


def himo(pts, sag, r, m, k=4, name="himo"):
    """点から点へ、たるませて張るひも。通った点の並びを返す"""
    out = []
    for a, b in zip(pts, pts[1:]):
        a, b = V(a), V(b)
        for i in range(k):
            t = i / k
            q = a.lerp(b, t)
            q.z -= sag * 4 * t * (1 - t)
            out.append(q)
    out.append(V(pts[-1]))
    tube(out, r, m, 4, name=name)
    return out


def denkyu(p, hi, soc, r=.055, naga=.05):
    """はだか電球。p は、ひもの点"""
    x, y, z = p
    lathe([(.026, z - naga - .03), (.030, z - .01), (.014, z + .015)], soc, 6, (x, y, 0), name="soketto")
    z -= naga + .025
    lathe([(r * .35, z - 1.95 * r), (r * .85, z - 1.55 * r), (r, z - .95 * r), (r * .72, z - .35 * r), (r * .40, z)], hi, 7, (x, y, 0), name="hi_denkyu")


def ishi(x, y, m, rng, w=.40, h=.15):
    return box((x, y, h / 2), (w, w, h), m, .03, (0, 0, rng.uniform(-5, 5)), (.86, .86), name="ishi")


def atari(path, rows):
    """rows: ("box", (cx,cy,cz), (w,d,h)[, (rx,ry,rz)]) か ("cyl", c, r, h)。Blender の座標で書き、ゲームの向きに直して出す。回す角度はゲームの向きで書く"""
    f = lambda *a: ", ".join("%g" % round(q, 3) for q in a)
    out = []
    for r in rows:
        c = r[1]
        s = '["%s", Vector3(%s), ' % (r[0], f(c[0], c[2], -c[1] + 0.0))
        s += "Vector3(%s)" % f(r[2][0], r[2][2], r[2][1]) if r[0] == "box" else f(r[2], r[3])
        rot = r[3] if r[0] == "box" and len(r) > 3 else None
        out.append(s + (", Vector3(%s)]" % f(*rot) if rot else "]"))
    open(path, "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
    print("当たり", len(out))
