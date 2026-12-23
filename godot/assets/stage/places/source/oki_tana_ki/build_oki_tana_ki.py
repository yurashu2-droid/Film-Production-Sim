import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, HERE)
from tana import *
start()
R = random.Random(4)
TEAL, TEAL2, FD = mat("teal", "#4E777C"), mat("teal2", "#3F666B"), mat("tetsu", "#46525C", .5)
RUST, ROPE = mat("sabi", "#A65F3A"), mat("nawa", "#D9C08A")
W1, W2, W3, BARK, END = mat("ki1", "#CF9F60"), mat("ki2", "#A87440"), mat("ki3", "#7E5232"), mat("kawa", "#5E4232"), mat("koguchi", "#E6C993")
CREAM, RED, ORANGE = mat("cream", "#E9DFC4"), mat("aka", "#C93A32"), mat("daidai", "#D9853F")
frame(TEAL, FD, RUST, W1, ROPE)
kanban(TEAL, TEAL2, W2, CREAM, ORANGE)
# 印：木と、積んだ板
for s, w, z in ((0, .27, 2.68), (1, .22, 2.79), (2, .16, 2.90)):
    prism([(-.42 - w, z), (-.42 + w, z), (-.42, z + .16)], .084 + s * .004, CREAM, name="in")
prism([(-.46, 2.60), (-.38, 2.60), (-.38, 2.69), (-.46, 2.69)], .084, CREAM, name="in")
for i, (a, b) in enumerate(((.02, .78), (.10, .86), (.05, .70))):
    z = 2.66 + i * .115
    prism([(a, z), (b, z), (b, z + .08), (a, z + .08)], .084, CREAM, name="in")


def wood(o, m=END):
    return paint(o, m, lambda c, n: abs(n.x) > .9)


def bar(x0, x1, y, z, w, h, m, rot=0, b=.008):
    """木口の明るい角材。z は下の面。"""
    return wood(box(((x0 + x1) / 2, y, z + h / 2), (x1 - x0, w, h), m, b, (0, 0, rot), name="zai"))


def log(x0, x1, y, z, r, m=BARK, n=9):
    L = x1 - x0
    o = lathe([(r * .72, 0), (r, .008), (r * 1.03, L * .35), (r * .95, L * .7), (r * .93, L - .008), (r * .66, L)], m, n, (x0, y, z), (0, 90, 0), name="maruta")
    paint(o, END, lambda c, n: abs(n.x) > .8)
    for x, s in ((x0, -1), (x1, 1)):
        lathe([(r * .36, 0), (r * .36, .006)], W1, 5, (x - .003 * (s > 0) - .003, y, z), (0, 90, 0), name="nenrin")
    return o


# 1段目：手前に丸太3本、奥に電柱の切れはし
z = Z[0]
log(-1.78, 1.70, -.28, z + .150, .155)
log(-1.62, 1.86, -.64, z + .165, .17)
log(-1.45, 1.40, -.46, z + .415, .14)
for x in (-.75, .70):
    ring([(x, -.82, z + .13), (x, -.80, z + .27), (x, -.53, z + .555), (x, -.39, z + .555), (x, -.12, z + .27), (x, -.12, z + .06), (x, -.24, z - .01), (x, -.68, z - .01)], .018, ROPE)
    ball((x, -.67, z + .42), .042, ROPE, 1, name="musubi")
    tube([(x, -.67, z + .42), (x + .05, -.74, z + .33), (x + .03, -.80, z + .22)], .013, ROPE, 4)
o = lathe([(.17, 0), (.175, .01), (.15, 2.4), (.145, 2.41), (.02, 2.50)], W3, 9, (1.72, .47, z + .165), (0, -90, 0), name="denchu")
paint(o, END, lambda c, n: n.x > .8)
for x in (1.0, .55, .1):                                  # 足場くぎ
    for s in (-1, 1):
        tube([(x + s * .1, .47, z + .16), (x + s * .1, .47 + s * .25, z + .25), (x + s * .1, .47 + s * .25, z + .29)], .013, FD, 5, "kugi")
box((-.50, .47, z + .35), (.12, .74, .10), W2, .01, name="udegi")
box((-.50, .47, z + .20), (.05, .38, .32), FD, .006, name="kanagu")
for y in (.20, .47, .74):
    lathe([(.062, 0), (.062, .05), (.03, .06), (.05, .08), (.035, .12)], CREAM, 6, (-.50, y, z + .395), name="gaishi")
bar(-1.80, -.92, .30, z, .20, .16, W1)
bar(-1.70, -.92, .55, z, .22, .13, W2)
bar(-1.88, -.95, .42, z + .13, .24, .12, W3, 3)

# 2段目：手前に角材の束、奥に板の山
z = Z[1]
for j in range(3):
    for i in range(5):
        if j == 2 and i != 1:
            continue
        a, b = -1.72 + R.uniform(-.16, .12), 1.62 + R.uniform(-.2, .2)
        bar(a, b, -.22 - i * .132, z - .002 + j * .127, .125, .128, R.choice((W1, W1, W2, W1, W3)), 0, .008 if i == 4 or j == 2 or (j == 1 and i != 1) else 0)
for x in (-.82, .80):
    lash(x, -.82, -.155, z, z + .255, ROPE, -1)
for j in range(6):
    h = (.05, .07, .045, .06, .05, .05)[j]
    bar(-1.75 + R.uniform(-.2, .25), 1.55 + R.uniform(-.25, .3), .48 + R.uniform(-.03, .03), z - .002, .56 - j * .035, h + .003, (W2, W1, W3, W1, W2, W1)[j], R.uniform(-.8, .8))
    z += h
lash(-.70, .19, .77, Z[1], z, ROPE, 1)
lash(.62, .19, .77, Z[1], z, ROPE, 1)

# 3段目：手前に階段の手すり、奥に細い板の束
z = Z[2]
g = []
g.append(box((-.05, 0, .035), (2.75, .09, .07), CREAM, .01, name="tesuri"))
g.append(loft([[(x, y, zz) for y, zz in ((-.045, .45), (.045, .45), (.065, .49), (.04, .53), (-.04, .53), (-.065, .49))] for x in (-1.42, 1.30)], RED if 0 else W3, name="tesuri"))
for i in range(9):
    if i == 6:
        continue                                          # 1本抜けている
    g.append(lathe([(.030, .06), (.018, .14), (.044, .25), (.018, .37), (.030, .46)], CREAM, 5, (-1.18 + i * .29, 0, 0), name="tesuri"))
g.append(box((-1.49, 0, .27), (.15, .15, .56), W3, .014, name="tesuri"))
g.append(lathe([(.05, .54), (.05, .56), (.095, .62), (.095, .66), (.03, .74)], W3, 8, (-1.49, 0, 0), name="tesuri"))
for o in g:
    move(o, (0, -.44, z - .006), (-31, 0, 0))
for x in (-MX, MX):                                       # 柱に結んである
    ring([(x - .1, -.23, z + .35), (x + .1, -.23, z + .35), (x + .1, .11, z + .33), (x - .1, .11, z + .33)], .016, ROPE)
bar(-1.35, 1.62, -.76, z - .002, .11, .10, W1)
for j, (a, b, y, w, h, m) in enumerate(((-1.72, 1.45, .32, .30, .06, W1), (-1.5, 1.70, .66, .32, .06, W2), (-1.6, 1.55, .47, .50, .05, W3), (-1.35, 1.62, .42, .30, .07, W1), (-1.70, 1.2, .67, .14, .13, TEAL))):
    bar(a, b, y, z - .002 + (0, 0, .057, .104, .104)[j], w, h + .004, m, (0, .5, -.6, .8, 0)[j])
lash(-.55, .16, .82, z, z + .23, ROPE, 1)
lash(.72, .16, .82, z, z + .18, ROPE, 1)

# 4段目：いちばん長い板と、赤いくつ下
z = Z[3]
bar(-1.80, 1.97, -.42, z - .002, .26, .055, W1)
bar(-1.60, 1.50, -.70, z - .002, .20, .05, W2)
bar(-1.45, 1.42, -.50, z + .048, .22, .05, W3, .6)
bar(-1.70, 1.30, .30, z - .002, .20, .06, W2)
bar(-1.30, 1.66, .55, z - .002, .22, .06, W1)
log(-1.55, 1.15, .77, z + .06, .065, W3, 7)
lash(-.6, -.80, -.29, z, z + .098, ROPE, -1)
lash(.7, -.80, -.29, z, z + .098, ROPE, -1)
lash(.5, .20, .83, z, z + .12, ROPE, 1)
xs = 1.86
for dx in (-.02, .02):
    ring([(xs + dx, -.565, z - .015), (xs + dx, -.565, z + .067), (xs + dx, -.275, z + .067), (xs + dx, -.275, z - .015)], .017, ROPE)
sock = [(-.085, .02), (.075, .02), (.082, -.28), (.09, -.40), (.05, -.47), (-.05, -.48), (-.20, -.46), (-.245, -.41), (-.22, -.35), (-.10, -.31), (-.075, -.24)]
yk = -.60
sx = xs + .02
o = prism(sock, .085, RED, (sx, yk, z - .02), (0, 4, 0), .012, "kutsushita")
prism([(-.095, .03), (.085, .03), (.085, -.05), (-.092, -.05)], .105, CREAM, (sx, yk, z - .02), (0, 4, 0), .012, "fuchi")
prism([(-.17, -.475), (-.255, -.43), (-.245, -.365), (-.19, -.335)], .097, CREAM, (sx, yk, z - .02), (0, 4, 0), 0, "tsumasaki")
prism([(.095, -.32), (.105, -.42), (.045, -.485), (.02, -.42)], .097, CREAM, (sx, yk, z - .02), (0, 4, 0), 0, "kakato")
prism([(-.09, -.13), (.085, -.13), (.085, -.17), (-.085, -.17)], .093, CREAM, (sx, yk, z - .02), (0, 4, 0), name="shima")
ball((sx, yk + .03, z + .035), .05, RED, 1, (1.3, .9, .8), name="musubi")
save(HERE, "oki_tana_ki")
