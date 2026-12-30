"""古い小型フォークリフトと、帯でぐるぐる巻きの大きな招き猫。 python dougu/bl.py souko_tana/build_souko_lift.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from neko import *                                                    # noqa: E402,F403

start()
C = colors()
DARK, YEL2, RED, CREAM, ORANGE = C["dark"], C["yellow"], C["red"], C["white"], C["orange"]
YEL, OLD = mat("body", "#D9A93A", .6), mat("old", "#B98A32", .8)       # くたびれた黄色と、塗りのはげた所
IRON, STEEL = mat("iron", "#87909A", .5), mat("steel", "#565C68", .55)
WOOD, WOOD2 = mat("wood", "#D3A666"), mat("wood2", "#A97842")
LAMP = mat("lamp", "#FFF0B8", .4, 0, .6)


def slab(poly, w, m, bevel, inset=1.0, x=0, name="ita"):
    """横から見た形（(y, z) の並び）を、幅 w の板にする。左右の面は少しすぼめて丸くする。"""
    cy, cz = sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly)
    rs = []
    for a, k in ((-w / 2, inset), (-w / 2 + bevel, 1), (w / 2 - bevel, 1), (w / 2, inset)):
        rs.append([(x + a, cy + (y - cy) * k, cz + (z - cz) * k) for y, z in poly])
    return loft(rs, m, name=name)


def wheel(x, y, r, w, s):
    lathe([(r * .82, -w / 2), (r, -w * .30), (r, w * .30), (r * .82, w / 2)], DARK, 14, (x, y, r * .975), (0, 90, 0), name="taiya")
    lathe([(r * .56, 0), (r * .50, .03), (r * .22, .035), (r * .18, .06)], CREAM, 10, (x + s * (w / 2 - .02), y, r * .975), (0, s * 90, 0), name="hoiru")
    for i in range(5):
        t = i * math.tau / 5
        box((x + s * (w / 2 + .014), y + math.cos(t) * r * .36, r + math.sin(t) * r * .36), (.02, .035, .035), STEEL, 0, name="natto")


# ---- 車体（前 y = -.55、うしろ y = 1.88）
Z0 = .16
for s in (-1, 1):
    wheel(s * .392, -.28, .30, .22, s)
    wheel(s * .392, 1.28, .23, .19, s)
box((0, -.28, .30), (.70, .09, .09), STEEL, 0, name="jiku")
box((0, 1.28, .24), (.70, .09, .09), STEEL, 0, name="jiku")
slab([(-.42, .20), (.95, .20), (.95, .52), (.10, .52), (.02, .62), (-.42, .62)], .66, YEL, .03, .97, name="shatai")
slab([(-.44, .58), (.02, .58), (-.02, .90), (-.16, 1.04), (-.36, 1.04), (-.44, .94)], .74, YEL, .05, .92, name="mae")          # 計器の台
box((0, .28, .535), (.72, .54, .035), STEEL, .008, name="yuka")                                                        # 足をのせる床
for y in (.14, .27, .40):
    box((0, y, .556), (.60, .035, .014), DARK, 0, name="suberi")
for s in (-1, 1):                                                     # 前輪のどろよけ
    pts = [(-.62, .40), (-.55, .56), (-.42, .66), (-.16, .66), (-.02, .58), (.05, .44)]
    inner = [(y * .9 - .028, z - .045) for y, z in reversed(pts)]
    slab(pts + inner, .26, YEL, .02, 1, s * .42, "doroyoke")
    slab([(.05, .20), (.56, .20), (.56, .27), (.05, .27)], .16, STEEL, .01, 1, s * .41, "fumidan")                                                # 乗る段
# 座席の下の機関部のふたと、丸いおもり
slab([(.54, .50), (1.36, .50), (1.36, .86), (1.24, .96), (.62, .96), (.54, .88)], .84, YEL, .05, .94, name="futa")
O = [(-.50, 0), (-.53, .30), (-.46, .56), (-.26, .70), (.26, .70), (.46, .56), (.53, .30), (.50, 0)]
soft(loft([[(x * k, 1.16 + y * q, z) for x, y in O] for z, k, q in ((.19, .90, .86), (.26, 1, .98), (.62, 1, 1.0), (.84, .97, .97), (.96, .84, .84))], YEL, name="omori"), 25)
paint(bpy.data.objects["omori"], OLD, lambda p, n: p.z < .24)
loft([[(x * k, 1.16 + y * k, z) for x, y in O] for z, k in ((.25, .985), (.265, 1.035), (.345, 1.035), (.36, .985))], STEEL, name='banpa')    # 下のふちの鉄の帯
for a in (-1, 0, 1):                                                  # うしろの風穴
    box((a * .15, 1.855, .56), (.075, .03, .26 - .05 * abs(a)), DARK, 0, name="kaza")
for s in (-1, 1):
    ball((s * .385, 1.725, .72), .06, RED, 1, name="bi")
box((0, 1.86, .30), (.16, .06, .09), STEEL, .01, name="kaku")
lathe([(.03, 0), (.03, .12)], IRON, 6, (0, 1.885, .29), name="pin")
box((.20, 1.12, .985), (.30, .24, .05), OLD, .012, (0, 0, 6), name="tsugi")                     # よその車から取った色ちがいの板
box((-.426, .92, .66), (.02, .32, .24), OLD, .006, (3, 0, 0), name="tsugi")
for y, z in ((.80, .57), (1.04, .58), (.80, .75), (1.04, .76)):
    box((-.439, y, z), (.014, .035, .035), IRON, 0, name="byo")
for z in (.62, .69, .76):
    box((.425, .95, z), (.02, .42, .028), DARK, 0, name="kaza")
# ガスの筒（おもりの上に横むき）
soft(lathe([(.06, -.36), (.15, -.29), (.165, -.22), (.165, .22), (.15, .29), (.06, .36)], IRON, 12, (0, 1.52, 1.10), (0, 90, 0), name="gasu"), 40)
for s in (-1, 1):
    box((s * .19, 1.52, 1.03), (.05, .36, .16), STEEL, .008, name="uke")
    lathe([(.174, -.02), (.174, .02)], RED, 12, (s * .19, 1.52, 1.10), (0, 90, 0), name="obi")
tube(curve([(.34, 1.52, 1.10), (.45, 1.50, 1.10), (.44, 1.34, .98), (.34, 1.24, .92)], 2), .022, DARK, 5, "kuda")
# 座席
slab([(.60, .94), (1.04, .94), (1.04, 1.04), (.96, 1.07), (.64, 1.10), (.58, 1.04)], .50, DARK, .04, .9, name="isu")
slab([(.98, 1.02), (1.10, 1.02), (1.22, 1.50), (1.17, 1.55), (1.09, 1.52)], .48, DARK, .04, .92, name="isu")
box((.12, .78, 1.085), (.17, .055, .03), CREAM, .008, (3, 0, 20), name="wata")                        # 破れてわたが出ている
box((-.10, .80, 1.088), (.06, .24, .012), IRON, 0, (4, 0, 25), name="tepu")
box((-.10, .80, 1.09), (.06, .24, .012), IRON, 0, (4, 0, -40), name="tepu")
# ハンドル・レバー
tube([(0, -.12, .98), (0, .10, 1.18)], .028, STEEL, 6, "jiku2")
ring = [(.17 * math.cos(t * math.tau / 12), .17 * math.sin(t * math.tau / 12)) for t in range(12)]
R1 = Matrix.Rotation(math.radians(42), 4, "X")
bm = bmesh.new()
vv = []
for t in range(12):
    a = t * math.tau / 12
    vv.append([bm.verts.new(V((0, .10, 1.18)) + R1.to_3x3() @ V(((.17 + .022 * math.cos(b * math.pi / 2)) * math.cos(a), (.17 + .022 * math.cos(b * math.pi / 2)) * math.sin(a), .022 * math.sin(b * math.pi / 2)))) for b in range(4)])
for t in range(12):
    for b in range(4):
        bm.faces.new((vv[t][b], vv[(t + 1) % 12][b], vv[(t + 1) % 12][(b + 1) % 4], vv[t][(b + 1) % 4]))
obj(bm, DARK, "handoru")
for a in (90, 210, 330):
    d = R1.to_3x3() @ V((.17 * math.cos(math.radians(a)), .17 * math.sin(math.radians(a)), 0))
    tube([V((0, .10, 1.18)), V((0, .10, 1.18)) + d], .014, STEEL, 4, "supoku")
e = V((0, .10, 1.18)) + R1.to_3x3() @ V((.12, .12, .035))
ball(e, .032, RED, 1, name="nigiri")
for i, k in enumerate((RED, YEL2, CREAM)):
    x = .20 + i * .07
    tube([(x, -.16, 1.00), (x, -.05 + i * .015, 1.20)], .010, IRON, 4, "reba")
    ball((x, -.05 + i * .015, 1.21), .026, k, 1, name="reba")
# 頭の守り（4本の柱と、すのこの屋根）
RT = 2.06
for s in (-1, 1):
    tube([(s * .36, -.34, 1.0), (s * .38, -.30, 1.30), (s * .40, -.06, RT - .06), (s * .40, .06, RT - .02)], .032, STEEL, 6, "hashira")
    tube([(s * .40, 1.27, .92), (s * .41, 1.22, 1.55), (s * .40, 1.10, RT - .06), (s * .40, .98, RT - .02)], .032, STEEL, 6, "hashira")
    box((s * .40, .52, RT - .02), (.07, 1.04, .06), YEL, .012, name="yane")
for i in range(7):
    y = .02 + i * .165
    box((0, y, RT - .015), (.80, .055, .045), YEL if i != 4 else OLD, 0, (0, 0, 0 if i != 4 else 2), name="yane")
lathe([(.075, 0), (.075, .02)], DARK, 8, (.27, 1.01, RT - .01), name="tou")
# 目みたいな丸い灯り（屋根の前の角。柱にうでで留める。かたほうは曲がっている）
for s in (-1, 1):
    tilt = 0 if s > 0 else 16
    at = V((s * .40, -.17, 1.80))
    tube([(s * .39, -.12, 1.86), tuple(at)], .02, STEEL, 5, "ude")
    q = lathe([(.05, -.10), (.10, -.05), (.118, .02), (.10, .022)], YEL, 10, tuple(at + V((0, -.04, 0))), (90 + tilt, 0, 0 if s > 0 else -10), name="akarino")
    d = Euler((math.radians(90 + tilt), 0, 0 if s > 0 else math.radians(-10))).to_matrix() @ V((0, 0, 1))
    ball(at + V((0, -.04, 0)) + d * .02, .098, LAMP, 1, (1, .45, 1), (tilt, 0, 0 if s > 0 else -10), name="tama")
# 鏡
tube([(.40, -.02, RT - .05), (.49, -.10, 1.99), (.50, -.12, 1.90)], .012, STEEL, 4, "mimi")
box((.485, -.12, 1.84), (.11, .025, .15), IRON, .012, (0, 0, -12), name="mimi")
# 助手（ハンドルの前の小さな招き猫。首ふりのお守り）
cat(-.20, -.26, 1.035, .24, "white", 180, 1, .1)

# ---- マスト
MY = -.60
for s in (-1, 1):
    box((s * .27, MY, 1.06), (.075, .11, 1.92), STEEL, .012, name="masuto")
    box((s * .195, MY - .02, 1.03), (.05, .08, 1.78), IRON, 0, name="masuto")
    tube([(s * .27, -.36, .84), (s * .27, MY + .03, 1.02)], .034, IRON, 6, "chirudo")
    box((s * .27, MY + .08, .34), (.07, .16, .12), STEEL, 0, name="masuto")
for z, k in ((1.99, STEEL), (1.42, STEEL), (.20, STEEL)):
    box((0, MY + .03, z), (.60, .06, .08), k, .01, name="masuto")
lathe([(.045, .16), (.045, 1.45)], YEL, 8, (0, MY + .01, 0), name="chirinda")
lathe([(.026, 1.44), (.026, 1.90)], IRON, 6, (0, MY + .01, 0), name="chirinda")
box((0, MY, 1.88), (.36, .07, .07), IRON, .01, name="chirinda")
for s in (-1, 1):
    box((s * .10, MY - .035, 1.17), (.03, .016, 1.44), DARK, 0, name="kusari")
# つめの台
FY = MY - .085
for z in (.22, .52):
    box((0, FY, z), (.86, .05, .09), STEEL, .01, name="dai")
for a in (-.40, -.20, 0, .20, .40):
    box((a, FY, .70 if a else .64), (.035, .035, .98 if a else .86), STEEL, 0, name="seate")
box((0, FY, 1.19), (.86, .045, .055), STEEL, .01, name="seate")
F0 = .112
for s in (-1, 1):
    slab([(FY - .02, F0), (FY - .02, .60), (FY - .06, .60), (FY - .06, F0 + .055), (-1.72, F0 + .055), (-1.86, F0 + .035), (-1.86, F0 + .012), (-1.70, F0)], .12, IRON, .012, .99, s * .24, "tsume")

# ---- 荷：パレットと、しま模様の帯で巻かれた大きな招き猫
PW, PD, PZ, PY = 1.06, 1.06, .045, -1.31
for b in (-.44, -.22, 0, .22, .44):
    box((.012 * (b == .22), PY + b, PZ + .135), (PW, .155, .03), WOOD, 0, (0, 0, 1.5 if b == -.22 else 0), name="paretto")
for a in (-.46, 0, .46):
    box((a, PY, PZ + .0725), (.09, PD - .02, .10), WOOD2, 0, name="paretto")
for b in (-.44, 0, .44):
    box((0, PY + b, PZ + .0125), (PW, .14, .025), WOOD, 0, name="paretto")
TOP, H = PZ + .15, 1.40
S12 = [(math.copysign(abs(math.sin(a)) ** .8, math.sin(a)), -math.copysign(abs(math.cos(a)) ** .8, math.cos(a))) for a in (math.radians(15 + 30 * i) for i in range(12))]
RB = [(0, .30, "b"), (.05, .345, "b"), (.16, .372, "b"), (.28, .345, "b"), (.385, .285, "c"), (.445, .285, "h"), (.50, .355, "h"), (.60, .405, "h"), (.72, .40, "h"), (.82, .335, "h"), (.89, .22, "h"), (.92, .10, "h")]
CY = PY + .02
big = cat(0, CY, TOP, H, "white", 0, 1, .10, (.012, .012), S12, RB, elbow=True, name="ookii")
paint(big, DARK, lambda p, n: False)
soft(big, 24)


def at(t, z, off):
    """猫の表面の点。t は一周の 0〜1、z は 0〜1 の高さ"""
    n = 12
    u = (t * n) % n
    i = int(u)
    a, b = V(S12[i]), V(S12[(i + 1) % n])
    p = a.lerp(b, u - i)
    r = width_at(max(0, min(.92, z)), RB)
    d = p.normalized() * off
    return V((p.x * r * H + d.x, CY + p.y * r * .82 * H + d.y, TOP + z * H))


def wrap(z0, tiltx, tilty, w=.062, off=.028, n=24):
    """しまの帯ひと巻き。ななめのしまは、四角を対角で割って塗り分ける"""
    bm = bmesh.new()
    lo, up_, li, ui = [], [], [], []
    for i in range(n):
        t = i / n
        p = at(t, z0, 0)
        z = z0 + tiltx * p.x + tilty * (p.y - CY)
        g = (max(width_at(z + w * k, RB) for k in (0, .25, .5, .75, 1)))
        for L, zz, o in ((lo, z, off), (up_, z + w, off), (li, z, -.03), (ui, z + w, -.03)):
            q = at(t, zz, o)
            L.append(bm.verts.new(q))
    for i in range(n):
        j = (i + 1) % n
        a = i % 2
        f = [bm.faces.new((lo[i], lo[j], up_[i])), bm.faces.new((lo[j], up_[j], up_[i]))]
        f[0].material_index, f[1].material_index = a, 1 - a
        for q in ((up_[i], up_[j], ui[j], ui[i]), (li[i], li[j], lo[j], lo[i])):
            bm.faces.new(q).material_index = a
    # 裏は猫の中なので張らない。向きは外へそろえる
    for f in bm.faces:
        f.normal_update()
        c = f.calc_center_median()
        out = V((c.x, c.y - CY, 0)) if len(f.verts) == 3 else V((0, 0, 1 if any(v in ui for v in f.verts) else -1))
        if f.normal.dot(out) < 0:
            f.normal_flip()
    me = bpy.data.meshes.new("obi")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(YEL2)
    me.materials.append(DARK)
    o = bpy.data.objects.new("obi", me)
    bpy.context.scene.collection.objects.link(o)
    return o


for z, tx, ty in ((.025, .02, 0), (.115, -.035, .02), (.205, .03, 0), (.295, -.03, -.02), (.50, -.03, .0), (.775, .05, .02)):
    wrap(z, tx, ty)
for o in bpy.context.scene.objects:                                      # 帯ごと少し細身に
    if o.name.startswith(('obi', 'ookii')) and o.data.vertices[0].co.y < -.7:
        move(o, scale=(.93, 1, 1))
# はがれてたれた帯のはし（猫の横から床の板へ）
p0 = at(.36, .30, .02)
for i, (a, b) in enumerate(zip([p0, p0 + V((.07, -.02, -.12)), p0 + V((.05, -.05, -.25)), p0 + V((.10, -.04, -.36))], [p0 + V((.07, -.02, -.12)), p0 + V((.05, -.05, -.25)), p0 + V((.10, -.04, -.36))])):
    m = (a + b) / 2
    d = b - a
    box(m, (.012, .085, d.length + .008), (YEL2, DARK)[i % 2], 0, (0, math.degrees(math.atan2(d.x, d.z)) if d.z > 0 else math.degrees(math.atan2(-d.x, -d.z)), 0), name="hashi")
save(HERE, "souko_lift")
