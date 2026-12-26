"""宇宙カプセル。python dougu/bl.py capsule/build_capsule.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
CREAM, RED, CHAR = mat("cream", "#E6DFCB"), mat("red", "#CF503A"), mat("char", "#2D2B33")
SCORCH, GREY, MINT = mat("scorch", "#8B5638"), mat("grey", "#8D99A5", .5), mat("mint", "#A3D2C6", .5)
YEL, WOOD, CARD = mat("yellow", "#EDB93F"), mat("wood", "#D9A862"), mat("card", "#B48552")
TAPE, GLASS = mat("tape", "#D3DADD", .5), mat("glass", "#2F6478", .4)

N, SLOPE = 16, .315
TILT = math.degrees(math.atan(SLOPE * math.cos(math.pi / N)))


def R(z):
    return .470 - (z - .15) * SLOPE


def P(u, z, inset=0.0):
    """16角すいの面の上の点。u は正面から何枚目の面か（小数でよい）。"""
    i = math.floor(u + .5)
    t = u + .5 - i
    c = [V((math.sin(math.radians(22.5 * q)), -math.cos(math.radians(22.5 * q)), 0)) for q in (i - .5, i + .5)]
    p = c[0].lerp(c[1], t) * (R(z) - inset)
    p.z = z
    return p


def patch(cols, rows, color, back, thick=.018, lift=0.0, name="patch"):
    """面にそって曲がる板。cols[(u(r), へこみ)]、rows[(z(k), へこみ)]。color(r, k) がます目の色。"""
    bm = bmesh.new()
    ms, idx = [], {}
    nr, nc = len(rows), len(cols)
    out, inn = [], []
    for r, (zf, zi) in enumerate(rows):
        out.append([bm.verts.new(P(uf(r), zf(k), max(zi, ui) - lift)) for k, (uf, ui) in enumerate(cols)])
        inn.append([bm.verts.new(P(uf(r), zf(k), thick)) for k, (uf, ui) in enumerate(cols)])

    def face(vs, m):
        if m.name not in idx:
            idx[m.name] = len(ms)
            ms.append(m)
        bm.faces.new(vs).material_index = idx[m.name]
    for r in range(nr - 1):
        for k in range(nc - 1):
            face((out[r][k], out[r][k + 1], out[r + 1][k + 1], out[r + 1][k]), color(r, k))
            face((inn[r][k + 1], inn[r][k], inn[r + 1][k], inn[r + 1][k + 1]), back)
    for r in range(nr - 1):
        for k in (0, nc - 1):
            face((out[r][k], out[r + 1][k], inn[r + 1][k], inn[r][k]), back if lift == 0 else color(r, min(k, nc - 2)))
    for k in range(nc - 1):
        for r in (0, nr - 1):
            face((out[r][k], out[r][k + 1], inn[r][k + 1], inn[r][k]), back if lift == 0 else color(min(r, nr - 2), k))
    o = obj(bm, ms[0], name)
    for m in ms[1:]:
        o.data.materials.append(m)
    return o


def on(o, u, z, out=0.0):
    """正面（-Y）向きに作った物を、u 枚目の面の高さ z に貼る。"""
    a, t = math.radians(22.5 * u), math.radians(TILT)
    n = V((math.sin(a) * math.cos(t), -math.cos(a) * math.cos(t), math.sin(t)))
    return move(o, P(u, z) + n * out, (-TILT, 0, 22.5 * u))


def ring(prof, m, n=16, name="ring"):
    """断面 (半径, 高さ) の輪を1周させた、穴のある輪。"""
    bm = bmesh.new()
    rs = [[bm.verts.new((r * math.cos(2 * math.pi * (i + .5) / n), r * math.sin(2 * math.pi * (i + .5) / n), z)) for r, z in prof] for i in range(n)]
    for i in range(n):
        for j in range(len(prof)):
            k = (j + 1) % len(prof)
            bm.faces.new((rs[i][j], rs[i][k], rs[(i + 1) % n][k], rs[(i + 1) % n][j]))
    return obj(bm, m, name)


def screw(m=GREY, r=.012):
    return lathe([(r, -.006), (r * .75, .007)], m, 5, rot=(90, 0, 0), name="screw")


def thin(o):
    """同じ平らな面・同じ色で割れている所を、1枚に戻して軽くする。"""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(.3), verts=bm.verts[:], edges=bm.edges[:], delimit={"MATERIAL"})
    bm.to_mesh(o.data)
    bm.free()
    return o


# ---- 外板（段ボール）。こげの炎と、塗り残しのぎざぎざは、面そのものの割り方で作る
def flame(u):                                                         # 炎の先の高さ
    tip = {0: .30, 1: .33, 2: .43, 3: .36, 4: .44, 5: .33}
    k = abs(u)
    return tip[min(5, round(k))] + (.03 if u > 0 else 0) if abs(k - round(k)) < .1 else .235 + .02 * (round(k * 2) % 4 == 1)


JAG = [.10, -.14, .12, -.10, .13, -.12, .08, -.15, .1, -.1, .1, -.1]
base = [-4.5, -4, -3.5, -3, -2.5, (-2.24, 0), (-2.23, 1), (-2.17, 1), (-2.16, 0), -2, -1.5, -1, -.5, 0]
base = [q if isinstance(q, tuple) else (q, 0) for q in base]
base += [(-u, g) for u, g in base[::-1][1:]]
us = [-5.3, -4.8] + [u for u, _ in base] + [4.8, 5.3]
cols = [(lambda r: -5.3, 0), (lambda r: -4.8 + JAG[r], 0)] + [(lambda r, u=u: u, .009 * g) for u, g in base] + [(lambda r: 4.8 + JAG[r + 1], 0), (lambda r: 5.3, 0)]
flat = lambda z: (lambda k: z)                                        # noqa: E731
rows = [(flat(.168), 0), (lambda k: flame(us[k]), 0), (lambda k: flame(us[k]) + .045 + .03 * (k % 2), 0), (flat(.60), 0), (flat(.74), 0),
        (flat(.862), 0), (flat(.865), .009), (flat(.877), .009), (flat(.88), 0), (flat(1.075), 0)]


def shellcolor(r, k):
    if k in (0, len(cols) - 2):
        return CARD
    if 5 <= r <= 7 or cols[k][1] and cols[k + 1][1]:
        return CHAR
    return [CHAR, SCORCH][r] if r < 2 else CREAM


shell = patch(cols, rows, shellcolor, CARD, name="shell")

# ---- ハッチ（一段厚い赤い板）。かどを落とす
hu = [-2.0, -1.72, -1.5, -1, -.5, 0, .5, 1, 1.5, 1.72, 2.0]
hz = lambda z, d: (lambda k: z + (d if k in (0, len(hu) - 1) else 0))  # noqa: E731
hrows = [(hz(.225, .045), 0), (lambda k: max(flame(hu[k]), .285), 0), (lambda k: max(flame(hu[k]), .285) + .04 + .025 * (k % 2), 0), (flat(.6), 0), (hz(.838, -.05), 0)]
hatch = patch([(lambda r, u=u: u, 0) for u in hu], hrows, lambda r, k: [CHAR, SCORCH, RED, RED][r], SCORCH, .003, .016, "hatch")
AX = 90 - TILT
C = P(0, .53) + V((0, math.sin(math.radians(AX)), -math.cos(math.radians(AX)))) * .028      # 窓を少し沈める


def door(o):                                                          # +Z 向きに作った物を、ななめの窓の軸に合わせる
    return move(o, C, (AX, 0, 0))


def W(x, y, z):
    return C + Matrix.Rotation(math.radians(AX), 3, "X") @ V((x, y, z))


hole = lambda r, a, b: door(lathe([(r, a), (r, b)], CARD, 16))         # noqa: E731
cut(shell, hole(.21, -.2, .1))
cut(hatch, hole(.21, -.2, .1))
thin(shell)
thin(hatch)
for u, z in ((-1.7, .775), (1.7, .775), (-1.72, .30), (1.72, .30)):
    on(screw(YEL, .014), round(u), z, .016) and None
    bpy.context.scene.objects[-1].data.transform(Matrix.Translation(P(u, z) - P(round(u), z)))

# ---- 洗濯機：本体・槽・ふた
cab = box((0, .185, .455), (.42, .49, .56), MINT, .022, name="washer")
cut(cab, hole(.198, -.40, .1))
cut(cab, lathe([(.135, -.03), (.135, .1)], CHAR, 14, (0, .43, .52), (-90, 0, 0)))
box((0, .185, .745), (.45, .515, .035), TAPE, .012, name="washertop")
drum = door(lathe([(.01, -.365), (.205, -.365), (.205, .0), (.19, .0), (.19, -.345), (.01, -.345)], GREY, 16, name="drum"))
for r, n in ((.055, 5), (.115, 10)):                                  # 槽の穴
    for i in range(n):
        a = 2 * math.pi * i / n
        door(lathe([(.013, -.35), (.013, -.343)], CHAR, 5, (r * math.cos(a), r * math.sin(a), 0), name="hole"))
for a in (20, 140, 260):                                              # 槽の中の羽根
    o = box((.178, 0, -.19), (.04, .05, .28), TAPE, .014, taper=(1, .8), name="paddle")
    door(move(o, rot=(0, 0, a)))
door(ring([(.19, -.12), (.246, -.12), (.246, .05), (.19, .062)], GREY, 20, "collar"))
door(ring([(.158, .05), (.222, .05), (.228, .066), (.222, .088), (.196, .104), (.166, .094)], MINT, 20, "doorring"))
door(ring([(.140, .03), (.170, .03), (.170, .088), (.158, .086)], GLASS, 20, "glassrim"))
for y in (-.06, .06):                                                 # ちょうつがい
    door(box((-.232, y, .066), (.05, .042, .046), CHAR, 0, name="hinge"))
door(box((.215, 0, .098), (.034, .12, .034), CHAR, .009, name="latch"))
for p, r, m, s in (((-.05, -.135, -.13), .075, RED, (1.2, .7, 1)), ((.07, -.13, -.16), .07, YEL, (1, .8, 1.2)), ((.01, -.10, -.2), .07, CREAM, (1.3, .8, .9))):
    door(ball(p, r, m, 1, s, (10, 20, 30), "laundry"))
j = W(.125, -.232, .085)
pts = curve([W(.10, -.165, .055), W(.118, -.212, .066), j, j + V((.004, -.012, -.05)), j + V((.002, -.002, -.10)), j + V((.018, 0, -.145)), j + V((.062, -.002, -.165)), j + V((.105, 0, -.165))], 2)
wide = [.030, .032, .034, .035, .036, .036, .036, .036, .037, .040, .043, .042, .040, .037, .020]
rg = []
for i, p in enumerate(pts):                                           # 平たい輪。布なので、うすくて幅が広い
    t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
    a = t.cross(V((0, 1, 0))).normalized()
    b = a.cross(t)
    rg.append([p + a * wide[i] * math.cos(q * math.pi / 4) + b * wide[i] * .5 * math.sin(q * math.pi / 4) for q in range(8)])
sock = loft(rg, CREAM, name="sock")
sock.data.materials.append(RED)
sock.data.materials.append(YEL)
for p in sock.data.polygons:                                          # しま、かかと、つま先（輪ごとに色を変える）
    p.material_index = {4: 1, 6: 1, 8: 1, 10: 2, 13: 2}.get(p.index // 8, 2 if p.index > 100 else 0)

# ---- 小窓2つ（目に見える）、まん中のつまみ、スラスター、手すり
for s in (-1, 1):
    f = box((0, 0, 0), (.080, .044, .115), GREY, .010, taper=(.8, 1), name="window")
    cut(f, box((0, -.03, 0), (.050, .036, .082), GLASS, 0, taper=(.8, 1)))
    prism([(-.017, .0), (-.005, .0), (.013, .032), (.001, .032)], .006, TAPE, (0, -.011, 0), name="shine").parent = None
    on(f, s * 1.02, .965)
    on(bpy.context.scene.objects["shine" if s < 0 else "shine.001"], s * 1.02, .965)
    pod = box((0, 0, 0), (.115, .05, .16), RED, .014, name="pod")
    on(pod, s * 3, .755)
    for z in (-.037, .037):                                           # 噴射口（中がへこんだ、らっぱ形）
        on(lathe([(.018, .0), (.030, .058), (.024, .058), (.012, .034)], CHAR, 7, (0, 0, z), (90, 0, 0), name="nozzle"), s * 3, .755)
    rail = tube(curve([(0, .012, -.085), (0, -.045, -.07), (0, -.045, .07), (0, .012, .085)], 2), .011, YEL, 6, "rail")
    on(rail, s * 3, .545)
    for z in (-.083, .083):
        on(box((0, -.002, z), (.045, .012, .04), GREY, 0, name="railfoot"), s * 3, .545)
    # 角材と、それに外板をとめるガムテープ
    a, b = P(s * 5.12, .12, .037), P(s * 5.12, 1.07, .037)
    tube([a, b], .025, WOOD, 4, "post")
    for z, q in ((.36, .02), (.62, -.022), (.95, .012)):              # はしをくるんで、角材まで回す
        c = [s * w for w in (4.56, 5.38)][::s]
        patch([(lambda r, u=u: u, 0) for u in c], [((lambda k, h=h: z + h + (q if k == (s < 0) else 0)), 0) for h in (-.028, .028)], lambda r, k: TAPE, TAPE, .036, .004, "tape")

# ---- 台と、食パンの耐熱タイル
bed = lathe([(.375, 0), (.40, .012), (.437, .125), (.437, .150), (.418, .162)], CHAR, N, name="bed")
paint(bed, WOOD, lambda c, n: n.z > .9 or c.y > .1)
loaf = [(-.066, -.088), (.066, -.088), (.072, .01), (.084, .035), (.080, .068), (.050, .088), (-.050, .088), (-.080, .068), (-.084, .035), (-.072, .01)]
for k in range(-7, 9):
    face_ = CHAR if abs(k) <= 4 else SCORCH if abs(k) == 5 else WOOD
    poly = loaf if k != 7 else loaf[:3] + [(.05, .022), (.045, .045), (.022, .05), (.012, .088)] + loaf[6:]
    bm = bmesh.new()                                                  # 食パン1枚。前の角だけ落とす
    rs = [[bm.verts.new((x * w, y, z_ * w)) for x, z_ in poly] for y, w in ((.018, 1), (-.008, 1), (-.016, .90))]
    for a, b in zip(rs, rs[1:]):
        for i in range(len(poly)):
            bm.faces.new((a[i], a[(i + 1) % len(poly)], b[(i + 1) % len(poly)], b[i]))
    bm.faces.new(rs[0])
    bm.faces.new(rs[-1])
    t = obj(bm, SCORCH, "toast")
    paint(t, face_, lambda c, n: abs(n.y) > .9)
    q = {-3: 5, 2: -7, 5: 6, -6: -5}.get(k, 0)
    d = .440
    for o in (t,):
        if o:
            move(o, rot=(0, q, 0))
            a = math.radians(22.5 * k)
            move(o, (math.sin(a) * d, -math.cos(a) * d, .101 + abs(q) * .0013), (10, 0, 22.5 * k))

# ---- 先：合板の丸い板、洗面器、てっぺんの灯り
lathe([(.180, 1.045), (.180, 1.078)], WOOD, N, name="topply")
basin = lathe([(.205, 1.064), (.214, 1.072), (.206, 1.086), (.184, 1.09), (.170, 1.137), (.150, 1.205), (.138, 1.215), (.125, 1.215), (.12, 1.205)], YEL, N, name="basin")
move(basin, about=(0, 0, 1.07), scale=(.93, .93, 1))
paint(basin, RED, lambda c, n: c.y < .03 and c.z < 1.21)
lathe([(.085, 1.20), (.085, 1.222), (.07, 1.228)], GREY, 12, name="lampbase")
lathe([(.062, 1.222), (.062, 1.262), (.045, 1.29), (.018, 1.30)], YEL, 12, name="lamp")

# ---- 後ろ：横木、たたんだ布（パラシュートのつもり）とひも、洗濯機の背中、ホース、コード
x = P(5.12, .955, .037)
box((0, x.y + .02, .955), (abs(x.x) * 2 + .05, .034, .045), WOOD, .005, name="crossbar")
for s in (-1, 1):
    move(screw(), (s * x.x, x.y + .037, .955), (0, 0, 180))
for i, (m, w) in enumerate(((RED, .27), (CREAM, .25), (RED, .255), (CREAM, .22))):
    box((.004 * (-1) ** i, .12, .779 + i * .033), (w, .20 - .008 * i, .037), m, .012, (0, 0, 3 * (-1) ** i), name="chute")
for s in (-1, 1):
    tube(curve([(s * .06, .12, .885), (s * .075, .11, .97), (s * .05, .09, 1.05)], 1), .007, TAPE, 4, "cord")
back = .43
o = lathe([(.098, -.012), (.106, 0), (.098, .012)], GREY, 14, (0, back - .012, .52), (-90, 0, 0), name="pulley")
for i in range(5):
    a = 2 * math.pi * i / 5 + .3
    lathe([(.02, .0), (.02, .0145)], CHAR, 5, (.064 * math.cos(a), back - .012, .52 + .064 * math.sin(a)), (-90, 0, 0), name="spoke")
lathe([(.035, -.02), (.035, .005)], GREY, 10, (0, back - .024, .52), (-90, 0, 0), name="hub")
for sx in (-.18, .18):
    for z in (.22, .69):
        move(screw(GREY, .013), (sx, back, z), (0, 0, 180))
hp = curve([(-.13, .40, .245), (-.135, .463, .25), (-.165, .468, .38), (-.17, .468, .55), (-.165, .465, .70), (-.15, .43, .80), (-.13, .36, .80), (-.125, .33, .75)], 2)
tube(hp, [.022 if i % 2 else .028 for i in range(len(hp))], TAPE, 6, "hose")
box((-.17, .455, .60), (.085, .06, .035), CHAR, .006, name="hoseclip")
cp = curve([(.13, .42, .30), (.135, .447, .30), (.15, .452, .42), (.172, .452, .60), (.165, .45, .735), (.14, .465, .775), (.10, .468, .75), (.085, .455, .72)], 2)
tube(cp, .009, CHAR, 4, "cable")
box((.085, .457, .70), (.042, .034, .055), CHAR, .008, name="plug")
for s in (-1, 1):
    box((.085 + s * .011, .457, .662), (.006, .014, .034), YEL, 0, name="prong")
lathe([(.036, 0), (.034, .012), (.024, .016), (.022, .034)], YEL, 10, (.02, .35, .761), name="knob")      # 洗濯機のつまみとボタン
for bx, m in ((.09, RED), (.135, CREAM), (.18, CREAM)):
    box((bx, .35, .768), (.032, .032, .018), m, 0, name="button")
box((.128, .433, .30), (.06, .014, .06), GREY, 0, name="inlet")
for s in (-1, 1):
    for y in (-.02, .39):
        box((s * .17, y, .166), (.05, .05, .032), CHAR, 0, name="foot")

fuda(.315, .55, "migi")
save(HERE, "capsule")
