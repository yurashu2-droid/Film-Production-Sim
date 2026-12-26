"""招き猫と箱。souko_tana と souko_lift で共用。"""
import os, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dougu"))
from kit import *                                                     # noqa: F401,F403

S6 = [(.62, -1), (1, 0), (.62, 1), (-.62, 1), (-1, 0), (-.62, -1)]
S8 = [(.58, -1), (1, -.42), (1, .42), (.55, 1), (-.55, 1), (-1, .42), (-1, -.42), (-.58, -1)]
# 高さ、太さ、この上の帯（b 体・c 首輪・h 頭）。背の高さ 1
RING = [(0, .30, "b"), (.15, .385, "b"), (.38, .275, "c"), (.45, .285, "h"), (.55, .405, "h"), (.755, .39, "h"), (.90, .21, "h")]


def colors():
    return dict(white=mat("white", "#F1EBDD", .5), dark=mat("dark", "#35323C", .6), gold=mat("gold", "#E3AE35", .4, .15),
                orange=mat("orange", "#D9823B"), red=mat("red", "#C8473C"), pink=mat("pink", "#E79A94"), yellow=mat("yellow", "#F2C63F"))


def width_at(z, ring):
    for a, b in zip(ring, ring[1:]):
        if a[0] <= z <= b[0]:
            return a[1] + (b[1] - a[1]) * (z - a[0]) / (b[0] - a[0])
    return ring[-1][1]


def cat(x, y, z, h, kind="white", yaw=0, side=1, paw=0.0, look=(0, 0), sec=S6, ring=RING, coin=False, bell=False, tilt=0, name="neko", elbow=False):
    """h は耳の先まで。side は上げた手の側、paw は手の高さの足し引き、look は黒目の寄り。"""
    C = colors()
    keys = list(C)
    ix = {k: i for i, k in enumerate(keys)}
    base = {"white": "white", "mike": "white", "black": "dark", "gold": "gold"}[kind]
    D, n = .82, len(sec)
    bm = bmesh.new()

    def face(vs, k):
        f = bm.faces.new(vs)
        f.material_index = ix[k]
        return f
    rs = [[bm.verts.new((sx * r, sy * r * D, zz)) for sx, sy in sec] for zz, r, _ in ring]
    for q, (a, b) in enumerate(zip(rs, rs[1:])):
        for i in range(n):
            zz, k = (ring[q][0] + ring[q + 1][0]) / 2, base
            sx, sy = (V(sec[i]) + V(sec[(i + 1) % n])) / 2
            if ring[q][2] == "c":
                k = "white" if kind == "gold" and False else "red"
            elif kind == "mike":
                if sx * side > .3 and zz > .5 or sx * side > .3 and sy > 0 and zz < .4 or abs(sx) < .3 and (sy > .5 and .16 < zz < .4 or sy < -.5 and zz < .14):
                    k = "orange"
                elif sx * side < -.3 and zz > .76 or sx * side < -.3 and sy > 0 and zz > .5 or sx * side < -.4 and zz < .16 and sy < 0 or abs(sx) < .3 and sy > .5 and zz > .7:
                    k = "dark"
            face((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]), k)
    if n > 9:
        face(rs[0], base)
    face(rs[-1], base)
    for s in (-1, 1):                                                 # 耳
        k = base if kind != "mike" else ("orange" if s == side else "dark")
        a, b, c, t = [bm.verts.new((s * p[0], p[1], p[2])) for p in ((.09, -.05, .86), (.365, -.04, .73), (.23, .15, .77), (.31, .02, 1.0))]
        face((a, b, t), "pink" if kind != "gold" else "red")
        for f in ((b, c, t), (c, a, t), (a, b, c)):
            face(f, k)
    p = [((.25, -.06, .20), .085), ((.45, -.13, .56 + paw), .088), ((.445, -.27, .66 + paw), .075)]      # 上げた手
    if elbow:
        p = [((.24, -.08, .20), .09), ((.38, -.20, .30), .088), ((.43, -.23, .48 + paw), .082), ((.43, -.25, .57 + paw), .105), ((.42, -.31, .66 + paw), .10), ((.41, -.39, .67 + paw), .07)]
    q0 = None
    for j, (c, r) in enumerate(p):
        up = V((0, .25, 1)).normalized() if j < len(p) - 1 else V((0, -.8, .6))
        u = V((1, 0, 0))
        w = up.cross(u).normalized()
        m = 4 if not elbow else 6
        q1 = [bm.verts.new(V((side * c[0], c[1], c[2])) + (u * math.cos(math.pi * 2 * (e + .5) / m) + w * math.sin(math.pi * 2 * (e + .5) / m)) * r * 1.2) for e in range(m)]
        if q0:
            for e in range(m):
                face((q0[e], q0[(e + 1) % m], q1[(e + 1) % m], q1[e]), base)
        else:
            face(q1, base)
        q0 = q1
    face(q0, "pink" if kind != "gold" else base)
    if bell:
        r, c = .055, V((0, -.285 * D - .035, .415))
        o6 = [bm.verts.new(c + V(d) * r) for d in ((1, 0, 0), (0, 1, 0), (-1, 0, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))]
        for i in range(4):
            face((o6[i], o6[(i + 1) % 4], o6[4]), "yellow")
            face((o6[(i + 1) % 4], o6[i], o6[5]), "yellow")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    def fan(cx, cz, rx, rz, m, sink, out, k, ph=0):
        rim = []
        for i in range(m):
            t = 2 * math.pi * (i + ph) / m
            zz = cz + rz * math.sin(t)
            rim.append(bm.verts.new((cx + rx * math.cos(t), -width_at(zz, ring) * D + sink, zz)))
        top = bm.verts.new((cx, -width_at(cz, ring) * D - out, cz))
        for i in range(m):
            f = face((rim[i], rim[(i + 1) % m], top), k)
            f.normal_update()
            if f.normal.y > 0:
                f.normal_flip()
    m = 6 if n < 9 else 12

    def pupil(cx, cz, R, out, r):                                     # 目の丸みに沿わせる
        def at(x, zz):
            f = max(((x - cx) * math.cos(2 * math.pi * (i + .5) / m) + (zz - cz) * math.sin(2 * math.pi * (i + .5) / m)) / (R * math.cos(math.pi / m)) for i in range(m))
            return bm.verts.new((x, -width_at(cz, ring) * D - out * (1 - f) + (-width_at(zz, ring) + width_at(cz, ring)) * D * f + .008 * f - .0011 / h, zz))
        q = []
        for i in range(m):                                            # 目の折れ目の向きに点を置く（面が食いこまない）
            dx, dz = math.cos(2 * math.pi * i / m), math.sin(2 * math.pi * i / m)
            a, b, c = dx * dx + dz * dz / 1.44, -2 * (dx * look[0] + dz * look[1] / 1.44), look[0] ** 2 + look[1] ** 2 / 1.44 - r * r
            k = min((-b + math.sqrt(b * b - 4 * a * c)) / (2 * a), R * .9)
            q.append(at(cx + dx * k, cz + dz * k))
        t = at(cx, cz)
        for i in range(m):
            f = face((q[i], q[(i + 1) % m], t), "dark")
            f.normal_update()
            if f.normal.y > 0:
                f.normal_flip()
    for s in (-1, 1):
        fan(s * .148, .665, .088, .088, m, .008, .03, "yellow" if kind != "gold" else "white")
        pupil(s * .148, .665, .088, .03, .05)
    fan(0, .578, .036, .024, 3, .006, .022, "pink" if kind != "gold" else "red", .25 + .5)
    if coin:
        fan(-side * .02, .215, .10, .135, 8, .008, .035, "gold" if kind != "gold" else "red", .5)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for k in keys:
        me.materials.append(C[k])
    me.transform(Matrix.Translation((x, y, z - .004)) @ Euler((0, math.radians(tilt), math.radians(yaw))).to_matrix().to_4x4() @ Matrix.Scale(h, 4))
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def carton(c, size, m, inner, flaps="lrfb", rot=0, crush=(0, 0, 0), ang=None):
    """口の開いた段ボール。c は底の真ん中。crush は上の口のずれ（x, y）と前の下がり。"""
    w, d, h = size
    t = .012
    bm = bmesh.new()

    def ringq(x, y, z, top):
        return [bm.verts.new((a * x + (crush[0] if top else 0), b * y + (crush[1] if top else 0), z - (crush[2] if top and b < 0 else 0))) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    a, b = ringq(w / 2, d / 2, 0, 0), ringq(w / 2, d / 2, h, 1)
    e, f = ringq(w / 2 - t, d / 2 - t, h, 1), ringq(w / 2 - t, d / 2 - t, .02, 0)
    bm.faces.new(a)
    for p, q in ((a, b), (b, e), (e, f)):
        for i in range(4):
            bm.faces.new((p[i], p[(i + 1) % 4], q[(i + 1) % 4], q[i]))
    bm.faces.new(f)
    o = obj(bm, m, "carton")
    paint(o, inner, lambda p, n: False)
    for p in o.data.polygons:
        if p.index >= 9:
            p.material_index = 1
    out = [o]
    ang = ang or {"l": 35, "r": 50, "f": 60, "b": 20}
    for k in flaps:
        L = .16
        if k in "lr":
            s = -1 if k == "l" else 1
            q = box((s * L / 2, 0, 0), (L, d * .96, .01), m, 0)
            move(q, (s * (w / 2 - .006) + crush[0], crush[1], h - crush[2] / 2), (0, s * ang[k], 0))
        else:
            s = -1 if k == "f" else 1
            q = box((0, s * L / 2, 0), (w * .96, L, .01), m, 0)
            move(q, (crush[0], s * (d / 2 - .006) + crush[1], h - (crush[2] if s < 0 else 0)), (-s * ang[k], 0, 0))
        out.append(q)
    for q in out:
        move(q, c, (0, 0, rot))
    return o


def pallet(x, y, z, m, m2, w=1.55, d=1.02, h=.13, rot=0, slab=False):
    q = [box((0, 0, h - .015), (w, d, .03), m, 0)] if slab else [box((0, b, h - .015), (w, d * .27, .03), m, 0) for b in (-d * .365, 0, d * .365)]
    q += [box((a, 0, h / 2 - .002), (.10, d - .02, h - .05), m2, 0) for a in (-w / 2 + .07, 0, w / 2 - .07)]
    q += [box((0, b, .0125), (w, .16, .025), m, 0) for b in ((-d / 2 + .08, d / 2 - .08) if not slab else (-d / 2 + .08,))]
    for o in q:
        move(o, (x, y, z), (0, 0, rot))
