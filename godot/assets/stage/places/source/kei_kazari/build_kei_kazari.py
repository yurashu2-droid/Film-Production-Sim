"""会社の軽トラの飾りつけ。座標は車のモデル（kei_truck.glb）のまま。前は -Y。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
from mathutils.bvhtree import BVHTree

start()
# 本物の車の面を読む（テープを車の面に沿わせるためだけ。あとで消す）
bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "../../../godot/assets/stage/kei_truck.glb"))
bpy.context.view_layer.update()
_dg = bpy.context.evaluated_depsgraph_get()
_v, _f = [], []
for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    n = len(_v)
    _v += [o.matrix_world @ v.co for v in o.data.vertices]
    _f += [[n + i for i in p.vertices] for p in o.data.polygons]
CAR = BVHTree.FromPolygons(_v, _f)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
for m in list(bpy.data.materials):
    bpy.data.materials.remove(m)

WOOD, HIGE, LITE = mat("wood", "#B5713A"), mat("hige", "#5A2C17", .4), mat("lite", "#8C4B24", .4)
IRON, DARK, TAPE = mat("iron", "#3F4B58", .5), mat("dark", "#23262E"), mat("tape", "#A3AFBA", .4)
RED, YEL, CREAM, TEAL = mat("red", "#B23A2C"), mat("yellow", "#E3AE34"), mat("cream", "#EFE3C2"), mat("teal", "#3F7F85")
BLUE, BLUED, ROPE, HI = mat("blue", "#2F72B8"), mat("blue_d", "#1F4C86"), mat("rope", "#D9B679"), mat("hi", "#FFE6A0", emit=3)

# ---------------------------------------------------------------- 屋根の荷台
for x in (-.55, .55):
    box((x, -.745, 1.798), (.035, .87, .035), IRON, .006, name="ue_rail")
    for y in (-1.12, -.75, -.36):
        box((x, y, 1.757), (.06, .07, .05), DARK, 0, name="ue_foot")
    for y in (-1.15, -.75, -.302):
        box((x, y, 1.87), (.024, .024, .15), IRON, 0, name="ue_post")
    box((x, -.73, 1.945), (.028, .87, .028), IRON, 0, name="ue_guard")
box((0, -.302, 1.945), (1.12, .028, .028), IRON, 0, name="ue_guard")
for i, (y, w, a) in enumerate(((-1.13, 1.18, 0), (-.97, 1.15, .6), (-.80, 1.19, -.8), (-.63, 1.13, 1.0), (-.47, 1.18, 0), (-.345, 1.15, -.4))):
    box((.01 * (-1) ** i, y, 1.827), (w, .10 if i < 5 else .07, .026), CREAM if i == 3 else WOOD, .005, (0, 0, a), name="ue_ita")

# 絵の看板（赤い板に撮影機）
S = 1.985                                                            # 板の真ん中の高さ
for x in (-.19, .19):
    box((x, -1.185, 1.99), (.04, .04, .32), WOOD, 0, name="ue_ashi")
    tube([(x, -1.18, 2.05), (x, -.97, 1.84)], .012, IRON, 5, name="ue_tsukkai")
R0 = (0, 1.5, 0)
def oval(w, h, c):
    return [(-w, -h + c), (-w + c, -h), (w - c, -h), (w, -h + c), (w, h - c), (w - c, h), (-w + c, h), (-w, h - c)]
sg = [prism(oval(.285, .165, .045), .024, YEL, (0, -1.217, S), name="ue_kanban_fuchi"),
      prism(oval(.258, .138, .035), .012, RED, (0, -1.233, S), name="ue_kanban"),
      box((-.035, -1.25, S - .052), (.21, .034, .115), CREAM, .008, name="ue_cam"),
      box((-.035, -1.268, S - .052), (.12, .008, .05), TEAL, 0, name="ue_cam_mado"),
      prism([(.068, -.018), (.105, -.03), (.165, -.062), (.165, .062), (.105, .03), (.068, .018)], .034, CREAM, (0, -1.25, S - .052), bevel=.004, name="ue_lens"),
      box((-.035, -1.246, S - .122), (.05, .02, .03), CREAM, 0, name="ue_cam_ashi")]
for x, r in ((-.095, .058), (.03, .048)):
    z = S + .004 + r
    sg.append(lathe([(r, 0), (r, .026), (r - .012, .032)], YEL, 12, (x, -1.236, z), (90, 0, 0), name="ue_reel"))
    for k in range(3):
        a = math.radians(90 + 120 * k)
        sg.append(lathe([(r * .24, 0), (r * .24, .003)], DARK, 6, (x + r * .5 * math.cos(a), -1.267, z + r * .5 * math.sin(a)), (90, 0, 0), name="ue_reel_ana"))
for o in sg:
    move(o, rot=R0, about=(0, -1.2, S))
for x in (-.19, 0, .19):
    z = S + .16 - x * .026
    lathe([(.022, 0), (.022, .035)], DARK, 6, (x, -1.217, z), name="ue_kuchi")
    lathe([(.018, 0), (.036, .024), (.038, .044), (.024, .07), (.006, .078)], HI, 7, (x, -1.217, z + .032), name="ue_hi")

# ラッパ形の拡声器2つ（右は前にぶつけて、テープで直してある）
def horn(sx, z, out, ins, up):
    x0, y0, k = sx * .40, -.90, []
    p = [(.03, -.10), (.066, -.095), (.07, -.02), (.04, 0), (.043, .09), (.062, .18), (.10, .26), (.148, .315), (.152, .328), (.138, .325), (.09, .262), (.05, .18), (.03, .12)]
    h = lathe(p, out, 12, name="ue_rappa")
    paint(h, IRON, lambda c, n: c.z < 0)
    paint(h, ins, lambda c, n: c.z > .1 and n.z > .25 and math.hypot(c.x, c.y) < .145)
    k.append(h)
    k.append(lathe([(.028, .11), (.034, .16), (.008, .24)], YEL, 8, name="ue_rappa_shin"))
    k.append(lathe([(.048, .055), (.055, .058), (.055, .082), (.048, .085)], IRON, 8, name="ue_rappa_wa"))
    for o in k:
        move(o, loc=(x0, y0, z), rot=(90 - up, 0, sx * 11))
    y = y0 - .07
    box((x0 + sx * .014, y, (z - .03 + 1.83) / 2), (.036, .036, z - .03 - 1.83), WOOD, .005, name="ue_rappa_hashira")
    box((x0, y0 + .02, 1.852), (.10, .20, .03), WOOD, 0, name="ue_rappa_dai")
    tube(curve([(x0, y0 + .09, z), (x0 * .92, y0 + .15, z - .06), (x0 * .85, y0 + .12, 1.90), (x0 * .6, y0 + .06, 1.846)], 2), .009, DARK, 4, name="ue_kooroo")
    return k
horn(-1, 2.165, CREAM, RED, 4)
horn(1, 2.13, TEAL, CREAM, -3)
# 拡声器のコードがつながる増幅器
box((0, -.90, 1.89), (.30, .15, .105), IRON, .010, name="ue_ampu")

# 丸めた青いシート（横に寝かせて、ひも2本）
def roll(x):
    r = .105 + .007 * math.sin(x * 23)
    return [(x, -.452 + r * math.cos(t) * (1 + .06 * math.cos(3 * t)), 1.945 + r * .98 * math.sin(t)) for t in [2 * math.pi * i / 12 for i in range(12)]]
xs = (-.52, -.44, -.31, -.27, -.23, -.08, .08, .23, .27, .31, .43, .53)
rg = []
for x in xs:
    k = .86 if abs(x) in (.27,) else 1
    rg.append([(p[0], -.452 + (p[1] + .425) * k, 1.945 + (p[2] - 1.945) * k) for p in roll(x)])
sheet = loft(rg, BLUE, name="ue_sheet")
paint(sheet, BLUED, lambda c, n: int((math.atan2(c.z - 1.945, c.y + .425) + 9) / .5236) % 4 == 0)
prism([(0, 0), (.36, -.01), (.33, .10), (.02, .11)], .012, BLUED, (-.10, -.552, 1.90), (-8, 0, 0), name="ue_sheet_hashi")
for sx in (-1, 1):
    x = sx * .527
    for r, m in ((.075, BLUED), (.052, BLUE), (.027, DARK)):
        lathe([(r, 0), (r * .96, .012 + (.105 - r) * .22)], m, 10, (x - sx * .006, -.452, 1.945), (0, sx * 90, 0), name="ue_sheet_uzu")
    X = sx * .27
    tube([(X, -.452 + .099 * math.cos(t), 1.945 + .099 * math.sin(t)) for t in [2 * math.pi * i / 12 for i in range(13)]], .013, ROPE, 4, name="ue_himo")
    tube([(X, -.40, 2.035), (sx * .40, -.33, 2.0), (sx * .54, -.305, 1.948)], .010, ROPE, 4, name="ue_himo")

# フィルムの缶（積んだ3つ）と、立てかけた大きなリール
for i, (dx, dy, m) in enumerate(((0, 0, TAPE), (.015, -.01, RED), (-.01, .012, TAPE))):
    z, c = 1.84 + i * .056, (-.23 + dx, -.68 + dy)
    lathe([(.128, 0), (.132, .006), (.132, .03), (.138, .032), (.138, .048), (.128, .056)], m, 12, (*c, z), name="ue_kan")
rl = []
for x in (-.028, .028):
    w = lathe([(.152, -.007), (.152, .007)], YEL, 16, name="ue_reel_big")
    cut(w, *[lathe([(.036, -.03), (.036, .03)], YEL, 6, (.088 * math.cos(a), .088 * math.sin(a), 0), name="t") for a in [math.radians(18 + 72 * k) for k in range(5)]])
    w.name = "ue_reel_big"
    rl.append(move(w, rot=(0, 90, 0), loc=(x, 0, 0)))
rl.append(lathe([(.118, -.022), (.118, .022)], DARK, 14, rot=(0, 90, 0), name="ue_film"))
rl.append(lathe([(.035, -.045), (.035, .045)], RED, 8, rot=(0, 90, 0), name="ue_reel_jiku"))
for o in rl:
    move(o, rot=(0, 13, 0), loc=(-.45, -.712, 1.988))

# たたんだ監督いす（赤い布。半分たたんだ×の足を横から見せる）
ch = []
for x in (-.075, .075):
    for s in (-1, 1):
        ch.append(tube([(x + s * .012, -s * .125, .015), (x + s * .012, s * .125, .245)], .014, WOOD, 4, name="ue_isu_ashi"))
for s in (-1, 1):
    ch.append(box((0, s * .13, .014), (.23, .026, .026), WOOD, 0, name="ue_isu_shita"))
    ch.append(box((0, s * .13, .25), (.21, .026, .024), WOOD, 0, name="ue_isu_za"))
    ch.append(box((.085, s * .13, .355), (.024, .024, .21), WOOD, 0, name="ue_isu_hashira"))
    ch.append(box((-.075, s * .13, .295), (.022, .022, .09), WOOD, 0, name="ue_isu_hashira"))
    ch.append(box((0, s * .13, .345), (.22, .038, .018), WOOD, 0, name="ue_isu_hiji"))
def cloth(pts, x, w):
    return loft([[(x - w, y, z + .006), (x + w, y, z + .006), (x + w, y, z - .006), (x - w, y, z - .006)] for y, z in pts], RED, name="ue_isu_nuno")
ch.append(cloth([(-.135, .262), (-.08, .215), (0, .195), (.08, .215), (.135, .262)], 0, .08))
ch.append(loft([[(.085 + d - .007, y, .375), (.085 + d + .007, y, .375), (.085 + d + .007, y, .47), (.085 + d - .007, y, .47)] for y, d in ((-.148, .0), (-.07, .03), (.07, .03), (.148, .0))], RED, name="ue_isu_senaka"))
for o in ch:
    move(o, loc=(.33, -.66, 1.84), rot=(0, 3, 0))
# 全体を縛るひも（左右の手すりから、缶と、いすの座を越える）
tube(curve([(-.55, -.60, 1.945), (-.47, -.63, 2.06), (-.33, -.65, 2.04), (-.23, -.68, 2.012), (-.08, -.69, 1.99), (.10, -.70, 2.03), (.24, -.70, 2.045), (.33, -.70, 2.045), (.43, -.70, 2.06), (.55, -.70, 1.945)], 3), .010, ROPE, 4, name="ue_himo")
for x, y in ((-.55, -.60), (.55, -.70), (.55, -.302), (-.55, -.302)):
    ball((x, y, 1.945), .026, ROPE, 1, name="ue_musubi")

# ---------------------------------------------------------------- 口ひげ（前の格子）
Y = -1.80
top = [(0, .765), (.05, .80), (.13, .822), (.22, .81), (.31, .765), (.39, .715), (.47, .683), (.545, .683), (.60, .705), (.627, .742), (.628, .775)]
bot = [(.665, .765), (.69, .725), (.68, .67), (.635, .622), (.56, .592), (.47, .583), (.38, .60), (.29, .625), (.20, .635), (.11, .635), (.04, .66), (0, .70)]
def half(s, grow=0.0):
    return [(s * x, z) for x, z in top + bot]
def hbar(s, path, r0, m, yy):
    """毛の流れ：板の上に盛った、先の細い木の筋。"""
    p = curve([(s * x, yy, z) for x, z in path], 3)
    n = len(p) - 1
    o = tube(p, [max(.003, r0 * math.sin(math.pi * (.12 + .84 * i / n)) ** .7) for i in range(n + 1)], m, 4, name="hige_suji")
    return o
for s in (-1, 1):
    b = prism(half(s), .05, HIGE, (0, Y, 0), name="hige")
    bmx = bmesh.new(); bmx.from_mesh(b.data)
    fr = [e for e in bmx.edges if all(v.co.y < Y - .02 for v in e.verts)]
    bmesh.ops.bevel(bmx, geom=fr, offset=.009, segments=1, affect="EDGES", profile=.5)
    bmx.to_mesh(b.data); bmx.free()
    paint(b, LITE, lambda c, n: -.95 < n.y < -.2)
    hbar(s, [(.03, .755), (.13, .785), (.24, .762), (.36, .698), (.48, .655), (.58, .665), (.645, .72)], .013, LITE, Y - .026)
    hbar(s, [(.04, .725), (.14, .738), (.25, .715), (.37, .655), (.48, .622), (.58, .632)], .013, LITE, Y - .026)
    hbar(s, [(.05, .69), (.13, .69), (.22, .675), (.32, .643)], .011, LITE, Y - .026)
    # 裏の留め木と、格子・車の面へ届く足
    for x, y1, z in ((.12, -1.70, .70), (.36, -1.70, .685), (.56, -1.612, .635)):
        box((s * x, (Y + .02 + y1) / 2, z), (.05, y1 - Y - .02, .045), IRON, 0, name="hige_dome")
# まん中の合わせ目を留める鉄の帯とねじ
box((0, Y - .024, .733), (.055, .016, .085), IRON, .004, name="hige_obi")
for z in (.712, .754):
    lathe([(.011, 0), (.011, .005), (.005, .009)], TAPE, 6, (0, Y - .031, z), (90, 0, 0), name="hige_neji")
# 折れた所のテープ巻き（左の先）
s = -1
for a, dx in ((14, 0), (-9, .045)):
    box((s * (.455 + dx), Y - .002, .634), (.042, .076, .122), TAPE, 0, (0, a, 0), name="hige_tape")

# 車の面に沿わせる、つぎ当てのテープ
def tape(x, z, L, w, ang, lift=.004):
    a = math.radians(ang)
    bm, rows, N = bmesh.new(), [], 6
    for i in range(N + 1):
        t = (i / N - .5) * L
        row = []
        for e in (-.5, .5):
            j = t + (.012 if i in (0, N) and e > 0 else 0)            # 手でちぎった、ななめのはし
            px, pz = x + j * math.cos(a) - e * w * math.sin(a), z + j * math.sin(a) + e * w * math.cos(a)
            y = min(CAR.ray_cast(V((px, -4, pz + d)), V((0, 1, 0)))[0].y for d in (-.03, 0, .03))   # 段はまたいで張る
            row += [bm.verts.new((px, y - lift - .003, pz)), bm.verts.new((px, y + .004, pz))]
        rows.append(row)
    for p, q in zip(rows, rows[1:]):
        for i, j in ((0, 2), (2, 3), (3, 1), (1, 0)):
            bm.faces.new((p[i], p[j], q[j], q[i]))
    for r in (rows[0], rows[-1]):
        bm.faces.new((r[0], r[2], r[3], r[1]))
    return obj(bm, TAPE, "tsugi_tape")
tape(-.21, .895, .20, .045, 28)
tape(-.21, .895, .19, .045, -40, .008)
tape(-.20, .455, .25, .045, 5)
tape(-.17, .455, .15, .042, -14, .008)

save(HERE, "kei_kazari", wake=("ue",))
