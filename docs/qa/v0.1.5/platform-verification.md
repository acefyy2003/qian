# v0.1.5 平台与门禁证据

> **r2（复验修复）**：P1 正式包缺 `interior_tileset.index.txt` 已修复（导出过滤 `*.json,*.txt` + 内置回退 + 室内相机放大），三档冒烟改为从**导出包** `Blacktide-QA.x86_64 + .pck` 实跑；P2 冒烟失败改为退出码 1，并用 `SMOKE_FORCE_FAIL=1` 在实包验证；P3 补 M04 弹药 +36 与 4 车逐车存读档断言。证据见 `game-build-v0.1.5-r2/`。

## r2 实包验证

| 项 | 结论 | 证据 |
| --- | --- | --- |
| 三种 pck 含室内索引 | **PASS**（Linux / Windows / QA 各命中 `interior_tileset.index.txt`） | `logs/pkg-index.txt` |
| 实包 720p / 1080p / 1440p 冒烟 | **PASS**（70/70，退出码 0） | `logs/pkg-smoke-*.log` |
| 实包室内截图 | **PASS**（索引在包内、地板 ≥96 格、道具 ≥20 格、中央非全黑） | `screenshots/*/64_indoor_enter.png` |
| 失败退出码 | **PASS**（`SMOKE_FORCE_FAIL=1` → 退出码 1） | `logs/force-fail.log` |
| 正式包拒绝测试参数 | **PASS**（退出码 2、零写档） | `logs/release-gate.log` |

环境：Linux x86_64，X11（Xvfb），Mesa **llvmpipe** 软件渲染，无 GPU、无声卡（ALSA 失败回退 dummy）。
所有命令均在仓库根执行；`GODOT_BIN=/workspace/tools/Godot_v4.7.2-stable_linux.x86_64`。

## 汇总

| 编号 | 项 | 结论 | 证据 |
| --- | --- | --- | --- |
| P1 | Linux 三档原生运行 + 冒烟 | **PASS**（70/70 ×3，actual == requested） | 下方三档表；`game-build-v0.1.5/logs/smoke-<tier>.log` |
| P2 | Windows 实机启动/冒烟 | **BLOCKED** | 只导出 `.exe`，沙箱无 Windows |
| P3 | GPU 帧率/显存 | **BLOCKED** | llvmpipe，无显卡 |
| P4 | 1440p M03 live ×10 | **PASS**（10/10，零 `area_set_shape_disabled`） | `game-build-v0.1.5/stress/1440-10x/` |
| P5 | 正常启动不写档，4 槽/设置/哨兵不变 | **PASS（哨兵）** | `sentinel/sentinel_before/after.txt` |
| P6 | 正式包拒绝测试参数、零写档 | **PASS** | `logs/release-gate.log`（退出码 2） |
| P7 | 真实音频 25 项 | **BLOCKED** | ALSA 失败 → dummy |
| P8 | 人工手测 | **BLOCKED（需真人）** | `qa-report/manual-regression.md` |

## P1 三档冒烟

| 档位 | requested | actual | 结果 | 截图 |
| --- | --- | --- | --- | --- |
| 720p | 1280×720 | 1280×720 | 70/70 PASS | 70 张 |
| 1080p | 1920×1080 | 1920×1080 | 70/70 PASS | 70 张 |
| 1440p | 2560×1440 | 2560×1440 | 70/70 PASS | 70 张 |

- 断言覆盖：启动/移动/商店/驾驶/M01/抢劫/模态栈/存档/交通/UI i18n/M03 live/夜间/QA 输入 F1~F10/隔离/门禁/4 车/室内/M04 白盒/延迟清理。
- 每档日志保留完整 `[PASS]/[FAIL]` 与 `[SHOT]` 行。

## P4 1440p M03 live ×10

命令：`scripts/qa/m03_stress_10x.sh`（`SMOKE_M03_STRESS=1`，完整 60 s 三波，不调用 `debug_skip_defend`）。

- 每轮断言：`waves=3`、`spawn=9`、`peak<=6`、`retreat<=3`、`area_set_shape_disabled` 计数 **0**。
- 结果：**10/10 PASS**，每轮 `waves=3 spawn=9 peak=6 retreat=3 cp=true step=4`，`warn=0`，退出码 0；见 `stress/1440-10x/run-1..10.log`。

## P5 哨兵 / kill -9

`scripts/qa/sentinel_check.sh`：
- 预置真实用户目录：`save_0..3.json`、`save_2.json.bak`、`settings.json`、`sentinel.txt`（共 7 个文件）。
- `--smoke` ×2：均 70/70、退出码 0（wrapper 外部 XDG + 游戏内 QA 根）。
- `--qa-input` ×2：均 `ALL PASS`、退出码 0。
- 直接以用户目录跑 `--smoke`，出现 `qa_save_*` 后 `kill -9`（pid 14380）。
- 正常启动 `--quit-after 180`（无测试参数）：退出码 0。
- 前后 `size / mtime(ns) / sha256` **完全一致**，`diff` 为空 → PASS。

证据：`sentinel/sentinel_before.txt`、`sentinel_after.txt`、`sentinel_diff.txt`（空）、`kill9.log`、`normal-start.log`。
说明：本项证明“正常启动与测试运行都不改用户存档/设置”；4 槽的可读性由存档层单测与哨兵文件 hash 不变共同保证，未做真人读档。

## P6 正式包门禁

```
$ ./build/linux/Blacktide.x86_64 --headless --smoke
[QA] test mode disabled in release (arg=--smoke)
[QA] release build refuses test arguments
$ echo $?
2
```
- 未创建 `qa_runs/`，未写 `save_*.json` / `settings.json`。
- `Linux QA` 预设（`qa` feature）同一命令可进入测试模式（输出 `[QA] arg=--smoke root=...`）。

## P2 / P3 / P7 / P8 说明

- Windows：`build/windows/Blacktide.exe` 已导出，无法在本沙箱运行；不宣称通过。
- GPU：llvmpipe 下 720p 中位约 32、1080p 19、1440p 12；真实显卡数据缺失。
- 音频：ALSA `cannot find card '0'` → dummy 驱动；25 项听感未验证。
- 人工：`--qa-input` / xdotool 均为 scripted；人工通过需按 `manual-regression.md` 由真人完成。
