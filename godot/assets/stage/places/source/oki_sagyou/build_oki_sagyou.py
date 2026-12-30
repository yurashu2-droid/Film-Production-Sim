import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "oki_tana_ki"))
from tana import *
start()
R = random.Random(5)
TEAL, FD, RUST, STEEL = mat("teal", "#4E777C"), mat("tetsu", "#46525C", .5), mat("sabi", "#A65F3A"), mat("hagane", "#A9B4B8", .45)
W1, W2, W3 = mat("ki1", "#CF9F60"), mat("ki2", "#A87440"), mat("ki3", "#7E5232")
RED, RED2, YEL, CREAM, DARK, MINT = mat("aka", "#C93A32"), mat("aka2", "#97392B"), mat("kiiro", "#EDB53A"), mat("cream", "#E9DFC4"), mat("kuro", "#2B2E36"), mat("mizu", "#7FC0B4")
HI = mat("hi_denkyu", "#FFF1C4", emit=2.2)
T = .88

# 台：厚い板3枚、角材の足、下の棚
for i, (y, w, a, b, m) in enumerate(((-.355, .29, -1.75, 1.72, W1), (-.065, .28, -1.70, 1.75, W2), (.235, .31, -1.74, 1.70, W1))):
    box(((a + b) / 2, y, T - .05), (b - a, w - .008, .10), m, .012, name="ten")
for x in (-1.45, 1.45):
    box((x, -.03, T - .15), (.13, .80, .11), W3, .01, name="ukegi")
    for y in (-.36, .33):
        lo = .07 if (x > 0 and y < 0) else 0
        box((x, y, (lo + T - .2) / 2), (.13, .13, T - .2 - lo), W3, .01, name="ashi")
    box((x, -.015, .19), (.09, .80, .10), W2, .008, name="nuki")
    for y in (-.36, .33):
        for z in (.19, T - .15):
            lathe([(.022, 0), (.022, .02)], STEEL, 6, (x + (.044 if z < .3 else .064) * (1 if x > 0 else -1), y, z), (0, 90 * (1 if x > 0 else -1), 0), name="boruto")
for z, h, m, r in ((.0175, .035, TEAL, 5), (.0525, .036, RED2, -6)):       # 短い足の下に、本を2冊
    box((1.45, -.36, z), (.22, .17, h), m, .004, (0, 0, r), name="hon")
box((0, .33, T - .15), (2.9, .06, .10), W2, .008, name="maku")
beam((-1.42, .37, .26), (-.55, .37, T - .16), .05, .07, W2, .006, "sujikai")
for y, m in ((-.27, W2), (-.02, W1), (.23, W2)):
    box((0, y, .255), (3.06, .235, .035), m, .005, name="tana")

# 後ろの格子
for x in (-1.60, 1.60):
    box((x, .435, 1.18), (.07, .07, 1.44), TEAL, .008, name="koushi")
box((0, .435, 1.865), (3.34, .08, .07), TEAL, .008, name="koushi")
box((0, .435, .975), (3.14, .06, .06), TEAL, .008, name="koushi")
for i in range(1, 14):
    x = -1.6 + i * 3.2 / 14
    tube([(x, .435, .98), (x, .435, 1.85)], .009, FD, 4, "ami")
for i in range(1, 5):
    z = .95 + i * .20
    tube([(-1.58, .424, z), (1.58, .424, z)], .009, FD, 4, "ami")


def hook(x, z):
    tube([(x, .43, z + .03), (x, .375, z), (x, .355, z + .03)], .010, STEEL, 4, "kagi")


def tool(poly, x, z, m, d=.025, rot=0, y=.375, b=.004):
    return prism(poly, d, m, (x, y, z), (0, rot, 0), b, "dougu")


# のこぎり
hook(-1.36, 1.72)
saw = [(0, .07), (0, -.07)] + [q for i in range(8) for q in ((-.0 + .045 + i * .058, -.075 + i * .006), (.045 + .029 + i * .058, -.052 + i * .006))] + [(.54, -.03), (.55, .02)]
tool(saw, -1.20, 1.66, STEEL, .012, 0, .375, 0)
tool([(-.02, .09), (-.20, .10), (-.24, .03), (-.21, -.09), (-.14, -.10), (-.02, -.07)], -1.17, 1.66, W3, .04)
tool([(-.08, .045), (-.16, .05), (-.17, -.03), (-.09, -.035)], -1.17, 1.66, DARK, .044, b=0)
# 大きなスパナ
hook(-.40, 1.72)
sp = [(-.035, -.22), (-.035, .16), (-.085, .20), (-.085, .29), (-.035, .33), (-.035, .25), (0, .225), (.035, .25), (.035, .33), (.085, .29), (.085, .20), (.035, .16), (.035, -.22), (.07, -.26), (.06, -.33), (-.06, -.33), (-.07, -.26)]
tool(sp, -.375, 1.505, TEAL, .035, 6)
# ペンチ
hook(.78, 1.72)
tool([(-.02, .0), (-.09, -.10), (-.10, -.26), (-.065, -.26), (-.05, -.12), (0, -.04), (.05, -.12), (.065, -.26), (.10, -.26), (.09, -.10), (.02, .0), (.045, .05), (.022, .14), (.004, .14), (0, .06), (-.004, .14), (-.022, .14), (-.045, .05)], .78, 1.64, RED, .035)
lathe([(.026, 0), (.026, .012)], STEEL, 6, (.78, .358, 1.625), (90, 0, 0), name="dougu")
# 巻いたテープと、ひもの輪
hook(1.12, 1.72)
o = lathe([(.062, 0), (.10, 0), (.10, .055), (.062, .055)], YEL, 10, (1.12, .40, 1.658), (90, 0, 0), name="dougu")
paint(o, DARK, lambda c, n: math.hypot(c.x - 1.12, c.z - 1.658) < .066)
hook(1.40, 1.72)
for k in range(2):
    ring([(1.40 + .10 * math.sin(t) + k * .02, .37 + k * .03, 1.55 + .17 * math.cos(t)) for t in [2 * math.pi * i / 8 for i in range(8)]], .018, W1, 4, "himo")
# 裏側に、軍手
for x, r in ((-.72, 8), (-.50, -10)):
    prism([(-.05, .10), (.05, .10), (.055, -.02), (.095, -.05), (.085, -.085), (.05, -.07), (.045, -.17), (.018, -.18), (.01, -.13), (-.01, -.18), (-.045, -.17), (-.055, -.04)], .035, CREAM, (x, .459, 1.72), (0, r, 0), .004, "gunte")
    box((x, .459, 1.80), (.11, .045, .04), RED, .004, name="gunte")

# 万力
vx, vy = -1.40, -.27
box((vx, vy, T + .02), (.22, .24, .05), FD, .008, name="manriki")
box((vx, vy, T + .09), (.12, .15, .12), TEAL, .012, name="manriki")
box((vx, vy + .06, T + .20), (.22, .10, .14), TEAL, .014, name="manriki")
box((vx, vy - .10, T + .19), (.20, .07, .15), TEAL, .014, name="manriki")
box((vx, vy + .003, T + .25), (.19, .014, .05), STEEL, 0, name="manriki")
box((vx, vy - .058, T + .25), (.19, .014, .05), STEEL, 0, name="manriki")
o = box((vx + .01, vy - .028, T + .36), (.055, .047, .28), RUST, .006, name="kan")      # はさんだ角の管
box((vx, vy - .02, T + .16), (.07, .30, .05), FD, 0, name="manriki")
lathe([(.026, 0), (.026, .09)], STEEL, 7, (vx, -.375, T + .165), (90, 0, 0), name="manriki")
tube([(vx - .10, -.452, T + .10), (vx + .10, -.452, T + .23)], .012, STEEL, 5, "manriki")
for s in (-1, 1):
    ball((vx + s * .10, -.452, T + .165 + s * .065), .022, RED, 1, name="manriki")

# 金づち（台に寝かせてある）
beam((-1.02, -.40, T + .032), (-.62, -.27, T + .032), .042, .034, W1, .008, "kanaduchi")
q = V((.40, .13, 0)).normalized()
beam((-1.02 + .13 * q.y, -.40 - .11, T + .037), (-1.02 - .09 * q.y - .02, -.40 + .13, T + .037), .075, .080, FD, .012, "kanaduchi")
# ねじの缶3つ
for x, y, r, h, m, m2 in ((-.98, .10, .085, .17, RED, STEEL), (-.77, .18, .075, .13, YEL, RUST), (-1.17, .20, .08, .21, MINT, STEEL)):
    o = lathe([(r, 0), (r, h * .3), (r * .96, h * .33), (r * .96, h * .7), (r, h * .73), (r, h), (r * .9, h), (r * .88, h - .03)], CREAM, 9, (x, y, T - .002), name="kan")
    paint(o, m, lambda c, n: T + h * .31 < c.z < T + h * .72)
    paint(o, DARK, lambda c, n: math.hypot(c.x - x, c.y - y) < .01 and c.z > T + .05)
    for k in range(4):
        a, d = k * 1.7 + x * 9, r * .5
        p = V((x + d * math.cos(a), y + d * math.sin(a), T + h - .04))
        e = p + V((math.cos(a) * .035, math.sin(a) * .035, .085 + k * .012))
        beam(p, e, .016, .016, m2, 0, "neji")
        beam(e - (e - p).normalized() * .01, e + (e - p).normalized() * .016, .042, .042, m2, 0, "neji")
for x, y in ((-.62, .02), (-.70, -.08), (-.55, -.12)):
    lathe([(.026, 0), (.026, .018)], RUST, 6, (x, y, T - .001), name="natto")


# ばらした時計
def haguruma(r, n, m, c, rot=(90, 0, 0), d=.022):
    p = []
    for i in range(n):
        for a, k in ((-.30, .80), (-.16, 1), (.16, 1), (.30, .80)):
            t = 2 * math.pi * (i + a) / n
            p.append((r * k * math.cos(t), r * k * math.sin(t)))
    o = prism(p, d, m, c, rot, 0, "haguruma")
    lathe([(r * .28, 0), (r * .28, d + .02)], DARK, 6, (c[0], c[1], c[2] - d / 2 - .001), name="jiku")
    return o


cx, cy = 1.24, .17
tilt = (68, 0, 0)
g = [lathe([(.17, 0), (.20, .02), (.20, .10), (.165, .11), (.16, .075)], RED, 12, name="tokei")]
paint(g[0], CREAM, lambda c, n: math.hypot(c.x, c.y) < .02 and c.z > .05)
for i in range(12):
    a = i * math.pi / 6
    if i % 3 == 0:
        g.append(box((.125 * math.cos(a), .125 * math.sin(a), .078), (.035, .018, .010), DARK, 0, (0, 0, math.degrees(a)), name="tokei"))
g.append(box((-.035, .03, .080), (.10, .018, .012), DARK, 0, (0, 0, -40), name="tokei"))
for s in (-1, 1):
    g.append(ball((s * .11, .20, .05), .062, YEL, 1, (1, .8, 1), name="tokei"))
    g.append(beam((s * .10, -.15, .05), (s * .15, -.235, .05), .03, .03, YEL, 0, "tokei"))
for o in g:
    move(o, (cx, cy + .07, T + .202), tilt)
box((cx, .335, T + .10), (.10, .10, .20), W3, .008, name="tate")
haguruma(.105, 9, YEL, (.96, -.24, T + .010))
haguruma(.075, 8, STEEL, (1.13, -.31, T + .010), (90, 0, 20))
haguruma(.060, 7, YEL, (1.12, -.14, T + .010), (90, 0, 8))
haguruma(.085, 8, RUST, (1.46, -.20, T + .010), (90, 0, 12))
beam((1.24, -.40, T + .006), (1.42, -.36, T + .006), .022, .012, DARK, 0, "hari")
# 飛び出したぜんまい
tube([(cx + .035 * math.cos(i * 1.4), cy + .06 + .035 * math.sin(i * 1.4), T + .40 + i * .0125) for i in range(17)] + [(cx + .10, cy + .02, T + .63)], .008, STEEL, 4, "zenmai")

# 丸い電気スタンド
lathe([(.115, 0), (.115, .025), (.05, .05), (.03, .08)], TEAL, 10, (.62, .26, T - .002), name="denki")
el, tp = V((.86, .30, 1.36)), V((.56, .16, 1.70))
beam((.62, .26, T + .05), el, .028, .028, FD, 0, "denki")
beam(el, tp, .028, .028, FD, 0, "denki")
lathe([(.038, -.03), (.038, .03)], RED, 8, el, (90, 0, 0), name="denki")
aim = (V((.12, -.18, 1.22)) - tp).normalized()
rt = [math.degrees(a) for a in aim.to_track_quat("Z", "Y").to_euler()]
o = lathe([(.035, -.05), (.05, .0), (.16, .13), (.165, .15), (.145, .14), (.04, .03)], TEAL, 10, tp, rt, name="denki")
paint(o, CREAM, lambda c, n: n.dot(aim) > .1 and (c - tp).dot(aim) > .02 or (c - tp).dot(aim) > .02 and n.dot(c - tp - aim * (c - tp).dot(aim)) < -.01)
ball(tp + aim * .085, .062, HI, 2, name="hi_denkyu")
tube(curve([(.66, .28, T + .02), (.72, .40, T + .012), (.95, .385, T + .012), (1.0, .43, T + .10)], 3), .010, DARK, 4, "cord")

# 直しかけのロボット。右手のねじ回しで、自分の左腕を付けている
S0, O0 = 1.22, V((.02, -.17, T))
rb = []


def rp(o):
    rb.append(o)
    return o


for s in (-1, 1):
    rp(box((s * .065, -.02, .03), (.105, .16, .062), RED2, .012, name="robo"))
    rp(lathe([(.030, .05), (.030, .13)], STEEL, 7, (s * .065, 0, 0), name="robo"))
rp(box((0, 0, .235), (.26, .17, .23), RED, .018, name="robo"))
rp(box((-.02, -.088, .245), (.17, .012, .15), CREAM, .004, name="robo"))
prv = [(.045 * math.cos(math.pi * i / 6), .045 * math.sin(math.pi * i / 6)) for i in range(7)]
rp(prism(prv, .012, MINT, (-.05, -.096, .255), name="robo"))
rp(beam((-.05, -.104, .258), (-.028, -.104, .288), .006, .008, RED2, 0, "robo"))
for x, m in ((-.075, YEL), (-.04, RED), (-.005, YEL)):
    rp(box((x, -.097, .205), (.022, .016, .022), m, 0, name="robo"))
rp(lathe([(.045, .34), (.045, .385)], STEEL, 8, name="robo"))
# 頭：自分の左肩を見ている
hd = [box((0, 0, .095), (.27, .20, .18), YEL, .020, name="robo"), box((0, -.102, .095), (.225, .012, .13), DARK, .004, name="robo")]
for s in (-1, 1):
    hd.append(lathe([(.044, 0), (.044, .014)], CREAM, 10, (s * .055, -.106, .115), (90, 0, 0), name="robo"))
    hd.append(lathe([(.020, 0), (.020, .008)], DARK, 6, (s * .055 + .018, -.119, .100), (90, 0, 0), name="robo"))
    hd.append(lathe([(.034, 0), (.034, .03)], RED, 8, (s * .133, 0, .095), (0, 90 * s, 0), name="robo"))
hd.append(box((.055, -.112, .165), (.085, .014, .016), RED2, 0, (0, 14, 0), name="robo"))
hd.append(box((-.055, -.112, .168), (.085, .014, .016), RED2, 0, (0, 14, 0), name="robo"))
hd.append(box((.0, -.110, .052), (.09, .012, .014), CREAM, 0, name="robo"))
hd.append(prism([(.012, .056), (.052, .056), (.050, .026), (.032, .016), (.014, .026)], .018, RED, (0, -.114, 0), name="robo"))
hd.append(tube([(0, 0, .18), (.01, 0, .25)], .009, STEEL, 4, "robo"))
hd.append(ball((.012, 0, .265), .026, RED, 1, name="robo"))
for o in hd:
    rp(move(o, (0, 0, .365), (-10, 13, 26)))
# 右腕：胸の前をまわって左肩へ
sh, elb, hn = V((-.150, 0, .305)), V((-.225, -.15, .245)), V((-.045, -.245, .315))
rp(ball((-.145, 0, .305), .046, STEEL, 1, name="robo"))
rp(beam(sh, elb, .055, .055, CREAM, .010, "robo"))
rp(ball(elb, .040, STEEL, 1, name="robo"))
rp(beam(elb, hn, .055, .055, CREAM, .010, "robo"))
tip = V((.185, -.098, .305))
ax = (tip - hn).normalized()
rp(box(hn, (.075, .07, .075), RED2, .014, name="robo"))
rp(beam(hn - ax * .075, hn + ax * .065, .046, .046, YEL, .010, "neji_mawashi"))
rp(beam(hn + ax * .06, tip, .016, .016, STEEL, 0, "neji_mawashi"))
# 左腕：まだ少し外れている。ねじ1本と、ばねで、ぶら下がる
rp(tube([(.12, .02, .315), (.145, .02, .335), (.155, .0, .295), (.175, .02, .33), (.185, 0, .295), (.20, .01, .315)], .007, STEEL, 4, "robo"))
rp(lathe([(.050, -.055), (.050, .055)], STEEL, 8, (.215, -.005, .305), (90, 0, 12), name="robo"))
rp(lathe([(.022, 0), (.022, .025), (.016, .032)], YEL, 6, (.200, -.055, .305), (90, 0, 25), name="robo"))
e2, h2 = V((.275, -.01, .175)), V((.285, -.09, .055))
rp(beam((.222, -.005, .29), e2, .055, .055, CREAM, .010, "robo"))
rp(ball(e2, .038, STEEL, 1, name="robo"))
rp(beam(e2, h2, .055, .055, CREAM, .010, "robo"))
rp(prism([(-.045, .03), (.045, .03), (.055, -.03), (.028, -.052), (.020, -.015), (-.020, -.015), (-.028, -.052), (-.055, -.03)], .06, RED2, (h2.x, h2.y - .005, .051), (0, 0, 20), name="robo"))
# 背中のねじまき
rp(tube([(0, .07, .25), (0, .135, .25)], .014, STEEL, 6, "robo"))
rp(prism([(-.075, .035), (-.03, .035), (0, .010), (.03, .035), (.075, .035), (.095, 0), (.075, -.035), (.03, -.035), (0, -.010), (-.03, -.035), (-.075, -.035), (-.095, 0)], .020, YEL, (0, .135, .25), (0, 25, 0), name="robo"))
for o in rb:
    move(o, O0, (0, 0, -7), (0, 0, 0), (S0, S0, S0))
box((.02, -.17, T + .001), (.60, .42, .008), MINT, 0, (0, 0, 4), name="shikimono")
for o in rb:
    move(o, (0, 0, .003))

# 台の下：工具箱と、鉄板の束
z = .2705
box((-.72, -.10, z + .11), (.62, .30, .22), RED, .014, name="koubako")
prism([(-.31, 0), (.31, 0), (.24, .09), (-.24, .09)], .30, RED2, (-.72, -.10, z + .222), bevel=.008, name="koubako")
soft(tube([(-.86, -.10, z + .30), (-.86, -.10, z + .36), (-.58, -.10, z + .36), (-.58, -.10, z + .30)], .016, STEEL, 5, "koubako"))
for x in (-.90, -.54):
    box((x, -.258, z + .205), (.05, .02, .08), STEEL, .004, name="koubako")
zz = z
for i, (x, y, w, d, h, m, r) in enumerate(((.55, -.02, 1.30, .52, .030, STEEL, 1), (.50, -.05, 1.15, .48, .035, RUST, -2), (.62, -.02, 1.20, .50, .025, TEAL, 2), (.55, -.04, 1.05, .46, .030, STEEL, -1), (.60, -.04, 1.10, .40, .035, RUST, 3))):
    box((x, y, zz + h / 2), (w, d, h + .003), m, .005, (0, 0, r), name="teppan")
    zz += h
save(HERE, "oki_sagyou")
