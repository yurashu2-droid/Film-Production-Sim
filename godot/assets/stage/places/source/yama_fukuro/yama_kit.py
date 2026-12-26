"""粗大ごみの山3つで共通に使う形。"""
import os, random, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dougu"))
from kit import *                                                     # noqa: F401,F403
import kit


class oku:
    """with oku(loc, rot): の中で作った物を、まとめて（warp で曲げてから）回して置く。"""
    def __init__(s, loc=(0, 0, 0), rot=(0, 0, 0), warp=None, scale=(1, 1, 1)):
        s.a = (loc, rot, warp, scale)

    def __enter__(s):
        s.old = set(bpy.data.objects)

    def __exit__(s, *e):
        loc, rot, warp, sc = s.a
        for o in [o for o in bpy.data.objects if o not in s.old]:
            if warp:
                for v in o.data.vertices:
                    v.co = V(warp(*v.co))
            move(o, loc, rot, scale=sc)


def ita(w, h, m, t=.014, nx=1, nz=1, name="ita", ura=None):
    """xz の面に立つ板。x は真ん中、z は 0 から。ura は +y の面の色。"""
    bm = bmesh.new()
    g = [[[bm.verts.new((w * (i / nx - .5), y, h * k / nz)) for k in range(nz + 1)] for i in range(nx + 1)] for y in (-t / 2, t / 2)]
    for s in g:
        for i in range(nx):
            for k in range(nz):
                bm.faces.new((s[i][k], s[i + 1][k], s[i + 1][k + 1], s[i][k + 1]))
    rim = [(i, 0) for i in range(nx)] + [(nx, k) for k in range(nz)] + [(i, nz) for i in range(nx, 0, -1)] + [(0, k) for k in range(nz, 0, -1)]
    for a, b in zip(rim, rim[1:] + rim[:1]):
        bm.faces.new((g[0][a[0]][a[1]], g[0][b[0]][b[1]], g[1][b[0]][b[1]], g[1][a[0]][a[1]]))
    o = obj(bm, m, name)
    return paint(o, ura, lambda c, n: n.y > .7) if ura else o


def hako(w, d, h, m, ura, flaps, nx=3, nz=2, soko=True, tape=None):
    """口の開く段ボール箱。床に立ち、口は上。flaps は前・右・後ろ・左のふたの開き（度。0 真上、90 水平に外、-90 閉じ、None 無し）"""
    for k, f in enumerate(flaps):
        a, b = (w, d) if k % 2 == 0 else (d, w)
        with oku(rot=(0, 0, 90 * k)):
            with oku((0, -b / 2, 0)):
                ita(a, h, m, nx=nx, nz=nz, ura=ura)
                if f is not None:
                    with oku((0, 0, h - .002), (f, 0, 0)):
                        ita(a * .985, min(w, d) * .49, m, nx=nx, nz=1, ura=ura)
                if tape and k % 2 == 1:
                    with oku((0, -.009, 0)):
                        ita(.09, h * .36, tape, t=.008)
    if soko:
        with oku((0, d / 2, .007), (90, 0, 0)):
            ita(w, d, m, ura=ura)


def nuno(path, wid, m, side=(1, 0, 0), n=6, amp=.03, t=.012, ends=None, name="nuno"):
    """ひだのある布。path に沿い、side の向きに wid の幅。"""
    p = [V(q) for q in path]
    rs = []
    for i, q in enumerate(p):
        tg = (p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized()
        s = V(side)
        s = (s - tg * s.dot(tg)).normalized()
        nr = s.cross(tg)
        if nr.z < 0:
            nr = -nr
        w = wid[i] if isinstance(wid, (list, tuple)) else wid
        a = amp[i] if isinstance(amp, (list, tuple)) else amp
        up = [q + s * w * (j / n - .5) + nr * (a if j % 2 else -a) * (1 + .4 * math.sin(j * 2.3 + i)) for j in range(n + 1)]
        rs.append(up + [u - nr * t for u in reversed(up)])
    return loft(rs, m, name=name)


def fukuro(r, h, m, seed, loc=(0, 0, 0), rot=(0, 0, 0), musubi=None, kage=None, n=9, squash=(1, 1)):
    """口をしばったごみ袋。角ばって、下がつぶれ、上に向かってしわが寄る。"""
    R = random.Random(seed)
    lob = [1 + R.uniform(-.13, .13) for _ in range(n)]
    rings = []
    for k, (kr, kz) in enumerate([(.80, 0), (1.02, .13), (.99, .40), (.80, .63), (.44, .79), (.13, .87), (.10, .91), (.25, 1.0)]):
        ring = []
        for i in range(n):
            a = 2 * math.pi * (i + .45 * (k % 2)) / n
            q = r * kr * (1 + (lob[i] - 1) * (1 if k < 6 else 0)) * (1 + R.uniform(-.05, .05))
            if k in (3, 4):
                q *= 1.13 if i % 2 else .86
            z = h * kz + (h * R.uniform(-.045, .045) if 0 < k < 5 else 0) + (h * .07 * (i % 3 - 1) if k == 7 else 0)
            ring.append((q * math.cos(a) * squash[0], q * math.sin(a) * squash[1], z))
        rings.append(ring)
    with oku(loc, rot):
        o = loft(rings, m, name="fukuro")
        if kage:
            S = random.Random(seed + 5)
            pick = {i for i in range(len(o.data.polygons)) if S.random() < .3}
            for p in o.data.polygons:
                p.select = p.index in pick
            o.data.materials.append(kage)
            for p in o.data.polygons:
                if p.index in pick and p.center.z < h * .6:
                    p.material_index = 1
        lathe([(r * .15, h * .865), (r * .17, h * .89), (r * .15, h * .915)], musubi or m, 7, name="himo")
    return o


def hane(path, w, m, jiku, n=0):
    """羽。path に沿う平たい葉の形と、軸。"""
    p = curve(path, 3)
    L = len(p) - 1
    rs = []
    for i, q in enumerate(p):
        tg = (p[min(i + 1, L)] - p[max(i - 1, 0)]).normalized()
        s = tg.cross(V((0, 1, .2))).normalized()
        nr = s.cross(tg)
        k = max(.05, math.sin(math.pi * min(1, (i / L) ** .75 * .97)) ** .6) * (1.12 if i % 2 else .9)
        if i < 2:
            k = .06
        rs.append([q + s * w * k, q + nr * .010, q - s * w * k, q - nr * .010])
    loft(rs, m, name="hane")
    tube(p[::2] if L % 2 == 0 else p, .009, jiku, 4, name="hane_jiku")


def hen(poly, m, t=.02, loc=(0, 0, 0), rot=0, oru=0):
    """地面に落ちた平たい破片。poly は (x, y)。"""
    with oku((loc[0], loc[1], t / 2), (0, 0, rot)):
        return prism(poly, t, m, rot=(-90, 0, 0), name="hahen")


def soto(name):
    """直径 2.3 m の円に収まっているか。"""
    r = max((v.co.xy.length, o.name) for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices)
    print(name, "まん中からいちばん遠い点", r)
