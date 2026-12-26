import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
for q in ("dougu", "koon", "taiya_a"):
    sys.path.insert(0, os.path.join(HERE, "..", q))
from kit import *                                                     # noqa: E402,F403

from koon_buhin import koon                                           # noqa: E402

start()
koon()
save(HERE, "koon")
