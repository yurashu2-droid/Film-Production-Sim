"""できた .glb に、影の濃淡（くぼみ・重なり・地面ぎわの暗さ）を1枚の絵にして焼く。
    python dougu/bl.py dougu/yaku.py <元.glb> <出す.glb> <出す_kage.png> [絵の大きさ 2048] [影の届く距離 m 1.4] [床を置くか 1/0]
出す.glb は形と色が同じで、UV が付くだけ。絵は map_parts.gd が全部の色に掛ける。"""
import os, sys, time
import bpy
a = sys.argv[sys.argv.index("--") + 1:]
src, dst, png = map(os.path.abspath, a[:3])
size = int(a[3]) if len(a) > 3 else 2048
dist = float(a[4]) if len(a) > 4 else 1.4
floor = (a[5] if len(a) > 5 else "1") == "1"
t = time.time()
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
glass = [o for o in obs if o.name.startswith(("akari", "garasu"))]
obs = [o for o in obs if o not in glass]
# 倉庫の高い窓だけ、光る色を別の材質 mado に分ける（電球と同じ色で作ってあるため。夜は暗くする）
if "souko_kabe" in src:
    for o in obs:
        for i, sl in enumerate(list(o.material_slots)):
            b = sl.material and sl.material.use_nodes and next((q for q in sl.material.node_tree.nodes if q.type == "BSDF_PRINCIPLED"), None)
            if not b or b.inputs["Emission Strength"].default_value <= 0:
                continue
            m = sl.material.copy()
            m.name = "mado"
            o.data.materials.append(m)
            n = 0
            for p in o.data.polygons:
                c = o.matrix_world @ p.center
                if p.material_index == i and c.z > 4.3 and (abs(c.x) > 16.4 or abs(c.y) > 11.4):
                    p.material_index = len(o.data.materials) - 1
                    n += 1
            print("窓", sl.material.name, n)
for o in obs:
    while o.data.uv_layers:
        o.data.uv_layers.remove(o.data.uv_layers[0])
    o.data.uv_layers.new(name="kage")
bpy.ops.object.select_all(action="DESELECT")
for o in obs:
    o.select_set(True)
bpy.context.view_layer.objects.active = obs[0]
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.0012, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
bpy.ops.object.mode_set(mode="OBJECT")
print("UV %.0f 秒" % (time.time() - t))
img = bpy.data.images.new("kage", size, size, alpha=False, float_buffer=False)
img.colorspace_settings.name = "Non-Color"
img.generated_color = (1, 1, 1, 1)
for m in {s.material for o in obs for s in o.material_slots if s.material}:
    m.use_nodes = True
    n = m.node_tree.nodes.new("ShaderNodeTexImage")
    n.image = img
    m.node_tree.nodes.active = n
extra = []
if floor:
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -0.004))
    extra.append(bpy.context.object)
for g in glass:
    g.hide_render = True
s = bpy.context.scene
s.render.engine = "CYCLES"
try:
    p = bpy.context.preferences.addons["cycles"].preferences
    p.compute_device_type = "OPTIX"
    p.get_devices()
    for d in p.devices:
        d.use = True
    s.cycles.device = "GPU"
except Exception as e:
    print("GPU なし", e)
s.cycles.samples = 64
s.world = s.world or bpy.data.worlds.new("w")
s.world.light_settings.distance = dist
s.render.bake.margin = 6
s.render.bake.use_clear = False
bpy.ops.object.select_all(action="DESELECT")
for o in obs:
    o.select_set(True)
bpy.context.view_layer.objects.active = obs[0]
bpy.ops.object.bake(type="AO")
img.filepath_raw = png
img.file_format = "PNG"
s.render.image_settings.color_mode = "BW"
img.save()
for e in extra:
    bpy.data.objects.remove(e)
# 色を頂点へ写して、材質を1つ（nuri）にまとめる：描く回数が、色の数でなく1回で済む。
#   残す物：光る色、mado、kabe・obi（街の建物の、ゲームで塗り替える色）
#   頂点の色は sRGB のまま入れる（暗い色がつぶれないように。place_paint.gdshader で戻す）。A は粗さ（0.5 より下は金属）
def srgb(v):
    return 12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055
nuri = bpy.data.materials.new("nuri")
for o in obs:
    me = o.data
    look, keep = [], []
    for sl in o.material_slots:
        m = sl.material
        b = m and m.use_nodes and next((q for q in m.node_tree.nodes if q.type == "BSDF_PRINCIPLED"), None)
        v = lambda k: b.inputs[k].default_value
        c = [srgb(max(0.0, min(1.0, q))) for q in v("Base Color")[:3]] if b else [0.8] * 3
        r = max(0.0, min(0.98, v("Roughness"))) if b else 0.8
        look.append((*c, r * 0.5 if b and v("Metallic") > 0.5 else 0.5 + r * 0.5))
        glow = b and v("Emission Strength") > 0 and max(v("Emission Color")[:3]) > 0
        keep.append(bool(glow) or m.name.split(".")[0] in ("mado", "kabe", "obi"))
    old = [sl.material for sl in o.material_slots]
    at = [p.material_index for p in me.polygons]
    col = me.color_attributes.new("iro", "FLOAT_COLOR", "CORNER")
    flat = [0.0] * (4 * len(me.loops))
    for p in me.polygons:
        for li in p.loop_indices:
            flat[li * 4:li * 4 + 4] = look[at[p.index]]
    col.data.foreach_set("color", flat)
    me.color_attributes.active_color = col
    me.color_attributes.render_color_index = me.color_attributes.active_color_index
    mats = [nuri] + [m for m, k in zip(old, keep) if k]
    to = {i: (mats.index(old[i]) if keep[i] else 0) for i in range(len(old))}
    me.materials.clear()
    for m in mats:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", [to[i] for i in at])
    me.update()
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_yup=True, export_apply=False, export_image_format="NONE", export_vertex_color="ACTIVE")
print("YAKI %s %d px %.0f 秒" % (dst, size, time.time() - t))
