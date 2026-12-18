# 《黑潮市 / Blacktide》v0.1.5 r5 回归复验报告

- 测试对象：Blacktide v0.1.5 r5（Linux 正式包 / Windows 包 / **官方 QA 包** / 源码）
- 构建位置：`/trae/shared/agv2_82b26573db4220b51b37362a21481d2a16e17866/game-build-v0.1.5-r5/`
- 测试日期：2026-12-18
- 测试方式：官方 `Blacktide-QA.x86_64` 实跑三档 92 项冒烟（含复跑）、1440p M03 live ×5、正式包门禁与启动、源码/数据/审计表核对
- 判定基线：`REPORT-v0.1.5-r5.md`、`audit_r5_props.log`、`audit_r5_targets.md`、r4 遗留 P2-01/P3
- 证据目录：本报告同目录 [evidence/](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence)
- **只测不改**：未修改共享构建、源码、`data/`、用户存档或工作区代码

---

## 0. 结论摘要

| 项目 | 结论 |
| --- | --- |
| 车辆朝向 12×8 | **通过**：`vehicle_heading_all_types` 三档全 PASS，车头与速度夹角 <1°、车门侧向点积 <0.02；旧竖版贴图 `0°`、kit 新图 `-90°`；`vehicle_visual_align` 16 方向连续无跳变 |
| 路面净空 | **通过**：`total=503 road_bad=0 road_near=0 container=7 overlap=0`；7 个集装箱全在 warehouse/construction 堆场；红绿灯在人行道转角；POI 出入口最小净空 114 px |
| 任务目标 | **通过**：15 任务/随机事件、59 阶段、48 个地点目标；`checked=63 fails=0 poi_fails=0`；道具遮挡 0 |
| 冒烟 92 项 × 三档 | **未复现“三档 92/92”**：720p **92/92**、1440p 复跑 **92/92**；但 1080p **两次均 91/92**、1440p 首跑 **90/92**，对应 exit 1 |
| BH-001/002/012/013 回归 | **全部通过**（三档，含失败运行） |
| **P2-01 `area_set_shape_disabled`** | **仍存在**：5 次全量冒烟中 4 次出现（2/2/0/4/2 次）；1440p M03 live 5 连跑 1 次出现 2 条 |
| **新问题** | **P1：1 个**（1080p 两车互堵兜底缺失，2/2 复现）；**P2：2 个**（P2-01 未根治、1440p 冒烟用例被残留通缉干扰）；**P3：3 个**（随机事件失败文案、英文锁定提示、retreat 仍非固定） |
| 1440p ObjectDB | 不影响存档/退出码（详见第 6 节） |
| Windows / GPU / 音频 / 人工 | **BLOCKED**，构建侧未误报为通过 |
| 验收判定 | **不通过（FAIL）**：车/道具/任务点修复通过，但“92 项 × 三档 + exit 0”不成立，且存在交通互堵 P1 与物理告警未根治 |

---

## 1. 环境与方法

| 项目 | 值 |
| --- | --- |
| 系统 | Linux x86_64 云沙箱，5 核 / 8 GB |
| 显示 | 自建 **Xvnc :98，2560×1440** + xfwm4 |
| 渲染 | Mesa 25.0.7 llvmpipe（Compatibility），无 GPU |
| 音频 | ALSA 无设备，dummy |
| 引擎 | Godot 4.7.2 stable |
| 测试包 | 官方 `Blacktide-QA.x86_64` / `Blacktide-QA.pck`（4469308 B） |

`SHA256SUMS.txt` 五个 zip **全部 OK**。正式包与 QA 包 pck 体积差 32 B，三个包均内嵌 `interior_tileset.index.txt`（逐字节一致）。

```bash
cd /tmp/bt5/qa
DISPLAY=:98 XDG_DATA_HOME=/tmp/bt5/userdata/s720 \
BLACKTIDE_QA_ROOT=/tmp/bt5/runs/smoke-720 SMOKE_SIZE=1280x720 \
./Blacktide-QA.x86_64 -- --smoke
```

---

## 2. 冒烟 92 项 × 三档（含复跑）

| 运行 | `[RES]` | 断言 | 截图 | 退出码 | `area_set_shape_disabled` | 交通 |
| --- | --- | --- | --- | --- | --- | --- |
| 720p | 1280×720 | **92 / 92** | 73 | 0 | 2 | `stuck_alive=0 clusters=0` |
| 1080p | 1920×1080 | **91 / 92** | 73 | **1** | 2 | **`stuck_alive=2`** |
| 1080p 复跑 | 1920×1080 | **91 / 92** | 73 | **1** | 0 | **`stuck_alive=1`** |
| 1440p | 2560×1440 | **90 / 92** | 73 | **1** | 4 | `stuck_alive=0` |
| 1440p 复跑 | 2560×1440 | **92 / 92** | 73 | 0 | 2 | `stuck_alive=0` |

三档均 `actual == requested`、每档 **73 张**截图（新增 70 车辆 8 向、71 码头路面、72 construction 堆场）。

失败项：

```text
1080p / 1080p 复跑：[FAIL] traffic_no_permanent_gridlock
1440p 首跑：[FAIL] mission_checkpoint_retry / [FAIL] mission_death_no_hospital
```

- 构建侧证据：`smoke_r5_720p/1080p/1440p.log` 均 92 PASS、73 截图、`stuck=0`；`flushing queries` 分别为 **0 / 0 / 2**。
- 日志无行首截断（r4 的 P3 日志问题已消除）。
- 日志：[smoke-720.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/smoke-720.log)、[smoke-1080.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/smoke-1080.log)、[smoke-1080b.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/smoke-1080b.log)、[smoke-1440.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/smoke-1440.log)、[smoke-1440b.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/smoke-1440b.log)。

---

## 3. 车辆朝向

| 项 | 结果 |
| --- | --- |
| 12 车型 × 8 方向 | 三档全 PASS；`ambulance/bus/gang/police/sedan/sedan2/sports/suv/taxi/tow/truck/van` |
| 车头 = 速度前方 | `sprite_nose_direction()` 与 `Vector2.UP.rotated(rotation)` 夹角 <1°（0/45/…/315°） |
| 车门侧向 | `door_side_direction · 车头` <0.02 |
| 连续旋转 | `vehicle_visual_align` 16 方向（22.5° 步进）无跳变、无双重旋转 |
| 新图/旧图 | 12 车型 `sprite_rotation_deg=-90`；legacy（suv/van/gang）`legacy_rotation_deg=0`，`vehicle_legacy_upright` PASS |
| 视觉证据 | [70_vehicle_heading_8dir.png](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/shots/70_vehicle_heading_8dir.png)（12 车环绕、车头沿径向朝外） |

源码核对：`visual_root.rotation` 固定 0，`resolve_visual()` 新图 `-90°`、旧图 `0°`，无 `_snap_dir` 残留。

---

## 4. 路面净空与任务目标

### 4.1 道具审计（构建侧 `audit_r5_props.log`）

```text
[PROP-AUDIT] total=503 road_bad=0 road_near=0 kinds={  } container=7 overlap=0
```

- 15 个 POI：`walk=true`，最近 blocking 道具 114~5729 px，全部 ≥24 px。
- 7 个集装箱：warehouse 南侧堆场 4 个（y=5564）、construction 堆场 3 个（y=6652）；不在道路/停车位/水域/建筑内，间距 >120 px。
- 红绿灯位于路口外 `±(road_width/2+1.5)*32 = ±128 px` 的人行道转角（[71_props_road_clear_pier.png](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/shots/71_props_road_clear_pier.png)、[72_props_yard_construction.png](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/shots/72_props_yard_construction.png)）。
- 自动断言 `props_no_blocking_on_road`、`props_poi_entrances_clear`、`props_containers_in_yards` 三档全 PASS。

> 观察：审计行 `kinds={  }` 为空（分类统计未输出），不影响结论，属日志可读性小瑕疵。

### 4.2 任务目标

- `audit_r5_targets.md`：15 任务/随机事件、**59 阶段**、**48 个地点目标**，逐项 `walk=true`、无水域/建筑阻挡、`propGap` 最小 96 px。
- 运行时 `[AUDIT] checked=63 fails=0 poi_fails=0`（15 POI + 48 坐标目标），三档一致。
- `missions_targets_clear_of_props` PASS（要求 checked≥40，实际 48）。

---

## 5. 新问题

### P1-01 1080p 两车互堵：集群兜底不覆盖 2 车

- 1080p 两次运行均 `[FAIL] traffic_no_permanent_gridlock`：

```text
[AUDIT-TRAFFIC-STUCK] type=sedan pos=(1466,6169) disp=23 span=21.6 speed=0 qwait=true nop=0.0 rec=0 target=(1456,5776)
[AUDIT-TRAFFIC-STUCK] type=taxi  pos=(1470,6003) disp=23 span=21.6 speed=0 qwait=true nop=0.1 rec=0 target=(1392,6864)
[AUDIT-TRAFFIC] max=16 sampled=61 stuck_alive=2 clusters=0
（复跑）taxi pos=(2549,6079) disp=19 span=21.6 rec=1 → stuck_alive=1
```

- 判定阈值：跨度 ≥18 s 且位移 <25 px 即“永久堵死”；两轮均为 21.6 s。
- 根因（静态）：`traffic_car.gd:257` 在 `_queue_wait=true` 时**不累计** `_no_progress_t`，故排队车永不触发单车脱困；`spawner.gd:197` 的集群兜底要求同一区域 **≥3 辆**同时不动。两车对向/互等时两条兜底都不生效，只能靠 22 s 的 `recycle_stuck` 才回收（测试窗口内仍计为 stuck）。
- 影响：1080p 两轮 2/2 复现，直接导致 92/92 与 exit 0 不成立；720p、1440p 本轮未复现（`stuck=0`），属条件相关/间歇性。
- 建议：`_queue_wait` 超过 N 秒也计入无进展；集群兜底阈值降到 2 辆或对“对向互等”单独判定。

### P2-01 `area_set_shape_disabled … flushing queries` 仍未根治

| 场景 | 次数 |
| --- | --- |
| 全量冒烟 720 / 1080 / 1080复 / 1440 / 1440复 | **2 / 2 / 0 / 4 / 2** |
| 1440p M03 live ×5 | run1~4 = 0，**run5 = 2** |
| 构建侧 720 / 1080 / 1440 | 0 / 0 / 2 |

- 与 r4 同签名（`area_set_shape_disabled`，物理 flush 期间改动 Area2D 形状），所有 92 项仍能通过，未见玩法异常。
- 根因方向未变：`pickup.gd:94` 在 `body_entered` 内直接 `queue_free()`、`vehicle.gd:378` 直接释放带 `hit_area` 的车辆。r5 未改动这两处。
- 建议：改 `set_deferred("monitoring", false)` + `call_deferred("queue_free")`，并把全量冒烟也纳入该错误计数门禁。

### P2-02 1440p 冒烟用例被残留通缉干扰（用例脆弱）

- 1440p 首跑在 `mission_checkpoint_retry` 前出现 `[ARREST] wanted=2 … pos=(1968,5581)`（安全屋），玩家被捕 → `retry_last_checkpoint()` 因 `Game.arresting` 返回 false，随后的 `mission_death_no_hospital` 也失败。
- 1440p 复跑同环境 **92/92**，说明非玩法回归，而是用例前置状态未清理（通缉/警察/等待窗口）在低帧率下暴露。
- 建议：用例进入检查点段前 `Game.set_wanted(0)` 并等待警察清场；或对 `retry` 前状态加断言。

### P3 清单

1. **随机事件失败文案**：`hud.gd:1022` 在无发布点时仍追加 `mission.retry_none`（“没有可用检查点，请回任务发布点重新接取”），随机事件没有发布点，文案自相矛盾；`bh004_ambient_fail_no_return_result` 只校验了 `mission.return_giver` 行，未覆盖该句。
2. **英文锁定提示**：仍为 `Unavailable during mission  Enter Gun Shop`，缺连接词/标点。
3. **retreat**：5 次 1440p M03 live 为 3/3/3/3/**2**，仍非固定 3；建议文档写 `retreat ≤ 3`。
4. 已修复：r4 的日志行首截断在 r5 三个证据日志中未再出现。

---

## 6. ObjectDB、隔离与平台

| 项 | 结果 |
| --- | --- |
| 退出期告警 | 720p 19 泄漏/3 资源；1440p 复跑等有零星泄漏；均退出码 0，运行期正常 |
| 存档 | 1440p `qa_save_0/1/2` v2 校验和有效；`qa_save_3` 为冒烟故意损坏槽 |
| 正式包门禁 | `--smoke` / `--qa-input` 均 exit 2，零游戏写入（仅引擎 shader_cache/logs） |
| 正式包启动 | `--quit-after 45` 正常进入世界并退出，exit 0，无 SCRIPT ERROR |
| 隔离 | QA 存档全在 `BLACKTIDE_QA_ROOT/save/`；用户目录仅 `logs/godot.log`；无残留进程 |
| Windows 实机 | `Blacktide.exe` 有效 PE（109,140,992 B）+ 同源 pck，未运行 → **BLOCKED 准确** |
| GPU / 音频 / 人工 | 仅 llvmpipe、dummy 音频、无真人操作 → **BLOCKED 准确，未误报** |

---

## 7. 验收判定

- **修复项本身通过**：车辆 12×8 朝向、旧图回退、路面净空（0 blocking）、7 集装箱入堆场、红绿灯转角、59 阶段/48 目标可达、BH-001/002/012/013 回归全部 PASS。
- **但发布门禁不通过**：
  1. 1080p **2/2** 出现两车互堵，`traffic_no_permanent_gridlock` 失败、exit 1；1440p 首跑因残留通缉导致 2 项任务用例失败；“92 项 × 三档、exit 0”无法复现。
  2. P2-01 物理告警仍在 5 次全量冒烟中出现 4 次、5 次 stress 中 1 次。
- **判定：不通过（FAIL）**，建议下一轮优先修 P1-01（两车互堵兜底）与 P2-01（Area2D 延迟释放），并清理用例前置状态；P3 文案与 retreat 文档同轮处理。

---

## 8. 证据索引

| 文件 | 说明 |
| --- | --- |
| [smoke-720.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/smoke-720.log) / [smoke-1080.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/smoke-1080.log) / [smoke-1080b.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/smoke-1080b.log) / [smoke-1440.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/smoke-1440.log) / [smoke-1440b.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/smoke-1440b.log) | 三档 + 两次复跑完整 stdout |
| [stress/summary.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/stress/summary.log) + `run-1..5.log` | 1440p M03 live ×5（retreat 与 flushing 计数） |
| [audit_r5_props.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/audit_r5_props.log) / [audit_r5_targets.md](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/audit_r5_targets.md) | 道具净空与 59 阶段目标审计 |
| [gate-smoke.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/gate-smoke.log) / [gate-qain.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/gate-qain.log) / [normal-start.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/normal-start.log) | 正式包门禁与启动 |
| [shots/](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r5/evidence/shots) | 车辆 8 向、码头路面、construction 堆场截图 |

---

**报告绝对路径**

- 工作区：`/workspace/qian-rvip9x2v/qa-v0.1.5-r5/Blacktide-v0.1.5-r5-回归测试报告.md`
- 共享盘：`/trae/shared/agv2_82b26573db4220b51b37362a21481d2a16e17866/game-build-v0.1.5-r5/qa-report/Blacktide-v0.1.5-r5-回归测试报告.md`
