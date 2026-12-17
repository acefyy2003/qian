# v0.1.2 美术 Phase 2A：建筑屋顶/立面、救护/巴士、90° 视觉吸附、夜间阴影

> 目标：在**不扩地图、不换角色、不做 8 向车辆、不做室内**的前提下，让城市从“地面有 tile、建筑仍是程序色块”提升到“POI 与两个分区有屋顶/南立面”，同时修掉车辆 45° 斜切与夜间大块硬阴影。
> 本文只写映射、行为、边界、验收，不写实现代码。所有 tile 名称以 `game-art-kit/art/tiles/city_tileset.index.txt` 为准。

---

## 0. 范围与总原则

### 0.1 覆盖范围

| 对象 | 本轮覆盖 | 不覆盖 |
| --- | --- | --- |
| 建筑 | **全部 15 个 POI 建筑** + `residential`（南滩）与 `docks`（铁港）两个分区的全部普通建筑 | `oldtown`、`downtown`、`neon` 的普通建筑仍程序绘制（POI 除外） |
| 屋顶 | 屋顶填充、四向包边、四角、天窗/通风/水箱/太阳能/楼梯间/污渍/管道/广告牌 | 多层屋顶/可进入屋顶/屋顶碰撞 |
| 立面 | 建筑**最南一行** 32 px 立面；窗/门/玻璃/卷帘/招牌底板/雨棚/涂鸦/壁灯 | 东/西/北三面立面、室内、多层立面堆叠 |
| 交通 | 救护车、巴士以稀有权重进入交通；数量上限、卡住回收 | 救护/巴士任务、警车/公交专用 AI、路线站点 |
| 车辆视觉 | 所有载具贴图吸附 0/90/180/270 | 8 向贴图、旧车替换、损毁三态 |
| 夜间 | 建筑阴影随夜色降低 + 柔化；保留路灯/窗光 | 全局光照重做、阴影贴图、动态光源系统、昼夜长度 |

### 0.2 总原则

1. **碰撞与玩法不变**：建筑 footprint、`StaticBody2D` 碰撞、POI 位置、任务目标、玩家路径不变；只改视觉。
2. **旧素材可回退**：`assets/art/` 旧图与 `BuildingNode._draw()` 程序绘制保留，数据开关可切回。
3. **先样板后铺开**：先做 1 栋 POI（涡轮工坊或 7 号仓库）+ 1 个 residential 街区，通过接缝/遮挡/夜景 Gate 后再铺全部 POI 与两个分区。
4. **不引入 shader/新光照系统**：Compatibility 渲染下只用 `CanvasModulate`、`Sprite2D`、`TileMapLayer`、`draw_*`。
5. **性能预算**：1280×720 软件渲染不低于 v0.1.1 的 37 FPS 的 90%（≥33 FPS）；新增 tile 层不得每帧重建。

---

## 1. 美术套件事实核对

### 1.1 `city_tileset` 第 5~9 行（80 格）

| 行 | 内容 | 本轮用途 |
| --- | --- | --- |
| 第 5 行 | 混凝土/金属/沥青/砾石屋顶；4 向包边；4 角 | 屋顶填充、包边、角落 |
| 第 6 行 | 天窗、检修口、通风、水箱、污渍、管道、太阳能、屋顶广告牌、落水管、楼梯间、补丁、排水口 | 屋顶细节 |
| 第 7 行 | 砖/混凝土素墙、窗、亮窗、门、玻璃幕墙、店面玻璃、雨棚、招牌底板、腰线 | 南立面主材 |
| 第 8 行 | 通风口、涂鸦、阳台、卷帘窗、暗窗、落水管、电表、壁灯、铁门、车库门、店招、檐口、条纹雨棚、柱子 | 南立面细节/POI |
| 第 9 行 | 草皮、砖基、檐口、霓虹店招、双开玻璃门、圆窗、深色瓷砖、卷帘、门楣、宽阳台、石阶、栏杆、坡道 | POI 入口/霓虹/台阶 |

### 1.2 套件没有的东西（不要假装有）

| 缺失 | 结论 |
| --- | --- |
| van / SUV / 帮派车贴图 | 本轮不替换；继续用旧图；列为 P1 新美术 |
| 8 向车辆贴图 | 本轮不做；只做 90° 视觉吸附 |
| 室内 tileset | 本轮不做室内 |
| 多层建筑立面/屋顶 | 本轮只做单层屋顶 + 最南一行立面 |
| 建筑损毁态/施工态 | 本轮不做 |

---

## 2. 建筑屋顶/立面混合接入

### 2.1 数据：新增 `data/building_style.json`

新增一个只读数据文件，避免把 tile 名字写死在代码里。建议结构：

```json
{
  "enabled_districts": ["residential", "docks"],
  "apply_to_poi": true,
  "fallback_procedural": true,
  "facade_height_tiles": 1,
  "roof_detail_density": 0.12,
  "max_roof_details": 6,
  "shadow": {
    "day_alpha": 0.26,
    "night_alpha": 0.08,
    "soft_layers": 3,
    "offset": [6, 6]
  },
  "styles": {
    "oldtown": {
      "roof_fill": ["roof_tar_a", "roof_conc_a", "roof_conc_b"],
      "roof_edge": ["roof_edge_n", "roof_edge_s", "roof_edge_w", "roof_edge_e"],
      "roof_corner": ["roof_corner_nw", "roof_corner_ne", "roof_corner_sw", "roof_corner_se"],
      "facade": ["wall_brick_plain", "wall_brick_window", "wall_brick_door", "wall_trim"],
      "facade_details": ["wall_graffiti_a", "wall_balcony", "wall_window_shut", "wall_pipe_v", "wall_meter", "wall_light"],
      "night_windows": ["wall_brick_window_lit"]
    },
    "residential": {
      "roof_fill": ["roof_tar_a", "roof_tar_b", "roof_gravel_a"],
      "roof_edge": ["roof_edge_n", "roof_edge_s", "roof_edge_w", "roof_edge_e"],
      "roof_corner": ["roof_corner_nw", "roof_corner_ne", "roof_corner_sw", "roof_corner_se"],
      "facade": ["wall_brick_plain", "wall_brick_window", "wall_brick_door", "wall_conc_plain"],
      "facade_details": ["wall_balcony", "wall_window_shut", "wall_light", "awning_stripe_a", "wall_graffiti_b"],
      "night_windows": ["wall_brick_window_lit"]
    },
    "downtown": {
      "roof_fill": ["roof_conc_a", "roof_metal_a", "roof_metal_b"],
      "roof_edge": ["roof_edge_n", "roof_edge_s", "roof_edge_w", "roof_edge_e"],
      "roof_corner": ["roof_corner_nw", "roof_corner_ne", "roof_corner_sw", "roof_corner_se"],
      "facade": ["wall_conc_plain", "wall_office_glass", "wall_office_door", "wall_trim"],
      "facade_details": ["column", "wall_meter", "wall_light", "wall_sign_blank"],
      "night_windows": ["wall_office_glass_lit", "wall_conc_window_lit"]
    },
    "neon": {
      "roof_fill": ["roof_metal_a", "roof_tar_a", "roof_conc_b"],
      "roof_edge": ["roof_edge_n", "roof_edge_s", "roof_edge_w", "roof_edge_e"],
      "roof_corner": ["roof_corner_nw", "roof_corner_ne", "roof_corner_sw", "roof_corner_se"],
      "facade": ["wall_shop_glass", "wall_brick_plain", "wall_shop_sign", "wall_trim"],
      "facade_details": ["shop_neon_red", "shop_neon_cyan", "wall_marquee", "wall_awning_red", "wall_awning_cyan"],
      "night_windows": ["wall_office_glass_lit", "wall_brick_window_lit"]
    },
    "docks": {
      "roof_fill": ["roof_metal_a", "roof_metal_b", "roof_gravel_a"],
      "roof_edge": ["roof_edge_n", "roof_edge_s", "roof_edge_w", "roof_edge_e"],
      "roof_corner": ["roof_corner_nw", "roof_corner_ne", "roof_corner_sw", "roof_corner_se"],
      "facade": ["wall_conc_plain", "wall_conc_window", "wall_door_metal", "wall_door_garage"],
      "facade_details": ["wall_vent", "wall_pipe_v", "wall_graffiti_a", "wall_shop_shutter", "wall_meter"],
      "night_windows": ["wall_conc_window_lit"]
    }
  },
  "roof_details": ["skylight", "roof_hatch", "roof_vent", "roof_tank", "roof_stain_a", "roof_stain_b", "roof_pipe_h", "roof_pipe_v", "solar_a", "solar_b", "roof_billboard", "roof_patch", "roof_drain"],
  "poi_facade": {
    "safehouse": ["wall_brick_door", "wall_brick_window", "wall_light"],
    "gunshop": ["wall_shop_glass", "wall_door_metal", "wall_shop_sign"],
    "shop": ["wall_shop_glass", "wall_shop_sign", "wall_awning_red"],
    "hospital": ["wall_office_glass", "door_double_glass", "wall_light"],
    "club": ["wall_shop_glass", "shop_neon_red", "shop_neon_cyan", "wall_marquee"],
    "cafe": ["wall_shop_glass", "wall_awning_cyan", "wall_light"],
    "police": ["wall_conc_plain", "door_double_glass", "wall_sign_blank"],
    "warehouse": ["wall_door_garage", "wall_door_metal", "wall_vent"],
    "pier": ["wall_shop_shutter", "wall_conc_plain", "wall_light"],
    "garage": ["wall_door_garage", "wall_door_metal", "wall_vent"],
    "gas": ["wall_shop_glass", "wall_awning_red", "wall_sign_blank"],
    "pawn": ["wall_shop_glass", "wall_door_metal", "wall_sign_blank"],
    "construction": ["wall_graffiti_a", "wall_graffiti_b", "wall_shop_shutter"],
    "food": ["wall_awning_cyan", "shop_neon_cyan", "wall_shop_glass"]
  }
}
```

**字段规则**

| 字段 | 含义 |
| --- | --- |
| `enabled_districts` | 普通建筑启用 tile 化的分区；本轮固定 `residential`、`docks` |
| `apply_to_poi` | 所有 POI 建筑无论分区都启用 |
| `fallback_procedural` | 尺寸不合法/数据缺失/开关关闭时回退 `BuildingNode._draw()` |
| `facade_height_tiles` | 南立面高度，本轮固定 1 |
| `roof_detail_density` | 每 tile 生成屋顶细节的概率基数；实际按 `seed` 确定性 |
| `shadow` | 建筑阴影参数，见 §5 |
| `styles` | 每个分区的主材/细节/亮窗 tile 名称 |
| `poi_facade` | 按 POI 类型覆盖立面主材；缺省用分区 `facade` |

> 如果开发认为新增文件增加加载成本，可把同结构放进 `city.json` 的 `building_art` 字段；但字段名与语义必须一致，二选一，不要两处维护。

### 2.2 建筑视觉算法（必须按此顺序）

1. **判定是否 tile 化**：`apply_to_poi` 且建筑有 `poi` → 是；否则 `style` 在 `enabled_districts` → 是；否则回退程序绘制。
2. **取视觉 tile 矩形**：用建筑的 `tile_rect`（不是 4 px 内缩的 `rect`），裁剪到 `32×32` 网格；若宽或高 `< 2 tile`，回退程序绘制。
3. **屋顶填充**：除去最南一行立面、四向 1 tile 包边、四角，剩余内部用 `roof_fill` 随机（按 `seed` 确定性）。
4. **包边与角落**：北/南/西/东各 1 tile 用 `roof_edge_n/s/w/e`；四角用 `roof_corner_*`。包边只画在屋顶区域，不覆盖立面。
5. **南立面**：最南 1 tile 行用 `facade` 主材；按 `seed` 与 POI 类型选择窗/门/玻璃/卷帘；POI 入口尽量落在建筑中心附近，与现有 `BuildingNode` 的门/招牌位置一致。
6. **立面细节**：从 `facade_details` 选 1~3 个非门位置；不要遮挡 POI 招牌文字；不要放在玩家出生点正前方。
7. **屋顶细节**：从 `roof_details` 按 `roof_detail_density` 选 0~`max_roof_details` 个；避开包边、四角、南立面、广告牌/招牌区域；同类细节不重复超过 2 个。
8. **POI 招牌**：保留现有 `BuildingNode` 的黑色招牌带 + 彩色描边 + 文字；底材用 `wall_sign_blank` 或 `wall_shop_sign`；文字必须在招牌带内，不压窗/门。
9. **阴影**：由 `BuildingNode` 绘制（不放进 tile 层），参数见 §5；阴影不覆盖南立面文字。
10. **小地图**：继续用 `city.buildings[].rect/color` 生成，不因 tile 化改变；小地图建筑颜色可略微调整以匹配屋顶主色，但不是必须。

### 2.3 尺寸与接缝规则

| 情况 | 处理 |
| --- | --- |
| 建筑宽/高不是 32 倍数 | 视觉 rect 向内吸附到完整 tile；剩余 1~31 px 用屋顶主色/深色檐口补齐，不留透明缝 |
| 宽或高 < 64 px（<2 tile） | 回退程序绘制，避免只有立面没有屋顶 |
| 建筑只有 2 tile 高 | 北包边 + 南立面，中间无填充；仍可用 |
| 建筑与相邻建筑贴合 | 各自画包边；接缝处允许 1 px 深色檐口，不允许透出地面 |
| 建筑底边与 sidewalk 重叠 | 立面底边对齐建筑 `rect` 底边；不向 sidewalk 外扩 |
| POI 建筑招牌带 | 固定在建筑南侧底部 18~26 px；立面 tile 在其后绘制 |

### 2.4 分层与 Y-sort

| 层 | z_index | 内容 |
| --- | --- | --- |
| 地面 | -10 | 现有 `Ground` TileMapLayer |
| 屋顶 | -3 | 屋顶填充/包边/角落/屋顶细节（静态 TileMapLayer） |
| 建筑阴影/招牌/文字 | -2 | `BuildingNode`（保留现有节点） |
| 南立面 | -1 | 立面 tile（静态 TileMapLayer 或 BuildingNode 子层） |
| 道具/角色/车辆 | 1~5 | 现有 Y-sort |

- 玩家不能进入建筑，因此不需要把立面加入 Y-sort；玩家在建筑南侧时 z=3，会正确盖住立面下沿。
- 不要改变 `building_root.z_index` 与碰撞层；否则会影响现有遮挡/射线。
- 如果采用单 `TileMapLayer`，屋顶与立面可分两个 layer；不要为每栋建筑创建一个 TileMapLayer。

### 2.5 夜间亮窗

| 条件 | 行为 |
| --- | --- |
| `night_factor < 0.45` | 使用日间窗/玻璃 tile |
| `night_factor >= 0.45` | 立面窗按 `night_windows` 替换为亮窗；每栋建筑只替换立面行，不替换屋顶 |
| 切换 | 只在跨越 0.45 阈值时替换一次，不每帧重建 |
| POI | 夜店/商店/医院优先亮窗；仓库/工地可保持暗窗，避免全城一样亮 |
| 性能 | 只改立面 layer 的 cell，不重建整座城市 |

### 2.6 实现边界（不要做）

- 不要改 `city.json` 的建筑 footprint、POI `block`、碰撞矩形；不要新增/删除 POI。
- 不要做多层屋顶、可进入屋顶、屋顶碰撞、屋顶道具拾取。
- 不要做东/西/北立面；不要做 45° 等距。
- 不要给每栋建筑创建独立 `TileMapLayer`/大量 `Sprite2D`；优先静态 tile layer。
- 不要用非整数缩放/旋转 tile；不要开 mipmap/线性过滤。
- 不要把 POI 名称写进 tile 图；招牌文字仍由 `BuildingNode` 绘制。
- 不要删除程序绘制代码；保留 `fallback_procedural` 开关。

---

## 3. 救护车/巴士进入交通

### 3.1 数据增量（`data/vehicles.json`）

为每种载具增加交通画像字段；已有 `ambulance`、`bus` 条目继续使用现有贴图/碰撞/参数。

| 字段 | 适用 | 建议值 | 含义 |
| --- | --- | --- | --- |
| `traffic_weight` | 全部交通类型 | sedan 30、sedan2 24、taxi 18、suv 14、van 9、ambulance 3、bus 2 | 加权随机权重；总和不要求 100，按权重归一 |
| `traffic_max_near` | ambulance/bus | ambulance 1、bus 1 | 玩家 2200 px 内同类型上限 |
| `long_vehicle` | bus | true | 长车逻辑：路口直行偏好、卡住回收更快 |
| `arterial_only` | bus | true | 只在主干道生成/转弯 |
| `straight_bias` | bus | 0.8 | 路口继续直行概率 |
| `min_segment_tiles` | bus | 18 | 转弯后路段至少 18 tile，否则直行 |
| `stuck_despawn` | bus | 8.0 | 卡住超过 8 s 回收 |
| `traffic_speed_scale` | bus | 0.85 | 交通巴士比玩家驾驶略慢，减少追尾 |

> `sedan/sedan2/taxi/suv/van` 可只加 `traffic_weight`；`ambulance/bus` 加完整画像。不要给 `police` 加交通权重（警车由通缉系统生成）。

### 3.2 生成规则

| 编号 | 行为 |
| --- | --- |
| B09-1 | 交通生成从固定数组改为按 `traffic_weight` 加权；权重为 0/缺失的类型不生成。 |
| B09-2 | 救护车权重 3%、巴士 2%；玩家 2200 px 内同类型不超过 1 辆。 |
| B09-3 | 巴士只在 `roads_h/roads_v` 的主干道（建议索引 0/3/6，即外环、中央、另一外环）生成；救护车不限。 |
| B09-4 | 巴士在路口 80% 直行；需要转弯时，下一段长度 <18 tile 则改为直行；无法直行时选择另一方向。 |
| B09-5 | 巴士卡住（速度 <26 px/s 持续 8 s）自动回收；不留下永久堵路。 |
| B09-6 | 救护车/巴士不参与任务载具生成；任务 `spawn_vehicle` 仍按 id 精确生成。 |
| B09-7 | 救护车/巴士可被玩家抢/驾驶；车门/碰撞/车灯沿用现有 Vehicle 逻辑。 |
| B09-8 | 交通总数仍受 `max_traffic=20` 限制；新增类型不得把总数抬高。 |
| B09-9 | 玩家远离 3400 px 的交通仍按现有规则回收；长车回收距离可提前到 3000 px。 |
| B09-10 | 生成失败/位置被占时跳过本次，不重试到死循环。 |

### 3.3 验收标准（AC-ART2-07/08）

| 步骤 | 断言 |
| --- | --- |
| 1. 新游戏，驾车沿主干道行驶 2 分钟 | 至少看到 1 辆救护车、1 辆巴士；不是每屏都有 |
| 2. 同屏统计 | 救护车 ≤1、巴士 ≤1；交通总数 ≤20 |
| 3. 巴士过路口 | 优先直行；转弯不骑上人行道/不卡在路口超过 8 s |
| 4. 故意把巴士堵在路口 | 8 s 内回收；道路恢复通行 |
| 5. M01/M02 任务路线 | 救护/巴士不堵死车库/仓库/码头入口；任务可完成 |
| 6. 抢巴士/救护车 | 可上车、可驾驶、碰撞/车灯正常 |
| 7. 性能 | 同屏 20 车（含 1 巴士）1280×720 软件渲染 ≥33 FPS |
| 8. 冒烟 | `traffic_ambulance_bus` PASS |

### 3.4 实现边界

- 不要做公交站点/线路/乘客上下车；巴士只是稀有交通。
- 不要改警察/任务载具生成；不要给救护车加鸣笛任务逻辑。
- 不要为巴士新增贴图；使用现有 `bus_city.png`（120×24，朝右）。
- 不要拉长/放大巴士贴图；碰撞用 `collision_size [22,118]`，不要用 `size` 当碰撞。

---

## 4. 90° 视觉吸附

### 4.1 问题与目标

- 现状：车体物理旋转连续，贴图也连续旋转；非 0/90/180/270 时像素斜切、边缘糊。
- 目标：**物理连续、视觉离散**。车怎么开不变，贴图只在四个方向间切换；消除 45° 斜切，不引入新贴图。

### 4.2 期望行为

| 编号 | 行为 |
| --- | --- |
| B10-1 | 车辆物理 `rotation` 仍连续；速度、转向、碰撞、漂移、上下车全部不变。 |
| B10-2 | 贴图视觉角度吸附到最近的 90° 倍数（0/90/180/270），再加现有 `sprite_rotation_deg` 偏移。 |
| B10-3 | 吸附带 3° 回差，避免在 45° 边界抖动/闪烁；进入 47.5° 才切，回到 42.5° 才切回。 |
| B10-4 | 车灯/光锥跟随视觉朝向，不跟随连续物理角度；否则 45° 时车灯斜照、车身正放。 |
| B10-5 | 倒车时贴图仍朝车头方向；不因速度符号翻转。 |
| B10-6 | 交通车/警车/玩家驾驶车/任务车全部生效；步行角色不受影响。 |
| B10-7 | 载具存档保存物理 `rotation`，不保存视觉角度；读档后按物理角度重新吸附。 |
| B10-8 | 默认开启；不新增设置 UI。调试可留内部开关，但发布版不暴露。 |
| B10-9 | 吸附后贴图不缩放、不插值、不混合；保持 Nearest。 |

### 4.3 分层建议

| 节点 | 旋转 | 内容 |
| --- | --- | --- |
| `Vehicle`（CharacterBody2D） | 连续物理角 | 碰撞、速度、驾驶逻辑 |
| `visual_root`（Node2D 子节点） | 吸附角 | 车身贴图、车灯、光锥、警灯 |
| `CollisionShape2D` | 不随视觉旋转 | 保持现有碰撞 |

- 现有 `sprite.rotation = deg_to_rad(sprite_rotation_deg)` 改为“视觉根旋转 + 贴图偏移”；不要直接把贴图放在物理体下继续连续旋转。
- 车灯位置/朝向按视觉根方向计算；不要保留在世界坐标连续角。

### 4.4 验收标准（AC-ART2-09/10）

| 步骤 | 断言 |
| --- | --- |
| 1. 驾驶轿车缓慢转向 0→45→90° | 贴图只在 0/90 切换；无 45° 斜切；物理轨迹连续 |
| 2. 在 45° 附近来回微调 | 不抖动/不闪烁（3° 回差生效） |
| 3. 倒车 | 贴图仍朝车头；不翻转 |
| 4. 车灯夜间 | 光锥与贴图朝向一致；不斜照 |
| 5. 警车追逐 | 警车贴图四向；警灯/警笛正常 |
| 6. 任务车/M02 目标车 | 视觉吸附正常；检查点读档后朝向正确 |
| 7. 存档/读档 | 物理朝向恢复；视觉角度重新吸附；不出现 45° |
| 8. 冒烟 | `vehicle_visual_snap` PASS |

### 4.5 实现边界

- 不要做 8 向贴图；不要用 45° 旋转“补间”。
- 不要改车辆物理参数、碰撞尺寸、转向速度。
- 不要把视觉吸附应用到角色/武器/特效；只用于载具。
- 不要保存视觉角度到存档；避免旧档不一致。

---

## 5. 夜间阴影修正

### 5.1 问题

- `BuildingNode._draw()` 画 `Rect2(Vector2(12, 18), size)`、黑色 alpha 0.26 的硬边阴影；夜间 `CanvasModulate` 把整体压暗后，阴影区域接近全黑，覆盖路口/公园，形成“大块硬边”。
- 现有路灯 glow 只在灯附近，无法救回整片阴影。

### 5.2 期望行为

| 编号 | 行为 |
| --- | --- |
| B11-1 | 建筑阴影方向统一右下 `(6,6)`，不再用 `(12,18)` 的大偏移。 |
| B11-2 | 阴影 alpha 随 `night_factor` 从白天 0.26 降到夜间 0.08；不是固定 0.26。 |
| B11-3 | 阴影用 3 层递减 alpha 柔化边缘（总 alpha 不超过目标值），不再单层硬边。 |
| B11-4 | 夜间 `night_factor > 0.7` 时，阴影不得覆盖整条道路交叉口；路口/斑马线仍可辨认。 |
| B11-5 | 路灯 glow 在夜间可见；必要时把 glow alpha 从 0.55 提到 0.65~0.7、scale 1.6→1.8；不新增光源系统。 |
| B11-6 | 建筑亮窗按 §2.5 出现；夜间建筑轮廓仍可读，不变成纯黑块。 |
| B11-7 | 白天阴影不消失；只是比 v0.1.1 更柔和、偏移更小。 |
| B11-8 | 阴影修正不改变碰撞、POI 位置、任务标记、玩家可见度逻辑。 |
| B11-9 | 只改建筑阴影与路灯 glow；不改 `DAY_LENGTH`、不改开局时间、不改天气。 |

### 5.3 参数建议

| 参数 | 白天 | 夜间 | 说明 |
| --- | --- | --- | --- |
| 阴影 alpha | 0.26 | 0.08 | 线性随 `night_factor` 插值 |
| 偏移 | (6,6) | (6,6) | 统一右下 |
| 柔化层 | 3 | 3 | 每层扩大 4~6 px，alpha 递减 |
| 路灯 glow alpha | 0 | 0.65~0.7 | 现有 `ChunkManager.set_night` |
| 路灯 glow scale | 1.6 | 1.8 | 只夜间放大 |

### 5.4 验收标准（AC-ART2-05/06）

| 步骤 | 断言 |
| --- | --- |
| 1. 23:30 站在十字路口 | 斑马线/车道线可辨认；无整块黑色矩形盖住路口 |
| 2. 23:30 站在公园 | 树木/长椅/路径可读；不是全黑 |
| 3. 12:00 同一位置 | 阴影仍存在但更柔和；不消失、不反向 |
| 4. 建筑南侧行走 | 南立面/招牌不被阴影吞掉；文字可读 |
| 5. 切换 18:00→23:30→06:00 | 阴影 alpha 平滑变化；无突变闪烁 |
| 6. 性能 | 夜间同场景不低于白天 FPS 的 90% |
| 7. 截图 | `18_夜间大阴影.png` 同位置对照，新图路口亮度明显提升 |
| 8. 冒烟/手动 | 截图对照通过；不要求自动像素断言 |

### 5.5 实现边界

- 不要全局提高 `CanvasModulate` 亮度来“解决”阴影；会破坏夜间氛围。
- 不要给每个建筑加 `PointLight2D`；Compatibility 光源数量有限，性能风险大。
- 不要删除阴影；白天需要建筑体积感。
- 不要改昼夜长度/开局时间（V111-15 仍 P1）。
- 不要用 shader 做软阴影；用多层 `draw_rect` 即可。

---

## 6. 接入顺序与 Gate

### 6.1 顺序

```
G1 样板：1 栋 POI（涡轮工坊/7 号仓库）+ 1 个 residential 街区
   ├─ 屋顶填充/包边/角落
   ├─ 南立面/门/窗
   ├─ POI 招牌/文字
   └─ 夜景（亮窗 + 阴影）
        ↓ 通过接缝/遮挡/夜景/性能
G2 全部 15 个 POI 建筑
        ↓
G3 residential 全分区
        ↓
G4 docks 全分区
        ↓
G5 救护/巴士交通（可与 G1~G4 并行）
G6 90° 视觉吸附（可与 G1~G4 并行）
G7 夜间阴影全局参数（依赖 G1 的 BuildingNode 改造）
```

### 6.2 Gate 检查表

| Gate | 检查 | 不通过就停 |
| --- | --- | --- |
| G1 | 1 栋 POI + 1 街区：无接缝、无地面透出、招牌不压门、夜景可读 | 不铺全城 |
| G2 | 15 POI：每类招牌/入口可读；医院/警局/夜店/仓库辨识度 | 不铺普通建筑 |
| G3 | residential：屋顶不重复单调；南立面无穿帮 | 不进 docks |
| G4 | docks：仓库/码头/车库立面正确；集装箱道具不穿模 | 不进交通/吸附验收 |
| G5 | 救护/巴士：出现率、上限、路口、卡住回收、任务路线 | 不调高权重 |
| G6 | 90°：无斜切、无抖动、车灯一致、存档正确 | 不回退连续旋转 |
| G7 | 夜间：路口/公园可读、白天阴影仍在、性能达标 | 不继续调亮 |

### 6.3 性能与回退

- 每个 Gate 记录 1280×720 软件渲染 FPS（同位置、同时刻、静止 10 s）。
- 新 tile 层加载后，首帧可有一次构建；之后不得每帧重建。
- 若 FPS <33 或内存持续增长：先减少屋顶细节密度、再减少亮窗替换、最后回退普通建筑 tile 化；POI 优先保留。
- 回退开关：`building_style.json.enabled_districts=[]` 且 `apply_to_poi=false` 时，全部回退程序绘制；不改代码即可回退视觉。

---

## 7. 本轮明确不做的美术项

| 项 | 原因 | 去向 |
| --- | --- | --- |
| 8 向车辆贴图 | 套件没有；64 张新图 | P2 |
| van/SUV/帮派车替换 | 套件没有；需新美术 | P1 |
| 车辆损毁三阶段 | 每车型 3 态新美术 | P2 |
| 室内 tileset/室内样板 | 需要新美术/场景/相机/小地图 | P1/P2 |
| 多层建筑/可进入屋顶 | 超出混合方案 | P2 |
| 建筑生成器全面 tile 化 | 等于重写城市渲染 | P2 |
| 全局光照/阴影贴图/动态光源 | Compatibility 性能与工作量 | P2 |
| 昼夜长度/08:00 开局 | 与夜间验收耦合 | P1（V111-15） |
| 公交站点/线路/乘客 | 需要新系统 | P2 |
| 电台/音乐扩展 | 需要原创音频资产 | P2 |

---

## 8. 验收证据清单

| 证据 | 内容 |
| --- | --- |
| `shots/poi_garage_roof.png` | 涡轮工坊屋顶/立面/招牌 |
| `shots/poi_warehouse_roof.png` | 7 号仓库车库门/卷帘/屋顶 |
| `shots/residential_block.png` | 南滩街区屋顶群/接缝 |
| `shots/docks_block.png` | 铁港街区屋顶/仓库立面 |
| `shots/night_intersection.png` | 23:30 路口可读性 |
| `shots/night_park.png` | 23:30 公园可读性 |
| `shots/day_shadow.png` | 12:00 阴影对照 |
| `shots/ambulance_bus_traffic.png` | 救护/巴士在交通中 |
| `shots/vehicle_45_before_after.png` | 45° 斜切前后对照 |
| `shots/vehicle_snap_directions.png` | 0/90/180/270 四向 |
| `perf/art2a_fps.txt` | 各 Gate 位置/时刻/FPS |
