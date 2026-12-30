"""バスの正面（書割）。 python dougu/bl.py bus/build_bus.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
TEAL, CREAM = mat("teal", "#2E9488"), mat("cream", "#EADDB8")
NAVY, STEEL = mat("navy", "#2C3342", .6), mat("steel", "#98A5AE", .45)
WHITE, CARD = mat("white", "#F0F1EF", .4), mat("card", "#B98752")
WOOD, RED = mat("wood", "#DDB67C"), mat("red", "#D4513F")
AMBER, LAMP = mat("amber", "#F0A63A", .5), mat("lamp", "#FFF0B8", .4, 0, .35)
TAPE = mat("tape", "#C3CACB", .5)

# ---------------------------------------------------------------- 車体（段ボールの殻）
BACK = .045
PLAN = [(0, -.245), (.18, -.236), (.335, -.205), (.405, -.155), (.435, -.085)]     # 右半分の平面の形
ZS = [(.105, 1, 0), (.17, 1, .012), (.24, 1, -.03), (.32, 1, .02), (.39, 1, -.035), (.46, 1, .008), (.53, 1, -.02),
      (.62, 1, .02), (.70, 1, -.028), (.79, 1, .012), (.90, 1, -.02), (.99, .985, .015), (1.045, .94, -.01), (1.078, .85, 0)]


def lean(y, z):
    return y + max(0, z - .53) * .07 * min(1, (BACK - y) / .29)


def ring(z, s, zig, off=0.0, back=None):
    r = [(x * s - (off if x > .3 else off * x / .3), (y + off - .0) * s) for x, y in PLAN]
    r += [((.44 - off) * s, -.01 + zig), ((.44 - off) * s, BACK if back is None else back)]
    pts = r[::-1] + [(-x, y) for x, y in r[1:]]
    return [(x, lean(y, z), z) for x, y in pts]


def surf(x, z):
    """正面の面の y"""
    x = abs(x)
    for (a, p), (b, q) in zip(PLAN, PLAN[1:]):
        if x <= b:
            return lean(p + (q - p) * (x - a) / (b - a), z)
    return lean(PLAN[-1][1], z)


shell = loft([ring(*q) for q in ZS], TEAL, name="shell")
paint(shell, CREAM, lambda c, n: c.z > .53)
inz = [(.0, 1), (.90, 1), (.98, .985), (1.03, .93), (1.052, .85)]
cut(shell, loft([ring(z, s, 0, .024, .2) for z, s in inz], CARD))




# 窓（素通し）
def win(s):
    p = [(.030, .575), (.18, .572), (.325, .575), (.346, .60), (.346, .845), (.325, .875), (.18, .882), (.030, .882)]
    return [(x * s, z) for x, z in p]


for s in (-1, 1):
    cut(shell, prism(win(s), .5, CARD, (0, -.2, 0)))
# 口（グリル）：笑った形に彫る
mouth = [(-.165, .355), (-.08, .338), (0, .333), (.08, .338), (.165, .355), (.135, .275), (.075, .238), (0, .226), (-.075, .238), (-.135, .275)]
cut(shell, prism(mouth, .5, NAVY, (0, -.2, 0)))
# 行き先の幕の穴
cut(shell, box((0, -.2, .972), (.419, .3, .102), NAVY, 0))
# 板の継ぎ目（正面の細い溝）と、点検口の溝
for x in (-.18, .18):
    cut(shell, box((x, -.243, .165), (.007, .03, .13), NAVY, 0))
# 地の色：後ろへ塗り残し
_zig = [(z, z_) for z, _, z_ in ZS]


def bare(c, n):
    if abs(n.x) < .8 or abs(c.x) < .3:
        return False
    for (a, p), (b, q) in zip(_zig, _zig[1:]):
        if a <= c.z <= b:
            return c.y > -.01 + (p + q) / 2
    return False


paint(shell, CARD, bare)
paint(shell, CARD, lambda c, n: n.y > .9)

# 窓のゴム
for s in (-1, 1):
    w = win(s)
    p = [(x, surf(x, z) - .001, z) for x, z in w]
    i0 = 1                                                            # 継ぎ目は下の辺
    p = p[i0:] + p[:i0]
    m = [(a + b) / 2 for a, b in zip(p[0], p[1])]
    m = (m[0], surf(m[0], m[2]) - .001, m[2])
    tube([m] + p[1:] + [p[0], m], .012, NAVY, 5, "gasket")
# 腰の帯：左右の塗りの終わりまで回る1本
belt = [(-.44, -.03)] + [(-x, y) for x, y in PLAN[::-1]] + PLAN[1:] + [(.44, -.03)]
tube([(x, y, .53) for x, y in belt], .013, AMBER, 5, "belt")

# ---------------------------------------------------------------- 口の歯・目・バンパー
for z, w in ((.310, .147), (.272, .125)):
    tube([(-w, surf(w, z) + .012, z), (0, surf(0, z) + .012, z - .012), (w, surf(w, z) + .012, z)], .0095, STEEL, 6, "slat")
q = [(x, surf(x, z) - .001, z) for x, z in mouth]
tube([q[2]] + q[3:] + q[:3], .009, STEEL, 6, "lip")
for s in (-1, 1):
    x, z = .285 * s, .385
    y = surf(x, z)
    lathe([(.070, -.085), (.098, -.045), (.100, .030), (.092, .042), (.080, .042), (.077, .034)], STEEL, 14, (x, y, z), (90, 0, 0), name="eye_rim")
    lathe([(.080, .020), (.077, .037), (.052, .050), (.020, .056)], LAMP, 14, (x, y, z), (90, 0, 0), name="eye")
    # ひとみ：電球のかげ。まん中へ少し寄せる
    lathe([(.034, .040), (.034, .058), (.026, .063)], NAVY, 10, (x - .016 * s, y, z - .008), (90, 0, 0), name="pupil")
    lathe([(.011, .055), (.010, .067)], WHITE, 5, (x - .016 * s + .012, y, z + .008), (90, 0, 0), name="glint")
    # まぶた：上のひさし
    lid = [(.112 * math.cos(math.radians(a)), .112 * math.sin(math.radians(a))) for a in range(14, 167, 19)]
    lid += [(.093 * math.cos(math.radians(a)), .093 * math.sin(math.radians(a))) for a in range(166, 13, -19)]
    move(prism(lid, .122, TEAL, (x, y - .009, z)), rot=(0, 7 * s, 0), about=(x, y, z))
    # 目の後ろ：懐中電灯を穴に差してテープ
    tube([(x, y + .03, z), (x, y + .075, z)], .042, RED, 7, "torch_head")
    tube([(x, y + .07, z), (x, y + .165, z)], .026, RED, 6, "torch")
    box((x, y + .092, z), (.135, .018, .024), TAPE, .003, name="torch_tape")
    box((x, y + .108, z), (.062, .030, .058), TAPE, .006, name="torch_tape")
    # ウインカー
    lathe([(.030, -.02), (.030, .014), (.018, .026)], AMBER, 8, (.392 * s, surf(.392, .24) - .004, .24), (90, 0, 40 * s), name="winker")
    # タイヤ（丸太の輪切りを黒く塗った物。内側は木のまま）
    t = lathe([(.085, -.06), (.122, -.045), (.122, .045), (.085, .06)], NAVY, 12, (.30 * s, -.052, .122), (0, 90, 0), name="tyre")
    paint(t, WOOD, lambda c, n, s=s: n.x * s < -.95)

# バンパー：雨どいを曲げた物。端はテープで巻く
def bar(path, h, d, m, name):
    r = []
    for i, (x, y, z) in enumerate(path):
        r.append([(x, y - d, z - h * .5), (x, y - d, z + h * .5), (x, y - d * .45, z + h), (x, y + d, z + h), (x, y + d, z - h), (x, y - d * .45, z - h)])
    return loft(r, m, name=name)


bp = [(-.455, -.150, .165), (-.41, -.205, .155), (-.30, -.238, .142), (0, -.262, .135), (.30, -.238, .142), (.41, -.205, .155), (.455, -.150, .165)]
bar(bp, .029, .018, STEEL, "bumper")
for s in (-1, 1):
    bar([(.245 * s, -.2475, .1385), (.285 * s, -.2415, .141)], .033, .022, TAPE, "bumper_tape")
    box((.21 * s, -.232, .14), (.035, .036, .03), WOOD, .003, name="bumper_block")
# 番号札（絵は花）
box((0, -.277, .135), (.15, .012, .076), WHITE, .004, (0, 0, 0), name="plate")
for i in range(5):
    a = math.radians(90 + 72 * i)
    lathe([(.0105, 0), (.0095, .005)], RED, 6, (.0145 * math.cos(a), -.282, .135 + .0145 * math.sin(a)), (90, 0, 0), name="petal")
lathe([(.007, 0), (.006, .007)], AMBER, 6, (0, -.282, .135), (90, 0, 0), name="petal")
for x in (-.058, .058):
    lathe([(.0075, 0), (.005, .005)], NAVY, 6, (x, -.282, .135), (90, 0, 0), name="screw")

# ---------------------------------------------------------------- 行き先の幕：空き箱を裏から差しこんだ物
sy = surf(0, .972)
bx = box((0, sy + .075, .972), (.425, .125, .108), CARD, .004, name="sign_box")
paint(bx, NAVY, lambda c, n: n.y < -.9)
fy = sy + .0125
prism([(-.17, -.034), (-.105, .030), (-.075, .002), (-.055, .016), (-.005, -.034)], .010, TEAL, (0, fy - .002, .972), name="mount")
prism([(-.1235, .0118), (-.105, .030), (-.0871, .0133), (-.105, .006)], .012, WHITE, (0, fy - .003, .972), name="snow")
lathe([(.024, 0), (.022, .008)], AMBER, 10, (.03, fy + .002, .978), (90, 0, 0), name="sun")
prism([(.075, -.010), (.125, -.010), (.125, -.028), (.17, .002), (.125, .032), (.125, .014), (.075, .014)], .010, LAMP, (0, fy - .002, .970), name="arrow")
for x in (-.13, .13):
    box((x, sy + .138, .975), (.045, .008, .13), TAPE, .002, name="sign_tape")
    box((x, sy + .085, 1.034), (.045, .115, .022), TAPE, .002, name="sign_tape")
# 屋根の灯り
for x in (-.25, 0, .25):
    lathe([(.030, 0), (.028, .018), (.016, .031)], AMBER, 8, (x, -.09, 1.069), name="roof_lamp")

# ---------------------------------------------------------------- 耳：手鏡を角材の腕にテープどめ
for s in (-1, 1):
    x = .468 * s
    box((.445 * s, -.02, .895), (.085, .026, .026), WOOD, .003, name="mirror_arm")
    tube([(x, -.045, .925), (x, -.045, .84)], .012, RED, 6, "mirror_grip")
    box((x, -.033, .895), (.034, .056, .036), TAPE, .004, name="mirror_tape")
    m = lathe([(.044, -.012), (.051, -.006), (.051, .008), (.042, .013)], RED, 12, name="mirror")
    paint(m, WHITE, lambda c, n: n.z < -.95)
    move(m, scale=(1, 1.55, 1))
    move(m, rot=(90, 0, 0))
    move(m, loc=(x, -.045, .775))

# ワイパー
for s in (-1, 1):
    a = (.045 * s, surf(.05, .55) - .012, .553)
    b = (.17 * s, surf(.17, .63) - .020, .628)
    lathe([(.014, -.014), (.014, .010), (.008, .015)], STEEL, 8, a, (90, 0, 0), name="wiper_pivot")
    tube([a, b], .006, NAVY, 4, "wiper_arm")
    tube([(.085 * s, surf(.085, .60) - .016, .612), b, (.285 * s, surf(.285, .65) - .016, .654)], .009, NAVY, 5, "wiper_blade")

# ---------------------------------------------------------------- 後ろの骨組み
for s in (-1, 1):
    x = .395 * s
    box((x, .012, .475), (.046, .046, .95), WOOD, .004, name="post")
    box((x, .073, .024), (.056, .414, .048), WOOD, .005, name="foot")
    # 斜めの支え
    a, b = V((x, .235, .035)), V((x, .02, .49))
    L = (b - a).length
    box((a + b) / 2, (.036, .036, L), WOOD, .003, (math.degrees(math.atan2(b.z - a.z, b.y - a.y)) - 90, 0, 0), name="brace")
    for p in ((.045, .47), (.045, .10)):
        lathe([(.010, 0), (.010, .004), (.006, .008)], STEEL, 6, (x, p[0] - .011, p[1]), (-90, 0, 0), name="screw")
    # 重しのレンガ
    br = box((x * .985, .115, .073), (.075, .11, .052), RED, .006, name="brick")
    box((x * .985, .115, .051), (.083, .045, .103), TAPE, .003, name="brick_tape")
box((0, .018, .085), (.76, .034, .06), WOOD, .004, name="rail")
box((.135, .042, .285), (.165, .018, .46), WOOD, .004, name="stud")      # 運転台を支える板。札はここ
for x in (.085, .185):
    for z in (.085, .478):
        lathe([(.009, 0), (.009, .004), (.005, .007)], STEEL, 6, (x, .050, z), (-90, 0, 0), name="screw")
dp = [(-.417, .02), (-.417, -.08), (-.385, -.135), (-.31, -.187), (-.17, -.216), (0, -.224), (.17, -.216), (.31, -.187), (.385, -.135), (.417, -.08), (.417, .02)]
loft([[(x, y, z) for x, y in dp] for z in (.493, .517)], WOOD, name="dash")      # 運転台の板
box((0, .012, .478), (.80, .03, .05), WOOD, .004, name="rail2")

# ---------------------------------------------------------------- 主役：ハンドルは便座（ふた付き）
EGG = []
for i in range(18):
    t = 2 * math.pi * (i + .5) / 18
    c, s_ = math.cos(t), math.sin(t)
    k = .55 if s_ > 0 else 1                                          # +y（ちょうつがい側）は四角っぽく
    EGG.append((math.copysign(abs(c) ** (k if s_ > 0 else 1), c), math.copysign(abs(s_) ** (.8 if s_ > 0 else 1), s_)))


def egg(rx, ry, z, dy=0.0):
    return [(x * rx, y * ry + dy, z) for x, y in EGG]


def seat():
    rs = [egg(.158, .180, -.011), egg(.166, .188, 0), egg(.158, .180, .014), egg(.128, .150, .021, -.004),
          egg(.098, .114, .010, -.012), egg(.094, .110, -.011, -.012)]
    bm = bmesh.new()
    v = [[bm.verts.new(p) for p in r] for r in rs]
    for a, b in zip(v, v[1:] + v[:1]):
        for i in range(18):
            j = (i + 1) % 18
            bm.faces.new((a[i], a[j], b[j], b[i]))
    return obj(bm, WHITE, "toilet_seat")


HX, HC, TILT = -.155, V((-.155, .125, .655)), -52
W = [seat()]
W.append(box((0, -.012, -.014), (.262, .046, .016), WOOD, .003, name="spoke"))
for s in (-1, 1):
    W.append(box((.126 * s, -.012, .002), (.040, .056, .048), TAPE, .004, name="spoke_tape"))
W.append(lathe([(.044, -.008), (.044, .006), (.036, .010)], NAVY, 10, (0, -.012, 0), name="bell_base"))
W.append(lathe([(.037, .008), (.035, .022), (.022, .036), (.008, .040)], AMBER, 10, (0, -.012, 0), name="bell"))
W.append(lathe([(.007, .036), (.007, .050), (.004, .053)], NAVY, 6, (0, -.012, 0), name="bell_pin"))
W.append(tube([(0, -.012, -.27), (0, -.012, -.016)], .017, RED, 6, "column"))
W.append(lathe([(.030, -.050), (.030, -.018)], TAPE, 8, (0, -.012, 0), name="column_tape"))
for s in (-1, 1):
    W.append(box((.062 * s, .188, .002), (.034, .034, .028), WHITE, .004, name="hinge_lug"))
W.append(tube([(-.085, .200, 0), (.085, .200, 0)], .0115, STEEL, 6, "hinge_pin"))
for o in W:
    move(o, rot=(TILT, 0, 0))
    move(o, loc=HC)
th = math.radians(TILT)
hy, hz = HC.y + .200 * math.cos(th), HC.z + .200 * math.sin(th)
# ふた：ちょうつがいから、ぶらんと下がる
lid = loft([egg(.146, .168, -.010), egg(.164, .186, -.006), egg(.164, .186, .006), egg(.140, .160, .015), egg(.075, .085, .020)], WHITE, name="toilet_lid")
L = [lid]
for s in (-1, 1):
    L.append(box((.030 * s, .186, .000), (.026, .040, .016), WHITE, .003, name="lid_lug"))
    L.append(box((.105 * s, -.085, -.013), (.030, .016, .012), NAVY, .002, name="lid_foot"))
for o in L:
    move(o, loc=(0, -.200, 0))
    move(o, rot=(86, 0, 0))                                           # y（ちょうつがい側）が上、z（ふたの表）は正面側
    move(o, loc=(HX, hy, hz))
print("ちょうつがい", hy, hz)

fuda(.135, .28, "ushiro")
save(HERE, "bus")
