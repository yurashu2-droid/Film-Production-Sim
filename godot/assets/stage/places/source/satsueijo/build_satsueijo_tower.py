"""大手の撮影所の給水塔。 python dougu/bl.py satsueijo/build_satsueijo_tower.py"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from iro import *                                                     # noqa: F403
CREAM, CREAM2, RED, RED2, GOLD, GOLD2, STONE, DARK, STEEL, AKA = iro("CREAM CREAM2 RED RED2 GOLD GOLD2 STONE DARK STEEL AKA")
KADO = ()
_box = box


def box(c, size, m, bevel=0, rot=(0, 0, 0), taper=(1, 1), name="box"):
    """面取りは、大きく見える部品だけに残す（遠くから見る物なので）。"""
    return _box(c, size, m, bevel if name in KADO else 0, rot, taper, name)


NN = 16
RT, HZ = 3.05, 14.0                                                   # 水槽の半径、足の上
leg = lambda z: 2.68 - .95 * z / HZ
C4 = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
# ---- 足・横木・筋交い
for sx, sy in C4:
    box((sx * 2.68, sy * 2.68, .3), (.64, .64, .6), STONE, .06, taper=(.8, .8), name="ishizue")
    bar((sx * leg(.3), sy * leg(.3), .3), (sx * leg(HZ), sy * leg(HZ), HZ), .24, CREAM, 6, "ashi")
LV = [.9, 5.3, 9.7, 13.6]
for z in LV[1:]:
    q = leg(z)
    for (ax, ay), (bx, by) in zip(C4, C4[1:] + C4[:1]):
        bar((ax * q, ay * q, z), (bx * q, by * q, z), .15, RED, 4, "yokogi")
for z0, z1 in zip(LV, LV[1:]):
    for (ax, ay), (bx, by) in zip(C4, C4[1:] + C4[:1]):
        p, q = leg(z0), leg(z1)
        bar((ax * p, ay * p, z0), (bx * q, by * q, z1), .075, RED2, 4, "sujikai")
        bar((bx * p, by * p, z0), (ax * q, ay * q, z1), .075, RED2, 4, "sujikai")
        m_ = p * z1 + q * z0
        t = p / (p + q)
        r = p + (q - p) * t
        box(((ax + bx) / 2 * r, (ay + by) / 2 * r, z0 + (z1 - z0) * t), (.42, .2, .42) if ay == by else (.2, .42, .42), GOLD2, .04, name="tomegane")
# ---- まん中の水の管と、金の大蛇口（笑える所）
lathe([(.95, 0), (.95, .35), (.62, .5)], STONE, 10)
lathe([(.42, .4), (.42, 12.6)], CREAM2, 8, name="suikan")
for z in (3.6, 7.2, 10.8):
    lathe([(.52, z), (.52, z + .22)], GOLD2, 8)
bar((0, -.3, 2.1), (0, -1.25, 2.1), .3, GOLD, 8, "jaguchi")
tube([(0, -1.2, 2.1), (0, -1.75, 2.08), (0, -2.0, 1.8), (0, -2.0, 1.4)], [.32, .31, .28, .27], GOLD, 8, "jaguchi")
lathe([(.36, 1.3), (.36, 1.45)], GOLD2, 8, (0, -2.0, 0))
bar((0, -1.25, 2.3), (0, -1.25, 2.95), .12, GOLD2, 6)
for a in (0, 90):
    box((0, -1.25, 2.95), (1.25, .24, .2), GOLD, .06, (0, 0, a + 20), name="hikkake")
lathe([(.24, 0), (.32, .45)], STEEL, 8, (0, -2.0, 0), name="coppu")
# ---- 水槽
lathe([(.5, 12.4), (1.3, 12.75), (2.35, 13.45), (2.62, 13.9)], CREAM2, NN, name="soko")
lathe([(2.75, 13.85), (2.75, 14.15), (3.1, 14.35)], RED, NN, name="dai")
tank = lathe([(RT, 14.3), (RT, 15.6), (RT, 16.95), (RT, 18.3), (RT, 19.5)], CREAM, NN, name="suisou")
paint(tank, CREAM2, lambda c, n: (int(c.z * .75) * 2 + round((math.degrees(math.atan2(c.y, c.x)) + 360) / (360 / NN))) % 4 == 0)
# 水槽を巻くフィルムの帯（穴が上下に並ぶ）。どの向きからも見える
hoop(RT, [(-.05, 0), (.09, 0), (.09, 1.7), (-.05, 1.7)], DARK, NN, 16.1, "film_obi")
hoop(RT, [(-.05, 0), (.13, 0), (.13, .86), (-.05, .86)], RED, NN, 16.52, "film_e")
for i in range(NN):
    a = 2 * PI * (i + 1) / NN
    if abs(math.sin(a)) > .8:                                          # 大きな輪のうしろは省く
        continue
    r = (RT + .09) * math.cos(PI / NN)
    for z in (16.31, 17.59):
        box((r * math.cos(a), r * math.sin(a), z), (.06, .42, .22), CREAM, 0, (0, 0, math.degrees(a)), name="ana")
    a += PI / NN
    box(((RT + .1) * math.cos(a), (RT + .1) * math.sin(a), 16.95), (.12, .1, .9), DARK, 0, (0, 0, math.degrees(a)), name="koma")
for z in (18.75,):
    hoop(RT, [(-.05, 0), (.1, 0), (.1, .16), (-.05, .16)], GOLD, NN, z, "tagane")
# 金のフィルムの輪の印：正面・背中・左右
for k in range(4):
    a = 90 * k
    big = k % 2 == 0
    c = Matrix.Rotation(math.radians(a), 3, "Z") @ V((0, -RT - .2, 16.95))
    if big:
        reel(c, 1.95, .42, GOLD, GOLD2, DARK, (0, 0, a), 18, k=6)
    else:
        disc(c, 1.12, .3, GOLD2, 14, (0, 0, a))
        star(Matrix.Rotation(math.radians(a), 3, "Z") @ V((0, -RT - .4, 16.93)), 1.0, GOLD, .24, (0, 0, a))
# ---- とんがり帽子の屋根
roof = lathe([(3.5, 19.35), (3.5, 19.55), (2.55, 20.35), (1.35, 21.5), (.42, 22.7)], RED, NN, name="yane")
paint(roof, RED2, lambda c, n: round((math.degrees(math.atan2(c.y, c.x)) + 360) / (360 / NN)) % 2 == 0)
hoop(3.5, [(-.06, 0), (.08, 0), (.08, .16), (-.06, .16)], GOLD, NN, 19.36, "noki")
lathe([(.5, 22.55), (.5, 22.75), (.2, 22.85), (.2, 23.1), (.36, 23.28), (.36, 23.36)], GOLD, 8, name="kazari")
lathe([(.24, 23.34), (.27, 23.6), (.2, 23.82)], AKA, 8, name="akari_aka")
lathe([(.32, 23.8), (.08, 24.0)], GOLD, 8)
# ---- 点検の回廊
hoop(RT, [(-.1, 0), (.95, 0), (.95, .14), (-.1, .14)], STEEL, NN, 14.75, "kairou")
hoop(RT + .95, [(-.03, 0), (.04, 0), (.04, .26), (-.03, .26)], RED, NN, 14.72, "kairou_fuchi")
for z in (15.42, 15.9):
    hoop(RT + .9, [(-.045, 0), (.045, 0), (0, .09)], GOLD, NN, z, "tesuri")
for i in range(NN):
    a = 2 * PI * (i + .5) / NN
    x, y = math.cos(a), math.sin(a)
    if i % 2 == 0:
        bar((x * (RT + .9), y * (RT + .9), 14.8), (x * (RT + .9), y * (RT + .9), 15.95), .05, GOLD, 4, "tesuri_bou")
        bar((x * (RT - .1), y * (RT - .1), 14.3), (x * (RT + .7), y * (RT + .7), 14.8), .09, RED, 4, "ukegi")
# ---- 背中のはしご（横木からの腕で支える）
ly = RT + .55
for x in (-.32, .32):
    bar((x, ly, .0), (x, ly, 16.0), .06, STEEL, 4, "hashigo")
    for z in LV[1:]:
        bar((x, leg(z), z), (x, ly, z), .06, STEEL, 4)
for i in range(18):
    bar((-.32, ly, .5 + i * .82), (.32, ly, .5 + i * .82), .035, STEEL, 4, "fumi")
kazu()
save(HERE, "satsueijo_tower")
