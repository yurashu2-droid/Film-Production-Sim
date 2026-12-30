"""絵を撮る。

    python dougu/bl.py dougu/look.py <名前.blend> <出力.png> <1枚の大きさpx> <見方> [<見方> ...]

見方： az,el[,zoom[,cx,cy,cz]]
  az 0=正面（-Y 側から）、90=+X 側から、180=うしろ。 el=見下ろす角度。
  zoom=1 で全体がちょうど入る（2 なら倍に寄る）。 cx,cy,cz=見る真ん中（m）
  me:x,y,tx,ty,tz 遊ぶ人の目。(x, y) に立った人が（目の高さ 1.55 m）、点 (tx, ty, tz) を見る。広い画角。ゲームでの見え方
  me:x,y,tx,ty,tz,z 目の高さを z にする（台の上に立った時など）
環境変数： COLS=2 横に並べる数、 HITO=x,y その場所にキャラクター（背丈 1.7 m）を立たせる（HITO=1 なら左どなり）、
           HIDE=roof_,nedan_ 名前がこれで始まる部品を隠して撮る（屋根を外して中を見る時など）、 MAE=<glb> 今ゲームにある物を右に並べる
"""
import math, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector as V

HERE = os.path.dirname(os.path.abspath(__file__))
a = sys.argv[sys.argv.index("--") + 1:]
blend, out, size, shots = os.path.abspath(a[0]), os.path.abspath(a[1]), int(a[2]), a[3:]
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
own = [o for o in sc.objects if o.type == "MESH"]
for o in own:
    if os.environ.get("HIDE") and o.name.startswith(tuple(os.environ["HIDE"].split(","))):
        o.hide_render = True


def bounds(obs):
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    p = []
    for o in obs:
        e = o.evaluated_get(dg)
        me = e.to_mesh()
        if len(me.vertices):
            c = np.empty(len(me.vertices) * 3)
            me.vertices.foreach_get("co", c)
            w = np.array(o.matrix_world)
            p.append(c.reshape(-1, 3) @ w[:3, :3].T + w[:3, 3])
        e.to_mesh_clear()
    p = np.concatenate(p)
    return V(p.min(0)), V(p.max(0))


def bring(path):
    before = set(sc.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in sc.objects if o not in before]
    for o in new:
        if o.name.startswith("Icosphere"):
            o.hide_render = True
    root = bpy.data.objects.new("root", None)
    sc.collection.objects.link(root)
    for o in new:
        if o.parent is None:
            o.parent = root
    return root, [o for o in new if o.type == "MESH" and not o.name.startswith("Icosphere")]


lo, hi = bounds(own)
l0, h0 = lo.copy(), hi.copy()
if os.environ.get("MAE"):
    root, ms = bring(os.path.abspath(os.environ["MAE"]))
    a0, a1 = bounds(ms)
    k = max(h0 - l0) / max(a1 - a0)
    root.scale = (k, k, k)
    root.location = (h0.x + .15 - a0.x * k, 0, -a0.z * k)
    hi.x = h0.x + .15 + (a1.x - a0.x) * k
if os.environ.get("HITO"):
    root, ms = bring(os.path.join(HERE, "..", "..", "..", "godot", "assets", "cast", "cast01_game.glb"))
    root.scale = (.62, .62, .62)                                    # ゲームの中の大きさ（背丈およそ 1.7 m）
    a0, a1 = bounds(ms)
    if "," in os.environ["HITO"]:
        root.location = (*[float(q) for q in os.environ["HITO"].split(",")[:2]], 0)
    else:
        root.location.x = lo.x - .15 - a1.x
        lo.x -= .15 + a1.x - a0.x
    hi.z = max(hi.z, a1.z)

fl = bpy.data.meshes.new("floor")
fl.from_pydata([(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [], [(0, 1, 2, 3)])
fo = bpy.data.objects.new("floor", fl)
m = bpy.data.materials.new("floor")
m.use_nodes = True
b = next(q for q in m.node_tree.nodes if q.type == "BSDF_PRINCIPLED")
b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value = (.30, .30, .28, 1), 1
fl.materials.append(m)
sc.collection.objects.link(fo)
sc.render.engine = "BLENDER_EEVEE_NEXT"
sc.eevee.taa_render_samples = 24
sc.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .72, .85, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = .55
suns = []
for d, e, c in (((-.46, -.56, .69), 2.6, (1, .95, .88)), ((.75, .45, .35), .9, (.85, .92, 1))):
    s = bpy.data.lights.new("sun", "SUN")
    s.energy, s.color, s.angle = e, c, .06
    o = bpy.data.objects.new("sun", s)
    sc.collection.objects.link(o)
    suns.append((o, V(d)))
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.clip_end = 200
mid = (lo + hi) / 2
TMP = os.path.join(bpy.app.tempdir, "v.png")


def basis(az, el):
    q, e = math.radians(az), math.radians(el)
    d = V((math.sin(q) * math.cos(e), -math.cos(q) * math.cos(e), math.sin(e)))
    r = V((math.cos(q), math.sin(q), 0))
    return q, d, r, d.cross(r)


def shot(az, el, c, span, far=None):
    q, d, r, u = basis(az, el)
    mt = Matrix((r, u, d)).transposed().to_4x4()
    mt.translation = V(c) + d * (far or 40)
    cam.matrix_world = mt
    cam.data.type = "PERSP" if far else "ORTHO"
    cam.data.ortho_scale = span
    cam.data.angle = math.radians(60)
    for o, v in suns:
        o.rotation_euler = (Matrix.Rotation(q, 3, "Z") @ v).to_track_quat("Z", "Y").to_euler()
    fo.hide_render = el < 1
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.render.filepath = TMP
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(TMP, check_existing=False)
    bf = np.empty(size * size * 4, np.float32)
    im.pixels.foreach_get(bf)
    bpy.data.images.remove(im)
    return bf.reshape(size, size, 4)[::-1].copy()


def fit(az, el):
    _, d, r, u = basis(az, el)
    t = 0
    for i in range(8):
        p = V((lo.x if i & 1 else hi.x, lo.y if i & 2 else hi.y, lo.z if i & 4 else hi.z)) - mid
        t = max(t, abs(p.dot(r)), abs(p.dot(u)))
    return t * 2 * 1.08


def me(p):
    e, t = V((p[0], p[1], p[5] if len(p) > 5 else 1.55)), V(p[2:5])
    d = (e - t).normalized()
    r = V((0, 0, 1)).cross(d).normalized()
    mt = Matrix((r, d.cross(r), d)).transposed().to_4x4()
    mt.translation = e
    cam.matrix_world = mt
    cam.data.type, cam.data.angle, cam.data.clip_start = "PERSP", math.radians(78), .05
    q = math.atan2(d.x, -d.y)
    for o, v in suns:
        o.rotation_euler = (Matrix.Rotation(-.6, 3, "Z") @ v).to_track_quat("Z", "Y").to_euler()
    fo.hide_render = False
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.render.filepath = TMP
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(TMP, check_existing=False)
    bf = np.empty(size * size * 4, np.float32)
    im.pixels.foreach_get(bf)
    bpy.data.images.remove(im)
    return bf.reshape(size, size, 4)[::-1].copy()


ts = []
for s in shots:
    if s.startswith("me:"):
        ts.append(me([float(x) for x in s[3:].split(",")]))
        continue
    if s == "hito":
        c = (l0 + h0) / 2
        el = math.degrees(math.asin(max(-.5, min(.9, (1.5 - c.z) / 2.5))))
        ts.append(shot(-28, el, c, 1, 2.5))
        continue
    p = [float(x) for x in s.split(",")]
    c = V(p[3:6]) if len(p) >= 6 else mid
    ts.append(shot(p[0], p[1], c, fit(p[0], p[1]) / (p[2] if len(p) > 2 else 1)))
cols = int(os.environ.get("COLS", min(len(ts), 3)))
while len(ts) % cols:
    ts.append(np.ones_like(ts[0]))
g = np.concatenate([np.concatenate(ts[k:k + cols], 1) for k in range(0, len(ts), cols)], 0)
im = bpy.data.images.new("o", g.shape[1], g.shape[0], alpha=True)
im.pixels.foreach_set(np.ascontiguousarray(g[::-1]).astype(np.float32).ravel())
im.filepath_raw, im.file_format = out, "PNG"
im.save()
print("PICTURE", out, "%dx%d" % (g.shape[1], g.shape[0]))
