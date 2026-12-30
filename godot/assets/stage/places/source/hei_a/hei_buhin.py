"""塀の3種類が使う形。1枚 x = -2.0〜+2.0、柱は x = -2.0〜-1.5。両面とも見える。"""
import os, random, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

CORE, FACE = .11, .165
W, H, Z0, G = .5, .25, .05, .009


def colors():
    return dict(a=mat("block_a", "#BDB7A9"), b=mat("block_b", "#AEA99E"), c=mat("block_c", "#CBC3AF"), me=mat("meji", "#8B877E"),
                t=mat("teal_a", "#4E777C"), u=mat("teal_b", "#44696F"), cap=mat("kasagi", "#A29E95"))


def block(x0, x1, z0, z1, s, m, d=0.0, kake=None):
    """ブロック1つの表。s = -1 正面・+1 裏。d は出入り、kake=(角 0〜3, 大きさ) で角が欠ける。"""
    def ring(g, y):
        p = [(x0 + g, z0 + g), (x1 - g, z0 + g), (x1 - g, z1 - g), (x0 + g, z1 - g)]
        if kake:
            k, q = kake
            c, a, b = V(p[k]), V(p[k - 1]), V(p[(k + 1) % 4])
            p[k:k + 1] = [tuple(c + (a - c).normalized() * q), tuple(c + ((a - c).normalized() + (b - c).normalized()) * q * .32), tuple(c + (b - c).normalized() * q * .9)]
        return [(x, s * y, z) for x, z in p]
    bm = bmesh.new()
    a, b = [[bm.verts.new(p) for p in ring(g, y)] for g, y in ((G, CORE - .004), (G + .015, FACE + d))]
    n = len(a)
    bm.faces.new(b)
    for i in range(n):
        bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    o = obj(bm, m, "block")
    f = max(o.data.polygons, key=lambda p: p.area)
    if f.normal.y * s < 0:
        o.data.flip_normals()
    return o


def wall(C, rnd, hole=None, skip=(), kake={}, clip=False, hage=4):
    """芯・ブロック・笠木・柱。hole=(x0,x1,z0,z1) は裏まで抜けた穴。skip・kake は (面, 段, 横の番号)。"""
    x0, x1, zt = -1.75, 2.0, 2.89
    if hole:
        a, b, c, d = hole
        for q in ((x0, a, 0, zt), (b, x1, 0, zt), (a, b, 0, c), (a, b, d, zt)):
            box(((q[0] + q[1]) / 2, 0, (q[2] + q[3]) / 2), (q[1] - q[0], CORE * 2, q[3] - q[2]), C["me"], 0, name="shin")
    else:
        box(((x0 + x1) / 2, 0, zt / 2), (x1 - x0, CORE * 2, zt), C["me"], 0, name="shin")
    box((.25, 0, .03), (3.5, .37, .06), C["cap"], 0, name="ne")
    for s in (-1, 1):
        for r in range(11):
            z = Z0 + r * H
            x, n = -1.5 - (W / 2 if r % 2 else 0), 0
            while x < 1.99:
                a, b = max(x, -1.5), min(x + W, 2.0)
                if (s, r, n) not in skip and not (hole and a < hole[1] - .01 and b > hole[0] + .01 and z < hole[3] - .01 and z + H > hole[2] + .01):
                    m = (C["t"] if rnd.random() < .72 else C["u"]) if r < 3 else C[rnd.choices("abc", (6, 3, 2))[0]]
                    block(a, b, z, z + H, s, m, 0 if r < 3 else rnd.uniform(-.007, .008), kake.get((s, r, n)))
                elif clip and (s, r, n) not in skip:                  # 穴のふちまでの、切ったブロック
                    for p, q in ((a, min(b, hole[0])), (max(a, hole[1]), b)):
                        if q - p > .1:
                            block(p, q, z, z + H, s, C[rnd.choice("abc")], rnd.uniform(-.007, .008))
                x += W
                n += 1
        for i in range(hage):                                         # 塗りのはげ
            x, z, q = rnd.uniform(-1.3, 1.8), rnd.choice((.125, .235, .365, .61, .735)), rnd.uniform(.06, .13)
            if hole and hole[0] - .2 < x < hole[1] + .2 and z > hole[2] - .1:
                continue
            x = -1.5 + round((x + 1.5) / .25) * .25 + .125
            p = [(q * rnd.uniform(.55, 1.2) * math.cos(t * .9), .048 * rnd.uniform(.5, 1.1) * math.sin(t * .9)) for t in range(7)]
            prism(p, .02, C["b"], (x, s * (FACE - .003), z), name="hage")
    # 笠木：1 m ずつ。少しずつずれている
    e = [-1.5, -.62, .38, 1.36, 2.0]
    for a, b in zip(e, e[1:]):
        t = rnd.uniform(-.006, .006)
        pr = [(-.185, 2.795), (.185, 2.795), (.20, 2.825), (.20, 2.865), (.05, 2.935 + t), (-.05, 2.935 + t), (-.20, 2.865), (-.20, 2.825)]
        g = .008 if b < 1.99 else 0
        loft([[(a + (.008 if a > -1.49 else 0), y, z) for y, z in pr], [(b - g, y, z) for y, z in pr]], C["cap"], name="kasagi")
    # 柱
    box((-1.75, 0, 1.39), (.46, .41, 2.78), C["a"], .03, name="hashira")
    box((-1.75, 0, .425), (.48, .43, .76), C["u"], .03, name="hashira")
    box((-1.75, 0, .035), (.5, .46, .07), C["cap"], .01, name="hashira")
    box((-1.75, 0, 2.80), (.5, .46, .13), C["cap"], .02, name="hashira")
    box((-1.75, 0, 2.90), (.46, .42, .11), C["cap"], .02, taper=(.35, .3), name="hashira")
