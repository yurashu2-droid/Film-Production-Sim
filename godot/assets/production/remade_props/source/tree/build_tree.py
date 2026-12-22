"""張りぼての木。葉は緑に染めた軍手。 python dougu/bl.py tree/build_tree.py"""
import os, sys, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
from mathutils.bvhtree import BVHTree

start()
random.seed(5)
LD, LM, LL = mat("leaf_dark", "#3F7A4C"), mat("leaf", "#5DA050"), mat("leaf_light", "#8FC15A")
BARK, BARKD = mat("bark", "#8A5A3C"), mat("bark_dark", "#5C3B2C")
CARD, WOOD = mat("card", "#C4935C"), mat("wood", "#DDB67C")
WHITE, YEL, RED = mat("glove", "#ECE6D6"), mat("yellow", "#E9B83F"), mat("red", "#D2483B")
IRON, TAPE = mat("iron", "#5F6B78", .5), mat("tape", "#B9C2C6", .5)


def rx(a):
    return Matrix.Rotation(math.radians(a), 3, "X")


def glove(M, body, cuff, s=1.0, curl=14, spread=1.0, curls=None, thumb=None):
    """軍手1つ。手首が -Y、指先が +Y、手の甲が +Z。M で置く。"""
    bm = bmesh.new()

    def rings(rs, cap0=True):
        vs = [[bm.verts.new(p) for p in r] for r in rs]
        n = len(vs[0])
        for a, b in zip(vs, vs[1:]):
            for i in range(n):
                bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
        if cap0:
            bm.faces.new(vs[0])
        bm.faces.new(vs[-1])

    def hexa(y, w, t):
        return [V((x * w / 2, y, z * t / 2)) for x, z in ((-1, 0), (-.72, -1), (.72, -1), (1, 0), (.72, 1), (-.72, 1))]
    rings([hexa(-.062, .094, .044), hexa(-.016, .086, .038), hexa(.098, .124, .044)])

    def finger(root, ang, ln, w, c, one=False):
        R = Matrix.Rotation(math.radians(-ang), 3, "Z")
        p, out, a = V(root), [], 0
        for i, (l, k) in enumerate(((0, 1), (1, .8)) if one else ((0, 1), (.52, 1.04), (.48, .66))):
            a -= c if i else 0
            p = p + R @ rx(a) @ V((0, l * ln, 0))
            q = R @ rx(a - (c / 2 if i == 1 else 0))
            out.append([p + q @ V((x * w * k / 2, 0, z * w * k * .46)) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        rings(out, False)
    for i, (x, a, ln) in enumerate(((-.045, -17, .088), (-.0155, -5, .108), (.0155, 6, .104), (.045, 19, .078))):
        finger((x, .094, 0), a * spread, ln, .029, curls[i] if curls else curl)
    finger((-.040, .030, 0), -50 if thumb is None else thumb, .092, .034, curl * .6 if curls is None else curls[4], True)
    for v in bm.verts:
        v.co *= s
    o = obj(bm, body, "glove")
    paint(o, cuff, lambda c, n: c.y < -.02 * s)
    o.data.transform(M)
    return o


def frame(p, n, d, tilt=0, roll=0):
    """p に、外向き n・指先の向き d で置く行列。"""
    n = V(n).normalized()
    d = (V(d) - n * V(d).dot(n)).normalized()
    R = Matrix((d.cross(n), d, n)).transposed()
    R = Matrix.Rotation(math.radians(roll), 3, n) @ R @ rx(tilt)
    return Matrix.Translation(p) @ R.to_4x4()


def bar(a, b, w, m, t=None, bevel=.004):
    """a から b への角材。"""
    a, b = V(a), V(b)
    o = box((0, 0, 0), (w, t or w, (b - a).length), m, bevel)
    o.data.transform(Matrix.Translation((a + b) / 2) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4())
    return o


def screw(x, y, z, r=.011):
    lathe([(r, -.004), (r, .005)], IRON, 6, (x, y, z), (-90, 0, 0))


# ---- 台 ----
base = prism([(-.33, -.20), (-.22, -.30), (.06, -.32), (.27, -.25), (.35, -.10), (.33, .12), (.22, .22), (.15, .45), (-.15, .45), (-.22, .22), (-.35, .10)],
             .03, WOOD, (0, 0, .015), (-90, 0, 0), .005)
move(base, scale=(1, -1, 1))
bm = bmesh.new(); bm.from_mesh(base.data)
if max(v.co.y for v in bm.verts) < .40:                                 # 後ろ（+Y）に長い側を向ける
    for v in bm.verts:
        v.co.y *= -1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(base.data); bm.free()
# 草色のペンキ：前だけ塗ってある薄い層
zig = [(-.345, .06), (-.26, .11), (-.2, .03), (-.12, .09), (-.05, .02), (.04, .08), (.12, .01), (.2, .10), (.27, .04), (.335, .09)]
front = [(.34, -.10), (.265, -.243), (.06, -.312), (-.215, -.293), (-.322, -.20)]
prism([(x, -y) for x, y in zig + front], .006, LM, (0, 0, .031), (90, 0, 0))

# ---- 幹：前から曲げた殻（後ろは開いている） ----
SEC = [(.03, 0, .0, .215), (.10, 0, 0, .168), (.24, -.005, 0, .138), (.46, -.022, 0, .122), (.68, -.005, 0, .122), (.86, .018, 0, .14), (1.02, .02, 0, .17)]
NA, HALF = 10, 118


def tp(k, i, off=0):
    z, cx, cy, r = SEC[k]
    a = -HALF + 2 * HALF * i / NA
    ridge = (1.06 if i % 2 else .95) if 0 < i < NA else 1
    r = r * ridge - off
    t = math.radians(a + (4 if k % 2 else -4) * (0 < i < NA))
    return V((cx + r * math.sin(t), cy - r * math.cos(t), z))


bm = bmesh.new()
O = [[bm.verts.new(tp(k, i)) for i in range(NA + 1)] for k in range(len(SEC))]
I = [[bm.verts.new(tp(k, i, .02)) for i in range(NA + 1)] for k in range(len(SEC))]
outer = []
for k in range(len(SEC) - 1):
    for i in range(NA):
        outer.append(bm.faces.new((O[k][i], O[k][i + 1], O[k + 1][i + 1], O[k + 1][i])))
        bm.faces.new((I[k][i], I[k + 1][i], I[k + 1][i + 1], I[k][i + 1]))
    for i in (0, NA):
        bm.faces.new((O[k][i], O[k + 1][i], I[k + 1][i], I[k][i]))
for i in range(NA):
    for k in (0, len(SEC) - 1):
        bm.faces.new((O[k][i], O[k][i + 1], I[k][i + 1], I[k][i]))
bm.normal_update()
tag = {}
for j, f in enumerate(outer):
    k, i = divmod(j, NA)
    bare = i in (0, NA - 1) or (i in (1, NA - 2) and (k + (i > 5)) % 3 == 0)
    dark = (i * 5 + k * 3) % 7 in (0, 3) and not bare
    tag[tuple(round(q, 4) for q in f.calc_center_median())] = "bare" if bare else "dark" if dark else "bark"
trunk = obj(bm, CARD, "trunk")
key = lambda c: tag.get(tuple(round(q, 4) for q in c))                 # noqa: E731
lut = [(V(k), v) for k, v in tag.items()]
near = lambda c, w: any(v == w and (V(k) - c).length < .002 for k, v in lut)   # noqa: E731
paint(trunk, BARK, lambda c, n: near(c, "bark"))
paint(trunk, BARKD, lambda c, n: near(c, "dark"))

# 根：台をつかむように張る
for a, ln, h, r in ((-78, .21, .17, .050), (-32, .19, .20, .056), (14, .20, .16, .050), (60, .22, .20, .056), (100, .17, .14, .046)):
    t = math.radians(a)
    d = V((math.sin(t), -math.cos(t), 0))
    side = V((d.y, -d.x, 0)) * .03
    pts = curve([d * .10 + V((0, 0, h + .05)), d * .17 + V((0, 0, h * .55)), d * (.12 + ln * .6) + side + V((0, 0, .055)), d * (.13 + ln) + V((0, 0, .036))], 2)
    q = tube(pts, [r * k for k in (.75, .95, 1.05, .95, .8, .55, .2)], BARK, 5, "root")
    paint(q, BARKD, lambda c, n, d=d: n.z < .1)

# 枝：幹から葉の下へ
paint(tube(curve([(-.02, -.03, .60), (-.13, -.05, .76), (-.25, -.03, .88), (-.31, -.02, 1.02)], 2), [.075, .068, .06, .055, .052, .05, .05], BARK, 6, "branch"), BARKD, lambda c, n: n.z < -.45)
paint(tube(curve([(.02, -.03, .66), (.17, -.04, .78), (.34, -.02, .86), (.47, 0, .98)], 2), [.07, .064, .056, .05, .046, .044, .042], BARK, 6, "branch"), BARKD, lambda c, n: n.z < -.45)
# 切り落とした枝（年輪つき）
st = tube([(.06, -.05, .44), (.15, -.085, .50), (.20, -.10, .545)], [.056, .046, .05], BARK, 8, "stub")
ax = (V((.20, -.10, .545)) - V((.15, -.085, .50))).normalized()
for r, h, m in ((.041, .004, WOOD), (.024, .007, CARD), (.010, .010, WOOD)):
    q = lathe([(r, -.004), (r, h)], m, 8)
    q.data.transform(Matrix.Translation((.20, -.10, .545)) @ ax.to_track_quat("Z", "Y").to_matrix().to_4x4())
prism([(kx0 + .055 * math.cos(math.pi * i / 3), .47 + .07 * math.sin(math.pi * i / 3)) for kx0 in (-.045,) for i in range(6)], .012, BARKD, (0, -.086, 0))
# ふし：盛り上がった輪と、彫りこんだ穴
kx, kz = -.045, .47
cut(trunk, ball((kx, -.135, kz), .043, BARKD, 2, (.8, 1.1, 1.25)))
ring = [(kx + .046 * math.cos(t) * .9, -.122 + .018 * abs(math.cos(t)), kz + .060 * math.sin(t)) for t in [2 * math.pi * i / 9 for i in range(9)]]
bm = bmesh.new()
vs = []
for i, p in enumerate(ring):
    o_ = (V(p) - V((kx, -.115, kz))); o_.y = 0; o_.normalize()
    vs.append([bm.verts.new(V(p) + o_ * a + V((0, b, 0))) for a, b in ((-.012, .02), (-.010, -.014), (.008, -.018), (.026, .016))])
for i in range(9):
    for j in range(4):
        bm.faces.new((vs[i][j], vs[(i + 1) % 9][j], vs[(i + 1) % 9][(j + 1) % 4], vs[i][(j + 1) % 4]))
obj(bm, BARK, "knot")

# ---- 芯の筒と、ベニヤの棚 ----
TY = .035
tb = lathe([(.05, .02), (.05, 1.60)], CARD, 8, (0, TY, 0), name="core")
for z0, r, cx in ((.27, .125, -.006), (.70, .112, 0)):
    pl = [(cx + r * math.sin(math.radians(a)), r * math.cos(math.radians(a))) for a in range(-105, 106, 30)]
    pl = [(x, y) for x, y in pl] + [(cx + r * .9, -.075), (cx - r * .9, -.075)]
    prism(pl, .02, WOOD, (0, 0, z0), (90, 0, 0), name="shelf")
for x in (-.062, .062):                                               # 筒を立てる足もとの当て木
    box((x, .06, .062), (.045, .11, .07), WOOD, 0)
box((0, TY, .50), (.112, .112, .05), TAPE, .015)                       # 筒のつぎ目に巻いたテープ

# ---- 葉の土台：段ボールの殻（1つにつないで、中をくり抜き、後ろを切り落とす） ----
B = [(0, -.01, 1.27, .34), (-.37, .03, 1.15, .235), (.35, .03, 1.29, .245), (.07, .02, 1.50, .215), (-.24, .02, 1.42, .20), (.13, -.21, 1.08, .185), (.48, .04, 1.05, .15)]
YB = .10
mk = lambda k, m: [ball((x, y, z), r - k, m, 2, rot=(20 * i, 33 * i, 47 * i)) for i, (x, y, z, r) in enumerate(B)]   # noqa: E731
crown = mk(0, LD); crown = cut(crown[0], *crown[1:], op="UNION"); crown.name = "crown"
bm = bmesh.new(); bm.from_mesh(crown.data); tree = BVHTree.FromBMesh(bm); bm.free()
inner = mk(.024, CARD); inner = cut(inner[0], *inner[1:], op="UNION")
cut(crown, inner, box((0, YB + .5, 1.2), (2, 1, 2), CARD, 0))
bm = bmesh.new(); bm.from_mesh(crown.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.010)
bmesh.ops.dissolve_limit(bm, angle_limit=.12, verts=bm.verts, edges=bm.edges, delimit={"MATERIAL"})
bm.to_mesh(crown.data); bm.free()
dm = crown.modifiers.new("d", "DECIMATE"); dm.ratio = .55
bpy.context.view_layer.update()
me = bpy.data.meshes.new_from_object(crown.evaluated_get(bpy.context.evaluated_depsgraph_get()))
crown.modifiers.clear(); crown.data = me

# ---- 葉：軍手 ----
def lay(p, n):
    """となりの塊にもぐらない向きをさがす。無ければ None。"""
    d = V((n.x * .9, n.y * .5, -1.0)) if n.z < .85 else V((n.x or .3, n.y - .2, 0))
    for roll in random.sample((-22, -12, 0, 10, 20), 5) + [-40, 38]:
        for tilt in (4, -4, -12):
            M = frame(p + n * .013, n, d, tilt, roll)
            if all((M @ V(q) - V(b[:3])).length > b[3] - .010 for b in B for q in ((0, -.13, -.02), (-.06, .12, 0), (.06, .12, 0), (-.05, .19, -.03), (.05, .19, -.03))):
                return M


cand = []
for bi, (x, y, z, r) in enumerate(B):
    for i in range(140):
        h = 1 - 2 * (i + .5) / 140
        a = i * 2.39996 + bi
        n = V((math.sqrt(1 - h * h) * math.cos(a), math.sqrt(1 - h * h) * math.sin(a), h))
        p = V((x, y, z)) + n * r
        if p.y > .07 or n.z < -.45 or (p - V((.06, -.05, 1.715))).length < .13 or (p - V((-.27, -.17, 1.02))).length < .17:
            continue
        if any((p - V(c[:3])).length < c[3] + .012 for j, c in enumerate(B) if j != bi):
            continue
        M = lay(p, n)
        if M:
            cand.append((p, n, M))
random.shuffle(cand)
cand.sort(key=lambda q: round(-q[1].z * 2 + q[1].y * .8, 0))
pick = []
for q in cand:
    if all(((q[2] @ V((0, .05, 0))) - (o[2] @ V((0, .05, 0)))).length > .190 for o in pick):
        pick.append(q)
print("軍手", len(pick))
for p, n, M in pick:
    m = LL if n.z > .5 else LM
    if random.random() < .22:
        m = LM if m is LL else LL
    glove(M @ Matrix.Translation((0, -.05, 0)), m, LD if m is LM else LM, random.uniform(1.2, 1.36), random.uniform(10, 20), random.uniform(1.0, 1.35))
# てっぺんで手をふる1つ
glove(frame(V((.06, -.03, 1.672)), (.15, 1, 0), (.18, 0, 1)), LL, YEL, 1.0, 5, 1.5)
# りんごをにぎる手（こちらに手のひら）
AP = V((-.27, -.115, .815))
glove(frame(AP + V((0, -.066, .195)), (0, -1, .12), (0, 0, -1)), LL, YEL, 1.1, curls=[24, 24, 24, 24, 16], spread=1.35, thumb=-38)
lathe([(.03, -.05), (.066, -.012), (.060, .034), (.028, .046), (.012, .032)], RED, 8, AP, name="apple")
tube([AP + V((0, 0, .03)), AP + V((.006, 0, .062)), AP + V((.018, 0, .078))], .006, BARKD, 5)

# ---- 後ろ：角材の骨 ----
FY = .105
bar((-.585, FY, 1.14), (.565, FY, 1.14), .045, WOOD, .04, 0)
bar((-.03, FY + .001, 1.0), (-.33, FY + .001, 1.555), .04, WOOD, .034, 0)
bar((.03, FY + .001, 1.0), (.42, FY + .001, 1.50), .04, WOOD, .034, 0)
prism([(-.105, 1.02), (.105, 1.02), (.13, 1.06), (.13, 1.17), (.10, 1.21), (-.10, 1.21), (-.13, 1.17), (-.13, 1.06)], .018, WOOD, (0, FY + .027, 0), bevel=.003, name="gusset")
for x, z in ((-.105, 1.075), (.105, 1.075), (-.09, 1.185), (.09, 1.185)):
    screw(x, FY + .038, z)
for x in (-.45, .45):                                                 # 殻と角材をとめたテープ
    box((x, FY + .003, 1.14), (.05, .050, .055), TAPE, 0)
box((0, TY, 1.38), (.11, .11, .05), TAPE, .015)
# 物干しひも と、染めている途中の軍手
L, R_ = V((-.262, .150, 1.43)), V((.355, .150, 1.418))
mid = lambda t: L.lerp(R_, t) - V((0, 0, .05 * 4 * t * (1 - t)))       # noqa: E731
tube([mid(i / 8) for i in range(9)], .005, IRON, 3, "line")
for e in (L, R_):
    box(e - V((0, .01, 0)), (.05, .05, .022), IRON, 0, (0, 40 if e.x < 0 else -40, 0))
for t, dye, ro in ((.17, 0, 6), (.50, .075, -5), (.84, 0, 4)):
    p = mid(t)
    g = glove(frame(p + V((0, .004, -.055)), (0, 1, 0), (0, 0, -1), 0, ro), WHITE, YEL, .92, 4, 1.1)
    if dye:
        paint(g, LM, lambda c, n, zz=p.z - .055 - dye: c.z < zz)
    for dx in (-.022, .022):
        box(p + V((dx, .004, .003)), (.013, .052, .05), RED, 0)

# ---- 後ろ：筋交いと土のう ----
bar((0, .43, .045), (0, TY + .045, .80), .045, WOOD, .04)
box((0, .405, .055), (.17, .05, .05), WOOD, .005)
box((0, TY + .045, .795), (.118, .06, .05), TAPE, .012)
for x in (-.06, .06):
    screw(x, .431, .055)
bag = [(-.15, .010, .018), (-.135, .045, .034), (-.07, .062, .046), (0, .058, .040), (.07, .064, .046), (.135, .045, .036), (.15, .010, .018)]
sb = loft([[(x, w * math.cos(t), h * math.sin(t)) for t in [2 * math.pi * (j + .5) / 8 for j in range(8)]] for x, w, h in bag], WHITE, name="sandbag")
move(sb, loc=(.02, .30, .072), rot=(0, 0, 8))
move(box((0, 0, 0), (.028, .128, .092), YEL, .012), loc=(.02, .30, .072), rot=(0, 0, 8))

# ---- 大きさを合わせる ----
bpy.context.view_layer.update()
obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
co = [v.co for o in obs for v in o.data.vertices]
lo, hi = [min(c[i] for c in co) for i in range(3)], [max(c[i] for c in co) for i in range(3)]
print("もとの大きさ", [round(b - a, 3) for a, b in zip(lo, hi)], [round(q, 3) for q in lo], [round(q, 3) for q in hi])
k = 1.80 / (hi[2] - lo[2])
kx, ky = [min(max(t / (hi[i] - lo[i]), k * .96), k * 1.04) for i, t in ((0, 1.33), (1, .96))]
S = Matrix.Diagonal((kx, ky, k, 1)) @ Matrix.Translation((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2]))
for o in obs:
    o.data.transform(S)
print("ずらし", [round(q, 3) for q in S.translation], "倍", round(kx, 3), round(ky, 3), round(k, 3))
fuda(S.translation.x, 1.073 * k + S.translation.z, "ushiro")
save(HERE, "tree")
