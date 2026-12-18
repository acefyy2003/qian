# AR-02 室内 tileset（v0.1.4 P1）

> 本轮**只交付/导入 tileset + 索引 + 预览**：不做室内场景、不接 M04/M06/M07、不做柜台抢劫、不改 `city.json`/场景。

## 1. 文件

| 文件 | 规格 |
| --- | --- |
| `assets/art/kit/tiles/interior_tileset.png` | 512×320，16 列 × 10 行，32×32 px，0 间距，共 **160 格** |
| `assets/art/kit/tiles/interior_tileset.index.txt` | 每行 `(col,row) interior_*`，160 条，无重复 |
| `assets/art/kit/tiles/interior_preview.png` | 12×8 tile 样板房间（384×256），仅展示，不入游戏 |

- 透明 PNG-32；墙/家具外透明；1 px 描边 `#12141B`；室内更暖/低饱和；每个材质 ≤3 级明度。
- 地板不画外框，避免拼接出现 1 px 缝；墙/柜台保留描边。
- 墙、柜台、货架、家具可设 solid；地板/地毯/装饰不设（未来 TileSet 物理层）。
- 预览：`interior_preview.png` 同时展示商店（柜台、收银、货架、冰柜）与安全屋（床、桌、椅、沙发、门）。

## 2. 行规划（16×10 = 160）

| 行 | 内容 | 代表 tile |
| --- | --- | --- |
| 0 | 地板 | `floor_concrete_*`、`floor_wood_*`、`floor_tile_*`、`floor_carpet_*`、`floor_grating_*`、`floor_terrazzo_*`、`floor_rug_*`、`floor_wet` |
| 1 | 墙 | `wall_n/e/s/w`、四角、`wall_base_*`、`wall_wainscot_*` |
| 2 | 门/窗 | `door_single/double/glass/roller/security/elevator`、`window_a/b`、门框四向、`window_wide/shop` |
| 3 | 柜台/货架 | `counter_n/e/s/w`、四角、`cash_register`、`shelf_a/b/wall`、`fridge_a`、`freezer_a`、`rack_warehouse`、`crate_stack` |
| 4 | 家具 | `prop_table/table_round/chair/sofa/bed/crate/barrel/bin/desk/stool/lockers/toolbox/...` |
| 5 | 设备/装饰 | `prop_lamp/sign/vent/ac/pipe_h/pipe_v/panel/ceiling_light/...` |
| 6 | 地面贴花 | `decal_poster_*/graffiti_*/stain_*/mat/warning/arrow/number/oil/blood/...` |
| 7 | 垂直交通 | `stair_up/down/landing`、`elevator_door/call`、`exit_sign/door`、`ladder/ramp/hatch` 等 |
| 8 | 结构 | `struct_pillar/beam_h/beam_v/shadow/eave/column/cap/...` |
| 9 | 预留 | `reserved_01` ~ `reserved_16`（中性混凝土变体，不空缺） |

命名前缀：`interior_floor_* / interior_wall_* / interior_door_* / interior_counter_* / interior_prop_* / interior_decal_* / interior_stair_*`；索引文件中的名称已带完整前缀。

## 3. 索引格式

```text
# interior_tileset.index.txt  (col,row) name
(0,0) floor_concrete_a
(1,0) floor_concrete_b
...
(15,9) reserved_16
```

## 4. 导入设置

- `Compress Mode = Lossless`、`Mipmaps = off`、`Fix Alpha Border = on`、`Size Limit = 0`。
- 1:1 像素使用 `Nearest`，不要缩放采样；切图按 32 px 对齐。
- 已执行 `godot --headless --import`，`.import` 侧车文件随源码交付。

## 5. 未来接入点（本轮不执行）

| 位置 | 未来改动 |
| --- | --- |
| `assets/art/kit/tiles/interior_tileset.png` | 已交付 |
| `assets/art/kit/tiles/interior_tileset.index.txt` | 已交付 |
| `data/interior_style.json` | 未来定义房间风格/墙地组合/家具密度；本轮不创建 |
| `scenes/interior_sample.tscn` | 未来 1 室样板；本轮只做预览图 |
| `scripts/world/interior_builder.gd` | 未来室内生成/碰撞/出入口；本轮不写 |
| 小地图/相机 | 未来室内小地图/相机切换；本轮不做 |

## 6. 验收

- [x] 160 格、32 px、无缺格/紫块
- [x] 墙/门/柜台四向 + 四角
- [x] 地板无 1 px 外框缝；12×8 预览可读
- [x] 调色板/描边/明度符合规格
- [x] 索引 160 条、名称完整、无重复
- [x] 预览能看出商店/安全屋
- [x] 未被游戏引用、未改 `city.json`/场景
- [x] 导入设置正确、1:1 无模糊

生成器：`scripts/tools/gen_art_p1.gd`。
