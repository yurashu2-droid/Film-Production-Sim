"""矢印の案内板の、板と脚。板の面（y = ±0.045）には何も付けない。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
import random
start()
KABE, WOOD, WOOD2 = mat("kabe", "#4e777c"), mat("wood", "#9A6234"), mat("wood2", "#C79A5E")
IRON, TIN, RED = mat("iron", "#3A4450", .5), mat("tin", "#8FA5A8", .5), mat("red", "#97392b")
SAND, SAND2, BLK, CREAM = mat("sand", "#B9A67C"), mat("rope", "#E9DDC2"), mat("black", "#2C313A"), mat("cream", "#EFEBE0")
HI = mat("hi", "#FFE3A0", .4, 0, 3)
C, W, H = 1.41, 1.58, .54
box((0, 0, C), (W, .09, H), KABE, 0, name="kabe")
# 枠：四方を厚い木で囲う（板の面には、かぶせない）
for s in (-1, 1):
    box((s * .82, 0, C), (.06, .15, H + .12), WOOD, .010, name="waku")
box((0, 0, C - H / 2 - .03), (W, .14, .06), WOOD, .010, name="waku")
box((0, 0, C + H / 2 + .02), (W, .14, .04), WOOD, .008, name="waku")
# 角の金具：枠の前と後ろにL字（枠の幅の中だけ）
for sx in (-1, 1):
    for sz in (-1, 1):
        for sy in (-1, 1):
            z = C + sz * (.302 if sz < 0 else .292)
            w = .046 if sz < 0 else .030
            x = sx * .822
            L = [(0, 0), (0, .15), (.046, .15), (.046, w), (.16, w), (.16, 0)]
            P = [(sx * (.846 - a), C + sz * ((.328 if sz < 0 else .312) - b)) for a, b in L]
            prism(P, .016, IRON, (0, sy * .073, 0), name="kanagu")
# 脚：板の中を通って高さ 1.5 まで。右の脚は折れて、そえ木をしばってある
for x in (-.52, .52):
    box((x, 0, .79 if x < 0 else .805), (.085, .075, 1.42 if x < 0 else 1.39), WOOD, .008, name="ashi")
    for s in (-1, 1):                                                    # 板の下のほおづえ
        box((x + s * .085, 0, 1.045), (.035, .05, .19), WOOD2, 0, (0, s * 40, 0), name="hoozue")
box((-.52, 0, .045), (.12, .29, .09), WOOD2, .010, name="dodai")
box((.52, 0, .085), (.12, .29, .07), WOOD2, .010, name="dodai")
box((0, 0, .30), (1.0, .04, .07), WOOD, .008, (0, -1.5, 0), name="nuki")
move(box((.545, -.045, .60), (.07, .03, .40), WOOD2, .006, name="soegi"), rot=(0, 3, 0), about=(.545, 0, .6))
for z in (.47, .72):
    box((.533, -.010, z), (.125, .112, .035), SAND2, 0, (0, 4, 0), name="himo")
# 右の脚は短いので、カチンコをかませて高さを合わせてある
box((.52, -.02, .0275), (.26, .245, .055), BLK, 0, name="kachinko")
for i in range(4):
    prism([(-.026, -.0275), (.006, -.0275), (.030, .0275), (-.002, .0275)], .008, CREAM, (.421 + i * .065, -.1425, .0275), name="kachinko_shima")


# 重しの砂袋：土台をまたいで、くたっとたれる
def fukuro(x, z, d, m):
    rs = []
    for t, r, dz in ((-1, .35, .30), (-.86, .8, .35), (-.4, 1, .9), (0, .88, 1.0), (.4, 1, .9), (.86, .8, .35), (1, .35, .30)):
        rs.append([(x + t * .15, .072 * r * math.cos(2 * math.pi * i / 6), max(d, z + (dz - 1) * .07 + .045 * r * math.sin(2 * math.pi * i / 6))) for i in range(6)])
    loft(rs, m, name="sunabukuro")


def fukuro2(x, m, z):
    """脚の横、土台の上に置いた袋（口をしばってある）。"""
    prof = [(-.135, .035), (-.12, .062), (0, .070), (.12, .062), (.135, .035)]
    loft([[(x + 1.0 * r * math.cos(2 * math.pi * i / 6), y, z + .8 * r * math.sin(2 * math.pi * i / 6)) for i in range(6)] for y, r in prof], m, name="sunabukuro")
    lathe([(.016, 0), (.030, .035)], RED, 5, (x, -.02, z + .045), (18, 0, 0), name="kuchi")


fukuro2(-.625, SAND, .054)
fukuro2(-.418, SAND, .054)
fukuro2(.418, SAND, .110 + .0)
# ブリキの小さなひさし：山形の1枚。まん中に継ぎ目、はしが1か所めくれる
bm = bmesh.new()
xs = (-.86, -.30, .25, .74, .86)
g = [[bm.verts.new((x, y, z + (.018 if (x == .86 and y < 0) else 0) + (0 if y else 0) + dz)) for x in xs] for y, z, dz in ((-.15, 1.722, 0), (0, 1.768, 0), (.15, 1.722, 0), (.15, 1.722, .010), (0, 1.768, .012), (-.15, 1.722, .010))]
for a, b in zip(g, g[1:] + g[:1]):
    for i in range(len(xs) - 1):
        bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
for i in (0, -1):
    bm.faces.new([r[i] for r in g])
o = obj(bm, TIN, "hisashi")
paint(o, RED, lambda c, n: .25 < c.x < .74 and c.y < 0)
for x in (-.30, .25):
    for s in (-1, 1):
        box((x, s * .075, 1.758), (.03, .165, .012), TIN, 0, (-s * 17, 0, 0), name="tsugime")
for x in (-.60, 0, .60):
    box((x, 0, 1.735), (.05, .06, .05), WOOD2, 0, name="tsuka")
# 電球2つ：ひさしの前の内側から下がる（板の面より前・上にある）
for x in (-.42, .47):
    lathe([(.020, 0), (.016, .030)], BLK, 6, (x, -.108, 1.712), name="socket")
    ball((x, -.108, 1.697), .029, HI, 2, (1, 1, 1.05), name="hi")
save(HERE, "yajirushi")
