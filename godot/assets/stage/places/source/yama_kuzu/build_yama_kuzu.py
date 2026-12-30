"""粗大ごみの山：金物。  python dougu/bl.py yama_kuzu/build_yama_kuzu.py"""
import os, sys, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
from contextlib import contextmanager
start()
random.seed(4)
TEAL, TEAL2 = mat("teal", "#5E8F8C"), mat("teal2", "#477270")
DARK, IRON, STEEL = mat("dark", "#2A2E38"), mat("iron", "#66717B", .5), mat("steel", "#C3CBCF", .4)
RUST, RUST2 = mat("rust", "#B0633A"), mat("rust2", "#74412E")
BRASS, RED, CREAM = mat("brass", "#DDA93C", .45), mat("red", "#B4402F"), mat("cream", "#E6DCC0")
WOOD = mat("wood", "#B98650")


LAST = [0]


@contextmanager
def group(loc=(0, 0, 0), rot=(0, 0, 0), floor=None):
    """この中で作った部品を、まとめて回して動かす。"""
    b = set(bpy.context.scene.objects)
    yield
    new = set(bpy.context.scene.objects) - b
    for o in new:
        move(o, loc, rot)
    if floor is not None:                                              # いちばん低い点を床に合わせる
        z = min(v.co.z for o in new for v in o.data.vertices)
        for o in new:
            move(o, (0, 0, floor - z))
        LAST[:] = [floor - z]


def panel(a, u, v, nu, nv, th, m, dent=None):
    """薄い鉄板。角 a から u・v に張り、dent(s,t) だけ裏へへこむ。"""
    a, u, v = V(a), V(u), V(v)
    n = u.cross(v).normalized()
    bm = bmesh.new()
    g = [[[bm.verts.new(a + u * i / nu + v * j / nv + n * ((dent(i / nu, j / nv) if dent else 0) + k * th)) for j in range(nv + 1)] for i in range(nu + 1)] for k in (0, 1)]
    for k in (0, 1):
        for i in range(nu):
            for j in range(nv):
                q = g[k]
                a1, b1, c1, d1 = q[i][j], q[i + 1][j], q[i + 1][j + 1], q[i][j + 1]
                if (i + j) % 2:
                    bm.faces.new((a1, b1, c1)); bm.faces.new((a1, c1, d1))
                else:
                    bm.faces.new((a1, b1, d1)); bm.faces.new((b1, c1, d1))
    rim = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]
    for p, q in zip(rim, rim[1:] + rim[:1]):
        bm.faces.new((g[0][p[0]][p[1]], g[0][q[0]][q[1]], g[1][q[0]][q[1]], g[1][p[0]][p[1]]))
    return obj(bm, m, "panel")


def rod(a, b, r, m, n=6):
    return tube([a, b], r, m, n, "rod")


def coil(p, r, h, turns, m, lean=(0, 0), w=.011, seg=6):
    k = int(turns * seg)
    pts = []
    for i in range(k + 1):
        t = i / k
        rr = r * (1 - .22 * math.sin(math.pi * t))
        an = 2 * math.pi * i / seg
        pts.append((p[0] + rr * math.cos(an) + lean[0] * t * t, p[1] + rr * math.sin(an) + lean[1] * t * t, p[2] + h * t))
    return tube(pts, w * 1.15, m, 3, "coil")


# ---- へこんだロッカー（2枚戸。右の戸が開いて、よろいが掛かっている）-------------
W, D, H = .86, .42, .70
with group((-.31, -.39, 0), (-9, 7, -10), 0):
    def dd(s, t): return max(0, 1 - math.hypot((s - .45) * 1.5, (t - .42) * 1.7) * 1.7)
    panel((-W / 2, D / 2, 0), (W, 0, 0), (0, 0, H), 3, 2, .016, TEAL2, lambda s, t: .05 * (.2 < s < .5 and t == .5))
    panel((-W / 2, -D / 2, 0), (0, D, 0), (0, 0, H), 4, 5, .016, TEAL, lambda s, t: .085 * dd(s, t))
    panel((W / 2, -D / 2, 0), (0, D, 0), (0, 0, H), 2, 3, -.016, TEAL)
    panel((-W / 2, -D / 2, H), (W, 0, 0), (0, D, 0), 6, 3, -.018, TEAL, lambda s, t: -.05 * max(0, 1 - abs(s - .3) * 4) * (1 - t * .6))
    box((0, 0, .03), (W - .01, D - .01, .05), TEAL2, 0)
    box((0, 0, H / 2), (.02, D - .02, H - .06), TEAL2, 0)
    box((0, -D / 2 + .012, H / 2), (.04, .03, H - .02), TEAL, 0)
    # 左の戸：けられてへこんでいる
    door = panel((-W / 2 + .015, -D / 2 + .004, .05), (.40, 0, 0), (0, 0, H - .085), 5, 6, .016, TEAL, lambda s, t: -.085 * dd(s * .9, t))
    paint(door, TEAL2, lambda c, n: math.hypot(c.x + .23, (c.z - .33)) < .11)
    for z in (.52, .56, .60):
        box((-.215, -D / 2 - .008, z), (.24, .022, .014), DARK, 0, (25, 0, 0))
    box((-.055, -D / 2 - .008, .40), (.028, .03, .10), STEEL, 0)
    # 右の戸：ちょうつがいは右の端
    with group((W / 2 - .01, -D / 2 - .006, 0), (0, 0, 92)):
        d2 = panel((-.40, -.008, .05), (.40, 0, 0), (0, 0, H - .085), 3, 3, .016, TEAL, lambda s, t: -.035 * (1 - s) ** 2 * (t - .3))
        for z in (.52, .56, .60):
            box((-.20, -.018, z), (.24, .024, .014), DARK, 0, (25, 0, 0))
            box((-.20, .012, z), (.24, .014, .014), DARK, 0, (25, 0, 0))
        box((-.36, -.020, .40), (.028, .034, .10), STEEL, 0)
        lathe([(.055, 0), (.055, .008)], CREAM, 8, (-.2, .008, .33), (-90, 0, 0))         # 内側の丸い鏡
        for z in (.14, .60):
            rod((0, .0, z - .04), (0, .0, z + .04), .016, IRON)
    # ハンガーの棒・ハンガー・よろいの胴
    rod((.0, .02, .640), (W / 2 - .006, .02, .640), .012, STEEL)
    ax = .212
    tube(curve([(ax - .012, .02, .625), (ax - .018, .02, .650), (ax, .02, .661), (ax + .02, .02, .645), (ax + .004, .02, .618), (ax, .02, .56)], 2), .007, CREAM, 5)
    tube([(ax - .16, .02, .505), (ax - .07, .02, .555), (ax, .02, .575), (ax + .07, .02, .555), (ax + .16, .02, .505)], [.014, .018, .018, .018, .014], WOOD, 6)
    n = 12
    rings = []
    for z, rx, ry in [(.175, .150, .115), (.215, .118, .09), (.29, .135, .105), (.38, .165, .115), (.46, .165, .105), (.505, .125, .085)]:
        rings.append([(ax + rx * math.cos(2 * math.pi * i / n), .015 + ry * math.sin(2 * math.pi * i / n), z) for i in range(n)])
    loft(rings, STEEL, name="yoroi")
    for s in (-1, 1):
        ball((ax + s * .070, -.070, .415), .080, STEEL, 1, (1, .55, .80), (0, s * 12, 0))    # 胸の筋肉の形
        for z, w in ((.318, .036), (.262, .031)):
            ball((ax + s * .040, -.083, z), w, STEEL, 1, (1, .5, .85))
        for k, (q, m) in enumerate(((1.0, BRASS), (.86, STEEL))):                       # 肩当て（2枚重ね）
            lathe([(.076 * q, 0), (.071 * q, .03), (.045 * q, .062)], m, 8, (ax + s * (.122 - k * .010), .012, .445 + k * .035), (0, s * 24, 0))
    lathe([(.088, 0), (.082, .028)], BRASS, 10, (ax, .012, .500))                        # えり
    lathe([(.070, 0), (.070, .004)], DARK, 10, (ax, .012, .5265))
    loft([[(ax + (p[0] - ax) * e, .015 + (p[1] - .015) * e, z) for p in rings[1]] for z, e in ((.200, 1.10), (.230, 1.08))], RED)   # 帯
    lathe([(.030, 0), (.030, .012), (.014, .02)], BRASS, 6, (ax, -.082, .215), (90, 0, 0))
    for i in range(5):                                                                  # 草ずり（短冊）
        a = math.radians(-90 + (i - 2) * 34)
        box((ax + .150 * math.cos(a), .015 + .118 * math.sin(a), .135), (.078, .018, .12), BRASS if i % 2 else STEEL, 0, (0, 0, math.degrees(a) + 90))
    # 上のふちの赤さび
    for x, w in ((-.40, .10),):
        box((x, -D / 2 + .004, .10), (w * .5, .012, .12), RUST, 0)

LOCK = LAST[0]
# ---- 鉄のベッド（右の足だけ折れて、かたむいている）---------------------------------
L, B = 1.42, .70
with group((.12, .36, .235), (0, 13, 7)):
    for y in (-B / 2, B / 2):
        box((0, y, 0), (L, .035, .06), CREAM, 0)
    for x in (-L / 2 + .02, L / 2 - .02):
        box((x, 0, 0), (.035, B, .055), CREAM, 0)
    for i in range(6):
        rod((-L / 2 + .02 + (i + .7) * .21, -B / 2, .0), (-L / 2 + .02 + (i + .7) * .21, B / 2, .0), .010, IRON, 3)
    for y in (-.17, .0, .17):
        rod((-L / 2, y, .012), (L / 2, y, .012), .010, IRON, 3)
    # 頭の側の枠（左、足つき）
    x = -L / 2 - .01
    with group((x, 0, 0), (0, -5, 0)):
        q = tube(curve([(0, -B / 2, -.40), (0, -B / 2, .10), (0, -B / 2 + .05, .30), (0, 0, .375), (0, B / 2 - .05, .30), (0, B / 2, .10), (0, B / 2, -.38)], 2), .024, CREAM, 5)
        for y in (-.17, 0, .17):
            rod((0, y, 0), (0, y, .345 if y else .37), .011, CREAM, 4)
        for y in (-B / 2 + .005, B / 2 - .005):
            ball((0, y, .13), .036, BRASS, 1)
    # 足の側の枠：外へ倒れた低い枠
    with group((L / 2 - .01, 0, 0), (0, 32, 0)):
        tube(curve([(0, -B / 2, -.03), (0, -B / 2 + .02, .20), (0, 0, .25), (0, B / 2 - .02, .20), (0, B / 2, -.03)], 2), .022, CREAM, 5)
        for y in (-.15, .15):
            rod((0, y, 0), (0, y, .235), .011, CREAM, 4)
    for x, y, h, ln in ((-.44, .17, .19, (-.02, .03)), (-.20, -.17, .16, (0, -.03)), (.26, .17, .23, (.05, .05)), (.42, -.17, .15, (.03, 0))):
        coil((x, y, .005), .058, h, 3, STEEL, ln)
    # 破れた布団の切れ端（しま）
    for i in range(5):
        panel((-.62 + i * .075, .02 + (i % 2) * .03, .03), (.075, 0, 0), (0, .37, 0), 1, 3, .035, RED if i % 2 else CREAM, lambda s, t: -.03 * (t in (0, 1)))
    # とび出したばねの上の、やかん
    coil((.12, -.17, .005), .068, .235, 3, STEEL, (.03, -.02), .013)
KP = Matrix.Translation((.12, .36, .235)) @ Euler((0, math.radians(13), math.radians(7))).to_matrix().to_4x4() @ V((.13, -.185, .238))
with group(KP, (9, 21, 30)):
    lathe([(.095, -.004), (.125, .02), (.135, .07), (.115, .13), (.06, .165), (.055, .17)], BRASS, 10)
    lathe([(.066, .163), (.05, .182), (.012, .187), (.012, .20), (.022, .208), (.012, .222)], IRON, 6)
    tube([(.115, 0, .05), (.18, 0, .08), (.215, 0, .15), (.245, 0, .165)], [.034, .024, .018, .017], BRASS, 6)
    tube(curve([(-.10, 0, .13), (-.095, 0, .22), (0, 0, .262), (.095, 0, .22), (.10, 0, .13)], 2), .012, DARK, 5)
    box((0, -.128, .075), (.07, .025, .05), RUST, 0)

# ---- 自転車の車輪（ロッカーの戸とベッドに、もたれている）-----------------------------
with group((.70, .02, 0), (-36, 0, 14), 0):
    R = .275
    ring = [(R * math.cos(a), .02 * math.sin(2 * a), R * math.sin(a)) for a in [2 * math.pi * i / 16 for i in range(16)]]

    def torus(pts, r, m, k):
        rs = []
        for i, p in enumerate(pts):
            d = V((p[0], 0, p[2])).normalized()
            rs.append([V(p) + d * r * math.cos(2 * math.pi * j / k) + V((0, r * math.sin(2 * math.pi * j / k), 0)) for j in range(k)])
        o = loft(rs + [rs[0]], m, cap=False)
        b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5); b.to_mesh(o.data); b.free()
        return o
    torus(ring, .026, DARK, 4)
    torus([V(p) * .91 for p in ring], .014, STEEL, 4)
    for i in range(12):
        if i in (4, 5):
            continue
        a = 2 * math.pi * i / 12
        rod((.0, .022 * (-1) ** i, 0), (R * .92 * math.cos(a), 0, R * .92 * math.sin(a)), .0065, STEEL, 3)
    rod((.01, 0, .0), (.10, -.03, .16), .0065, STEEL, 3)
    rod((0, -.055, 0), (0, .055, 0), .024, IRON, 8)
    lathe([(.062, 0), (.062, .012)], RUST, 9, (0, .045, 0), (90, 0, 0))

# ---- 曲がった管 -------------------------------------------------------------------
def pipe(pts, r, m, k=2):
    p = curve(pts, k)
    tube(p, r, m, 7)
    for a, b in ((p[0], p[1]), (p[-1], p[-2])):
        d = (V(b) - V(a)).normalized()
        tube([V(a) - d * .012, V(a) + d * .035], r * 1.45, IRON, 8)
        tube([V(a) - d * .016, V(a) - d * .011], r * .8, DARK, 8)


with group(floor=0):
    pipe([(1.02, -.33, .07), (.62, -.62, .072), (.36, -.78, .10), (.12, -.80, .30), (.17, -.77, .46)], .052, RUST)
with group(floor=0):
    pipe([(-1.0, .20, .07), (-.86, -.06, .17), (-.84, -.02, .52), (-.66, .05, .74), (-.42, -.0, .74)], .042, RUST2)
# ---- うしろ：鉄の放熱器と、折れた波板 --------------------------------------------------
with group((.32, .84, .005), (14, 0, -8), 0):
    for i in range(5):
        box((-.24 + i * .12, 0, .20), (.092, .10, .38), CREAM if i != 2 else RUST, .024)
    for z in (.07, .33):
        rod((-.33, 0, z), (.33, 0, z), .030, IRON, 7)
    for x in (-.25, .25):
        box((x, 0, .012), (.05, .12, .04), IRON, 0)


def wave(prof, nx, wd, m, loc, rot):
    rows = [[(-wd / 2 + wd * i / nx, y, z + (.018 if i % 2 else -.018)) for i in range(nx + 1)] for y, z in prof]
    bm = bmesh.new()
    a = [[[bm.verts.new((p[0], p[1], p[2] + k * .010)) for p in r] for r in rows] for k in (0, 1)]
    for k in (0, 1):
        for r, s in zip(a[k], a[k][1:]):
            for i in range(nx):
                bm.faces.new((r[i], r[i + 1], s[i + 1], s[i]))
    for r0, r1 in ((a[0][0], a[1][0]), (a[0][-1], a[1][-1]), ([r[0] for r in a[0]], [r[0] for r in a[1]]), ([r[-1] for r in a[0]], [r[-1] for r in a[1]])):
        for i in range(len(r0) - 1):
            bm.faces.new((r0[i], r0[i + 1], r1[i + 1], r1[i]))
    return obj(bm, m, "namiita", loc, rot)


wv = wave([(-.48, .37), (-.12, .30), (.06, .20), (.42, .035)], 10, .72, RUST, (-.42, .52, 0), (0, 0, 12))
paint(wv, TEAL, lambda c, n: c.y > .57 and c.x < -.30)
random.seed(8)
J = {(i, j): random.uniform(-.045, .06) for i in range(8) for j in range(8)}
panel((-.35, .10, .10), (1.0, .10, -.07), (-.04, .54, 0), 5, 4, .012, RUST2, lambda s, t: J[round(s * 5), round(t * 4)])   # くしゃくしゃの鉄板
with group((.30, .30, .0), (0, 0, 20)):                                                 # ふた無しのなべ
    lathe([(.10, 0), (.13, .02), (.135, .12), (.125, .121), (.12, .03)], IRON, 10)
box((-.60, -.50, .045), (.34, .10, .09), WOOD, 0, (0, 0, 20))                         # ロッカーの下にはさまった角材
# すき間を埋める物：つぶれた缶、歯車、ふちの破片
with group((-.93, -.28, .10), (76, 0, 40), 0):
    lathe([(.105, -.13), (.115, -.12), (.095, -.02), (.11, .11), (.115, .12)], RED, 9)
    lathe([(.09, .115), (.09, .124)], DARK, 9)
gear = [((.13 if (i // 2) % 2 else .098) * math.cos(2 * math.pi * i / 24), (.13 if (i // 2) % 2 else .098) * math.sin(2 * math.pi * i / 24)) for i in range(24)]
g = prism(gear, .035, RUST2, (-.50, -.655, .108), (-46, 0, 20))
with group((-.50, -.655, .108), (-46, 0, 20)):
    rod((0, -.032, 0), (0, .0, 0), .045, IRON, 8)
    rod((0, -.035, 0), (0, .02, 0), .022, DARK, 6)
prism([(-.09, -.05), (.07, -.07), (.10, .03), (-.02, .06)], .014, TEAL, (-.90, -.50, .008), (90, 0, 0))
prism([(-.07, -.05), (.08, -.03), (.03, .07)], .014, RUST, (-.02, -1.02, .008), (90, 0, 0))
with group((.86, -.66, .022), (0, 0, 35), 0):
    rod((0, 0, 0), (.07, 0, 0), .02, IRON, 6)
    rod((-.012, 0, 0), (.006, 0, 0), .034, IRON, 6)
prism([(-.08, -.04), (.05, -.06), (.08, .04)], .014, IRON, (-.20, 1.02, .008), (90, 0, 0))
for o in [o for o in bpy.context.scene.objects]:
    move(o, scale=(.945, .945, .97))                                    # 直径 2.3 の円に収める


def atari(boxes, path, k):
    """Blender の向きで書いた箱（真ん中・大きさ・度）を、ゲームの向きの atari.txt にする。k は最後に掛けた伸び縮み。"""
    C = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
    with open(path, "w", encoding="utf8", newline="\n") as f:
        for c, d, rot in boxes:
            e = (C @ Euler([math.radians(a) for a in rot]).to_matrix() @ C.transposed()).to_euler("ZXY")
            q = "Vector3(%.3f, %.3f, %.3f)"
            t = '["box", ' + q % (c[0] * k[0], c[2] * k[2], -c[1] * k[1]) + ", " + q % (d[0] * k[0], d[2] * k[2], d[1] * k[1])
            f.write(t + (", Vector3(%.1f, %.1f, %.1f)" % tuple(math.degrees(a) for a in e) if any(rot) else "") + "]\n")


lm = Matrix.Translation((-.31, -.39, LOCK)) @ Euler([math.radians(a) for a in (-9, 7, -10)]).to_matrix().to_4x4()
bm_ = Matrix.Translation((.12, .36, .235)) @ Euler([math.radians(a) for a in (0, 13, 7)]).to_matrix().to_4x4()
atari([(lm @ V((0, 0, H / 2)), (W, D, H), (-9, 7, -10)),
       (bm_ @ V((0, 0, -.07)), (L, B + .03, .24), (0, 13, 7)),
       (bm_ @ V((-L / 2 - .02, 0, .16)), (.06, B, .42), (0, 8, 7)),
       ((.71, .02, .22), (.58, .08, .56), (-36, 0, 14)),
       ((.32, .86, .19), (.62, .14, .38), (14, 0, -8))], os.path.join(HERE, "atari.txt"), (.945, .945, .97))
save(HERE, "yama_kuzu")
