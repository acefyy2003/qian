# v0.1.2 遗留修复、5 项 UI/文案与世界标签 i18n

> 适用代码基线：`Blacktide-source-v0.1.1.zip`。路径均相对工程根（`res://`）。
> 本文只写“期望行为 / 数据 / UI / 验收 / 回归 / 边界”，不写实现代码。开发可按条目直接拆提交。

---

## 0. 共同前提

### 0.1 本轮不重写的基础设施

以下 v0.1.1 机制继续使用，不另起一套：

| 机制 | 位置 | 本轮用法 |
| --- | --- | --- |
| 模态 UI 计数 | `Game.ui_open / ui_kind / input_blocked` | 世界标签刷新、失败面板、被捕提示继续走同一门控 |
| i18n 注册 | `Loc.bind()` / `Loc.language_changed` | 新增控件继续注册；动态内容用“重建 + key 重译” |
| 存档 v2 | `save_version=2`、`meta/checksum/payload`、`.bak` | 不升 v3；只补摘要 helper、损坏槽三态、M02 结构迁移 |
| 任务检查点 | `MissionManager._save_checkpoint / retry_last_checkpoint` | V111-02/09 复用；不新增第二套检查点 |
| 冒烟 | `scripts/test/smoke_runner.gd` 37 项 | 37 项保留，新增 10 项到 47 项 |

### 0.2 本轮新增/修改的 i18n 键（与 03 文档合并核对）

| key | zh | en | 用途 |
| --- | --- | --- | --- |
| `mission.failed.arrest` | 你被逮捕了 | You were arrested | 任务失败原因 |
| `arrest.busted_hint` | 你已被捕，不要抵抗 | You're under arrest. Don't resist. | 被捕演出 0.3 s 后替换 G 提示 |
| `arrest.release` | 你在警局门口被释放 | Released outside the precinct | 被捕结束通知，替代误用 `arrest.sub` |
| `save.corrupt_recoverable` | 存档损坏，可从备份恢复 | Save corrupted; backup available | 损坏槽状态 |
| `save.corrupt_unrecoverable` | 存档损坏，无法恢复 | Save corrupted; unrecoverable | 损坏槽状态 |
| `save.recover` | 恢复 | Recover | 损坏槽按钮 |
| `mission.retry_none` | 没有可用检查点，请回任务发布点重新接取 | No checkpoint. Return to the mission giver. | 无检查点失败指引 |
| `mission.retry_restart` | 按 R 从任务开头重试 | Press R to restart from the beginning | 可重开任务 |
| `mission.return_giver` | 返回任务发布点重新接取 | Return to the mission giver to restart | HUD 指引/标记 |
| `mission.revision_reset` | 任务结构已更新，请重新接取 | Mission updated. Please accept it again. | M02 旧档迁移通知 |
| `notify.welcome`（改写） | 欢迎来到黑潮市。去涡轮工坊找米卡。 | Welcome to Blacktide. Find Mika at Turbo Works. | 只在新游戏首次进入显示 |

> 旧 `arrest.hint`（按 G 投降）保留，但不再在“已被捕”演出中显示；如果后续做“未触发前的投降提示”再使用。
> 旧 `save.corrupt`、`save.recovered` 保留，分别用于短标签与恢复完成提示。

---

## 1. V111-01（中）存档摘要任务名不随语言切换

| 项 | 内容 |
| --- | --- |
| 现象 | 英文主菜单/读档面板显示 `归乡 · Cash $800 · 0 missions · 2026-12-18 03:47` |
| 根因 | `Game.collect_save_data()` 同时写入 `summary.mission_title_key` 与已本地化的 `summary.mission_title`；`main_menu.gd`、`save_slots_panel.gd` 只读 `mission_title` |
| 关联 | BS-02、G05、I-06 |
| 工作量 | S |
| 任务 | T04 |
| 验收 ID | AC-R3-01 |

### 1.1 期望行为

| 编号 | 行为 |
| --- | --- |
| B01-1 | 所有存档摘要显示必须优先使用 `summary.mission_title_key` + 当前语言重新翻译；不得直接显示保存时的 `mission_title`。 |
| B01-2 | 新增统一 helper：`Loc.save_mission_title(meta)`。回退顺序：`mission_title_key` → 旧 key 映射 → `mission_title`（旧档无 key 时）→ `menu.free_mode`。 |
| B01-3 | 旧 key 映射至少覆盖：`mission.main_01.title` → `mission.m01.title`；`mission.main_02.title` → `mission.m02.title`。其他 `mission.main_03..05` 若没有新 key，保持原 key。 |
| B01-4 | 新存档继续写 `mission_title_key`；`mission_title` 仅作旧版回退/调试，不再作为显示来源。 |
| B01-5 | 主菜单“继续游戏”摘要、读档面板 4 张卡片、安全屋/暂停存档槽摘要全部走同一 helper。 |
| B01-6 | 语言切换时主菜单摘要与已打开的读档面板必须即时刷新；不允许“关闭再开才变”。 |
| B01-7 | 英文摘要格式保持 `Homecoming · Cash $1,200 · 1 mission · 2026-12-18 22:15`；0 条任务用 `0 missions`；自由模式用 `Free Roam`。 |
| B01-8 | 旧 v2 存档若 `mission_title_key` 为空或指向已删除 key，仍显示可读标题；不得出现空字符串或 key 本身。 |

### 1.2 数据与 UI

- **存档结构不新增字段**；继续使用 `meta.summary.mission_title_key`、`meta.summary.mission_title`。
- **不改 `save_version`**；旧档读取后不强制回写，只有下次保存时自然更新。
- 主菜单摘要：`main_menu.gd::_refresh_save_info()`。
- 读档/存档卡片：`save_slots_panel.gd::_card()`。
- i18n helper：`scripts/core/loc.gd`。
- 涉及键：`menu.free_mode`、`menu.save_info`、`menu.mission_count_one/other`。

### 1.3 实现边界（不要做）

- 不要为了摘要翻译重写整个存档结构；不要新增 `save_version=3`。
- 不要删除旧 `mission.main_02.*` 词条；本轮保留给旧档回退，v0.1.3 再清理。
- 不要在摘要里显示“当前语言的任务标题”而不是“存档保存时的任务”；必须用 key 重译。
- 不要把 `mission_title` 从存档里移除；旧档仍需要回退。

### 1.4 验收标准（AC-R3-01）

| 步骤 | 断言 |
| --- | --- |
| 1. 新游戏完成 M01，保存到槽 1；主菜单切 EN | 摘要显示 `Homecoming · Cash ... · 1 mission · ...`；无“归乡” |
| 2. 切回中文 | 摘要显示“归乡”；无 `Homecoming` |
| 3. 连续切中→英→中→英 3 次 | 摘要每次同步；无截断/重叠/空值；按钮宽度不跳变 |
| 4. 打开读档面板，切换语言 | 4 张卡片任务名全部同步；已打开面板不关闭 |
| 5. 用 v0.1.1 旧档（`mission_title_key=mission.main_02.title`）读取 | 英文显示 `First Job`；中文显示“第一单”；不显示“收账” |
| 6. 旧档 `mission_title_key` 为空、`mission_title=归乡` | 英文界面仍显示“归乡”（可读回退），不显示空字符串/key |
| 7. 自由模式存档 | 中文“自由模式”/英文 `Free Roam` |
| 8. 冒烟 | `save_summary_i18n` PASS |

### 1.5 回归点

- 存档槽 1/2/3 独立、自动槽只读、`.bak` 恢复、v1 迁移、载具/检查点读档全部不受影响。
- 主菜单“继续游戏”仍读取最近有效存档；摘要只影响显示，不影响 `latest_save_slot()`。
- 英文 `1 mission / N missions`、`$1,200` 千分位、`YYYY-MM-DD HH:MM` 保持。
- 存档面板覆盖/删除二次确认不被摘要刷新打断。

---

## 2. V111-02（中）任务进行中被捕不终止任务

| 项 | 内容 |
| --- | --- |
| 现象 | 任务中 1 星按 G 被捕，2.6 s 后传送到警局；HUD 仍显示任务计时，约 30 s 后以 `timeout` 失败 |
| 根因 | `game.gd::_finish_arrest()` 只扣款/清通缉/回警局，不通知 `MissionManager`；`mission_manager.gd::_process()` 只在 `Game.arresting` 时暂停计时，演出结束继续计时 |
| 关联 | BS-06、BS-05、G04 |
| 工作量 | M |
| 任务 | T05 |
| 验收 ID | AC-R3-02 |

### 2.1 期望行为（状态顺序必须严格）

| 编号 | 行为 |
| --- | --- |
| B02-1 | 被捕开始时（`_begin_arrest` 设置 `Game.arresting=true` 后），立即通知 `MissionManager`：若当前有 active 任务，任务进入“被捕失败”流程。 |
| B02-2 | 被捕开始时立即停止任务总计时与阶段计时；被捕演出 2.6 s 内计时不得减少；演出结束后也不得恢复该任务计时。 |
| B02-3 | 任务失败原因固定为 `arrest`，失败文案 `mission.failed.arrest`；不得出现 `timeout`、`death`、`vehicle_destroyed` 作为最终原因。 |
| B02-4 | 失败结算（HUD 面板、目标清空、标记清空）在警局释放后统一展示；被捕演出期间只显示被捕面板，不叠加失败面板。 |
| B02-5 | 释放后：若有检查点，失败面板显示“按 R 从最近检查点重试”；若无检查点，显示“返回任务发布点重新接取”，任务标记指向发布点。 |
| B02-6 | 重试顺序必须是“先完成警局释放，再允许重试”；不得在 `Game.arresting=true` 时把玩家拉回任务点。 |
| B02-7 | 被捕失败后，任务不会继续推进、不会继续生成敌人/拾取物、不会触发超时；HUD 不再显示倒计时。 |
| B02-8 | 3 星以上拒捕逻辑不变：按 G 只加通缉、不进入被捕、不失败任务。 |
| B02-9 | 无 active 任务时被捕：只走原罚款/释放流程，不显示任务失败面板。 |
| B02-10 | `fail_mission` 必须幂等：同一帧内“被捕 + 超时/死亡/载具被毁”组合只结算一次，被捕优先。 |

### 2.2 建议的状态流转（开发按此实现，不写代码）

```
active
  ├─ _begin_arrest：Game.arresting=true
  │     └─ MissionManager.on_arrest_started()
  │           ├─ 停止 _time_left / _step_time_left
  │           ├─ state = "failed_pending_release"
  │           ├─ 清 objective/marker/dialog
  │           ├─ 记录 failure_reason = "arrest"
  │           └─ 保留 _retry（检查点）
  ├─ 2.6 s 被捕演出
  └─ _finish_arrest：Game.arresting=false
        └─ MissionManager.on_arrest_finished()
              ├─ state = "failed"
              ├─ 显示失败面板（reason=arrest）
              ├─ 有 _retry：显示 R 重试
              └─ 无 _retry：显示回发布点/重新接取
```

### 2.3 数据与 UI

- **不新增任务字段**；被捕失败原因走 i18n `mission.failed.arrest`。
- `MissionManager` 增加“被捕开始/结束”入口；`Game` 在 `_begin_arrest` / `_finish_arrest` 调用。
- HUD：被捕面板与任务失败面板互斥；失败面板在释放后出现。
- 失败面板按钮/提示：
  - 有检查点：`R`/“从检查点重试”；
  - 无检查点：`mission.retry_none` + `mission.return_giver`；
  - 关闭面板不删除失败状态，HUD 仍保留“回发布点”指引（见 §8）。
- 涉及键：`mission.failed.arrest`、`mission.retry_hint`、`mission.retry_none`、`mission.return_giver`、`arrest.release`。

### 2.4 实现边界

- 不要把“被捕”实现成“玩家死亡”：不扣两次钱、不进医院、不触发 `on_player_death`。
- 不要在 `_finish_arrest` 里直接调用 `retry_last_checkpoint()`；重试必须由玩家输入触发。
- 不要清除 `failed` 列表里的任务 ID；它用于统计/提示，但 `available_for` 仍允许重新接取。
- 不要改变 1~2 星可捕、3 星拒捕的既有阈值。

### 2.5 验收标准（AC-R3-02）

| 步骤 | 断言 |
| --- | --- |
| 1. 接 M02，到 s3 抢车后升 1 星，按 G | 进入被捕演出；任务 HUD 倒计时立即停止；2.6 s 内数字不变 |
| 2. 演出结束、警局释放 | 失败面板显示“你被逮捕了”；原因为 `arrest`；无 `时间耗尽` |
| 3. 释放后等待 40 s | 任务不再计时、不出现 timeout、不生成敌人、不推进目标 |
| 4. 有检查点（M02 s3/s4） | 面板显示 R 提示；按 R 回到检查点；玩家位置/血量/护甲/通缉/任务载具正确 |
| 5. 无检查点（M01 s2 / M02 s1-s2） | 面板显示“返回任务发布点重新接取”；任务标记指向发布点；回发布点可重新接取 |
| 6. 任务中 3 星按 G | 只加通缉，不进入被捕，不失败任务 |
| 7. 无任务时被捕 | 只罚款/释放；无任务失败面板 |
| 8. 被捕与超时同帧模拟 | 只结算一次，最终原因为 `arrest` |
| 9. 冒烟 | `arrest_fails_mission` PASS |

### 2.6 回归点

- 普通被捕（无任务）：罚款 10%、通缉清零、警局释放、3 s 保护不变。
- 死亡：任务死亡仍走 `death` 失败/检查点重试，不进医院；自由模式死亡仍进医院扣款。
- 载具被毁：仍走 `vehicle_destroyed` 失败。
- 警车部署、警员逮捕状态、3 星拒捕、通缉衰减不变。
- 存档/读档：被捕失败后保存/读取不恢复 active 任务；检查点字段保留。

---

## 3. V111-03（低）被捕面板残留 “Press G to surrender”

| 项 | 内容 |
| --- | --- |
| 现象 | 已被捕演出底部仍显示“Press G to surrender”，与状态矛盾 |
| 根因 | `hud.gd::_draw()` 在 `_arrest` 全程绘制 `arrest.hint` |
| 工作量 | S |
| 任务 | T05 |
| 验收 ID | AC-R3-03 |

### 3.1 期望行为

| 编号 | 行为 |
| --- | --- |
| B03-1 | 被捕演出开始 0~0.3 s：可以显示“你已被捕”标题与罚款信息；不得显示“按 G 投降”。 |
| B03-2 | 0.3 s 后：底部提示切换为 `arrest.busted_hint`（你已被捕，不要抵抗）；不再显示任何 G 键提示。 |
| B03-3 | 被捕面板关闭时重置计时与提示状态；下一次被捕仍从 0 s 开始。 |
| B03-4 | 中英切换时被捕面板标题/罚款/提示同步；不出现中英混排。 |
| B03-5 | 被捕面板不显示交互准星、武器 HUD、抢劫提示。 |

### 3.2 数据与 UI

- `HUD.show_arrest()` 记录开始时间；`_process` 累计 `_arrest_t`；`_draw` 根据 `_arrest_t >= 0.3` 选择文案。
- 新增 `arrest.busted_hint`；`arrest.hint` 不再用于被捕演出。
- 罚款金额继续用 `arrest.sub`；释放通知改用 `arrest.release`，避免“释放后还说罚款已清零”。

### 3.3 验收标准

| 步骤 | 断言 |
| --- | --- |
| 1. 1 星按 G | 前 0.3 s 无“Press G/按 G”；0.3 s 后显示“你已被捕，不要抵抗” |
| 2. 演出全程截图 | 底部无 G 提示；标题/罚款/提示三层不重叠 |
| 3. 切英文再被捕 | 英文提示正确；无中文残留 |
| 4. 连续被捕两次 | 第二次仍从 0 s 开始，不残留上一次文本 |

### 3.4 回归点

- 被捕标题/罚款/释放流程不变；3 星拒捕提示 `arrest.resisted` 不变。
- F1 帮助里“G 投降”仍保留（这是操作说明，不是被捕面板）。

---

## 4. V111-04（低）损坏槽显示 Empty、Load/Delete 仍可点

| 项 | 内容 |
| --- | --- |
| 现象 | 损坏存档槽 UI 显示 “Empty slot”，Load/Delete 仍可点；实际可从 `.bak` 恢复；日志刷 3 次 `Parse JSON failed` |
| 根因 | `Game.save_info()` 只读主档；主档损坏时返回空，`save_slots_panel.gd` 正文回退到 `save.empty`；`_read_json` 每次解析失败都打错误 |
| 工作量 | M |
| 任务 | T04 |
| 验收 ID | AC-R3-04 |

### 4.1 期望行为

| 编号 | 行为 |
| --- | --- |
| B04-1 | 新增存档探测 `save_probe(slot)`，返回四态：`missing / valid / recovered / corrupt`。 |
| B04-2 | `missing`：主档与 `.bak` 都不存在；卡片显示“空槽位”；Load/Delete 禁用。 |
| B04-3 | `valid`：主档存在且 checksum 通过；卡片显示正常摘要。 |
| B04-4 | `recovered`：主档损坏/缺失，但 `.bak` 通过校验；卡片显示“存档损坏，可从备份恢复”+ `.bak` 的摘要/时间；按钮显示“恢复”。 |
| B04-5 | `corrupt`：主档存在且 `.bak` 也无效；卡片显示“存档损坏，无法恢复”；Load 禁用；Delete 可点但必须二次确认。 |
| B04-6 | `save_info(slot)` 在主档无效时回退读取 `.bak`，并带 `source=main/bak` 标记；UI 不得再把可恢复档显示为 Empty。 |
| B04-7 | 点击“恢复”：先读取 `.bak` 并成功进入游戏/完成读取；成功后把 `.bak` 原子复制为主档，并在面板显示“已从备份恢复存档”。读取失败则不覆盖主档。 |
| B04-8 | 同一槽位在一次会话内只解析一次失败日志；不得每次 rebuild 都刷 `Parse JSON failed`。 |
| B04-9 | 自动槽 0 也适用三态；自动槽不可手动写入、不可删除，但可恢复。 |
| B04-10 | 损坏槽不得阻止“新游戏”入口；主菜单仍可开始新游戏。 |
| B04-11 | 删除损坏槽必须二次确认；删除后卡片变为 `missing`。 |

### 4.2 UI 文案与动作矩阵

| 状态 | 状态标签 | 摘要正文 | 主按钮 | 删除 |
| --- | --- | --- | --- | --- |
| missing | `save.empty` | `save.empty` | 禁用 | 隐藏 |
| valid | 自动槽/空 | 任务名·金钱·时长·时间 | 读取/保存/覆盖 | 手动槽可删（二次确认） |
| recovered | `save.corrupt_recoverable` | `.bak` 的任务名·金钱·时长·时间 | `save.recover` | 手动槽可删（二次确认） |
| corrupt | `save.corrupt_unrecoverable` | 不显示 Empty；显示损坏说明 | 禁用 | 手动槽可删（二次确认） |

### 4.3 数据与 UI

- `scripts/core/game.gd`：`save_probe`、`save_info` 回退、`restore_from_backup`、解析缓存/静默日志。
- `scripts/ui/save_slots_panel.gd`：按四态渲染；恢复按钮；删除确认。
- `scripts/ui/main_menu.gd`：`latest_save_slot()` 仍只选 `valid/recovered`；损坏槽不参与“继续游戏”。
- 新增键：`save.corrupt_recoverable`、`save.corrupt_unrecoverable`、`save.recover`。
- 复用：`save.corrupt`、`save.recovered`、`save.corrupt_hint`、`save.delete_confirm`、`save.readonly`。

### 4.4 实现边界

- 不要自动用 `.bak` 覆盖主档；只有玩家点“恢复”且读取成功后才提升。
- 不要把 `corrupt` 当 `missing`；不要允许直接 Load 不可恢复档。
- 不要删除 `.bak` 来“清理”损坏档；删除操作必须同时删主档与 `.bak`，且二次确认。
- 不要改变 checksum 算法或 v1 迁移。

### 4.5 验收标准（AC-R3-04）

| 步骤 | 断言 |
| --- | --- |
| 1. 删除槽 3 主档但保留 `.bak` | 卡片显示“可恢复”，不是 Empty；按钮“恢复”；摘要来自 `.bak` |
| 2. 点击恢复 | 成功进入/读取；主档被恢复；提示“已从备份恢复存档” |
| 3. 主档与 `.bak` 都改坏 | 显示“无法恢复”；Load 禁用；Delete 可点且二次确认 |
| 4. 空槽 | 显示“空槽位”；Load/Delete 禁用/隐藏 |
| 5. 自动槽 0 损坏 + `.bak` 有效 | 显示可恢复；无手动写入按钮；无删除按钮 |
| 6. 连续打开/关闭读档面板 3 次 | 不再刷 3 次 `Parse JSON failed`；日志每槽最多 1 次 |
| 7. 切中英文 | 三态标签/按钮/摘要同步 |
| 8. 冒烟 | `save_probe_corrupt` PASS |

### 4.6 回归点

- 正常槽读取/保存/覆盖/删除不受影响。
- `.bak` 自动恢复（蓝屏/断电模拟）仍可用；`save_bak_recover`、`save_v1_migration` 保持 PASS。
- 自动槽只读、`save_0` 自动保存触发不变。
- 主菜单“继续游戏”不会选到不可恢复槽。

---

## 5. V111-05（低）世界建筑/POI/任务标记名不随语言刷新

| 项 | 内容 |
| --- | --- |
| 现象 | 英文商店截图中仍出现“南湾阁楼/离开公寓”；重载场景后才变 `Beach Loft/Leave the apartment` |
| 根因 | HUD 目标/任务标记保存的是已翻译字符串；商店标题在打开时翻译一次；只有建筑 label 有重译逻辑 |
| 工作量 | M |
| 任务 | T07 |
| 验收 ID | AC-R3-08 |

### 5.1 期望行为

| 编号 | 行为 |
| --- | --- |
| B05-1 | 所有世界/任务文本保存 **i18n key**，不保存已翻译字符串；显示时用当前语言 `Loc.t`。 |
| B05-2 | 建筑 POI 招牌：`BuildingNode` 保存 POI name key；`Loc.language_changed` 时重译并 `queue_redraw`。 |
| B05-3 | 任务标记：`MissionMarker` 保存目标文本 key；绘制时按当前语言翻译，或在语言变化时重译。 |
| B05-4 | HUD 目标：`MissionManager.current_objective()` / `current_title()` 按 key 翻译；HUD 每帧读取，语言切换后立即变。 |
| B05-5 | 商店标题/商品名/按钮：切换语言时重建商店面板（保留已购买/买不起/滚动位置按现有能力）；标题不能停留在旧语言。 |
| B05-6 | 任务列表、对话当前行、结果面板、失败面板：语言切换时重建/重译；对话不得跳行、不得丢失当前进度。 |
| B05-7 | 地图上的 POI 名称、任务标记名随语言变化；地图打开时切换也要即时更新。 |
| B05-8 | 英文世界内不得出现中文（品牌名/专有名词除外）；中文世界内不得出现英文句子。 |
| B05-9 | 语言切换不重建整个世界、不重置任务、不解除暂停、不触发自动存档。 |

### 5.2 具体改造边界

| 对象 | 现状 | 本轮要求 |
| --- | --- | --- |
| `BuildingNode` | `data.label` 在 `CityBuilder` 中已是翻译值，语言变化时重译 | 改为保存 key；`set_label_key()`；`_on_language_changed` 重译并重绘 |
| `MissionMarker` | `label` 是 `Loc.t(obj)` 结果 | 保存 `label_key`；绘制时 `Loc.t(label_key)`，或监听语言变化 |
| `HUD._objective` | `missions.current_objective()` 已是翻译值，但 `set_objective` 可能被直接写死 | 统一用 `set_objective_key` 或每帧从 mission 读 key；不得缓存旧语言 |
| `HUD` 商店 | `open_shop` 打开时翻译 | `Loc.language_changed` 时若商店可见则重建；保留购买状态 |
| `HUD` 对话 | 当前行翻译后存 `dialog_text` | 保存 `_dialog_key`；语言变化时重设当前行，不推进 `_dialog_idx` |
| `HUD` 结果/失败 | `result_title/sub` 存翻译值 | 保存 `mission_title_key` + `failure_reason_key`；语言变化时重建 |
| `HUD` 任务列表 | 打开时翻译 | 语言变化时 `rebuild` 当前列表；保留可接任务集合 |
| `PoiMarker` | 不画名字 | 无需改；地图名字由 HUD 每帧 `Loc.t` 已正确，验收覆盖 |

### 5.3 数据与 UI

- **不新增词条**；复用现有 `poi.*`、`mission.*`、`shop.*`、`hud.*`。
- 旧 `mission.main_02.*` 与新 `mission.m02.*` 的映射见 §1。
- 新增/修改：`city_builder.gd`、`building_node.gd`、`mission_marker.gd`、`mission_manager.gd`、`hud.gd`。
- 语言切换监听统一挂在 `Loc.language_changed`；控件释放后弱引用失效，不报错。

### 5.4 实现边界

- 不要通过 `reload_current_scene()` 实现刷新；会丢任务/暂停/商店状态。
- 不要每帧重建建筑/商店；只在 `language_changed` 时重建一次。
- 不要把 POI 名称写进 `city.json` 的 `name` 字段作为显示文本；`name` 继续当 key。
- 不要改 `Loc` 的 JSON 结构；只加 helper。

### 5.5 验收标准（AC-R3-08）

| 步骤 | 断言 |
| --- | --- |
| 1. 新游戏，M01 s1，站在公寓外切 EN | HUD 目标 `Leave the apartment`；任务标记 `Leave the apartment`；无“离开公寓” |
| 2. 切回中文 | 全部中文；无英文残留 |
| 3. 站到 POI 建筑旁切 EN | 建筑招牌英文；地图 POI 名称英文；HUD 交互提示英文 |
| 4. 打开商店切 EN→中→EN | 商店标题/商品/按钮每次同步；已购买/买不起状态保持；不关闭面板 |
| 5. 打开任务列表切语言 | 列表标题/任务名/简介/接取按钮同步；可接任务不丢 |
| 6. 对话进行中切语言 | 当前行立即切换；行号不变；继续 E 后从下一行继续 |
| 7. 失败面板打开时切语言 | 标题/原因/重试提示同步；无中英混排 |
| 8. 地图打开时切语言 | 标题/POI 名/图例同步；世界仍冻结 |
| 9. 切换 3 次 | 无空值、无截断、无重叠；任务/暂停/商店状态不变 |
| 10. 冒烟 | `world_labels_i18n` PASS |

### 5.6 回归点

- 建筑/POI 标记位置、碰撞、招牌颜色不变。
- 任务目标推进、标记跟随、地图标记不变。
- 商店购买、任务接取、对话推进、暂停/地图门控不变。
- 中文缺字回退仍生效；新增英文不超按钮宽度。

---

## 6. V111-06（低）暂停/设置中 F11 无效

| 项 | 内容 |
| --- | --- |
| 现象 | 暂停/设置界面按 F11 无效；必须先继续游戏 |
| 根因 | `game.gd::_unhandled_input()` 处理 F11，但暂停时 game 节点随树暂停，收不到输入 |
| 工作量 | S |
| 任务 | T06 |
| 验收 ID | AC-R3-05 |

### 6.1 期望行为

| 编号 | 行为 |
| --- | --- |
| B06-1 | 主菜单、游戏中、暂停、设置、存档槽、商店、地图、对话、失败/被捕面板中，F11 都可切换全屏/窗口。 |
| B06-2 | 切换后 `Cfg.settings.fullscreen` 持久化；重启保持。 |
| B06-3 | 一次按键只切换一次；不得出现“按下切换、抬起又切回”。 |
| B06-4 | 全屏/窗口切换不解除暂停、不关闭面板、不重置 UI 门控。 |
| B06-5 | 切换后 1 帧内完成；不出现黑屏卡死；窗口尺寸变化后 HUD 仍按锚点重排。 |
| B06-6 | `Esc`/`F1`/`M` 的既有行为不变。 |

### 6.2 数据与 UI

- 将 F11 处理移到始终处理的入口节点（例如 `main.gd` 设 `PROCESS_MODE_ALWAYS`，或独立输入节点）；`game.gd` 删除重复处理。
- `Cfg.apply_settings()` 已是实际切换窗口模式的入口；F11 只改设置。
- 不新增 i18n；设置面板的“全屏”标签继续走 `Loc.bind`。

### 6.3 验收标准

| 步骤 | 断言 |
| --- | --- |
| 1. 游戏中按 F11 | 全屏；再按回窗口；各 1 次 |
| 2. 暂停菜单按 F11 | 全屏；暂停仍保持；Resume 后世界仍暂停直到继续 |
| 3. 设置面板按 F11 | 全屏；设置面板不关闭；滑杆值不变 |
| 4. 存档槽/商店/地图打开时 F11 | 正常切换；面板不关闭 |
| 5. 主菜单按 F11 | 正常切换 |
| 6. 重启游戏 | 全屏状态保持 |
| 7. 冒烟 | `fullscreen_any_ui` PASS |

### 6.4 回归点

- `Esc` 暂停/关闭面板、`M` 地图、`F1` 帮助不被 F11 抢占。
- 全屏后鼠标坐标/准星仍正确；HUD 四角锚点不越界。
- 设置面板全屏开关与 F11 状态一致，不互相覆盖。

---

## 7. V111-08（低）每次读档/回游戏都弹欢迎提示

| 项 | 内容 |
| --- | --- |
| 现象 | 每次创建游戏场景（读档、返回游戏）都弹 “Welcome to Blacktide. Find Chen at the Neon Club.”；文案与当前 M01 不符 |
| 根因 | `game.gd::_ready()` 无条件 `Game.say(notify.welcome)`；`main.gd` 未区分 new/load/reload |
| 工作量 | S |
| 任务 | T06 |
| 验收 ID | AC-R3-06 |

### 7.1 期望行为

| 编号 | 行为 |
| --- | --- |
| B07-1 | 只有“新游戏首次进入世界”显示一次欢迎提示；同一会话内不重复。 |
| B07-2 | 读档、继续游戏、场景重载、从菜单返回游戏都不显示欢迎提示。 |
| B07-3 | 欢迎文案与 M01 当前目标一致：去涡轮工坊找米卡；不再提“霓虹夜店/老陈”。 |
| B07-4 | 欢迎提示是普通通知，不阻断输入、不暂停世界、不改变任务状态。 |
| B07-5 | 语言切换后，如果提示还在显示，文案同步；已消失则不重弹。 |
| B07-6 | 新游戏但 M01 已在存档中完成（例如调试/测试）时，不显示 M01 欢迎；用当前目标或自由模式提示。 |

### 7.2 数据与 UI

- `Game` 增加会话来源：`new_game / load / reload / menu`；`Game.welcome_shown` 会话标记。
- `main.gd::_start_new` 设 `new_game`；`_continue_game/_load_slot` 设 `load`；`_reload_game` 设 `reload`。
- `game.gd::_ready()` 只在 `new_game` 且未显示时 `Game.say("notify.welcome")`。
- 改写 `notify.welcome` 中英文（见 §0.2）。
- 通知颜色沿用 `Cfg.ACCENT`。

### 7.3 验收标准

| 步骤 | 断言 |
| --- | --- |
| 1. 新游戏 | 进入世界后显示一次“去涡轮工坊找米卡”；5 s 后消失 |
| 2. 读档 | 不显示欢迎提示 |
| 3. 暂停→返回主菜单→继续游戏 | 不显示欢迎提示 |
| 4. 读档后重载场景（如修改设置/语言） | 不显示欢迎提示 |
| 5. 新游戏后切语言，提示仍在 | 提示同步英文；不重复弹 |
| 6. 冒烟 | `welcome_once` PASS |

### 7.4 回归点

- 其他通知（任务开始、存档、抢劫、通缉）不被抑制。
- `Game.say` 的通知队列/最多 5 条不变。
- 读档后的保护期、载具恢复、时间/天气不受影响。

---

## 8. V111-09（低）M01 早期失败无检查点、面板消失、无指引

| 项 | 内容 |
| --- | --- |
| 现象 | M01 s2 超时后失败面板短暂出现，目标清空；没有“去车库重接”的指引；主线看似卡死 |
| 根因 | `fail_mission()` 把 state 设为 idle、清空 active/step；结果面板 5 s 自动消失；没有“无检查点”分支 |
| 工作量 | M |
| 任务 | T06 |
| 验收 ID | AC-R3-07 |

### 8.1 期望行为

| 编号 | 行为 |
| --- | --- |
| B08-1 | 任务失败后进入 `state="failed"`，不是 idle；失败面板与指引持续到玩家操作，不自动 5 s 消失。 |
| B08-2 | 有检查点：HUD/面板显示 `mission.retry_hint`，按 R 或按钮从检查点重试。 |
| B08-3 | 无检查点：HUD/面板显示 `mission.retry_none` + `mission.return_giver`；任务标记指向发布点（M01 为涡轮工坊）。 |
| B08-4 | 无检查点时，玩家回到发布点可重新接取该任务；`available_for` 不得因 `failed` 列表而拒绝。 |
| B08-5 | 重新接取后清除该任务的 failed 标记与旧检查点，从任务第一步重新开始；已完成任务/奖励不回滚。 |
| B08-6 | 失败面板关闭（Esc/按钮）后，HUD 仍保留“回发布点”目标与标记，直到重接/放弃/其他任务开始。 |
| B08-7 | 失败状态下不刷随机事件、不启动新主线、不播任务计时；世界 AI 正常但任务不推进。 |
| B08-8 | 失败原因文本正确：`timeout / death / vehicle_destroyed / arrest / abandoned / exploded`，不得空字符串。 |
| B08-9 | 成功面板仍可在 5 s 后自动消失；只有失败面板改为持久。 |
| B08-10 | 放弃任务仍可从暂停菜单执行；放弃后回到可接取，不扣钱、不改变 `main_index`。 |

### 8.2 失败面板与 HUD 规格

| 区域 | 内容 |
| --- | --- |
| 标题 | `mission.failed_title`（失败） |
| 副标题 | 任务名 + `mission.failed.<reason>` |
| 主提示 | 有检查点：`mission.retry_hint`；无检查点：`mission.retry_none` |
| 次提示 | 无检查点：`mission.return_giver` + 发布点名（M01 涡轮工坊） |
| 操作 | 有检查点：R/按钮重试；无检查点：按钮“关闭”/Esc；回发布点后 E 重接 |
| 标记 | 有检查点：检查点目标；无检查点：发布点 |
| 持久性 | 失败面板不自动消失；成功面板保持 5 s |

### 8.3 数据字段

- `missions.json` 可选字段：
  - `retry_from_start`：无检查点时是否允许 R 从第一步重开；本轮 M01/M02 默认 `false`，保持“回发布点”语义。
  - `return_poi`：失败后指引的 POI；缺省用 `giver`。
- `mission_state` 继续使用 `failed` 数组；新增 `failure_reason`（临时状态，不必入档）与 `failed_return_poi`（可选入档，用于读档后继续指引）。
- 不新增检查点格式；沿用 `_retry` 的 `mission/step/progress/player_pos/health/armor/wanted/vehicles`。

### 8.4 实现边界

- 不要把失败面板做成“永远不能关”；必须允许关闭并保留 HUD 指引。
- 不要自动把玩家传送到发布点；只给标记和提示。
- 不要用 `reload_scene` 清理失败状态；会丢存档/载具。
- 不要给失败状态启动 ambient `_try_ambient()`；只在 idle 触发。
- 不要改变成功结算/奖励/自动存档。

### 8.5 验收标准（AC-R3-07）

| 步骤 | 断言 |
| --- | --- |
| 1. M01 s2 超时 | 失败面板出现且 10 s 后仍在；原因“时间耗尽” |
| 2. 无检查点 | 显示“返回涡轮工坊重新接取”；任务标记在涡轮工坊；HUD 目标不空 |
| 3. 回到涡轮工坊按 E | 任务列表出现 M01；可重新接取；从 s1 开始 |
| 4. 重接后 | failed 标记清除；旧检查点清除；奖励/已完成不回滚 |
| 5. 关闭失败面板 | HUD 仍显示回发布点目标；标记仍存在 |
| 6. M02 s4 载具被毁 | 有检查点，显示 R 提示；按 R 从 s4 恢复；目标车/位置/血量正确 |
| 7. 失败状态等待 60 s | 不刷随机事件、不自动接新任务、不出现 timeout 叠加 |
| 8. 成功任务 | 结果面板 5 s 后消失；不进入 failed 状态 |
| 9. 冒烟 | `mission_fail_guidance` PASS |

### 8.6 回归点

- 检查点重试 `mission_checkpoint_retry` 仍 PASS。
- 任务死亡不进医院 `mission_death_no_hospital` 仍 PASS。
- 放弃后可重接 `mission_abandon_reavailable` 仍 PASS。
- M01 8 阶段全流程、M02 新 5 阶段全流程不受影响。
- 暂停菜单“放弃任务”按钮可用性不变。

---

## 9. 五项 UI/文案的合并验收顺序

> 这五项互相有依赖：先做摘要/损坏槽（T04），再做被捕（T05），再做 F11/欢迎/失败指引（T06），最后做世界标签（T07）。不要并行改同一个 HUD 文件导致冲突。

| 顺序 | 项 | 前置 | 完成标志 |
| --- | --- | --- | --- |
| 1 | V111-01 摘要 i18n | 无 | 中英摘要同步；旧档回退 |
| 2 | V111-04 损坏槽 | V111-01（同一存档 UI） | 四态正确；恢复可用；无 Empty |
| 3 | V111-02 被捕失败 | 无 | 任务被终止；无 timeout |
| 4 | V111-03 被捕提示 | V111-02（同一演出） | 0.3 s 后无 G |
| 5 | V111-06 F11 | 无 | 任意 UI 可全屏 |
| 6 | V111-08 欢迎 | 无 | 只新游戏一次 |
| 7 | V111-09 失败指引 | V111-02（失败状态复用） | 面板持久；回发布点可重接 |
| 8 | V111-05 世界标签 | V111-01（key/helper 统一） | 中英世界无残留 |

---

## 10. 本轮不修的相邻问题（明确边界）

| 编号 | 问题 | 处理 |
| --- | --- | --- |
| V111-07 | 设置开关热区 8 px、对比度偏低 | P1；本轮不改主题尺寸，避免与 2A UI 截图冲突 |
| V111-10 | 37 FPS 极短左键点击丢失 | P1；需要射击输入事件化，单独回归 |
| V111-15 | 新游戏 19:45 / 昼夜 15 分钟 | P1；与夜间美术验收耦合，本轮不动 |
| V111-12 | 720/1080/1440 截图数量/命名不一致 | P2；本轮只保证每档 26 张、命名一致，不做历史资产清洗 |
| V111-14 | S01/S02/R02 手动长跑 | P1；本轮只要求 M02 手动全流程，其余靠 37 项冒烟回归 |
