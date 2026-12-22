"""街灯。原点＝柱の床、腕は +X へ 1.15、灯りの下の面 z = 5.3"""
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *

start()
IRON, IRON2 = mat("tetsu", "#2F4650", .55), mat("tetsu_aka", "#47656C", .6)
GOLD, KASA, SHIRO = mat("kin", "#C39A4A", .5), mat("kasa", "#3F7C78", .5), mat("shiro", "#EADFC4")
HI, AKA = mat("hi_denkyu", "#FFE2A0", .4, 0, 3), mat("aka", "#A8412F")


def cloth(P, t, m, name="nuno"):
    """点の格子 P[i][j] を y 方向に厚み t の布にする"""
    bm = bmesh.new()
    a = [[bm.verts.new(V(p) + V((0, -t / 2, 0))) for p in r] for r in P]
    b = [[bm.verts.new(V(p) + V((0, t / 2, 0))) for p in r] for r in P]
    I, J = len(P), len(P[0])
    for i in range(I - 1):
        for j in range(J - 1):
            bm.faces.new((a[i][j], a[i + 1][j], a[i + 1][j + 1], a[i][j + 1]))
            bm.faces.new((b[i][j], b[i][j + 1], b[i + 1][j + 1], b[i + 1][j]))
    e = [(i, 0) for i in range(I)] + [(I - 1, j) for j in range(1, J)] + [(i, J - 1) for i in range(I - 2, -1, -1)] + [(0, j) for j in range(J - 2, 0, -1)]
    for (i, j), (k, l) in zip(e, e[1:] + e[:1]):
        bm.faces.new((a[i][j], a[k][l], b[k][l], b[i][j]))
    return obj(bm, m, name)


# 台石と根元の鋳物（四角 → 八角 → 細い柱）
box((0, 0, .06), (.46, .46, .12), IRON, .03)
lathe([(.20, .11), (.20, .20), (.145, .27), (.135, .72), (.175, .77), (.175, .84), (.10, .93), (.075, 1.02)], IRON, 8)
for k in range(4):                                                    # 根元の縦の帯（鋳物の飾り）
    q = math.radians(90 * k)
    box((.135 * math.cos(q), .135 * math.sin(q), .50), (.035, .10, .36), IRON2, 0, (0, 0, 90 * k))
lathe([(.074, .98), (.055, 4.95)], IRON, 8)
for z, r in ((1.06, .115), (2.86, .098), (4.40, .09)):               # 節の輪
    lathe([(.06, z - .06), (r, z - .025), (r, z + .025), (.06, z + .06)], GOLD if z > 4 else IRON2, 8)
# てっぺんの飾り
lathe([(.055, 4.94), (.10, 4.99), (.10, 5.03), (.045, 5.08), (.085, 5.18), (.07, 5.27), (.012, 5.42)], GOLD, 8)

# 灯りの腕：柱から上へふくらんで傘のつけ根へ。うずまきの支えは腕と柱の両方につく
arm = [(.0, 0, 4.78), (.18, 0, 5.18), (.48, 0, 5.62), (.86, 0, 5.80), (1.10, 0, 5.76), (1.15, 0, 5.62)]
tube(curve(arm, 2), .034, IRON, 6)
sp = [(.05, 0, 4.42), (.34, 0, 4.72), (.52, 0, 5.10), (.44, 0, 5.36), (.29, 0, 5.30), (.30, 0, 5.16), (.38, 0, 5.17)]
tube(curve(sp, 2), .021, IRON, 5)
box((.475, 0, 5.50), (.035, .05, .30), GOLD, 0, (0, 16, 0))
# 笠：ほうろうの広い笠。ふちは内にも面があり、中に電球
lx = 1.15
lathe([(.055, 5.66), (.075, 5.62), (.085, 5.56), (.15, 5.53), (.34, 5.41), (.40, 5.335), (.40, 5.30), (.375, 5.30), (.32, 5.40), (.12, 5.49), (.06, 5.50)], KASA, 10, (lx, 0, 0))
lathe([(.377, 5.305), (.370, 5.34), (.312, 5.395), (.11, 5.47)], SHIRO, 10, (lx, 0, 0))
lathe([(.06, 5.302), (.14, 5.33), (.15, 5.39), (.08, 5.48)], HI, 8, (lx, 0, 0))

# 旗の腕（-X 側）と旗
tube([(0, 0, 3.98), (-.80, 0, 3.98)], .019, IRON, 6)
tube([(0, 0, 3.66), (-.13, 0, 3.90), (-.34, 0, 3.98)], .014, IRON, 5)
ball((-.82, 0, 3.98), .042, GOLD, 1)
xs = [-.12, -.28, -.44, -.60, -.76]
wav = lambda x, z: .05 * math.sin((x + .1) * 9 + z * 2.2) * (4.02 - z)
low = [2.86, 3.0, 3.14, 3.0, 2.86]
fl = [[(x, wav(x, z), z) for z in (4.0, 3.75, 3.42, lo)] for x, lo in zip(xs, low)]
f = cloth(fl, .014, AKA, "hata")
for s in (-1, 1):                                                     # 旗の印：フィルムのリール
    c = V((-.44, s * .012 + wav(-.44, 3.62), 3.62))
    o = lathe([(.155, -.012), (.155, .012)], SHIRO, 10, c, (90, 0, 0))
    lathe([(.022, -.003), (.022, .003)], IRON, 5, c + V((0, s * .012, 0)), (90, 0, 0))
    for k in range(4):
        q = math.radians(45 + 90 * k)
        lathe([(.04, -.003), (.04, .003)], IRON, 6, c + V((.09 * math.cos(q), s * .012, .09 * math.sin(q))), (90, 0, 0))
save(HERE, "gaitou")
