"""形の道具。単位は m、+Z が上、-Y が正面、床は z = 0。どの関数も Blender の物を1つ返す。
足りない形は、自分のフォルダの中で bmesh を使って自分で足してよい。"""
import math, os
import bmesh, bpy
from mathutils import Euler, Matrix, Vector as V

MATS = {}


def start():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()


def mat(name, hexa, rough=.75, metal=0.0, emit=0.0):
    """色を1つ決める。hexa は "#RRGGBB"（見える色）。同じ名前は同じ物を返す。"""
    if name in MATS:
        return MATS[name]
    c = [int(hexa.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c] + [1]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(q for q in m.node_tree.nodes if q.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = c
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = c
        b.inputs["Emission Strength"].default_value = emit
    m.diffuse_color = c
    MATS[name] = m
    return m


def obj(bm, m, name="part", loc=(0, 0, 0), rot=(0, 0, 0)):
    """bmesh を物にする。rot は度。"""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.transform(Matrix.Translation(V(loc)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4())
    return o


def box(c, size, m, bevel=.008, rot=(0, 0, 0), taper=(1, 1), name="box"):
    """箱。c 真ん中、size 幅・奥行・高さ、bevel 角の面取り（1段）、taper 上の面の縮み。"""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        k = taper if v.co.z > 0 else (1, 1)
        v.co = V((v.co.x * size[0] * k[0], v.co.y * size[1] * k[1], v.co.z * size[2]))
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * .45), segments=1, affect="EDGES", profile=.5)
    return obj(bm, m, name, c, rot)


def loft(rings, m, cap=True, loc=(0, 0, 0), rot=(0, 0, 0), name="loft"):
    """同じ点数の輪（点の並び）を順につないだ筒。体・首・ボディなど、太さと曲がりが変わる形に。"""
    bm = bmesh.new()
    rs = [[bm.verts.new(p) for p in r] for r in rings]
    n = len(rs[0])
    for a, b in zip(rs, rs[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    if cap:
        bm.faces.new(rs[0])
        bm.faces.new(rs[-1])
    return obj(bm, m, name, loc, rot)


def lathe(prof, m, n=12, loc=(0, 0, 0), rot=(0, 0, 0), cap=True, name="lathe"):
    """回して作る形。prof は (半径, 高さ) を下から上へ。半径 0 にはしない（小さい値にする）。"""
    return loft([[(r * math.cos(2 * math.pi * (i + .5) / n), r * math.sin(2 * math.pi * (i + .5) / n), z) for i in range(n)] for r, z in prof], m, cap, loc, rot, name)


def ball(c, r, m, sub=2, squash=(1, 1, 1), rot=(0, 0, 0), name="ball"):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    for v in bm.verts:
        v.co = V(a * b for a, b in zip(v.co, squash))
    return obj(bm, m, name, c, rot)


def curve(pts, k=6):
    """通る点を、なめらかにつなぐ（1区間を k 個に割る）。"""
    p = [V(q) for q in pts]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for j in range(k):
            t = j / k
            out.append(.5 * ((2 * p[i]) + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return out + [p[-2]]


def tube(pts, r, m, n=8, name="tube"):
    """点の並びに沿う管。r は数、または点ごとの太さの並び。"""
    p = [V(q) for q in pts]
    rr = r if isinstance(r, (list, tuple)) else [r] * len(p)
    t = [(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized() for i in range(len(p))]
    u = t[0].orthogonal().normalized()
    rings = []
    for i, q in enumerate(p):
        u = (u - t[i] * u.dot(t[i])).normalized()
        w = t[i].cross(u)
        rings.append([q + (u * math.cos(2 * math.pi * j / n) + w * math.sin(2 * math.pi * j / n)) * rr[i] for j in range(n)])
    return loft(rings, m, name=name)


def prism(poly, depth, m, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, name="prism"):
    """平らな形（(x, z) の並び。へこんでいてよい）を、奥行 depth だけ厚くした板。真ん中が y = 0。"""
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new((x, -depth / 2, z)) for x, z in poly])
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, vec=(0, depth, 0), verts=[g for g in r["geom"] if isinstance(g, bmesh.types.BMVert)])
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect="EDGES", profile=.5)
    return obj(bm, m, name, loc, rot)


def cut(host, *tools, op="DIFFERENCE", keep=False):
    """host から tools を彫る（切り口は tools の色になる）。op="UNION" で1つにつなぐ。"""
    for t in tools:
        k = host.modifiers.new("b", "BOOLEAN")
        k.operation, k.object, k.solver, k.material_mode = op, t, "EXACT", "TRANSFER"
        bpy.context.view_layer.update()
        me = bpy.data.meshes.new_from_object(host.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        host.modifiers.clear()
        host.data = me
        if not keep:
            bpy.data.objects.remove(t)
    return host


def move(o, loc=(0, 0, 0), rot=(0, 0, 0), about=(0, 0, 0), scale=(1, 1, 1)):
    """作った物を、about を中心に回して・伸ばして・動かす。"""
    c = V(about)
    o.data.transform(Matrix.Translation(V(loc) + c) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4() @ Matrix.Diagonal((*scale, 1)) @ Matrix.Translation(-c))
    if scale[0] * scale[1] * scale[2] < 0:
        o.data.flip_normals()
    return o


def copy(o, **kw):
    q = o.copy()
    q.data = o.data.copy()
    bpy.context.scene.collection.objects.link(q)
    return move(q, **kw) if kw else q


def paint(o, m, test):
    """面ごとに色を変える。test(真ん中, 向き) が真の面だけ m の色にする。"""
    if m.name not in [q.name for q in o.data.materials]:
        o.data.materials.append(m)
    i = [q.name for q in o.data.materials].index(m.name)
    for p in o.data.polygons:
        if test(p.center, p.normal):
            p.material_index = i
    return o


def soft(o, angle=35):
    """angle 度より浅い角を、なめらかに見せる（丸い物だけ。ふつうは角を立てたまま）。"""
    o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    o.data.set_sharp_from_angle(angle=math.radians(angle))
    return o


def fuda(a, z, side="mae"):
    """処理券（ゲームが貼る 13 × 8.5 cm の札）を貼る場所。save の直前に1回だけ呼ぶ。
    side は貼る面の向き："mae" 正面・"ushiro" 後ろ（a = x）、"migi" +X 側・"hidari" -X 側（a = y）。その高さ z で、外から当たった面に付く。"""
    d = {"mae": V((0, 1, 0)), "ushiro": V((0, -1, 0)), "migi": V((-1, 0, 0)), "hidari": V((1, 0, 0))}[side]
    p = (V((a, 0, z)) if d.x == 0 else V((0, a, z))) - d * 5
    bpy.context.view_layer.update()
    ok, at, n, _, o, _ = bpy.context.scene.ray_cast(bpy.context.evaluated_depsgraph_get(), p, d)
    assert ok, "札：そこには面が無い"
    if n.dot(d) > 0:
        n = -n
    x = V((0, 0, 1)).cross(n).normalized()
    e = bpy.data.objects.new("DisposalTicketAnchor", None)
    e.matrix_world = Matrix.Translation(at) @ Matrix((x, -n, n.cross(x))).transposed().to_4x4()
    e.empty_display_size = .1
    bpy.context.scene.collection.objects.link(e)
    print("札", o.name, [round(q, 3) for q in at], "向き", [round(q, 2) for q in n])
    return e


def save(folder, name, wake=()):
    """部品のままの .blend と、ゲーム用の .glb（Y が上、正面 +Z）を出す。
    ふつうは全部を1つにまとめる。wake=("akari",) と書くと、名前が "akari" で始まる部品だけは、別の1つ（名前は akari）にまとめる。"""
    folder = os.path.abspath(folder)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(folder, name + ".blend"), check_existing=False)
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    groups = {k: [o for o in obs if o.name.startswith(k)] for k in wake}
    groups[name] = [o for o in obs if not o.name.startswith(tuple(wake))] if wake else obs
    for k, g in groups.items():
        assert g, "部品が無い：" + k
        bpy.ops.object.select_all(action="DESELECT")
        for o in g:
            o.select_set(True)
        bpy.context.view_layer.objects.active = g[0]
        if len(g) > 1:
            bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = o.data.name = k
        bpy.ops.object.material_slot_remove_unused()
        o.data.calc_loop_triangles()
        print("SAVED", k, "三角形", len(o.data.loop_triangles), "色", len(o.data.materials))
    bpy.ops.export_scene.gltf(filepath=os.path.join(folder, name + ".glb"), export_format="GLB", export_yup=True, export_apply=True)
