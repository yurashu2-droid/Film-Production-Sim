"""ドラム缶の部品（3組で使い回す）。直径 0.58・高さ 0.88。"""
from kit import *

N = 14
ST = 2 * math.pi / N
BODY = [(.280, 0), (.290, .012), (.290, .032), (.277, .045), (.277, .16), (.277, .272), (.290, .29), (.290, .306), (.277, .324),
        (.277, .44), (.277, .556), (.290, .574), (.290, .59), (.277, .608), (.277, .73), (.277, .838), (.290, .85), (.290, .88)]


def rad(z):
    for (r0, z0), (r1, z1) in zip(BODY, BODY[1:]):
        if z0 <= z <= z1:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return BODY[-1][0]


def on(a, z, off=0.0):
    """缶の（角ばった）横の面の上の点。a はラジアン"""
    c = round(a / ST) * ST
    r = rad(z) * math.cos(math.pi / N) / math.cos(a - c) + off
    return V((r * math.cos(a), r * math.sin(a), z))


def dent(o, dents):
    """へこみ：(角度, 高さ, 深さ, 広さ)"""
    for a, z, d, w in dents:
        p = V((.28 * math.cos(math.radians(a)), .28 * math.sin(math.radians(a)), z))
        q = V((p.x, p.y, 0)).normalized()
        for v in o.data.vertices:
            k = 1 - (v.co - p).length / w
            if k > 0:
                v.co -= q * d * min(1, k * 1.6)
    return o


def kan(m, rust, dents=(), inner=None, depth=None, bung=None, floor=None):
    """inner を渡すと口の開いた缶（中はその色、深さ depth。floor は底の色）。戻り値は部品の並び"""
    use = [z for z in (.16, .44, .73) if any(abs(z - d[1]) < d[3] * .8 for d in dents)]      # へこみの無い段は割らない
    pr = [q for q in BODY if q[1] not in (.16, .44, .73) or q[1] in use] + [(.266, .88)] + ([(.262, .88 - depth)] if inner else [(.262, .858)])
    o = lathe(pr, m, N, name="kan")
    dent(o, dents)
    paint(o, rust, lambda c, q: c.z < .04 and q.z > -.9)
    if inner:
        paint(o, inner, lambda c, q: c.z < .879 and c.z > .05 and (q.z > .9 or q.x * c.x + q.y * c.y < -.01))
        if floor:
            paint(o, floor, lambda c, q: q.z > .9 and math.hypot(c.x, c.y) < .05 and c.z > .05)
    r = [o]
    if bung:
        r += [lathe([(.036, 0), (.036, .012), (.026, .02)], bung, 6, (.17, .06, .856)), lathe([(.02, 0), (.02, .014)], bung, 6, (-.18, -.04, .856))]
    return r


def drip(m, i, cols, top=.884, off=.006):
    """垂れた塗料。i 番目の面に、(左, 右, 下のはしの高さ) の筋を並べる（左右は -.5〜.5）"""
    r = []
    for u0, u1, zb in cols:
        zs = [top] + [z for _, z in reversed(BODY) if zb + .05 < z < top - .02 and abs(z - .16) > .01 and abs(z - .44) > .01 and abs(z - .73) > .01] + [zb + .035, zb]
        rings = []
        for k, z in enumerate(zs):
            mid, h = (u0 + u1) / 2, (u1 - u0) / 2 * (.45 if k == len(zs) - 1 else 1)
            a, b = (i + mid - h) * ST, (i + mid + h) * ST
            zz = min(z, .88)
            p = [on(a, zz, off), on(b, zz, off), on(b, zz, -.006), on(a, zz, -.006)]
            for q in p:
                q.z = z
            rings.append(p)
        r.append(loft(rings, m, name="tare"))
    return r


def pool(m, pts, z=.858, h=.008):
    """ふたの上にたまった塗料。pts は (x, y)"""
    return [loft([[(x, y, z) for x, y in pts], [(x * .97, y * .97, z + h) for x, y in pts]], m, name="tamari")]


def put(obs, loc=(0, 0, 0), rot=(0, 0, 0), about=(0, 0, 0)):
    for o in obs:
        move(o, loc, rot, about)
    return obs


def zabuton(w, h, m, btn, d=None):
    """四すみのとがった座布団。原点は底の真ん中"""
    d = d or w
    rs = []
    for k, z, c in ((.80, 0, 1), (.97, h * .3, 1.06), (.97, h * .5, 1.06), (.80, h * .85, .97), (.35, h, .9), (.08, h * .86, 1)):
        rs.append([(sx * w / 2 * k * (c if sx and sy else .93), sy * d / 2 * k * (c if sx and sy else .93), z)
                   for sx, sy in ((1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1))])
    return [loft(rs, m, name="zabuton"), ball((0, 0, h * .88), w * .05, btn, 1, name="botan")]
