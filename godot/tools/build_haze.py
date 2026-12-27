"""煙のかたまり1つの一生を、流体の計算で連番の絵にする（vfx/vfx_haze.gd が使う）。
    python godot/tools/build_haze.py            → godot/assets/vfx/haze/puff_8x8.png
素材：発煙筒の白い煙／どこから：筒の口で固まって湧く／形の変化：芯が熱で昇り、両わきが巻き返して房になる → 房どうしが引っぱり合って伸びる
終わり：細い筋にちぎれて、横へ流れながら薄れる（穴は開けない・縮めない）
R＝濃さ／G＝上からの光の届き方（1＝よく当たる）／B＝細かい房の濃淡
"""
import os
import sys
import numpy as np
from PIL import Image

N, FRAMES, CELL, GRID = 256, 64, 128, 8
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "vfx", "haze", "puff_8x8.png")


def noise(rng, low, high, slope=1.0):
    """帯の決まった、なめらかなノイズ（平均0・ばらつき1）"""
    f = np.fft.fftfreq(N) * N
    k = np.hypot(*np.meshgrid(f, f))
    amp = np.where((k >= low) & (k <= high), 1.0 / np.maximum(k, 1.0) ** slope, 0.0)
    a = np.fft.ifft2(amp * np.exp(2j * np.pi * rng.random((N, N)))).real
    return (a - a.mean()) / a.std()


def sample(a, x, y):
    x, y = np.mod(x, N), np.mod(y, N)
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - i, y - j
    i, j = i % N, j % N
    i1, j1 = (i + 1) % N, (j + 1) % N
    return (a[j, i] * (1 - fx) + a[j, i1] * fx) * (1 - fy) + (a[j1, i] * (1 - fx) + a[j1, i1] * fx) * fy


def run(seed):
    rng = np.random.default_rng(seed)
    X, Y = np.meshgrid(np.arange(N, dtype=float), np.arange(N, dtype=float))
    fx, fy = np.meshgrid(np.fft.fftfreq(N), np.fft.fftfreq(N))
    k2 = fx ** 2 + fy ** 2
    k2[0, 0] = 1.0
    c = N / 2
    # 始まり：いくつかの丸い房が寄り集まった、固まり
    d = np.zeros((N, N))
    for _ in range(11):
        a, r = rng.random() * 2 * np.pi, rng.random() ** 0.6 * 26
        q = np.hypot(X - c - np.cos(a) * r, Y - c - np.sin(a) * r)
        d = np.maximum(d, np.clip(1.25 - q / rng.uniform(17, 27), 0, 1))
    d = np.clip(d * (1.0 + 0.16 * noise(rng, 6, 26, 0.8)), 0, 1)
    heat = d.copy()
    u = 0.35 * noise(rng, 2, 9)
    v = 0.35 * noise(rng, 2, 9)
    out = []
    steps = 4
    for f in range(FRAMES):
        t = f / (FRAMES - 1)
        out.append(d.copy())
        for _ in range(steps):
            # 熱い芯が昇る。あとの方は、横へ引きのばす流れ（薄れながら、たなびく）
            v -= heat * 0.055 * (1 - t) ** 1.5
            shear = 0.010 * t * np.sin(2 * np.pi * (Y - c) / N * 1.5)
            u += shear
            # 小さな渦を足し続ける（房の細かさ）
            if _ % 3 == 0:
                w = noise(rng, 4, 16) * (0.05 + 0.04 * t)
                u += np.gradient(w, axis=0) * 3.2
                v -= np.gradient(w, axis=1) * 3.2
            # 渦を弱らせない（渦度の閉じ込め）
            curl = np.gradient(v, axis=1) - np.gradient(u, axis=0)
            gy, gx = np.gradient(np.abs(curl))
            g = np.hypot(gx, gy) + 1e-5
            u += 0.22 * gy / g * curl
            v -= 0.22 * gx / g * curl
            # ちぢまない流れにする
            uh, vh = np.fft.fft2(u), np.fft.fft2(v)
            div = (fx * uh + fy * vh) / k2
            u = np.fft.ifft2(uh - fx * div).real * 0.992
            v = np.fft.ifft2(vh - fy * div).real * 0.992
            bx, by = X - u, Y - v
            u, v = sample(u, bx, by), sample(v, bx, by)
            d, heat = sample(d, bx, by), sample(heat, bx, by) * 0.985
            # まん中に置き直す（動き回るのは、ゲームの側）
            m = d.sum()
            sx, sy = (d * X).sum() / m - c, (d * Y).sum() / m - c
            d, heat, u, v = (sample(a, X + sx, Y + sy) for a in (d, heat, u, v))
            # 薄い所から先に消える＝太い筋だけが、細く残る
            d = np.clip(d - 0.0006 * t ** 2 - 0.0009 * t ** 2 * (d < 0.25), 0, 1)
    return out


def grow(frames):
    """広がりを、どのコマも枠いっぱいにそろえる（大きくなるのは、ゲームの側）"""
    X, Y = np.meshgrid(np.arange(CELL, dtype=float), np.arange(CELL, dtype=float))
    c, res, was = N / 2, [], None
    for d in frames:
        yy, xx = np.mgrid[0:N, 0:N]
        r = np.hypot(xx - c, yy - c)
        order = np.argsort(r, axis=None)
        cum = np.cumsum(d.ravel()[order])
        reach = r.ravel()[order][np.searchsorted(cum, cum[-1] * 0.985)]
        was = reach if was is None else max(was, reach)          # 途中で縮まない
        k = was * 1.12 / (CELL / 2)
        a = sample(d, c + (X + 0.5 - CELL / 2) * k, c + (Y + 0.5 - CELL / 2) * k)
        q = np.hypot(X + 0.5 - CELL / 2, Y + 0.5 - CELL / 2) / (CELL / 2)
        res.append(a * np.clip((0.985 - q) / 0.16, 0, 1) ** 0.8)          # 板のふちには、届かせない
    return res


def light(d):
    """上（少し左）から光を通す"""
    lit, shade = np.ones_like(d), np.zeros(d.shape[1])
    for y in range(d.shape[0]):
        shade = np.interp(np.arange(d.shape[1]) - 0.35, np.arange(d.shape[1]), shade) * 0.965 + d[y] * 0.085
        lit[y] = np.exp(-shade * 0.95)
    return lit


if __name__ == "__main__":
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else 7
    frames = grow(run(seed))
    sheet = np.zeros((CELL * GRID, CELL * GRID, 3))
    for i, d in enumerate(frames):
        fine = np.clip(0.5 + (d - np.asarray(Image.fromarray((d * 255).astype("uint8")).resize((16, 16), Image.BOX).resize((CELL, CELL), Image.BICUBIC), float) / 255) * 1.6, 0, 1)
        y, x = i // GRID * CELL, i % GRID * CELL
        sheet[y:y + CELL, x:x + CELL] = np.dstack([d, light(d), fine])
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray((np.clip(sheet, 0, 1) * 255).astype("uint8")).save(OUT, optimize=True)
    edge = max(max(f[0].max(), f[-1].max(), f[:, 0].max(), f[:, -1].max()) for f in frames)
    print("書いた", OUT, "ふちの濃さ %.3f" % edge, "まん中の濃さ", [round(float(f[40:88, 40:88].mean()), 2) for f in frames[::9]])
