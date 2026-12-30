"""荷台に積んで帯で縛った荷。 python dougu/bl.py paretto_ni/build_paretto_ni.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from nimotsu import *                                                 # noqa: E402,F403

start()
g = iro()
place(lambda: pallet(g, oya="ki_k"), rot=(0, 0, -1.2))
deck = place(lambda: pallet(g), (.012, .01, .144), (0, 0, 1.0))
deck = [o for o in deck if o.name.startswith("ita")]
Z = .288
# 1段目：左＝木箱、右＝大きい段ボール
a = place(lambda: crate(g, .56, .70, .45, 3, iro_=("ki3", "ki", "ki3"), waku="midori", deck=4, naname=("mae",), soko=False, bevel=0), (-.30, .01, Z), (0, 0, 1))


def b_():
    carton(g, .58, .72, .45, "dan2", [(1, -1, 1, .10), (1, -1, -1, .07)], None, dent=[("ushiro", .015)], hand=("migi",))
    mark(CAM, "mae", .58, .72, -.02, .23, g["midori"], 1.55)
    for x in (-.09, .0):
        mark(ro(.036), "mae", .58, .72, x - .03, .318, g["midori"], 1.0)


b = place(b_, (.292, .0, Z), (0, 0, -1.5))


def c_():
    carton(g, .50, .58, .34, "dan3", [(-1, -1, 1, .08)], "ki_k", dent=[("ushiro", .012)], hand=("hidari",))
    for x in (-.075, .075):
        mark(ARROW, "mae", .5, .58, x - .03, .19, g["aka"], 1.0)
    mark([(-.15, -.008), (.15, -.008), (.15, .008), (-.15, .008)], "mae", .5, .58, -.03, .085, g["aka"])


c = place(c_, (-.31, .02, Z + .45), (0, 0, 3.5))
d = place(lambda: carton(g, .52, .50, .27, "dan", [(1, -1, 1, .06), (1, 1, 1, .09)], peel=.05, lift=(3, 0)), (.27, -.03, Z + .45), (0, 0, -4))


def e_():                                                             # さかさまの箱。底（テープ1本）が上。印は全部、下を向く
    carton(g, .44, .40, .27, "dan3", [(-1, -1, 1, .06), (1, 1, 1, .05)], "tape")
    for s, w in (("mae", .44), ("ushiro", .44)):
        for x in (-.135, .0):
            mark(ARROW, s, .44, .40, x, .15, g["aka"], 1.15, 180)
        if s == "mae":
            mark(GLASS, s, .44, .40, .135, .15, g["aka"], 1.0, 180)
    for x in (-.07, .07):
        mark(ARROW, "migi", .44, .40, x, .15, g["aka"], 1.1, 180)
        mark(ARROW, "hidari", .44, .40, x, .15, g["aka"], 1.1, 180)
    mark([(.03, .0), (.21, .0), (.214, .055), (.17, .062), (.12, .045), (.07, .03)], "mae", .44, .40, .0, .001, g["fuchi"], depth=.004, name="shimi")   # もれた


top = Z + .45 + .34
e = place(e_, (-.27, .0, top - .001), (0, 0, -8))
# もれた分が、下の箱の前の面を伝う
place(lambda: mark([(-.05, 0), (.10, 0), (.095, -.10), (.075, -.17), (.055, -.09), (.02, -.075), (.01, -.13), (-.015, -.15), (-.03, -.06)], "mae", .5, .58, .14, .338, g["fuchi"], depth=.004, name="shimi"),
      (-.31, .02, Z + .45), (0, 0, 3.5))
# 荷づくりの帯：荷台の上の板の下をくぐって1周。留め金つき
for x, obs in ((-.445, a + c), (-.155, a + c), (.16, b + d), (.43, b + d)):
    obs = [o for o in obs if o.name.startswith(("hako", "futa", "ita", "waku", "tape"))] + deck
    o, p = band(x, obs, g["ao"])
    f = sorted(q for q in p if q[1] < -.2)
    lo = min(f, key=lambda q: q[2]); up = min((q for q in f if q[2] > .6), key=lambda q: q[2])
    t = .55
    q = V(lo).lerp(V(up), t)
    box((q.x, q.y - .004, q.z), (.045, .016, .055), g["tetsu"], 0, name="tome")
save(HERE, "paretto_ni")
