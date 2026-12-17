# 黑潮市 / Blacktide

2D 俯视角开放世界犯罪沙盒 · 单机离线 · Godot 4.7.2 + GDScript · Compatibility 渲染。

原创城市、角色、任务、武器、载具、音乐与音效；不使用任何既有作品的名称、角色、剧情、音乐或素材。
设计文档见 [`docs/design/`](docs/design/)（01~10 号文档与 data-examples）。

当前版本：**v0.1.1**（第二轮迭代：P0 缺陷修复 + 美术 Phase 1 + 内容样板）。

---

## 1. 怎么启动

### A. 直接运行已导出的 Linux 构建（推荐）

```bash
cd build/linux
./run.sh                 # 或
./Blacktide.x86_64
```

- 可执行文件：`build/linux/Blacktide.x86_64`，资源包：`build/linux/Blacktide.pck`（两者需放在同一目录）。
- 需要 64 位 Linux + OpenGL 3.3 及以上（Compatibility/GL）。
- 首次启动会在用户目录写入设置与存档：
  `~/.local/share/godot/app_userdata/黑潮市：霓虹罪行/`
  （`settings.json`、`save_0.json` 自动存档、`save_1~3.json` 手动存档）

### B. Windows 构建

`build/windows/Blacktide.exe` 与 `Blacktide.pck` 放在同一目录，双击运行。
若当前环境无法导出 Windows（模板缺失），可用 Godot 4.7.2 打开工程后 `项目 → 导出 → Windows Desktop` 自行导出。

### C. 用 Godot 编辑器打开工程

1. 安装 **Godot 4.7.2 (stable)**。
2. 打开 `project.godot`，按 **F5** 运行。
3. 首次打开会导入 `assets/` 下的 PNG / OTF / WAV / OGG（约 1 分钟）。

---

## 2. 操作

| 按键 | 功能 |
| --- | --- |
| WASD / 方向键 | 步行移动；驾驶时油门 / 转向 |
| Shift | 疾跑 |
| 鼠标 | 瞄准；左键射击 / 挥击 / 投掷 |
| R | 换弹；任务失败后按 R 从最近检查点重试 |
| 1 / 2 / 3 / 4 | 信标 M9 / 蜂鸣 VP9 / 破门者 12 / 游骑兵 AR |
| 5 / 6 / 7 | 拳头 / 铝制球棒 / 破片手雷 |
| Q / 滚轮 | 循环切换武器 |
| F | 上车 / 下车 / 抢车 |
| E | 互动：商店、安全屋、接任务、对话继续；**对准行人长按 0.9 秒抢劫** |
| G | 投降（1~2 星时触发被捕流程） |
| M | 全屏城市地图（打开时冻结世界） |
| Space | 手刹 |
| Esc | 暂停菜单（继续 / 保存 / 读取 / 设置 / 放弃任务 / 主菜单） |
| F1 | 操作提示 |
| F11 | 全屏切换 |

---

## 3. 本轮（v0.1.1）完成范围

### P0 缺陷修复（BS-01 ~ BS-07）
- **BS-01 抢劫改为显式长按 E**：320 px、±22°、视线遮挡、平民限定；0.9 s 长按结算，松开取消并 0.5 s 锁定；同一目标 30 s 冷却、全局 1.5 s 冷却；HUD 显示提示与进度条；商店 / 对话 / 地图 / 暂停 / 车内 / 死亡 / 读档保护期全部阻断。
- **BS-02 运行时 i18n 完整刷新**：`Loc.bind()` 控件注册表 + 动态列表重建；主菜单、暂停、设置、商店、任务列表、对话、结果、HUD、地图、存档槽全部即时切换；英文修正 `Cash` / `1 mission / N missions` / `$1,200` 千分位 / `YYYY-MM-DD HH:MM`。
- **BS-03 存档 v2**：`save_version=2`、`meta`、`checksum`、`payload`；原子写入（`.tmp` → `.bak` → 替换）、checksum 校验与 `.bak` 自动恢复；自动槽只读 + 1~3 手动槽；主菜单 / 暂停菜单 / 安全屋均可选槽；旧 v1 存档自动迁移（M01 结构变化时旧进行中任务回到可接取，不丢已完成与奖励）。
- **BS-04 载具存读档与安全落点**：保存车型、坐标、朝向、血量；读档恢复驾驶状态；步行存档落在人行道安全点，避免刷在车道中间；读档 3 秒无敌。
- **BS-05 任务检查点与失败重试**：M01 s4 / s6 检查点；载具被毁、超时、玩家死亡均进入失败面板，按 R 或界面重试从检查点恢复（玩家位置、血量、护甲、通缉、任务载具）。
- **BS-06 被捕流程**：1~2 星且有警员接近，或按 G 投降 → 2.6 秒被捕演出 → 罚款 10%、通缉清零、警局门口释放、3 秒保护；3 星以上拒捕。
- **BS-07 模态 UI 冻结世界**：统一 `Game.ui_open / ui_kind / input_blocked`；商店、任务列表、对话、地图、暂停、设置、帮助、存档槽、被捕、死亡全部走同一门控，嵌套关闭不会误恢复世界；HUD / 菜单 `PROCESS_MODE_ALWAYS`。

### 美术 Phase 1（原创美术套件接入）
- 角色：`assets/art/kit/characters/` 四方向 8 列 × 4 行帧表（idle 2 / walk 4 / shoot 2），运行时 `SpriteFrames`；玩家、警察、SWAT（深蓝染色）、帮派、劫匪、平民 6 种染色、救护员。
- 载具：轿车 / 蓝色轿车 / 跑车 / 出租 / 警车 / 箱货 / 救护 / 巴士使用 kit 贴图（朝右，`-90°` 旋转对齐工程车头朝上）；van / SUV / 帮派车保留旧图；`collision_size` 与车灯位置按新尺寸校准。
- 地面：新 16 列 × 10 行 tile 图集，28 个旧 tile id 全部映射；建筑仍程序绘制（Phase 2 再换屋顶/立面）。
- UI：九宫格 panel / button、32px 星级、准星、小地图框接入主题；HUD / 商店 / 菜单统一像素风。
- 特效：枪口焰、命中、烟雾、爆炸改用 kit 序列首帧 + 放大淡出。
- 旧素材继续保留在 `assets/art/`，可随时回退。

### 内容样板
- **M01 归乡重做**：8 阶段（离开公寓 → 到涡轮工坊 → 米卡对话 → 上任务车 → 开到南港码头 → 长按取旧车 → 开回工坊 → 收尾对话），2 个检查点、阶段限时、载具绑定、5 条一次性教学提示。
- **S01 闪送重做**：3 段限时送达，剩余秒数奖励，可重复 + 冷却。
- **S02 夜班义警重做**：3 个犯罪点清剿，90 秒/点，可重复 + 冷却。
- **R02 车祸急救新增**：随机事件，到达事故车 + 长按 3 秒救援。
- **武器扩充**：拳（近战扇形 26 伤害）、铝制球棒（近战 44 伤害）、破片手雷（抛物线、2 秒引信、170 px 爆炸、140 伤害）；军械店与当铺可购买。
- **数据 / i18n**：`data/crime.json` 新增；`missions.json` / `weapons.json` / `vehicles.json` / `shops.json` 扩展；中英词条新增约 100 条并保持键集合一致。

### 保留的 v0.1.0 能力
- 240×240 像素城市、7×7 路网、约 100 栋建筑、15 POI、分块加载、昼夜与天气、交通与行人、通缉追捕、5 主线 + 5 支线 + 3 随机事件、商店 / 安全屋、HUD / 小地图 / 菜单 / 设置、程序音效与 3 首循环音乐。

---

## 4. 目录结构

```
project.godot                 # Godot 4.7.2 工程（主场景 scenes/main.tscn）
export_presets.cfg            # Linux / Windows / Web 导出预设
scenes/                       # main.tscn（入口）、game.tscn（世界）
scripts/
  core/                       # config(设置/输入/主题)、loc(i18n)、data(JSON)、audio、game(状态/存档 v2)
  world/                      # city_data、city_builder、chunk_manager、day_night、weather、
                              # spawner、mission_manager(检查点/重试)、mission_marker、poi_marker、building_node
  actors/                     # player、vehicle、traffic_car、police_car、pedestrian、gun_visual、actor_frames
  combat/                     # combat、effects、pickup、grenade
  ui/                         # hud、main_menu、pause_menu、settings_panel、save_slots_panel
  test/smoke_runner.gd        # 37 项自动冒烟
data/
  city.json                   # 城市尺寸 / 道路 / 分区 / 配色 / 公园 / POI
  crime.json                  # 抢劫 / 被捕 / 保护期参数
  weapons.json                # 7 种武器（4 枪 + 2 近战 + 1 投掷）
  vehicles.json               # 9 种街面载具 + 救护 / 巴士数据
  shops.json                  # 商店库存
  missions.json               # 主线 / 支线 / 随机事件（M01 8 阶段）
  i18n/zh.json, en.json       # 中英词条（键集合一致）
assets/
  art/                        # 旧版占位素材（保留回退）
  art/kit/                    # 美术套件 Phase 1（characters / vehicles / tiles / ui / weapons / fx）
  audio/                      # 程序合成音效与音乐
  fonts/                      # Noto Sans SC 子集（OFL）
docs/design/                  # 策划设计文档（01~10 与 JSON 示例）
build/                        # 导出产物（已 gitignore）
```

---

## 5. 素材替换接口

- **地块**：`assets/art/kit/tiles/city_tileset.png`（16 列 × 10 行，32×32）；旧 id → 图集坐标映射在 `scripts/world/city_builder.gd::TILE_ATLAS`。
- **角色**：`assets/art/kit/characters/chr_*.png`（256×128，8 列 × 4 行，帧 32×32；行顺序 down/left/right/up，列 idle/walk/shoot）；阵营映射在 `scripts/actors/pedestrian.gd::_pick_look()`。
- **载具**：`assets/art/kit/vehicles/*.png`（朝右）；`data/vehicles.json` 的 `sprite` / `sprite_rotation_deg` / `collision_size`。
- **UI / 特效**：`assets/art/kit/ui/`、`assets/art/kit/fx/`，路径集中在 `Cfg`、`HUD`、`Effects`。
- **数据**：所有数值 / 文本 / 任务步骤在 `data/*.json` 与 `data/i18n/*.json` 中，改完直接运行，无需改代码。

---

## 6. 测试与验证

工程内置 37 项自动冒烟，覆盖：启动 / 移动 / 商店 / 上下车 / 驾驶 / 任务自动开始 / 抢劫三种场景 / 商店与地图冻结 / 嵌套模态 / 五种 i18n 断言 / 硬编码文本扫描 / 存档槽独立 / 自动槽只读 / 校验和恢复 / v1 迁移 / 载具与安全落点读档 / 读档无敌 / 包裹生成与完成 / 检查点重试 / 任务死亡不进医院 / 放弃后可重接 / 被捕（警员 / 投降 / 3 星拒捕）/ 近战与手雷 / M01 全流程。

```bash
./Godot_v4.7.2-stable_linux.x86_64 --path . --resolution 1280x720 -- --smoke
# 日志 build/smoke-v0.1.1.log（[PASS]/[FAIL]）
# 截图 build/shots-v0.1.1/<分辨率>/*.png
```

结果：**37 / 37 PASS**。
分辨率覆盖：1280×720、1920×1080、2560×1440（虚拟显示若被限制，使用 Godot 窗口尺寸覆盖验证；构建本身按 1920×1080 基准 + `canvas_items` 拉伸）。

---

## 7. 已知问题与剩余项

1. **车辆连续旋转**：美术规范要求只允许 90° 旋转，但俯视驾驶保留连续转向以保证手感；0/90/180/270 最锐，其它角度有轻微斜切。Phase 2 将提供 8 向贴图或整数角度吸附。
2. **建筑仍为程序绘制**：Phase 1 只接入地面 tile 与道具，屋顶/立面 tile、路缘、斑马线磨损、公交车道、Terrain 自动拼接列入 Phase 2。
3. **van / SUV / 帮派车仍用旧占位图**，等待美术 Phase 2 补齐；救护 / 巴士仅有数据与贴图，未进入交通生成（P1-05）。
4. **M02~M12 与 S03+ 未展开**：本轮只做 M01、S01、S02、R02 样板，其余任务保留 v0.1.0 内容。
5. **随机事件为时间触发**，没有独立事件导演；R02 的“车辆爆炸失败”目前由任务失败原因接入，尚无独立翻车物理。
6. **中文字体子集**：新增文案已逐字检查，若后续再加大段文本需重新子集化。
7. **Web 版**：可在正常桌面浏览器运行；当前 VNC 自带 Chrome 缺 WebGL2，无法在本环境预览。
8. **2560×1440**：受虚拟显示分辨率限制，若测试机无法创建该窗口，则以 1280×720 / 1920×1080 的 37 项结果为准，游戏内拉伸不受影响。

---

## 8. 版本

- v0.1.1 · 2026-12-18 · P0 修复 + 美术 Phase 1 + 内容样板
- v0.1.0 · 2026-12-18 · 首轮可玩构建
- 引擎：Godot 4.7.2 stable（`ed1daf0bf`）
- 分支：`feat/v0.1.1`（不直接提交 main）
