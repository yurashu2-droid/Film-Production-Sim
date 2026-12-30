# 穴の役の板に貼る、手描きの切り出し（地面と、まっ黒な穴）を描く：python godot/tools/build_pit_board.py
# 表 pit_front.png・裏 pit_back.png（同じ形に切った段ボールの地）。横 2.3 : 縦 0.86 の割合
import os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "production", "pit")
W, H, Z = 1472, 552, 2
w, h = W * Z, H * Z
rng = np.random.default_rng(41)
def noise(sx, sy, seed):
    r = np.random.default_rng(seed); a = Image.fromarray((r.random((max(2, h // sy), max(2, w // sx))) * 255).astype(np.uint8))
    return np.asarray(a.resize((w, h), Image.BICUBIC)).astype(np.float32) / 255.0
def blob(cx, cy, rx, ry, seed, n=40, wob=0.09):
    r = np.random.default_rng(seed); ph = r.random(4) * 6.28; out = []
    for i in range(n):
        t = i / n * 2 * math.pi
        k = 1 + wob * (math.sin(2 * t + ph[0]) * .6 + math.sin(3 * t + ph[1]) * .7 + math.sin(5 * t + ph[2]) * .35)
        out.append((cx + math.cos(t) * rx * k, cy + math.sin(t) * ry * k))
    return out
X = lambda m: m / 1.9 * w            # m → px
Y = lambda m: h - m / 0.86 * h       # 床からの高さ m → px
MX, MY = w / 2.3, h / 0.86
# ---- 形：地面の盛り上がり＋両わきの石
shape = Image.new("L", (w, h), 0); d = ImageDraw.Draw(shape)
top = [(0.03, 0.0), (0.05, 0.10), (0.13, 0.17), (0.20, 0.30), (0.27, 0.36), (0.31, 0.58), (0.36, 0.76), (0.60, 0.785), (0.95, 0.77), (1.30, 0.79), (1.54, 0.765), (1.60, 0.55), (1.66, 0.40), (1.76, 0.33), (1.80, 0.16), (1.87, 0.09), (1.88, 0.0)]
d.polygon([(X(a), Y(b)) for a, b in top], fill=255)
stones = [(0.20, 0.13, 0.17, 0.13), (0.33, 0.40, 0.14, 0.13), (0.30, 0.66, 0.13, 0.11), (1.70, 0.15, 0.17, 0.14), (1.60, 0.42, 0.13, 0.14), (1.61, 0.68, 0.14, 0.12), (0.46, 0.17, 0.12, 0.09), (1.44, 0.14, 0.13, 0.09)]
sp = [blob(X(a), Y(b), c * MX, e * MY, 60 + i) for i, (a, b, c, e) in enumerate(stones)]
for p in sp: d.polygon(p, fill=255)
sh = np.asarray(shape.filter(ImageFilter.GaussianBlur(5 * Z / 2))).astype(np.float32) / 255
sh = np.clip((sh - .5) * 6 + .5, 0, 1)
# ---- 地面：横にはけで塗った、ポスターカラー
n1, n2, n3 = noise(300, 9, 1), noise(90, 26, 2), noise(9, 9, 3)
col = np.array([190, 146, 88], np.float32) + (n1[..., None] - .5) * np.array([58, 50, 38]) + (n2[..., None] - .5) * np.array([34, 30, 22]) + (n3[..., None] - .5) * 9
im = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)); g = ImageDraw.Draw(im)
def stroke(p0, p1, r0, r1, c, bend=0.0, n=26):
    for i in range(n + 1):
        t = i / n; x = p0[0] + (p1[0] - p0[0]) * t; y = p0[1] + (p1[1] - p0[1]) * t + math.sin(t * math.pi) * bend
        r = r0 + (r1 - r0) * t; g.ellipse((x - r, y - r, x + r, y + r), fill=c)
for i in range(26):           # 土の、濃い筆あと
    x, y = rng.uniform(.1, 1.75), rng.uniform(.02, .34); l = rng.uniform(.06, .2)
    stroke((X(x), Y(y)), (X(x + l), Y(y + rng.uniform(-.01, .01))), 5 * Z, 1 * Z, (150, 108, 62) if i % 3 else (214, 174, 112), 3 * Z)
INK = (58, 41, 30)
def stone(p, i, base):
    m = Image.new("L", im.size, 0); q = ImageDraw.Draw(m); q.polygon(p, fill=255); m = m.filter(ImageFilter.GaussianBlur(3))
    xs = [a for a, _ in p]; ys = [b for _, b in p]; x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    a = np.asarray(im).astype(np.float32); yy, xx = np.mgrid[0:h, 0:w]
    lit = ((yy - y0) / (y1 - y0) * .8 + (xx - x0) / (x1 - x0) * .35)
    tone = np.where(lit < .34, 1.17, np.where(lit < .78, 1.0, .76))[..., None]
    s = np.array(base, np.float32) * tone + (n1[..., None] - .5) * 40 + (n3[..., None] - .5) * 10
    k = (np.asarray(m).astype(np.float32) / 255)[..., None]
    out = Image.fromarray(np.clip(a * (1 - k) + s * k, 0, 255).astype(np.uint8)); im.paste(out); 
    for t in range(len(p)):
        a0, b0 = p[t], p[(t + 1) % len(p)]; r = (2.2 + 1.7 * math.sin(t * .35 + i)) * Z
        g.line((a0, b0), fill=INK, width=int(max(2, r)))
for i, p in enumerate(sp): stone(p, i, (168, 150, 126) if i % 2 else (150, 138, 122))
# ---- 穴：上のふちまで届く、まっ黒な半月。ふちに小石を並べる
CX, CY, RX, RY = .955, .80, .62, .40
hole = []
for i in range(161):
    t = i / 160 * math.pi; k = 1 + .02 * math.sin(t * 5 + 1) + .014 * math.sin(t * 11)
    hole.append((X(CX - math.cos(t) * RX * k), Y(CY - math.sin(t) * RY * k)))
g.polygon(hole + [(X(CX + RX), 0), (X(CX - RX), 0)], fill=(16, 13, 15))
for i in range(15):           # 塗りむら（黒の中の、うすい筆あと）
    x = rng.uniform(CX - RX * .6, CX + RX * .45); y = rng.uniform(.52, .74)
    stroke((X(x), Y(y)), (X(x + rng.uniform(.05, .16)), Y(y)), 3 * Z, 1 * Z, (30, 25, 27), 2 * Z)
for i in range(21):
    t = (i + .5) / 21 * math.pi; jx = rng.uniform(-.01, .01)
    a, b = CX - math.cos(t) * (RX + .03) + jx, CY - math.sin(t) * (RY + .032)
    r = rng.uniform(.038, .062); stone(blob(X(a), Y(b), r * 1.3 * MX, r * .8 * MY, 200 + i, 26), i, (176, 158, 132) if i % 3 else (142, 130, 114))
for i, (x, y, s) in enumerate([(.62, .06, 1), (.70, .05, .7), (1.22, .08, 1), (1.10, .045, .8), (.90, .10, .7), (.10, .03, .8), (1.83, .02, .8)]):   # 草
    for k in range(5):
        a = (k - 2) * .32 + rng.uniform(-.1, .1); l = .085 * s * (1 - abs(k - 2) * .14)
        stroke((X(x), Y(y)), (X(x + math.sin(a) * l), Y(y + math.cos(a) * l)), 4.2 * Z, .8 * Z, (86, 112, 52) if k % 2 else (112, 136, 62), 0, 14)
# ---- 紙の切り口（ふちに、段ボールの地の色が細く残る）
inner = np.asarray(Image.fromarray((sh * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(9)).filter(ImageFilter.GaussianBlur(2))).astype(np.float32) / 255
kr = np.array([206, 170, 118], np.float32) + (n3[..., None] - .5) * 14
a = np.asarray(im).astype(np.float32); a = a * inner[..., None] + kr * (1 - inner[..., None])
def save(rgb, name):
    o = np.dstack([np.clip(rgb, 0, 255), sh * 255]).astype(np.uint8)
    Image.fromarray(o, "RGBA").resize((W, H), Image.LANCZOS).save(os.path.join(OUT, name), optimize=True)
save(a, "pit_front.png")
flute = (np.sin(np.arange(w) / (5.5 * Z) * 2 * math.pi) * 3.2)[None, :, None]
save(np.array([178, 137, 90], np.float32) + (n1[..., None] - .5) * 10 + (n3[..., None] - .5) * 12 + flute, "pit_back.png")
