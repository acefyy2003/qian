# 《黑潮市 / Blacktide》v0.1.2 回归测试报告

- 测试对象：Blacktide v0.1.2（Linux x86_64 可玩包 + Windows 包 + 源码包 + 三档截图包）
- 构建位置：`/trae/shared/agv2_b18475381e57759c2268a2ad9f59e3e2d69fff07/game-build-v0.1.2/`
- 测试日期：2026-12-18
- 测试方式：黑盒实机为主，源码 / JSON / 自动冒烟辅助；结论以实际运行截图、日志和存档数据为准
- 基线：v0.1.2 README 声明（47 项冒烟、三档 actual==requested、V111 修复、美术 Phase 2A、M02、迁移提示）+ v0.1.1 报告遗留项
- 证据：本目录 `evidence/`（logs / smoke-1080p / smoke-1440p / manual），绝对路径见第 11 节

---

## 0. 结论摘要

| 项目 | 结论 |
| --- | --- |
| 稳定性 | **无崩溃、无卡死**；三档冒烟各连续跑完 47 项，多次读档/存档正常 |
| 自动冒烟 | **47 / 47 PASS × 三档**；720p/1080p/1440p 均 **actual == requested**（1280×720 / 1920×1080 / 2560×1440），与共享包日志/矩阵一致 |
| V111 遗留回归 | 8 项中 **6 项修复**、**1 项基本修复但有低级残留**（暂停态任务标记语言不同步）、**1 项修复但依赖窗口管理器**（F11） |
| 美术 Phase 2A | POI/住宅 tile 化、夜间亮窗/柔化阴影/路灯、车辆轴向吸附可确认；**救护车/巴士视觉未在截图中出现**（自动用例 PASS，视觉未确认）；码头 tile 未单独抽查 |
| M02 | 5 阶段、s3/s4 两检查点、奖励 $800 + 护甲 25 均确认；**旧档迁移提示 toast 实际不会显示**（代码级确认，见 QA-1206） |
| 新问题 | **P1：0 个**；P2：3 个（死亡/失败面板重叠、被捕期间伤害未屏蔽、迁移提示丢失）；P3：3 个（空星对比度、读档面板背景穿透、暂停态标记语言不同步） |
| Windows / 音频 | **BLOCKED**：无 Windows 实机、无 ALSA 设备，未实机、未听测，不宣称通过 |
| 验收判定 | **可玩（Playable），条件性通过**；建议先修 QA-1201 / QA-1205 / QA-1206 再出 v0.1.3，其余低级项可随迭代清理 |

---

## 1. 测试环境与方法

| 项目 | 值 |
| --- | --- |
| 系统 | Linux 云沙箱（X11），自建 **Xvnc :98，2560×1440**，并启动 **xfwm4** 窗口管理器 |
| 渲染 | Mesa llvmpipe **软件渲染，无 GPU**；Compatibility |
| 音频 | 无 ALSA 设备，Godot dummy driver；只能验证“不报错”，**不可听测** |
| 引擎 | Godot 4.7.2 stable（构建内置） |
| 基准分辨率 | 1920×1080，`canvas_items` + `aspect=expand` |
| 冒烟入口 | `stdbuf -oL -eL ./Blacktide.x86_64 -- --smoke`，`SMOKE_SIZE=WxH` 强制窗口 |
| 本机三档能力 | 1280×720 / 1920×1080 / 2560×1440 均可原生创建，三档均 `actual==requested` |

说明：

- v0.1.1 时本机 Xvnc 只有 1364×1024，1080p/1440p 请求被夹取；本轮专门新建 2560×1440 虚拟屏，**首次真正满足 actual==requested**。
- 在无窗口管理器的裸 Xvnc 上，F11 全屏切换不生效（窗口仍 1280×720）；启动 xfwm4 后正常。该现象属于环境依赖，不计为游戏缺陷，但需在验收说明中保留。
- 1440p 冒烟第一次后台运行出现 0 字节日志/进程提前退出，改用 `stdbuf -oL -eL` 后正常完成 47/47，判定为输出缓冲/启动竞争，不计为游戏缺陷。

---

## 2. 自动冒烟：47 项 × 三档

### 2.1 本机实跑结果

| 请求分辨率 | 实测 `[RES]` | 结果 | 截图目录 |
| --- | --- | --- | --- |
| 1280×720 | `requested=1280x720 actual=1280x720 screen=2560x1440` | **47 PASS / 0 FAIL** | `shots-v0.1.2/1280x720/`（29 张） |
| 1920×1080 | `requested=1920x1080 actual=1920x1080 screen=2560x1440` | **47 PASS / 0 FAIL** | `shots-v0.1.2/1920x1080/`（29 张） |
| 2560×1440 | `requested=2560x1440 actual=2560x1440 screen=2560x1440` | **47 PASS / 0 FAIL** | `shots-v0.1.2/2560x1440/`（29 张） |

- 日志：`evidence/logs/smoke-720.log`、`smoke-1080.log`、`smoke-1440b.log`；均以 `[SMOKE] failures=0 / ALL PASS` 结束。
- 共享包构建侧日志 `smoke-v0.1.2.log`、`smoke-1080p.log`、`smoke-1440p.log`、`smoke-exported-linux.log` 也是 47/47，`smoke-matrix.txt` 三行均 `PASS=47 FAIL=0` → **本机结果与构建侧日志、矩阵一致**。
- 47 项清单见附录 A；三档逐项均为 PASS，未出现只在某一分辨率失败的项目。

### 2.2 分辨率一致性

- 三档 `actual` 与 `requested` 完全相等，且 720p/1080p 在 2560×1440 屏上以窗口模式运行、1440p 以全屏运行，布局均无裁切/错位。
- 截图基线数量三档一致（00~28 共 29 张），未再出现 v0.1.1 的 720/1080 命名与数量分叉。

---

## 3. V111 遗留项回归

> 编号沿用 v0.1.1 报告与本轮任务清单。

| ID | 问题 | 本轮结论 | 实测证据 |
| --- | --- | --- | --- |
| V111-01 | 存档摘要任务名不随语言切换 | **修复**：英文读档面板显示 `Homecoming · $800`，无中文任务名；中文侧显示 `归乡` | `evidence/manual/load-en-win.png`、`evidence/smoke-1080p/12_slot_cards.png`；冒烟 `save_summary_i18n` PASS |
| V111-02 | 任务中被捕未立即终止、计时不停 | **修复**：M01 中 1 星被捕 → `YOU ARE UNDER ARREST / Fine $80 / Wanted cleared`，约 3 s 后进入 `MISSION FAILED`，失败原因 `You were arrested`，任务计时停止 | `evidence/manual/arrest2-now-full.png`、`arrest2-after-full.png`；冒烟 `arrest_fails_mission` PASS |
| V111-03 | 被捕面板残留 “Press G” 提示 | **修复**：被捕面板仅有罚款/通缉清零文案，无 G 提示 | `evidence/manual/arrest2-now-full.png`；冒烟 `arrest_surrender` PASS |
| V111-04 | 空槽/损坏档文案不清、无恢复入口 | **修复（损坏档已实测，空槽文案未单独截图）**：损坏槽显示 `Save corrupted; backup available` + `Recover`，点击后成功读档并重写存档；冒烟侧另有 `存档损坏，无法恢复` 的不可恢复分支（无 `.bak`）。空槽文案未单独截取，标覆盖限制 | `evidence/manual/recover-panel2-crop.png`、`recovered3-full.png`；冒烟 `save_bak_recover`、`save_probe_corrupt` PASS |
| V111-05 | 世界标签/任务目标不随语言切换 | **基本修复（低级残留）**：建筑/POI 名、HUD 任务标题与目标、任务标记均随 `Loc.language_changed` 更新；实测英文→中文后 HUD 变 `归乡 / 离开公寓`、建筑变 `南滩阁楼`。**残留**：暂停/UI 打开时任务标记文本不即时刷新（恢复后自动刷新），见 QA-1204 | `evidence/manual/lang-zh-play5-crop.png`、`f11set-settings-crop.png`；冒烟 `world_labels_i18n`、`i18n_shop`、`i18n_pause`、`i18n_settings` PASS |
| V111-06 | F11 在暂停/设置中不生效 | **修复**：暂停菜单内 F11：2560×1440 → 1280×720；设置面板内 F11 同样双向切换，面板保留、世界仍暂停、`settings.json` 的 `fullscreen` 同步写入。**依赖窗口管理器**（xfwm4），裸 Xvnc 下无效 | `evidence/manual/pause-f11-windowed.png`、`pause-f11-full2.png`、`f11set-settings-crop.png`、`f11set-win-crop.png`；冒烟 `fullscreen_any_ui` PASS |
| V111-08 | 欢迎提示每次进入都弹出 | **修复**：读档进入 5 s / 8 s 内无 “Welcome…Find Chen”；新游戏首次进入弹一次，`welcome_once` PASS | `evidence/manual/load-slot1c-full.png`；冒烟 `welcome_once` PASS |
| V111-09 | 失败面板不持久、缺少重试指引 | **修复**：被捕/死亡失败面板持续显示，含 `No checkpoint. Return to the mission giver.` 与 `Return to the mission giver to restart`；关闭后 HUD 仍保留重试指引 | `evidence/manual/arrest2-after-full.png`、`arrest-now-full.png`；冒烟 `mission_fail_guidance`、`mission_checkpoint_retry` PASS |

### 3.1 V111-05 残留说明（重要）

- 运行时切语言后，HUD 目标文本每帧从 `missions.current_objective()` 重新取 `Loc.t`，会即时更新；`CityBuilder` 监听 `Loc.language_changed` 并对建筑标签 `queue_redraw()`。
- `MissionMarker` 未监听语言信号，只依赖 `_process` 里 `queue_redraw()`；全局暂停（商店/暂停/设置打开）时 `_process` 停止 → 标记文本停留在旧语言。
- 证据：1080p 冒烟截图 `10_shop_en.png` 中商店与建筑名均英文，但任务标记仍是“离开公寓”；关闭 UI 恢复后自动变英文。属**低级视觉残留**，不影响存档与逻辑。

---

## 4. 美术 Phase 2A 抽查

| 抽查项 | 结论 | 证据 |
| --- | --- | --- |
| POI / 住宅建筑 tile 化 | **通过（住宅/POI）**：Beach Loft（南滩阁楼）为 tile 屋顶 + 红色南立面 + 门/窗细节，POI 招牌与标签正常；未见错位、缺图、闪烁 | `evidence/smoke-1080p/01_spawn.png`、`evidence/manual/lang-zh-play5-crop.png` |
| 夜间亮窗 / 阴影 / 路灯 | **通过（有观察项）**：23:30 夜间可见亮窗、暖色路灯、柔化阴影；整体偏暗、角色与地面植被对比度偏低 | 夜间专项冒烟 `SMOKE_NIGHT=1` 截图（构建侧 `night-v0.1.2`）；本机 1080 `19_arrest.png` 为 21:00 夜景 |
| 救护车 / 巴士进入交通 | **自动 PASS，视觉未确认**：`traffic_ambulance_bus` PASS；1080p / 1440p 的 `14_traffic_bus.png` 均只拍到空路口，未见救护车或巴士 | `evidence/smoke-1080p/14_traffic_bus.png`、`evidence/smoke-1440p/…` |
| 车辆 90° 吸附 | **自动 PASS**：`vehicle_visual_snap` PASS；截图内车辆均与道路轴向对齐，无斜置 | `evidence/smoke-1080p/14_traffic_bus.png` |
| 码头 / 仓库 tile | **覆盖不足**：本轮未单独走到码头拍摄，仅有远景/支路截图；不作通过结论 | — |

---

## 5. M02 与任务链抽查

| 项目 | 结论 | 依据 |
| --- | --- | --- |
| M02 五阶段 | **通过**：`data/missions.json` main_02 共 5 步，冒烟 `m02_full_playthrough` 完整跑通 | 源码数据 + `evidence/smoke-1080p/25_m02_start.png` |
| 检查点 | **通过**：M02 s3/s4 标 `checkpoint`；M01 s4/s6 同样；`mission_checkpoint_retry` PASS | 数据 + 冒烟 |
| 奖励 | **通过**：完成面板 `任务完成 / 第一单 / $800 护甲 +25`，金钱 $2,000、护甲 25 同步 | `evidence/smoke-1080p/26_m02_done.png` |
| 旧档迁移 | **数据层通过、提示缺失**：裸 v1 存档（无 `save_version`/`checksum`，`main_02` active）可加载，M02 active 被清空并由 M01 自动接管，无崩溃、无坏档；但**迁移提示 toast 未出现**（见 QA-1203） | `evidence/manual/migrate-3s-full.png`、`migrate-6s-full.png`；源码 `scripts/core/game.gd` 764-779、`scripts/world/mission_manager.gd` 44-53 |
| 任务断链 | **未发现**：M01→M02 主线推进、失败重试、放弃后重接均正常 | 冒烟 `mission_abandon_reavailable`、`m01_full_playthrough` PASS |

---

## 6. 新发现问题（按级别）

### P1（阻断 / 崩溃 / 坏档）：无

### QA-1201（P2 / 中）死亡遮罩与任务失败面板重叠

- 复现：任务进行中被击倒（1 星、近战范围内遭警察射击）。
- 期望：死亡与任务失败二选一显示，或分层排版互不遮挡。
- 实际：`YOU ARE DOWN` 大字直接压在 `MISSION FAILED` 标题上，两行文字重叠不可读；同时出现 `Waking up ... 3 Seconds` 与失败文案，语义冲突。
- 影响：玩家无法看清任务失败标题；死亡复活倒计时与失败重试指引同时出现，可能误判状态。
- 证据：`evidence/manual/arrest-now-full.png`（1080 下同现象）。
- 建议：死亡优先级最高时隐藏失败面板，或在 `_apply_failed` 中检测 `player_dead` 延后渲染。

### QA-1202（P2 / 中）被捕/过场期间伤害未屏蔽（潜在）

- 复现：1 星状态下开枪后立即按 G 投降，约 1.2 s 内出现死亡（`You were killed`）而非正常被捕。
- 期望：`_begin_arrest` 到 `_finish_arrest` 之间玩家不可被伤害，或被伤害应中断/取消被捕演出。
- 实际：`scripts/actors/player.gd` 的 `take_damage` 只检查 `dead` 与 `Game.is_protected()`，**未检查 `Game.arresting`**；被捕演出 2.6 s 内仍可能被击杀。
- 影响：被捕流程可被意外打断，出现死亡 + 失败叠加（与 QA-1201 联动）；本次仅稳定复现一次，标注为“代码级确认 + 待稳定复现”。
- 证据：`evidence/manual/arrest-now-full.png`；源码 `scripts/actors/player.gd` 429-436、`scripts/game.gd` 350-382。
- 建议：`take_damage` 增加 `if Game.arresting: return`，或在被捕开始时给 3 s 保护。

### QA-1203（P2 / 中）旧档迁移提示永不显示

- 复现：把 `save_2.json` 写成裸 v1 payload（`main_02` active、step=1，无 `save_version`/`checksum`），从读档面板加载槽 2，观察 0~6 s。
- 期望：加载后显示 `mission.revision_reset` 提示（“任务版本已更新，已重置…”）。
- 实际：3 s / 6 s 截图均无提示；HUD 直接显示 `Homecoming / Leave the apartment`（M01 自动接管），存档数据层清理正常。
- 根因（代码级）：`scripts/game.gd` 第 87 行先调用 `missions.setup()`，其中 `mission_manager.setup()` 第 52-53 行 `Game.say(Loc.t("mission.revision_reset"))`；而 HUD 在**第 88 行** `hud.setup()` 中才 `Game.notify.connect(_on_notify)`（`hud.gd` 第 81 行）。提示在监听建立前发出，被丢弃。
- 影响：玩家旧档任务被静默清空，缺少解释，易误判为“任务断链/进度丢失”。
- 证据：`evidence/manual/migrate-3s-full.png`、`migrate-6s-full.png`。
- 建议：`call_deferred` 发提示，或把 HUD 的 notify 连接提前到 `_build()`/`setup()` 之前，或由 `game.gd` 在 `hud.setup()` 后统一提示。

### QA-1204（P3 / 低）暂停/UI 打开时任务标记语言不同步

- 复现：暂停 → 设置 → 切换语言 → 打开商店或返回暂停面板，观察世界中的任务菱形标记。
- 期望：标记文本与当前语言一致。
- 实际：建筑标签即时切换，但任务标记文本保持旧语言；关闭 UI 恢复游戏后自动刷新。
- 根因：`scripts/world/mission_marker.gd` 未连接 `Loc.language_changed`，仅靠 `_process` 重绘；暂停时 `_process` 停止。
- 证据：`evidence/smoke-1080p/10_shop_en.png`（英文商店 + 英文建筑名 + 中文“离开公寓”）。
- 建议：连接 `Loc.language_changed` 并 `queue_redraw()`。

### QA-1205（P3 / 低）通缉空星无底板，弱背景下辨识度低

- 复现：新游戏出生在安全屋附近，右上角 0 星；或 1 星时观察。
- 期望：空星在任何背景下都可辨认。
- 实际：空星为纯描边，无深色底板；在深绿草地/亮色红色南立面前对比度低。
- 证据：`evidence/manual/newgame-stars.png`。
- 建议：空星改用半透明实心或加暗底。

### QA-1206（P3 / 低）主菜单读档面板背景过透，LOGO 穿透

- 复现：主菜单 → Load Game。
- 期望：面板背景遮挡背后 LOGO/标题。
- 实际：`BLACKTIDE` 大字透过面板可见，与槽位文字轻微叠影。
- 证据：`evidence/manual/load-en-win.png`。
- 建议：提高面板背景不透明度或加模糊层。

### 观察项（不计缺陷）

- **夜间整体偏暗**：23:30 场景亮窗/路灯正常，但角色、植被与路面区分度低，建议美术评估提亮或加角色轮廓光。
- **性能（软件渲染，仅参考）**：720p 手动约 49 FPS；1080p 18~25 FPS；1440p 12~14 FPS；构建侧 `fps-720p.log` 33~35 FPS。无 GPU，不能作为实机性能结论。
- **`14_traffic_bus` 截图空白路口**：自动用例通过但视觉未见救护车/巴士，建议下一轮专门定点截图。

---

## 7. 存档兼容性专项

| 场景 | 结果 |
| --- | --- |
| v2 结构（`save_version` / `meta` / `checksum` / `payload`） | 正常写入、读取；`meta.mission_title_key` 用于摘要 i18n |
| 校验和校验 | 手工改动 payload 后加载报 `Save corrupted; backup available`，说明校验生效（非缺陷） |
| `.bak` 恢复 | 槽 3 损坏后可通过 `Recover` 从 `.bak` 恢复并重写存档 |
| v1 裸 payload 迁移 | 可加载，任务 revision 清理生效；**迁移提示不显示**（QA-1203） |
| 槽位独立 / 自动槽只读 | `save_slots_independent`、`autosave_readonly` PASS；手动槽 1/2/3 互不覆盖 |
| 读档安全落点 / 保护 | `load_safe_spawn`、`load_invuln` PASS；读档落点不在车道中央 |
| 载具存读档 | `load_vehicle_restores` PASS；驾驶中保存再读档自动回到驾驶位 |

---

## 8. 覆盖限制与 BLOCKED

| 项目 | 状态 | 说明 |
| --- | --- | --- |
| Windows 实机 | **BLOCKED** | 环境为 Linux 沙箱，Windows 包仅做 zip 结构检查，未运行、未签名验证 |
| 音频听测 | **BLOCKED** | 无 ALSA 设备，dummy 驱动；只能确认无报错、事件路径存在，未听测音效/音乐 |
| 救护车/巴士视觉 | **未确认** | 自动用例 PASS，三档 `14_traffic_bus` 截图未出现目标车辆 |
| 码头/仓库 tile | **覆盖不足** | 未单独定点抽查 |
| 空槽文案 | **覆盖不足** | 损坏档/恢复入口已实测，空槽提示未单独截图 |
| GPU 性能/兼容性 | **BLOCKED** | llvmpipe 软件渲染，不能代表真实显卡表现 |
| F11 无 WM 环境 | 环境限制 | 裸 Xvnc 下不生效，xfwm4 下正常；不作为游戏缺陷 |

---

## 9. 验收建议

1. **判定：可玩（Playable），条件性通过**。核心循环（步行/驾驶/抢车/枪战/通缉/被捕/任务/商店/存档/双语/暂停设置）在本轮三档冒烟与手动抽查中均可用，无崩溃与坏档。
2. 建议 v0.1.3 优先修复：
   - QA-1201 死亡/失败面板重叠；
   - QA-1202 被捕期间伤害屏蔽；
   - QA-1203 迁移提示丢失（一行 `call_deferred` 級别）。
3. 低级项（QA-1204/1205/1206）可随美术/UI 迭代一并处理。
4. 下一轮回归建议补：定点救护车/巴士截图、码头 tile 抽查、Windows 实机与音频听测（若环境具备）。
5. 不建议对外宣称“47/47 全绿即无缺陷”：冒烟覆盖逻辑，但本轮 P2/P3 均为冒烟无法覆盖的 UI/时序问题。

---

## 10. 附录 A：47 项冒烟清单（三档均 PASS）

| # | 用例 | # | 用例 |
| --- | --- | --- | --- |
| 1 | i18n_menu_buttons | 25 | save_bak_recover |
| 2 | game scene created | 26 | save_v1_migration |
| 3 | spawn health 100 | 27 | save_summary_i18n |
| 4 | player movement tick | 28 | save_probe_corrupt |
| 5 | gunshop opens | 29 | load_vehicle_restores |
| 6 | player enters vehicle | 30 | welcome_once |
| 7 | vehicle drives | 31 | load_safe_spawn |
| 8 | mission active after dialog | 32 | load_invuln |
| 9 | robbery_no_input_no_wanted | 33 | traffic_ambulance_bus |
| 10 | robbery_hold_e_once | 34 | vehicle_visual_snap |
| 11 | robbery_blocked_in_ui | 35 | mission packages spawned |
| 12 | shop_freezes_world | 36 | mission completed |
| 13 | map_freezes_world | 37 | mission_checkpoint_retry |
| 14 | pause menu opens | 38 | mission_death_no_hospital |
| 15 | modal_nested_close | 39 | mission_abandon_reavailable |
| 16 | fullscreen_any_ui | 40 | mission_fail_guidance |
| 17 | i18n_pause | 41 | arrest_by_cop |
| 18 | i18n_settings | 42 | arrest_surrender |
| 19 | i18n_shop | 43 | arrest_blocked_3stars |
| 20 | world_labels_i18n | 44 | arrest_fails_mission |
| 21 | i18n_key_parity | 45 | weapons_melee_grenade |
| 22 | no_hardcoded_ui_text | 46 | m01_full_playthrough |
| 23 | save_slots_independent | 47 | m02_full_playthrough |
| 24 | autosave_readonly | | |

---

## 11. 证据与报告路径

报告（工作区）：

- `/workspace/qian-rvip9x2v/qa-v0.1.2/Blacktide-v0.1.2-回归测试报告.md`

证据目录（工作区）：

- `/workspace/qian-rvip9x2v/qa-v0.1.2/evidence/logs/`：三档冒烟日志、构建侧矩阵、`fps-720p.log`、测试后 `settings.json`
- `/workspace/qian-rvip9x2v/qa-v0.1.2/evidence/smoke-1080p/`：12 张关键冒烟截图
- `/workspace/qian-rvip9x2v/qa-v0.1.2/evidence/smoke-1440p/`：6 张关键冒烟截图
- `/workspace/qian-rvip9x2v/qa-v0.1.2/evidence/manual/`：18 张手动复验截图（i18n、被捕、失败、恢复、F11、迁移）

共享盘副本：

- `/trae/shared/agv2_b18475381e57759c2268a2ad9f59e3e2d69fff07/game-build-v0.1.2/qa-report/`（报告 + 三档日志 + 矩阵）

> 本轮只测不改代码；未修改共享构建包与 `/workspace/.uploads`。测试产生的用户存档已恢复：`save_2.json` 已还原为 v2 备份内容，`save_3.json` 为恢复后的 M01 存档。
