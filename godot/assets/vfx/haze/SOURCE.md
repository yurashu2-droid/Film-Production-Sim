# 発煙筒の煙の連番（自作）

- `puff_8x8.png`：煙ひとかたまりの一生（噴き出す → 巻いて広がる → 薄い筋になる）。128×128 の 64 コマ（8×8、左上から横へ）。
  - R＝濃さ、G＝光の当たり方、B＝細かい濃淡。色・照らし方・消え方は `vfx/shaders/haze_puff.gdshader`
  - 作り方：`python godot/tools/build_haze.py`（numpy の2次元の流体の計算。約13秒）。使い方は `vfx/vfx_haze.gd`
  - 2026-12-27 作成。外部の素材は使っていない
