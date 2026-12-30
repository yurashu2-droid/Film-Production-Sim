"""集積所2つの共通の部品：ごみ袋・たるむ網・立て札・処理券・紙の束。"""
import math, random
import numpy as np
from mathutils.bvhtree import BVHTree
from kit import *                                                     # noqa: F401,F403


def bag(c, size, seed, m, inner=(), rot=(0, 0, 0), floor=None, n=12, dent=1.0, mimi=True):
    """角ばったごみ袋。中身が内側から押してできる角・口へ集まるひだ・つぶれた底・結んだ耳。
    inner は中身の影の色。floor を書くと、そこより下を平らにつぶす。返すのは胴（網の当たりに使う）。"""
    R = random.Random(seed)
    w, d, h = size[0] / 2, size[1] / 2, size[2]
    prof = [(.84, 0), (.97, .04), (1.02, .20), (.98, .38), (.93, .56), (.74, .69), (.40, .80), (.19, .865), (.115, .90)]
    push = [(R.uniform(0, 6.28), R.uniform(.15, .6), R.uniform(.07, .15)) for _ in range(5)]        # 中身の角
    bm = bmesh.new()
    rings = []
    for k, (r, z) in enumerate(prof):
        ring = []
        lean = (R.uniform(-.05, .05) * w, R.uniform(-.05, .05) * d) if 1 < k < 7 else (0, 0)
        for i in range(n):
            a = 2 * math.pi * (i + .5) / n
            e = 4.6 if k < 5 else 2.6
            ux, uy = [math.copysign(abs(q) ** (2 / e), q) for q in (math.cos(a), math.sin(a))]      # 角に点がくる四角い輪
            s = r
            for pa, pz, pr in push:                                     # とがった出っぱり
                da = abs((a - pa + math.pi) % (2 * math.pi) - math.pi)
                s += dent * pr * max(0, 1 - da / .55) * max(0, 1 - abs(z - pz) / .2)
            if k:                                                       # しわ：口に近いほど深いひだ
                s *= 1 + dent * R.uniform(-.055, .045) + (.27 if i % 2 else -.27) * max(0, (z - .30) / .60) * (1 if k < 8 else .4)
            zz = z * h + (R.uniform(-.03, .03) * h if 0 < k < 7 else 0)
            ring.append(bm.verts.new((s * ux * w + lean[0], s * uy * d + lean[1], max(0, zz))))
        rings.append(ring)
    for k, (a, b) in enumerate(zip(rings, rings[1:])):
        for i in range(n):
            j = (i + 1) % n
            if k % 2 == 0:
                bm.faces.new((a[i], a[j], b[i])); bm.faces.new((a[j], b[j], b[i]))
            else:
                bm.faces.new((a[i], a[j], b[j])); bm.faces.new((a[i], b[j], b[i]))
    bm.faces.new(rings[0]); bm.faces.new(rings[-1])
    o = obj(bm, m, "fukuro")
    if inner:                                                           # 透けて見える中身。となり合う面のかたまりで
        for t in range(5):
            a, z, rr = R.uniform(0, 6.28), R.uniform(.12, .52) * h, R.uniform(.09, .15) * (w + d) / .5
            p = V((math.cos(a) * w, math.sin(a) * d, z))
            paint(o, inner[t % len(inner)], lambda c_, n_, p=p, rr=rr: (c_ - p).length < rr)
    # 結び目と、ひらいた耳
    s = min(w, d) / .25
    knot = lathe([(.022 * s, 0), (.045 * s, .015 * s), (.04 * s, .04 * s), (.02 * s, .05 * s)], m, 6, (0, 0, .885 * h))
    ears = []
    yaw = R.uniform(0, 180)
    for sg, k in ((1, 1), (-1, R.uniform(.7, .95))) if mimi else ():
        L = .15 * s * k
        q = prism([(0, -.018 * s), (.4 * L, -.03 * s), (L, -.01 * s), (.86 * L, .035 * s), (L * 1.02, .075 * s), (.35 * L, .05 * s), (0, .02 * s)], .016 * s, m)
        for v in q.data.vertices:                                       # 耳をしわに
            v.co.y += .018 * s * math.sin(v.co.z / s * 70) * v.co.x / L
        move(q, rot=(R.uniform(-15, 15), -R.uniform(28, 55), 0))
        move(q, (0, 0, .885 * h + .025 * s), (0, 0, yaw if sg > 0 else yaw + 180 + R.uniform(-30, 30)))
        ears.append(q)
    for q in [o, knot] + ears:
        move(q, c, rot)
        if floor is not None:
            for v in q.data.vertices:
                v.co.z = max(v.co.z, floor)
    return o


def solid(c, size):
    """網の当たりだけに使う見えない箱。"""
    o = box(c, size, mat("tmp", "#000000"), 0)
    o["tmp"] = 1
    return o


def net(center, size, cell, cols, m, rope, lead, lim, seed=1, r=.0085, gap=.022, drop=1.25, squeeze=.9, steps=260, pins=()):
    """ひし形の目の網を、本当に落として、かぶせる（重さ・糸の長さ・当たりを計算）。目の線の太さ r、cols は当たる物。"""
    random.seed(seed)
    I, J = 2 * round(size[0] / cell / 2), 2 * round(size[1] / cell / 2)
    idx = {}
    for i in range(I + 1):
        for j in range(J + 1):
            if (i + j) % 2 == 0:
                idx[i, j] = len(idx)
    rest = np.array([((i - I / 2) * cell, (j - J / 2) * cell) for i, j in idx])
    P = np.zeros((len(idx), 3))
    P[:, :2] = rest * squeeze + np.array(center)
    P[:, 2] = drop + np.array([random.uniform(-.06, .06) for _ in idx])
    links = [(idx[i, j], idx[i + 1, j + s]) for i, j in idx for s in (1, -1) if (i + 1, j + s) in idx]
    hem = [(i, 0) for i in range(0, I, 2)] + [(I, j) for j in range(0, J, 2)] + [(i, J) for i in range(I, 0, -2)] + [(0, j) for j in range(J, 0, -2)]
    hem = [idx[q] for q in hem]
    hl = list(zip(hem, hem[1:] + hem[:1]))
    L = np.array(links + hl)
    D = np.array([cell * 2 ** .5] * len(links) + [cell * 2.0] * len(hl))
    trees = []
    for o in cols:
        vs = [v.co.copy() for v in o.data.vertices]
        a = np.array(vs)
        trees.append((a.min(0) - gap, a.max(0) + gap, BVHTree.FromPolygons(vs, [p.vertices[:] for p in o.data.polygons])))
    grav = np.full(len(P), .0022)
    grav[hem] = .004

    def push(p):
        out = np.array(p)
        for lo, hi, t in trees:
            if (out > lo).all() and (out < hi).all():
                co, nn, _, _ = t.find_nearest(V(out))
                if (V(out) - co).dot(nn) < gap:
                    out = np.array(co + nn * gap)
        return out
    old = P.copy()
    A, B = L[:, 0], L[:, 1]
    # pins = ((x の割合, y の割合), 行き先, いつまで持つか 0..1)。結んである所・人がかけた時の手
    hold = []
    for (a, b), to, until in pins:
        k = min(idx, key=lambda q: (q[0] - a * I) ** 2 + (q[1] - b * J) ** 2)
        hold.append((idx[k], P[idx[k]].copy(), np.array(to), until))
    cnt = np.zeros(len(P))
    np.add.at(cnt, A, 1); np.add.at(cnt, B, 1)
    for st in range(steps):
        v = (P - old) * .93
        old = P.copy()
        P = P + v
        P[:, 2] -= grav
        for _ in range(8):
            dlt = P[B] - P[A]
            ln = np.linalg.norm(dlt, axis=1) + 1e-9
            f = np.where(ln > D, (ln - D) / ln, np.where(ln < D * .8, (ln - D * .8) / ln * .3, 0))[:, None] * dlt * .5
            q = np.zeros_like(P)
            np.add.at(q, A, f); np.add.at(q, B, -f)
            P += q / cnt[:, None] * 2.2
        for a, b in links + hl:                                         # 線のとちゅうも、めりこませない
            for t in (.25, .5, .75):
                m0 = P[a] * (1 - t) + P[b] * t
                e = push(m0) - m0
                if e.any():
                    P[a] += e * (1 - t) * 1.2; P[b] += e * t * 1.2
        for k in range(len(P)):
            q = push(P[k])
            if (q != P[k]).any():
                P[k] = q
                old[k] = old[k] * .12 + q * .88                          # こすれて止まる
        P[:, 0] = P[:, 0].clip(*lim[0]); P[:, 1] = P[:, 1].clip(*lim[1])
        for k, p0, to, until in hold:
            if st < steps * until:
                t = min(1, st / (steps * .35))
                P[k] = p0 * (1 - t) + to * t
                old[k] = P[k]
        g = P[:, 2] < .014
        P[g, 2] = .014
        old[g, :2] = P[g, :2]
    for s in (1, -1):                                                   # ななめに走る糸を1本ずつ
        for i, j in idx:
            if (i - 1, j - s) in idx:
                continue
            ch = []
            while (i, j) in idx:
                ch.append(P[idx[i, j]]); i += 1; j += s
            if len(ch) > 1:
                tube(ch, r, m, 3, "ami")
    pts = [P[k] for k in hem]
    tube(pts + pts[:2], r * 1.9, rope, 5, "ami_fuchi")
    for k in range(0, len(hem), 4):                                     # ふちのおもり
        a, b = V(P[hem[k]]), V(P[hem[(k + 1) % len(hem)]])
        d = (b - a).normalized() * .035
        c = (a + b) / 2
        c.z = max(c.z, .024)
        tube([c - d, c + d], .024, lead, 4, "omori")
    for o in cols:
        if "tmp" in o:
            bpy.data.objects.remove(o)
    return P


def fuda_paper(yel, red, w=.17, h=.11):
    """黄色い処理券。上の端だけ付いて、下が少し反る。-Y 向き、真ん中が原点。"""
    def f(x, z, y): return (x, -y - .03 * max(0, .3 - z / h) ** 2 * 1.6 + .014 * (x / w * 2) ** 2, z)
    out = []
    for z0, z1, m, t0, t1 in ((-h / 2, h / 2, yel, 0, .006), (-h * .12, h * .2, red, .004, .009)):
        rs = []
        for i in range(4):
            x = (-.5 + i / 3) * w
            rs.append([f(x, z0, t0), f(x, z0, t1), f(x, (z0 + z1) / 2, t1), f(x, z1, t1), f(x, z1, t0), f(x, (z0 + z1) / 2, t0)])
        out.append(loft(rs, m, name="shoriken"))
    return out


def sign(x, y, top, post, board, green, pale, base, tilt=2):
    """葉っぱとごみ袋の印の立て札。コンクリートの足に柱、板は柱へボルトで留める。"""
    box((x, y, .05), (.30, .24, .10), base, .02, taper=(.8, .8))
    got = [box((x, y, top / 2 + .02), (.05, .04, top - .08), post, 0)]
    W, H = .52, .44
    zc = top - H / 2
    got.append(box((x, y - .035, zc), (W, .03, H), green, 0))
    got.append(box((x, y - .052, zc), (W - .05, .012, H - .05), board, 0))
    leaf = [(0, -.135), (.012, -.08), (.075, -.045), (.085, .03), (.045, .09), (0, .135), (-.05, .08), (-.085, .015), (-.06, -.05), (-.012, -.08)]
    got.append(prism([(a * .85 - .115, b * .95) for a, b in leaf], .012, green, (x, y - .062, zc), (0, 14, 0)))
    v = prism([(-.004, -.09), (.004, -.09), (.004, .09), (-.004, .09)], .006, board, (x, y - .069, zc))
    got.append(move(v, (-.115, 0, 0), (0, 14, 0), (x, y, zc)))
    bagp = [(-.08, -.12), (.08, -.12), (.1, -.05), (.075, .03), (.022, .065), (.055, .115), (0, .095), (-.055, .115), (-.022, .065), (-.075, .03), (-.1, -.05)]
    got.append(prism(bagp, .012, pale, (x + .115, y - .062, zc)))
    got.append(box((x + .115, y - .070, zc + .062), (.055, .008, .016), green, 0))
    for sx in (-1, 1):
        got.append(box((x + sx * .235, y - .058, zc + .195), (.022, .014, .022), post, .003))
    for o in got:
        move(o, rot=(0, tilt, 0), about=(x, y, 0))


def book_stack(c, books, pages, cord, seed, w=.36, d=.27, yaw=0):
    """ひもで十字にしばった本の束。books は (色, 厚み) を下から。"""
    R, z, got = random.Random(seed), 0, []
    for m, t in books:
        k = R.uniform(.9, 1)
        a, b = w * k, d * k
        ox, oy, ro = R.uniform(-.01, .01), R.uniform(-.008, .008), R.uniform(-3, 3)
        g = [box((0, .006, z + t / 2), (a - .014, b - .012, t - .012), pages, 0),
             box((0, 0, z + .004), (a, b, .008), m, 0), box((0, 0, z + t - .004), (a, b, .008), m, 0),
             box((0, -b / 2 + .004, z + t / 2), (a, .008, t), m, 0)]
        for q in g:
            move(q, (ox, oy, 0), (0, 0, ro))
        got += g
        z += t
    e = .007
    for s in (0, 1):
        a = (w if s == 0 else d) / 2 + .004
        p = [(-a, 0, .006), (-a, 0, z + e), (a, 0, z + e), (a, 0, .006), (-a, 0, .006)]
        if s:
            p = [(0, q[0], q[2]) for q in p]
        got.append(tube(p, .008, cord, 4))
    for sg in (-1, 1):
        got.append(tube([(0, 0, z + e), (.03 * sg, .025, z + .03), (.055 * sg, .0, z + .012), (0, 0, z + e)], .006, cord, 3))
    for q in got:
        move(q, c, (0, 0, yaw))
    return z
