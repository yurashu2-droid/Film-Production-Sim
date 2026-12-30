"""裏のごみ置き場。原点は床のまん中、正面 -Y"""
import os, sys, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *

start()
R = random.Random(7)
MID, AO = mat("midori", "#3F7C62", .6), mat("ao", "#2F6A96", .6)
KURO, GIN = mat("kuro", "#2A2C33"), mat("gin", "#98A2A6", .5)
KI, KI2 = mat("ki", "#A9733D"), mat("ki_usui", "#C99A5E")
NAMI, AKA = mat("nami", "#A5694A", .6), mat("aka", "#B2432F")
SHIRO, HADA = mat("shiro", "#EFE7D2"), mat("hada", "#E9D0AE")
KAIJU, KAIJU2 = mat("kaiju", "#D9813B"), mat("kaiju_koi", "#9C4F33")
KIN, FUKU = mat("kiiro", "#E3B14A"), mat("fukuro", "#5B6470", .5)


def hako(poly, w, m, x=0, name="hako"):
    """(y, z) の形を x 方向に w だけ厚くした物"""
    return prism(poly, w, m, (x, 0, 0), (0, 0, 90), name=name)


# ---------- 鉄の大きなごみ箱 ----------
OUT = [(-.40, .17), (-.55, .95), (.50, 1.22), (.42, .17)]
INN = [(-.36, .22), (-.505, .955), (-.505, 1.4), (.46, 1.4), (.46, 1.2), (.38, .22)]
SL = math.degrees(math.atan2(.27, 1.05))


def dumpster(cx, cy, m):
    o = []
    b = hako(OUT, 1.80, m)
    cut(b, hako(INN, 1.70, KURO))
    o.append(b)
    for s in (-1, 1):                                                 # 横のふち・つり上げの受け・ふちの骨
        o.append(box((.915 * s, .02, .72), (.05, .62, .13), GIN, .01))
        o.append(box((.90 * s, -.51, .56), (.09, .07, .82), m, .01, (-10.8, 0, 0)))
        for y in (-.30, .32):                                         # 車
            o.append(lathe([(.075, -.028), (.075, .028)], KURO, 9, (.70 * s, y, .0705), (0, 90, 0)))
            o.append(box((.70 * s, y, .145), (.10, .11, .06), GIN, 0))
    for x in (-.45, 0, .45):                                          # 正面の縦の骨
        o.append(box((x, -.495, .55), (.075, .05, .74), m, .008, (-10.8, 0, 0)))
    o.append(box((0, -.555, .93), (1.90, .07, .08), m, .012))         # 前のふち
    o.append(box((0, .50, 1.20), (1.90, .06, .08), m, .012))
    o.append(tube([(-.92, .52, 1.265), (.92, .52, 1.265)], .02, GIN, 6))        # ちょうつがいの棒
    for q in o:
        move(q, loc=(cx, cy, 0))


def lid(cx, cy, s, ang, m=KURO):
    """s = -1 左半分 / 1 右半分。ang = 閉じた所からの開き（度）"""
    o = [box((.465 * s, -.555, 0), (.90, 1.09, .035), m, .010)]
    for x in (-.25, 0, .25):
        o.append(box((.465 * s + x, -.55, .025), (.07, .92, .03), m, 0))
    o.append(box((.465 * s, -1.09, -.02), (.90, .03, .07), m, 0))
    o.append(box((.465 * s, -.01, .0), (.30, .06, .07), GIN, 0))
    for q in o:
        move(q, rot=(SL - ang, 0, 0))
        move(q, loc=(cx, cy + .52, 1.275))
GX, BX, Y = -1.42, .55, .22
dumpster(GX, Y, MID)
dumpster(BX, Y, AO)
lid(GX, Y, -1, 0)
lid(GX, Y, 1, 45)
for s in (-1, 1):
    lid(BX, Y, s, 281)
# 箱の印：緑＝魚の骨、青＝びん
f = Y - .483
def plate(cx, m):
    return box((cx, f - .013, .60), (.36, .03, .34), m, .008, (-10.8, 0, 0))
def on(cx, poly, m, d=.026):
    move(o_ := prism(poly, .014, m), rot=(-10.8, 0, 0)); move(o_, loc=(cx, f - d, .60))
plate(GX - .22, SHIRO); plate(BX + .22, SHIRO)
on(GX - .22, [(-.13, -.012), (.06, -.012), (.06, .012), (-.13, .012)], MID)
on(GX - .22, [(.05, -.055), (.09, -.055), (.145, 0), (.09, .055), (.05, .055)], MID)
on(GX - .22, [(-.10, 0), (-.145, -.06), (-.13, 0), (-.145, .06)], MID)
for x in (-.06, -.015, .03):
    on(GX - .22, [(x - .01, -.06), (x + .012, -.06), (x + .012, .06), (x - .01, .06)], MID)
on(BX + .22, [(-.055, -.13), (.055, -.13), (.055, .03), (.02, .075), (.02, .13), (-.02, .13), (-.02, .075), (-.055, .03)], AO)

# ---------- こわれた怪獣の頭：ふたを持ち上げて、のぞいている ----------
K = []
def ring8(y, w, z0, z1):
    zm = (z0 + z1) / 2
    return [(-w * .55, y, z0), (w * .55, y, z0), (w, y, zm - (zm - z0) * .4), (w, y, zm + (z1 - zm) * .4), (w * .6, y, z1), (-w * .6, y, z1), (-w, y, zm + (z1 - zm) * .4), (-w, y, zm - (zm - z0) * .4)]
up = loft([ring8(.34, .22, .16, .42), ring8(.22, .33, .06, .56), ring8(.0, .37, .05, .60), ring8(-.18, .33, .07, .53), ring8(-.36, .27, .09, .37), ring8(-.54, .25, .08, .33), ring8(-.66, .19, .10, .28)], KAIJU, name="kaiju")
K.append(up)
K.append(loft([ring8(.20, .24, -.12, .10), ring8(-.10, .29, -.17, .0), ring8(-.38, .25, -.20, -.09), ring8(-.56, .20, -.19, -.11), ring8(-.62, .14, -.17, -.12)], KAIJU, name="ago"))
K.append(box((0, -.12, .03), (.46, .50, .14), KURO, 0))               # 口の中
K.append(loft([ring8(-.05, .13, -.03, .02), ring8(-.35, .14, -.09, -.05), ring8(-.60, .10, -.13, -.09), ring8(-.70, .05, -.19, -.15)], AKA, name="shita"))
for s in (-1, 1):
    for i, y in enumerate((-.60, -.47, -.33, -.18)):                 # 歯（1本ぬけ）
        x = s * (.17, .225, .245, .285)[i]
        if s == 1 and i == 1:
            continue
        K.append(lathe([(.038, 0), (.005, -.085)], SHIRO, 5, (x, y, .105)))
        if i in (0, 2):
            K.append(lathe([(.032, 0), (.005, .07)], SHIRO, 5, (x * .88, y + .06, -.145)))
    K.append(lathe([(.03, 0), (.022, .012)], KURO, 6, (.075 * s, -.62, .30), (50, 0, 0)))
    K.append(lathe([(.09, 0), (.06, .10), (.012, .21)], SHIRO if s < 0 else KAIJU2, 7, (.30 * s, .04, .47), (0, 50 * s, 0)))
    # 頬のひれ
    K.append(prism([(0, -.10), (.13, -.14), (.09, -.02), (.18, .02), (.09, .09), (.13, .20), (0, .12)] if s > 0 else [(0, -.10), (-.13, -.14), (-.09, -.02), (-.18, .02), (-.09, .09), (-.13, .20), (0, .12)], .03, KAIJU2, (.33 * s, .14, .27), (0, 0, -20 * s)))
K.append(lathe([(.085, 0), (.055, .08), (.01, .19)], SHIRO, 7, (0, -.46, .32), (14, 0, 0)))
for x, z in ((-.17, .515), (.17, .515)):                              # 目の土手
    K.append(ball((x, -.13, z), .125, KAIJU2, 1, (1, 1, .85)))
K.append(ball((-.17, -.205, .535), .105, SHIRO, 2))
K.append(lathe([(.046, 0), (.046, .012)], KURO, 8, (-.155, -.304, .53), (90, 0, 6)))
K.append(lathe([(.082, 0), (.082, .012)], KURO, 9, (.17, -.247, .53), (80, 0, 0)))        # 目がとれた穴
co = []
for i in range(25):                                                   # ばねで垂れた右目
    t = i / 24
    a = t * math.pi * 8
    c = V((.17, -.25, .53)).lerp(V((.33, -.50, .20)), t) + V((0, -.09 * math.sin(t * math.pi), 0))
    co.append(c + V((.032 * math.cos(a), 0, .032 * math.sin(a))))
K.append(tube(co, .007, GIN, 4))
K.append(ball((.335, -.53, .13), .10, SHIRO, 2))
K.append(lathe([(.044, 0), (.044, .012)], KURO, 8, (.35, -.617, .115), (98, 0, 8)))
# 額の割れ目：中の段ボールの色が見える
K.append(prism([(-.05, .0), (-.02, .05), (-.05, .09), (.0, .14), (.03, .10), (.02, .05), (.06, .01), (.01, .02)], .02, KI2, (.03, -.215, .405), (-52, 0, 0)))
for q in K:
    move(q, rot=(4, -6, 9), scale=(1.12, 1.0, 1.08))
    move(q, loc=(GX + .45, Y - .20, 1.15))

# ---------- 青い箱：マネキンの足と、ごみ袋 ----------
def bag(c, r, m, sq=(1, 1, .8), knot=True):
    b = ball(c, r, m, 2, sq)
    for v in b.data.vertices:
        d = v.co - V(c)
        k = 1 + .10 * math.sin(d.x * 23 + c[0] * 9) * math.cos(d.y * 19) + .05 * math.sin(d.z * 31)
        v.co = V(c) + d * k
        v.co.z = max(v.co.z, c[2] - r * sq[2] * .86)
    if knot:
        t = max(v.co.z for v in b.data.vertices)
        lathe([(.075, -.05), (.03, .02), (.035, .05), (.085, .11), (.07, .115)], m, 7, (c[0], c[1], t), (8, 10, 0))
    return b
bag((BX - .55, Y - .10, .93), .34, FUKU, (1.05, 1, .75))
bag((BX + .60, Y + .05, .95), .33, SHIRO, (.9, 1, .75))
bag((BX + .05, Y + .10, .85), .36, FUKU, (1, 1, .7), False)
box((BX, Y - .02, .60), (1.66, .80, .10), KURO, 0)                    # 底のほうのかげ
def ashi(pts, rr, yaw, at, kutu):
    g = [tube(curve(pts, 2), sum([[a, (a + b) / 2] for a, b in zip(rr, rr[1:])], []) + [rr[-1]], HADA, 8)]
    e = V(pts[-1])
    d = (V(pts[-1]) - V(pts[-2])).normalized()
    # 足先：足首からつま先へ
    foot = [e - d * .02, e + d * .05 + V((0, -.03, 0)), e + d * .07 + V((0, -.13, .015)), e + d * .06 + V((0, -.23, .03))]
    g.append(tube(foot, [.045, .055, .046, .024], AKA if kutu else HADA, 8))
    if kutu:
        g.append(tube([e + d * .06 + V((0, .015, 0)), e + d * .17 + V((0, .045, .0))], [.026, .013], AKA, 6))
    g.append(lathe([(.088, -.014), (.088, .014)], KURO, 8, V(pts[2])))
    for q in g:
        move(q, rot=(0, 0, yaw)); move(q, loc=at)
ashi([(0, 0, 0), (-.05, 0, .28), (-.10, -.02, .50), (-.15, .01, .74), (-.19, .03, .95)], [.115, .10, .068, .076, .042], 12, (BX - .08, Y - .08, .92), True)
ashi([(0, 0, 0), (.13, -.06, .27), (.22, -.12, .46), (.30, -.34, .36), (.35, -.54, .24)], [.115, .10, .068, .074, .042], 0, (BX + .10, Y - .10, .92), False)

# ---------- 右のすみ：袋・しばった台本・ほうき ----------
bag((1.92, .52, .28), .33, FUKU, (1, .95, .95))
bag((2.08, .02, .24), .28, SHIRO, (1, 1, .95))
for i in range(5):
    box((1.90 + .012 * (i % 2), -.42, .045 + .07 * i), (.36, .28, .066), (SHIRO, KIN, SHIRO, AKA, SHIRO)[i], 0, (0, 0, (-3, 4, -2, 5, 0)[i] + 8))
box((1.905, -.42, .19), (.03, .32, .385), KI, 0, (0, 0, 9))
box((1.905, -.42, .19), (.40, .03, .385), KI, 0, (0, 0, 9))
tube([(2.26, -.30, .20), (2.385, -.10, 1.45)], .016, KI2, 6)
lathe([(.10, 0), (.085, .14), (.03, .24)], KIN, 8, (2.245, -.325, .02), (-9, 6, 0))

# ---------- 囲い：低い板べい（寄せ集め） ----------
def ita(p0, p1, h, n, skip=(), alt=()):
    p0, p1 = V(p0), V(p1)
    d = (p1 - p0)
    a = math.degrees(math.atan2(d.y, d.x))
    nrm = V((d.y, -d.x, 0)).normalized()
    for z in (.30, h - .22):
        box((p0 + p1) / 2 + nrm * .032 + V((0, 0, z)), (d.length, .04, .09), KI, 0, (0, 0, a))
    for i in range(n):
        if i in skip:
            continue
        hh = h + .05 * math.sin(i * 2.7 + p0.x)
        box(p0 + d * (i + .5) / n + V((0, 0, .03 + hh / 2)), (d.length / n - .02, .028, hh), KI2 if i not in alt else GIN, 0, (0, 1.0 * math.sin(i * 4.1), a))
ita((-2.42, .985, 0), (2.42, .985, 0), 1.38, 17, (), (4, 11))
ita((2.53, -.62, 0), (2.53, .95, 0), 1.18, 6, (3,), ())
# 左の囲いは、使い終わった「れんがの壁の書割」の切れはし
box((-2.52, .165, .63), (.05, 1.57, 1.20), AKA, .008)
for s in (-1, 1):
    for i in range(6):
        z = .12 + i * .2
        box((-2.52 + .026 * s, .165, z), (.012, 1.53, .022), SHIRO, 0)
        if i < 5:
            for k in range(4):
                y = -.50 + k * .4 + (.2 if i % 2 else 0)
                if y < .9:
                    box((-2.52 + .026 * s, y, z + .1), (.012, .022, .18), SHIRO, 0)

# ---------- 小屋根 ----------
def zr(y):
    return 2.02 + (1.10 - y) * .13
for x in (-2.51, 2.51):
    box((x, 1.0, .99), (.09, .09, 1.98), KI, .012)
    box((x, -.68, 1.08), (.09, .09, 2.16), KI, .012)
    box((x, -.68, .04), (.16, .16, .08), GIN, .02)
    y0, y1 = 1.05, -.86
    box((x, (y0 + y1) / 2, (zr(y0) + zr(y1)) / 2 - .055), (.07, 1.95, .09), KI, .008, (-7.4, 0, 0))
box((0, 1.0, .99), (.08, .06, 1.98), KI, .01)
for y in (.98, .10, -.72):
    box((0, y, zr(y) - .034), (5.10, .06, .068), KI, .008, (-7.4, 0, 0))
for s in (-1, 1):
    a, b = V((2.51 * s, -.68, 1.72)), V((2.12 * s, -.70, 2.18))
    tube([a, b], .024, KI2, 5)
def nami(x0, x1, y0, y1, m, lift=0, p=.24, kake=None):
    bm = bmesh.new()
    n = int(round((x1 - x0) / p * 2))
    a = []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        h = (.036 if i % 2 else 0) + lift
        ya = y0 + (kake(x) if kake else 0)
        a.append([bm.verts.new(q) for q in ((x, ya, zr(ya) + h), (x, y1, zr(y1) + h), (x, y1, zr(y1) + h + .012), (x, ya, zr(ya) + h + .012))])
    for p_, q in zip(a, a[1:]):
        for j in range(4):
            bm.faces.new((p_[j], p_[(j + 1) % 4], q[(j + 1) % 4], q[j]))
    bm.faces.new(a[0]); bm.faces.new(a[-1])
    return obj(bm, m, "namiita")
nami(-2.6, .24, -.92, 1.10, NAMI)
nami(.12, 2.6, -.92, 1.10, GIN, .013, kake=lambda x: .22 if x > 2.3 else (.08 if x > 2.1 else 0))

# ---------- からす：書割の囲いの上で、フィルムをくわえている ----------
C = []
C.append(loft([[(w * math.cos(2 * math.pi * j / 7), y + 0, z + h * math.sin(2 * math.pi * j / 7)) for j in range(7)] for y, w, h, z in ((.26, .03, .012, .10), (.12, .055, .04, .14), (0, .085, .085, .19), (-.10, .07, .08, .25), (-.15, .058, .06, .31))], KURO, name="karasu"))
C.append(ball((0, -.17, .345), .068, KURO, 1))
C.append(lathe([(.028, 0), (.005, .11)], GIN, 5, (0, -.225, .335), (98, 0, 0)))
for s in (-1, 1):
    C.append(lathe([(.016, 0), (.016, .006)], KIN, 6, (.052 * s, -.20, .362), (90, 0, 65 * s)))
    C.append(prism([(-.12, .03), (.09, .055), (.10, -.02), (-.02, -.055), (-.20, -.02)], .02, FUKU, (.085 * s, 0, .19), (0, 0, -90)))
    C.append(tube([(.035 * s, .0, .13), (.035 * s, -.02, .0)], .008, GIN, 4))
C.append(tube([(0, -.31, .33), (.02, -.33, .22), (-.02, -.31, .10), (.03, -.33, -.02)], .018, KIN, 4))
for q in C:
    move(q, rot=(0, 0, 14), scale=(1.15, 1.15, 1.15))
    move(q, loc=(-2.50, -.34, 1.226))
save(HERE, "gomi_okiba")
