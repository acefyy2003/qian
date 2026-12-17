# v0.1.4 任务拆分、依赖顺序与测试矩阵

> 本文把 `00~03` 的需求拆成可直接派给 Godot 开发/QA/美术的任务，并给出测试矩阵、冒烟 64 项、每档 57 张截图与 Definition of Done。
> 工作量口径：**S** 单点/1 文件；**M** 跨 2~4 文件、一个系统内闭环；**L** 跨系统/需要新数据/UI/测试；**XL** 新子系统或内容管线。

---

## 1. 任务总表

| ID | 任务 | 主要文件/数据 | 依赖 | 工作量 | 验收 ID |
| --- | --- | --- | --- | --- | --- |
| **T01** | 模态栈契约冻结：`top_modal/request_close_top`、`pauses_world`、`ui_open==stack.size`、kind 清单 | `game.gd`（core）、`hud.gd`、`pause_menu.gd`、文档 | — | S/M | AC-R5-01 |
| **T02** | Esc 单一入口 + 打开门控 + 暂停子视图 + 结果入栈（不暂停世界） | `game.gd`、`hud.gd`、`pause_menu.gd` | T01 | M | AC-R5-01 |
| **T03** | 模态冒烟 3 项：8 组合、LIFO/世界暂停、双 Esc 幂等 | `smoke_runner.gd`、测试钩子 | T02 | M | AC-R5-01/07 |
| **T04** | QA Autopilot 核心 + 菜单/暂停/设置/语言/读档 7 条流程 | `qa_autopilot.gd`、`main.gd`/`game.gd` 测试入口、控件 `qa_id` | T02 | M | AC-R5-02 |
| **T05** | QA Autopilot M03 接取/对话/抢车/喷漆/奖励 3 条流程 | `qa_autopilot.gd`、`mission_manager.gd` 测试钩子 | T04、T07 | M | AC-R5-02 |
| **T06** | Xvfb/Xephyr + xdotool 限时 spike（2 h） | X11 工具、`qa-report/input-spike.md` | — | S | AC-R5-03 |
| **T07** | M03 波次保证：每波 3 人、超 6 最老撤退；数据字段 | `missions.json`、`mission_manager.gd`、`pedestrian.gd` | — | S/M | AC-R5-04 |
| **T08** | M03 完整 60 s × 三档：3 波/9 人/上限/检查点/喷漆/奖励 | `smoke_runner.gd`、M03 测试夹具 | T07 | M/L | AC-R5-04 |
| **T09** | M03 旧 revision 迁移 + 警员 arrest 停火断言 | `game.gd`、`mission_manager.gd`、`pedestrian.gd`、`smoke_runner.gd` | T07 | M | AC-R5-05 |
| **T10** | 夜间状态型断言：23:30/19:30/12:00，提亮/rim/地面对照 | `smoke_runner.gd`、`day_night.gd` 只读钩子 | — | S | AC-R5-05/07 |
| **T11** | AR-01：van/SUV/帮派/拖车 4 张 + 规格/预览 | 美术资产、`docs/art`、`assets/art/kit/vehicles/` | — | M | AC-R5-08 |
| **T12** | AR-02：室内 tileset 512×320 + index + 预览 | 美术资产、`assets/art/kit/tiles/`、`docs/art` | — | L | AC-R5-08 |
| **T13** | Windows 实机：W-01~W-10 | Windows 10/11 实机/VM/云桌面 | T16 前准备 | L | AC-R5-06 |
| **T14** | GPU：G-01~G-06，1080/1440 采样 | 真实 GPU、profiler | T16 前准备 | L | AC-R5-06 |
| **T15** | 音频 25 项 + 总线/循环/暂停 + WASAPI | 真实声卡、听测表/录音 | T16 前准备 | M | AC-R5-06 |
| **T16** | 冒烟 55→64 + 每档 57 张截图 + 三档 `[RES]` | `smoke_runner.gd`、构建脚本、README | T03/T05/T08/T09/T10 | L | AC-R5-07 |
| **T17** | 用户 30~45 分钟清单/签字表交付 | `05-user-playtest-checklist.md`、包内 README | — | S | AC-R5-03 |
| **T18** | 手动回归 + 平台报告 + 用户反馈汇总 | `manual-regression-v0.1.4.md`、`platform-v0.1.4.md` | T13~T17 | M/L | AC-R5-06/07 |
| **T19** | 出包/README/已知问题/变更记录/资产清单 | `export_presets.cfg`、`README.md`、`CHANGELOG` | T16/T18 | M | AC-R5-09 |
| **T20** | 交用户试玩、收集反馈、按反馈复验 | 包、反馈记录 | T19 | S | AC-R5-10 |

---

## 2. 依赖顺序与并行

### 2.1 硬依赖链

```
T01 ── T02 ──┬─ T03 ───────────────┐
             └─ T04 ── T05 ────────┤
T06（独立，限时） ──────────────────┤
T07 ──┬─ T08 ──────────────────────┤
      └─ T09 ──────────────────────┤
T10 ────────────────────────────────┤
T11/T12（P1，独立） ── T19 资产清单  │
T03/T05/T08/T09/T10 ── T16 ── T18 ── T19 ── T20
T13/T14/T15 ── T18
T17 ── T20
```

### 2.2 推荐并行轨

| 轨 | 任务 | 说明 |
| --- | --- | --- |
| 模态轨 | T01 → T02 → T03 | 同一 HUD/Game/PauseMenu，串行；先契约后改键 |
| 输入轨 | T04 → T05；T06 并行限时 | 脚本注入先菜单后 M03；spike 不阻塞 |
| 内容轨 | T07 → T08 → T09 | 先保证 9 人生成，再跑 60 s，再补迁移/停火 |
| 状态轨 | T10 | 可与 M03 并行 |
| 美术轨 | T11/T12 | 只交付资产，不与代码抢回归 |
| 平台轨 | T13/T14/T15 提前准备环境 | 无环境尽早写 BLOCKED + 解除条件 |
| 回归轨 | T16 → T18 → T19 → T20 | 64/64 与用户签字后才能交包 |

### 2.3 提交粒度

- 每任务一个提交或一组小提交：`feat(v0.1.4): T02 esc closes top modal`。
- T01/T02 分开提交；T03 断言与功能同提交。
- T07 数据字段与逻辑分开提交；T08/T09 测试分开。
- T11/T12 每张/每套资产单独提交；不修改 `data/vehicles.json`。
- 旧 55 项断言与通过条件**不得改写**；新增 9 项追加。

---

## 3. 模块验收标准

### 3.1 模态栈（T01~T03）

| 验收 | 测试要点 |
| --- | --- |
| 栈契约 | `ui_open==ui_stack.size()`；`ui_kind==top`；kind 不重复；`any_pausing_modal` 正确 |
| 8 必需组合 + 结果 | 暂停+Esc、暂停+M、地图+Esc、地图+M、商店+Esc、对话+Esc、列表+Esc、帮助+Esc、结果+Esc |
| LIFO/世界 | 强制 pause+map：第一次 Esc 只关地图、仍暂停；第二次关暂停、恢复 |
| 幂等 | 双 Esc 才关两层；重复关闭不减少其他层；无报错 |
| 暂停子视图 | 设置/槽位 Esc 返回暂停主面板；`pause` 仍在栈中 |
| 结果面板 | 不暂停世界；失败持久；成功 5 s 自动关；Esc 可关 |
| 不回归 | QA-1201/1202 死亡/被捕期间 Esc 不改变状态 |

### 3.2 QA Autopilot（T04~T06）

| 验收 | 测试要点 |
| --- | --- |
| 事件注入 | `Input.parse_input_event` 键/鼠标；点击 Control 中心；等待 2 帧/0.1 s |
| 10 流程 | F1~F10 全部 PASS；连跑 2 次一致 |
| 稳定定位 | `qa_id`，不依赖中英文文本 |
| 存档隔离 | 临时槽/临时用户目录；不覆盖槽 1/2 |
| 失败可定位 | 步骤/控件/期望/实际/截图 |
| spike | 2 h 内完成；成功/失败报告；不改游戏代码 |

### 3.3 M03（T07~T09）

| 验收 | 测试要点 |
| --- | --- |
| 波次保证 | 每波 3；超 6 最老撤退；总 9；峰值 ≤6 |
| 60 s 实跑 | 三档 60 s；0/20/40 ±1 s；无 skip；截图 3 波 |
| 检查点 | s3、s4 到达；重试回 s4；无残留敌人 |
| 喷漆/奖励 | 2 s 消星；$1,200/护甲 50；`main_index=3`；M04 可接 |
| 迁移 | active 旧档清空；completed 不回滚/修正 main_index；failed 保留；提示一次 |
| 停火 | arrest 期间不射击/不掉血/不死亡；释放后恢复；3 星拒捕不回归 |
| 夜间 | 23:30 提亮/rim；12:00 关闭；19:30 过渡 |

### 3.4 平台/美术（T11~T15）

| 验收 | 测试要点 |
| --- | --- |
| Windows | W-01~W-10 全部 PASS 或 BLOCKED + 解除条件 |
| GPU | G-01~G-06 真实 GPU；1080p ≥30、1440p ≥24；或 BLOCKED |
| 音频 | 25 项签字；0/50/100；循环/暂停/WASAPI；或 BLOCKED |
| AR-01 | 4 张尺寸/朝向/锚点/碰撞未来规格/预览；不改游戏数据 |
| AR-02 | 160 格/索引/预览/无缝/1:1；不接游戏 |

---

## 4. 测试矩阵

### 4.1 模态与状态（F）

| ID | 用例 | 步骤 | 期望 | 证据 |
| --- | --- | --- | --- | --- |
| F-01 | 暂停+Esc | 世界 Esc→Esc | 打开/关闭；栈空；世界恢复 | 截图/冒烟 |
| F-02 | 暂停+M | 世界 Esc→M | 地图不开；栈深 1；再 Esc 关暂停 | `42_modal_pause_map_blocked.png` |
| F-03 | 地图+Esc | M→Esc | 地图关；世界恢复 | `43_modal_map_esc.png` |
| F-04 | 商店+Esc | 商店→Esc | 商店关；世界恢复 | `44_modal_shop_esc.png` |
| F-05 | 对话+Esc | 对话→Esc | 关闭；不接取；`_dialog_cb` 未调用 | `45_modal_dialog_esc.png` |
| F-06 | 列表+Esc | 列表→Esc | 关闭；不接取 | `46_modal_list_esc.png` |
| F-07 | 帮助+Esc | F1→Esc | 关闭 | `47_modal_help_esc.png` |
| F-08 | 结果+Esc | 失败面板→Esc | 关闭；任务仍 failed；世界未额外暂停 | `48_modal_result_esc.png` |
| F-09 | LIFO | 强制 pause+map→Esc→Esc | 2→1→0；第一次仍暂停；第二次恢复 | `49_modal_lifo_after_first_esc.png` |
| F-10 | 双 Esc 幂等 | 2 层→同帧双 Esc | 只关两层；无一次三 pop/关错层 | 冒烟 |
| F-11 | 暂停子视图 | 暂停→设置→Esc；槽位→Esc | 返回暂停主面板；`pause` 仍在栈 | 冒烟 |
| F-12 | 死亡/被捕 Esc | 死亡/被捕中 Esc | 不关遮罩/不开暂停；状态不变 | 冒烟 |

### 4.2 M03（M）

| ID | 用例 | 期望 | 证据 |
| --- | --- | --- | --- |
| M-01 | 60 s 实跑 | 3 波 0/20/40；9 人；峰值 ≤6 | 日志 + `50/51/52` |
| M-02 | 检查点 | s4 到达、step/车辆/玩家正确 | 冒烟断言 |
| M-03 | 失败重试 | 死亡/车毁/离开 8 s→回 s4；波次重置 | 手动/冒烟 |
| M-04 | 喷漆 | 2 s 消星；警察失目标；不修车 | 截图/数值 |
| M-05 | 奖励/解锁 | $1,200/护甲 50/`main_index=3`/M04 可接 | `53`/存档 |
| M-06 | 迁移 A | active 旧档清空可重接；提示一次 | `53_m03_migration.png` |
| M-07 | 迁移 B | completed 不回滚；main_index 修正 3；不重复奖励 | 冒烟 |
| M-08 | 迁移 C/D | failed 保留；revision=2 正常恢复 | 冒烟 |
| M-09 | 停火 | arrest 期间不射击/不掉血；释放恢复 | 冒烟 |
| M-10 | 波次保证 | 6 人存活时第 3 波仍生成 3；最老撤退 | 冒烟/日志 |

### 4.3 QA Autopilot（Q）

| ID | 用例 | 期望 | 证据 |
| --- | --- | --- | --- |
| Q-01 | 新游戏 | 点击新游戏；世界/生命正确 | `55_qa_input_menu.png` |
| Q-02 | 暂停/继续 | 点击暂停/继续；栈正确 | 日志/截图 |
| Q-03 | 设置/语言 | 切 EN/中；即时刷新；返回 | 日志/截图 |
| Q-04 | 存档槽 1 | 槽 1 写入；面板回暂停 | 存档/日志 |
| Q-05 | 读档槽 1 | 场景重载；金钱/任务恢复 | 日志 |
| Q-06 | 商店购买 | 钱减/护甲增；Esc 关 | 截图 |
| Q-07 | M03 接取/对话 | 任务 active；对话关闭；栈空 | `56_qa_input_m03.png` |
| Q-08 | M03 奖励 | 2 星/消星/$1,200/护甲 50/M04 | 日志 |
| Q-09 | 连跑 2 次 | 结果一致；无残留存档 | 日志 diff |
| Q-10 | 失败定位 | 失败步骤/控件/期望/实际/截图 | 日志 |

### 4.4 平台（P）

| ID | 用例 | 期望 | 证据 |
| --- | --- | --- | --- |
| P-01 | Windows 启动 | 主菜单；无缺 DLL/pck | 截图 |
| P-02 | Windows 输入 | WASD/鼠标/F/E/R/M/Esc/F1/F11 | 录屏 |
| P-03 | Windows 存档 | 槽 1/2/3；载具/任务恢复 | 截图/文件 |
| P-04 | Windows 路径/DPI | 非 ASCII；100/125/150% | 截图 |
| P-05 | Windows 音频 | WASAPI 25 项 | 听测表 |
| P-06 | Windows 30 min | 无崩溃/内存暴涨 | 任务管理器 |
| P-07 | GPU 1080p | 中位 ≥30、p1 ≥20 | profiler |
| P-08 | GPU 1440p | 中位 ≥24、p1 ≥16 | profiler |
| P-09 | GPU 压力 | 雨夜/3 星 60 s 无持续掉帧 | profiler |
| P-10 | 音频 25 项 | 25/25 或 BLOCKED | 签字表/录音 |
| P-11 | 音频总线/循环 | 0/50/100；2 min 无缝；暂停不叠音 | 听测 |
| P-12 | BLOCKED 文档 | 每项缺什么/验证什么/未宣称什么/解除条件 | 平台表 |

### 4.5 美术（A）

| ID | 用例 | 期望 | 证据 |
| --- | --- | --- | --- |
| A-01 | AR-01 尺寸/朝向 | 4 张 32 px 高、车头右、锚点正确 | 规格表/预览 |
| A-02 | AR-01 旋转 | 0/90/180/270 在车道内、无斜切 | 预览拼图 |
| A-03 | AR-01 风格 | 描边/阴影/调色板符合 kit | 人工检查 |
| A-04 | AR-01 未接入 | `data/vehicles.json` diff 为空 | git diff |
| A-05 | AR-02 图集 | 160 格、32 px、无缺格 | 图集检查 |
| A-06 | AR-02 拼接 | 墙/门/柜台四向/四角无缝 | 12×8 预览 |
| A-07 | AR-02 索引 | 名称完整、无重复 | 脚本校验 |
| A-08 | AR-02 未接入 | 场景/数据 diff 为空 | git diff |
| A-09 | 导入 | Lossless/Nearest/no mipmap/Fix Alpha | 导入预览 |
| A-10 | 预览 | 车辆/室内预览可读 | 人工检查 |

### 4.6 回归（R）

| ID | 回归项 | 通过标准 |
| --- | --- | --- |
| R-01 | 旧 55 项冒烟 | 全部 PASS，断言不改 |
| R-02 | QA-1201/1202/1203 | 死亡/失败互斥、被捕免伤、迁移提示不回归 |
| R-03 | 三项 P3 | 标记 i18n、空星、读档面板不回归 |
| R-04 | 美术 2A | 五区 tile、夜间、救护/巴士不回归 |
| R-05 | M01/M02 | 全流程/检查点/奖励不变 |
| R-06 | M03 旧流程 | 6 阶段/2 检查点/喷漆/奖励不变（除波次保证） |
| R-07 | 存档 v2 | 槽 1/2/3、自动槽、`.bak`、v1 迁移 |
| R-08 | 交通/武器 | 救护/巴士/90° 吸附/7 武器 |
| R-09 | 三档布局 | 720p/1080p/1440p 无重叠/裁切 |
| R-10 | i18n | 743 键齐平；无新增键/无混排 |

---

## 5. 冒烟 64 项

### 5.1 旧 55 项（保留）

| # | 用例 | # | 用例 |
| --- | --- | --- | --- |
| 1 | i18n_menu_buttons | 29 | load_vehicle_restores |
| 2 | game scene created | 30 | welcome_once |
| 3 | spawn health 100 | 31 | load_safe_spawn |
| 4 | player movement tick | 32 | load_invuln |
| 5 | gunshop opens | 33 | traffic_ambulance_bus |
| 6 | player enters vehicle | 34 | vehicle_visual_snap |
| 7 | vehicle drives | 35 | mission packages spawned |
| 8 | mission active after dialog | 36 | mission completed |
| 9 | robbery_no_input_no_wanted | 37 | mission_checkpoint_retry |
| 10 | robbery_hold_e_once | 38 | mission_death_no_hospital |
| 11 | robbery_blocked_in_ui | 39 | mission_abandon_reavailable |
| 12 | shop_freezes_world | 40 | mission_fail_guidance |
| 13 | map_freezes_world | 41 | arrest_by_cop |
| 14 | pause menu opens | 42 | arrest_surrender |
| 15 | modal_nested_close | 43 | arrest_blocked_3stars |
| 16 | fullscreen_any_ui | 44 | arrest_fails_mission |
| 17 | i18n_pause | 45 | weapons_melee_grenade |
| 18 | i18n_settings | 46 | m01_full_playthrough |
| 19 | i18n_shop | 47 | m02_full_playthrough |
| 20 | world_labels_i18n | 48 | notify_before_hud_setup |
| 21 | i18n_key_parity | 49 | death_fail_no_overlap |
| 22 | no_hardcoded_ui_text | 50 | arrest_invulnerable |
| 23 | save_slots_independent | 51 | marker_i18n_paused |
| 24 | autosave_readonly | 52 | wanted_star_backplate |
| 25 | save_bak_recover | 53 | save_panel_opaque |
| 26 | save_v1_migration | 54 | ambulance_bus_visual |
| 27 | save_summary_i18n | 55 | m03_full_playthrough |
| 28 | save_probe_corrupt | | |

### 5.2 新增 9 项（56~64）

| # | label | 断言 |
| --- | --- | --- |
| 56 | `modal_stack_esc` | 8 必需组合 + 2 个补充按 §4.1 通过；每步 `modal_depth` 正确；暂停+M 不开地图；结果 Esc 关闭且不额外暂停 |
| 57 | `modal_lifo_pause_scope` | 强制 pause+map：第一次 Esc 后 `top=="pause"`、`paused==true`；第二次后栈空、`paused==false`；`ui_open==stack.size` |
| 58 | `modal_idempotent_double_esc` | 2 层同帧双 Esc 只关两层；重复关闭同一面板不减少其他层；无报错/无一次三 pop |
| 59 | `m03_defend_live` | 三档完整 60 s：3 波 0/20/40 ±1 s；总生成 9；峰值 ≤6；无 NaN/零向量；检查点/喷漆/奖励/解锁正确；未调用 `debug_skip_defend` |
| 60 | `m03_revision_migration` | 旧 active 清空可重接 + 提示一次；旧 completed 不回滚、main_index 修正 3、不重复奖励；旧 failed 保留；revision=2 正常恢复 |
| 61 | `arrest_police_hold_fire` | arrest 0.3/1.2 s 警察不射击、无子弹/枪口焰、生命不变、不死亡；释放后恢复射击；3 星拒捕不回归 |
| 62 | `night_contrast_state` | 23:30 `night_factor≥0.9`；玩家 lift 1.0~1.18、rim alpha 0.25~0.40；地面 >1.0、屋顶 1.0；12:00 关闭；19:30 过渡不跳变 |
| 63 | `qa_input_menu_flow` | F1~F7 点击流程 PASS；连跑 2 次；日志标 `scripted`；不污染槽 1/2 |
| 64 | `qa_input_m03_flow` | F8~F10：接取/6 行对话/抢车/喷漆/奖励/M04；点击与对话走 UI 事件；不直接调用完成函数 |

### 5.3 运行与输出

- 三档：`SMOKE_SIZE=1280x720/1920x1080/2560x1440`，均 `actual==requested`。
- 64/64 PASS，`failures=0`，无 `SCRIPT ERROR`。
- 新增 `m03_defend_live` 单档约 60~65 s；三档合计约 3 min，接受。
- 日志：`build/smoke-v0.1.4.log`、`smoke-1080p.log`、`smoke-1440p.log`；QA 输入单独 `build/qa-input-v0.1.4/qa-input.log`。
- 旧 55 项标签/顺序不变；新增 9 项追加。

---

## 6. 截图基线

### 6.1 每档 57 张

| 范围 | 数量 | 说明 |
| --- | --- | --- |
| 00~41 | 42 | 沿用 v0.1.3 命名/顺序，不重命名/不删减 |
| 42 | 1 | `42_modal_pause_map_blocked.png` |
| 43 | 1 | `43_modal_map_esc.png` |
| 44 | 1 | `44_modal_shop_esc.png` |
| 45 | 1 | `45_modal_dialog_esc.png` |
| 46 | 1 | `46_modal_list_esc.png` |
| 47 | 1 | `47_modal_help_esc.png` |
| 48 | 1 | `48_modal_result_esc.png` |
| 49 | 1 | `49_modal_lifo_after_first_esc.png` |
| 50 | 1 | `50_m03_wave1.png` |
| 51 | 1 | `51_m03_wave2.png` |
| 52 | 1 | `52_m03_wave3.png` |
| 53 | 1 | `53_m03_migration.png` |
| 54 | 1 | `54_night_contrast.png` |
| 55 | 1 | `55_qa_input_menu.png` |
| 56 | 1 | `56_qa_input_m03.png` |
| 合计 | **57** | 三档各 57 张 |

### 6.2 夜景对照

`build/night-v0.1.4/<分辨率>/00_night_2330.png`，每档 1 张；与 v0.1.3 同机位对照。

### 6.3 命名/目录

```
build/shots-v0.1.4/1280x720/00_*.png ... 56_*.png
build/shots-v0.1.4/1920x1080/00_*.png ... 56_*.png
build/shots-v0.1.4/2560x1440/00_*.png ... 56_*.png
build/night-v0.1.4/<res>/00_night_2330.png
```

- 三档数量/命名一致；旧版归档；不得手工补拍冒充冒烟产物。

---

## 7. 手动回归与出包

### 7.1 手动回归 30~45 分钟

见 `05-user-playtest-checklist.md`；开发/QA 另跑：

| 时段 | 内容 | 通过标准 |
| --- | --- | --- |
| 0~5 min | 启动/新游戏/暂停/设置/语言/读档 | Esc 栈正确；无卡死 |
| 5~10 min | 核心循环/商店/安全屋/存读档 | 金钱/生命/通缉/载具正确 |
| 10~18 min | M01/M02 | 检查点/奖励/失败/被捕 |
| 18~30 min | M03 完整 60 s 三波 | 9 人；无卡位；喷漆/奖励/解锁 |
| 30~35 min | 模态 8 组合/失败/被捕/重试 | 只关栈顶；无重叠 |
| 35~40 min | 损坏槽/`.bak`/旧档迁移/摘要 i18n | 恢复/提示正确 |
| 40~45 min | 三档 HUD/夜间/救护巴士/美术包预览 | 无重叠/裁切；资产规格正确 |

### 7.2 出包产物

| 产物 | 内容 |
| --- | --- |
| `Blacktide-source-v0.1.4.zip` | 源码/数据/文档 |
| `Blacktide-linux-x86_64-v0.1.4.zip` | Linux 包 + `run.sh` |
| `Blacktide-windows-x86_64-v0.1.4.zip` | Windows `.exe` + `.pck` |
| `Blacktide-screenshots-v0.1.4.zip` | 三档 57 张 + 夜景 |
| `smoke-v0.1.4.log`、`smoke-1080p.log`、`smoke-1440p.log` | 64/64 × 三档 |
| `qa-input-v0.1.4.log` | 10 条 scripted 流程 |
| `platform-v0.1.4.md` | Windows/GPU/音频 通过/BLOCKED + 解除条件 |
| `manual-regression-v0.1.4.md` | 30~45 min 回归 + 用户签字/录屏 |
| `CHANGELOG-v0.1.4.md` | 修复/验证/美术包/平台 |
| `README.md` | 启动/操作/范围/已知问题/平台结论 |

---

## 8. Definition of Done

| 类别 | 门槛 |
| --- | --- |
| 模态栈 | 8 组合 PASS；暂停+M 不开地图；Esc 只关栈顶；双 Esc 才关两层；世界只在栈空恢复 |
| QA 输入 | 10 条 scripted 流程 PASS；连跑 2 次；标注非人工 |
| spike | 2 h 内报告；成功/失败有结论；不改游戏 |
| M03 | 60 s/3 波/9 人/峰值 ≤6/无卡位；检查点/喷漆/奖励/解锁/迁移/停火全 PASS |
| 夜间 | 23:30/12:00/19:30 状态断言 PASS |
| 自动化 | 64/64 × 三档；旧 55 不改；每档 57 张；无 SCRIPT ERROR |
| 平台 | Windows/GPU/音频每项 PASS/FAIL/BLOCKED + 证据 + 缺什么 + 解除条件 |
| 美术 P1 | 4 张车辆 + 室内 tileset 交付/导入；规格/索引/预览齐全；未接入游戏 |
| 本地化 | 743 键齐平；无新增/混排 |
| 用户 | 30~45 min 清单已交付；签字/录屏或明确 BLOCKED |
| 交付 | 包/README/已知问题/平台报告/变更记录；先交用户 |

---

## 9. 风险与应对

| 风险 | 应对 |
| --- | --- |
| 模态栈关错层/世界提前恢复 | 栈契约 + 8 组合 + LIFO + 双 Esc 幂等；先断言后改键 |
| 脚本注入被误当人工 | 日志/报告标 `scripted`；用户签字才算人工 |
| 60 s 测试被敌人打断 | 自动测试给玩家/车保护，但不改波次/人数/时长；难度交用户 |
| 第 3 波仍不出 | `wave_spawn_guarantee` + `retreat_oldest`；断言总生成 9 |
| 旧档迁移误清 M02 | 只处理 `main_03`；M02 用例回归 |
| 平台环境不可得 | 提前准备云 Windows/GPU/音频；BLOCKED + 解除条件 |
| 美术包拖慢 P0 | 只交付资产不集成；P1 不阻塞 Gate |
| 范围膨胀 | M04+ 全部 P2；本轮只做修复+验证 |
