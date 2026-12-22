"""数の確かめ： python dougu/bl.py dougu/check.py <名前.blend>
三角形・色の数、大きさ、床との関係、宙に浮いた部品（どこにも触れていない部品）、穴の空いた形。"""
import os, sys
import bmesh, bpy
import numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

bpy.ops.wm.open_mainfile(filepath=os.path.abspath(sys.argv[sys.argv.index("--") + 1]))
parts, tris, mats, holes = [], 0, set(), []
for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.transform(o.matrix_world)
    mats |= {m.name for m in o.data.materials if m}
    left = set(bm.faces)
    n_open = sum(1 for e in bm.edges if not e.is_manifold)
    if n_open:
        holes.append("%s(%d)" % (o.name, n_open))
    while left:
        st, isl = [left.pop()], []
        while st:
            f = st.pop()
            isl.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g in left:
                        left.remove(g)
                        st.append(g)
        vs = list({v for f in isl for v in f.verts})
        ix = {v: i for i, v in enumerate(vs)}
        co = [v.co.copy() for v in vs]
        tris += sum(len(f.verts) - 2 for f in isl)
        a = np.array(co)
        parts.append((o.name, a.min(0), a.max(0), BVHTree.FromPolygons(co, [[ix[v] for v in f.verts] for f in isl]), co))
    bm.free()
GAP = .0015
root = list(range(len(parts)))


def find(i):
    while root[i] != i:
        root[i] = root[root[i]]
        i = root[i]
    return i


def near(p, q):
    if (p[1] > q[2] + GAP).any() or (q[1] > p[2] + GAP).any():
        return False
    if p[3].overlap(q[3]):
        return True
    for x, y in ((p, q), (q, p)):
        for c in x[4]:
            h = y[3].find_nearest(c, GAP)
            if h[0] is not None:
                return True
            h = y[3].ray_cast(c, V((0.0137, .0071, 1)))          # 中に埋まっている物も、付いている物とみなす
            if h[0] is not None and h[1].dot(V((0.0137, .0071, 1))) > 0:
                return True
            break
    return False


for i in range(len(parts)):
    for j in range(i):
        if find(i) != find(j) and near(parts[i], parts[j]):
            root[find(i)] = find(j)
ground = {find(i) for i, p in enumerate(parts) if p[1][2] < .004}
loose = [p for i, p in enumerate(parts) if find(i) not in ground]
lo, hi = np.min([p[1] for p in parts], 0), np.max([p[2] for p in parts], 0)
print("三角形 %d  色 %d  部品 %d  大きさ(m) 幅 %.3f 奥行 %.3f 高さ %.3f  真ん中 x %.3f y %.3f  一番低い点 %.4f" % (tris, len(mats), len(parts), *(hi - lo), *((lo + hi) / 2)[:2], lo[2]))
print("宙に浮いた部品", len(loose), ["%s @(%.2f %.2f %.2f)" % (p[0], *((p[1] + p[2]) / 2)) for p in loose[:15]])
print("床に別々に立っているかたまり", len(ground))
print("穴の空いた形", holes[:15] or "なし")
