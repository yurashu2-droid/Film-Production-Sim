"""書類の棚：図面用の大きな引き出し。1つから、着ぐるみのしっぽが出ている。上の面は z = 1.0 で平ら。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
WOOD, WOOD2, WOOD3 = mat("wood", "#A8754A"), mat("wood2", "#94653F"), mat("wood3", "#BC8A58")
DARK, TEAL, CREAM = mat("dark", "#4A342A"), mat("teal", "#4E777C"), mat("cream", "#E9DDBB")
BRASS, RED, GREEN, YEL = mat("brass", "#C99A3E", .4, .3), mat("red", "#A8402F"), mat("green", "#6E9A5B"), mat("yellow", "#DDAA45")

# 天板（板3枚）、胴、台輪、角の柱
for i in range(3):
    box((0, -.40 + i * .40, .97), (2.30, .398, .06), (WOOD, WOOD, WOOD2)[i], .006)
box((0, 0, .925), (2.22, 1.13, .035), DARK, .008)
box((0, .02, .055), (2.12, 1.02, .11), DARK, .012)
box((0, .0225, .51), (2.12, 1.025, .80), DARK, 0)
for x in (-1.065, 1.065):
    for y in (-.485, .525):
        box((x, y, .51), (.09, .09, .80), WOOD2, .012)
    for z in (.17, .85):                                                # 横のかまち
        box((x, .02, z), (.07, .94, .10), WOOD2, .008)
    box((x, .02, .51), (.06, .07, .60), WOOD2, .006)
    for y in (-.22, .27):
        box((x * .998, y, .51), (.036, .40, .58), TEAL, .008)
box((0, .53, .51), (2.05, .03, .78), WOOD3, .006)                        # うしろの板と桟
for x in (-.36, .36):
    box((x, .55, .51), (.07, .03, .78), WOOD2, .006)
# 縦の仕切り
XB = (-1.02, -.35, .35, 1.02)
for x in XB[1:3]:
    box((x, -.49, .51), (.05, .06, .78), WOOD2, .006)

ZB = (.13, .33, .53, .715, .895)                                         # 下ほど深い


def face(x, z, w, h, m, y=-.505, lab=CREAM, r=0):
    """引き出しの前板。取っ手つきの札入れ"""
    o = [box((x, y, z), (w, .035, h), m, .012)]
    o += [box((x, y - .020, z + h * .12), (.17, .012, .075), BRASS, .004), box((x, y - .026, z + h * .14), (.13, .008, .045), lab, 0)]
    o += [lathe([(.030, -.05), (.036, 0), (.030, .05)], BRASS, 6, (x, y - .028, z - h * .18), (0, 90, 0))]
    if r:
        for q in o:
            move(q, about=(x, y, z), rot=(0, r, 0))
    return o


COL = (WOOD, WOOD3, WOOD, WOOD2)
LAB = (CREAM, RED, CREAM, YEL, CREAM, TEAL)
for c in range(3):
    for k in range(4):
        x, w = (XB[c] + XB[c + 1]) / 2, XB[c + 1] - XB[c] - .065
        z, h = (ZB[k] + ZB[k + 1]) / 2, ZB[k + 1] - ZB[k] - .018
        if c == 2 and k == 2:
            continue                                                    # しっぽの引き出し
        y = -.505 - (.035 if (c, k) == (0, 1) else 0)                    # 少し開いたままの物
        face(x, z, w, h, TEAL if (c, k) == (1, 0) else COL[(c * 3 + k) % 4], y, LAB[(c * 2 + k) % 6], (0, 0, 0, 2)[(c + k) % 4] * (c == 1))
for x, y in ((-.92, -.545), ):                                          # すきまからのぞく書類
    for i, m in enumerate((CREAM, YEL)):
        box((x + .14 * i, y + .03, .528), (.12, .05, .035), m, 0, (0, 6 - 14 * i, 0))
# ばんそうこうで留めた割れた前板
for a in (35, -35):
    box((-.52, -.526 - (.004 if a > 0 else 0), .80), (.15, .010, .036), CREAM, 0, (0, a, 0))
# 札のかわりの絵の印：星・月・爆発
def st(n, a, b):
    return [((a if i % 2 == 0 else b) * math.sin(math.pi * i / n), (a if i % 2 == 0 else b) * math.cos(math.pi * i / n)) for i in range(2 * n)]
prism(st(5, .060, .026), .012, YEL, (-.17, -.526, .225))
prism(st(8, .055, .030), .012, RED, (.17, -.526, .635))

# 開いた引き出し（箱ごと前へ）
x, w = (XB[2] + XB[3]) / 2, XB[3] - XB[2] - .065
z, h = (ZB[2] + ZB[3]) / 2, ZB[3] - ZB[2] - .018
D = .20
face(x, z - .012, w, h - .012, WOOD3, -.505 - D)
for s in (-1, 1):
    box((x + s * (w / 2 - .02), -.505 - D / 2, z - .02), (.022, D + .06, h * .72), WOOD2, 0)
box((x, -.505 - D / 2, z - h / 2 + .022), (w - .04, D + .06, .018), WOOD2, 0)
# 中の布と、しっぽ（怪獣の着ぐるみ）：ふちをこえて、床までたれる
soft(ball((x - .15, -.58, z + .02), .10, RED, 1, (1.25, .8, .75)))
soft(ball((x + .20, -.58, z + .01), .09, YEL, 1, (1.0, .9, .8)))
# 開いた服の袖
soft(tube([(x - .18, -.62, z + .06), (x - .20, -.735, z + .095), (x - .215, -.765, z - .01), (x - .21, -.76, z - .13)], [.055, .045, .045, .058], RED, 7))
lathe([(.062, 0), (.062, .035)], CREAM, 7, (x - .21, -.76, z - .155))
path = curve([(x + .03, -.52, z + .02), (x + .04, -.64, z + .10), (x + .05, -.755, z + .09), (x + .06, -.83, z - .06), (x + .05, -.835, z - .28), (x + .02, -.86, .165), (x - .08, -.90, .075), (x - .24, -.90, .055), (x - .38, -.86, .05), (x - .44, -.80, .09)], 2)
n = len(path)
rr = [.105 - .085 * (i / (n - 1)) for i in range(n)]
t = soft(tube(path, rr, GREEN, 8), 45)
P = [V(p) for p in path]
for i in range(3, n - 1):                                                # 背びれと、おなかの帯
    d = (P[min(i + 1, n - 1)] - P[i - 1]).normalized()
    o = V((0, -1, 0)) if P[i].z > .12 else V((0, -.35, 1))
    if P[i].z > z + .05:
        o = V((0, -.35, 1))
    o = (o - d * o.dot(d)).normalized()
    q = lathe([(rr[i] * .55, 0), (.004, rr[i] * 1.0 + .012)], YEL, 4)
    q.data.transform(Matrix.Translation(P[i] + o * rr[i] * .82) @ o.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Diagonal((1, .55, 1, 1)))
# 右の横：洗たくばさみで下げた札（足の形）。
box((1.088, -.22, .60), (.012, .24, .28), CREAM, 0, (4, 0, 0))
prism([(-.05, -.08), (.05, -.08), (.07, .02), (.045, .08), (.02, .03), (0, .09), (-.02, .03), (-.045, .08), (-.07, .02)], .012, GREEN, (1.097, -.22, .59), (0, 0, 90))
box((1.096, -.23, .735), (.03, .03, .07), RED, 0)
save(HERE, "sha_hikidashi")
