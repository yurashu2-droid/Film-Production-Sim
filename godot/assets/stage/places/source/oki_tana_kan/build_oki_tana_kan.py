import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "oki_tana_ki"))
from tana import *
start()
R = random.Random(8)
TEAL, TEAL2, FD = mat("teal", "#4E777C"), mat("teal2", "#3F666B"), mat("tetsu", "#46525C", .5)
RUST, ROPE = mat("sabi", "#A65F3A"), mat("nawa", "#D9C08A")
RUST2, GRAY, DARK = mat("sabi2", "#7F4630"), mat("aen", "#9AA6AB", .5), mat("ana", "#2B2E36")
W1, W2, CREAM, ORANGE = mat("ki1", "#CF9F60"), mat("ki2", "#A87440"), mat("cream", "#E9DFC4"), mat("daidai", "#D9853F")
BRASS, BRASS2 = mat("shinchu", "#EDB53A", .35, .25), mat("shinchu2", "#B97F22", .4, .25)
frame(TEAL, FD, RUST, W1, ROPE, (0, 2, 1))
kanban(TEAL, TEAL2, W2, CREAM, ORANGE)
# 印：曲がり管と、しずく。管の口3つ
prism([(-.90, 2.86), (-.90, 3.00), (-.42, 3.00), (-.34, 2.92), (-.34, 2.74), (-.48, 2.74), (-.48, 2.86)], .084, CREAM, name="in")
prism([(-.96, 2.83), (-.96, 3.03), (-.89, 3.03), (-.89, 2.83)], .088, CREAM, name="in")
prism([(-.51, 2.69), (-.51, 2.76), (-.31, 2.76), (-.31, 2.69)], .088, CREAM, name="in")
prism([(-.41, 2.67), (-.37, 2.61), (-.41, 2.575), (-.45, 2.61)], .084, ORANGE, name="in")
for x, zz in ((.18, 2.70), (.52, 2.70), (.35, 2.93)):
    for r, d, m in ((.125, .084, CREAM), (.070, .088, DARK)):
        prism([(x + r * math.cos(math.pi * (i + .5) / 4), zz + r * math.sin(math.pi * (i + .5) / 4)) for i in range(8)], d, m, name="in")


def kan(x0, x1, y, z, r, m, n=8, t=.2, fl=0, rot=(0, 0), fuka=.10):
    n = 6 if r < .11 else n
    z += r * math.cos(math.pi / n) - .003        # z は下の面
    """口の開いた管。x の向き。z は下の面。fl は両はしの継ぎ手の出っぱり。"""
    L, ri = x1 - x0, r * (1 - t)
    p = [(ri * .98, fuka), (ri, 0)]
    if fl:
        p += [(r + fl, 0), (r + fl, .05), (r, .052), (r, L - .052), (r + fl, L - .05), (r + fl, L)]
    else:
        p += [(r, 0), (r, L)]
    p += [(ri, L), (ri * .98, L - fuka)]
    o = lathe(p, m, n, (0, 0, -L / 2), name="kan")
    paint(o, DARK, lambda c, nn: math.hypot(c.x, c.y) < ri)
    return move(o, ((x0 + x1) / 2, y, z), (0, 90 + rot[0], rot[1]))


c8 = math.cos(math.pi / 8)
# 1段目：手前に太いさび管3本、奥に煙突
z = Z[0]
for i, (a, b, y, zz, r, m, fl) in enumerate(((-1.75, 1.60, -.30, .0, .16, RUST2, .02), (-1.55, 1.85, -.68, .0, .16, RUST, .02), (-1.68, 1.45, -.49, .245, .14, GRAY, 0))):
    kan(a, b, y, z + zz, r, m, 8, .18, fl)
lathe([(.172, 0), (.172, .40)], ORANGE, 8, (.25, -.68, z + .145), (0, 90, 0), name="tsugi")          # つぎ当ての帯
for x in (-.75, .85):
    ring([(x, -.875, z + .13), (x, -.84, z + .29), (x, -.57, z + .585), (x, -.41, z + .585), (x, -.12, z + .27), (x, -.12, z + .06), (x, -.24, z - .012), (x, -.76, z - .012)], .02, ROPE)
    ball((x, -.72, z + .43), .042, ROPE, 1, name="musubi")
    tube([(x, -.72, z + .43), (x + .05, -.80, z + .33), (x + .03, -.87, z + .22)], .014, ROPE, 3, "himo")
y = .48
o = lathe([(.17, 0), (.19, .01), (.19, .12), (.165, .13), (.16, .85), (.18, .86), (.18, .93), (.16, .94), (.155, 1.75), (.175, 1.76), (.175, 1.83), (.15, 1.84), (.15, 2.35), (.11, 2.36)], CREAM, 8, (-1.85, y, z + .149), (0, 90, 0), name="entotsu")
paint(o, RUST, lambda c, n: 1.2 < c.x + 1.85 - .95 < 1.45 and abs(n.x) < .3 or c.x > .35)
for a in (45, 135, 225, 315):
    dy, dz = .12 * math.cos(math.radians(a)), .12 * math.sin(math.radians(a))
    beam((.46, y + dy, z + .149 + dz), (.68, y + dy * 1.1, z + .149 + dz * 1.1), .03, .03, FD, 0, "boushi")
lathe([(.27, 0), (.25, .03), (.03, .20)], RUST, 8, (.67, y, z + .149), (0, 90, 0), name="boushi")
# 奥の右：曲がり管（ひじ）と、じゃ口の輪
kan(1.02, 1.80, .30, z, .10, GRAY, 8, .2, .02)
soft(tube(curve([(1.05, .62, z + .070), (1.45, .62, z + .085), (1.70, .62, z + .12), (1.78, .62, z + .32)], 2), .085, RUST2, 7, "hiji"), 30)
lathe([(.115, 0), (.115, .05), (.07, .05), (.068, .02)], RUST2, 8, (1.775, .62, z + .30), (0, 10, 0), name="hiji")

# 2段目：手前に雨どい（半分の筒）、奥に細い管の束
z = Z[1]


def toi(x0, x1, y, z, r, m, ue=1):
    """雨どい。半分の筒。ue=-1 でふせて置く。"""
    a = [math.pi * i / 6 for i in range(7)]
    s = [(-r * math.cos(t), -r * math.sin(t) * ue) for t in a] + [(r * .88 * math.cos(t), -r * .88 * math.sin(t) * ue) for t in a]
    return loft([[(x, y + p, z + q) for p, q in s] for x in (x0, x1)], m, name="toi")


toi(-1.70, 1.55, -.28, z + .135, .135, CREAM)
toi(-1.50, 1.70, -.60, z + .135, .135, TEAL)
toi(-1.62, 1.35, -.28, z + .18, .135, CREAM)
toi(-1.76, 1.62, -.60, z + .18, .135, CREAM)
toi(-1.40, 1.52, -.60, z + .225, .135, W2)
kan(-1.55, 1.10, -.28, z + .06, .06, CREAM, 6, .2)       # たてどい
o = loft([[(x, -.28 + p * w, z + .15 + q * h) for p, q in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for x, w, h in ((1.08, .062, .062), (1.22, .062, .062), (1.38, .13, .13), (1.66, .13, .13))], CREAM, name="masu")
paint(o, DARK, lambda c, n: n.x > .9)
lash(-.80, -.745, -.14, z, z + .23, ROPE, -1, .02, 1)
lash(.62, -.745, -.14, z, z + .23, ROPE, -1, .02, 1)
for i, (a, b) in enumerate(((0, 0), (1, 0), (2, 0), (3, 0), (.5, 1), (1.5, 1), (2.5, 1))):
    kan(-1.70 + R.uniform(-.2, .25), 1.60 + R.uniform(-.35, .25), .25 + a * .142, z + b * .115, .071, (RUST, GRAY, RUST2, RUST, RUST2, TEAL, RUST, GRAY, RUST)[i], 6, .25, fuka=.06)
lash(-.62, .18, .75, z, z + .245, ROPE, 1, .02, 1)
lash(.75, .18, .75, z, z + .245, ROPE, 1, .02, 1)

# 3段目：手前にサクソホン（管のふり）、奥に管
z = Z[2]
kan(-1.65, 1.60, -.22, z, .09, RUST, 8, .2, .015)
kan(-1.40, 1.70, .27, z, .10, GRAY, 8, .2, .02)
kan(-1.75, 1.35, .53, z, .10, RUST2, 8, .2, .02)
kan(-1.55, 1.55, .765, z, .07, CREAM, 8, .2)
soft(tube(curve([(-1.05, .40, z + .205), (-.5, .40, z + .205), (.25, .40, z + .205), (.45, .43, z + .205), (.52, .62, z + .205), (.38, .74, z + .205), (.1, .76, z + .165)], 2), .055, RUST, 6, "hiji"), 30)
lash(-.70, .17, .84, z, z + .30, ROPE, 1, .02, 1)
# サクソホン。x に寝かせ、右でU字に返って、朝顔が左上・手前をむく
y0 = -.52
P = lambda x, zz, dy=0: (x, y0 + dy, z + zz)
neck = curve([P(-1.42, .335), P(-1.28, .345), P(-1.17, .27), P(-1.10, .15), P(-.95, .098)], 3)
soft(tube(neck, [.020 + .014 * i / (len(neck) - 1) for i in range(len(neck))], BRASS, 7, "sakkusu"), 25)
beam(P(-1.58, .315), P(-1.40, .335), .045, .045, DARK, .008, "utaguchi")
beam(P(-1.44, .333), P(-1.39, .336), .06, .06, CREAM, .006, "utaguchi")
soft(lathe([(.045, 0), (.05, .01), (.05, .05), (.038, .055), (.068, 1.55)], BRASS, 8, P(-1.0, .098), (0, 90, 0), name="sakkusu"), 25)
bow = curve([P(.52, .098), P(.68, .10), P(.80, .17), P(.80, .30, -.02), P(.68, .37, -.04), P(.52, .37, -.06)], 3)
soft(tube(bow, [.070 + .024 * i / (len(bow) - 1) for i in range(len(bow))], BRASS, 8, "sakkusu"), 25)
bell = [(.53, .37, -.055, .096), (.30, .375, -.075, .104), (.08, .385, -.115, .125), (-.07, .40, -.17, .165), (-.16, .41, -.21, .235)]
ro = []
for x, zz, dy, r in bell + [(-.14, .408, -.195, .21), (.10, .385, -.10, .09)]:
    ro.append([(x - (.55 if x < .05 else .25 if x < .1 else 0) * r * math.cos(t), y0 + dy + r * math.cos(t) * .97, z + zz + r * math.sin(t)) for t in [2 * math.pi * (i + .5) / 10 for i in range(10)]])
o = loft(ro, BRASS, name="sakkusu")
nf = len(o.data.polygons)
o.data.materials.append(BRASS2)
o.data.materials.append(DARK)
for i, f in enumerate(o.data.polygons):
    if 50 <= i < 60:
        f.material_index = 1
    if i == nf - 1:
        f.material_index = 2
for x in (.52, -.93):
    lathe([(.082 if x > 0 else .055, 0), (.082 if x > 0 else .055, .035)], BRASS2, 8, P(x, .098), (0, 90, 0), name="wa")
box(P(.40, .23, -.03), (.03, .03, .12), BRASS2, 0, name="sasae")
tube([P(-.86, .175, -.02), P(.42, .195, -.02)], .010, BRASS2, 4, "bou")
for i, (x, r) in enumerate(((-.74, .034), (-.58, .036), (-.42, .038), (-.22, .040), (-.05, .044), (.14, .048), (.33, .050))):
    a = 34
    rr = .050 + .017 * (x + 1) / 1.5
    lathe([(r, rr * .6), (r * .8, rr + .028)], (CREAM if i % 3 else BRASS2), 6, P(x, .098), (90, 0, 0), name="kii")
    box(P(x, .16, -.035), (.018, .07, .05), BRASS2, 0, name="ude2")
ring([P(-.62, .02, -.075), P(-.62, .16, -.075), P(-.62, .19, .0), P(-.62, .16, .40), P(-.62, -.012, .40), P(-.62, -.012, .0)], .015, ROPE)

# 4段目：細長い管。1本は先が曲がっている
z = Z[3]
soft(tube(curve([(-1.70, -.32, z + .045), (0, -.32, z + .045), (1.55, -.32, z + .045), (1.80, -.32, z + .02), (1.92, -.32, z - .16)], 3), .05, GRAY, 6, "magari"), 30)
lathe([(.075, 0), (.075, .07)], RUST, 7, (1.925, -.32, z - .20), (0, -12, 0), name="magari")
kan(-1.55, 1.65, -.50, z, .055, RUST, 6, .25)
kan(-1.80, 1.25, -.70, z, .065, RUST2, 6, .25)
kan(-1.65, 1.50, .32, z, .075, TEAL, 6, .25)
kan(-1.50, 1.75, .52, z, .055, GRAY, 6, .25)
kan(-1.72, 1.40, .72, z, .065, RUST, 6, .25)
lash(-.6, -.77, -.26, z, z + .12, ROPE, -1, .02, 1)
lash(.7, .24, .79, z, z + .14, ROPE, 1, .02, 1)
save(HERE, "oki_tana_kan")
