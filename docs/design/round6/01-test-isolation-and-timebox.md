# v0.1.5 测试隔离与物理告警收口

> 本文覆盖 QA-1401（测试模式覆盖/损坏用户存档）与 QA-1402（1440p 偶发 `area_set_shape_disabled`）。
> QA-1401 虽标 P3，但会直接造成用户数据损失，本轮按 **P0** 处理；QA-1402 只做时间盒修复与压测，不改玩法。
> 本文只写行为、路径、验收，不写实现代码。

---

## 1. QA-1401：三层测试隔离

### 1.1 现状与根因

| 项 | 内容 |
| --- | --- |
| 现象 A | 在已有存档的安装目录运行 `--smoke`：槽 0/1/2/3 被覆盖，`save_2` 被“损坏槽”用例写成 501 B 坏 JSON |
| 现象 B | 运行 `--qa-input`：`Game.delete_save(3)` 无条件删除槽 3，随后写临时档；结束时 `save_0`/`save_3` 残留 |
| 现象 C | 日志/截图写 `res://build/...`，导出包可能只读/污染构建目录；两次 QA 输入日志互相覆盖 |
| 根因 | `Game.save_path()` 固定 `user://save_%d.json`，无测试模式分支；测试直接调用 `Game.save_game(0..3)`、`save_path(3)`、`delete_save(3)`；`qa_autopilot.gd` 写 `res://build/qa-input-v0.1.4/` |
| 影响 | 正常玩家不触发；QA/开发/用户误在安装目录跑测试会丢档；无法证明“没碰用户档” |
| 证据 | v0.1.4 QA 报告 §9；`scripts/core/game.gd:482-483`；`smoke_runner.gd:352-457/798/1112/1636`；`qa_autopilot.gd:8/127-128/247` |

### 1.2 三层隔离

#### 第一层：物理根隔离

| 项 | 契约 |
| --- | --- |
| QA 根 | `QA_ROOT` = 环境变量 `BLACKTIDE_QA_ROOT`（若设置）或 `user://qa_runs/<run_id>/` |
| run_id | `YYYYMMDD-HHmmss-<pid>`；同秒冲突追加 `-2`；每次启动唯一 |
| 子目录 | `save/`、`logs/`、`shots/`、`qa-input/`、`settings.json`、`sentinel_manifest.json` |
| 外部 wrapper | `run-smoke.sh` / `run-smoke.bat` 在启动前把 `XDG_DATA_HOME`（Linux）/`APPDATA`（Windows）指向临时根；游戏内再落到 `qa_runs/<run_id>` |
| 正常模式 | 不创建 QA 根；`save_path`/settings 仍走原用户目录；行为不变 |
| 清理 | 保留最近 5 次 QA 运行；更旧的由 wrapper 清理；运行中不清理当前/上一次 |

> “物理根隔离”必须同时覆盖外部 user 目录与游戏内 QA 根；只做其中一个不算通过。

#### 第二层：测试槽命名空间

| 对象 | 测试模式路径 | 正式模式路径 |
| --- | --- | --- |
| 手动槽 1~3 | `QA_ROOT/save/qa_save_1.json` … `qa_save_3.json` | `user://save_1.json` … `save_3.json` |
| 自动槽 0 | `QA_ROOT/save/qa_save_0.json` | `user://save_0.json` |
| `.bak` | `QA_ROOT/save/qa_save_N.json.bak` | `user://save_N.json.bak` |
| 设置 | `QA_ROOT/settings.json` | `user://settings.json` |
| 日志/截图 | `QA_ROOT/logs/`、`QA_ROOT/shots/` | 不写（正式模式无测试输出） |

- `save_path(slot)`、`has_save`、`save_info`、`delete_save`、`save_game`、`load_game` 必须全部走同一测试模式分支；不允许某处直写 `user://save_%d`。
- `--qa-input` 的 `delete_save(3)` 只能删除 `QA_ROOT/save/qa_save_3.json`，不得触碰用户槽 3。
- 测试不得覆盖用户 `settings.json`；语言/全屏切换只写 QA 设置。
- 测试截图/日志不得写 `res://build/`；导出包中 `res://` 只读时不得报错。

#### 第三层：构建门禁

| 构建 | 行为 |
| --- | --- |
| 正式包（无 `qa` feature） | 检测到 `--smoke` 或 `--qa-input`：打印 `test mode disabled in release`，退出码 **2**；不写任何 save/settings/log/shot；不进入世界 |
| QA 包（`qa` feature，独立 preset） | 允许测试参数；使用独立 `custom_user_dir_name` 或 `QA_ROOT`；即使误跑也只写 QA 根 |
| 正式包内容 | 至少禁用测试入口；不要求删除测试脚本源码，但不得可执行 |
| CI | 同时构建/测试 release 与 QA；release 门禁用例必须验证“拒绝 + 零写入” |

> 不能只靠“备份后恢复”。崩溃/被杀/断电时恢复不可靠；必须证明测试从未写用户档。

### 1.3 哨兵验收

#### 1.3.1 哨兵文件

在真实用户目录预置：

| 文件 | 内容 |
| --- | --- |
| `save_0.json` ~ `save_3.json` | 可识别 v2 存档（不同金钱/任务/摘要） |
| `save_2.json.bak` | 可识别备份 |
| `settings.json` | `language=zh`、`fullscreen=false` 等非默认值 |
| `sentinel.txt` | 固定文本 + 随机串 |

记录 `SHA256`、`size`、`mtime_ns` 到 `sentinel_manifest.json`（manifest 本身放 QA 根/外部证据目录，不放用户目录）。

#### 1.3.2 运行序列

| 步骤 | 操作 | 通过标准 | 证据 |
| --- | --- | --- | --- |
| P1 | 预置哨兵 + 记录 manifest | 基线完整 | `sentinel_manifest.json` |
| P2 | `--smoke` 运行 2 次 | 最终 70/70 PASS（实施中期至少旧 64/64）；只在 `QA_ROOT` 产生 save/settings/log/shots | 日志 + 目录树 |
| P3 | `--qa-input` 运行 2 次 | F1~F10 PASS；每次独立 run_id；日志不互相覆盖 | 两份日志 |
| P4 | 运行中 `kill -9` 1 次（等 QA 根已产生文件后） | 用户哨兵 SHA256/mtime/size 完全不变；QA 根可有临时文件 | 对比表 |
| P5 | 正常启动游戏 → 继续/读档 | 4 槽内容、摘要、金钱、任务不变 | 截图 + 摘要 |
| P6 | 正式包直接传 `--smoke` / `--qa-input` | 退出码 2；不写用户档、不写 QA 根、不进入世界 | 日志 + 文件对比 |
| P7 | 检查日志 | 打印 `QA_ROOT`、run_id、哨兵 manifest 路径 | 日志片段 |

**最低通过**：P1+P2+P3+P4+P5+P6 全部通过；P7 必须可审计。P2 的 70 项在 v0.1.5 阶段按最终门槛执行。

#### 1.3.3 `kill -9` 细节

- 启动 `--smoke` 或 `--qa-input`，等待 `QA_ROOT/save/` 出现文件（或 5 s）后 `kill -9 <pid>`。
- 不执行任何清理/恢复脚本；直接对比用户哨兵。
- 再次正常启动：用户档可读；QA 根残留不阻塞下一次运行（新 run_id）。
- Windows 用任务管理器结束进程/`taskkill /F` 等价；无 Windows 环境则记 BLOCKED，但 Linux 必须通过。

### 1.4 测试输出迁移

| 输出 | v0.1.4 | v0.1.5 |
| --- | --- | --- |
| 冒烟日志 | `res://build/` | `QA_ROOT/logs/smoke-<tier>.log` |
| 截图 | `res://build/shots-v0.1.4/` | `QA_ROOT/shots/<tier>/` |
| 夜间图 | `res://build/night-v0.1.4/` | `QA_ROOT/shots/night/` |
| QA 输入日志 | `res://build/qa-input-v0.1.4/`，两次覆盖 | `QA_ROOT/qa-input/run-1.log`、`run-2.log` |
| 收集 | 手动 | 结束后复制到共享盘 `qa_runs/<run_id>/`；保留 manifest |

- 导出包内 `res://` 只读时，测试不得因写日志/截图失败而中断；写 QA 根。
- 构建侧收集脚本按 run_id 取，不再依赖 `res://build`。

### 1.5 验收标准（AC-R6-01）

| # | 验收 | 方法 |
| --- | --- | --- |
| 1 | 哨兵 SHA256/mtime/size 运行前后不变 | P1/P2/P3 对比 |
| 2 | `kill -9` 后哨兵仍不变 | P4 |
| 3 | 测试只写 QA 根 | 目录树 + 用户目录 diff |
| 4 | `--qa-input` 不删用户槽 3 | 哨兵槽 3 内容不变 |
| 5 | 正式包拒绝测试参数且零写入 | P6 + 退出码 2 |
| 6 | 正常启动/读档不受影响 | P5 |
| 7 | 两次 QA 输入日志独立保存 | `run-1.log`/`run-2.log` |
| 8 | Windows 非 ASCII 路径（可得时） | 路径截图/日志；不可得记 BLOCKED |
| 9 | 旧 64 项冒烟不回归 | 70/70 |
| 10 | 测试输出不再写 `res://build` | 检索/目录检查 |

### 1.6 回归点

- 正式模式 `save_0..3`、`.bak`、自动槽、v1 迁移、损坏槽恢复全部不变。
- 设置/语言/全屏/音量在正式模式不变。
- 干净新装（无存档）运行测试：不创建 `save_0..3`，只创建 QA 根。
- 删除 QA 根后，正式模式仍正常。
- 测试模式不影响 M03/室内/M04 白盒状态。

---

## 2. QA-1402：延迟清理与 10 次 1440p 压测

### 2.1 现象与判断

| 项 | 内容 |
| --- | --- |
| 现象 | 1440p 首跑第 3 波附近 2 次 `ERROR: Can't change this state while flushing queries … at: area_set_shape_disabled` |
| 影响 | 64/64 全 PASS、spawn=9/peak=6/3 波正常、退出码 0、存档有效；无崩溃/坏档 |
| 疑点 | `_retreat_oldest()` 直接 `queue_free()` 最老敌人；`_end_defend()` 批量 `queue_free()`；`Pedestrian._die()` 用 `set_deferred("disabled", true)`；物理查询/flush 期间移除 Area/CollisionShape |
| 判断 | 低概率时序问题，非玩法错误；5 星/大规模波次会放大；值得时间盒修 |

### 2.2 延迟清理契约

| 对象 | 行为 |
| --- | --- |
| 撤退敌人 | 立即标记 `retiring=true`、停止 AI/攻击/碰撞伤害；从 `_enemies` 活跃列表移除；存活计数立即减 1；`queue_free` 延迟到本帧物理结束后 |
| 碰撞形状 | 不直接改 `disabled`；用 `set_deferred` 或延迟释放；不得在物理 flush 回调中改形状 |
| 结束防守 | 所有存活敌人标记 retiring、清空活跃列表、延迟释放；不阻塞 s5 喷漆 |
| 计数 | `spawned` 在创建时 +1；`peak` 按活跃数采样；`retreat` 只统计标记撤退/清理的数量；retiring 不计入活跃 |
| 掉落/奖励 | 撤退不算击杀，不掉落、不加钱/通缉/经验；与 v0.1.4 一致 |
| 失败 | 撤退期间车辆被毁/玩家死亡仍按原规则失败；retiring 敌人不造成伤害 |

- 只延迟释放，不延迟生成/波次计时；0/20/40 s 波次与 60 s 结束不变。
- 不得用“减少敌人数量/延长间隔/降低画质”规避告警。
- `Pedestrian._die()` 的碰撞禁用也统一走延迟/延迟释放，避免其他波次再触发。

### 2.3 10 次 1440p 压测

| 项 | 要求 |
| --- | --- |
| 命令 | `SMOKE_SIZE=2560x1440 ./Blacktide.x86_64 -- --smoke`（M03 live 用例）连续 10 次；或专用 `m03_stress_10x.sh` |
| 每次 | 完整 60 s，不调用 `debug_skip_defend()`；保留 verbose 日志 |
| 断言 | `area_set_shape_disabled` 计数 **0**；waves=3；spawn=9；peak=6；retreat≤3；检查点/喷漆/奖励/解锁不变 |
| 退出 | 每次退出码 0；无崩溃/坏档；70/70 或至少 M03 相关用例 PASS |
| 时间 | 约 11~13 分钟；允许后台跑，但必须完整 10 次 |
| 失败 | 任一出现告警即 G-B FAIL；抓 verbose 栈，继续定位；不得写“低概率已记录”代替通过 |

### 2.4 冒烟压力用例

新增 `m03_delayed_cleanup_stress`（第 70 项）：

- 在 `--smoke` 中强制第 3 波满员/连续撤退（如临时 `max_alive=1` 或直接触发 3 波生成），不等待 60 s；
- 断言：
  - 活跃数峰值 ≤6；spawn=9；retreat≤3；
  - 日志中 `area_set_shape_disabled` 计数 0；
  - 无 `SCRIPT ERROR`/崩溃；
  - 敌人 retiring 后不造成伤害、不掉落；
- 只改测试夹具，不改正式数据/玩法。

### 2.5 验收标准（AC-R6-02）

| # | 验收 | 方法 |
| --- | --- | --- |
| 1 | 延迟清理实现，无直接物理 flush 中 queue_free | 代码审查 + verbose |
| 2 | 1440p M03 live ×10 零告警 | 10 次日志统计 |
| 3 | spawn=9/peak=6/3 波/retreat≤3 不变 | 每次断言 |
| 4 | 检查点/喷漆/奖励/解锁不变 | 每次/汇总 |
| 5 | `m03_delayed_cleanup_stress` PASS | 冒烟第 70 项 |
| 6 | 无崩溃/坏档/退出码异常 | 10 次记录 |
| 7 | 重试/死亡/离开区域仍正常 | 手动/回归 |
| 8 | 文档把 retreat 写成 ≤3，不固定 3 | README/报告 |

### 2.6 回归点

- M03 完整 60 s、3 波、9 生成、峰值 6、检查点/喷漆/奖励/解锁。
- 旧 64 项全部 PASS；M03 迁移/被捕/夜间不回归。
- 撤退不刷钱/不掉落；车辆伤害/玩家伤害正常。
- 退出期 ObjectDB 告警单独记录，不与 QA-1402 混淆。
