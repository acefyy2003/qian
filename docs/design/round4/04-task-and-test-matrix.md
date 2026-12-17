# v0.1.3 任务拆分、依赖顺序与测试矩阵

> 本文把 `00~03` 的需求拆成可直接派给 Godot 开发/QA 的任务，并给出测试矩阵、平台验证步骤、冒烟 55 项与截图基线。
> 工作量口径：**S** 单点/1 文件；**M** 跨 2~4 文件、一个系统内闭环；**L** 跨系统/需要新数据/UI/测试；**XL** 新子系统或内容管线。

---

## 1. 任务总表

| ID | 任务 | 主要文件/数据 | 依赖 | 工作量 | 验收 ID |
| --- | --- | --- | --- | --- | --- |
| **T01** | 数据/i18n 冻结：31 新键、M03 字段、`building_style.night`/`enabled_districts`、lint 规则 | `data/i18n/*.json`、`data/missions.json`、`data/building_style.json`、`data.gd` | — | M | AC-QA3-05 |
| **T02** | M03 结构/迁移定稿：`revision:2`、`mission_revision`、`revision_reset`、旧完成档摘要不映射 | `data/missions.json`、`game.gd`、`mission_manager.gd`、`loc.gd` | T01 | M | AC-M03-12 |
| **T03** | QA-1203 通知队列：`Game.say` 入队、HUD 连接后 drain、迁移提示延迟一次、优先级/去重 | `game.gd`、`mission_manager.gd`、`hud.gd`、`loc.gd` | T01 | M | AC-R4-01 |
| **T04** | QA-1201 死亡/失败 UI 互斥：死亡 > 被捕 > 失败；`_pending_failure`；有检查点自动重试无失败面板 | `game.gd`、`hud.gd`、`mission_manager.gd`、i18n | T01 | M | AC-R4-02 |
| **T05** | QA-1202 被捕免伤：统一伤害入口检查 `arresting`；警察停火；死亡取消被捕；释放后保护 | `game.gd`、`player.gd`、`pedestrian.gd`、`vehicle.gd`、`combat` | T04 | M | AC-R4-03 |
| **T06** | QA-1204 任务标记暂停态 i18n：连接 `Loc.language_changed`、重绘、调试文本 | `mission_marker.gd`、`hud.gd` | T01 | S | AC-R4-04 |
| **T07** | QA-1205 空通缉星底板/暗底/描边；三背景可读 | `hud.gd`、UI 主题 | T01 | S | AC-R4-05 |
| **T08** | QA-1206 主菜单/暂停读档面板暗底 + 面板不透明度 | `main_menu.gd`、`pause_menu.gd`、`save_slots_panel.gd`、`config.gd` | T01 | S/M | AC-R4-06 |
| **T09** | 美术 2A：`oldtown`/`downtown`/`neon` 普通建筑 tile 化；三区样板 Gate + 全量 | `building_style.json`、`city_builder.gd`、`building_node.gd` | T01 | L | AC-ART3-01~04/11/12 |
| **T10** | 美术 2A：夜间角色轮廓光/角色提亮/地面分层/灯光光池 | `day_night.gd`、`player.gd`、`pedestrian.gd`、`city_builder.gd`、`chunk_manager.gd`、`building_style.json` | T09 | M | AC-ART3-05~08 |
| **T11** | 美术 2A：救护/巴士确定性调试生成 + 定点截图；正常交通回归 | `spawner.gd`、`smoke_runner.gd`、截图脚本 | T01 | S | AC-ART3-09~10 |
| **T12** | M03 `defend` 能力：到达/停稳/检查点/3 波/同屏上限/离开防守区失败/重试重建 | `mission_manager.gd`、`spawner.gd`、`pedestrian.gd`、`vehicle.gd` | T01、T02 | L | AC-M03-06/07 |
| **T13** | M03 `spray` 能力：长按 E 2 s、消星、黑屏淡出淡入、取消、失败恢复 | `mission_manager.gd`、`hud.gd`、`vehicle.gd`、i18n | T12 | M | AC-M03-08 |
| **T14** | M03 数据/i18n/迁移落库：6 阶段、对话、教学、revision、旧档迁移 | `missions.json`、`i18n/*.json`、`game.gd`、`mission_manager.gd` | T01、T02、T12、T13 | M | AC-M03-01~05/09/12 |
| **T15** | M03 手动全流程 + 失败/检查点/被捕/死亡/读档 | 测试脚本/截图/日志 | T14 | L | AC-M03-01~12 |
| **T16** | 冒烟 47→55 + 每档 42 张截图 + `[RES]` 日志 | `smoke_runner.gd`、构建脚本、`README` | T03~T15 | L | AC-QA3-01/02 |
| **T17** | 手动回归 30~45 分钟：M01/M02/M03、死亡/被捕/迁移/损坏槽、3 星、交通、夜景 | 测试脚本/截图 | T16 | L | AC-QA3-03 |
| **T18** | 截图基线：每档 42 张、夜景对照、码头 tile、空槽；命名/目录统一 | 构建脚本、`build/shots-v0.1.3/`、`build/night-v0.1.3/` | T16/T17 | M | AC-QA3-02/04 |
| **T19** | Windows 实机验证：启动/读档/输入/音频/路径/DPI/Defender/30 分钟 | Windows 10/11 实机、VM 或云桌面 | T16 | L | AC-PLAT3-01~04 |
| **T20** | 原生 1920×1080 / 2560×1440 + GPU 1080/1440 性能 | 真实 GPU/显示环境、profiler | T16 | L | AC-PLAT3-05~08 |
| **T21** | 音频 25 项听测 + 总线/循环/暂停/静音/爆音；Windows WASAPI 复测 | 真实 ALSA/Pulse 或 WASAPI 设备、录音 | T16 | M | AC-PLAT3-09~12 |
| **T22** | 出包：源码/Linux/Windows、README、已知问题、变更记录、平台结论 | `export_presets.cfg`、`README.md`、`CHANGELOG` | T19~T21 | M | AC-REL3-01/02 |
| **T23** | 交用户试玩、收集反馈、按反馈复验 | 包、反馈记录 | T22 | S | AC-REL3-03/04 |

---

## 2. 依赖顺序与并行

### 2.1 硬依赖链

```
T01 ──┬─ T03 ──────────────────────────────┐
      ├─ T04 ── T05                        │
      ├─ T06                               │
      ├─ T07                               │
      ├─ T08                               │
      ├─ T02 ── T12 ── T13 ── T14 ── T15   │
      ├─ T09 ── T10                        │
      └─ T11                               │
T03..T15 ── T16 ── T17 ── T18              │
T16 ──┬─ T19                               │
      ├─ T20                               │
      └─ T21                               │
T19..T21 ── T22 ── T23                     │
```

### 2.2 推荐并行轨

| 轨 | 任务 | 说明 |
| --- | --- | --- |
| 数据轨 | T01 → T02 / T09 | 先冻结 key/字段/tile 开关，避免边做边改 |
| 状态轨 | T03 → T04 → T05 → T06 → T07 → T08 | 同一 HUD/Game 文件，串行；T04/T05 必须同一人，保证同帧优先级 |
| 美术轨 | T09 → T10；T11 可并行 | 三区先各做 1 个街区样板，Gate 通过再铺全量 |
| 内容轨 | T02 → T12 → T13 → T14 → T15 | defend 先于 spray；数据最后落库；T15 必须手动 |
| 回归轨 | T16 → T17 → T18 | 冒烟扩项可提前写，最终跑在 T03~T15 后 |
| 平台轨 | T19/T20/T21 提前准备环境 | 环境不可得尽早报 BLOCKED |
| 出包轨 | T22 → T23 | 先交用户，再按反馈复验 |

### 2.3 提交粒度

- 每个任务一个提交或一组小提交；格式 `feat(v0.1.3): T04 death/fail ui priority`。
- 数据与代码分开：先 `data/*.json`/i18n，再逻辑。
- 美术子项分别提交：三区 tile、夜间对比、救护/巴士定点各一次。
- 冒烟断言与功能同提交；**旧 47 项不得改写通过条件**。
- 文档提交单独一次：`docs(v0.1.3): round4 plan and executable requirements`。

---

## 3. 模块验收标准

### 3.1 状态与通知（T03~T08）

| 验收 | 测试要点 |
| --- | --- |
| 通知队列 | HUD 连接前 `Game.say` 入队；连接后 drain；迁移提示 0.3~1.5 s 一次；去重；队列上限 20 |
| 死亡/失败互斥 | 死亡 0~3.2 s 只有死亡遮罩；有检查点自动重试无失败面板；无检查点复活后只显示失败面板 |
| 被捕免伤 | 0.5 s/1.5 s 强制伤害不扣血；警察停火；释放后 3 s 保护；3 星拒捕；`arresting` 复位 |
| 标记 i18n | 商店/暂停中切语言即时更新；任务目标不丢；无世界重建 |
| 空星底板 | 0/1/3/5 星三背景可读；不压金钱/小地图；三档不裁切 |
| 读档面板 | 暗底 alpha 0.55~0.72；面板 ≥0.94；LOGO 不穿透；主菜单/暂停一致 |

### 3.2 美术 2A（T09~T11）

| 验收 | 测试要点 |
| --- | --- |
| 三区 tile 化 | 每区样板 Gate；五区全量；15 POI + residential/docks 回归；极小建筑回退 ≤2% |
| 接缝/穿帮 | 屋顶包边/四角方向；南立面连续；无地面透出；Y-sort/阴影正确 |
| 夜间对比 | 3 机位；角色/地面 ≥25%；植被/路面 ≥10%；整体亮度 ≤+8%；霓虹不灰；三档一致 |
| 救护/巴士 | 确定性生成；截图可见两车；正常交通权重/上限/主干道/回收不变；正常游玩不触发 |
| 性能 | 720p ≥33 FPS；1080/1440 回退 ≤10%；tile 层不每帧重建 |

### 3.3 M03（T12~T15）

| 验收 | 测试要点 |
| --- | --- |
| 接取/对话 | M02 完成后出现；6 行；不传送；Esc 不接取 |
| 抢车 | `sports` + 武装帮派车主；F 提示；无抢劫提示；+2 星一次；先杀车主仍 +2 |
| 防守 | 到达停稳保存检查点；60 s/3 波；同屏 ≤6；车临界提示一次；离开 8 s 失败；重试恢复 |
| 喷漆 | 长按 2 s；开始消星；警察失目标；黑屏淡出淡入；松开取消；不修车 |
| 交付 | 停稳 1.5 s；自动下车；$1,200 + 护甲 50；`main_index=3`；M04 可接；自动存档 |
| 失败/重试 | s3/s4 检查点；被捕/死亡/载具被毁/超时/离开区域；无 timeout/无卡死 |
| 迁移 | 旧 M03 进行中清空回可接；旧完成不回滚且 M04 可接；提示一次；摘要不映射 |
| 读档 | 从最近检查点恢复；不恢复半波次/半喷漆；不重复奖励 |

### 3.4 回归（T16~T18）

| 验收 | 测试要点 |
| --- | --- |
| 冒烟 | 55/55 PASS；`failures=0`；旧 47 项断言不改 |
| 分辨率 | 原生 1280×720/1920×1080/2560×1440；`actual == requested` |
| 截图 | 每档 42 张；夜景 1 张/档；命名/目录一致 |
| 手动 | 30~45 分钟；M01/M02/M03、死亡/被捕/迁移/损坏槽、3 星、交通、夜景 |
| 稳定性 | 30 分钟运行无崩溃；退出进程结束；无持续内存暴涨 |

---

## 4. 测试矩阵

### 4.1 功能与状态（P0）

| ID | 用例 | 步骤 | 期望 | 证据 |
| --- | --- | --- | --- | --- |
| F-01 | QA-1203 迁移提示 | 裸 v1 档（旧 M02 active）→读档→观察 0~6 s | 0.3~1.5 s 出现一次；数据层清理；无重复 | 截图 + `notify_before_hud_setup` |
| F-02 | QA-1201 死亡无检查点 | M01 s1/s2 死亡→等 3.2 s | 只死亡遮罩；复活后失败面板；原因 death；回发布点 | 截图 + `death_fail_no_overlap` |
| F-03 | QA-1201 死亡有检查点 | M01 s4 后死亡 | 只死亡遮罩；3.2 s 自动重试；无失败面板；目标恢复 | 截图 |
| F-04 | QA-1202 被捕免伤 | 1 星→G→0.5/1.5 s 强制伤害；警察射击 | 生命不变、不死亡；正常释放；3 星拒捕 | 截图 + `arrest_invulnerable` |
| F-05 | QA-1204 暂停标记 i18n | 商店打开→切 EN→切中 | 标记文本即时切换；任务不丢 | 截图 + `marker_i18n_paused` |
| F-06 | QA-1205 空星 | 0/1/3/5 星，草地/红立面/夜景 | 空星可读；底板不压 HUD | 截图 + `wanted_star_backplate` |
| F-07 | QA-1206 读档面板 | 主菜单/暂停打开读档 | 暗底/面板不透明；LOGO 不穿透 | 截图 + `save_panel_opaque` |
| F-08 | M03 接取/对话 | M02 完成→工坊→接取→6 行 | 出现；目标夜店；不传送；Esc 不接取 | 截图 |
| F-09 | M03 抢车 | 到后巷→F→先杀/不杀车主 | +2 星一次；无抢劫提示；车/车主正确 | 截图 + 数值 |
| F-10 | M03 防守 | 到仓库停稳→3 波→60 s | 检查点；波次 0/20/40；同屏 ≤6；离开 8 s 失败 | 截图 + 日志 + `m03_full_playthrough` |
| F-11 | M03 喷漆 | 靠近车长按 E 2 s | 开始消星；警察失目标；完成通知；松开取消 | 截图 + 数值 |
| F-12 | M03 交付 | 回工坊停稳 1.5 s | 下车；$1,200 + 护甲 50；M04 可接；自动存档 | 截图 + 存档 |
| F-13 | M03 被捕/死亡 | 防守中被捕/死亡 | 被捕免伤；死亡只遮罩；检查点重试；无 timeout | 截图 + 冒烟 |
| F-14 | M03 迁移 | 旧 3 步 M03 active/完成 | 进行中回可接；完成不回滚；M04 可接；提示一次 | 截图 + 日志 |
| F-15 | M03 读档 | 防守/喷漆中保存→读档 | 回检查点；不半波次/半喷漆；不重复奖励 | 截图 + 存档 |
| F-16 | M01/M02 回归 | 全流程 | 8 阶段/5 阶段、检查点、奖励不变 | 冒烟 |
| F-17 | 存档 v2 | 槽 1/2/3、自动槽、`.bak`、v1 迁移 | 全 PASS | 冒烟 |
| F-18 | i18n 743 | 中英切换 3 次；主菜单/读档/世界/商店/M03 | 键齐平；无混排；即时刷新 | 截图 + `i18n_key_parity` |
| F-19 | 三档分辨率 | 720p/1080p/1440p | `actual == requested`；无重叠/裁切 | 日志 + 截图 |
| F-20 | 30 分钟稳定 | 自由驾驶/任务/通缉 | 无崩溃/卡死/坏档；内存可控 | 任务管理器/日志 |

### 4.2 美术（A）

| ID | 用例 | 步骤 | 期望 | 证据 |
| --- | --- | --- | --- | --- |
| A-01 | oldtown 街区 | 样板 6 栋 + 路口 | 屋顶/包边/立面/招牌无接缝 | 3 张截图 |
| A-02 | downtown 街区 | 同上 | 大建筑/玻璃立面不错位 | 3 张截图 |
| A-03 | neon 街区 | 同上 | 霓虹/雨棚/店招不压门 | 3 张截图 |
| A-04 | 五区全量 | 遍历 5 区 | 普通建筑 tile 化；回退 ≤2% | 5 张全景 + 日志 |
| A-05 | 15 POI | 逐一 | 招牌/入口可读；不回归 | 15 张缩略图 |
| A-06 | residential/docks | 同位置对照 | 与 v0.1.2 一致 | 2 张对照 |
| A-07 | 夜间路口 | 23:30 固定机位 | 角色/车辆/路面可读 | 截图 + 取样 |
| A-08 | 夜间公园 | 23:30 | 植被/路面分层 | 截图 + 取样 |
| A-09 | 霓虹夜景 | 23:30 | 霓虹不过曝；角色可辨 | 截图 + 取样 |
| A-10 | 白天对照 | 12:00 同机位 | 无轮廓光/无地面提亮 | 截图 |
| A-11 | 救护/巴士定点 | 调试生成 | 两车可见；朝向/比例正确 | `36_ambulance_bus_visual.png` + `ambulance_bus_visual` |
| A-12 | 性能 | 三档同场景 10 s | 720p ≥33 FPS；回退 ≤10% | FPS 日志 |

### 4.3 M03（M）

| ID | 用例 | 期望 | 证据 |
| --- | --- | --- | --- |
| M-01 | 接取 | 工坊列表出现；6 行对话 | 截图 |
| M-02 | s2 | 夜店后巷；300 s；超时失败 | 截图 |
| M-03 | s3 生成 | `sports` + 武装帮派车主；F 提示 | 截图 |
| M-04 | 2 星 | 进车 +2 一次；先杀车主仍 +2；通知 | 截图/日志 |
| M-05 | s4 到达 | 停稳 1 s；检查点保存 | 截图/存档 |
| M-06 | 3 波 | 0/20/40；每波 3；同屏 ≤6 | 日志/截图 |
| M-07 | 防守失败 | 车毁/死亡/离开 8 s；原因正确 | 截图 |
| M-08 | s4 重试 | 回到到达检查点；车/玩家/通缉=2 恢复 | 截图 |
| M-09 | 喷漆 | 2 s；开始消星；警察失目标；完成通知 | 截图/数值 |
| M-10 | 交付 | $1,200 + 护甲 50；`main_index=3`；M04 可接 | 截图/存档 |
| M-11 | 被捕/死亡 | 停表/失败；死亡只遮罩；检查点重试 | 截图 |
| M-12 | 迁移/读档 | 旧档回可接；读档回检查点；不重复奖励 | 截图/日志 |

### 4.4 平台（P）

| ID | 用例 | 期望 | 证据 |
| --- | --- | --- | --- |
| P-01 | Windows 启动 | 主菜单；无缺 DLL/pck；SmartScreen 记录 | 截图 |
| P-02 | Windows 读档 | 槽 1/2/3 可读；载具/任务恢复 | 截图 + 存档 |
| P-03 | Windows 输入/路径/DPI | WASD/鼠标/F/E/R/M/Esc/F1/F11；非 ASCII 路径；100/125/150% | 截图/录屏 |
| P-04 | 原生 1920×1080 | `[RES] actual=1920x1080`；55/55 | 日志 |
| P-05 | 原生 2560×1440 | `[RES] actual=2560x1440`；55/55 | 日志 |
| P-06 | GPU 1080/1440 性能 | 有帧率/CPU/GPU 时间；雨夜/5 星压力 | profiler 截图 |
| P-07 | 音频设备 | `AudioServer.get_driver_name() != "Dummy"`；`aplay -l`/`pactl info` | 终端截图 |
| P-08 | 音频 25 项 | 25 项全部有签字 PASS/FAIL | `audio-checklist.md` |
| P-09 | 总线/循环/暂停 | 0/50/100%；循环 2 分钟无接缝；暂停不叠音 | 录音/听测 |
| P-10 | Windows WASAPI | 25 项复测；无爆音/延迟 | 听测表 |
| P-11 | F11/WM | 有 WM 正常；无 WM 记录环境限制，不当游戏缺陷 | 记录 |
| P-12 | BLOCKED 文档 | 每项写明缺什么/验证了什么/未宣称什么 | 平台验证表 |

### 4.5 回归（R）

| ID | 回归项 | 方法 | 通过标准 |
| --- | --- | --- | --- |
| R-01 | 旧 47 项冒烟 | 全跑 | 全部 PASS，断言不改 |
| R-02 | 存档 v2 | 槽 1/2/3、自动槽、`.bak`、v1 迁移 | 全 PASS |
| R-03 | 载具存读档 | 驾驶中保存→读档 | 回驾驶位；视觉吸附 |
| R-04 | 商店/地图/暂停门控 | 打开 5 s | 世界冻结；关闭恢复 |
| R-05 | 被捕/3 星 | 1/2 星被捕；3 星拒捕 | 罚款/释放/拒捕正确 |
| R-06 | 武器 | 4 枪 + 拳/球棒/手雷 | 伤害/弹药/切换正常 |
| R-07 | M01/M02 | 全流程 | 阶段/检查点/奖励不变 |
| R-08 | 交通 | 救护/巴士/普通车 2 分钟 | 权重/上限/主干道/回收不变 |
| R-09 | 角色/车辆视觉 | 四方向、90° 吸附、车灯 | 无错位/斜切 |
| R-10 | 三档布局 | 720p/1080p/1440p | HUD/商店/地图/读档/失败无重叠 |

---

## 5. 冒烟 55 项清单

> 旧 47 项断言与通过条件**全部保留**；新增 8 项必须检查状态/数值/文本/计时，不能只查“面板可见”。

### 5.1 旧 47 项（保留）

| # | label | # | label |
| --- | --- | --- | --- |
| 1 | `i18n_menu_buttons` | 25 | `save_bak_recover` |
| 2 | `game scene created` | 26 | `save_v1_migration` |
| 3 | `spawn health 100` | 27 | `save_summary_i18n` |
| 4 | `player movement tick` | 28 | `save_probe_corrupt` |
| 5 | `gunshop opens` | 29 | `load_vehicle_restores` |
| 6 | `player enters vehicle` | 30 | `welcome_once` |
| 7 | `vehicle drives` | 31 | `load_safe_spawn` |
| 8 | `mission active after dialog` | 32 | `load_invuln` |
| 9 | `robbery_no_input_no_wanted` | 33 | `traffic_ambulance_bus` |
| 10 | `robbery_hold_e_once` | 34 | `vehicle_visual_snap` |
| 11 | `robbery_blocked_in_ui` | 35 | `mission packages spawned` |
| 12 | `shop_freezes_world` | 36 | `mission completed` |
| 13 | `map_freezes_world` | 37 | `mission_checkpoint_retry` |
| 14 | `pause menu opens` | 38 | `mission_death_no_hospital` |
| 15 | `modal_nested_close` | 39 | `mission_abandon_reavailable` |
| 16 | `fullscreen_any_ui` | 40 | `mission_fail_guidance` |
| 17 | `i18n_pause` | 41 | `arrest_by_cop` |
| 18 | `i18n_settings` | 42 | `arrest_surrender` |
| 19 | `i18n_shop` | 43 | `arrest_blocked_3stars` |
| 20 | `world_labels_i18n` | 44 | `arrest_fails_mission` |
| 21 | `i18n_key_parity` | 45 | `weapons_melee_grenade` |
| 22 | `no_hardcoded_ui_text` | 46 | `m01_full_playthrough` |
| 23 | `save_slots_independent` | 47 | `m02_full_playthrough` |
| 24 | `autosave_readonly` | | |

### 5.2 新增 8 项（48~55）

| # | label | 断言（必须检查状态/数值/文本） |
| --- | --- | --- |
| 48 | `notify_before_hud_setup` | 裸 v1 档（旧 M02 active）加载后 1.2 s：`notify_history` 中 `mission.revision_reset` 恰好 1 次；旧 active 被清空；M01 接管；欢迎不重复 |
| 49 | `death_fail_no_overlap` | 任务中死亡：0.6 s 时 `_death=true` 且 `result_panel.visible=false`；3.6 s 后有检查点则任务 active/无失败面板，无检查点则复活+失败面板；全程不同时可见 |
| 50 | `arrest_invulnerable` | 被捕 0.5 s `damage_player(999)`、1.5 s `take_damage(999)`：生命不降、不死亡；`is_invulnerable()` 为真；释放后 wanted=0、arresting=false；3 星仍拒捕 |
| 51 | `marker_i18n_paused` | 商店打开时切 EN：`marker.debug_label()` 无 CJK、`_lang == "en"`；切回中文含 CJK；商店仍开、任务仍 active |
| 52 | `wanted_star_backplate` | 0 星：`star_panel_rect()` 在视口内、与金钱/时间/小地图矩形不相交；5 个空星都有暗底；3 星时前 3 filled、后 2 empty-with-base |
| 53 | `save_panel_opaque` | 主菜单读档：暗底 alpha 0.55~0.72；面板 style alpha ≥0.94；关闭后暗底不可见；暂停内同样 |
| 54 | `ambulance_bus_visual` | 调试生成救护+巴士在镜头内；截图两车可见；生成前后存档 diff 为空；正常交通权重/上限不变；不带 `--smoke` 不生成 |
| 55 | `m03_full_playthrough` | M03 6 阶段跑通：s3 +2 星；s4 到达检查点存在、3 波生成（允许 `--smoke` 快进防守计时）；s5 wanted=0；s6 completed、money+1200、armor+50、`main_index=3`、M04 可接、`revision=2` |

### 5.3 冒烟输出

- 日志：`build/smoke-v0.1.3.log`、`build/smoke-1080p.log`、`build/smoke-1440p.log`；
- 结尾必须打印 `[SMOKE] failures=0` / `[SMOKE] ALL PASS`；
- 每档开头打印 `[RES] requested=... actual=... screen=...`；
- 旧 47 项标签/顺序不变；新增 8 项追加在 47 之后；
- 任何一项 FAIL 不得用“已知问题”搪塞，必须修复或明确 BLOCKED（仅限环境项）。

---

## 6. 截图基线

### 6.1 每档 42 张

| 范围 | 数量 | 说明 |
| --- | --- | --- |
| 00~28 | 29 | 沿用 v0.1.2 现有命名/顺序，不重命名、不删减 |
| 29 | 1 | `29_migration_notice.png`（QA-1203） |
| 30~31 | 2 | `30_death_only.png`、`31_after_death_fail.png`（QA-1201） |
| 32 | 1 | `32_arrest_invulnerable.png`（QA-1202） |
| 33 | 1 | `33_marker_i18n_paused.png`（QA-1204） |
| 34 | 1 | `34_zero_stars.png`（QA-1205） |
| 35 | 1 | `35_load_panel_opaque.png`（QA-1206） |
| 36 | 1 | `36_ambulance_bus_visual.png`（A-03） |
| 37~39 | 3 | `37_m03_start.png`、`38_m03_defend.png`、`39_m03_done.png`（M03） |
| 40 | 1 | `40_docks_tile.png`（码头 tile 抽查） |
| 41 | 1 | `41_empty_slot.png`（空槽文案抽查） |
| 合计 | **42** | 三档各 42 张 |

### 6.2 夜景对照

- 目录：`build/night-v0.1.3/<分辨率>/00_night_2330.png`；
- 每档 1 张，固定机位（路口/公园/霓虹立面三选一，建议路口）；
- 与 v0.1.2 `night-v0.1.2/1920x1080/00_night_2330.png` 对照；
- 另在标准截图 `01_spawn.png` 保留白天对照。

### 6.3 命名/目录规则

```
build/shots-v0.1.3/1280x720/00_*.png ... 41_*.png
build/shots-v0.1.3/1920x1080/00_*.png ... 41_*.png
build/shots-v0.1.3/2560x1440/00_*.png ... 41_*.png
build/night-v0.1.3/1280x720/00_night_2330.png
build/night-v0.1.3/1920x1080/00_night_2330.png
build/night-v0.1.3/2560x1440/00_night_2330.png
```

- 三档数量一致、命名一致；
- 历史 v0.1.1/v0.1.2 截图归档，不混入 v0.1.3 目录；
- 截图必须由同一构建、同一 `SMOKE_SIZE` 流程产生，不得手工补拍冒充。

---

## 7. 平台验证矩阵

### 7.1 Windows（P0 门禁）

> **Linux 容器不能替代 Windows 实机。** 没有 Windows 10/11 x64（实机、VM 或云桌面）就记 `BLOCKED`，写明缺什么；不得用 zip 完整性/交叉导出成功冒充通过。

| 步骤 | 操作 | 期望 | 证据 |
| --- | --- | --- | --- |
| W-01 | 导出 Windows Desktop x86_64；`.exe` + `.pck` 同目录 | 可启动；无缺 DLL/pck | 导出日志/目录截图 |
| W-02 | Windows 10/11 双击启动 | 进入主菜单；SmartScreen 记录（绕过步骤） | 截图 |
| W-03 | 新游戏→移动→上车→驾驶 | WASD/鼠标/F/E/R/M/Esc/F1/F11 正常 | 截图/录屏 |
| W-04 | 槽 1 保存→退出→重启→读取 | 存档可读；载具/任务恢复 | 截图 + `save_1.json` |
| W-05 | 任务 M01/M02/M03 | 对话/检查点/奖励/被捕/死亡正常 | 截图 |
| W-06 | 路径 `%APPDATA%\Godot\app_userdata\...` | 非 ASCII 用户名/中文路径不崩；存档/设置写入正确 | 目录截图 |
| W-07 | DPI 100%/125%/150% | HUD/菜单/商店/读档不重叠/裁切 | 3 张截图 |
| W-08 | 窗口/全屏/Alt+Tab/F11 | 切换正常；不卡死；F11 有效 | 截图 |
| W-09 | 音频 WASAPI | 枪声/UI/引擎/警笛/音乐有声音；无爆音 | 听测表/录音 |
| W-10 | 30 分钟运行 | 无崩溃/内存暴涨 | 任务管理器截图 |

**通过标准**：W-01~W-10 全部有证据；任一项失败则 G-F 不通过。若 `BLOCKED`，README 写“Windows 未验证”，不得宣称跨平台通过。

### 7.2 原生 1920×1080 / 2560×1440

> 只有 `DisplayServer.window_get_size()` 等于请求值才算原生通过；被夹取记 FAIL/BLOCKED。

| 步骤 | 操作 | 期望 | 证据 |
| --- | --- | --- | --- |
| R-01 | 准备 2560×1440 虚拟屏 + xfwm4（或真实显示） | `xrandr`/显示设置可见 2560×1440 | 环境截图 |
| R-02 | `SMOKE_SIZE=1920x1080 ./Blacktide.x86_64 -- --smoke` | `[RES] actual=1920x1080`；55/55 | 日志 |
| R-03 | `SMOKE_SIZE=2560x1440 ...` | `[RES] actual=2560x1440`；55/55 | 日志 |
| R-04 | 1080p 手动：HUD 四角/商店/地图/读档/失败/M03 防守 | 无重叠/裁切/溢出 | 42 张截图 |
| R-05 | 1440p 手动：同上 | 无重叠/裁切/溢出 | 42 张截图 |
| R-06 | 720p 对照 | 三档布局比例一致 | 42 张截图 |
| R-07 | F11/无 WM | 有 WM 正常；无 WM 记录环境限制 | 记录 |

### 7.3 GPU 性能（P0 证据项）

| 步骤 | 操作 | 期望 | 证据 |
| --- | --- | --- | --- |
| G-01 | 真实 GPU 环境（非 llvmpipe） | `glxinfo`/驱动信息可见 | 终端截图 |
| G-02 | 1080p 自由驾驶 60 s | FPS 中位/1% low；CPU/GPU 时间 | profiler/FPS 日志 |
| G-03 | 1440p 自由驾驶 60 s | 同上；相对 1080p 回退记录 | profiler/FPS 日志 |
| G-04 | 雨夜 + 3 星追逐 60 s | 无持续掉帧/内存暴涨 | profiler/截图 |
| G-05 | 与 v0.1.2 同场景对照 | 美术 2A 回退 ≤10% | 对照表 |

**通过标准**：有真实 GPU 的帧率/CPU/GPU 时间；若只有 llvmpipe，记 `BLOCKED`，不得用软件渲染数字冒充 GPU 性能。

### 7.4 音频 25 项听测

#### 7.4.1 前置

1. 真实设备：`pactl info` 确认 PulseAudio/PipeWire；`aplay -l` 确认声卡；禁止 dummy driver。
2. `AudioServer.get_driver_name()` 不是 `Dummy`。
3. 每项至少触发 2 次；近/远各 1 次；记录资产/触发/期望/实测/PASS/FAIL/证据时间点。
4. 音量 Master/Music/SFX 各 0%/50%/100%；0% 静音、100% 不削波；重启保持。
5. 循环 ambient/engine/siren/music 连续 2 分钟，接缝无可闻“啪”。
6. 暂停时音乐/环境声处理符合设计；恢复不叠音。
7. Windows WASAPI 再跑一遍 1~25。

#### 7.4.2 25 项清单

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
| 13 | `ui_click.wav` | 菜单/暂停/设置/商店按钮 | 每次点击有声（v0.1.2 已修） |
| 14 | `mission_complete.wav` | 任务完成 | 与成功面板同步 |
| 15 | `mission_fail.wav` | 任务失败/被捕 | 与失败面板同步 |
| 16 | `death.wav` | 玩家死亡 | 只播一次；不进医院时也播 |
| 17 | `levelup.wav` | 获得武器 | 不与 UI 点击重叠爆音 |
| 18 | `thunder.wav` | 暴雨闪电 | 与闪屏同步；距离感 |
| 19 | `ambient_city.wav` | 进入世界 | 循环无缝；暂停时停/低 |
| 20 | `engine.wav` | 驾驶 | 随速度变调；停车淡出；循环无缝 |
| 21 | `siren.wav` | 警车追逐 | 距离衰减；警车消失后停 |
| 22 | `rain.wav` | — | 当前未接入；记录“未使用/是否接入”，不得假装听过 |
| 23 | `music_menu.ogg` | 主菜单 | 循环；切场景淡出 |
| 24 | `music_city.ogg` | 自由探索 | 循环；通缉时切 chase |
| 25 | `music_chase.ogg` | 3 星+ | 循环；通缉清零淡回 city |

**通过标准**：25 项全部有签字记录；`ui_click`/`throw` 仍正常；`rain.wav` 明确“未使用/下轮接入”；任何静音/爆音/循环断裂记 FAIL。v0.1.3 不新增音频资产，M03 复用现有 SFX。

### 7.5 BLOCKED 写法模板

```
项目：Windows 实机启动
状态：BLOCKED
缺少环境：无 Windows 10/11 x64 实机、VM 或云桌面
已完成的替代验证：Windows 导出成功；zip 结构完整；`.exe`/`.pck` 同目录
未宣称：未验证启动/读档/输入/音频/DPI
下一步：准备 Windows VM 后补 W-01~W-10
```

> 任何 BLOCKED 都必须写“缺少环境 / 已完成什么 / 未宣称什么 / 下一步”；不得只写“BLOCKED”两个字。

---

## 8. 手动回归（30~45 分钟）

| 时段 | 内容 | 通过标准 |
| --- | --- | --- |
| 0~5 min | 新游戏→M01 前 3 阶段→暂停/设置/商店/地图/F11/语言切换 | 无重叠/卡死；门控正确 |
| 5~10 min | M01 检查点失败→重试→死亡→被捕 | 死亡/失败/被捕互斥；检查点正确 |
| 10~18 min | M02 全流程（抢车/升星/送车/交接） | 5 阶段；检查点；奖励；M03 可接 |
| 18~30 min | M03 全流程（抢车/2 星/3 波防守/喷漆/交付） | 6 阶段；2 检查点；奖励；M04 可接 |
| 30~35 min | M03 防守中死亡/被捕/离开区域/车毁→重试 | 失败原因正确；重试回仓库到达点 |
| 35~40 min | 损坏槽/`.bak` 恢复/空槽/旧档迁移/摘要 i18n | 文案/恢复/提示正确 |
| 40~43 min | 3 星拒捕；救护/巴士定点；夜间三机位 | 3 星拒捕；两车可见；夜景可读 |
| 43~45 min | 三档分辨率快速巡检（HUD/商店/读档/失败/M03） | 无重叠/裁切 |

**签字**：测试人、日期、构建号、每项 PASS/FAIL/BLOCKED、证据路径。手动回归未签字，不得出包。

---

## 9. Definition of Done

| 类别 | 门槛 |
| --- | --- |
| 状态缺陷 | QA-1201/1202/1203 关闭；QA-1204/1205/1206 复验；无新增 P1/P2 |
| 美术 2A 收尾 | 五区普通建筑 tile 化无接缝/穿帮；夜间可读；救护/巴士定点可见 |
| 内容 | M03 6 阶段完整；2 检查点；失败/重试/放弃/被捕/死亡正确；M04 可接；M01/M02 不回归 |
| 自动化 | 冒烟 **55/55 × 三档**；`failures=0`；旧 47 项断言不改 |
| 截图 | 每档 **42 张** + 夜景 1 张；命名/目录一致 |
| 本地化 | 中英各 **743** 键、键集合一致；世界/标记/HUD/商店/存档/M03 即时切换 |
| 平台 | Windows/GPU/音频：每项“通过或 BLOCKED + 缺什么”；不得虚报 |
| 手动 | 30~45 分钟回归签字；关键路径有截图/日志 |
| 交付 | 源码/Linux/Windows 包、README、已知问题、变更记录；先交用户 |
| 范围 | 不做的内容明确写入 README/`05-out-of-scope.md`，不模糊表述 |

---

## 10. 风险与应对

| 风险 | 影响 | 应对 |
| --- | --- | --- |
| QA-1201/1202 同帧触发 | 状态优先级错乱 | 被捕免伤 + 死亡 > 被捕 > 失败；死亡取消被捕；冒烟强制同帧 |
| 通知队列与其他 toast 冲突 | 迁移提示被覆盖/延迟过久 | 统一队列/优先级/去重；迁移提示 0.3~1.5 s；冒烟只一次 |
| M03 防守过难/卡死 | 任务不可通关 | 3 波×3 人、同屏 6、先跑通再调；失败可重试；不做 Boss |
| s4 检查点位置错误 | 重试回到夜店 | `checkpoint_on: "arrive"`；到达停稳后才保存；冒烟断言 step/坐标 |
| 三区 tile 接缝 | 城市穿帮 | 每区样板 Gate；保留程序回退；先样板后全量 |
| 夜间提亮破坏氛围 | 霓虹变灰 | 只提角色/植被/路面；整体 ≤+8%；不改 CanvasModulate 关键帧 |
| 救护/巴士调试生成污染交通 | 正常交通异常 | 仅 `--smoke`；不写存档/不占配额；截图后移除；正常游玩 2 分钟验证 |
| Windows/音频/GPU 环境不可得 | 平台门禁悬空 | 提前准备；BLOCKED 模板；功能可条件性通过，不宣称平台通过 |
| 范围膨胀 | 交付延期 | 冻结清单；S03/室内/5 星/商店抢劫/8 向全部 P1/P2 |

---

## 11. 出包与交付

### 11.1 必须产物

| 产物 | 内容 |
| --- | --- |
| `Blacktide-source-v0.1.3.zip` | 源码、数据、文档、导出预设 |
| `Blacktide-linux-x86_64-v0.1.3.zip` | Linux 可玩包 + `run.sh` |
| `Blacktide-windows-x86_64-v0.1.3.zip` | Windows `.exe` + `.pck` |
| `Blacktide-screenshots-v0.1.3.zip` | 三档 42 张 + 夜景对照 |
| `smoke-v0.1.3.log`、`smoke-1080p.log`、`smoke-1440p.log`、`smoke-matrix.txt` | 55/55 × 三档、`[RES]` |
| `README.md` | 启动/操作/版本范围/已知问题/平台结论 |
| `CHANGELOG-v0.1.3.md` | 修复/美术/M03/测试/平台 |
| `audio-checklist.md` | 25 项签字或 BLOCKED |
| `manual-regression-v0.1.3.md` | 30~45 分钟回归签字 |
| 平台验证表 | Windows/GPU/1080/1440/音频逐项结论 |

### 11.2 README 必须写清

- v0.1.3 新增：QA-1201/1202/1203/1204/1205/1206、三区 tile、夜间对比、救护/巴士定点、M03。
- 未实现/未重做：M04~M12、S03+、室内、5 星、商店抢劫、8 向车辆、van/SUV/帮派替换、手柄、Web/Steam Deck、多语言。
- 平台：Windows/GPU/音频逐项“已验证 / 未验证 / BLOCKED”，附证据路径。
- 已知问题：不掩盖；不得把 BLOCKED 写成“完成”。
- 存档兼容：`save_version=2`；旧 M03 进行中会回到可接取，旧完成档不回滚。

### 11.3 交付顺序

1. T22 出包 → 先交用户试玩（T23）。
2. 用户反馈后，按反馈做复验；必要时开 v0.1.4 清单。
3. 不得在用户试玩前宣称“v0.1.3 完成”。
