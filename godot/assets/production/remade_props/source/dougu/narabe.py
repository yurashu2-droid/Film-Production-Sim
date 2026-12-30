"""GLB をいくつも、ゲームの大きさにそろえて、ます目に並べた .blend を作る（候補を選ぶ・今の物を見せる用）。
    python dougu/bl.py dougu/narabe.py <出力.blend> <列の数> <ますの幅m> <名前:大きさ> ...     名前は scrap の GLB（.glb なし）か、GLB への道"""
import bpy, os, sys
from mathutils import Vector as V
S = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "scrap")
a = sys.argv[sys.argv.index("--") + 1:]
cols, w = int(a[1]), float(a[2])
bpy.ops.wm.read_factory_settings(use_empty=True)
for i, it in enumerate(a[3:]):
    f, s = it.rsplit(":", 1)
    b = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f if f.endswith(".glb") else os.path.abspath(os.path.join(S, f + ".glb")))
    ms = [o for o in bpy.data.objects if o not in b and o.type == "MESH"]
    p = [o.matrix_world @ v.co for o in ms for v in o.data.vertices]
    lo, hi = V(min(q[j] for q in p) for j in range(3)), V(max(q[j] for q in p) for j in range(3))
    k = float(s) / max(hi - lo)
    d = (hi - lo) * k
    print("OOKISA", os.path.basename(f), "幅 %.2f 奥行 %.2f 高さ %.2f" % tuple(d), "三角形", sum(len(q.vertices) - 2 for o in ms for q in o.data.polygons))
    r = bpy.data.objects.new("r", None)
    bpy.context.scene.collection.objects.link(r)
    for o in bpy.data.objects:
        if o not in b and o is not r and o.parent is None:
            o.parent = r
    r.scale = (k, k, k)
    c = (lo + hi) / 2 * k
    r.location = (i % cols * w - c.x, i // cols * -w * 1.5 - c.y, -lo.z * k)
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(a[0]))
