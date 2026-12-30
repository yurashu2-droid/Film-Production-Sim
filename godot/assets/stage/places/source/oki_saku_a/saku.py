"""粗大ごみ置き場の囲い a・b・c の共通の作り。-Y が置き場の中、+Y が区の道の側。"""
import os, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dougu"))
from kit import *                                                     # noqa: E402,F403

start()
AO, SABI, KURI = mat("ao", "#4E8580"), mat("sabi", "#94583A"), mat("kuri", "#D8C9A0")
KI, KI2, TETSU, ISHI = mat("ki", "#93683F"), mat("ki2", "#B98B57"), mat("tetsu", "#5C646A", .5), mat("ishi", "#A5A49C")
P, Y0, AMP, T = .2, .03, .022, .008        # 波の間隔（3 m に15山ちょうど＝となりと山が合う）、面の位置、波の高さの半分、厚み
YOKOGI = (.42, 1.14, 1.84)


def namiita(x0, x1, top, naka, sabi_z=None, dy=0.0, bottom=.05):
    """本当に波うった板。top・sabi_z は x の式。外の面は青緑、中の面は naka、sabi_z より下の中の面はさび。"""
    n = round((x1 - x0) / (P / 4))
    bm = bmesh.new()
    cols = []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        y = Y0 + dy + AMP * (0, 1, 0, -1)[round((x + 1.5) / (P / 4)) % 4]
        zs = [bottom, sabi_z(x) if sabi_z else None, top(x)]
        zs = [z for z in zs if z is not None]
        cols.append([[bm.verts.new((x, y + s * T / 2, z)) for z in zs] for s in (-1, 1)])
    k = len(cols[0][0])
    for a, b in zip(cols, cols[1:]):
        for j in range(k - 1):
            bm.faces.new((a[0][j], b[0][j], b[0][j + 1], a[0][j + 1]))
            bm.faces.new((a[1][j], a[1][j + 1], b[1][j + 1], b[1][j]))
        for j in (0, k - 1):
            bm.faces.new((a[0][j], a[1][j], b[1][j], b[0][j]))
    for c in (cols[0], cols[-1]):
        for j in range(k - 1):
            bm.faces.new((c[0][j], c[0][j + 1], c[1][j + 1], c[1][j]))
    o = obj(bm, AO, "ita")
    paint(o, naka, lambda c, n_: n_.y < -.3)
    if sabi_z:
        paint(o, SABI, lambda c, n_: n_.y < -.3 and c.z < (bottom + top(c.x)) / 2 and c.z < sabi_z(c.x) * .75)
    return o


def giza(z, a, seed=0):
    """さびの上がりぎわ・破れたふちの、ふぞろいな高さ。"""
    h = (0, .7, .2, 1, .5, -.3, .4, .9, -.1, .6, .1)
    return lambda x: z + a * h[(round((x + 1.5) / (P / 4)) // 2 + seed) % 11]


def neji(x, y, z, soto=True, m=TETSU, r=.017):
    """ねじ・くぎの頭（四角い山形、6 三角形）。"""
    return lathe([(r, 0), (.004, .010)], m, 4, (x, y, z), (-90 if soto else 90, 0, 0), name="neji")


def hone(yokogi=((-1.5, 1.5),), hashira_z=2.24):
    """となりとつながる骨：柱1本・足・横木・外の押さえ板とすそ板。"""
    box((-1.5, -.055, hashira_z / 2 + .05), (.12, .12, hashira_z - .1), KI, .014, name="hashira")
    box((-1.5, 0, .10), (.36, .24, .20), ISHI, .03, taper=(.8, .9), name="ashi")
    for i, z in enumerate(YOKOGI):
        for a, b in yokogi:
            box(((a + b) / 2, -.030, z), (b - a, .081, .085), KI2 if i == 1 else KI, 0, name="yokogi")
    box((-1.5, .079, 1.08), (.13, .034, 2.02), KURI, 0, name="osae")          # つなぎ目の押さえ（外）
    box((0, .073, .23), (3.0, .022, .20), KURI, 0, name="suso")                  # すそ板（外。となりへ続く）
    for z in (.42, 1.14, 1.84):
        neji(-1.5, .095, z)


def tome(xs):
    """外の、几帳面にそろったねじ。xs は波の山の x。"""
    for z in (1.14, 1.84):
        for x in xs:
            neji(x, Y0 + AMP + T / 2 + (-.002 if abs(x) < .45 else .003), z)


def happa(x, y, z, s=1.0):
    """区のしるし：葉っぱ1枚の札（外）。"""
    box((x, y, z), (.26 * s, .016, .26 * s), KURI, 0, name="fuda")
    prism([(-.075 * s, -.08 * s), (.02 * s, -.07 * s), (.08 * s, .0), (.085 * s, .085 * s), (0, .07 * s), (-.07 * s, 0)], .012, mat("ha", "#2F7D4F"), (x, y + .012, z), name="ha")
    for a in (-1, 1):
        neji(x + a * .105 * s, y + .007, z + .105 * s, r=.012)


def dasu(folder, name, takasa):
    save(folder, name)
    for n in ("atari.txt", "atari_%s.txt" % name):
        with open(os.path.join(folder, n), "w", encoding="utf-8", newline="\n") as f:
            f.write('["box", Vector3(0, %.2f, 0), Vector3(3, %.2f, 0.18)]\n' % (takasa / 2, takasa))
