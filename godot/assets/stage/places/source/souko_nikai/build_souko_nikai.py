"""倉庫の中二階。 python dougu/bl.py souko_nikai/build_souko_nikai.py"""
import os, sys, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
random.seed(4)
TEAL, TEALD = mat("teal", "#2F7F80", .6), mat("teald", "#215A60", .6)
YEL, INK = mat("yellow", "#EDB63A", .6), mat("ink", "#2B2F3A")
ST, STD = mat("steel", "#8E9CA6", .55), mat("steeld", "#74838F", .55)
CREAM, CREAMD = mat("cream", "#E9DCB8"), mat("creamd", "#C9B586")
WOOD, WOODD = mat("wood", "#C9965A"), mat("woodd", "#8A5A36")
RED, WARM = mat("red", "#CC4B3E"), mat("warm", "#FFE2A0", .6, 0, 1.6)
PALE, WATER = mat("pale", "#E6EAEA", .5), mat("water", "#6CC3DE", .3)
TOP, XL, XR, YF = 2.8, -7.5, 3.5, -4.6


def hbeam(a, b, w, h, m, t=.03, up=(0, 0, 1), name="hbeam"):
    """a から b への H 形の鉄。h は up の向きの高さ、w は幅。"""
    a, b, u = V(a), V(b), V(up)
    s = (b - a).normalized().cross(u).normalized()
    w, h, e = w / 2, h / 2, t / 2
    p = [(-w, -h), (w, -h), (w, -h + t), (e, -h + t), (e, h - t), (w, h - t), (w, h), (-w, h), (-w, h - t), (-e, h - t), (-e, -h + t), (-w, -h + t)]
    return loft([[q + s * x + u * z for x, z in p] for q in (a, b)], m, name=name)


def bar(a, b, r, m, n=6, name="bar"):
    return tube([a, b], r, m, n, name)


def cup(prof, m, n, loc, wat=None, name="cup"):
    """上の開いた入れ物。prof は外側の (半径, 高さ)。中をへこませ、水面を張る。"""
    r, z = prof[-1]
    d = prof[-1][1] - prof[0][1]
    lathe(list(prof) + [(r * .86, z), (r * .8, z - d * .3)], m, n, loc, name=name)
    if wat:
        lathe([(r * .81, z - d * .32), (r * .81, z - d * .26)], wat, n, loc, name="mizu")


# ---------------------------------------------------------------- 骨組み
CX = (-7.3, -3.7, -.1, 3.3)
BZ = TOP - .04 - .13                                                    # 梁の真ん中の高さ（下の面 2.50）
for i, x in enumerate(CX):
    for y in (-4.42, -.16):
        hbeam((x, y, .03), (x, y, BZ), .18, .18, TEAL, .035, (0, 1, 0), "hashira")
        box((x, y, .02), (.34, .30 if y < -1 else .3, .04), TEALD, 0, name="hashira_ashi")
        for s in ((-1, 1) if i in (1, 2) else ((1,) if i == 0 else (-1,))):
            if y < -1:
                tube([(x + s * .0, y, 1.98), (x + s * .56, y - .06, 2.60)], .05, TEALD, 4, "houzue")
    hbeam((x, -4.5, BZ), (x, 0, BZ), .14, .26, TEALD, .03, name="hari")
    # 前の柱の足：ぶつけても分かるように黄と黒のまき物
    for k in range(4):
        box((x, -4.42, .16 + k * .22), (.25, .25, .222), (YEL, INK)[k % 2], 0, name="hogo")
for x in (-5.5, -1.9, 1.6):
    hbeam((x, -4.5, BZ + .03), (x, 0, BZ + .03), .09, .20, TEALD, .025, name="neda")
box(((XL + XR) / 2, YF + .04, BZ - .005), (XR - XL, .08, .27), TEAL, 0, name="maebari")
for z in (BZ - .12, BZ + .115):
    box(((XL + XR) / 2, YF + .03, z), (XR - XL, .10, .035), TEAL, 0, name="maebari_fuchi")
box(((XL + XR) / 2, -.04, BZ), (XR - XL, .08, .26), TEAL, 0, name="ushirobari")
for x in (XL + .04, XR - .04):
    box((x, YF / 2, BZ), (.08, 4.6, .26), TEAL, 0, name="yokobari")
for x in (-5.5, -1.9, 1.6):                                            # 梁の継ぎ目の添え板
    box((x, YF - .005, BZ), (.34, .025, .19), TEALD, 0, name="soeita")
    for dx in (-.11, .11):
        box((x + dx, YF - .024, BZ), (.045, .02, .045), ST, 0, (0, 45, 0), name="boruto")

# ---------------------------------------------------------------- 床：しま鋼板（板の割り・色の差・すべり止めの粒）
xs = [XL + (XR - XL) * i / 5 for i in range(6)]
for i in range(5):
    for j, (y0, y1) in enumerate(((-4.6, -2.3), (-2.3, 0))):
        m = STD if (i * 3 + j * 2) % 5 in (0, 3) else ST
        box(((xs[i] + xs[i + 1]) / 2, (y0 + y1) / 2, TOP - .02), (xs[i + 1] - xs[i] - .014, y1 - y0 - .014, .04), m, 0, name="yuka")
for x in xs[1:-1]:                                                       # 継ぎ目の下の当て板
    box((x, YF / 2, TOP - .05), (.10, 4.5, .03), TEALD, 0, name="yuka_ate")
box(((XL + XR) / 2, -2.3, TOP - .052), (10.9, .10, .03), TEALD, 0, name="yuka_ate")
bm = bmesh.new()
S = .34
for i in range(int(11 / S)):
    for j in range(int(4.6 / S)):
        x, y = XL + .22 + i * S, -.24 - j * S
        if (x < -4.45 and y < -1.95) or (-1.6 < x < .6 and y < -4.15):
            continue
        a = math.radians(45 if (i + j) % 2 else -45)
        c, s = math.cos(a), math.sin(a)
        bm.faces.new([bm.verts.new((x + u * c - v * s, y + u * s + v * c, TOP + .004)) for u, v in ((-.10, 0), (0, -.022), (.10, 0), (0, .022))])
o = obj(bm, STD, "yuka_tsubu")                                          # 平らな粒。上からしか見えないので、うすい面だけ
for f in o.data.polygons:
    assert abs(f.normal.z) > .99
if o.data.polygons[0].normal.z < 0:
    o.data.flip_normals()

# ---------------------------------------------------------------- 階段：14 段で 2.8 m、35 度
RUN, G = 4.0, 4.0 / 14
SL = 2.8 / RUN
for y in (-.13, -1.47):
    top = lambda x: (7.5 - x) * SL + .10
    prism([(7.5, 0), (7.5, .10), (XR, top(XR) - .10), (XR, top(XR) - .42), (7.5 - .32 / SL, 0)], .06, TEAL, (0, y, 0), name="kaidan_keta")
    box((7.36, y, .015), (.30, .14, .03), TEALD, 0, name="kaidan_ashi")
for k in range(1, 14):
    x = 7.5 - G * k
    box((x - .125, -.8, .2 * k - .022), (.27, 1.30, .044), STD if k in (4, 9) else ST, 0, name="dan")
    box((x + .008, -.8, .2 * k - .025), (.03, 1.30, .056), YEL, 0, name="dan_hana")
box((XR - .01, -.8, TOP - .03), (.05, 1.3, .064), YEL, 0, name="dan_hana")

# ---------------------------------------------------------------- 手すり
H = 1.0


def rail(a, b, n, toe=True, ends=(True, True)):
    a, b = V(a), V(b)
    for i in range(n + 1):
        if (i == 0 and not ends[0]) or (i == n and not ends[1]):
            continue
        p = a.lerp(b, i / n)
        bar(p + V((0, 0, -.12 if not toe else -.01)), p + V((0, 0, H - .02)), .028, YEL, name="tesuri_hashira")
        if toe:
            box(p + V((0, 0, .012)), (.12, .12, .024), YEL, 0, name="tesuri_za")
    bar(a + V((0, 0, H - .03)), b + V((0, 0, H - .03)), .034, YEL, name="tesuri_ue")
    bar(a + V((0, 0, .52)), b + V((0, 0, .52)), .024, YEL, name="tesuri_naka")
    if toe:
        d = b - a
        box((a + b) / 2 + V((0, 0, .06)), (abs(d.x) + .03, abs(d.y) + .03, .12), YEL, 0, name="tesuri_saki")


rail((-4.42, -4.52, TOP), (-1.5, -4.52, TOP), 2)
rail((.5, -4.52, TOP), (3.42, -4.52, TOP), 2)
rail((3.42, -4.52, TOP), (3.42, -1.47, TOP), 2, ends=(False, True))
rail((XL + .08, -1.95, TOP), (XL + .08, -.08, TOP), 1)
rail((7.36, -1.47, .14 * SL + .06), (3.42, -1.47, TOP), 3, False, (True, False))

# ---------------------------------------------------------------- 撮る所：黄と黒の帯、鎖、カメラの絵の札
n = 10
for i in range(n):
    w = 2.0 / n
    x = -1.5 + w * i
    sk = .12
    pts = [(max(-1.5, x - sk), -4.585), (min(.5, x + w - sk) if i < n - 1 else .5, -4.585), (min(.5, x + w + sk), -4.27), (min(.5, x + sk) if i else -1.5, -4.27)]
    loft([[(px, py, z) for px, py in pts] for z in (TOP - .002, TOP + .008)], (YEL, INK)[i % 2], name="obi")
for x in (-1.5, .5):
    lathe([(.05, 0), (.05, .10)], INK, 6, (x, -4.52, TOP + .80), name="kusari_kanagu")
N = 15                                                                  # 鎖：たて・よこの輪を交互に
cp = []
for i in range(N + 1):
    t = i / N
    cp.append(V((-1.46 + 1.92 * t, -4.52, TOP + .86 - .34 * (1 - (2 * t - 1) ** 2))))
for i in range(N):
    a, b = cp[i], cp[i + 1]
    d = (b - a)
    an = -math.degrees(math.atan2(d.z, d.x))
    box((a + b) / 2, (d.length + .055, .026 if i % 2 else .075, .075 if i % 2 else .026), RED if i // 2 % 2 else PALE, 0, (0, an, 0), name="kusari")
for x, y, r in ((-.95, -3.55, 35), (-.05, -3.55, -35), (-.5, -4.1, 0)):   # 三脚の足を置く印
    box((x, y, TOP + .003), (.26, .06, .016), RED, 0, (0, 0, r), name="shirushi")
    box((x, y, TOP + .003), (.06, .26, .014), RED, 0, (0, 0, r), name="shirushi")


def camera_fuda(o, s, depth=.05, arrow=False):
    """カメラの絵の札（正面向き）。"""
    x, y, z = o
    w = 1.75 if arrow else 1.0
    box((x, y, z), (w * s, depth, .66 * s), YEL, .02, name="fuda_ita")
    f = y - depth / 2 - .008
    cx = x - (.36 * s if arrow else 0)
    box((cx - .08 * s, f, z - .09 * s), (.44 * s, .03, .26 * s), INK, 0, name="fuda_e")
    for dx, r in ((-.19, .105), (.04, .125)):
        lathe([(r * s, 0), (r * s, .03)], INK, 10, (cx + dx * s, f + .015, z + .13 * s), (90, 0, 0), name="fuda_e")
        lathe([(r * s * .36, 0), (r * s * .36, .012)], YEL, 6, (cx + dx * s, f - .012, z + .13 * s), (90, 0, 0), name="fuda_e")
    prism([(.15 * s, -.05 * s), (.36 * s, .06 * s), (.36 * s, -.24 * s), (.15 * s, -.13 * s)], .03, INK, (cx, f, z), name="fuda_e")
    if arrow:
        prism([(-.07 * s, -.22 * s), (.07 * s, -.22 * s), (.07 * s, .02 * s), (.2 * s, .02 * s), (0, .24 * s), (-.2 * s, .02 * s), (-.07 * s, .02 * s)], .03, RED, (x + .52 * s, f, z), name="fuda_e")


camera_fuda((-.5, YF - .035, BZ - .10), .70)
camera_fuda((6.0, -1.518, 1.62), .62, .04, True)                         # 階段の手すりの札（上がれ・撮れる）
# 手すりにかけたメガホン（撮る所のわき）
mg = [lathe([(.05, 0), (.06, .10), (.13, .32), (.17, .36), (.15, .36), (.05, .2)], RED, 8, name="megahon"), lathe([(.065, -.05), (.065, .03)], PALE, 8, name="megahon"),
      box((0, .10, .06), (.045, .20, .07), INK, 0, name="megahon")]
for q in mg:
    q.data.transform(Matrix.Translation((.95, -4.42, TOP + 1.05)) @ Euler((math.radians(82), 0, math.radians(-14))).to_matrix().to_4x4() @ Matrix.Rotation(math.radians(180), 4, "Z"))
box((.93, -4.52, TOP + 1.04), (.05, .10, .19), INK, 0, name="megahon")
# 手すりにとめた投光器：舞台を向く
for x in (2.55,):
    bar((x, -4.52, TOP + .9), (x, -4.52, TOP + 1.42), .025, INK, name="toukou")
    box((x, -4.52, TOP + .96), (.09, .11, .14), INK, 0, name="toukou")
    box((x, -4.56, TOP + 1.50), (.50, .20, .34), INK, .03, (-22, 0, 8), name="toukou")
    box((x - .013, -4.665, TOP + 1.458), (.40, .03, .25), WARM, 0, (-22, 0, 8), name="toukou")
    for s in (-1, 1):
        box((x + s * .262, -4.60 + s * .03, TOP + 1.49), (.02, .30, .32), INK, 0, (-22, 0, 8 - s * 22), name="toukou")
# 横の手すりに干した手ぬぐい
prism([(-.17, 0), (.17, .0), (.16, -.60), (.03, -.57), (-.16, -.63)], .015, PALE, (3.465, -2.8, TOP + 1.0), (0, 0, 90), name="tenugui")
prism([(-.17, 0), (.17, .0), (.16, -.34), (-.17, -.32)], .015, PALE, (3.375, -2.8, TOP + 1.0), (0, 0, 90), name="tenugui")
box((3.42, -2.8, TOP + 1.004), (.105, .34, .016), PALE, 0, name="tenugui")
for z in (-.50, -.40):
    box((3.475, -2.8, TOP + 1.0 + z), (.012, .33, .06), TEAL, 0, name="tenugui")

# ---------------------------------------------------------------- 管理人の小部屋（x -7.5〜-4.5、y -4.6〜-2.0、高さ 2.4）
X0, X1, Y0, Y1 = -7.46, -4.5, -4.58, -2.0
XM, YM = (X0 + X1) / 2, (Y0 + Y1) / 2
box((XM, YM, TOP + .05), (X1 - X0, Y1 - Y0, .10), WOODD, 0, name="heya_yuka")
Z = TOP
for x in (X0 + .06, X1 - .06):                                         # 四すみの柱
    for y in (Y0 + .06, Y1 - .06):
        box((x, y, Z + 1.13), (.13, .13, 2.22), WOODD, 0, name="heya_hashira")


def boards(a, b, z0, z1, k, nrm, m=CREAM):
    """よろい張りの板壁。a-b の線にそって k 枚、下のふちを外へ出す。最下段は汚れた色。"""
    a, b, nrm = V((*a, 0)), V((*b, 0)), V((*nrm, 0))
    h = (z1 - z0) / k
    for i in range(k):
        z = z0 + h * i
        r = [(-.02, 0), (.038, 0), (.012, h), (-.02, h)]
        loft([[q + nrm * u + V((0, 0, z + v)) for u, v in r] for q in (a, b)], CREAMD if i == 0 and z0 < Z + .3 else m, name="heya_kabe")


FY, RX = Y0 + .05, X1 - .05
boards((X0 + .1, FY), (X1 - .1, FY), Z + .08, Z + .80, 4, (0, -1))
boards((X0 + .1, FY), (X1 - .1, FY), Z + 1.80, Z + 2.22, 2, (0, -1))
boards((RX, -2.95), (RX, Y0 + .1), Z + .08, Z + .80, 4, (1, 0))
boards((RX, -2.1), (RX, Y0 + .1), Z + 1.98, Z + 2.22, 1, (1, 0))
boards((RX, -2.95), (RX, Y0 + .1), Z + 1.80, Z + 1.98, 1, (1, 0))
box((X0 + .04, YM, Z + 1.16), (.06, Y1 - Y0 - .1, 2.14), CREAM, 0, name="heya_kabe")
box((XM, Y1 - .04, Z + 1.16), (X1 - X0 - .1, .06, 2.14), CREAM, 0, name="heya_kabe")
for x in (-6.5, -5.5):
    box((x, Y1 - .005, Z + 1.16), (.07, .03, 2.14), CREAMD, 0, name="heya_mejiri")
paint(box((XM, YM, Z + 2.21), (X1 - X0 - .1, Y1 - Y0 - .1, .05), CREAMD, 0, name="heya_tenjou"), CREAM, lambda c, n: n.z < -.5)
# 正面の窓：3枚の引き違い。右の1枚は開けて重ねてある
for z in (.82, 1.79):
    box((XM, FY - .015, Z + z), (X1 - X0 - .2, .17 if z < 1 else .12, .07), WOODD, .012, name="mado")
wx = (X0 + .13, X0 + 1.04, X0 + 1.95)
for i, x in enumerate(wx[:2] + (wx[1] + .13,)):
    y = FY + (.0 if i < 2 else .045)
    for dx in (0, .88):
        box((x + dx + .02, y, Z + 1.305), (.05, .04, .93), WOOD, 0, name="mado")
    for z in (.875, 1.735, 1.42):
        box((x + .46, y, Z + z), (.88, .036, .05), WOOD, 0, name="mado")
# 横の窓と戸
for z in (.82, 1.79):
    box((RX + .01, -3.72, Z + z), (.13, 1.56, .07), WOODD, .012, name="mado")
box((RX, -3.72, Z + 1.305), (.04, .05, .93), WOOD, 0, name="mado")
for y in (-2.97, -2.08):
    box((RX + .015, y, Z + 1.05), (.11, .08, 1.95), WOODD, 0, name="to_waku")
box((RX, -2.525, Z + 1.04), (.05, .82, 1.88), TEAL, .01, name="to")
box((RX + .03, -2.525, Z + 1.45), (.02, .46, .56), TEALD, 0, name="to")
box((RX + .036, -2.525, Z + 1.45), (.02, .38, .48), WARM, 0, name="to")
box((RX + .03, -2.525, Z + .52), (.025, .54, .50), TEALD, 0, name="to")
ball((RX + .06, -2.86, Z + .98), .045, YEL, 1, name="to_nobu")
box((RX + .30, -2.525, TOP + .025), (.42, .76, .05), RED, .01, name="kutsufuki")
# 中：窓ぎわの机に、やかん・扇風機・湯のみ。いす、裸電球、壁の絵
box((XM, FY + .30, Z + .80), (X1 - X0 - .2, .5, .05), WOOD, 0, name="tsukue")
for x in (X0 + .3, X1 - .3):
    box((x, FY + .32, Z + .44), (.06, .4, .70), WOODD, 0, name="tsukue")
kx, ky, kz = -5.12, FY + .22, Z + .825
soft(lathe([(.13, 0), (.17, .05), (.16, .13), (.09, .21), (.03, .23), (.035, .26)], YEL, 10, (kx, ky, kz), name="yakan"))
tube([(kx + .13, ky, kz + .08), (kx + .22, ky, kz + .13), (kx + .26, ky, kz + .21)], [.035, .025, .02], YEL, 6, name="yakan")
tube(curve([(kx - .11, ky, kz + .17), (kx - .1, ky, kz + .33), (kx + .1, ky, kz + .33), (kx + .11, ky, kz + .17)], 3), .015, INK, 5, name="yakan")
fx, fy, fz = -6.05, FY + .24, Z + .825                                  # 扇風機（外を向いて、首をかしげている）
lathe([(.15, 0), (.13, .04), (.03, .06), (.03, .26)], TEAL, 8, (fx, fy, fz), name="senpuki")
g = [lathe([(.05, -.10), (.08, -.02), (.08, .02)], TEAL, 8, name="senpuki"), lathe([(.045, .02), (.03, .07)], RED, 8, name="senpuki")]
for k in range(3):
    g.append(box((0, .12, .03), (.12, .17, .015), PALE, 0, (0, 18, 0), name="senpuki"))
    g[-1].data.transform(Matrix.Rotation(math.radians(120 * k), 4, "Z"))
for r in (.25, .14):
    g.append(tube([(r * math.cos(math.pi * i / 6), r * math.sin(math.pi * i / 6), .075) for i in range(13)], .011, INK, 3, name="senpuki"))
for k in range(4):
    a = math.pi * k / 4 + .3
    g.append(bar((-.25 * math.cos(a), -.25 * math.sin(a), .075), (.25 * math.cos(a), .25 * math.sin(a), .075), .008, INK, 3, name="senpuki"))
for q in g:
    q.data.transform(Matrix.Translation((fx, fy - .02, fz + .33)) @ Euler((math.radians(95), 0, math.radians(20))).to_matrix().to_4x4())
lathe([(.045, 0), (.055, .10)], PALE, 8, (-5.55, FY + .2, kz), name="yunomi")
box((-6.6, -3.35, Z + .55), (.46, .44, .08), TEAL, 0, name="isu")
box((-6.6, -3.12, Z + 1.0), (.46, .07, .44), TEAL, 0, (-8, 0, 0), name="isu")
bar((-6.6, -3.35, Z + .09), (-6.6, -3.35, Z + .53), .035, INK, name="isu")
bar((-6.6, -3.14, Z + .5), (-6.6, -3.11, Z + .9), .025, INK, 4, name="isu")
box((-6.6, -3.35, Z + .115), (.46, .07, .04), INK, 0, name="isu")
box((-6.6, -3.35, Z + .115), (.07, .46, .038), INK, 0, name="isu")
bar((-5.42, -3.75, Z + 1.92), (-5.42, -3.75, Z + 2.2), .012, INK, 4, name="denkyu")
lathe([(.20, 0), (.05, .12)], TEAL, 8, (-5.42, -3.75, Z + 1.84), name="denkyu")
ball((-5.42, -3.75, Z + 1.80), .12, WARM, 1, name="denkyu")
box((-5.6, Y1 - .075, Z + 1.55), (.62, .03, .46), WOODD, 0, name="e")      # 壁の絵：山と日の出
box((-5.6, Y1 - .092, Z + 1.55), (.54, .02, .38), WATER, 0, name="e")
prism([(-.26, -.18), (.26, -.18), (.04, .10), (-.03, .10)], .02, TEAL, (-5.6, Y1 - .10, Z + 1.55), name="e")
lathe([(.06, 0), (.06, .02)], RED, 8, (-5.42, Y1 - .10, Z + 1.66), (90, 0, 0), name="e")
box((-6.75, Y1 - .16, Z + 1.35), (.7, .22, .04), WOOD, 0, name="tana")
for i, (m, h) in enumerate(((RED, .26), (TEAL, .3), (YEL, .24), (CREAMD, .28))):
    box((-7.0 + i * .1, Y1 - .16, Z + 1.37 + h / 2), (.075, .17, h), m, 0, name="hon")

# ---------------------------------------------------------------- 屋根：波板（後ろへ少し下がる）。雨もりを受ける入れ物の列
RT = lambda y: Z + 2.36 + (y - Y0) * .035                              # 屋根の山の高さ
RX0, RX1, RY0, RY1 = -7.52, -4.32, -4.78, -1.88


def sheet(x0, x1, y0, y1, m, dz=0, waves=8, amp=.022):
    k = waves * 2
    p = []
    for i in range(k + 1):
        p.append((x0 + (x1 - x0) * i / k, -amp * 2 * (i % 2)))
    ring = lambda y: [(x, y, RT(y) + dz + z) for x, z in p] + [(x, y, RT(y) + dz + z - .02) for x, z in reversed(p)]
    return loft([ring(y0), ring(y1)], m, name="yane")


sheet(RX0, -6.40, RY0, RY1, RED, 0, 5)
sheet(-6.45, -5.32, RY0 + .03, RY1 - .02, RED, .022, 5)
sheet(-5.37, RX1, RY0 - .02, RY1, RED, .044, 5)
sheet(-7.0, -6.2, -3.4, RY1 - .05, ST, .05, 4)                         # つぎはぎの新しい波板
for y in (Y0 + .02, Y1 - .05, YM):
    box((XM + .02, y, RT(y) - .095), (X1 - X0 + .16, .10, .09), WOODD, 0, name="keta")
for x in (X0 + .05, X1 - .05):
    prism([(Y0, Z + 2.2), (Y1, Z + 2.2), (Y1, RT(Y1) - .045), (Y0, RT(Y0) - .045)], .07, WOODD, (x, 0, 0), (0, 0, 90), name="keta")
box((X0 + .005, -3.0, Z + 1.35), (.05, .42, .55), PALE, 0, name="haidenban")
bar((X0 - .0, -3.0, Z + .0), (X0 - .0, -3.0, Z + 1.2), .025, STD, name="haidenban")
for y in (-3.75, -2.5):
    box((X0 + .005, y, Z + 1.16), (.03, .07, 2.1), CREAMD, 0, name="heya_mejiri")
for y in (-4.2, -2.6):
    box((-5.35, y, RT(y) + .06), (.09, .12, .05), ST, 0, name="osae")
R = lambda y, d=0: RT(y) - .008 + d
# 左から：洗い桶・赤い鍋・さかさの傘・バケツ・片手鍋・どんぶり・おもちゃのバケツ
cup([(.20, 0), (.24, .16)], WOOD, 8, (-7.18, -4.38, R(-4.4)), WATER, "oke")
lathe([(.243, .05), (.246, .09)], INK, 8, (-7.18, -4.38, R(-4.4)), name="oke")
cup([(.19, 0), (.21, .03), (.21, .24)], TEAL, 8, (-6.62, -4.50, R(-4.4, .02)), WATER, "nabe")
for s in (-1, 1):
    box((-6.62 + s * .24, -4.50, R(-4.4, .20)), (.10, .12, .035), INK, 0, name="nabe")
ux, uy, uz = -5.92, -4.18, R(-4.2, .03)                                  # さかさに開いた傘：いちばん大きい雨もり
rr = lambda r, z, dip: [((r * (dip if i % 2 else 1)) * math.cos(math.pi * i / 8), (r * (dip if i % 2 else 1)) * math.sin(math.pi * i / 8), z + (0 if i % 2 == 0 else -.03)) for i in range(16)]
u = loft([rr(.03, 0.03, 1), rr(.30, .09, .95), rr(.54, .25, .93), rr(.66, .46, .9), rr(.63, .46, .9), rr(.50, .27, .93), rr(.27, .14, .95), rr(.03, .09, 1)], YEL, loc=(ux, uy, uz), rot=(0, 9, 0), name="kasa")
paint(u, RED, lambda c, n: (math.floor((math.atan2(c.y - uy, c.x - ux) / math.pi * 4)) % 2) == 0)
lathe([(.36, .20), (.36, .215)], WATER, 10, (ux, uy, uz), name="mizu")
s = V((math.sin(math.radians(9)), 0, math.cos(math.radians(9))))
b0 = V((ux, uy, uz))
tube([b0 - s * .02, b0 + s * .60], .018, INK, 6, name="kasa")
tube([b0 + s * .56, b0 + s * .66, b0 + s * .74 + V((.05, 0, 0)), b0 + s * .72 + V((.13, 0, 0)), b0 + s * .63 + V((.15, 0, 0))], .03, WOODD, 6, name="kasa")
for k in (-1, 1):                                                       # 傘を止めるれんが
    box((ux + k * .27, uy - .05, uz + .035), (.14, .22, .11), WOOD, 0, (0, 0, 12 * k), name="renga")
cup([(.15, 0), (.21, .30), (.225, .30), (.225, .33)], ST, 8, (-4.98, -4.46, R(-4.4, .04)), WATER, "baketsu")
tube(curve([(-5.2, -4.46, R(-4.4, .34)), (-5.12, -4.62, R(-4.4, .26)), (-4.84, -4.62, R(-4.4, .26)), (-4.76, -4.46, R(-4.4, .34))], 3), .012, INK, 4, name="baketsu")
cup([(.13, 0), (.15, .13)], PALE, 8, (-4.60, -4.05, R(-4.0, .04)), WATER, "katate")
box((-4.60, -4.28, R(-4.0, .115)), (.05, .32, .035), WOODD, 0, name="katate")
cup([(.07, 0), (.16, .13)], RED, 8, (-4.62, -3.45, R(-3.4, .04)), WATER, "donburi")
cup([(.10, 0), (.14, .22)], YEL, 8, (-4.62, -2.85, R(-2.8, .04)), WATER, "omocha")
# あふれた分は、半分に割ったといを伝って、床のたらいへ
gut = lambda c: [(c[0] + dx, c[1] + dy, c[2] + dz) for dx, dy, dz in ((0, -.075, .045), (0, -.055, -.03), (0, .055, -.03), (0, .075, .045), (0, .055, .045), (0, .035, 0), (0, -.035, 0), (0, -.055, .045))]
loft([gut((-4.62, -2.38, R(-2.4, .115))), gut((-3.86, -2.10, Z + 1.55))], WOOD, name="toi")
loft([[(x, y + d, z + e) for d, e in ((-.034, .004), (.034, .004), (.034, .014), (-.034, .014))] for x, y, z in ((-4.62, -2.38, R(-2.4, .115)), (-3.84, -2.10, Z + 1.54))], WATER, name="mizu")
bar((-4.02, -2.15, Z), (-4.02, -2.15, Z + 1.62), .022, WOODD, 6, name="toi_ashi")
bar((-4.02, -1.8, Z), (-4.02, -2.12, Z + 1.3), .02, WOODD, 6, name="toi_ashi")
tube([(-3.86, -2.10, Z + 1.55), (-3.80, -2.08, Z + 1.45), (-3.78, -2.07, Z + .12)], [.03, .022, .016], WATER, 5, name="mizu")
cup([(.28, 0), (.34, .20)], ST, 12, (-3.78, -2.07, Z), WATER, "tarai")

# 小部屋の後ろ：木箱と毛布（行き止まりをふさぐ）
box((-6.95, -1.35, Z + .32), (.80, .80, .64), WOOD, .02, name="kibako")
for z in (.10, .54):
    box((-6.95, -1.35, Z + z), (.84, .84, .09), WOODD, 0, name="kibako")
box((-6.92, -.55, Z + .25), (.86, .70, .50), CREAMD, .02, (0, 0, 5), name="hako")
box((-6.92, -.55, Z + .503), (.88, .14, .02), PALE, 0, (0, 0, 5), name="hako")
box((-6.98, -1.38, Z + .72), (.62, .55, .17), TEAL, .05, (0, 0, -8), name="moufu")
box((-6.98, -1.38, Z + .85), (.56, .5, .11), RED, .04, (0, 0, 4), name="moufu")

# ---------------------------------------------------------------- 台の下（奥の 1.2 m まで）：ロッカー・ほうき・台車・パレット
for i in range(4):
    x = -6.84 + i * .47
    m = (STD, STD, TEAL, STD)[i]
    if i == 1:                                                         # 1つ開いていて、つなぎと長靴
        for a, b in (((x - .215, -.30, .92), (.03, .5, 1.76)), ((x + .215, -.30, .92), (.03, .5, 1.76)), ((x, -.06, .92), (.44, .03, 1.76)), ((x, -.30, 1.79), (.46, .5, .03)), ((x, -.30, .06), (.46, .5, .05))):
            box(a, b, STD, 0, name="rokka")
        box((x - .376, -.688, .92), (.43, .03, 1.72), ST, 0, (0, 0, 40), name="rokka_to")
        bar((x - .21, -.3, 1.62), (x + .21, -.3, 1.62), .012, INK, 4, name="rokka")
        prism([(-.17, 0), (-.07, .06), (.07, .06), (.17, 0), (.16, -.42), (.10, -.42), (.12, -.98), (.02, -.98), (0, -.52), (-.02, -.98), (-.12, -.98), (-.10, -.42), (-.16, -.42)], .12, YEL, (x, -.3, 1.56), bevel=.0, name="tsunagi")
        for s in (-1, 1):
            lathe([(.06, 0), (.055, .26)], RED, 6, (x + s * .09, -.32, .08), name="nagagutsu")
            box((x + s * .09, -.42, .12), (.10, .18, .08), RED, 0, name="nagagutsu")
        continue
    box((x, -.30, .92), (.46, .50, 1.80), m, .012, name="rokka")
    box((x, -.555, .94), (.40, .03, 1.66), ST if m is STD else TEALD, .008, name="rokka_to")
    for z in (1.50, 1.58, 1.66):
        box((x, -.573, z), (.22, .012, .025), INK, 0, name="rokka_ana")
    box((x + .13, -.58, .98), (.035, .035, .14), INK, 0, name="rokka_te")
box((-6.13, -.30, .021), (1.9, .46, .042), INK, 0, name="rokka_dai")
box((-6.9, -.32, 1.93), (.36, .36, .22), WOOD, .01, (0, 0, 8), name="hako")
lathe([(.17, 0), (.165, .03), (.12, .035), (.11, .12), (.05, .17)], YEL, 8, (-5.45, -.33, 1.815), name="herumetto")
# 道具かけ：横木に、ほうき・モップ・ちりとり
box((-4.45, -.07, 1.55), (1.15, .06, .12), WOODD, .01, name="dougukake")
for x in (-4.95, -3.95):
    box((x, -.05, .80), (.07, .05, 1.6), WOODD, 0, name="dougukake")
for i, x in enumerate((-4.82, -4.50)):
    bar((x, -.24, .38), (x + .02, -.12, 1.72), .018, WOOD, name="houki")
    if i == 0:
        loft([[(x + a * w, -.25 + b * .05, z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for w, z in ((.19, .004), (.13, .26), (.04, .42))], YEL, name="houki")
        box((x, -.25, .34), (.20, .12, .035), RED, 0, name="houki")
    else:
        lathe([(.19, .004), (.16, .12), (.05, .36), (.03, .42)], PALE, 8, (x, -.25, 0), name="moppu")
    box((x + .015, -.115, 1.55), (.08, .05, .05), INK, 0, name="houki")
prism([(-.16, 0), (.16, 0), (.13, .28), (-.13, .28)], .03, TEAL, (-4.17, -.12, .85), name="chiritori")
bar((-4.17, -.11, 1.1), (-4.17, -.11, 1.55), .015, TEAL, 5, name="chiritori")
cup([(.15, 0), (.19, .28)], WATER, 8, (-4.12, -.42, 0), None, "baketsu")
# 積んだパレット（少しずつずれる）と、立てかけた台車
z = 0
for i in range(5):
    dx, a = (.02, -.03, .04, -.02, .05)[i], (0, 2, -3, 1, 5)[i]
    m, md = (WOOD, WOODD) if i != 2 else (TEAL, TEALD)
    bits = [box((0, y, .05), (1.06, .10, .10), md, 0, name="paretto") for y in (-.42, 0, .42)]
    bits += [box((0, y, .115), (1.08, .21, .03), m, 0, name="paretto") for y in (-.42, -.14, .14, .42)]
    for q in bits:
        q.data.transform(Matrix.Translation((-2.98 + dx, -.64, z)) @ Matrix.Rotation(math.radians(a), 4, "Z"))
    z += .129
box((-3.05, -.62, z + .19), (.62, .5, .38), WOOD, .015, (0, 0, -9), name="hako")
box((-3.05, -.62, z + .382), (.12, .51, .012), PALE, 0, (0, 0, -9), name="hako")
d = [box((0, 0, .75), (.62, .05, .96), TEAL, 0, name="daisha"), box((0, -.03, .75), (.50, .02, .84), INK, 0, name="daisha")]
for sx in (-.26, .26):
    d.append(bar((sx, .0, .30), (sx, -.0, .06), .02, ST, 6, name="daisha"))
    for sz in (.36, 1.14):
        d.append(lathe([(.065, -.025), (.065, .025)], INK, 6, (sx, .10, sz), (0, 90, 0), name="daisha"))
        d.append(box((sx, .045, sz), (.07, .06, .07), ST, 0, name="daisha"))
d.append(bar((-.28, 0, .075), (.28, 0, .075), .02, ST, 6, name="daisha"))
for q in d:
    q.data.transform(Matrix.Translation((-1.96, -.44, -.051)) @ Euler((math.radians(-14), 0, 0)).to_matrix().to_4x4())
# 台の下の明かり（根太から下がる蛍光灯）
for x in (-5.5, -1.9, 1.6):
    box((x, -2.3, BZ - .09), (.16, 1.3, .06), PALE, 0, name="keikou")
    box((x, -2.3, BZ - .125), (.08, 1.2, .04), WARM, 0, name="keikou")
# 電線管：小部屋から台のふちを通って柱を下り、柱のスイッチ箱へ
tube([(3.3, -4.30, 1.3), (3.3, -4.30, 2.45), (3.3, -.4, 2.45)], .02, PALE, 5, name="denkan")
box((3.3, -4.29, 1.30), (.20, .12, .28), PALE, .01, name="suicchi")
box((3.3, -4.22, 1.33), (.07, .03, .09), RED, 0, name="suicchi")
save(HERE, "souko_nikai")
