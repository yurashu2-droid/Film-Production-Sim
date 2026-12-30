import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from saku import *                                                    # noqa: E402,F403

hone()
namiita(-1.5, -.45, lambda x: 2.17, AO, giza(.34, .22), .005)
namiita(-.5, .55, lambda x: 2.27 - .03 * x, KURI, giza(.46, .24, 3), 0)
# 右の板は上のかどがさびて欠けている
namiita(.5, 1.5, lambda x: 2.12 - max(0, .22 - abs(x - 1.1)) * .3, SABI, None, .005)
tome([-1.25, -1.05, -.65, -.25, .15, .75, .95, 1.35])
# つぎ当て：中は、ななめの板きれ。外は、同じ所に、きちんとした四角い鉄板
box((-.98, .002, 1.50), (.50, .022, .40), KI2, 0, (0, 9, 0), name="tsugi")
box((-.98, -.019, 1.42), (.62, .022, .10), KI, 0, (0, -13, 0), name="tsugi")
for x, z in ((-1.18, 1.36), (-.76, 1.47), (-1.15, 1.67), (-.80, 1.62)):
    neji(x, -.008 if z > 1.55 else -.029, z, False)
box((-.95, .068, 1.50), (.52, .016, .44), KURI, 0, name="tsugi_soto")
for a in (-1, 1):
    for b in (-1, 1):
        neji(-.95 + a * .21, .075, 1.50 + b * .17)
# まん中の足と杭
box((.05, -.02, .08), (.26, .19, .16), ISHI, .025, taper=(.8, .8), name="ashi2")
box((.05, -.090, .72), (.085, .045, 1.30), KI, 0, (0, 3, 0), name="kui")
# ゆがんだ右の板をおさえる筋かい
box((.95, -.080, 1.49), (1.10, .026, .09), KI2, 0, (0, -39, 0), name="sujikai")
for x, z in ((.58, 1.20), (1.33, 1.81), (.05, 1.14)):
    neji(x, -.092 if x > .1 else -.112, z, False)
dasu(HERE, "oki_saku_a", 2.2)
