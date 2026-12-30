"""置き場の屋根つきの場所 その1：発泡スチロールと大きな作り物の雨よけ"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from yane_dogu import *

start()
R = random.Random(11)
KI, USU, KOI = mat("maruta", "#80573A"), mat("ita", "#BE935B"), mat("koi_ki", "#59402F")
TEAL, SABI, CREAM = mat("teal", "#4E777C", .6), mat("sabi", "#A5623F"), mat("cream", "#E6D8B4")
TETSU, ISHI = mat("tetsu", "#4A5963", .55), mat("ishi", "#A9A698")
HAPPO, KAGE = mat("happo", "#F0F1ED", .9), mat("happo_kage", "#CBD5DB", .9)
KI2, AKA, PINK = mat("kiiro", "#E9B949"), mat("aka", "#C4392F", .5), mat("haguki", "#DE8583", .5)
HI = mat("hi_tama", "#FFE3A3", .4, 0, 3)

zt = lambda y: 3.175 - y * .35 / 5.8                                    # 屋根のいちばん高い面
KAT = math.degrees(math.atan(.35 / 5.8))
PX, PY = 3.6, 2.65
zm = lambda y: zt(y) - .057 - .06                                       # 母屋の下の面

# ---------- 骨 ----------
R0 = .058
for s in (-1, 1):                                                       # 前と後ろの桁
    y = PY * s
    zc = zm(y) - 2 * R0 - .085
    maruta((-3.77, y, zc), (3.77, y, zc + .0), .105, .092, KI, USU, R, 8, 5, .010, "keta")
    for q in (-1, 1):
        x = PX * q
        ishi(x, y, ISHI, R, .42, .16)
        maruta((x, y, .12), (x + R.uniform(-.02, .02), y, zc), .158, .125, KI, USU, R, 9, 4, .014, "hashira")
        # 鉄の帯と、ほぞを留める込み栓、かすがい
        lathe([(.168, 0), (.166, .055)], TETSU, 9, (x, y, .17), name="obi")
        box((x, y, zc - .02), (.045, .34, .045), USU, .008, (0, 8, 0), name="komisen")
        tube([(x - .06 * q, y - .08, zc - .30), (x - .06 * q, y - .165, zc - .30), (x - .06 * q, y - .165, zc + .02), (x - .06 * q, y - .06, zc + .02)], .013, TETSU, 4, "kasugai")
        # 筋かい（桁へ・横の梁へ）
        maruta((x - .10 * q, y, zc - .62), (x - .66 * q, y, zc - .05), .052, .046, USU, CREAM, R, 6, 2, .0, "sujikai")
        yy = y - .60 * s
        maruta((x, y - .10 * s, zc - .56), (x, yy, zm(yy) - .12), .050, .046, USU, CREAM, R, 6, 2, .0, "sujikai")
TARU = [-3.6, -2.15, -.72, .72, 2.15, 3.6]
for i, x in enumerate(TARU):                                            # 梁とたる木
    r = .082 if abs(x) > 3 else R0
    a, b = -2.82 - R.uniform(0, .05), 2.82 + R.uniform(0, .05)
    maruta((x, a, zm(a) - r), (x, b, zm(b) - r), r, r * .92, KI if i != 2 else USU, USU if i != 2 else CREAM, R, 7, 3, .004, "taruki")
for i, y in enumerate((-2.78, -1.68, -.56, .56, 1.68, 2.78)):              # 母屋
    x0, x1 = -3.74 + R.uniform(0, .04), 3.74 - R.uniform(0, .04)
    rail((x0, y, zm(y) + .032), (x1, y, zm(y) + .032), (.06, .064), USU if i % 3 else KOI, .008, "moya")

# ---------- 波板（1枚ずつ色と端がちがう） ----------
IRO = [TEAL, TEAL, SABI, TEAL, CREAM, TEAL, TEAL, SABI]
W = 7.6 / 8
for i, m in enumerate(IRO):
    x0, x1 = -3.8 + i * W, -3.8 + (i + 1) * W
    e0, e1 = R.uniform(0, .07) if i not in (0, 7) else 0, R.uniform(0, .08) if i not in (3,) else 0
    up = -.009 if i % 2 else 0
    ana = None
    if i == 1:                                                          # 穴のあいた1枚（下から見える）
        hole = {(7, 4), (8, 4), (9, 4), (6, 5), (7, 5), (8, 5), (9, 5), (10, 5), (11, 5), (7, 6), (8, 6), (9, 6), (10, 6), (8, 7), (9, 7)}
        ana = lambda a, b: (a, b) in hole
    nami(x0, min(3.8, x1 + (.05 if i < 7 else 0)), -2.9 + e0, 2.9 - e1, zt, m, up - .0, ny=10 if ana else 1, ana=ana)
nami(-2.65, -2.05, -.75, 1.75, lambda y: zt(y), KI2, .004, name="tsugi")   # 穴の上に、道ばたの黄色い板でつぎ当て
nami(1.15, 1.75, -2.86, -1.35, lambda y: zt(y), SABI, .004, name="tsugi")
for y in (-.55, 1.55):
    box((-2.35, y, zt(y) + .010), (.78, .07, .03), KOI, .006, (-KAT, 0, R.uniform(-4, 4)), name="osae")

# ---------- 電球のひも ----------
zu = lambda y: zm(y) - .11
pts = [(-3.55, -2.42, zu(-2.42)), (-2.15, -1.35, zu(-1.35)), (-.72, -1.95, zu(-1.95)), (.72, -1.2, zu(-1.2)), (2.15, -1.75, zu(-1.75)), (3.55, -.9, zu(-.9))]
q = himo(pts, .17, .011, KOI)
for i, p in enumerate(q):
    if i % 4 in (1, 3) or i in (6, 14):
        denkyu(p, HI if i != 11 else TETSU, KOI, .060)

# ---------- 看板（雲と岩） ----------
SX, SY = -.75, -2.80
box((SX, SY, 2.79), (2.40, .05, .66), TEAL, .012, name="kanban")
for z in (2.478, 3.102):
    box((SX, SY - .008, z), (2.40, .075, .05), CREAM, .01, name="fuchi")
for x in (-1, 1):
    box((SX + 1.178 * x, SY - .008, 2.79), (.05, .075, .58), CREAM, .01, name="fuchi")
    box((SX + .72 * x, SY + .045, 2.80), (.08, .05, .60), KOI, .008, name="san")   # 裏の桟 → 桁に留まる
    rail((SX + .72 * x, SY + .055, 2.98), (SX + .72 * x, -2.60, 2.98), (.05, .05), TETSU, .006, "tome")
KUMO = [(-.52, -.17), (.50, -.17), (.58, -.04), (.50, .08), (.36, .09), (.30, .20), (.12, .25), (-.04, .20), (-.12, .11), (-.30, .16), (-.44, .08), (-.46, 0), (-.58, -.06)]
prism(KUMO, .03, HAPPO, (SX - .53, SY - .032, 2.77), name="e_kumo")
prism([(-.52, -.17), (.50, -.17), (.56, -.09), (-.56, -.09)], .012, KAGE, (SX - .53, SY - .050, 2.77), name="e_kumo2")
prism([(-.42, -.20), (.44, -.20), (.40, .02), (.22, .16), (.02, .23), (-.16, .13), (-.30, .10)], .03, ISHI, (SX + .55, SY - .032, 2.79), name="e_iwa")
prism([(-.10, -.20), (.44, -.20), (.40, .02), (.22, .16), (.12, .00)], .012, TETSU, (SX + .55, SY - .050, 2.79), name="e_iwa2")

# ---------- 棚 ----------
XS, YS = (.47, 1.80, 3.03), (1.02, 2.13)
for i, x in enumerate(XS):
    for y in YS:
        h = (1.97, 1.99, 1.72)[i]
        box((x, y, h / 2), (.09, .09, h), USU, .012, name="tana_ashi")
        box((x, y, .035), (.13, .13, .07), TETSU, .012, name="kutsu")
    for z in ((.13, .77, 1.40) if i < 2 else (.13, 1.60)):
        box((x + (.065 if i == 0 else -.065 if i == 2 else .065), 1.575, z), (.045, 1.16, .08), KI, .008, name="ude")
box((1.735, 1.575, .13), (.045, 1.16, .08), KI, .008, name="ude")
def tana(x0, x1, z, n=5):
    w = 1.21 / n
    for k in range(n):
        d = R.uniform(-.03, .03)
        box(((x0 + x1) / 2 + d * .4, .97 + w * (k + .5), z), (x1 - x0 + d * .5, w - .018, .035), [USU, USU, KI, USU, CREAM][(k + int(z * 7)) % 5], .006, name="tana_ita")
tana(.44, 1.83, .187)
tana(1.86, 3.06, .187)
tana(.44, 1.83, .827)
tana(.44, 1.83, 1.457)
rail((.47, 2.18, .30), (1.80, 2.18, 1.30), (.02, .08), KI, .004, "sujikai2")    # 後ろの筋かい
rail((3.03, 2.13, 1.62), (1.80, 2.13, 1.62), (.05, .07), KI, .008, "nuki")

def mawasu(poly, prof, m, loc, rot=(0, 0, 0), name="kiri"):
    """熱線で切った発泡スチロール：平らな形を、前後で少しずつ縮めて重ねる。prof = (y, 縮み)"""
    return loft([[(x * s, y, z * s) for x, z in poly] for y, s in prof], m, loc=loc, rot=rot, name=name)

# 岩（下の段）：前だけ灰色に塗ってあり、後ろは白いまま
def iwa(c, r, sq, m, ura, seed, name="iwa"):
    rr = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r)
    for v in bm.verts:
        k = rr.uniform(.86, 1.10)
        v.co = V((v.co.x * sq[0] * k, v.co.y * sq[1] * k, max(v.co.z * sq[2] * k, -r * sq[2] * .62)))
    o = obj(bm, m, name, c)
    paint(o, ura, lambda q, n: q.y > c[1] + .06 + .09 * math.sin(q.x * 17) or n.z < -.9)
    return o
o = iwa((1.02, 1.52, .204 + .30 * .85 * .62), .30, (1.45, 1.35, .85), ISHI, HAPPO, 5)
paint(o, TETSU, lambda q, n: n.z < .05 and q.y < 1.5 and n.z > -.9)
iwa((1.55, 1.40, .204 + .13 * .62), .13, (1.1, 1.1, 1), ISHI, HAPPO, 8, "koiwa")

# 歯車と星（まん中の段）
def haguruma(ro, ri, n, d, m, loc, rot):
    out = []
    for i in range(n):
        for f, k in ((.0, .80), (.20, 1.0), (.50, 1.0), (.70, .80)):
            a = 2 * math.pi * (i + f) / n
            rr = ro * (k if not (i == 1 and k == 1) else .86)           # 歯が1つ欠けている
            out.append((rr * math.cos(a), rr * math.sin(a)))
    bm = bmesh.new()
    vs = []
    for y in (-d / 2, d / 2):
        vs.append([bm.verts.new((x, y, z)) for x, z in out])
        vs.append([bm.verts.new((x * ri / math.hypot(x, z), y, z * ri / math.hypot(x, z))) for x, z in out])
    N = len(out)
    for i in range(N):
        j = (i + 1) % N
        for a, b in ((0, 1), (1, 3), (3, 2), (2, 0)):
            bm.faces.new((vs[a][i], vs[a][j], vs[b][j], vs[b][i]))
    return obj(bm, m, "haguruma", loc, rot)
o = haguruma(.285, .085, 9, .17, SABI, (.86, 1.50, .845 + .275), (-9, 5, 14))
kake = o.data.vertices[5].co.lerp(o.data.vertices[6].co, .5)
paint(o, HAPPO, lambda q, n: (V((q.x, q.y, q.z)) - V((kake.x, q.y, kake.z))).length < .085 or n.y > .9)
box((.86, 1.62, .863), (.34, .10, .035), KOI, .006, name="tome_gi")
def hoshi(r, d, loc, rot):
    bm = bmesh.new()
    p = [(r * (1 if i % 2 == 0 else .46) * math.sin(math.pi * i / 5), r * (1 if i % 2 == 0 else .46) * math.cos(math.pi * i / 5)) for i in range(10)]
    a, b = [bm.verts.new((x, -.03, z)) for x, z in p], [bm.verts.new((x, .05, z)) for x, z in p]
    t = bm.verts.new((0, -d, 0))
    for i in range(10):
        j = (i + 1) % 10
        bm.faces.new((a[i], a[j], t))
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(b)
    return obj(bm, KI2, "hoshi", loc, rot)
o = hoshi(.265, .13, (1.44, 1.36, .845 + .218), (-12, 0, -10))
paint(o, HAPPO, lambda q, n: q.x > 1.50 or n.y > .8)                    # 塗りかけ
rail((1.45, 1.40, 1.06), (1.50, 1.66, .85), (.04, .03), KOI, .005, "hoshi_ashi")

# 雲（上の段。後ろは平ら）
KUMO2 = [(-.56, 0), (.55, 0), (.65, .10), (.62, .23), (.50, .29), (.44, .41), (.28, .505), (.10, .495), (.0, .41), (-.11, .37), (-.22, .43), (-.38, .40), (-.45, .29), (-.58, .26), (-.66, .13)]
def kumo(poly, loc, rot, dy):
    c = (0, .16)
    rs = []
    for y, s in ((-dy, .74), (-dy * .55, .95), (0, 1.0), (dy * .5, .97)):
        rs.append([((x - c[0]) * s + c[0], y, (z - c[1]) * (s if z > .01 else 1) + c[1]) for x, z in poly])
    return loft(rs, HAPPO, loc=loc, rot=rot, name="kumo")
o = kumo(KUMO2, (1.14, 1.50, 1.470), (0, 0, 3), .32)
paint(o, KAGE, lambda q, n: q.z < 1.60 and n.z < .3)
himo([(.47, .982, 1.80), (1.80, .982, 1.86)], .10, .010, SABI)

# 大きな手（右の区画いっぱい。てのひらが正面）
HX, HY = 2.42, 1.62
def yubi(p, r, name="yubi"):
    q = curve(p, 3)
    n = len(q)
    rr = [r * (1.0 + (.06 if i in (3, 6) else -.03) - .16 * i / n) for i in range(n)]
    rr[-1] = r * .48
    q[-1] = q[-2].lerp(q[-1], .55)
    o = tube(q, rr, HAPPO, 7, name)
    return o
def te(z, w, d, dx=0, dy=0):
    return [(HX + dx + w * x, HY + dy + d * y, z) for x, y in ((-1, -.35), (-.72, -1), (.72, -1), (1, -.35), (1, .45), (.62, 1), (-.62, 1), (-1, .45))]
o = loft([te(.204, .20, .145), te(.42, .20, .14), te(.60, .31, .165, -.01), te(.88, .37, .16, .0, -.0), te(1.14, .375, .135, .01), te(1.23, .34, .10, .01)], HAPPO, name="tenohira")
paint(o, KAGE, lambda q, n: n.y > .5 or q.z < .42)
yubi([(HX - .275, HY, 1.12), (HX - .32, HY - .01, 1.38), (HX - .375, HY - .06, 1.60), (HX - .40, HY - .14, 1.76)], .092)
naka = yubi([(HX - .085, HY, 1.14), (HX - .095, HY - .01, 1.46), (HX - .105, HY - .05, 1.74), (HX - .11, HY - .12, 1.96)], .098)
yubi([(HX + .11, HY, 1.14), (HX + .135, HY - .01, 1.44), (HX + .165, HY - .05, 1.69), (HX + .185, HY - .13, 1.89)], .094)
yubi([(HX + .295, HY, 1.10), (HX + .345, HY - .01, 1.30), (HX + .395, HY - .05, 1.49), (HX + .42, HY - .12, 1.64)], .080)
yubi([(HX - .22, HY - .03, .58), (HX - .38, HY - .08, .82), (HX - .475, HY - .16, 1.02), (HX - .485, HY - .23, 1.20)], .105, "oya")
for i, (x0, x1, z0, z1) in enumerate(((-.27, .16, .98, 1.10), (-.30, .10, .88, .84), (-.14, -.17, .82, .60))):    # てのひらの筋
    rail((HX + x0, HY - .160, z0), (HX + x1, HY - .160, z1), (.022, .035), KAGE, .004, "suji")
b = lathe([(.106, -.055), (.106, .055)], CREAM, 7, (HX - .100, HY - .028, 1.60), (12, -2, 12), name="bansoukou")   # 指のばんそうこう
box((HX - .100, HY - .136, 1.603), (.075, .02, .085), SABI, .006, (12, 0, 0), name="gaaze")
rail((HX - .05, HY + .13, .95), (HX - .05, 2.13, 1.62), (.05, .05), KOI, .006, "te_sasae")

# ---------- 低い台と、巨大なショートケーキ ----------
for i in range(4):
    w = .775 / 4
    box((1.90 + R.uniform(-.015, .015), -.938 + w * (i + .5), .315), (2.54, w - .014, .05), [USU, KI, USU, USU][i], .008, name="dai_ita")
for x in (.80, 1.90, 3.00):
    box((x, -.55, .25), (.10, .74, .08), KI, .01, name="dai_ukegi")
    for y in (-.84, -.26):
        box((x, y, .11), (.11, .11, .22), KI, .012, name="dai_ashi")
rail((.80, -.26, .13), (3.00, -.26, .13), (.05, .07), KOI, .008, "dai_nuki")
T = .34
RC = .735

def ougi(a0, a1, r, z0, z1, m, r0=0., name="ougi"):
    """ケーキの1切れの層。角度は度、r0 = 内側の半径（0 なら三角）"""
    n = max(2, round((a1 - a0) / 13))
    arc = [(r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
    inn = [(0, 0)] if not r0 else [(r0 * math.cos(math.radians(a0 + (a1 - a0) * i / n)), r0 * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n, -1, -1)]
    p = arc + inn
    return loft([[(x, y, z) for x, y in p] for z in (z0, z1)], m, name=name)

def ichigo(c, r, m, tane=None, rot=(0, 0, 0)):
    o = lathe([(r * .55, 0), (r * .98, r * .32), (r * .92, r * .80), (r * .55, r * 1.42), (r * .16, r * 1.75)], m, 7, c, rot, name="ichigo")
    if tane:
        for i in range(7):
            a = 2 * math.pi * (i * .39 + .1)
            h = .45 + .14 * (i % 5)
            rr = r * (1.0 if h < .8 else .82)
            box((c[0] + rr * .93 * math.cos(a), c[1] + rr * .93 * math.sin(a), c[2] + r * h), (.020, .012, .022), tane, 0, (0, 0, math.degrees(a)), name="tane")
    return o

def kire(a0, a1, nuri, loc, turn=0.):
    """1切れ。nuri が真なら、本物みたいな色"""
    a, b = a0 + .5, a1 - .5
    g = []
    sp, cr = (KI2, HAPPO) if nuri else (KAGE, HAPPO)
    for z0, z1, m, d in ((0, .115, sp, 0), (.115, .175, cr, .004), (.175, .290, sp, 0), (.290, .365, cr, .008)):
        g.append(ougi(a, b, RC - .03 + d, z0, z1, m))
    g.append(ougi(a - .25, b + .25, RC, 0, .372, HAPPO, RC - .035, "kuriimu_soto"))
    if nuri:                                                            # 切り口のいちご
        for s, aa in ((-1, a), (1, b)):
            for r in (.24, .40, .56):
                an = math.radians(aa)
                c = (r * math.cos(an), r * math.sin(an))
                g.append(lathe([(.044, -.008), (.036, .010)], AKA, 6, (c[0], c[1], .150), (90, 0, aa if s < 0 else aa + 180), name="ichigo_kiri"))
    mid = math.radians((a + b) / 2)
    e = lambda r, d=0: (r * math.cos(mid + d), r * math.sin(mid + d))
    for dd in (-.21, .21):                                              # しぼったクリーム
        c = e(RC - .085, dd)
        g.append(lathe([(.062, 0), (.070, .022), (.040, .046), (.044, .056), (.010, .092)], HAPPO, 7, (c[0], c[1], .360), name="shibori"))
    c = e(.50)
    before = set(bpy.data.objects)
    ichigo((c[0], c[1], .355), .078, AKA if nuri else HAPPO, KI2 if nuri else None)
    g += [o for o in bpy.data.objects if o not in before]
    for o in g:
        move(o, loc, (0, 0, turn))
    return g
C = (1.42, -.185, T)
for a0, a1 in ((180, 217), (217, 254), (254, 291), (330, 360)):
    kire(a0, a1, False, C)
# ぬけた1切れ：皿にのって、これだけ本物の色
SA = (2.33, -.56)
lathe([(.20, T), (.23, T + .012), (.375, T + .030), (.375, T + .044), (.22, T + .030)], TEAL, 14, (2.735, -.56, 0), name="sara")
g = kire(-19, 19, True, (SA[0], SA[1], T + .030))
# かじった跡（中は白い発泡スチロール）と、はまったまま取れない入れ歯
kami = [ball((SA[0] + .03, SA[1] + dy, T + .235), .100, HAPPO, 2) for dy in (-.045, .045)] + [ball((SA[0] + .135, SA[1], T + .225), .075, HAPPO, 2)]
for o in list(g):
    if o.name.startswith("ougi"):
        cut(o, *kami, keep=True)
for o in kami:
    bpy.data.objects.remove(o)
def ireba(c, rot, muki):
    """片方のあご。馬てい形の歯ぐきと歯。+X がかじる向き"""
    n = 8
    g = []
    arc = [(.125 * math.cos(math.radians(-104 + 208 * i / n)), .100 * math.sin(math.radians(-104 + 208 * i / n))) for i in range(n + 1)]
    g.append(tube([(x, y, 0) for x, y in arc], .034, PINK, 6, "haguki"))
    for i in range(n):
        x, y = (arc[i][0] + arc[i + 1][0]) / 2, (arc[i][1] + arc[i + 1][1]) / 2
        g.append(box((x * 1.06, y * 1.06, .040 * muki), (.024, .036, .070), HAPPO, .006, (0, 0, math.degrees(math.atan2(y, x))), name="ha"))
    for o in g:
        move(o, c, rot)
ireba((SA[0] + .03, SA[1], T + .482), (0, 8, 0), -1)
ireba((SA[0] + .03, SA[1], T + .225), (0, 20, 0), 1)
loft([[(SA[0] + .022 - x, SA[1] + y, T + z) for x, y in ((0, -.10), (.045, -.07), (.055, .07), (0, .10))] for z, x in ((.215, 0), (.34, .035), (.485, 0))], PINK, name="haguki_oku")

# 絵の具のかんと、はけ
lathe([(.075, T), (.078, T + .13), (.070, T + .13), (.068, T + .105)], TETSU, 9, (.745, -.83, 0), name="kan")
lathe([(.069, T + .10), (.069, T + .112)], AKA, 9, (.745, -.83, 0), name="enogu")
rail((.735, -.85, T + .10), (.70, -.70, T + .31), (.030, .022), USU, .005, "hake")
box((.80, -.862, T + .10), (.05, .10, .07), AKA, .01, (0, 0, 25), name="tare")
# けずりくず（棚と台の上だけ）
for x, y, z in ((.62, 1.12, .204), (1.40, 1.12, .204), (2.02, 1.20, .204), (2.85, 1.18, .204), (2.20, 1.12, .204), (1.68, 1.18, .845), (.60, 1.10, .845), (2.22, -.80, T), (2.24, -.32, T), (.68, -.40, T)):
    s = R.uniform(.022, .040)
    box((x, y, z + s * .42), (s * 1.3, s, s), HAPPO, .006, (0, 0, R.uniform(0, 90)), name="kuzu")

atari(os.path.join(HERE, "atari_oki_yane_e.txt"), [
    *[("box", (x * PX, y * PY, 1.35), (.28, .28, 2.7)) for x in (-1, 1) for y in (-1, 1)],
    ("box", (0, 0, 3.09), (7.6, 5.8, .16), (-KAT, 0, 0)),
    ("box", (SX, SY, 2.79), (2.4, .08, .67)),
    ("box", (1.135, 1.575, .10), (1.42, 1.22, .20)),
    ("box", (1.135, 1.575, .795), (1.42, 1.22, .10)),
    ("box", (1.135, 1.575, 1.425), (1.42, 1.22, .10)),
    ("box", (1.08, 1.55, .42), (.95, .80, .44)),
    ("box", (1.14, 1.47, 1.72), (1.25, .46, .48)),
    ("box", (2.45, 1.575, .10), (1.24, 1.22, .20)),
    ("box", (2.40, 1.58, 1.02), (.92, .36, 1.70)),
    ("box", (1.90, -.55, .17), (2.56, .78, .34)),
    ("box", (1.42, -.50, .53), (1.46, .66, .38)),
    ("box", (2.72, -.56, .54), (.72, .46, .40)),
])
save(HERE, "oki_yane_e")
