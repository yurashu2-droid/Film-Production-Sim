"""黄色と黒の車止めと、だれかが編んだ毛糸の帽子。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
import random
start()
YEL, BLK, IRON, GRAY = mat("yellow", "#E0AE3C"), mat("black", "#2C313A"), mat("iron", "#6C7780", .5), mat("gray", "#A9A79C")
RED, CREAM, TEAL = mat("red", "#C04A36"), mat("cream", "#EFE3CB"), mat("teal", "#4E777C")
N, R = 8, .086
# 台：床に留めた鉄の丸い座
lathe([(.118, 0), (.118, .016), (.098, .026)], IRON, N, name="dai")
for i in range(3):
    a = math.pi / 2 + i * math.pi * 2 / 3
    lathe([(.013, .018), (.010, .036)], BLK, 4, (.104 * math.cos(a), .104 * math.sin(a), 0))
# 柱：ななめのしま（傾いた輪をつないで色を分ける）。まん中が、車に当てられて少しへこむ
rs, zs = [], [.02, .07, .185, .30, .415, .53, .645]
for k, z in enumerate(zs):
    t = 0 if k == 0 else .42
    r = R if k < 7 else R * .8
    ring = []
    for i in range(N):
        a = 2 * math.pi * (i + .5) / N
        x, y = r * math.cos(a), r * math.sin(a)
        if k == 2 and y < -.05:
            y += .022
        ring.append((x, y, z + (x * t if k else 0)))
    rs.append(ring)
o = loft(rs, YEL, name="hashira")
band = lambda c, n: c.z - c.x * .42                                       # noqa: E731
paint(o, BLK, lambda c, n: any(a < band(c, n) < b for a, b in ((.07, .185), (.30, .415), (.53, .645))))
# prism([(-.032, -.018), (.018, -.026), (.040, .006), (.008, .024), (-.028, .016)], .012, GRAY, (-.006, -.0665, .235), (0, 0, 0), 0, "hage")
# 帽子：折り返し（うね）・丸い山・たれ耳・ひも・ぽんぽん。少しかたむけてかぶせる
def une(prof, m, n=12, d=.007, name="boushi"):
    return loft([[((r + (d if i % 2 else -d)) * math.cos(2 * math.pi * i / n), (r + (d if i % 2 else -d)) * math.sin(2 * math.pi * i / n), z) for i in range(n)] for r, z in prof], m, name=name)
B = [une([(.098, .585), (.110, .615), (.094, .652)], CREAM)]
B.append(une([(.097, .640), (.098, .680), (.086, .725), (.055, .762), (.015, .775)], RED, 12, .002))
paint(B[1], TEAL, lambda c, n: .66 < c.z < .705)
B.append(ball((.0, 0, .800), .042, CREAM, 2, name="ponpon"))
for i, v in enumerate(B[2].data.vertices):
    v.co = V((0, 0, .8)) + (v.co - V((0, 0, .8))) * (1.08 if i % 2 else .95)
for s in (-1, 1):
    B.append(prism([(-.034, .03), (.034, .03), (.026, -.035), (0, -.058), (-.026, -.035)], .016, RED, (s * .101, 0, .585), (0, 0, 90), 0, "mimi"))
    B.append(tube([(s * .101, 0, .535), (s * .100, -.012, .42)], [.007, .013], CREAM, 3, "himo"))
for q in B:
    move(q, (0, 0, .008), (5, -5, 0), (0, 0, .64))
save(HERE, "kurumadome")
