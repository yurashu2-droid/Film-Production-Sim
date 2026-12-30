"""塀 a：ふつう。  python dougu/bl.py hei_a/build_hei_a.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, HERE)
from hei_buhin import *                                               # noqa: E402,F403

start()
C = colors()
wall(C, random.Random(4), kake={(-1, 6, 4): (2, .10), (-1, 3, 1): (0, .08), (1, 8, 3): (3, .10), (1, 2, 5): (2, .08)})
for s in (-1, 1):                                                     # 水抜きの管と、柱の金具（むかし灯りを付けた跡）
    for x in (-.25, 1.25):
        soft(lathe([(.035, .10), (.035, .195), (.024, .195), (.024, .15)], C["cap"], 8, (x, 0, .30), (90 if s < 0 else -90, 0, 0), name="mizu"))
box((-1.75, -.212, 2.2), (.12, .03, .16), C["me"], .008, name="kanagu")
soft(tube([(-1.75, -.205, .8), (-1.75, -.205, 2.15)], .016, C["me"], 6, "kanagu"))
save(HERE, "hei_a")
