"""木・茂み・生け垣・鉢植え・草を作る。葉は1枚ずつ本物の形（板に絵を貼らない）。
    python dougu/bl.py midori/build_midori.py            → midori.glb（形ごとに1つのメッシュ）
    python midori/chijimu.py midori/midori.glb <godot>/assets/stage/midori/midori.glb   → 軽くしてゲームへ入れる
頂点の色は sRGB のまま。A＝葉のゆれの大きさ（幹 0、葉先ほど大きい）、UV.x＝ゆれのずれ（塊ごと）、UV.y＝葉の根もと 0 → 先 1。
座標は Blender（Z が上、正面 -Y）。木は高さ約 4.4m を大きさ 1、茂みは半径 1、草は高さ 1 で作り、置く時に伸び縮みさせる。
作り方：幹から枝を伸ばし（近い点を取り合って自然に分かれる）、小枝の先に葉を付ける。中に丸い芯は入れない。
        明るさは、上にどれだけ葉が重なっているかで決める（奥の葉は暗く、空の見える葉は明るい黄緑）。"""
import bisect, math, os, random
import bpy
import numpy as np
from mathutils import Matrix, Vector as V

HERE = os.path.dirname(os.path.abspath(__file__))
UP = V((0, 0, 1))
R = random.Random(1)
MODELS = []


def hexa(h):
    h = h.lstrip("#")
    return V([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def ramp(cols, t):
    t = max(0.0, min(1.0, t)) * (len(cols) - 1)
    i = min(int(t), len(cols) - 2)
    return cols[i].lerp(cols[i + 1], t - i)


def pal(*h):
    return [hexa(q) for q in h]


KEYAKI = pal("24443a", "3a673e", "668f45", "a0bb55", "d6dc82")
WAKABA = pal("315238", "557f3d", "8aab46", "bccb5e", "e6e58c")
ICHO = pal("6f7a2c", "a5a332", "d8c23a", "f3da55", "fbeb8c")
MATSU = pal("1d3f40", "2d5d4b", "4a7f53", "7da25c", "b2c573")
SUGI = pal("1c3d3b", "2d5746", "44734b", "6d9253", "9cb263")
KARIKOMI = pal("234638", "35653d", "5a8a45", "8eb04f", "c3d273")
YAMA = pal("2a4837", "456a3b", "708b45", "a3ad54", "d0cc74")
KI = pal("3b2a26", "5b3f30", "7d5a40", "9b7650")
AKA = pal("4a2a25", "74402f", "9a5b3f", "bd8055")
TAKE = pal("8a7440", "b79a55", "d8c07a")
NAWA = pal("4a3326", "5d4231")


class Mesh:
    """1つの形。面ごとに頂点を持つ（角が立つ）。"""
    def __init__(self, name):
        self.name, self.v, self.n, self.c, self.u, self.f = name, [], [], [], [], []
        MODELS.append(self)

    def face(self, pts, cols, nrm=None, uv=(0, 0), a=0.0):
        """多角形。cols は1色か点ごと、nrm は None なら平らな面の向き、uv も1つか点ごと、a は揺れ"""
        if nrm is None:
            s = V((0, 0, 0))
            for i in range(1, len(pts) - 1):
                s += (pts[i] - pts[0]).cross(pts[i + 1] - pts[0])
            nrm = s.normalized() if s.length > 1e-12 else UP
        b = len(self.v)
        for i, p in enumerate(pts):
            self.v.append(V(p))
            self.n.append(nrm)
            q = cols[i] if isinstance(cols, list) else cols
            self.c.append((q[0], q[1], q[2], a[i] if isinstance(a, list) else a))
            self.u.append(uv[i] if isinstance(uv, list) else uv)
        for i in range(1, len(pts) - 1):
            self.f.append((b, b + i, b + i + 1))

    def tube(self, pts, rad, cols, n=7, jit=.10, tone=.5, ends=True, a=0.0):
        """節のある幹・枝・棒。面ごとに色を少し変える"""
        p = [V(q) for q in pts]
        r = rad if isinstance(rad, (list, tuple)) else [rad] * len(p)
        t = [(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized() for i in range(len(p))]
        u = t[0].orthogonal().normalized()
        rings, k = [], [R.uniform(1 - jit, 1 + jit) for _ in range(n)]
        for i, q in enumerate(p):
            u = (u - t[i] * u.dot(t[i])).normalized()
            w = t[i].cross(u)
            rings.append([q + (u * math.cos(2 * math.pi * j / n) + w * math.sin(2 * math.pi * j / n)) * r[i] * k[j] * R.uniform(1 - jit * .5, 1 + jit * .5) for j in range(n)])
        side = [R.uniform(-.22, .22) for _ in range(n)]
        for A, B in zip(rings, rings[1:]):
            for j in range(n):
                self.face([A[j], A[(j + 1) % n], B[(j + 1) % n], B[j]], ramp(cols, tone + side[j] + R.uniform(-.08, .08)), a=a)
        if ends:
            self.face(rings[-1], ramp(cols, tone + .3), a=a)
            self.face(rings[0][::-1], ramp(cols, tone), a=a)

    def ball(self, c, r, col, k=3, a=0.0, squash=(1, 1, 1)):
        for q in cube_sphere(k):
            pts = [V(c) + V((x.x * r * squash[0], x.y * r * squash[1], x.z * r * squash[2])) for x in q]
            self.face(pts, col, sum(q, V((0, 0, 0))).normalized(), a=a)


def cube_sphere(k):
    """丸を、似た大きさの四角に割る"""
    out = []
    for ax in range(3):
        for s in (-1, 1):
            def at(i, j):
                a, b = math.tan((i / k - .5) * math.pi / 2), math.tan((j / k - .5) * math.pi / 2)
                q = [0, 0, 0]
                q[ax], q[(ax + 1) % 3], q[(ax + 2) % 3] = s, a, b * s
                return V(q).normalized()
            for i in range(k):
                for j in range(k):
                    out.append((at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)))
    return out


class Blob:
    """塊。r＝3方向の半径、p＝角ばり（2 は丸、5 で角丸の箱）、rot は度"""
    def __init__(self, c, r, p=2.0, rot=(0, 0, 0)):
        self.c = V(c)
        self.r = V(r) if hasattr(r, "__len__") else V((r, r, r * .84))
        self.p = p
        self.m = Matrix.Rotation(math.radians(rot[2]), 3, "Z") @ Matrix.Rotation(math.radians(rot[1]), 3, "Y") @ Matrix.Rotation(math.radians(rot[0]), 3, "X")
        self.mi = self.m.transposed()
        self.ph = R.random()

    def depth(self, q):
        """1 で表、小さいほど中"""
        l = self.mi @ (q - self.c)
        return sum(abs(l[i] / self.r[i]) ** self.p for i in range(3)) ** (1 / self.p)

    def on(self, d):
        """向き d（丸の上）→ 表の点と、外の向き"""
        k = sum(abs(d[i]) ** self.p for i in range(3)) ** (-1 / self.p)
        l = V([d[i] * k * self.r[i] for i in range(3)])
        g = V([math.copysign(abs(d[i] * k) ** (self.p - 1) / self.r[i], d[i]) for i in range(3)])
        return self.c + self.m @ l, (self.m @ g).normalized()


def scatter(blobs, gap, inside=.93, floor=None):
    """表に、gap より近づかないように点を撒く → (点, 向き, 塊, 谷の深さ 0..1)"""
    grid, out = {}, []
    for b in blobs:
        tri, area, tot = [], [], 0
        for q in cube_sphere(6):
            p = [b.on(x)[0] for x in q]
            for t in ((0, 1, 2), (0, 2, 3)):
                tot += (p[t[1]] - p[t[0]]).cross(p[t[2]] - p[t[0]]).length / 2
                tri.append((q[t[0]], q[t[1]], q[t[2]]))
                area.append(tot)
        for _ in range(int(tot / gap ** 2 * 9)):
            a = tri[min(bisect.bisect(area, R.random() * tot), len(tri) - 1)]
            x, y = R.random(), R.random()
            if x + y > 1:
                x, y = 1 - x, 1 - y
            at, n = b.on((a[0] * (1 - x - y) + a[1] * x + a[2] * y).normalized())
            if floor is not None and at.z < floor:
                continue
            key = tuple(int(math.floor(q / gap)) for q in at)
            if any((at - q).length < gap for i in (-1, 0, 1) for j in (-1, 0, 1) for k in (-1, 0, 1) for q in grid.get((key[0] + i, key[1] + j, key[2] + k), ())):
                continue
            near = min([o.depth(at) for o in blobs if o is not b] or [9])
            if near < inside:
                continue
            grid.setdefault(key, []).append(at)
            out.append((at, n, b, max(0.0, min(1.0, (1.38 - near) / .42))))
    return out


# 葉の形：（根もと 0 → 先 1、横の広がり）。片側だけ書く。根もとから見て扇に並ぶこと
MARU = [(0, 0), (.30, .42), (.72, .40), (1, 0)]
GIZA = [(0, 0), (.28, .47), (.47, .31), (.80, .37), (1, 0)]
HOSO = [(0, 0), (.38, .5), (1, 0)]
OGI = [(0, 0), (.62, .56), (.95, .46), (.84, .10), (.80, 0)]
DAEN = [(0, 0), (.18, .34), (.55, .50), (.86, .30), (1, 0)]


def leaf(m, p, d, n, L, W, shape, cb, ct, cn, ph, a, fold=.35, droop=.18, soft=.55):
    """1枚の葉（まん中で折れて、先が垂れる）。d＝伸びる向き、n＝表の向き、cn＝塊の外の向き（陰影をまとめる）"""
    d = d.normalized()
    n = (n - d * n.dot(d)).normalized()
    s = d.cross(n)
    for sd in (1, -1):
        pts = [p + d * (x * L) + s * (y * W * sd) - n * (fold * y * W + droop * x * x * L) for x, y in shape]
        fn = (pts[1] - pts[0]).cross(pts[2] - pts[0])
        fn = fn.normalized() if fn.length > 1e-12 else n
        if fn.dot(n) < 0:
            fn = -fn
        nn = (fn * (1 - soft) + cn * soft).normalized()
        k = 1.0 if sd > 0 else .93
        m.face(pts, [cb.lerp(ct, x) * k for x, y in shape], nn, [(ph, x) for x, y in shape], [a * (.35 + .65 * x) for x, y in shape])


# ================================================================ 枝と葉（芯は無い。すき間から見えるのは、枝と奥の葉だけ）
TAMAGO = [(0, 0), (.30, .42), (.70, .34), (1, 0)]
KAWA = [(0, 0), (.45, .5), (1, 0)]
HARI = [(0, .5), (1, 0)]


def inside_pts(blobs, gap, floor=None, bite=.0):
    """塊の中へ、gap より近づかないように点を撒く（枝がここを目ざして伸びる）"""
    lo = V([min(b.c[i] - max(b.r) for b in blobs) for i in range(3)])
    hi = V([max(b.c[i] + max(b.r) for b in blobs) for i in range(3)])
    size = hi - lo
    out, grid = [], {}
    for _ in range(int(size.x * size.y * size.z / gap ** 3 * 14)):
        q = V([lo[i] + R.random() * size[i] for i in range(3)])
        if floor is not None and q.z < floor:
            continue
        if min(b.depth(q) for b in blobs) > 1 - bite:
            continue
        key = tuple(int(math.floor(x / gap)) for x in q)
        if any((q - o).length < gap for i in (-1, 0, 1) for j in (-1, 0, 1) for k in (-1, 0, 1) for o in grid.get((key[0] + i, key[1] + j, key[2] + k), ())):
            continue
        grid.setdefault(key, []).append(q)
        out.append(q)
    return out


class Eda:
    """枝のつながり。点と、その親の番号"""
    def __init__(self):
        self.p, self.up, self.given = [], [], 0

    def line(self, pts, step, near=None):
        """決まった折れ線（幹・太い枝）を入れる。near＝つなぐ先を今ある点から探す"""
        last = -1
        if near and self.p:
            last = min(range(len(self.p)), key=lambda i: (self.p[i] - V(pts[0])).length)
        for a, b in zip(pts, pts[1:]):
            a, b = V(a), V(b)
            n = max(1, round((b - a).length / step))
            for k in range(n + (b == V(pts[-1]))):
                self.p.append(a.lerp(b, k / n))
                self.up.append(last)
                last = len(self.p) - 1
        self.given = len(self.p)

    def grow(self, goal, step, reach, kill, pull=(0, 0, 0), rounds=90, start=0):
        """goal の点へ向かって枝を伸ばす（近い点どうしで取り合うので、自然に枝分かれする）"""
        G = np.array([q[:] for q in goal])
        P = np.array([q[:] for q in self.p])
        d = np.linalg.norm(G[:, None] - P[None, start:], axis=2)
        near, who = d.min(1), d.argmin(1) + start
        live = np.ones(len(G), bool)
        for _ in range(rounds):
            r = max(reach, near[live].min() * 1.05 if live.any() else 0)
            use = live & (near < r)
            if not use.any():
                break
            new = []
            for i in np.unique(who[use]):
                g = G[use & (who == i)] - np.array(self.p[i][:])
                v = (g / np.linalg.norm(g, axis=1)[:, None]).sum(0)
                v = V(v / max(np.linalg.norm(v), 1e-6)) + V(pull) + V([R.uniform(-.16, .16) for _ in range(3)])
                q = self.p[i] + v.normalized() * step
                if min((q - o).length for o in [self.p[j] for j in range(len(self.p)) if self.up[j] == i] + [V((9, 9, 9))]) < step * .45:
                    live[use & (who == i)] = False                      # 同じ所へもう伸びている
                    continue
                self.p.append(q)
                self.up.append(int(i))
                new.append(len(self.p) - 1)
            if not new:
                continue
            N = np.array([self.p[i][:] for i in new])
            d = np.linalg.norm(G[:, None] - N[None], axis=2)
            b = d.min(1)
            better = b < near
            who[better] = np.array(new)[d.argmin(1)][better]
            near = np.minimum(near, b)
            live &= near > kill

    def smooth(self, times=2):
        for _ in range(times):
            kids = self.kids()
            new = [q.copy() for q in self.p]
            for i in range(self.given, len(self.p)):
                if kids[i] and self.up[i] >= 0:
                    c = V((0, 0, 0))
                    for k in kids[i]:
                        c += self.p[k]
                    new[i] = self.p[i] * .4 + self.p[self.up[i]] * .3 + c * (.3 / len(kids[i]))
            self.p = new

    def kids(self):
        k = [[] for _ in self.p]
        for i, u in enumerate(self.up):
            if u >= 0:
                k[u].append(i)
        return k

    def tips(self):
        return [i for i, k in enumerate(self.kids()) if not k and i >= self.given]

    def draw(self, m, tip, most, cols=KI, power=2.3, tone=.42, a=.25, skip=True):
        """枝を描く。先の太さ tip から、合わさるほど太くなる（most まで）"""
        kids = self.kids()
        s = [0.0] * len(self.p)
        for i in range(len(self.p) - 1, -1, -1):
            s[i] = s[i] or 1.0
            if self.up[i] >= 0:
                s[self.up[i]] += s[i]
        ends = [i for i in range(len(self.p))]
        leafs = {}
        for i in reversed(ends):
            leafs[i] = sum(leafs[k] for k in kids[i]) if kids[i] else 1
        rad = [min(most, tip * leafs[i] ** (1 / power)) for i in ends]
        self.rad = rad
        for i in ends:
            u = self.up[i]
            if u < 0 or (skip and i < self.given):
                continue
            if len(kids[u]) == 1 and u >= self.given:
                continue                                                # 枝分かれの所からだけ、描き始める
            chain, j = [u, i], i
            while len(kids[j]) == 1:
                j = kids[j][0]
                chain.append(j)
            pts = [self.p[c] for c in chain]
            keep = [0] + [k for k in range(1, len(pts) - 1) if k % 2 == 0 and len(pts) - 1 - k > 0] + [len(pts) - 1]
            r0 = min(rad[i] * 1.15, most)
            rr = [r0] + [rad[chain[k]] for k in keep[1:]]
            if not kids[j]:
                rr[-1] = tip * .7
            m.tube([pts[k] for k in keep], rr, cols, 6 if r0 > .045 else 4 if r0 > .02 else 3, .06, tone, ends=False, a=min(1, a))


class Ha:
    """葉をためておき、最後に、まわりの重なり具合から明るさと向きを決めて描く"""
    def __init__(self, m, cols, far, tone=0.0, a=(.3, 1.0), soft=.5, dark=.0):
        self.m, self.cols, self.far, self.tone, self.a, self.soft, self.dark, self.l = m, cols, far, tone, a, soft, dark, []

    def add(self, p, d, n, L, W, shape, ph, fold=.30, droop=.16, tone=0.0):
        self.l.append((p, d, n, L, W, shape, ph, fold, droop, tone))

    def draw(self):
        C = np.array([(q[0] + q[1] * q[3] * .5)[:] for q in self.l])
        N = len(C)
        cover, out = np.zeros(N), np.zeros((N, 3))
        sky = np.array([.18, -.30, .93])
        for i in range(N):
            v = C - C[i]
            r = np.linalg.norm(v, axis=1)
            w = np.exp(-(r / self.far) ** 2)
            w[i] = 0
            cover[i] = (w * np.clip((v @ sky) / np.maximum(r, 1e-6) + .15, 0, None)).sum()
            c = (C * w[:, None]).sum(0) / max(w.sum(), 1e-6)
            out[i] = C[i] - c
        rank = np.empty(N)
        rank[np.argsort(cover)] = np.linspace(1, 0, N)                    # 1＝空が見えている葉、0＝いちばん奥の葉
        lo, hi = C[:, 2].min(), C[:, 2].max()
        for i, (p, d, n, L, W, shape, ph, fold, droop, tone) in enumerate(self.l):
            o = V(out[i])
            if shape is HARI:
                d = d.normalized()
                s = d.cross(n).normalized() * W * .5
                t = .10 + .60 * rank[i] + R.uniform(-.10, .10) + self.tone + tone
                cn = (o.normalized() * .5 + UP * .5 + d * .5).normalized()
                self.m.face([p - s, p + s, p + d * L], [ramp(self.cols, t - .22)] * 2 + [ramp(self.cols, t + .16)], cn, [(ph, 0), (ph, 0), (ph, 1)], [self.a[0] * .4] * 2 + [self.a[1]])
                continue
            cn = (o.normalized() * .8 + UP * .45 + n * .35).normalized() if o.length > 1e-6 else UP
            t = .02 + .58 * rank[i] ** 1.45 + .10 * (C[i, 2] - lo) / max(hi - lo, .01) + R.uniform(-.09, .09) + self.tone + tone - self.dark * (1 - rank[i])
            h = (C[i, 2] - lo) / max(hi - lo, .01)
            leaf(self.m, p, d, n, L, W, shape, ramp(self.cols, t - .15), ramp(self.cols, t + .08), cn, ph, self.a[0] + (self.a[1] - self.a[0]) * h, fold, droop, self.soft)


def kozue(h, m, p, d, n, L, W, shape, ph, leaves=7, twig=.9, wood=KI, r=.010, open=1.0, tone=0.0, droop=.16):
    """小枝を1本：左右に葉が付き、先に1枚。葉はほぼ同じ面にならぶ（屋根がわらのように見える）"""
    d = d.normalized()
    n = (n - d * n.dot(d)).normalized()
    s = d.cross(n)
    ln = L * twig
    q = [p + d * (ln * t) - UP * (ln * .16 * t * t) for t in (0, .5, 1)]
    if r > 0:
        m.tube([q[0], q[2]], [r, r * .5], wood, 3, .0, .45, ends=False, a=.5)
    pairs = (leaves - 1) // 2
    for k in range(pairs):
        t = .12 + .80 * k / max(pairs, 1) + R.uniform(-.05, .05)
        at = q[0].lerp(q[2], t)
        for sd in (1, -1):
            g = open * math.radians(68 - 26 * k / max(pairs, 1) + R.uniform(-12, 12))
            e = d * math.cos(g) + s * (sd * math.sin(g)) + V((0, 0, R.uniform(-.16, .12)))
            z = L * R.uniform(.80, 1.06) * (1 if k else .88)
            h.add(at, e, n + s * (sd * .30) + V([R.uniform(-.22, .22) for _ in range(3)]), z, W / L * z, shape, ph, droop=droop, tone=tone)
    h.add(q[2] - d * L * .08, d + V((R.uniform(-.2, .2), R.uniform(-.2, .2), -.10)), n + V([R.uniform(-.2, .2) for _ in range(3)]), L * R.uniform(.95, 1.12), W, shape, ph, droop=droop, tone=tone)


def crown(m, e, blobs, gap, L, W, shape, cols, leaves=7, wood=KI, tip=.011, most=.09, pull=(0, 0, .05), tone=0.0, floor=None, far=None, a=(.35, 1.0), hang=.25, flat=.65, draw=None, start=0, reach=None, twig=.9, side=True, dark=0.0, shell=None):
    """塊の形の中へ枝を伸ばし、小枝の先と途中に葉を付ける。gap＝小枝の間隔、flat＝葉の面をどれだけ空へ向けるか、shell＝刈り込みの表の葉の間隔"""
    e.grow(inside_pts(blobs, gap, floor), gap * .62, reach or gap * 3.0, gap * .72, pull, start=start)
    e.smooth()
    c = V((0, 0, 0))
    for b in blobs:
        c += b.c * (b.r.x * b.r.y * b.r.z)
    c /= sum(b.r.x * b.r.y * b.r.z for b in blobs)
    h = Ha(m, cols, far or gap * 2.0, tone, a, dark=dark)
    spots = [(i, 1) for i in e.tips()]
    if side:                                                            # 小枝の先から遠い所は、枝の途中からも葉を出す
        have = [e.p[i] for i, _ in spots]
        for i in range(e.given, len(e.p)):
            if min([(e.p[i] - q).length for q in have] or [9]) > gap * .70:
                spots.append((i, 0))
                have.append(e.p[i])
    done = []
    for i, end in spots:
        p = e.p[i]
        g = (p - e.p[e.up[i]]).normalized() if e.up[i] >= 0 else UP
        b = min(blobs, key=lambda q: q.depth(p))
        o = p - b.c.lerp(c, .35)
        o = o.normalized() if o.length > 1e-4 else UP
        rnd = V((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-.6, .6)))
        d = (g * .55 if end else rnd * .9) + V((o.x, o.y, o.z * .5)) * .75 - UP * hang + rnd * .28
        n = UP * flat + o * (1 - flat) + rnd * .16
        kozue(h, m, p, d, n, L, W, shape, b.ph, leaves, twig, wood, tip * .8)
        done.append(p)
    if shell:                                                           # 刈り込み：表へ短い小枝を出して、形をそろえる
        for at, n, b, valley in scatter(blobs, shell, .97, floor):
            j = min(range(len(e.p)), key=lambda k: (e.p[k] - at).length_squared)
            f = e.p[j]
            if (at - f).length > shell * .6:
                m.tube([f, at - n * L * .5], [tip * .7, tip * .4], wood, 3, 0, .4, ends=False, a=.2)
            side = n.cross(UP)
            side = side.normalized() if side.length > .2 else V((R.uniform(-1, 1), R.uniform(-1, 1), 0)).normalized()
            up = side.cross(n).normalized()
            t0 = R.random() * 6.28
            for k in range(5):
                g = t0 + k * 1.257 + R.uniform(-.35, .35)
                v = side * math.cos(g) + up * math.sin(g)
                z = L * R.uniform(.85, 1.12)
                h.add(at - n * L * .42 + v * L * .05, v * .95 + n * R.uniform(.22, .55), n + UP * .25 - v * .25, z, W / L * z, shape, b.ph, tone=.0)
    e.draw(m, tip, most, wood)
    h.draw()
    return h


def branch(m, p, q, r0, r1, cols=KI, sag=.0, n=6, tone=.45):
    """枝：根もとは太く、少したわむ"""
    p, q = V(p), V(q)
    mid = p.lerp(q, .5) + V((R.uniform(-.06, .06), R.uniform(-.06, .06), sag))
    m.tube([p, p.lerp(mid, .5) + (mid - p.lerp(q, .5)) * .3, mid, q], [r0, r0 * .82, (r0 + r1) / 2, r1], cols, n, .08, tone)


def trunk(m, pts, rad, cols=KI, n=8, roots=5, spread=.34, tone=.42):
    """幹：根もとが広がり、根が張る"""
    m.tube(pts, rad, cols, n, .13, tone)
    a0 = R.random() * 6.28
    for i in range(roots):
        a = a0 + 6.28 * i / roots + R.uniform(-.25, .25)
        e = V((math.cos(a), math.sin(a), 0))
        b = V(pts[0])
        k = spread * R.uniform(.8, 1.2)
        m.tube([b + V((0, 0, rad[0] * 2.3)) + e * rad[0] * .35, b + e * (rad[0] * .95) + V((0, 0, rad[0] * .75)), b + e * (rad[0] + k * .55) + V((0, 0, .035)), b + e * (rad[0] + k) + V((0, 0, -.04))],
               [rad[0] * .42, rad[0] * .42, rad[0] * .28, .012], cols, 5, .1, tone - .06)


def props(m, w=.42, h=1.05, y=.10):
    """街路樹の支え：丸太2本と横木、しゅろ縄"""
    for x in (-w, w):
        m.tube([(x * 1.12, y, 0), (x, y, h + .12)], [.045, .038], TAKE, 6, .04, .5)
        m.tube([(x, y, h - .05), (x, y, h + .05)], .062, NAWA, 6, .05)
    m.tube([(-w - .12, y - .05, h), (w + .12, y - .05, h)], [.034, .034], TAKE, 6, .04, .7)
    m.tube([(.02, .01, h - .08), (.02, .01, h + .08)], .155, pal("5a4a2e", "7a6540"), 8, .05)


def flower(m, p, n, r, col, eye, petals=5, a=.6, ph=0.0):
    n = n.normalized()
    s = n.orthogonal().normalized()
    s.rotate(Matrix.Rotation(R.random() * 6.28, 3, n))
    w = n.cross(s)

    def g(i, k, q, h):
        b = 2 * math.pi * (i + k) / petals
        return p + (s * math.cos(b) + w * math.sin(b)) * (r * q) + n * (r * h)
    for i in range(petals):
        m.face([p + n * r * .05, g(i, -.40, .72, .24), g(i, -.20, 1.05, .30), g(i, .20, 1.05, .30), g(i, .40, .72, .24)], [col * .80, col, col, col, col], (n + UP * .2).normalized(), (ph, .8), a)
    m.face([p + (s * math.cos(1.257 * i) + w * math.sin(1.257 * i)) * r * .27 + n * r * .26 for i in range(5)], eye, n, (ph, .8), a)


# ================================================================ 木（大きさ 1 で高さ約 4.4m）
def ki_a():
    """けやき：ほうきのように、上へ広がる。片側の枝が低く張り出す"""
    m = Mesh("ki_a")
    tr = [(0, 0, 0), (.03, .02, .45), (-.04, .03, 1.0), (.02, 0, 1.55), (.05, .03, 2.15), (.02, .0, 2.9)]
    trunk(m, tr, [.20, .155, .135, .115, .075, .045])
    e = Eda()
    e.line(tr, .2)
    for q in ([(-.02, .02, 1.30), (-.42, .06, 1.95), (-.95, .10, 2.70)], [(.0, 0, 1.45), (.46, -.12, 2.15), (.86, -.22, 2.85)], [(.02, 0, 1.6), (.08, .36, 2.3), (.10, .66, 2.8)], [(.02, 0, 1.55), (.02, -.32, 2.3), (-.04, -.62, 2.9)]):
        e.line(q, .22, True)
        m.tube(q, [.085, .066, .046], KI, 6, .08, .45, ends=False)
    B = [Blob((.05, .02, 3.62), (1.12, 1.08, .92)), Blob((-1.12, .12, 3.02), (.86, .84, .62)), Blob((1.10, -.24, 3.08), (.84, .82, .62)), Blob((.16, 1.04, 2.94), (.84, .70, .60)), Blob((-.12, -1.05, 2.94), (.86, .70, .60)),
         Blob((1.66, .16, 2.36), (.50, .48, .34)), Blob((-1.55, -.42, 2.40), (.46, .46, .32))]
    crown(m, e, B, .262, .305, .205, TAMAGO, KEYAKI, 7, start=5)


def ki_b():
    """段になって上へのびる木：段のあいだから、枝と空が見える"""
    m = Mesh("ki_b")
    tr = [(0, 0, 0), (-.04, .02, .5), (.05, 0, 1.2), (-.02, .03, 2.0), (.04, 0, 2.9), (0, 0, 3.6)]
    trunk(m, tr, [.18, .14, .12, .10, .07, .035])
    e = Eda()
    e.line(tr, .2)
    B = [Blob((.0, 0, 4.02), (.62, .60, .42)), Blob((.42, .10, 3.34), (.74, .72, .30)), Blob((-.55, -.10, 3.12), (.70, .74, .30)), Blob((.30, -.52, 2.58), (.86, .62, .28)), Blob((-.42, .55, 2.40), (.90, .66, .28)),
         Blob((-.80, -.42, 2.02), (.56, .50, .24)), Blob((.88, .36, 1.98), (.56, .50, .24))]
    crown(m, e, B, .225, .29, .195, TAMAGO, KEYAKI, 7, tone=.02, flat=.8, hang=.12, start=6, most=.055)


def ki_c():
    """かしいだ木を、丸太と縄で支えている"""
    m = Mesh("ki_c")
    tr = [(0, 0, 0), (.06, 0, .5), (.04, 0, 1.05), (-.04, .02, 1.72), (-.22, .08, 2.45), (-.60, .10, 3.10)]
    trunk(m, tr, [.17, .135, .12, .10, .068, .040])
    props(m)
    e = Eda()
    e.line(tr, .2)
    for q in ([(-.0, .02, 1.45), (-.60, .05, 2.05), (-1.35, .02, 2.66)], [(-.04, .02, 1.72), (.30, .0, 2.30), (.55, .04, 2.95)]):
        e.line(q, .22, True)
        m.tube(q, [.080, .058, .040], KI, 6, .08, .45, ends=False)
    B = [Blob((-.62, .05, 3.42), (.98, .92, .62)), Blob((.46, .10, 3.14), (.80, .78, .56)), Blob((-1.62, -.05, 2.98), (.82, .74, .46)), Blob((-.58, .82, 2.86), (.80, .56, .46)), Blob((-.42, -.82, 2.84), (.84, .56, .46)),
         Blob((-2.22, .12, 2.52), (.48, .44, .28)), Blob((1.02, -.36, 2.56), (.46, .44, .30))]
    crown(m, e, B, .252, .30, .195, TAMAGO, WAKABA, 7, tone=-.03, start=5, pull=(-.10, 0, .02))


def ki_icho():
    """いちょう：細長い三角。短い枝の先に、扇の葉が輪になって付く"""
    m = Mesh("ki_icho")
    G = pal("4b4038", "6e5f50", "8d7c67", "a89a82")
    tr = [(0, 0, 0), (.02, 0, .6), (-.02, .01, 1.5), (0, 0, 3.0), (0, 0, 4.9)]
    trunk(m, tr, [.17, .13, .11, .07, .02], G)
    e = Eda()
    e.line(tr, .2)
    B = [Blob((0, 0, 4.78), (.42, .42, .62)), Blob((0, 0, 3.90), (.72, .72, .66)), Blob((0, 0, 3.05), (.96, .96, .62)), Blob((0, 0, 2.30), (1.10, 1.10, .50))]
    crown(m, e, B, .265, .235, .27, OGI, ICHO, 5, G, start=7, pull=(0, 0, .30), most=.045, hang=.10, flat=.55, twig=.6, reach=1.3)


def ki_matsu():
    """庭の松：曲がった幹。枝は平たく広がり、小枝の先ごとに針の葉の束が立つ。のびた枝は竹の棒で支える"""
    m = Mesh("ki_matsu")
    tr = [(0, 0, 0), (.16, 0, .45), (.10, .02, .95), (-.24, .02, 1.45), (-.30, 0, 1.95), (.06, 0, 2.42), (.20, 0, 2.92), (.08, 0, 3.32)]
    trunk(m, tr, [.21, .165, .145, .13, .115, .095, .075, .045], AKA, 8, 6, .40, .45)
    m.tube([(1.24, .06, 0), (1.22, .05, 1.34)], [.04, .034], TAKE, 6, .04, .6)
    m.tube([(1.00, .05, 1.33), (1.44, .05, 1.33)], [.034, .034], TAKE, 6, .04, .7)
    m.tube([(1.22, .05, 1.26), (1.22, .05, 1.38)], .055, NAWA, 6, .05)
    P = [((.08, 0, 3.46), (.74, .68), 7), ((.96, -.12, 2.78), (.74, .58), 6), ((-.78, .20, 2.60), (.70, .58), 5), ((-1.28, -.15, 1.98), (.78, .62), 4), ((.84, .32, 2.08), (.64, .52), 5),
         ((.10, -.72, 2.30), (.56, .50), 5), ((1.20, .05, 1.42), (.62, .52), 2), ((-.20, .78, 1.74), (.54, .48), 3)]
    h = Ha(m, MATSU, .30, .02, (.15, .5), .35)
    for (c, r, k) in P:
        c, f = V(c), V(tr[k])
        e = Eda()
        inn = c + (f - c) * .35 if k < 7 else c - V((0, 0, .12))
        q = [f, f.lerp(inn, .55) + V((0, 0, .04)), V((inn.x, inn.y, c.z - .06)), c + (c - f) * V((1, 1, 0)).length * .0]
        e.line(q, .14)
        m.tube(q, [.070, .055, .042, .022], AKA, 6, .08, .45, ends=False)
        goal = []                                                       # 平たい棚：ふちが少し下がる
        for _ in range(500):
            a, t = R.random() * 6.283, math.sqrt(R.random())
            g = c + V((math.cos(a) * r[0] * t, math.sin(a) * r[1] * t, .10 - .16 * t * t + R.uniform(-.03, .03)))
            if all((g - o).length > .135 for o in goal):
                goal.append(g)
        e.grow(goal, .105, .5, .085, (0, 0, .02), start=max(0, len(e.p) - 7))
        e.draw(m, .010, .036, AKA, tone=.45, a=.15)
        ends = [e.p[i] for i in e.tips()]
        for i in range(e.given, len(e.p)):
            if min([(e.p[i] - o).length for o in ends] or [9]) > .10:
                ends.append(e.p[i])
        for p in ends:
            o = V(((p.x - c.x) / r[0], (p.y - c.y) / r[1], 0))
            ax = (UP + o * .85 + V((R.uniform(-.2, .2), R.uniform(-.2, .2), 0))).normalized()
            s = ax.orthogonal().normalized()
            w = ax.cross(s)
            ph, a0 = R.random(), R.random() * 6.28
            for lay, (cnt, ang, ln) in enumerate(((6, 16, .27), (9, 46, .26), (10, 80, .23))):        # 立つ葉・開く葉・横へ寝る葉
                for i in range(cnt):
                    b = a0 + lay * .5 + 6.283 * i / cnt + R.uniform(-.25, .25)
                    g = math.radians(ang + R.uniform(-9, 9))
                    v = s * math.cos(b) + w * math.sin(b)
                    d = ax * math.cos(g) + v * math.sin(g)
                    h.add(p, d, ax * math.sin(g) - v * math.cos(g), ln * R.uniform(.82, 1.18), .042, HARI, ph, tone=(.16, .04, -.10)[lay])
    h.draw()


def ki_sugi():
    """遠くの、とがった木：幹のまわりへ、段ごとに枝がたれる"""
    m = Mesh("ki_sugi")
    trunk(m, [(0, 0, 0), (0, 0, 1.0), (0, 0, 5.5)], [.17, .13, .015], KI, 7, 4, .2)
    h = Ha(m, SUGI, .42, .0, (.2, .7), .45)
    z, k = 1.15, 0
    while z < 5.45:
        t = (z - 1.15) / 4.3
        ln = 1.12 * (1 - t) ** .80 + .13
        cnt = max(5, round(10 - 5 * t))
        for i in range(cnt):
            a = k * 1.9 + 6.283 * i / cnt + R.uniform(-.16, .16)
            f = V((math.cos(a), math.sin(a), 0))
            l = ln * R.uniform(.82, 1.12)
            p = V((0, 0, z + R.uniform(-.07, .07)))

            def at(x):
                return p + f * (l * x) + UP * (l * (.14 * x - .52 * x * x))
            m.tube([at(0), at(.5), at(.92)], [.022, .014, .006], AKA, 3, 0, .4, ends=False, a=.2)
            n = 5 if t < .55 else 3 if t < .85 else 2
            for j in range(n):
                x = (.22 if n > 3 else .30) + .66 * j / n
                g = (at(x + .05) - at(x)).normalized()
                s = g.cross(UP).normalized()
                w = l * (.52 - .28 * j / n) * .80 + .07
                for sd in (1, -1):
                    h.add(at(x), g * .85 + s * sd * .80 - UP * .16, UP + f * .35 + s * sd * .25, w * R.uniform(.88, 1.12), w * .46 + .03, KAWA, (k * .13 + i * .07) % 1, .35, .14)
            h.add(at(.80), at(.95) - at(.80), UP + f * .4, l * .30 + .06, l * .13 + .03, KAWA, (k * .13) % 1, .35, .10, .08)
        z += .235 - .05 * t
        k += 1
    for i in range(4):
        a = i * 1.571
        h.add(V((0, 0, 5.36)), V((math.cos(a) * .42, math.sin(a) * .42, 1)), V((math.cos(a), math.sin(a), .2)), .36, .10, KAWA, .1, .3, .0, .1)
    h.draw()


def ki_himitsu():
    """空き地の大きな木（akichi_ki）の葉。もとからある枝（下の表は akichi_ki の枝と同じ）の先に、小枝をつないで付ける"""
    m = Mesh("ki_himitsu")
    e = Eda()
    for q in ([(-.75, .16, 3.45), (-1.35, .32, 4.5), (-1.6, .3, 5.6), (-1.55, .3, 6.7)], [(-1.7, .02, 4.22), (-2.6, -.1, 4.5), (-3.25, -.15, 5.1), (-3.35, -.1, 5.8)],
              [(.62, .24, 3.5), (1.02, .45, 4.5), (1.05, .5, 5.6), (.55, .5, 7.2)], [(1.0, .42, 4.35), (1.9, .4, 5.1), (2.75, .2, 5.5), (3.0, .15, 6.1)], [(1.06, .5, 5.4), (1.6, .2, 6.2), (1.95, .2, 6.9)],
              [(.7, .3, 3.75), (.75, 1.1, 4.7), (.5, 2.0, 5.4), (.5, 2.3, 6.1)], [(-1.3, .3, 4.4), (-1.55, 1.2, 5.1), (-1.8, 1.9, 5.8)], [(-1.6, .3, 5.6), (-1.0, -.4, 6.0), (-.7, -1.0, 6.7)],
              [(1.05, .47, 5.2), (1.5, -.35, 5.7), (1.75, -.95, 6.3)], [(1.9, .4, 5.1), (2.2, 1.1, 5.2), (2.25, 1.5, 5.6)]):
        e.line(q, .3, True)
    B = [((.25, .55, 7.35), 1.40, .70), ((-1.75, .35, 6.75), 1.25, .74), ((-3.05, -.1, 5.95), .92, .74), ((1.95, .25, 6.95), 1.15, .72), ((2.95, .15, 6.0), .98, .74), ((.45, 2.25, 6.30), 1.25, .74),
         ((-1.85, 1.95, 5.95), 1.05, .74), ((-.6, -1.05, 6.75), 1.05, .66), ((1.75, -1.0, 6.3), .84, .70), ((2.25, 1.5, 5.75), .80, .72)]
    crown(m, e, [Blob(c, (r, r, r * s)) for c, r, s in B], .385, .41, .27, TAMAGO, KEYAKI, 7, tip=.016, most=.07, reach=1.3, far=1.1)
    e = Eda()                                                            # 幹から出た若い枝
    e.line([(.78, .28, 2.45), (.92, .42, 2.95)], .15)
    crown(m, e, [Blob((.96, .44, 3.06), (.34, .32, .28))], .24, .26, .17, TAMAGO, WAKABA, 5, tip=.012, far=.3)
    e = Eda()
    e.line([(-3.25, -.15, 5.1), (-3.42, -.18, 5.08)], .1)
    crown(m, e, [Blob((-3.60, -.2, 5.08), (.36, .32, .26))], .25, .26, .17, TAMAGO, WAKABA, 5, tip=.012, far=.3)


# ================================================================ 茂み（半径 1。床は 0）。株もとから何本も枝が立つ
def kabu(n, r, h=.16):
    """株もと：地面から外へ開いて立つ、短い枝"""
    e = Eda()
    for i in range(n):
        a = i * 2.4 + R.uniform(-.3, .3)
        q = r * math.sqrt((i + .5) / n)
        e.p += [V((math.cos(a) * q * .7, math.sin(a) * q * .7, -.02)), V((math.cos(a) * q * 1.1, math.sin(a) * q * 1.1, h))]
        e.up += [-1, len(e.p) - 2]
    return e


def shige_a():
    m = Mesh("shige_a")
    B = [Blob(*q) for q in (((0, 0, .52), (.84, .76, .62)), ((-.56, .12, .36), (.48, .50, .42)), ((.58, -.08, .40), (.48, .50, .46)), ((-.16, .20, .92), (.44, .42, .34)))]
    crown(m, kabu(12, .55), B, .172, .215, .142, TAMAGO, YAMA, 7, floor=.06, tip=.009, most=.032, hang=.10, flat=.55, reach=.8)


def tsubu(m, c, r, col):
    """木の実：8つの面"""
    P = [V((r, 0, 0)), V((0, r, 0)), V((-r, 0, 0)), V((0, -r, 0))]
    for z in (r, -r):
        for i in range(4):
            q = [P[i], P[(i + 1) % 4], V((0, 0, z))]
            n = (q[0] + q[1] + q[2]).normalized()
            m.face([c + x for x in q], col * (1.0 if z > 0 else .72), n, a=.8)


def shige_b():
    """実のなる茂み：すっとのびた枝と赤い実"""
    m = Mesh("shige_b")
    B = [Blob(*q) for q in (((-.08, 0, .58), (.68, .66, .64)), ((.44, .10, .44), (.48, .48, .46)), ((-.50, -.16, .34), (.46, .46, .36)), ((.08, .10, 1.14), (.38, .36, .34)))]
    e = kabu(11, .46)
    crown(m, e, B, .172, .195, .142, TAMAGO, KARIKOMI, 7, floor=.06, tip=.009, most=.030, hang=.05, flat=.50, reach=.8, tone=.02)
    tips = [e.p[i] for i in e.tips()]
    R.shuffle(tips)
    cnt = 0
    for p in tips:                                                     # 実は小枝の先に、ふさでぶら下がる
        o = V((p.x, p.y, (p.z - .55) * .8))
        if min(b.depth(p) for b in B) < .74 or p.z < .22 or cnt > 26:
            continue
        cnt += 1
        c = p + o.normalized() * .15
        for k in range(5):
            q = c + V((R.uniform(-.06, .06), R.uniform(-.06, .06), R.uniform(-.06, .05)))
            tsubu(m, q, .042, hexa("d8442f") * R.uniform(.85, 1.1))


def shige_c():
    """黄色い花の低い茂み：細い枝が弓なりにしだれる"""
    m = Mesh("shige_c")
    h = Ha(m, WAKABA, .34, -.02, (.3, 1.0), .45)
    G = pal("4d6b34", "7f9a48")
    for i in range(74):
        a, f = i * 2.4 + R.uniform(-.2, .2), ((i + .5) / 74) ** .6
        o = V((math.cos(a), math.sin(a), 0))
        b = o * (.05 + .22 * f)
        out, top = (.22 + .78 * f) * R.uniform(.88, 1.10), (.98 - .52 * f) * R.uniform(.88, 1.12)

        def at(t):
            return b + o * (out * t ** 1.15) + UP * (top * (1.95 * t - (.98 + .42 * f) * t * t))
        P = [at(t) for t in (0, .25, .5, .75, 1)]
        m.tube(P, [.012, .011, .009, .007, .004], G, 3, 0, .5, ends=False, a=.45)
        ph = R.random()
        n = 11
        for j in range(n):
            t = .16 + .84 * j / (n - 1)
            p, g = at(t), (at(min(t + .04, 1.04)) - at(t - .04)).normalized()
            s = g.cross(UP)
            s = s.normalized() if s.length > .1 else V((-o.y, o.x, 0))
            for sd in ((1, -1) if j < n - 1 else (0,)):
                h.add(p, g * (.75 if sd else 1) + s * sd * .85 + UP * R.uniform(-.10, .25), UP + o * .45 + s * sd * .3, .165 * R.uniform(.85, 1.12), .062, TAMAGO if sd == 0 else KAWA, ph, .3, .18)
            if j > 3 and R.random() < .20:
                flower(m, p + (UP + o * .5).normalized() * .055, UP + o * .7 + V((0, -.2, 0)), .062, hexa(R.choice(("f4b92e", "f8cc48"))), hexa("c9791f"), ph=ph)
    h.draw()


# ================================================================ 植え込み・生け垣。土から枝が立ち、表は刈りそろえてある
PINK, WHITE = hexa("e8668f"), hexa("fbeef0")
SHIBE = hexa("f3c45a")


def ne(xs, w=.10, h=.10):
    """植え込みの株もと（x の並び）"""
    e = Eda()
    for x in xs:
        y = R.uniform(-w, w)
        e.p += [V((x, y, -.02)), V((x + R.uniform(-.04, .04), y, h))]
        e.up += [-1, len(e.p) - 2]
    return e


def ue_hana():
    """事務所の前の植え込み（長さ 2.95）：刈り込んだつつじ"""
    m = Mesh("ue_hana")
    G = [Blob((-.98, 0, .30), (.48, .26, .33), 2.8), Blob((0, 0, .33), (.54, .27, .37), 2.8), Blob((.98, 0, .29), (.48, .26, .32), 2.8), Blob((0, 0, .15), (1.38, .23, .18), 5)]
    e = ne([-1.3 + .2 * i for i in range(14)])
    crown(m, e, G, .150, .128, .092, KAWA, KARIKOMI, 7, tone=-.04, floor=.03, tip=.007, most=.020, hang=0, flat=.4, reach=.5, a=(.2, .5), shell=.108, far=.24)
    for at, n, b, v in scatter(G, .125, .98, .12):
        if n.z > -.05 and R.random() < .60:
            flower(m, at + n * .065, n, .058, PINK if at.x < .35 + R.uniform(-.4, .4) else WHITE, SHIBE, ph=b.ph)


def ue_naga():
    """塀ぎわの植え込み（長さ 3.75）：箱に刈ってあるが、右のはしは刈り忘れてのび放題"""
    m = Mesh("ue_naga")
    G = [Blob((-.50, 0, .31), (1.30, .24, .32), 6), Blob((1.12, 0, .33), (.48, .27, .38), 2.2), Blob((1.48, .02, .26), (.34, .25, .28), 2.0)]
    e = ne([-1.7 + .22 * i for i in range(16)])
    crown(m, e, G, .165, .140, .100, KAWA, KARIKOMI, 7, tone=-.04, floor=.03, tip=.007, most=.020, hang=0, flat=.4, reach=.5, a=(.2, .5), shell=.118, far=.26)
    h = Ha(m, WAKABA, .3, .05, (.6, 1.0))
    for i in range(13):
        p = V((R.uniform(.72, 1.66), R.uniform(-.16, .16), .55))
        q = p + V((R.uniform(-.07, .11), R.uniform(-.08, .08), R.uniform(.24, .56)))
        m.tube([p, q], [.010, .005], pal("4d6b34", "7f9a48"), 4, .05)
        for k in range(10):
            f = .10 + .90 * k / 9
            a = k * 2.4
            h.add(p.lerp(q, f), V((math.cos(a), math.sin(a), .55)), UP, .15, .10, TAMAGO, i * .07)
    h.draw()


def ue_kaiju():
    """怪獣の形に刈った植え込み（長さ 2.95）：監督の趣味。目はピンポン玉、歯は紙、あごは竹の棒で支える"""
    m = Mesh("ue_kaiju")
    G = [Blob((0, 0, .13), (1.40, .23, .17), 5), Blob((.02, 0, .46), (.58, .24, .30), 2.3), Blob((-.46, 0, .72), (.25, .19, .36), 2.2, (0, -20, 0)), Blob((-.68, 0, 1.10), (.25, .18, .17), 2.6),
         Blob((-.95, 0, 1.08), (.18, .14, .08), 3), Blob((-.90, 0, .87), (.15, .11, .045), 3), Blob((.62, 0, .40), (.34, .17, .21), 2.2), Blob((.96, 0, .40), (.26, .11, .13), 2.2, (0, -12, 0)),
         Blob((1.24, 0, .54), (.18, .075, .085), 2.2, (0, -42, 0)), Blob((-.72, -.21, .64), (.14, .065, .065), 2.2, (0, 12, 25)), Blob((-.72, .21, .64), (.14, .065, .065), 2.2, (0, 12, -25))]
    e = ne([-1.3 + .2 * i for i in range(14)])
    crown(m, e, G, .115, .095, .070, KAWA, KARIKOMI, 5, tone=-.04, floor=.03, tip=.006, most=.022, hang=0, flat=.3, reach=.45, a=(.12, .4), shell=.076, far=.20)
    W, K, RED = hexa("f6f1e4"), hexa("23262c"), hexa("d8553a")
    D, MID, TIP = hexa("c9803a"), hexa("f0b04a"), hexa("f8cf6a")
    for x, z, h in ((-.62, 1.27, .15), (-.44, 1.14, .19), (-.26, .92, .23), (-.02, .78, .26), (.24, .72, .24), (.48, .62, .20), (.72, .60, .16), (.94, .53, .12), (1.12, .56, .09)):       # 背びれ（段ボール）
        for s in (-1, 1):
            m.face([V((x - h * .55, .016 * s, z - .07)), V((x + h * .50, .016 * s, z - .07)), V((x + h * .62, .010 * s, z + h * .45)), V((x + h * .16, 0, z + h)), V((x - h * .40, .010 * s, z + h * .40))],
                   [D, D, MID, TIP, MID], V((0, s, .2)).normalized())
    for s in (-1, 1):
        m.ball((-.78, .205 * s, 1.18), .062, W, 4)
        c = V((-.80, .263 * s, 1.182))
        m.face([c + V((math.cos(i * .785) * .029, .004 * s, math.sin(i * .785) * .029)) for i in range(8)], K, V((0, s, 0)))
        m.tube([(-.92, .18 * s, 1.27), (-.66, .21 * s, 1.30)], .017, [K, K * 1.4], 5, .02)                          # まゆ毛
        for i in range(4):                                                                                          # 紙の歯
            x = -1.08 + i * .075
            m.face([V((x, .16 * s, 1.005)), V((x + .065, .16 * s, 1.005)), V((x + .032, .155 * s, .925))], W, V((0, s, .1)).normalized())
    m.face([V((-1.02, -.09, .925)), V((-.74, -.10, .935)), V((-.74, .10, .935)), V((-1.02, .09, .925))], RED, UP)
    m.tube([(-.93, -.02, .02), (-.91, 0, .83)], .018, TAKE, 5, .04, .7)
    m.tube([(-1.0, 0, .825), (-.82, 0, .825)], .016, TAKE, 5, .04, .7)


def ike_arch():
    """生け垣のアーチ（小道具 S069 の葉）：足の中心 1.0、半円の中心の高さ 1.52、太さ .3、奥行きの半分 .48"""
    m = Mesh("ike_arch")
    G = []
    for s in (-1, 1):
        for z in (.25, .62, 1.0, 1.36):
            G.append(Blob((s * R.uniform(.97, 1.03), 0, z), (.28, .44, .28), 3))
    for i in range(9):
        a = math.pi * i / 8
        G.append(Blob((math.cos(a), 0, 1.52 + math.sin(a)), (.28, .44, .28), 3, (0, -math.degrees(a), 0)))
    e = Eda()
    for s in (-1, 1):                                                   # 左右の株もとから、アーチにそって枝をのばす
        for y in (-.26, 0, .26):
            e.line([(s, y, 0), (s, y, 1.5)] + [(s * math.cos(t), y, 1.52 + math.sin(t)) for t in (.4, .8, 1.2, 1.5)], .2)
            m.tube([(s, y, 0), (s, y, .8), (s, y, 1.5)] + [(s * math.cos(t), y, 1.52 + math.sin(t)) for t in (.4, .8, 1.2, 1.5)], [.028, .024, .020, .018, .016, .014, .012], KI, 4, .05, ends=False)
    crown(m, e, G, .225, .175, .125, KAWA, KARIKOMI, 5, tone=-.04, floor=.03, tip=.008, most=.020, hang=.05, flat=.3, reach=.6, a=(.1, .3), shell=.150, far=.32, pull=(0, 0, 0))
    for at, n, b, v in scatter(G, .30, .98, .2):
        if n.y < .2 and R.random() < .45:
            flower(m, at + n * .09, n, .075, WHITE if R.random() < .6 else PINK, SHIBE, ph=b.ph)


# ================================================================ 鉢植え（大きさ 1 で高さ約 1.1m）
def pot(m, col, kind=0):
    c = hexa(col)
    P = [c * .72, c * .9, c, c * 1.12]
    prof = [(.20, 0), (.265, .34), (.30, .345), (.30, .42), (.255, .425), (.245, .37)] if kind == 0 else [(.24, 0), (.29, .10), (.29, .32), (.25, .42), (.215, .42), (.21, .37)]
    n = 10

    def at(r, z, k):
        return V((r * math.cos(6.2832 * k / n), r * math.sin(6.2832 * k / n), z))
    for i, ((r0, z0), (r1, z1)) in enumerate(zip(prof, prof[1:])):
        for j in range(n):
            m.face([at(r0, z0, j), at(r0, z0, j + 1), at(r1, z1, j + 1), at(r1, z1, j)], ramp(P, .5 + .16 * math.sin(j * 2.1) + R.uniform(-.06, .06) + (.2 if i in (2, 3) else 0)))
    m.face([at(.245 if kind == 0 else .21, .385, k) for k in range(n)], hexa("4a3527"), UP)


def hachi_gomu():
    """ゴムの木：大きな丸い葉。棒にしばってある"""
    m = Mesh("hachi_gomu")
    pot(m, "c06a44")
    m.tube([(0, 0, .38), (.04, 0, .62), (-.03, .02, .88), (.03, 0, 1.12), (0, 0, 1.26)], [.026, .024, .020, .016, .010], KI, 6, .06)
    m.tube([(-.05, .05, .36), (-.045, .05, 1.10)], .012, TAKE, 5, .03, .7)
    m.tube([(-.02, .03, .84), (-.02, .03, .88)], .045, pal("d8553a", "e06a4a"), 6, .03)
    G = pal("173f35", "25603f", "3f8a48", "79b558")
    for i in range(13):
        f = i / 12
        a, z = i * 2.4, .56 + .70 * f
        d = V((math.cos(a), math.sin(a), .45 + .75 * f))
        s = V((0, 0, z))
        e = s + d.normalized() * .09
        m.tube([s, e], .009, pal("7a4a35", "a8583f"), 4, .02)
        leaf(m, e, d, UP + V((0, 0, .01)), .40 - .12 * f, .27 - .07 * f, DAEN, ramp(G, .28 + .25 * f), ramp(G, .55 + .4 * f), (UP + d * .4).normalized(), f, .5, .28, .62, .35)


def hachi_ken():
    """とらの尾：剣のような葉、黄色いふち"""
    m = Mesh("hachi_ken")
    pot(m, "4f7f86", 1)
    G, Y = pal("1f4d3e", "3b7a52", "7fae6a"), hexa("e6d267")
    prof = [(0, .030), (.35, .046), (.72, .036), (1, 0)]
    for i in range(12):
        a, r = i * 2.4, .035 + .012 * i
        b = V((math.cos(a) * r, math.sin(a) * r, .37))
        h = R.uniform(.52, .92) * (1 - .022 * i)
        d = V((math.cos(a) * .16, math.sin(a) * .16, 1)).normalized()
        s = V((-math.sin(a), math.cos(a), 0))
        s.rotate(Matrix.Rotation(R.uniform(-.7, .7), 3, "Z"))
        tw = [s.copy() for _ in prof]
        for k, q in enumerate(tw):
            q.rotate(Matrix.Rotation(.28 * k, 3, d))
        for k in range(3):
            (x0, w0), (x1, w1) = prof[k], prof[k + 1]
            p0, p1 = b + d * h * x0, b + d * h * x1
            for lo, hi, col in ((-1, -.68, Y), (-.68, .68, None), (.68, 1, Y)):
                c0 = col if col else ramp(G, .15 + .5 * x0 + R.uniform(-.12, .12))
                c1 = col if col else ramp(G, .15 + .5 * x1 + R.uniform(-.12, .12))
                q = [p0 + tw[k] * w0 * lo, p0 + tw[k] * w0 * hi, p1 + tw[k + 1] * w1 * hi, p1 + tw[k + 1] * w1 * lo]
                m.face(q, [c0, c0, c1, c1], V((math.cos(a), math.sin(a), .5)).normalized(), [(.1 * i, x0)] * 2 + [(.1 * i, x1)] * 2, [.2 * x0] * 2 + [.2 * x1] * 2)


def hachi_monstera():
    """切れこみのある大きな葉"""
    m = Mesh("hachi_monstera")
    pot(m, "a88a55")
    G = pal("1d4f3c", "2f7844", "57a04c", "9bcb62")
    S = [(0, 0), (-.06, .30), (.12, .52), (.26, .28), (.34, .56), (.50, .28), (.60, .50), (.72, .22), (.84, .28), (1, 0)]
    for i in range(10):
        a, f = i * 2.4 + .3, i / 9
        e = V((math.cos(a) * (.40 - .22 * f), math.sin(a) * (.40 - .22 * f), .72 + .46 * f))
        m.tube([(0, 0, .37), V((e.x * .35, e.y * .35, .37 + (e.z - .37) * .65)), e], [.013, .011, .009], pal("3b7a45", "5c9a50"), 4, .03)
        n = V((math.cos(a) * .55, math.sin(a) * .55, 1))
        L = R.uniform(.32, .40)
        dd = V((math.cos(a), math.sin(a), -.35 + .5 * f)).normalized()
        nn = (n - dd * n.dot(dd)).normalized()
        s = dd.cross(nn)
        for sd in (1, -1):                                             # へこみのある形は、まん中の線へ向けて帯で張る
            P = [e + dd * (x * L) + s * (y * L * sd) - nn * (.22 * y * L + .25 * max(x, 0) ** 2 * L) for x, y in S]
            C = [e + dd * (max(x, 0) * L) - nn * (.25 * max(x, 0) ** 2 * L) for x, y in S]
            for k in range(len(S) - 1):
                c0, c1 = ramp(G, .30 + .35 * f + .25 * S[k][0]), ramp(G, .30 + .35 * f + .25 * S[k + 1][0])
                m.face([C[k], P[k], P[k + 1], C[k + 1]], [c0 * .86, c0 * 1.06, c1 * 1.06, c1 * .86], (nn + s * sd * .25).normalized(), (f, .6), .5)


def hachi_yashi():
    """小さなヤシ：弓なりの葉"""
    m = Mesh("hachi_yashi")
    pot(m, "d9a441", 1)
    for k in range(3):
        a = k * 2.1
        m.tube([(math.cos(a) * .05, math.sin(a) * .05, .37), (math.cos(a) * .09, math.sin(a) * .09, .60 + .06 * k)], [.03, .022], TAKE, 6, .06, .4)
    for i in range(11):
        a, f = i * 2.4, R.uniform(.75, 1.1)
        o = V((math.cos(i * 2.1) * .08, math.sin(i * 2.1) * .08, .62))
        h = V((math.cos(a), math.sin(a), 0))
        up = .30 + .30 * ((i * 7) % 5) / 4
        P = [o + h * (.52 * f * t) + UP * (up * 1.5 * t - .62 * t * t) for t in (0, .25, .5, .75, 1)]
        m.tube(P, [.010, .009, .007, .005, .003], pal("5f8f3f", "8fb858"), 4, .02, a=.4)
        for j in range(1, 14):
            t = j / 14
            k = min(int(t * 4), 3)
            p = P[k].lerp(P[k + 1], t * 4 - k)
            d = (P[k + 1] - P[k]).normalized()
            s = d.cross(UP).normalized()
            for sd in (1, -1):
                L = .20 * math.sin(math.pi * (.15 + .80 * t)) + .04
                leaf(m, p, s * sd + d * .75 - UP * .35, UP, L, .042, HOSO, ramp(KARIKOMI, .30 + .2 * t), ramp(WAKABA, .45 + .35 * t), (UP + h * .3).normalized(), i / 11, .4 + .5 * t, .3, .25, .5)


def hachi_kare():
    """枯れかけ：枝に残った葉は1枚。ばんそうこうで止めてある"""
    m = Mesh("hachi_kare")
    pot(m, "b8643f")
    B = pal("5b4634", "7d6246", "a08460")
    m.tube([(0, 0, .38), (.03, 0, .62), (-.03, .02, .86), (.02, 0, 1.06)], [.024, .020, .015, .008], B, 6, .08)
    for z, a, l in ((.58, .4, .30), (.70, 2.7, .34), (.80, 4.6, .24), (.90, 1.4, .22), (.96, 5.6, .16)):
        e = V((math.cos(a) * l, math.sin(a) * l, z + l * .62))
        m.tube([(0, 0, z), V((e.x * .5, e.y * .5, z + l * .22)), e], [.012, .009, .004], B, 5, .08)
    e = V((math.cos(2.7) * .34, math.sin(2.7) * .34, .91))
    d, n = V((-.55, -.55, -.75)).normalized(), V((-.4, -.8, .45)).normalized()
    leaf(m, e, d, n, .26, .17, DAEN, hexa("8a9a3f"), hexa("d8b84a"), n, .3, 1.0, .25, .2, .3)
    c, x = e + d * .035, V((.7, -.55, .1)).normalized()
    y = n.cross(x).normalized()
    for r, w, col, up in ((.075, .022, "e9b48c", .016), (.024, .0225, "f7e6d2", .019)):
        o = c + n * up
        m.face([o - x * r - y * w, o + x * r - y * w, o + x * r + y * w, o - x * r + y * w], hexa(col), n, a=.3)
    for i, (x, y) in enumerate(((.13, -.08), (-.10, -.14), (.05, .15), (.34, -.22), (-.36, -.10))):                 # 落ち葉
        leaf(m, V((x, y, .392 if i < 3 else .006)), V((R.uniform(-1, 1), R.uniform(-1, 1), .05)), UP, .15, .10, DAEN, hexa("7d5a35"), hexa("b98a4a"), UP, 0, 0, .2, -.15, .2)


# ================================================================ 草（高さ 1）
KUSA = pal("3f6a30", "5f8f37", "94b548", "cfd87a")
KARE = pal("6f6a35", "9a8f48", "c6b266", "e6d69a")


def blades(m, n, cols, w=.075, lean=.42, r=.10, h=(.6, 1.0)):
    """先のとがった葉の束。外ほど低く、外へ倒れる"""
    for i in range(n):
        a, f = i * 2.4 + R.uniform(-.3, .3), (i + .5) / n
        e = V((math.cos(a), math.sin(a), 0))
        H = (h[1] + (h[0] - h[1]) * f) * R.uniform(.88, 1.08)
        le = lean * (.25 + f) * R.uniform(.7, 1.3) * H
        s = V((-e.y, e.x, 0)) * w * R.uniform(.8, 1.2)
        n0 = (UP * .75 + e * .7).normalized()
        k = R.uniform(-.10, .10)

        def at(t):
            return e * (r * f + le * t ** 1.7) + UP * (H * (t - .16 * f * t * t))
        c = [ramp(cols, .06 + .80 * t + k) for t in (0, .5, 1)]
        w1 = 1 - .5 ** 1.8
        m.face([at(0) - s, at(0) + s, at(.5) + s * w1, at(.5) - s * w1], [c[0], c[0], c[1], c[1]], n0, [(f, 0), (f, 0), (f, .5), (f, .5)], [0, 0, .5, .5])
        m.face([at(.5) - s * w1, at(.5) + s * w1, at(1)], [c[1], c[1], c[2]], n0, [(f, .5), (f, .5), (f, 1)], [.5, .5, 1.0])


def kusa():
    for k, cols in (("kusa", KUSA), ("kare", KARE)):
        blades(Mesh(k + "_a"), 9, cols)
        blades(Mesh(k + "_b"), 7, cols, .10, .75, .14, (.45, .85))
        blades(Mesh(k + "_c"), 13, cols, .055, .34, .16, (.5, 1.0))
    m = Mesh("tanpopo")                                               # たんぽぽ：低い葉と、花と綿毛
    blades(m, 8, KUSA, .13, 1.9, .06, (.30, .42))
    for x, y, h, wata in ((.05, -.08, .92, 0), (-.22, .10, .66, 0), (.24, .14, 1.05, 1)):
        m.tube([(x * .3, y * .3, 0), (x, y, h)], [.022, .016], pal("7fa04a", "b5c96a"), 4, .02, a=.6)
        if wata:
            m.ball((x, y, h + .11), .13, hexa("f1f0e6"), 2, .9)
        else:
            for lay, q in ((0, "f2b32a"), (1, "f9d04a")):
                flower(m, V((x, y, h + .03 * lay)), V((x * .5, y * .5 - .15, 1)), .17 - .05 * lay, hexa(q), hexa("e89a20"), 8, .9)
    m = Mesh("nekoja")                                                # ねこじゃらし：細い葉と、うなだれた穂
    blades(m, 8, KUSA, .05, .55, .10, (.4, .72))
    for i in range(4):
        a = i * 1.7 + .4
        e = V((math.cos(a), math.sin(a), 0))
        P = [e * .04, e * .10 + UP * .45, e * .17 + UP * .80]
        m.tube(P, [.014, .012, .010], KUSA, 4, .02, .6, a=.7)
        m.tube([P[2], P[2] + e * .06 + UP * .12, P[2] + e * .16 + UP * .18, P[2] + e * .27 + UP * .15], [.022, .046, .042, .010], pal("9aa04a", "c9c06a", "e6dc92"), 6, .15, .6, a=1.0)


# ================================================================ おまけ：映画のフィルムで編んだ鳥の巣
def su():
    m = Mesh("su")
    F = pal("2a2f3a", "3a4150", "4a5364")
    for i in range(26):                                               # 輪に巻いたフィルム
        a, z = R.random() * 6.28, R.uniform(-.05, .09)
        r = .155 + .5 * z + R.uniform(-.02, .02)
        l, tilt = R.uniform(.5, .95), R.uniform(-.05, .05)
        P = [V((math.cos(a + l * t) * r, math.sin(a + l * t) * r, z + tilt * (t - .5))) for t in (0, .33, .67, 1)]
        for p, q in zip(P, P[1:]):
            o = V((p.x, p.y, 0)).normalized()
            nn = (o + UP * .3).normalized()
            m.face([p, q, q + UP * .042, p + UP * .042], ramp(F, R.uniform(.1, .9)), nn)
            c, t = p.lerp(q, .5) + o * .004, (q - p).normalized() * .011
            for h in (.006, .031):
                m.face([c - t + UP * h, c + t + UP * h, c + t + UP * (h + .007), c - t + UP * (h + .007)], hexa("cfd3cc"), nn)
    m.face([V((math.cos(i * .785) * .14, math.sin(i * .785) * .14, -.02)) for i in range(8)], F[0], UP)
    P = [V((.13, -.13, .0)), V((.17, -.19, -.16)), V((.12, -.20, -.34)), V((.17, -.19, -.52)), V((.13, -.21, -.68))]  # たれたフィルム
    nn = V((.5, -.8, .2)).normalized()
    for i, (p, q) in enumerate(zip(P, P[1:])):
        s = V((.030, .012, 0))
        s.rotate(Matrix.Rotation(i * .5, 3, "Z"))
        m.face([p - s, p + s, q + s, q - s], F[1 + i % 2], nn, (.2, i / 4), i * .25)
        for f in (.2, .5, .8):
            c = p.lerp(q, f) + V((.004, -.006, 0))
            m.face([c - s * .55 + UP * .03, c + s * .55 + UP * .03, c + s * .55 - UP * .02, c - s * .55 - UP * .02], hexa("c98a4a"), nn, (.2, i / 4), i * .25)
    Y, O, K = hexa("f0b83a"), hexa("e07a2c"), hexa("1f2228")          # 小鳥：まるい体。サングラス（監督のまね）
    m.ball((0, 0, .12), .115, Y, 4, squash=(1, 1, .95))
    m.ball((0, -.025, .265), .088, hexa("f6c74c"), 4)
    m.face([V((-.026, -.10, .262)), V((.026, -.10, .262)), V((0, -.165, .250))], O, V((0, -.4, 1)).normalized())
    m.face([V((-.026, -.10, .250)), V((.026, -.10, .250)), V((0, -.150, .238))], O * .8, V((0, -.6, -1)).normalized())
    for s in (-1, 1):
        c = V((.040 * s, -.112, .290))
        m.face([c + V((.032 * math.cos(i * 1.047), .014 if s * math.cos(i * 1.047) > .4 else 0, .024 * math.sin(i * 1.047))) for i in range(6)], K, V((s * .2, -1, .2)).normalized())
        m.tube([(.068 * s, -.095, .295), (.088 * s, -.01, .29)], .006, [K, K * 1.4], 4, .0)
        leaf(m, V((.10 * s, .02, .15)), V((.25 * s, .9, -.25)), V((s, 0, .3)), .15, .11, DAEN, Y * .85, Y * .7, V((s, 0, .3)).normalized(), 0, 0, .1, .1, .2)
    for i in range(3):
        leaf(m, V((.012 * (i - 1), -.01, .345)), V((.3 * (i - 1), .35, 1)), V((0, -1, .3)), .07, .03, HOSO, Y, O, UP, 0, 0)


for i, fn in enumerate((ki_a, ki_b, ki_c, ki_icho, ki_matsu, ki_sugi, ki_himitsu, shige_a, shige_b, shige_c, ue_hana, ue_naga, ue_kaiju, ike_arch, hachi_gomu, hachi_ken, hachi_monstera, hachi_yashi, hachi_kare, kusa, su)):
    R.seed(100 + i)
    fn()

bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("midori")
tot = 0
for m in MODELS:
    me = bpy.data.meshes.new(m.name)
    me.from_pydata(m.v, [], m.f)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    li = [0] * len(me.loops)
    me.loops.foreach_get("vertex_index", li)
    uv = me.uv_layers.new(name="UVMap")
    uv.data.foreach_set("uv", [q for i in li for q in (m.u[i][0], 1 - m.u[i][1])])       # glTF は縦が逆：ゲームでは UV.y が葉の先で 1
    col = me.color_attributes.new("iro", "FLOAT_COLOR", "CORNER")
    col.data.foreach_set("color", [max(0.0, min(1.0, q)) for i in li for q in m.c[i]])
    me.color_attributes.active_color = col
    me.color_attributes.render_color_index = me.color_attributes.active_color_index
    me.materials.append(mat)
    me.normals_split_custom_set([m.n[i][:] for i in li])
    o = bpy.data.objects.new(m.name, me)
    bpy.context.scene.collection.objects.link(o)
    z = [v.z for v in m.v]
    x = [max(abs(v.x), abs(v.y)) for v in m.v]
    tot += len(m.f)
    print("%-15s 三角形 %5d 頂点 %5d 高さ %.2f〜%.2f 横 %.2f" % (m.name, len(m.f), len(m.v), min(z), max(z), max(x)))
bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "midori.glb"), export_format="GLB", export_yup=True, export_apply=False, export_vertex_color="ACTIVE", export_normals=True, export_tangents=False)
print("SAVED 全部で", tot, "%.0f KB" % (os.path.getsize(os.path.join(HERE, "midori.glb")) / 1024))
