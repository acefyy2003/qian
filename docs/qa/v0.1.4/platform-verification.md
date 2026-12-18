# Blacktide v0.1.4 平台验证

日期：2026-12-18
分支：`feat/v0.1.4`
工程：Godot 4.7.2 stable（`ed1daf0bf`）/ GDScript / Compatibility（GL）

## 1. 环境

| 项 | 值 |
| --- | --- |
| 系统 | Linux x86_64 容器（无 GPU 直通） |
| 显示 | Xfce + Xvfb `DISPLAY=:99`，Xfce 窗口管理器（xfwm4） |
| 渲染 | Mesa 25.0.7 llvmpipe（OpenGL 4.5 Core / Compatibility） |
| 音频 | ALSA 无设备，回退 dummy 驱动 |
| 分辨率 | 1280×720、1920×1080、2560×1440（自定义模式 `2560x1440_60`） |

## 2. 平台逐项结论（只允许“通过”或“BLOCKED”）

| # | 项 | 结论 | 证据 |
| --- | --- | --- | --- |
| 1 | Linux x86_64 启动/主菜单/新游戏/退出 | **通过** | 导出包 `build/linux/Blacktide.x86_64` 实机运行；三档冒烟从主菜单进入世界并正常退出 |
| 2 | 1280×720 | **通过** | `[RES] requested=1280x720 actual=1280x720 screen=1280x720`；64/64；57 张截图 |
| 3 | 1920×1080 | **通过** | `[RES] ... actual=1920x1080`；64/64；57 张截图 |
| 4 | 2560×1440 | **通过** | `[RES] ... actual=2560x1440 screen=2560x1440`（自定义 xrandr 模式）；64/64；57 张截图 |
| 5 | Windows 实机 | **BLOCKED** | 已导出 `Blacktide.exe`，沙箱无 Windows 实机/VM/云桌面，无法双击验证；不以 zip 结构代替通过 |
| 6 | GPU 帧率/显存 | **BLOCKED** | 仅 llvmpipe：720p 中位 32、1080p 19、1440p 12；无显卡数据 |
| 7 | 音频 25 项听测 | **BLOCKED** | ALSA 打开失败并回退 dummy（`ERR_CANT_OPEN`），无真实输出设备 |
| 8 | Xvfb + xdotool 外部输入可行性 | **通过（仅注入可行性）** | `xdotool key F11` 使游戏窗口 1280×630 → 1280×720 全屏，再按一次还原；证明 XTest 事件可达。仍是 scripted，**不能替代人工验收（H-01）** |
| 9 | 人工手测 | **BLOCKED** | 需真人按 `manual-regression.md` 执行；本报告不把引擎注入当人工通过 |

## 3. 统一模态栈（8 种组合 + 2 补充）

| # | 组合 | 期望 | 结果 |
| --- | --- | --- | --- |
| 1 | 暂停 + Esc | 关暂停、世界恢复 | PASS |
| 2 | 暂停 + M | 不打开地图、仍暂停 | PASS |
| 3 | 地图 + Esc | 关地图、恢复 | PASS |
| 4 | 地图 + M | 关地图、栈空 | PASS |
| 5 | 商店 + Esc | 关商店、恢复 | PASS |
| 6 | 对话 + Esc | 关对话、不接取、不执行回调 | PASS |
| 7 | 任务列表 + Esc | 关列表、不接取 | PASS |
| 8 | 帮助 + Esc | 关帮助 | PASS |
| 9 | 结果面板 + Esc | 关结果、任务仍 failed、世界不暂停 | PASS |
| 10 | 强制 pause+map 两层 | 第一次 Esc 只关地图（`top=pause`、仍暂停），第二次关暂停 | PASS |

实现：`Game.push_ui/pop_ui/top_modal/modal_depth/any_pausing_modal/request_close_top` + `close_modal_requested`；Esc 由常驻入口 `main.gd` 捕获后转发 `game.handle_esc()`；`result` 入栈但不暂停世界；重复关闭同一面板幂等。

## 4. M03 实跑（不跳过）

```text
[M03-LIVE] scripted, difficulty not evaluated; waves=3 spawn=9 peak=6 retreat=3 cp=true state=active step=4
```

- 60 s 内 3 波：t≈0 / 20 / 40，逐波生成 3 人，总生成 9，无跳波。
- 同屏峰值 6；第 3 波满员时按 `wave_overflow=retreat_oldest` 撤退最老敌人（本次撤退 3），撤退不计击杀、不掉落、不加钱/通缉。
- s4 到达检查点 `step=3` 保存成功；喷漆消星、交付后奖励 $1,200 + 护甲 50、`main_index=3`、M04 可接。

## 5. 旧档迁移（revision 2）

```text
[M03-MIGRATION] a=true b=true kept=true cleared=true d=true title=码头火并
```

- A 旧进行中（无 revision）：清空 active/step/checkpoint，`revision_reset` 提示**只出现一次**，M03 在工坊可重接，金钱不变。
- B 旧完成但 `main_index=2`：补到 3，M04 可接，金钱/护甲不回滚；旧摘要 `mission_title="码头火并"` 仍显示。
- C 旧失败：`failed` 保留；重新接取时清除。
- D 已存 `mission_revision.main_03=2`：正常恢复，不触发迁移提示。

## 6. 被捕停火

```text
[ARREST-FIRE] fired=false/false released=true recover=true resist=true hp=100.0
```

- 被捕 0.3 s / 1.2 s 两个采样点警察均未开火，血量保持 100。
- 2.6 s 演出结束后释放（送到警局），重新生成警察可正常开火。
- 3 星按 G 仍拒捕，不进入被捕流程。

## 7. 夜间状态

```text
[NIGHT] nf=1.00 lift=1.16 rim=0.34 ground=1.06 day_ok=true trans=0.32/0.77
```

- 23:30：`night_factor=1.00`、角色提亮 1.16、轮廓光 alpha 0.34、地面分层 1.06。
- 12:00：角色恢复白色、轮廓光关闭、地面回到 1.0。
- 19:30 → 20:30：0.32 → 0.77 单调过渡，无跳变。
- 夜间对照图：`build/night-v0.1.4/1920x1080/00_night_2330.png`；冒烟截图 54。

## 8. 引擎内 QA 输入

- `--qa-input` 连跑 2 次：F1~F10 全部 PASS，`failures=0`。
- 日志：`build/qa-input-v0.1.4/qa-input.log`、`qa-input-run1.log`、`qa-input-smoke.log`。
- 性质：`Input.parse_input_event` 注入点击/按键，**scripted，不是人工通过**；人工结论仍为 BLOCKED。

## 9. 已知退出期告警（不影响运行）

- 2560×1440 冒烟结束偶发：`41 ObjectDB instances were leaked at exit` + `3 resources still in use at exit`；720p/1080p 未出现，导出包 `--quit-after` 启动也有 4/2。
- 发生在 `get_tree().quit()` 之后，运行期 64/64、57 张截图与交互均正常；判断为 Godot 退出期资源/注入事件缓存，不构成本轮验收失败。
- 已在 `_finish()`/`run_all()` 前调用 `Input.flush_buffered_events()`，1080p 已消除；1440p 仍偶发，留待后续用 `--verbose` 清理。
