"""古タイヤ1本（寝かせた形、床が z = 0）。taiya_a と taiya_b で使う。504 三角形。"""
import math
from kit import *                                                     # noqa: F403


def taiya(R=.35, w=.2, line=None, worn=(), ue=True, shita=True):
    """R 外の半径、w 幅、line 横の輪の色、worn 溝がすり減った山の番号。
    ue / shita を False にすると、重なって見えない、山の内がわの端を省く。"""
    RUB, LUG, IN = mat("rubber", "#33383F"), mat("lug", "#4B525B"), mat("inside", "#24272C")
    N, r0 = 12, .20
    prof = [(r0, .016), (R - .075, 0), (R - .03, .032), (R - .03, w - .032), (R - .075, w), (r0, w - .016), (r0 + .07, w / 2)]
    o = lathe(prof + prof[:1], RUB, N, cap=False, name="tire")
    paint(o, IN, lambda c, n: c.x * n.x + c.y * n.y < -.02 and math.hypot(c.x, c.y) < r0 + .05 and .012 < c.z < w - .012)
    if line:
        paint(o, line, lambda c, n: abs(n.z) > .8)
    out = [o]
    for row in (0, 1):
        for i in range(N):
            a0 = 2 * math.pi * (i + .5 * row) / N
            h, k = .62 * math.pi / N, .13
            Rt = R - (.013 if (row, i) in worn else 0)
            sec = [(R - .052, w * .535, 0), (Rt, w * .535, 0), (Rt, w - .040, k * .8), (R - .048, w - .002, k), (R - .075, w - .012, k)]
            if not (ue if row else shita):
                sec = sec[:4]
            bm = bmesh.new()
            v = [[bm.verts.new((r * math.cos(a0 + s * h + sk), r * math.sin(a0 + s * h + sk), z if row else w - z)) for r, z, sk in sec] for s in (-1, 1)]
            bm.faces.new(v[0]); bm.faces.new(v[1])
            for j in range(len(sec) - 1):
                bm.faces.new((v[0][j], v[0][j + 1], v[1][j + 1], v[1][j]))
            out.append(obj(bm, LUG, "lug"))
    return out


def put(parts, loc, rot=(0, 0, 0)):
    for o in parts:
        move(o, loc, rot)
