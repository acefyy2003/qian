# 《黑潮市 / Blacktide》v0.1.5 r2 修复复验报告

- 测试对象：Blacktide v0.1.5 r2（Linux x86_64 正式包 / Windows 包 / 源码 / 三档截图）
- 构建位置：`/trae/shared/agv2_b18475381e57759c2268a2ad9f59e3e2d69fff07/game-build-v0.1.5-r2/`
- 测试日期：2026-12-18
- 测试方式：**正式 pck + 官方 4.7.2 调试模板引擎**实跑三档冒烟、1440p M03 live ×10、`--qa-input` ×2、失败退出码自检、正式包门禁、kill -9 与哨兵、源码/数据/存档校验
- 判定基线：`REPORT-v0.1.5-r2.md`、`README.md`、`qa-report/*.md`、`logs/*`、v0.1.5 首包回归报告（P1-01 / P2-01 / P3-01 / P3-02）
- 证据目录：本报告同目录 [evidence/](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence)
- **只测不改**：未修改共享构建、源码、`data/`、用户存档或工作区代码；Git 分支 `trae/agent-811a4f1f68209491` 无代码改动

---

## 0. 结论摘要

| 项目 | 结论 |
| --- | --- |
| **P1 室内索引** | **已修复**：Linux / Windows pck 均内嵌 `interior_tileset.index.txt`（3035 B、161 行，逐字节命中）；三档冒烟 **70/70**；`[INDOOR] … idx=true cells=true shot=true wall=true`；实包截图可见地板/墙/门/家具 |
| **P2 退出码** | **已修复**：`SMOKE_FORCE_FAIL=1` 实测 `[FAIL] smoke_force_fail_gate`、**exit=1**；正常三档 70/70 **exit=0** |
| **P3 断言补齐** | **已生效**：M04 `ammo=60->96`（+36，带上限）；`[VEH-SAVE]` van/SUV/帮派/拖车 4/4 `ok=true pos_d=0.0` |
| 三档实包冒烟 | **70/70 PASS × 三档**，`actual == requested`，每档 **70 张**截图，退出码均 0 |
| QA-1402 | **通过**：1440p M03 live **10/10**，零 `area_set_shape_disabled`，`waves=3 spawn=9 peak=6 retreat=3` |
| 测试隔离 | **通过**：正式包拒绝测试参数（exit 2、零游戏写入）；`--qa-input`×2 全 PASS；kill -9 后用户 4 槽 + `.bak` + settings + sentinel 的 size/mtime/SHA256 完全一致 |
| 回归风险 | **低**：r2 源码仅 8 个文件与首包不同，`data/`、i18n、美术资源**无改动**；i18n 仍 747 键 |
| 1440p ObjectDB | **不影响**：本轮 720p/1080p 退出期 47 泄漏/4 资源，1440p 本轮未出现；三档均 exit 0，存档 v2 校验和有效 |
| 新问题 | **P0/P1/P2：无**；**P3：2 个**（r2 证据日志混入修复前 69/70 旧运行；人工清单/平台证据仍引用首包名称与路径） |
| 验收判定 | **通过（PASS）**，可交付；建议下一轮顺手清理证据日志与文档版本口径 |

---

## 1. 环境与方法

| 项目 | 值 |
| --- | --- |
| 系统 | Linux x86_64 云沙箱，5 核 / 8 GB |
| 显示 | 自建 **Xvnc :98，2560×1440** + xfwm4 |
| 渲染 | Mesa 25.0.7 llvmpipe（OpenGL 4.5 Core / Compatibility），**无 GPU** |
| 音频 | ALSA 无设备，回退 dummy；**不可听测** |
| 引擎 | Godot 4.7.2 stable（`ed1daf0bf`） |
| 隔离 | 每次实跑独立 `XDG_DATA_HOME` 与独立 `BLACKTIDE_QA_ROOT` |

### 1.1 实包测试方法（与首包一致）

正式包**故意拒绝** `--smoke`/`--qa-input`，所以 QA 断言无法直接在正式二进制上跑。本轮沿用首包复验方式：

1. 官方同版本 `linux_debug.x86_64` 导出模板重命名为 `Blacktide.x86_64`；
2. 与**r2 正式包 pck 原样配对**（`Blacktide.pck` 19782344 B，1:1 拷贝）；
3. 断言、数据、资源全部来自正式 pck，仅引擎二进制用于打开 QA 开关；
4. 正式二进制另做门禁、正常启动、哨兵与截图核对。

```bash
cd /tmp/bt115r2/engine
DISPLAY=:98 XDG_DATA_HOME=/tmp/bt115r2/userdata/smoke720 \
BLACKTIDE_QA_ROOT=/tmp/bt115r2/qa-runs/smoke-720 BLACKTIDE_RUN_ID=r2-smoke-720 \
SMOKE_SIZE=1280x720 stdbuf -oL -eL ./Blacktide.x86_64 -- --smoke
```

### 1.2 校验

`SHA256SUMS.txt` 四个 zip **全部 OK**：

```text
d95cfbf5…166c9d  Blacktide-linux-x86_64-v0.1.5-r2.zip
44eca69d…e1fcb0  Blacktide-screenshots-v0.1.5-r2.zip
0f9a01fb…97eabb  Blacktide-source-v0.1.5-r2.zip
9fdbd478…66fb2dc Blacktide-windows-x86_64-v0.1.5-r2.zip
```

---

## 2. P1 室内索引：已修复

### 2.1 包内证据

| 包 | pck 大小 | `interior_tileset.index.txt` 命中 | 索引内容 |
| --- | --- | --- | --- |
| Linux | 19,782,344 B | 2 | **逐字节命中**（3035 B / 161 行） |
| Windows | 19,782,344 B | 2 | 同上 |

- 源码索引 `assets/art/kit/tiles/interior_tileset.index.txt`（3035 B、161 行）在整个 pck 中 `in` 判定为 **True**，`(3,0) floor_wood_b`、`(12,1) wall_wainscot_n` 等行均可定位。
- `export_presets.cfg` 四个预设（Linux / Windows / Linux QA / Web）均为 `include_filter="*.json,*.txt"`。
- 证据：[pkg-index.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/pkg-index.txt)、[export_presets.cfg](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/export_presets.cfg)。

### 2.2 实包运行断言

三档均为：

```text
[INDOOR] in=true cam=true map=true wall=true bed=true saved=true load=true out=true state=true idx=true cells=true shot=true
[PASS] indoor_safehouse_sample
```

- `idx=true`：运行期 `FileAccess.file_exists("res://assets/art/kit/tiles/interior_tileset.index.txt")` 为真；
- `cells=true`：地板 `get_used_cells() ≥ 96`、道具 `≥ 20`；
- `shot=true`：中央 60% 区域采样非全黑；
- `wall=true`：室内向左移动被墙体阻挡；相机、室内小地图、床存档、读档回室内、出门恢复均通过。
- 运行期**无**“室内 tileset 索引缺失”警告（首包三档均出现）。
- 截图：[720p 实包室内](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/shots/pck-720p-64_indoor_enter.png)、[1440p 实包室内](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/shots/pck-1440p-64_indoor_enter.png)、[官方 r2 截图](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/shots/official-r2-720p-64_indoor_enter.png)。

### 2.3 19 格内置回退

- `Interior._fallback_tiles()` 共 **19** 条，覆盖 `interior_style.json` 用到的全部 13 个墙/地板/门/贴花 tile 与 7 个家具（bed/table/chair/sofa/fridge/lockers/shelf），交叉核对 **无缺失**。
- `_load_index()` 在“文件不存在 / 打开失败 / 解析为空”三种情况均落回内置表并 `push_warning`。
- **限制说明**：实包索引已存在，运行时走正式索引，回退分支未被实包触发；本环境无 Godot 编辑器/`--path` 支持，无法构造“缺索引”包实跑。该项为**源码静态核对 + 代码路径审查**，未做运行期触发验证。

---

## 3. P2 冒烟失败退出码：已修复

| 场景 | 命令 | 输出 | 退出码 |
| --- | --- | --- | --- |
| 强制失败 | `SMOKE_FORCE_FAIL=1 … --smoke` | `[FAIL] smoke_force_fail_gate` | **1** |
| 正常 720p | `--smoke` | 70/70，`[SMOKE] ALL PASS` | 0 |
| 正常 1080p | `--smoke` | 70/70 | 0 |
| 正常 1440p | `--smoke` | 70/70 | 0 |

- 代码：`smoke_runner.gd` 在 `SMOKE_FORCE_FAIL=1` 时立即 `quit(1)`；`_finish()` 改为 `quit(0 if _fails.is_empty() else 1)`。
- 证据：[forcefail.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/forcefail.log)。

---

## 4. P3 断言补齐：已生效

### 4.1 M04 白盒备弹

```text
[M04-WB] debug=true hidden=true steps=6 waves=2 spawn=8 peak=6 cp=true stars=true money=true armor=true ammo=60->96 done=true m05=true
[PASS] m04_whitebox
```

- 备弹 `60 → 96`（+36，且按 `reserve_max=300` 封顶）；奖励 $1,600、护甲 60、+2 星、`main_index` 不变、M05 未解锁均保持。

### 4.2 4 车逐车存读档

三档均 4/4：

```text
[VEH-SAVE] id=van  ok=true type=van  pos_d=0.0
[VEH-SAVE] id=suv  ok=true type=suv  pos_d=0.0
[VEH-SAVE] id=gang ok=true type=gang pos_d=0.0
[VEH-SAVE] id=tow  ok=true type=tow  pos_d=0.0
```

- 流程：逐车生成 → 上车 → 保存槽 2 → 读档并重载世界 → 断言车型、位置（<160）、朝向（<0.35 rad）、血量（<1.0）。
- 说明：该用例在同一冒烟内连续 4 次“保存/读档/重载世界”，运行时间较首包增加，但三档均稳定通过。

---

## 5. 三档实包冒烟

| 运行 | `[RES]` | 断言 | 截图 | 退出码 | 退出期告警 |
| --- | --- | --- | --- | --- | --- |
| 1280×720 | `requested=1280x720 actual=1280x720 screen=2560x1440` | **70 PASS / 0 FAIL** | 70 张，全部 1280×720 | **0** | 47 ObjectDB / 4 resources |
| 1920×1080 | `requested=1920x1080 actual=1920x1080 screen=2560x1440` | **70 PASS / 0 FAIL** | 70 张，全部 1920×1080 | **0** | 47 ObjectDB / 4 resources |
| 2560×1440 | `requested=2560x1440 actual=2560x1440 screen=2560x1440` | **70 PASS / 0 FAIL** | 70 张，全部 2560×1440 | **0** | 本轮未出现 |

- 运行期无 `SCRIPT ERROR`、无崩溃、无卡死；除 ALSA/V-Sync/ObjectDB 与冒烟故意制造的“损坏存档/缺失贴图”警告外无异常。
- 日志：[smoke-720.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/smoke-720.log)、[smoke-1080.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/smoke-1080.log)、[smoke-1440.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/smoke-1440.log)。

---

## 6. 回归项

### 6.1 QA-1402：1440p M03 live ×10

| 运行 | exit | `area_set_shape_disabled` | 统计 |
| --- | --- | --- | --- |
| 1~10 | 0 | **0 / 10 轮** | `waves=3 spawn=9 peak=6 retreat=3 cp=true step=4 result=PASS` |

- **10/10 PASS**，与首包一致；延时清理逻辑未受 r2 改动影响。
- 证据：[stress/summary.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/stress/summary.log)、`run-1..10.log`。

### 6.2 测试隔离

| 项 | 结果 |
| --- | --- |
| 正式包 `--smoke` | `test mode disabled in release`，**exit 2** |
| 正式包 `--qa-input` | 同上，**exit 2** |
| 门禁后写入 | 无 `qa_runs/`、无 `save_*.json`、无 `settings.json`；仅引擎 `shader_cache/` 与 `logs/godot.log` |
| `--qa-input` ×2 | F1~F10 全 PASS、`failures=0`，`run-1.log`/`run-2.log` 分文件 |
| kill -9 | 出现首个 `qa_save_*` 后 35 s 强杀，exit 137，无残留进程 |
| 哨兵 | 7 个文件 size / mtime / SHA256 **完全一致**，`diff` 空 |
| 用户目录 | 测试后仅 `logs/godot.log`，无 `qa_save_*` |

证据：[gate-smoke.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/gate-smoke.log)、[gate-qain.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/gate-qain.log)、[qa-in-1.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/qa-in-1.log)、[qa-in-2.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/qa-in-2.log)、[sentinel_before.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/sentinel_before.txt)、[sentinel_after.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/sentinel_after.txt)、[sentinel-diff.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/sentinel-diff.txt)、[kill9.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/kill9.log)、[normal-start.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/normal-start.log)。

### 6.3 4 车、M04、i18n

| 项 | 结果 |
| --- | --- |
| 4 车数据 | van/SUV/帮派新图 + legacy、`-90°`、`collision_size[22,*]`；`tow` 96×32、`tow_hook[10,16]`；gang/tow 无 `traffic_weight`，不进普通交通 |
| 四向/碰撞/出口/灯光 | `vehicle_assets_4` PASS（4 车 × 4 向整数、尺寸 22、出口 >18、夜间车灯） |
| M04 白盒 | 6 阶段、2 波×4（spawn 8）、峰值 6、双检查点、+2 星、$1,600/护甲 60/备弹 +36、`main_index` 不变、M05 未解锁 |
| i18n | 中英各 **747** 键，集合一致；`data/i18n/*.json` 与首包**逐字节未变** |

### 6.4 r2 改动面与新问题

- `diff -rq` 首包源码 vs r2 源码：**仅 8 个文件**不同 —`export_presets.cfg`、`scripts/world/interior.gd`、`scripts/game.gd`、`scripts/actors/player.gd`、`scripts/test/smoke_runner.gd`、`README.md`、`CHANGELOG.md`、`docs/qa/v0.1.5/platform-verification.md`。
- `data/`、`assets/`、i18n、任务、车辆、经济数值**无改动**，回归风险集中在室内与相机。
- 相机改动核对：`camera_zoom_override` 仅室内生效，按视口/房间尺寸取 `max(1, min(vp/(room*1.7)))`，出门恢复 `zoom=1`、`override=0`；三档截图房间占比一致、无裁切。
- 未发现新功能缺陷。

---

## 7. 1440p 退出告警与存档

- 720p / 1080p 退出期各 `47 ObjectDB instances leaked` + `4 resources still in use`；**1440p 本轮未出现**（偶发性与首包一致）。
- 三档退出码均 0；1440p `qa_save_0/1/2.json` 均为 v2，按 `_canonical + sha256` 重算 **校验和全部通过**；`qa_save_1` 含 `indoor` 字段。
- 结论：告警不影响存档写入与退出码；属退出清理噪声。

---

## 8. 平台与人工 BLOCKED 核对

| 项 | 构建侧记录 | 本次核对 | 结论 |
| --- | --- | --- | --- |
| Linux 三档 | 通过 | 实包 pck 70/70 ×3 | **准确** |
| Windows 实机 | BLOCKED | `.exe` 有效 PE + 同尺寸 pck（含索引），无 Windows 实机 | **准确，未误报** |
| GPU 性能 | BLOCKED | 仅 llvmpipe | **准确** |
| 音频 25 项 | BLOCKED | ALSA `ERR_CANT_OPEN` → dummy | **准确** |
| 人工手测 | BLOCKED | 无真人主观验收；`--qa-input` 为 scripted | **准确，未误报** |
| 1440p M03 ×10 | PASS | 本机复跑 10/10、零告警 | **准确** |

---

## 9. 问题清单

### P3-01 r2 的 `logs/smoke-720p.log` 混入修复前旧运行

- 该文件含两段 `[SMOKE] begin`：11:58:56 段 **69 PASS + `[FAIL] indoor_safehouse_sample`**，12:06:47 段 **70 PASS**，合计 139 条 `[PASS]`。
- 原因：`Qa.append_log` 对同名 tier 日志采用追加写，同一 QA 根复用时会拼接历史运行。
- 影响：仅证据可读性；最终运行 70/70，功能无问题。建议每次运行截断或在文件名附 `run_id`。

### P3-02 人工清单与部分平台证据仍引用首包

- `qa-report/manual-regression.md` 构建行仍是 `Blacktide-*-v0.1.5.zip`，未改成 r2。
- `platform-verification.md` 的 P4/P5 段仍引用 `game-build-v0.1.5/stress`、`sentinel`；r2 目录没有这两份复跑证据（本轮已由我方独立复跑补齐）。
- 建议下轮出包时同步版本号与证据路径。

### 观察项

- 19 格内置回退实包索引存在，未触发运行期回退；仅完成源码静态核对（覆盖 style 全部 tile/家具，无缺失）。
- 构建侧 `pkg-smoke-720p.log` 的 `screen=1280x1280`（Xvfb 屏幕尺寸非常规），不影响 `actual==requested`。

---

## 10. 验收判定

- **P1、P2、P3 全部修复并经独立复验**；三档实包 70/70、1440p ×10、隔离/哨兵/门禁、4 车、M04、i18n 均通过；未发现新 P0/P1/P2。
- **判定：通过（PASS），可交付。** 仅建议下一轮清理 P3-01/P3-02 的证据与文档口径。
- Windows 实机、GPU、音频、人工手测仍为 **BLOCKED**，不得宣称通过。

---

## 11. 测试后残留

| 项 | 结果 |
| --- | --- |
| 游戏进程 | 无残留（kill -9 后无孤儿进程） |
| 临时/QA 目录 | `/tmp/bt115r2/*` 隔离目录，测试后已删除 |
| 用户目录 | 哨兵 7 文件不变，无 `qa_save_*` / 新增 `qa_runs/` |
| 工作区 | 仅新增 `qa-v0.1.5-r2/`（报告 + evidence），无代码改动 |
| 虚拟屏 | 自建 `:98` 与 xfwm4 已停止 |

---

## 12. 证据索引

| 文件 | 说明 |
| --- | --- |
| [smoke-720.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/smoke-720.log) / [smoke-1080.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/smoke-1080.log) / [smoke-1440.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/smoke-1440.log) | 实包三档完整 stdout |
| [stress/summary.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/stress/summary.log) + `run-1..10.log` | 1440p M03 live ×10 |
| [forcefail.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/forcefail.log) | 失败退出码 1 |
| [gate-smoke.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/gate-smoke.log) / [gate-qain.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/gate-qain.log) | 正式包门禁 exit 2 |
| [qa-in-1.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/qa-in-1.log) / [qa-in-2.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/qa-in-2.log) | 两次 `--qa-input` |
| [sentinel_before.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/sentinel_before.txt) / [sentinel_after.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/sentinel_after.txt) / [sentinel-diff.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/sentinel-diff.txt) | 哨兵清单与空 diff |
| [pkg-index.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/pkg-index.txt) / [export_presets.cfg](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/export_presets.cfg) | pck 内嵌索引与导出过滤 |
| [source-diff.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/source-diff.txt) | r2 与首包源码差异清单 |
| [shots/](computer:///workspace/qian-rvip9x2v/qa-v0.1.5-r2/evidence/shots) | 实包室内截图（720p/1440p）与官方 r2 截图 |

---

**报告绝对路径**

- 工作区：`/workspace/qian-rvip9x2v/qa-v0.1.5-r2/Blacktide-v0.1.5-r2-回归测试报告.md`
- 共享盘：`/trae/shared/agv2_b18475381e57759c2268a2ad9f59e3e2d69fff07/game-build-v0.1.5-r2/qa-report/Blacktide-v0.1.5-r2-回归测试报告.md`
