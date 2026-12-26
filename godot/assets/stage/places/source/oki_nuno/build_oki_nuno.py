import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "oki_tana_ki"))
from tana import *
start()
TEAL, FD, RUST = mat("teal", "#4E777C"), mat("tetsu", "#46525C", .5), mat("sabi", "#A65F3A")
ROPE, WOOD = mat("nawa", "#D9C08A"), mat("ki1", "#CF9F60")
BLUE, BLUE2, GREEN, GREEN2 = mat("ao", "#4A6F9C"), mat("ao2", "#6E93B8"), mat("midori", "#477D5C"), mat("midori2", "#35614A")
WINE, WINE2, YEL, ORG = mat("enji", "#97392B"), mat("enji2", "#702A28"), mat("kiiro", "#F0B93A"), mat("daidai", "#DF7B35")
CREAM = mat("cream", "#E9DFC4")
BZ, TOP = 2.86, 2.70

# 台と柱
for i, x in enumerate((-1.70, 1.70)):
    prism([(-.65, 0), (.65, 0), (.65, .09), (.52, .15), (-.52, .15), (-.65, .09)], .22, TEAL, (x, 0, 0), (0, 0, 90), .01, "dai")
    box((x, 0, 1.52), (.14, .14, 2.76), TEAL, .014, name="hashira")
    box((x, 0, .19), (.21, .26, .10), FD, .01, name="ne")
    for s in (-1, 1):
        beam((x, s * .42, .13), (x, s * .05, .62), .06, .06, TEAL, .008, "sujikai")
        chip((x, s * .07, .85 + i * .5 + s * .2), .10, .24, RUST, s, i * 4 + s)
        chip((x + .01, s * .07, 1.9 - i * .6), .08, .13, RUST, s, i * 4 + s + 20)
    box((x, 0, 2.90), (.20, .20, .20), FD, .02, name="uke")
    lathe([(.05, 0), (.095, .03), (.095, .06), (.03, .10)], RUST if i else TEAL, 8, (x, 0, 2.998), name="kabuto")
    sx = -1 if x > 0 else 1
    beam((x, 0, 2.34), (x + sx * .40, 0, BZ), .05, .06, TEAL, .008, "sujikai")
soft(tube([(-1.85, 0, BZ + .02), (-1.7, 0, BZ + .01), (-.6, 0, BZ - .012), (.6, 0, BZ - .015), (1.7, 0, BZ + .005), (1.85, 0, BZ + .01)], .052, BLUE2, 8, "bou"), 35)
box((0, .50, .075), (3.40, .09, .09), TEAL, .01, name="shita")
# 折れた柱の手当て：当て木とひも
box((-1.70, -.10, 1.42), (.11, .07, .80), WOOD, .01, name="ategi")
for z in (1.14, 1.19, 1.66, 1.71):
    ring([(-1.79, -.145, z), (-1.61, -.145, z), (-1.61, .08, z + .02), (-1.79, .08, z + .02)], .017, ROPE)


def wa(x, top=TOP):
    """棒に通した輪と、布をつかむ金具"""
    ring([(x, .075 * math.cos(t), BZ - .035 + .085 * math.sin(t)) for t in [2 * math.pi * i / 7 for i in range(7)]], .014, FD, 4, "wa")
    box((x, 0, top + .035), (.055, .055, .09), FD, .0, name="hasami")


def maku(cx, w, rows, m, m2, k=8, dz=None, seed=0, name="maku"):
    """ひだのある幕。rows は (高さ, 幅の割合, ひだの深さ, x のずれ, y のずれ)。山と谷の折り目を立てる。"""
    r = random.Random(seed)
    n = k * 2 + 1
    jx = [r.uniform(-.012, .012) for _ in range(n)]
    ja = [r.uniform(.65, 1.2) for _ in range(n)]
    rings = []
    for j, (z, s, a, ox, oy) in enumerate(rows):
        f, b = [], []
        last = j == len(rows) - 1
        for i in range(n):
            t = i / (n - 1) - .5
            q = (-1 if i % 2 else 1) * a * ja[i] * (.55 if i in (0, n - 1) else 1)
            zz = z + ((dz(i / (n - 1)) + r.uniform(-.012, .012)) if last and dz else 0)
            x = cx + ox + (t * w + jx[i]) * s
            f.append((x, oy + q - .013, zz))
            b.append((x, oy + q + .013, zz))
        rings.append(f + b[::-1])
    o = loft(rings, m, name=name)
    # 谷の面だけ、ひとつ濃い色
    o.data.materials.append(m2)
    for p in o.data.polygons:
        if abs(p.normal.z) < .8 and len(p.vertices) == 4 and (p.normal.x > .25) == (p.normal.y < 0) and abs(p.normal.x) > .25:
            p.material_index = 1
    return o


# 青：長すぎて、すそが床に折れている
maku(-1.08, 1.02, [(TOP + .02, .94, .035, 0, 0), (2.45, .90, .06, 0, 0), (1.5, .95, .085, .01, 0), (.55, 1.0, .10, 0, 0), (.13, 1.03, .13, 0, -.02), (.035, 1.08, .17, 0, -.09), (.014, 1.05, .15, .01, -.22)], BLUE, BLUE2, 8, None, 3)
# 緑：短く、まん中をひもでしぼってある
maku(-.02, 1.00, [(TOP + .02, .92, .035, 0, 0), (2.35, .88, .06, 0, 0), (1.72, .66, .08, .05, 0), (1.42, .30, .075, .12, 0), (1.33, .29, .075, .12, 0), (1.05, .52, .10, .08, 0), (.62, .72, .115, .04, 0)], GREEN, GREEN2, 8, lambda t: .10 * math.sin(t * 9) - t * .10, 5)
for z in (1.355, 1.395):
    ring([(.10 + .20 * math.cos(t) * 1.02, .125 * math.sin(t), z) for t in [2 * math.pi * (i + .5) / 8 for i in range(8)]], .021, ROPE, 4)
ball((.06, -.135, 1.375), .05, ROPE, 1, name="musubi")
for s in (-1, 1):
    tube([(.06, -.135, 1.375), (.06 + s * .08, -.175, 1.27), (.06 + s * .06, -.15, 1.10 + s * .04)], .017, ROPE, 4, "himo")
    lathe([(.018, .06), (.04, 0), (.012, -.012)], ROPE, 6, (.06 + s * .06, -.15, 1.06 + s * .04), name="fusa")

# えんじ：だれかが中に立っていて、ふくらんでいる
cx = 1.07
rows = [(TOP + .02, .47, .035, .05, 0), (2.42, .36, .09, .12, 0), (2.06, .235, .19, .13, -.01), (1.80, .30, .29, .10, -.02), (1.56, .245, .20, .14, -.01), (1.34, .40, .27, .12, -.02), (.80, .41, .29, .18, -.02), (.42, .43, .29, .20, -.02)]
N, rr, rings = 26, random.Random(2), []
ja = [rr.uniform(.6, 1.2) for _ in range(N)]
for j, (z, a, b, am, oy) in enumerate(rows):
    q = []
    for i in range(N):
        t = 2 * math.pi * i / N
        k = 1 + (am if i % 2 else -am) * ja[i] * .75
        zz = z + (.05 * math.sin(3 * t) + (.03 if i % 2 else -.02) if j == len(rows) - 1 else 0)
        q.append((cx + a * k * math.cos(t), oy + b * k * math.sin(t), zz))
    rings.append(q)
edge = rings[-1]
rings.append([(cx + (x - cx) * .90, y * .90, z + .05) for x, y, z in edge])
rings.append([(cx + (x - cx) * .80, y * .80, .85) for x, y, z in edge])
o = loft(rings, WINE, name="maku")
o.data.materials.append(WINE2)
o.data.materials.append(YEL)
for i, p in enumerate(o.data.polygons):
    j, k = divmod(i, N)
    if j >= 8 or (k % 2 and j < 7):
        p.material_index = 1
# 金のふち
fr = []
for up, out in ((.10, 1.0), (.10, 1.03), (.0, 1.035), (.0, 1.0)):
    fr.append([(cx + (x - cx) * out * (1 - .0 * up), y * out, z + up - .012) for x, y, z in edge])
o = loft(fr + [fr[0]], YEL, cap=False, name="fuchi")
bm = bmesh.new()
bm.from_mesh(o.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0001)
bm.to_mesh(o.data)
bm.free()

# 中の足：黄色い着ぐるみの、大きな足2つ
for s, tw in ((-1, 6), (1, -14)):
    fx = cx + s * .185
    g = [lathe([(.085, .10), (.092, .22), (.085, .34), (.09, .46), (.08, .95)], YEL, 9, (0, .02, 0), name="ashi"),
         loft([[(w * math.cos(t), y + .0, h * (.5 + .5 * math.sin(t)) + .004) for t in [2 * math.pi * (i + .5) / 9 for i in range(9)]] for y, w, h in ((.15, .06, .10), (.10, .105, .17), (-.04, .125, .21), (-.18, .135, .17), (-.30, .13, .125))], YEL, name="ashi"),
         lathe([(.094, .255), (.108, .275), (.094, .295)], ORG, 9, (0, .02, 0), name="shiwa")]
    for d, L in ((-.095, .055), (0, .085), (.095, .055)):
        g.append(ball((d, -.32 - L * .5, .062), .062, YEL, 1, (.95, 1.35, .95), name="yubi"))
        g.append(box((d, -.32 - L * .5 - .06, .085), (.05, .05, .035), ORG, .008, name="tsume"))
    for q in g:
        move(q, (fx, -.02, 0), (0, 0, tw))
        for v in q.data.vertices:
            v.co.z = max(v.co.z, .003)

for i in range(5):
    wa(-1.08 - .42 + i * .21)
    wa(-.02 - .41 + i * .205)
    wa(cx - .38 + i * .19)
# つぎ当て（青い幕の、両がわ）
for s in (-1, 1):
    o = box((-1.22, -.010 + s * .098, 1.12), (.34, .02, .30), CREAM, .004, (0, 8, 0), name="tsugi")
    for a in (-1, 1):
        for b in (-.09, .02, .11):
            box((-1.22 + a * .165 + b * .14, -.010 + s * .110, 1.12 + b), (.07, .012, .014), WINE2, 0, (0, 8, 0), name="nuime")
# 台のおもし：砂袋
for x, y, r in ((-1.70, .40, 8), (1.70, .42, -6)):
    b = loft([[(a * w, y0 + q * w, z) for a, q in ((-.17, -.09), (-.11, -.14), (.11, -.14), (.17, -.09), (.17, .09), (.11, .14), (-.11, .14), (-.17, .09))] for z, w, y0 in ((0, .75, 0), (.05, 1, 0), (.11, .98, 0), (.16, .6, 0))], CREAM, name="sunabukuro")
    move(b, (x, y, .135), (0, 0, 90 + r))
    beam((x, y - .10, .285), (x, y - .22, .325), .09, .04, CREAM, .006, "mimi")
    ring([(x - .035, y - .115, .29), (x + .035, y - .115, .29), (x + .035, y - .125, .325), (x - .035, y - .125, .325)], .012, WINE)
save(HERE, "oki_nuno")
