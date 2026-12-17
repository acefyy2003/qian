# 素材导入与使用指南（Godot 4.7.2 / Compatibility）

> 配套文档：[style-guide.md](style-guide.md)
> 本文所有路径以 Godot 工程根 `res://` 为基准；当前仓库中的 `art/`、`docs/` 直接复制到工程根即可。

## 1. 目录组织

```
res://
  art/
    tiles/city_tileset.png
    tiles/city_props.png
    characters/chr_player.png
    characters/chr_cop.png
    characters/chr_civilian_a.png
    characters/chr_civilian_b.png
    characters/chr_thug.png
    characters/chr_paramedic.png
    vehicles/car_sedan_silver.png
    vehicles/car_sedan_blue.png
    vehicles/car_sports_red.png
    vehicles/car_taxi.png
    vehicles/car_police.png
    vehicles/car_ambulance.png
    vehicles/truck_box.png
    vehicles/bus_city.png
    weapons/icon_*.png
    weapons/weapons_icons_sheet.png
    ui/ui_*.png
    fx/fx_*.png
  scenes/
  scripts/
  data/
```

- `art/contact_sheet.png` 与 `art/preview_mock_scene.png` **只用于风格确认**，不要打进游戏。
- 建议按 `art/` 原样保留；Godot 的 `.import` 文件由编辑器生成，随工程提交。

## 2. 项目设置（一次性）

**Project → Project Settings**

| 设置 | 值 |
| --- | --- |
| `display/window/size/viewport_width` | `1920` |
| `display/window/size/viewport_height` | `1080` |
| `display/window/stretch/mode` | `canvas_items` |
| `display/window/stretch/aspect` | `expand` |
| `rendering/textures/canvas_textures/default_texture_filter` | `Nearest` |
| `rendering/2d/snap/snap_2d_transforms_to_pixel` | `true` |
| `rendering/2d/snap/snap_2d_vertices_to_pixel` | `true` |
| `rendering/anti_aliasing/quality/msaa_2d` | `Disabled` |

节点级兜底：任何 `Sprite2D` / `AnimatedSprite2D` 如被单独改成 Linear，设 `texture_filter = Nearest`。

**不要**开启 mipmap 或各向异性过滤；像素素材放大时会糊。

## 3. PNG 导入设置

选中 PNG → Import 面板：

| 参数 | 值 | 原因 |
| --- | --- | --- |
| Compress → Mode | `Lossless` | 像素图不能有损 |
| Mipmaps → Generate | `off` | 2D 像素不需要 |
| Process → Fix Alpha Border | `on` | 防止透明边出现黑边 |
| Detect 3D → Compress To | `Disabled` | 避免被当作 3D 贴图重导 |
| Size Limit | `0` | 不缩放 |

等价 `.import` 片段（编辑器会自动生成，可作为核对）：

```ini
[params]
compress/mode=0
mipmaps/generate=false
process/fix_alpha_border=true
process/premult_alpha=false
detect_3d/compress_to=0
size_limit=0
```

改完后点 **Reimport**。角色/车辆/UI/特效都按单张 `Texture2D` 导入，不要导入成 `AtlasTexture`——图集切分在 SpriteFrames / TileSet 里做。

## 4. 角色动画

### 4.1 帧表

`chr_<role>.png`：256 × 128，8 列 × 4 行，帧 32 × 32。

| 行 | 方向 |
| --- | --- |
| 0 | down（面向镜头）|
| 1 | left（左侧）|
| 2 | right（右侧）|
| 3 | up（背对镜头）|

| 列 | 帧 |
| --- | --- |
| 0–1 | idle 0–1 |
| 2–5 | walk 0–3 |
| 6–7 | shoot 0–1 |

### 4.2 节点设置

```gdscript
# Player.tscn
AnimatedSprite2D
  centered = true
  offset = Vector2(0, -13)   # 帧内脚底在 y=29，32/2=16，29-16=13
  sprite_frames = player_frames.tres
```

- 节点 `position` 即角色**脚底**位置，可直接与地面 tile 对齐。
- 建议帧率：idle 2 fps、walk 8 fps、shoot 12 fps（`SpriteFrames` 每个动画单独设 speed）。
- 移动时用 `animation = "walk_" + dir`；停下切 `idle_<dir>`；开火切 `shoot_<dir>` 并在 `animation_finished` 后回到 idle/walk。
- 左向动画可直接播放 right 行并 `flip_h = true`（素材本身也提供 left 行，二者取一）。

### 4.3 用代码生成 SpriteFrames（可选）

```gdscript
const FRAME := 32
const ROW := {"down": 0, "left": 1, "right": 2, "up": 3}

func _atlas(tex: Texture2D, col: int, row: int) -> AtlasTexture:
    var a := AtlasTexture.new()
    a.atlas = tex
    a.region = Rect2(col * FRAME, row * FRAME, FRAME, FRAME)
    return a

func build_frames(tex: Texture2D, dir: String) -> SpriteFrames:
    var sf := SpriteFrames.new()
    sf.remove_animation("default")
    var row: int = ROW[dir]
    for anim in ["idle", "walk", "shoot"]:
        sf.add_animation(anim)
    # idle: 0-1, walk: 2-5, shoot: 6-7
    for i in 2:
        sf.add_frame("idle", _atlas(tex, i, row))
    for i in range(2, 6):
        sf.add_frame("walk", _atlas(tex, i, row))
    for i in range(6, 8):
        sf.add_frame("shoot", _atlas(tex, i, row))
    sf.set_animation_speed("idle", 2.0)
    sf.set_animation_speed("walk", 8.0)
    sf.set_animation_speed("shoot", 12.0)
    sf.set_animation_loop("shoot", false)
    return sf
```

### 4.4 枪口对齐

在角色节点下建 4 个 `Marker2D`（`MuzzleDown/Left/Right/Up`），坐标取帧内枪口减去帧中心：

| 朝向 | Marker 位置（相对角色节点，脚底原点） |
| --- | --- |
| down | `(0, -4)` |
| up | `(0, -26)` |
| right | `(12, -13)` |
| left | `(-13, -13)` |

> 按帧内坐标换算：`marker = muzzle_px - (16, 29)`。不同武器长度不同，建议武器数据里再给一个 `muzzle_forward` 偏移，运行时叠加。

枪口焰 `fx_muzzle_flash.png` 为 32×32 居中，直接放在 Marker 上；朝向 up/left 时旋转 180°/90°。

## 5. 城市 Tileset

### 5.1 建 TileSet

1. 新建 `TileSet` 资源 → `tile_size = 32 × 32`。
2. `Add Source → Atlas`，贴图选 `city_tileset.png`，`texture_region_size = 32 × 32`。
3. 在 Atlas 面板点 **Create Tiles in Non-Transparent Texture Regions**，得到 160 个 tile（如版本无此按钮，框选全部区域批量创建）。
4. 添加 `Physics Layer 0`（名字 `solid`），给建筑、水体、绿篱、栏杆等 tile 画碰撞多边形；道路/人行道/斑马线不画碰撞。
5. 可选：为道路建 Terrain Set（`asphalt`），用于自动拼接；v0.1 手动拼即可。

### 5.2 图层

Godot 4.7 使用 `TileMapLayer`（`TileMap` 已弃用）：

| 节点 | 内容 | 备注 |
| --- | --- | --- |
| `GroundLayer` | 草地/广场/沙地/水 | z_index 最低 |
| `RoadLayer` | 道路、标线、斑马线 | 覆盖在 Ground 上 |
| `SidewalkLayer` | 人行道、路缘、盲道 | 可与 Road 同层 |
| `DetailLayer` | 井盖、裂缝、油渍、减速带 | 纯装饰 |
| `SolidLayer` | 建筑、栏杆等有碰撞的 tile | 与 Ground 对齐，碰撞在 Physics Layer |

屋顶建议放在独立 `RoofLayer`，`z_index = 10`，玩家不可达；如允许玩家上屋顶，则改用 Y-sort + 碰撞。

### 5.3 拼装示例

3 车道宽道路（横向），上下各一条人行道：

```
curb_n  sidewalk_a  sidewalk_b  curb_n
road_ew_dash_a  road_ew_dash_a  road_ew_dash_a   ← 中线上方车道
road_ew_dash_b  road_ew_dash_b  road_ew_dash_b   ← 相位 B 与 A 同相，可互换
curb_s  sidewalk_c  sidewalk_d  curb_s
```

> 实做：每条车道一行；中央虚线放在中间一行；A/B 变体只影响补丁与磨损，相位一致，可随机混用以破除重复感。

路口：

```
road_ns_dash  crosswalk_h  crosswalk_h  crosswalk_h  road_ns_dash
road_ew_dash  asphalt_a    asphalt_b    asphalt_c    road_ew_dash
road_ns_dash  crosswalk_h  crosswalk_h  crosswalk_h  road_ns_dash
```

建筑：

```
roof_corner_nw  roof_edge_n ...  roof_corner_ne
roof_edge_w     roof_conc_a ...  roof_edge_e
roof_edge_w     roof_conc_b ...  roof_edge_e
roof_corner_sw  wall_brick_window  wall_brick_window_lit  wall_brick_door
```

最南一行必须是立面 tile；立面下方可加 1 格阴影（低 alpha ColorRect 或美术影子）。

### 5.4 水体

`water_*` 平铺；边缘用 `shore_n/s/w/e` 与 `shore_corner_*` 收角。碰撞多边形覆盖整个水 tile，禁止玩家进入；桥/栈桥 `pier_*` 不放碰撞。

## 6. 道具

`city_props.png`：512 × 256，8 × 4 个 64 × 64 单元，共 27 个道具。

- 每个道具有效内容**底部居中**，锚点 `(32, 58)`；单元四周留透明边，保证描边不被裁切。
- 单格显示：`Sprite2D` 直接使用整张图 + `region_enabled = true`，region 取 `Rect2(col*64, row*64, 64, 64)`，`offset = Vector2(0, -26)` 可把底部对齐到节点原点（也可直接把纹理切成单图）。
- 树、路灯等与角色混合遮挡：父节点开 `y_sort_enabled = true`，所有角色/道具/车辆的 origin 都放在"脚下"，即可自动排序。
- 屋顶道具（水箱、广告牌、天窗）直接用 tile 更省 draw call，见 §5。

## 7. 车辆

```gdscript
Sprite2D
  texture = car_sedan_silver.png
  centered = true
  rotation = 0        # 0=东, PI/2=南, PI=西, -PI/2=北
  texture_filter = TEXTURE_FILTER_NEAREST
CollisionShape2D
  shape = RectangleShape2D(size = Vector2(56, 24))
```

- 车头朝右；按 90° 旋转，不要用任意角度（像素会斜切）。
- 若车辆需要像素级稳定，旋转时把相机/车辆位置取整；`snap_2d_transforms_to_pixel` 对旋转物体会产生 1 px 抖动，建议车辆自身关闭 snap，只在整数帧更新位置。
- 阴影已画在贴图里；如夜间需要车灯，用两个 `PointLight2D` 挂在车头两侧（Compatibility 支持 2D 灯）。
- 碰撞体比贴图小 4 px/边，避免卡路缘。

## 8. UI

### 8.1 九宫格

`NinePatchRect`：

| 贴图 | patch margins |
| --- | --- |
| `ui_panel.png` | 10 / 10 / 10 / 10 |
| `ui_panel_amber.png` | 10 / 10 / 10 / 10 |
| `ui_button_normal/hover/pressed.png` | 8 / 8 / 8 / 8 |

按钮用 `TextureButton` 三态贴图 + `stretch_mode = STRETCH_SCALE`（九宫格需 `NinePatchRect` 包一层，或用 `StyleBoxTexture` 设置 `texture_margin`）。

### 8.2 状态条

```gdscript
TextureProgressBar
  nine_patch_stretch = true
  stretch_margin_left = 2
  stretch_margin_right = 2
  stretch_margin_top = 2
  stretch_margin_bottom = 2
  texture_progress = ui_bar_fill_health.png   # 会被横向拉伸
  tint_progress = Color(1, 1, 1, 1)           # 颜色已画进贴图，可留白
  max_value = 100
  value = 100
```

外框 `ui_bar_frame.png` 用单独 `TextureRect` 叠在上层；填充条放在框的内槽（相对框内缩 6 px）。护甲/弹药换对应 `ui_bar_fill_*.png` 即可。

### 8.3 通缉星

5 个 `TextureRect` 等距排列；按通缉等级切 `ui_star_empty / half / full`。半星只在 0.5 级时出现。建议 24 × 24 显示（贴图 32 × 32 下采样到 24 会破坏像素，直接 1:1 用 32 更安全；若必须小尺寸，用整数缩放到 16 或 32）。

### 8.4 小地图

结构：

```
SubViewportContainer (192×192, stretch)
  SubViewport (192×192, transparent_bg = true, render_target_update_mode = ALWAYS/ONCE)
    Camera2D (跟随玩家, zoom = 0.5)
TextureRect (192×192)  ← 使用下面的 shader
ui_minimap_frame.png (224×224)  ← 叠在外层
```

圆形遮罩 shader（挂在显示 SubViewport 的 `TextureRect` 上）：

```glsl
shader_type canvas_item;

uniform sampler2D mask_tex : filter_nearest;

void fragment() {
    vec4 base = texture(TEXTURE, UV);
    float m = texture(mask_tex, UV).r;
    COLOR = vec4(base.rgb, base.a * m);
}
```

把 `ui_minimap_mask.png` 赋给 `mask_tex`；mask 为白圆黑底，采样 `.r` 即可。玩家箭头用 `ui_marker_arrow.png`，`rotation` 跟随朝向。

性能：小地图 SubViewport 建议每 0.1–0.2 s 更新一次，而不是每帧；`render_target_update_mode = UPDATE_ONCE` + 定时刷新。

## 9. 特效

```gdscript
AnimatedSprite2D
  sprite_frames = fx_explosion_frames.tres
  centered = true
  material = CanvasItemMaterial(blend_mode = BLEND_MODE_ADD)   # 仅枪口焰/火花用 Add
  animation_finished → queue_free()
```

- 枪口焰、火花用 Add；烟雾、爆炸用 Mix。
- 帧率：muzzle 24、impact 20、explosion 12、smoke 8。
- 爆炸建议在父节点加一个 0.15 s 的 `PointLight2D` 脉冲。
- 所有特效播完即销毁，避免残留节点。

## 10. 常见问题

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| 画面发糊 | 纹理过滤是 Linear / 开了 mipmap | 项目设置 Nearest + 重导 |
| tile 接缝闪线 | 相机/节点在亚像素位置 | 开启 2D snap；相机位置取整 |
| 透明边黑边 | Alpha 未修复 | 导入开 `Fix Alpha Border` |
| 图集串色 | 用 Linear 采样相邻 tile | 改 Nearest；必要时给图集加 1 px 外扩 |
| 角色悬空/陷地 | offset 没设 | `offset = (0, -13)`，节点放脚底 |
| 车辆转向糊 | 任意角度旋转 | 只允许 90° 倍数 |
| UI 角标变形 | 九宫格边距不对 | panel 10、button 8 |
| 小地图是方形 | mask 未接 / UV 不对 | shader 接 `ui_minimap_mask.png` |
| 通缉星发虚 | 32→24 非整数缩放 | 1:1 显示 32，或缩到 16 |

## 11. 验收清单

- [ ] 1920×1080 截图中，1 px 线仍为 1 px，无灰度插值。
- [ ] 任意两块同种 tile 相接，看不到 1 px 缝或亮度跳变。
- [ ] 角色四方向行走/待机/射击切换正常，脚底不漂移。
- [ ] 开火时枪口焰与枪口对齐（四方向各测一次）。
- [ ] 车辆 0/90/180/270 旋转后仍在车道内，碰撞不卡路缘。
- [ ] 9-slice 面板在 200×120 与 1200×700 两种尺寸下角标不变形。
- [ ] 血条/护甲条拉伸后像素不糊，右端不越界。
- [ ] 小地图为圆形遮罩，边缘无锯齿或方角。
- [ ] 特效播完自动释放，连续开火 30 秒无节点泄漏。
- [ ] 建筑/水体/栏杆碰撞正确，玩家不能穿墙、下水。
