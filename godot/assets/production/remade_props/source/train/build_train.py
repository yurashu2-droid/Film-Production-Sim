"""機関車の正面（書割）  python dougu/bl.py train/build_train.py"""
import os, sys, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
random.seed(4)
BLACK = mat("black", "#343C48", .6)
RED = mat("red", "#C9483B", .65)
CARD = mat("card", "#C79C63", .95)
KRAFT = mat("kraft", "#7D5A36", .95)
WOOD = mat("wood", "#E3C08A", .85)
PLY = mat("ply", "#B9854E", .85)
STEEL = mat("steel", "#A9B4BC", .4, .15)
IRON = mat("iron", "#66717C", .55)
GOLD = mat("gold", "#DDAA3A", .4, .15)
BLUE = mat("blue", "#3E86C0", .55)
TAPE = mat("tape", "#6DB68C", .7)
CREAM = mat("cream", "#F6E7BE", .5)

N, CZ, R = 20, .72, .36                 # 胴の角の数・中心の高さ・半径
YF, YB = -.34, .28                      # 胴の前と後ろ
FWD, BACK, SIDE = (90, 0, 0), (-90, 0, 0), (0, 90, 0)      # 回す形の軸の向き：前・後ろ・+x


def torus(rings, m, name, **k):
    """輪の並びの最後を最初につなぐ（穴のある輪）。"""
    bm = bmesh.new()
    rs = [[bm.verts.new(p) for p in r] for r in rings]
    n = len(rs[0])
    for a, b in zip(rs, rs[1:] + rs[:1]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    return obj(bm, m, name, **k)


def ring(r0, r1, z0, z1, m, n=N, name="ring", ch=0, **k):
    """平たい輪。r0 内、r1 外。ch は外の角の面取り。"""
    pr = [(r0, z0), (r1 - ch, z0)] + ([(r1, z0 + ch), (r1, z1 - ch)] if ch else []) + [(r1 - ch, z1), (r0, z1)]
    return torus([[(r * math.cos(2 * math.pi * (i + .5) / n), r * math.sin(2 * math.pi * (i + .5) / n), z) for i in range(n)] for r, z in pr], m, name, **k)


def ring3(sec, m, n=N, name="ring", **k):
    """断面が三角の輪（見えない側の面を省く）。sec は (半径, 高さ) 3つ。"""
    return torus([[(r * math.cos(2 * math.pi * (i + .5) / n), r * math.sin(2 * math.pi * (i + .5) / n), z) for i in range(n)] for r, z in sec], m, name, **k)


def strut(p, q, w, h, m, up=(0, 0, 1), ch=0, name="strut"):
    """p から q への角材（w 横、h は up の向き）。角は面取り。"""
    p, q = V(p), V(q)
    d = (q - p).normalized()
    s = d.cross(V(up)).normalized()
    u = s.cross(d)
    a, b = w / 2, h / 2
    sec = [(-a + ch, -b), (a - ch, -b), (a, -b + ch), (a, b - ch), (a - ch, b), (-a + ch, b), (-a, b - ch), (-a, -b + ch)]
    if not ch:
        sec = [(-a, -b), (a, -b), (a, b), (-a, b)]
    return loft([[c + s * x + u * y for x, y in sec] for c in (p, q)], m, name=name)


def on(ang, r=R):
    """胴のまわりの点。ang 0 = 真上、+ で +x 側。"""
    a = math.radians(ang)
    return r * math.sin(a), CZ + r * math.cos(a)


def screw(c, m=IRON, r=.012, rot=FWD):
    return lathe([(r, -.004), (r * .7, .007)], m, 5, c, rot, name="screw")


# ---------- 台車（本当に走る所）
DZ = .22
box((0, .03, DZ - .015), (.74, .80, .03), PLY, 0, name="deck")
for x in (-.25, .25):
    for y in (-.21, .37):
        lathe([(.056, -.021), (.056, .021)], IRON, 8, (x, y, .0518), SIDE, name="caster")
        box((x, y, .130), (.056, .062, .118), STEEL, 0, name="fork")
        box((x, y, .187), (.10, .10, .012), STEEL, 0, name="castplate")

# ---------- 胴を支える柱と梁
for x in (-.2, .2):
    strut((x, -.335, DZ - .005), (x, -.335, .437), .05, .05, BLACK, (0, 1, 0), name="post")
    strut((x, .19, DZ - .005), (x, .19, .437), .05, .05, WOOD, (0, 1, 0), name="post")
beam = box((0, -.40, .33), (1.16, .08, .14), RED, .012, name="beam")
paint(beam, WOOD, lambda c, n: n.y > .3)
rear = box((0, .315, .365), (1.06, .05, .05), WOOD, 0, name="rearbeam")
for x in (-.34, .34):
    strut((x, .315, DZ - .005), (x, .315, .345), .05, .05, WOOD, (0, 1, 0), name="post")

# ---------- 両わきの歩み板（すき間のある2枚の板）
for s in (-1, 1):
    for i, (x, w) in enumerate(((.295, .135), (.455, .165))):
        y0, y1 = -.425, .345 + (.05 if i == (s > 0) else 0)
        yp = .10 + .06 * i * s
        box((s * x, (y0 + yp) / 2, .4025), (w, yp - y0, .028), BLACK, 0, name="board")
        box((s * x, (yp + y1) / 2, .4025), (w, y1 - yp, .028), WOOD, 0, name="boardback")
        screw((s * x, .315, .417), IRON, .011, (0, 0, 0))

# ---------- 胴：段ボールの筒。黒ペンキは前だけで、刷毛のあとがぎざぎざ
M = N * 2


def pt(r, i, y, dent=0):
    """N 角形の辺を2つに割った点。"""
    k, t = divmod(i, 2)
    a, b = [V((math.sin(2 * math.pi * (j + .5) / N), math.cos(2 * math.pi * (j + .5) / N))) for j in (k, k + 1)]
    q = (a + (b - a) * t / 2) * r
    if dent and k in (2, 3):                                          # 後ろの角が1か所、折れている
        q *= 1 - dent * (.13 if k * 2 + t in (5, 6, 7) else .07)
    return V((q.x, y, CZ + q.y))


edge = [.10 + random.choice((-.045, -.01, .02, .05)) + .03 * math.sin(i * .35) for i in range(M)]
T = .020
body = torus([[pt(R, i, YF + .01) for i in range(M)], [pt(R, i, edge[i]) for i in range(M)], [pt(R, i, YB, 1) for i in range(M)],
              [pt(R - T / 2, i, YB - .022, .6) for i in range(M)], [pt(R - T, i, YB, 1) for i in range(M)],
              ], CARD, "boiler")
fl = body.data.polygons
for name, k in (("black", 0), ("kraft", 2), ("kraft", 3)):                          # 輪ごとの面は M 枚ずつ並ぶ
    if name not in [q.name for q in body.data.materials]:
        body.data.materials.append(MATS[name])
    for p in list(fl)[k * M:(k + 1) * M]:
        p.material_index = len(body.data.materials) - 1
# 段ボールの波（切り口の中のぎざぎざ）
W = N * 3


def wave(i, off, y):
    a = 2 * math.pi * i / W
    k = math.cos(math.pi / N) / math.cos((a - math.pi / N) % (2 * math.pi / N) - math.pi / N)     # 角ばった筒に沿わせる
    r = (R - T / 2 + (.0045 if i % 2 else -.0045) + off) * k
    d = 1
    deg = math.degrees(a)
    if 45 < deg < 81:
        d = 1 - .10 * math.sin(math.radians((deg - 45) * 5)) ** 1
    return V((r * d * math.sin(a), y, CZ + r * d * math.cos(a)))


torus([[wave(i, o, y) for i in range(W)] for o, y in ((0, YB - .022), (.0025, YB - .003), (-.0025, YB - .003))], CARD, "flute")

# 金の帯（前のふちと、まん中）
ring3([(R - .0008, .022), (R + .010, 0), (R + .010, .045)], GOLD, loc=(0, YF + .055, CZ), rot=FWD, name="band")
ring3([(R - .003, .014), (R + .007, 0), (R + .007, .028)], GOLD, loc=(0, .02, CZ), rot=FWD, name="band")
# 胴の継ぎ目を留める養生テープ
for ang, y, l, tw in ((-63, .20, .17, 7), (-63, .09, .15, -6), (63, .21, .16, -5), (63, .10, .17, 6)):
    x, z = on(ang, R * math.cos(math.pi / N) + .0015)
    box((x, y, z), (l, .045, .006), TAPE, 0, (0, ang, tw), name="tape")

# ---------- 前の壁（丸穴のあるベニヤ）と、中の骨
wall = ring3([(.262, .03), (R + .022, .03), (R + .022, 0)], BLACK, loc=(0, YF + .02, CZ), rot=FWD, name="wall")
paint(wall, PLY, lambda c, n: n.y > .5)
ring3([(.275, 0), (R - T + .004, 0), (R - T + .004, .022)], PLY, loc=(0, .215, CZ), rot=FWD, name="rib")
for ang in (-54, 54, 126, -126):
    x, z = on(ang, .312)
    strut((x, YF + .015, z), (x, .245, z), .035, .035, WOOD, (x, 0, z - CZ), name="stringer")

# ---------- 扉：伏せた金だらい（後ろから見ると中が見える）
F0 = YF - .010
tub = lathe([(.285, -.004), (.304, .004), (.298, .020), (.281, .020), (.248, .088), (.200, .092), (.190, .082), (.112, .082), (.100, .094), (.01, .094),
             (.01, .076), (.238, .076)], STEEL, 16, (0, F0, CZ), FWD, cap=False, name="tub")
# 内と外の輪をつないで閉じる
bm = bmesh.new(); bm.from_mesh(tub.data)
be = [e for e in bm.edges if e.is_boundary]
lo = [e for e in be if (e.verts[0].co.xz - V((0, CZ))).length > .1]
bmesh.ops.bridge_loops(bm, edges=lo)
for y in {round(e.verts[0].co.y, 4) for e in be if e not in lo}:
    bmesh.ops.contextual_create(bm, geom=[e for e in be if e.is_valid and e not in lo and abs(e.verts[0].co.y - y) < 1e-3])
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(tub.data); bm.free()
# たらいの取っ手（左右）
for s in (-1, 1):
    tube(curve([(s * .258, F0 - .034, CZ + .065), (s * .322, F0 - .05, CZ + .052), (s * .330, F0 - .054, CZ), (s * .322, F0 - .05, CZ - .052), (s * .258, F0 - .034, CZ - .065)], 1), .012, IRON, 4, name="tubhandle")
# 木の洗濯ばさみ（ふちをベニヤに留める金具の役）
for ang in (-55, -20, 20, 55, 128, -128):
    c = V((0, F0 - .024, .322))
    ps = [box((0, F0 - .027, .322), (.044, .014, .115), WOOD, 0, (-7, 0, 0), name="peg"),
          box((0, F0 - .010, .331), (.044, .014, .098), WOOD, 0, (5, 0, 0), name="peg"),
          box((0, F0 - .022, .332), (.052, .036, .016), IRON, 0, name="spring")]
    for p in ps:
        move(p, (0, 0, CZ), (0, ang, 0))
# まん中：蛇口のハンドル
yh = F0 - .094
lathe([(.042, -.004), (.024, .016), (.020, .050)], GOLD, 8, (0, yh, CZ), FWD, name="stem")
cl = []
for i in range(16):
    a = 2 * math.pi * i / 16
    r = .066 + .030 * math.cos(4 * a)
    cl.append((r * math.cos(a + .35), r * math.sin(a + .35)))
prism(cl, .026, GOLD, (0, yh - .046, CZ), bevel=.005, name="faucet")
lathe([(.024, 0), (.016, .014)], RED, 8, (0, yh - .058, CZ), FWD, name="cap")

# ---------- 煙突：空き缶 ＋ ポリバケツ。黒ペンキは前から見える所だけ
CY = -.12
can = lathe([(.082, 1.06), (.082, 1.105), (.090, 1.113), (.082, 1.121), (.082, 1.155), (.090, 1.163), (.082, 1.171), (.082, 1.215)], STEEL, 11, (0, CY, 0), name="can")
bk = lathe([(.092, 1.200), (.122, 1.350), (.139, 1.356), (.137, 1.400), (.122, 1.400), (.086, 1.225)], BLUE, 12, (0, CY, 0), name="bucket")
paint(can, BLACK, lambda c, n: c.y < CY + .02)
paint(bk, BLACK, lambda c, n: c.y < CY + (.045 if c.z > 1.352 else .0) + .02 or c.z < 1.23 and n.z > .9)
flg = lathe([(.135, 1.03), (.135, 1.062), (.084, 1.088)], BLACK, 12, (0, CY, 0), name="flange")
for s in (-1, 1):
    lathe([(.014, 0), (.014, .012)], BLUE, 6, (s * .130, CY, 1.365), (0, s * 90, 0), name="ear")
tube(curve([(-.146, CY, 1.365), (-.140, CY + .075, 1.32), (-.07, CY + .150, 1.272), (.07, CY + .150, 1.272), (.140, CY + .075, 1.32), (.146, CY, 1.365)], 2), .007, IRON, 4, name="pail")
box((0, CY + .150, 1.272), (.075, .022, .022), WOOD, 0, name="pailgrip")

# ---------- 前照灯：片手鍋。柄を胴に突き刺す
LZ = 1.215
pan = lathe([(.082, 0), (.098, .100), (.112, .104), (.112, .116), (.090, .116), (.086, .060)], RED, 12, (0, -.285, LZ), FWD, name="pan")
paint(pan, STEEL, lambda c, n: c.y < -.385 or n.y < -.9)
lathe([(.090, .075), (.088, .086), (.050, .104)], CREAM, 12, (0, -.285, LZ), FWD, name="lens")
strut((0, -.315, LZ - .085), (0, -.315, 1.045), .040, .026, BLACK, (0, 1, 0), name="panhandle")
lathe([(.036, 0), (.034, .035)], TAPE, 8, (0, -.315, 1.075), name="tape")
tube(curve([(.03, -.29, LZ - .02), (.05, -.245, LZ - .02), (.075, -.235, 1.14), (.07, -.245, 1.05)], 2), .008, IRON, 4, name="cord")

# ---------- 蒸気だめ：金色のやかん（注ぎ口は後ろ）
KY = .145
ZB = CZ + R - .008
lathe([(.098, ZB), (.112, ZB + .02), (.114, ZB + .060), (.098, ZB + .100), (.066, ZB + .122), (.060, ZB + .122)], GOLD, 11, (0, KY, 0), name="kettle")
lathe([(.066, ZB + .118), (.025, ZB + .142)], GOLD, 11, (0, KY, 0), name="lid")
lathe([(.010, ZB + .138), (.019, ZB + .155), (.012, ZB + .168)], BLACK, 6, (0, KY, 0), name="knob")
tube(curve([(0, KY + .095, ZB + .045), (0, KY + .145, ZB + .068), (0, KY + .170, ZB + .110), (0, KY + .200, ZB + .125)], 2), [.031, .028, .024, .021, .019, .017, .017], GOLD, 7, name="spout")
tube(curve([(-.090, KY, ZB + .095), (-.100, KY, ZB + .165), (-.055, KY, ZB + .215), (.055, KY, ZB + .215), (.100, KY, ZB + .165), (.090, KY, ZB + .095)], 2), .012, BLACK, 4, name="kettlearm")
for s in (-1, 1):                                                     # 胴にしばるテープ
    k = [on(s * a, R + d) for a, d in ((31, -.002), (22, .004), (17.5, .016))] + [(s * .117, ZB + .04), (s * .100, ZB + .102)]
    m2 = [(x + (s * .006 if i > 2 else 0), z + (.006 if i < 3 else 0)) for i, (x, z) in enumerate(k)]
    prism(k + m2[::-1], .05, TAPE, (0, KY, 0), name="tape")

# ---------- 手すり（カーテンレール）
for s in (-1, 1):
    x, z = on(s * 72, R + .042)
    x0, z0 = on(s * 72, R - .012)
    tube([(x0, -.235, z0), (x, -.235, z), (x, .20, z), (x0, .20, z0)], .013, GOLD, 6, name="rail")

# ---------- 緩衝器：ラバーカップ。柄は梁を通りぬけて後ろへ
for s in (-1, 1):
    x = s * .47
    cup = lathe([(.024, .004), (.062, .042), (.076, .082), (.085, .088), (.084, .100), (.066, .100), (.03, .050)], BLACK, 11, (x, -.445, .335), FWD, name="plunger")
    lathe([(.042, 0), (.038, .012)], IRON, 8, (x, -.438, .335), FWD, name="washer")
    lathe([(.009, -.252), (.0145, -.238), (.0145, .015)], WOOD, 6, (x, -.455, .335), FWD, name="stick")

# 梁のまん中：かまぼこ板に星。ねじ2本
box((0, -.446, .335), (.25, .022, .098), WOOD, .008, name="plate")
star = [((.040 if i % 2 == 0 else .017) * math.sin(math.pi * i / 5), (.040 if i % 2 == 0 else .017) * math.cos(math.pi * i / 5)) for i in range(10)]
prism(star, .016, GOLD, (0, -.460, .334), name="star")
for x in (-.095, .095):
    screw((x, -.457, .335))
for x in (-.31, -.23, .23, .31):
    screw((x, -.440, .335), GOLD, .016)

# ---------- 排障器：すのこ2枚をV字に。表だけ赤
for s in (-1, 1):
    tp = lambda t: V((s * (.012 + .47 * t), -.488 + .042 * t, .262))
    bt = lambda t: V((s * (.012 + .52 * t), -.562 + .100 * t, .030))
    nrm = (tp(1) - tp(0)).cross(bt(0) - tp(0)).normalized()
    if nrm.y > 0:
        nrm = -nrm
    for i in range(5):
        t = (i + .5) / 5
        sl = strut(bt(t), tp(t), .068, .018, RED, nrm, 0, name="slat")
        paint(sl, WOOD, lambda c, n: n.dot(nrm) < -.5)
    for k in (.16, .84):                                              # 裏の桟
        a, b = [bt(t).lerp(tp(t), k) - nrm * .020 for t in (.0, 1.0)]
        strut(a, b, .026, .038, WOOD, (0, 0, 1), name="batten")
    strut(bt(.5).lerp(tp(.5), .2) - nrm * .02, (s * .27, -.345, .195), .03, .03, WOOD, name="brace")
    strut(tp(.45) - nrm * .02 + V((0, .0, -.03)), tp(.45) + V((0, .06, .045)), .05, .02, IRON, (0, 1, 0), name="bracket")

# ---------- 飾りの車輪（ベニヤを抜いた輪。床から少し浮く）と棒
WR, WZ, WY = .148, .165, (-.045, .265)
PY, PZ = -.035, .052                                                  # 棒の留め所（車輪の中心から）
for s in (-1, 1):
    for y in WY:
        d = prism([(WR * math.cos(2 * math.pi * i / 8), WR * math.sin(2 * math.pi * i / 8)) for i in range(8)], .024, RED, name="wheel")
        for j in range(6):
            if j == 4:
                continue                                              # つりあい重り（抜かない所）
            a = [math.radians(60 * j + q) for q in (13, 30, 47)]
            cut(d, prism([(.052 * math.cos(a[1]), .052 * math.sin(a[1]))] + [(.116 * math.cos(q), .116 * math.sin(q)) for q in (a[0], a[2])], .06, PLY))
        bm = bmesh.new(); bm.from_mesh(d.data)                        # 彫ったあとの、つぶれた面を直す
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0008)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=.0005)
        print("wheel open", [[tuple(round(q, 3) for q in v.co) for v in e.verts] for e in bm.edges if not e.is_manifold])
        bm.to_mesh(d.data); bm.free()
        paint(d, PLY, lambda c, n: n.y > .5)
        move(d, (s * .475, y, WZ), (0, 0, 90 * s))
        ring(.122, WR + .006, -.016, .016, IRON, 12, loc=(s * .475, y, WZ), rot=SIDE, name="tire")
        lathe([(.036, 0), (.024, .020)], IRON, 6, (s * .485, y, WZ), (0, s * 90, 0), name="hub")
        lathe([(.014, 0), (.014, .066)], GOLD, 6, (s * .48, y + PY, WZ + PZ), (0, s * 90, 0), name="pin")
    ya, yb, z = WY[0] + PY, WY[1] + PY, WZ + PZ
    strut((s * .521, -.27, z), (s * .521, yb, z), .014, .030, WOOD, name="rod")
    for y in (ya, yb):
        lathe([(.030, -.010), (.030, .010)], WOOD, 6, (s * .521, y, z), SIDE, name="rodend")
    # シリンダー：空き缶
    lathe([(.071, 0), (.074, .014), (.066, .022), (.066, .112), (.074, .120), (.071, .134)], STEEL, 9, (s * .490, -.236, .205), FWD, name="cylinder")
for y in WY:
    strut((-.47, y, WZ + .004), (.47, y, WZ + .004), .045, .045, WOOD, name="axle")
strut((-.45, -.300, .170), (.45, -.300, .170), .04, .042, WOOD, name="axle")

# ---------- 押し棒
for s in (-1, 1):
    x = s * .29
    strut((x, .400, DZ - .006), (x, .515, 1.0), .05, .042, WOOD, (0, 1, 0), .006, name="upright")
    a = CZ + .02
    strut((s * .285, .212, a), (s * .285, .475, a), .032, .045, WOOD, name="arm")
    screw((x - s * .0, .490, a), IRON, .013, BACK)
    strut((x, .375, .26), (x, .335, .26), .09, .06, IRON, name="foot")
    lathe([(.031, -.055), (.031, .055)], TAPE, 8, (s * .375, .545, .965), SIDE, name="grip")
    lathe([(.041, -.030), (.041, .030)], TAPE, 8, (x, .537, .965), SIDE, name="lash")
lathe([(.024, -.45), (.024, .45)], PLY, 8, (0, .545, .965), SIDE, name="pushbar")

# ---------- 煙のもと：豚の蚊取り線香（胴の中の棚）
box((0, .13, .482), (.47, .20, .022), PLY, 0, name="shelf")
PZ0, P0 = .605, .02
pig = lathe([(.060, .006), (.108, .055), (.112, .110), (.080, .170), (.080, .186), (.062, .186), (.062, .165), (.085, .120), (.05, .05)], CREAM, 10, (0, P0, PZ0), BACK, name="pig")
sp = [(.010 + .0062 * i) * V((math.cos(i * .785), 0, math.sin(i * .785))) for i in range(9)]
tube([(0, P0 + .04, PZ0 + .002), (0, P0 + .165, PZ0 + .002)] , .005, IRON, 5, name="coilpin")
tube([V((q.x, P0 + .165, PZ0 + q.z)) for q in sp], .0065, TAPE, 5, name="coil")
for s in (-1, 1):
    lathe([(.022, 0), (.027, .055)], CREAM, 6, (s * .055, P0 + .055, .488), name="leg")
    lathe([(.022, 0), (.027, .055)], CREAM, 6, (s * .055, P0 + .135, .488), name="leg")
    prism([(-.026, 0), (.026, 0), (s * .010, .052)], .014, CREAM, (s * .062, P0 + .125, PZ0 + .080), (0, s * 28, 0), name="ear")
    ball((s * .040, P0 + .155, PZ0 + .080), .011, BLACK, 1, name="eye")

fuda(.26, .70, "migi")      # 処理券の場所
save(HERE, "train")
