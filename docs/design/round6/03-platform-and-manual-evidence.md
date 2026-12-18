# v0.1.5 平台证据与人工门禁

> 本文覆盖 PLAT-01~04/07：Windows、GPU、音频、人工输入继续按“通过 / 失败 / BLOCKED + 证据 + 缺什么 + 解除条件”记录。
> v0.1.5 新增 4 车、室内样板、M04 白盒、测试隔离，平台/人工证据必须覆盖这些变化；不得用 `70/70` 或 `scripted PASS` 代替平台/人工通过。
> 本文不写实现代码。

---

## 1. 口径

| 状态 | 含义 | README 写法 |
| --- | --- | --- |
| PASS | 目标环境实机跑过，有截图/日志/签字 | “Windows 启动/读档/输入/音频通过” |
| FAIL | 目标环境跑过但未达标 | “Windows 启动失败：…” |
| BLOCKED | 无环境/设备，无法验证 | “Windows BLOCKED：无 Windows 10/11；已做导出检查；未宣称启动通过；解除条件：…” |
| 条件性通过 | 功能可玩，平台项 BLOCKED | “功能可玩；Windows/GPU/音频条件性通过” |

**禁止**：

- 用 zip 结构/导出成功代替 Windows 启动；
- 用 dummy driver 代替音频 25 项；
- 用 llvmpipe 帧率代替 GPU；
- 用 `--qa-input` scripted PASS 代替人工；
- 用 `70/70` 全绿代替平台/人工结论；
- 把 BLOCKED 写成“基本完成”。

---

## 2. 当前基线（v0.1.4）

| 项 | 状态 | 已有证据 | 缺口 |
| --- | --- | --- | --- |
| Linux 启动 | PASS | 实机启动 | — |
| 1280×720 | PASS | 64/64；`actual==requested` | v0.1.5 需复跑 70/70 |
| 1920×1080 | PASS | 64/64；复跑 | v0.1.5 需复跑 70/70 |
| 2560×1440 | PASS | 64/64；复跑 64/64 | v0.1.5 需 70/70 + 10× M03 |
| Windows | **BLOCKED** | exe/pck 导出、zip 完整 | 无 Windows 10/11 实机/VM/云桌面 |
| GPU | **BLOCKED** | llvmpipe 720p 32、1080p 19、1440p 12 | 无 OpenGL 3.3 GPU |
| 音频 | **BLOCKED** | 日志 `ERR_CANT_OPEN`，回退 dummy | 无真实音频输出 |
| 人工 | **BLOCKED** | xdotool `XSendEvent` 可达；真人未验 | 无真实用户完整试玩/签字 |

---

## 3. Windows 验证矩阵（v0.1.5）

| # | 检查 | 操作 | 通过标准 | 证据 |
| --- | --- | --- | --- | --- |
| W-01 | 包完整性 | Windows x86_64 导出；`.exe`+`.pck` | 可启动；无缺 DLL/pck | 目录截图 |
| W-02 | 启动 | Win10/11 双击 | 主菜单；SmartScreen 记录 | 截图 |
| W-03 | 新游戏/输入 | 步行/驾驶/开枪/上下车 | WASD/鼠标/F/E/R/M/Esc/F1/F11 | 录屏 |
| W-04 | 4 车 | van/SUV/帮派/拖车调试生成 + 驾驶 | 四向/碰撞/出口/灯光正常；拖车不挂接 | 截图 |
| W-05 | 室内安全屋 | 进/出/床存档/读档 | 无穿墙/卡门/双玩家 | 截图 |
| W-06 | M04 白盒 | 调试接取→6 阶段→奖励占位 | `main_index` 不变、M05 不解锁 | 截图 |
| W-07 | 存档/读档 | 槽 1/2/3；含室内/4 车 | 恢复正确 | 截图/文件 |
| W-08 | 非 ASCII 路径/DPI | 中文用户名；100/125/150% | 不崩；布局正确 | 截图 |
| W-09 | 音频 | WASAPI 25 项 | 有声；无爆音/循环断裂 | 听测表/录音 |
| W-10 | 30 min | 自由驾驶/任务/室内 | 无崩溃/内存暴涨/坏档 | 任务管理器 |

**通过条件**：W-01~W-10 全部 PASS；无环境则相关项 BLOCKED + 解除条件。

**解除条件**：Windows 10/11 x86_64 实机、VM 或云桌面；可运行 exe+pck；可截图/录屏；可听到音频。

---

## 4. GPU 矩阵（v0.1.5）

| # | 检查 | 操作 | 通过标准 | 证据 |
| --- | --- | --- | --- | --- |
| G-01 | 环境 | 真实 GPU（OpenGL 3.3+） | 非 llvmpipe；驱动/型号可见 | 终端截图 |
| G-02 | 1080p | 自由驾驶 60 s | 中位 ≥30 FPS；p1 ≥20 | FPS 日志/profiler |
| G-03 | 1440p | 自由驾驶 60 s | 中位 ≥24 FPS；p1 ≥16 | FPS 日志/profiler |
| G-04 | 4 车/交通 | van/SUV 交通 + 4 车同屏 60 s | 无异常掉帧/贴图丢失 | profiler/截图 |
| G-05 | 室内/白盒 | 安全屋进出 + M04 白盒 2 波 | 无卡顿/内存暴涨 | profiler |
| G-06 | 对照 | 同 GPU v0.1.4 vs v0.1.5 | 回退 ≤10% | 对照表 |

**通过条件**：G-01~G-06 真实 GPU 数据；只跑 llvmpipe 记 BLOCKED。

**解除条件**：带 OpenGL 3.3 显卡的机器/云 GPU；可运行包；可采样 60 s + profiler。

---

## 5. 音频矩阵（v0.1.5）

### 5.1 前置

- 真实设备：`pactl info`/`aplay -l` 或 Windows 声音设置；`AudioServer.get_driver_name() != "Dummy"`。
- Master/Music/SFX 0%/50%/100%；0% 静音、100% 不削波；重启保持。
- 循环 ambient/engine/siren/music 连续 2 分钟，无可闻接缝。
- 暂停/进出室内/读档不叠音。
- Windows WASAPI 再跑 1~25。

### 5.2 25 项

| # | 资产/触发 | 期望 |
| --- | --- | --- |
| 1 | `shot_pistol.wav` | 清晰单发；距离衰减 |
| 2 | `shot_smg.wav` | 连发不爆音 |
| 3 | `shot_shotgun.wav` | 低频厚；不削波 |
| 4 | `shot_rifle.wav` | 单发/连发正常 |
| 5 | `reload.wav` | 与动画同步 |
| 6 | `hit.wav` | 有反馈；不刺耳 |
| 7 | `hit_wall.wav` | 位置衰减 |
| 8 | `explosion.wav` | 无爆音；远处衰减 |
| 9 | `footstep_0.wav` | 脚步 A |
| 10 | `footstep_1.wav` | 脚步 B |
| 11 | `pickup.wav` | 每次拾取有声 |
| 12 | `cash.wav` | 购买/奖励 |
| 13 | `ui_click.wav` | UI 点击 |
| 14 | `mission_complete.wav` | 与成功面板同步 |
| 15 | `mission_fail.wav` | 与失败/被捕同步 |
| 16 | `death.wav` | 只播一次 |
| 17 | `levelup.wav` | 获得武器 |
| 18 | `thunder.wav` | 与闪屏同步 |
| 19 | `ambient_city.wav` | 循环无缝；室内/暂停处理正确 |
| 20 | `engine.wav` | 4 车（van/SUV/帮派/拖车）引擎随速度变调；停车淡出 |
| 21 | `siren.wav` | 距离衰减；警车消失停 |
| 22 | `rain.wav` | 资产存在但未接入；如实写“未使用” |
| 23 | `music_menu.ogg` | 循环；切场景淡出 |
| 24 | `music_city.ogg` | 循环；通缉切 chase |
| 25 | `music_chase.ogg` | 循环；通缉清零淡回 city |

**通过条件**：25 项全部签字 PASS/FAIL；任何静音/爆音/循环断裂 FAIL；`rain.wav` 如实写未使用。
**解除条件**：真实声卡/耳机/音箱；Linux ALSA/Pulse 或 Windows WASAPI；可录音/回听。

---

## 6. 人工输入矩阵

| 路径 | v0.1.4 结果 | v0.1.5 要求 |
| --- | --- | --- |
| Xvnc 鼠标 | BLOCKED | 仍不依赖；不修环境 |
| xdotool `XSendEvent` | Godot 可达，scripted 抽测 PASS | 只作 scripted；不称真人 |
| Xvfb/Xephyr | v0.1.4 spike PASS | 继续可用；不替代用户 |
| QA Autopilot | 10 条 scripted PASS | 保留；新增 4 车/室内/白盒不替代人工 |
| 用户真机 | BLOCKED/未完整 | **唯一人工口径**：30~45 min 清单 + 签字/录屏 |

**人工通过条件**：
1. 用户完成 [05-user-playtest-checklist.md](05-user-playtest-checklist.md) 关键项；
2. 有签字/录屏/问题清单；
3. 4 车、安全屋、M04 白盒、隔离/正常存档均有记录；
4. 任一 P1 则总体不得写 PASS。

**解除条件**：真实 Windows/Linux 机器或带真实输入输出的云桌面；用户可完成 30~45 分钟试玩。

---

## 7. 平台结论与发布决策

| 功能状态 | 平台状态 | 发布写法 |
| --- | --- | --- |
| PASS | 全部 PASS | “v0.1.5 功能/平台通过” |
| PASS | 部分 BLOCKED | “功能可玩；Windows/GPU/音频条件性通过（BLOCKED：…）” |
| PASS | 平台 FAIL | “功能可玩；平台 FAIL，不建议宣称跨平台完成” |
| 功能 FAIL | 任意 | 不发布/不出包，先修 P0 |

- 平台 BLOCKED 不阻塞“交用户试玩”，但 README 必须写“条件性通过”与解除条件。
- 用户未签字时，人工项记 BLOCKED/未完成；不得写“人工通过”。

---

## 8. BLOCKED 模板

```
项目：Windows 实机启动
状态：BLOCKED
缺少环境：无 Windows 10/11 x86_64 实机/VM/云桌面
已完成：导出成功；zip 结构完整；Linux 包可运行
未宣称：未验证 Windows 启动/读档/输入/音频/DPI
解除条件：准备 Windows VM/云桌面，运行 W-01~W-10
责任人/日期：
```

> 每个 BLOCKED 都按此格式写；没有“缺什么/解除条件”的 BLOCKED 不算合格。
