"""金ピカのフクロウ像。正体は、おすわりしたブタの貯金箱に、段ボールの羽・まゆを付けて金を塗った物。
    python dougu/bl.py idol/build_idol.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
GOLD, LITE, DEEP = mat("gold", "#E2A92E", .38, .25), mat("gold_light", "#F6CF5C", .35, .25), mat("gold_deep", "#A8701F", .5, .2)
STONE, INK, RUBY = mat("stone", "#46586A"), mat("ink", "#2B2A33"), mat("ruby", "#D8263C", .2, 0, .25)
TURQ, PINK, KRAFT = mat("turquoise", "#35B5A5", .3), mat("pink", "#F09AA8", .3), mat("kraft", "#BC8A55")
WOOD, TAPE, BRICK = mat("wood", "#DDB278"), mat("tape", "#CDD3D6", .5), mat("brick", "#B5583F")
S, C, R = lambda d: math.sin(math.radians(d)), lambda d: math.cos(math.radians(d)), math.radians


def two_tone(o, m, region):
    """region（立体）に入っている所だけ m の色に塗り分ける。境目は region の輪郭。"""
    f = copy(o)
    f.data.materials.clear()
    f.data.materials.append(m)
    for p in f.data.polygons:
        p.material_index = 0
    cut(f, region, op="INTERSECT", keep=True)
    cut(o, region)
    return f


# ---------------------------------------------------------------- 台座（木箱。前だけ石の色）
B0, B1, B2 = .036, .130, .160
def plan(pts, z0, z1):                                                # 上から見た塗りの範囲 (x, y)
    return prism(pts, z1 - z0, STONE, (0, 0, (z0 + z1) / 2), (-90, 0, 0))


low = box((0, 0, B0 / 2), (.46, .372, B0), WOOD, .007)
two_tone(low, STONE, plan([(-.3, -.3), (-.3, .05), (-.17, .02), (-.08, .06), (.05, .03), (.15, .07), (.3, .04), (.3, -.3)], -.01, .05))
top = box((0, 0, (B1 + B2) / 2), (.43, .345, B2 - B1), WOOD, .007)
two_tone(top, STONE, plan([(-.3, -.3), (-.3, .07), (-.19, .04), (-.12, .08), (.0, .05), (.12, .09), (.19, .05), (.3, .08), (.3, -.3)], .12, .17))
mid = box((0, 0, (B0 + B1) / 2), (.395, .312, B1 - B0 + .006), WOOD, 0)
cut(mid, box((0, .12, (B0 + B1) / 2), (.345, .22, .30), WOOD, 0))
zig = [(-.3, .0), (.045, .0), (.02, .05), (.06, .075), (.03, .105), (.065, .14), (.05, .2), (-.3, .2)]
fr = two_tone(mid, STONE, move(prism(zig, .6, STONE), rot=(0, 0, 90)))
paint(fr, WOOD, lambda c, q: q.y > .5 and c.y < 0)
# 正面の彫りこみ：段々うずまき。溝の底は金
g, d = .0085, -.156
def groove(pts, sx):
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        yield box((sx * (x0 + x1) / 2, d, (z0 + z1) / 2), (abs(x1 - x0) + g, .012, abs(z1 - z0) + g), GOLD, 0)
fret = [(.060, .053), (.176, .053), (.176, .113), (.100, .113), (.100, .076), (.146, .076), (.146, .092), (.122, .092)]
cut(fr, *[q for sx in (-1, 1) for q in groove(fret, sx)])
cut(fr, prism([(-.047, .083), (0, .121), (.047, .083), (0, .045)], .016, INK, (0, d, 0)))
lathe([(.029, 0), (.029, .006), (.016, .014)], TURQ, 6, (0, -.147, .083), (90, 0, 0))
# 裏：骨とおもしのレンガ、釘
for x in (-.155, .155):
    box((x, .085, .083), (.034, .034, .098), KRAFT, 0)
br = box((.005, .070, B0 + .030), (.21, .085, .064), BRICK, .006, (0, 0, 7))
cut(br, box((.005, .118, B0 + .034), (.13, .02, .026), INK, 0, (0, 0, 7)))
for x in (-.155, .155):
    lathe([(.009, 0), (.009, .004), (.005, .007)], INK, 6, (x, .172, .145), (-90, 0, 0))

# ---------------------------------------------------------------- 胴（ブタの貯金箱）
PROF = [(.156, .100, .095), (.175, .135, .122), (.225, .160, .140), (.295, .167, .144), (.365, .155, .134), (.415, .146, .126),
        (.465, .157, .130), (.525, .160, .130), (.575, .143, .116), (.615, .104, .086), (.634, .050, .042)]
N = 16
body = loft([[(a * S(360 * (i + .5) / N), -b * C(360 * (i + .5) / N), z) for i in range(N)] for z, a, b in PROF], PINK, name="pig")


def at(th, z, off=0.0):
    """胴の面の上の点と外向き。th は正面 0、+X が 90。"""
    for p, q in zip(PROF, PROF[1:]):
        if z <= q[0]:
            break
    t = max(0, min(1, (z - p[0]) / (q[0] - p[0])))
    a, b = p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t
    n = V((S(th) / a, -C(th) / b, 0)).normalized()
    da = ((q[1] - p[1]) * S(th) ** 2 + (q[2] - p[2]) * C(th) ** 2) / (q[0] - p[0])
    n = (n - V((0, 0, da))).normalized()
    return V((a * S(th), -b * C(th), z)) + n * off, n


# お金を入れる口（ふちは盛り上がった焼き物）と、はさまった硬貨
bk0 = copy(body)                                                      # テープを沿わせる時に使う、穴の無い胴
slot = box((0, .124, .515), (.126, .022, .040), PINK, .006)
cut(slot, box((0, .13, .515), (.098, .05, .017), INK, 0))
cut(body, box((0, .13, .515), (.098, .05, .017), INK, 0))
lathe([(.032, -.0035), (.032, .0035)], TAPE, 10, (.012, .148, .515), (-14, 0, 0), name="coin")
edge = [(-.3, .0), (.045, .0), (.045, .17), (.075, .20), (.03, .225), (.06, .25), (.028, .275), (.07, .315), (.03, .345), (.055, .375),
        (.02, .40), (.05, .43), (.03, .46), (.062, .49), (.03, .53), (.055, .56), (.03, .60), (.04, .8), (-.3, .8)]
paintzone = move(prism(edge, .8, GOLD), rot=(0, 0, 90))
two_tone(body, GOLD, paintzone)
# 耳（ブタの耳が、そのままミミズクの羽角になる）
for s in (-1, 1):
    ear = loft([[(s * (.088 + dx * w), .012 + lean + dy, z + s * dx * 0) for dx, dy in ((-1, -.004), (0, -.024), (1, -.004), (.75, .02), (-.75, .02))]
                for z, w, lean in ((.560, .052, 0), (.625, .043, .004))] +
               [[(s * (.128 + dx * .018), .004 + dy * .55, .676) for dx, dy in ((-1, -.004), (0, -.024), (1, -.004), (.75, .02), (-.75, .02))],
                [(s * (.140 + dx * .003), -.008 + dy * .15, .700) for dx, dy in ((-1, -.004), (0, -.024), (1, -.004), (.75, .02), (-.75, .02))]], PINK, name="ear")
    two_tone(ear, GOLD, move(prism([(-.3, .5), (.016, .5), (.024, .60), (.006, .625), (.018, .65), (.0, .8), (-.3, .8)], .8, GOLD), rot=(0, 0, 90)))
# 後ろ：しっぽ、底ぬきのゴムせん
y0 = at(180, .235)[0].y
sp = []
for i in range(15):                                                   # くるんと巻いたしっぽ（平たいうずまき）
    a, k = R(-60 + i * 36), i / 14
    sp.append((.004 + (.012 + .030 * k) * math.cos(a), y0 + .010 + .022 * k ** .5, .238 + (.012 + .030 * k) * math.sin(a)))
soft(tube([(0, y0 - .012, .232)] + sp, [.012] * 9 + [.0115, .011, .0105, .010, .0085, .0065, .003], PINK, 6, "tail"))
p, n = at(180, .345)
tilt = -90 - math.degrees(math.asin(n.z))
lathe([(.043, -.012), (.043, .004), (.037, .009), (.025, .009), (.022, .005)], INK, 10, p, (tilt, 0, 0), name="plug")
box(p + V((0, .012, 0)), (.034, .020, .010), INK, .003, name="tab")


# ---------------------------------------------------------------- 羽（段ボールを1枚ずつ切って、下から重ねる）
def feather(pos, nrm, w, L, m, lift=8, roll=0, ridge=.007, t=.009, back=None, name="feather"):
    """たて長の五角の札。まんなかに折り目。上の辺の真ん中が pos。"""
    bm = bmesh.new()
    k = [(-w, 0), (0, 0), (w, 0), (w * .92, -L * .68), (0, -L), (-w * .92, -L * .68)]
    f = [bm.verts.new((x, -t - (ridge if x == 0 else 0), z)) for x, z in k]
    b = [bm.verts.new((x, 0, z)) for x, z in k]
    bm.faces.new((f[0], f[1], f[4], f[5])); bm.faces.new((f[1], f[2], f[3], f[4]))
    bm.faces.new((b[0], b[1], b[4], b[5])); bm.faces.new((b[1], b[2], b[3], b[4]))
    for i in range(6):
        j = (i + 1) % 6
        bm.faces.new((f[i], f[j], b[j], b[i]))
    o = obj(bm, m, name)
    if back:
        paint(o, back, lambda c, q: q.y > .5)
    yaw = math.atan2(nrm.x, -nrm.y)
    pitch = math.degrees(math.asin(max(-1, min(1, nrm.z))))
    M = Matrix.Translation(pos) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(R(-pitch - lift), 4, "X") @ Matrix.Rotation(R(roll), 4, "Y")
    o.data.transform(M)
    return o


# 胸のうろこ羽
for i, (z, ths) in enumerate([(.238, (-36, -12, 12, 36)), (.283, (-48, -24, 0, 24, 48)), (.328, (-36, -12, 12, 36)), (.370, (-48, -24, 0, 24, 48))]):
    for th in ths:
        q, n = at(th, z, -.004)
        feather(q, n, .033, .062, LITE if i % 2 else GOLD, 9, name="scale")
# 翼
for s in (-1, 1):
    for i, th in enumerate((58, 74, 90, 106, 122)):                    # 長い羽
        q, n = at(s * th, .335, .006 + .004 * (i % 2))
        feather(q, n, .031, (.105, .132, .150, .152, .135)[i], DEEP if i % 2 else GOLD, 9, s * -5, back=KRAFT)
    for i, th in enumerate((60, 80, 100, 118)):
        q, n = at(s * th, .388, .012 + .003 * (i % 2))
        feather(q, n, .033, .088, LITE if i % 2 else GOLD, 9, s * -4, back=KRAFT)
    for i, th in enumerate((68, 88, 108)):                             # 肩
        q, n = at(s * th, .428, -.002 + .004 * (i % 2))
        feather(q, n, .036, .066, GOLD if i % 2 else DEEP, 24, 0, back=KRAFT)


def tape(path, w, m=TAPE, t=.003, name="tape"):
    """(角度, 高さ, 浮き) を通る帯。幅は進む向きと面の向きに直角。"""
    ps = [at(*q) for q in path]
    rings = []
    for i, (p, n) in enumerate(ps):
        d = (ps[min(i + 1, len(ps) - 1)][0] - ps[max(i - 1, 0)][0]).normalized()
        u = n.cross(d).normalized() * w / 2
        rings.append([p - u, p + u, p + u + n * t, p - u + n * t])
    return loft(rings, m, name=name)


for s in (-1, 1):                                                     # 翼を胴に留めるテープ
    tape([(s * 112, .402, .030), (s * 124, .404, .024), (s * 134, .405, .001), (s * 158, .408, .001)], .030)
    tape([(s * 118, .318, .024), (s * 128, .312, .018), (s * 138, .306, .001), (s * 158, .300, .001)], .030)

# ---------------------------------------------------------------- 首かざり（前は宝石、後ろはただのひも）
for i in range(-4, 5):
    th = i * 14
    q, n = at(th, .413 - .028 * C(th * 1.3), .004)
    w = .0185
    o = box((0, 0, 0), (w * 2, .032, .020), DEEP if i % 2 else TURQ, 0, (90, 0, 0), (.74, .66))
    o.data.transform(Matrix.Translation(q) @ Matrix.Rotation(math.atan2(n.x, -n.y), 4, "Z") @ Matrix.Rotation(R(-th * .28), 4, "Y"))
q, n = at(0, .352, .012)
lathe([(.034, -.012), (.034, .006), (.028, .010), (.027, .006)], DEEP, 8, q, (90, 0, 0))
lathe([(.0265, 0), (.0265, .008), (.015, .018)], RUBY, 8, q + V((0, -.004, 0)), (90, 0, 0))
for s in (-1, 1):
    tube([at(s * a, z, .003)[0] for a, z in ((54, .404), (75, .420), (100, .428), (125, .432), (150, .434), (180, .432))], .0048, WOOD, 5, "string")
kn = at(180, .432, .006)[0]
ball(kn, .011, WOOD, 1)
for s in (-1, 1):
    tube([kn, kn + V((s * .020, .010, .006)), kn + V((s * .026, .006, -.030))], .004, WOOD, 5)

# ---------------------------------------------------------------- 顔
EX, EZ = .072, .498
for s in (-1, 1):
    rot = Matrix.Translation((s * EX, -.108, EZ)) @ Matrix.Rotation(R(s * 13), 4, "Z") @ Matrix.Rotation(R(90), 4, "X")
    parts = [lathe([(.060, -.03), (.066, .022), (.064, .038), (.053, .043), (.049, .026)], LITE, 14),     # ふち
             lathe([(.044, .024), (.033, .043), (.020, .046)], RUBY, 10),                      # 宝石
             lathe([(.052, .010), (.052, .0275)], INK, 10),
             lathe([(.0135, .03), (.0125, .049)], INK, 6)]                                       # ひとみ
    rays = []                                                                                                   # 目の回りの羽（放射）
    for k in range(24):
        r = .082 if k % 2 else .066
        rays.append((r * C(k * 360 / 24), r * S(k * 360 / 24)))
    parts.append(move(prism(rays, .030, DEEP), (0, 0, .004), (90, 0, 0)))
    for o in parts:
        o.data.transform(rot)
# 鼻（ブタの鼻。くちばしの根もとのふくらみに見える）
nose = lathe([(.040, -.03), (.044, .030), (.040, .038)], GOLD, 10, (0, -.118, .437), (90, 0, 0), name="snout")
cut(nose, *[ball((s * .029, -.157, .440), .009, INK, 1, (.8, 1, 1.35)) for s in (-1, 1)])
# くちばし（鼻の上からかぶせた段ボールの折り紙）
bk = []
for y, z, w, h in ((-.130, .500, .012, .010), (-.166, .488, .021, .018), (-.184, .455, .021, .020), (-.194, .425, .013, .014), (-.190, .398, .002, .003)):
    bk.append([(-w, y + h, z), (0, y - h * .5, z + h * .3), (w, y + h, z), (w * .5, y + h * 1.7, z - h * .3), (-w * .5, y + h * 1.7, z - h * .3)])
loft(bk, LITE, name="beak")
# まゆ：1枚の段ボール。目の上を斜めに切って、にらませる
bm = bmesh.new()
sec = [(0, .497, .545), (.026, .515, .568), (.070, .541, .592), (.118, .566, .622), (.160, .598, .650)]
cols = [(s * x, lo, hi) for s, r in ((-1, sec[:0:-1]), (1, sec)) for x, lo, hi in r]
rr = []
for x, lo, hi in cols:
    yb = -.170 + 2.6 * x * x
    c = (lo + hi) / 2
    rr.append([(x, yb, lo), (x, yb - .012, c), (x, yb + .012, hi), (x, yb + .034, hi - .002), (x, yb + .024, lo)])
brow = loft(rr, GOLD, name="brow")
paint(brow, KRAFT, lambda c, q: q.y > .6)
# ひたいの宝石
lathe([(.020, -.01), (.020, .006), (.010, .013)], TURQ, 6, (0, -.178, .540), (70, 0, 0))
# まゆを頭に留めるテープ（前の方は金の下に塗りこめてある）
from mathutils.bvhtree import BVHTree                                 # noqa: E402
me = bk0.data
tree = BVHTree.FromPolygons([v.co for v in me.vertices], [list(q.vertices) for q in me.polygons])
bpy.data.objects.remove(bk0)


def head_tape(pts, w, m):
    rings = []
    for x, y, z in pts:                                               # 頭の中心から外へ当てて、面の上に乗せる
        rings.append([])
        for e, h in ((-1, -.003), (1, -.003), (1, .006), (-1, .006)):
            o = V((x + e * w / 2, 0, .53))
            d = V((0, y, z - .53)).normalized()
            q = tree.ray_cast(o, d)[0]
            rings[-1].append(q + d * (h - .001))
    return loft(rings, m, name="tape")


for x in (-.050, .050):
    path = [(x, C(a), .53 + S(a)) for a in (86, 72, 60, 48, 36, 22)]
    head_tape(path, .028, TAPE)

# ---------------------------------------------------------------- 足（台のふちをつかむ）
for s in (-1, 1):
    ball((s * .072, -.100, .186), .046, GOLD, 1, (1, 1, .85))
    for k, a in enumerate((-24, 0, 24)):
        dx = S(a + s * 6)
        x0 = s * .072
        L = 1.0 if k == 1 else .93
        pts = [(x0 + dx * .02, -.105, .186), (x0 + dx * .055, -.105 - .045 * L, .186), (x0 + dx * .085, -.105 - .074 * L, .172), (x0 + dx * .095, -.105 - .083 * L, .152)]
        tube(pts, [.017, .0185, .016, .012], LITE, 5, "toe")
        e = V(pts[3])
        tube([e + V((0, .002, .004)), e + V((0, -.002, -.008)), e + V((0, .004, -.030))], [.0075, .0105, .0012], INK, 5, "claw")

fuda(.045, .083, "migi")
save(HERE, "idol")
