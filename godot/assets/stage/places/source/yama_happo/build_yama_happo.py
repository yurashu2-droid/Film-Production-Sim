"""粗大ごみの山：発泡スチロールの巨人像。  python dougu/bl.py yama_happo/build_yama_happo.py"""
import os, sys, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
from contextlib import contextmanager
start()
random.seed(11)
STONE, STONE2, STONE3 = mat("stone", "#C6BA9E"), mat("stone2", "#9A8C73"), mat("stone3", "#4F483F")
PALE = mat("pale", "#E2D8BF")
WHITE, GRAIN, GRAIN2 = mat("white", "#F6F6F0", .9), mat("grain", "#E0E0DA", .9), mat("grain2", "#C9CBC7", .9)
WOOD, AKA = mat("wood", "#C08A4E"), mat("aka", "#B5604A")
LAST = [0]


@contextmanager
def group(loc=(0, 0, 0), rot=(0, 0, 0), floor=None):
    """この中で作った部品を、まとめて回して動かす。floor を書くと、いちばん低い点をその高さに合わせる。"""
    b = set(bpy.context.scene.objects)
    yield
    new = set(bpy.context.scene.objects) - b
    for o in new:
        move(o, loc, rot)
    if floor is not None:
        z = min(v.co.z for o in new for v in o.data.vertices)
        for o in new:
            move(o, (0, 0, floor - z))
        LAST[:] = [floor - z]


def pack(o):
    """面ごとに、白いつぶつぶの色をまぜる。"""
    for m in (GRAIN, GRAIN2):
        o.data.materials.append(m)
    for p in o.data.polygons:
        p.material_index = random.choice((0, 0, 0, 1, 1, 2))
    return o


def ware(ring, bump=.02, rows=3):
    """割れ口：輪（外まわりの点）の内がわを、でこぼこの白いつぶつぶの面でふさぐ。裏も閉じる。"""
    ring = [V(p) for p in ring]
    c = sum(ring, V()) / len(ring)
    n = sum(((ring[i] - c).cross(ring[(i + 1) % len(ring)] - c) for i in range(len(ring))), V()).normalized()
    bm = bmesh.new()
    rs = [[bm.verts.new(p) for p in ring]]
    for k in range(1, rows):
        f = 1 - k / rows
        rs.append([bm.verts.new(c + (p - c) * f * random.uniform(.9, 1.08) + n * random.uniform(.2, 1.4) * bump) for p in ring])
    m = len(ring)
    for a, b in zip(rs, rs[1:]):
        for i in range(m):
            j = (i + 1) % m
            bm.faces.new((a[i], a[j], b[j])); bm.faces.new((a[i], b[j], b[i]))
    q, w = bm.verts.new(c + n * bump), bm.verts.new(c - n * .02)
    for i in range(m):
        bm.faces.new((rs[-1][i], rs[-1][(i + 1) % m], q)); bm.faces.new((rs[0][(i + 1) % m], rs[0][i], w))
    return pack(obj(bm, WHITE, "ware"))


def oval(z, cy, rx, ry, n=16, sq=.86, cx=0, tilt=0):
    r = []
    for i in range(n):
        a = 2 * math.pi * (i + .5) / n
        c, s = math.cos(a), math.sin(a)
        x, y = rx * math.copysign(abs(c) ** sq, c), ry * math.copysign(abs(s) ** sq, s)
        r.append((cx + x, cy + y, z + tilt * y))
    return r


# ==== 顔（正面 -Y、上 +Z で作ってから、横にたおす）=====================================
TH, UP = 54, -17                                                       # たおす角度と、あおむく角度
HC = V((.10, -.02, .845))
HR = Euler((math.radians(UP), 0, 0)).to_matrix() @ Euler((0, math.radians(TH), 0)).to_matrix()
with group(HC, [math.degrees(q) for q in HR.to_euler()]):
    with group((0, 0, 0), (0, 0, 0)):
        R = [oval(-.485, -.19, .12, .10), oval(-.43, -.16, .20, .19), oval(-.31, -.09, .275, .285), oval(-.14, -.02, .335, .355), oval(.03, .01, .350, .375), oval(.20, .03, .350, .385), oval(.36, .04, .30, .34), oval(.46, .05, .18, .22)]
        head = loft(R, STONE, name="kao")
        cut(head, box((.0, -.345, -.262), (.24, .10, .030), STONE3, 0))                   # 口のすき間
    for s in (-1, 1):                                                                      # 目玉・重たいまぶた・下まぶた・彫ったひとみ
        x, y, z = s * .158, -.300, .035
        ball((x, y, z), .098, PALE, 2, (1.15, .90, .82))
        lathe([(.034, 0), (.030, .02)], STONE3, 8, (x - .022, y - .078, z - .012), (90, 0, 0))
        b = bmesh.new()
        bmesh.ops.create_icosphere(b, subdivisions=2, radius=.112)
        bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=(0, 0, .012), plane_no=(0, 0, 1), clear_inner=True)
        bmesh.ops.holes_fill(b, edges=[e for e in b.edges if e.is_boundary])
        for v in b.verts:
            v.co = V((v.co.x * 1.18, v.co.y * .98, v.co.z * .84))
        obj(b, STONE, "mabuta", (x, y, z - .012), (0, s * 10, 0))
        tube([(x - .105, y - .035, z - .035), (x, y - .078, z - .078), (x + .105, y - .035, z - .035)], [.012, .020, .012], STONE2, 5)
        tube([(s * .045, -.375, .135), (s * .16, -.375, .188), (s * .295, -.265, .150)], [.036, .040, .018], STONE2, 6)      # まゆ
    # 鼻（先が欠けて、白い中身が見える）
    nose = loft([[(-.045, -.33, .15), (.045, -.33, .15), (.030, -.405, .15), (-.030, -.405, .15)],
                 [(-.050, -.33, .02), (.050, -.33, .02), (.034, -.450, .02), (-.034, -.450, .02)],
                 [(-.095, -.31, -.115), (.095, -.31, -.115), (.058, -.530, -.10), (-.058, -.530, -.10)],
                 [(-.090, -.30, -.165), (.090, -.30, -.165), (.050, -.490, -.160), (-.050, -.490, -.160)]], STONE, name="hana")
    cut(nose, box((0, -.555, -.12), (.30, .16, .15), WHITE, 0, (-12, 0, 16)))
    ware([(-.050, -.483, -.052), (.046, -.452, -.052), (.066, -.446, -.150), (-.058, -.482, -.158)], .012, 2)
    # 口：への字。ほおづえの側（+X）へ押し上げられている
    tube([(-.175, -.300, -.318), (-.090, -.358, -.250), (0, -.372, -.232), (.090, -.362, -.222), (.180, -.312, -.262)], [.014, .034, .032, .036, .014], AKA, 6)
    tube([(-.150, -.305, -.330), (-.060, -.348, -.306), (.060, -.352, -.293), (.155, -.315, -.280)], [.014, .036, .038, .014], AKA, 6)
    ball((0, -.300, -.415), .085, STONE, 1, (1.1, .75, .8))                                # あご
    ball((.245, -.215, -.175), .115, STONE, 1, (.95, .85, .75), (0, -20, 0))               # 手に押されて、もり上がったほお
    # 耳
    for s in (-1, 1):
        prism([(-.055, .10), (.045, .115), (.075, .04), (.03, -.10), (-.03, -.115), (-.04, -.02)], .10, STONE, (s * .365, .055, .0), (0, 0, s * 70), .012)
        prism([(-.02, .06), (.03, .07), (.04, .02), (.005, -.05)], .115, STONE2, (s * .372, .055, .005), (0, 0, s * 70))
    # 髪：帽子のような地と、巻き毛。はち巻き
    loft([oval(.215, .055, .372, .385, 12), oval(.36, .06, .335, .365, 12), oval(.47, .06, .215, .25, 12), oval(.515, .06, .07, .09, 12)], STONE2, name="kami")
    loft([oval(-.20, .215, .275, .175, 10), oval(.02, .20, .345, .225, 10), oval(.24, .20, .350, .24, 10)], STONE2, name="kami")
    loft([oval(.205, .045, .385, .432, 14, tilt=-.05), oval(.268, .045, .379, .426, 14, tilt=-.05)], AKA, name="obi")

    def curl(p, r, m, sq=(1, 1, 1)):
        ball(p, r, m, 1, sq, (random.uniform(-40, 40), random.uniform(-40, 40), random.uniform(0, 90)), "make")
    for k, (z, rx, ry, cnt, r) in enumerate(((.310, .335, .365, 13, .080), (.415, .245, .285, 9, .082), (.490, .10, .12, 4, .085))):
        for i in range(cnt):
            a = 2 * math.pi * (i + .5 * (k % 2)) / cnt - math.pi / 2
            curl((rx * math.cos(a), .05 + ry * math.sin(a), z), r * random.uniform(.88, 1.1), STONE2 if (i + k) % 3 else STONE)
    for z, cnt in ((.12, 6), (-.02, 5), (-.15, 4)):                                         # うしろ頭
        for i in range(cnt):
            a = math.pi * (i + .5) / cnt
            curl((.325 * math.cos(a), .20 + .215 * math.sin(a), z), .085, STONE2 if (i + cnt) % 3 else STONE)
    # 首：ちぎれて、中が白い
    nk = [oval(-.25, .10, .215, .20, 12), oval(-.45, .115, .205, .195, 12), [V(p) + V((0, 0, random.uniform(-.05, .05))) for p in oval(-.60, .125, .225, .215, 12)]]
    loft(nk, STONE, name="kubi")
    ware(list(reversed(nk[-1])), .030)
    box((.03, .13, -.62), (.07, .07, .22), WOOD, 0, (8, 6, 20))                            # しんの角材
    # ひび（ほおから、あごへ）と、はがれて白い所
    def men(deg, z):
        """顔の表面の点（deg は上から見た向き。-90 が正面）。"""
        k = next(i for i in range(len(R) - 1) if KZ[i + 1][0] >= z)
        (z0, *p0), (z1, *p1) = KZ[k], KZ[k + 1]
        cy, rx, ry = [a + (b - a) * (z - z0) / (z1 - z0) for a, b in zip(p0, p1)]
        c, q = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        return (rx * .985 * math.copysign(abs(c) ** .86, c), cy + ry * .985 * math.copysign(abs(q) ** .86, q), z)
    KZ = [(-.485, -.19, .12, .10), (-.43, -.16, .20, .19), (-.31, -.09, .275, .285), (-.14, -.02, .335, .355), (.03, .01, .350, .375), (.20, .03, .350, .385)]
    tube([men(-138, .02), men(-146, -.05), men(-136, -.13), men(-147, -.22), men(-138, -.33), men(-143, -.41)], [.008, .016, .016, .017, .015, .005], STONE3, 4)
    tube([men(-136, -.13), men(-125, -.18), men(-122, -.24)], [.015, .013, .004], STONE3, 4)
    ware([(1.045 * q[0], q[1], q[2]) for q in (men(-160, .01), men(-178, -.03), men(-182, -.15), men(-168, -.21), men(-155, -.12))], .018, 2)

    # ==== ほおづえの手（顔と同じ向きの中で作る。ほおは +X 側）=========================
    palm = loft([[(.215 + dx, y, -.500) for dx, y in ((0, -.20), (0, .05), (.13, .05), (.13, -.20))],
                 [(.275 + dx, y, -.36) for dx, y in ((0, -.27), (0, .09), (.15, .09), (.15, -.27))],
                 [(.330 + dx, y, -.20) for dx, y in ((0, -.29), (0, .10), (.14, .10), (.14, -.29))],
                 [(.345 + dx, y, -.13) for dx, y in ((0, -.28), (0, .09), (.11, .09), (.11, -.28))]], PALE, name="tenohira")
    for i, (y, ln) in enumerate(((-.215, .46), (-.110, .44), (-.010, .34))):   # 指。人さし指だけ別。ほおに沿ってこめかみへ
        bend = -.012 * i
        p = [(.402, y, -.16), (.425, y - .008, .02 + bend), (.412, y - .012, -.16 + ln * .72), (.375, y - .010, -.16 + ln)]
        tube(p + [(.345, y - .008, -.16 + ln + .035)], [.056, .055, .050, .045, .026], PALE, 7)
    # 親指：あごの前へ回っている
    tube([(.30, -.24, -.42), (.215, -.33, -.445), (.10, -.355, -.485)], [.062, .058, .036], PALE, 7)
    tube([(.40, -.27, -.20), (.415, -.325, -.04), (.375, -.372, .07), (.305, -.385, .155), (.285, -.375, .185)], [.058, .058, .053, .048, .028], PALE, 7)   # 人さし指は、ほおの上へ

# 前腕：地面から立って、手首へ。下は割れて床に置かれている
wr = HC + HR @ V((.275, -.075, -.46))
arm = [oval(0, -.10, .175, .165, 10, .95, -.34), oval(.16, -.10, .165, .155, 10, .95, -.33), oval(.30, wr.y - .01, .135, .135, 10, .95, (wr.x - .33) / 2 - .01), oval(wr.z + .02, wr.y, .115, .120, 10, .95, wr.x)]
arm[0] = [(x, y, 0) for x, y, z in arm[0]]
a_ = loft(arm, PALE, name="ude")
cut(a_, box((-.47, -.27, .07), (.22, .22, .20), WHITE, 0, (20, 30, 40)))
ware([(-.415, -.255, .002), (-.505, -.130, .002), (-.488, -.150, .115), (-.425, -.235, .140)], .02, 2)


# ==== 柱の輪切り（みぞ入り）============================================================
def hashira(r, h, fl=11, hibi=0, soko=False):
    n = fl * 2
    def ring(z, k=1, jit=0):
        return [V((r * k * (1 if i % 2 else .90) * math.cos(2 * math.pi * i / n), r * k * (1 if i % 2 else .90) * math.sin(2 * math.pi * i / n), z + random.uniform(-jit, jit))) for i in range(n)]
    t = ring(h, 1, .022)
    b = ring(0, 1)
    o = loft([b, t], STONE, name="hashira")
    paint(o, STONE2, lambda c, q: abs(q.z) < .3 and int(round(math.atan2(c.y, c.x) / (2 * math.pi / n) - .5)) % 2 == 0)
    ware(t[::2], .026, 3)
    cut(o, box((r * .93 * math.cos(hibi), r * .93 * math.sin(hibi), h * .96), (.20, .24, .22), WHITE, 0, (25, 35, math.degrees(hibi))))
    if soko:
        ware(list(reversed(b[::2])), .03, 3)
    a = hibi + 1.25                                                                         # ひび：上のふちから下へ、枝が1本
    x = [random.uniform(-.05, .05) for _ in range(5)]
    P = lambda d, z: ((r * .955) * math.cos(a + d), (r * .955) * math.sin(a + d), z * h)
    tube([P(x[0], 1), P(.16 + x[1], .78), P(-.05 + x[2], .52), P(.14 + x[3], .34), P(.05 + x[4], .12)], [.030, .028, .024, .022, .008], STONE3, 4)
    tube([P(-.05 + x[2], .52), P(-.26, .40), P(-.34, .22)], [.022, .020, .006], STONE3, 4)
    return o


with group((.66, .10, 0), (0, 0, 20)):
    hashira(.335, .40, 11, hibi=-1.9)
with group((.70, .16, .405), (4, -9, 60)):
    hashira(.265, .25, 9, hibi=-2.6)
with group((-.40, .66, 0), (84, 0, 28), 0):                                                # 後ろに、たおれた一つ
    hashira(.255, .50, 9, hibi=1.2, soko=True)

# ==== 落ちた指（つめつき。空を指している）============================================
with group((.50, -.74, 0), (0, 0, 0)):
    with group((0, 0, 0), (-12, 38, 0), -.0):
        f = [oval(z, 0, r, r * .92, 9, 1) for z, r in ((0, .118), (.16, .112), (.20, .120), (.25, .110), (.40, .100), (.475, .076), (.515, .036))]
        loft(f, PALE, name="yubi")
        ware(list(reversed(f[0])), .022, 2)
        prism([(-.050, -.070), (.050, -.070), (.060, .03), (.030, .070), (-.030, .070), (-.060, .03)], .03, STONE2, (0, -.090, .420), (-11, 0, 0), .006)
        for z in (.175, .205):
            tube([(-.085, -.080, z), (0, -.1145, z - .006), (.085, -.080, z)], .008, STONE2, 4)


# ==== 白い切れ端 =====================================================================
def kake(c, size, rot, floor=None, cuts=()):
    """家電の箱に入っていた、くぼみのある発泡スチロール。"""
    with group(c, rot, floor):
        o = box((0, 0, 0), size, WHITE, .018)
        for q, d in cuts:
            cut(o, box(q, d, GRAIN, 0))
    return o


def ita(c, r, th, rot, seed):
    """われた板。まわりの割れ口は、つぶつぶ。"""
    k = random.Random(seed)
    n = 9
    poly = [(r * k.uniform(.72, 1.1) * math.cos(2 * math.pi * i / n), r * k.uniform(.6, .95) * math.sin(2 * math.pi * i / n)) for i in range(n)]
    with group(c, rot, 0):
        o = loft([[(x, y, -th / 2) for x, y in poly], [(x * 1.07 + k.uniform(-.015, .015), y * 1.07, 0) for x, y in poly], [(x * .96, y * .96, th / 2) for x, y in poly]], WHITE, name="ita")
        for m in (GRAIN, GRAIN2):
            o.data.materials.append(m)
        for p in o.data.polygons:
            if len(p.vertices) == 4:
                p.material_index = k.choice((0, 1, 2))


def boro(c, r, squash, rot, floor=0, sub=1):
    """ちぎれたかたまり。"""
    with group(c, rot, floor):
        o = ball((0, 0, 0), r, WHITE, sub, squash)
        for v in o.data.vertices:
            v.co *= random.uniform(.80, 1.12)
        pack(o)
    return o


kake((.18, .66, .2), (.66, .20, .44), (-20, 5, -6), 0, (((0, .10, .02), (.36, .16, .24)), ((-.22, -.02, .22), (.12, .3, .14)), ((.22, -.02, .22), (.12, .3, .14))))
kake((-.72, .16, .1), (.40, .50, .15), (6, -13, 24), 0, (((0, -.02, .08), (.22, .30, .12)),))
kake((.02, .28, .2), (.62, .52, .40), (0, 0, 12), 0)
kake((.24, -.42, .08), (.40, .30, .13), (0, 9, -20), 0, (((.0, -.02, .07), (.22, .14, .10)),))
kake((.73, -.66, .08), (.17, .22, .155), (0, 0, 15), 0)                                      # 指をささえる切れ端
ita((-.05, -.60, 0), .17, .09, (4, -10, 20), 3)
ita((-.68, -.42, 0), .19, .10, (14, 8, 60), 5)
ita((.70, .60, 0), .22, .11, (-30, 24, 10), 6)
boro((-.70, -.06, .1), .15, (1, .9, 1.0), (30, 0, 0), 0, 2)
# 石の皮がついた、かけら（ふちで終わらせる）
for x, y, s, a, m in ((-.42, -.90, 1.0, 20, STONE), (.98, -.38, .8, 100, STONE), (-.98, -.28, .7, 200, STONE2), (.50, .88, .8, 280, STONE)):
    with group((x, y, 0), (0, 0, a), 0):
        poly = [(-.10, -.05), (.03, -.085), (.105, -.01), (.05, .075), (-.07, .06)]
        poly = [(p * s, q * s) for p, q in poly]
        w = prism(poly, .035, WHITE, (0, 0, .018), (90, 0, 0))
        prism(poly, .014, m, (0, 0, .040), (90, 0, 0))
for i in range(11):                                                                         # こぼれた、つぶ
    a = random.uniform(0, 6.28)
    r = random.uniform(.80, 1.04)
    b = random.uniform(.016, .026)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=5, radius1=b, radius2=b * .6, depth=b * 1.3)
    obj(bm, WHITE, "tsubu", (r * math.cos(a), r * math.sin(a), b * .65))


def atari(boxes, path):
    """Blender の向きで書いた箱（真ん中・大きさ・度）を、ゲームの向きの atari.txt にする。"""
    C = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
    with open(path, "w", encoding="utf8", newline="\n") as f:
        for c, d, rot in boxes:
            e = (C @ Euler([math.radians(a) for a in rot]).to_matrix() @ C.transposed()).to_euler("ZXY")
            q = "Vector3(%.3f, %.3f, %.3f)"
            f.write('["box", ' + q % (c[0], c[2], -c[1]) + ", " + q % (d[0], d[2], d[1]) + (", Vector3(%.1f, %.1f, %.1f)" % tuple(math.degrees(a) for a in e) if any(rot) else "") + "]\n")


atari([(HC + V((.02, .02, .02)), (.64, .68, .88), [math.degrees(q) for q in HR.to_euler()]),
       ((-.27, -.10, .22), (.36, .36, .44), (0, 0, 0)),
       ((.67, .12, .32), (.60, .60, .64), (0, 0, 20)),
       ((.15, .47, .20), (.68, .62, .40), (0, 0, 0)),
       ((-.28, .43, .24), (.46, .50, .47), (0, 0, 28))], os.path.join(HERE, "atari.txt"))
save(HERE, "yama_happo")
