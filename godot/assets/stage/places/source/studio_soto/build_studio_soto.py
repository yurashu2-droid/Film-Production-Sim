"""studio_soto（もと銭湯の貸しスタジオの、外側と屋根）
    python dougu/bl.py x_studio_soto/build_studio_soto.py      -> studio_soto.blend と studio_soto.glb
座標：x＋が東、y＋が裏、z＋が上、-y が正面。x ±4.25・y ±5.25・z 0～4.95 は中身のスタジオの場所なので、何も出さない。
部品の名前の頭：yane_ 影を落とさない屋根まわり ／ hisashi_ わきの下屋（影を落とす） ／ akari_ ガラス ／ ほかは普通"""
import math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
from kit import V, bmesh, bpy                                         # noqa: E402
start()
R = random.Random(11)
KAWARA, KAWARA_HI = mat("kawara", "#454F5E"), mat("kawara_hi", "#6B7889", .6)
SHIKKUI, SHIK_OLD = mat("shikkui", "#E8E1CE"), mat("shikkui_old", "#C7BDA3")
KI_D, KI_M, KI_L = mat("ki_dark", "#67402F"), mat("ki_mid", "#8F5E3C"), mat("ki_light", "#CDA26C")
AQUA, AQUA_D = mat("tile_aqua", "#74B3B0", .4), mat("tile_aqua_d", "#4C878E", .45)
SORA = mat("sora", "#A9DBD6")                                                 # 富士の絵の空だけ（奥まった所なので明るく）
AI, AKA, KIN = mat("ai", "#314D8C"), mat("aka", "#B8433A"), mat("kin", "#E6B040", .55)
TETSU, SABI, SUSU = mat("tetsu", "#5B6266", .6), mat("sabi", "#96583A"), mat("susu", "#2D2C30")
GLOW, LAMP = mat("glow", "#FFC56B", emit=2.2), mat("lamp_red", "#E4533E", emit=2.5)


# ---------------------------------------------------------------- 小さな道具
def quads(faces, m, name):
    """面を1枚ずつ、書いた順（外から見て左回り）のまま作る。"""
    bm = bmesh.new()
    for f in faces:
        bm.faces.new([bm.verts.new(p) for p in f])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def cull(o, test):
    """ほかの部品に埋まっていて見えない面を捨てる。test(真ん中, 向き)。"""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if test(f.calc_center_median(), f.normal)], context="FACES")
    bm.to_mesh(o.data)
    bm.free()
    return o


def rib(path, w, hw, h, m, name, sink=.03, top=.5):
    """屋根の丸瓦の筋・細い棟。path を通る、上がすぼまった棒。w は幅の向き。"""
    w, u = V(w), V((0, 0, 1))
    return cull(loft([[V(p) - w * hw - u * sink, V(p) + w * hw - u * sink, V(p) + w * hw * top + u * h, V(p) - w * hw * top + u * h] for p in path], m, name=name), lambda c, n: n.z < -.6)


def disc(c, d, r, th, m, name, n=7, back=False):
    """向き d の、厚み th の円板。c は手前の面のまん中。裏は埋まっているので、back=True の時だけ作る。"""
    d = V(d).normalized()
    u = d.orthogonal().normalized() if abs(d.z) > .9 else V((0, 0, 1)).cross(d).normalized()
    w = d.cross(u)
    ring = lambda q, k: [V(c) - d * q + (u * math.cos(2 * math.pi * (i + .5) / n) + w * math.sin(2 * math.pi * (i + .5) / n)) * k for i in range(n)]
    o = loft([ring(th, r), ring(0, r)], m, name=name)
    return o if back else cull(o, lambda c, n: n.dot(d) < -.9)


def bar(p, q, a, b, m, name, up=(0, 0, 1)):
    """p から q への角材。a は幅、b は高さ。"""
    p, q = V(p), V(q)
    t = (q - p).normalized()
    s = t.cross(V(up)).normalized() if abs(t.dot(V(up))) < .99 else V((1, 0, 0))
    v = s.cross(t)
    return loft([[c + s * a / 2 * i + v * b / 2 * j for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for c in (p, q)], m, name=name)


def yz(poly, th, m, x, name, bevel=0):
    """(y, z) の形を x の方向に厚くした板。"""
    return prism([(y, z) for y, z in poly], th, m, (x, 0, 0), (0, 0, 90), bevel, name)


def oku(o, z=0):
    """床（高さ z）に、いちばん低い点が着くように下ろす。o は1つでも、並びでもよい。"""
    o = o if isinstance(o, (list, tuple)) else [o]
    m = min(v.co.z for q in o for v in q.data.vertices)
    for q in o:
        move(q, (0, 0, z - m))


class group:
    """with の中で作った物を、まとめて回して置く。"""
    def __init__(s, loc, rot=(0, 0, 0), scale=(1, 1, 1)):
        s.a = loc, rot, scale

    def __enter__(s):
        s.b = set(bpy.data.objects)

    def __exit__(s, *e):
        for o in set(bpy.data.objects) - s.b:
            move(o, s.a[0], s.a[1], (0, 0, 0), s.a[2])


def lerp(tab, x):
    x = abs(x)
    for (a, p), (b, q) in zip(tab, tab[1:]):
        if x <= b:
            return p + (q - p) * (x - a) / (b - a)
    (a, p), (b, q) = tab[-2:]
    return q + (q - p) / (b - a) * (x - b)


# ---------------------------------------------------------------- 大屋根
P = [(0, 7.20), (.9, 6.69), (2.1, 6.14), (3.5, 5.67), (5.05, 5.33)]           # 屋根の裏の線（反り）
TH = .18


def lift(y):
    return .26 * max(0, (abs(y) - 2.4) / 3.35) ** 2                           # 棟の方向の反り（はしが上がる）


def zz(x, y):
    return lerp(P, x) + lift(y) * (.35 + .65 * min(abs(x), 5.05) / 5.05)


HOLE = (-4.82, -1.38, 1.0)                                                    # 湯気ぬきの下は、屋根を開けておく


def ooyane():
    for s in (-1, 1):
        for x0, ys in ((0, (-5.75, -5.3, -4.82)), (HOLE[2], (-4.82, -3.6, -2.4, -1.38)), (0, (-1.38, 1, 2.4, 3.6, 4.7, 5.75))):
            xs = [x0] + [x for x, _ in P if x > x0 + .01]
            o = loft([[(s * x, y, zz(x, y)) for x in xs] + [(s * x, y, zz(x, y) + TH) for x in xs[::-1]] for y in ys], KAWARA, name="yane_oo")
            paint(o, KI_M, lambda c, n: n.z < -.5)
        # 丸瓦の筋と、軒先の丸
        for i in range(25):
            y = -5.52 + .46 * i + R.uniform(-.025, .025)
            q = R.uniform(-.012, .012)
            x0 = 1.12 if -5.0 < y < -1.2 else .14
            xs = [x0] + [x for x, _ in P if x > x0 + .05]
            m = TETSU if R.random() < .06 else KAWARA_HI
            rib([(s * x, y, zz(x, y) + TH + q) for x in xs[:-1] + [5.075]], (0, 1, 0), .095, .105, m, "yane_suji")
            if R.random() > .04:
                disc((s * 5.12, y, zz(5.05, y) + TH + .015 + q), (s, 0, -.1), .10, .09, KAWARA_HI, "yane_maru")
        # けらばの太い瓦（はしの押さえ）と、軒先の板
        for y in (-5.70, 5.70):
            rib([(s * x, y, zz(x, y) + TH) for x in (0, .9, 2.1, 3.5, 5.10)], (0, 1, 0), .13, .17, KAWARA_HI, "yane_keraba")
        ys = (-5.75, -4.6, -3.4, 0, 3.4, 4.6, 5.75)
        loft([[(s * x, y, zz(5.05, y) + z) for x, z in ((4.98, -.07), (5.06, -.07), (5.06, .10), (4.98, .10))] for y in ys], KI_D, name="yane_hanakakushi")
    # 大棟：のし瓦、白い漆喰、丸い瓦の3段
    for ys in ((-5.84, -5.3, -4.86), (-1.34, 1.5, 3.2, 4.6, 5.84)):
        for hw, z0, z1, m in ((.24, 7.30, 7.44, KAWARA), (.17, 7.42, 7.55, SHIKKUI), (.20, 7.54, 7.66, KAWARA_HI)):
            k = .6 if m is KAWARA_HI else 1
            loft([[(-hw, y, z0 + lift(y) * .35), (hw, y, z0 + lift(y) * .35), (hw * k, y, z1 + lift(y) * .35), (-hw * k, y, z1 + lift(y) * .35)] for y in ys], m, name="yane_mune")
    z = 7.28 + lift(5.8) * .35
    for f in (-1, 1):
        # 鬼瓦
        oni = [(-.50, 0), (-.62, .10), (-.56, .26), (-.40, .22), (-.32, .34), (-.30, .52), (-.16, .70), (0, .82), (.16, .70), (.30, .52), (.32, .34), (.40, .22), (.56, .26), (.62, .10), (.50, 0)]
        prism(oni, .16, KAWARA_HI, (0, f * 5.90, z), name="yane_oni")
        disc((0, f * 6.03, z + .40), (0, f, 0), .15, .08, KIN, "yane_oni_kin", 8)
        # 破風板：反った厚い板。先に金の帽子
        xs = [-5.16, -4.3, -3.5, -2.8, -2.1, -1.5, -.9, -.4, 0, .4, .9, 1.5, 2.1, 2.8, 3.5, 4.3, 5.16]
        loft([[(x, f * 5.74, zz(x, 5.8) - .14), (x, f * 5.86, zz(x, 5.8) - .14), (x, f * 5.86, zz(x, 5.8) + .24), (x, f * 5.74, zz(x, 5.8) + .24)] for x in xs], KI_D, name="yane_hafu")
        loft([[(x, f * 5.85, zz(x, 5.8) + .12), (x, f * 5.91, zz(x, 5.8) + .12), (x, f * 5.91, zz(x, 5.8) + .265), (x, f * 5.85, zz(x, 5.8) + .265)] for x in xs], KI_M, name="yane_hafu2")
        for s in (-1, 1):
            z1 = zz(5.1, 5.8)
            box((s * 5.12, f * 5.81, z1 + .04), (.13, .23, .40), KIN, .02, name="yane_hafu_kin")
    # 懸魚（前の、破風の下がり飾り）
    geg = [(-.12, .02), (-.42, -.06), (-.52, -.24), (-.40, -.36), (-.26, -.30), (-.22, -.46), (-.10, -.62), (0, -.74), (.10, -.62), (.22, -.46), (.26, -.30), (.40, -.36), (.52, -.24), (.42, -.06), (.12, .02)]
    prism(geg, .09, KI_D, (0, -5.93, zz(0, 5.8) - .02), name="yane_gegyo")
    disc((0, -6.02, zz(0, 5.8) - .30), (0, -1, 0), .11, .07, KIN, "yane_gegyo_kin", 6)


def tsugiate():
    """西の屋根の、青い波板の継ぎ当て（重しのれんが）。"""
    xs = (1.65, 2.1, 3.25)
    loft([[(-x, y, zz(x, y) + TH + .13) for x in xs] + [(-x, y, zz(x, y) + TH + .16) for x in xs[::-1]] for y in (1.1, 2.9)], AQUA_D, name="yane_tsugi")
    for i in range(6):
        y = 1.22 + i * .31
        rib([(-x, y, zz(x, y) + TH + .15) for x in xs], (0, 1, 0), .08, .06, AQUA_D, "yane_tsugi")
    for y, x in ((1.45, 1.95), (2.5, 2.75)):
        box((-x, y, zz(x, y) + TH + .27), (.42, .22, .16), SABI, .015, (0, -22, 12 if y < 2 else -9), name="yane_tsugi_renga")


# ---------------------------------------------------------------- 唐破風
KW = 3.65


def und(x):
    u = abs(x) / KW
    return 4.42 + (.88 * (.5 + .5 * math.cos(math.pi * u / .68)) if u < .68 else .24 * ((u - .68) / .32) ** 2)


def karahafu():
    xs = [-KW + 2 * KW * i / 24 for i in range(25)]
    ring = lambda x, y0, y1, a, b: [(x, y0, und(x) + a), (x, y1, und(x) + a), (x, y1, und(x) + b), (x, y0, und(x) + b)]
    loft([ring(x, -6.80, -6.60, 0, .36) for x in xs], KI_D, name="yane_kara_hafu")
    loft([ring(x, -6.85, -6.62, -.03, .06) for x in xs], KI_L, name="yane_kara_fuchi")
    loft([ring(x, -6.86, -6.70, .26, .37) for x in xs], KI_M, name="yane_kara_fuchi")
    o = loft([ring(x, -6.96, -5.36, .35, .53) for x in xs], KAWARA, name="yane_kara")
    paint(o, KI_M, lambda c, n: n.z < -.3)
    for i in range(9):                                                        # 裏の桟
        x = -3.0 + .75 * i
        box((x, -5.98, und(x) + .32), (.10, 1.2, .10), KI_D, 0, name="yane_kara_san")
    for i in range(19):                                                       # 瓦の筋
        x = -3.51 + .39 * i
        a = math.degrees(math.atan2(und(x + .05) - und(x - .05), .1))
        o = rib([(0, -6.98, 0), (0, -5.37, 0)], (1, 0, 0), .09, .11, KAWARA_HI, "yane_kara_suji")
        move(o, (x, 0, und(x) + .53), (0, -a, 0))
        disc((x, -7.0, und(x) + .55), (0, -1, 0), .105, .10, KAWARA_HI, "yane_kara_maru")
    # 棟と小さな鬼瓦、兎毛通し
    loft([[(-.16, y, 5.76), (.16, y, 5.76), (.09, y, 5.98), (-.09, y, 5.98)] for y in (-6.98, -5.37)], KAWARA_HI, name="yane_kara_mune")
    prism([(-.30, 0), (-.38, .08), (-.30, .20), (-.20, .20), (-.14, .38), (0, .50), (.14, .38), (.20, .20), (.30, .20), (.38, .08), (.30, 0)], .14, KAWARA_HI, (0, -7.02, 5.80), name="yane_kara_oni")
    disc((0, -7.13, 6.03), (0, -1, 0), .10, .06, KIN, "yane_kara_kin", 7)
    prism([(-.16, .12), (-.52, .10), (-.62, -.02), (-.46, -.12), (-.28, -.08), (-.16, -.22), (0, -.34), (.16, -.22), (.28, -.08), (.46, -.12), (.62, -.02), (.52, .10), (.16, .12)], .09, KI_D, (0, -6.885, 5.30), name="yane_kara_kaza")
    disc((0, -6.99, 5.27), (0, -1, 0), .09, .06, KIN, "yane_kara_kin", 6)
    for s in (-1, 1):
        box((s * (KW + .01), -6.73, und(KW) + .17), (.10, .28, .38), KIN, .02, name="yane_kara_kin")
        # 持ち送り：虹梁から前へ伸びて、唐破風の板を受ける腕
        yz([(-5.50, 4.24), (-5.86, 4.26), (-6.22, 4.36), (-6.50, 4.46), (-6.62, 4.50), (-6.62, 4.80), (-5.50, 4.80)], .20, KI_D, s * 3.22, "yane_ude")


# ---------------------------------------------------------------- 虹梁と妻壁
def tsuma():
    # 虹梁：柱から柱へ渡る太い梁（少し上へ反る）
    n = 9
    xs = [-5.30 + 10.6 * i / (n - 1) for i in range(n)]
    top = lambda x: 4.58 + .07 * (1 - (x / 5.3) ** 2)
    loft([[(x, -5.66, 4.23), (x, -5.38, 4.23), (x, -5.38, top(x)), (x, -5.66, top(x))] for x in xs], KI_D, name="yane_koryo")
    for s in (-1, 1):
        box((s * 5.32, -5.52, 4.41), (.07, .34, .42), SHIKKUI, .015, name="yane_koryo_hana")
        box((s * 3.78, -5.52, 4.425), (.16, .33, .43), KIN, .015, name="yane_koryo_kin")
    for y, f in ((-5.34, -1), (5.34, 1)):
        xx = [4.40, 3.5, 2.1, .9]
        t = lambda x: zz(x, 5.34) + .04
        poly = [(-4.40, 4.24), (4.40, 4.24)] + [(x, t(x)) for x in xx] + [(0, t(0))] + [(-x, t(x)) for x in xx[::-1]]
        o = prism(poly, .12, SHIKKUI, (0, y, 0), name="yane_tsuma")
        paint(o, KI_D, lambda c, n, f=f: n.y * f < -.5)
        for x in (-4.28, -3.0, -1.86, 1.86, 3.0, 4.28):                       # 束と貫
            cull(box((x, y + f * .085, (4.5 + t(x)) / 2), (.16, .07, t(x) - 4.5), KI_D, 0, name="yane_tsuka"), lambda c, n: n.y * f < -.9 or abs(n.z) > .9)
        box((0, y + f * .10, 5.93), (5.3, .08, .15), KI_D, 0, name="yane_nuki")
        for s in (-1, 1):
            box((s * 3.62, y + f * .10, 5.02), (1.36, .08, .13), KI_D, 0, name="yane_nuki")
            box((s * 3.62, y + f * .075, 5.32), (.78, .04, .34), SUSU, 0, name="yane_koshi")
            for k in range(5):
                cull(box((s * 3.62 - .30 + .15 * k, y + f * .10, 5.32), (.05, .04, .36), KI_M, 0, name="yane_koshi"), lambda c, n: n.y * f < -.9 or abs(n.z) > .9)
    # 風呂場の富士の絵を、表へ持ってきて掛けてある
    y = -5.43
    box((0, y, 5.26), (3.56, .05, 1.20), SORA, 0, name="yane_fuji_sora")
    m = [(-1.74, 4.68), (1.74, 4.68), (1.20, 4.90), (.66, 5.24), (.30, 5.60), (.12, 5.63), (-.02, 5.59), (-.16, 5.64), (-.32, 5.60), (-.68, 5.24), (-1.22, 4.90)]
    prism(m, .06, AI, (0, y - .05, 0), name="yane_fuji")
    prism([(.60, 5.29), (.30, 5.60), (.12, 5.63), (-.02, 5.59), (-.16, 5.64), (-.32, 5.60), (-.62, 5.29), (-.46, 5.33), (-.38, 5.20), (-.24, 5.32), (-.10, 5.12), (.04, 5.31), (.20, 5.17), (.32, 5.33), (.46, 5.22)], .044, SHIKKUI, (0, y - .107, 0), name="yane_fuji")
    for x, z, k in ((-1.28, 5.50, 1), (1.30, 5.18, .8)):                      # 雲
        prism([(-.34 * k, 0), (.34 * k, 0), (.30 * k, .09 * k), (.14 * k, .10 * k), (.05 * k, .19 * k), (-.12 * k, .17 * k), (-.18 * k, .08 * k), (-.31 * k, .08 * k)], .04, SHIKKUI, (x, y - .04, z), name="yane_fuji_kumo")
    disc((.98, y - .055, 5.60), (0, -1, 0), .17, .05, KIN, "yane_fuji_hi", 10)


# ---------------------------------------------------------------- 湯気ぬき
def yuge():
    x, y0, y1 = 1.05, -4.85, -1.35
    for s in (-1, 1):
        for y in (y0, -3.68, -2.52, y1):
            box((s * x, y, 7.36), (.15, .15, 1.78), KI_D, 0, name="yane_yuge_hashira")
        for z, h in ((7.02, .10), (7.58, .11), (8.18, .12)):
            box((s * x, (y0 + y1) / 2, z), (.17, y1 - y0, h), KI_D, 0, name="yane_yuge_obi")
        box((s * (x - .02), (y0 + y1) / 2, 6.80), (.09, y1 - y0 - .04, .42), SHIKKUI, 0, name="yane_yuge_kabe")
        for k in range(3):                                                    # 湯気を逃がす羽板
            for a, b in ((y0, -3.68), (-3.68, -2.52), (-2.52, y1)):
                box((s * x, (a + b) / 2, 7.15 + .15 * k), (.14, b - a - .14, .035), KI_M, 0, (0, s * 32, 0), name="yane_yuge_hane")
        for a, b in ((y0, -3.68), (-3.68, -2.52), (-2.52, y1)):
            box((s * (x + .01), (a + b) / 2, 7.88), (.03, b - a - .13, .50), SHIKKUI, 0, name="akari_mado")
            for q in (1 / 3, 2 / 3):
                box((s * (x + .02), a + (b - a) * q, 7.88), (.07, .05, .50), KI_D, 0, name="yane_yuge_san")
    for f, y in ((-1, y0), (1, y1)):
        for z, h in ((7.02, .10), (7.58, .11), (8.18, .12)):
            box((0, y, z), (2 * x, .17, h), KI_D, 0, name="yane_yuge_obi")
        box((0, y, 7.28), (2 * x, .08, .56), SHIKKUI, 0, name="yane_yuge_kabe")
        box((0, y, 7.88), (2 * x - .13, .03, .50), SHIKKUI, 0, name="akari_mado")
        for k in (-.5, 0, .5):
            box((k, y + f * .01, 7.88), (.05, .07, .50), KI_D, 0, name="yane_yuge_san")
        prism([(-1.05, 8.20), (1.05, 8.20), (0, 8.62)], .08, SHIKKUI, (0, y, 0), name="yane_yuge_tsuma")
    # 小さな屋根（こちらも反らせる）
    q = [(0, 8.52), (.75, 8.24), (1.52, 8.07)]
    li = lambda y: .10 * (abs(y + 3.1) / 2.05) ** 2
    ys = (-5.15, -4.4, -3.1, -1.8, -1.05)
    for s in (-1, 1):
        o = loft([[(s * a, y, b + li(y)) for a, b in q] + [(s * a, y, b + li(y) + .11) for a, b in q[::-1]] for y in ys], KAWARA, name="yane_yuge_yane")
        paint(o, KI_M, lambda c, n: n.z < -.5)
        for i in range(9):
            y = -4.94 + .46 * i
            rib([(s * a, y, b + li(y) + .11) for a, b in ((.08, 8.49), q[1], (1.545, 8.064))], (0, 1, 0), .075, .08, KAWARA_HI, "yane_yuge_suji")
            disc((s * 1.57, y, 8.07 + li(y) + .12), (s, 0, 0), .08, .07, KAWARA_HI, "yane_yuge_maru", 6)
    for f, y in ((-1, -5.17), (1, -1.03)):
        loft([[(a, y - .05, lerp(q, a) + .10 - .08), (a, y + .05, lerp(q, a) + .10 - .08), (a, y + .05, lerp(q, a) + .27), (a, y - .05, lerp(q, a) + .27)] for a in (-1.58, -.75, 0, .75, 1.58)], KI_D, name="yane_yuge_hafu")
    loft([[(-.14, y, 8.56 + li(y)), (.14, y, 8.56 + li(y)), (.09, y, 8.76 + li(y)), (-.09, y, 8.76 + li(y))] for y in (-5.24, -4.2, -3.1, -2, -.96)], KAWARA_HI, name="yane_yuge_mune")


# ---------------------------------------------------------------- 下屋（ぐるりの軒）
W0, XR, FR, BR = 4.30, 1.08, .90, .78                                         # 壁の x、軒の出（わき・前・裏）


def sh(f, l):
    return 4.75 + f * (l - .50)                                               # f 0 壁ぎわ → 1 軒先、l すみの反り上がり


def ls(y):
    return .24 * max(0, (-y - 3.0) / 3.3) ** 2 + .24 * max(0, (y - 3.0) / 3.18) ** 2


def lx(x, x0):
    return .24 * max(0, (abs(x) - x0) / (5.38 - x0)) ** 2


def geya():
    st = [(-5.40, -6.30), (-4.9, -5.45), (-4.2, -4.4), (-3.2, -3.2), (0, 0), (3.2, 3.2), (4.2, 4.4), (4.9, 5.4), (5.40, 6.18)]
    for s in (-1, 1):
        o = loft([[(s * W0, a, sh(0, 0)), (s * (W0 + XR), b, sh(1, ls(b))), (s * (W0 + XR), b, sh(1, ls(b)) + .11), (s * W0, a, sh(0, 0) + .11)] for a, b in st], KAWARA, name="hisashi_geya")
        paint(o, KI_M, lambda c, n: n.z < -.5)
        e = W0 + XR
        loft([[(s * (e - .05), b, sh(1, ls(b)) - .07), (s * (e + .02), b, sh(1, ls(b)) - .07), (s * (e + .02), b, sh(1, ls(b)) + .08), (s * (e - .05), b, sh(1, ls(b)) + .08)] for _, b in st], KI_D, name="hisashi_hana")
        n = 27
        for i in range(n):
            y = -6.10 + 12.08 / (n - 1) * i + R.uniform(-.02, .02)
            f0 = max(.04, (-5.40 - y) / FR + .03, (y - 5.40) / BR + .03)
            l = ls(y)
            m = TETSU if R.random() < .06 else KAWARA_HI
            rib([(s * (W0 + XR * f), y, sh(f, l * f) + .11) for f in (f0, 1.04)], (0, 1, 0), .085, .095, m, "hisashi_suji")
            if R.random() > .05:
                disc((s * (e + .07), y, sh(1, l) + .13), (s, 0, -.1), .09, .08, KAWARA_HI, "hisashi_maru")
            if i % 1 == 0 and abs(y) < 5.45:                                  # 垂木の端
                yt = y + .22
                x1 = 5.30 + R.uniform(-.03, .03)
                if yt < 5.4:
                    f1 = (x1 - W0) / XR
                    cull(bar((s * 4.36, yt, sh(.055, 0) - .038), (s * x1, yt, sh(f1, ls(yt) * f1) - .038), .09, .10, KI_D, "hisashi_taruki"), lambda c, n: n.z > .7 or n.x * s < -.8)
        # 隅棟
        for y1, r in ((-6.30, FR), (6.18, BR)):
            g = -1 if y1 < 0 else 1
            d = V((s * XR, g * r, 0)).normalized()
            pts = [V((s * (W0 + XR * f), g * (5.40 + r * f), sh(f, .24 * f) + .13)) for f in (0, .5, 1.03)]
            rib(pts, V((0, 0, 1)).cross(d), .13, .17, KAWARA_HI, "hisashi_sumi")
            disc(pts[2] + d * .06 + V((0, 0, .06)), d, .125, .10, KAWARA_HI, "hisashi_sumi", 8)
        # 正面の角の返し（ここは舞台に影を落とさないよう yane_）
        xa = 3.46
        st2 = [xa, 4.1, 4.75, 5.38]
        wx = lambda x: min(x, xa + (x - xa) * (W0 - xa) / (5.38 - xa))
        o = loft([[(s * wx(x), -5.40, sh(0, 0)), (s * x, -6.30, sh(1, lx(x, xa))), (s * x, -6.30, sh(1, lx(x, xa)) + .11), (s * wx(x), -5.40, sh(0, 0) + .11)] for x in st2], KAWARA, name="yane_kaeshi")
        paint(o, KI_M, lambda c, n: n.z < -.5)
        loft([[(s * x, -6.25, sh(1, lx(x, xa)) - .045), (s * x, -6.32, sh(1, lx(x, xa)) - .045), (s * x, -6.32, sh(1, lx(x, xa)) + .08), (s * x, -6.25, sh(1, lx(x, xa)) + .08)] for x in st2], KI_D, name="yane_kaeshi_hana")
        for x in (3.86, 4.30, 4.74, 5.18):
            f0 = max(.04, (x - W0) / XR + .03)
            rib([(s * x, -5.40 - FR * f, sh(f, lx(x, xa) * f) + .11) for f in (f0, 1.04)], (1, 0, 0), .085, .095, KAWARA_HI, "yane_kaeshi_suji")
            disc((s * x, -6.37, sh(1, lx(x, xa)) + .13), (0, -1, -.1), .09, .08, KAWARA_HI, "yane_kaeshi_maru")
            f1 = max(0, (x - .2 - W0) / XR)
            if x < 4.7:
                bar((s * (x + .22), -5.45 - FR * max(0, (x + .22 - W0) / XR), sh(max(0, (x + .22 - W0) / XR), 0) - .035), (s * (x + .22), -6.22, sh(.92, lx(x + .22, xa) * .92) - .035), .09, .10, KI_D, "yane_kaeshi_taruki")
    # 裏
    st3 = [-5.38, -4.3, -3.0, 0, 3.0, 4.3, 5.38]
    wx = lambda x: x * W0 / 5.38
    o = loft([[(wx(x), 5.40, sh(0, 0)), (x, 6.18, sh(1, lx(x, 2.6))), (x, 6.18, sh(1, lx(x, 2.6)) + .11), (wx(x), 5.40, sh(0, 0) + .11)] for x in st3], KAWARA, name="hisashi_ura")
    paint(o, KI_M, lambda c, n: n.z < -.5)
    loft([[(x, 6.13, sh(1, lx(x, 2.6)) - .07), (x, 6.20, sh(1, lx(x, 2.6)) - .07), (x, 6.20, sh(1, lx(x, 2.6)) + .08), (x, 6.13, sh(1, lx(x, 2.6)) + .08)] for x in st3], KI_D, name="hisashi_ura_hana")
    for i in range(23):
        x = -5.06 + .46 * i
        f0 = max(.04, (abs(x) - W0) / XR + .03)
        rib([(x, 5.40 + BR * f, sh(f, lx(x, 2.6) * f) + .11) for f in (f0, 1.04)], (1, 0, 0), .085, .095, KAWARA_HI, "hisashi_ura_suji")
        if i % 2 == 0:
            bar((x, 5.42, sh(.02, 0) - .038), (x, 6.10, sh(.9, lx(x, 2.6) * .9) - .038), .09, .10, KI_D, "hisashi_ura_taruki")
    # 向拝の柱
    for s in (-1, 1):
        x, y = s * 5.16, -6.08
        box((x, y, .07), (.36, .36, .14), SHIK_OLD, .03, name="hashira")
        box((x, y, 2.12), (.20, .20, 4.02), KI_D, .02, name="hashira")
        box((x, y, 1.0), (.23, .23, .07), KIN, .01, name="hashira")
        box((x - s * .10, y, 4.18), (.56, .17, .15), KI_D, .03, name="hashira")
        box((x, y + .05, 4.28), (.17, .50, .12), KI_D, .03, name="hashira")
        box((s * 4.285, -5.40, 2.12), (.06, .27, 4.24), KI_D, 0, name="hashira")   # 口のわきの板
        # 虹梁を受ける親柱
        box((s * 4.37, -5.52, 2.13), (.22, .24, 4.26), KI_D, .02, name="hashira")


# ---------------------------------------------------------------- 小屋組み（中から見上げる所）
def koyagumi():
    for y in (-.2, 2.5):
        n = 7
        xs = [-4.32 + 8.64 * i / (n - 1) for i in range(n)]
        arc = lambda x: 5.02 + .16 * (1 - (x / 4.32) ** 2)
        loft([[(x, y + a, arc(x) + b) for a, b in ((-.11, 0), (.11, 0), (.13, .14), (.08, .27), (-.08, .27), (-.13, .14))] for x in xs], KI_D, name="yane_hari")
        for x in (-2.1, 0, 2.1):
            z0 = arc(x) + .22
            box((x, y, (z0 + zz(x, y)) / 2), (.14, .14, zz(x, y) - z0 + .04), KI_D, 0, name="yane_koyazuka")
    for x in (-3.5, -2.1, 2.1, 3.5):
        o = loft([[(x + a, y, zz(x, y) + b) for a, b in ((-.07, -.13), (.07, -.13), (.07, .06), (-.07, .06))] for y in (-5.30, -3.9, -2.4, 2.4, 3.9, 5.30)], KI_D, name="yane_moya")
    loft([[(a, y, zz(0, y) + b) for a, b in ((-.08, -.20), (.08, -.20), (.08, .02), (-.08, .02))] for y in (-1.38, 2.4, 3.9, 5.30)], KI_D, name="yane_munagi")


# ---------------------------------------------------------------- わきと裏の壁
def frusta(items, m, name):
    """タイル。items は (左下の点, 横の向き, 縦の向き, 横, 縦, 厚み)。裏の面は作らない。"""
    f = []
    for o, u, v, a, b, t in items:
        o, u, v = V(o), V(u), V(v)
        n = u.cross(v)
        g = .012
        q = [o, o + u * a, o + u * a + v * b, o + v * b]
        r = [o + (u + v) * g + n * t, o + u * (a - g) + v * g + n * t, o + u * (a - g) + v * (b - g) + n * t, o + u * g + v * (b - g) + n * t]
        f.append(r)
        f += [[q[i], q[(i + 1) % 4], r[(i + 1) % 4], r[i]] for i in range(4)]
    return quads(f, m, name)


def tiles():
    pile = {"tile_aqua": [], "tile_aqua_d": [], "shikkui": []}
    a, b, gap = .49, .255, .016

    def band(start, u, length, skip):
        u = V(u)
        for r in range(4):
            x = 0
            w = a * (.5 if r % 2 else 1)
            while x < length - .06:
                w2 = min(w, length - x)
                c = V(start) + u * (x + w2 / 2) + V((0, 0, .02 + (r + .5) * b))
                if not skip(c):
                    k = R.random()
                    pile["tile_aqua" if k < .72 else "tile_aqua_d" if k < .95 else "shikkui"].append((V(start) + u * (x + gap / 2) + V((0, 0, .02 + r * b + gap / 2)), u, (0, 0, 1), w2 - gap, b - gap, .035))
                x += w2
                w = a
    hole = lambda c: abs(c.y + 1.02) < .3 and abs(c.z - .40) < .14 or abs(c.y - 2.3) < .26 and .5 < c.z < .7
    band((W0 + .03, -5.40, 0), (0, 1, 0), 10.80, hole)
    band((-W0 - .03, 5.40, 0), (0, -1, 0), 10.80, lambda c: -.80 < c.y < .70 or abs(c.y - 4.1) < .25 and c.z < .27)
    band((W0 + .03, 5.40, 0), (-1, 0, 0), 2 * W0 + .06, lambda c: -3.6 < c.x < -1.1)
    for k, v in pile.items():
        frusta(v, MATS[k], "tile")


def kabe():
    for s in (-1, 1):
        x = s * (W0 + .0)
        if s > 0:                                                             # 東：中身の窓の所を開ける
            for (y0, y1, z0, z1) in ((-5.40, .26, 0, 4.24), (3.74, 5.40, 0, 4.24), (.26, 3.74, 0, 2.26), (.26, 3.74, 3.48, 4.24)):
                box((x, (y0 + y1) / 2, (z0 + z1) / 2), (.06, y1 - y0, z1 - z0), SHIKKUI, 0, name="kabe")
        else:
            box((x, 0, 2.12), (.06, 10.80, 4.24), SHIKKUI, 0, name="kabe")
        # 腰の見切り、貫、軒桁
        for (y0, y1) in ((-5.43, 5.43),) if s > 0 else ((-5.43, -.90), (.80, 5.43)):
            box((s * 4.37, (y0 + y1) / 2, 1.10), (.12, y1 - y0, .11), KI_D, .02, name="kabe_ki")
        for (y0, y1) in ((-5.40, .18), (3.82, 5.40)) if s > 0 else ((-5.40, -.90), (.80, 5.40)):
            box((s * 4.36, (y0 + y1) / 2, 2.20), (.08, y1 - y0, .12), KI_D, 0, name="kabe_ki")
        box((s * 4.39, 0, 4.14), (.16, 10.86, .22), KI_D, 0, name="kabe_ki")
        for y in (-3.35, -1.40, .18, 3.82, 5.30) if s > 0 else (-3.35, 3.05, 5.30):
            cull(box((s * 4.385, y, 2.60), (.13, .17, 2.98), KI_D, 0, name="kabe_ki"), lambda c, n: n.x * s < -.9 or abs(n.z) > .9)
        # 欄間の壁（軒の下から大屋根の裏まで）
        ys = (-5.385, -4.4, -3.4, 0, 3.4, 4.4, 5.385)
        loft([[(s * 4.27, y, 4.22), (s * 4.36, y, 4.22), (s * 4.36, y, zz(4.36, y) + .04), (s * 4.27, y, zz(4.27, y) + .04)] for y in ys], KI_D, name="yane_ranma")
        for k in range(17):
            y = -5.2 + .65 * k
            if min(abs(y - q) for q in (-3.6, -1.2, 1.2, 3.6)) > .5:
                cull(box((s * 4.375, y, 5.10), (.05, .07, .72), KI_M, 0, name="yane_ranma_buchi"), lambda c, n: n.x * s < -.9 or abs(n.z) > .9)
        for y in (-3.6, -1.2, 1.2, 3.6):                                      # 高窓
            uchi = lambda c, n, s=s: n.x * s < -.9
            cull(box((s * 4.375, y, 5.16), (.05, 1.02, .50), KI_M, 0, name="yane_takamado"), uchi)
            cull(box((s * 4.395, y, 5.16), (.05, .90, .38), SHIKKUI, 0, name="yane_takamado"), uchi)
            for q in (-.15, .15):
                cull(box((s * 4.41, y + q, 5.16), (.05, .045, .38), KI_D, 0, name="yane_takamado"), lambda c, n, s=s: n.x * s < -.9 or abs(n.z) > .9)
    # 裏
    box((0, 5.34, 2.12), (8.70, .12, 4.24), SHIKKUI, 0, name="kabe")
    box((0, 5.44, 1.10), (8.86, .12, .11), KI_D, .02, name="kabe_ki")
    box((0, 5.43, 2.20), (8.70, .08, .12), KI_D, 0, name="kabe_ki")
    box((0, 5.45, 4.14), (8.90, .14, .22), KI_D, 0, name="kabe_ki")
    for x in (-4.30, -2.2, 0, 2.2, 4.30):
        cull(box((x, 5.45, 2.60), (.17, .13, 2.98), KI_D, 0, name="kabe_ki"), lambda c, n: n.y < -.9 or abs(n.z) > .9)


# ---------------------------------------------------------------- 東（日の当たる横）
def higashi():
    # 塗り直しの跡
    for pts, y, z in (([(-.62, -.30), (.35, -.42), (.60, .05), (.22, .46), (-.48, .34)], -4.35, 3.15), ([(-.40, -.36), (.42, -.28), (.52, .30), (-.10, .42), (-.52, .10)], 4.55, 3.0)):
        yz([(y + a, z + b) for a, b in pts], .05, SHIK_OLD, 4.318, "kabe_nurinaoshi")
    # 窓の飾り：敷居・鴨居・縦の格子・小さな庇
    box((4.40, 2.0, 2.18), (.22, 3.80, .13), KI_D, .02, name="mado_waku")
    box((4.39, 2.0, 3.55), (.18, 3.80, .13), KI_D, .02, name="mado_waku")
    for i in range(12):
        if i != 7:                                                            # 1本だけ抜け落ちている
            box((4.40, .42 + .287 * i, 2.87), (.05, .05, 1.26), KI_M, 0, name="mado_koshi")
    box((4.40, 2.0, 3.30), (.035, 3.50, .05), KI_M, 0, name="mado_koshi")
    o = loft([[(4.30, y, 3.92), (4.86, y, 3.70), (4.86, y, 3.77), (4.30, y, 4.00)] for y in (.02, 3.98)], KAWARA, name="mado_hisashi")
    paint(o, KI_M, lambda c, n: n.z < -.5)
    for i in range(9):
        y = .16 + .46 * i
        rib([(4.42, y, 3.945), (4.89, y, 3.765)], (0, 1, 0), .075, .08, KAWARA_HI, "mado_hisashi_suji")
    for y in (.18, 1.37, 2.63, 3.82):
        bar((4.34, y, 3.44), (4.80, y, 3.71), .07, .08, KI_D, "mado_ude")
    # 桶のピラミッド
    oke = [(.155, 0), (.200, .200), (.232, .205), (.232, .240), (.196, .240), (.140, .040)]
    k = 0
    for row in range(4):
        for i in range(4 - row):
            y = -4.70 + .475 * (i + row / 2) + R.uniform(-.012, .012)
            k += 1
            m = AKA if k == 6 else KI_L if k == 9 else KIN
            lathe(oke, m, 9, (4.74 + R.uniform(-.015, .015), y, .003 + .235 * row), (0, 0, R.uniform(0, 40)), name="oke")
    for x, y, r in ((5.12, -2.95, 30), (5.06, -2.45, -60)):                   # 転がった2つ
        oku(lathe(oke, KIN, 9, (x, y, .222), (90 - 12.6, 0, r), name="oke"))
    # 室外機と管
    box((4.60, -1.80, .62), (.34, .86, .66), SHIKKUI, .03, name="shitsugaiki")
    disc((4.79, -1.90, .62), (1, 0, 0), .25, .04, SUSU, "shitsugaiki", 10)
    for a in (0, 60, 120):
        box((4.795, -1.90, .62), (.02, .50, .025), SHIK_OLD, 0, (a, 0, 0), name="shitsugaiki")
    for y in (-2.08, -1.52):
        box((4.60, y, .15), (.36, .10, .30), SHIK_OLD, .015, name="shitsugaiki")
    tube([(4.50, -1.40, .75), (4.50, -1.22, .80), (4.46, -1.22, 1.2), (4.46, -1.22, 2.95), (4.30, -1.22, 3.05)], .055, SHIK_OLD, 6, "shitsugaiki")
    for z in (1.6, 2.5):
        box((4.44, -1.22, z), (.16, .16, .05), TETSU, 0, name="shitsugaiki")
    # 絵看板：映画のカメラ
    with group((4.425, -2.42, 1.86), (0, 0, 90)):
        box((0, 0, 0), (1.12, .07, 1.06), KI_M, .015, name="kanban")
        box((0, -.035, 0), (.98, .05, .92), KIN, 0, name="kanban")
        box((-.06, -.07, -.12), (.46, .05, .30), SUSU, 0, name="kanban")
        prism([(.17, -.17), (.34, -.25), (.34, .02), (.17, -.07)], .05, SUSU, (0, -.07, 0), name="kanban")
        for x, r in ((-.17, .13), (.09, .11)):
            disc((x, -.095, .03 + r), (0, -1, 0), r, .05, SUSU, "kanban", 8)
            disc((x, -.110, .03 + r), (0, -1, 0), r * .35, .03, KIN, "kanban", 6)
        for a, x in ((22, .12), (-22, -.22)):
            box((x, -.07, -.33), (.045, .05, .20), SUSU, 0, (0, -a, 0), name="kanban")
    # 湯の蛇口から、延長コード
    for y, c in ((2.95, AKA), (2.30, AI)):
        disc((4.385, y, .74), (1, 0, 0), .085, .06, KIN, "jaguchi", 7)
        tube([(4.37, y, .74), (4.52, y, .75), (4.55, y, .66)], [.035, .035, .042], KIN, 6, "jaguchi")
        tube([(4.47, y, .76), (4.47, y, .84)], .02, KIN, 5, "jaguchi")
        box((4.47, y, .86), (.05, .15, .045), c, .01, name="jaguchi")
    soft(tube(curve([(4.55, 2.30, .68), (4.56, 2.30, .45), (4.62, 2.22, .12), (4.80, 1.95, .026), (5.05, 1.55, .026), (4.90, 1.15, .026), (4.62, 1.02, .026)], 3), .022, AKA, 5, "jaguchi_cord"))
    box((4.62, .84, .04), (.13, .40, .08), SHIKKUI, .015, name="jaguchi_tap")
    for i in range(3):
        box((4.62, .72 + .12 * i, .082), (.06, .06, .012), SUSU, 0, name="jaguchi_tap")
    # 雨どい（四隅）
    for s in (-1, 1):
        for g, y in ((-1, -5.12), (1, 5.10)):
            z = 4.30 + ls(y)
            tube([(s * 5.26, y, z - .06), (s * 5.22, y, z - .22), (s * 4.53, y, 3.90), (s * 4.53, y, .22), (s * 4.72, y, .08)], .055, TETSU, 6, "toi")
            box((s * 5.25, y, z - .06), (.20, .22, .16), TETSU, .02, taper=(1.1, 1.1), name="toi")
            for z1 in (1.35, 2.9):
                box((s * 4.47, y, z1), (.20, .15, .05), TETSU, 0, name="toi")


# ---------------------------------------------------------------- 西（影になる横）
def nishi():
    for pts, y, z in (([(-.62, -.30), (.35, -.42), (.60, .05), (.22, .46), (-.48, .34)], -2.2, 1.72), ([(-.62, -.36), (.52, -.30), (.70, .22), (.10, .50), (-.52, .24)], 4.15, 3.2)):
        yz([(y + a, z + b) for a, b in pts], .05, SHIK_OLD, -4.318, "kabe_nurinaoshi")
    # ふさいだ引き戸
    x = -4.36
    for y in (-.87, .77):
        box((-4.40, y, 2.10), (.15, .17, 4.18), KI_D, 0, name="to_waku")
    box((-4.41, -.05, 2.24), (.17, 1.60, .15), KI_D, 0, name="to_waku")
    box((-4.44, -.05, .06), (.34, 1.90, .12), SHIK_OLD, .02, name="to_waku")
    for y, d in ((-.44, 0), (.34, -.045)):
        box((x + d, y, 1.14), (.05, .80, 2.08), KI_M, 0, name="to")
        for z in (.55, 1.12, 1.90):
            box((x - .03 + d, y, z), (.05, .78, .08), KI_D, 0, name="to")
        for q in (-.38, .38):
            box((x - .03 + d, y + q, 1.14), (.05, .07, 2.08), KI_D, 0, name="to")
        for q in (-.12, .13):
            box((x - .03 + d, y + q, 1.51), (.05, .04, .74), KI_D, 0, name="to")
        box((x - .012 + d, y, 1.51), (.05, .72, .72), SHIK_OLD, 0, name="to")
    for a, z in ((26, 1.28), (-19, 1.02)):
        box((x - .125, -.05, z), (.045, 1.72, .17), KI_L, 0, (a, 0, 0), name="to_ita")
        for q in (-.72, .72):
            c, sn = math.cos(math.radians(a)), math.sin(math.radians(a))
            disc((x - .165, -.05 + q * c, z + q * sn), (-1, 0, 0), .025, .03, TETSU, "to_ita", 5)
    # 小さな庇
    o = loft([[(-4.30, y, 2.92), (-5.08, y, 2.58), (-5.08, y, 2.66), (-4.30, y, 3.01)] for y in (-1.10, 1.0)], KAWARA, name="to_hisashi")
    paint(o, KI_M, lambda c, n: n.z < -.5)
    for i in range(5):
        y = -.97 + .46 * i
        rib([(-4.42, y, 2.945), (-5.11, y, 2.645)], (0, 1, 0), .075, .085, KAWARA_HI, "to_hisashi_suji")
        disc((-5.15, y, 2.67), (-1, 0, 0), .08, .07, KAWARA_HI, "to_hisashi_suji", 6)
    for y in (-.87, .77):
        yz([(-4.42, 2.33), (-4.42, 2.88), (-5.02, 2.62), (-5.02, 2.52), (-4.60, 2.40)], .09, KI_D, 0, "to_ude")
        move(bpy.context.scene.collection.objects[-1], (0, y, 0), (0, 0, -90))
    # 「本番中」の赤い灯
    disc((-4.44, -.05, 3.42), (-1, 0, 0), .18, .12, TETSU, "honban", 8)
    ball((-4.49, -.05, 3.42), .125, LAMP, 1, name="honban_hi")
    for a in range(3):
        t = [(-4.49 - .15 * math.cos(q), -.05 + .15 * math.sin(q) * math.cos(math.radians(60 * a)), 3.42 + .15 * math.sin(q) * math.sin(math.radians(60 * a))) for q in (-1.95, -1.1, 0, 1.1, 1.95)]
        tube(t, .012, TETSU, 3, "honban")
    # 縁台：牛乳瓶の箱・うちわ
    for i in range(4):
        box((-5.06 + .155 * i, -3.1, .42), (.135, 1.62 + R.uniform(-.03, .03), .045), KI_L, 0, name="endai")
    for y in (-3.72, -2.48):
        box((-4.83, y, .36), (.60, .08, .08), KI_M, 0, name="endai")
        for a in (-5.04, -4.62):
            box((a, y, .17), (.08, .08, .34), KI_M, 0, name="endai")
    for a in (-5.04, -4.62):
        box((a, -3.1, .16), (.05, 1.24, .06), KI_M, 0, name="endai")
    cr = box((-4.82, -3.52, .56), (.42, .56, .24), AQUA_D, .012, name="gyunyu")
    cut(cr, box((-4.82, -3.52, .62), (.36, .50, .24), SUSU, 0))
    for i in range(6):
        c = (-4.92 + .19 * (i % 2), -3.68 + .165 * (i // 2), .495)
        if i != 3:
            lathe([(.055, 0), (.058, .17), (.032, .23), (.036, .27)], SHIKKUI, 7, c, name="gyunyu_bin")
            lathe([(.040, .262), (.034, .292)], AI if i % 2 else AKA, 6, c, name="gyunyu_bin")
    lathe([(.055, 0), (.058, .17), (.032, .23), (.036, .27)], SHIKKUI, 7, (-4.95, -2.95, .4425), name="gyunyu_bin")
    with group((-4.80, -2.60, .4425), (0, 0, 35)):                            # うちわ
        lathe([(.16, 0), (.16, .018)], AKA, 9, (0, 0, 0), name="uchiwa")
        lathe([(.07, .016), (.07, .026)], SHIKKUI, 7, (0, 0, 0), name="uchiwa")
        box((0, -.24, .010), (.03, .22, .018), KI_M, 0, name="uchiwa")
    hoshimono()


def hoshimono():
    """物干し：手ぬぐいと、騎士のマントと、怪獣の着ぐるみ。"""
    X = -5.03
    for y in (1.35, 4.25):
        box((X, y, .06), (.34, .34, .12), SHIK_OLD, .03, name="hoshi_dai")
        tube([(X, y, .06), (X, y, 2.18)], .045, KI_M, 6, "hoshi_dai")
        bar((X, y - .13, 2.13), (X, y + .13, 2.13), .06, .06, KI_M, "hoshi_dai")
    tube([(X, 1.12, 2.19), (X, 4.48, 2.19)], .032, KI_L, 6, "hoshi_sao")

    def nuno(y, w, h, m, a, flare=0, n=3):
        """竿に掛けた布。すそを少し波打たせる。"""
        r = []
        for z, k in ((0, 0), (-h * .5, .5), (-h, 1)):
            row = []
            for i in range(n + 1):
                u = i / n - .5
                row.append(V((X + (.028 if i % 2 else -.028) * (.4 + k) + a * k * .1, y + u * (w + flare * k) + a * k * .06, 2.215 + z)))
            r.append([p + V((-.012, 0, 0)) for p in row] + [p + V((.012, 0, 0)) for p in row[::-1]])
        loft(r, m, name="hoshi_nuno")

    y = 1.58
    for m, h in ((AKA, .70), (SHIKKUI, .78), (AI, .64)):
        nuno(y, .27, h * R.uniform(.92, 1.08), m, R.uniform(-.6, .6), 0, 2)
        y += .32
    nuno(2.86, .56, 1.42, AKA, .2, .42, 6)                                    # マント
    for q in (-.24, .24):
        disc((X - .065, 2.86 + q, 2.12), (-1, 0, 0), .06, .06, KIN, "hoshi_nuno", 6)
    # 怪獣の着ぐるみ（肩で吊られて、くたっとしている）
    with group((X - .02, 3.72, 0), (0, 0, -90)):
        ring = lambda z, a, b, dy: [(a * math.cos(2 * math.pi * (i + .5) / 8), dy + b * math.sin(2 * math.pi * (i + .5) / 8), z) for i in range(8)]
        loft([ring(1.02, .20, .14, 0), ring(1.16, .32, .20, -.01), ring(1.42, .33, .21, -.02), ring(1.72, .27, .15, 0), ring(1.96, .20, .10, 0), ring(2.17, .07, .07, 0)], AQUA_D, name="kaiju")
        prism([(-.17, 1.14), (.17, 1.14), (.21, 1.42), (.14, 1.70), (-.14, 1.70), (-.21, 1.42)], .06, SHIK_OLD, (0, -.205, 0), name="kaiju_hara")
        for s in (-1, 1):
            tube([(s * .16, 0, 1.12), (s * .18, .01, .86), (s * .17, -.02, .68)], [.12, .10, .11], AQUA_D, 6, "kaiju")
            box((s * .17, -.09, .62), (.20, .32, .13), AQUA_D, .03, name="kaiju")
            for q in (-.06, 0, .06):
                box((s * .17 + q, -.27, .59), (.04, .06, .05), KIN, 0, name="kaiju")
            tube([(s * .20, 0, 1.92), (s * .33, -.02, 1.72), (s * .35, -.05, 1.46)], [.085, .08, .07], AQUA_D, 6, "kaiju")
        # 頭は前へ、がくっと垂れている
        with group((0, -.20, 1.93), (28, 0, 8)):
            box((0, 0, 0), (.38, .30, .27), AQUA_D, .06, name="kaiju")
            box((0, -.20, -.05), (.32, .24, .16), AQUA_D, .04, name="kaiju")
            box((0, -.215, -.115), (.26, .20, .05), SUSU, 0, name="kaiju")
            for s in (-1, 1):
                disc((s * .11, -.165, .085), (s * .25, -1, .2), .065, .06, SHIKKUI, "kaiju", 7)
                disc((s * .11, -.176, .070), (s * .25, -1, .2), .028, .02, SUSU, "kaiju", 5)
                prism([(-.03, 0), (.03, 0), (0, -.07)], .03, SHIKKUI, (s * .08, -.318, -.09), name="kaiju")
        for z, h in ((2.10, .13), (1.88, .16), (1.62, .18), (1.36, .16)):
            yz([(.06, z - h / 2), (.06, z + h / 2), (.29, z + h * .35)], .05, KIN, 0, "kaiju")
        tube(curve([(0, .10, 1.20), (.02, .30, .82), (.12, .36, .34), (.34, .30, .10), (.62, .22, .055)], 2), [.13, .125, .115, .105, .095, .085, .07, .055, .035], AQUA_D, 6, "kaiju")


# ---------------------------------------------------------------- 正面の左：下足箱と傘立て
def getabako():
    x0, x1, y0, y1 = -5.34, -4.27, -5.92, -5.46
    zt = 2.16
    box(((x0 + x1) / 2, y1 - .02, zt / 2), (x1 - x0, .04, zt), KI_D, 0, name="geta")
    box(((x0 + x1) / 2, (y0 + y1) / 2, .07), (x1 - x0, y1 - y0, .14), KI_D, 0, name="geta")
    n, m = 4, 6
    w, h = (x1 - x0) / n, (zt - .14) / m
    for i in range(n + 1):
        box((x0 + w * i, (y0 + y1) / 2, zt / 2 + .07), (.045, y1 - y0, zt - .14), KI_D, 0, name="geta")
    for j in range(m + 1):
        box(((x0 + x1) / 2, (y0 + y1) / 2 + .005, .14 + h * j), (x1 - x0, y1 - y0 - .01, .04), KI_D, 0, name="geta")
    box(((x0 + x1) / 2, (y0 + y1) / 2 - .02, zt + .06), (x1 - x0 + .12, y1 - y0 + .14, .08), KI_M, .02, name="geta")
    aki = {(1, 3): "kutsu", (2, 4): "katsura", (3, 2): "okan"}
    for i in range(n):
        for j in range(m):
            c = (x0 + w * (i + .5), .14 + h * (j + .5))
            if (i, j) in aki:
                k = aki[i, j]
                box((x0 + w * i + .045, y0 - .085, c[1]), (.025, .20, h - .06), KI_L, 0, (0, 0, 18), name="geta_fuda")
                if k == "kutsu":
                    for q in (-.055, .055):
                        box((c[0] + q, y0 + .10, c[1] - h / 2 + .050), (.075, .22, .07), AKA, .015, name="geta_naka")
                elif k == "katsura":
                    ball((c[0], y0 + .13, c[1] - .035), .125, SUSU, 1, (.9, 1, 1), name="geta_naka")
                    box((c[0], y0 + .10, c[1] + .085), (.05, .15, .05), SUSU, .01, name="geta_naka")
                else:
                    lathe([(.075, 0), (.095, .10)], KIN, 7, (c[0], y0 + .11, c[1] - h / 2 + .015), name="geta_naka")
                    for q in range(5):
                        a = 2 * math.pi * q / 5
                        box((c[0] + .085 * math.cos(a), y0 + .11 + .085 * math.sin(a), c[1] - h / 2 + .13), (.035, .035, .07), KIN, 0, taper=(.1, .1), name="geta_naka")
            else:
                box((c[0], y0 + .025, c[1]), (w - .040, .035, h - .034), KI_M, 0, name="geta_to")
                box((c[0] + .06, y0 - .008, c[1] + .06), (.055, .035, .10), KI_L, 0, name="geta_fuda")
    # 傘立て：小道具の剣
    x, y = -4.80, -6.28
    lathe([(.17, 0), (.20, .52), (.175, .52), (.15, .06)], AQUA_D, 9, (x, y, 0), name="kasa")
    for a, b, r, m, l in ((-13, 9, 0, SHIKKUI, 1.15), (10, 13, 50, SHIKKUI, 1.0), (6, -16, 110, KAWARA_HI, 1.2)):
        with group((x, y, .052), (a, b, r)):
            box((0, 0, l * .45), (.09, .03, l * .9), m, 0, name="kasa_ken")
            box((0, 0, l * .9), (.30, .06, .06), KIN, .01, name="kasa_ken")
            box((0, 0, l * .9 + .12), (.05, .045, .20), AKA, 0, name="kasa_ken")
            ball((0, 0, l * .9 + .24), .045, KIN, 1, name="kasa_ken")


def noren():
    """左右にしばった、のれん。"""
    for s in (-1, 1):
        cx, cy = s * 4.60, -5.80
        r = []
        n = 12
        up = .28 if s > 0 else 0                                              # 右は監督の頭に当たるので、高くしばってある
        for z, a, b, dx in ((4.40, .34, .13, 0), (4.05 + up * .3, .33, .14, 0), (3.62 + up * .7, .24, .13, .01), (3.24 + up, .12, .10, .03), (3.14 + up, .11, .10, .03), (2.92 + up, .19, .13, .02), (2.62 + up, .25, .14, .0)):
            r.append([(cx + s * dx + a * (1 + .16 * (-1) ** i) * math.cos(2 * math.pi * i / n), cy + b * (1 + .22 * (-1) ** i) * math.sin(2 * math.pi * i / n), z + (0 if z > 2.7 + up else .05 * (i % 3 - 1))) for i in range(n)])
        loft(r, AI, name="noren")
        lathe([(.145, 0), (.155, .05), (.145, .10)], KI_L, 8, (cx + s * .03, cy, 3.14 + up), name="noren_himo")
        for q, l in ((-.06, .34), (.06, .26)):
            bar((cx + s * .03 + q, cy - .14, 3.18 + up), (cx + s * .03 + q * 1.8, cy - .17, 3.18 + up - l), .045, .03, KI_L, "noren_himo")


# ---------------------------------------------------------------- 正面の右：番台の監督席（見せ場）
def furoisu(x, y, z, r, m=KIN, rot=(0, 0, 0)):
    """風呂いす。"""
    with group((x, y, z), rot):
        with group((0, 0, 0), (0, 0, r)):
            o = lathe([(.200, 0), (.194, .085), (.185, .22), (.165, .28)], m, 8, name="furoisu")
            paint(o, KI_M, lambda c, n: c.z < .08 and abs(n.z) < .5 and min(abs(n.x), abs(n.y)) < .2)     # 足のすき間
            box((0, 0, .278), (.15, .045, .02), SUSU, 0, name="furoisu")


def bandai():
    cx, cy = 4.66, -5.90
    # 台：框組みの箱
    box((cx, cy, .60), (.68, .88, 1.20), KI_M, 0, name="bandai")
    box((cx, cy, .06), (.76, .96, .12), KI_D, .02, name="bandai")
    for z in (.20, 1.12):
        box((cx, cy, z), (.73, .93, .14), KI_D, 0, name="bandai")
    for x in (-1, 0, 1):
        box((cx + .33 * x, cy - .45, .66), (.08, .05, .80), KI_D, 0, name="bandai")
        box((cx + .35, cy + .42 * x, .66), (.05, .08, .80), KI_D, 0, name="bandai")
    box((cx, cy, 1.25), (.84, 1.04, .09), KI_L, .02, name="bandai")
    # 監督いす（舞台を向く）
    with group((cx + .06, cy + .10, 1.295), (0, 0, -160), (1.13, 1.13, 1.12)):
        for y in (-.21, .21):
            for s in (-1, 1):
                bar((-s * .27, y + s * .018, .02), (s * .27, y + s * .018, .58), .05, .055, KI_L, "kantoku", (0, 1, 0))
        for s in (-1, 1):
            box((s * .28, 0, .025), (.06, .52, .05), KI_L, 0, name="kantoku")
            box((s * .28, 0, .60), (.06, .50, .06), KI_L, 0, name="kantoku")
            box((s * .28, -.21, .73), (.05, .05, .24), KI_L, 0, name="kantoku")
            box((s * .28, .22, .97), (.05, .05, .76), KI_L, 0, name="kantoku")
            box((s * .28, -.01, .87), (.09, .54, .045), KI_L, .01, name="kantoku")
        loft([[(x, y, .60 - .05 * (1 - (x / .3) ** 2)) for y in (-.22, .22)] + [(x, y, .64 - .05 * (1 - (x / .3) ** 2)) for y in (.22, -.22)] for x in (-.30, -.12, .12, .30)], AKA, name="kantoku_nuno")
        loft([[(x, .24 + .05 * (1 - (x / .32) ** 2), z) for z in (.93, 1.34)] + [(x, .21 + .05 * (1 - (x / .32) ** 2), z) for z in (1.34, .93)] for x in (-.32, -.12, .12, .32)], AKA, name="kantoku_nuno")
        disc((0, .315, 1.14), (0, 1, 0), .115, .04, KIN, "kantoku_shirushi", 10)  # 背のフィルムの輪
        for a in range(4):
            q = math.pi / 2 * a + .78
            disc((.062 * math.cos(q), .325, 1.14 + .062 * math.sin(q)), (0, 1, 0), .026, .02, AKA, "kantoku_shirushi", 5)
    # メガホン・湯のみ
    with group((cx - .24, cy - .36, 1.42), (0, 0, 28)):
        lathe([(.15, 0), (.135, .02), (.055, .36), (.062, .42)], KIN, 9, (0, -.20, 0), (-90, 0, 0), name="megahon")
        lathe([(.118, -.010), (.118, .012)], SUSU, 8, (0, -.20, 0), (-90, 0, 0), name="megahon")
        box((0, .04, .095), (.03, .16, .035), SUSU, .005, name="megahon")
    lathe([(.045, 0), (.05, .10)], AI, 7, (cx + .30, cy - .40, 1.292), name="yunomi")
    # 立てかけたカチンコ
    with group((5.17, -5.72, .008), (-13, 0, 38)):
        box((0, 0, .19), (.50, .035, .36), SUSU, 0, name="kachinko")
        for q, tilt in ((.415, 0), (.50, -13)):
            with group((-.24, 0, q), (0, tilt, 0)):
                box((.25, 0, 0), (.52, .045, .075), SHIKKUI, 0, name="kachinko")
                for k in range(4):
                    prism([(-.048, -.044), (.007, -.044), (.048, .044), (-.007, .044)], .06, SUSU, (.09 + .12 * k, 0, 0), name="kachinko")
        for z in (.12, .22):
            box((0, -.02, z), (.42, .012, .015), SHIKKUI, 0, name="kachinko")
    # 風呂いすの階段（1段・2段・4段。だんだん危なっかしい）
    for n, x, y in ((1, 4.44, -6.92), (2, 4.90, -6.90), (4, 4.62, -6.55)):
        for k in range(n):
            furoisu(x + R.uniform(-.03, .03) * (k > 0), y + R.uniform(-.03, .03) * (k > 0), .277 * k, R.uniform(-15, 15))
    b = set(bpy.data.objects)
    furoisu(5.24, -6.62, .185, 20, KIN, (80, 0, 30))
    oku(list(set(bpy.data.objects) - b))


# ---------------------------------------------------------------- 裏：釜場
def reel(c, d, r, m=KIN):
    """板に描いて切り抜いた、フィルムの輪の看板。"""
    c, d = V(c), V(d).normalized()
    disc(c, d, r, .07, m, "ento_reel", 14, True)
    u = V((0, 0, 1)).cross(d).normalized()
    for k in range(5):
        a = 2 * math.pi * k / 5 + math.pi / 2
        disc(c + d * .015 + (u * math.cos(a) + V((0, 0, 1)) * math.sin(a)) * r * .56, d, r * .235, .03, SUSU, "ento_reel", 7)
    disc(c + d * .04, d, r * .16, .06, KI_D, "ento_reel", 6)


CH = V((-4.6, 7.0, 0))


def rc(z):
    return .56 - .15 * (z - 1.6) / 12.9


def ento():
    box((CH.x, CH.y, .78), (1.18, 1.16, 1.56), SABI, .04, name="ento_dai")
    for z in (.30, .78, 1.26):
        box((CH.x, CH.y, z), (1.205, 1.185, .045), SHIK_OLD, 0, name="ento_dai")
    box((CH.x, CH.y, 1.60), (1.30, 1.20, .14), SHIK_OLD, .03, name="ento_dai")
    lathe([(rc(z), z) for z in (1.62, 5.0, 8.6, 14.5)], SHIK_OLD, 12, CH, name="ento")
    lathe([(rc(1.66) + .07, 1.66), (rc(1.9) + .02, 1.92)], TETSU, 12, CH, name="ento_obi")
    for z in (3.4, 5.2, 7.0, 8.8):
        lathe([(rc(z) + .035, z), (rc(z) + .032, z + .12)], TETSU, 12, CH, name="ento_obi")
    lathe([(rc(14.2) + .02, 14.1), (.50, 14.42), (.50, 14.72), (.455, 14.80), (.455, 15.0), (.36, 15.0), (.33, 14.6)], SUSU, 12, CH, name="ento_saki")
    # 裏のはしご
    for k in range(25):
        z = 2.2 + .48 * k
        cull(box((CH.x + .05, CH.y + rc(z) + .035, z), (.34, .12, .045), TETSU, 0, name="ento_hashigo"), lambda c, n: n.y < -.9)
    # 印：もとの湯の印（湯気3本）の上から、フィルムの輪の板をかぶせてある
    for a0 in (-119, 14):
        def on(a, z, k):
            q = math.radians(a0 + a)
            return CH + V((math.cos(q) * (rc(z) + k), math.sin(q) * (rc(z) + k), z))
        aa = [-66, -44, -22, 0, 22, 44, 66]
        loft([[on(a, 10.2, -.02), on(a, 10.2, .02), on(a, 13.95, .02), on(a, 13.95, -.02)] for a in aa], SHIKKUI, name="ento_shirushi")   # 白く塗り直した所
        for a, h in ((-38, 13.05), (0, 13.60), (38, 13.05)):
            m = 9
            zs = [11.3 + (h - 11.3) * i / (m - 1) for i in range(m)]
            wv = [-9 * math.cos((h - z) / .95 * math.pi) for z in zs]
            ww = [7.5] * (m - 1) + [4.5]
            loft([[on(a + v - w, z, .01), on(a + v + w, z, .01), on(a + v + w, z, .05), on(a + v - w, z, .05)] for z, v, w in zip(zs, wv, ww)], AKA, name="ento_yuge")
        d = V((math.cos(math.radians(a0)), math.sin(math.radians(a0)), 0))
        reel(CH + d * (rc(11) + .15) + V((0, 0, 11.05)), d, .82)
        for z in (10.75, 11.35):                                              # 留める金具
            c = CH + d * (rc(z) + .04)
            box((c.x, c.y, z), (.16, .5, .06), TETSU, 0, (0, 0, a0), name="ento_reel")
    lathe([(rc(10.1) + .035, 10.03), (rc(10.1) + .035, 10.15)], TETSU, 12, CH, name="ento_obi")
    # 控えの針金
    for p in ((-4.6, 7.56, .0), (-1.6, 5.80, zz(1.6, 5.8) + .22), (-.72, 7.40, 2.76)):
        d = V((p[0] - CH.x, p[1] - CH.y, 0)).normalized()
        tube([CH + V((0, 0, 10.09)) + d * .42, p], .018, TETSU, 4, "ento_harigane")


def kamaba():
    # ボイラー（寝かせた胴）
    c = V((-2.40, 6.45, .98))
    r = .60
    lathe([(.42, -1.02), (.56, -.94), (r, -.80), (r, .80), (.56, .94), (.42, 1.02)], SABI, 12, c, (0, 90, 0), name="kama")
    for x in (-.62, 0, .62):
        lathe([(r + .025, x - .05), (r + .025, x + .05)], TETSU, 12, c, (0, 90, 0), name="kama_obi")
    for x in (-.55, .55):
        box((c.x + x, c.y, .22), (.34, 1.05, .44), AKA, .02, name="kama_dai")
    box((c.x + 1.03, c.y, .92), (.10, .56, .60), TETSU, .02, name="kama_kuchi")
    box((c.x + 1.09, c.y, .92), (.06, .42, .46), SUSU, .02, name="kama_kuchi")
    for z in (.84, 1.00):
        box((c.x + 1.115, c.y, z), (.04, .28, .07), GLOW, 0, name="kama_hi")
    box((c.x + 1.14, c.y - .165, .92), (.05, .05, .24), KIN, .01, name="kama_kuchi")
    for x, q in ((-.31, .05), (.31, -.06)):                                   # 計器（後ろの人から読める向き）
        d = V((0, .82, .57))
        g = c + V((x, 0, 0)) + d * (r + .07)
        disc(g, d, .135, .12, KIN, "kama_kei", 9)
        disc(g + d * .012, d, .105, .03, SHIKKUI, "kama_kei", 8)
        bar(g + d * .02 + V((0, .02, -.03)), g + d * .02 + V((q, -.045, .065)), .022, .02, AKA, "kama_kei")
    for x in (-.75, -.15):                                                    # 上へ出て壁へ入る管
        q = (c.x + x, c.y - .05)
        tube([(q[0], q[1], 1.45), (q[0], q[1], 2.32), (q[0], q[1] - .12, 2.46), (q[0], 5.36, 2.46)], .09, TETSU, 8, "kan")
        lathe([(.14, 0), (.14, .07)], TETSU, 8, (q[0], q[1], 1.62), name="kan")
    tube([(-1.62, 6.40, 1.35), (-1.62, 6.40, 1.75), (-1.05, 5.62, 1.90), (-.30, 5.62, 1.95), (-.30, 5.62, 2.55), (-.30, 5.62, 4.66)], .075, TETSU, 7, "kan")
    tube([(-.30, 5.62, 2.70), (4.15, 5.62, 2.70), (4.15, 5.36, 2.70)], .085, TETSU, 8, "kan")
    for x in (.35, 1.75, 3.15):
        lathe([(.125, -.03), (.125, .03)], TETSU, 8, (x, 5.62, 2.70), (0, 90, 0), name="kan")
        box((x + .5, 5.55, 2.70), (.07, .22, .22), TETSU, 0, name="kan")
    lathe([(.05, 0), (.04, .22)], TETSU, 6, (.95, 5.62, 2.70), (-90, 0, 0), name="kan")
    with group((.95, 5.84, 2.70), (90, 0, 0)):                                # 赤い回し輪
        tube([(.17 * math.cos(2 * math.pi * i / 8), .17 * math.sin(2 * math.pi * i / 8), 0) for i in range(9)], .028, AKA, 5, "kan_wa")
        box((0, 0, 0), (.34, .035, .03), AKA, 0, name="kan_wa")
        box((0, 0, 0), (.035, .34, .03), AKA, 0, name="kan_wa")
    # 煙道：釜から煙突へ
    tube([(-3.35, 6.45, 1.15), (-3.62, 6.52, 1.50), (-3.95, 6.72, 1.92), (-4.45, 6.92, 2.10)], .20, SABI, 8, "endo")
    # 釜場の屋根（波板）
    pr = lambda i: .045 * (1 if i % 2 else -1)
    loft([[(-3.68 + .27 * i, y, z + pr(i)) for y, z in ((5.42, 3.24), (7.52, 2.70), (7.52, 2.735), (5.42, 3.275))] for i in range(13)], SABI, name="kamaba_yane")
    for x in (-3.50, -.70):
        box((x, 7.38, 1.32), (.13, .13, 2.64), KI_D, .015, name="kamaba")
        bar((x, 5.42, 3.14), (x, 7.50, 2.61), .10, .11, KI_D, "kamaba")
        bar((x, 7.38, 2.05), (x, 6.75, 2.72), .08, .08, KI_D, "kamaba")
    box((-2.10, 7.38, 2.585), (3.10, .11, .12), KI_D, 0, name="kamaba")
    box((-2.10, 6.40, 2.90), (3.0, .09, .10), KI_D, 0, name="kamaba")
    # 火かき棒と灰のバケツ
    bar((-.86, 7.18, .02), (-.74, 7.30, 1.55), .035, .035, TETSU, "kamaba")
    lathe([(.12, 0), (.16, .28), (.14, .28), (.11, .04)], TETSU, 8, (-.98, 7.02, 0), name="kamaba")


def maki():
    # まき（いまは壊した大道具の廃材）
    for row, n in enumerate((11, 10, 9, 6)):
        for i in range(n):
            rr = .100 * R.uniform(.92, 1.08)
            c = (1.32 + row * .10 + .198 * i + R.uniform(-.01, .01), 5.92 + R.uniform(-.06, .06), .10 + row * .158 + (rr - .1 if row == 0 else R.uniform(-.006, .006)))
            k, q = R.random(), R.uniform(0, 60)
            with group(c, (90, 0, R.uniform(-5, 5))):
                o = lathe([(rr, -.36), (rr, .36)], AQUA_D if k < .07 else AKA if k > .95 else KI_M, 6, rot=(0, 0, q), name="maki")
                paint(o, KI_L, lambda c, n: abs(n.z) > .8)
    for x in (1.10, 3.62):
        box((x, 5.72, .50), (.07, .07, 1.0), KI_M, 0, name="maki_kui")
        box((x, 6.12, .50), (.07, .07, 1.0), KI_M, 0, name="maki_kui")
    # おの（いちばん上の1本に刺さっている）
    bar((2.35, 6.10, .74), (2.10, 6.42, 1.22), .05, .06, KI_L, "ono")
    box((2.36, 6.09, .72), (.07, .26, .17), TETSU, .01, (40, 0, 0), name="ono")
    # れんがの絵の書割
    b = set(bpy.data.objects)
    with group((4.28, 5.90, 0), (-13, 0, 180)):
        box((0, 0, .90), (1.24, .05, 1.78), SHIK_OLD, 0, name="kakiwari")
        for j in range(8):
            for i in range(4):
                x = -.46 + .31 * i + (.10 if j % 2 else -.03)
                z = .13 + .215 * j
                if -.36 < x < .36 and .55 < z < 1.45 or abs(x) > .56 or R.random() < .22:
                    continue
                cull(box((x, -.03, z), (.27, .03, .165), SABI if R.random() < .4 else AKA, 0, name="kakiwari"), lambda c, n: n.y > .9)
        box((0, -.035, 1.0), (.66, .05, .86), SHIKKUI, 0, name="kakiwari")
        for x in (-.15, .15):
            for z in (.81, 1.19):
                box((x, -.055, z), (.24, .03, .32), AI, 0, name="kakiwari")
        box((0, -.06, .53), (.80, .09, .08), SHIKKUI, 0, name="kakiwari")
        box((.40, .05, .85), (.07, .06, 1.7), KI_L, 0, name="kakiwari")
        box((-.40, .05, .85), (.07, .06, 1.7), KI_L, 0, name="kakiwari")
    oku(list(set(bpy.data.objects) - b))
    # 折れた石の柱（発泡スチロール）
    b = set(bpy.data.objects)
    with group((3.55, 7.10, .245), (0, 91.4, -14)):
        n = 12
        ring = lambda r, z, j=0: [(r * (1 if i % 2 else .88) * math.cos(2 * math.pi * i / n), r * (1 if i % 2 else .88) * math.sin(2 * math.pi * i / n), z + j * ((i * 5) % 7 - 3) * .022) for i in range(n)]
        loft([ring(.215, 0), ring(.215, .62), ring(.205, 1.18, 1)], SHIKKUI, name="hashira_ishi")
        box((0, 0, -.06), (.48, .48, .13), SHIKKUI, .02, name="hashira_ishi")
    oku(list(set(bpy.data.objects) - b))
    # 作り物のやし
    lathe([(.24, 0), (.27, .30)], KI_M, 8, (4.80, 6.42, 0), name="yashi")
    trunk = curve([(4.80, 6.42, .2), (4.83, 6.50, .9), (4.79, 6.62, 1.6), (4.62, 6.72, 2.35)], 2)
    tube(trunk, [.10, .125, .09, .115, .08, .10, .075], KI_M, 7, "yashi")
    top = V(trunk[-1])
    for k, (a, l, dz) in enumerate(((10, .72, -.25), (75, .50, -.35), (155, .85, -.10), (205, .95, -.45), (268, .75, -.2), (320, .80, -.55))):
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        w = V((-d.y, d.x, 0))
        r = []
        for t, h, q in ((0, 0, .05), (.35, .20, .15), (.72, .12, .13), (1, dz, .015)):
            p = top + d * l * t + V((0, 0, h))
            r.append([p - w * q - V((0, 0, .04)), p + V((0, 0, .02)), p + w * q - V((0, 0, .04)), p - V((0, 0, .02))])
        loft(r, AQUA_D if k % 2 else AQUA, name="yashi_ha")
    for a in (40, 170, 290):
        ball(top + V((.09 * math.cos(math.radians(a)), .09 * math.sin(math.radians(a)), -.06)), .075, KI_D, 1, name="yashi")
    # 騎士の盾
    with group((3.42, 6.36, 0), (-17, 6, 160)):
        prism([(-.24, .72), (0, .77), (.24, .72), (.23, .38), (0, .015), (-.23, .38)], .05, KIN, name="tate")
        prism([(-.19, .67), (0, .71), (.19, .67), (.18, .40), (0, .10), (-.18, .40)], .05, AKA, (0, -.02, 0), name="tate")
        box((0, -.05, .45), (.06, .03, .46), SHIKKUI, 0, name="tate")
        box((0, -.05, .52), (.30, .03, .06), SHIKKUI, 0, name="tate")


ooyane()
tsugiate()
karahafu()
tsuma()
yuge()
geya()
koyagumi()
tiles()
kabe()
higashi()
nishi()
getabako()
noren()
bandai()
ento()
kamaba()
maki()
from collections import Counter                                       # noqa: E402
n = Counter()
for o in bpy.context.scene.objects:
    if o.type == "MESH":
        o.data.calc_loop_triangles()
        n["_".join(o.name.split(".")[0].split("_")[:2])] += len(o.data.loop_triangles)
print("三角形の内わけ", sum(n.values()), n.most_common(60))
save(HERE, "studio_soto", wake=("akari", "yane"))
