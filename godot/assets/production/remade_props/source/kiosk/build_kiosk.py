"""新聞の売店（撮影用の縮小模型）。カラーボックスを前後ろ逆に置き、裏板を緑に塗って店にしてある。
    python dougu/bl.py kiosk/build_kiosk.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
GREEN = mat("green", "#3E8570")
RED = mat("red", "#CC4B40")
CREAM = mat("cream", "#EAE2CC")
CARD = mat("card", "#B07F4C")
WOOD = mat("wood", "#DBB071")
DARK = mat("dark", "#2F3441")
YEL = mat("yellow", "#E9B540")
BLUE = mat("blue", "#4C87B0")
PINK = mat("pink", "#E796A0", .9)
GREY = mat("grey", "#97A2AD", .5)
PI = math.pi


def yz(poly, wide, m, x=0, bevel=0.0, name="yz"):
    """(y, z) の形を x の向きに厚くした板。"""
    return prism(poly, wide, m, (x, 0, 0), (0, 0, 90), bevel, name)


def ngon(cx, cz, r, n, a=0, rz=None):
    return [(cx + r * math.cos(2 * PI * i / n + a), cz + (rz or r) * math.sin(2 * PI * i / n + a)) for i in range(n)]


def star(cx, cz, r):
    return [(cx + (r if i % 2 == 0 else r * .45) * math.sin(PI * i / 5), cz + (r if i % 2 == 0 else r * .45) * math.cos(PI * i / 5)) for i in range(10)]


def screw(c, rot, m=GREY, r=.009):
    return lathe([(r, -.002), (r * .72, .005)], m, 6, c, rot, name="screw")


# ---- 1. カラーボックス（開いた口が後ろ、裏板が正面） ----
W, D, H, T = .84, .335, .85, .022
for s in (-1, 1):
    side = box((s * (W / 2 - T / 2), D / 2 + .004, H / 2), (T, D - .008, H), CREAM, .003, name="side")
    for z in (.16, .28, .52, .72):                           # 棚ダボの穴（外した棚の跡）
        if s < 0:
            cut(side, lathe([(.007, 0), (.007, .02)], DARK, 6, (s * (W / 2 - T - .006), .25, z), (0, -90, 0)))
box((0, D / 2 + .004, H - T / 2), (W - 2 * T + .002, D - .008, T), CREAM, .003, name="top")
box((0, D / 2 + .004, .055), (W - 2 * T + .002, D - .008, T), CREAM, .003, name="bottom")
box((0, D - .03, .022), (W - 2 * T + .002, .018, .044), CREAM, .003, name="kick")
DX = .115
div = box((DX, D / 2 + .004, H / 2 + .02), (T, D - .012, H - .085), CREAM, .003, name="divider")
cut(div, *[lathe([(.007, 0), (.007, .02)], DARK, 6, (DX - T / 2 - .012, .25, z), (0, 90, 0)) for z in (.16, .28, .52, .72)])
RX0, RX1 = DX + T / 2, W / 2 - T
for z in (.315, .585):
    box(((RX0 + RX1) / 2, D / 2 + .004, z), (RX1 - RX0 + .002, D - .012, T), CREAM, .003, name="shelf")

# 正面の裏板：緑に塗り、窓をのこぎりで開けた。裏は茶色い素地
panel = box((0, .004, H / 2), (W, .012, H), CARD, 0, name="panel")
WX, W0, W1 = -.155, .435, .745
win = [(WX - .22, W0), (WX + .22, W0), (WX + .22, W1 - .06), (WX + .16, W1), (WX - .16, W1), (WX - .22, W1 - .06)]
cut(panel, prism(win, .1, CARD, name="hole"))
paint(panel, GREEN, lambda c, n: n.y < -.5)
# 窓の枠（正面だけ）
fr = prism([(WX + (x - WX) * 1.09, .59 + (z - .59) * 1.13) for x, z in win], .02, YEL, (0, -.008, 0), name="frame")
cut(fr, prism(win, .1, YEL))

# 横に回した緑のペンキ：ローラーの跡が、途中で力尽きる
ends = [.13, .19, .12, .165, .10, .185, .14, .11]
for s, e in ((-1, ends), (1, ends[::-1])):
    p = [(-.001, .0), ]
    for i, y in enumerate(e):
        p += [(y, .85 / 8 * i + .001), (y, .85 / 8 * (i + 1) - .001)]
    p += [(-.001, .849)]
    yz(p, .003, GREEN, s * (W / 2 + .0008), name="paint")
    for y in (.075, .27):
        for z in (.055, H - .03):
            screw((s * (W / 2 + .001), y, z), (0, 90 * s, 0))
    for z in (.315, .585):
        if s > 0:
            screw((s * (W / 2 + .001), .27, z), (0, 90, 0))

# ---- 2. 日よけ：段ボールに塗ったしま。先はほうきの柄、支えはハンガー ----
n, tw = 9, .954
w = tw / n
for i in range(n):
    x = (i - (n - 1) / 2) * w
    m = RED if i % 2 == 0 else CREAM
    q = yz([(.045, .866), (.01, .874), (-.13, .818), (-.272, .789), (-.283, .778), (-.277, .772), (-.268, .780), (-.13, .809), (.01, .863), (.045, .857)], w, m, x, name="awning")
    paint(q, CARD, lambda c, nn: nn.z < -.3)
    d = .004 * (i % 3)
    v = prism([(-w / 2, .785), (-w / 2, .748), (-w * .3, .726 - d), (w * .3, .726 - d), (w / 2, .748), (w / 2, .785)], .007, m, (x, -.2795, 0), name="valance")
    paint(v, CARD, lambda c, nn: nn.y > .5)
tube([(-.5, -.2535, .7738), (.5, -.2535, .7738)], .0105, WOOD, 8, "pole")
for s in (-1, 1):
    tube([(s * .5, -.2535, .7738), (s * .478, -.2535, .7738)], .0135, RED, 8, "cap")
box((0, .035, .861), (.90, .03, .022), WOOD, .004, name="batten")
for x in (-.32, 0, .32):
    screw((x, .03, .872), (0, 0, 0))
for s in (-1, 1):                                                     # 木のハンガー：肩を側板にガムテープで留め、かぎで柄を受ける
    x = s * .432
    yz([(.040, .850), (.026, .858), (-.045, .787), (-.088, .752), (-.088, .728), (-.045, .693), (.026, .600), (.040, .608), (.034, .640), (-.030, .712), (-.050, .740), (-.030, .768), (.034, .822)], .016, WOOD, x, 0, "hanger")
    tube([(x, .030, .625), (x, .030, .835)], .006, WOOD, 6, "bar")
    tube(curve([(x, -.080, .740), (x, -.17, .745), (x, -.252, .759), (x, -.2675, .770), (x, -.264, .782)], 2), .0045, GREY, 4, "hook")
    for z, a in ((.827, 8), (.633, -6)):
        box((s * .433, .036, z), (.026, .075, .030), GREY, 0, (a, 0, 0), name="tape")

# ---- 3. 屋根の看板（段ボール、絵だけ） ----
arch = [(-.25, .852), (.25, .852), (.25, .900), (.215, .925), (.14, .930), (.10, .970), (.05, .990), (-.05, .990), (-.10, .970), (-.14, .930), (-.215, .925), (-.25, .900)]
sg = prism(arch, .016, CARD, (0, .062, 0), name="sign")
paint(sg, BLUE, lambda c, nn: nn.y < -.5)
prism([(x * .93, .92 + (z - .92) * .84) for x, z in arch], .006, GREEN, (0, .053, 0), name="signface")
move(prism([(-.055, -.042), (.055, -.042), (.055, .042), (-.055, .042)], .008, CREAM, name="icon"), (0, .049, .926), (0, -7, 0))
for c, s, m in (((0, .026), (.088, .014), DARK), ((-.024, -.011), (.040, .042), BLUE), ((.024, .004), (.038, .007), GREY), ((.024, -.011), (.038, .007), GREY), ((.024, -.026), (.038, .007), GREY)):
    move(box((c[0], 0, c[1]), (s[0], .008, s[1]), m, 0), (0, .047, .926), (0, -7, 0))
for s in (-1, 1):
    prism(star(s * .165, .893, .026), .008, YEL, (0, .049, 0), name="star")
    yz([(.066, .848), (.20, .848), (.20, .858), (.082, .915), (.066, .915)], .018, WOOD, s * .13, 0, "prop")
    box((s * .13, .190, .858), (.07, .05, .012), GREY, 0, name="tape")
# 屋根に置き忘れたローラー
tube([(.215, .275, .874), (.345, .225, .874)], .026, GREEN, 9, "roller")
tube(curve([(.335, .229, .874), (.375, .213, .872), (.372, .180, .868), (.31, .155, .863), (.300, .135, .862)], 2), .005, GREY, 4, "wire")
tube([(.306, .150, .862), (.290, .100, .864)], [.012, .016], YEL, 7, "grip")


# ---- 4. 雑誌・新聞（字は無し。絵と線だけ） ----
def mag(at, tilt, m, kind, h=.150, w=.112, roll=0):
    t = .010
    A = [box((0, 0, h / 2), (w, t, h), CREAM, 0, name="mag"), box((0, -t / 2, h / 2), (w, .003, h), m, 0, name="cover")]
    y, cz = -t / 2 - .001, h * .42

    def add(poly, c):
        A.append(prism(poly, .004, c, (0, y, 0), name="picture"))
    top = CREAM if m not in (CREAM, YEL) else RED
    add([(-w * .4, h * .80), (w * .4, h * .80), (w * .4, h * .93), (-w * .4, h * .93)], top)
    if kind == "face":
        add(ngon(0, cz, .034, 8, PI / 8), DARK)
        y -= .0015
        add([(-.022, cz - .026), (.022, cz - .026), (.026, cz + .004), (-.018, cz + .014)], PINK)
        add([(-.045, .008), (.045, .008), (.026, cz - .034), (-.026, cz - .034)], YEL)
    elif kind == "mount":
        add([(-.048, .012), (.048, .012), (.022, .058), (.008, .040), (-.016, .080)], GREEN)
        add(ngon(.026, .088, .013, 6), YEL)
    elif kind == "car":
        add([(-.046, .038), (.046, .038), (.046, .060), (.026, .064), (.012, .086), (-.022, .086), (-.034, .064), (-.046, .060)], RED)
        y -= .0015
        for q in (-.024, .026):
            add(ngon(q, .038, .013, 7), DARK)
    elif kind == "heart":
        add([(0, .020), (.040, .066), (.034, .090), (.016, .096), (0, .080), (-.016, .096), (-.034, .090), (-.040, .066)], RED if m is not RED else CREAM)
    elif kind == "star":
        add(star(0, cz, .042), YEL)
    elif kind == "fish":
        add([(-.046, .040), (-.026, .056), (.010, .036), (.044, .060), (.010, .086), (-.026, .066), (-.046, .084)], CREAM)
        y -= .0015
        add(ngon(.022, .064, .006, 5), DARK)
    for o in A:
        move(o, at, (-tilt, 0, 0), scale=(1, 1, 1))
        if roll:
            move(o, rot=(0, roll, 0), about=at)


def paper(x, y, z, k, rot=0, w=.205, d=.150, tie=False, pic=BLUE):
    """折った新聞の山。k 枚の束を少しずつずらして積む。"""
    h = .020
    for i in range(k):
        a = rot + (0 if i == k - 1 else (4, -5, 3, -3)[i % 4])
        o = box((x, y, z + h * (i + .5)), (w, d, h + .0006), CREAM, 0, (0, 0, a), name="paper")
        paint(o, GREY, lambda c, nn: abs(nn.z) < .4 and abs(nn.y) < .4)
    zt = z + h * k
    for c, s, m in (((0, .052), (.180, .020), DARK), ((-.045, -.016), (.090, .082), pic), ((.050, .018), (.075, .011), GREY), ((.050, -.006), (.075, .011), GREY), ((.050, -.030), (.075, .011), GREY), ((.030, -.054), (.035, .009), GREY)):
        move(box((c[0], c[1], 0), (s[0], s[1], .003), m, 0, name="print"), (x, y, zt - .0005), (0, 0, rot))
    if tie:
        for sx, sy in ((w + .008, .010), (.010, d + .008)):
            box((x, y, z + h * k / 2 + .001), (sx, sy, h * k + .005), RED, .002, (0, 0, rot), name="string")
        move(box((0, 0, 0), (.030, .030, .012), RED, .004, (0, 0, 45), name="knot"), (x, y, zt + .005))


# 段々の台：外した棚板で作った。側板・踏み板・前のさん
step = [(.0, .0), (-.345, .0), (-.345, .105), (-.205, .105), (-.205, .250), (-.075, .392), (.0, .392)]
for x in (-.405, .405):
    q = yz(step, .024, WOOD, x, .004, "stringer")
box((0, -.272, .058), (.79, .142, .018), CREAM, 0, name="tread1")
box((0, -.340, .062), (.79, .016, .052), YEL, .004, name="lip1")
box((0, -.196, .118), (.79, .014, .125), GREEN, 0, name="riser")
box((0, -.140, .186), (.79, .126, .018), CREAM, 0, name="tread2")
box((0, -.201, .198), (.79, .016, .040), YEL, .004, name="lip2")
box((0, -.012, .28), (.79, .010, .20), DARK, 0, name="shadowboard")
for s in (-1, 1):
    for y, z in ((-.30, .058), (-.13, .186)):
        screw((s * .418, y, z), (0, 90 * s, 0))
paper(-.262, -.268, .067, 4, 0, d=.118 + .01)
paper(-.012, -.268, .067, 2, 3, d=.128, pic=RED)
paper(.250, -.268, .067, 3, -2, d=.128)
for i, (m, k) in enumerate(((RED, "face"), (BLUE, "mount"), (YEL, "car"), (GREEN, "heart"), (CREAM, "star"), (BLUE, "fish"))):
    mag((-.328 + i * .131, -.158, .195), 24, m, k, h=.172 if i % 2 else .160, w=.114)

# 窓の前の台：これも外した棚板
box((-.02, -.050, .409), (.80, .135, .022), CREAM, .004, name="counter")
paint(bpy.context.scene.objects["counter"], WOOD, lambda c, nn: nn.y < -.5)
for x in (-.36, .32):
    yz([(-.003, .330), (-.003, .400), (-.09, .400), (-.09, .388)], .018, WOOD, x, name="bracket")

# 右の壁の雑誌かけ：受け板に差し、前のさんで押さえる
for z, row in ((.432, ((GREEN, "star"), (RED, "heart"))), (.592, ((YEL, "mount"), (BLUE, "face")))):
    box((.262, -.026, z), (.276, .052, .014), WOOD, 0, name="ledge")
    box((.262, -.049, z + .024), (.276, .010, .018), YEL, 0, name="rail")
    for s in (-1, 1):
        box((.262 + s * .131, -.026, z + .018), (.012, .050, .036), WOOD, 0, name="end")
    for i, (m, k) in enumerate(row):
        mag((.200 + i * .124, -.034, z + .005), 9, m, k, h=.140, w=.106)

# 代金のお皿と小銭（台の右端）
lathe([(.034, 0), (.045, .012), (.040, .012), (.032, .005)], BLUE, 10, (.035, -.068, .419), name="dish")
for x, y, z in ((.028, -.066, .426), (.050, -.075, .428)):
    lathe([(.012, -.003), (.012, .003)], YEL, 8, (x, y, z), (6, 0, 0), name="coin")

# ---- 5. 店番：ピンクのクマのぬいぐるみ。物干しざおに背中を縛られ、植木鉢に立っている ----
bx = WX
soft(ball((bx, .088, .465), .088, PINK, 2, (.95, .82, 1.05), name="body"), 30)
soft(ball((bx, .022, .578), .092, PINK, 2, (1.12, .92, .94), name="head"), 30)
for s in (-1, 1):
    ball((bx + s * .088, .035, .640), .032, PINK, 1, (1, .6, 1), name="ear")
    tube(curve([(bx + s * .062, .070, .520), (bx + s * .112, .010, .492), (bx + s * .108, -.060, .447)], 2), [.026, .027, .028, .029, .030], PINK, 7, "arm")
    ball((bx + s * .107, -.074, .445), .034, PINK, 1, (1, 1.05, .84), name="paw")
    tube(curve([(bx + s * .040, .085, .405), (bx + s * .052, .072, .350), (bx + s * .054, .060, .300)], 2), [.036, .036, .034, .033, .034], PINK, 8, "leg")
    ball((bx + s * .055, .040, .285), .040, PINK, 1, (.95, 1.3, .8), name="foot")
    # 眠そうな目：ボタンと、縫いつけたまぶた
    lathe([(.018, 0), (.018, .007), (.013, .010)], DARK, 8, (bx + s * .036, -.051, .592), (90, 0, s * 18), name="eye")
    box((bx + s * .037, -.059, .6055), (.044, .016, .013), PINK, 0, (0, s * 10, s * 18), name="lid")
ball((bx, -.062, .552), .034, CREAM, 1, (1.15, .8, .8), name="muzzle")
ball((bx, -.086, .567), .012, DARK, 1, (1.3, .8, .9), name="nose")
prism([(0, .560), (.022, .562), (.045, .552), (.062, .562), (.050, .538), (.024, .532), (0, .546), (-.024, .532), (-.050, .538), (-.062, .562), (-.045, .552), (-.022, .562)], .012, DARK, (bx, -.0835, -.007), name="moustache")
# 帽子と、ちょうネクタイ
cap = lathe([(.080, 0), (.098, .014), (.090, .034), (.040, .048), (.010, .051)], BLUE, 10, (bx, .030, .636), (-7, 0, 0), name="hat")
peak = prism([(-.066, .030), (.066, .030), (.052, -.030), (.024, -.048), (-.024, -.048), (-.052, -.030)], .009, DARK, rot=(-90, 0, 0), name="peak")
move(peak, scale=(1, -1, 1))
move(peak, (bx, -.048, .640), (10, 0, 0))
prism([(0, -.008), (.036, -.022), (.036, .022), (0, .008), (-.036, .022), (-.036, -.022)], .014, YEL, (bx, -.030, .492), name="bow")
box((bx, -.034, .492), (.020, .016, .024), RED, .003, name="knot")
ball((bx, .024, .488), .05, PINK, 1, (1, 1, .7), name="neck")
box((bx, -.028, .492), (.02, .03, .012), YEL, 0, name="bowtab")
# 棒・植木鉢・ガムテープ
py = .172
tube([(bx, py, .075), (bx, py, .655)], .012, WOOD, 8, "stick")
lathe([(.052, .066), (.072, .150), (.082, .150), (.082, .178), (.070, .178), (.066, .164)], RED, 10, (bx, py, 0), name="pot")
lathe([(.069, .150), (.069, .166), (.02, .172)], DARK, 10, (bx, py, 0), name="soil")


def band(z, cy, rx, ry, h):
    """体と棒を、いっしょに巻いたガムテープ（輪は、体の楕円と棒の円を包む形）。"""
    from mathutils.geometry import convex_hull_2d
    p = [V((bx + rx * math.cos(2 * PI * (i + .5) / 14), cy + ry * math.sin(2 * PI * (i + .5) / 14))) for i in range(14)] + [V(q) for q in ngon(bx, py, .015, 6)]
    hull = [p[i] for i in convex_hull_2d(p)]
    return loft([[(q.x, q.y, k) for q in hull] for k in (z, z + h)], GREY, name="band")


band(.445, .088, .087, .076, .032)
box((bx, .186, .600), (.075, .006, .030), GREY, 0, (0, 9, 0), name="tape")            # 後ろ頭は、棒の上から短く1枚
for s in (-1, 1):
    box((bx + s * .046, .150, .600 - s * .007), (.006, .070, .030), GREY, 0, (0, 9, s * 24), name="tape")
ball((bx, .165, .418), .032, CREAM, 1, name="tail")

# ---- 6. 後ろに残った、棚の中身 ----
cx = (RX0 + RX1) / 2
bw = RX1 - RX0 - .012
bin_ = box((cx, .195, .1775), (bw, .27, .226), BLUE, .006, name="bin")  # 布の引き出し箱
cut(bin_, box((cx, .19, .20), (bw - .022, .24, .23), DARK, 0), prism(ngon(cx, .235, .034, 8, PI / 8, .017), .2, DARK, (0, .33, 0)))
box((cx, .331, .275), (bw + .002, .008, .020), YEL, .002, name="hem")
x = RX0 + .004
for k, (tk, hh, m) in enumerate(((.034, .20, RED), (.026, .22, YEL), (.040, .185, CREAM), (.028, .21, GREEN), (.034, .195, PINK))):
    box((x + tk / 2, .215, .326 + hh / 2), (tk - .001, .15, hh), m, 0, name="book")
    if hh < .215:
        box((x + tk / 2, .2905, .326 + hh * .72), (tk - .008, .006, .026), DARK if m is CREAM else CREAM, 0, name="label")
    x += tk
box((x + .040, .215, .415), (.028, .15, .190), BLUE, 0, (0, -17, 0), name="book")
# 店番の昼ごはん：カップめんと割りばし
lathe([(.036, .596), (.050, .690), (.054, .692), (.054, .700), (.046, .700), (.043, .686)], CREAM, 10, (cx + .03, .225, 0), name="cup")
lathe([(.0395, .620), (.0475, .670), (.0465, .671)], RED, 10, (cx + .03, .225, 0), name="cupband")
for a, y in ((22, .215), (27, .235)):
    move(box((0, 0, 0), (.007, .007, .150), WOOD, 0, name="chopstick"), (cx + .055, y, .722), (0, a, 0))
# 窓からくり抜いた板。捨てずに裏へ立てかけた
o = prism([(x_ - WX, z - W0) for x_, z in win], .010, CARD, name="offcut")
paint(o, GREEN, lambda c, nn: nn.y > .5)
move(o, (WX, .085, .067), (12, 0, 0), scale=(.93, 1, 1))
# 裏板の当て木とガムテープ
box((-.386, .018, .24), (.020, .018, .34), WOOD, 0, name="cleat")
box((WX - .14, .012, .392), (.10, .006, .034), GREY, 0, (0, 14, 0), name="tape")

fuda(.252, .45, "migi")
save(HERE, "kiosk")
