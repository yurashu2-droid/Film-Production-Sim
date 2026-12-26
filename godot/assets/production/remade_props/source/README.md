# 作り直した小道具

正面は本物らしく、後ろに回ると作り物だとばれる、という決まりで作り直した小道具の元。画像は使わず、面の色だけ。外から持って来た素材は無い。

作り方（Blender 4.5、画面なし）：

```
cd godot/assets/production/remade_props/source
python dougu/bl.py train/build_train.py                  train/ に .blend と .glb ができる
python dougu/bl.py dougu/check.py train/train.blend      宙に浮いた部品・大きさ・三角形の数
HITO=1 COLS=2 python dougu/bl.py dougu/look.py train/train.blend train/v.png 700 -30,20 150,20 0,5 hito
```

できた .glb を `godot/assets/production/scrap/` の下の名前で置く。`dougu/bl.py` の中の Blender の場所は、この PC の物。

| フォルダ | ゲームのファイル | 種類 |
|---|---|---|
| console | S082_starship_console_rebuilt.glb | scrap_starship_console |
| train | S091_train_engine_front_rebuilt.glb | scrap_train |
| chicken | P043_rubber_chicken_rebuilt.glb | scrap_chicken |
| capsule | S093_space_capsule_rebuilt.glb | scrap_capsule |
| kiosk | S060_news_kiosk_rebuilt.glb | scrap_kiosk |
| bus | S090_bus_front_shell_rebuilt.glb | scrap_bus |
| duck | P049_rubber_duck.glb | scrap_duck |
| mushroom | S070_giant_mushroom_rebuilt.glb | scrap_mushroom |
| tree | S066_broadleaf_tree_rebuilt.glb | scrap_tree |
| cactus | S068_branch_cactus_rebuilt.glb | scrap_cactus |
| column | S011_foam_column_rebuilt.glb | scrap_column |
| fountain | S053_tiered_fountain_rebuilt.glb | scrap_fountain |
| idol | P031_ancient_idol.glb | scrap_idol |

- いちばん長い辺を、`production_scrap.gd` の `size` に合わせてゲームが伸び縮みさせる。
- 処理券の場所は `kit.py` の `fuda()` が入れる空の物 `DisposalTicketAnchor`。
- 当たり判定は `scripts/prop_shapes.gd`。重ねて見るのは `tools/collider_shots.gd`、持った時の見え方は `tools/prop_hold_shots.gd`。
