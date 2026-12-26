"""置き場の屋根つきの場所 その2：戸と窓の雨よけ。道具は ../oki_yane_e/yane_dogu.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "oki_yane_e"))
sys.dont_write_bytecode = True
from yane_dogu import *

kbox = box
KAKU = {"byou", "boruto", "ate", "kagami2", "tsugi_ita", "tome_ita", "nobu_ita", "chou", "shime", "hana_shin", "kumiko", "yoroi", "ura_san", "tsuri", "makura", "e"}
def box(c, size, m, bevel=.008, rot=(0, 0, 0), taper=(1, 1), name="box"):      # 小さい部品は面取りなし（三角形を節約）
    return kbox(c, size, m, 0 if name in KAKU or (name == "wn" and min(size) < .05) else bevel, rot, taper, name)

start()
R = random.Random(23)
KI, USU, KOI = mat("hashira", "#80573A"), mat("ita", "#BE935B"), mat("koi_ki", "#4A3930")
TEAL, SABI, CREAM = mat("teal", "#4E777C", .6), mat("sabi", "#A5623F"), mat("cream", "#E6D8B4")
TETSU, ISHI, SHIRO = mat("tetsu", "#4A5963", .55), mat("ishi", "#A9A698"), mat("shiro", "#EEEDE4")
AKA, KI2 = mat("aka", "#A8352B", .55), mat("kiiro", "#E3B24A", .5)
YORU, MIZU = mat("yozora", "#1F2C54", .8), mat("mizu", "#8FB9C6", .35)
HI = mat("hi_tama", "#FFE9B0", .4, 0, 2.2)

zt = lambda y: 3.45 - y * .30 / 4.4
KAT = math.degrees(math.atan(.30 / 4.4))
PX, PY = 3.35, 2.05
zm = lambda y: zt(y) - .057 - .06

# ---------- 骨（角の柱） ----------
for s in (-1, 1):
    y = PY * s
    zc = zm(y) - .12 - .08
    rail((-3.62, y, zc), (.35, y, zc), (.13, .16), KI, .014, "keta")       # 桁は途中で継いである
    rail((.10, y, zc), (3.62, y, zc), (.12, .15), KOI if s > 0 else KI, .014, "keta")
    for q in (-1, 1):
        box((.225 + .20 * q, y - .070 * 1, zc), (.05, .03, .11), TETSU, .006, name="tsugi_ita")
    for q in (-1, 1):
        x = PX * q
        ishi(x, y, ISHI, R, .36, .15)
        box((x, y, (.12 + zc - .06) / 2), (.16, .16, zc - .06 - .12), KI, .018, name="hashira")
        box((x, y, .36), (.172, .172, .44), KOI, .018, name="nurikomi")       # 根もとの防腐ぬり
        box((x, y, .20), (.19, .19, .07), TETSU, .012, name="kutsu")
        box((x, y - .085, zc - .10), (.10, .012, .34), TETSU, .004, name="tome_ita")
        for dz in (-.20, 0):
            box((x, y - .094, zc - .10 + dz * .9 + .08), (.03, .014, .03), ISHI, .006, name="boruto")
        rail((x - .06 * q, y, zc - .66), (x - .66 * q, y, zc - .05), (.07, .08), USU, .010, "sujikai")
        yy = y - .58 * s
        rail((x, y - .06 * s, zc - .58), (x, yy, zm(yy) - .08), (.07, .08), USU, .010, "sujikai")
for i, x in enumerate((-3.35, -2.0, -.67, .67, 2.0, 3.35)):
    a, b = -2.14, 2.12 + R.uniform(0, .04)
    rail((x, a, zm(a) - .06), (x, b, zm(b) - .06), (.085, .12), KI if i != 3 else USU, .010, "taruki")
for i, y in enumerate((-2.08, -1.04, 0, 1.04, 2.08)):
    rail((-3.60 + R.uniform(0, .04), y, zm(y) + .032), (3.60 - R.uniform(0, .04), y, zm(y) + .032), (.06, .064), USU if i % 3 else KOI, .008, "moya")

# ---------- 波板 ----------
IRO = [SABI, TEAL, TEAL, CREAM, TEAL, SABI, TEAL, TEAL]
W = 7.3 / 8
for i, m in enumerate(IRO):
    x0, x1 = -3.65 + i * W, -3.65 + (i + 1) * W
    e0, e1 = (0 if i in (0, 7) else R.uniform(0, .06)), (0 if i == 2 else R.uniform(0, .07))
    ana = None
    if i == 4:
        hole = {(6, 2), (7, 2), (5, 3), (6, 3), (7, 3), (8, 3), (9, 3), (6, 4), (7, 4), (8, 4), (9, 4), (10, 4), (7, 5), (8, 5)}
        ana = lambda a, b: (a, b) in hole
    k = 5
    nami(x0, min(3.65, x1 + (.05 if i < 7 else 0)), -2.2 + e0, 2.2 - e1, zt, m, -.009 if i % 2 else 0, p=(x1 - x0) / k, ny=8 if ana else 1, ana=ana)
x4 = -3.65 + 4 * W
P4 = (W + .05) / 5
nami(x4 + P4, x4 + 4 * P4, -1.35, 1.0, zt, AKA, .005, p=P4, name="tsugi")
for y in (-1.15, .80):
    box((x4 + 2.5 * P4, y, zt(y) + .012), (.74, .07, .03), KOI, .006, (-KAT, 0, R.uniform(-4, 4)), name="osae")

# ---------- 明かり：ほうろうのかさ ----------
for x, y in ((-2.0, -1.45), (.67, -1.45), (-.67, .55)):
    z = zm(y) - .12
    tube([(x, y, z + .02), (x, y, 2.76)], .011, KOI, 4, "kasa_himo")
    lathe([(.20, 2.585), (.205, 2.60), (.10, 2.70), (.045, 2.73), (.04, 2.79)], TEAL, 10, (x, y, 0), name="kasa")
    lathe([(.022, 2.485), (.050, 2.515), (.056, 2.555), (.03, 2.60)], HI, 7, (x, y, 0), name="hi_denkyu")

# ---------- 看板（戸の印） ----------
SX, SY = .55, -2.155
box((SX, SY, 2.80), (2.40, .045, .62), TEAL, .010, name="kanban")
for z in (2.51, 3.09):
    box((SX, SY - .004, z), (2.40, .068, .05), CREAM, .008, name="fuchi")
for q in (-1, 1):
    box((SX + 1.178 * q, SY - .004, 2.80), (.05, .068, .54), CREAM, .008, name="fuchi")
    box((SX + .75 * q, -2.120, 2.98), (.07, .03, .46), TETSU, .006, name="tsuri")
def kan(x, z, w, h, m, d=.0):                                           # 看板の絵の板
    return box((SX + x, SY - .030 - d, z), (w, .022, h), m, .004, name="e")
kan(-.62, 2.785, .30, .46, SHIRO); kan(-.62, 2.775, .22, .42, AKA, .01); ball((SX - .55, SY - .055, 2.77), .022, KI2, 1)
kan(0, 2.785, .34, .46, SHIRO); kan(0, 2.775, .26, .42, YORU, .01)
prism([(-.13, -.21), (.02, -.25), (.02, .25), (-.13, .21)], .02, KI2, (SX, SY - .058, 2.785), name="e_tobira")
kan(.075, 2.86, .03, .03, SHIRO, .02)
kan(.62, 2.785, .42, .40, SHIRO); kan(.62, 2.785, .34, .32, MIZU, .01)
kan(.62, 2.785, .03, .32, SHIRO, .02); kan(.62, 2.785, .34, .03, SHIRO, .02)

# ---------- 戸の台：敷いた角材・みぞ・後ろの横木 ----------
Y0 = -.42
for x in (-3.17, -2.275, -1.305, .035, 1.025, 1.87):
    box((x, -.49, .04), (.10, .92, .08), KOI, .010, name="makura")
rail((-3.27, Y0 - .10, .13), (1.97, Y0 - .10, .13), (.09, .11), KI, .012, "mizo")
rail((-3.27, Y0 + .10, .13), (1.97, Y0 + .10, .13), (.09, .11), USU, .012, "mizo")
for x in (-3.22, -2.275, -1.305, .035, 1.025, 1.92):
    box((x, -.22, .98), (.07, .07, 1.80), USU, .010, name="ushiro_bashira")
    rail((x, -.20, 1.15), (x, -.06, .06), (.05, .05), KI, .008, "tsukkai")
for x0, x1 in ((-3.26, -1.27), (0, 1.96)):
    rail((x0, -.285, 1.74), (x1, -.285, 1.74), (.06, .09), KI, .010, "yokogi")
    n = 2 if x0 < -1 else 2
    for i in range(n):
        xx = ((-2.795, -1.79), (.53, 1.52))[0 if x0 < -1 else 1][i]
        box((xx, -.35, 1.74), (.16, .08, .06), USU, .006, name="ate")

def shikaku(x, z0, w, h, d, m, dy=0., b=.010, name="to"):               # 戸の板：下の高さ z0、前後の厚み d
    return box((x, Y0 + dy, z0 + h / 2), (w, d, h), m, b, name=name)
def rivet(x, z, dy, m=TETSU, s=.03):
    return box((x, Y0 + dy, z), (s, .02, s), m, .006, name="byou")

rail((-3.25, Y0, .068), (1.95, Y0, .068), (.13, .036), KOI, 0, "mizo_soko")

# 1：船の戸（丸窓・まわす取っ手・さび）
X = -2.795
kado = lambda w, h, c: [(-w + c, 0), (w - c, 0), (w, c), (w, h - c), (w - c, h), (-w + c, h), (-w, h - c), (-w, c)]
prism(kado(.47, 2.05, .12), .06, TETSU, (X, Y0, .08), bevel=0, name="fune_waku")
prism(kado(.415, 1.93, .11), .11, SHIRO, (X, Y0, .14), bevel=.012, name="fune_to")
lathe([(.245, 0), (.245, .03), (.215, .055), (.175, .055), (.165, .03)], KI2, 14, (X, Y0 - .050, 1.56), (90, 0, 0), name="marumado")
lathe([(.170, 0), (.170, .036)], MIZU, 12, (X, Y0 - .050, 1.56), (90, 0, 0), name="mado_g")
prism([(-.165, -.04), (-.10, -.01), (-.04, -.05), (.03, -.01), (.09, -.05), (.163, -.02), (.12, -.11), (0, -.165), (-.12, -.11)], .01, TEAL, (X, Y0 - .090, 1.56), name="umi")
tube([(X + .165 * math.cos(2 * math.pi * i / 10), Y0 - .13, .98 + .165 * math.sin(2 * math.pi * i / 10)) for i in range(11)], .021, AKA, 5, "mawashi")
for i in range(3):
    a = 2 * math.pi * i / 3 + .3
    rail((X, Y0 - .13, .98), (X + .165 * math.cos(a), Y0 - .13, .98 + .165 * math.sin(a)), (.025, .025), AKA, .004, "mawashi_ho")
lathe([(.045, 0), (.030, .10)], TETSU, 7, (X, Y0 - .05, .98), (90, 0, 0), name="jiku")
for q in (-1, 1):
    for z in (.45, 1.15, 1.85):
        box((X + .395 * q, Y0 - .065, z), (.13, .035, .05), TETSU, .008, (0, 14 * q, 0), name="shime")
for x, z, w, h in ((-.10, 1.12, .045, .20), (.07, 1.06, .03, .13)):         # 丸窓から垂れたさび
    prism([(-w, h), (w, h), (w * .5, -h * .2), (.0, -h), (-w * .6, -h * .1)], .006, SABI, (X + x, Y0 - .056, z + .08), name="sabi_ato")
prism([(-.375, .235), (-.27, .13), (-.05, .13), (-.09, .20), (-.20, .23), (-.24, .33), (-.33, .37), (-.36, .52), (-.375, .50)], .006, SABI, (X, Y0 - .056, .02), name="sabi_ato")
prism([(.375, .235), (.28, .13), (.16, .13), (.21, .19), (.30, .22), (.375, .34)], .006, SABI, (X, Y0 - .056, .02), name="sabi_ato")
for z in (.55, 1.15, 1.75):
    box((X, Y0 + .070, z), (.74, .05, .07), SABI, .010, name="fune_ura")

# 2：障子（破れ1つ、花の形のつぎ紙1つ）
X, w, h = -1.79, .88, 2.00
for q in (-1, 1):
    shikaku(X + q * (w / 2 - .035), .08, .07, h, .06, USU)
for z, hh in ((.08, .10), (.50, .07), (.08 + h - .08, .08)):
    shikaku(X, z, w - .10, hh, .055, USU)
shikaku(X, .17, w - .12, .34, .025, KI, 0, .004)
for i in (-1, 1):
    box((X + i * .19, Y0 - .017, .34), (.012, .012, .32), KOI, 0, name="ita_me")
gx = lambda i: X - .37 + .74 * i / 4
gz = lambda j: .57 + 1.43 * j / 6
for i in range(1, 4):
    box((gx(i), Y0 - .008, (gz(0) + gz(6)) / 2), (.022, .032, 1.45), USU, .003, name="kumiko")
for j in range(1, 6):
    box((X, Y0 - .008, gz(j)), (.76, .030, .022), USU, .003, name="kumiko")
for i in range(4):
    for j in range(6):
        if (i, j) == (2, 1):
            for p in ([(-.09, .115), (.09, .115), (.05, .05), (.01, .085), (-.05, .03)], [(-.09, -.115), (.09, -.115), (.09, .02), (.05, -.05), (0, -.04), (-.04, -.09)]):
                prism(p, .008, SHIRO, ((gx(i) + gx(i + 1)) / 2, Y0 + .012, (gz(j) + gz(j + 1)) / 2), name="kami_yabure")
            continue
        box(((gx(i) + gx(i + 1)) / 2, Y0 + .012, (gz(j) + gz(j + 1)) / 2), (.186, .008, .240), SHIRO if (i, j) != (0, 4) else CREAM, 0, name="kami")
hana = [((.105 if i % 2 else .055) * math.sin(math.pi * i / 5), (.105 if i % 2 else .055) * math.cos(math.pi * i / 5)) for i in range(10)]
prism(hana, .010, AKA, ((gx(1) + gx(2)) / 2, Y0 + .004, (gz(3) + gz(4)) / 2), name="hana_kami")
box((X + .385, Y0 - .032, 1.02), (.035, .012, .13), KOI, .004, name="hikite")

# 3：赤い洋風の両びらき。右が開いていて、向こうは満天の星空（の絵の箱）
X = -.635
FW, OW, OH = 1.25, 1.02, 2.10                                          # 枠の外の幅・開きの幅・開きの上の高さ
for q in (-1, 1):
    shikaku(X + q * (FW + OW) / 4, .08, (FW - OW) / 2, 2.12, .14, CREAM, 0, .014, "waku")
    box((X + q * (FW + OW) / 4, Y0 - .078, .20), (.13, .05, .24), CREAM, .012, name="waku_ashi")
shikaku(X, OH, FW, .13, .14, CREAM, 0, .014, "waku")
prism([(-.60, 0), (.60, 0), (.60, .04), (.0, .155), (-.60, .04)], .17, CREAM, (X, Y0 - .01, 2.225), name="waku_yane")
lathe([(.045, 0), (.045, .02)], KI2, 8, (X, Y0 - .095, 2.285), (90, 0, 0), name="waku_kazari")
shikaku(X, .08, OW + .02, .105, .13, KOI, 0, .008, "shikii")
YB = -.175
box((X, YB, 1.13), (OW + .16, .03, 2.06), USU, .006, name="hoshi_ita")
box((X, YB - .018, 1.12), (OW + .08, .012, 2.00), YORU, 0, name="yozora")
for q in (-1, 1):                                                      # 箱の横と上（内がわは夜の色）
    o = box((X + q * (OW / 2 + .045), (Y0 + .07 + YB) / 2, 1.12), (.03, .20, 2.02), USU, 0, name="hoshi_yoko")
    paint(o, YORU, lambda c, n, q=q: n.x * q < -.9)
o = box((X, (Y0 + .07 + YB) / 2, 2.14), (OW + .12, .20, .03), USU, 0, name="hoshi_ue")
paint(o, YORU, lambda c, n: n.z < -.9)
for z in (.55, 1.65):
    box((X, YB + .035, z), (OW + .10, .045, .07), KI, .008, name="ura_san")
rail((X - .45, YB + .030, .62), (X + .45, YB + .030, 1.58), (.03, .06), KI, .006, "ura_san")
YS = YB - .026
prism([(-.50, .10), (-.18, .36), (.10, .82), (.50, 1.28), (.50, 1.72), (.20, 1.32), (-.12, .92), (-.32, .62), (-.50, .50)], .008, TEAL, (X, YS, .18), name="amanogawa")
prism([(-.30, .38), (0, .80), (.38, 1.28), (.42, 1.44), (.08, 1.02), (-.20, .64)], .008, MIZU, (X, YS - .005, .18), name="amanogawa2")
def hoshi(x, z, r, y=YS - .008, m=HI, rot=0., n=4):
    p = [((r if i % 2 == 0 else r * .36) * math.sin(math.pi * i / n + rot), (r if i % 2 == 0 else r * .36) * math.cos(math.pi * i / n + rot)) for i in range(2 * n)]
    return prism(p, .022, m, (x, y, z), name="hi_hoshi")
for x, z, r in ((.21, .98, .080), (.27, .58, .055), (.13, 1.78, .065), (-.10, 1.98, .05), (.42, 1.98, .055), (.05, .42, .05), (-.38, 1.50, .06), (-.22, 1.72, .04)):
    hoshi(X + x, z, r)
for i in range(26):
    x, z, s = R.uniform(-.48, .48), R.uniform(.20, 2.04), R.uniform(.014, .024)
    box((X + x, YS - .006, z), (s, .022, s), HI if i % 3 else SHIRO, 0, (0, 45, 0), name="hi_hoshi")
prism([(-.105, .0), (-.06, .085), (.03, .105), (-.02, .05), (-.035, 0), (-.01, -.055), (.045, -.10), (-.05, -.09)], .024, KI2, (X + .17, YS - .008, 1.44), (0, 20, 0), name="tsuki")
prism([(0, .0), (.20, .085), (.21, .065)], .024, SHIRO, (X + .18, YS - .008, .80), name="nagareboshi")
def tobira(q, kaku):
    """片方の戸。q = -1 左、+1 右。kaku 度だけ手前へ開く"""
    w, h, t = OW / 2 - .008, OH - .16, .05
    s = -q                                                              # ちょうつがいから戸の先への向き
    g = [box((s * w / 2, 0, .20 + (h - .06) / 2), (w, t, h - .06), AKA, .008, name="aka_to")]
    for z, hh in ((.50, .52), (1.22, .66), (1.84, .30)):
        for yy in (-1, 1):
            g.append(box((s * w / 2, yy * .026, z), (w - .16, .022, hh), AKA, .010, name="kagami"))
            g.append(box((s * w / 2, yy * .037, z), (w - .25, .012, hh - .10), SABI, .004, name="kagami2"))
    for yy in (-1, 1):
        g.append(lathe([(.016, 0), (.016, .03), (.038, .045), (.040, .070), (.020, .085)], KI2, 7, (s * (w - .045), yy * .024, 1.02), (90 if yy < 0 else -90, 0, 0), name="nobu"))
        g.append(box((s * (w - .045), yy * .028, 1.02), (.055, .010, .17), KI2, .004, name="nobu_ita"))
    for z in (.40, 1.12, 1.90):
        g.append(box((s * .0, -.024, z), (.05, .035, .12), KI2, .006, name="chou"))
    for o in g:
        move(o, (X + q * OW / 2, Y0 - .02, 0), (0, 0, kaku * q))
tobira(-1, 0)
tobira(1, 74)
o = move(hoshi(0, 0, .125, 0, HI, .25, 5), rot=(-24, 0, 0))                 # 落ちてきた星が1つ、台にもたれている
move(o, (X + .16, -.615, -min(v.co.z for v in o.data.vertices)))

# 4：青緑の事務所の戸（ガラスとブラインド）
X, w = .53, .90
o = shikaku(X, .08, w, 2.10, .06, TEAL)
shikaku(X, 1.12, .66, .86, .085, KOI, 0, .008, "mado_fuchi")
shikaku(X, 1.17, .57, .76, .10, MIZU, 0, .004, "mado_g")
for i in range(9):                                                      # 曲がったブラインド
    z = 1.21 + i * .083
    if i in (3, 4):
        for q, a in ((-1, 16 if i == 4 else -13), (1, -16 if i == 4 else 13)):
            box((X + .125 * q, Y0 - .056, z + (.024 if i == 4 else -.020)), (.265, .012, .046), CREAM, 0, (0, -a, 0), name="buraindo")
    else:
        box((X, Y0 - .056, z), (.53, .012, .050), CREAM, 0, (18, 0, 0), name="buraindo")
tube([(X + .20, Y0 - .070, 1.92), (X + .205, Y0 - .070, 1.32)], .006, KOI, 3, "buraindo_himo")
shikaku(X, .12, .80, .28, .075, ISHI, 0, .006, "keri_ita")
for q in (-1, 1):
    for z in (.17, .35):
        rivet(X + .36 * q, z, -.040, TETSU)
box((X - .36, Y0 - .036, 1.02), (.09, .016, .26), ISHI, .006, name="osu_ita")
lathe([(.018, 0), (.018, .04), (.042, .055), (.042, .085), (.02, .10)], KI2, 8, (X - .36, Y0 - .04, .98), (90, 0, 0), name="nobu")
box((X + .02, Y0 - .036, .74), (.34, .014, .085), KI2, .006, name="yubin")
box((X + .02, Y0 - .045, .74), (.26, .010, .030), KOI, 0, name="yubin_ana")
prism([(-.13, 0), (.13, .02), (.12, .09), (-.12, .08)], .006, SHIRO, (X + .03, Y0 - .062, .735), (-18, 5, 0), name="tegami")
box((X, Y0 + .040, .62), (.70, .025, .70), USU, .006, name="ura_ita")
prism([(-.45, 0), (-.18, 0), (-.27, .07), (-.36, .05), (-.45, .16)], .007, USU, (X, Y0 - .031, .42), name="hage")

# 5：犬のくぐり戸のついた、上の丸い黄色い戸
X, w = 1.52, .45
arc = [(w * math.cos(math.pi * i / 8), 1.66 + .36 * math.sin(math.pi * i / 8)) for i in range(9)]
ki = prism([(-w, 0), (w, 0)] + arc, .06, KI2, (X, Y0, .08), name="inu_to")
cut(ki, box((X, Y0, .49), (.40, .3, .50), KOI, 0), *[box((X + d, Y0 - .032, 1.2), (.014, .012, 3), KOI, 0) for d in (-.225, 0, .225)])
paint(ki, USU, lambda c, n: n.y > .9)
for z in (.88, 1.62):
    box((X, Y0 - .042, z), (.84, .028, .09), TETSU, .008, name="obi")
    for d in (-.34, -.11, .11, .34):
        rivet(X + d, z, -.060, ISHI, .028)
for z in (.95, 1.58):
    box((X, Y0 + .048, z), (.80, .04, .09), KI, .008, name="inu_ura")
rail((X - .34, Y0 + .048, 1.0), (X + .34, Y0 + .048, 1.53), (.036, .08), KI, .008, "inu_ura")
for q in (-1, 1):                                                      # くぐり戸の枠
    box((X + .215 * q, Y0 - .036, .49), (.05, .035, .56), CREAM, .008, name="kuguri")
box((X, Y0 - .036, .765), (.48, .035, .05), CREAM, .008, name="kuguri")
g = [box((0, 0, -.235), (.37, .03, .47), TEAL, .010, name="kuguri_to")]
hone = [(-.09, -.022), (-.125, -.055), (-.155, -.02), (-.14, 0), (-.155, .02), (-.125, .055), (-.09, .022), (.09, .022), (.125, .055), (.155, .02), (.14, 0), (.155, -.02), (.125, -.055), (.09, -.022)]
g.append(prism(hone, .014, SHIRO, (0, -.020, -.21), name="hone"))
for o in g:
    move(o, (X, Y0 - .030, .735), (-36, 0, 0))
tube([(X - .22, Y0 - .048, .742), (X + .22, Y0 - .048, .742)], .016, TETSU, 5, "chou_bou")
lathe([(.05, 0), (.05, .02)], KI2, 8, (X + .30, Y0 - .03, 1.12), (90, 0, 0), name="nobu_za")
tube([(X + .30, Y0 - .04, 1.12), (X + .30, Y0 - .09, 1.12), (X + .19, Y0 - .09, 1.11)], .015, TETSU, 5, "nobu_l")
def ashiato(x, z, r, a):                                                # 犬の足あと：取っ手まで届いている
    c, s = math.cos(a), math.sin(a)
    for dx, dz, k in ((0, 0, 1), (-.85, .95, .42), (-.3, 1.35, .45), (.3, 1.35, .45), (.85, .95, .42)):
        px, pz = (dx * c - dz * s) * r, (dx * s + dz * c) * r
        lathe([(r * k * .78, 0), (r * k * .70, .010)], KOI, 6, (X + x + px, Y0 - .028, z + pz), (90, 0, 0), name="ashiato")
ashiato(-.12, 1.12, .042, .3)
ashiato(.05, 1.30, .042, -.35)

# ---------- 窓の台（表は +Y の側） ----------
YW = 1.20
for x in (-3.10, -1.47, .06, 1.92):
    box((x, YW, .04), (.09, .56, .08), KOI, .010, name="makura")
rail((-3.18, YW - .10, .13), (1.99, YW - .10, .13), (.08, .10), KI, .010, "mizo")
rail((-3.18, YW + .10, .13), (1.99, YW + .10, .13), (.08, .10), USU, .010, "mizo")
for x in (-3.13, -1.47, .06, 1.94):
    box((x, .965, .65), (.06, .06, 1.18), USU, .008, name="ushiro_bashira")
rail((-3.17, 1.020, 1.12), (1.98, 1.020, 1.12), (.06, .08), KI, .010, "yokogi")
for x in (-2.32, -.72, 1.05):
    box((x, 1.10, 1.12), (.12, .12, .05), USU, .005, name="ate")

rail((-3.16, YW, .102), (1.97, YW, .102), (.14, .05), KOI, 0, "mizo_soko")

def wb(x, z, w, h, d, m, dy=0., b=.010, name="wn"):
    return box((x, YW + dy, z), (w, d, h), m, b, name=name)
def hikari(x, z, h, dy):                                                # ガラスの光のすじ
    for q in (-1, 1):
        prism([(-.05, -h / 2), (.0, -h / 2), (.10, h / 2), (.05, h / 2)], .006, SHIRO, (x, YW + dy * q, z), name="hikari")

# 窓1：白い洋風。よろい戸の片方がずれている。花の箱
X = -2.33
for q in (-1, 1):
    wb(X + q * .50, .80, .08, 1.44, .10, SHIRO)
    wb(X, .80 + q * .68, 1.00, .08, .10, SHIRO)
wb(X, 1.55, 1.20, .06, .16, SHIRO, .01)
wb(X, .80, .95, 1.30, .025, MIZU, 0, 0)
wb(X, .80, .045, 1.30, .07, SHIRO); wb(X, .82, .95, .045, .07, SHIRO)
hikari(X - .24, 1.16, .36, .015); hikari(X + .20, .48, .36, .015)
for q, dz, a, nuke in ((-1, 0, 0, None), (1, -.03, 5, 4)):
    g = []
    for s in (-1, 1):
        g.append(wb(s * .11, .82, .045, 1.28, .045, TEAL, .05, .006, "yoroi"))
        g.append(wb(0, .82 + s * .62, .20, .05, .045, TEAL, .05, .006, "yoroi"))
    for i in range(9):
        if i != nuke:
            g.append(box((0, YW + .05, .29 + i * .132), (.19, .05, .080), TEAL, 0, (-35, 0, 0), name="yoroi_ha"))
    for o in g:
        move(o, (X + q * .664, 0, dz), (0, a, 0), (0, 0, .82))
wb(X, .264, .92, .18, .17, KI, .155, .012, "hana_bako")
for i in range(6):
    x = X - .38 + i * .152
    z = .47 + R.uniform(0, .10)
    tube([(x, YW + .16, .34), (x + R.uniform(-.02, .02), YW + .17, z)], .010, TEAL, 3, "kuki")
    m = (AKA, SHIRO, AKA, KI2, SHIRO, AKA)[i]
    p = [((.062 if j % 2 else .046) * math.sin(math.pi * j / 5), (.062 if j % 2 else .046) * math.cos(math.pi * j / 5)) for j in range(10)]
    prism(p, .018, m, (x, YW + .175, z), (R.uniform(-15, 15), 0, 0), name="hana")
    box((x, YW + .187, z), (.028, .02, .028), KI2 if m != KI2 else KOI, .006, name="hana_shin")

# 窓2：上の丸い色ガラス（海からのぼる朝日）
X, ww, z0, zc = -.71, .62, .12, .92
RW = .62
def sen(a, b, wd=.035):
    return rail((X + a[0], YW, a[1]), (X + b[0], YW, b[1]), (.075, wd), TETSU, .004, "namari")
N = 7
ray = [KI2, AKA, KI2, SABI, KI2, AKA, KI2]
for i in range(N):
    a0, a1 = math.pi * i / N, math.pi * (i + 1) / N
    am = (a0 + a1) / 2
    f = lambda r, a: (r * math.cos(a), r * math.sin(a))
    prism([f(.24, a0), f(RW, a0), f(RW, am), f(RW, a1), f(.24, a1), f(.24, am)], .03, ray[i] if i % 2 == 0 else (AKA if i != 3 else CREAM), (X, YW, zc), name="iro_g")
prism([(.24 * math.cos(math.pi * i / 8), .24 * math.sin(math.pi * i / 8)) for i in range(9)], .045, CREAM, (X, YW, zc), name="asahi")
nm = [(-RW, .0), (-.42, -.10), (-.20, -.02), (.04, -.12), (.26, -.03), (.46, -.11), (RW, -.02)]
prism([(-RW, .012)] + nm + [(RW, .012)], .03, MIZU, (X, YW, zc), name="iro_nami0")
prism(nm + [(RW, -.40), (.30, -.33), (.02, -.42), (-.28, -.32), (-RW, -.38)], .03, TEAL, (X, YW, zc), name="iro_nami1")
prism([(-RW, -.38), (-.28, -.32), (.02, -.42), (.30, -.33), (RW, -.40), (RW, -.78), (-RW, -.78)], .03, MIZU, (X, YW, zc), name="iro_nami2")
prism([(-.16, .02), (.16, .02), (.11, -.07), (-.11, -.07)], .042, KOI, (X + .16, YW, zc - .36), name="iro_fune")
prism([(0, 0), (.0, .24), (.15, .03)], .040, SHIRO, (X + .16, YW, zc - .33), name="iro_ho")
for i in range(1, N):
    a = math.pi * i / N
    sen((.24 * math.cos(a), zc + .24 * math.sin(a)), (RW * math.cos(a), zc + RW * math.sin(a)), .024)
tube([(X + .24 * math.cos(math.pi * i / 8), YW, zc + .24 * math.sin(math.pi * i / 8)) for i in range(9)], .024, TETSU, 4, "namari")
for l in (nm, [(-RW, -.38), (-.28, -.32), (.02, -.42), (.30, -.33), (RW, -.40)]):
    tube([(X + x, YW, zc + z) for x, z in l], .022, TETSU, 4, "namari")
for q in (-1, 1):
    wb(X + q * .655, (z0 + zc) / 2, .08, zc - z0 + .04, .11, KI)
wb(X, z0 + .04, 1.39, .09, .12, KI)
def wa(r0, r1, d, m, n=10):
    a = [(r1 * math.cos(math.pi * i / n), r1 * math.sin(math.pi * i / n)) for i in range(n + 1)]
    b = [(r0 * math.cos(math.pi * i / n), r0 * math.sin(math.pi * i / n)) for i in range(n, -1, -1)]
    return prism(a + b, d, m, (X, YW, zc), name="ue_waku")
wa(.612, .690, .11, KI)

# 窓3：アルミの引き違い。右は開いていて向こうが見える。割れをテープで留めてある
X, w, h = 1.045, 1.72, 1.32
for q in (-1, 1):
    wb(X + q * (w / 2 - .03), .12 + h / 2, .06, h, .13, ISHI)
wb(X, .15, w, .06, .13, ISHI); wb(X, .12 + h - .03, w, .06, .13, ISHI)
wb(X, .195, w - .1, .04, .02, TETSU, 0, .003)
def shouji(x, dy, m):
    sw, sh = .84, h - .115
    for q in (-1, 1):
        wb(x + q * (sw / 2 - .03), .78, .06, sh, .036, m, dy, .006)
        wb(x, .78 + q * (sh / 2 - .03), sw - .08, .06, .036, m, dy, .006)
    wb(x, .78, sw - .1, sh - .1, .014, MIZU, dy, 0)
shouji(X - .385, .032, SHIRO)
shouji(X - .27, -.032, SHIRO)
xx = X - .385
prism([(-.30, -.10), (-.12, .04), (.02, -.02), (.16, .16), (.31, .20), (.17, .13), (.03, -.05), (-.11, .015)], .006, TETSU, (xx, YW + .041, .84), name="hibi")
for a in (38, -48):
    box((xx - .02, YW + .046, .85), (.44, .008, .055), CREAM, 0, (0, a, 0), name="tepu")
prism([(-.05, -.18), (.0, -.18), (.10, .18), (.05, .18)], .006, SHIRO, (xx - .18, YW + .041, 1.16), name="hikari")
hx = X + .42                                                            # 開いた所に、風鈴
tube([(hx, YW, 1.39), (hx, YW, 1.20)], .007, KOI, 3, "fuurin_himo")
lathe([(.075, 1.10), (.082, 1.14), (.060, 1.20), (.018, 1.22)], AKA, 8, (hx, YW, 0), name="fuurin")
tube([(hx, YW, 1.21), (hx, YW, .98)], .007, KOI, 3, "fuurin_himo")
box((hx, YW, .89), (.075, .008, .20), CREAM, 0, (0, 0, 25), name="tanzaku")

atari(os.path.join(HERE, "atari_oki_yane_n.txt"), [
    *[("box", (x * PX, y * PY, 1.56), (.17, .17, 3.12)) for x in (-1, 1) for y in (-1, 1)],
    ("box", (0, 0, 3.37), (7.3, 4.4, .16), (-KAT, 0, 0)),
    ("box", (SX, SY, 2.80), (2.4, .07, .63)),
    ("box", (-2.795, -.36, 1.06), (.96, .40, 2.12)),
    ("box", (-1.79, -.36, 1.04), (.96, .40, 2.08)),
    ("box", (-.635, -.32, 1.18), (1.27, .38, 2.36)),
    ("box", (-.635 + .51 - .245 * math.cos(math.radians(74)), Y0 - .02 - .245 * math.sin(math.radians(74)), 1.11), (.50, .09, 1.96), (0, 74, 0)),
    ("box", (.53, -.36, 1.09), (.96, .40, 2.18)),
    ("box", (1.495, -.36, 1.05), (.96, .40, 2.10)),
    ("box", (-1.585, 1.18, .78), (3.19, .36, 1.56)),
    ("box", (1.03, 1.18, .72), (1.90, .36, 1.44)),
])
save(HERE, "oki_yane_n")
