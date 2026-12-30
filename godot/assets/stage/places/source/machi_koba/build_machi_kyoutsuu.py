"""machi_koba・machi_renga・machi_danchi で使う共通の道具（単独では動かさない）。
壁の面は F（正面 -Y）B（裏 +Y）L（左 -X）R（右 +X）。u は面にそった横（F・B は x、L・R は y）、o は建物のまん中から外への距離。"""
import math, os, random, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dougu"))
from kit import *                                                     # noqa: E402,F403
import bmesh, bpy
from mathutils import Vector as V

C, NOW = {}, {}
COL = dict(mado_kurai="#2F4766", shiro="#EDE9DC", kuro="#3B4047", tile="#565F6B", ki="#9A6F49", aka="#C4665A", hai="#A7ADAC", ao="#6F93AE",
           midori="#5E9A62", kiiro="#E0B04A", uma="#CFA06A", renga_ko="#8E5445")


def hajime(kabe, obi, names):
    start()
    C["kabe"], C["obi"] = mat("kabe", kabe, .85), mat("obi", obi, .8)
    for n in names.split():
        C[n] = mat(n, "#FFD98A", emit=1.2) if n == "hi" else mat(n, COL[n], .25 if n == "mado_kurai" else .75)


def at(f, u, o, z):
    return V({"F": (u, -o, z), "B": (u, o, z), "L": (-o, u, z), "R": (o, u, z)}[f])


def B(x0, x1, y0, y1, z0, z1, c, bev=0, name="b"):
    return box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), z1 - z0), C[c], bev, name=name)


def W(f, u0, u1, o0, o1, z0, z1, c, bev=0):
    """面 f に付ける箱"""
    a, b = at(f, u0, o0, z0), at(f, u1, o1, z1)
    return B(min(a.x, b.x), max(a.x, b.x), min(a.y, b.y), max(a.y, b.y), z0, z1, c, bev)


def PO(f, pts, o0, o1, c, holes=None):
    """面 f に付ける平らな形。pts=(u,z)"""
    bm = bmesh.new()
    r0, r1 = [bm.verts.new(at(f, u, o0, z)) for u, z in pts], [bm.verts.new(at(f, u, o1, z)) for u, z in pts]
    bm.faces.new(r0)
    bm.faces.new(r1)
    n = len(pts)
    for i in range(n):
        bm.faces.new((r0[i], r0[(i + 1) % n], r1[(i + 1) % n], r1[i]))
    return obj(bm, C[c] if isinstance(c, str) else c, "po")


def RG(f, inn, out, o0, o1, c, closed=True):
    """輪（枠）。inn と out は同じ数の (u,z)。closed=False なら端の開いた弧"""
    bm = bmesh.new()
    q = [[bm.verts.new(at(f, u, o, z)) for u, z in p] for p, o in ((inn, o0), (inn, o1), (out, o1), (out, o0))]
    n = len(inn)
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        for a in range(4):
            b = (a + 1) % 4
            bm.faces.new((q[a][i], q[a][j], q[b][j], q[b][i]))
    if not closed:
        bm.faces.new([a[0] for a in q])
        bm.faces.new([a[-1] for a in q])
    return obj(bm, C[c], "ring")


def rect(u0, u1, z0, z1, g=0):
    return [(u0 - g, z0 - g), (u1 + g, z0 - g), (u1 + g, z1 + g), (u0 - g, z1 + g)]


def arc(cx, cz, rx, rz, a0, a1, k=8):
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / k)), cz + rz * math.sin(math.radians(a0 + (a1 - a0) * i / k))) for i in range(k + 1)]


def disc(f, u, z, r, o0, o1, c, k=12):
    return PO(f, arc(u, z, r, r, 0, 360, k)[:-1], o0, o1, c)


def T(pts, r, c, n=6):
    return tube(pts, r, C[c], n)


def TU(f, pts, r, c, n=6):
    return tube([at(f, *p) for p in pts], r, C[c], n)


def hole(f, pts, o, depth, back="mado_kurai", side="kabe", to=.4):
    """彫る道具。奥の面だけ back の色（ガラス）、まわりは side の色。"""
    t = PO(f, pts, o - depth, o + to, side)
    n = at(f, 0, 1, 0)
    e = (at(f, 0, o - depth, 0)).dot(n)
    if back != side:
        paint(t, C[back], lambda p, q: abs(p.dot(n) - e) < 1e-4)
    return t


def horu(hosts, tools):
    """hosts を tools（重ならない物どうし）でまとめて彫る"""
    bpy.ops.object.select_all(action="DESELECT")
    for t in tools:
        t.select_set(True)
    bpy.context.view_layer.objects.active = tools[0]
    if len(tools) > 1:
        bpy.ops.object.join()
    t = bpy.context.view_layer.objects.active
    for i, h in enumerate(hosts):
        cut(h, t, keep=True)
    bpy.data.objects.remove(t)


def corr(f, u0, u1, o0, o1, z0, z1, c, pitch=.5, d=.07):
    """波板。外の面が o1、谷が o1-d"""
    n = max(round((u1 - u0) / pitch), 1)
    p, s = (u1 - u0) / n, []
    for i in range(n):
        u = u0 + i * p
        s += [(u, o1 - d), (u + p * .36, o1 - d), (u + p * .36 + d, o1), (u + p - d, o1)]
    s += [(u1, o1 - d), (u1, o0), (u0, o0)]
    return loft([[at(f, u, o, z) for u, o in s] for z in (z0, z1)], C[c], name="corr")


def mado(f, u0, u1, z0, z1, o, w=.1, out=.09, c="shiro", sill=True, bars=(1, 0), depth=.3, curtain=None, sd=.08):
    """窓の枠・窓台・桟（穴は hole で彫る）"""
    RG(f, rect(u0, u1, z0, z1, -.01), rect(u0, u1, z0, z1, w), o - .05, o + out, c)
    if sill:
        W(f, u0 - w - .06, u1 + w + .06, o - .02, o + out + sd, z0 - w - .05, z0 - w + .07, c)
    g = o - depth
    for i in range(1, bars[0] + 1):
        u = u0 + (u1 - u0) * i / (bars[0] + 1)
        W(f, u - .035, u + .035, g - .01, g + .07, z0 - .01, z1 + .01, c)
    for i in range(1, bars[1] + 1):
        z = z0 + (z1 - z0) * i / (bars[1] + 1)
        W(f, u0 - .01, u1 + .01, g - .01, g + .055, z - .03, z + .03, c)
    if curtain:
        a, k = curtain
        b = u0 + (u1 - u0) * k if a < 0 else u1 - (u1 - u0) * k
        W(f, *sorted((u0 if a < 0 else u1, b)), g - .01, g + .025, z0 + .02, z1 - .02, "shiro")


def rail(f, u0, u1, o, z0, z1, step=.6, c="kuro"):
    W(f, u0, u1, o - .04, o + .04, z1 - .08, z1, c)
    n = max(round((u1 - u0) / step), 1)
    for i in range(n + 1):
        u = u0 + .03 + (u1 - u0 - .06) * i / n
        W(f, u - .025, u + .025, o - .025, o + .025, z0 - .02, z1 - .06, c)


def hashigo(p, q, w, c="kuro", axis=(1, 0, 0), step=.4, r=.035):
    """はしご。p から q へ、幅 w（axis の向き）"""
    p, q, a = V(p), V(q), V(axis) * w / 2
    for s in (-1, 1):
        T([p + a * s, q + a * s], r, c, 4)
    n = int((q - p).length / step)
    for i in range(1, n + 1):
        m = p.lerp(q, (i - .3) / n)
        T([m - a, m + a], r * .75, c, 3)


def shitsugaiki(f, u, o, z, c="hai", w=.8, legs=0):
    """室外機。o は壁の面"""
    W(f, u - w / 2, u + w / 2, o + .06, o + .4, z, z + .6, c)
    disc(f, u - w * .12, z + .3, .22, o + .39, o + .43, "kuro", 8)
    for s in (-.3, .3):
        W(f, u + s * w - .03, u + s * w + .03, o - .02, o + .42, z - .07, z + .01, "kuro")


def shiraberu(name):
    n = 0
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            n += len(o.data.loop_triangles)
    print(name, "三角形", n)


def muki():
    """裏返った形（影の焼き込みで真っ黒になる）を探して直す"""
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        bm = bmesh.new()
        bm.from_mesh(o.data)
        if bm.calc_volume(signed=True) < 0:
            print("裏返し", o.name, len(bm.faces))
            bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
            bm.to_mesh(o.data)
        bm.free()
