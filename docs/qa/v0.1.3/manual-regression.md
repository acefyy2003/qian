# Blacktide v0.1.3 手动回归记录（开发自查）

> 说明：本轮由开发侧用“自动冒烟 + 定点截图 + 定点数值断言”完成自查，**没有独立 QA 人员签字**。
> 下表把“已由脚本/截图覆盖”与“仍需 QA 人工确认”分开写，避免把自查当成人签字。

## 1. 状态与 P3（QA-1201 ~ QA-1206）

| 条目 | 自查方式 | 结果 | 证据 |
| --- | --- | --- | --- |
| QA-1201 死亡/失败互斥 | 任务中强制死亡：0.6 s 断言 `_death && !result_panel.visible`；3.6 s 后断言有检查点自动重试且无失败面板；另起无检查点流程断言医院复活后仅失败面板 | PASS | `notify/death` 断言、`30_death_only.png`、`31_after_death_fail.png` |
| QA-1201 死亡取消被捕 | `on_player_died` 先关被捕、不结算罚款（代码路径） | PASS（脚本） | `scripts/game.gd::_on_player_died` |
| QA-1202 被捕免伤 | 被捕 0.4 s 后 `Game.damage_player(999)` 与 `player.take_damage(999)`：生命不变、未死亡、`is_invulnerable()` 为真；被捕正常完成（罚款、通缉清零、释放） | PASS | `32_arrest_invulnerable.png`、冒烟断言 |
| QA-1202 3 星拒捕 | 3 星按 G：不进入被捕、通缉不降 | PASS | 冒烟 `arrest_invulnerable` 末段 |
| QA-1203 迁移提示 | 裸 v1 档（`main_02` active、step=1、无版本）写入槽 2 → 读档：`mission.revision_reset` 恰好 1 次，旧 active 被清空，M01 接管，欢迎提示不重复 | PASS | `29_migration_notice.png`、`notify_before_hud_setup` |
| QA-1204 暂停态标记 i18n | 打开商店（世界暂停）→ 切英文：标记文本为 `Leave the apartment`，无 CJK；切回中文恢复；商店与任务不丢 | PASS | `33_marker_i18n_paused.png` |
| QA-1205 空星底板 | 0 星：5 颗空星均有暗底、底板不与金钱/时间/小地图相交；3 星：前 3 实、后 2 空 | PASS | `34_zero_stars.png`、`wanted_star_backplate` |
| QA-1206 读档面板 | 主菜单/暂停读档：全屏暗底 alpha 0.62，面板底 0.96，关闭后暗底不可见；LOGO 不穿透 | PASS | `35_load_panel_opaque.png`、`save_panel_opaque` |

## 2. 美术 Phase 2A 收尾

| 项 | 自查方式 | 结果 | 证据 |
| --- | --- | --- | --- |
| 五区普通建筑 tile 化 | `building_style.json` 启用 `oldtown/residential/downtown/neon/docks`；样板街区截图无紫色缺图/接缝穿帮 | PASS（视觉） | `01_spawn.png`、`40_docks_tile.png` |
| 回退保留 | `fallback_procedural=true`，缺图退回程序绘制 | PASS（代码） | `city_builder.gd::_try_build_art` |
| 夜间对比 | 23:30：角色 self_modulate 提亮 1.16 + 1.12 倍冷色轮廓、地面按路面/人行道/植被加权 1.04~1.08 提亮、亮窗阈值 0.45 | PASS（视觉） | `build/night-v0.1.3/...` |
| 救护/巴士定点 | 冒烟在主干道确定性生成救护车与巴士，截图肉眼可辨；调试对象不进交通配额、不写存档、权重仍为 3/2 | PASS | `36_ambulance_bus_visual.png` |
| 性能风险 | 720p 软件渲染中位 32（v0.1.2 为 35），1080p 19、1440p 12；无 GPU 不能给显卡结论 | 风险记录 | `smoke-matrix.txt` |

## 3. M03「洗车生意」

| 项 | 自查方式 | 结果 | 证据 |
| --- | --- | --- | --- |
| 六阶段 | 接取 → 夜店后巷 → 抢车（+2 星）→ 仓库到达检查点 → 防守 → 喷漆消星 → 送回工坊 | PASS（脚本） | `37/38/39_*.png`、`m03_full_playthrough` |
| 2 检查点 | s3 进入即存；s4 到达并停稳 1 s 后才存；读档/重试回最近检查点 | PASS（脚本） | 断言 `checkpoint.step == step_index` |
| 奖励与解锁 | +$1,200、护甲 50、`main_index` 2→3、M04 可接 | PASS | `[M03]` 日志行 |
| 迁移 | `revision=2`；旧档中断清 active 并提示；旧完成档修正 `main_index>=3` | PASS（代码 + 冒烟） | `_migrate_mission_revision` |
| 失败分支 | 死亡（检查点重试）、目标车被毁、超时、被捕、离开防守区 8 s | 代码路径 + 部分脚本覆盖 | `mission_manager.gd` |
| 人工全流程试玩 | 未由人工完整试玩一遍（开发侧用脚本推进） | **待 QA** | 需 QA 按 30~45 分钟清单签字 |

## 4. 仍需 QA 人工确认

1. M03 从接取到结算的人工试玩（含失败/重试/被抓/放弃）。
2. 夜间轮廓光与地面提亮的主观可读性（是否过亮/过暗）。
3. 五区 tile 化的远景/近景穿帮与遮挡。
4. Windows 实机、GPU 帧率、25 项音频听测（见 `platform-verification.md`，当前 BLOCKED）。
5. 三档分辨率下 HUD 元素的实际观感（截图已覆盖，仍建议人工过一遍）。
