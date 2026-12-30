"""区のフォークリフトと、重すぎる銅像。車はまっすぐ立てて組み、最後に前輪の軸のまわりで前へ倒す。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
WHITE, GREEN, DGREEN = mat("white", "#EEF0EC", .55), mat("green", "#2F7D4F", .55), mat("dgreen", "#235C3E", .6)
IRON, DARK, STONE = mat("iron", "#7C868C", .5), mat("dark", "#2B2F38", .8), mat("stone", "#B9B4A6", .9)
BRZ, BRL, PAT = mat("bronze", "#8A5B36", .5), mat("bronze_l", "#B27A45", .45), mat("patina", "#6FA38F", .8)
SEAT, SAND, TERRA = mat("seat", "#6B4A3A", .85), mat("sand", "#D9CBA3", .95), mat("terra", "#C2653A", .85)
YEL, HI = mat("yellow", "#E5B53C", .6), mat("hi_akaritou", "#FFB03A", .4, 0, 2.2)

_box = box


def box(c, size, m, bevel=.008, *a, **k):
    """小さい部品の、見えない面取りをやめて三角形を節約する。"""
    return _box(c, size, m, bevel if bevel >= .012 or max(size) > .7 and bevel >= .01 else 0, *a, **k)


TILT, YA, ZA, SAG = 9.5, -.45, .30, .285      # 傾き、前の車軸の y と高さ、つぶれた後の軸の高さ
WB = 1.50
S, C = math.sin(math.radians(TILT)), math.cos(math.radians(TILT))


def T(p):
    y, z = p[1] - YA, p[2] - ZA
    return (p[0], YA + y * C - z * S, SAG + y * S + z * C)


def bar(a, b, w, d, m, bevel=.008, name="bar"):
    """2点の間の角材（yz の面の中で傾く）。"""
    a, b = V(a), V(b)
    v = b - a
    rx = -math.degrees(math.atan2(v.y, v.z))
    ry = math.degrees(math.asin(max(-1, min(1, v.x / v.length))))
    return box((a + b) / 2, (w, d, v.length), m, bevel, (rx, ry, 0), name=name)


def band(pts, h, t, m, closed=True, name="band"):
    """帯。pts は (x, y, z) の道のり（上から見て反時計回り）。h 高さ、t 厚み。"""
    p = [V(q) for q in pts]
    n = len(p)
    bm = bmesh.new()
    rs = []
    for i, q in enumerate(p):
        a = p[(i - 1) % n] if closed or i else p[0]
        b = p[(i + 1) % n] if closed or i < n - 1 else p[-1]
        d = (b - a).normalized()
        o = V((d.y, -d.x, 0)).normalized() * t
        up = V((0, 0, h / 2))
        rs.append([bm.verts.new(k) for k in (q - up, q + o - up, q + o + up, q + up)])
    for i in range(n if closed else n - 1):
        a, b = rs[i], rs[(i + 1) % n]
        for j in range(4):
            bm.faces.new((a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]))
    if not closed:
        bm.faces.new(rs[0]); bm.faces.new(rs[-1])
    return obj(bm, m, name)


def leaf_mark(loc, rot, r=.12):
    """区のしるし：白い丸に葉っぱ1枚。向きは prism と同じ（手前 -Y）。"""
    k = [(r * math.cos(math.pi * i / 5), r * math.sin(math.pi * i / 5)) for i in range(10)]
    prism(k, .02, WHITE, loc, rot, name="mark")
    f = Euler([math.radians(a) for a in rot]).to_matrix() @ V((0, -.012, 0))
    q = [(-.62, -.62), (-.50, -.45), (-.55, .05), (-.2, .45), (.55, .6), (.45, -.15), (.05, -.5), (-.42, -.53)]
    prism([(x * r, z * r) for x, z in q], .012, GREEN, V(loc) + f, rot, name="leaf")
    prism([(-.5 * r, -.45 * r), (.32 * r, .40 * r), (.36 * r, .36 * r), (-.45 * r, -.5 * r)], .012, WHITE, V(loc) + f * 1.5, rot, name="vein")


def wheel(x, y, z, r, w, squash=0.0):
    s = 1 if x > 0 else -1
    rot = (0, 90 * s, 0)
    t = lathe([(r * .60, -w * .5), (r * .90, -w * .5), (r, -w * .32), (r, w * .32), (r * .90, w * .5), (r * .60, w * .5), (r * .56, w * .30)], DARK, 14, (x, y, z), rot, name="tire")
    # みぞ：接地面の肩に、太い山
    for i in range(7):
        a = 2 * math.pi * (i + .5) / 7
        box((x, y + math.cos(a) * r * .985, z + math.sin(a) * r * .985), (w * .62, .05, .035), DARK, 0, (math.degrees(a) - 90, 0, 0), name="tread")
    lathe([(r * .60, w * .2), (r * .60, w * .36), (r * .48, w * .38), (r * .40, w * .24), (r * .20, w * .24), (r * .17, w * .50), (.02, w * .54)], WHITE, 8, (x, y, z), rot, name="rim")
    for i in range(4):
        a = 2 * math.pi * (i + .5) / 4
        lathe([(.016, 0), (.012, .016)], IRON, 4, (x + s * w * .24, y + math.cos(a) * r * .30, z + math.sin(a) * r * .30), rot, name="nut")
    return t


# ---------------------------------------------------------------- 後ろの車輪と車体（まっすぐ立てた姿）
YR = YA + WB
for x in (-.43, .43):
    wheel(x, YR, .235, .235, .17)
tube([(-.40, YR, .235), (.40, YR, .235)], .045, IRON, 6)
box((0, YR, .42), (.20, .16, .44), IRON, .02)
tube([(-.44, YA, ZA), (.44, YA, ZA)], .06, IRON, 6)

box((0, .10, .33), (.70, 1.34, .24), DGREEN, .03, name="frame")
for s in (-1, 1):                                                       # 横の踏み段と床
    box((s * .44, .18, .30), (.20, .50, .05), IRON, .01, name="step")
    for y in (.02, .34):
        box((s * .42, y, .37), (.12, .05, .16), DGREEN, .01)
    box((s * .44, .18, .328), (.15, .42, .012), DARK, 0)
box((0, -.12, .465), (.98, .62, .05), IRON, .012, name="floor")
box((0, -.10, .495), (.66, .48, .015), DARK, 0, name="mat")
# 前の壁：上がすぼまった白い箱、緑の帯
box((0, -.54, .72), (.90, .20, .54), WHITE, .035, (0, 0, 0), (.94, .8), name="cowl")
box((0, -.54, .56), (.93, .225, .11), GREEN, .015, name="cowl_obi")
box((0, -.47, 1.005), (.84, .24, .07), DARK, .02, (14, 0, 0), name="dash")
for s in (-1, 1):                                                       # 前輪のどろよけ
    a = [math.radians(q) for q in (12, 38, 64, 90, 116, 142, 168)]
    out = [(YA + .375 * math.cos(q), ZA + .375 * math.sin(q)) for q in a]
    inn = [(YA + .335 * math.cos(q), ZA + .335 * math.sin(q)) for q in reversed(a)]
    prism(out + inn, .21, GREEN, (s * .46, 0, 0), (0, 0, 90), name="fender")
# 座席の箱（白。横に息ぬきのみぞと、しるし）
hood = box((0, .47, .67), (.88, .66, .42), WHITE, .035, (0, 0, 0), (.95, 1), name="hood")
box((0, .47, .885), (.90, .68, .035), GREEN, .012, name="hood_futa")
for s in (-1, 1):
    leaf_mark((s * .432, .36, .69), (0, 0, 90 * s), .115)
    for i in range(3):
        box((s * .428, .64, .60 + i * .07), (.03, .16, .028), DARK, 0, name="slit")
    box((s * .435, .17, .80), (.03, .03, .10), DARK, .006, name="latch")
# まるいおしり
rings = []
for z, w, yr in ((.30, .43, 1.18), (.40, .52, 1.31), (.60, .54, 1.41), (.80, .53, 1.40), (.94, .49, 1.35), (1.02, .42, 1.25)):
    k = [(-1, .0), (-1, .52), (-.93, .72), (-.74, .90), (-.40, .985), (0, 1), (.40, .985), (.74, .90), (.93, .72), (1, .52), (1, 0)]
    rings.append([(a * w, .74 + b * (yr - .74), z) for a, b in k])
butt = loft(rings, GREEN, name="weight")
cut(butt, lathe([(.305, -.7), (.305, .7)], DARK, 14, (0, YR, .235), (0, 90, 0)))
cut(butt, box((0, 1.40, .60), (.62, .16, .15), DARK, .02))
for i in range(4):
    box((-.225 + i * .15, 1.355, .60), (.045, .06, .16), DGREEN, .008, name="grill")
paint(butt, DGREEN, lambda c, n: n.z > .9)
for s in (-1, 1):                                                       # 後ろの灯
    box((s * .40, 1.25, .84), (.13, .10, .09), DARK, .012, (0, 0, s * -42))
    box((s * .418, 1.27, .84), (.095, .085, .06), TERRA, .01, (0, 0, s * -42))
box((0, 1.33, .43), (.15, .10, .10), IRON, .015, name="hook_dai")
tube(curve([(0, 1.36, .43), (0, 1.40, .42), (0, 1.425, .45), (0, 1.41, .49)], 2), .018, IRON, 6, name="hook")

# 座席：背が擦り切れて、中の綿が見える
box((0, .43, .955), (.50, .44, .12), SEAT, .035, (3, 0, 0), name="seat")
back = box((0, .675, 1.20), (.48, .12, .46), SEAT, .04, (-9, 0, 0), (.86, .9), name="seat_back")
for z in (1.08, 1.32):
    box((0, .622 + (z - 1.2) * .16, z), (.40, .012, .012), DARK, 0, (-9, 0, 0))
prism([(-.13, -.06), (-.09, .05), (-.02, .035), (.03, .08), (.10, .03), (.07, -.02), (.12, -.07), (.02, -.05), (-.05, -.09)], .02, SAND, (.05, .620, 1.215), (-9, 0, 0), name="wata")
box((-.12, .27, 1.009), (.16, .07, .012), YEL, 0, (3, 0, 25), name="tape")
box((-.12, .27, 1.012), (.07, .16, .012), YEL, 0, (3, 0, 25), name="tape")
for x in (-.15, .15):
    box((x, .70, .95), (.05, .05, .20), IRON, 0)

# ハンドル・てこ・足もと
tube([(-.12, -.44, 1.0), (-.12, -.20, 1.17)], .025, IRON, 6)
R = Euler((math.radians(-35), 0, 0)).to_matrix()
hub = V((-.12, -.19, 1.18))
ring = [hub + R @ V((.165 * math.cos(2 * math.pi * i / 12), .165 * math.sin(2 * math.pi * i / 12), 0)) for i in range(12)]
bm = bmesh.new()
rs = []
for i, p in enumerate(ring):
    o = (p - hub).normalized()
    u = R @ V((0, 0, 1))
    rs.append([bm.verts.new(p + (o * math.cos(q) + u * math.sin(q)) * .02) for q in [2 * math.pi * j / 5 for j in range(5)]])
for i in range(12):
    for j in range(5):
        bm.faces.new((rs[i][j], rs[i][(j + 1) % 5], rs[(i + 1) % 12][(j + 1) % 5], rs[(i + 1) % 12][j]))
obj(bm, DARK, "handle")
for a in (90, 210, 330):
    tube([hub, hub + R @ V((.16 * math.cos(math.radians(a)), .16 * math.sin(math.radians(a)), 0))], .013, IRON, 5)
ball(hub, .04, DARK, 1)
q = ring[2] + R @ V((0, 0, .035))
ball(q, .033, WHITE, 1, name="knob")
for i, m in enumerate((TERRA, YEL, WHITE)):
    x = .14 + i * .09
    tube([(x, -.42, 1.02), (x, -.36, 1.17 + .02 * (i % 2))], .011, IRON, 5)
    ball((x, -.355, 1.185 + .02 * (i % 2)), .03, m, 1)
box((.17, -.36, .53), (.10, .14, .025), DARK, .006, (35, 0, 0))

# 檻と屋根
RZ = 1.985
for s in (-1, 1):
    bar((s * .44, -.52, .92), (s * .43, -.33, RZ), .055, .065, GREEN, .012, "post_f")
    bar((s * .44, .84, .92), (s * .43, .80, RZ), .055, .065, GREEN, .012, "post_r")
    box((s * .44, .85, .955), (.10, .13, .03), IRON, .006)
    box((s * .44, .235, RZ + .015), (.07, 1.27, .07), GREEN, .015, name="roof_side")
for y in (-.385, .855):
    box((0, y, RZ + .015), (.95, .075, .075), GREEN, .015, name="roof_end")
for i in range(6):
    box((0, -.205 + i * .176, RZ + .012), (.84, .055, .035), WHITE, .006, (18, 0, 0), name="roof_san")
for s in (-1, 1):                                                       # 前の灯（檻の前の足に留める）
    bar((s * .44, -.42, 1.55), (s * .44, -.50, 1.55), .03, .05, IRON, 0)
    lathe([(.035, 0), (.075, .05), (.085, .08), (.07, .085), (.06, .072)], DARK, 10, (s * .44, -.475, 1.55), (90, 0, 0), name="light")
    lathe([(.068, 0), (.055, .012)], WHITE, 10, (s * .44, -.546, 1.55), (90, 0, 0))
tube([(.45, -.36, 1.80), (.60, -.40, 1.84)], .012, IRON, 5)
box((.62, -.40, 1.82), (.14, .03, .20), DARK, .012, (0, 0, 12), name="mirror")
box((.62, -.383, 1.82), (.115, .012, .17), WHITE, 0, (0, 0, 12))
lathe([(.075, 0), (.075, .025), (.055, .03)], DARK, 10, (-.30, .80, RZ + .045))
box((-.30, .82, RZ + .035), (.20, .14, .025), IRON, .004)
lathe([(.055, 0), (.055, .05), (.045, .078), (.018, .09)], HI, 10, (-.30, .80, RZ + .073), name="hi_akaritou")

# ---------------------------------------------------------------- 柱・鎖・つめ
YM = -.765
for s in (-1, 1):
    box((s * .315, YM, 1.03), (.035, .13, 1.80), IRON, .006, name="mast_web")
    for y in (-.055, .055):
        box((s * .285, YM + y, 1.03), (.09, .025, 1.80), IRON, .005, name="mast_flange")
    box((s * .235, YM, 1.10), (.045, .075, 1.72), DARK, .006, name="mast_in")
    box((s * .13, YM - .035, 1.17), (.03, .018, 1.42), DARK, 0, name="chain")
    for i in range(6):
        box((s * .13, YM - .035, .56 + i * .22), (.052, .034, .075), IRON, 0, name="koma")
    lathe([(.055, -.03), (.055, .03)], IRON, 10, (s * .13, YM + .01, 1.885), (0, 90, 0), name="kassha")
    tube([(s * .36, -.62, .64), (s * .36, YM + .03, .52)], .035, IRON, 6, name="tilt")
    box((s * .345, YM + .03, .50), (.07, .10, .10), DARK, .01)
    box((s * .28, -.63, .30), (.08, .20, .12), DARK, .01, name="mast_ashi")
box((0, YM, 1.885), (.36, .03, .03), IRON, 0)
for z, m in ((1.955, IRON), (1.30, IRON), (.17, IRON)):
    box((0, YM + .05, z), (.66, .05, .09), m, 0, name="mast_yoko")
box((0, YM, 1.94), (.51, .08, .05), DARK, .008)
tube([(0, YM + .01, .17), (0, YM + .01, 1.05)], .05, DARK, 8, name="tsutsu")
tube([(0, YM + .01, 1.05), (0, YM + .01, 1.90)], .032, WHITE, 8, name="shinbou")
tube(curve([(.06, YM + .03, .35), (.20, -.70, .52), (.24, -.66, .75), (.16, -.62, .86)], 3), .017, DARK, 4, name="hose")
YC = -.875
for z in (.40, .70):
    box((0, YC, z), (.86, .05, .10), DARK, .01, name="carriage")
for s in (-1, 1):
    box((s * .22, YC + .05, .55), (.05, .08, .42), DARK, .006)
for x in (-.40, -.2, 0, .2, .40):
    box((x, YC - .005, .97), (.035, .035, .56), DARK, .006, name="grate")
box((0, YC - .005, 1.25), (.86, .045, .05), DARK, .01)
TIP = .271                                                              # 倒したとき、つめの先がちょうど床に着く高さ
for s in (-1, 1):
    x = s * .24
    prism([(-.900, .76), (-.955, .76), (-.955, TIP + .055), (-1.98, TIP + .014), (-1.98, TIP), (-.93, TIP), (-.900, TIP + .03)], .12, IRON, (x, 0, 0), (0, 0, 90), .004, name="fork")
    box((x, YC - .03, .77), (.14, .10, .05), DARK, .01)
    box((x, -1.93, TIP + .012), (.124, .07, .017), YEL, 0, (1.5, 0, 0))

# ---------------------------------------------------------------- 銅像
BY = -1.38
for y in (-1.12, -1.62):
    box((0, y, TIP + .068), (.92, .12, .075), SAND, 0, (-2.2, 0, 0), name="kakuzai")
box((0, BY, .405), (.80, .64, .10), STONE, .02, name="daiza")
box((0, BY, .53), (.66, .52, .19), STONE, .02, (0, 0, 0), (.92, .92), name="daiza")
box((0, BY, .645), (.74, .58, .06), STONE, .018, name="daiza")
box((0, BY - .256, .53), (.36, .02, .12), BRL, .006, (4, 0, 0), name="plate")     # 名札は、ひげの絵だけ
for s in (-1, 1):
    prism([(0, .012), (s * .06, .026), (s * .12, .0), (s * .15, .03), (s * .125, -.03), (s * .05, -.025), (0, -.01)], .012, BRZ, (0, BY - .266, .53), (4, 0, 0), name="plate_e")
Z0, K = .675, 1.13


def P(x, y, z):
    return (x * K, BY + y * K, Z0 + z * K)


def sec(z, rx, ry, cy=0, n=14, p=.85):
    """角の丸い四角に近い輪。"""
    out = []
    for i in range(n):
        a = 2 * math.pi * (i + .5) / n
        c, s = math.cos(a), math.sin(a)
        out.append(P(math.copysign(abs(c) ** p, c) * rx, cy + math.copysign(abs(s) ** p, s) * ry, z))
    return out


torso = loft([sec(0, .20, .17), sec(.05, .20, .17), sec(.09, .15, .13), sec(.15, .20, .15), sec(.24, .33, .20, -.01), sec(.37, .41, .235, -.03), sec(.48, .455, .22, -.01), sec(.56, .43, .19, .01), sec(.625, .28, .15, .02), sec(.665, .16, .13, .02)], BRZ, name="torso")
paint(torso, PAT, lambda c, n: n.z > .72 and c.z > 1.2)
neck = loft([sec(.60, .175, .165, 0, 10), sec(.70, .165, .165, -.01, 10), sec(.715, .14, .14, -.01, 10)], BRL, name="eri")
head = loft([sec(.66, .10, .10, 0, 12, 1), sec(.70, .135, .15, -.03, 12, .95), sec(.76, .175, .185, -.02, 12, .95), sec(.86, .20, .205, 0, 12, .95), sec(.96, .20, .205, .005, 12, .95), sec(1.05, .185, .19, .015, 12, .95), sec(1.12, .13, .14, .02, 12, 1), sec(1.145, .06, .06, .02, 12, 1)], BRZ, name="head")


def sb(c, size, m, bev, rot=(0, 0, 0), taper=(1, 1), name="s"):
    return box(P(*c), [q * K for q in size], m, bev, rot, taper, name)


# 顔：大きな鼻、下がったまぶた、つり上がったまゆ
nose = loft([[P(*q) for q in r] for r in (
    [(-.02, -.18, .955), (.02, -.18, .955), (.03, -.17, .95), (-.03, -.17, .95)],
    [(-.028, -.262, .875), (.028, -.262, .875), (.05, -.18, .87), (-.05, -.18, .87)],
    [(-.035, -.268, .84), (.035, -.268, .84), (.062, -.18, .835), (-.062, -.18, .835)],
    [(-.02, -.235, .82), (.02, -.235, .82), (.04, -.18, .82), (-.04, -.18, .82)])], BRL, name="nose")
for s in (-1, 1):
    ball(P(s * .083, -.178, .914), .047 * K, BRL, 1, (1.1, .75, .85), name="eye")
    sb((s * .085, -.196, .942), (.10, .052, .038), BRZ, .008, (-18, s * -6, s * 12), name="lid")
    sb((s * .083, -.212, .912), (.026, .022, .026), DARK, 0, (0, 0, s * 10), name="pupil")
    loft([[P(s * x, y, z) for x, y, z in r] for r in (
        [(.022, -.205, .955), (.022, -.235, .96), (.022, -.225, .985), (.022, -.19, .99)],
        [(.10, -.195, .968), (.10, -.235, .975), (.10, -.215, 1.008), (.10, -.17, 1.01)],
        [(.185, -.115, .985), (.200, -.135, .99), (.205, -.12, 1.012), (.185, -.09, 1.01)])], BRL, name="brow")
    # ほお・耳
    ball(P(s * .125, -.150, .845), .055 * K, BRZ, 1, (1, .8, .8), name="cheek")
    sb((s * .207, .01, .89), (.035, .075, .12), BRL, .014, (0, 0, s * 14), name="ear")
    # 立派なひげ：太く垂れて、先がくるりと上がる
    pts = curve([P(s * .0, -.238, .800), P(s * .075, -.262, .795), P(s * .17, -.222, .755), P(s * .265, -.17, .765), P(s * .325, -.15, .83), P(s * .305, -.155, .89), P(s * .262, -.165, .875)], 2)
    n = len(pts)
    rr = [K * q for q in (.032, .046, .057, .061, .060, .055, .048, .041, .034, .028, .022, .016, .010)]
    hige = tube(pts, [rr[min(i, len(rr) - 1)] for i in range(n)], BRL, 6, name="hige")
    # 肩章
    ep = lathe([(.115 * K, 0), (.125 * K, .02), (.10 * K, .05), (.04 * K, .06)], BRL, 10, P(s * .385, .005, .535), (0, s * 14, 0), name="kata")
    for i in range(6):
        a = math.radians(-100 + i * 40) if s > 0 else math.radians(80 + i * 40)
        sb((s * .392 + .108 * math.cos(a), .005 + .108 * math.sin(a), .505 - .02 * abs(math.cos(a))), (.034, .034, .075), BRL, 0, (0, 0, math.degrees(a)), (1, 1), "fusa")
    # えりの葉かざり
    sb((s * .075, -.165, .655), (.075, .03, .05), BRL, .008, (0, 0, s * 22), name="eri_k")
# あごひげ
loft([[P(*q) for q in r] for r in (
    [(-.10, -.165, .775), (0, -.235, .775), (.10, -.165, .775), (.07, -.10, .77), (-.07, -.10, .77)],
    [(-.095, -.185, .70), (0, -.262, .70), (.095, -.185, .70), (.06, -.12, .70), (-.06, -.12, .70)],
    [(-.055, -.215, .625), (0, -.262, .615), (.055, -.215, .625), (.035, -.165, .63), (-.035, -.165, .63)],
    [(-.012, -.240, .565), (0, -.25, .56), (.012, -.240, .565), (.008, -.225, .57), (-.008, -.225, .57)])], BRL, name="ago")
# 後ろ髪
loft([sec(.745, .155, .06, .13, 8, .9), sec(.80, .19, .10, .125, 8, .9), sec(.92, .195, .11, .125, 8, .9), sec(1.03, .17, .09, .12, 8, .9)], BRL, name="kami")
# 胸：前の合わせ、ぼたん、勲章、たすき
for i, z in enumerate((.26, .35, .44)):
    lathe([(.024 * K, 0), (.024 * K, .014), (.012 * K, .022)], BRL, 5, P(0, (-.205, -.258, -.243)[i], z), (90, 0, 0), name="botan")
for i, (x, z) in enumerate(((.15, .43), (.235, .425), (.19, .335))):
    y = (-.236, -.220, -.240)[i]
    sb((x, y, z + .035), (.05, .03, .075), PAT if i != 1 else TERRA, .004, (0, 0, 8), name="kunshou_o")
    lathe([(.042 * K, 0), (.042 * K, .018), (.022 * K, .03)], BRL, 6, P(x, y - .002, z - .015), (90, 0, 8), name="kunshou")
# 緑青のたれ：肩から流れた雨の跡（面の色で）
def tare(c, n):
    x = (c.x / K)
    z = (c.z - Z0) / K
    return .40 < z < .56 and (-.40 < x < -.27 or .30 < x < .40) or .25 < z < .41 and -.37 < x < -.27


paint(torso, PAT, tare)

# 区の帽子（ちょっと小さくて、かしいでいる）
H = V(P(0, .005, 1.10))
hat = [lathe([(.215, -.03), (.220, .03), (.212, .05)], DGREEN, 10, name="hat"),
       lathe([(.212, .045), (.232, .095), (.205, .15), (.12, .18), (.03, .188)], GREEN, 10, name="hat"),
       ball((0, 0, .19), .024, WHITE, 1, name="hat")]
brim = [(-.19, -.10), (-.17, -.22), (-.10, -.285), (0, -.305), (.10, -.285), (.17, -.22), (.19, -.10)]
bm = bmesh.new()
lo = [bm.verts.new((x, y, -.020 - .10 * max(0, -y - .1) - abs(x) * .10)) for x, y in brim]
up = [bm.verts.new((v.co.x, v.co.y, v.co.z + .025)) for v in lo]
bm.faces.new(lo); bm.faces.new(up)
for i in range(7):
    bm.faces.new((lo[i], lo[(i + 1) % 7], up[(i + 1) % 7], up[i]))
hat.append(obj(bm, GREEN, "hat_brim"))
before = set(bpy.data.objects)
leaf_mark((0, -.226, .075), (0, 0, 0), .058)
hat += [o for o in bpy.data.objects if o not in before]
for o in hat:
    move(o, H, (3, 9, 5), scale=(1.02, 1.08, 1))

# 帯：銅像の胸を、柱ごとしめる
zz = Z0 + .30 * K
loop = [(-.36, YM + .075), (-.44, -.93), (-.440, BY + .02), (-.36, BY - .215), (-.20, BY - .275), (0, BY - .285), (.20, BY - .275), (.36, BY - .215), (.440, BY + .02), (.44, -.93), (.36, YM + .075)]
band([(x, y, zz) for x, y in loop], .055, .012, YEL, name="obi")
box((-.445, -1.02, zz), (.045, .14, .085), IRON, .01, name="ratchet")
box((-.475, -1.05, zz + .02), (.02, .12, .05), DARK, .005, (20, 0, 0))

# ---------------------------------------------------------------- おしりを下げるための重り
def fukuro(c, rot, l=.44, w=.27, h=.15, tie=1):
    rs = []
    for t, k in ((-.5, .30), (-.43, .80), (-.2, 1), (.1, 1.03), (.38, .86), (.46, .42), (.5, .30)):
        rs.append([(t * l, .5 * w * k * a, .5 * h * (k ** .7) * b) for a, b in ((-1, -.35), (-.6, -1), (.6, -1), (1, -.35), (.92, .4), (.45, 1), (-.45, 1), (-.92, .4))])
    o = loft(rs, SAND, name="sunabukuro")
    f = box((l * .47, 0, 0), (.03, w * .47, h * .62), TERRA, .008)
    g = box((l * .53, 0, .0), (.07, w * .62, h * .5), SAND, 0, (0, 8, 0), (1.0, 1.2))
    for q in (o, f, g):
        move(q, c, rot)
    return o


fukuro((-.21, 1.10, 1.075), (0, 0, 84), .46)
fukuro((.10, 1.10, 1.075), (0, 0, 97), .46)
fukuro((-.20, 1.08, 1.20), (0, 3, 12), .44, .28)
move(fukuro((0, 1.40, .20), (180, -90, 90), .38, .27, .15), rot=(-TILT, 0, 0), about=(0, 1.40, .42))                         # 後ろの鉤からつるした1つ
tube([(0, 1.40, .435), (0, 1.40, .37)], .012, TERRA, 5)
# 植木鉢
PX, PY, PZ = .20, 1.10, 1.145
lathe([(.105, 0), (.150, .20), (.172, .20), (.178, .26), (.155, .26), (.145, .225)], TERRA, 12, (PX, PY, PZ), name="hachi")
lathe([(.148, .0), (.10, .025)], SEAT, 9, (PX, PY, PZ + .218), name="tsuchi")
tube(curve([(PX, PY, PZ + .20), (PX + .02, PY + .01, PZ + .36), (PX - .01, PY + .02, PZ + .50)], 3), [.022, .021, .020, .019, .018, .016, .014], SEAT, 6, name="miki")
for i in range(9):                                                      # 葉：幹の上から開く、広い葉
    a = math.radians(i * 137.5 + 20)
    base = V((PX + .012 - .003 * i, PY + .013, PZ + .30 + .022 * i))
    d = V((math.cos(a), math.sin(a), 0))
    side = V((-d.y, d.x, 0))
    L = .29 - .014 * i
    up = .35 + .09 * i
    mid = base + d * L * .55 + V((0, 0, L * .55 * up + .03))
    tip = base + d * L + V((0, 0, L * up * .75 - .03))
    bm = bmesh.new()
    r = [bm.verts.new(q) for q in (base, mid + side * L * .34 + V((0, 0, .015)), tip, mid - side * L * .34 + V((0, 0, .015)), mid - V((0, 0, .025)), mid - V((0, 0, .040)))]
    for f in ((0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)):
        bm.faces.new([r[q] for q in f])
    obj(bm, GREEN if i % 3 else DGREEN, "ha")
# 縄：鉢を檻の足へ、2まわり
for z, k in ((PZ + .10, .0), (PZ + .135, .012)):
    r = .132 + k
    pts = [(-.44, .80, z + .03), (-.44, .87, z + .02), (-.10, 1.235, z)]
    pts += [(PX + r * math.cos(a), PY + r * math.sin(a), z) for a in [math.radians(q) for q in (125, 90, 55, 20, -15)]]
    pts += [(.44, .87, z + .02), (.44, .80, z + .03)]
    tube(pts, .012, YEL, 4, name="nawa")

# ---------------------------------------------------------------- 全体を前へ倒す
c0 = V((0, YA, ZA))
bpy.context.view_layer.update()
for o in list(bpy.context.scene.objects):
    o.data.transform(Matrix.Translation((0, YA, SAG)) @ Matrix.Rotation(math.radians(TILT), 4, "X") @ Matrix.Translation(-c0))

# 前輪：床に押されてつぶれている（倒したあとに置く）
before = set(bpy.data.objects)
for x in (-.46, .46):
    t = wheel(x, YA, SAG, .30, .19)
for o in [o for o in bpy.data.objects if o not in before]:
    for v in o.data.vertices:
        if v.co.z < .10 and o.name.startswith(("tire", "tread")):
            k = 1 - max(0, v.co.z) / .10
            m = .46 if v.co.x > 0 else -.46
            v.co.x = m + (v.co.x - m) * (1 + .22 * min(1, k))
            v.co.y = YA + (v.co.y - YA) * (1 + .22 * min(1, k))
        v.co.z = max(v.co.z, .001)
for x in (-.46, .46):                                                   # 輪止め（まじめ）
    prism([(-.075, 0), (.10, 0), (.10, .03), (-.045, .135), (-.075, .135)], .20, YEL, (x, YA + .335, .0), (0, 0, 90), name="wadome")
    
# ---------------------------------------------------------------- 当たり
def g(p):
    return "Vector3(%.3f, %.3f, %.3f)" % (p[0], p[2], -p[1])


out = []
for c, s in (((0, .50, .66), (1.06, 1.76, .72)),                           # 車体（座席の箱と重り）
             ((0, -.54, .75), (.90, .24, .60)),                            # 前の壁
             ((0, YM - .02, 1.05), (.86, .24, 1.84)),                      # 柱
             ((0, .235, RZ + .015), (.95, 1.32, .09)),                     # 屋根
             ((0, .68, 1.20), (.48, .16, .50)),                            # 背もたれ
             ((0, 1.11, 1.20), (.72, .46, .36)),                           # 砂袋と鉢
             ((0, -1.45, .295), (.60, 1.04, .06)),                         # つめ
             ((0, BY, .505), (.80, .62, .34)),                             # 台座
             ((0, BY - .01, Z0 + .40 * K), (1.04, .50, .46)),              # 胸
             ((0, BY - .02, Z0 + .95 * K), (.48, .52, .64))):              # 頭と帽子
    out.append('["box", %s, Vector3(%.3f, %.3f, %.3f), Vector3(%.1f, 0, 0)]' % (g(T(c)), s[0], s[2], s[1], TILT))
for s in (-1, 1):
    out.append('["box", %s, Vector3(0.190, 0.560, 0.520)]' % g((s * .46, YA, .28)))
open(os.path.join(HERE, "atari.txt"), "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
print("後ろのタイヤの下 %.3f" % (T((0, YR, .30))[2] - .235 + (.235 - .30) * C))
save(HERE, "ku_forklift")
