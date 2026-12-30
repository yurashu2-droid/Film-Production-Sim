"""Blender 4.5.9 を画面なしで動かす。何人かで分け合うため、一度に3つまで（空くのを待つ）。

    python dougu/bl.py <スクリプト.py> [引数...]        （output/model_trial フォルダの中で）
環境変数：TAIL=60 出力の終わりの何行を見せるか、TO=300 何秒で打ち切るか
"""
import msvcrt, os, re, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
B = r"C:\Programer___Amano\レッドパンク\codex_2026-10-11\work\blender_portable\blender-4.5.9-windows-x64\blender.exe"
sys.stdout.reconfigure(encoding="utf-8")
hold, t0 = None, time.time()
while hold is None:
    for k in range(3):
        f = open(os.path.join(HERE, "lock%d.txt" % k), "a+")
        try:
            f.seek(0)
            msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
            hold = f
            break
        except OSError:
            f.close()
    else:
        time.sleep(.5)
wait, t0 = time.time() - t0, time.time()
cmd = [B, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(sys.argv[1]), "--"] + sys.argv[2:]
try:
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, timeout=float(os.environ.get("TO", 300)))
    text, code = r.stdout.decode("utf-8", "replace"), r.returncode
except subprocess.TimeoutExpired as e:
    text, code = (e.stdout or b"").decode("utf-8", "replace") + "\n時間切れ", 124
skip = re.compile(r"^(Blender |Fra:|Saved|Info|INFO|[0-9:]+ \| INFO)|^\s*$|Read prefs|quit$")
print("\n".join([q[:900] for q in text.splitlines() if not skip.search(q)][-int(os.environ.get("TAIL", 60)):]))
print("(%.0f 秒、待ち %.0f 秒、終わりの番号 %d)" % (time.time() - t0, wait, code))
sys.exit(code)
