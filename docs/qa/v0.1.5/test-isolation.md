# v0.1.5 测试隔离说明（QA-1401）

## 1. 三层隔离

| 层 | 位置 | 作用 |
| --- | --- | --- |
| L1 外部 user 目录 | wrapper 设置 `XDG_DATA_HOME=$QA_ROOT/xdg`（Linux）/ `APPDATA`（Windows） | 即使游戏内逻辑回归，Godot 的 `user://` 也落在临时目录 |
| L2 游戏内 QA 根 | `Qa` 自动加载：`QA_ROOT=user://qa_runs/<run_id>/` 或 `BLACKTIDE_QA_ROOT` | 存档 `qa_save_*.json`、设置 `settings.json`、日志、截图全部集中 |
| L3 文件命名空间 | `save_path`/`settings_path` 分支 | 任何测试 API 都不可能拼出 `save_N.json` / `user://settings.json` |

- `run_id`：`YYYYMMDD-HHmmss-<pid>`；默认根保留最近 5 次（`Qa._cleanup_old_runs`）。
- 测试模式判定：命令行含 `--smoke` 或 `--qa-input`。
- 允许条件：debug/editor 构建，或导出 preset 带 `qa` feature（`Linux QA`）。
- 正式包：release 且无 `qa` feature 时，检测到测试参数 → 打印 `test mode disabled in release`、`quit(2)`、**不创建任何目录、不写任何文件、不进入世界**。

## 2. 输出位置

```
<QA_ROOT>/
  save/qa_save_0..3.json
  settings.json
  logs/smoke-<tier>.log          # 冒烟逐条 PASS/FAIL
  logs/stdout-smoke-<tier>.log   # wrapper tee 的完整 stdout
  shots/<tier>/<分辨率>/*.png    # 每档 70 张
  qa-input/run-N.log             # 每次 --qa-input 独立递增，不覆盖
  sentinel_manifest.json         # 可选：哨兵清单
```

`res://build` 不再写入任何测试产物。

## 3. 哨兵验收（scripts/qa/sentinel_check.sh）

1. 在真实用户目录写入 `save_0..3.json`、`save_2.json.bak`、`settings.json`、`sentinel.txt`，记录 size/mtime(ns)/sha256。
2. 跑 `--smoke` ×2（wrapper，L1+L2）。
3. 跑 `--qa-input` ×（wrapper）。
4. 直接以真实用户目录跑 `--smoke`，在首个 `qa_save_*` 出现后 `kill -9`。
5. 正常启动（无测试参数）`--quit-after 180`。
6. 再次记录清单并 `diff`；任何 size/mtime/sha256 变化即 FAIL。

## 4. 手工复现命令

```bash
# 冒烟（自动生成 QA_ROOT，并隔离 XDG_DATA_HOME）
scripts/qa/run-smoke.sh 1280x720
scripts/qa/run-smoke.sh 1920x1080
scripts/qa/run-smoke.sh 2560x1440

# QA 输入（每次 run-N.log）
scripts/qa/run-qa-input.sh

# 哨兵 / kill -9
scripts/qa/sentinel_check.sh

# 1440p M03 live ×10（零 area_set_shape_disabled）
scripts/qa/m03_stress_10x.sh
```

## 5. 已知边界

- Windows 的 `APPDATA` 隔离由 `run-smoke.bat` 提供；本版无 Windows 实机，未验证（BLOCKED）。
- `--smoke`/`--qa-input` 仅在 debug 或 `qa` feature 包可用；发布包被拒绝是预期行为。
- 保留最近 5 次仅针对默认 `user://qa_runs`；`BLACKTIDE_QA_ROOT` 指向外部目录时由 wrapper/CI 清理。
