# スタントの組み物

`biru_a.glb`・`biru_b.glb`・`biru_c.glb`：背丈ほどのハリボテのビル（2026-12-29、このゲームのために Blender のコードで作った自作の物。外の素材は使っていない）。
作るスクリプトは `source/build_biru.py`。当たり判定は `godot/scripts/prop_shapes.gd`、出し入れは `godot/scripts/features/stunt_sets.gd`。

- 立てる所は 幅 1.80 × 奥行 1.20、屋上の床の高さは 1.75、うしろの柵の上は 2.20（m）
- 材質 `mado`（窓）と `kanban`（看板）は、ゲームの中で光らせる
