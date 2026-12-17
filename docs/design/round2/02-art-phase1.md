# 美术 Phase 1 接入方案

> 素材来源：共享盘 `game-art-kit/art/`（64 张 PNG，原创）
> 规范来源：`game-art-kit/docs/art/style-guide.md`、`import-guide.md`
> 目标：把 v0.1.0 的“程序占位”替换为统一像素风，同时**不破坏**现有碰撞、锚点、动画与手感。
> 原则：**接入，不是覆盖。** 新素材放入独立目录，旧素材保留一版，按 Gate 分批替换。

---

## 1. 基线差异总表（实测尺寸）

| 类别 | v0.1.0 工程 | 美术套件 | 差异/风险 |
| --- | --- | --- | --- |
| 角色 | 64×32，2 帧，单朝向，`Sprite2D` 随移动/瞄准旋转 | 256×128，8 列×4 行，帧 32×32；4 方向；idle×2 / walk×4 / shoot×2 | 节点类型、动画状态、朝向、锚点、枪口全部要改 |
| 车辆 | 48×96 ~ 60×136（van/suv 为 52×100/104），车头朝上，连续旋转 | 64×32（轿车）/ 80×32（救护）/ 96×32（货车）/ 128×32（巴士），车头朝右 | 需 -90° 贴图旋转、碰撞长宽互换、车灯位置调整 |
| 地面 tile | 256×256，8×8 图集，64 格，使用 28 个 id | 512×320，16×10 图集，160 格 | 图集列数、id→坐标映射、部分材质缺失（草/砖）需替换表 |
| 道具 | 17 种单图，原点居中 | 512×256，8×4 个 64×64 单元，27 个道具，锚点底部中心 `(32,58)` | 需 AtlasTexture + `offset=(0,-26)`；`container` 无对应 |
| UI | `StyleBoxFlat` + `_draw_*` 程序绘制；星 28×28 放大到 48；小地图 300×300 方形 | 九宫格 panel/button、320×28 条、32×32 星、224 小地图框 + 192 圆形遮罩、24×24 图标、32×32 准星 | 主题、HUD 布局、小地图结构、图标体系 |
| 特效 | `muzzle.png` 单帧、`smoke.png` 单帧、爆炸用圆形 glow 叠加 | 4/4/6/6 帧序列；32/32/32/64 px | 改 `AnimatedSprite2D` + 混合模式 + 播完释放 |

---

## 2. 导入与工程设置（一次性）

### 2.1 目录落位（避免覆盖旧图）

新素材统一放入：

```
res://assets/art/kit/
  characters/chr_player.png, chr_cop.png, chr_civilian_a.png,
             chr_civilian_b.png, chr_thug.png, chr_paramedic.png
  vehicles/car_sedan_silver.png, car_sedan_blue.png, car_sports_red.png,
           car_taxi.png, car_police.png, car_ambulance.png,
           truck_box.png, bus_city.png
  tiles/city_tileset.png, city_props.png,
        city_tileset.index.txt, city_props.index.txt
  ui/ui_*.png
  weapons/icon_*.png, weapons_icons_sheet.png
  fx/fx_*.png
```

- 旧文件继续保留在 `res://assets/art/*.png`，作为 Gate 回退与对照；v0.1.2 再删除。
- `contact_sheet.png`、`preview_mock_scene.png` **不进包**（导出排除）。
- 新增 `res://assets/art/kit/README-ASSETS.txt`（可选）记录来源与用途，不写进游戏。

### 2.2 PNG 导入参数（逐张）

| 参数 | 值 |
| --- | --- |
| Compress Mode | `Lossless` |
| Mipmaps | `off` |
| Fix Alpha Border | `on` |
| Detect 3D → Compress To | `Disabled`（当前 `.import` 为 `1`，需改 `0`） |
| Size Limit | `0` |
| Filter | `Nearest`（项目默认） |

### 2.3 项目设置

| 设置 | 当前 | 目标 |
| --- | --- | --- |
| `rendering/textures/canvas_textures/default_texture_filter` | `0`（Nearest） | 保持 |
| `rendering/2d/snap/snap_2d_transforms_to_pixel` | `true` | 保持 |
| `rendering/2d/snap/snap_2d_vertices_to_pixel` | 缺失 | 设为 `true` |
| `rendering/anti_aliasing/quality/msaa_2d` | `0` | 保持 |
| `display/window/stretch/mode` | `canvas_items` | 保持 |
| `display/window/stretch/aspect` | `expand` | 保持 |
| `display/window/size/viewport_*` | `1920×1080` | 保持 |

> 任何节点若单独被改为 Linear，必须在该节点设 `texture_filter = Nearest`。像素素材禁止非整数缩放。

---

## 3. 角色接入

### 3.1 帧表与动画

`chr_<role>.png`：256×128，8 列×4 行，帧 32×32。

| 行 | 方向 | 列 0–1 | 列 2–5 | 列 6–7 |
| --- | --- | --- | --- | --- |
| 0 | down（面向镜头） | idle | walk | shoot |
| 1 | left（左侧） | idle | walk | shoot |
| 2 | right（右侧） | idle | walk | shoot |
| 3 | up（背对镜头） | idle | walk | shoot |

- 帧率：idle 2 fps（循环）、walk 8 fps（循环）、shoot 12 fps（单次）。
- 冲刺：walk 的 `speed_scale = 1.4`，不新增帧。
- 左向直接使用 left 行（不 flip），保证枪口/碰撞左右一致。
- 近战/投掷复用 shoot 行：拳/球棒挥击、手雷投掷都由 shoot 0→1 表达。

### 3.2 角色与外观映射

| 旧资源/阵营 | 新资源 | 变体/染色 | 说明 |
| --- | --- | --- | --- |
| `player.png` | `chr_player` | 无 | 玩家 |
| `cop.png` / `faction=="cop"` | `chr_cop` | 无 | 警察 |
| `swat.png` / `faction=="swat"` | `chr_cop` | `modulate(0.55,0.62,0.82)` | 无 SWAT 专属图；深蓝染色区分 |
| `gang.png` / `faction=="gang"` | `chr_thug` | 无 | 帮派 |
| `worker.png` / `faction=="robber"` | `chr_thug` | `modulate(0.95,0.75,0.70)` | 劫匪用暖色染色 |
| `ped_1..5.png` | `chr_civilian_a/b` | 6 种染色，见下表 | 平民外观保持 5~6 种 |
| 无 | `chr_paramedic` | 无 | 医院/救护员，P1 可选生成 |

平民染色变体（保持低饱和，避免与玩家青撞色）：

| 变体 | 贴图 | modulate |
| --- | --- | --- |
| 0 | `chr_civilian_a` | `(1,1,1)` |
| 1 | `chr_civilian_b` | `(1,1,1)` |
| 2 | `chr_civilian_a` | `(0.90,0.90,0.95)` |
| 3 | `chr_civilian_b` | `(0.95,0.90,0.85)` |
| 4 | `chr_civilian_a` | `(1.00,0.92,0.85)` |
| 5 | `chr_civilian_b` | `(0.90,0.95,0.90)` |

### 3.3 节点与锚点改造

| 项 | 旧值 | 新值 |
| --- | --- | --- |
| 节点类型 | `Sprite2D` | `AnimatedSprite2D`（`SpriteFrames` 资源） |
| `centered` | `true` | `true` |
| `offset` | `(0,-2)` | `(0,-13)`（脚底 `(16,29)` − 帧中心 `(16,16)`） |
| 节点原点 | 近似身体中心 | **脚底**（与 tile/地面/道具一致） |
| 碰撞体 | `CircleShape2D r=11`，位置 `(0,6)`（玩家） | `r=11`，位置 `(0,-5)`（覆盖脚部上方身体） |
| 碰撞体（行人） | `r=10`，位置 `(0,6)` | `r=10`，位置 `(0,-5)` |
| 阴影 | 无 | 素材内已含脚下椭圆阴影，不再额外加 |
| 拾取物偏移 | 行人 `+ (0,12)` | 改为 `+ (0,2)`（脚底附近） |

> 验收时必须做“脚底对齐”截图：角色站在人行道砖中心，脚底与 tile 中心重合，走上/走下路缘不悬空、不陷地。

### 3.4 方向与动画状态机

| 状态 | 触发 | 动画 | 方向选择 |
| --- | --- | --- | --- |
| idle | 速度 < 24 px/s 且不在射击 | `idle_<dir>` | 最后朝向 |
| walk | 速度 ≥ 24 px/s | `walk_<dir>` | 移动方向的主轴（|dx|>|dy| 取左右，否则上下；相等保持上一方向） |
| shoot | 开火/挥击/投掷 | `shoot_<dir>`（单次） | **瞄准方向所在的 4 象限**；播放结束回到 idle/walk |
| hurt/dead | 受击/死亡 | 保持最后帧 + 旋转 90° + 染色 | 沿用旧表现 |

- 开火后 0.4 s 内，方向优先取瞄准象限；0.4 s 后恢复移动方向。
- 子弹/射线仍使用精确 `aim_dir`（不量化），只有角色贴图与枪口位置量化到 4 方向。
- 8 方向输入映射到 4 方向，不新增斜向帧。

### 3.5 枪口 Marker（相对脚底原点）

| 方向 | Marker 位置 | 枪口焰旋转 |
| --- | --- | --- |
| down | `(0,-4)` | 0°（朝下） |
| up | `(0,-26)` | 180° |
| right | `(12,-13)` | 90° |
| left | `(-13,-13)` | -90° |

- 武器数据新增 `muzzle_forward`（px），运行时叠加到 Marker：手枪 0、SMG +2、霰弹 +4、步枪 +6；近战无枪口。
- `GunVisual` 在玩家使用新角色图时**隐藏**（新 shoot 帧已表达持枪）；仅 legacy 回退时保留。
- 球棒新增一个程序绘制的短棒节点（4×26 px，钢色+握把），随挥击旋转 90°，命中帧 0.08 s；不使用 `icon_knife` 顶替。
- 手雷投掷不显示手持模型，只播放 shoot 帧并在出手瞬间生成投掷物。

### 3.6 改造边界

- 只改 `player.gd`、`pedestrian.gd` 的精灵/动画/枪口表现；不改移动速度、碰撞半径语义、AI 状态。
- 行人 AI 的 `_animate()` 改为驱动 `AnimatedSprite2D`，不再设置 `sprite.rotation`。
- `Pedestrian` 的死亡旋转仍可保留（贴图旋转 90°），但不再用 `frame` 切帧。
- 不改 `Combat` 命中逻辑；命中体仍是脚部上方圆形碰撞。

### 3.7 验收（AC-ART-01~03）

| 项 | 断言 |
| --- | --- |
| 四方向 | down/left/right/up 的 idle/walk/shoot 全部正确，无串行/串帧 |
| 脚底 | 站在 tile 中心不悬空；上下路缘不抖动；Y-sort 遮挡正确 |
| 枪口 | 四方向开火，枪口焰中心与枪口重合，误差 ≤ 2 px |
| 近战 | 拳/球棒挥击使用 shoot 帧；命中帧与伤害判定一致 |
| 死亡 | 死亡后旋转 90°、染色、10 s 淡出，不残留动画 |
| 性能 | 同屏 26 行人 + 玩家，1280×720 软件渲染 ≥ 28 FPS |

---

## 4. 车辆接入

### 4.1 贴图与碰撞映射

新素材车头朝右（东），工程车头朝上（北）。统一用 `sprite.rotation = -90°` 把“右”转成“上”，碰撞体保持本地长轴为 Y（前进方向）。

| 数据 id | 新贴图 | 贴图尺寸 | `sprite_rotation_deg` | `collision_size`（本地 x,y） | 备注 |
| --- | --- | --- | --- | --- | --- |
| `sedan` | `car_sedan_silver` | 64×32 | `-90` | `[22,54]` | 主通勤车 |
| `sedan2` | `car_sedan_blue` | 64×32 | `-90` | `[22,54]` | 变体 |
| `sports` | `car_sports_red` | 64×32 | `-90` | `[22,54]` | 跑车 |
| `taxi` | `car_taxi` | 64×32 | `-90` | `[22,54]` | 出租 |
| `police` | `car_police` | 64×32 | `-90` | `[22,54]` | 警车 |
| `truck` | `truck_box` | 96×32 | `-90` | `[22,86]` | 箱货 |
| `van` | **保留旧图** `car_van.png` | 52×104 | `0` | `[44,94]` | Phase 2 补新图 |
| `suv` | **保留旧图** `car_suv.png` | 52×100 | `0` | `[44,90]` | Phase 2 补新图 |
| `gang` | **保留旧图** `car_gang.png` | 48×96 | `0` | `[40,86]` | Phase 2 补新图 |
| `ambulance`（P1 可选） | `car_ambulance` | 80×32 | `-90` | `[22,70]` | 医院静态/救护事件 |
| `bus`（P1 可选） | `bus_city` | 128×32 | `-90` | `[22,118]` | 主干道低概率 |

- 贴图与碰撞**都不缩放**，只用 1:1 或 -90°。
- 碰撞体比车身小约 2 px/边，避免卡路缘：轿车车身 56×24 → 碰撞 54×22（本地 x=22,y=54）。
- `vehicles.json` 新增 `sprite_rotation_deg`、`collision_size`；旧字段 `size` 保留兼容，代码优先读 `collision_size`。
- `get_exit_position()` 使用 `collision_size.y` 作为车长；`_make_light()` 车灯位置改为 `(±10, -length*0.42)`。
- 新贴图已含车底阴影，不再额外加 `shadow.png`。

### 4.2 连续旋转的已知偏差（必须写进 README）

美术规范要求“只允许 90° 旋转”，但本工程是俯视驾驶，车辆连续转向。v0.1.1 **保留连续旋转**，因为改成 90° 吸附会破坏驾驶手感与碰撞。

- 0/90/180/270 时像素最锐；其它角度会有轻微斜切，这是已知偏差。
- Phase 2 方案：提供 8 向车辆贴图并按最近方向切换（视觉），物理仍连续；或做整数角度吸附。
- 验收时只要求“0/90/180/270 四向截图无斜切、车道内不卡路缘”。

### 4.3 改造边界

- 只改 `vehicle.gd` 的贴图加载、sprite 旋转、碰撞尺寸、车灯位置；不改驾驶参数、漂移、碰撞伤害公式。
- 警车/出租顶灯已画进贴图；闪烁仍由现有 `PointLight2D`/色块叠加，不新增。
- 救护/巴士若接入，只加数据与生成权重，不改交通 AI 变道/路口逻辑；大型车不得进入小巷（生成点需检查路宽）。
- 旧图车辆与新图车辆可共存；按 `sprite_rotation_deg` 区分。

### 4.4 验收（AC-ART-04~05）

| 项 | 断言 |
| --- | --- |
| 四向 | 车头朝东/南/西/北时贴图方向正确，不出现“倒着开” |
| 车道 | 三车道道路行驶，车身不压线、不卡路缘 |
| 碰撞 | 撞墙/撞车/撞人判定与旧版一致；下车落点在车侧安全位置 |
| 车灯 | 夜间车灯在车头两侧，不悬空、不穿车 |
| 后备箱/车门 | 无（不做开门动画），但上下车位置不进入建筑 |
| 性能 | 同屏 20 车，1280×720 软件渲染 ≥ 28 FPS |

---

## 5. 地面 Tile 接入

### 5.1 图集与图层

- `city_tileset.png` 512×320，16 列×10 行，tile 32×32，共 160 格。
- 新建 `TileSet`：`tile_size=32×32`，Atlas `texture_region_size=32×32`，批量创建 160 个 tile。
- 现有 `CityBuilder` 继续用单个 `TileMapLayer`（Ground）铺地；Phase 1 **不拆** Ground/Road/Sidewalk/Detail 五层，Phase 2 再重写。
- 建筑仍由 `BuildingNode` 程序绘制，Phase 1 **不使用**新图集的屋顶/立面 tile；图集只取地面 28 个映射。
- 建筑/水体碰撞仍由 `city_builder.gd` 的矩形 `StaticBody2D` 提供；新 tile 不画物理层。

### 5.2 28 个 tile id → 新图集坐标

| id | 旧语义 | 新名称 | 图集 (列,行) |
| --- | --- | --- | --- |
| 0 | grass | `grass_a` | (4,3) |
| 1 | grass2 | `grass_b` | (5,3) |
| 2 | grass3 | `grass_c` | (6,3) |
| 3 | path | `path_a` | (8,3) |
| 4 | sidewalk | `sidewalk_a` | (0,2) |
| 5 | sidewalk2 | `sidewalk_b` | (1,2) |
| 6 | plaza | `plaza_a` | (0,3) |
| 7 | plaza2 | `plaza_b` | (1,3) |
| 8 | asphalt | `asphalt_a` | (0,0) |
| 9 | asphalt2 | `asphalt_b` | (1,0) |
| 10 | lane_v | `road_ns_dash_a` | (4,0) |
| 11 | lane_h | `road_ew_dash_a` | (6,0) |
| 12 | crosswalk_v | `crosswalk_v` | (11,0) |
| 13 | crosswalk_h | `crosswalk_h` | (10,0) |
| 14 | parking | `parking_bay` | (13,1) |
| 15 | concrete | `sidewalk_c` | (2,2) |
| 16 | water | `water_a` | (0,4) |
| 17 | water2 | `water_b` | (1,4) |
| 18 | sand | `sand_a` | (12,3) |
| 19 | dock | `pier_a` | (14,4) |
| 20 | dirt | `dirt_a` | (10,3) |
| 21 | road_side_v | `road_ns_solid` | (8,0) |
| 22 | road_side_h | `road_ew_solid` | (9,0) |
| 23 | oil | `oil_stain` | (1,1) |
| 24 | manhole | `manhole` | (14,0) |
| 25 | grass_dark | `grass_d` | (7,3) |
| 26 | sidewalk_dark | `sidewalk_d` | (3,2) |
| 27 | plaza_dark | `plaza_d` | (3,3) |

- `ATLAS_COLS` 从 8 改为 16；`TileMapLayer.set_cell` 使用映射表 `(col,row)`，不再用 `id%8`。
- 映射表放在 `city_data.gd` 常量或独立 `tile_map.json`；本方案建议常量表，避免多一个数据文件。

### 5.3 Phase 1 不做的事

- 不铺 `curb_n/s/e/w`、`corner_*`、`crosswalk_worn`、`arrow_*`、`bus_lane` 等新细节（当前生成器没有这些语义）。
- 不把建筑改成屋顶+立面 tile；不使用 `roof_*` / `wall_*`。
- 不做 Terrain Set 自动拼接。
- 以上全部列入 Phase 2（P-02）。

### 5.4 验收（AC-ART-06）

| 项 | 断言 |
| --- | --- |
| 接缝 | 同种 tile 相接无 1 px 缝、无亮度跳变 |
| 清晰度 | 1920×1080 下 1 px 线仍为 1 px，无灰度插值 |
| 语义 | 道路/人行道/草地/水/沙/码头颜色与分区一致；水体不可通行 |
| 小地图 | 小地图颜色仍由 `CityData` 调色板生成，不因换图集变黑/错位 |
| 性能 | 全城 tile 铺设后，1280×720 软件渲染 ≥ 28 FPS |
| 回退 | Gate D 失败可单独 revert，不影响角色/车辆/UI |

---

## 6. 道具（city_props）接入

### 6.1 规格

- `city_props.png` 512×256，8×4 个 64×64 单元，27 个道具；有效内容底部居中，锚点 `(32,58)`。
- 单格显示：`AtlasTexture` + `Sprite2D.centered=true` + `offset=(0,-26)`；节点 `position` 仍是地面点，供 Y-sort 使用。
- 阴影已画进道具贴图；不再加 `shadow.png`。
- 树/路灯/垃圾桶等与角色/车辆同一 Y-sort 层；原点在脚下。

### 6.2 现有道具映射

| 旧 kind | 新道具 | 图集 (列,行) | 说明 |
| --- | --- | --- | --- |
| `tree_1` | `tree_round` | (0,1) | 主行道树 |
| `tree_2` | `tree_round` | (0,1) | 用 `modulate` 做第二变体 |
| `tree_pine` | `tree_round` | (0,1) | 无松树素材，深绿染色；Phase 2 补 |
| `tree_palm` | `tree_palm` | (1,1) | 棕榈 |
| `lamp` | `streetlight` | (0,0) | 路灯；夜间光晕仍用旧 `glow.png` 叠加 |
| `bench` | `bench` | (3,0) | 长椅 |
| `bin` | `trash_bin` | (4,0) | 垃圾桶 |
| `crate` | `crate` | (5,1) | 木箱 |
| `container` | **保留旧图** `container.png` | — | 套件无集装箱；Phase 2 补 |
| `dumpster` | `dumpster` | (4,1) | 大垃圾箱 |
| `hydrant` | `hydrant` | (2,0) | 消防栓 |
| `cone` | `traffic_cone` | (7,1) | 锥桶 |
| `traffic_light` | `traffic_light` | (1,0) | 红绿灯 |
| `bus_stop` | `bus_stop` | (6,0) | 公交站 |
| `fountain` | `fountain` | (3,1) | 喷泉 |
| `statue` | `statue` | (0,3) | 雕像 |
| `barrier` | `jersey_barrier` | (0,2) | 水泥隔离墩 |

### 6.3 Y-sort 结构改造（Gate D 必做）

v0.1.0 的 `player` 在 `World` 下、`z_index=4`，而道具在 `World/Actors` 的 Y-sort 层，导致**树/路灯永远不会遮挡玩家**。Phase 1 必须统一：

- 将玩家、行人、车辆、道具容器放入同一个 `Actors`（`y_sort_enabled=true`）层。
- 所有角色/车辆/道具 `z_index=0`，靠 Y 坐标排序；`Effects z=6`、`MissionMarker z=5`、建筑 `z=-2`、地面 `z=-10` 不变。
- 车辆内部 sprite 仍可 `z_index=1`，但父节点参与 Y-sort。
- 验收：玩家走到树/路灯下能被遮挡，走到建筑南侧不穿墙。

### 6.4 验收（AC-ART-07）

| 项 | 断言 |
| --- | --- |
| 锚点 | 道具底部贴地，不悬空/不陷地 |
| 遮挡 | 玩家在树/路灯后方被遮挡，在前方完整显示 |
| 变体 | 树至少 2 种观感；不出现纯色块 |
| 性能 | 同屏 60 道具，帧率不低于基线 10% |
| 回退 | 单个道具类型可切回旧图，不牵动其他类型 |

---

## 7. UI 接入

### 7.1 主题级替换（UI-1）

用 `StyleBoxTexture` 替换 `Cfg._build_theme()` 中的 `StyleBoxFlat`：

| 控件 | 贴图 | 九宫格边距 |
| --- | --- | --- |
| `Panel` / `PanelContainer` | `ui_panel.png` | 10 / 10 / 10 / 10 |
| 任务/目标高亮面板 | `ui_panel_amber.png` | 10 / 10 / 10 / 10 |
| `Button` normal | `ui_button_normal.png` | 8 |
| `Button` hover | `ui_button_hover.png` | 8 |
| `Button` pressed | `ui_button_pressed.png` | 8 |
| `Button` disabled | `ui_button_normal.png`（`modulate 0.55`） | 8 |
| `Button` focus | `ui_button_hover.png`（细描边） | 8 |

- 面板底色 alpha 0.9–0.95；文字主色 `#E8EEF5`、次级 `#8E97A6`。
- 按钮热区 ≥ 44 px；设置项开关热区同样 ≥ 44 px（BS-09 部分）。
- 主菜单/暂停/设置/商店/任务/对话/结果/失败/存档槽全部自动继承主题，无需逐个改布局。

### 7.2 HUD 元素（UI-2）

| 元素 | 素材 | 建议布局（1920×1080 基准） |
| --- | --- | --- |
| 生命条 | `ui_bar_frame` 320×28 + `ui_bar_fill_health` | `(356, vp.y-104)`，320×28 |
| 护甲条 | 同框 + `ui_bar_fill_armor` | `(356, vp.y-70)`，320×22 |
| 生命/护甲图标 | `ui_icon_health` / `ui_icon_armor` 24×24 | 条左侧 8 px |
| 金钱 | `ui_icon_money` + 文字 | 右上，`vp.x-420, 52` 右对齐 |
| 通缉星 | `ui_star_full/half/empty` 32×32 | `vp.x-330 + i*40, 96`，5 颗，1:1 |
| 时间/天气 | `ui_icon_clock` + 文字 | 金钱下方 |
| 武器 | `ui_icon_ammo` + 武器名 + 弹药 | 右下，`vp.x-420, vp.y-104` |
| 手雷数量 | `icon_grenade` 32×32 + `×N` | 武器区左侧 |
| 准星 | `ui_crosshair` 32×32 | 鼠标 `-16,-16`，1:1 |
| 目标卡 | `ui_panel_amber` 九宫格 + `ui_icon_objective` | `(30,28)`，660×96 |
| 通知 | `ui_panel` 九宫格 | 屏幕中上，逐条 |
| 交互提示 | `ui_panel` 九宫格 + 按键提示 | 屏幕下方居中 |

- 通缉星不要从 32 缩到 24（非整数）；直接 32×32，间距 40。
- 状态条用 `TextureProgressBar`：`nine_patch_stretch=true`、`stretch_margin_*=2`；外框单独 `TextureRect` 叠加，填充内缩 6 px。
- 图标与颜色双编码：生命红+心形、护甲蓝+盾、通缉星数+星形。

### 7.3 小地图（UI-3）

保持“预烘焙地图纹理 + 动态图标”的低成本方案，不引入 SubViewport：

```
MinimapRoot (Control, 224×224, 位置 (26, vp.y-292))
  MapRect (TextureRect, 192×192, 位置 (16,16))
    texture = AtlasTexture(map_texture, region 跟随玩家)
    material = ShaderMaterial(minimap_mask)
  Frame (TextureRect, 224×224, 位置 (0,0))  ← ui_minimap_frame.png
  [动态图标由 HUD painter 绘制，圆心半径 92 内]
```

- 圆形遮罩 shader 使用 `ui_minimap_mask.png` 的 `.r` 作为 alpha；`filter_nearest`。
- `AtlasTexture.region` 按玩家位置更新，频率 0.1 s（不是每帧）。
- 玩家箭头 `ui_marker_arrow.png` 24×24，旋转跟随朝向；警察红点、任务金点沿用现有绘制，坐标限制在半径 92 内。
- 全屏地图仍用 `map_texture` 整图，不改结构；抬头用新面板。

### 7.4 F1 帮助（P1，顺手）

- 改为居中 900×520 面板，`ui_panel` 九宫格，标题/分组/按键列表全部 i18n。
- 打开时暂停世界（纳入 `Game.ui_open`），不再遮挡右下武器 HUD。
- 关闭：`F1` 或 `Esc`。

### 7.5 验收（AC-ART-08~10）

| 项 | 断言 |
| --- | --- |
| 九宫格 | 面板 200×120 与 1200×700 角标不变形 |
| 状态条 | 拉伸后像素不糊，右端不越界；数值与 HUD 同步 |
| 星星 | 32×32 1:1，半星只在 0.5 级出现 |
| 小地图 | 圆形遮罩无方角/锯齿；箭头随朝向；刷新不卡顿 |
| 准星 | 32×32 1:1，不遮挡交互提示 |
| 分辨率 | 1280×720 / 1920×1080 / 2560×1440 无重叠/裁切 |
| i18n | 所有面板文字切换同步（BS-02） |

---

## 8. 特效接入

| 旧表现 | 新素材 | 帧/尺寸 | 帧率 | 混合 | 用法 |
| --- | --- | --- | --- | --- | --- |
| `muzzle.png` 单帧 | `fx_muzzle_flash` | 4×32 | 24 | Add | 枪口，挂 Marker，按 4 方向旋转 |
| `smoke.png` 命中 | `fx_impact` | 4×32 | 20 | Add | 子弹命中墙/车火花 |
| `smoke.png` 烟 | `fx_smoke` | 6×32 | 8 | Mix | 轮胎烟、枪口余烟、车辆冒烟 |
| 圆形 glow 爆炸 | `fx_explosion` | 6×64 | 12 | Mix | 车辆爆炸/手雷，中心对齐 |

- 所有特效 `animation_finished → queue_free()`；连续开火 30 s 节点数不得持续增长。
- 爆炸额外生成 1 个 0.15 s `PointLight2D` 脉冲 + 1 个 `fx_smoke` + 1 个 scorch 贴地。
- 血迹继续用低饱和烟贴图，不做血雾/断肢；`settings.blood=false` 时关闭。
- 曳光仍用 `Line2D`，颜色取 `weapons.json.tracer_color`。
- 车灯/路灯/霓虹仍可用旧 `glow.png`（不是占位 UI，允许保留）。

验收（AC-ART-11）：

| 项 | 断言 |
| --- | --- |
| 枪口 | 四方向枪口焰与枪口对齐；Add 混合不发黑 |
| 命中 | 命中墙/车有火花；命中人不出现过度血腥 |
| 爆炸 | 6 帧播完释放；有光脉冲与烟；不残留节点 |
| 泄漏 | 连续开火 30 s，节点数回落到基线 +5 以内 |
| 性能 | 10 个爆炸同屏，帧率不低于基线 15% |

---

## 9. 接入顺序与阶段门

| Gate | 任务 | 内容 | 通过条件 | 回退 |
| --- | --- | --- | --- | --- |
| **A** | T11 | UI 主题 + HUD 状态条/图标/星星/准星 + 小地图圆形 | 三档分辨率截图无重叠；九宫格不变形；冒烟通过 | revert T11 |
| **B** | T12 | 玩家 → 警察 → 平民/帮派/劫匪 角色帧表 | 四方向/脚底/枪口/遮挡验收通过；冒烟通过 | revert T12，legacy 图仍可用 |
| **C** | T13 | 轿车 → 出租/警车/跑车 → 货车 | 四向/车道/碰撞/下车/车灯通过 | revert T13 |
| **D** | T14 | tile 映射 → 5 类道具 → 全量道具 + Y-sort | 接缝/锚点/遮挡通过；小地图不变 | revert T14 |
| **E** | T15 | 枪口/命中/烟/爆炸 | 对齐/释放/性能通过 | revert T15 |

**顺序理由**

1. UI 最先：完全不影响世界物理，能最快让用户看到“画面升级”。
2. 角色其次：影响枪口、近战、投掷，是内容样板的前置。
3. 车辆再次：影响驾驶与载具存档验收。
4. tile/道具再次：影响面最大但可独立回退；Y-sort 改动必须单独提交。
5. 特效最后：低风险，收尾提升手感。

每个 Gate 单独提交、单独截图、单独跑冒烟；**上一个 Gate 未通过，不进入下一个 Gate**。

---

## 10. Phase 1 总验收清单（AC-ART-12）

- [ ] 主菜单/HUD/商店/暂停/设置/任务面板不再使用 `StyleBoxFlat` 占位视觉。
- [ ] 玩家/警察/平民/帮派/劫匪全部使用 256×128 帧表，四方向动画正确。
- [ ] 轿车/出租/警车/跑车/货车使用朝右素材 + -90° 显示，碰撞与下车正常。
- [ ] 地面 28 个 tile 全部映射到新图集，无接缝/无糊边。
- [ ] 树/路灯/垃圾桶等使用新道具图，底部锚点与 Y-sort 正确。
- [ ] 枪口/命中/烟/爆炸使用序列帧，播完释放。
- [ ] 三档分辨率无重叠/裁切；中英切换后布局不溢出。
- [ ] 1280×720 软件渲染 ≥ 28 FPS；无节点泄漏。
- [ ] 旧素材仍保留，任一 Gate 可独立回退。
- [ ] 已知偏差（车辆连续旋转、van/suv/gang/container 仍用旧图）写入 README。

---

## 11. 美术需求补充（Phase 2 输入，不在本轮验收）

| 缺口 | 需求 | 优先级 |
| --- | --- | --- |
| 车辆 | SUV、厢货、帮派车的新版朝右贴图；摩托（含骑手） | P1/P2 |
| 角色 | 出拳/挥棒/投掷/受击/倒地/上下车过渡/司机坐姿 | P2 |
| 道具 | 集装箱、松树、码头吊机、路障变体 | P2 |
| 武器图标 | 拳头、球棒（当前球棒用程序绘制，无图标） | P2 |
| 建筑 | 屋顶/立面 tile 正式接入（Phase 2） | P1 |
| UI | 像素中英文字体子集、任务对话头像、伤害暗角、拾取提示 | P2 |
| 特效 | 弹壳、曳光、水花、刹车痕、雨雪、直升机探照灯 | P2 |
