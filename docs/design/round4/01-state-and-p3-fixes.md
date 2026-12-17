# v0.1.3 状态时序修复与 P3 视觉/i18n

> 本文覆盖 v0.1.2 遗留的 3 个 P2（QA-1201/1202/1203）与 3 个 P3（QA-1204/1205/1206）。
> 目标不是“加功能”，而是把状态优先级、伤害门控、通知顺序和三个低级视觉残留收口；所有改动都必须可回归、可截图、可自动断言。
> 本文只写期望行为、数据/UI、验收与回归，不写实现代码。

---

## 0. 总原则

### 0.1 状态优先级（本轮唯一口径）

**死亡 > 被捕 > 任务失败 > 普通模态（商店/地图/对话/暂停/存档/设置/帮助）。**

| 状态 | 显示 | 不应同时显示 |
| --- | --- | --- |
| 死亡 | 死亡遮罩 + `YOU ARE DOWN` + 倒计时（3.2 s） | 任务失败标题、失败重试文案、被捕面板、普通模态 |
| 被捕 | 被捕遮罩 + `YOU ARE UNDER ARREST` + 罚款/通缉清零；0.3 s 后“不要抵抗” | 死亡遮罩、任务失败标题、Press G |
| 任务失败 | 持久失败面板 + 失败原因 + 重试/回发布点指引 | 死亡遮罩、被捕面板 |
| 普通模态 | 商店/地图/对话/暂停/存档/设置/帮助 | 失败面板（打开模态时先关闭或置于底层，不叠字） |

### 0.2 统一门控

- `Game.input_blocked` 继续作为输入总门控；`arresting`、`loading`、`player_dead`、`ui_open` 任一为真都阻断玩法输入。
- 新增/统一“不可受伤”判断：`protection_t > 0`、`arresting`、`loading`、`player_dead` 四者任一为真，玩家不扣血、不死亡、不播放受击血效。
- 所有伤害入口必须走同一判断，不允许某个入口单独绕过（子弹、近战、爆炸、车辆撞击、脚本伤害）。

---

## 1. QA-1203：旧档迁移提示永不显示（P2）

### 1.1 现象与根因

| 项 | 内容 |
| --- | --- |
| 现象 | 把 `save_2.json` 写成裸 v1 payload（`main_02` active、step=1，无 `save_version`/checksum），加载后数据层正常清理并让 M01 接管，但 3 s/6 s 内没有 `mission.revision_reset` 提示；玩家只看到任务突然变成 M01 |
| 根因 | `game.gd` 先 `missions.setup()`，`mission_manager.setup()` 内 `Game.say(...)`；HUD 在下一行 `hud.setup()` 里才 `Game.notify.connect(...)`。提示在监听建立前发出，被信号丢弃 |
| 影响 | 旧档任务被静默清空，玩家误判为任务断链/进度丢失 |
| 证据 | `evidence/manual/migrate-3s-full.png`、`migrate-6s-full.png`；源码 `scripts/core/game.gd` 764-779、`scripts/world/mission_manager.gd` 44-53、`scripts/ui/hud.gd` 81 |

### 1.2 期望行为

1. **通知不丢失**：任何在 HUD 连接 `Game.notify` 之前发出的通知，都必须进入待发队列；HUD 连接后按顺序 drain。
2. **迁移提示只发一次**：`MissionManager.setup()` 只记录 `_revision_notice`，不直接 `Game.say`；由 `game.gd` 在 `hud.setup()` 完成、读档遮罩/载入状态结束后，延迟 0.3~0.8 s 发出一次。
3. **不早于遮罩消失**：迁移提示不得在载入黑屏/遮罩期间出现；玩家看到世界后再看到提示。
4. **不被其他 toast 覆盖**：迁移提示优先级高于欢迎、载具恢复、普通拾取提示；同一时刻最多 3 条可见，超出排队。
5. **去重**：同一文本在 1.0 s 内重复入队只保留一条；同一存档会话只提示一次；`revision_reset` 字段消费后清除，后续读档不再提示。
6. **数据层不变**：旧 M02/M03 active 仍按 `mission_revision` 规则清空；`completed`/奖励/`main_index` 不回滚；M01 正常接管。
7. **无监听者时也不丢**：主菜单/读档面板阶段发出的通知进入队列；进入游戏后 HUD 连接即 drain；队列上限 20 条，超出时保留高优先级并丢弃最旧的普通提示。

### 1.3 数据/UI 增量

| 项 | 内容 |
| --- | --- |
| 数据 | 不新增字段；沿用 `mission_state.revision_reset`（字符串，任务 ID） |
| i18n | 沿用 `mission.revision_reset`（已有：“任务结构已更新，请重新接取 / Mission updated. Please accept it again.”） |
| UI | HUD 通知区不变（顶部居中，3.6 s 淡出，最多 5 条历史上限）；新增“待发队列/drain/优先级/去重”行为 |
| 调试 | 增加只读的 `Game.notify_history`（最近 20 条文本+时间），供冒烟断言；不显示在玩家 UI |

### 1.4 验收标准（AC-R4-01）

| # | 验收 | 方法 |
| --- | --- | --- |
| 1 | 裸 v1 档加载后 0.3~1.5 s 内出现 `mission.revision_reset` | 读档槽 2；录屏/截图；断言 `notify_history` 含该文本 |
| 2 | 提示只出现一次 | 等待 6 s，统计历史中该文本出现次数 = 1 |
| 3 | 数据层仍清空旧 active | 读档后 `Game.mission_state.active` 不再是旧 M02；M01 自动接管 |
| 4 | 无重复/无丢失 | 连续读档 3 次，每次只提示一次；欢迎/载具恢复提示不丢失 |
| 5 | 不早于遮罩 | 载入黑屏期间截图无提示；世界出现后 0.8 s 内出现 |
| 6 | 无崩溃/无坏档 | 读档后保存，再读档正常 |

### 1.5 回归点

- `save_v1_migration`：v1 档迁移本身仍 PASS。
- `welcome_once`：欢迎提示仍只在新游戏首次出现；不被迁移队列重复/覆盖。
- `load_vehicle_restores`：载具恢复提示不丢。
- 主菜单/读档面板阶段的通知不导致空引用或队列无限增长。

### 1.6 冒烟

新增 `notify_before_hud_setup`（第 48 项）：
- 构造裸 v1 payload（`main_02` active、step=1，无 `save_version`/checksum），写入槽 2；
- 加载后等待 1.2 s；
- 断言 `notify_history` 中 `mission.revision_reset` 恰好 1 次；
- 断言 `Game.mission_state.active` 已不是旧 M02，M01 已接管；
- 断言欢迎提示未重复。

---

## 2. QA-1201：死亡遮罩与 `MISSION FAILED` 重叠（P2）

### 2.1 现象与根因

| 项 | 内容 |
| --- | --- |
| 现象 | 任务中被击倒时，`YOU ARE DOWN` 大字直接压在 `MISSION FAILED` 标题上；同时出现 `Waking up ... 3 Seconds` 与失败重试文案 |
| 根因 | `game.gd::_on_player_died()` 先 `missions.on_player_death()`（内部 `_apply_failed` → `hud.show_mission_failed`），再 `hud.show_death()`；`HUD.show_death()` 只设置 `_death=true`，没有隐藏/延后已经显示的结果面板；结果面板是独立 Control，绘制在死亡文案之上 |
| 影响 | 失败标题不可读；死亡倒计时与失败重试指引同时出现，玩家无法判断当前状态 |
| 证据 | `evidence/manual/arrest-now-full.png`；源码 `scripts/game.gd` 417-427、`scripts/ui/hud.gd` 257-262、`scripts/world/mission_manager.gd` 658-695 |

### 2.2 期望行为

#### 2.2.1 死亡序列（统一）

1. 玩家死亡当帧：
   - `Game.player_dead = true`；
   - **先**显示死亡遮罩（`HUD.show_death()`），**再**通知 `MissionManager.on_player_death()`；
   - `HUD.show_mission_failed()` 若检测到 `_death` 或 `_arrest`，只把失败参数存入 `_pending_failure`，不立即显示结果面板；
   - 隐藏/关闭暂停菜单、商店、地图、对话等普通模态；
   - 如果此时正在被捕演出：取消被捕（`Game.arresting=false`、隐藏被捕面板、不执行释放结算），死亡优先。
2. 0~3.2 s：
   - 只显示死亡遮罩、`YOU ARE DOWN`、倒计时；
   - 不显示 `MISSION FAILED`、不显示失败原因、不显示重试指引；
   - 倒计时文案二选一：
     - 任务 active 且存在检查点：`death.sub_mission` = “3 秒后从最近检查点恢复”；
     - 否则：`death.sub` = “3 秒后在医院醒来”。
3. 3.2 s 后：
   - **有检查点**：隐藏死亡遮罩 → 直接 `retry_last_checkpoint()`；不显示失败面板；显示一条 `mission.retry_resumed`（“已从检查点恢复”）toast；任务回到检查点步骤，目标/标记恢复。
   - **无检查点**：隐藏死亡遮罩 → 执行医院复活（扣 10% 金钱、生命回满、通缉清零、3 s 保护）→ 显示持久失败面板，原因 `death`，无检查点指引“回发布点重新接取”；面板保持到玩家操作。
4. 失败面板关闭后，HUD 仍保留回发布点/重试指引；任务不自动重接。

#### 2.2.2 同帧优先级

| 同帧事件 | 结果 |
| --- | --- |
| 死亡 + 任务失败 | 死亡优先；失败参数挂起；3.2 s 后按有无检查点决定“重试”或“失败面板” |
| 死亡 + 被捕 | 死亡优先；取消被捕（不罚款、不释放、不显示被捕面板）；按死亡序列处理 |
| 被捕 + 任务失败 | 被捕优先；失败结算延后到 `on_arrest_finished`；被捕期间不显示失败面板 |
| 失败 + 普通模态 | 关闭普通模态；失败面板显示；不叠字 |

#### 2.2.3 HUD 行为约束

- `result_panel.visible` 与 `_death` 不得同时为真；任一时刻最多一个可见。
- `show_death()` 必须隐藏已显示的 `result_panel`（若之前已显示），并将失败参数挂起。
- `hide_death()` 默认冲刷挂起的失败面板；但“有检查点自动重试”路径必须显式丢弃挂起失败（`clear_pending_failure()` 或等价行为），避免失败面板闪一下再重试。
- `show_mission_failed()` 在 `_death`/`_arrest` 为真时只挂起，不显示。
- 死亡遮罩期间不绘制准星、不绘制普通提示、不响应普通输入。

### 2.3 数据/UI 增量

| 项 | 内容 |
| --- | --- |
| 数据 | 不新增存档字段；沿用 `mission_state.failure_reason` / `checkpoint` |
| i18n | 新增 `death.sub_mission`（见 `03-content-m03.md` §4）；`mission.retry_resumed` 新增；其余沿用 `death.title`、`death.sub`、`mission.failed.*`、`mission.retry_*` |
| UI | 死亡遮罩/失败面板层级与可见性；`_pending_failure` 挂起；失败面板持久；检查点重试不再叠失败标题 |
| 调试 | `HUD` 提供只读状态：`_death`、`_arrest`、`result_panel.visible`、`_pending_failure` 是否为空，供冒烟断言 |

### 2.4 验收标准（AC-R4-02）

| # | 验收 | 方法 |
| --- | --- | --- |
| 1 | 任务中死亡不同时出现 `YOU ARE DOWN` 与 `MISSION FAILED` | 截图 + 冒烟断言 `_death && result_panel.visible` 为假 |
| 2 | 0~3.2 s 只有死亡遮罩/倒计时 | 0.5 s、2.0 s 截图；失败标题不可见 |
| 3 | 有检查点：3.2 s 后自动重试，无失败面板 | 截图；任务 step 回到检查点；`_pending_failure` 为空 |
| 4 | 无检查点：3.2 s 后医院复活 + 持久失败面板 | 截图；失败原因 `death`；回发布点指引可见 |
| 5 | 死亡时取消被捕 | 同时触发被捕/死亡；无罚款、无释放 toast、无被捕面板 |
| 6 | 死亡遮罩期间无准星/普通提示 | 截图；输入不触发射击/交互 |
| 7 | 三档分辨率无重叠/裁切 | 720p/1080p/1440p 各 2 张截图 |

### 2.5 回归点

- `mission_death_no_hospital`：任务中有检查点死亡仍不进医院。
- `mission_checkpoint_retry`：检查点重试的状态/位置/载具不变。
- `mission_fail_guidance`：无检查点失败面板持久、指引正确。
- V111-02/03：被捕失败与提示不被死亡改动破坏。
- 失败面板的 `R` 重试、关闭、回发布点流程不变。

### 2.6 冒烟

新增 `death_fail_no_overlap`（第 49 项）：
- 开始 M01，推进到有检查点的步骤；
- 强制 `Game.damage_player(9999)`；
- 0.6 s 后断言 `hud._death == true` 且 `hud.result_panel.visible == false`；
- 3.6 s 后断言 `hud._death == false`，且“有检查点”分支下任务仍 active、无失败面板；
- 另起一次无检查点失败，断言复活后失败面板可见且原因 `death`；
- 截图 `30_death_only.png`、`31_after_death_fail.png`。

---

## 3. QA-1202：被捕/过场期间伤害未屏蔽（P2）

### 3.1 现象与根因

| 项 | 内容 |
| --- | --- |
| 现象 | 1 星开枪后立即按 G 投降，约 1.2 s 内出现 `You were killed` 而不是正常被捕 |
| 根因 | `player.gd::take_damage()` 只检查 `dead` 与 `Game.is_protected()`；`game.gd::damage_player()` 只检查 `protection_t`；两者都没有检查 `Game.arresting`。被捕演出 2.6 s 内警察仍可能射击/爆炸/车辆碰撞 |
| 影响 | 被捕流程被打断，出现死亡 + 失败叠加（与 QA-1201 联动） |
| 证据 | `evidence/manual/arrest-now-full.png`；源码 `scripts/actors/player.gd` 429-436、`scripts/core/game.gd` 181-192、`scripts/actors/pedestrian.gd` 310 |

### 3.2 期望行为

1. **被捕免伤窗口**：从 `_begin_arrest()` 设置 `Game.arresting=true` 开始，到 `_finish_arrest()` 释放并进入 3 s 保护为止，玩家不受到任何伤害。
2. **所有伤害入口统一**：
   - 子弹/近战/爆炸/车辆撞击/脚本伤害，只要目标是玩家，都必须经过统一判断；
   - `Game.damage_player()` 与 `Player.take_damage()` 在 `arresting`、`loading`、`player_dead`、`protection_t > 0` 时直接返回；
   - 不播放受击血效、不触发 `damaged` 信号、不触发死亡。
3. **警察 AI 停火**：`Game.arresting` 为真时，警察停止射击/收枪；帮派/行人即使仍在攻击，也不对玩家造成伤害（可以保持逃跑/远离）。
4. **3 星拒捕不变**：`wanted > 2` 时按 G 仍只增加通缉并提示“拒捕”，不进入被捕。
5. **被捕结束**：
   - 罚款 10%、通缉清零、生命回满、警局门口释放；
   - 释放后 3 s 保护（沿用 `protection.after_arrest`）；
   - 任务按 V111-02 以 `arrest` 原因失败（释放后显示失败面板）；
   - `Game.arresting` 必须复位；读档/新游戏/退出场景也不得残留。
6. **例外**：设计上不提供“被打断被捕转死亡”的分支；被捕一旦开始即完成。若未来要支持打断，必须作为独立设计，不在本轮加入。

### 3.3 数据/UI 增量

| 项 | 内容 |
| --- | --- |
| 数据 | 不新增字段；沿用 `data/crime.json` 的 `arrest.delay=2.6`、`protection.after_arrest=3.0` |
| i18n | 不新增；沿用 `arrest.*` |
| UI | 被捕面板保持；0.3 s 后只显示“不要抵抗”，不显示 Press G；死亡遮罩不得叠上 |
| 调试 | `Game.is_invulnerable()` 只读方法；冒烟可直接调用 `damage_player`/`take_damage` 强制伤害 |

### 3.4 验收标准（AC-R4-03）

| # | 验收 | 方法 |
| --- | --- | --- |
| 1 | 被捕 0.5 s 强制 `damage_player(999)`：生命不变、不死亡 | 冒烟/手动 |
| 2 | 被捕 1.5 s 强制 `player.take_damage(999)`：生命不变、无血效 | 冒烟/手动 |
| 3 | 被捕期间警察射击/爆炸/车辆碰撞均不扣血 | 手动：1 星→G→让警察继续射击；记录生命 |
| 4 | 被捕正常完成：罚款、通缉清零、警局释放、3 s 保护 | 截图 + 数值断言 |
| 5 | 任务中被捕：停表、释放后 `arrest` 失败、无 timeout | `arrest_fails_mission` 仍 PASS |
| 6 | 3 星按 G 仍拒捕、通缉上升 | `arrest_blocked_3stars` 仍 PASS |
| 7 | `Game.arresting` 在读档/新游戏/退出后为 false | 冒烟断言 |
| 8 | 被捕 + 死亡同帧：死亡优先且取消被捕（与 QA-1201 一致） | 强制同帧；无罚款/无释放/无被捕面板 |

### 3.5 回归点

- `arrest_by_cop`、`arrest_surrender`、`arrest_blocked_3stars`、`arrest_fails_mission` 全部保持 PASS。
- `load_invuln`：读档保护期仍生效。
- 车辆碰撞、手雷爆炸、近战对玩家的伤害在正常状态下仍生效（不能把免伤写成永久无敌）。
- 被捕结束后 3 s 保护不叠加成永久保护。

### 3.6 冒烟

新增 `arrest_invulnerable`（第 50 项）：
- 1 星 → 触发 `_begin_arrest()`；
- 0.5 s 调用 `Game.damage_player(999)`；1.5 s 调用 `player.take_damage(999)`；
- 断言 `Game.health` 不下降、`player.dead == false`、`Game.player_dead == false`；
- 等待被捕完成，断言 `Game.wanted == 0`、`Game.money` 减少、`Game.arresting == false`；
- 断言 `Game.is_invulnerable()` 在期间为 true；
- 截图 `32_arrest_invulnerable.png`。

---

## 4. QA-1204：暂停/UI 打开时任务标记语言不同步（P3）

### 4.1 现象与根因

| 项 | 内容 |
| --- | --- |
| 现象 | 暂停 → 设置 → 切语言 → 打开商店/返回暂停，建筑标签即时切换，但世界中的任务菱形标记仍是旧语言；关闭 UI 恢复后自动刷新 |
| 根因 | `MissionMarker` 未连接 `Loc.language_changed`，只靠 `_process` 每帧 `queue_redraw()`；全局暂停时 `_process` 停止 |
| 影响 | 英文商店场景中残留中文“离开公寓” |
| 证据 | `evidence/smoke-1080p/10_shop_en.png`；源码 `scripts/world/mission_marker.gd` 29-55 |

### 4.2 期望行为

1. `MissionMarker` 连接 `Loc.language_changed`；回调只请求重绘，不重建世界、不改变目标位置。
2. `_draw()` 始终用 `label_key` 实时取 `Loc.t(label_key)`，不缓存翻译结果。
3. 暂停/商店/设置/存档/地图/对话/失败面板打开时，切换语言，标记文本在下一次渲染帧同步；不需要关闭 UI 或恢复游戏。
4. 标记的脉冲动画可在暂停时停止；但文本必须更新。
5. 任务目标/标记目标点不因语言切换丢失或跳变。

### 4.3 数据/UI 增量

| 项 | 内容 |
| --- | --- |
| 数据 | 不变；`label_key` 已存在 |
| i18n | 不新增 |
| UI | 任务标记文本即时刷新；暂停态可只刷新文本、不推进动画 |
| 调试 | `MissionMarker.debug_label()` 返回当前 `Loc.t(label_key)`；`_lang` 记录最近一次语言，供冒烟断言 |

### 4.4 验收标准（AC-R4-04）

| # | 验收 | 方法 |
| --- | --- | --- |
| 1 | 暂停/商店打开时切 EN，标记文本立即变英文 | 截图 `33_marker_i18n_paused.png`；断言 `debug_label()` 无 CJK |
| 2 | 切回中文立即变中文 | 3 次往返；无残留 |
| 3 | 不关闭 UI、不恢复世界也能更新 | 商店保持打开；截图 |
| 4 | 标记目标点/任务目标不丢 | 对比坐标与任务状态 |
| 5 | 暂停时动画可停，但文本更新 | 截图/日志 |

### 4.5 回归点

- `world_labels_i18n`：建筑/POI/HUD/商店仍同步。
- 任务标记脉冲、层级、目标点不变。
- 暂停/商店门控不被破坏。

### 4.6 冒烟

新增 `marker_i18n_paused`（第 51 项）：
- 开始 M01，确认 marker 有 `label_key`；
- 打开商店（世界暂停）；
- `Loc.set_language("en")`，等待 0.2 s；
- 断言 `marker.debug_label()` 无 CJK、`marker._lang == "en"`；
- 切回中文，断言含中文；
- 断言商店仍打开、任务仍 active；
- 截图 `33_marker_i18n_paused.png`。

---

## 5. QA-1205：通缉空星无底板、弱背景辨识度低（P3）

### 5.1 现象与根因

| 项 | 内容 |
| --- | --- |
| 现象 | 新游戏出生 0 星；空星为纯描边，在深绿草地/亮红南立面/夜景上对比度低 |
| 根因 | `hud.gd::_draw_status` 只画 5 个星纹理，空星 alpha 0.30，没有底板 |
| 影响 | 0 星状态不易读；玩家不确定是否被通缉 |
| 证据 | `evidence/manual/newgame-stars.png`；源码 `scripts/ui/hud.gd` 307-313 |

### 5.2 期望行为

1. 在 5 颗星后增加一条半透明深色底板（横向面板条），覆盖 5 颗星的范围；底板不得压住金钱、时间/天气/分区文本、小地图或屏幕边缘。
2. 空星改为“暗底 + 描边/暗金”：
   - 每颗空星后画 40×40 深色圆/圆角底，alpha 0.45；
   - 空星 tint 提高到 `(1.0, 0.92, 0.65, 0.55)`，保留描边；
   - 已填充星保持现有金色与脉冲，不改大小/间距。
3. 0 星时 5 颗空星仍可读；1~4 星时已填充/空星区分明显；5 星时底板不抢眼。
4. 三档分辨率（720p/1080p/1440p）位置一致，无裁切。
5. 底板不参与输入、不拦截鼠标；不改变通缉逻辑/信号。

### 5.3 数据/UI 增量

| 项 | 内容 |
| --- | --- |
| 数据 | 不变；不使用新素材，全部 `draw_*` 或现有 UI 九宫格 |
| i18n | 不新增 |
| UI | 星级区域：5×58 px 间距、48×48 星；底板建议 `(vp.x-342, 98, 300, 62)`，alpha 0.55，1 px 边框 alpha 0.10；与金钱文本底部（约 y=96）保留 ≥2 px 间隙 |
| 调试 | `HUD.star_panel_rect()` 返回底板矩形；`HUD.star_states()` 返回当前 5 星填充状态，供冒烟断言 |

### 5.4 验收标准（AC-R4-05）

| # | 验收 | 方法 |
| --- | --- | --- |
| 1 | 0 星在草地、红色立面、夜景三背景可读 | 3 张定点截图 `34_zero_stars.png`（可拼图） |
| 2 | 1/3/5 星填充与空星区分明显 | 3 张截图 |
| 3 | 底板不压金钱/时间/天气/分区/小地图 | 三档截图；矩形不相交 |
| 4 | 底板不超出屏幕边缘（≥12 px） | 三档断言 |
| 5 | 通缉脉冲/信号/衰减不变 | `wanted_changed` 回归 |
| 6 | 不新增素材/不改变星大小 | 资源清单检查 |

### 5.5 回归点

- 通缉 0→1→3→5 的脉冲、颜色、衰减不变。
- 小地图/金钱/时间/天气 HUD 不重叠。
- 三档布局与 v0.1.2 其他 HUD 元素不冲突。

### 5.6 冒烟

新增 `wanted_star_backplate`（第 52 项）：
- 新游戏 0 星，断言 `star_panel_rect()` 非空、在视口内、与金钱/时间/小地图矩形不相交；
- 断言 5 个空星都有暗底标记（`star_states()` 返回 5 个 empty-with-base）；
- 设 3 星，断言前 3 个 filled、后 2 个 empty-with-base；
- 截图 `34_zero_stars.png`。

---

## 6. QA-1206：主菜单读档面板背景过透、LOGO 穿透（P3）

### 6.1 现象与根因

| 项 | 内容 |
| --- | --- |
| 现象 | 主菜单 → Load Game，`BLACKTIDE` 大字透过面板可见，与槽位文字轻微叠影 |
| 根因 | `SaveSlotsPanel` 使用半透明 `ui_panel.png` 主题；主菜单背景/LOGO 未被遮挡 |
| 影响 | 槽位文字可读性下降，面板层级不清 |
| 证据 | `evidence/manual/load-en-win.png`；源码 `scripts/ui/main_menu.gd` 114-131、`scripts/ui/save_slots_panel.gd`、`scripts/core/config.gd` 104-108 |

### 6.2 期望行为

1. 主菜单打开读档/存档面板时，面板背后有全屏暗底：`ColorRect` alpha 0.55~0.72（建议 0.62），覆盖整个视口，位于面板之下、LOGO/背景之上。
2. `SaveSlotsPanel` 的 Panel style 改为不透明度 ≥0.94（建议 0.96）的深色底；保留现有边框/圆角/像素风。
3. 暂停菜单内打开读档/存档面板时同样有暗底；不得出现两层暗底叠加导致过黑。
4. 暗底不拦截面板内输入；点击暗底不关闭面板（或按现有规则关闭，但不得误触读取/删除）。
5. 关闭面板后暗底立即消失，主菜单 LOGO 恢复正常。
6. 切语言/重建槽位时暗底保持，不闪白/不叠层。

### 6.3 数据/UI 增量

| 项 | 内容 |
| --- | --- |
| 数据 | 不新增数据字段；主题 style 可在 `config.gd` 或面板内覆盖 |
| i18n | 不新增 |
| UI | 主菜单/暂停菜单各一个全屏暗底；`SaveSlotsPanel` 面板底 ≥0.94；避免重复暗底 |
| 调试 | `main_menu.slots_backdrop_alpha()` / `pause_menu.slots_backdrop_alpha()` 返回当前 alpha，供冒烟断言 |

### 6.4 验收标准（AC-R4-06）

| # | 验收 | 方法 |
| --- | --- | --- |
| 1 | 主菜单读档面板 LOGO 不穿透 | 截图 `35_load_panel_opaque.png`；LOGO 区域与面板文字无叠影 |
| 2 | 暗底 alpha 0.55~0.72 | 断言/取色 |
| 3 | 面板不透明度 ≥0.94 | 主题 style 检查/取色 |
| 4 | 暂停内读档同样不穿透 | 截图 |
| 5 | 切语言/重建不闪白、不叠层 | 中英切换 3 次 |
| 6 | 关闭面板暗底消失 | 截图/断言 |
| 7 | 三档分辨率覆盖完整 | 720p/1080p/1440p |

### 6.5 回归点

- 主菜单“继续游戏/新游戏/设置/制作名单”布局不变。
- 读档/存档/恢复/删除/二次确认流程不变。
- 暂停菜单嵌套关闭逻辑（`modal_nested_close`）不变。
- 暗底不阻断 F11/ESC/语言按钮。

### 6.6 冒烟

新增 `save_panel_opaque`（第 53 项）：
- 主菜单打开读档面板；
- 断言全屏暗底可见、alpha 在 0.55~0.72；
- 断言 Panel style 背景 alpha ≥0.94（或取色验证）；
- 关闭面板，断言暗底不可见；
- 截图 `35_load_panel_opaque.png`。

---

## 7. 统一回归清单

| 回归项 | 方法 | 通过标准 |
| --- | --- | --- |
| V111-01 存档摘要 i18n | 中英切换 3 次；主菜单/读档 4 卡 | 任务名同步；无混排 |
| V111-02 任务中被捕 | M02/M03 中 1 星被捕 | 停表；`arrest` 失败；释放后指引 |
| V111-03 被捕提示 | 0~0.3 s / 0.3 s 后 | 无 G / 显示“不要抵抗” |
| V111-04 损坏槽 | 可恢复/不可恢复/空槽 | 文案/恢复/删除确认正确 |
| V111-05 世界标签 | 建筑/POI/HUD/商店/对话 | 中英同步 |
| V111-06 F11 任意 UI | 暂停/设置/商店/地图/对话 | 全屏切换；面板保留 |
| V111-08 欢迎一次 | 新游戏/读档/重载 | 只新游戏一次 |
| V111-09 失败指引 | 有/无检查点 | 面板持久；R/回发布点正确 |
| 旧 47 项冒烟 | 全跑 | 全部 PASS，断言不改 |
| 存档 v2 | 槽 1/2/3、自动槽、`.bak`、v1 迁移 | 全 PASS |
| 载具存读档 | 驾驶中保存→读档 | 回驾驶位；视觉朝向吸附 |
| 商店/地图/暂停门控 | 打开 5 s | 世界冻结；关闭恢复 |
| 武器 | 4 枪 + 拳/球棒/手雷 | 伤害/弹药/切换正常 |
| 三档分辨率 | 720p/1080p/1440p | `actual == requested`；无重叠/裁切 |
