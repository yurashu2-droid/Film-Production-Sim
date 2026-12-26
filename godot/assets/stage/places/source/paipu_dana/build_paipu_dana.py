"""管の置き棚。管は x の向きに寝かせる。右の口でねこが寝ていて、しっぽは左の口から出る。"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
start()
WOOD, WOOD2, IRON, DARK = mat("wood", "#A8713C"), mat("wood2", "#C79A5E"), mat("iron", "#4A5663", .5), mat("dark", "#2C313A")
WHITE, BLUE, GRAY = mat("white", "#E6E4DA"), mat("blue", "#86BACB"), mat("gray", "#8E99A2")
RED, YEL = mat("red", "#C04A36"), mat("yellow", "#E0AE3C")
CAT, CREAM, PINK = mat("cat", "#DC8A3C"), mat("cream", "#F3E6CC"), mat("pink", "#D98682")
K12 = math.cos(math.pi / 12)


def pipe(y, z, r, x0, x1, m, wall=.018, bell=0, n=12):
    """中が空洞の管。z は管の底。bell=+1/-1 で、その端に太い受け口。"""
    c, ri = z + r * math.cos(math.pi / n), r - wall
    pr = [(x0, ri), (x0, r), (x1, r), (x1, ri)]
    if bell:
        e = x1 if bell > 0 else x0
        s, b = (-1 if bell > 0 else 1), .022
        q = [(e + s * .19, r), (e + s * .16, r + b), (e, r + b), (e, r + b - wall)]
        pr = [(x0, ri), (x0, r)] + q + [(e + s * .15, ri)] if bell > 0 else [(x1, ri), (x1, r)] + q + [(e + s * .15, ri)]
    bm = bmesh.new()
    rs = [[bm.verts.new((x, y + a * math.cos(2 * math.pi * (i + .5) / n), c + a * math.sin(2 * math.pi * (i + .5) / n))) for i in range(n)] for x, a in pr]
    for a, b in zip(rs, rs[1:] + rs[:1]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    return obj(bm, m, "kan")


# ---- 木の枠：門の形が3つ。前後は土台と筋交いでつなぐ
PX = (-1.13, 0, 1.13)
B1, B2 = .13, .545                                                      # 下の段・上の段の、管が載る高さ
for i, x in enumerate(PX):
    box((x, 0, .085), (.13, 1.24, .09), WOOD, .012)                     # 下の横木（管が載る）
    for y in (-.60, .60):
        h = (1.04, 1.0, 1.05)[i] - (.02 if y > 0 else 0)
        box((x, y, h / 2), (.12, .10, h), WOOD2 if (i, y) == (1, -.60) else WOOD, .014, (0, 0, 0))
        box((x, y * 1.03, h * .965), (.135, .062, .05), IRON, 0)     # 柱の頭の鉄の帯
        for z in (.085, .50):
            lathe([(.022, 0), (.016, .016)], IRON, 5, (x, y + (-.049 if y < 0 else .049), z), (90 if y < 0 else -90, 0, 0))
    box((x, 0, .50), (.10, 1.14, .09), WOOD, .012)                      # 上の横木
    for y in (-.40, .40):
        box((x, y, .02), (.17, .20, .04), WOOD2, 0)                 # 足の下の板
for y in (-.615, .615):
    a = math.degrees(math.atan2(.32, 1.0))                              # 前と後ろの筋交い（1本ずつ）
    s = -1 if y < 0 else 1
    box((s * .565, y, .30), (1.09, .035, .075), WOOD2, .008, (0, s * a, 0))

# ---- 下の段：太い管 4本
pipe(-.415, B1, .14, -1.47, 1.42, GRAY, .022, -1)
pipe(-.140, B1, .13, -1.34, 1.50, WHITE, .02)
pipe(.135, B1, .14, -1.52, 1.36, BLUE, .022, 1)
pipe(.415, B1, .13, -1.38, 1.46, WHITE, .02)
# ---- 上の段：ねこの管と3本、谷に1本
CY, CR = -.355, .19
CZ = B2 + CR * math.cos(math.pi / 14)
pipe(CY, B2, CR, -1.42, 1.34, WHITE, .02, 0, 14)
pipe(-.035, B2, .125, -1.50, 1.46, BLUE, .018, -1)
pipe(.21, B2, .118, -1.33, 1.52, GRAY, .018)
pipe(.435, B2, .105, -1.45, 1.38, WHITE, .016)
pipe(.095, B2 + .213, .09, -1.55, 1.56, BLUE, .015)
for x in PX:                                                            # ころがり止めのくさび
    box((x, .553, B2 + .03), (.09, .05, .08), WOOD2, 0)

# ---- ねこの管の青い帯と、しばる布の帯（上の段の束の外側をぐるりと）
for x in (-1.36, 1.27):
    pipe(CY, B2 - .006 * math.cos(math.pi / 14), CR + .006, x - .022, x + .022, BLUE, .012, 0, 14)
cs = [(CY, CZ, CR), (-.035, B2 + .125 * K12, .125), (.435, B2 + .105 * K12, .105), (.21, B2 + .118 * K12, .118), (.095, B2 + .213 + .09 * K12, .09)]
P = sorted({(round(y + r * math.cos(2 * math.pi * (i + .5) / 12), 4), round(z + r * math.sin(2 * math.pi * (i + .5) / 12), 4)) for y, z, r in cs for i in range(12)})


def half(p):
    h = []
    for q in p:
        while len(h) > 1 and (h[-1][0] - h[-2][0]) * (q[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (q[0] - h[-2][0]) <= .0004:
            h.pop()
        h.append(q)
    return h[:-1]


hull = half(P) + half(P[::-1])
my, mz = sum(p[0] for p in hull) / len(hull), sum(p[1] for p in hull) / len(hull)
for x in (-.58, .60):
    out = [(my + (y - my) * 1.03, mz + (z - mz) * 1.045) for y, z in hull]
    bm = bmesh.new()
    rs = [[bm.verts.new((x + dx, y, z)) for y, z in h] for dx, h in ((-.03, hull), (-.03, out), (.03, out), (.03, hull))]
    for a, b in zip(rs, rs[1:] + rs[:1]):
        for i in range(len(hull)):
            bm.faces.new((a[i], a[(i + 1) % len(hull)], b[(i + 1) % len(hull)], b[i]))
    obj(bm, RED, "obi_nuno")
    box((x, CY - .03, CZ + CR + .012), (.10, .09, .035), IRON, 0, (6, 0, 0))   # 締め金

# ---- 長い管の先の赤い布（はみ出しの目じるし）
bm = bmesh.new()
f = bm.faces.new([bm.verts.new((1.575, y, z)) for y, z in ((.06, .80), (.13, .80), (.155, .64), (.10, .67), (.045, .62))])
r = bmesh.ops.extrude_face_region(bm, geom=[f])
bmesh.ops.translate(bm, vec=(-.02, 0, 0), verts=[g for g in r["geom"] if isinstance(g, bmesh.types.BMVert)])
obj(bm, RED, "nuno")

# ---- ねこ：右の口に頭と前足、体は管の中、しっぽは左の口から
hx, hz = 1.42, CZ - .045
lo = [(.40, .06, -.03), (.80, .150, -.02), (1.28, .11, -.05), (1.38, .08, -.05)]
soft(loft([[(x, CY + r * math.cos(2 * math.pi * i / 8), CZ + dz + r * .92 * math.sin(2 * math.pi * i / 8)) for i in range(8)] for x, r, dz in lo], CAT, name="neko_karada"), 50)
# 頭は (-Y,+X) へ少し向ける。顔の正面を -Y で作ってから回す
F = []
F.append(ball((0, 0, 0), .125, CAT, 2, (1.12, .88, .90), name="neko_atama"))
paint(F[0], CREAM, lambda c, n: c.y < -.035 and c.z < -.012 and abs(c.x) < .085)
for s in (-1, 1):
    F.append(prism([(-.047, 0), (.047, 0), (s * .022, .085)], .045, CAT, (s * .078, .01, .072), (0, s * 14, 0), .004, "neko_mimi"))
    F.append(prism([(-.024, .012), (.024, .012), (s * .012, .058)], .01, PINK, (s * .078, -.014, .072), (0, s * 14, 0), 0, "neko_mimi"))
    F.append(tube([(s * .080, -.090, .012), (s * .062, -.101, -.002), (s * .042, -.108, -.002), (s * .024, -.111, .012)], .0065, DARK, 4, "neko_me"))   # とじた目
    F.append(ball((s * .022, -.103, -.040), .028, CREAM, 1, (1.1, .8, .8), name="neko_kuchi"))
F.append(ball((0, -.117, -.022), .013, PINK, 1, (1.2, .8, .8), name="neko_hana"))
for x, w in ((-.035, .018), (0, .022), (.035, .018)):
    F.append(box((x, -.058, .088), (w, .075, .018), WOOD, 0, (-32, 0, 0), name="neko_shima"))
for o in F:
    move(o, rot=(0, 10, 50), scale=(1.2, 1.2, 1.2))
    move(o, loc=(hx, CY - .01, hz + .03))
for y, dz, l in ((-.095, 0, .11), (.075, .01, .06)):                    # だらんと下がった前足
    x0 = 1.349
    b = CZ - CR * K12 + .02
    y0 = CY + y
    zz = b + .035 + (.03 if y < 0 else .012)
    tube([(1.22, y0, zz + .02), (1.33, y0, zz + .015), (1.385, y0, zz - .01), (1.398, y0, zz - l)], [.030, .032, .034, .030], CAT, 7, "neko_te")
    ball((1.402, y0, zz - l - .012), .038, CREAM, 1, (1, 1, .85), name="neko_te")
tl = curve([(-1.0, CY, CZ - .138), (-1.30, CY + .01, CZ - .138), (-1.45, CY + .0, CZ - .138), (-1.515, CY - .02, CZ - .26), (-1.50, CY - .06, CZ - .40), (-1.545, CY - .09, CZ - .47)], 2)
soft(tube(tl[:-2], .034, CAT, 7, "neko_shippo"), 50)
soft(tube(tl[-3:], [.036, .038, .018], CREAM, 7, "neko_shippo"), 50)
save(HERE, "paipu_dana")
