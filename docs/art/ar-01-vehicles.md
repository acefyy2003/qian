# AR-01 车辆补齐 4 张（v0.1.4 P1）

> 本轮**只交付/导入资产与规格**：不替换游戏内 van/SUV/帮派旧图，不新增 `tow` 数据/交通，不改碰撞，不改 `data/vehicles.json`。

## 1. 文件

| 资产 | 文件 | 画布 | 车身 | 朝向 | 锚点 | 未来碰撞 | 未来 `size` |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 厢式 van | `assets/art/kit/vehicles/car_van_utility.png` | 80×32 | 72×24 | 车头朝右 | (40,16) | 22×70 | [24,72] |
| 城市 SUV | `assets/art/kit/vehicles/car_suv_urban.png` | 64×32 | 56×24 | 车头朝右 | (32,16) | 22×54 | [24,56] |
| 帮派低趴车 | `assets/art/kit/vehicles/car_gang_lowrider.png` | 64×32 | 56×24 | 车头朝右 | (32,16) | 22×54 | [24,56] |
| 拖车 | `assets/art/kit/vehicles/truck_tow.png` | 96×32 | 88×24 + 吊臂/钩 | 车头朝右 | (48,16) | 22×86 | [24,88] |

- 全部 32 px 高，正好 1 条车道；车身两侧 4 px 安全边；阴影画进贴图（底部低 alpha 黑）。
- 1 px 描边 `#12141B`；每个材质 ≤3 级明度；无渐变/抗锯齿/照片纹理。
- 单帧，不做 8 向；引擎按 90° 倍数旋转，不允许 45° 斜切。
- 拖车后部 `TowHook` 锚点约 **(10,16)**，贴图中以黄色钩形标出；为 S03 预留。
- 预览：`docs/art/ar-01-rotations.png`（4 车 × 0/90/180/270，车道背景，无斜切）。

## 2. 调色板

| 资产 | 主色 | 暗部 | 高光 |
| --- | --- | --- | --- |
| van | `#D7D9DE` | `#9BA1A9` | `#E9EBEF` |
| SUV | `#5E7A5A` | `#3D523B` | `#728F6D` |
| 帮派 | `#6E2B7A` | `#4A1C53` | `#8A3C97`（红色腰线 `#C0392B`） |
| 拖车 | `#D98E2B` | `#9A5E17` | `#EDB04A`（吊臂 `#2E3138`，钩 `#F2C230`） |

共用：玻璃 `#BFE0EE` / `#B8D6E8`，轮胎 `#171A1F`，前灯 `#FFF2B0`，尾灯 `#FF5544`。

## 3. 导入设置（Godot）

- PNG-32 透明背景；`Compress Mode = Lossless`、`Mipmaps = off`、`Fix Alpha Border = on`、`Size Limit = 0`。
- 2D 使用 `CanvasItem.texture_filter = Nearest`（项目像素风），不要线性过滤。
- 已执行 `godot --headless --import`，`.import` 侧车文件随源码交付。

## 4. 未来接入点（本轮不执行）

| 位置 | 未来改动 |
| --- | --- |
| `data/vehicles.json` | 替换 `van/suv/gang` 的 `sprite`、`sprite_rotation_deg=-90`、`size`、`collision_size`；新增 `tow` 条目；速度/血量/权重保持不变 |
| `scripts/actors/vehicle.gd` | 沿用 `sprite_rotation_deg`、`collision_size`；拖车未来加 `TowHook` Marker 与挂接逻辑 |
| `spawner.gd` | van/SUV 可继续按 `traffic_weight` 生成；gang/tow 不加入普通交通 |
| i18n | 未来新增 `vehicle.tow`（拖车 / Tow Truck），743→744；本轮不加 |
| S03 | 未来用 `truck_tow` + `TowHook` + 拖拽物理；本轮不做 |

## 5. 验收

- [x] 4 张 PNG 尺寸/朝向/锚点正确（脚本生成 + 尺寸检查）
- [x] 导入无黑边/模糊（lossless、nearest、no mipmap）
- [x] 0/90/180/270 无斜切（`ar-01-rotations.png`）
- [x] 未来碰撞/size 规格表齐全
- [x] 调色板/描边/阴影符合比例
- [x] `data/vehicles.json`、场景、碰撞 diff 为空（未接入）
- [x] 拖车 `TowHook` 位置在规格与贴图中标注

生成器：`scripts/tools/gen_art_p1.gd`（确定性像素绘制，原创，无第三方素材）。
