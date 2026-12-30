"""ゴムのニワトリ： python dougu/bl.py chicken/build_chicken.py"""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
random.seed(11)
SKIN, SHADE, SEAM = mat("skin", "#EFC046", .5), mat("shade", "#DDA035", .55), mat("seam", "#F7DB86", .5)
RED, ORANGE = mat("red", "#CF3D36", .5), mat("orange", "#E27A2E", .5)
WHITE, BLACK = mat("white", "#F6F1E2", .3), mat("black", "#26201F", .3)
MOUTH, TONGUE = mat("mouth", "#5E1C24", .7), mat("tongue", "#E5808A", .5)
TAPE = mat("tape", "#A9A69C", .45)
PLUG = mat("plug", "#D9DCD6", .5)

# ---- 胴・首・頭：1本につながったゴムの袋。左右2枚の型なので、合わせ目が前と後ろの真ん中を通る ----
#      z     cx     cy    横    前    後  前の垂れ
R = [(.206, .000, .012, .026, .024, .022, .000),
     (.214, .000, .010, .056, .056, .048, .006),
     (.236, .000, .008, .080, .088, .066, .018),
     (.268, .002, .006, .090, .100, .071, .024),
     (.298, .004, .006, .088, .096, .070, .028),
     (.315, .003, .007, .083, .083, .068, .029),        # 腹の上のたるみ：胸の皮が前だけかぶさって、笑った口の形の段になる
     (.327, .002, .007, .083, .090, .067, .028),
     (.350, .002, .009, .077, .083, .064, .020),
     (.378, .002, .011, .070, .066, .062, .004),
     (.406, .002, .012, .064, .056, .058, .000),
     (.434, .000, .014, .052, .046, .050, .000),
     (.458, -.002, .015, .039, .036, .040, .000),
     (.482, -.004, .014, .032, .031, .032, .000),
     (.506, -.007, .010, .029, .029, .029, .000),
     (.522, -.009, .008, .036, .036, .035, .003),        # にぎられ続けた首のしわ
     (.533, -.011, .006, .025, .025, .025, .000),
     (.548, -.012, .003, .036, .036, .034, -.003),
     (.559, -.011, .001, .025, .025, .025, .000),
     (.574, -.009, -.001, .034, .034, .033, .003),
     (.588, -.006, -.002, .027, .027, .027, .000),
     (.612, -.003, -.002, .030, .031, .031, .000),
     (.634, .000, -.002, .042, .040, .042, .000),
     (.656, .001, -.002, .055, .050, .052, .000),
     (.684, .002, -.002, .061, .055, .057, .000),
     (.712, .003, -.001, .060, .054, .057, .000),
     (.738, .004, .001, .051, .047, .050, .000),
     (.757, .004, .003, .034, .032, .034, .000),
     (.766, .004, .004, .014, .013, .014, .000)]
HALF = [5, 27, 51, 77, 104, 130, 154, 175]
ANG = [0] + HALF + [180] + [360 - a for a in HALF[::-1]]              # 0 = 正面。0 と 180 が合わせ目のばり
rings = []
for z, cx, cy, rx, rf, rb, dz in R:
    ring = []
    for a in ANG:
        s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
        seam = a in (0, 180)
        k = 1 if seam or z > .75 or z < .21 else random.uniform(.965, 1.035)
        e = .0035 if seam and .21 < z < .75 else 0
        left = -1 if a > 180 else 1                                  # 型ずれ：左右の型が 5 mm 上下にずれている
        s, c = (math.sin(math.radians(a + j)), math.cos(math.radians(a + j))) if (j := 0 if seam or a in (5, 355, 175, 185) else random.uniform(-4, 4)) else (s, c)
        ring.append((cx + s * rx * k, cy - c * ((rf if c > 0 else rb) * k + e), z - dz * max(c, 0) + (0 if seam else left * .003 + (random.uniform(-.005, .005) if .24 < z < .45 and not .29 < z < .33 else 0))))
    rings.append(ring)
body = loft(rings, SKIN, name="body")


def bumps(o, test, n, size=.0062, high=.0045):
    """鳥肌：面の真ん中を小さくふくらませる（羽を抜いた跡）。"""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    fs = [f for f in bm.faces if len(f.verts) == 4 and test(f.calc_center_median()) and min(e.calc_length() for e in f.edges) > .016]
    random.shuffle(fs)
    o.data.materials.append(SHADE)
    front = [f for f in fs if f.calc_center_median().y < -.02]
    back = [f for f in fs if f.calc_center_median().y >= -.02]
    for f in front[:n // 2] + back[:n - n // 2]:
        bmesh.ops.inset_individual(bm, faces=[f], thickness=min(e.calc_length() for e in f.edges) * .28)
        c = f.calc_center_median()
        for v in f.verts:
            v.co = c + (v.co - c).normalized() * size
        r = bmesh.ops.inset_individual(bm, faces=[f], thickness=size * .58, depth=high)
        f.material_index = 1
        for g in r["faces"]:
            g.material_index = 1
    bm.to_mesh(o.data)
    bm.free()


bumps(body, lambda c: .215 < c.z < .43 and abs(c.x) > .012 and not (abs(c.x) > .05 and c.z > .33), 20)


def dip(o, m, at, no, also=lambda c: True):
    """つけ置き塗り：斜めの線で面を割って、その先だけ色を変える。"""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    g = [f for f in bm.faces if also(f.calc_center_median())]
    g = list({v for f in g for v in f.verts}) + list({e for f in g for e in f.edges}) + g
    bmesh.ops.bisect_plane(bm, geom=g, plane_co=at, plane_no=no, dist=1e-5)
    bm.to_mesh(o.data)
    bm.free()
    return paint(o, m, lambda c, n: (c - V(at)).dot(V(no)) > 0 and also(c))


# とさかの赤を塗る時に、頭まではみ出した（右にかたよっている）
dip(body, RED, (.012, .006, .752), (.30, .22, 1), lambda c: c.z > .70)
# 合わせ目のばりは、すれて色がうすい
SEAMX = [(z, cx, dz) for z, cx, _, _, _, _, dz in R]


def on_seam(c, n):
    a, b = next(((p, q) for p, q in zip(SEAMX, SEAMX[1:]) if p[0] - .012 <= c.z + (.0 if c.y > 0 else .006) < q[0] + .012), (SEAMX[0], SEAMX[1]))
    return .215 < c.z < .748 and abs(c.x - (a[1] + b[1]) / 2) < .0052 and abs(n.z) < .95


paint(body, SEAM, on_seam)

# ---- しっぽの付け根（ぼんじり）、もも、手羽：胴とひとつながりに溶けている ----
parts = [loft([[(x + s * r * w, y + 0, z + c * r) for s, c in [(math.sin(2 * math.pi * i / 8), math.cos(2 * math.pi * i / 8)) for i in range(8)]]
               for x, y, z, r, w in ((0, .045, .30, .040, 1.25), (0, .078, .325, .032, 1.3), (.002, .096, .350, .024, 1.4), (.004, .108, .372, .011, 1.5))], SKIN, name="tail")]


def limb(pts, rr, n, m=SKIN, k=2, name="limb"):
    p = curve(pts, k)
    r = [rr[min(i // k, len(rr) - 1)] if i % k == 0 else (rr[i // k] * (1 - i % k / k) + rr[min(i // k + 1, len(rr) - 1)] * (i % k / k)) for i in range(len(p))]
    return tube(p, r, m, n, name)


# もも → ひざ → 細いすね。内またで、右ひざだけ余計に曲がる
LEG = [(1, [(.046, .004, .262), (.054, -.006, .222), (.047, .002, .176), (.038, .020, .140), (.044, .012, .085), (.050, .004, .020)]),
       (-1, [(-.044, .004, .262), (-.056, -.010, .218), (-.043, -.004, .170), (-.030, .014, .132), (-.043, .010, .085), (-.054, .006, .020)])]
for s, p in LEG:
    leg = limb(p, [.038, .044, .026, .0165, .0115, .0135], 8, name="leg")
    # 足の色は、つけ置き塗り。高さが左右でちがい、ふちも斜め
    h = .082 if s > 0 else .098
    dip(leg, ORANGE, (.045 * s, .008, h), (.35 * s, .5, -1))
    parts.append(leg)
# 右の手羽（画面では左）は体にぴったり、左の手羽は「待って」と上がっている
def wing(pts, name):
    """手羽元（太い）→ 手羽中（平たい）→ 手羽先（とがる）。関節で太さが切りかわる。"""
    return limb(pts, [.026, .031, .021, .025, .019, .006], 8, name=name)


parts.append(wing([(-.046, .014, .408), (-.082, .024, .388), (-.110, .030, .350), (-.106, -.002, .322), (-.098, -.036, .304), (-.112, -.066, .276)], "wing"))
parts.append(wing([(.046, .014, .402), (.080, .024, .378), (.104, .030, .346), (.110, -.004, .368), (.108, -.026, .400), (.124, -.032, .440)], "wing"))
cut(body, *parts, op="UNION")

# ---- 口：頭を彫って、上下のくちばしを差しこむ ----
cut(body, ball((.002, -.046, .668), .034, MOUTH, 2, (1.20, 1.15, 1.20)))


def beak(rows, m, name):
    """rows = (y, 真ん中の高さ, 幅, 上のふくらみ, 下のふくらみ, x)"""
    return loft([[(x + w, y, z), (x + w * .72, y, z + u * .72), (x, y, z + u), (x - w * .72, y, z + u * .72), (x - w, y, z),
                  (x - w * .6, y, z - d), (x + w * .6, y, z - d)] for y, z, w, u, d, x in rows], m, name=name)


up = beak([(-.030, .694, .042, .020, .006, .002), (-.056, .697, .039, .020, .006, .002), (-.082, .697, .029, .016, .005, .001), (-.104, .690, .017, .012, .005, .000), (-.115, .676, .006, .008, .004, -.001)], ORANGE, "beak_up")
paint(up, MOUTH, lambda c, n: n.z < -.75 and c.y > -.10)
low = loft([[(x + w, y, z), (x + w * .82, y, z + .005), (x + w * .6, y, z - .004), (x - w * .6, y, z - .004), (x - w * .82, y, z + .005), (x - w, y, z), (x - w * .55, y, z - d), (x + w * .55, y, z - d)]
            for y, z, w, d, x in ((-.024, .650, .043, .017, .001), (-.050, .640, .040, .018, .001), (-.074, .628, .032, .016, .001), (-.096, .616, .017, .011, .001), (-.106, .612, .008, .007, .001))], ORANGE, name="beak_low")
paint(low, MOUTH, lambda c, n: n.z > .6 and abs(c.x - .001) < .010 and c.y > -.10)
# 舌：下くちばしの上に寝て、先だけ横へたれる
tube(curve([(.002, -.030, .652), (.003, -.056, .650), (.013, -.078, .643), (.026, -.090, .626), (.031, -.092, .604)], 2), [.010, .012, .0135, .014, .0145, .014, .0125, .010, .006], TONGUE, 7, "tongue")

# ---- 目：飛び出した玉。黒目は印刷ずれで、左右が別の方を見る。まぶたは片方だけ落ちている ----
def eye(c, r, look, lid):
    c = V(c)
    ball(c, r, WHITE, 2, name="eye")
    d = V(look).normalized()
    p = lathe([(r * .50, r * .60), (r * .47, r * 1.0), (r * .26, r * 1.05)], BLACK, 9, name="pupil")
    p.data.transform(Matrix.Translation(c) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())
    q = ball(c, r * 1.17, SKIN, 2, name="lid")
    h, tx, ty = lid
    cut(q, box(c + V((0, 0, h * r - .1)), (.2, .2, .2), SHADE, 0))
    move(q, rot=(tx, ty, 0), about=c)


eye((-.032, -.040, .729), .0290, (.34, -1, -.36), (.34, 12, 12))
eye((.037, -.036, .731), .0325, (.35, -.9, .42), (.62, -14, 12))

# ---- とさか：頭に差しこんだ板。後ろの山がゴムのくせで倒れている ----
comb = prism([(-.050, -.004), (-.056, .022), (-.046, .036), (-.034, .030), (-.028, .044), (-.016, .064), (-.002, .062), (.004, .042), (.012, .055), (.026, .058), (.036, .044), (.036, .026),
              (.048, .034), (.060, .026), (.060, .010), (.046, -.022), (.020, -.030), (-.02, -.030)], .028, RED, bevel=.005, name="comb")
for v in comb.data.vertices:
    x, y, z = v.co
    t = max(z, 0) / .06
    v.co = V((y * (1 - .2 * t) + .004 + .006 * math.sin(x * 60) * t + .010 * t * t, x * .95 + .002, z + .757))
# 肉ひげ：あごの下に2枚。大きさも向きもちがう
for x, r, a in ((-.016, .017, -10), (.017, .021, 14)):
    move(ball((x, -.054, .607 - r * .7), r, RED, 1, (.78, .55, 1.5), name="wattle"), rot=(0, a, 0), about=(x, -.050, .625))

# ---- 足：太い指3本と後ろ指。1本だけ先が反っている ----
for s, (x, y) in ((1, (.050, .002)), (-1, (-.054, .004))):
    for k, (a, l) in enumerate(((-34, .078), (2, .092), (38, .076), (172, .044))):
        q = math.radians(a * s + (8 if s > 0 else -14))
        d = V((math.sin(q), -math.cos(q), 0))
        up_ = .020 if (s, k) == (1, 1) else 0
        o = V((x, y, .013))
        t = tube([o - d * .006, o + d * l * .45 + V((0, 0, -.002)), o + d * l * .8 + V((0, 0, up_ * .4 - .001)), o + d * l + V((0, 0, up_ - .004))], [.0125, .0105, .0125, .006], ORANGE, 6, "toe")
        for v in t.data.vertices:
            v.co.z = max(v.co.z, 0)

# ---- 後ろ：笛（空気の穴）。胴に開けた穴へはめた、白い輪 ----
C, A = (.026, .073, .258), (-97, 0, -14)
lathe([(.021, -.022), (.021, .003), (.017, .006), (.0105, .006), (.0085, -.002)], PLUG, 10, C, A, name="whistle")
lathe([(.0095, -.008), (.0095, .001)], BLACK, 8, C, A, name="whistle_hole")

# ---- 首のガムテープ：振り回されて裂けた所を、だれかが巻いた。端がはがれている ----
for z, r0, tilt, ph in ((.466, .0415, .005, .6), (.481, .0385, -.004, 1.1)):
    loft([[(-.0045 + r * math.sin(q), .0125 - r * math.cos(q), z + h + tilt * math.sin(q + ph)) for q in [2 * math.pi * k / 11 for k in range(11)]]
          for h, r in ((0, r0 - .002), (.002, r0 + .002), (.022, r0 - .001), (.024, r0 - .005))], TAPE, name="tape")
# はがれた端：巻いた面からそのまま外へ伸びて、たれる
end = [(.028, -.010, .490), (.039, .006, .490), (.051, .016, .493), (.063, .021, .499)]
loft([[(x, y, z - .011), (x + .003, y - .002, z - .011), (x + .003, y - .002, z + .011), (x, y, z + .011)] for x, y, z in end], TAPE, name="tape_end")
fuda(.0, .385, "ushiro")      # 処理券の場所
save(HERE, "chicken")
