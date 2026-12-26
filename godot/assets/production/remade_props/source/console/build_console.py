"""宇宙船の操縦台。正面は本物らしく、後ろは角材・段ボール・台所用品。
    python dougu/bl.py console/build_console.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
HULL, SLATE, NAVY = mat("hull", "#DAD3BE"), mat("slate", "#54758A"), mat("navy", "#29303D")
RED, YEL = mat("red", "#CF4B36", .6), mat("yellow", "#E6B53E", .6)
PLY, LUM, CARD = mat("ply", "#D3A767"), mat("lumber", "#A8743F"), mat("card", "#B58A5A", .9)
SCR, GLOW = mat("screen", "#174B5C", .4), mat("glow", "#86E8CF", .5, 0, .7)
STEEL, TAPE = mat("steel", "#98A3AB", .4, .3), mat("tape", "#C4C8C6", .5)
C, S, R = math.cos, math.sin, math.radians


# ---- 足りない形 ----
def ring(r, w, h, m, n=20):
    """平らな輪（彫る道具）。z = -h..h"""
    bm = bmesh.new()
    g = [[bm.verts.new((q * C(2 * math.pi * i / n), q * S(2 * math.pi * i / n), z)) for i in range(n)] for q, z in ((r - w / 2, -h), (r + w / 2, -h), (r + w / 2, h), (r - w / 2, h))]
    for a in range(4):
        for i in range(n):
            bm.faces.new((g[a][i], g[a][(i + 1) % n], g[(a + 1) % 4][(i + 1) % n], g[(a + 1) % 4][i]))
    return obj(bm, m, "ring")


def flat(pts, h, m):
    """平らな多角形（彫る道具）。点は (x, y)、z = -h..h"""
    return loft([[(x, y, z) for x, y in pts] for z in (-h, h)], m)


def stroke(pts, w, h, m):
    """折れ線の帯（彫る道具）"""
    p = [V((*q, 0)) for q in pts]
    up, dn = [], []
    for i, q in enumerate(p):
        d = (p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized()
        k = V((-d.y, d.x, 0)) * w / 2
        up.append((q + k)[:2]); dn.append((q - k)[:2])
    return flat(up + dn[::-1], h, m)


def screw(p, rot, r=.011, m=STEEL):
    return lathe([(r, -.004), (r * .75, .005)], m, 6, p, rot, name="screw")


def together(fn, **kw):
    """fn の中で作った物を、まとめて動かす"""
    old = set(bpy.context.scene.objects)
    fn()
    for o in [o for o in bpy.context.scene.objects if o not in old]:
        move(o, **kw)


def side(poly, w, m, x=0, name="side", bevel=0.0):
    """横から見た形 (y, z) を、x の向きに w だけ厚くする"""
    return prism(poly, w, m, (x, 0, 0), (0, 0, 90), bevel, name)


# ---- 横板（後ろ半分は塗り残し）と、床の板 ----
CHEEK = [(-.205, 0), (-.205, .09), (-.160, .33), (-.305, .470), (-.305, .548), (-.01, .650), (.045, .745), (.150, .745), (.200, .60), (.235, .07), (.235, 0)]
ZG = [(.085, .80), (.085, .745), (.050, .660), (.092, .600), (.040, .520), (.100, .440), (.046, .350), (.088, .265), (.030, .175), (.082, .085), (.050, 0), (.050, -.05)]
for x, n in ((-.632, "cheekL"), (.632, "cheekR")):                     # 1枚の板を、はけの跡の線で2色に分ける
    a, b = side(CHEEK, .036, RED, x, n, .005), side(CHEEK, .036, PLY, x, n + "_raw", .005)
    cut(a, side(ZG + [(.5, -.05), (.5, .80)], .1, RED, x))
    cut(b, side(ZG + [(-.5, -.05), (-.5, .80)], .1, PLY, x))
IN = 1.232                                                            # 横板の内のり（2 mm ずつ差しこむ）

# ---- 正面の板：曲げたベニヤ1枚。割り、通気口、ふた ----
out = [(-.180, .02), (-.180, .09), (-.135, .335), (-.270, .468), (-.270, .52)]
inn = [(-.250, .52), (-.250, .476), (-.113, .340), (-.160, .09), (-.160, .02)]
skin = side(out + inn, IN, HULL, 0, "skin")
ang = math.degrees(math.atan2(.045, .245))                            # 前の板のかたむき（下が前）
fy = lambda z: -.180 + .045 * (z - .09) / .245                        # 前の板の表の y
cut(skin, *[side([(-.4, 0), (-.4, .51), (-.262, .51), (-.262, .47), (-.127, .335), (-.172, .09), (-.172, 0)], .012, NAVY, x) for x in (-.205, .205)])
cut(skin, *[box((0, fy(z), z), (.30, .024, .020), NAVY, 0, (-ang, 0, 0)) for z in (.145, .185, .225, .265)])
cut(skin, box((-.41, fy(.20), .20), (.27, .016, .175), NAVY, 0, (-ang, 0, 0)))
paint(skin, PLY, lambda c, n: n.y > .3)
box((0, -.186, .048), (IN, .016, .056), SLATE, 0, name="kick")                 # けこみ板
box((-.41, fy(.20) - .001, .20), (.252, .022, .157), SLATE, .006, (-ang, 0, 0), name="hatch")
for x in (-.515, -.305):
    for z in (.142, .258):
        screw((x, fy(z) - .010, z), (90 - ang, 0, 0))
hz = .20
soft(tube(curve([(-.455, fy(hz) - .004, hz), (-.45, fy(hz) - .036, hz), (-.37, fy(hz) - .036, hz), (-.365, fy(hz) - .004, hz)], 1), .010, STEEL, 6, "pull"))

# 掃除機のホース：右の前。両端は口金に差しこむ
pts = curve([(.31, fy(.27) + .01, .27), (.31, -.215, .262), (.325, -.245, .19), (.41, -.255, .135), (.495, -.245, .19), (.51, -.215, .262), (.51, fy(.27) + .01, .27)], 4)
soft(tube(pts, [.026 if i % 2 else .0175 for i in range(len(pts))], YEL, 6, "hose"), 5)
for x in (.31, .51):
    lathe([(.040, -.004), (.030, .022)], NAVY, 7, (x, fy(.27), .27), (90 - ang, 0, 0), name="socket")

# ---- 操作の板 ----
TH = math.atan2(.100, .310)
TD = math.degrees(TH)
P = lambda x, s, h=0: (x, -.300 + s * C(TH) - h * S(TH), .522 + s * S(TH) + h * C(TH))    # s 手前からの長さ、h 板からの高さ
top = box(P(0, .165, -.012), (IN, .322, .024), SLATE, .003, (TD, 0, 0), name="top")
cut(top, *[box(P(x, .165, 0), (.008, .34, .008), NAVY, 0, (TD, 0, 0)) for x in (-.185, .185)])
paint(top, PLY, lambda c, n: n.z < -.5)
# 手すり：水道管の保温スポンジ。テープで巻いてとめる
NC = P(0, .012, .004)
soft(tube([(-IN / 2, NC[1], NC[2]), (IN / 2, NC[1], NC[2])], .029, NAVY, 10, "pad"))
for x in (-.50, -.185, .185, .50):
    soft(tube([(x - .022, NC[1], NC[2]), (x + .022, NC[1], NC[2])], .0325, TAPE, 8, "padtape"))

# 大きな赤いボタン＝伏せたおわん。しま模様の台に、ふちを沈める
bx, bs = -.475, .165
base = box(P(bx, bs, .006), (.205, .205, .024), YEL, .006, (TD, 0, 0), name="warn")
bars = [flat([(-.12 + k, -.12), (-.085 + k, -.12), (.155 + k, .12), (.12 + k, .12)], .003, NAVY) for k in (-.16, -.08, 0, .08, .16)]
for b in bars:
    move(b, P(bx, bs, .0185), (TD, 0, 0))
cut(base, *bars)
lathe([(.090, -.004), (.082, .012)], NAVY, 11, P(bx, bs, .018), (TD, 0, 0), name="gasket")
bowl = lathe([(.074, 0), (.077, .012), (.074, .024), (.064, .044), (.034, .064), (.031, .080), (.024, .080), (.022, .070)], RED, 11, (0, 0, 0), name="bowl")
paint(bowl, YEL, lambda c, n: .013 < c.z < .023)
soft(move(bowl, P(bx, bs, .026), (TD, 0, 0)), 40)

# 押しボタン＝マフィンの型に、ペットボトルのふた
mx, ms = -.283, .172
tin = box(P(mx, ms, .008), (.158, .250, .022), STEEL, .006, (TD, 0, 0), name="tin")
caps = [(RED, HULL), (YEL, GLOW), (HULL, RED)]
for j in range(3):
    for i in range(2):
        x, s = mx - .036 + .072 * i, ms - .078 + .078 * j
        cut(tin, lathe([(.028, -.012), (.034, .012)], NAVY, 6, P(x, s, .015), (TD, 0, 0)))
        lathe([(.0225, -.012), (.0225, .024), (.0165, .031)], caps[j][i], 7, P(x, s, .012), (TD, 0, 0), name="cap")

# 倒すスイッチ＝洗濯ばさみ。みぞに差しこむ
for i, (m, t) in enumerate(((YEL, 16), (HULL, -22), (YEL, -22))):
    s = .075 + .085 * i
    cut(top, box(P(.245, s, 0), (.052, .060, .030), NAVY, 0, (TD, 0, 0)))
    for d in (-1, 1):
        o = prism([(d * .002, -.016), (d * .012, -.012), (d * .0125, .030), (d * .021, .078), (d * .011, .080), (d * .003, .030)], .018, m, name="peg")
        move(o, P(.245, s, 0), (TD + t, 0, 0))
    o = lathe([(.0085, -.013), (.0085, .013)], STEEL, 4, (0, 0, .032), (90, 0, 0), name="spring")
    move(o, P(.245, s, 0), (TD + t, 0, 0))

# 2本の推進レバー＝ラバーカップ
for x, t in ((.375, 10), (.520, -26)):
    s = .165
    soft(lathe([(.066, -.002), (.066, .009), (.057, .014), (.052, .038), (.020, .062), (.018, .074)], RED, 10, P(x, s, 0), (TD, 0, 0), name="plunger"), 30)
    st = [lathe([(.0115, 0), (.0115, .175)], LUM, 6, name="stick"), lathe([(.014, .158), (.030, .174), (.030, .192), (.015, .208)], YEL, 7, name="knob")]
    for o in st:
        move(o, P(x, s, .058), (t, 0, 0))

# 操縦かん＝子ども自転車のハンドル。根もとは、じょうご
y0 = P(0, .175)
soft(lathe([(.072, -.002), (.072, .007), (.062, .010), (.026, .052), (.021, .090)], YEL, 10, y0, (TD - 4, 0, 0), name="funnel"), 30)
HB = (0, -.172, .690)
soft(tube([(0, y0[1] - .008, y0[2] + .03), HB], .0145, STEEL, 8, "stem"))
box(HB, (.058, .044, .044), NAVY, .008, (12, 0, 0), name="clamp")
bar = curve([(-.150, -.222, .822), (-.158, -.200, .745), (-.105, -.180, .697), HB, (.105, -.180, .697), (.158, -.200, .745), (.150, -.222, .822)], 2)
soft(tube(bar, .0145, STEEL, 6, "bar"))
for a, b in ((bar[0], bar[2]), (bar[-1], bar[-3])):
    a, b = V(a), V(b)
    d = (a - b).normalized()
    q = [b, b + (a - b) * .12, b + (a - b) * .13, b + (a - b) * .46, b + (a - b) * .54, b + (a - b) * .95, a + d * .014]
    soft(tube(q, [.031, .031, .0215, .0235, .0215, .0235, .021], RED, 7, "grip"), 20)
bell = V((.062, -.181, .708))
soft(lathe([(.027, 0), (.027, .008), (.019, .020), (.006, .025)], TAPE, 8, bell + V((0, 0, -.006)), (12, 0, 0), name="bell"), 40)

# ---- 後ろの棚と角材の骨 ----
shelf = box((0, .110, .608), (IN, .215, .022), PLY, 0, name="shelf")
cut(shelf, box((0, .17, .608), (.056, .16, .05), LUM, 0))
for x in (-.592, .592):
    box((x, .185, .300), (.045, .045, .597), LUM, 0, name="post")
box((0, .185, .400), (1.142, .036, .060), LUM, 0, name="rail")
box((0, .060, .030), (IN, .300, .022), PLY, 0, name="bottom")
for x in (-.34, .34):                                                  # 床の足と、ななめの支え
    box((x, .070, .0105), (.050, .470, .021), LUM, 0, name="foot")
    side([(.285, .020), (.285, .060), (.205, .425), (.168, .425), (.240, .020)], .030, LUM, x, "stay")
    side([(.140, .392), (.166, .392), (.02, .600), (-.02, .600)], .026, LUM, x + .05, "knee")
for x in (-.592, .592):
    screw((x, .2075, .43), (-90, 0, 0)); screw((x, .2075, .37), (-90, 0, 0))

# ---- まんなかのレーダー＝フライパン。柄は棚の切りこみを通して、後ろの角材にテープでとめる ----
def radar():
    pan = lathe([(.102, 0), (.136, .050), (.144, .053), (.144, .060), (.130, .060), (.122, .036)], STEEL, 16, name="pan")
    paint(pan, SCR, lambda c, n: c.xy.length < .02 and c.z > .02)
    paint(pan, NAVY, lambda c, n: n.z < -.9 and c.z < .001)
    Z = .036
    sec = lambda r0, r1, a0, a1: flat([(q * C(R(k)), q * S(R(k))) for q, ks in ((r0, (a0, (a0 + a1) / 2, a1)), (r1, (a1, (a0 + a1) / 2, a0))) for k in ks], .003, GLOW)
    t = [ring(.108, .007, .003, GLOW, 14), ring(.066, .006, .003, GLOW, 10)]
    t += [flat([(-.1065, -.0025), (.1065, -.0025), (.1065, .0025), (-.1065, .0025)], .003, GLOW), flat([(-.0025, -.1065), (.0025, -.1065), (.0025, .1065), (-.0025, .1065)], .003, GLOW)]
    t += [sec(.012, .057, 12, 56), sec(.075, .098, 12, 56)]          # 回っている光
    for x, y, r in ((-.062, .058, .012), (-.030, -.030, .009)):
        t.append(flat([(x + r, y), (x, y + r), (x - r, y), (x, y - r)], .0034, YEL))
    t.append(flat([(.058, -.078), (.076, -.046), (.040, -.046)], .0036, RED))          # 敵の船
    for o in t:
        move(o, (0, 0, Z))
    cut(pan, *t)
    cut(pan, ring(.062, .009, .003, STEEL, 10))


PC, PT = V((0, .108, .756)), 78
together(radar, loc=PC, rot=(PT, 0, 0))
h = [(0, .076, .660), (0, .108, .625), (0, .165, .592), (0, .2045, .520), (0, .2125, .43), (0, .2125, .325), (0, .2125, .315)]
rings = []
for i, q in enumerate(h):
    q = V(q)
    d = (V(h[min(i + 1, 6)]) - V(h[max(i - 1, 0)])).normalized()
    nn = V((0, d.z, -d.y))
    w = (.013, .014, .015, .019, .021, .021, .012)[i]
    t = (.007, .007, .008, .009, .009, .009, .007)[i]
    rings.append([q + V((x * w, 0, 0)) + nn * y * t for x, y in ((-1, 0), (-.6, -1), (.6, -1), (1, 0), (.6, 1), (-.6, 1))])
hd = loft(rings, NAVY, name="panhandle")
cut(hd, box((0, .2125, .345), (.016, .05, .022), LUM, .003))
for z, a in ((.400, 4), (.420, -9)):                                   # 角材ごと巻いたテープ
    box((0, .2125, z), (.135, .024, .030), TAPE, 0, (0, a, 0), name="tape")
for s in (-1, 1):                                                      # 転がり止めの木切れ
    side([(.045, .617), (.120, .617), (.120, .650), (.070, .650)], .034, LUM, s * .098, "chock")


# ---- 左右の画面＝段ボール箱。黒いスプレーは手前だけ ----
W2, H2, D2 = .190, .106, .064


def monitor(kind):
    xs = [(-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (.3, 1), (-.4, 1), (-1, 1), (-1, 0)]
    jag = [.004, -.010, .006, -.014, .002, .015, -.010, .010, -.012]
    rg = [[(x * (W2 - .007), -D2, z * (H2 - .007)) for x, z in xs], [(x * W2, -D2 + .007, z * H2) for x, z in xs],
          [(x * W2, -.020 + j, z * H2) for (x, z), j in zip(xs, jag)], [(x * W2, D2, z * H2) for x, z in xs]]
    b = loft(rg, CARD, name="box_" + kind)
    paint(b, NAVY, lambda c, n: c.y < -.030)
    cut(b, box((0, -D2, 0), (.326, .026, .160), SCR, 0))
    y = -D2 + .013
    if kind == "left":                                                 # 輪のある星と、船の道すじ
        t = [ring(.040, .0065, .003, GLOW, 10), stroke([(-.135, -.052), (-.09, -.055), (-.035, -.046), (.030, -.020), (.085, .020), (.115, .055)], .006, .003, GLOW)]
        t[0].data.transform(Matrix.Translation((-.045, .012, 0)))
        r2 = ring(.066, .008, .0034, YEL, 12)
        r2.data.transform(Matrix.Translation((-.045, .012, 0)) @ Matrix.Rotation(R(20), 4, "Z") @ Matrix.Diagonal((1, .30, 1, 1)))
        t += [r2, flat([(.135, .072), (.100, .052), (.122, .034)], .0036, RED)]
        t += [flat([(x + .006, z), (x, z + .006), (x - .006, z), (x, z - .006)], .003, GLOW) for x, z in ((-.125, .052), (.045, .055), (.105, -.045))]
    else:                                                              # 波と、棒の目盛り
        t = [stroke([(-.145, .030), (-.110, .030), (-.090, .062), (-.062, -.004), (-.036, .050), (-.018, .030), (.030, .030)], .007, .003, GLOW)]
        t += [flat([(-.145 + .034 * i, -.062), (-.123 + .034 * i, -.062), (-.123 + .034 * i, -.062 + q), (-.145 + .034 * i, -.062 + q)], .003, m)
              for i, (q, m) in enumerate(((.022, GLOW), (.036, GLOW), (.050, GLOW), (.030, YEL), (.044, GLOW)))]
        t += [move(ring(.036, .006, .003, YEL, 8), (.098, .012, 0)), flat([(.096, .062), (.100, .062), (.100, -.038), (.096, -.038)], .0034, YEL), flat([(.048, .010), (.148, .010), (.148, .014), (.048, .014)], .0032, YEL),
              flat([(.070, -.064), (.128, -.064), (.128, -.050), (.070, -.050)], .003, RED)]
    for o in t:
        move(o, (0, y, 0), (90, 0, 0))
    cut(b, *t)
    if kind == "left":                                                 # ふたの開いた箱。中に懐中電灯
        cut(b, box((0, .045, 0), (2 * W2 - .014, .130, 2 * H2 - .014), CARD, 0))
        for s in (-1, 1):
            o = box((0, .038, 0), (.170, .080, .007), CARD, 0, name="flap")
            move(o, (s * .088, D2 - .002, s * -0.0 + H2 - .004), (24 if s > 0 else 50, 0, 0))
        o = box((0, .038, 0), (.360, .080, .007), CARD, 0, name="flapB")
        move(o, (0, D2 - .002, -H2 + .004), (-22, 0, 0))
        wx, wy = -.115, .005                                           # アンテナ＝泡立て器。箱の上に穴をあけて差し、テープでとめる
        soft(tube([(wx, wy, .000), (wx, wy, .010), (wx, wy, .100), (wx, wy, .132)], [.010, .015, .013, .009], STEEL, 6, "whisk"))
        box((wx, wy, H2 + .002), (.100, .032, .010), TAPE, 0, (0, 0, 24), name="whisktape")
        box((wx, wy, H2 + .004), (.032, .080, .010), TAPE, 0, (0, 0, 14), name="whisktape")
        prof = [(.004, .122), (.030, .172), (.036, .196), (.022, .216), (0, .222)]
        for a in (0, 60, 120):
            tube([(wx + r * C(R(a)), wy + r * S(R(a)), z) for r, z in prof] + [(wx - r * C(R(a)), wy - r * S(R(a)), z) for r, z in prof[-2::-1]], .0038, STEEL, 3, "wire")
        soft(lathe([(.020, 0), (.020, .070), (.033, .092), (.033, .112), (.027, .112)], YEL, 7, (.04, .100, -.070), (90, 0, 0), name="torch"), 30)
        box((.04, .062, -.066), (.110, .026, .056), TAPE, 0, name="torchtape")
    else:                                                              # 閉じた箱。ふたの合わせ目とテープ
        cut(b, box((0, D2, 0), (.40, .008, .006), NAVY, 0))
        box((0, D2 - .002, 0), (.060, .012, 2 * H2 + .008), TAPE, 0, name="boxtape")
        box((0, .020, H2), (.060, .084, .010), TAPE, 0, name="boxtape")
        # 上向き印（逆さま）
        cut(b, *[move(flat([(x - .008, .045), (x + .008, .045), (x + .008, .010), (x + .022, .010), (x, -.018), (x - .022, .010), (x - .008, .010)], .002, NAVY), (0, D2, .020), (-90, 0, 0)) for x in (-.105, .105)])


for s, k in ((-1, "left"), (1, "right")):
    def put():
        together(lambda: monitor(k), rot=(-8, 0, 0), about=(0, D2, -H2))
        for x in (-.12, .12):                                          # すきまに、戸のストッパー
            side([(-.085, -H2 - .001), (.045, -H2 - .001), (.045, -H2 + .001), (-.085, -H2 + .025)], .040, RED, x, "wedge")
    together(put, rot=(0, 0, -14 * s), loc=(.388 * s, .100, .618 + H2))

# ---- 床板の上：砂袋のおもりと、塗りかけのペンキ缶 ----
sb = []
for x, hy, hz2 in ((-.150, .020, .010), (-.135, .066, .030), (-.075, .082, .050), (-.020, .070, .036), (.040, .084, .052), (.110, .070, .036), (.128, .022, .010)):
    sb.append([(x, .115 + hy * C(2 * math.pi * (i + .5) / 8), .082 + hz2 * S(2 * math.pi * (i + .5) / 8) * (1.05 if i < 4 else .9)) for i in range(8)])
sb = [[(x, y, max(z, .040)) for x, y, z in r] for r in sb]
together(lambda: loft(sb, HULL, name="sandbag"), loc=(-.13, 0, 0))
soft(tube([(-.153, .115 + .078 * C(q), .0825 + .046 * S(q)) for q in [i * math.pi / 4 for i in range(5)]], .011, NAVY, 4, "strap"))
can = lathe([(.060, 0), (.060, .118), (.065, .122), (.063, .130), (.054, .130), (.054, .105)], STEEL, 9, (.175, .130, .040), name="can")
paint(can, RED, lambda c, n: n.z > .9 and abs(c.x - .175) < .01 and abs(c.y - .130) < .01)
drip = [(-.040, .003), (-.040, -.035), (-.030, -.045), (-.022, -.030), (-.010, -.030), (-.002, -.075), (.010, -.080), (.016, -.030), (.030, -.026), (.034, .003)]
prism(drip, .012, RED, (.175, .1905, .166), name="drip")
brush = [box((0, 0, .110), (.018, .010, .130), PLY, 0), box((0, 0, .040), (.040, .014, .026), NAVY, 0), box((0, 0, .008), (.038, .013, .045), RED, 0)]
for o in brush:
    move(o, (.150, .125, .140), (8, 28, 0))

# 彫った後にできる、同じ平面・同じ色の余分な割れ目をまとめる（形は変わらない）
for o in bpy.context.scene.objects:
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.dissolve_limit(bm, angle_limit=R(.4), verts=bm.verts, edges=bm.edges, delimit={"MATERIAL"})
    bm.to_mesh(o.data)
    bm.free()
fuda(.41, .385)      # 処理券の場所
save(HERE, "console")
