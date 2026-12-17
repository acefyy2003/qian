# v0.1.2 任务拆分、依赖顺序与测试矩阵

> 本文把 `00~03` 的需求拆成可直接派给 Godot 开发/QA 的任务，并给出测试矩阵、平台验证步骤与冒烟 47 项清单。
> 工作量口径：**S** 单点/1 文件；**M** 跨 2~4 文件、一个系统内闭环；**L** 跨系统/需要新数据/UI/测试；**XL** 新子系统或内容管线。

---

## 1. 任务总表

| ID | 任务 | 主要文件/数据 | 依赖 | 工作量 | 验收 ID |
| --- | --- | --- | --- | --- | --- |
| **T01** | 数据/i18n 冻结：29 新键、M02 字段、building_style/vehicles 字段、lint 规则 | `data/i18n/*.json`、`data/missions.json`、`data/vehicles.json`、`data/building_style.json`、`data.gd` | — | M | AC-QA2-05 |
| **T02** | M02 结构定稿与旧档迁移设计：`revision`、`mission_revision`、`revision_reset` | `data/missions.json`、`game.gd`、`mission_manager.gd` | T01 | M | AC-M02-08 |
| **T03** | 美术映射表冻结：tile 名称→坐标、分区主材、POI 立面、阴影参数 | `building_style.json`、`city_tileset.index.txt`、`02-art-phase2a.md` | — | S | AC-ART2-01 |
| **T04** | V111-01 摘要 i18n + V111-04 损坏槽三态/恢复 | `game.gd`、`loc.gd`、`main_menu.gd`、`save_slots_panel.gd` | T01 | M | AC-R3-01/04 |
| **T05** | V111-02 被捕失败 + V111-03 被捕提示 | `game.gd`、`mission_manager.gd`、`hud.gd`、i18n | T01 | M | AC-R3-02/03 |
| **T06** | V111-06 F11 + V111-08 欢迎 + V111-09 失败指引 | `main.gd`、`game.gd`、`mission_manager.gd`、`hud.gd`、`missions.json` | T01、T05 | L | AC-R3-05/06/07 |
| **T07** | V111-05 世界标签 i18n：建筑/POI/标记/HUD/商店/对话/结果 | `city_builder.gd`、`building_node.gd`、`mission_marker.gd`、`mission_manager.gd`、`hud.gd` | T01、T04 | M | AC-R3-08 |
| **T08** | 美术 2A：建筑屋顶/南立面 tile 化（POI + residential/docks） | `city_builder.gd`、`building_node.gd`、`city_data.gd`、`building_style.json` | T03 | L | AC-ART2-01~04/11/12 |
| **T09** | 美术 2A：救护/巴士进交通（权重/上限/主干道/卡住回收） | `vehicles.json`、`spawner.gd`、`traffic_car.gd` | T01 | M | AC-ART2-07/08 |
| **T10** | 美术 2A：90° 视觉吸附（visual_root/车灯/回差） | `vehicle.gd`、`traffic_car.gd`、`police_car.gd` | — | M | AC-ART2-09/10 |
| **T11** | 美术 2A：夜间阴影柔化/随夜降 alpha/亮窗联动 | `building_node.gd`、`day_night.gd`、`chunk_manager.gd` | T08 | M | AC-ART2-05/06 |
| **T12** | `carjack` 能力：生成目标车/车主、进入完成、目击升星、重试重建 | `mission_manager.gd`、`spawner.gd`、`pedestrian.gd`、`vehicle.gd` | T01、T02 | L | AC-M02-03~06/08 |
| **T13** | M02 数据/i18n/迁移落库：5 阶段、对话、教学、revision | `missions.json`、`i18n/*.json`、`game.gd`、`mission_manager.gd` | T01、T02、T12 | M | AC-M02-01/02/07/08 |
| **T14** | M02 手动全流程 + 失败/检查点/旧档迁移实机 | 测试脚本/截图/日志 | T13 | L | AC-M02-01~08 |
| **T15** | 冒烟 37→47 + 三档原生分辨率脚本/`[RES]` 日志 | `smoke_runner.gd`、构建脚本、`README` | T04~T14 | L | AC-QA2-01/02 |
| **T16** | 手动回归：旧 37、五项 UI、美术 2A、M02、门控 | 测试脚本/截图 | T15 | L | AC-QA2-03 |
| **T17** | 截图基线：每档 26 张、命名统一、对比图 | 构建脚本、`build/shots-v0.1.2/` | T15/T16 | M | AC-QA2-02 |
| **T18** | Windows 实机验证：启动/读档/输入/音频/路径/DPI | Windows 10/11 实机或 VM | T15 | L | AC-PLAT-01~03 |
| **T19** | 原生 1920×1080 / 2560×1440 验证 | 真实 GPU/显示环境 | T15 | L | AC-PLAT-04~06 |
| **T20** | 音频 25 项听测 + `ui_click`/`throw` 修复 | `audio.gd`、`grenade.gd`、真实音频设备 | T15 | M | AC-PLAT-07/08 |
| **T21** | 出包：源码/Linux/Windows、README、已知问题、变更记录 | `export_presets.cfg`、`README.md` | T18~T20 | M | AC-QA2-05/06 |
| **T22** | 交用户试玩、收集反馈、按反馈复验 | 包、反馈记录 | T21 | S | 交付流程 |

---

## 2. 依赖顺序与并行

### 2.1 硬依赖链

```
T01 ──┬─ T02 ── T12 ── T13 ── T14
      ├─ T04 ── T07
      ├─ T05 ── T06
      ├─ T09
      └─ T13
T03 ── T08 ── T11
T10（独立）
T04..T14 ── T15 ── T16 ── T17
T15 ──┬─ T18
      ├─ T19
      └─ T20
T18..T20 ── T21 ── T22
```

### 2.2 推荐并行轨

| 轨 | 任务 | 说明 |
| --- | --- | --- |
| 数据轨 | T01 → T02 / T03 | 先冻结字段/key/tile 映射，避免边做边改 |
| 归档轨 | T04 → T05 → T06 → T07 | 同一 HUD/存档/任务文件，串行避免冲突 |
| 美术轨 | T08 → T11；T09、T10 可并行 | T08 先做 1 栋 POI + 1 街区 Gate，再铺 |
| 内容轨 | T12 → T13 → T14 | T12 能力先于 M02 数据；T14 必须手动 |
| 回归轨 | T15 → T16 → T17 | 冒烟扩项可提前写，最终跑在功能后 |
| 平台轨 | T18/T19/T20 提前准备环境 | 环境不可得尽早报 BLOCKED |
| 出包轨 | T21 → T22 | 先交用户，再按反馈复验 |

### 2.3 提交粒度

- 每个任务一个提交或一组小提交；格式 `feat(v0.1.2): T05 arrest fails mission`。
- 数据与代码分开：先 `data/*.json`/i18n，再逻辑。
- 美术子项分别提交：屋顶/立面、交通、吸附、夜间阴影各一次。
- 冒烟断言与功能同提交；旧 37 项不得改写通过条件。

---

## 3. 模块验收标准

### 3.1 存档与归档（T04）

| 验收 | 测试要点 |
| --- | --- |
| 摘要 i18n | 中英切换 3 次；旧档 key/空 key/自由模式；主菜单+4 卡 |
| 损坏槽四态 | missing/valid/recovered/corrupt；`.bak` 摘要；恢复；删除确认 |
| 日志 | 同槽一次会话最多 1 次解析失败；不刷屏 |
| 回归 | 槽位独立/自动槽只读/`.bak` 恢复/v1 迁移/载具读档全部 PASS |

### 3.2 任务状态（T05/T06/T12/T13）

| 验收 | 测试要点 |
| --- | --- |
| 被捕失败 | 开始即停表；释放后失败面板；原因 arrest；无 timeout |
| 被捕提示 | 0.3 s 后无 G；中英同步 |
| 失败指引 | 面板持久；有检查点 R；无检查点回发布点；重接清 failed |
| carjack | 生成车/车主；目击升星一次；先杀车主不升星；重试重建 |
| M02 | 5 阶段、2 检查点、奖励/解锁/自动存档；s4 自动下车 |
| 迁移 | 旧 M02 进行中清空回可接；已完成不回滚；提示 revision_reset |

### 3.3 世界标签（T07）

| 验收 | 测试要点 |
| --- | --- |
| 建筑/POI | 招牌/地图名中英同步；不重建世界 |
| 任务标记/HUD | 目标/标记/倒计时文本同步；任务不丢 |
| 商店 | 打开时切语言重建；购买状态保持 |
| 对话/结果/失败 | 当前行/标题/原因同步；不跳行 |
| 门控 | 切换不解除暂停、不触发自动存档 |

### 3.4 美术 2A（T08~T11）

| 验收 | 测试要点 |
| --- | --- |
| 屋顶/立面 | 1 POI + 1 街区 Gate；15 POI；residential/docks；接缝/遮挡/招牌 |
| 夜间 | 亮窗；阴影 alpha/柔化；路口/公园可读；白天阴影仍在 |
| 交通 | 救护/巴士出现率/上限/主干道/卡住回收/任务路线 |
| 吸附 | 0/90/180/270；45° 回差；车灯；倒车；存档 |
| 性能 | 1280×720 软件渲染 ≥33 FPS；无每帧重建；内存不持续增长 |

### 3.5 回归与出包（T15~T21）

| 验收 | 测试要点 |
| --- | --- |
| 冒烟 | 47/47 PASS；failures=0；旧 37 项全保留 |
| 分辨率 | 原生 1280×720/1920×1080/2560×1440；每档 26 张 |
| 平台 | Windows/音频有证据或明确 BLOCKED |
| 稳定性 | 30 分钟运行无崩溃；退出进程结束 |
| 交付 | 包先交用户；README/已知问题/变更记录完整 |

---

## 4. 测试矩阵

### 4.1 功能与归档（P0）

| ID | 用例 | 步骤 | 期望 | 证据 |
| --- | --- | --- | --- | --- |
| F-01 | 摘要 i18n | 存档→主菜单切 EN→切中→读档面板切 EN | 任务名同步；无混排；旧档可读 | 截图 + `save_summary_i18n` |
| F-02 | 损坏槽可恢复 | 删主档留 `.bak`→开读档面板→恢复 | 显示可恢复；恢复成功；主档写回 | 截图 + `save_probe_corrupt` |
| F-03 | 损坏槽不可恢复 | 主档+`.bak` 都改坏 | 显示无法恢复；Load 禁用；Delete 二次确认 | 截图 |
| F-04 | 任务中被捕 | M02 s3 升 1 星→G→等待 | 停表；失败 arrest；释放后面板；无 timeout | 截图 + `arrest_fails_mission` |
| F-05 | 被捕提示 | 被捕 0~0.3 s / 0.3 s 后 | 无 G / 显示 “不要抵抗” | 截图 |
| F-06 | F11 任意 UI | 暂停/设置/商店/地图/对话中按 F11 | 全屏切换；面板不关；暂停保持 | 截图 + `fullscreen_any_ui` |
| F-07 | 欢迎一次 | 新游戏/读档/回菜单继续/重载 | 只有新游戏一次；文案指向米卡 | 日志 + `welcome_once` |
| F-08 | M01 s2 失败 | 超时→等 10 s→回工坊→E | 面板持久；指引回工坊；可重接；从 s1 | 截图 + `mission_fail_guidance` |
| F-09 | 世界标签 | M01 s1 切 EN/中；POI；商店；对话；地图 | 全部同步；无中文残留 | 截图 + `world_labels_i18n` |
| F-10 | UI 门控回归 | 商店/地图/对话/暂停/存档打开 5 s | 世界冻结；关闭恢复；嵌套正确 | 截图/像素差 |
| F-11 | 旧 37 项 | 跑冒烟 | 37 项全 PASS | `smoke-v0.1.2.log` |

### 4.2 美术 2A

| ID | 用例 | 步骤 | 期望 | 证据 |
| --- | --- | --- | --- | --- |
| A-01 | POI 屋顶/立面 | 看涡轮工坊/仓库/医院/夜店 | 屋顶/包边/南立面/招牌正确；无接缝 | 4 张截图 |
| A-02 | 普通建筑 | residential 1 街区、docks 1 街区 | 屋顶不单调；立面不穿帮；地面不透出 | 2 张截图 |
| A-03 | 全 POI | 15 POI 逐一截图 | 每类招牌/入口可读 | 15 张缩略图 |
| A-04 | 夜景 | 23:30 路口/公园/建筑南侧 | 可读；无大块硬阴影；亮窗正确 | 3 张截图 |
| A-05 | 白天阴影 | 12:00 同位置 | 阴影仍在但柔和；方向右下 | 1 张截图 |
| A-06 | 救护/巴士 | 驾车 2 分钟；统计同屏 | 各至少 1；上限 1；不卡路口 | 截图 + 日志 |
| A-07 | 巴士路口 | 跟随巴士过 5 个路口 | 优先直行；不骑人行道；卡住 8 s 回收 | 日志/视频 |
| A-08 | 90° 吸附 | 0→45→90；45° 附近微调；倒车；夜间车灯 | 无斜切/抖动；车灯一致；物理不变 | 前后对照截图 |
| A-09 | 存档朝向 | 45° 保存→读档 | 物理朝向恢复；视觉重新吸附 | 截图 |
| A-10 | 性能 | 各 Gate 同位置 10 s | ≥33 FPS；无持续内存增长 | `perf/art2a_fps.txt` |

### 4.3 M02

| ID | 用例 | 步骤 | 期望 | 证据 |
| --- | --- | --- | --- | --- |
| M-01 | 接取 | M01 完成→工坊 | 列表出现；奖励 $800+25；M03 不出现 | 截图 |
| M-02 | s1 对话 | 接取→读完 5 行 | 目标变夜店；不传送 | 截图 |
| M-03 | s3 生成 | 到后巷 | 跑车+车主；`[F] 抢车`；车主无抢劫提示 | 截图 |
| M-04 | 目击升星 | 车主存活上车 | 通缉 +1；车主逃；只一次 | 截图/日志 |
| M-05 | 先杀车主 | 杀车主→上车 | 不通缉；任务继续 | 截图 |
| M-06 | 送车 | 到仓库停 1.5 s | 自动下车；s5 对话 | 截图 |
| M-07 | 结算 | 完成 s5 | $800/护甲+25/main_index=2/M03 可接/自动存档 | 截图 + 存档 |
| M-08 | s3 失败 | 打爆目标车→R | 重新生成车/车主；step=s3 | 截图 + `m02_full_playthrough` |
| M-09 | s4 被捕 | 送车途中被捕→释放→R | s4 检查点恢复；无 timeout | 截图 |
| M-10 | 旧档迁移 | 旧 M02 进行中/已完成 | 进行中回可接；已完成不回滚；提示 | 截图/日志 |
| M-11 | 回归 | M01 全流程 | 8 阶段/奖励/检查点不变 | 冒烟 |

### 4.4 平台：Windows（P0 门禁）

> **当前 Linux 容器不能替代 Windows 实机。** 如果开发/QA 环境没有 Windows 10/11 x64（实机、VM 或云桌面），该项直接标 `BLOCKED`，写明缺什么；不得用 zip 完整性/交叉导出成功冒充通过。

| 步骤 | 操作 | 期望 | 证据 |
| --- | --- | --- | --- |
| W-01 | 导出 Windows Desktop（x86_64），确认 `.exe`+`.pck` 同目录 | 可启动；无缺 DLL/缺 pck | 导出日志/目录截图 |
| W-02 | Windows 10/11 双击启动 | 进入主菜单；无 SmartScreen 阻断（或记录绕过步骤） | 截图 |
| W-03 | 新游戏→移动→上车→驾驶 | 输入正常；WASD/鼠标/F/E/R/M/Esc/F1/F11 | 截图/录屏 |
| W-04 | 保存槽 1→退出→重启→读取 | 存档可读；载具/任务恢复 | 截图 + `save_1.json` |
| W-05 | 音频：枪声/UI/音乐/警笛/引擎 | 有声音；无爆音；音量滑杆有效 | 录音/听测表 |
| W-06 | 路径：`%APPDATA%\Godot\app_userdata\...` | 存档/设置写入正确；中文路径不崩 | 目录截图 |
| W-07 | DPI 100%/125%/150% | HUD/菜单不重叠/不裁切 | 3 张截图 |
| W-08 | 窗口/全屏/Alt+Tab | 切换正常；不卡死；F11 有效 | 截图 |
| W-09 | 30 分钟运行 | 无崩溃/无内存暴涨 | 任务管理器截图 |

**通过标准**：W-01~W-09 全部有证据；任一项失败则 G-G 不通过。若 `BLOCKED`，README 必须写“Windows 未验证”，不得宣称跨平台通过。

### 4.5 平台：原生 1920×1080 / 2560×1440（P0 门禁）

> 当前 Xvfb 上限 1364×1024，v0.1.1 的 1080/1440 实际被夹到 1364×934。**只有 `DisplayServer.window_get_size()` 等于请求值才算原生通过。**

| 步骤 | 操作 | 期望 | 证据 |
| --- | --- | --- | --- |
| R-01 | 准备真实 GPU/显示环境（至少 2560×1440 可用） | `xrandr`/显示设置能看到 2560×1440 | 环境截图 |
| R-02 | `./Blacktide.x86_64 --resolution 1920x1080 -- --smoke` | 日志 `[RES] requested=1920x1080 actual=1920x1080`；47/47 | 日志 |
| R-03 | 同上 2560×1440 | `[RES] ... actual=2560x1440`；47/47 | 日志 |
| R-04 | 1080p 手动：HUD 四角/商店/地图/存档/失败 | 无重叠/裁切/溢出 | 26 张截图 |
| R-05 | 1440p 手动：同上 | 无重叠/裁切/溢出 | 26 张截图 |
| R-06 | 1080p/1440p 性能 | 同场景不低于 720p 的 90% 或记录基线 | FPS 截图 |
| R-07 | 原生 1280×720 对照 | 三档布局比例一致 | 26 张截图 |

**通过标准**：R-02/R-03 的实际尺寸必须等于请求；若被夹取，记 `FAIL`，不得写“请求成功”。环境不可得记 `BLOCKED`。

### 4.6 平台：音频 25 项听测（P0 门禁）

#### 4.6.1 先修两个静音缺陷

| 缺陷 | 现状 | 修复要求 |
| --- | --- | --- |
| `ui_click` 不存在 | `SFX_FILES` 只有 `click`，但代码大量 `Audio.sfx("ui_click")` | 增加 `ui_click` 别名指向 `ui_click.wav`，或统一改调用；所有 UI 点击必须有声 |
| `throw` 不存在 | `grenade.gd` 调 `Audio.sfx("throw")` | 用现有音频做临时占位（建议 `reload` 低音量、pitch 1.4~1.6），并在 README/音频表标注“占位”；不得静音 |

#### 4.6.2 25 项清单

| # | 资产 | 触发 | 期望 |
| --- | --- | --- | --- |
| 1 | `shot_pistol.wav` | M9 开枪 | 清晰单发；距离衰减 |
| 2 | `shot_smg.wav` | VP9 连发 | 连发不爆音；不吞尾音 |
| 3 | `shot_shotgun.wav` | 破门者 12 | 低频厚；不削波 |
| 4 | `shot_rifle.wav` | 游骑兵 AR | 单发/连发正常 |
| 5 | `reload.wav` | R 换弹 | 与换弹动画同步 |
| 6 | `hit.wav` | 玩家/敌人受击 | 有反馈；不刺耳 |
| 7 | `hit_wall.wav` | 子弹打墙/车 | 位置衰减正确 |
| 8 | `explosion.wav` | 手雷/车辆爆炸 | 无爆音；远处衰减 |
| 9 | `footstep_0.wav` | 步行 | 左右脚交替可辨 |
| 10 | `footstep_1.wav` | 步行 | 与 0 不重复 |
| 11 | `pickup.wav` | 拾取现金/包裹/武器 | 每次拾取有声 |
| 12 | `cash.wav` | 购买/奖励 | 与 UI 不重叠爆音 |
| 13 | `ui_click.wav` | 菜单/暂停/设置/商店按钮 | **修复后**每次点击有声 |
| 14 | `mission_complete.wav` | 任务完成 | 与成功面板同步 |
| 15 | `mission_fail.wav` | 任务失败/被捕 | 与失败面板同步 |
| 16 | `death.wav` | 玩家死亡 | 只播一次；不进医院时也播 |
| 17 | `levelup.wav` | 获得武器 | 不与 UI 点击重叠爆音 |
| 18 | `thunder.wav` | 暴雨闪电 | 与闪屏同步；距离感 |
| 19 | `ambient_city.wav` | 进入世界 | 循环无缝；暂停时停/低 |
| 20 | `engine.wav` | 驾驶 | 随速度变调；停车淡出；循环无缝 |
| 21 | `siren.wav` | 警车追逐 | 距离衰减；警车消失后停 |
| 22 | `rain.wav` | — | **当前未接入**；记录“未使用/是否接入”决定，不得假装听过 |
| 23 | `music_menu.ogg` | 主菜单 | 循环；切场景淡出 |
| 24 | `music_city.ogg` | 自由探索 | 循环；通缉时切 chase |
| 25 | `music_chase.ogg` | 3 星+ | 循环；通缉清零淡回 city |

#### 4.6.3 听测步骤

1. 真实设备：`pactl info` 确认 PulseAudio/PipeWire；`aplay -l` 确认声卡；禁止 dummy driver。
2. 启动游戏，先打印/确认 `AudioServer.get_driver_name()` 不是 `Dummy`。
3. 音乐总线：菜单/城市/追逐各听 30 s；切场景淡入淡出无爆音。
4. SFX 总线：按表逐项触发；每项至少 2 次；近/远各 1 次。
5. 音量：Master/Music/SFX 各 0%/50%/100%；0% 静音、100% 不削波；重启保持。
6. 循环：ambient/engine/siren/music 连续 2 分钟；接缝无可闻“啪”。
7. 暂停：暂停时音乐/环境声处理符合设计；恢复不叠音。
8. 记录：`audio-checklist.md` 每行写资产、触发、期望、实测、PASS/FAIL、证据（录音/视频时间点）。
9. Windows：WASAPI 再跑一遍 1~25；确认无 dummy、无爆音、无延迟。

**通过标准**：25 项全部有签字记录；`ui_click`/`throw` 修复；`rain.wav` 明确“未使用/下轮接入”；任何静音/爆音/循环断裂记 FAIL。

### 4.7 回归矩阵

| 回归项 | 方法 | 通过标准 |
| --- | --- | --- |
| BS-01 抢劫 | 对准行人 3 s 不按键/长按 0.9 s/UI 阻断 | 不自动抢；只结算一次；UI 阻断 |
| BS-02 菜单/暂停/设置/商店 | 中英切换 3 次 | 即时刷新；无混排 |
| BS-03 存档 | 槽 1/2/3、自动槽、`.bak`、v1 迁移 | 全 PASS |
| BS-04 载具 | 驾驶中存读、安全落点、3 s 保护 | 回驾驶位；不刷车道 |
| BS-05 检查点 | M01 s4/s6 失败重试 | 状态/载具/位置正确 |
| BS-06 被捕 | 1~2 星/G/3 星拒捕 | 罚款/释放/拒捕正确；任务失败 |
| BS-07 门控 | 商店/地图/对话/暂停 5 s | 世界冻结；关闭恢复 |
| 武器 | 4 枪+拳/球棒/手雷 | 伤害/弹药/切换/投掷正常 |
| 任务 | M01 8 阶段、S01/S02/R02、M03 可接 | 无回归；M02 新流程通过 |
| 美术 | 角色四方向、载具、tile、UI、FX | 无错位/紫块/缺图 |
| 性能 | 720p 软件渲染 30 分钟 | ≥33 FPS；无持续内存增长 |

---

## 5. 冒烟 47 项清单

> 37 项旧断言全部保留，标签与通过条件不改；新增 10 项必须检查状态/数值/文本，不能只查“面板可见”。

### 5.1 旧 37 项（保留）

| # | label | 断言 |
| --- | --- | --- |
| 1 | `i18n_menu_buttons` | 主菜单英文按钮无中文 |
| 2 | `game scene created` | 游戏场景实例化 |
| 3 | `spawn health 100` | 新游戏生命 100 |
| 4 | `player movement tick` | 移动输入使位置变化 |
| 5 | `gunshop opens` | 军械店面板可见 |
| 6 | `player enters vehicle` | 玩家进入载具 |
| 7 | `vehicle drives` | 载具位移 >20 px |
| 8 | `mission active after dialog` | 对话后任务 active |
| 9 | `robbery_no_input_no_wanted` | 对准行人 3 s，不通缉/不加钱 |
| 10 | `robbery_hold_e_once` | 长按 E 0.9 s 只结算一次 |
| 11 | `robbery_blocked_in_ui` | 商店打开时不能抢 |
| 12 | `shop_freezes_world` | 商店 5 s 时间/血量不变 |
| 13 | `map_freezes_world` | 地图打开时间不变 |
| 14 | `pause menu opens` | 暂停菜单可见 |
| 15 | `modal_nested_close` | 暂停内嵌设置关闭后仍暂停 |
| 16 | `i18n_pause` | 暂停英文无中文 |
| 17 | `i18n_settings` | 设置英文标签正确 |
| 18 | `i18n_shop` | 商店英文物品名正确 |
| 19 | `i18n_key_parity` | zh/en 键集合一致 |
| 20 | `no_hardcoded_ui_text` | 无硬编码可见文本 |
| 21 | `save_slots_independent` | 槽 1/2/3 独立 |
| 22 | `autosave_readonly` | 自动槽不可手动写 |
| 23 | `save_bak_recover` | `.bak` 恢复 |
| 24 | `save_v1_migration` | v1 档迁移 |
| 25 | `load_vehicle_restores` | 驾驶中存读回驾驶位 |
| 26 | `load_safe_spawn` | 读档不落车道 |
| 27 | `load_invuln` | 读档保护期 |
| 28 | `mission packages spawned` | 任务包裹生成 |
| 29 | `mission completed` | 任务结算/奖励 |
| 30 | `mission_checkpoint_retry` | 检查点重试 |
| 31 | `mission_death_no_hospital` | 任务死亡不进医院 |
| 32 | `mission_abandon_reavailable` | 放弃后可重接 |
| 33 | `arrest_by_cop` | 警员接近被捕 |
| 34 | `arrest_surrender` | G 投降被捕 |
| 35 | `arrest_blocked_3stars` | 3 星拒捕 |
| 36 | `weapons_melee_grenade` | 近战/手雷可用 |
| 37 | `m01_full_playthrough` | M01 8 阶段全流程 |

### 5.2 新增 10 项（38~47）

| # | label | 断言（必须检查状态/数值/文本） |
| --- | --- | --- |
| 38 | `save_summary_i18n` | 存档 active M01→切 EN→主菜单/读档摘要含 `Homecoming`、无 CJK；切回中文含“归乡”；旧 key 档回退可读 |
| 39 | `arrest_fails_mission` | M02 active→触发被捕→`state != active`、`failure_reason=arrest`、`_time_left` 停止、40 s 无 timeout；0.3 s 后被捕文本不含 G/按 G |
| 40 | `save_probe_corrupt` | 主档坏+`.bak` 好→`save_probe=recovered`、`save_info.source=bak`、`restore` 后主档有效；双坏→`corrupt`；空→`missing` |
| 41 | `world_labels_i18n` | 切 EN 后任务标记/ HUD 目标/建筑 POI 标签/商店标题均无 CJK；切回中文无英文句子；任务状态不变 |
| 42 | `fullscreen_any_ui` | 打开暂停/设置，模拟 F11→窗口模式改变；面板仍可见；再按恢复；`Cfg.settings.fullscreen` 同步 |
| 43 | `welcome_once` | 新游戏通知含 `Mika`/“米卡”1 次；读档/重载后通知队列不含 welcome；文案不含 `Chen`/“老陈” |
| 44 | `mission_fail_guidance` | M01 s2 超时→失败面板 10 s 后仍 visible；无检查点文本含“回…工坊/return”；marker 指向 giver；重接后 failed 清空 |
| 45 | `traffic_ambulance_bus` | 强制加权生成 200 次→ambulance/bus 均出现；同屏各 ≤1；bus 只在主干道；卡住 8 s 回收 |
| 46 | `vehicle_visual_snap` | 设 vehicle.rotation=30°→sprite 视觉角为 0/90/180/270 之一；物理 rotation 仍 30°；50°→90°；车灯方向与视觉一致 |
| 47 | `m02_full_playthrough` | M02 5 阶段跑通：s3 目击 +1、s4 停车/下车、s5 结算 $800/护甲+25、`main_index=2`、M03 available、`completed` 含 main_02 |

### 5.3 日志格式

```
[SMOKE] begin v0.1.2
[RES] requested=1920x1080 actual=1920x1080
[PASS] label
[FAIL] label
[SMOKE] failures=0
[SMOKE] ALL PASS
```

- `[RES]` 由启动/冒烟开头打印；平台门禁解析该行，actual ≠ requested 记 FAIL。
- `failures=0` 且 47 个 `[PASS]` 才算通过；不能只数 `[PASS]`。
- 每个新断言失败时必须打印关键值（如 `state=`, `reason=`, `probe=`, `visual=`, `physics=`），便于复现。

---

## 6. 测试环境与执行顺序

### 6.1 环境

| 环境 | 用途 | 最低要求 |
| --- | --- | --- |
| Linux 开发容器 | 日常开发/冒烟 720p | Godot 4.7.2、Xvfb 1280×720、软件渲染可 |
| Linux 原生 1080/1440 | R-02~R-07 | 真实 GPU/显示，至少 2560×1440 |
| Windows 10/11 x64 | W-01~W-09 | 实机/VM/云桌面，GPU 或软件渲染 |
| 真实音频设备 | 25 项听测 | ALSA/Pulse/PipeWire 或 Windows WASAPI，禁止 dummy |

### 6.2 执行顺序

1. 开发自测：每任务完成即跑相关冒烟片段；旧 37 项保持绿。
2. T15：全量冒烟 47/47（720p）。
3. T16：手动回归（五项 UI、世界标签、美术 Gate、M02、门控）。
4. T17：三档截图（720 原生；1080/1440 需真实环境）。
5. T18/T19/T20：平台/音频，可并行准备，但必须在 T21 前完成或明确 BLOCKED。
6. T21：出包，README 写清“已验证/未验证/BLOCKED”。
7. T22：先交用户；用户试玩后再做下一轮测试复验。

### 6.3 失败处理

| 情况 | 处理 |
| --- | --- |
| 旧 37 项任一变红 | 停止新增功能，先修回归；不得改旧断言通过条件 |
| 冒烟 47 项有 FAIL | 记录 label/关键值；修复后全量重跑，不做“单点跳过” |
| 分辨率被夹取 | 记 FAIL/BLOCKED；不得用 1364×934 冒充 1080/1440 |
| 无 Windows/音频设备 | 记 BLOCKED；README 明写；G-G 不通过 |
| 美术 Gate 接缝/遮挡失败 | 回退该分区 tile 化，保留 POI；不强行铺开 |
| M02 检查点重试状态错 | 先修检查点实例重建；不继续 M03/其他内容 |
| 范围膨胀 | 冻结清单；P1/P2 一律不做 |

---

## 7. 交付检查表

- [ ] T01~T14 全部提交；数据/代码分开提交。
- [ ] 冒烟 47/47、`[SMOKE] failures=0`、日志可读。
- [ ] 三档截图各 26 张；1080/1440 为原生尺寸。
- [ ] Windows 验证表、原生分辨率表、音频 25 项表均有证据或明确 BLOCKED。
- [ ] 旧 37 项、BS-01~07、M01/S01/S02/R02、3 星拒捕回归通过。
- [ ] M02 手动全流程 + 失败/检查点/旧档迁移通过。
- [ ] README 更新版本、操作、存档、已知问题、平台验证结论、变更记录。
- [ ] 先交用户，再按反馈测试复验；不直接推 `main`。
