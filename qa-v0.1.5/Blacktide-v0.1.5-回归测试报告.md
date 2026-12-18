# 《黑潮市 / Blacktide》v0.1.5 回归测试报告

- 测试对象：Blacktide v0.1.5（Linux x86_64 正式包 / Windows 包 / 源码 / 三档截图）
- 构建位置：`/trae/shared/agv2_b18475381e57759c2268a2ad9f59e3e2d69fff07/game-build-v0.1.5/`
- 测试日期：2026-12-18
- 测试方式：正式 pck + 官方 4.7.2 调试模板引擎实跑三档冒烟、1440p M03 live ×10、`--qa-input` ×2、正式包门禁、kill -9 与哨兵、源码/数据/存档校验
- 判定基线：v0.1.5 README / `REPORT-v0.1.5.md` / `qa-report/*.md` / `logs/*` / `stress/1440-10x/*` / `sentinel/*` / v0.1.4 遗留 QA-1401、QA-1402
- 证据目录：本报告同目录 [evidence/](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence)
- **只测不改**：未修改共享构建、源码、`data/`、用户存档或工作区代码；工作区仍在原分支 `trae/agent-811a4f1f68209491` 且无未提交改动

---

## 0. 结论摘要

| 项目 | 结论 |
| --- | --- |
| 自动冒烟（正式 pck 实跑） | **69 / 70 × 三档**（720p / 1080p / 1440p），唯一失败项 `indoor_safehouse_sample`；`actual == requested`；每档 **70 张**截图；退出码均 0 |
| 构建侧记录的 70 / 70 | **不可从正式包复现**：构建侧冒烟是在源码工程目录跑（`--path`），索引文件在源码中存在，因此 70/70；正式 Linux/Windows 包内该文件缺失 |
| **P1 新缺陷** | **安全屋室内在正式包中整间为空、无墙体碰撞**：`interior_tileset.index.txt` 未打进 pck；三档 100% 复现，Linux 与 Windows 包同样缺失 |
| QA-1401 测试隔离 | **通过**：正式包拒绝 `--smoke`/`--qa-input`（退出码 2、零游戏写入）；`--qa-input` 两次；kill -9；用户 4 槽 + `.bak` + settings + sentinel 的 size/mtime/SHA256 **完全一致**；QA 根/run_id 隔离有效 |
| QA-1402 1440p ×10 | **通过**：10/10 PASS，`area_set_shape_disabled=0`，`waves=3 spawn=9 peak=6 retreat=3`，退出码 0 |
| 4 车接入 | **通过（数据/资产/交通/回退）**：4 车新图与规格一致，`-90°`、`collision_size[22,*]`、legacy 回退、gang/tow 不进交通、拖车仅 `tow_hook` 不挂接；四向吸附与出口由冒烟断言 |
| 安全屋室内 12×8 | **源码实现通过，正式包表现失败**：源码 12×8/碰撞/相机/小地图/床存档/读档回室内均通过；正式包缺索引 → 空房间、无墙碰撞（同一 P1） |
| M04 白盒 | **通过**：6 阶段、2 波×4（spawn 8）、峰值 6、双检查点、+2 星、$1,600/护甲 60、`main_index` 不变、M05 未解锁；弹药 36 未被断言（P3） |
| i18n | **通过**：中英各 **747** 键，键集合完全一致 |
| 1440p 退出 ObjectDB | **不影响验收**：37/43/46 个 ObjectDB 泄漏、2/2/4 个资源告警均发生在运行结束后；退出码 0，`qa_save_*` v2 校验和有效 |
| Windows / GPU / 音频 / 人工 | **BLOCKED**，构建侧未误报为通过 |
| 新问题 | **P1：1 个；P2：1 个；P3：2 个**（详见第 13 节） |
| 验收判定 | **条件性通过（Playable），但正式包容室功能不通过**；建议修复 P1-01（导出过滤器）与 P2-01（冒烟退出码）后重新出包并复跑三档 |

---

## 1. 环境与方法

| 项目 | 值 |
| --- | --- |
| 系统 | Linux x86_64 云沙箱，5 核 / 8 GB |
| 显示 | 自建 **Xvnc :98，2560×1440** + xfwm4；另有常驻 :99 |
| 渲染 | Mesa 25.0.7 llvmpipe（OpenGL 4.5 Core / Compatibility），**无 GPU** |
| 音频 | ALSA 无设备，回退 dummy；**不可听测** |
| 引擎 | Godot 4.7.2 stable（`ed1daf0bf`） |
| 隔离 | 每次实跑独立 `XDG_DATA_HOME`（`/tmp/bt115/userdata/*`）与独立 `BLACKTIDE_QA_ROOT` |

### 1.1 关键方法说明（必须与本报告结论一起阅读）

v0.1.5 正式包对 `--smoke` / `--qa-input` 做了**故意拒绝**：直接运行只打印两行后 `quit(2)`。因此**无法在正式二进制上跑 QA 断言**。为了让“正式包内容”接受 QA，本轮采用：

1. 取官方同版本 **`linux_debug.x86_64` 导出模板**（`~/.local/share/godot/export_templates/4.7.2.stable/`）重命名为 `Blacktide.x86_64`；
2. 与**正式包内的 `Blacktide.pck` 原样配对**运行（`linux/linux/Blacktide.pck` 1:1 拷贝，未改 pck）；
3. 调试模板满足 `OS.is_debug_build()`，因此 `Qa` 放行测试参数，其余脚本、资源、数据全部来自正式 pck。

即：**被测试的内容 = 正式包内容**，仅替换了引擎二进制以打开 QA 开关。正式二进制另有独立验证（门禁、正常启动、哨兵）。该差异已在第 4 节结论中单独标注。

命令模板：

```bash
cd /tmp/bt115/qa-engine
DISPLAY=:98 XDG_DATA_HOME=/tmp/bt115/userdata/smoke720 \
BLACKTIDE_QA_ROOT=/tmp/bt115/qa-runs/smoke-720 BLACKTIDE_RUN_ID=qa-smoke-720 \
SMOKE_SIZE=1280x720 stdbuf -oL -eL ./Blacktide.x86_64 -- --smoke
```

### 1.2 校验

共享包 `SHA256SUMS.txt` 四个 zip **全部 OK**：

```text
d6a1d269…fff9f  Blacktide-linux-x86_64-v0.1.5.zip
8641162a…064fa  Blacktide-windows-x86_64-v0.1.5.zip
6126601b…eac9   Blacktide-source-v0.1.5.zip
f0f260cc…8f64d  Blacktide-screenshots-v0.1.5.zip
```

---

## 2. 构建内容核对

| 项 | 结果 |
| --- | --- |
| 版本 | `project.godot` / `Game.GAME_VERSION` = `0.1.5` |
| 冒烟项数 | 三档日志各 **70 条 `[PASS]`**；每档 `[SHOT]` **70 条** |
| 截图包 | `720p/1280x720=70`、`1080p/1920x1080=70`、`1440p/2560x1440=70`、night=1、qa-input-pair=2 |
| i18n | `data/i18n/zh.json` 与 `en.json` 递归键各 **747**，集合一致；新增 `vehicle.tow / npc.mo / mission.m04.wb.d1 / d2` 均存在 |
| Windows 包 | `Blacktide.exe` 为有效 PE（`MZ`，PE 头 @0x80，109,140,992 B）+ `Blacktide.pck` 22,414,692 B |
| 新增数据 | `data/vehicles.json`（13 车型，含 `tow`）、`data/interior_style.json`（12×8）、`missions.json` 含 `main_04_wb` |
| 美术 | van 80×32 / SUV 64×32 / 帮派 64×32 / 拖车 96×32，全 RGBA；interior tileset 512×320、preview 384×256 — 与 AR-01/AR-02 规格一致 |

---

## 3. 自动冒烟：70 项 × 三档（正式 pck 实跑）

| 运行 | `[RES]` | 断言 | 截图 | 退出码 | 退出期告警 |
| --- | --- | --- | --- | --- | --- |
| 1280×720 | `requested=1280x720 actual=1280x720 screen=2560x1440` | **69 PASS / 1 FAIL** | 70 张，全部 1280×720 | **0** | 37 ObjectDB / 2 resources |
| 1920×1080 | `requested=1920x1080 actual=1920x1080 screen=2560x1440` | **69 PASS / 1 FAIL** | 70 张，全部 1920×1080 | **0** | 43 ObjectDB / 2 resources |
| 2560×1440 | `requested=2560x1440 actual=2560x1440 screen=2560x1440` | **69 PASS / 1 FAIL** | 70 张，全部 2560×1440 | **0** | 46 ObjectDB / 4 resources |

失败项（三档完全一致）：

```text
[INDOOR] in=true cam=true map=true wall=false bed=true saved=true load=true out=true state=true
[FAIL] indoor_safehouse_sample
[SMOKE] failures=1
[SMOKE] FAILED: ["indoor_safehouse_sample"]
```

- 其余 69 项全 PASS，包括 `vehicle_assets_4`、`m04_whitebox`、`m03_delayed_cleanup_stress`、`m03_defend_live`、`qa_isolation_paths`、`qa_release_gate_sim`。
- 运行期**无** `SCRIPT ERROR`、无崩溃、无卡死；唯一运行期警告是：

```text
WARNING: 室内 tileset 索引缺失: res://assets/art/kit/tiles/interior_tileset.index.txt
     at: push_warning (core/variant/variant_utility.cpp:1033)
         [0] _load_index (res://scripts/world/interior.gd:51)
         [1] setup (res://scripts/world/interior.gd:41)
         [2] _build_interior (res://scripts/game.gd:151)
```

- 完整日志：[smoke-720.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/smoke-720.log)、[smoke-1080.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/smoke-1080.log)、[smoke-1440.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/smoke-1440.log)。

---

## 4. P1-01：正式包缺失室内 tileset 索引，安全屋室内为空且无墙碰撞

### 4.1 现象

正式 pck 下进入南滩阁楼安全屋：

- 画面**全黑**，只有 HUD、`[E] 退出`、小地图房间框；地板、墙、床、桌、沙发、冰箱、储物全部不可见；
- `wall=false`：从室内向左移动可以穿出房间边界（无墙体碰撞）；
- 其余室内链路仍工作：进入/退出、相机夹取、室内小地图、床存档、读档回室内、室内外状态切换均 `true`。

对比：

| 来源 | 室内画面 | `wall` |
| --- | --- | --- |
| 正式 pck 实跑（本机三档） | **空黑房间**（[release-pck-64_indoor_enter.png](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/shots/release-pck-64_indoor_enter.png)、[release-pck-65_indoor_room.png](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/shots/release-pck-65_indoor_room.png)） | **false** |
| 构建侧源码运行 / 官方截图包 | 完整 12×8 房间（[official-1080p-64_indoor_enter.png](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/shots/official-1080p-64_indoor_enter.png)） | **true** |

### 4.2 根因

- `scripts/world/interior.gd` 在运行时用 `FileAccess` 读取 `res://assets/art/kit/tiles/interior_tileset.index.txt`（160 条 tile 名→图集坐标）；文件不存在时 `_load_index()` 只 `push_warning` 后返回，`_index` 为空 → `_build_tileset()` 不创建任何 tile → `_paint()` 全部 `_cell()` 直接 return → 房间无图、无 TileSet 碰撞。
- `export_presets.cfg` 的 `include_filter` 只有 `*.json`（`export_filter="all_resources"`），`.txt` 既不是资源也不匹配过滤器，**不会进入 pck**。
- 两个正式 pck 实测（见 [pck-paths.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/pck-paths.txt)）：

```text
Linux pck:   576 paths; .txt count = 0
Windows pck: 585 paths; .txt count = 0
raw bytes: missions.json=1 vehicles.json=1 .index.txt=0 interior_tileset.index.txt=0
```

- 构建侧 `scripts/qa/run-smoke.sh` 使用 `"$BIN" --path "$PROJECT_DIR"` 直接跑**源码目录**，索引文件存在，所以 70/70 通过；**该结果不能代表导出包**。
- 同一问题也存在于 `Linux QA` 预设（同样的 `include_filter`），若将来用 QA 预设出包会同样缺文件。

### 4.3 影响与复现

- 影响：v0.1.5 主打功能“安全屋室内样板”在用户实际拿到的 Linux / Windows 包中**不可用（空房 + 无碰撞）**，且官方 70 张/档截图与玩家实际所见不一致，属发布阻断级。
- 复现：任意分辨率，进安全屋即触发；三档 3/3 复现；Linux 与 Windows pck 均确认缺文件。
- 建议修复（供开发参考，本轮未改）：`include_filter="*.json,*.txt"`，或把 160 条索引内置为脚本常量/JSON，避免运行期读取非资源文本。
- 复验标准：正式包内 `indoor_safehouse_sample` 为 PASS，`[INDOOR] … wall=true`，截图可见 12×8 房间。

---

## 5. 测试隔离（QA-1401）

### 5.1 正式包门禁

| 命令（正式 `Blacktide.x86_64`） | 输出 | 退出码 | 写入 |
| --- | --- | --- | --- |
| `--headless --smoke` | `[QA] test mode disabled in release (arg=--smoke)` / `release build refuses test arguments` | **2** | 无 `qa_runs/`、无 `save_*.json`、无 `settings.json` |
| `-- --qa-input` | 同上（arg=--qa-input） | **2** | 同上 |
| `--quit-after 45`（正常启动） | 正常进入世界并退出 | **0** | 同上 |

说明：全新 `XDG_DATA_HOME` 下，引擎自身会创建 `shader_cache/` 与 `logs/godot.log`（共 5 个文件），这是 Godot 引擎行为，**不是游戏写档**；游戏侧零写入成立。证据：[gate-smoke.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/gate-smoke.log)。

### 5.2 两次 `--qa-input`（720p）

| 运行 | 结果 | 退出码 | 日志 |
| --- | --- | --- | --- |
| 第 1 次 | F1~F10 全 PASS，`failures=0`，`ALL PASS` | 0 | `run-1.log` |
| 第 2 次 | F1~F10 全 PASS，`failures=0`，`ALL PASS` | 0 | `run-2.log` |

- 两次日志分文件、互不覆盖（`qa-input/run-1.log`、`run-2.log`），与 `Qa.qa_input_log_path()` 行为一致。
- 性质：`--qa-input` 通过 `Input.parse_input_event` 注入，是 **scripted 回归**，不替代人工通过。
- 证据：[qa-in-1.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/qa-in-1.log)、[qa-in-2.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/qa-in-2.log)。

### 5.3 kill -9 与哨兵

预置真实用户目录：`save_0..3.json`、`save_2.json.bak`、`settings.json`、`sentinel.txt`（7 个文件），记录 size / mtime(ns) / SHA256 后执行：

1. `--qa-input` ×2（外部 `XDG_DATA_HOME` 指向该用户目录）；
2. `--smoke` 跑到出现首个 `qa_save_*` 后 **kill -9**（35 s 时命中，退出码 137，无残留进程）；
3. 正式二进制正常启动 `--quit-after 45`（退出码 0）。

结果：7 个文件 **size / mtime / SHA256 全部一致**，`diff` 为空；用户目录没有新增 `qa_save_*`；QA 产物全部落在 `QA_ROOT`。

```text
save_0.json size=167 mtime=2026-12-18 11:27:57.104444941 +0800 sha256=13134b08…410e
save_1.json size=167 …sha256=2dba21ba…cf9e
save_2.json size=169 …sha256=6c6115cd…a18b
save_3.json size=169 …sha256=5386d065…1cf0
save_2.json.bak size=180 …sha256=64906abc…3986
settings.json size=45 …sha256=1b4bc9d4…32a7
sentinel.txt size=16 …sha256=d468caae…0d24
```

证据：[sentinel_before.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/sentinel_before.txt)、[sentinel_after.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/sentinel_after.txt)、[sentinel-diff.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/sentinel-diff.txt)（空）、[kill9.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/kill9.log)、[normal-start.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/normal-start.log)。

### 5.4 QA 根与命名空间

- 冒烟/QA 输入目录结构符合 `qa-report/test-isolation.md`：`save/qa_save_0..3.json(+.bak)`、`settings.json`、`logs/smoke-<tier>.log`、`shots/<tier>/<res>/*.png`、`qa-input/run-N.log`。
- 普通用户目录（独立 `XDG_DATA_HOME`）仅 `logs/godot.log`，**没有** `save_*.json` 或 `settings.json`。
- `run_id` 由 `BLACKTIDE_RUN_ID` 或 `YYYYMMDD-HHmmss-<pid>` 生成，`_cleanup_old_runs` 仅保留 5 次，逻辑与文档一致。

---

## 6. QA-1402：1440p M03 live ×10

- 命令：正式 pck + `SMOKE_M03_STRESS=1`、`SMOKE_SIZE=2560x1440`，完整 60 s 三波，不使用 `debug_skip_defend`。
- 每轮断言：`waves=3`、`spawn=9`、`peak<=6`、`retreat<=3`、检查点 step=3、`area_set_shape_disabled` 计数 0。

| 运行 | exit | `area_set_shape_disabled` | 统计 |
| --- | --- | --- | --- |
| 1~10 | 0 | **0 / 10 轮** | `waves=3 spawn=9 peak=6 retreat=3 cp=true step=4 result=PASS` |

- **10/10 PASS**，统计完全稳定：`spawn=9`、`peak=6`、`retreat=3`，**QA-1402 未复现**。
- 延时清理实现核对：`Pedestrian.retiring` + 退出 `peds` 组 + `set_deferred("disabled")` + `call_deferred("queue_free")`；`_retire_ped` 不计击杀/掉落/通缉，与 README 描述一致。
- 证据：[stress/summary.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/stress/summary.log)、[stress/run-1.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/stress/run-1.log) ~ [run-10.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/stress/run-10.log)。

---

## 7. 4 车接入（van / SUV / 帮派 / 拖车）

### 7.1 数据与资产

| 车型 | sprite | legacy | rot | collision | traffic_weight | 其他 |
| --- | --- | --- | --- | --- | --- | --- |
| van | `kit/vehicles/car_van_utility.png`（80×32） | `assets/art/car_van.png` | -90 | `[22,70]` | 9 | long_vehicle / min_segment_tiles 12 |
| suv | `kit/vehicles/car_suv_urban.png`（64×32） | `assets/art/car_suv.png` | -90 | `[22,54]` | 14 | — |
| gang | `kit/vehicles/car_gang_lowrider.png`（64×32） | `assets/art/car_gang.png` | -90 | `[22,54]` | **缺省** | 不进普通交通 |
| tow | `kit/vehicles/truck_tow.png`（96×32） | — | -90 | `[22,86]` | **缺省** | `tow_hook=[10,16]`、health 620、weight 2.4 |

### 7.2 实跑与代码

| 项 | 结果 |
| --- | --- |
| 四向吸附 | `vehicle_assets_4` 断言 4 车 × 4 个角度 `/90°` 为整数（误差 <0.02）；截图 [59_van_rotations.png](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/shots/59_van_rotations.png)、[62_tow_rotations.png](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/shots/62_tow_rotations.png) |
| 碰撞尺寸 | 4 车 `collision_size[0]==22`；`Vehicle` 以 `collision_size` 建 CollisionShape2D |
| 出口 | `get_exit_position()` 距车心 >18 |
| 灯光 | 夜间 `head_l/head_r` 按 `(night-0.35)/0.65*0.55` 调 α |
| 旧图回退 | `resolve_texture_for()`：新图→`legacy_sprite`→空；`[VEHICLES] fallback=true` |
| 交通排除 | 240 次 `_pick_traffic_type()` 采样 `gang_traffic=false tow_traffic=false`；`traffic_weight` 缺省=0 被跳过 |
| 拖车不挂接 | 全仓库仅 `data/vehicles.json` 的 `tow_hook` 字段，`scripts/` 无挂接/拖拽逻辑，符合“仅预留” |
| 存档 | v2 `payload.vehicle` 保存车型/位置/朝向/血量；但自动化 `load_vehicle_restores` 只测 `sedan`，4 车存读档未自动覆盖（P3-02） |

---

## 8. 安全屋室内 12×8

| 项 | 源码/数据 | 正式包 |
| --- | --- | --- |
| 尺寸 | `interior_style.json`：12×8、tile 32、origin 12000 | 同 |
| 布局 | 南侧双开门（列 5/6）、北床 2×2、桌/椅/沙发/冰箱/储物柜/地毯 | 同（配置存在） |
| 碰撞 | TileSet 物理层 + `SOLID_NAMES/SOLID_PREFIX` | **无（缺索引，未创建 tile）** |
| 相机 | `camera.limit_*` 夹取到房间，`in=true, cam=true` | 通过 |
| 小地图 | `indoor_rect/door/bed`，`map=true` | 通过 |
| 床存档 | 床边 E → 存档面板；`payload.indoor` 写入；`saved=true` | 通过 |
| 读档回室内 | `Game.indoor` → `_apply_pending_indoor()`；`load=true, bed_restore=true` | 通过 |
| 室内外切换 | 门内 E 回门外安全点、恢复 spawner、仅 1 个 player；`out=true, state=true` | 通过 |
| 画面 | 完整房间 | **空黑 + 可穿墙（P1-01）** |

---

## 9. M04 白盒（`main_04_wb`）

| 项 | 结果 |
| --- | --- |
| 阶段 | 6 步：dialogue → goto → defend → interact → escape → goto，`step_index=6` 正常结束 |
| 防守 | `duration=45`、2 波（0 s / 20 s ×4）、`max_alive=6`；实跑 `waves=2 spawn=8 peak=6` |
| 检查点 | s3 `checkpoint_on=arrive`、s4 `checkpoint=true`；冒烟 `cp=true` |
| 通缉 | 长按 E 取货后 `wanted=2`（`stars=true`） |
| 奖励 | `money=true`（+$1,600）、`armor=true`（60）；`ammo.pistol=36` 在数据与 `_complete_mission()` 中存在，但**冒烟未断言**（P3-01） |
| 主线隔离 | `debug_only=true`、`progression=false`：`debug=true hidden=true`（正常模式不可见），完成后 `main_index` 仍为 3、`m05=true`（M05 未解锁） |

证据：[67_m04_whitebox_start.png](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/shots/67_m04_whitebox_start.png)；日志见三档 smoke 的 `[M04-WB]` 行。

---

## 10. i18n

- `zh.json` / `en.json` 递归键各 **747**，集合完全相等（无缺失、无多余）。
- 新增键：`vehicle.tow`（拖车 / Tow Truck）、`npc.mo`（老莫 / Old Mo）、`mission.m04.wb.d1/d2`。
- 三档冒烟 `i18n_key_parity`、`no_hardcoded_ui_text`、`marker_i18n_paused`、`save_summary_i18n` 全部 PASS。

---

## 11. 1440p 退出告警、存档与退出码

- 三档退出期均有 `ObjectDB instances leaked`（37 / 43 / 46）与 `resources still in use`（2 / 2 / 4），全部出现在 `quit()` 之后；运行期正常。
- 退出码三档均 **0**；1440p `qa_save_1.json` 为 v2 且含 `indoor` 字段，按 `_canonical + sha256` 重算 **校验和通过**；`qa_save_2.json` 是冒烟“损坏槽”用例故意写入的坏档，符合预期。
- **结论**：该告警不影响存档写入、不影响退出码，也不影响任务/截图断言；但属未清理噪声，建议后续定位。

### 11.1 测试后残留检查

| 项 | 结果 |
| --- | --- |
| 游戏进程 | 无残留（`pgrep Blacktide/Godot` 为空）；kill -9 后无僵尸/孤儿进程 |
| 临时目录 | 全部测试产物在 `/tmp/bt115`（隔离 `XDG_DATA_HOME` 与 `BLACKTIDE_QA_ROOT`），测试结束已删除；未写入工作区 |
| 用户目录 | 真实用户目录 7 个哨兵文件 size/mtime/SHA256 不变，无 `qa_save_*`、无 `qa_runs/` 新增 |
| 工作区 | 仅新增交付目录 `qa-v0.1.5/`（报告 + evidence），源码与构建未改；Git 无代码改动 |
| 虚拟屏 | 自建 `:98` 与 xfwm4 已停止 |

---

## 12. 平台与人工：BLOCKED 记录核对

| 项 | 构建侧记录 | 本次核对 | 结论 |
| --- | --- | --- | --- |
| Linux 三档 | 通过 | 正式 pck 69/70 ×3（唯一失败为 P1 室内），`actual==requested` | 记录**不准确**：构建侧 70/70 来自源码运行，正式包实际 69/70 |
| Windows 实机 | BLOCKED | 包为有效 PE + pck，无 Windows 实机，未运行 | **准确，未误报** |
| GPU 性能 | BLOCKED | 仅 llvmpipe | **准确** |
| 音频 25 项 | BLOCKED | ALSA `ERR_CANT_OPEN` → dummy | **准确** |
| 人工手测 | BLOCKED | 本轮仍无真人主观验收；`--qa-input` 为 scripted | **准确，未误报** |
| 1440p M03 ×10 | PASS | 本机正式 pck 复跑 10/10，零告警 | **准确** |

---

## 13. 问题清单

### P1-01 正式包缺 `interior_tileset.index.txt`，安全屋室内空房且无碰撞

- 影响：Linux/Windows 正式包室内功能不可用；官方截图与实包不一致。
- 证据：三档 `indoor_safehouse_sample` FAIL、`[INDOOR] wall=false`、pck `.txt count=0`、运行期 warning。
- 建议：`include_filter` 加 `*.txt`，或索引内置；修复后重出包并复跑三档。

### P2-01 全量冒烟失败时退出码仍为 0

- `smoke_runner.gd::_finish()` 最终调用 `get_tree().quit()`，未传错误码；本轮三档 `failures=1` 但 `EXIT=0`。
- 影响：CI/`run-smoke.sh` 若以退出码判定会把失败当通过；构建侧“退出码 0”不能作为 PASS 证据。
- 建议：`get_tree().quit(0 if _fails.is_empty() else 1)`，并在 wrapper 中断言 `[SMOKE] ALL PASS`。

### P3-01 `m04_whitebox` 未断言弹药 36

- 数据与奖励代码均正确，但自动化只断言 money/armor；建议补 `weapon_ammo.pistol` 增量断言。

### P3-02 4 车存读档与碰撞缺少自动覆盖

- `load_vehicle_restores` 仅用 `sedan`；4 车只断言尺寸、出口、贴图、四向，未做实际撞击位移与逐车存读档；建议补 `van/suv/gang/tow` 存档往返用例，或明确列为人工项。

### 观察项

- 三档退出期 ObjectDB 泄漏数量随分辨率上升（37→46），无功能影响。
- 构建侧 `sentinel/kill9.log` 中 `tier=1080p` 与 `requested=1280x720` 不一致（wrapper 环境变量残留），不影响隔离结论，建议日志口径统一。

---

## 14. 验收判定

- **自动回归**：正式 pck 69/70 × 三档（唯一失败 P1-01），其余功能（隔离、QA-1402、4 车、M04、i18n、模态/任务/经济/存档）全部通过。
- **判定：条件性通过（Playable），但“安全屋室内”在正式包中不通过**。由于这是 v0.1.5 的核心新增功能且用户拿到的是正式包，**建议按 P1 处理，修复导出过滤器后重新出包，再跑一遍三档冒烟 + 室内截图复验**；P2-01 建议同轮修复，避免后续门禁失真。
- Windows 实机、GPU、音频、人工手测仍为 **BLOCKED**，不得宣称通过。

---

## 15. 证据索引

| 文件 | 说明 |
| --- | --- |
| [smoke-720.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/smoke-720.log) / [smoke-1080.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/smoke-1080.log) / [smoke-1440.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/smoke-1440.log) | 正式 pck 三档完整 stdout |
| [stress/summary.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/stress/summary.log) + `run-1..10.log` | 1440p M03 live ×10 |
| [qa-in-1.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/qa-in-1.log) / [qa-in-2.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/qa-in-2.log) | 两次 `--qa-input` |
| [sentinel_before.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/sentinel_before.txt) / [sentinel_after.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/sentinel_after.txt) / [sentinel-diff.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/sentinel-diff.txt) | 哨兵清单与空 diff |
| [kill9.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/kill9.log) / [normal-start.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/normal-start.log) | kill -9 与正常启动 |
| [gate-smoke.log](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/gate-smoke.log) | 正式包门禁（退出码 2） |
| [pck-paths.txt](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/pck-paths.txt) / [export_presets.cfg](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/export_presets.cfg) | pck 文件清单缺失证据与导出过滤配置 |
| [shots/](computer:///workspace/qian-rvip9x2v/qa-v0.1.5/evidence/shots) | 正式包空室内 vs 官方截图完整室内、4 车四向、M04 |

---

**报告绝对路径**

- 工作区：`/workspace/qian-rvip9x2v/qa-v0.1.5/Blacktide-v0.1.5-回归测试报告.md`
- 共享盘：`/trae/shared/agv2_b18475381e57759c2268a2ad9f59e3e2d69fff07/game-build-v0.1.5/qa-report/Blacktide-v0.1.5-回归测试报告.md`
