import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path[:0] = [os.path.join(HERE, "..", "dougu"), os.path.join(HERE, "..", "doramu_yama")]
from kan import *

start()
BLUE, RED, YEL, TEAL = mat("ao", "#3b6ea5", .55), mat("aka", "#c4503a", .55), mat("ki", "#d9a441", .55), mat("midori", "#4e777c", .55)
RUST, DARK, IRON, CREAM = mat("sabi", "#7a4a34"), mat("dark", "#33363c"), mat("iron", "#a9b2b6", .45), mat("cream", "#eadfc2")
WOOD, WOOD2 = mat("wood", "#c08c50"), mat("wood2", "#7e5433")

# たるのまま2本
put(kan(BLUE, RUST, [(-60, .44, .05, .2)], bung=IRON) + drip(CREAM, -4, [(-.5, .1, .42), (.1, .5, .66)]) + drip(CREAM, -5, [(-.1, .5, .72)])
    + pool(CREAM, [(.04, -.25), (.02, -.15), (-.10, -.12), (-.12, -.22), (-.05, -.255)]), (-.90, -.02, 0), (0, 0, 10))
put(kan(TEAL, RUST, [(-110, .73, .04, .2)]) + drip(YEL, -2, [(-.5, 0, .5), (0, .5, .7)]), (-.45, .31, 0), (0, 0, -14))

# 机：赤い缶に、ます目の板
T = (.13, -.12)
o = kan(RED, RUST, [(-80, .16, .04, .2)])
paint(o[0], CREAM, lambda c, q: .33 < c.z < .55 and abs(q.z) < .5)
put(o, (*T, 0))
A = 12
B = [box((0, y, .892), (.60, .07, .026), WOOD2, .004) for y in (-.18, .18)]                 # 板の裏の桟
W = .66
B += [box((-W / 3 + W / 3 * i, 0, .919), (W / 3 - .004, W - (.02 if i == 1 else 0), .032), WOOD, .006) for i in range(3)]
G, S = .078, 7                                                                               # ます目 7 × 7
B += [box((0, 0, .9365), (G * S + .024, G * S + .024, .007), WOOD2, 0)]
B += [box((0, 0, .9395), (G * S, G * S, .005), CREAM, 0)]
B += [box(((i - 3) * G, (j - 3) * G, .9405), (G, G, .006), TEAL, 0) for i in range(S) for j in range(S) if (i + j) % 2]
Z = .9412


def cell(i, j):
    return ((i - 3) * G, (j - 3) * G)


def bolt(x, y, h=.115, m=IRON, k=1.15):
    B.append(lathe([(.030 * k, 0), (.030 * k, .022 * k)], m, 6, (x, y, Z), (0, 0, 13)))
    B.append(lathe([(.015 * k, 0), (.015 * k, h - .02), (.010 * k, h - .012)], m, 6, (x, y, Z + .021 * k)))


def nut(x, y, m=RUST, z=0.0, k=1.12, rot=0):
    o = (loft([[(r * k * math.cos(i * math.pi / 3), r * k * math.sin(i * math.pi / 3), q * k) for i in range(6)]
                   for r, q in ((.016, 0), (.032, 0), (.032, .026), (.016, .026), (.016, 0))], m, False, (x, y, Z + z), (0, 0, rot), "natto"))
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()
    B.append(o)


for i, j in ((0, 1), (1, 3), (1, 5), (0, 4)):
    bolt(*cell(i, j))
bolt(*cell(0, 3), .165, IRON, 1.35)                                    # ボルトの王（ナットをかぶる）
nut(*cell(0, 3), YEL, .122, 1.1, 10)
for i, j in ((6, 2), (5, 4), (6, 5), (4, 3)):
    nut(*cell(i, j), rot=i * 17 + j * 9)
nut(*cell(6, 3), RUST, 0, 1.3)                                        # ナットの王（3段重ね）
nut(*cell(6, 3), RUST, .033, 1.12, 20)
nut(*cell(6, 3), YEL, .061, .9, 5)
for k, (x, y) in enumerate(((.29, -.29), (.295, -.225))):              # 取ったこま
    nut(x, y, IRON if k else RUST, -.007, .8, k * 25)
put(B, (*T, 0), (0, 0, A))

# いす：切った黄色い缶。座って机（-X がわ）を向く。まず背もたれを +X がわに作る
SEAT, TOP = .40, .84
c = [lathe([q for q in BODY if q[1] < SEAT - .05] + [(.277, SEAT), (.262, SEAT + .001)], YEL, N, name="isu")]
paint(c[0], RUST, lambda p, q: p.z < .04)
paint(c[0], WOOD, lambda p, q: q.z > .9 and p.z > .3)
AR = [-ST * 4 + ST * 8 * i / 8 for i in range(9)]                       # 背の開き（面の境に合わせる）
AR = [ST * (i + .5) for i in range(-5, 5)]


def top(a):                                                            # ひじかけから背へ上がる線
    k = min(1, max(0, (abs(a) / ST - 1.3) / 2.4))
    return TOP - (TOP - .60) * (k * k * (3 - 2 * k))


rings = []
for a in AR:
    t = top(a)
    zs = [SEAT - .02, SEAT + .10, .556, .574, .59, .608]
    out = [((.277 if z not in (.574, .59) else .290), min(z, t)) for z in zs] + [(.277, t)]
    rr = [(r * math.cos(a), r * math.sin(a), z) for r, z in out] + [(.262 * math.cos(a), .262 * math.sin(a), t), (.262 * math.cos(a), .262 * math.sin(a), SEAT - .02)]
    rings.append(rr)
s = loft(rings, YEL, name="se")
paint(s, CREAM, lambda p, q: q.x * p.x + q.y * p.y < -.01 and p.z > SEAT)
c.append(s)
E_ = [(.27 * math.cos(AR[0]), .27 * math.sin(AR[0]), SEAT + .01)] + [(.27 * math.cos(a), .27 * math.sin(a), top(a) + .004) for a in AR] + [(.27 * math.cos(AR[-1]), .27 * math.sin(AR[-1]), SEAT + .01)]
c.append(tube(E_, .017, TEAL, 6, "hose"))                              # 切り口に、割ったホース
c += [box((.27 * math.cos(a), .27 * math.sin(a), top(a)), (.05, .05, .03), DARK, .004, (0, 0, math.degrees(a))) for a in (ST * 2.0, -ST * 2.0)]
c += put(zabuton(.37, .13, RED, YEL), (-.035, 0, SEAT), (0, 0, 4))
c += [move(box((0, 0, 0), (.09, .075, .012), BLUE, .003), (-.145, -.05, SEAT + .1155), (0, -10.5, 0))]     # つぎあて
put(c, (.87, .06, 0), (0, 0, 16))

# やかんと湯のみ（待っている人の分）
K = [lathe([(.085, 0), (.108, .03), (.108, .075), (.075, .125), (.04, .135)], YEL, 10), lathe([(.05, .13), (.045, .145), (.012, .15), (.016, .17), (.008, .178)], YEL, 8),
     tube([(.09, 0, .05), (.145, 0, .085), (.165, 0, .125)], [.022, .015, .011], YEL, 6),
     tube(curve([(-.085, 0, .10), (-.085, 0, .20), (0, 0, .245), (.085, 0, .20), (.085, 0, .10)], 2), .009, DARK, 5)]
put(K, (-.50, .33, .858), (0, 0, -130))
for x, y, m in ((-.33, .19, CREAM), (-.79, -.13, RED)):
    lathe([(.026, 0), (.036, .06), (.029, .06), (.026, .045)], m, 8, (x, y, .858))
save(HERE, "doramu_retsu")
