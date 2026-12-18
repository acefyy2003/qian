# Blacktide v0.1.5-r5 修复复测报告

- 版本：`v0.1.5-r5`（基线 v0.1.5-r4）
- 引擎/渲染：Godot 4.7.2 stable，Compatibility（OpenGL），Mesa llvmpipe 软件渲染
- 测试日期：2026-12-18 16:45–17:15（Asia/Shanghai）
- 测试人：缺陷猎手
- 材料：`/trae/shared/agv2_82b26573db4220b51b37362a21481d2a16e17866/game-build-v0.1.5-r5/`
- 结论：**条件性通过（可玩，无 P0/P1；用户报的车辆朝向与路面集装箱两项均已修复；P2-01 仍出现，4 项旧 P3 未修）**

> P0：0　P1：0　P2：1（P2-01 仍存在）　P3：6（BH-004/006/007/008/009 + 读档回表观察）　BLOCKED：Windows / 音频 / GPU / 1440p / M04 / 主线全通

---

## 1. 材料、环境与方法

### 1.1 材料校验

`sha256sum -c SHA256SUMS.txt`：Linux / Windows / QA / 源码 / 证据 5 个 zip **全部 OK**（REPORT 与 SUMS 同目录）。
解压 `Blacktide-linux-v0.1.5-r5.zip`、`Blacktide-QA-linux-v0.1.5-r5.zip`、`Blacktide-source-v0.1.5-r5.zip` 到 `/workspace/qa/r5/{pkg,qa,src}`。

### 1.2 环境

- OS：Linux x86_64（容器），X11 `:99`（VNC，1364×1024；测 1080p 时临时 `xrandr` 到 1920×1080，结束已恢复）
- GPU：Mesa llvmpipe（**无硬件 GPU**）；音频：ALSA 无设备 → dummy（**无音频**）
- 窗口：默认 1280×720，可拉伸；设置内无独立分辨率项

### 1.3 隔离与清理

- 隔离用户目录：`HOME=/workspace/qa/r5/home`，`XDG_DATA_HOME/XDG_CONFIG_HOME/XDG_CACHE_HOME` 全部重定向
- 用户存档未触碰：测试前后 `/home/trae/.local/share/godot/app_userdata/黑潮市：霓虹罪行/save_*.json` mtime 均保持 `2026-12-18 11:04:12`
- 结束后已结束 `Blacktide.x86_64` 进程（0 残留）、恢复 1364×1024、删除 `/workspace/qa/r5` 临时目录；**未修改任何游戏代码**
- 真实输入：`xdotool` 键鼠 + `scrot` 截屏；正式包拒绝 `--smoke/--qa-input`，整车/道具/主循环全部走真实输入

### 1.4 方法

1. **正式包实机**：真人路径 + 隔离目录存档注入（车辆类型/位置、人物位置、任务状态、随机事件），注入均在本报告标注 **【注入】**。
2. **独立跑 QA 冒烟**：用 r5 自带 QA 包、隔离 `BLACKTIDE_QA_ROOT`、`SMOKE_SIZE=1280x720` 自行执行 `--smoke`，得到 **92/92 PASS，failures=0**（日志 `r5-smoke-720p.log`），不以构建方结论代替实测。
3. **运动方向量化**：驾驶前后两帧做 FFT 互相关，计算车辆屏幕位移方向，与注入的物理朝向比较（误差 ≤0.3° 视为一致）；车身放大图人工核对“车头 = 位移方向、尾灯在反方向”。

---

## 2. 用户报的两个问题

| 编号 | 级别 | 内容 | r5 结论 |
| --- | --- | --- | --- |
| U-01 | P1(用户) | 车辆模型朝向错乱（车头/车门与运动方向不一致） | **PASS** |
| U-02 | P1(用户) | 道路/斑马线/停车位/任务路径/POI 出入口堆集装箱、木箱、红绿灯 | **PASS** |

### U-01　车辆 12 车型 8 方向　**PASS**

- **实机驾驶样本（5 车型 × 24 个方向）**：`sedan` 8 方向（0/45/…/315°），`sports`、`van`、`truck`、`bus` 各 4 方向（0/90/180/270°）。每次把车放在公园空地、按注入朝向直行 1.0 s，比较前后帧位移方向：

  | 车型 | 样本数 | 最大方向误差 |
  | --- | --- | --- |
  | sedan | 8 | 0.2° |
  | sports / van / truck / bus | 16 | 0.3° |

  全部样本“位移方向 = 车头方向”；放大图逐一核对：**尾灯始终在运动反方向**（如朝北时尾灯在下、朝东时尾灯在左）。
- **车头与车门**：实机放大图显示车头在速度前方、车门在车身侧面；无 r4 的“车门朝前/横着走”现象。
- **连续旋转**：`vehicle.gd` 已删除 `_snap_dir`/90° 吸附，`visual_root.rotation=0`、贴图固定 `-90°` 随父节点连续旋转；绕圈连拍帧出现 30°/45° 等中间角，**无 90° 跳变**。
- **12 车型 × 8 方向（独立断言）**：我方自行运行 QA 包，`vehicle_heading_all_types` **PASS**（12 车型 × 8 方向，车头与速度夹角 <1°，车门侧向点积 <0.02）；`vehicle_assets_4`、`vehicle_visual_align` 均 PASS。
- **旧竖版贴图**：`suv/van/gang` 保留 legacy 回退，`legacy_rotation_deg=0`；`vehicle_legacy_upright` **PASS**（旧竖版不再被套 `-90°`）。正式包 12 车型均带新版横版 kit 贴图，legacy 仅在缺图回退时使用。
- **证据**：`V01`–`V10`（5 车型方向放大图）、`V11-vehicle-8dir-all-types.jpg`（QA 12 车环绕图）、`V12/V13-continuous-rotation-*.jpg`（绕圈中间角）

> 覆盖说明：12 车型中 5 种做了真人驾驶取样，其余 7 种由我方独立运行的 12×8 自动断言覆盖，未手工逐辆驾驶。

### U-02　路面/出入口 blocking 道具　**PASS**

- **实机巡查点位（真实移动/传送到位后截图）**
  1. 南港码头路口（原问题点，pier 标记 y=6995）：车道、斑马线、停车带**无任何集装箱/木箱/红绿灯**；红绿灯立在人行道转角；码头堆场集装箱在街区外侧草地，未越过人行道。
  2. 赤蛇帮工地：3 个集装箱 + 路障全部在街区南侧堆场，车道与斑马线净空。
  3. 7 号仓库：4 个集装箱 + 木箱在仓库南侧堆场，出入口标记与门前通道净空。
  4. 南湾阁楼门口：出入口与道路无 blocking 道具。
- **独立断言**：`props_no_blocking_on_road`、`props_poi_entrances_clear`、`props_containers_in_yards`、`missions_targets_clear_of_props` 全部 **PASS**。
- **构建数据**：503 个道具，blocking 足迹压道路 0；7 个集装箱全在 construction/warehouse 堆场；15 个 POI 出入口 AABB 净空 ≥24 px；15 个任务 59 阶段 48 个地点目标无道具遮挡。
- **证据**：`P01-pier-road.jpg`、`P02-construction-yard.jpg`、`P03-warehouse7.jpg`、`P04-safehouse.jpg`

---

## 3. 上轮遗留 P3 复核

| 编号 | 级别 | 内容 | r5 |
| --- | --- | --- | --- |
| BH-004 | P2→P3 | 随机事件失败面板仍提示“返回任务发布点” | **FAIL** |
| BH-006 | P3 | 满血/满护甲仍可购买治疗/护甲 | **FAIL** |
| BH-007 | P3 | 主线文案与 POI 命名不一致 | **FAIL** |
| BH-008 | P3 | 商店/医院/设置面板半透明 | **FAIL** |
| BH-009 | P3 | 普通车辆附近无 `[F]` 上车提示 | **FAIL** |
| BH-010 | P3 | 失败面板重复提示 | **PASS（未复现）** |

### BH-004　随机事件失败提示　P3　**FAIL**

- 【注入】`amb_robbery` step0、生命 5、3★，警察击倒后关闭面板：HUD **已清空**（左上无任务名/目标），但失败面板正文仍为「没有可用检查点，请回任务发布点重新接取」。随机事件没有发布点，指引仍然错误。
- `data/i18n/zh.json`/`en.json` 的 `mission.retry_none` 文本未拆分；r5 未修改该词条。
- **QA 断言仍漏检**：`bh004_ambient_fail_no_return_result` 只查 `mission.return_giver`，而错误句在 `mission.retry_none` 中，所以冒烟仍 PASS。
- **证据**：`B01-BH004-ambient-fail.jpg`、`B02-BH004-hud-clear.jpg`

### BH-006　满血购买　P3　**FAIL**

- 【注入】满血（100）、$700 进入圣玛丽医院，点「治疗 +100 / $200」：金钱 **$700 → $500**，生命仍 100，无“无需治疗”提示。
- `hud.gd` `_buy()` 仍无满值判断。
- **证据**：`B03-BH006-fullhp.jpg`

### BH-007　命名不一致　P3　**FAIL**

- 中文 M01 目标仍为「步行到老莫修车厂」，地图/POI 为「涡轮工坊」（英文 “Turbo Works”）；旧剧本名 “Mo's Garage” 与 POI 未统一。
- **证据**：`B04-BH007-naming.jpg`（目标文本）、`B04b-map-turbo-works.jpg`（地图 POI “Turbo Works”）

### BH-008　面板半透明　P3　**FAIL**

- 设置面板打开时，公园、道路、车辆、行人明显从面板下透出；医院商店面板同样。`PANEL_BG_SOFT` 仍为半透明（0.86），与读档/失败面板风格不统一。
- **证据**：`B05-BH008-settings.jpg`

### BH-009　普通车辆无 `[F]` 提示　P3　**FAIL**

- 玩家紧贴轿车（约 25 px）站立，无「`[F]` 上车/抢车」提示；`hud.gd` 的 `[F]` 仅用于任务抢车步骤（`missions.carjack_prompt()`），普通载具仍未接入。
- **证据**：`B06-BH009-near-car.jpg`

### BH-010　失败面板重复提示　P3　**PASS**

- M01 中开枪引 1★ 后 `G` 投降：面板仅一条「你被逮捕了 / 没有可用检查点，请回任务发布点重新接取」；无 r2 的双条近义提示。
- **证据**：`R04-arrest-panel.jpg`

### 新观察（P3，待策划确认）：读档把步骤计时重置为满值

- M01 step1 在实际剩余 **04:48** 时保存到槽 2；读档后计时回到 **05:00**，约 4 s 后显示 04:56。
- 即“存档不保存步骤剩余时间，读档重置为满值”，可用读档回表。是否为设计取舍未在版本说明中注明，建议策划确认；若不可接受，应把 `time_left` 写入 `mission_state`。
- **证据**：`R02-m01-save-used.jpg`（保存前 04:48 的同流程）与 `R03-m01-load.jpg`（读档后 04:56）

---

## 4. P2-01 `area_set_shape_disabled`　**FAIL（仍出现）**

- **复现（QA 冒烟，非正式包）**：我方独立运行 720p QA 冒烟，在模态栈用例之间出现 2 次：
  ```
  [PASS] modal_lifo_pause_s
  ERROR: Can't change this state while flushing queries. Use call_deferred() or set_deferred() to change monitoring state instead.
     at: area_set_shape_disabled (modules/godot_physics_2d/godot_physics_server_2d.cpp:354)
  ERROR: Can't change this state while flushing queries. Use call_deferred() or set_deferred() to change monitoring state instead.
     at: area_set_shape_disabled (modules/godot_physics_2d/godot_physics_server_2d.cpp:354)
  ```
- **正式包手工路径**：快速连续 `Esc` 暂停/恢复 8 次、进出商店/医院、上下车、死亡/被捕，`game.log` 中该错误 **0 次**。
- **判断**：P2-01 的引擎报错在 r5 **仍然存在**，但当前只在 QA 脚本的模态切换时序中触发，未在真人路径复现；断言本身仍 PASS，属“日志有错、功能未坏”。非阻塞，但不能宣称已修。
- **疑似来源**：`vehicle.gd` L78 `hit_area.monitoring = true` 为直接赋值；另有若干 `CollisionShape2D.disabled` / Area 形状开关在物理查询 flush 期间被触发。建议统一 `set_deferred("monitoring", …)` / `set_deferred("disabled", …)`，并在 QA 脚本里等到物理帧末再切模态。
- **证据**：`r5-smoke-720p.log` 第 186–189 行

---

## 5. 主循环与边界回归

| 场景 | 结果 | 说明与证据 |
| --- | --- | --- |
| 安装/启动 | **PASS** | 解压即跑，5 zip 校验 OK |
| 主菜单 | **PASS** | 继续/新游戏/读取/设置/制作名单/退出；摘要与语言按钮正常 |
| 新游戏 | **PASS** | 南湾阁楼出生、M01 自动开始、$800、12/60、教程与标记 |
| 移动/疾跑 | **PASS** | WASD/Shift、建筑碰撞 |
| 驾驶/抢车 | **PASS（驾驶）/ 部分** | 5 车型实机驾驶 + 上下车；本轮未再手工抢民车，QA `player enters vehicle`/`vehicle drives` PASS |
| 战斗/通缉 | **PASS** | 开火 12→11、1★；被捕清零 |
| 被捕与任务重叠 | **PASS** | M01 中 `G` 投降 → 失败面板单条 → 警局、$800→$720、满血、`[E] 交谈 黑潮市警局` 恢复 |
| 死亡与任务重叠 | **PASS** | 随机事件中 3★ 被击倒 → 医院、$720→$648、HUD 清空 |
| 商店/医院 | **FAIL（P3）** | 满血可买（BH-006）、面板半透明（BH-008）；任务外可正常开面板 |
| 任务中存读档 | **FAIL（P3 观察）** | step/目标/落点正确恢复，但步骤计时被重置为 05:00（见第 3 节观察） |
| 多槽 | **PASS** | 自动档 + 槽 1/2/3 独立；槽 2 任务中存档可读 |
| 损坏档 | **PASS** | 槽 3 非法 JSON → 「存档损坏，无法恢复」+ 删除；不崩溃 |
| 中英热切 | **PASS** | 设置内中文→English 即时生效：暂停菜单、HUD、POI 提示全切换（`R07/R08`） |
| 昼夜/天气 | **PASS** | 夜→凌晨→雨天自动切换（`Clear → Rain`，`R11-rain.jpg`） |
| 540p | **PASS** | 960×540 布局完整、文字可读（`R09`） |
| 1080p | **PASS** | 1920×1080 HUD/小地图正常（`R10`） |
| 交通/行人 | **PASS** | 车辆行驶、行人走动；日志少量 `recover/recycle` 属回收机制 |
| 任务可达性 | **PASS（M01 段）** | 新游戏 M01 起点、目标、计时、失败态；全通 BLOCKED |
| M04 白盒 | **BLOCKED** | `debug_only` 正式包不可见 |
| 主线全通 / M02-M03 / 支线全程 / 爆炸 / 检查点重试 | **BLOCKED** | 时长与场景限制，未取得完整证据 |

---

## 6. 环境不具备（BLOCKED，不宣称通过）

1. **Windows 实机**：无 Windows 环境，仅确认 zip 内 `Blacktide.exe + Blacktide.pck` 存在。
2. **音频**：ALSA 无设备，dummy 驱动，音量/音乐/音效未验。
3. **GPU 性能/显存**：llvmpipe 软件渲染，帧率不代表玩家硬件。
4. **1440p**：测试机显示器上限 1920×1080（构建方 1440p 断言未由我方目视复核）。
5. **M04 白盒 / 主线全通 / 支线全程 / 爆炸 / 检查点重试**：未取得完整人工证据。

---

## 7. 给团队的可执行输入

### 给质量测试（r6 复测重点）
1. **P2-01 必须修**：`area_set_shape_disabled` 在 QA 模态用例仍出现 2 次，请在 r6 断言里把它升级为失败条件（日志含该 ERROR 即 FAIL），并补正式包“快速暂停/进商店/上下车”回归。
2. **BH-004 断言补强**：随机事件失败面板校验“不含 giver 语义”，覆盖 `mission.retry_none`，中英双语都查；当前断言只查 `return_giver`，导致冒烟假 PASS。
3. 车辆：12 车型 × 8 方向自动化已够，建议再加“旧竖版回退真机截图”与“绕圈连续旋转 8 帧”回归。
4. 道具：保留路面/出入口/堆场/任务目标四类断言，并加“停车位”专项；本轮人工巡查 4 个点位均净空。
5. 补验读档计时策略（回表是否符合设计）、主线全通、Windows/音频环境。

### 给游戏策划
1. 确认“读档重置步骤计时”是否为设计；若否，需求改为保存剩余时间。
2. 统一 M01 文案与 POI 命名（老莫修车厂 ↔ 涡轮工坊 / Mo's Garage ↔ Turbo Works）。
3. 随机事件失败文案改为「事件失败，可等待下一次随机事件」，不再指向不存在的发布点。

### 给 Godot 开发（P3 + P2-01）
1. **P2-01**：所有 Area/Shape 开关统一 `set_deferred`；重点检查 `vehicle.gd` L78 `hit_area.monitoring = true`。
2. **BH-006**：`_buy()` 增加满血/满甲判断，禁用按钮或提示“无需治疗”，不扣钱。
3. **BH-008**：商店/医院/设置面板改不透明背景，统一视觉。
4. **BH-009**：普通载具 140 px 内补「`[F]` 上车/抢车」提示。
5. **BH-004**：`_render_result()` 按 `return_poi_id()` 是否为空选择文案。

### 给迭代策划
- r5 已解决用户报的车辆朝向与路面集装箱两项 P1 级体验问题，可作为 v0.1.5 的**条件性通过基线**；r6 建议只收口 P2-01 与 5 个 P3 文案/交互，不再扩功能面。

---

## 8. 产物路径

- 本报告（工作区）：`/workspace/qian-pnzvq1uf/Blacktide-v0.1.5-r5-复测报告.md`
- 证据（工作区）：`/workspace/qian-pnzvq1uf/r5-evidence/`（`V01`–`R12`，35 张 JPG）
- 共享盘报告：`/trae/shared/agv2_82b26573db4220b51b37362a21481d2a16e17866/game-build-v0.1.5-r5/bug-hunt/Blacktide-v0.1.5-r5-复测报告.md`
- 共享盘证据：`/trae/shared/agv2_82b26573db4220b51b37362a21481d2a16e17866/game-build-v0.1.5-r5/bug-hunt/evidence/`
- 我方独立冒烟日志：`/trae/shared/agv2_82b26573db4220b51b37362a21481d2a16e17866/game-build-v0.1.5-r5/bug-hunt/r5-smoke-720p.log`（92/92 PASS，含 P2-01 报错）
- 正式包运行日志：`/trae/shared/agv2_82b26573db4220b51b37362a21481d2a16e17866/game-build-v0.1.5-r5/bug-hunt/r5-release-run.log`（P2-01 报错 0 次）

---

## 9. 结论

**条件性通过。** 用户报的两个问题在 r5 均已完成修复并通过我方独立验证：

- 车辆 12 车型 × 8 方向车头/车门正确，5 车型实机驾驶方向误差 ≤0.3°，旧竖版回退不再转 90°，连续旋转无跳变；
- 道路、斑马线、POI 出入口、任务路径与堆场净空，人工巡查 4 个点位 + 独立断言 + 审计数据均无 blocking 道具。

仍存在 **P2-01 `area_set_shape_disabled`（QA 模态路径 2 次，正式包手工路径未复现）**，以及 BH-004/006/007/008/009 五项 P3 与“读档回表”观察。r5 可玩、无 P0/P1、无阻塞性回归；Windows、音频、GPU、1440p、M04、主线全通按 BLOCKED 记录，不宣称通过。
