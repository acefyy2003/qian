# 黑潮市 / Blacktide

2D 俯视角开放世界犯罪沙盒 · 单机离线 · Godot 4.7.2 + GDScript · Compatibility 渲染。

原创城市、角色、任务、武器、载具、音乐与音效；不使用任何既有作品的名称、角色、剧情、音乐或素材。
设计文档见 [`docs/design/`](docs/design/)（01~10 号文档与 data-examples）。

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

Windows / macOS 导出：用 Godot 4.7.2 打开工程后 `项目 → 导出`，模板已在 Godot 中安装即可选择对应平台（`export_presets.cfg` 已包含 Linux / Web 预设）。

### B. 用 Godot 编辑器打开工程

1. 安装 **Godot 4.7.2 (stable)**。
2. 打开 `project.godot`，按 **F5** 运行。
3. 首次打开会导入 `assets/` 下的 PNG / OTF / WAV / OGG（约 1 分钟）。

### C. Web 构建

```bash
cd build/web
python3 -m http.server 8080
# 浏览器打开 http://localhost:8080/index.html
```

浏览器必须支持 **WebGL2**（Chrome / Edge / Firefox 桌面版均可）。
本机 VNC 自带的 Chrome 缺少 WebGL2 支持，因此无法在此环境内预览 Web 版；Linux 构建可正常运行。

---

## 2. 操作

| 按键 | 功能 |
| --- | --- |
| WASD / 方向键 | 步行移动；驾驶时油门 / 转向 |
| Shift | 疾跑 |
| 鼠标 | 瞄准；左键射击；右键（保留） |
| R | 换弹 |
| 1 / 2 / 3 / 4 | 切换 信标 M9 / 蜂鸣 VP9 / 破门者 12 / 游骑兵 AR |
| Q / 滚轮 | 循环切换武器 |
| F | 上车 / 下车 / 抢车 |
| E | 互动：商店、安全屋、接任务、对话继续 |
| M | 全屏城市地图 |
| Space | 手刹 |
| Esc | 暂停菜单（继续 / 保存 / 读取 / 设置 / 主菜单） |
| F1 | 操作提示 |
| F11 | 全屏切换 |

---

## 3. 本轮已实现范围

### 城市与世界
- 240×240 tile（32px/tile，7.68km²）像素城市，5 个分区：老城、中环、北岸、南滩、铁港。
- 确定性道路网格（7×7 主干道、车道线、斑马线、人行道）、约 100 栋建筑（屋顶细节、空调外机、霓虹招牌、阴影）、公园、停车场、码头与水域。
- 建筑 / 水域 / 世界边界碰撞；街区分块加载（`ChunkManager`，只实例化玩家附近的路灯、树木、杂物）。
- 15 个 POI：2 个安全屋、军械店、便利店、医院、夜店、咖啡馆、警局、7 号仓库、码头、车库、加油站、当铺、工地、夜市。
- 小地图（从城市底图实时裁切）、全屏地图（M）、区域名与时钟显示。
- 昼夜循环（CanvasModulate 色温 + 路灯自动点亮）、天气（晴 / 雨 / 暴雨 / 雾、雨幕粒子、闪电与雷声）。
- 交通车流（沿道路网格寻路、避让、卡住自动换路）、行人闲逛 / 惊慌逃跑、车辆撞人判定。

### 角色与战斗
- 步行 8 向移动、疾跑、走路动画、脚步音效、相机平滑跟随与震屏。
- 4 把武器，数据驱动伤害 / 射速 / 散布 / 弹匣 / 备弹 / 换弹 / 音效 / 曳光颜色；射线命中、枪口火焰、命中火花与血迹。
- 生命 / 护甲 / 弹药 / 金钱；死亡后医院复活并扣除 10% 现金。
- 通缉 0~5 星：开枪、抢劫、击杀平民 / 警员会提升通缉；警方按星级派出步行警员与警车，警车靠近后下车包夹；脱离视线 11 秒降一星。
- 通缉音乐切换、警笛、警车追捕、抢车（把司机拽下车）与车辆损伤 / 冒烟 / 起火 / 爆炸。

### 玩法系统
- 8 种载具（轿车、运动车、SUV、面包车、卡车、出租、警车、帮派车），街机驾驶、碰撞损伤、引擎音高随速度变化、夜间车灯。
- 主线任务 5 个（取货 → 收账 → 码头火并 → 证据链 → 清算），支线 5 个（快递、赏金、送车、义警、竞速），随机事件 3 个（便利店抢劫、帮派火并、遗失包裹）。
- 任务步骤类型：到达、击杀、收集、偷车、送车、摆脱通缉；任务标记光柱、目标面板、对话、失败 / 完成结算、金钱与武器奖励。
- 商店：军械店 / 便利店 / 医院 / 当铺 / 加油站 / 夜市 / 安全屋，购买武器、弹药、护甲、治疗、存档。
- 存档 / 读档：自动存档 + 3 个手动槽位（暂停菜单快速保存、安全屋存档、主菜单继续）。
- HUD：生命 / 护甲、金钱、通缉星、武器弹药、小地图、任务目标、通知队列、交互提示、准星、死亡界面。
- 主菜单、暂停菜单、设置（语言、主音量 / 音乐 / 音效、全屏、震屏、小地图、帧率）、制作名单。
- 中英双语：602 条词条（已合并 `docs/design/data-examples/i18n-*.json` 的 368 条设计词条），运行时可即时切换。
- 程序生成原创音效 20+（枪声、换弹、脚步、警笛、引擎、爆炸、雨声、雷声、任务成功 / 失败）与 3 首循环音乐。

---

## 4. 目录结构

```
project.godot                 # Godot 4.7.2 工程（主场景 scenes/main.tscn）
export_presets.cfg            # Linux / Web 导出预设
scenes/                       # main.tscn（入口）、game.tscn（世界）
scripts/
  core/                       # config(设置/输入/主题)、loc(i18n)、data(JSON)、audio、game(状态/存档)
  world/                      # city_data(城市生成)、city_builder、chunk_manager、day_night、weather、
                              # spawner(人口/警察)、mission_manager、mission_marker、poi_marker、building_node
  actors/                     # player、vehicle、traffic_car、police_car、pedestrian、gun_visual
  combat/                     # combat(射线)、effects(特效)、pickup(拾取)
  ui/                         # hud、main_menu、pause_menu、settings_panel
  test/smoke_runner.gd        # 自动冒烟测试
data/
  city.json                   # 城市尺寸 / 道路 / 分区 / 配色 / 公园 / POI
  weapons.json                # 4 把武器
  vehicles.json               # 8 种载具
  shops.json                  # 商店库存
  missions.json               # 13 个任务 / 事件
  i18n/zh.json, en.json       # 中英词条
assets/
  art/                        # 原创占位像素素材（tile 图集、角色、载具、道具、UI）
  audio/                      # 程序合成音效与音乐
  fonts/                      # Noto Sans SC 子集（OFL）
docs/design/                  # 策划设计文档（01~10 与 JSON 示例）
build/                        # 导出产物（已 gitignore）
```

---

## 5. 素材替换接口

- **地块**：`assets/art/tiles.png` 为 8×8 的 32×32 图集，顺序与 `scripts/world/city_data.gd` 中 `TILE` 常量一致；替换同尺寸图集即可。
- **角色**：`player.png / ped_*.png / cop.png / gang.png`，64×32（横向 2 帧，朝上），`scripts/actors/pedestrian.gd` 自动按阵营取图。
- **载具**：`assets/art/car_*.png`，朝上绘制；碰撞尺寸在 `data/vehicles.json` 的 `size` 中。
- **道具**：`assets/art/` 下同名替换即可；`ChunkManager.TEXTURES` 控制映射。
- **数据**：所有数值 / 文本 / 任务步骤在 `data/*.json` 与 `data/i18n/*.json` 中，改完直接运行，无需改代码。

---

## 6. 测试与验证

工程内置自动冒烟测试，会依次验证：建房 → 移动 → 商店 → 上车驾驶 → 射击 → 接任务 → 收集 → 交任务 → 存读档 → 通缉与警察 → 中英切换 → 暂停菜单，并输出截图：

```bash
./Godot_v4.7.2-stable_linux.x86_64 --path . --resolution 1280x720 -- --smoke
# 截图输出到 build/shots/*.png，日志以 [PASS]/[FAIL] 标记
```

本轮结果：`[SMOKE] ALL PASS`（18 项检查）。

---

## 7. 已知问题与剩余项

1. **Web 版无法在当前 VNC 环境预览**：该 Chrome 缺少 WebGL2；Web 构建本身已导出（`build/web/`），在正常桌面浏览器可运行。
2. **美术为原创占位像素素材**：建筑为程序绘制屋顶，角色 / 车辆为简洁俯视图；待美术套件到位后按第 5 节替换。
3. **设计文档的 9 武器 / 13 载具 / 14 商店**：当前实现 4 武器、8 载具、7 类商店；多余槽位需要配套美术与武器槽 UI，下轮补齐。
4. 任务坐标与目标点按当前城市生成器映射（POI 驱动），与文档示例中的绝对坐标不同；任务结构、对话与奖励文本已按文档口径。
5. 尚未实现：近战 / 投掷物、车内掩体射击、帮派关系、房产购买、电台、成就、多语言配音、完整过场演出。
6. 交通 AI 为轻量网格寻路，偶有路口拥堵；警车在窄巷可能卡住（已做自动下车兜底）。
7. 中文字体使用 Noto Sans SC 子集（OFL），已按工程内用到的 924 个汉字裁剪；新增文案若含生僻字需重新子集化。

---

## 8. 版本

- v0.1.0 · 2026-12-18 · 首轮可玩构建
- 引擎：Godot 4.7.2 stable（`ed1daf0bf`）
- 分支：`trae/agent-ef8c31106d3403ed`（不直接提交 main）
