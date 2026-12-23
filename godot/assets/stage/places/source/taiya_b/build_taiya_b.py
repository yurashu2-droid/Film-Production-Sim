import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
for q in ("dougu", "koon", "taiya_a"):
    sys.path.insert(0, os.path.join(HERE, "..", q))
from kit import *                                                     # noqa: E402,F403

from taiya_buhin import taiya, put                                    # noqa: E402

start()
W = .24
SX, SY = -.375, .115
put(taiya(w=W, worn=((0, 4), (1, 9)), ue=False, shita=False), (SX, SY, 0), (0, 0, 8))
put(taiya(w=W, R=.342, ue=False, shita=False), (SX - .025, SY - .01, W - .002), (0, 0, 33))
put(taiya(w=W, line=mat("whitewall", "#B9B3A3"), shita=False), (SX + .012, SY + .008, 2 * W - .004), (0, 0, 17))
# 寄りかかる1本：軸を AX の向きに立て、上を山のほうへ T 度たおす
AZ, T, R4 = -34, 27, .355
t4 = taiya(R=R4, w=.20, worn=((0, 6), (0, 7), (1, 6)))
B = Euler((0, 0, math.radians(AZ))).to_matrix() @ Euler((0, math.radians(90 - T), 0)).to_matrix()
top = 3 * W - .004
ax = B @ V((0, 0, 1))                                                 # 穴の向き（外へ）
hd = V((ax.x, ax.y, 0)).normalized()
cz = R4 * math.cos(math.radians(T)) + .1 * math.sin(math.radians(T)) - .012
dist = .30 + (top - cz) * math.tan(math.radians(T)) + .1 / math.cos(math.radians(T)) + .035
C = V((SX, SY, cz)) + hd * dist
for o in t4:
    o.data.transform(Matrix.Translation(C) @ B.to_4x4() @ Matrix.Translation((0, 0, -.1)))
# すべり止めの角材
WOOD = mat("wood", "#9A6A40")
g = V((C.x, C.y, 0)) + hd * .20
box((g.x + .02, g.y - .01, .035), (.085, .30, .07), WOOD, .010, (0, 0, AZ + 6), (.8, 1), name="kusabi")

# すずめの水飲み：ふせて置いた古いホイールの皿に、雨水
CAP, MIZU = mat("hubcap", "#A9B2B8", .4), mat("mizu", "#5FA3B5", .3)
lathe([(.085, 0), (.150, .040), (.128, .040), (.105, .024)], CAP, 9, (.595, .02, 0), name="sara")
lathe([(.110, .020), (.114, .030)], MIZU, 9, (.595, .02, 0), name="mizu")
# すずめ3羽
BR, BK, CR, WH, BD = mat("suzume", "#8A5230"), mat("suzume_kuro", "#24272C"), mat("suzume_hara", "#E9DCC3"), mat("suzume_hoho", "#F4F0E6"), mat("suzume_se", "#A9764A")
KUCHI = mat("kuchibashi", "#D09A3E")
def suzume(sleep=False, s=1.0):
    b = lathe([(.030, 0), (.056, .022), (.060, .058), (.050, .084), (.047, .108), (.034, .134), (.012, .144)], CR, 8, name="bird")
    for v in b.data.vertices:
        if v.co.z < .07:
            v.co.y = v.co.y * 1.12 + .006                             # ふくらんだ腹と背
    paint(b, BD, lambda c, n: c.y > .012 and c.z < .084)
    paint(b, WH, lambda c, n: .084 < c.z < .112)
    paint(b, BR, lambda c, n: c.z > .112 or (c.z > .084 and c.y > .025))
    out = [b]
    paint(b, BK, lambda c, n: .068 < c.z < .084 and c.y < -.035 and abs(c.x) < .02)       # のど
    out.append(lathe([(.013, 0), (.002, .026)], KUCHI, 4, (0, -.043, .099), (97, 0, 0), name="beak"))
    for sg in (-1, 1):
        out.append(box((sg * .0350, -.0330, .094), (.016, .012, .016), BK, 0, (0, 45, sg * 45), name="hoho"))                # ほおの黒い点
        if sleep:
            out.append(box((sg * .0225, -.0405, .1135), (.017, .006, .004), BK, 0, (0, sg * 14, sg * 28), name="eye"))
        else:
            out.append(ball((sg * .0225, -.038, .1155), .0098, BK, 0, name="eye"))
        out.append(loft([[(sg * .050, -.022, .066), (sg * .066, .000, .070), (sg * .046, .030, .070)], [(sg * .052, -.012, .030), (sg * .068, .016, .026), (sg * .048, .042, .030)], [(sg * .036, .062, .014), (sg * .040, .066, .012), (sg * .034, .066, .016)]], BR, name="wing"))
    out.append(box((0, .085, .026), (.030, .070, .010), BR, 0, (14, 0, 0), name="tail"))
    for o in out:
        move(o, scale=(s, s, s))
    return out
rin = .20 * math.cos(math.pi / 12)
side = V((-hd.y, hd.x, 0))
for u, sleep, yaw, roll, s in ((-.124, False, -14, 7, 1.16), (.002, True, 4, 9, 1.24), (.126, False, 16, -6, 1.13)):
    down = math.sqrt(rin ** 2 - u * u)
    p = C + side * u - (B @ V((-1, 0, 0))) * 0
    up = (V((0, 0, 1)) - ax * ax.z).normalized()
    p = C + side * u - up * (down + .004 - abs(u) * .10) + ax * .055
    for o in suzume(sleep, s):
        o.data.transform(Matrix.Translation(p) @ Euler((0, math.radians(roll), math.radians(AZ + 90 + yaw))).to_matrix().to_4x4())
print("4本目", [round(q, 3) for q in C], "軸", [round(q, 2) for q in ax])
save(HERE, "taiya_b")
