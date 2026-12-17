# 《黑潮市 / Blacktide》v0.1.3 回归测试报告

- 测试对象：Blacktide v0.1.3（Linux x86_64 可玩包 / Windows 包 / 源码 / 三档截图）
- 构建位置：`/trae/shared/agv2_b18475381e57759c2268a2ad9f59e3e2d69fff07/game-build-v0.1.3/`
- 测试日期：2026-12-18
- 测试方式：黑盒实机 + 三档自动冒烟 + 源码/JSON/存档校验；结论以实际运行日志、截图、存档数据为准
- 基线：v0.1.3 README、`qa-report/smoke-matrix.txt`、`qa-report/manual-regression.md`、上一轮 v0.1.2 报告遗留项
- 证据：本目录 `evidence/`（logs / shots-1080p / shots-1440p / manual），路径见第 12 节

---

## 0. 结论摘要

| 项目 | 结论 |
| --- | --- |
| 稳定性 | 无崩溃、无卡死；三档冒烟各跑完 55 项；1080p 干净连跑 2 轮均 55/55；无 `SCRIPT ERROR` |
| 冒烟 | **55 / 55 PASS × 三档**；720p/1080p/1440p 均 **actual == requested**（1280×720 / 1920×1080 / 2560×1440），与共享包日志/矩阵一致 |
| QA-1201 死亡/失败时序 | **修复**：死亡 0.6 s 只显示死亡遮罩；有检查点 3.6 s 静默重试、无失败面板；无检查点才显示持久失败面板 |
| QA-1202 被捕免伤 | **修复**：被捕 2.6 s 内 `damage_player` / `take_damage` 均无效；警察射击入口检查 `Game.arresting` 停火；3 星拒捕仍可正常拒绝 |
| QA-1203 迁移提示 | **修复**：旧档加载后提示出现且仅 1 次；HUD 建立后由延迟队列补发 |
| 三项 P3 | **全部修复**：暂停态任务标记即时切语言；0 星底板在屏内且不与金钱/时间/小地图相交；读档面板暗底 0.55–0.72、面板不透明度 ≥0.94、LOGO 不穿透 |
| 美术 2A 收尾 | 五区均启用 tile 化（oldtown/residential/downtown/neon/docks），小尺寸建筑保留程序回退；救护车/巴士定点截图可见；夜间亮度较 v0.1.2 仅 +0.8 灰度，过曝像素比例不变 |
| M03 | 6 阶段、s3/s4 两检查点、60 s / 3 波（0/20/40 s 各 3 人）、2 s 喷漆清星、奖励 $1200 + 护甲 50、解锁 M04、revision=2 全部由冒烟断言 + 截图确认；**人工试玩受环境输入限制，记 BLOCKED** |
| 720p 帧率 | 构建侧 35→32，本机同机对照 **未复现回退**（v0.1.2 ≈46 FPS，v0.1.3 ≈48 FPS；v0.1.3 SMOKE_FPS 中位 45） |
| 新问题 | P1/P2：无；**P3：1 个**（暂停菜单中按 M 叠加地图后 Esc 双模态均无法关闭） |
| Windows / GPU / 音频 | **BLOCKED**，未验证，不宣称通过 |
| 验收判定 | **可玩（Playable），条件性通过**；建议修 QA-1301 后进入 v0.1.4 |

---

## 1. 测试环境与方法

| 项目 | 值 |
| --- | --- |
| 系统 | Linux 云沙箱，自建 **Xvnc :98，2560×1440**，xfwm4 窗口管理器；另有 :99 1364×1024 |
| 渲染 | Mesa llvmpipe 软件渲染，无 GPU；Compatibility |
| 音频 | 无 ALSA 设备，dummy 驱动；**不可听测** |
| 引擎 | Godot 4.7.2 stable（构建内置） |
| 冒烟 | `SMOKE_SIZE=WxH ./Blacktide.x86_64 -- --smoke`，`stdbuf -oL -eL` 保证日志实时落盘 |
| 采样 | `SMOKE_FPS=1`（100×0.1 s）；另用引擎 `--print-fps -- --autostart` 做同机跨版本对照 |

方法说明：

1. **冒烟前必须将 `settings.json` 的 `fullscreen` 置为 false**。本轮首次运行沿用了上一轮遗留的 `fullscreen=true`，启动后持久化全屏把 `SMOKE_SIZE` 窗口尺寸覆盖，导致 1080p 首轮只有 1 张截图落在 1920×1080、其余落到 2560×1440；置 false 后三档干净重跑，42 张截图全部落在对应目录。属测试工具与持久化设置的交互，不是玩家可见缺陷。
2. 三档均在同一 2560×1440 屏上以窗口模式请求 1280×720 / 1920×1080，1440p 请求 2560×1440，均 `actual==requested`。
3. 本环境 **Xvnc 下鼠标按键事件无法送达 Godot**（悬停高亮正常、点击无响应）；同一 Xvnc 上 v0.1.2 复现同样现象，因此判定为环境输入限制，而非 v0.1.3 回归。该限制直接导致“人工菜单操作/M03 试玩”无法进行，相关结论改为自动冒烟 + 截图核验，并明确标 BLOCKED。
4. 手动测试修改过的用户存档已恢复：`save_0.json` 重建为 main_index 3 / $6,200 的 v2 自动存档，`save_2.json` 还原为 v2 Free Roam 存档，校验和均重新计算。

---

## 2. 自动冒烟：55 项 × 三档

| 请求分辨率 | `[RES]` | 结果 | 截图 |
| --- | --- | --- | --- |
| 1280×720 | `requested=1280x720 actual=1280x720 screen=2560x1440` | **55 PASS / 0 FAIL** | 42 张，全部在 `1280x720/` |
| 1920×1080 | `requested=1920x1080 actual=1920x1080 screen=2560x1440` | **55 PASS / 0 FAIL** | 42 张，全部在 `1920x1080/` |
| 2560×1440 | `requested=2560x1440 actual=2560x1440 screen=2560x1440` | **55 PASS / 0 FAIL** | 42 张，全部在 `2560x1440/` |
| 1080p 第二轮 | `actual=1920x1080` | **55 PASS / 0 FAIL** | 42 张，无 `SCRIPT ERROR` |

- 共享包构建侧 `smoke-v0.1.3.log` / `smoke-1080p.log` / `smoke-1440p.log` 与 `smoke-matrix.txt` 均为 55/55，`actual` 分别 1280/1920/2560 → **本机与构建侧一致**。
- 每轮结束有 Godot 退出期告警：`41 ObjectDB instances were leaked at exit`、`3 resources still in use at exit`（第 2 轮为 0 resources）。不影响运行与断言，属对象清理告警，建议后续关注但不阻塞。
- 55 项全部名称见附录 A。

### 2.1 1080p 连跑稳定性

- 干净连跑 2 轮：55/55、55/55；另在修正设置前也跑完 2 轮 55/55（截图落盘目录错误，仅作稳定性参考）。
- 全程无 `SCRIPT ERROR`、无进程异常退出；1440p 单轮稳定完成。

---

## 3. QA-1201 / 1202 / 1203 复核

### 3.1 QA-1201 死亡遮罩与失败面板时序 —— 修复

| 断言/观察 | 结果 |
| --- | --- |
| 死亡后 0.6 s 仅死亡遮罩，无失败面板 | PASS：`game.hud._death == true`，`result_panel.visible == false`；截图只有“你被击倒 / 3 秒后医院醒来” |
| 有检查点：3.6 s 后静默重试 | PASS：`not _death`、任务仍 active、无结果面板、`has_pending_failure()==false`；无重叠 |
| 无检查点：复活后显示持久失败面板 | PASS：失败面板 reason=death、任务 state=failed，截图 `任务失败 / 归乡 / 你被击倒 / 没有可用检查点…` |
| 遮罩与面板文字重叠 | 未再出现，标题与正文均可读 |

证据：`evidence/shots-1080p/30_death_only.png`、`31_after_death_fail.png`；用例 `death_fail_no_overlap`。
限制：静默重试的“现场”无独立截图，但断言覆盖了死亡后状态机；本环境无法人工制造死亡（无鼠标射击）。

### 3.2 QA-1202 被捕 2.6 s 免伤与警察停火 —— 修复

- `Game.is_invulnerable()` 纳入 `arresting / loading / player_dead`；`Game.damage_player` 与 `Player.take_damage` 均先判免伤。
- 冒烟在 `_begin_arrest()` 后 0.4 s 直接注入 `damage_player(999)`、`take_damage(999)`：血量不变、未死亡、`is_invulnerable()==true`；2.8 s 后通缉清零、罚款扣除、`arresting` 复位；3 星按 G 仍拒绝被捕。
- 警察停火：`pedestrian.gd::_try_shoot` 首行 `if Game.arresting or Game.player_dead: return`，被捕期间不进入射击分支（代码级确认；冒烟未单独模拟警员开火）。
- 截图：`evidence/shots-1080p/32_arrest_invulnerable.png`（HP 100、被捕面板、无死亡/失败重叠）。

### 3.3 QA-1203 旧档迁移提示 —— 修复

- 冒烟写入裸 v1 旧档（`main_02` active、无 revision），加载并重建场景后：
  - `Game.notify_count(Loc.t("mission.revision_reset")) == 1`（仅一次）；
  - `main_02` 被清空，M01 接管；
  - 未误弹“欢迎”提示。
- 截图 `29_migration_notice.png` 可见“任务结构已更新，请重新接取”与“任务开始：归乡”。
- 实现：Game 侧延迟 0.55 s 发提示（`_revision_notice` 一次性），HUD 建立后再 drain 队列，修复了 v0.1.2 提示在 `notify.connect` 之前丢失的问题。

---

## 4. 三项 P3 复核

| 项 | 结论 | 证据 |
| --- | --- | --- |
| 暂停态任务标记即时切语言 | **修复**：商店打开、树暂停状态下 `Loc.set_language("en")` 后标记立即变 “Leave the apartment”，切回中文立即恢复；`MissionMarker` 已监听语言信号 | `33_marker_i18n_paused.png`；用例 `marker_i18n_paused` |
| 0 星空星底板不压金钱/时间/小地图 | **修复**：底板 `Rect2(vp.x-342, 98, 300, 56)` 在屏内，与金钱(26–62)、时钟(154–206)、小地图均不相交；0 星为 5 颗空星带底，3 星为 3 实 2 空 | `34_zero_stars.png`、`34_zero_stars-topright.png`；用例 `wanted_star_backplate` |
| 读档面板暗底与不透明度 | **修复**：暂停/主菜单读档均为暗底 0.55–0.72、面板 α≥0.94，关闭后暗底 α=0；标题 LOGO 不再穿透面板 | `35_load_panel_opaque.png`；用例 `save_panel_opaque` |

观察（非阻塞）：0 星空星为暗色圆底 + 暗星，夜景/深色背景下能数出 5 颗但对比仍偏弱；建议下一轮微调空星描边亮度。

---

## 5. 美术 Phase 2A 收尾抽查

| 项 | 结论 | 证据/依据 |
| --- | --- | --- |
| 五区普通建筑 tile 化 | **通过**：`data/building_style.json` 启用 `oldtown/residential/downtown/neon/docks` 五区，`apply_to_poi=true`；普通建筑屋顶/南立面按样式铺 tile，`tile_rect < 2×2` 或未知样式时回退程序绘制 | `city_builder.gd::_try_build_art`；`40_docks_tile.png`、`37_m03_start.png`（neon）、`01` 系列（residential） |
| 夜间亮度/轮廓过曝 | **通过**：v0.1.2 vs v0.1.3 同机 23:30 全屏截图，平均灰度 30.3→31.1，`>200` 过曝像素比例均 0.25%，无过曝；角色有淡色轮廓、路灯/亮窗正常 | `manual/night-v0.1.2-2330.png`、`night-v0.1.3-2330.png` |
| 救护车/巴士进交通 | **通过（定点）**：路口截图可见救护车（白底红十字）与长巴士，均与道路轴向对齐；`traffic_weight` 救护 3、巴士 2，且不占用交通配额 | `36_ambulance_bus_visual.png`、`…-topright.png`；用例 `traffic_ambulance_bus`、`ambulance_bus_visual` |
| 车辆 90° 吸附 | **通过**：`vehicle_visual_snap` PASS，截图中车辆均沿道路轴向 | 同上 |

---

## 6. M03 主线抽查

数据（`data/missions.json`，`main_03`，`revision=2`）：

| 阶段 | 类型 | 检查点 | 参数 |
| --- | --- | --- | --- |
| s1 | dialogue | — | 米卡对话 |
| s2 | goto | — | radius 96，前往夜店 |
| s3 | carjack | **是** | radius 180，抢车 +2 星 |
| s4 | defend | **是** | duration 60 s；waves：0 s/3、20 s/3、40 s/3（共 3 波 9 人） |
| s5 | spray | — | radius 140，`hold_seconds` 默认 2.0，`clear_wanted=true` |
| s6 | vehicle_arrive | — | radius 160，回车行 |
| 奖励 | — | — | $1200 + 护甲 50；完成后解锁 `poi.cafe` 的 main_04；`main_index→3` |

验证结果：

- 冒烟 `m03_full_playthrough` 断言全部通过：抢车 +2 星、s3/s4 检查点写入、defend 启动、喷漆前 2 星→按住 2.5 s 后 0 星、`completed` 含 main_03、M04 可接、revision=2、金钱 +1200、护甲 50、main_index=3。
- 截图：`37_m03_start.png`（米卡对话）、`38_m03_defend.png`（“把车开到 7 号仓库，守住 60 秒 / 01:00”、波次 HUD）、`39_m03_done.png`（“任务完成 / 洗车生意 / $1200 护甲 +50”）。
- **未覆盖**：完整 60 s 三波实战（冒烟用 `debug_skip_defend()` 跳过剩余波次），仅验证首波启动与计时；**M03 专属旧档 revision 迁移未单独造档**，通用迁移路径由 `main_02` 旧档用例覆盖，且 M03 revision=2 已确认。
- **人工试玩：BLOCKED**。本环境鼠标按键事件不可达（v0.1.2 同样），无法通过菜单读档、也无法左键射击；因此无法完成“人工全流程”。不宣称人工通过，M03 结论以上述自动全流程 + 截图为准。

---

## 7. 720p 帧率回退核对

| 版本/方法 | 样本 | 结果 |
| --- | --- | --- |
| v0.1.3 构建侧声明 | 100×0.1 s | 中位 32（30–37） |
| v0.1.2 构建侧声明 | 65 s | 中位 35（32–42） |
| **v0.1.3 本机 `SMOKE_FPS`** | 100×0.1 s ×3 轮 | 中位 **45**（41–49），三轮一致 |
| **v0.1.2 本机 `--print-fps`** | 12 次采样 | 41–51，中位约 **46.5** |
| **v0.1.3 本机 `--print-fps`** | 12 次采样 | 43–52，中位约 **48.5** |

结论：在同机、同 Xvnc、同软件渲染条件下，v0.1.3 **不低于** v0.1.2（约 +2 FPS），构建侧 35→32 的差异在本机无法复现，属于构建机/采样窗口/后台负载波动。HUD 星级底板与夜间提亮均为轻量 2D 绘制，没有证据表明它们造成帧率回退。GPU 性能结论仍记 **BLOCKED**。

---

## 8. 新发现问题

### QA-1301（P3）暂停菜单中按 M 叠加地图，Esc 无法关闭任一模态

- 复现：游戏中 Esc 打开暂停 → 按 M → 地图在暂停面板下方打开（两层模态）。
- 实际：此时按 Esc 无反应；由于 `game.gd::_unhandled_input` 在 `Game.ui_kind != "none"` 时直接 return，暂停无法用 Esc 关闭；地图也不响应 Esc。正常环境下可用鼠标点“继续”退出暂停、再按 M 关地图；纯键盘用户会被困住。
- 期望：暂停态屏蔽 M，或 Esc 优先关闭最上层模态。
- 影响：UI 模态叠加 + Esc 失效；无崩溃、不坏档。
- 证据：`evidence/manual/pause-only.png`、`pause-map-stack.png`（1280×720，暂停+地图同屏）。
- 建议：`menu_allowed()` 增加 `not Game.any_modal_open()`，或 `_unhandled_input` 在 `pause_menu.visible` 时优先 `_resume()`。

### 观察项（不计缺陷）

- 冒烟退出期对象泄漏告警（41 ObjectDB / 3 resources），不影响断言与游玩。
- 空星对比偏弱（见第 4 节观察）。
- 软件渲染下 1080p 约 19–25 FPS、1440p 约 12–14 FPS，无 GPU，不作为性能结论。

---

## 9. 覆盖限制与 BLOCKED

| 项目 | 状态 | 说明 |
| --- | --- | --- |
| Windows 实机 | **BLOCKED** | Linux 沙箱，仅检查包结构，未运行 |
| GPU 性能 | **BLOCKED** | llvmpipe 软件渲染，无显卡 |
| 音频听测 | **BLOCKED** | 无 ALSA 设备，dummy 驱动 |
| 人工全流程 / M03 试玩 | **BLOCKED（环境输入）** | Xvnc 下鼠标按键事件不送达 Godot（v0.1.2 同样），无法菜单读档与左键射击 |
| M03 完整 60 s 三波 | **未实跑** | 冒烟跳过剩余波次，仅验证首波与计时 |
| M03 专属旧档迁移 | **未单独造档** | 通用迁移用例 + revision=2 数据确认 |

---

## 10. 验收建议

1. **判定：可玩（Playable），条件性通过**。QA-1201/1202/1203 与三项 P3 均已闭环，55×3 冒烟全绿，M03 自动全流程通过。
2. v0.1.4 建议修复 QA-1301（暂停态屏蔽地图 / Esc 优先关最上层），并补一条“警员在 arrest 状态下不开火”的独立冒烟断言。
3. 下一轮建议补：M03 完整 60 s 三波实跑、M03 专属 revision 旧档、Windows 实机与音频听测（若环境具备）。
4. 不建议把“55/55 全绿”直接表述为无缺陷：本轮 QA-1301 属冒烟未覆盖的模态组合。

---

## 11. 附录 A：55 项冒烟清单（三档均 PASS）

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

---

## 12. 证据与报告路径

报告（工作区）：

- `/workspace/qian-rvip9x2v/qa-v0.1.3/Blacktide-v0.1.3-回归测试报告.md`

证据目录（工作区）：

- `/workspace/qian-rvip9x2v/qa-v0.1.3/evidence/logs/`：三档 + 1080p 第二轮冒烟日志、构建侧矩阵与人工/平台记录
- `/workspace/qian-rvip9x2v/qa-v0.1.3/evidence/shots-1080p/`：29–40 共 12 张关键截图
- `/workspace/qian-rvip9x2v/qa-v0.1.3/evidence/shots-1440p/`：4 张 1440p 关键截图
- `/workspace/qian-rvip9x2v/qa-v0.1.3/evidence/manual/`：夜间对照、星板/救护车裁切、M03 裁切、模态叠加截图

共享盘副本：

- `/trae/shared/agv2_b18475381e57759c2268a2ad9f59e3e2d69fff07/game-build-v0.1.3/qa-report/`

> 本轮只测不改代码；未修改共享构建包与 `/workspace/.uploads`。手动测试修改的用户存档已恢复（save_0 重建为 v2 main_index 3 / $6,200，save_2 还原）。
