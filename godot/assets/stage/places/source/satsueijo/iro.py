"""撮影所3つで共通の色と形。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: F403
import kit
PI = math.pi
IRO = dict(CREAM=("#EFE2C2",), CREAM2=("#E4D4AF",), RED=("#8F2C34",), RED2=("#A93B3E",), GOLD=("#E6AE3C", .38), GOLD2=("#BC8229", .45),
           NAVY=("#33485E",), BLUE=("#456178",), ROOF=("#5E7E88",), ROOF2=("#6E8F97",), STONE=("#B9AF9C",), DARK=("#2C3038",),
           STEEL=("#7E8A92", .5), LAMP=("#FFE2A0", .6, 0, 1.6), AKA=("#FF4530", .5, 0, 2.5))


def iro(names):
    start()
    return [mat(n.lower(), *IRO[n]) for n in names.split()]


def kazu():
    """名前ごとの三角形の数（重い所を探す）。"""
    d = {}
    for o in bpy.context.scene.objects:
        k = o.name.split(".")[0]
        d[k] = d.get(k, 0) + sum(len(p.vertices) - 2 for p in o.data.polygons)
    print(sum(d.values()), sorted(d.items(), key=lambda q: -q[1])[:22])


def star(c, r, m, d=.18, rot=(0, 0, 0)):
    """まん中が高い五角の星。正面 -Y。"""
    bm = bmesh.new()
    p = [(r * (1 if i % 2 == 0 else .44) * math.sin(i * PI / 5), r * (1 if i % 2 == 0 else .44) * math.cos(i * PI / 5)) for i in range(10)]
    a = [bm.verts.new((x, -d * .3, z)) for x, z in p]
    b = [bm.verts.new((x, d * .4, z)) for x, z in p]
    t = bm.verts.new((0, -d, 0))
    for i in range(10):
        j = (i + 1) % 10
        bm.faces.new((a[i], a[j], t))
        bm.faces.new((a[i], b[i], b[j], a[j]))
    bm.faces.new(b)
    return obj(bm, m, "star", c, rot)


def disc(c, r, d, m, n=16, rot=(0, 0, 0), name="disc", ch=.0):
    """正面 -Y の円い板。真ん中が c。"""
    pr = [(r, -d / 2), (r, d / 2 - ch), (r - ch, d / 2)] if ch else [(r, -d / 2), (r, d / 2)]
    o = lathe(pr, m, n, rot=(90, 0, 0), name=name)
    return move(o, c, rot)


def reel(c, r, d, m, m2, film, rot=(0, 0, 0), n=20, holes=5, k=8):
    """フィルムの輪：穴のあいた円板＋後ろに巻いたフィルム＋まん中の軸。"""
    a = lathe([(r, 0), (r, d * .5), (r * .95, d * .6)], m, n, rot=(90, 0, 0), name="reel")
    cut(a, *[lathe([(r * .235, -1), (r * .235, 1)], m2, k, (r * .58 * math.sin(2 * PI * i / holes), 0, r * .58 * math.cos(2 * PI * i / holes)), (90, 0, 0)) for i in range(holes)])
    b = disc((0, d * .2, 0), r * .9, d * .42, film, n, name="film")
    e = lathe([(r * .2, 0), (r * .2, d * .8), (r * .12, d)], m2, 8, rot=(90, 0, 0), name="hub")
    for o in (a, b, e):
        move(o, c, rot)
    return a, b, e


def hoop(R, prof, m, n=20, z=0, name="hoop"):
    """輪。prof は断面（R からの出, 高さ）の閉じた形。"""
    bm = bmesh.new()
    rs = [[bm.verts.new(((R + q) * math.cos(2 * PI * (i + .5) / n), (R + q) * math.sin(2 * PI * (i + .5) / n), z + h)) for q, h in prof] for i in range(n)]
    for i in range(n):
        a, b = rs[i], rs[(i + 1) % n]
        for j in range(len(prof)):
            l = (j + 1) % len(prof)
            bm.faces.new((a[j], b[j], b[l], a[l]))
    return obj(bm, m, name)


def bar(a, b, r, m, n=4, name="bar"):
    return tube([a, b], r, m, n, name)
