"""ゴムのアヒル（大きすぎる安物のおふろのおもちゃ）。 python dougu/bl.py duck/build_duck.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
YEL, SEAM, WATER = mat("yellow", "#F2C230", .5), mat("seam", "#D9A022", .5), mat("waterline", "#DDAF45", .7)
ORG, MOUTH, INK, WHITE = mat("orange", "#E8742C", .5), mat("mouth", "#7A2A2A"), mat("ink", "#26242B", .6), mat("white", "#F3EFE2", .6)
VINYL, TAPE, RUB, RIM = mat("valve", "#A9D3E0", .4), mat("tape", "#AEB6BC", .5), mat("rubber", "#3C3F49", .8), mat("patchrim", "#D2503F", .7)

# ---- 皮：横に切った輪を下から積む。(高さ, 半分の幅, 前の端, 後ろの端, 後ろのとがり, 尾の持ち上げ)
R = [(.000, .125, -.200, .190, 2.2, 0), (.012, .160, -.248, .245, 2.2, 0), (.048, .194, -.286, .305, 2.1, .1),
     (.095, .207, -.302, .335, 2.0, .3), (.145, .206, -.300, .352, 1.8, .6), (.185, .196, -.288, .366, 1.6, .85),
     (.215, .180, -.272, .378, 1.4, 1), (.238, .155, -.256, .383, 1.3, 1.12), (.254, .128, -.243, .30, 1.4, 1.2),
     (.264, .108, -.234, .13, 1.8, 1), (.278, .098, -.229, -.020, 2, 0),
     (.310, .112, -.246, -.022, 2, 0), (.338, .128, -.262, -.008, 2, 0), (.370, .136, -.270, .000, 2, 0),
     (.404, .135, -.268, -.002, 2, 0), (.436, .123, -.255, -.014, 2, 0), (.463, .101, -.232, -.035, 2, 0),
     (.484, .070, -.202, -.064, 2, 0), (.4955, .034, -.167, -.098, 2, 0)]
N = 8                                    # 片側・前半分の割り
rings = []
for z, rx, f, b, e, up in R:
    mid = f + rx * 1.02 if z > .27 else -.06
    mid = min(mid, (f + b) / 2 + .03) if z > .27 else mid
    def pt(x, back):
        ex = e if back else 2.05
        k = max(0, 1 - (abs(x) / rx) ** ex) ** (1 / ex)
        y = mid + (b - mid) * k if back else mid + (f - mid) * k
        return V((x, y, z + up * 2.0 * max(0, y - .16) ** 2))
    s = min(1, rx / .1)
    ridge = .0045 * s
    xs = [rx * math.sin(math.pi / 2 * i / N) for i in range(1, N + 1)]
    front, back = [], []
    for lst, bk in ((front, 0), (back, 1)):
        d = 1 if bk else -1
        a = pt(.0055 * s, bk) + V((0, d * ridge, ridge * (z > .45)))
        lst += [a, pt(.0085 * s, bk)] + [pt(x, bk) for x in xs[:-1]]
    half = front + [pt(xs[-1], 0)] + back[::-1]
    rings.append(half + [V((-p.x, p.y, p.z)) for p in half[::-1]])
for r in rings:                           # 右の腰：空気が少し抜けたへこみ
    for p in r:
        d = (p - V((.17, .17, .19))).length
        if d < .10:
            p -= V((.9, .35, .3)).normalized() * .030 * (1 - (d / .10) ** 2)
skin = loft(rings, YEL, name="skin")
C = V((0, -.135, .385))                   # 頭の真ん中


def aim(az, el):
    """頭の真ん中から見た向き（az 0=正面、+ は +X 側）"""
    a, e = math.radians(az), math.radians(el)
    return V((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))


def hit(o, p, d):
    ok, at, n, _ = o.ray_cast(p, d)
    assert ok, (p, d)
    return at, n


EYES = [(-33, 14), (33, 14)]              # 型でふくらませた目の土台
for az, el in EYES:
    at, _ = hit(skin, C + aim(az, el) * .4, -aim(az, el))
    cut(skin, ball(at - aim(az, el) * .004, .047, YEL, 2, (1, .32, 1.08), (-el, 0, az)), op="UNION")


def oval(rx, rz, n=14, cx=0, cz=0, wob=0):
    return [(cx + rx * (1 + wob * math.sin(i * 2.4)) * math.cos(2 * math.pi * i / n), cz + rz * (1 + wob * math.sin(i * 2.4)) * math.sin(2 * math.pi * i / n)) for i in range(n)]


def stick_on(poly, m, at, rot, t, name, deep=.07):
    """皮の面にぴったり沿う厚さ t の膜（印刷・テープ・当てゴム）。皮を t だけふくらませ、poly で抜く。"""
    q = copy(skin)
    ns = [v.normal.copy() for v in q.data.vertices]
    for v, n in zip(q.data.vertices, ns):
        v.co += n * t
    cut(q, prism(poly, deep, m, at, rot), op="INTERSECT")
    q.data.materials.clear()
    q.data.materials.append(m)
    q.data.polygons.foreach_set("material_index", [0] * len(q.data.polygons))
    q.name = name
    return q


# ---- 目の印刷：黒・白・黒の3版が、土台とも、おたがいとも、ずれている
PRINT = [((0, 0), (.001, .001), (.006, -.001)), ((.010, -.007), (.004, .000), (.017, .004))]
for (az, el), (b, w, p) in zip(EYES, PRINT):
    at, rot = C + aim(az, el) * .15, (-el, 0, az)
    stick_on(oval(.044, .047, 14, *b), INK, at, rot, .0028, "eye_black")
    stick_on(oval(.037, .040, 14, *w), WHITE, at, rot, .0042, "eye_white")
    stick_on(oval(.0135, .0145, 8, *p), INK, at, rot, .0056, "eye_pupil")

# ---- くちばし：上・口の中・下。色が顔にはみ出している
stick_on([(-.094, .022), (-.07, .034), (-.03, .040), (.022, .036), (.066, .040), (.098, .020), (.090, -.018), (.074, -.040), (.066, -.058), (.055, -.036), (.0, -.047), (-.055, -.040), (-.088, -.016)],
         ORG, (0, -.25, .352), (0, 0, 0), .0014, "bleed", .14)


def bill(rows, m, lift, name):
    rs = []
    for y, w, z, hu, hd in rows:
        r = []
        for i in range(12):
            a = 2 * math.pi * (i + .5) / 12
            c, s = math.cos(a), math.sin(a)
            x = w * math.copysign(abs(c) ** .8, c)
            r.append(V((x, y, z + (hu if s > 0 else hd) * s + lift * (x / .08) ** 2)))
        rs.append(r)
    return loft(rs, m, name=name)


up = bill([(-.215, .076, .352, .036, .010), (-.262, .079, .350, .034, .010), (-.300, .071, .345, .022, .009), (-.338, .072, .341, .014, .009),
           (-.372, .076, .341, .012, .009), (-.392, .062, .344, .010, .008), (-.400, .040, .346, .006, .005)], ORG, .014, "bill_up")
for s in (-1, 1):                         # 鼻の穴（型のくぼみ）
    cut(up, ball((s * .026, -.300, .369), .009, INK, 1, (.8, 1.5, .9), (0, 0, s * 12)))
bill([(-.215, .066, .330, .012, .012), (-.300, .062, .327, .012, .010), (-.352, .058, .327, .010, .008)], MOUTH, .012, "mouth")
bill([(-.215, .068, .308, .010, .018), (-.290, .066, .308, .008, .016), (-.335, .066, .312, .007, .012), (-.360, .054, .316, .006, .009), (-.369, .034, .318, .004, .005)], ORG, .012, "bill_low")

# ---- 羽：型でふくらませた所。先が3枚に割れて、少し浮く
W = [(-.150, .150), (-.128, .185), (-.075, .206), (-.010, .212), (.060, .222), (.120, .246), (.172, .262), (.150, .222), (.176, .204), (.140, .178),
     (.150, .152), (.092, .132), (.020, .104), (-.060, .094), (-.120, .112)]
wc = (-.015, .160)
for s in (-1, 1):
    rs = []
    for k, off in ((1, -.018), (1, .010), (.90, .022), (.55, .028)):
        r = []
        for y, z in W:
            y, z = wc[0] + (y - wc[0]) * k, wc[1] + (z - wc[1]) * k
            yy, zz = min(y, .13), min(z, .205)
            ok, at, _, _ = skin.ray_cast(V((s * .5, yy, zz)), V((-s, 0, 0)))
            x = max(abs(at.x), .165)
            if k == 1 and off < 0:           # 羽の先は薄く
                off += .018 * min(1, max(0, (y - .06) / .06))
            r.append(V((s * min(x + off + .05 * max(0, y - .1), .229), y, z)))
        rs.append(r)
    loft(rs, YEL, name="wing")

# ---- 空気の栓（背中、少し横にずれている）。栓は半分しか入っていない
at, n = hit(skin, V((.045, .10, .6)), V((0, 0, -1)))
q = V((0, 0, 1)).rotation_difference(n).to_euler()
vr = [math.degrees(a) for a in q]
def onv(x, y, z):
    return at + q.to_matrix() @ V((x, y, z))
lathe([(.050, -.014), (.050, .003), (.044, .008), (.027, .009), (.024, .024), (.016, .024), (.016, .004)], VINYL, 10, at, vr, name="valve")
lathe([(.0145, .006), (.0155, .031), (.026, .033), (.026, .040), (.021, .044)], VINYL, 8, at, vr, name="stopper")
sp = [(-.030, .0375), (.010, .0375), (.036, .038), (.052, .030), (.055, .014), (.046, .0045), (.036, .0045)]        # 平たいベルト：ふたの上から台のふちへ、1本
def belt(i):
    p, q0, q1 = V((0, *sp[i])), V((0, *sp[max(i - 1, 0)])), V((0, *sp[min(i + 1, len(sp) - 1)]))
    t = (q1 - q0).normalized()
    nn = V((0, -t.z, t.y)) * .0028
    w = .011
    return [onv(*(p + nn + V((x, 0, 0)))) for x in (-w, w)] + [onv(*(p - nn + V((x, 0, 0)))) for x in (w, -w)]
loft([belt(i) for i in range(len(sp))], VINYL, name="strap")

# ---- 修理のあと
def on(p, d, poly, m, t, name, roll=0, deep=.05):
    """p から d の向きに見て、当たった皮の面に貼る"""
    d = V(d).normalized()
    a, nn = hit(skin, V(p) - d * .5, d)
    az = math.degrees(math.atan2(nn.x, -nn.y))
    el = math.degrees(math.asin(nn.z))
    m4 = Euler((math.radians(-el), 0, math.radians(az)), "XYZ").to_matrix() @ Matrix.Rotation(math.radians(roll), 3, "Y")
    return stick_on(poly, m, a, [math.degrees(x) for x in m4.to_euler()], t, name, deep)


on((-.12, -.2, .135), (.55, .85, -.1), oval(.052, .043, 12, wob=.03), RIM, .002, "patch_rim", 14)       # 自転車のパンク直し
on((-.12, -.2, .135), (.55, .85, -.1), oval(.038, .030, 10), RUB, .0042, "patch", 14)
def strip(l, w):
    return [(-l, -w), (-l + .006, -w * .4), (-l - .003, w * .2), (-l + .004, w), (l, w), (l - .006, w * .3), (l + .003, -w * .3), (l - .003, -w)]
on((.12, .22, .19), (-.8, -.5, -.35), strip(.062, .017), TAPE, .002, "tape1", 40)                        # へこみに貼ったテープ
on((.12, .22, .19), (-.8, -.5, -.35), strip(.058, .017), TAPE, .0045, "tape2", -48)
stick_on([(-.1, -.018), (-.02, -.012), (.02, -.02), (.1, -.014), (.1, .017), (.03, .012), (-.03, .019), (-.1, .013)], TAPE, (0, .340, .285), (-37, 0, 0), .0055, "tail_tape", .22)

# ---- 皮の色：合わせ目と、おふろの湯あか
paint(skin, WATER, lambda c, n: c.z < .048)
paint(skin, SEAM, lambda c, n: abs(c.x) < .0058 and c.z > .002 and abs(n.x) < .75 and c.z < .494)
box((0, -.132, .4945), (.010, .074, .006), SEAM, 0, name="seam_top")

# ---- 奥行ちょうど 0.80、真ん中を原点に
bpy.context.view_layer.update()
ms = [o for o in bpy.context.scene.objects if o.type == "MESH"]
ys = [v.co.y for o in ms for v in o.data.vertices]
k, c = .80 / (max(ys) - min(ys)), (max(ys) + min(ys)) / 2
for o in ms:
    move(o, scale=(k, k, k))
    move(o, loc=(0, -c * k, 0))
print("倍率", k, "ずらし", -c * k)
fuda(.245, .125, "hidari")
save(HERE, "duck")
