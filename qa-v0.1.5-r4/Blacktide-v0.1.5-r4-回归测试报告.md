# 《黑潮市 / Blacktide》v0.1.5 r4 回归复验报告

- 测试对象：Blacktide v0.1.5 r4（Linux 正式包 / Windows 包 / **官方 QA 包** / 源码）
- 构建位置：`/trae/shared/agv2_82b26573db4220b51b37362a21481d2a16e17866/game-build-v0.1.5-r4/`
- 测试日期：2026-12-18
- 测试方式：**官方 `Blacktide-QA.x86_64` + `Blacktide-QA.pck` 实跑**三档 86 项冒烟、1440p M03 live ×10、正式包门禁、发布包启动、源码/数据/存档校验
- 判定基线：`REPORT-v0.1.5-r4.md`、`README.md`、r4 遗留 BH-001/002/004/012/013、QA-1402
- 证据目录：本报告同目录 [evidence/](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence)
- **只测不改**：未修改共享构建、源码、`data/`、用户存档或工作区代码

---

## 0. 结论摘要

| 项目 | 结论 |
| --- | --- |
| 冒烟 86 项 × 三档 | **86 / 86 PASS × 三档**，`actual == requested`，每档 **70 张**截图，退出码均 0 |
| BH-001 任务中 POI 提示 | **通过**：任务中无 `[E]`、显示“任务中不可用 进入 XX”、按 E 不开服务、任务结束后恢复 `[E]` |
| BH-002 v1 旧档 | **通过**：不自动重开 M01、落点修车厂发布点（<400 px）、待接取目标 + 发布点 marker；`main_index=0`、completed 为空，M01 可由 `poi.garage` 正常接取 |
| BH-004 随机事件失败 | **通过**：objective 为空、marker 清除、失败面板无“返回发布点” |
| BH-012 淡入暂停计时 | **通过**：0.35 s 内计时不变、淡入结束恢复；真实读档/喷漆/进出门均走同一 `flash_fade` 通道 |
| BH-013 旧档摘要语言 | **通过**：新档只存 key；旧档“第一单”英文下重译为 “First Job”，无混排；i18n 751 键中英一致 |
| r3 回归 | **通过**：`checked=63 fails=0 poi_fails=0`（15 POI + 48 步骤）、`stuck_alive=0 clusters=0`、行人 4/4 |
| 新问题 | **P2：1 个**（`area_set_shape_disabled … flushing queries` 未根治，10 连跑 2/10 命中）；**P3：2 个**（retreat 2/3 不确定；证据日志与报告口径） |
| 1440p ObjectDB | **不影响**：720p 55 泄漏/4 资源、1080p 未现、1440p 21/3；退出码 0，存档 v2 校验和有效 |
| Windows / GPU / 音频 / 人工 | **BLOCKED**，构建侧未误报为通过 |
| 验收判定 | **通过（PASS）**，5 个 BH 缺陷全部修复、三档 86/86；建议下一轮修 P2-01 并补全量冒烟的 `area_set_shape_disabled` 门禁 |

---

## 1. 环境与方法

| 项目 | 值 |
| --- | --- |
| 系统 | Linux x86_64 云沙箱，5 核 / 8 GB |
| 显示 | 自建 **Xvnc :98，2560×1440** + xfwm4 |
| 渲染 | Mesa 25.0.7 llvmpipe（Compatibility），**无 GPU** |
| 音频 | ALSA 无设备，回退 dummy；**不可听测** |
| 引擎 | Godot 4.7.2 stable（`ed1daf0bf`） |
| 测试包 | **官方 `Blacktide-QA.x86_64` / `Blacktide-QA.pck`**（4460300 B），不再需要调试模板 |

r4 首次随包提供 QA 构建，本轮直接运行官方 QA 二进制；正式 Linux/Windows pck 与 QA pck 体积仅差 32 B，用于门禁、启动与索引核对。

```bash
cd /tmp/bt4/qa
DISPLAY=:98 XDG_DATA_HOME=/tmp/bt4/userdata/s720 \
BLACKTIDE_QA_ROOT=/tmp/bt4/runs/smoke-720 BLACKTIDE_RUN_ID=v4-720 \
SMOKE_SIZE=1280x720 stdbuf -oL -eL ./Blacktide-QA.x86_64 -- --smoke
```

### 1.1 校验

`SHA256SUMS.txt` 六个文件 **全部 OK**（5 个 zip + REPORT）：

```text
8023ed5b…2d110  Blacktide-evidence-v0.1.5-r4.zip
350b8c46…75b447 Blacktide-linux-v0.1.5-r4.zip
5b6b0840…30310c Blacktide-QA-linux-v0.1.5-r4.zip
3ff76a02…fd669be Blacktide-source-v0.1.5-r4.zip
aad1d260…c25a27 Blacktide-windows-v0.1.5-r4.zip
ca485a84…7b69a  REPORT-v0.1.5-r4.md
```

---

## 2. 冒烟 86 项 × 三档（官方 QA 包实跑）

| 运行 | `[RES]` | 断言 | 截图 | 退出码 | 退出期告警 |
| --- | --- | --- | --- | --- | --- |
| 1280×720 | `requested=1280x720 actual=1280x720 screen=2560x1440` | **86 PASS / 0 FAIL** | 70 张，1280×720 | **0** | 55 ObjectDB / 4 resources |
| 1920×1080 | `requested=1920x1080 actual=1920x1080 screen=2560x1440` | **86 PASS / 0 FAIL** | 70 张，1920×1080 | **0** | 未出现 |
| 2560×1440 | `requested=2560x1440 actual=2560x1440 screen=2560x1440` | **86 PASS / 0 FAIL** | 70 张，2560×1440 | **0** | 21 ObjectDB / 3 resources |

- 运行期无 `SCRIPT ERROR`、无崩溃、无卡死；三次均 `[SMOKE] ALL PASS`、`failures=0`。
- 日志：[smoke-720.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/smoke-720.log)、[smoke-1080.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/smoke-1080.log)、[smoke-1440.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/smoke-1440.log)。

### 2.1 构建侧证据核对

| 文件 | PASS | 截图 | `flushing queries` |
| --- | --- | --- | --- |
| `smoke_r4_720p.log` | 85（1 行行首被截断为 `PASS]`，实为 86） | 70 | **4** |
| `smoke_r4_1080p.log` | 86 | 70 | **2** |
| `smoke_r4_1440p.log` | 86 | 70 | **0** |

---

## 3. BH 缺陷逐项复验

| 缺陷 | 断言（三档均 PASS） | 源码核对 |
| --- | --- | --- |
| BH-001 提示 | `bh001_poi_prompt_locked_no_e`：任务中 `_prompt` 非空、不含 `[E]`、含 `prompt.mission_locked`；`bh001_poi_service_blocked`：按 E 后 `shop_panel` 不可见；`bh001_poi_prompt_restored`：`abandon()` 后以 `[E]` 开头 | `hud.gd:702-707`：`missions.has_active()` 时统一改为“任务中不可用 进入 XX”，交互仍由 `_on_interact()` 拦截 |
| BH-002 v1 旧档 | `bh002_v1_no_autostart`：active 为空、`auto_started=true`、`migration_resume_mission=main_01`、`migration_spawn_poi=poi.garage`；`bh002_v1_spawn_at_giver`：重载后无活动任务且距修车厂 <400 px；`bh002_v1_resume_hint`：objective 为“前往{poi}接取任务…”且 marker 激活 | `core/game.gd:682-727` 一律不自动开主线；`mission_manager.gd:99-110` 生成提示与 marker；`begin()` 清空提示。`main_index=0` + completed 为空 → `available_for("poi.garage")` 必含 `main_01`，任务可接取（静态核对） |
| BH-004 随机事件失败 | `bh004_ambient_fail_objective_clear`：`current_objective()==""` 且 `marker.active=false`；`bh004_ambient_fail_no_return_result`：`result_sub` 不含 `mission.return_giver` | `mission_manager.gd:169` 无发布点/检查点时返回空；`hud.gd:1012` 无发布点不追加返回行 |
| BH-012 淡入计时 | `bh012_timer_paused_during_fade`：0.35 s 内 `_time_left` 变化 <0.05；`bh012_timer_resumes_after_fade`：0.85 s 后继续减少 | `hud.is_fading()` + `mission_manager._process()` 早退；`game.gd:146/181/196`、`mission_manager.gd:951` 在读档、喷漆、进出门调用 `flash_fade` |
| BH-013 摘要语言 | `bh013_summary_key_only`：新档 `mission_title_key=mission.m02.title` 且 `mission_title==""`；`bh013_legacy_summary_retranslated`：旧 `{mission_title:"第一单"}` 在 en 下为 “First Job”、zh 下为“第一单” | `collect_save_data()` 只写 key；`loc.save_mission_title()` 优先 key，旧档用 `_find_key_by_text()` 反查 |

**说明**：以上为官方冒烟脚本内的**状态断言**（直接构造任务/存档/淡入状态），不是真人操作；BH-001 的“失败后恢复”与 BH-012 的喷漆/进出门实际过场，由同一 `has_active()` / `is_fading()` 分支保证，已做代码路径核对。

---

## 4. r3 修复回归

| 项 | 三档结果 |
| --- | --- |
| 任务点可达性 | `[AUDIT] checked=63 fails=0 poi_fails=0`（15 POI + 48 个带坐标步骤；`data/city.json` pois=15，`missions.json` 15 任务/59 步骤，其余 11 步无坐标按规则 SKIP） |
| POI 标记可行走 | `poi_fails=0`；运行期 `[CITY] poi_marker_relocated from=(4144,7565) to=(4144,6995)`，说明兜底重定位生效且最终点位可达 |
| 交通永久堵死 | 720p `sampled=67 stuck_alive=0 clusters=0 recovered=41 recycled=13 breaks=6`；1080p `59/0/0`；1440p `56/0/0` |
| 行人脱困 | 720p `peds=4 moved_ok=4 max_reversals=6`；1080p 4/4、rev=4；1440p 4/4、rev=6 |
| 室内/车辆/M04 | `[INDOOR] … idx=true cells=true shot=true wall=true`、`[VEH-SAVE]` 4/4 `pos_d=0.0`、`[M04-WB] … ammo=60->96` 全部保持 |

- 交通仍存在 12~22 s 的可恢复排队（`gridlock_break` / `recover` / `recycle_stuck`），与 r4 报告“可恢复等待，非永久堵死”一致。

---

## 5. 新问题

### P2-01 `area_set_shape_disabled … flushing queries` 未根治（QA-1402 回归）

- **现象**：`ERROR: Can't change this state while flushing queries … at: area_set_shape_disabled (godot_physics_server_2d.cpp:354)`。
- **频率（本轮实测）**：

| 场景 | 720p | 1080p | 1440p |
| --- | --- | --- | --- |
| 全量冒烟（本机） | 2 | 0 | 2 |
| 全量冒烟（构建日志） | 4 | 2 | 0 |
| M03 live ×10（本机） | — | — | **run1=2、run2=4，其余 8 轮 0**（2/10 命中） |

- **影响**：三档 86/86 全 PASS、退出码 0、M03 `waves=3 spawn=9 peak=6`，未见玩法异常；但这是物理查询期间改动 Area2D 形状的引擎错误，与 QA-1402 同签名，说明 r2 的“延迟清理”只覆盖了部分路径。
- **根因方向（静态）**：`scripts/combat/pickup.gd:94` 在 `body_entered` 回调内直接 `queue_free()`（Pickup 为 Area2D）；`scripts/actors/vehicle.gd:378` 销毁时同样直接释放带 Area2D `hit_area` 的车辆。物理 flush 中移除 Area2D 形状即触发该错误。建议改为 `set_deferred("monitoring", false)` + `call_deferred("queue_free")`，并在全量冒烟（不只 stress）统计 `area_set_shape_disabled`。
- **门禁缺口**：构建侧 `m03_stress_10x.sh` 只检查 stress 日志，REPORT 据此宣称“零告警”，但全量冒烟日志本身有 4/2/0 次，报告与证据不一致。

### P3-01 `retreat` 非确定值（2 或 3）

- 10 连跑：`retreat=2` 出现 3 次（run1/2/6），其余为 3；`waves=3 spawn=9 peak=6` 恒定，断言 `retreat<=3` 均 PASS。
- 建议文档写“溢出时撤退最老敌人，retreat ≤ 3”，不要把 3 当固定值。

### P3-02 证据与文案口径

- `smoke_r4_720p.log` 有 1 行行首被截断（`PASS] bh002_v1_resume_hint`），按 `^[PASS]` 统计为 85，需按宽松匹配或修复日志并发写。
- BH-001 英文提示为 `Unavailable during mission  Enter Gun Shop`，语义可读但缺连接词/标点，建议改为 `Unavailable during mission — Enter …`。
- 构建侧 `evidence/` 的 P4/P5 仍使用首包 `baseline_*` / `final_*` 诊断日志，未标注为 r4 复跑；交付目录也没有独立 `qa-report/`，建议下轮统一版本口径。

---

## 6. 1440p 退出告警与存档

- 720p：55 ObjectDB 泄漏 + 4 资源；1080p：未出现；1440p：21 + 3。均在退出期，运行期正常。
- 三档退出码 0；1440p `qa_save_0/1/2.json` 为 v2，按 `_canonical + sha256` 重算 **校验和全部通过**；`qa_save_3.json` 是冒烟“损坏槽”用例故意写入的坏档（`.bak` 同理），符合预期。
- 结论：不影响存档写入与退出码。

---

## 7. 测试隔离与平台记录

| 项 | 结果 |
| --- | --- |
| 正式包 `--smoke` / `--qa-input` | 均输出 `test mode disabled in release`，**exit 2**；无 `qa_runs/`、无存档、无 settings（仅引擎 shader_cache/logs） |
| QA 包运行 | QA 存档全部在 `BLACKTIDE_QA_ROOT/save/qa_save_*`；`XDG_DATA_HOME` 用户目录只有 `logs/godot.log` |
| 正式包正常启动 | `--quit-after 45` 进入世界并正常退出，**exit 0**，无 SCRIPT ERROR |
| 进程/临时目录 | 无残留游戏进程；`/tmp/bt4` 已清理；工作区仅 `qa-v0.1.5-r4/` |
| 本轮未复跑 | 完整哨兵（4 槽 + `.bak` + settings 的 SHA/mtime 前后比对）与 `--qa-input` ×2 属 r2 已验证项，r3/r4 未改隔离代码，本轮以门禁 + 目录隔离核对为准 |

| 平台项 | 构建侧记录 | 本次核对 | 结论 |
| --- | --- | --- | --- |
| Linux 三档 | 86/86 | 实跑 86/86 ×3 | **准确** |
| Windows 实机 | BLOCKED | `Blacktide.exe` 有效 PE（109,140,992 B）+ 同源 pck（含索引），无 Windows 实机 | **准确，未误报** |
| GPU | BLOCKED | 仅 llvmpipe | **准确** |
| 音频 | BLOCKED | ALSA `ERR_CANT_OPEN` → dummy | **准确** |
| 人工手测 | BLOCKED | 无真人操作；BH 断言为脚本状态注入 | **准确，未误报** |

---

## 8. 其他核对

| 项 | 结果 |
| --- | --- |
| 室内索引 | Linux / Windows / QA 三个 pck 均含 `interior_tileset.index.txt`，与源码索引**逐字节一致**（[pkg-index.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/pkg-index.txt)） |
| i18n | 中英各 **751** 键，集合一致；新增 `prompt.mission_locked`、`mission.resume_hint/resume_title/resume_marker` |
| 4 车 / 室内 / M04 | 与 r2 一致，全部 PASS（见第 3、4 节） |
| 源码改动面 | 相对 r2：`data/city.json`（POI 坐标）、`traffic_car/pedestrian/spawner`（r3 脱困）、`hud/mission_manager/loc/core game/game`（BH 修复）、`smoke_runner` 与文档；无新增美术资源 |

---

## 9. 问题清单

| 级别 | 编号 | 摘要 | 建议 |
| --- | --- | --- | --- |
| **P2** | P2-01 | `area_set_shape_disabled … flushing queries` 仍偶发（全量冒烟 0~4 次、stress 2/10），QA-1402 未根治 | Pickup/Vehicle 的 Area2D 释放改 `call_deferred`，全量冒烟也统计该错误 |
| P3 | P3-01 | `retreat` 为 2 或 3，非固定 3 | 文档改为 `retreat ≤ 3` |
| P3 | P3-02 | 720p 证据日志行首截断、英文锁定提示缺连接词、qa-report 路径口径 | 日志按 run 截断、文案微调、文档同步 |

> 未发现新 P0/P1；5 个 BH 缺陷（BH-001/002/004/012/013）全部通过。

---

## 10. 验收判定

- 三档官方 QA 包 **86/86 PASS**，5 个 BH 修复全部验证通过，r3 交通/行人/任务点回归无退化，测试隔离与正式包门禁正常。
- **判定：通过（PASS）。** P2-01 为已知物理告警未根治项，不影响本版断言与可玩性，建议列入下一轮修复并补门禁；P3 两项为文档/证据口径问题。
- Windows 实机、GPU、音频、人工手测仍为 **BLOCKED**，不得宣称通过。

---

## 11. 证据索引

| 文件 | 说明 |
| --- | --- |
| [smoke-720.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/smoke-720.log) / [smoke-1080.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/smoke-1080.log) / [smoke-1440.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/smoke-1440.log) | 官方 QA 包三档完整 stdout |
| [stress/summary.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/stress/summary.log) + `run-1..10.log` | 1440p M03 live ×10 与 `area_set_shape_disabled` 计数 |
| [build-logs-summary.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/build-logs-summary.txt) | 构建日志与本机日志 PASS/截图/告警对照 |
| [gate-smoke.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/gate-smoke.log) / [gate-qain.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/gate-qain.log) / [normal-start.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/normal-start.log) | 正式包门禁与正常启动 |
| [pkg-index.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/pkg-index.txt) | 三个 pck 内嵌室内索引核对 |
| [shots/](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r4/evidence/shots) | 720p/1440p 室内与 M03 第三波截图 |

---

**报告绝对路径**

- 工作区：`/workspace/qian-rvip9x2v/qa-v0.1.5-r4/Blacktide-v0.1.5-r4-回归测试报告.md`
- 共享盘：`/trae/shared/agv2_82b26573db4220b51b37362a21481d2a16e17866/game-build-v0.1.5-r4/qa-report/Blacktide-v0.1.5-r4-回归测试报告.md`
