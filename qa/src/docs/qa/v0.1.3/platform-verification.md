# Blacktide v0.1.3 平台验证表

> 结论口径：只有“实机跑过 + 有证据”才写通过；环境不具备就写 BLOCKED，并写清缺什么。不得用窗口请求成功、dummy 驱动、zip 结构、llvmpipe 帧率代替通过。

| 编号 | 项目 | 要求 | 结论 | 证据 | 缺口 |
| --- | --- | --- | --- | --- | --- |
| PLAT3-01 | Linux 启动 | 主菜单 → 新游戏 → 退出 | PASS | `build/linux/` 实机启动，无脚本错误 | — |
| PLAT3-02 | 1280×720 | actual == requested，55/55 | PASS | `build/smoke-v0.1.3.log` | — |
| PLAT3-03 | 1920×1080 | actual == requested，55/55 | PASS | `build/smoke-1080p.log`，连续两次 | — |
| PLAT3-04 | 2560×1440 | actual == requested，55/55 | PASS | `build/smoke-1440p.log`，xrandr 自定义模式 | — |
| PLAT3-05 | 窗口尺寸重试 | 全屏切窗口后回落默认尺寸时自动重试 | PASS | `smoke_runner.gd` SMOKE_SIZE 分支重试两次 | — |
| PLAT3-06 | 夜间可读性 | 23:30 截图：角色轮廓光、地面提亮、亮窗 | PASS（视觉） | `build/night-v0.1.3/1920x1080/00_night_2330.png` | 无仪器亮度测量 |
| PLAT3-07 | Windows 实机 | 双击 exe 进入主菜单 | **BLOCKED** | 已导出 `build/windows/Blacktide.exe` + `.pck` | 无 Windows 实机 / VM / 云桌面 |
| PLAT3-08 | GPU 1080p 性能 | 中位 ≥ 30 FPS（目标） | **BLOCKED** | llvmpipe 中位 19 | 无 GPU，无法测显卡帧率 |
| PLAT3-09 | GPU 1440p 性能 | 中位 ≥ 24 FPS（目标） | **BLOCKED** | llvmpipe 中位 12 | 同上 |
| PLAT3-10 | 音频 25 项听测 | 25/25 人工打勾 | **BLOCKED** | 日志 `ERR_CANT_OPEN`，回退 dummy | 无真实音频输出设备 |
| PLAT3-11 | 存档路径 | Linux 用户目录可写 | PASS | `~/.local/share/godot/app_userdata/黑潮市：霓虹罪行/` | — |
| PLAT3-12 | 导出完整性 | exe/pck 同目录、run.sh 可执行 | PASS | `build/linux`、`build/windows` | Windows 未运行验证 |

## 解除 BLOCKED 的最小条件

- **Windows**：任一 Windows 10/11 x86_64 环境；运行 exe，确认主菜单、新游戏、存档、退出；记录截图与系统版本。
- **GPU**：OpenGL 3.3 显卡；1080p/1440p 各 60 s 采样，记录中位/p1；同时确认无贴图丢失。
- **音频**：真实输出设备；按 25 项听测表逐项确认（枪声、换弹、脚步、碰撞、爆炸、警笛、UI 点击、任务完成/失败、音乐切换、昼夜环境音等）。
