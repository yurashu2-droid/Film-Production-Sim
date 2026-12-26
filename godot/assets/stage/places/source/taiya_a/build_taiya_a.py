import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
for q in ("dougu", "koon", "taiya_a"):
    sys.path.insert(0, os.path.join(HERE, "..", q))
from kit import *                                                     # noqa: E402,F403

from taiya_buhin import taiya, put                                    # noqa: E402

start()
OLD = mat("whitewall", "#B9B3A3")
put(taiya(worn=((0, 2), (0, 3), (1, 2)), ue=False, shita=False), (.012, -.006, 0), (0, 0, 4))
put(taiya(R=.34, ue=False, shita=False), (-.022, .012, .198), (0, 0, 21))
put(taiya(worn=((1, 8), (0, 9)), ue=False, shita=False), (.018, .010, .396), (0, 0, 47))
put(taiya(R=.342, line=OLD, shita=False), (-.008, -.012, .598), (1.5, -1.5, 12))
SOIL, ORG, ODK, LEAF, LEAF2 = mat("soil", "#6B4A35"), mat("carrot", "#E8792B"), mat("carrot_top", "#C25F22"), mat("leaf", "#4F9A45"), mat("leaf2", "#79B74B")
s = lathe([(.228, .772), (.15, .788), (.06, .80)], SOIL, 9, (-.008, -.012, 0), name="soil")
for i, v in enumerate(s.data.vertices):
    v.co.z += .010 * math.sin(i * 2.3)
# にんじん5本：x, y, 頭の高さ, 太さ, かたむき, 葉の長さ
for n, (x, y, z, r, tx, ty, L) in enumerate([(-.095, -.075, .845, .047, 10, -10, .15), (.085, -.095, .832, .042, 12, 12, .14), (.10, .055, .850, .046, -8, 12, .145), (-.075, .085, .838, .040, -12, -10, .16), (.0, -.005, .868, .052, 3, -4, .155)]):
    g = [lathe([(r * .82, -.10), (r, -.03), (r * .78, -.004), (r * .3, -.012)], ORG, 6, name="carrot")]
    paint(g[0], ODK, lambda c, _: c.z > -.012)
    for j in range(3):
        a = j * 2.094 + n * .9
        d, sd = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        l = L * (1, .84, .92)[j]
        # 茎から広がる、ぎざぎざの角ばった葉（まん中の折れた、うらおもてのある板）
        c0, c1, c2 = d * .004 + V((0, 0, -.014)), d * .038 + V((0, 0, l * .62)), d * .085 + V((0, 0, l * (.98 - .1 * j)))
        bm = bmesh.new()
        mid = [bm.verts.new(c0), bm.verts.new(c0.lerp(c1, .45)), bm.verts.new(c1), bm.verts.new(c2)]
        back = bm.verts.new(c1 + d * .012 - V((0, 0, .02)))
        for sg in (-1, 1):
            e = [bm.verts.new(c0.lerp(c1, .75) + sd * sg * .040 + V((0, 0, .012))), bm.verts.new(c1 + sd * sg * .017), bm.verts.new(c1.lerp(c2, .45) + sd * sg * .032 + V((0, 0, .010)))]
            for f in ((mid[1], mid[2], e[0]), (mid[2], e[1], e[0]), (mid[2], mid[3], e[2]), (mid[2], e[2], e[1])):
                bm.faces.new(f)
            for f in ((back, mid[1], e[0]), (back, e[0], e[1]), (back, e[1], e[2]), (back, e[2], mid[3])):
                bm.faces.new(f)
        q = obj(bm, LEAF2 if (n + j) % 3 == 0 else LEAF, "leaf")
        g.append(q)
        g.append(tube([c0, c0.lerp(c1, .5)], .006, LEAF2, 3, name="stem"))
    for o in g:
        move(o, (x, y, z), (tx, ty, n * 25))
save(HERE, "taiya_a")
