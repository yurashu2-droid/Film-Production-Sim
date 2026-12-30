"""西の高い塀（撮影所の建物の裏の壁）の a・b が使う形。x = ±5.1、高さ 7.0、見えるのは正面だけ。
奥行の順：芯 -.06／波板 -.07〜-.15／鉄骨・戸 -.24／看板 -.25〜-.35"""
import os, random, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

COLS = (-4.97, -2.42, .13, 2.68)


def colors(tone):
    n = {"a": ("#7F8F98", "#8F9CA1", "#6E7D87"), "b": ("#8B948F", "#99A19A", "#7A847F")}[tone]
    return dict(na=mat("nami_a", n[0]), nb=mat("nami_b", n[1]), nc=mat("nami_c", n[2]), sabi=mat("sabi", "#9C6B4A"), tetsu=mat("tetsu", "#46525D"),
                con=mat("con", "#A8A294"), ita=mat("ita", "#C2A072"), cream=mat("cream", "#E6D9B8"), red=mat("red", "#B9493A"), yel=mat("yellow", "#D9A840"), ink=mat("ink", "#2C3440"))


def nami(x0, x1, z0, z1, y, m):
    """波板1枚。"""
    n = max(1, round((x1 - x0) / .3))
    w = (x1 - x0) / n
    p = []
    for i in range(n):
        p += [(x0 + w * (i + a), y - d) for a, d in ((0, 0), (.34, 0), (.48, .055), (.86, .055))]
    p.append((x1, y))
    bm = bmesh.new()
    a, b = [bm.verts.new((x, q, z0)) for x, q in p], [bm.verts.new((x, q, z1)) for x, q in p]
    for i in range(len(p) - 1):
        bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    me = bpy.data.meshes.new("nami")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    o = bpy.data.objects.new("nami", me)
    bpy.context.scene.collection.objects.link(o)
    return o


def kabe(C, rnd, door):
    """door = 大扉のまん中の x（幅 3.6、高さ 4.0）。"""
    box((0, .145, 3.45), (10.2, .41, 6.9), C["nc"], 0, name="shin")
    box((0, .06, .42), (10.2, .56, .84), C["con"], .02, name="dodai")
    d0, d1 = door - 1.8, door + 1.8
    for x in (-3.9, -1.5, 1.2, 3.6):                                   # 土台の目地（浅い溝のかわりの当て板）
        if not d0 - .1 < x < d1 + .1:
            box((x, -.222, .42), (.07, .012, .80), C["tetsu"], 0, name="dodai")
    for r, (z0, z1, y) in enumerate(((.80, 2.72, -.070), (2.64, 4.76, -.082), (4.68, 6.86, -.094))):
        x = -5.1
        while x < 5.09:
            e = min(x + rnd.choice((1.2, 1.5, .9)), 5.1)
            if 5.1 - e < .5:
                e = 5.1
            m = C[rnd.choices(("na", "nb", "nc", "sabi"), (6, 3, 3, .5))[0]]
            nami(x, e, z0 + (rnd.uniform(-.05, .02) if r else 0), z1, y, m)
            x = e
    for c in COLS:                                                    # 縦の鉄骨（H 形）
        lo = 4.2 if d0 < c < d1 else 0
        z = (lo + 6.86) / 2
        box((c, -.215, z), (.24, .035, 6.86 - lo), C["tetsu"], 0, name="hashira")
        box((c, -.13, z), (.06, .16, 6.86 - lo), C["tetsu"], 0, name="hashira")
        if not lo:
            box((c, -.20, .10), (.36, .24, .20), C["con"], .02, name="hashira")
            box((c, -.215, .22), (.32, .10, .035), C["tetsu"], 0, name="hashira")
        box((c, -.225, 4.72), (.30, .045, .30), C["tetsu"], 0, name="tsugi")
    for z in (2.68, 4.72):                                            # 横の胴ぶち
        if z > 4.2:
            box((0, -.165, z), (10.2, .04, .09), C["tetsu"], 0, name="doubuchi")
        else:
            for a, b in ((-5.1, d0), (d1, 5.1)):
                box(((a + b) / 2, -.165, z), (b - a, .04, .09), C["tetsu"], 0, name="doubuchi")
    box((0, -.03, 6.92), (10.2, .60, .16), C["tetsu"], .02, name="kasagi")
    box((0, -.27, 6.79), (10.2, .12, .11), C["con"], .02, name="toi")


def tobira(C, x):
    """開かずの大扉：引き戸2枚。鎖と大きな錠、打ち付けた板。"""
    box((x, -.18, 4.13), (4.0, .16, .22), C["tetsu"], .015, name="kamoi")
    box((x, -.25, 4.10), (3.9, .07, .06), C["ink"], 0, name="kamoi")
    for s in (-1, 1):
        c = x + s * .90
        t = .6 * s
        g = [box((0, -.165, 2.02), (1.78, .06, 3.92), C["red"] if s < 0 else C["sabi"], 0, name="to")]
        for a in (-.83, 0, .83):
            g.append(box((a, -.20, 2.02), (.12, .05, 3.92), C["red"], 0, name="to"))
        for z in (.14, 1.35, 2.6, 3.9):
            g.append(box((0, -.205, z), (1.78, .05, .14), C["red"], 0, name="to"))
        for z, k in ((.75, 1), (1.98, -1), (3.25, 1)):
            for a in (-.415, .415):
                g.append(box((a, -.193, z), (1.22, .035, .09), C["red"], 0, (0, k * s * 54 * (1 if a < 0 else -1), 0), name="to"))
        for a in (-.55, .55):                                         # 戸車
            g += [lathe([(.10, -.03), (.10, .03)], C["con"], 10, (a, -.27, 4.10), (90, 0, 0), name="to"), box((a, -.255, 3.98), (.09, .03, .26), C["tetsu"], 0, name="to")]
        for o in g:
            move(o, (c, 0, 0), (0, t * .35, 0), (0, 0, 2))
    for s in (-1, 1):
        box((x + s * 1.90, -.15, 2.0), (.16, .18, 4.0), C["tetsu"], 0, name="waku")
        soft(tube([(x + s * .20, -.22, 1.52), (x + s * .20, -.285, 1.54), (x + s * .20, -.285, 1.84), (x + s * .20, -.22, 1.86)], .024, C["ink"], 6, "totte"))
    for k in (0, 1):                                                  # 鎖（たるんだ2本）と錠
        for i in range(7):
            t = (i + .5) / 7
            z = 1.74 - .10 * k - (.16 + .1 * k) * (1 - (2 * t - 1) ** 2)
            box((x - .22 + .44 * t, -.30, z), (.085, .024, .05) if i % 2 else (.085, .05, .024), C["con"], 0, name="kusari")
    box((x, -.305, 1.22), (.30, .08, .26), C["yel"], .03, name="jou")
    soft(tube([(x - .09, -.305, 1.34), (x - .09, -.305, 1.46), (x - .05, -.305, 1.53), (x + .05, -.305, 1.53), (x + .09, -.305, 1.46), (x + .09, -.305, 1.34)], .024, C["con"], 6, "jou"))
    lathe([(.035, 0), (.035, .006)], C["ink"], 8, (x, -.345, 1.24), (90, 0, 0), name="jou")
    box((x, -.346, 1.18), (.022, .008, .08), C["ink"], 0, name="jou")
    for z, r, l in ((2.35, 9, 3.1), (2.78, -6, 2.7)):
        box((x + .1, -.255 - .02 * (r < 0), z), (l, .035, .19), C["ita"], 0, (0, r, 0), name="uchi")
        for s in (-1, 1):
            box((x + .1 + s * (l / 2 - .14) * math.cos(math.radians(r)), -.28 - .02 * (r < 0), z - s * (l / 2 - .14) * math.sin(math.radians(r))), (.04, .03, .04), C["ink"], 0, name="uchi")


def kanki(C, x, z, w=1.5, h=1.0):
    """換気口：よろい戸と、雨よけ。さびの垂れ。"""
    box((x, -.19, z), (w, .14, h), C["ink"], 0, name="kanki")
    for s in (-1, 1):
        box((x + s * w / 2, -.21, z), (.09, .20, h + .09), C["con"], 0, name="kanki")
        box((x, -.21, z + s * h / 2), (w + .09, .20, .09), C["con"], 0, name="kanki")
    n = 6
    for i in range(n):
        if i == 2:
            box((x + .08, -.27, z - h / 2 + (i + .35) * h / n), (w - .1, .02, h / n * .95), C["con"], 0, (32, 7, 0), name="kanki")
        else:
            box((x, -.27, z - h / 2 + (i + .5) * h / n), (w - .07, .02, h / n * .95), C["con"], 0, (32, 0, 0), name="kanki")
    prism([(-w / 2 - .12, 0), (w / 2 + .12, 0), (w / 2 + .05, .12), (-w / 2 - .05, .12)], .24, C["tetsu"], (x, -.21, z + h / 2 + .04), name="kanki")
    for a, l in ((-.45, .55), (-.2, .3), (.38, .7)):                   # さびの垂れ
        prism([(-.05, 0), (.05, 0), (.03, -l * .7), (0, -l), (-.035, -l * .6)], .02, C["sabi"], (x + a, -.152, z - h / 2), name="sabi")


def hijou(C, x, hi, s=1):
    """非常口：鉄の小さな戸と、緑の灯り（走る人と矢印）。"""
    box((x, -.16, 1.04), (1.06, .16, 2.08), C["con"], 0, name="hijou")
    box((x, -.225, 1.02), (.88, .05, 1.96), C["tetsu"], .01, name="hijou")
    for z in (.55, 1.45):
        box((x, -.253, z), (.62, .02, .62 if z < 1 else .55), C["nc"], .008, name="hijou")
    box((x + .33 * s, -.285, 1.03), (.05, .07, .20), C["yel"], .01, name="hijou")
    box((x, -.23, 2.16), (1.24, .20, .05), C["con"], .01, (-8, 0, 0), name="hijou")
    box((x, -.23, 2.44), (.84, .14, .40), C["tetsu"], .015, name="hijou")
    box((x, -.305, 2.44), (.74, .02, .31), hi, 0, name="hi")
    run = [(-.03, .06), (.05, .05), (.09, .0), (.14, .02), (.15, .045), (.085, .035), (.04, .0), (.035, -.03), (.09, -.055), (.07, -.125), (.04, -.12), (.05, -.07), (-.01, -.05), (-.055, -.10), (-.125, -.085), (-.12, -.055), (-.07, -.065), (-.03, -.02), (-.03, .02), (-.075, -.01), (-.095, .02)]
    prism([(q * s, z) for q, z in run], .012, C["cream"], (x - .14 * s, -.316, 2.44), name="hijou")
    lathe([(.034, 0), (.034, .012)], C["cream"], 8, (x - .10 * s, -.310, 2.44 + .100), (90, 0, 0), name="hijou")
    prism([(q * s, z) for q, z in ((-.10, .03), (.02, .03), (.02, .075), (.11, 0), (.02, -.075), (.02, -.03), (-.10, -.03))], .012, C["cream"], (x + .21 * s, -.316, 2.44), name="hijou")
    soft(tube([(x + .3, -.20, 2.62), (x + .3, -.20, 3.35)], .025, C["con"], 6, "kan"))


def toi(C, x):
    """雨どいの縦管。まん中を銀の当て布で直してある。"""
    soft(tube([(x, -.27, 6.78), (x, -.29, 6.5), (x, -.29, .32), (x + .05, -.30, .16)], .055, C["con"], 8, "toi"), 50)
    for z in (1.2, 3.3, 5.6):
        box((x, -.25, z), (.17, .12, .06), C["tetsu"], 0, name="toi")
    lathe([(.068, -.16), (.068, .16)], C["cream"], 8, (x, -.29, 2.3), name="toi")


def haiden(C, x):
    """配電箱と電線管。"""
    box((x, -.25, 1.55), (.52, .16, .72), C["con"], .02, name="hai")
    box((x, -.335, 1.55), (.42, .012, .60), C["nb"], 0, name="hai")
    prism([(.02, .16), (-.09, -.02), (-.01, -.02), (-.03, -.16), (.09, .04), (.01, .04)], .012, C["yel"], (x, -.340, 1.58), name="hai")
    for a, z in ((-.14, 3.3), (.02, 3.3), (.17, .0)):
        soft(tube([(x + a, -.24, 1.88 if z else 1.22), (x + a, -.24, z if z else .84)], .022, C["tetsu"], 6, "hai"))


# ---------------- 看板（絵は u 0〜5.5、v 0〜2.8 の板の上に描く）
class Kanban:
    def __init__(self, C, x0, z0, rnd):
        self.C, self.x0, self.z0, self.r = C, x0, z0, rnd
        for z in (.45, 1.4, 2.35):                                    # 裏の横木（鉄骨に留まる）
            box((x0 + 2.75, -.25, z0 + z), (5.6, .05, .12), C["tetsu"], 0, name="kan_hone")
        self.f = [(rnd.uniform(-.07, .05), 2.8 + rnd.uniform(-.05, .08)) for _ in range(11)]
        for i, (a, b) in enumerate(self.f):                           # 縦板 11 枚。下と上がふぞろい
            box((x0 + .5 * i + .25, -.288, z0 + (a + b) / 2), (.488, .036, b - a), C["ita"], 0, name="kan_ita")

    def fl(self, poly, k, m):
        """平らな色の面。k は重ねる順（0〜6）。"""
        return prism(poly, .012, m, (self.x0, -.303 - .0062 * k, self.z0), name="kan_e")

    def maru(self, u, v, r, k, m, n=10, sq=1.0):
        return self.fl([(u + r * math.cos(2 * math.pi * (i + .5) / n), v + r * sq * math.sin(2 * math.pi * (i + .5) / n)) for i in range(n)], k, m)

    def obi(self, pts, w, k, m, div=4, side=0.0):
        """曲がった帯。w は点ごとの太さ、side は横へのずれ（太さに対する割合）。"""
        p = curve([(a, 0, b) for a, b in pts], div) if div > 1 else [V((a, 0, b)) for a, b in pts]
        n = len(p)
        W = [w[min(int(i / (n - 1) * (len(w) - 1)), len(w) - 2)] for i in range(n)]
        out = []
        for i, q in enumerate(p):
            f = i / (n - 1) * (len(w) - 1)
            j = min(int(f), len(w) - 2)
            ww = w[j] + (w[j + 1] - w[j]) * (f - j)
            t = (p[min(i + 1, n - 1)] - p[max(i - 1, 0)]).normalized()
            nn = V((-t.z, 0, t.x))
            c = q + nn * ww * side
            y = -.303 - .0062 * k
            out.append([V((self.x0, y, self.z0)) + c + nn * ww * a + V((0, b, 0)) for a, b in ((.5, -.006), (-.5, -.006), (-.5, .006), (.5, .006))])
        return loft(out, m, name="kan_e")

    def shiage(self, hage):
        """板の継ぎ目・はげ・縁。hage は (u, v, 幅, 高さ)。"""
        C, r = self.C, self.r
        for u, v, a, b in hage:                                       # はげ：板目にそって縦に長い
            n = 9
            self.fl([(u + a * r.uniform(.55, 1.0) * math.cos(2 * math.pi * i / n) * .5, v + b * r.uniform(.6, 1.0) * math.sin(2 * math.pi * i / n) * .5) for i in range(n)], 6.2, C["ita"])
        for i in range(1, 11):
            self.fl([(.5 * i - .008, .0), (.5 * i + .008, .0), (.5 * i + .008, 2.76), (.5 * i - .008, 2.76)], 6.6, C["ink"])
        for s, z in ((0, 0.0), (1, 2.78)):
            box((self.x0 + 2.75 + (.07 if s else -.05), -.305, self.z0 + z), (5.66, .085, .11), C["red"], .012, (0, .5 if s else -.3, 0), name="kan_fuchi")
        for u in (0, 5.5):
            box((self.x0 + u, -.303, self.z0 + 1.39), (.11, .080, 2.86), C["red"], .012, name="kan_fuchi")
