"""粗大ごみ4つで共通の小道具（4つのフォルダに同じ物を置いてある）。"""
import os, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dougu"))
from kit import *                                                     # noqa: F401,F403
import math
import bmesh
from mathutils import Vector as V


def sheet(f, nu, nv, th, col, name="sheet"):
    """布・紙。f(u, v) が点（u, v は 0〜1）、th は厚み（数か th(u, v)）、col(i, j) がますの色。裏も閉じる。"""
    e = 1e-3
    t = th if callable(th) else (lambda u, v: th)
    A, B = {}, {}
    bm = bmesh.new()
    for j in range(nv + 1):
        for i in range(nu + 1):
            u, v = i / nu, j / nv
            p = V(f(u, v))
            du = V(f(min(u + e, 1), v)) - V(f(max(u - e, 0), v))
            dv = V(f(u, min(v + e, 1))) - V(f(u, max(v - e, 0)))
            n = du.cross(dv).normalized() * t(u, v) / 2
            A[i, j], B[i, j] = bm.verts.new(p + n), bm.verts.new(p - n)
    ms, F = [], []

    def add(vs, m):
        if m not in ms:
            ms.append(m)
        q = bm.faces.new(vs)
        q.material_index = ms.index(m)
    for j in range(nv):
        for i in range(nu):
            m = col(i, j)
            add((A[i, j], A[i + 1, j], A[i + 1, j + 1], A[i, j + 1]), m)
            add((B[i, j + 1], B[i + 1, j + 1], B[i + 1, j], B[i, j]), m)
    for j in range(nv):
        add((A[0, j], A[0, j + 1], B[0, j + 1], B[0, j]), col(0, j))
        add((B[nu, j], B[nu, j + 1], A[nu, j + 1], A[nu, j]), col(nu - 1, j))
    for i in range(nu):
        add((B[i, 0], B[i + 1, 0], A[i + 1, 0], A[i, 0]), col(i, 0))
        add((A[i, nv], A[i + 1, nv], B[i + 1, nv], B[i, nv]), col(i, nv - 1))
    o = obj(bm, ms[0], name)
    for m in ms[1:]:
        o.data.materials.append(m)
    return o


def ticket(c, n=(0, -1, 0), roll=0.0, bow=.0):
    """処理券 0.17 × 0.11。黄色い紙に赤い帯。c 真ん中、n 外の向き、roll 度。下の角が少しめくれている。"""
    Y, R = mat("fuda_ki", "#F6C62C"), mat("fuda_aka", "#D23B2F")
    n = V(n).normalized()
    x = V((0, 0, 1)).cross(n).normalized()
    z = n.cross(x)
    a = math.radians(roll)
    x, z = x * math.cos(a) + z * math.sin(a), z * math.cos(a) - x * math.sin(a)
    vs = (0, .5, .78, 1)

    def f(u, v):
        k = v * 3
        i = min(int(k), 2)
        w = vs[i] + (vs[i + 1] - vs[i]) * (k - i)
        lift = max(0, u + (1 - w) - 1.15) ** 1.4 * .055
        return V(c) + x * (u - .5) * .17 + z * (w - .5) * .11 + n * (.002 + lift - bow * (2 * u - 1) ** 2)
    return sheet(f, 5, 3, .004, lambda i, j: R if j == 1 else Y, "fuda")


def helix(p, q, r, turns, w, m, seg=8, n=4, r2=None, name="bane"):
    """点 p から q へのびるばね。"""
    p, q = V(p), V(q)
    d = (q - p).normalized()
    a = d.orthogonal().normalized()
    b = d.cross(a)
    k = int(turns * seg)
    r2 = r if r2 is None else r2
    return tube([p.lerp(q, i / k) + (a * math.cos(2 * math.pi * i / seg) + b * math.sin(2 * math.pi * i / seg)) * (r + (r2 - r) * i / k) for i in range(k + 1)], w, m, n, name)
