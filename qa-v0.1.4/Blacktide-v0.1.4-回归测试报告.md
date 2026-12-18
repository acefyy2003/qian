# 《黑潮市 / Blacktide》v0.1.4 回归测试报告

- 测试对象：Blacktide v0.1.4（Linux x86_64 可玩包 / Windows 包 / 源码 / 三档截图 / 美术 P1）
- 构建位置：`/trae/shared/agv2_b18475381e57759c2268a2ad9f59e3e2d69fff07/game-build-v0.1.4/`
- 测试日期：2026-12-18
- 测试方式：三档自动冒烟实跑 + `--qa-input` 两次 + 源码/数据/存档校验 + xdotool 外部输入有限实机抽测
- 判定基线：v0.1.4 README、`qa-report/smoke-matrix.txt`、`qa-report/platform-verification.md`、`qa-report/manual-regression.md`、v0.1.3 遗留 QA-1301
- 证据目录：本报告同目录 `evidence/`（logs / shots-720 / shots-1080 / shots-1440 / manual）
- **只测不改**：未修改共享构建、源码、`data/`、用户存档或工作区代码；仓库仍为原分支且工作区干净

---

## 0. 结论摘要

| 项目 | 结论 |
| --- | --- |
| 自动冒烟 | **64 / 64 PASS × 三档**（720p / 1080p / 1440p），另 **1440p 复跑 1 次 64/64**；`actual == requested`；每档 **57 张**截图；退出码均 0 |
| 统一模态栈 | **通过**：8 类模态（含暂停子视图）、LIFO、暂停中 M 无效、同帧双 Esc、重复关闭幂等全部 PASS；**QA-1301 未复现**（引擎注入 + 真实 X11 外部输入双重确认） |
| `--qa-input` | **两次均 F1~F10 全 PASS、failures=0**；日志/截图明确为 scripted，**不计人工通过** |
| M03 完整 60 s | **通过**：720p/1080p/1440p 复跑均 3 波、生成 9、峰值 6、无跳波、s3/s4 检查点、2 s 喷漆清星、$1,200 + 护甲 50、解锁 M04；1440p 首跑 `retreat=2`（非断言项），复跑为 3 |
| 旧档迁移 | **四态全 PASS**：旧进行中清空并提示一次、旧完成补 `main_index=3`、旧失败保留/重接清除、revision=2 正常恢复；旧摘要“码头火并”保留 |
| 被捕停火 | **通过**：0.3 s / 1.2 s 两采样点不射击、血量 100；释放后恢复开火；3 星拒捕仍生效 |
| 夜间 | **通过**：23:30 `nf=1.00 / lift=1.16 / rim=0.34 / ground=1.06`；12:00 恢复；19:30→20:30 `0.32→0.78` 单调；夜间图与 v0.1.3 亮度一致、无过曝 |
| 美术 P1 | **规格通过**：4 张 32 px 车辆图（80/64/64/96×32）、室内 512×320 / 16×10 / 160 格、12×8 预览、四向预览；**未接入游戏**，`data/vehicles.json` 与 v0.1.3 逐字节一致 |
| 1440p 退出告警 | **不影响验收**：ObjectDB/资源告警发生在 `quit()` 之后；两次 1440p 退出码均 0，`save_0/1/3` 校验和有效、可读，57 张截图完整 |
| Windows / GPU / 音频 / 人工主观验收 | **BLOCKED**，构建侧与本次均未误报为通过 |
| 新问题 | **P0/P1/P2：无**；**P3：2 个**（测试模式污染用户存档、1440p 偶发物理状态告警）；另有 3 条观察项 |
| 验收判定 | **可玩（Playable），条件性通过**；建议下一轮优先做测试隔离与物理告警定位，不阻塞进入 v0.1.5 |

---

## 1. 环境与方法

| 项目 | 值 |
| --- | --- |
| 系统 | Linux x86_64 云沙箱 |
| 显示 | 自建 **Xvnc :98，2560×1440** + xfwm4；另有常驻 :99 |
| 渲染 | Mesa 25.0.7 llvmpipe（OpenGL 4.5 Core / Compatibility），**无 GPU** |
| 音频 | ALSA 无设备，回退 dummy；**不可听测** |
| 引擎 | Godot 4.7.2 stable（构建内置） |
| 隔离 | 每次实跑使用独立 `XDG_DATA_HOME`（`/tmp/bt114/userdata*`），避免测试写坏宿主用户存档 |
| 冒烟 | `SMOKE_SIZE=WxH ./Blacktide.x86_64 -- --smoke`，`stdbuf -oL -eL` 实时落盘 |
| 夜间 | `SMOKE_NIGHT=1 SMOKE_SIZE=1920x1080` |
| QA 输入 | `./Blacktide.x86_64 -- --qa-input` |
| 外部输入抽测 | `xdotool` 对 :98 真实窗口注入鼠标/键盘（XTest），用于验证 X11 输入路径；**仍非真人主观验收** |

校验：共享包 `SHA256SUMS.txt` 四个 zip **全部 OK**：

```text
50f8b4a1…e69f9  Blacktide-linux-x86_64-v0.1.4.zip
4fbbeab1…e904   Blacktide-windows-x86_64-v0.1.4.zip
18156c3a…7b2c   Blacktide-source-v0.1.4.zip
3c3b86eb…0463   Blacktide-screenshots-v0.1.4.zip
```

---

## 2. 自动冒烟：64 项 × 三档（实跑）

| 运行 | `[RES]` | 断言 | 截图 | 退出码 | 退出期告警 |
| --- | --- | --- | --- | --- | --- |
| 1280×720 | `requested=1280x720 actual=1280x720 screen=2560x1440` | **64 PASS / 0 FAIL** | 57 张，全部 1280×720 | **0** | 34 ObjectDB / 1 resource |
| 1920×1080 | `requested=1920x1080 actual=1920x1080 screen=2560x1440` | **64 PASS / 0 FAIL** | 57 张，全部 1920×1080 | **0** | 34 ObjectDB / 1 resource |
| 2560×1440（首跑） | `requested=2560x1440 actual=2560x1440 screen=2560x1440` | **64 PASS / 0 FAIL** | 57 张，全部 2560×1440 | **0** | 34 ObjectDB / 3 resources |
| 2560×1440（复跑） | `actual=2560x1440` | **64 PASS / 0 FAIL** | 57 张，全部 2560×1440 | **0** | 37 ObjectDB / 3 resources |

- 三档均为 `actual == requested`，与共享包 `smoke-matrix.txt` 的 64/64、57 张/档一致。
- 本轮本机 720p/1080p 也出现退出期 ObjectDB 告警（构建侧记录为 720p/1080p 未出现），说明该告警与分辨率无强绑定，属退出期清理噪声。
- **1440p 告警影响判定**：告警在 `get_tree().quit()` 之后输出；运行期 64/64、57 张截图、任务/存档断言全部完成；退出码 0。落盘存档 `save_0/save_1/save_3` 为 v2 且 checksum 校验通过，`save_2` 是冒烟“损坏槽”用例故意写入的坏档（见第 9 节）。**不影响存档写入与退出码**。
- 无 `SCRIPT ERROR`、无崩溃/卡死。

---

## 3. 统一模态栈与 QA-1301

### 3.1 冒烟断言（项 56~58）

| 项 | 覆盖 | 结果 |
| --- | --- | --- |
| 56 `modal_stack_esc` | 暂停 / 地图 / 商店 / 对话 / 任务列表 / 帮助 / 结果 / 暂停子视图（设置、槽位）= 8 类；暂停中 M 不打开地图；强制 pause+map 两层 LIFO；结果面板不暂停世界；对话 Esc 不接取、不执行回调 | **PASS**，截图 42~49 |
| 57 `modal_lifo_pause_scope` | 两层栈第一次 Esc 只关地图、`top=pause` 且仍暂停；第二次关暂停、`depth=0`、世界恢复、`ui_open == ui_stack.size()` | **PASS** |
| 58 `modal_idempotent_double_esc` | 同帧推入两个 Esc 事件，两层按 LIFO 各弹一次；重复 `close_shop/close_result/close_help` 不误减其他层 | **PASS** |

源码核对：`MODAL_PAUSES` 定义 7 个栈 kind（pause/map/shop/dialog/mission_list/help/result），设置与槽位作为 `pause` 子视图由 `pause_menu.handle_esc()` 逐级返回，合计 8 类交互；`result` 入栈但 `pauses_world=false`；`push_ui` 同 kind 去重、`pop_ui(kind)` 幂等；Esc 唯一入口在常驻 `main.gd`，转发 `game.handle_esc()`，死亡/被捕/载入时忽略。

### 3.2 QA-1301 专项

- 源码：`hud.map_allowed()` 要求 `Game.top_modal() == "map" or menu_allowed()`，而 `menu_allowed()` 明确排除 `Game.any_modal_open()` → 暂停中按 M 不再叠加地图。
- 冒烟：暂停后按 M，`map_open=false`、`top=pause`、`depth=1`（截图 [42_modal_pause_map_blocked.png](evidence/shots-720/42_modal_pause_map_blocked.png)）。
- **真实 X11 输入复核**：外部 xdotool 打开暂停后按 M，仍只有「已暂停」面板、无地图叠层（[16-pause-only.png](evidence/manual/16-pause-only.png)、[17-pause-m-final.png](evidence/manual/17-pause-m-final.png)）。
- 结论：**QA-1301 不再复现**。

---

## 4. `--qa-input` 十条流程（两次）

| 运行 | 结果 | 退出码 | 证据 |
| --- | --- | --- | --- |
| 第 1 次 | F1~F10 全 PASS，`failures=0`，`ALL PASS` | 0 | [qa-input-run1.log](evidence/logs/qa-input-run1.log) |
| 第 2 次 | F1~F10 全 PASS，`failures=0`，`ALL PASS` | 0 | [qa-input-run2.log](evidence/logs/qa-input-run2.log) |

| 流程 | 覆盖 | 结果 |
| --- | --- | --- |
| F1 | 主菜单 → 点击新游戏 → 世界、生命 100 | PASS |
| F2 | Esc 暂停 → 点击继续 | PASS |
| F3 | 暂停 → 设置 → EN / 中文切换 → 返回暂停 | PASS |
| F4 | 暂停 → 保存 → 槽 3 → 返回暂停 | PASS |
| F5 | 暂停 → 读取槽 3 → 场景重载恢复金钱 | PASS |
| F6 | 便利店 → 购买护甲 → Esc 关闭、世界恢复 | PASS |
| F7 | M 地图 → Esc 关闭 | PASS |
| F8 | M03 接取 → 六行对话 → 阶段推进 | PASS |
| F9 | 抢车 → 防守开始（**调试跳过剩余波次**）→ 喷漆 → $1,200 + 护甲 50 + M04 可接 | PASS |
| F10 | 暂停中 M 无效、F1 帮助、失败结果入栈不暂停、Esc 关闭且任务仍 failed | PASS |

**性质声明**：`--qa-input` 使用 `Input.parse_input_event` 注入点击/按键，是 **scripted 回归**；即使两次全绿，也 **不等于人工通过（H-01）**。

---

## 5. M03「洗车生意」完整 60 s 三波

### 5.1 数据与断言

- `data/missions.json`：`main_03`、`revision=2`、6 阶段（dialogue / goto / carjack / defend / spray / vehicle_arrive）。
- s3 `carjack` 检查点、+2 星；s4 `defend` `duration=60`、waves 0/20/40 s 各 3 人、`max_alive=6`、`wave_spawn_guarantee=true`、`wave_overflow=retreat_oldest`、`checkpoint_on=arrive`。
- s5 `spray` `hold_seconds=2.0`、`clear_wanted=true`。
- 奖励 `$1,200 + 护甲 50`，完成解锁 `poi.cafe` 的 M04，`main_index=3`。

### 5.2 实跑结果

| 运行 | waves | spawned | peak | retreat | 检查点 | 喷漆 | 奖励/解锁 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 720p | 3 | 9 | 6 | 3 | s4 `cp=true, step=4` | 2 星→0 | $1,200 + 护甲 50、M04 可接、`main_index=3` |
| 1080p | 3 | 9 | 6 | 3 | 同上 | 同上 | 同上 |
| 1440p 首跑 | 3 | 9 | 6 | **2** | 同上 | 同上 | 同上 |
| 1440p 复跑 | 3 | 9 | 6 | 3 | 同上 | 同上 | 同上 |

- 波次时间日志为 0 / 20 / 40 s（断言容差 ±1.0/±1.5 s），**未出现跳波/空波**；截图 [50_m03_wave1.png](evidence/shots-720/50_m03_wave1.png)、[51_m03_wave2.png](evidence/shots-720/51_m03_wave2.png)、[52_m03_wave3.png](evidence/shots-720/52_m03_wave3.png) 可见 00:59 / 00:39 / 00:19 的 1/3、2/3、3/3 波提示与同屏 ≤6 名敌人。
- 完整链路另由 `m03_full_playthrough` 断言：抢车 +2 星、s3/s4 检查点、喷漆 2 星→0、完成、M04 可接、revision=2、金钱 +1200、护甲 50、`main_index=3`（`[M03] … m04=true rev=true armor=50.0 idx=3`）。
- **`retreat` 说明**：撤退数取决于第 3 波生成瞬间的存活数，并非固定 3；1440p 首跑为 2，仍满足 `峰值≤6 / 生成 9 / 3 波`。冒烟断言未要求 `retreat==3`，构建侧日志的 3 是单次采样。建议文档把预期改写为“溢出时撤退最老敌人，retreat ≤ 3”。

---

## 6. 旧档迁移、被捕、夜间

### 6.1 旧档迁移四态

日志：`[M03-MIGRATION] a=true b=true kept=true cleared=true d=true title=码头火并`（三档一致）。

| 态 | 场景 | 结果 |
| --- | --- | --- |
| A | 旧进行中（无 revision） | 清空 active/step/checkpoint；`mission.revision_reset` 仅提示 1 次；M03 可重接；金钱不变 |
| B | 旧完成但 `main_index=2` | 补到 3；M04 可接；金钱/护甲不回滚；旧摘要“码头火并”仍显示 |
| C | 旧失败 | `failed` 保留；重新接取时清除 |
| D | 已有 `mission_revision.main_03=2` | 正常恢复，不触发迁移提示 |

### 6.2 被捕停火与 3 星拒捕

`[ARREST-FIRE] fired=false/false released=true recover=true resist=true hp=100.0`

- 被捕 0.3 s / 1.2 s 两采样点警察均不开火，血量 100，未死亡。
- 2.6 s 演出结束后释放到警局，重新生成警察可正常开火。
- 3 星按 G 仍拒捕，`Game.wanted >= 3` 保持。

### 6.3 夜间

`[NIGHT] nf=1.00 lift=1.16 rim=0.34 ground=1.06 day_ok=true trans=0.32/0.77`（1440p 复跑为 0.78，浮点/采样差）。

- 23:30：角色提亮 1.16、轮廓光 α 0.34、地面 1.06，HUD 可读（[00_night_2330.png](evidence/shots-1080/00_night_2330.png)）。
- 12:00：角色恢复白色、轮廓光关闭、地面回 1.0。
- 19:30→20:30：`0.32→0.78` 单调，无跳变。
- 图像对比：本机 23:30 全屏图平均灰度 **31.09**、`>200` 过曝像素 **0.22%**，与构建侧 v0.1.4、v0.1.3 完全一致；v0.1.2 为 30.25 / 0.22%。**无新增过曝**。

---

## 7. 美术 P1

| 项 | 结果 |
| --- | --- |
| 车辆 4 张 | van `80×32`、SUV `64×32`、帮派 `64×32`、拖车 `96×32`，均为 RGBA；1 px 描边、单帧、车头朝右 |
| 四向预览 | [ar-01-rotations.png](evidence/art/ar-01-rotations.png) 为 4 车 × 0/90/180/270，无斜切；预览图逐行核对通过 |
| 室内 tileset | `512×320`、16×10、32 px、160 格；索引 161 行（1 行注释 + 160 条），名称 **160 唯一无重复** |
| 室内预览 | [interior_preview.png](evidence/art/interior_preview.png)（`384×256`，12×8），商店柜台/货架/冰柜与安全屋床/桌/沙发可读 |
| 导入 | 6 个 `.import` 侧车齐全（4 车 + tileset + preview） |
| 未接入 | 在 `scripts/`、`data/`、`scenes/`、`project.godot` 中检索新资产名，仅生成器 `scripts/tools/gen_art_p1.gd` 引用；游戏未使用 |
| 数据未改 | `data/vehicles.json` 与 v0.1.3 源码包 **逐字节一致**（`diff` 为空）；van/SUV/帮派仍指向旧图，未新增 `tow` |

---

## 8. 平台与人工：BLOCKED 记录核对

| 项 | 构建侧记录 | 本次核对 | 结论 |
| --- | --- | --- | --- |
| Linux 三档 | 通过 | 64×3 + 1440p 复跑均通过 | **准确** |
| Windows 实机 | BLOCKED | 包为有效 PE（`MZ`）、`Blacktide.exe` + 同尺寸 pck，但无 Windows 实机/VM，未运行 | **准确，未误报通过** |
| GPU 性能 | BLOCKED | 仅 llvmpipe，无显卡 | **准确** |
| 音频 25 项 | BLOCKED | ALSA `ERR_CANT_OPEN`，回退 dummy | **准确** |
| xdotool 外部输入 | 通过（仅注入可行性） | 本轮不仅键盘可达，**鼠标点击/射击也可达** | **记录偏保守但不算错**；仍属 scripted |
| 人工手测 | BLOCKED | 无真人主观验收；本轮用 xdotool 做了有限外部输入抽测 | **BLOCKED，未误报** |

### 8.1 本轮外部输入抽测（xdotool，非真人）

在 1280×720 真实窗口上完成：

1. 点击「新游戏」进入世界（生命 100、$800、任务「归乡」）。
2. Esc 打开暂停；暂停中按 M **无地图叠层**（QA-1301）。
3. 点击「继续」恢复世界。
4. 按住左键 0.25 s 射击：弹药 **12/60 → 11/60**，通缉升至 1 星（[10-fire-hold.png](evidence/manual/10-fire-hold.png)）。
5. 1 星状态下站立被警察击倒：先显示「你被击倒 / 3 秒后医院醒来」，复活后显示**持久失败面板**（归乡 / 你被击倒 / 没有可用检查点…），无遮罩与面板文字重叠。
6. 结果面板 Esc 只关面板，地图/M 随后可正常打开。

**性质**：以上是外部脚本输入，**不是真人主观验收**。抽样中发现：

- xdotool 默认 `click`（约 12 ms）在 30 FPS 下可能落在两帧之间，轮询式射击会漏掉；按住 250 ms 正常。真人点击时长通常 >33 ms，**不判定为缺陷**。
- 本环境 Xvnc 下鼠标按键**可以送达** Godot；v0.1.3 报告“Xvnc 鼠标按键不送达”在本轮未复现，属上轮环境/窗口焦点差异，需在后续报告中更正。
- 外部输入存在约 1~2 s 的响应/截图时序抖动，不适合判定同帧双 Esc 等毫秒级时序，该类仍以引擎注入断言为准。

**完整人工全流程（含 M03 试玩、音频听感、Windows 双击）仍为 BLOCKED。**

---

## 9. 测试后残留与“测试改动是否还原”

使用独立 `XDG_DATA_HOME` 实跑后检查：

### 9.1 冒烟后（`--smoke`）

| 项 | 结果 |
| --- | --- |
| 设置 | `settings.json`：`language=zh`、`fullscreen=false`，其余默认值；**设置干净** |
| 存档 | **不干净**：写入并覆盖 `save_0/1/2/3` 及 `.bak`；`save_2.json` 被“损坏槽”用例故意写成 501 B 坏 JSON；`save_3` 残留 migration 用例的 `main_01` 存档 |
| 校验 | `save_0/1/3` 为 v2 且 checksum 通过；`save_2` 无 `save_version`、解析失败（预期坏档） |
| 日志/截图 | `user://logs/godot.log` 与 `res://build/shots-v0.1.4/<分辨率>/`、`res://build/night-v0.1.4/` 保留 |

### 9.2 `--qa-input` 后

| 项 | 结果 |
| --- | --- |
| 设置 | `language=zh`、`fullscreen=false`；F3 切换语言后已切回，**设置干净** |
| 存档 | **不干净**：F4 开始时 `Game.delete_save(3)` **无条件删除槽 3**，随后写入临时档；结束后 `save_0`（自动存档）与 `save_3` 残留 |
| 日志/截图 | `res://build/qa-input-v0.1.4/qa-input.log`、2 张 PNG 保留（第二次覆盖第一次日志） |

### 9.3 判定

- 这是**测试模式隔离问题（P3）**，正常玩家启动不会触发；但若在用户安装目录运行 `--smoke` / `--qa-input`，会破坏用户 4 个存档（`save_2` 直接损坏）。
- 建议：测试模式使用独立 `user://` 目录，或在 `_finish()` / `run_all()` 结束前备份并恢复槽 0~3，并清理 `res://build/` 测试输出。
- 本次测试全部在 `/tmp/bt114` 隔离目录进行；共享构建 mtime 未变化（`find -newermt` 计数 0），工作区 `git status` 干净、仍在 `trae/agent-811a4f1f68209491` 分支，**无测试改动残留**。

---

## 10. 新发现问题

### QA-1401（P3）测试模式覆盖/损坏用户存档

- 复现：在已有存档的安装目录运行 `--smoke` → 槽 0/1/2/3 被覆盖，`save_2` 变为坏 JSON；运行 `--qa-input` → 槽 3 被删除重写、槽 0 被自动存档覆盖。
- 预期：`--smoke` / `--qa-input` 与用户存档隔离，或在结束时完整恢复。
- 影响：仅测试模式；正常游玩不受影响。无崩溃。
- 证据：第 9 节；`scripts/test/smoke_runner.gd` 中 `Game.save_game(1/2/0/3)` 与 `save_path(3)` 坏档写入；`qa_autopilot.gd::_f4()` 的 `Game.delete_save(3)`。

### QA-1402（P3）1440p 偶发物理状态告警

- 现象：1440p 首跑在第 3 波附近输出 2 次
  `ERROR: Can't change this state while flushing queries … at: area_set_shape_disabled`。
- 影响：运行期断言 64/64 全部通过，`spawn=9/peak=6/3 波` 正常；退出码 0；无崩溃、无坏档。1440p 复跑与 720p/1080p 均未复现。
- 判断：低概率的物理查询期间 Area 形状状态变更，疑与波次满员撤退/敌人死亡同帧发生；**不阻塞**，建议后续用 `call_deferred`/`set_deferred` 排查。

### 观察项（不计缺陷）

1. `retreat=2/3` 随存活数变化；构建报告固定写 3 属单次采样，建议改为“≤3”。
2. 冒烟截图 `54_night_contrast.png` 继承了前一条被捕提示文字，夜间证据可读性受影响；专用 `00_night_2330.png` 干净。
3. xdotool 短点击（12 ms）会被轮询式射击漏采样；真人点击不受影响。
4. 本轮 720p/1080p 也出现退出期 ObjectDB 告警，与构建侧“仅 1440p”描述略有差异，但不影响运行与存档。

---

## 11. 验收结论与建议

1. **判定：可玩（Playable），条件性通过**。64×3 + 1440p 复跑全绿，模态栈与 QA-1301 闭环，M03 完整 60 s、迁移、被捕停火、夜间与美术规格均达标。
2. 无 P0/P1/P2；两个 P3 均不影响正常玩家流程：
   - QA-1401：让 `--smoke` / `--qa-input` 与用户存档隔离（优先）。
   - QA-1402：定位 1440p 偶发 `area_set_shape_disabled`。
3. 文档修正：M03 `retreat` 改为“溢出撤退，≤3”；夜间截图避免继承上一条通知。
4. 仍为 **BLOCKED**、需用户/真实设备解除：Windows 实机启动、GPU 帧率/显存、音频 25 项听测、真人完整试玩与主观验收（含 M03 手动 60 s）。
5. 不建议把“64/64 全绿”表述为“无缺陷”：本轮仍发现 2 个测试/引擎层 P3。

---

## 12. 附件与路径

| 内容 | 路径 |
| --- | --- |
| 本报告（工作区） | `/workspace/qian-rvip9x2v/qa-v0.1.4/Blacktide-v0.1.4-回归测试报告.md` |
| 本报告（共享盘） | `/trae/shared/agv2_b18475381e57759c2268a2ad9f59e3e2d69fff07/game-build-v0.1.4/qa-report/Blacktide-v0.1.4-回归测试报告.md` |
| 实跑日志 | [evidence/logs](evidence/logs/)（720p / 1080p / 1440p 首跑与复跑 / QA 两次 / 夜间 / 外部输入） |
| 关键截图 | [shots-720](evidence/shots-720/)（42/49/50/51/52/53/54/55/56）、[shots-1080](evidence/shots-1080/)、[shots-1440](evidence/shots-1440/) |
| 外部输入抽测图 | [evidence/manual](evidence/manual/)（主菜单、进入世界、射击、暂停、暂停中 M） |
| 构建侧原始证据 | `game-build-v0.1.4/qa-report/`、`smoke-*.log`、`qa-input*.log`、`art/` |

### 附录：64 项冒烟（三档均 PASS）

旧 55 项：i18n_menu_buttons、game scene created、spawn health 100、player movement tick、gunshop opens、player enters vehicle、vehicle drives、mission active after dialog、robbery_no_input_no_wanted、robbery_hold_e_once、robbery_blocked_in_ui、shop_freezes_world、map_freezes_world、pause menu opens、modal_nested_close、fullscreen_any_ui、i18n_pause、i18n_settings、i18n_shop、world_labels_i18n、i18n_key_parity、no_hardcoded_ui_text、save_slots_independent、autosave_readonly、save_bak_recover、save_v1_migration、save_summary_i18n、save_probe_corrupt、load_vehicle_restores、welcome_once、load_safe_spawn、load_invuln、traffic_ambulance_bus、vehicle_visual_snap、mission packages spawned、mission completed、mission_checkpoint_retry、mission_death_no_hospital、mission_abandon_reavailable、mission_fail_guidance、arrest_by_cop、arrest_surrender、arrest_blocked_3stars、arrest_fails_mission、weapons_melee_grenade、m01_full_playthrough、m02_full_playthrough、notify_before_hud_setup、death_fail_no_overlap、arrest_invulnerable、marker_i18n_paused、wanted_star_backplate、save_panel_opaque、ambulance_bus_visual、m03_full_playthrough。

新增 9 项：modal_stack_esc、modal_lifo_pause_scope、modal_idempotent_double_esc、m03_defend_live、m03_revision_migration、arrest_police_hold_fire、night_contrast_state、qa_input_menu_flow、qa_input_m03_flow。
