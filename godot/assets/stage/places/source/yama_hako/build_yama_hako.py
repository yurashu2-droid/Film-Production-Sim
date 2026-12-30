"""つぶれた段ボール箱の山。  python dougu/bl.py yama_hako/build_yama_hako.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from yama_kit import *                                                # noqa

start()
CARD, CARD2, URA = mat("card", "#C4935A"), mat("card2", "#A97845"), mat("ura", "#7C5533")
TAPE, SUMI, RED, RED2 = mat("tape", "#E0CB98"), mat("sumi", "#33303A"), mat("red", "#B83A30"), mat("red2", "#8C2A2A")
GOLD, WHITE, TEAL, PINK = mat("gold", "#E2AC35", .45, .2), mat("white", "#F1EADB"), mat("teal", "#2E8C88"), mat("pink", "#D9748C")


def yajirushi(x, z, k=1.0, m=SUMI):
    """天地の印。前の面（y = -t/2）に刷ってある"""
    for q in (-.075, .075):
        prism([((q + a * .06) * k + x, b * k + z) for a, b in ((-.35, 0), (.35, 0), (.35, .09), (1, .09), (0, .17), (-1, .09), (-.35, .09))], .006, m, name="shirushi")
    box((x, .0, z - .025 * k), (.24 * k, .006, .018 * k), m, 0, name="shirushi")


# --- A 下の大きな箱。重みで、ふたの真ん中が落ちている
def tsubure_a(x, y, z):
    s = z / .5
    return (x * (1 + .06 * math.sin(s * math.pi * 1.5)) + .05 * s, y * (1 + .10 * math.sin(s * math.pi)) - .02 * s,
            z - .05 * s * (1 - min(1, (x / .47) ** 2)) - (.10 * s if x < -.3 and y < 0 else 0))


with oku((-.24, .20, 0), (0, 0, 12), tsubure_a):
    hako(.94, .74, .47, CARD, URA, (-86, -84, -86, -84), nx=4, nz=3, tape=TAPE)
    box((0, 0, .478), (.98, .085, .012), TAPE, 0, name="tape")

# --- B のぞく箱。穴の向こうから、目が2つ
with oku((.47, -.40, 0), (0, 0, 14)):
    b = box((0, 0, .245), (.68, .56, .49), CARD2, .012, name="nozoki", taper=(.97, 1.03))
    cut(b, box((0, 0, .245), (.64, .52, .45), URA, 0))
    for x, s in ((-.148, 0), (.148, 1)):
        cut(b, lathe([(.122, -.1), (.122, .1)], URA, 9 - s, (x, -.28, .275 + .012 * s), (90, 0, 13 * s), name="ana"))
        with oku((x, -.198, .272 + .012 * s)):
            ball((0, 0, 0), .098, WHITE, 2, name="me")
            lathe([(.044, 0), (.036, .012)], SUMI, 8, (.026, -.090, .012), (90, 0, 12), name="hitomi")
            ball((.040, -.104, .034), .012, WHITE, 1, name="hikari")
            with oku((0, 0, .012), (-14, 0, 0)):                      # まぶた
                o = lathe([(.108, .02), (.090, .062), (.045, .098), (.01, .108)], TEAL, 9, name="mabuta")
    for v in b.data.vertices:                                          # 後ろの角がつぶれている
        if v.co.x < -.2 and v.co.y > .2 and v.co.z > .3:
            v.co += V((.05, -.05, -.10))
    if 1:
        ball((0, -.03, .20), .17, SUMI, 1, (1.5, .9, 1.1), name="atama")  # 中の人の、暗い頭
        box((0, -.292, .425), (.10, .012, .11), TAPE, 0, name="tape")
    for x in (-1, 1):                                                  # 穴のふちの、切りのこし（やぶって開けた）
        with oku((x * .148 + .03 * x, -.292, .165), (38, 0, 8 * x)):
            prism([(-.06, 0), (.055, .005), (.03, -.055), (-.03, -.07)], .012, CARD2, name="kirinokoshi")
    box((0, 0, .492), (.09, .56, .012), TAPE, 0, name="tape")
    # 金の王冠。のぞく箱の上に、ななめに載る
    with oku((.06, .02, .488), (9, -8, 20)):
        bm = bmesh.new()
        n = 14
        rg = []
        for i in range(n):
            a = 2 * math.pi * i / n
            hh = .20 if i % 2 else .085
            k = 1.14 if i % 2 else 1.03
            rg.append([bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)) for r, z in ((.172, .0), (.172 * k, hh), (.155 * k, hh), (.155, 0))])
        for i in range(n):
            for j in range(4):
                bm.faces.new((rg[i][j], rg[(i + 1) % n][j], rg[(i + 1) % n][(j + 1) % 4], rg[i][(j + 1) % 4]))
        obj(bm, GOLD, "oukan")
        for i in range(1, n, 2):
            a = 2 * math.pi * i / n
            ball((math.cos(a) * .188, math.sin(a) * .188, .212), .024, RED if i % 4 == 1 else GOLD, 1, name="tama")
        lathe([(.182, .012), (.182, .045)], GOLD, 14, name="obi")

# --- C 上で横だおしの箱。口がこちらを向き、赤い布があふれる

def tsubure_c(x, y, z):
    s = max(0, z / .58)
    return (x - .07 * (y > 0) - .05 * math.sin(s * 3) * (x > 0), y - (y > 0) * (.11 * math.sin(s * math.pi * .8) * (abs(x) < .3) + (.10 * s if x > .3 else 0)), z)


with oku((-.27, .60, .395 + .215), (87, 4, -9)):
    with oku(rot=(0, 0, 0), warp=tsubure_c):
        hako(.70, .43, .60, CARD, URA, (112, 74, 150, 78), nx=4, nz=3)
        box((0, 0, -.004), (.09, .44, .012), TAPE, 0, name="tape")
        with oku((.21, .02, 0), (90, 0, 0)):                             # 底に刷った印
            with oku((0, -.002, 0)):
                yajirushi(0, 0, .7)

# 赤い衣装（すその金のふちつき）：箱の中 → ふた → A の前を通って地面へ
P = curve([(-.26, .42, .60), (-.27, .14, .64), (-.29, -.13, .60), (-.31, -.30, .47), (-.34, -.40, .24), (-.37, -.52, .07), (-.36, -.73, .042)], 2)
W = [.50 + .031 * i for i in range(len(P))]
nuno(P, W, RED, n=8, amp=[.045] * 4 + [.034] * (len(P) - 6) + [.026, .022], name="ishou")
e = P[-1]
nuno([P[-1] + V((0, .012, .006)), P[-1] + V((0, -.075, .002))], W[-1] * 1.02, GOLD, n=8, amp=.020, t=.016, name="fuchi")
# 箱の奥のかたまり（口をふさぐ布と白い毛のえり）
with oku((-.28, .32, .60)):
    ball((0, 0, 0), .17, RED2, 2, (1.2, .8, .8), name="nuno_tama")
E2 = curve([(-.46, .10, .62), (-.44, -.10, .655), (-.30, -.24, .60), (-.16, -.36, .47), (-.13, -.46, .30)], 3)
tube(E2, [.045 if i % 2 else .062 for i in range(len(E2))], WHITE, 7, name="eri")

# --- D 後ろ右の、口の開いた箱。羽飾りとしまの服
with oku((.46, .37, .0), (0, 0, -24)):
    with oku(rot=(0, 0, 0), warp=lambda x, y, z: (x + .10 * z, y + .10 * z, z - (.12 * z / .42 if x > .15 else 0))):
        hako(.62, .52, .42, CARD2, URA, (None, 118, 104, 70), nx=3, tape=TAPE)
        with oku((-.05, .268, .13), (0, 0, 180)):
            yajirushi(0, 0, .95)
    ball((.03, .04, .30), .24, PINK, 2, (1.05, .85, .55), name="fuku")
    for i, (x, y, dx, dy, L, m) in enumerate(((-.12, .05, -.10, .10, .46, TEAL), (.0, .10, .03, .22, .49, WHITE), (.10, .06, .22, .10, .46, TEAL), (.02, -.04, .10, -.10, .42, PINK))):
        hane([(x, y, .34), (x + dx * .3, y + dy * .3, .34 + L * .45), (x + dx, y + dy, .34 + L * .88), (x + dx * 2.0, y + dy * 2.0, .34 + L)], .065, m, GOLD)
    # しまのズボンの足が、後ろのふちから外へ
    Q = curve([(.02, .10, .40), (.05, .29, .47), (.08, .42, .30), (.10, .47, .095)], 3)
    o = tube(Q, [.075, .085, .08, .075, .08, .085, .085, .095, .10, .105][:len(Q)], WHITE, 7, name="zubon")
    ii = {p.index for p in o.data.polygons if (p.index // 7) % 2}
    o.data.materials.append(RED)
    for p in o.data.polygons:
        p.material_index = 1 if p.index in ii and len(p.vertices) == 4 else 0

# --- E たたまれた箱（2枚重ねの板）が、山のすそに敷かれている
for loc, rot, s, m in (((-.70, -.14, .004), (0, 0, 20), (.60, .52), CARD2), ((-.56, .56, .004), (0, 0, -40), (.68, .56), CARD2), ((.40, -.66, .004), (0, 0, -6), (.58, .40), CARD)):
    with oku(loc, rot, lambda x, y, z: (x, y, z + .05 * abs(x) ** 1.5)):
        with oku((0, s[1] / 2, .010), (90, 0, 0)):
            ita(s[0], s[1], m, t=.018, nx=4, ura=URA)
        with oku((.02, s[1] / 2 - .03, .030), (90, 0, 3)):
            ita(s[0] * .94, s[1] * .96, m, t=.016, nx=4)
        box((.05, 0, .043), (.07, s[1] * .96, .010), TAPE, 0, name="tape")

# --- ふちの破片
hen([(-.11, -.06), (.06, -.10), (.13, .0), (.03, .03), (.05, .09), (-.10, .07)], CARD, .018, (.98, -.02), 25)
hen([(-.09, -.05), (.08, -.07), (.10, .05), (.0, .02), (-.06, .08)], CARD2, .018, (-1.0, .22), 70)
hane([(.80, -.80, .035), (.70, -.85, .058), (.58, -.88, .058), (.46, -.97, .035)], .05, TEAL, GOLD)
with oku((-.12, 1.02, .012), (-90, 0, 20)):                            # 金の紙の星
    prism([(math.sin(i * math.pi / 5) * (.10 if i % 2 == 0 else .045), math.cos(i * math.pi / 5) * (.10 if i % 2 == 0 else .045)) for i in range(10)], .02, GOLD, name="hoshi")
for o in bpy.data.objects:                                             # 直径 2.3 m・高さ 0.95 に収める
    move(o, scale=(.93, .93, .965))
soto("hako")
save(HERE, "yama_hako")
