import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from kyoutsuu import *
start()
TEAL, RUST, STEEL, DARK = mat("waku", "#4E8A8C"), mat("sabi", "#A8602E"), mat("steel", "#A9B0B2", .4), mat("gomu", "#2F333C")
SEAT, CREAM, SOIL, LEAF = mat("sadoru", "#8A5A33"), mat("cream", "#E6DDC4"), mat("tsuchi", "#5E4430"), mat("ha", "#5FA046")
LEAF2, PINK, NEST, BIRD = mat("ha2", "#3F7A3E"), mat("hana", "#E77F97"), mat("su", "#B48A4E"), mat("tori", "#6FA9C9")
YEL = mat("fuda_ki", "#F6C62C")
R = .325
RX, FX = -.555, .565                       # 後ろ・前の車軸
RZ, FZ = .288, .333                        # 後ろは空気が無いぶん低い


def rusty(o, every, seed=0):
    """ところどころ、面をさびの色にする。"""
    return paint(o, RUST, lambda c, n: math.sin(c.x * 41 + seed) + math.sin(c.z * 37 + seed * 2) > every)


def wheel(cx, cz, flat):
    N = 18
    pts = [(cx + R * math.cos(2 * math.pi * i / N), 0, cz + R * math.sin(2 * math.pi * i / N)) for i in range(N)]
    bm = bmesh.new()
    rings = []
    for x, _, z in pts:
        a = math.atan2(z - cz, x - cx)
        q = []
        for k in range(4):
            b = 2 * math.pi * k / 4
            r, w = R - .023 + .024 * math.cos(b), .022 * math.sin(b)
            px, pz = cx + r * math.cos(a), cz + r * math.sin(a)
            if flat:                                     # ぺちゃんこ：下がつぶれて横へはみ出し、ほかもしなびる
                low = max(0, 1 - (pz - .0) / .11)
                w *= .85 + 2.7 * low
                pz = max(pz, .004 + (.012 if math.cos(b) < 0 else 0) * (1 if low else 0) if low else pz)
            q.append(bm.verts.new((px, w, max(pz, .003))))
        rings.append(q)
    for i in range(N):
        a, b = rings[i], rings[(i + 1) % N]
        for k in range(4):
            bm.faces.new((a[k], b[k], b[(k + 1) % 4], a[(k + 1) % 4]))
    obj(bm, DARK, "taiya")
    rr = R - .052
    c = [(cx + rr * math.cos(2 * math.pi * (i + .5) / N), 0, cz + rr * math.sin(2 * math.pi * (i + .5) / N)) for i in range(N)]
    rusty(tube(c + c[:2], .015, STEEL, 3, "rimu"), .9, cx)
    lathe([(.024, -.045), (.030, -.02), (.030, .02), (.024, .045)], STEEL, 5, (cx, 0, cz), (90, 0, 0), name="jiku")
    for i in range(8):
        a = 2 * math.pi * i / 8 + .2
        if flat and i == 3:                              # 1本は折れて外へ曲がる
            tube([(cx, .03, cz), (cx + .10 * math.cos(a), .04, cz + .10 * math.sin(a)), (cx + .16 * math.cos(a + .3), .085, cz + .16 * math.sin(a + .3))], .004, RUST, 3, "ya")
            continue
        s = .022 * (1 if i % 2 else -1)
        tube([(cx, s, cz), (cx + rr * math.cos(a), 0, cz + rr * math.sin(a))], .0042, STEEL, 3, "ya")


wheel(RX, RZ, True)
wheel(FX, FZ, False)
# わく（またぎやすい、低い2本の管）
BB = V((-.13, 0, .27))
head0, head1 = V((.415, 0, .60)), V((.365, 0, .80))
rusty(tube(curve([head0 + V((0, 0, .02)), (.27, 0, .43), (.06, 0, .30), BB], 3), .025, TEAL, 5, "waku"), 1.35)
rusty(tube(curve([head1 - V((0, 0, .05)), (.22, 0, .53), (.02, 0, .42), (-.175, 0, .43)], 2), .018, TEAL, 5, "waku"), 1.35, 1)
tube([BB - V((0, 0, .0)), (-.245, 0, .70)], .021, TEAL, 6, "waku")
tube([(-.24, 0, .68), (-.262, 0, .79)], .014, STEEL, 6, "sao")
tube([head0 - V((-.01, 0, .04)), head1 + V((-.005, 0, .02))], .028, TEAL, 6, "atama")
for s in (-1, 1):
    tube([BB + V((0, s * .02, 0)), (-.32, s * .048, .27), (RX, s * .05, RZ)], .011, TEAL, 3, "waku")
    tube([(-.225, s * .02, .62), (RX, s * .05, RZ)], .010, TEAL, 3, "waku")
    # 前のフォーク
    rusty(tube([(.42, s * .03, .585), (.45, s * .046, .52), (.525, s * .048, .38), (FX, s * .045, FZ)], .013, STEEL, 4, "fooku"), 1.2, s)
box((.42, 0, .583), (.045, .10, .03), STEEL, 0)
# 泥よけ
for cx, cz, a0, a1, w in ((RX, RZ, 12, 190, .030), (FX, FZ, 40, 165, .030)):
    P = [(cx + (R + .022) * math.cos(math.radians(a)), (R + .022) * math.sin(math.radians(a)) + cz) for a in [a0 + (a1 - a0) * i / 8 for i in range(9)]]
    rusty(sheet(lambda u, v, P=P: (lambda k, i: (P[i][0] + (P[i + 1][0] - P[i][0]) * (k - i), (v - .5) * .062, P[i][1] + (P[i + 1][1] - P[i][1]) * (k - i)))(u * 8, min(int(u * 8), 7)), 8, 1, .006, lambda i, j: TEAL, "doroyoke"), 1.1, cx)
for s in (-1, 1):
    tube([(RX, s * .045, RZ), (RX - .245, s * .031, RZ + .245)], .005, STEEL, 3, "sasae")
# チェーンの覆い（こぎ手から見て右＝正面 -Y 側）
cv = [(-.60, .245), (-.62, .30), (-.585, .345), (-.30, .375), (-.13, .385), (-.045, .34), (-.03, .26), (-.07, .185), (-.15, .165), (-.30, .195)]
prism(cv, .035, CREAM, (0, -.068, 0), name="ooi")
prism([(-.03, .26), (-.07, .185), (-.15, .165), (-.115, .20), (-.095, .235), (-.07, .24)], .006, RUST, (0, -.087, 0), name="sabi")
# こぐ所
lathe([(.022, -.085), (.022, .125)], STEEL, 6, tuple(BB), (90, 0, 0), name="jiku")
for s, a in ((-1, -62), (1, 118)):
    d = V((math.cos(math.radians(a)), 0, math.sin(math.radians(a)))) * .15
    p = BB + V((0, -.115 if s < 0 else .075, 0))
    tube([p, p + d], .011, STEEL, 4, "kuranku")
    if s < 0:
        box(p + d + V((0, -.045, 0)), (.085, .085, .025), DARK, 0, (0, 14, 0), name="pedaru")
    else:                                               # 裏のペダルは取れて、心棒だけ
        tube([p + d, p + d + V((0, .07, 0))], .008, RUST, 4)
# サドル
loft([[(-.42, y * .105, .775 + z) for y, z in ((-1, 0), (-.6, .045), (.6, .045), (1, 0), (.6, -.025), (-.6, -.025))],
      [(-.35, y * .115, .775 + z) for y, z in ((-1, .01), (-.6, .062), (.6, .062), (1, .01), (.6, -.03), (-.6, -.03))],
      [(-.25, y * .070, .785 + z) for y, z in ((-1, .005), (-.6, .042), (.6, .042), (1, .005), (.6, -.025), (-.6, -.025))],
      [(-.13, y * .030, .782 + z) for y, z in ((-1, .005), (-.6, .035), (.6, .035), (1, .005), (.6, -.02), (-.6, -.02))]], SEAT, name="sadoru")
prism([(-.05, .012), (-.01, .022), (.045, .004), (.03, -.02), (-.02, -.014)], .02, CREAM, (-.335, -.02, .836), (90, 0, 0), name="yabure")
for y in (-.045, .045):
    tube([(-.375, y, .69), (-.36, y * 1.3, .725), (-.375, y, .765)], .011, STEEL, 4)
box((-.32, 0, .69), (.15, .11, .012), STEEL, 0)
# 荷台
for s in (-1, 1):
    tube([(-.245, s * .03, .655), (-.32, s * .075, .665), (-.80, s * .075, .665), (-.84, s * .04, .665)], .010, STEEL, 4, "nidai")
    tube([(-.66, s * .075, .665), (RX, s * .055, RZ)], .008, STEEL, 4, "nidai")
tube([(-.84, -.045, .665), (-.84, .045, .665)], .010, STEEL, 4)
for x in (-.40, -.54, -.68):
    box((x, 0, .665), (.022, .15, .010), STEEL, 0)
lathe([(.03, 0), (.028, .02), (.012, .032)], mat("fuda_aka", "#D23B2F"), 5, (-.840, 0, .665), (0, -90, 0), name="hansha")
# スタンド（両足。車軸からハの字に下りて、床の横棒でつながる）
for s in (-1, 1):
    tube([(RX, s * .062, RZ), (RX - .03, s * .095, .14), (RX - .075, s * .15, .013)], .013, STEEL, 4, "sutando")
tube([(RX - .075, -.155, .013), (RX - .075, .155, .013)], .013, RUST, 4, "sutando")
# ハンドル（少し曲がって切れている）
st = V((.352, 0, .85))
tube([head1, st + V((-.003, 0, .10))], .014, STEEL, 6, "suteem")
for s in (-1, 1):
    q = curve([st + V((-.003, 0, .10)), st + V((.02, s * .10, .135)), st + V((-.02, s * .22, .19)), st + V((-.13, s * .262, .195)), st + V((-.235, s * .27, .175))], 2)
    tube(q[:7], .013, STEEL, 4, "handoru")
    tube(q[5:], .019, SEAT, 5, "nigiri")
    tube([q[4] + V((.0, 0, -.01)), q[4] + V((-.05, s * .022, -.035)), q[-1] + V((.05, 0, -.045))], .006, STEEL, 3, "bureeki")
tube(curve([st + V((-.01, -.20, .17)), (.44, -.14, .98), (.40, -.05, .78), (.44, -.035, .60)], 2), .005, DARK, 3, "wairu")
# 前かご：針金の編み目。前がへこんで、かたむく
bx, bz = .60, .73


def corner(k, h):
    """k 0〜4 で一まわり、h 0 下〜1 上"""
    q = [(-.115, -.13), (.115, -.13), (.115, .13), (-.115, .13)]
    i = int(k) % 4
    a, b = V((*q[i], 0)), V((*q[(i + 1) % 4], 0))
    p = a.lerp(b, k - int(k)) * (1 + .32 * h)
    if i == 1:
        p.x -= .035 * math.sin((k - 1) * math.pi) * (h > .4)
    return V((bx - .02 + p.x + .01 * h, p.y, bz + .25 * h - .02 * (p.y / .13) * h))


for h, r in ((0, .008), (.52, .006), (1, .011)):
    ks = [i * .5 for i in range(8)] if h > .4 else [0, 1, 1.5, 2, 3]
    q = [corner(k, h) for k in ks]
    rusty(tube(q + q[:2], r, STEEL, 4 if h == 1 else 3, "kago"), 1.0, h)
for i in range(12):
    k = i / 3
    tube([corner(k, 0), corner(k, 1)], .005, RUST if i in (2, 6, 7) else STEEL, 3, "kago")
for s in (-1, 1):
    tube([corner(0 if s < 0 else 3, .75), (.368, s * .018, .79)], .009, STEEL, 4, "kagoashi")
    tube([(.60, s * .124, bz), (FX, s * .055, FZ)], .008, STEEL, 4, "kagoashi")
# かごの中：土、雑草、花、鳥の巣
loft([[corner(k * .5, 0) * .99 + V((bx * .01, 0, bz * .01 + .004)) for k in range(8)], [corner(k * .5, .5) * .95 + V((bx * .05, 0, bz * .05 + .006 * (-1) ** k)) for k in range(8)],
      [V((bx, 0, bz + .16)) + (corner(k * .5, .5) - V((bx, 0, bz + .125))) * .5 for k in range(8)]], SOIL, name="tsuchi")


def blade(x, y, dx, dy, h, m, w=.022):
    a = V((x, y, bz + .075))
    h += .035
    s = V((-dy, dx, 0)).normalized() * w if dx or dy else V((w, 0, 0))
    b, c = a + V((dx * .35, dy * .35, h * .62)), a + V((dx, dy, h))
    n = V((dx, dy, .02)).normalized() * .006
    loft([[a - s * .7, a + n, a + s * .7], [b - s, b + n, b + s], [c - s * .06, c + n * .1, c + s * .06]], m, name="kusa")


for x, y, dx, dy, h, k in ((.49, -.10, -.05, -.10, .23, 0), (.56, -.13, .0, -.11, .11, 1), (.65, -.12, .04, -.10, .14, 0), (.68, -.05, .13, -.04, .19, 1), (.71, .07, .09, .05, .22, 0),
                           (.63, .13, .03, .10, .24, 1), (.53, .12, -.03, .11, .20, 0), (.47, .05, -.07, .04, .26, 1), (.68, .12, .09, .11, .16, 0)):
    blade(x, y, dx, dy, h, LEAF2 if k else LEAF)
for i, (x, y, dx, dy, h, r, m) in enumerate([(.69, -.08, .06, -.045, .265, .042, PINK), (.46, -.09, -.055, -.07, .20, .038, YEL), (.50, .09, -.03, .05, .275, .042, PINK), (.69, .06, .08, .06, .25, .034, CREAM)]):
    a, c = V((x, y, bz + .11)), V((x + dx, y + dy, bz + .11 + h))
    tube([a, a.lerp(c, .5) + V((dx * -.2, dy * -.2, .02)), c], .006, LEAF2, 3, "kuki")
    d = V((dx * 2.2, dy * 2.2 - .10, .09)).normalized()
    u = d.orthogonal().normalized()
    w = d.cross(u)
    bm = bmesh.new()
    ring = [bm.verts.new(c + (u * math.cos(math.pi * j / 5) + w * math.sin(math.pi * j / 5)) * r * (1 if j % 2 == 0 else .45) + d * (.006 if j % 2 == 0 else 0)) for j in range(10)]
    t, b = bm.verts.new(c + d * .010), bm.verts.new(c - d * .012)
    for j in range(10):
        bm.faces.new((ring[j], ring[(j + 1) % 10], t))
        bm.faces.new((ring[(j + 1) % 10], ring[j], b))
    obj(bm, m, "hanabira")
    tube([c, c + d * .020], [r * .36, r * .22], YEL if m is not YEL else SEAT, 5, "shin")
nx, ny, nz = .575, -.005, bz + .150
nest = lathe([(.060, -.02), (.092, .02), (.100, .062), (.080, .070), (.062, .035), (.03, .025)], NEST, 7, (nx, ny, nz), name="su")
for i in range(6):
    a = i * 2.2
    p = V((nx + .088 * math.cos(a), ny + .088 * math.sin(a), nz + .034 + .010 * (i % 3)))
    t = V((-math.sin(a), math.cos(a), .25 * (-1) ** i)) * .062
    tube([p - t, p + t + V((math.cos(a), math.sin(a), 0)) * .015], .0055, SEAT if i % 2 else NEST, 3, "koeda")
# 親鳥：まんまるで、どっしり座って正面をにらむ
bc = V((nx, ny, nz + .086))
bird = ball(bc, .072, BIRD, 2, (1, 1, .92), name="tori")
paint(bird, CREAM, lambda c, n: c.y < bc.y - .035 and c.z < bc.z + .005)
for s in (-1, 1):
    ball(bc + V((s * .030, -.058, .022)), .013, CREAM, 1, name="me")
    box(bc + V((s * .028, -.070, .021)), (.013, .008, .014), DARK, 0, name="me")
    box(bc + V((s * .031, -.063, .038)), (.034, .012, .008), DARK, 0, (0, s * 20, 0), name="mayu")
lathe([(.015, 0), (.002, .032)], YEL, 4, bc + V((0, -.062, .004)), (95, 0, 0), name="kuchibashi")
prism([(-.015, 0), (.015, 0), (.024, .075), (0, .06), (-.024, .075)], .012, BIRD, bc + V((0, .055, .0)), (-50, 0, 0), name="o")
ticket((-.36, -.0862, .285), (0, -1, 0), 4)
import collections
ct = collections.Counter()
for o in bpy.context.scene.objects:
    ct[o.name.split(".")[0]] += sum(len(p.vertices) - 2 for p in o.data.polygons)
print(ct.most_common(40))
save(HERE, "sodai_jitensha")
