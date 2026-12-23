"""つぶれたソファとごみ袋の山。  python dougu/bl.py yama_fukuro/build_yama_fukuro.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from yama_kit import *                                                # noqa

start()
NUNO, NUNO2, WATA = mat("nuno", "#A8483A"), mat("nuno2", "#7C322E"), mat("wata", "#EBCB7A")
KURO, KURO2, SHIRO, SHIRO2 = mat("kuro", "#3D4250"), mat("kuro2", "#2D303B"), mat("shiro", "#E4E8E6"), mat("shiro2", "#A9B9BE")
WOOD, SUMI, TETSU = mat("wood", "#B98A52"), mat("sumi", "#2B2830"), mat("tetsu", "#8E98A0", .45, .3)
TEAL, CREAM = mat("teal", "#2F7F86"), mat("cream", "#EFE0BE")
TE, TE2 = mat("te", "#F0A53A"), mat("te2", "#C97B26")


def bane(c, r, h, n=4, m=TETSU, rot=(0, 0, 0)):
    with oku(c, rot):
        tube([(r * (1 - .25 * i / (n * 6)) * math.cos(i * math.pi / 3), r * (1 - .25 * i / (n * 6)) * math.sin(i * math.pi / 3), h * i / (n * 6)) for i in range(n * 6 + 1)], .009, m, 4, name="bane")


# --- ソファ。真ん中の骨が折れて、2つに割れ、V の字に落ちている
for s in (-1, 1):
    with oku((s * .02, .22, .035), (0, -s * 11, s * 3)):
        x = s * .37
        box((x, 0, .13), (.74, .74, .20), NUNO2, .025, name="dai")
        box((x + s * .01, -.375, .125), (.70, .02, .15), NUNO, .008, name="maeita")
        q = box((s * .29, -.07, .305), (.55, .60, .17), NUNO, .045, (0, 0, s * 3), name="zabuton")
        for v in q.data.vertices:                                      # 座布団はへたって、真ん中が低い
            if v.co.z > .3:
                v.co.z -= .03 * (v.co.x * s < .2)
        box((x, .30, .48), (.72, .17, .56), NUNO, .05, (-9, 0, 0), name="se")
        for k in (0, 1):                                               # 背のくぼみ：ボタンとしわ
            lathe([(.026, 0), (.018, .014)], NUNO2, 6, (s * (.20 + .24 * k), .236, .56), (81, 0, 0), name="botan")
        box((s * .67, -.04, .36), (.17, .72, .40), NUNO, .05, (0, s * 7, 0), name="hiji")
        lathe([(.105, -.375), (.105, .33)], NUNO, 8, (s * .695, -.02, .55), (90, 0, 0), name="hiji_maru")
        lathe([(.07, 0), (.07, .012)], NUNO2, 8, (s * .695, -.393, .55), (90, 0, 0), name="hiji_maru")
        if s < 0:                                                      # ひじ掛けの、当て布と縫い目
            box((-.755, -.10, .36), (.025, .26, .20), TEAL, .006, (6, -7, 0), name="atenuno")
            for y in (-.20, -.10, .0):
                for z in (.275, .445):
                    box((-.764 - (z - .36) * .12, y, z), (.02, .016, .05), CREAM, 0, (0, -7, 0), name="nuime")
        else:                                                          # 右のひじ掛けは裂けて、わたが出ている
            with oku((.758, .02, .37), (0, 7, 0)):
                with oku(rot=(0, 0, 90)):
                    prism([(-.17, -.03), (-.04, -.07), (.10, -.03), (.18, .05), (.05, .06), (-.08, .03)], .012, NUNO2, name="sakeme")
                    prism([(-.12, -.015), (-.03, -.045), (.08, -.01), (.13, .035), (.04, .04), (-.06, .015)], .05, WATA, bevel=.012, name="wata")
        for y in (-.28, .28):                                          # 足。右の前の足は、取れて転がっている
            if s > 0 and y < 0:
                continue
            lathe([(.03, -.16), (.042, .04)], WOOD, 6, (s * .66, y, 0), name="ashi")
# 裏ばりが破れて、背の骨が見える
with oku((-.33, .628, .46), (-8, 11, -3)):
    prism([(-.26, -.17), (.20, -.20), (.27, -.02), (.22, .17), (.02, .14), (-.20, .19), (-.29, .04)], .02, SUMI, name="yabure")
    for x in (-.14, .10):
        box((x, .016, 0), (.05, .02, .31), WOOD, 0, name="hone")
    box((0, .024, .03), (.46, .02, .045), WOOD, 0, name="hone")
    prism([(-.29, .04), (-.20, .19), (-.12, .10), (-.15, -.02), (-.20, -.06)], .012, NUNO2, (-.05, .03, -.09), (0, 0, 14), name="kire")
# 割れ目から出た、わたとばね
ball((.0, .13, .30), .12, WATA, 1, (1.2, 1.3, .8), (0, 0, 20), "wata")
ball((.04, .40, .64), .10, WATA, 1, (1.1, .8, 1.0), (0, 0, 50), "wata")
ball((-.05, .43, .52), .09, WATA, 1, (1.2, .8, 1.1), (0, 0, 10), "wata")
bane((.03, .36, .66), .045, .19, 4, rot=(10, 14, 0))
bane((.03, -.10, .28), .05, .17, 3, rot=(16, -10, 0))
with oku((.84, -.52, .040), (88, 0, 70)):                              # 取れた足
    lathe([(.03, -.09), (.042, .09)], WOOD, 6, name="ashi")

# --- ごみ袋
fukuro(.31, .50, KURO, 3, (-.33, .10, .37), (4, -4, 10), KURO2, KURO2)
fukuro(.25, .42, SHIRO, 8, (.33, .16, .34), (0, 6, 40), TE2, SHIRO2)
fukuro(.27, .42, KURO, 12, (-.10, -.74, 0), (0, 0, 0), KURO2, KURO2, squash=(1.1, .9))
fukuro(.25, .40, SHIRO, 21, (.50, -.60, 0), (0, 0, 80), TE2, SHIRO2)
fukuro(.27, .44, KURO, 33, (.40, .73, 0), (0, 0, 30), KURO2, KURO2, squash=(1.1, .85))
fukuro(.21, .33, SHIRO, 40, (-.58, .71, 0), (0, 0, 10), TE2, SHIRO2)

# --- 丸めたじゅうたん。左前の地面から、右のひじ掛けの上へ。へたって、たるんでいる
P = curve([(-.86, -.56, .150), (-.45, -.47, .30), (.0, -.36, .47), (.38, -.27, .59), (.60, -.22, .655)], 4)
M = 11
rs = []
for i, q in enumerate(P):
    t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
    u = t.cross(V((0, 0, 1))).normalized()
    w = u.cross(t)
    if w.z < 0:
        w = -w
    rs.append([q + (u * math.cos(a) + w * math.sin(a)) * r for a, r in [(2 * math.pi * j / M + .5, .118 + .030 * j / (M - 1)) for j in range(M)]])
o = loft(rs, TEAL, name="juutan")
o.data.materials.append(CREAM)
o.data.materials.append(NUNO)
seg = len(P) - 1
for p in o.data.polygons:                                              # しま：クリーム・赤の帯
    if len(p.vertices) == 4:
        k = p.index // M
        p.material_index = {1: 1, 2: 2, 3: 1, seg - 2: 1, seg - 3: 2, seg - 4: 1, 8: 1}.get(k, 0)
    else:
        p.material_index = 1
A = (P[0] - P[1]).normalized()                                         # 左の口のうず巻き
u = A.cross(V((0, 0, 1))).normalized()
w = u.cross(A)
tube([P[0] + A * .004 + (u * math.cos(a) + w * math.sin(a)) * (.018 + .0105 * a) for a in [i * .62 for i in range(15)]], .010, TEAL, 4, name="uzu")
for j in range(0, M, 2):                                               # 右の口の、ふさ
    q = rs[-1][j]
    T = (P[-1] - P[-2]).normalized()
    box(q + T * .02 - (q - P[-1]) * .10, (.07, .02, .022), CREAM, 0, (0, -14, 14), name="fusa")

# --- じゅうたんの端から出た、着ぐるみの手。親指を立てている（腕は +x、甲は手前）
with oku(P[-1], (0, -9, 9)):
    lathe([(.088, -.10), (.092, .06), (.080, .10)], TE, 9, rot=(0, 90, 0), name="ude")
    lathe([(.092, .045), (.122, .06), (.128, .085), (.112, .115), (.085, .12)], CREAM, 9, rot=(0, 90, 0), name="sode")
    box((.205, .012, .0), (.20, .16, .215), TE, .045, name="tenohira")
    for i, (z, L) in enumerate(((.070, .165), (.0, .175), (-.068, .155))):     # 3本の指を、手前へ折りこむ
        with oku((0, 0, z)):
            tube([(.245, .055, 0), (.312, .035, 0), (.330, -.030, 0), (.300, -.090, 0), (.300 - L * .85, -.100, 0)], [.036, .040, .041, .040, .030], TE, 7, name="yubi")
            box((.300 - L * .60, -.131, .0), (.05, .012, .035), TE2, .004, name="tsume")
    tube([(.165, -.020, .07), (.160, -.030, .13), (.150, -.032, .19), (.138, -.030, .245), (.134, -.028, .275)], [.052, .052, .047, .047, .024], TE, 8, name="oyayubi")
    box((.140, -.077, .228), (.045, .014, .05), TE2, .004, name="tsume")

# --- ふちの破片
hen([(-.09, -.05), (.05, -.08), (.11, .02), (.02, .03), (-.03, .08)], NUNO, .02, (-.92, .28), 30)
ball((.10, -1.06, .03), .05, WATA, 1, (1.2, .9, .6), name="wata")
with oku((-1.0, .02, .030), (90, 0, 35)):                              # つぶれた空きかん
    lathe([(.030, -.05), (.022, .0), (.030, .05)], TEAL, 7, name="kan")
for o in bpy.data.objects:                                             # 高さ 0.945 までに収める
    move(o, scale=(1, 1, .985))
soto("fukuro")
save(HERE, "yama_fukuro")
