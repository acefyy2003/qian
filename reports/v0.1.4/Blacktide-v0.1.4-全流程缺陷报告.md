# Blacktide v0.1.4 全流程缺陷报告

- 版本：v0.1.4（Linux x86_64 发布包）
- 测试角色：缺陷猎手（全流程缺陷排查基线）
- 测试日期：2026-12-18
- 测试对象：`game-build-v0.1.4/`（Linux/Windows/源码/截图 四个 zip + README + CHANGELOG + 三档日志 + qa-report）
- 结论：**条件性通过（Conditional Pass）**。核心循环可玩，内置 64 项冒烟在 1280×720 与 1920×1080 均 64/64 通过；未发现 P0/P1 级崩溃或全局卡死。但存在 4 个 P2（任务中 POI 服务全锁、旧档迁移自动重开 M01、车辆角落卡死、随机事件失败残留错误目标）与 7 个 P3，建议修复 P2 后再进入 v0.1.5 大版本复测。

> 说明：本报告只测 v0.1.4，不改代码、不修 bug。所有测试使用隔离用户目录，未触碰用户存档。

---

## 一、测试环境与材料校验

| 项目 | 结果 |
| --- | --- |
| SHA256SUMS.txt | 4 个 zip 全部 `OK`（linux/windows/source/screenshots） |
| 运行平台 | Linux（容器），X11 `:99`，桌面 1364×1024 |
| 引擎 | Godot 4.7.2（导出模板），Compatibility 渲染 |
| GPU | **BLOCKED**：无 `/dev/dri`，软件渲染；1280×720 实测 20 FPS（见证据 23） |
| 音频 | **BLOCKED**：无 `/dev/snd`，ALSA `init_output_device` 失败，回退 dummy 驱动（见证据 logs/manual-B.log） |
| Windows 实机 | **BLOCKED**：无 Windows 主机，仅校验 Windows 包完整性 |
| 隔离目录 | `HOME/XDG_DATA_HOME/XDG_CONFIG_HOME/XDG_CACHE_HOME` 全部指向 `qa/run_home*`，与用户目录隔离 |

---

## 二、测试方法与覆盖

### 2.1 基线脚本

- `--smoke` 内置冒烟（64 项，含 M01-M03 完整通关、被捕、死亡、存档 v1 迁移、损坏档、商店、地图、设置、暂停、通缉星底板等）：
  - 1280×720：**64/64 PASS**（`evidence/logs/smoke-720p.log`）
  - 1920×1080：**64/64 PASS**（`evidence/logs/smoke-1080p.log`）
  - 2560×1440：**BLOCKED**。X 桌面仅 1364×1024，窗口被钳制，无法有效覆盖 1440p；不作为通过依据。
- `--qa-input` 10 条输入流程（主菜单/商店/驾驶/任务/地图/设置/存档槽/语言/模态/迁移）包含在冒烟内，全部 PASS。

### 2.2 真实玩家路径（X11 真实键鼠事件 + 截图核验）

启动 → 主菜单（中英切换）→ 新游戏 → 步行/疾跑 → 安全屋交互 → 抢车/驾驶 → 开火/通缉 → 死亡/医院 → 商店/购买 → 暂停/保存/读档/多槽 → 损坏档/旧档迁移 → 设置/语言热切/F11 全屏 → 地图/天气/昼夜。

说明：受开放世界导航与单次会话时长限制，M01 手动推进到第 2 步（限时 5 分钟）后超时失败，M02/M03 未在真实输入下完整通关；M01-M03 的完整通关以内置冒烟为准，并在下表中明确区分“脚本 PASS / 手动未完成”。

### 2.3 组合与边界

已覆盖：任务中在安全屋按 E、任务中暂停/保存、超时失败、随机事件突袭致死、读档落点、旧档（v1 扁平结构）加载、损坏 JSON 槽、满血购买、长按 E 喷漆提示（脚本）、暂停中按 M、语言热切、F11 全屏、车辆撞建筑角落后前进/倒车/下车/再上车。

未覆盖/受阻：真实 1440p、HDR/高刷、手柄、Windows、音频输出、GPU 性能、逮捕全流程的真实输入复验（仅脚本）、M02/M03 真实驾驶通关。

---

## 三、缺陷清单（P0/P1 置顶）

**本轮无 P0、无 P1。** 以下按严重级别排列。

### P2

#### BH-001　任务进行中，所有 POI 服务被拒绝（安全屋/商店/医院全部不可用）

- 严重级别：**P2**（高影响，非硬阻塞）
- 复现步骤：
  1. 新游戏（M01「归乡」自动开始）；
  2. 在出生点安全屋门口（HUD 显示 `[E] Enter safehouse Beach Loft`）按 E；
  3. 屏幕提示 `Finish your current mission first`，不打开安全屋面板。
- 预期：任务中仍可使用安全屋存档/治疗、商店补给、医院就医（或仅禁止与“任务发布点”交互）。
- 实际：任意 POI 在 `missions.has_active()` 时直接 `return`，所有服务被锁。
- 影响：M01-M03 为主线连续任务，玩家在任务中无法补护甲/弹药、无法安全屋存档/治疗；M03 的 60 秒防守段若弹药耗尽，只能放弃任务或读档，体验与可玩性明显受损。提示文案仍显示可交互，属于“说能做、做不了”。
- 疑似代码：[game.gd `_on_interact` L410-L421](file:///workspace/qian-1397hwtd/qa/src/scripts/game.gd#L410-L421)（`if missions.has_active(): Game.say("busy"); return` 位于 `shop_id` 读取之前）。
- 证据：[03-任务中安全屋被拒.png](evidence/03-任务中安全屋被拒.png)
- 是否阻塞：否（可放弃任务后恢复）。

#### BH-002　旧档（v1、无任务状态）读入后自动重开 M01，目标与玩家位置不符

- 严重级别：**P2**
- 复现步骤：
  1. 构造 v1 扁平存档（只有 money/health/wanted/player_pos/time_of_day，无 `mission_state`），放入手动槽 3；
  2. 读取该槽。
- 预期：按旧档内容恢复自由模式；主线任务应在发布点重新接取，而不是自动开始。
- 实际：读档后立即弹出 `Mission started: Homecoming`，HUD 目标变成 `Leave the apartment`，但玩家位于城市另一处，公寓/目标点在屏幕外；`mission_state.auto_started` 默认 `false` 触发 `_maybe_auto_start()`。
- 影响：旧档迁移用户被强行拉回 M01 第 1 步，需先完成/放弃才能继续原进度；与“旧档迁移”承诺不符。
- 疑似代码：[core/game.gd `_migrate_v1` L639 默认 `auto_started:false`](file:///workspace/qian-1397hwtd/qa/src/scripts/core/game.gd#L630-L645)、[mission_manager.gd `_maybe_auto_start` L78-L90](file:///workspace/qian-1397hwtd/qa/src/scripts/world/mission_manager.gd#L78-L90)（`MissionManager._ready()` 在 `active==""` 时无条件调用）。
- 证据：[08-旧档迁移自动启动M01.png](evidence/08-旧档迁移自动启动M01.png)
- 是否阻塞：否（可放弃/完成 M01）。

#### BH-003　车辆以约 45° 抵住建筑角落后，前进/倒车/再上车均无法移动

- 严重级别：**P2**
- 复现步骤：
  1. 抢/上一辆出租车；
  2. 以约 45° 角斜向撞入街区建筑西侧墙角（车头/车角嵌入）；
  3. 按 S 倒车 1.5s、W 前进 0.8s，均无位移；
  4. F 下车后可下；再次 F 上车，按 S 仍无位移。
- 预期：车辆应能倒车脱离墙角，或至少有“脱困/翻正”机制。
- 实际：车辆完全静止（引擎提示仍在、HUD 驾驶提示仍在），只能弃车步行；该车永久卡死。
- 影响：玩家在狭窄街道/路口擦撞建筑后可能损失载具；追逐/限时任务中会直接导致失败。开放世界高频场景。
- 疑似代码：[vehicle.gd `_physics_process` L130-L170 `move_and_slide()`](file:///workspace/qian-1397hwtd/qa/src/scripts/actors/vehicle.gd#L130-L170)、[旋转矩形碰撞体 L67-L79](file:///workspace/qian-1397hwtd/qa/src/scripts/actors/vehicle.gd#L67-L79)。疑似旋转矩形与静态建筑角部互嵌，`move_and_slide` 无法解算分离。
- 证据：[09-车辆卡死无法倒车.png](evidence/09-车辆卡死无法倒车.png)
- 是否阻塞：否（可弃车）。

#### BH-004　随机事件失败后，HUD 永久残留“返回任务发布点”，但随机事件没有发布点

- 严重级别：**P2**
- 复现步骤：
  1. 在城内行走，触发随机事件「商店抢劫」（随机事件在玩家 3000px 内自动开始）；
  2. 被事件敌人击杀；
  3. 在医院复活并关闭失败面板。
- 预期：随机事件失败后清除任务目标；或提示“事件结束”，不应指向发布点。
- 实际：左上角持续显示 `Store Robbery / Return to the mission giver to restart`；随机事件 `giver` 为空，玩家无处可去，提示无法消除（直到开始下个任务/读档）。失败面板同时给出两条近义提示（见 BH-010）。
- 影响：误导玩家长途寻找不存在的发布点；HUD 长期占用任务栏。
- 疑似代码：[mission_manager.gd `current_objective` L147+](file:///workspace/qian-1397hwtd/qa/src/scripts/world/mission_manager.gd#L147-L165)（`state=="failed"` 恒返回 `mission.return_giver`）、[`_apply_failed` L960+](file:///workspace/qian-1397hwtd/qa/src/scripts/world/mission_manager.gd#L960-L985)。
- 证据：[05-随机事件失败HUD残留.png](evidence/05-随机事件失败HUD残留.png)
- 是否阻塞：否。

### P3

#### BH-005　损坏存档槽：无删除入口，且显示“自动存档不能手动覆盖”

- 严重级别：**P3**（数据清理受阻，易误解）
- 复现步骤：向手动槽 2 写入非法 JSON，打开“读取存档”。
- 预期：槽 2 显示“损坏”，提供“删除”/“从备份恢复”（若有 .bak）。
- 实际：槽 2 状态为红色“Saved data corrupted; unrecoverable”，下方却显示 `Autosaves cannot be overwritten manually.`，并且**没有删除按钮**；无法在 UI 内清理损坏槽。
- 影响：损坏槽永久占位；文案误导为“自动存档”。
- 疑似代码：[save_slots_panel.gd L154-L156](file:///workspace/qian-1397hwtd/qa/src/scripts/ui/save_slots_panel.gd#L154-L156)（corrupt 复用 `save.readonly` 且 disabled）、[L183-L196](file:///workspace/qian-1397hwtd/qa/src/scripts/ui/save_slots_panel.gd#L183-L196)（删除按钮在长文案 HBox 内被挤出/裁切）。
- 证据：[07-损坏存档槽无删除.png](evidence/07-损坏存档槽无删除.png)
- 是否阻塞：否。

#### BH-006　满血/满护甲仍可购买治疗/护甲，扣钱无收益

- 严重级别：**P3**（经济/体验）
- 复现步骤：
  1. 医院满血（100）购买 `Health +100 $200`；
  2. 观察余额。
- 预期：满值时按钮禁用或提示“已满”。
- 实际：余额 $370→$170，生命仍 100；护甲同理（未满可买，满值未验证禁用）。
- 影响：玩家误点损失金钱；商店缺少状态反馈（面板内不显示当前生命/护甲值）。
- 疑似代码：[hud.gd `_buy` L840-L867](file:///workspace/qian-1397hwtd/qa/src/scripts/ui/hud.gd#L840-L867)（无 `Game.health>=max` / `armor>=max` 检查）。
- 证据：[06-满血仍可购买.png](evidence/06-满血仍可购买.png)、[18-医院购买后HUD.png](evidence/18-医院购买后HUD.png)
- 是否阻塞：否。

#### BH-007　主线文案与世界观/POI 命名不一致（旧剧本残留）

- 严重级别：**P3**（叙事一致性）
- 现象：
  - M01 目标 `步行到老莫修车厂`，但 POI/世界名为 **涡轮工坊**（`poi.garage`）；英文为 `Mo's Garage` vs `Turbo Works`。
  - M01 第 5 步 `开车到北岸停车场`，实际目标是 **南港码头**（`poi.pier`）；英文 `Northshore lot` vs `Southport Pier`。
  - M01 对话/结算是 **老莫**，M01 发布与 M03/欢迎提示是 **米卡**。
  - M03 摘要 `去铁港喷漆洗白`，实际喷漆点是 **7号仓库**，城中无“铁港”。
- 影响：玩家按目标名找不到地点；剧情人物前后不一致，破坏沉浸感。
- 疑似代码：`data/i18n/zh.json` / `en.json` 的 `mission.m01.s2/s5/s8`、`mission.m01.summary`、`mission.m03.summary`；`data/missions.json` 的 `poi.pier` / `poi.garage` 映射。
- 证据：数据比对（见 `logs/` 与源码 zip 的 i18n），无需截图。
- 是否阻塞：否。

#### BH-008　商店/医院/设置面板半透明，世界元素穿透；与不透明读档/结果面板风格不一致

- 严重级别：**P3**（可读性/视觉一致性）
- 现象：医院商店面板上，世界中的红色 `St. Mary's Hospital` 招牌横穿商品行；设置面板可透出背景屋顶纹理；暂停菜单可透出建筑。读档槽面板（QA-1206 已改 0.96 不透明）与任务失败面板为不透明深底。
- 影响：亮色场景/招牌下文字对比度下降，长时间阅读疲劳；同类模态出现两种视觉规格。
- 疑似代码：[config.gd `PANEL_BG_SOFT` L15](file:///workspace/qian-1397hwtd/qa/src/scripts/core/config.gd#L15)、[`_theme` 面板 L104-L106](file:///workspace/qian-1397hwtd/qa/src/scripts/core/config.gd#L104-L106)、[hud.gd `_center_panel` L173+](file:///workspace/qian-1397hwtd/qa/src/scripts/ui/hud.gd#L173-L195)。
- 证据：[02-医院商店半透明.png](evidence/02-医院商店半透明.png)、[11-设置面板半透明.png](evidence/11-设置面板半透明.png)、[19-暂停菜单英文.png](evidence/19-暂停菜单英文.png)
- 是否阻塞：否。

#### BH-009　车辆附近没有 `[F]` 上车提示（仅任务抢车才有）

- 严重级别：**P3**（新手引导）
- 复现步骤：走到任意交通/停放车辆 110px 范围内；HUD 无任何 `[F]` 提示；按 F 可上车。
- 预期：可交互载具显示 `[F] 上车/抢车`，或首次靠近弹出教学。
- 实际：只有任务抢车（`missions.carjack_prompt()`）才显示 `[F]` 提示；普通车辆完全无提示。另发现 POI 提示半径为 130px、实际交互半径为 140px，130–140px 区间“可交互但无提示”。
- 影响：新玩家不知道 F 可上车，误以为只能步行；与 README 的控制说明脱节。
- 疑似代码：[hud.gd `_update_prompt` L618-L646](file:///workspace/qian-1397hwtd/qa/src/scripts/ui/hud.gd#L618-L646)（仅拼接 `[E]` POI 与任务抢车提示）、[player.gd `_try_enter_vehicle` L429+](file:///workspace/qian-1397hwtd/qa/src/scripts/actors/player.gd#L429-L470)、[game.gd `_on_interact` 140px](file:///workspace/qian-1397hwtd/qa/src/scripts/game.gd#L410-L421)。
- 证据：[10-车辆附近无F提示.png](evidence/10-车辆附近无F提示.png)、[13-成功上车.png](evidence/13-成功上车.png)
- 是否阻塞：否。

#### BH-010　任务失败面板同时显示两条近义提示

- 严重级别：**P3**（文案冗余）
- 现象：无检查点失败时，面板同时显示：
  - `No checkpoint. Return to the mission giver.`
  - `Return to the mission giver to restart`
- 影响：重复信息占用面板空间；对随机事件还是错误指引（见 BH-004）。
- 疑似代码：`mission_manager.gd _apply_failed` 组合 `mission.retry_none` 与 `mission.return_giver`；`hud.gd _render_result`。
- 证据：[04-超时失败重复提示.png](evidence/04-超时失败重复提示.png)
- 是否阻塞：否。

#### BH-011　开启 FPS 显示后与金钱同处右上角，边缘拥挤/轻度重叠

- 严重级别：**P3**（HUD 排版）
- 现象：`Show FPS` 开启后，`20 FPS` 绘制在 `$800` 上方同一角落，间距很小，低分辨率下贴近屏幕边缘。
- 影响：观感；不影响功能。
- 疑似代码：[hud.gd FPS 段 L283-L290](file:///workspace/qian-1397hwtd/qa/src/scripts/ui/hud.gd#L283-L290) 与金钱绘制同区域。
- 证据：[23-FPS显示.png](evidence/23-FPS显示.png)
- 是否阻塞：否。

---

## 四、PASS / FAIL / BLOCKED 矩阵

| 功能域 | 结果 | 说明与证据 |
| --- | --- | --- |
| 安装包完整性/校验 | **PASS** | 四包 SHA256 全 OK |
| 启动/主菜单/语言入口 | **PASS** | 冷启动 <10s；中英切换正常（[01-主菜单英文.png](evidence/01-主菜单英文.png)） |
| 新游戏/出生点 | **PASS** | 出生在安全屋南侧，M01 自动开始；HUD 完整 |
| 步行/疾跑 | **PASS** | WASD/Shift 生效；相机跟随（[12-步行与HUD.png](evidence/12-步行与HUD.png)）；未见穿模 |
| 抢车/驾驶/下车 | **FAIL** | 上车/驾驶/下车可用；但存在 BH-003 角落卡死、BH-009 无提示 |
| 战斗/武器/开火 | **PASS** | 开火扣弹 12→11，出现 1 星通缉（[16-开火通缉一星.png](evidence/16-开火通缉一星.png)） |
| 换弹 | **PASS（脚本）/ 手动未复验** | 冒烟覆盖；手动因随机事件死亡中断，未取得干净截图 |
| 通缉升星/降星 | **PASS（脚本）** | 手动见 1 星、旧档 2 星；降星/衰减以冒烟为准 |
| 被捕 | **PASS（脚本）** | 冒烟含 surrender/3 星不可捕/被捕失败任务/被捕无敌/警察停火 |
| 死亡/医院复活 | **PASS** | 死亡→医院，金钱 −$80，生命恢复（[17-死亡与医院.png](evidence/17-死亡与医院.png)） |
| 商店/安全屋/医院 | **FAIL** | 无任务时可买/可治疗；任务中全锁（BH-001）、满值可买（BH-006）、面板半透明（BH-008） |
| 主线 M01-M03 | **PASS（脚本）/ 手动部分** | 冒烟 3 条完整通关；手动 M01 到第 2 步，5 分钟超时失败（UI 正常） |
| 支线与随机事件 | **FAIL** | 随机事件可触发；失败后 HUD 残留错误目标（BH-004） |
| 存档/读档/多槽 | **PASS** | 4 槽（自动+3 手动）保存/读取/落点正确（[21-保存后.png](evidence/21-保存后.png)、[22-读档落点.png](evidence/22-读档落点.png)） |
| 损坏档 | **FAIL** | 能识别损坏；无删除入口+错误文案（BH-005） |
| 旧档迁移 | **FAIL** | 能加载 v1 并补默认值；但自动重开 M01（BH-002） |
| 中英热切 | **PASS** | 主菜单/暂停/设置/HUD 全量切换；无缺字（[19-暂停菜单英文.png](evidence/19-暂停菜单英文.png)） |
| 昼夜/天气 | **PASS** | 观察到 19:36 晴→夜间→小雨/雾；HUD 时间/天气同步 |
| HUD/小地图/全城地图 | **PASS** | 金钱/生命/护甲/弹药/通缉星/目标/地图正常（[15-全城地图.png](evidence/15-全城地图.png)） |
| 暂停/模态/设置 | **PASS（常规）/ 未复验死亡叠加** | Esc、暂停中 M 被拦截、设置项、F11 全屏正常（[14-全屏模式.png](evidence/14-全屏模式.png)）；“死亡结果+Esc 暂停”组合因测试环境窗口被干扰，未作为结论 |
| 失败重试 | **PASS（有限）** | 失败面板关闭后 HUD 指引回发布点；无“重试”按钮，需回发布点重接（设计如此） |
| 1280×720 | **PASS** | 冒烟 64/64；UI 无裁切 |
| 1920×1080 | **PASS** | 冒烟 64/64；UI 无裁切 |
| 2560×1440 | **BLOCKED** | X 桌面 1364×1024，窗口被钳制，无法有效测试 |
| Windows 实机 | **BLOCKED** | 无 Windows 主机 |
| 音频 | **BLOCKED** | 无 `/dev/snd`，dummy 驱动 |
| GPU/高帧率 | **BLOCKED** | 无 GPU，软件渲染 20 FPS（720p） |

---

## 五、对下游的可执行输入

### 给质量测试（下一轮复测重点）

1. 用真实输入重新验证 BH-001：在 M01 进行中依次对安全屋/军械店/医院按 E，确认是否仍全锁；修复后应只锁“任务发布点”。
2. 设计“车辆 45° 撞墙角”回归：W/S 各 2s、下车再上车，确认可脱困；覆盖出租车/跑车/警车。
3. 旧档迁移矩阵：v1 无 mission_state / v1 有 main_01 进行中 / v1 已通关；加载后不得自动开始任务。
4. 损坏档：非法 JSON、checksum 不符、`.bak` 可恢复三种；要求有删除入口且文案正确。
5. 随机事件失败：确认 HUD 目标清空，不再出现“返回发布点”。
6. 商店满值购买：生命/护甲/弹药满值时按钮禁用或拒绝并提示。
7. 1440p/4K 需在支持高分辨率的真机或改 Xvfb 分辨率复测；本轮 BLOCKED。

### 给迭代策划（优先级建议）

- **v0.1.5 必修**：BH-001（服务全锁）、BH-002（旧档自动开任务）、BH-003（车辆卡死）。
- **v0.1.5 应修**：BH-004（随机事件失败目标）、BH-005（损坏槽清理）、BH-006（满值购买）。
- **可排期**：BH-007（文案统一）、BH-008（面板不透明度统一）、BH-009（F 提示）、BH-010/BH-011（文案/排版）。

### 给游戏策划（内容一致性）

- 统一 M01 发布人/地点：米卡 + 涡轮工坊，还是老莫 + 老莫修车厂；同步中英 i18n、对话、目标、结算。
- 统一 `北岸停车场` vs `南港码头`、`铁港` vs `7号仓库`。
- 明确随机事件是否有“发布点”；若没有，失败文案改为“事件结束/已错过”，并从 HUD 清除。

---

## 六、源码定位索引（v0.1.4 源码包）

所有行号基于 `Blacktide-source-v0.1.4.zip` 解包后的 `scripts/`：

- `scripts/game.gd` L410-L421：`_on_interact` 任务中直接 `busy`，锁全部 POI 服务（BH-001）。
- `scripts/core/game.gd` L630-L645：`_migrate_v1` 默认 `auto_started=false`（BH-002）。
- `scripts/world/mission_manager.gd` L78-L90：`_ready()` 无条件 `_maybe_auto_start()`（BH-002）。
- `scripts/world/mission_manager.gd` L147-L165：`current_objective()` 失败态恒返回 `mission.return_giver`（BH-004）。
- `scripts/world/mission_manager.gd` L960-L985：`_apply_failed` 组合 `retry_none` + `return_giver`（BH-004/BH-010）。
- `scripts/actors/vehicle.gd` L67-L79、L130-L170：旋转矩形碰撞 + `move_and_slide`（BH-003）。
- `scripts/ui/save_slots_panel.gd` L154-L156、L183-L196：损坏槽复用 `save.readonly` 且删除按钮布局（BH-005）。
- `scripts/ui/hud.gd` L840-L867：`_buy` 无满值检查（BH-006）。
- `scripts/ui/hud.gd` L173-L195：`_center_panel` 面板样式来源（BH-008）。
- `scripts/core/config.gd` L14-L15、L104-L106：`PANEL_BG_SOFT` 与主题面板（BH-008）。
- `scripts/game.gd` L240-L270：`_update_prompt` 无普通载具 `[F]` 提示（BH-009）。
- `data/i18n/zh.json` / `en.json`：`mission.m01.s2/s5/s8`、`mission.m01.summary`、`mission.m03.summary`（BH-007）。

---

## 七、附件

- 证据目录：[reports/v0.1.4/evidence/](file:///workspace/qian-1397hwtd/reports/v0.1.4/evidence/)
- 冒烟日志：`evidence/logs/smoke-720p.log`、`evidence/logs/smoke-1080p.log`
- 手动会话日志：`evidence/logs/manual-B.log`
- 版本构建材料：`<TRAE_USER_SHARED_PATH>/agv2_b18475381e57759c2268a2ad9f59e3e2d69fff07/game-build-v0.1.4/`

### 测试后清理

- 已终止全部 `Blacktide.x86_64` 进程；
- 所有存档/设置写入隔离目录 `qa/run_home*`，未触碰用户存档；
- 未修改任何游戏代码或构建文件。
