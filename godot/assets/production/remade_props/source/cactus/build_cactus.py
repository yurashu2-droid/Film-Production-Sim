"""サボテン（張りぼて）：プール用の棒うき（スポンジの棒）を束ね、結束バンドで締めて、正面だけ緑に塗った物。
    python dougu/bl.py cactus/build_cactus.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
import random
random.seed(7)
start()
LIT, DEEP = mat("green", "#6DB05C"), mat("deep", "#3A7F55")
TIE = mat("tie", "#F4EFDC", .5)
PINK, YEL, SKY = mat("pink", "#EF7F9F"), mat("yellow", "#F3C443"), mat("sky", "#5DB6D8")
WOOD, SAND, TUB = mat("wood", "#C99557"), mat("sand", "#EBCB87"), mat("tub", "#3B6A98", .55)
ROCK, CARD, TAPE = mat("rock", "#D9774C"), mat("card", "#B5834F"), mat("tape", "#C4C9C8", .5)
Y = V((0, 1, 0))


def frame(path):
    n = len(path)
    out = []
    for i in range(n):
        t = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        out.append((path[i], t, Y.cross(t).normalized()))
    return out


def spike(q, d, s, t, ln, big=1.0, bend=0.0):
    """結束バンドの頭（四角い留め具）と、ぴんと残った切れ端。1本の形。"""
    a = (d + t * (random.uniform(.6, 1.1) if d.y < -.6 else random.uniform(-.15, .55)) + s * random.uniform(-.35, .35)).normalized()
    def rect(c, w, h, ax=d):
        return [c + s * (w * x) + t * (h * z) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    w = .0115 * big
    tip = q + d * .014 + a * ln
    return loft([rect(q - d * .006, w, w), rect(q + d * .013, w, w), rect(q + d * .0135, w * .62, w * .45),
                 rect(tip + t * bend, w * .30, w * .22)], TIE, name="tie_tail")


def bundle(path, slots, R, r, ties, thr, dome=True, ln=.05, first_open=False):
    """path に沿って棒を束ねる。slots = [(角度, 色, 先をどこで切るか None=丸める)]。ties = 締める所の番号。"""
    fr = frame(path)
    pin = [.86 if i in ties else 1.05 for i in range(len(path))]
    for ang, col, stop in slots:
        a = math.radians(ang)
        rings, inf = [], []
        last = len(path) if stop is None else stop
        for i in range(last):
            c, t, u = fr[i]
            d = u * math.cos(a) + Y * math.sin(a)
            s = t.cross(d)
            p, rr = c + d * (R * (.5 + .5 * pin[i])), r * pin[i]
            rings.append([p + (d * math.cos(f) + s * math.sin(f)) * rr for f in [math.pi / 3 * j for j in range(6)]])
        c, t, u = fr[last - 1]
        d = u * math.cos(a) + Y * math.sin(a)
        s = t.cross(d)
        if stop is None:
            for b, k in ((38, .97), (72, .80)):
                b = math.radians(b)
                nn, p = d * math.cos(b) + t * math.sin(b), c + d * (R * math.cos(b)) + t * (R * 1.25 * math.sin(b))
                rings.append([p + (nn * math.cos(f) + s * math.sin(f)) * (r * k) for f in [math.pi / 3 * j for j in range(6)]])
        else:                                                         # まっすぐ切った口。真ん中に穴
            p = c + d * R
            for dz, k in ((.0, .45), (-.03, .40)):
                rings.append([p + t * dz + (d * math.cos(f) + s * math.sin(f)) * (r * k) for f in [math.pi / 3 * j for j in range(6)]])
        o = loft(rings, col, name="noodle")
        o.data.materials.append(LIT)
        o.data.materials.append(DEEP)
        for k, f in enumerate(o.data.polygons):
            i, j = divmod(k, 6)
            if i < len(rings) - 1 and f.center.y < thr + (.028 if (i * 5 + j) % 3 == 0 else -.004):
                if stop is None or i < last - 1:
                    f.material_index = 1 if j in (0, 5) else 2
    for i in ties:                                                    # 棒から棒へつないだ結束バンド
        c, t, u = fr[i]
        pts, q = [], []
        for ang, col, stop in slots:
            a = math.radians(ang)
            d = u * math.cos(a) + Y * math.sin(a)
            if stop is not None and i >= stop:
                continue
            e = c + d * (R * (.5 + .5 * pin[i]) + r * pin[i] + .0035)
            pts.append((e, d))
            q.append((e, d, t.cross(d), t))
        if len(slots) == 7:                                           # 1本足りない後ろは、角材の前をまっすぐ渡る
            g = [c + (u * math.cos(math.radians(b)) + Y * math.sin(math.radians(b))) * (R * (.5 + .5 * pin[i])) + Y * (r * pin[i] + .003) for b in (45, 135)]
            pts[4:4] = [(g[0], Y), (g[1], Y)]
        bm = bmesh.new()
        rs = [[bm.verts.new(e + d * x + t * z) for x, z in ((-.004, -.008), (.004, -.008), (.004, .008), (-.004, .008))] for e, d in pts]
        for g, h in zip(rs, rs[1:] + rs[:1]):
            for k in range(4):
                bm.faces.new((g[k], g[(k + 1) % 4], h[(k + 1) % 4], h[k]))
        obj(bm, TIE, "tie_band")
        for e, d, s, t in q:
            spike(e, d, s, t, ln * random.uniform(.8, 1.35))


# --- 胴。後ろの1本は足りず、角材が見えている -------------------------------
zs = [.15, .25, .36, .47, .58, .69, .80, .91, 1.02, 1.13, 1.23, 1.305]
trunk = [V((.018 * math.sin((z - .15) * 3.6) - .012, 0, z)) for z in zs]
bundle(trunk, [(-90, PINK, None), (-45, YEL, None), (0, SKY, None), (45, PINK, 11), (135, YEL, 10), (180, PINK, None), (225, SKY, None)],
       .112, .050, (1, 3, 5, 7, 9), .045, ln=.052)
box((-.004, .012, .70), (.07, .07, 1.32), WOOD, .008, name="post")

# --- 腕。片方は高く「やあ」、片方は重みで少したれている ----------------------
AY = .030
def arm(p):
    return [V((x * .955, AY, z)) for x, z in p]
A5 = lambda a, b: [(-90, YEL, None), (-18, PINK, None), (54, SKY, a), (126, YEL, b), (198, PINK, None)]
hi = arm([(-.10, .728), (-.262, .738), (-.318, .80), (-.330, .895), (-.322, .995), (-.322, 1.095), (-.330, 1.18), (-.334, 1.235)])
bundle(hi, A5(8, 7), .047, .036, (3, 5), .055, ln=.037)
lo = arm([(.10, .528), (.262, .497), (.318, .545), (.332, .635), (.328, .73), (.322, .80)])
bundle(lo, A5(5, 6), .047, .036, (3,), .055, ln=.037)

# --- 裏の支え：斜めの板1枚に両腕をくくる --------------------------------------
BY = .150
ang = math.degrees(math.atan2(.27, .56))
box((0, BY, .645), (.70, .022, .062), WOOD, .005, (0, ang, 0), name="arm_board")
box((-.004, .093, .632), (.066, .096, .084), WOOD, .005, name="spacer")
for x, z in ((-.022, .682), (.016, .612)):
    lathe([(.012, 0), (.012, .004), (.007, .008)], TAPE, 6, (x, BY + .010, z), (-90, 0, 0), name="screw")
for x, z, half in ((-.215, .738, .105), (.215, .508, .105)):           # 腕と板をまとめて締める太いバンド
    s = V((math.cos(math.radians(ang)), 0, -math.sin(math.radians(ang))))
    lo_y, hi_y = AY - .095, BY + .016
    bm = bmesh.new()
    prof = [(lo_y, -.045), (lo_y, .045), (AY, half - .006), (hi_y, .040), (hi_y, -.040), (AY, -half + .006)]
    rs = []
    for y, h in prof:
        w = V((0, y - .5 * (lo_y + hi_y), h)).normalized()
        c = V((x, y, z + h))
        rs.append([bm.verts.new(c + w * p + V((1, 0, 0)) * q) for p, q in ((-.004, -.010), (.004, -.010), (.004, .010), (-.004, .010))])
    for g, h in zip(rs, rs[1:] + rs[:1]):
        for k in range(4):
            bm.faces.new((g[k], g[(k + 1) % 4], h[(k + 1) % 4], h[k]))
    o = obj(bm, TIE, "big_tie")
    paint(o, DEEP, lambda c, n: c.y < .075)                           # 正面は、上から緑に塗ってごまかした
    q = V((x, hi_y, z + .01))
    spike(q, Y, V((1, 0, 0)), V((0, 0, 1)), .07, 1.6, .03)

# --- 頭の花 --------------------------------------------------------------------
def ring(n, rr, z):
    return [(rr[i % 2] * math.cos(math.pi * 2 * i / n), rr[i % 2] * math.sin(math.pi * 2 * i / n), z + (.012 if i % 2 == 0 else 0)) for i in range(n)]
FL, FR = (.022, -.018, 1.440), (24, 14, 0)
loft([ring(12, (.020, .020), -.035), ring(12, (.076, .040), .034), ring(12, (.022, .018), .012)], PINK, loc=FL, rot=FR, name="flower")
lathe([(.022, .008), (.026, .026), (.012, .040)], YEL, 6, FL, FR, name="flower_mid")

# --- 砂の入ったプラ舟（モルタルを練る箱） ----------------------------------------
def rr(w, d, z, c=.07):
    w, d = w / 2, d / 2
    return [(x, y, z) for x, y in ((-w + c, -d), (w - c, -d), (w, -d + c), (w, d - c), (w - c, d), (-w + c, d), (-w, d - c), (-w, -d + c))]
T = .012
loft([rr(.55, .36, 0), rr(.61, .415, .165), rr(.66, .455, .165), rr(.66, .455, .190), rr(.60, .40, .190), rr(.58, .385, .12)], TUB, loc=(0, T, 0), name="tub")
sand = loft([rr(.584, .388, .13), rr(.592, .394, .158), rr(.44, .30, .186, .09), rr(.32, .27, .206, .09)], SAND, loc=(0, T, 0), name="sand")
for x in (-.30, .30):
    box((x * 1.115, T, .162), (.03, .15, .030), TUB, .006, name="grip")
for x in (-.15, .15):                                                 # プラ舟の補強のリブ
    prism([(-.014, .0), (.014, .0), (.014, .168), (-.014, .168)], .02, TUB, (x, T + .192, .003), (-7.5, 0, 0), name="rib")

# --- 正面だけの岩（段ボールの切りぬき。テープでふちに留める） -----------------------
def rock(poly, y, facets, name):
    o = prism(poly, .012, CARD, (0, y, 0), name=name)
    paint(o, ROCK, lambda c, n: n.y < -.9)
    for f in facets:
        prism(f[1], .005, f[0], (0, y - .0075, 0), name=name + "_paint")
rock([(-.345, 0), (.33, 0), (.352, .07), (.30, .150), (.20, .172), (.13, .205), (.02, .176), (-.07, .214), (-.18, .232), (-.27, .172), (-.335, .115)], -.216,
     [(SAND, [(-.18, .232), (-.27, .172), (-.335, .115), (-.25, .135), (-.17, .185), (-.07, .214)]), (SAND, [(.13, .205), (.02, .176), (.12, .166), (.20, .172)]),
      (CARD, [(-.03, .19), (-.045, .15), (-.015, .12), (-.03, .09), (.0, .12), (-.03, .15)])], "rock_back")
rock([(-.30, 0), (-.02, 0), (.0, .05), (-.05, .108), (-.15, .135), (-.25, .088)], -.236,
     [(SAND, [(-.15, .135), (-.25, .088), (-.30, 0), (-.235, .065), (-.145, .098), (-.05, .108)]), (CARD, [(-.12, .07), (-.10, .035), (-.12, 0), (-.085, .035), (-.105, .07)])], "rock_l")
rock([(.05, 0), (.31, 0), (.30, .062), (.23, .105), (.13, .098), (.06, .045)], -.236,
     [(SAND, [(.23, .105), (.13, .098), (.06, .045), (.05, 0), (.085, .04), (.14, .072), (.225, .075), (.30, .062)]), (CARD, [(.20, .055), (.215, .03), (.20, 0), (.235, .03), (.215, .055)])], "rock_r")
for x in (-.21, .24):                                                 # 岩の裏から、ふちへ折り返したテープ
    prism([(-.209, .120), (-.204, .120), (-.204, .191), (-.176, .191), (-.176, .150), (-.171, .150), (-.171, .197), (-.209, .197)], .055, TAPE, (x, 0, 0), (0, 0, 90), name="tape")

# --- 大きさを合わせる ----------------------------------------------------------------
obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
co = [v.co for o in obs for v in o.data.vertices]
lo_, hi_ = [min(c[i] for c in co) for i in range(3)], [max(c[i] for c in co) for i in range(3)]
print("もと", [round(b - a, 3) for a, b in zip(lo_, hi_)])
sh = V((-(lo_[0] + hi_[0]) / 2, -(lo_[1] + hi_[1]) / 2, -lo_[2]))
kz = 1.5 / (hi_[2] - lo_[2])
for o in obs:
    o.data.transform(Matrix.Diagonal((1, 1, kz, 1)) @ Matrix.Translation(sh))
print("ずらし", [round(q, 3) for q in sh], "高さの倍率", round(kz, 3))
fuda(0, .092, "ushiro")
save(HERE, "cactus")
