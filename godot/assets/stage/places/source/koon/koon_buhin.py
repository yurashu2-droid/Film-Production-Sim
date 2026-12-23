"""カラーコーン1本。koon と koon_saku で使う。"""
import math
from kit import *                                                     # noqa: F403


def koon(x=0, y=0, yaw=0, tip=(.022, -.010), dent=5):
    RED, SHADE, WHITE, BASE, HOLE = mat("cone", "#D9532F"), mat("cone_worn", "#B8442B"), mat("band", "#EDE8DA"), mat("base", "#3D434B"), mat("hole", "#2B2D33")
    def sq(h, z, c=.055):
        return [(h, -h + c, z), (h, h - c, z), (h - c, h, z), (-h + c, h, z), (-h, h - c, z), (-h, -h + c, z), (-h + c, -h, z), (h - c, -h, z)]
    b = loft([sq(.2, 0), sq(.2, .038), sq(.176, .056)], BASE, name="base")
    prof = [(.158, .05), (.142, .088), (.119, .235), (.127, .238), (.106, .372), (.098, .375),
            (.085, .455), (.092, .458), (.074, .575), (.066, .578), (.047, .690), (.030, .682), (.030, .60)]
    bm = bmesh.new()
    rs = []
    for k, (r, z) in enumerate(prof):
        ring = []
        for i in range(8):
            a = 2 * math.pi * (i + .5) / 8
            px, py, pz = r * math.cos(a), r * math.sin(a), z
            if k >= 10:                                               # つぶれた先：片側がへこみ、かしぐ
                px, py = px * 1.12 + tip[0], py * .62 + tip[1]
                pz += .030 * math.cos(a - 2.2) - (.028 if i == 1 else 0)
            if k in (5, 6) and i in (dent, dent + 1):                 # ぶつけたへこみ
                px, py = px * .84, py * .84
            ring.append(bm.verts.new((px, py, pz)))
        rs.append(ring)
    for k in range(len(rs) - 1):
        for i in range(8):
            f = bm.faces.new((rs[k][i], rs[k][(i + 1) % 8], rs[k + 1][(i + 1) % 8], rs[k + 1][i]))
            f.material_index = 1 if k in (2, 3, 4, 6, 7, 8) else 3 if k == 11 else 2 if (k == 0 or (k, i) in ((1, 5), (1, 6), (5, dent))) else 0
    bm.faces.new(rs[-1]).material_index = 3
    c = obj(bm, RED, "cone")
    for m in (WHITE, SHADE, HOLE):
        c.data.materials.append(m)
    for o in (b, c):
        move(o, (x, y, 0), (0, 0, yaw))
