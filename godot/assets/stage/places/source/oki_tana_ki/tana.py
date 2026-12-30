"""置き場の棚の、共通の骨組みと小道具（oki_tana_ki・oki_tana_kan・oki_nuno・oki_sagyou で使う）"""
import os, sys, random, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dougu"))
from kit import *
import kit

Z = (.24, .88, 1.50, 2.12)      # 腕木の上の面
MX = 1.2                        # 柱の x


def beam(p, q, w, h, m, bevel=.008, name="beam", roll=0):
    """p から q への角棒。w は横、h は縦。"""
    p, q = V(p), V(q)
    d = q - p
    o = box((0, 0, 0), (d.length, w, h), m, bevel, name=name)
    x = d.normalized()
    up = V((0, 0, 1)) if abs(x.z) < .95 else V((0, 1, 0))
    y = up.cross(x).normalized()
    M = Matrix((x, y, x.cross(y))).transposed().to_4x4()
    o.data.transform(Matrix.Translation((p + q) / 2) @ M @ Matrix.Rotation(math.radians(roll), 4, "X"))
    return o


def ring(pts, r, m, n=3, name="nawa"):
    """閉じた輪のひも。"""
    p = [V(q) for q in pts]
    p = p + [p[0]]
    return tube(p, r, m, n, name)


def lash(x, y0, y1, z0, z1, m, tail=1, r=.016, n=2):
    """束（y0〜y1、z0〜z1）を x の所でひと巻きして、上の角で結ぶ。tail は結び目の側（-1 手前・1 奥）"""
    e = .012
    c = .03
    y0, y1, z0, z1 = y0 - e, y1 + e, z0 - e, z1 + e
    for dx in (0, .045)[:n]:
        ring([(x + dx, y0, z0 + c), (x + dx, y0, z1 - c), (x + dx, y0 + c, z1), (x + dx, y1 - c, z1), (x + dx, y1, z1 - c), (x + dx, y1, z0 + c), (x + dx, y1 - c, z0), (x + dx, y0 + c, z0)], r, m)
    y = y0 if tail < 0 else y1
    ball((x + .02, y, z1 - .05), .04, m, 1, (1.2, .8, .9), name="musubi")
    for s in (-1, 1):
        tube([(x + .02, y, z1 - .05), (x + .02 + s * .05, y + tail * .035, z1 - .10), (x + .02 + s * .07, y + tail * .02, z1 - .20 + s * .03)], .014, m, 3, "himo")


def chip(p, w, h, m, side, seed=0):
    """はげた塗り・さび。y の向き side の面に、いびつな薄い板を重ねる。"""
    r = random.Random(seed)
    k = 7
    poly = [(math.cos(2 * math.pi * i / k) * w / 2 * r.uniform(.6, 1.1), math.sin(2 * math.pi * i / k) * h / 2 * r.uniform(.7, 1.1)) for i in range(k)]
    return prism(poly, .008, m, (p[0], p[1] + side * .001, p[2]), name="sabi")


def frame(FR, FD, RUST, WOOD, ROPE, mokuude=(1, 2, -1)):
    """両側に腕木の出た鉄の棚。mokuude=(柱, 段, 側) の1本だけ、折れて角材に替えてある。"""
    for i, x in enumerate((-MX, MX)):
        w, t, d, u = .075, .022, .10, .02          # H 形の鉄
        sec = [(-w, -d), (w, -d), (w, -d + t), (u, -d + t), (u, d - t), (w, d - t), (w, d), (-w, d), (-w, d - t), (-u, d - t), (-u, -d + t), (-w, -d + t)]
        loft([[(x + a, b, z) for a, b in sec] for z in (.10, 2.56)], FR, name="hashira")
        foot = [(-.95, 0), (.95, 0), (.95, .37), (.90, .37), (.87, Z[0]), (-.87, Z[0]), (-.90, .37), (-.95, .37)]
        o = prism(foot, .17, FR, (x, 0, 0), (0, 0, 90), .008, "ashi")
        paint(o, RUST, lambda c, n: abs(c.y) > .88 and c.z > .2)
        box((x, 0, .27), (.24, .30, .06), FD, .01, name="ne")
        for sy in (-1, 1):
            chip((x, sy * .1, .42), .13, .20, RUST, sy, i * 3 + sy)
            chip((x + .02, sy * .1, 1.18 + i * .5), .08, .15, RUST, sy, i * 5 + sy + 9)
            for k in (1, 2, 3):
                z = Z[k]
                if (i, k, sy) == mokuude:
                    box((x, sy * .43, z - .055), (.12, .96, .11), WOOD, .01, name="kiude")
                    beam((x, sy * .10, z - .42), (x, sy * .52, z - .10), .08, .08, WOOD, .008, "tsukkai")
                    box((x, sy * .885, z + .035), (.12, .05, .10), WOOD, .008, name="tome")
                    for zz in (z - .02, z - .075):
                        ring([(x - .10, sy * .13, zz), (x + .10, sy * .13, zz), (x + .10, -sy * .115, zz + .03), (x - .10, -sy * .115, zz + .03)], .017, ROPE)
                    continue
                arm = [(.09, z), (.87, z), (.90, z + .12), (.95, z + .12), (.93, z - .06), (.09, z - .19)]
                o = prism(arm, .10, FR, (x, 0, 0), (0, 0, 90 * sy), 0, "ude")
                paint(o, RUST, lambda c, n: abs(c.y) > .88)
                box((x, sy * .108, z - .09), (.19, .02, .27), FD, 0, name="zagane")
                for b in (-1, 1):
                    lathe([(.018, 0), (.018, .018)], RUST, 4, (x + b * .068, sy * .117, z - .19), (90 * sy, 0, 0), name="boruto")
    box((0, 0, 2.36), (MX * 2, .07, .12), FR, .01, name="hari")
    box((0, 0, .27), (MX * 2, .07, .09), FR, .01, name="hari")
    for s in (-1, 1):                              # 筋かい（鉄の帯2本と、まん中の輪）
        beam((-MX, s * .012, 1.18 - s * .82), (MX, s * .012, 1.18 + s * .82), .018, .05, FD, .004, "suji")
    lathe([(.09, -.03), (.09, .03)], FD, 8, (0, 0, 1.18), (90, 0, 0), name="wa")


def kanban(TEAL, TEAL2, WOOD, CREAM, ORANGE):
    """上の看板。両側から同じに見える。印は呼ぶ側で、奥行 .085 で足す。"""
    for x in (-MX + .1, MX - .1):
        box((x, 0, 2.72), (.09, .10, .60), WOOD, .008, name="kbashira")
    prism([(-1.19, 2.50), (1.15, 2.47), (1.17, 2.68), (-1.20, 2.70)], .058, TEAL, bevel=.006, name="ita")
    prism([(-1.16, 2.703), (1.20, 2.683), (1.18, 2.89), (-1.17, 2.90)], .062, TEAL2, bevel=.006, name="ita")
    prism([(-1.20, 2.903), (1.16, 2.893), (1.19, 3.07), (-1.18, 3.10)], .056, TEAL, bevel=.006, name="ita")
    prism([(-1.12, 2.525), (1.08, 2.50), (1.08, 2.555), (-1.12, 2.58)], .070, ORANGE, name="obi")
    for x in (-1.1, 1.1):
        for z in (2.63, 2.98):
            for s in (-1, 1):
                lathe([(.018, 0), (.012, .012)], CREAM, 5, (x, s * .028, z), (90 * -s, 0, 0), name="kugi")
