# v0.1.1 内容样板

> 目标：用 **M01 重做 + 2 条支线 + 1 个随机事件 + 3 种武器** 验证“数据驱动任务/战斗”的生产管线。
> 范围：只做样板，不补 M02~M12，不扩地图。
> ID 策略：**已有任务 id 保持不变**（避免旧档失效），文案 key 对齐 GDD 设计（`mission.m01.*`、`mission.s01.*`、`mission.s02.*`、`mission.r02.*`）。

---

## 0. 本轮内容清单

| 类型 | ID | 名称 | 来源 | 说明 |
| --- | --- | --- | --- | --- |
| 主线重做 | `main_01` | 归乡 / Homecoming | GDD M01 | 8 阶段、2 检查点、驾驶/交互/对话教学 |
| 支线重做 | `side_courier` | 闪送 / Rush Delivery | GDD S01 | 3 段限时送达、剩余秒奖励、可重复+冷却 |
| 支线新增 | `side_vigilante` | 夜班义警 / Night Watch | GDD S02 | 3 个犯罪点、90 s/点、无平民死亡奖励 |
| 随机事件新增 | `r02_crash_medic` | 车祸急救 / Crash Medic | GDD R02 | 冒烟车+伤者、3 s 救援、爆炸失败 |
| 武器新增 | `fist` / `bat` / `grenade` | 拳头 / 铝制球棒 / 破片手雷 | GDD P0 6 武器 | 近战扇形、投掷抛物线、爆炸 |
| 现有任务 | `main_02..05`、`side_bounty/delivery/race`、`amb_*` | — | v0.1.0 | **只加检查点字段，不改内容** |

---

## 1. M01 重做：归乡 / Homecoming

### 1.1 元信息

| 项 | 内容 |
| --- | --- |
| 任务 id | `main_01`（保持不变） |
| 类型 | 主线，`order=0` |
| 发布者 | `poi.garage`（仅放弃后重接；新游戏自动开始） |
| 对话角色 | `npc.mika`（米卡，修车厂） |
| 标题/简介 key | `mission.m01.title` / `mission.m01.summary` |
| 地点 | 南滩阁楼 → 涡轮工坊 → 南港码头停车场 → 涡轮工坊 |
| 前置 | 无，新游戏 `auto_start:true` 自动开始；放弃后可在涡轮工坊重接，并从 s3 继续 |
| 奖励 | $300；解锁 M02（`main_index +1`） |
| 失败条件 | 玩家死亡、任务载具被毁、阶段超时 |
| 检查点 | s4（上车前）、s6（取旧车前） |
| 教学目标 | 移动、对话、上车、驾驶/GPS、长按交互 |

> 地名适配说明：GDD 的“北岸停车场/老莫修车厂”在当前 240×240 城市中不存在。
> 本轮映射为 **涡轮工坊（poi.garage）** 与 **南港码头停车场（poi.pier 附近）**，角色用现有 **米卡**，避免新增角色与头像。
>
> 接取规则：M01 为 `auto_start:true`，新游戏不经过 POI 接取、不播 `dialog_start`；s3 在涡轮工坊播放 `dlg_m01_intro`。
> `dialog_start` 为空数组时，任务管理器必须跳过对话、不得弹出空面板（M01 与读档恢复都依赖此规则）。
> `auto_start` 每个存档只触发一次（`payload.auto_started` 记录），完成/放弃后不再自动重启。
> 放弃后任务回到 `poi.garage` 可重接，`accept_step:"s3"` 表示重接时从对话开始，避免再次要求“离开公寓/步行到修车厂”。

### 1.2 阶段表

| # | id | 类型 | 目标 | 偏移/半径 | 限时 | 检查点 | 目标 key | 教学 | 失败 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | s1 | `goto` | `poi.safehouse_start` | offset `[0,128]`，r=64 | — | 否 | `mission.m01.s1` | `movement` | — |
| 2 | s2 | `goto` | `poi.garage` | r=96 | 300 s | 否 | `mission.m01.s2` | — | timeout |
| 3 | s3 | `dialogue` | `dlg_m01_intro` | 自动 | — | 否 | `mission.m01.s3` | `dialogue` | — |
| 4 | s4 | `vehicle_enter` | `poi.garage` 生成任务车 | 生成在最近道路，r=160（仅生成/提示） | — | **是** | `mission.m01.s4` | `enter_vehicle` | 载具被毁 |
| 5 | s5 | `vehicle_arrive` | `poi.pier` | r=192，stop 1.0 s | 360 s | 否 | `mission.m01.s5` | `map` | 载具被毁/超时 |
| 6 | s6 | `interact` | `poi.pier` 停车场 | r=96，长按 1.5 s；旧车生成在最近道路 | — | **是** | `mission.m01.s6` | `interact` | — |
| 7 | s7 | `vehicle_arrive` | `poi.garage` | r=192，stop 1.0 s，必须旧车 | 360 s | 否 | `mission.m01.s7` | — | 旧车被毁/超时 |
| 8 | s8 | `dialogue` | `dlg_m01_outro` | 自动 | — | 否 | `mission.m01.s8` | — | — |

**载具规则**

- s1/s2 为普通 `goto`，不强制步行；玩家若开车到达仍算完成（教学目的优先，不做失败判定）。
- s4 生成 `mission` 车（`sedan`），玩家必须进入**这一辆**；进入其它车不算。
- s6 完成后在停车场生成 `mission_old` 车（`sedan2`），s7 必须驾驶**旧车**回车库。
- 任务车被毁 → 失败面板；重试从最近检查点恢复任务车。
- 玩家中途下车不失败，但 s5/s7 的 stop 计时清零，需重新上车停稳。

**检查点行为**

- s4 快照：玩家在涡轮工坊、任务车已生成、HP/护甲/弹药/通缉。
- s6 快照：玩家在停车场、任务车状态、HP/护甲/弹药/通缉；旧车在 s6 交互完成后才生成，不写入快照。
- 重试 s6 时，若旧车仍存在则复用；若已被毁或不存在则按 `spawn_after` 重新生成。

### 1.3 对话

| 段 | 行 | 内容（中文） |
| --- | --- | --- |
| intro | `npc.mika|dlg.m01.intro.01` | 五年了，凯尔。欢迎回来。 |
| intro | `npc.player|dlg.m01.intro.02` | 米卡。城市变了不少。 |
| intro | `npc.mika|dlg.m01.intro.03` | 变的是楼，不是人。你的旧车还在南港码头停车场，去把它开回来。 |
| intro | `npc.player|dlg.m01.intro.04` | 就这？我第一天出来就要干活？ |
| intro | `npc.mika|dlg.m01.intro.05` | 先干活，再谈钱。车钥匙在车上，别刮花了。 |
| intro | `npc.mika|dlg.m01.intro.06` | 油钱从你工资里扣。去吧。 |
| outro | `npc.mika|dlg.m01.outro.01` | 车况还行。你还没忘怎么开。 |
| outro | `npc.player|dlg.m01.outro.02` | 五年不是白坐的。 |
| outro | `npc.mika|dlg.m01.outro.03` | 有个收车的活，明天来找我。别迟到。 |

> 对话 UI 沿用 v0.1.0 的 `speaker|key` 文本行，不做头像/过场/分支选择（见不做清单）。

### 1.4 教学提示（一次性，非阻断）

| id | 触发阶段 | 文案 key | 显示时长 |
| --- | --- | --- | --- |
| `movement` | s1 开始 | `tutorial.movement` | 4 s |
| `dialogue` | s3 开始 | `tutorial.dialogue` | 4 s |
| `enter_vehicle` | s4 开始 | `tutorial.enter_vehicle` | 4 s |
| `map` | s5 开始 | `tutorial.map` | 4 s |
| `interact` | s6 开始 | `tutorial.interact` | 4 s |

- 已读记录写入 `payload.tutorial_seen`，读档/重试不重复弹。
- 提示卡不暂停世界、不抢焦点。

### 1.5 JSON（missions.json 片段）

> 以下为 `missions.json` 任务数组中的**一个元素**，不是整个文件。

```json
{
  "id": "main_01",
  "kind": "main",
  "order": 0,
  "giver": "poi.garage",
  "title": "mission.m01.title",
  "brief": "mission.m01.summary",
  "reward": {"money": 300},
  "start_wanted": 0,
  "repeatable": false,
  "auto_start": true,
  "accept_step": "s3",
  "dialog_done": [],
  "fail": {
    "conditions": ["player_dead", "vehicle_destroyed:mission", "time_expired"],
    "retry_checkpoint": "s4"
  },
  "steps": [
    {"id": "s1", "type": "goto", "target": "poi.safehouse_start", "offset": [0, 128],
     "radius": 64, "obj": "mission.m01.s1", "tutorial": "movement", "next": "s2"},
    {"id": "s2", "type": "goto", "target": "poi.garage", "radius": 96,
     "time_limit": 300, "obj": "mission.m01.s2", "next": "s3"},
    {"id": "s3", "type": "dialogue", "dialogue_id": "dlg_m01_intro",
     "obj": "mission.m01.s3", "tutorial": "dialogue", "next": "s4"},
    {"id": "s4", "type": "vehicle_enter", "target": "poi.garage",
     "vehicle": "mission", "model": "sedan", "radius": 160, "checkpoint": true,
     "obj": "mission.m01.s4", "tutorial": "enter_vehicle", "next": "s5"},
    {"id": "s5", "type": "vehicle_arrive", "target": "poi.pier",
     "radius": 192, "vehicle": "mission", "stop_time": 1.0, "time_limit": 360,
     "obj": "mission.m01.s5", "tutorial": "map", "next": "s6"},
    {"id": "s6", "type": "interact", "target": "poi.pier",
     "radius": 96, "duration": 1.5, "checkpoint": true,
     "spawn_after": {"vehicle": "sedan2", "role": "mission_old", "at": "nearest_road", "rotation": 0},
     "obj": "mission.m01.s6", "tutorial": "interact", "next": "s7"},
    {"id": "s7", "type": "vehicle_arrive", "target": "poi.garage",
     "radius": 192, "vehicle": "mission_old", "stop_time": 1.0, "time_limit": 360,
     "obj": "mission.m01.s7", "next": "s8"},
    {"id": "s8", "type": "dialogue", "dialogue_id": "dlg_m01_outro",
     "obj": "mission.m01.s8", "next": null}
  ]
}
```

> `dialog_done` 留空：结局对话由 s8 的 `dialogue` 阶段播放，避免与完成钩子重复。

### 1.6 验收（AC-CON-01~03）

| 项 | 断言 |
| --- | --- |
| 完整流程 | 新游戏 → 接取 → 8 阶段 → 结算；全程无卡死、无目标错位 |
| 检查点 | s4/s6 各失败一次 → 重试回正确位置；任务车存在；计数正确 |
| 载具绑定 | s5 开其它车不算；s7 必须开旧车；任务车被毁 → 失败面板 |
| 教学 | 5 条提示各只出现一次；读档不重复 |
| 奖励 | 结算 +$300；`main_index=1`；M02 在发布者处可接 |
| i18n | 中英切换标题/目标/对话无缺键；英文不截断 |
| 回归 | M02~M05 仍可接取/完成；随机事件不打断 M01 |

---

## 2. 支线 S01 重做：闪送 / Rush Delivery

### 2.1 元信息

| 项 | 内容 |
| --- | --- |
| id | `side_courier`（保持不变） |
| 发布者 | `poi.conv`（快客便利店） |
| 标题/简介 | `mission.s01.title` / `mission.s01.summary` |
| 奖励 | 基础 $600 + 剩余每秒 $2（上限 $300） |
| 限时 | 总 150 s |
| 可重复 | 是，冷却 10 分钟游戏时间 |
| 收益递减 | 第 1~2 次 100%，第 3~4 次 70%，第 5 次起 50% |
| 失败 | 超时、玩家死亡 |
| 检查点 | s2（第一次送达完成后） |

> 发布者由 v0.1.0 的 `poi.cafe` 改为 `poi.conv`（快客便利店），更符合“闪送取货”语义；已完成状态不变，进行中的旧任务按 BS-03 迁移重置。

### 2.2 阶段

| # | 类型 | 目标 | 半径 | 目标 key |
| --- | --- | --- | --- | --- |
| s1 | `deliver` | `poi.pier` | 96 | `mission.s01.s2` |
| s2 | `deliver` | `poi.hospital` | 96 | `mission.s01.s3` |
| s3 | `deliver` | `poi.gas` | 96 | `mission.s01.s4` |
| s4 | `goto` | `poi.conv` | 96 | `mission.s01.s5` |

- 接取对话用 `dialog_start`（`mission.s01.d1`），复命对话用 `dialog_done`（`mission.s01.dc1`），不额外加 `dialogue` 阶段。
- 说话人沿用 `npc.vera`：`dialog_start:["npc.vera|mission.s01.d1"]`，`dialog_done:["npc.vera|mission.s01.dc1"]`。
- 三段送达均为 `deliver` + `need_vehicle:true`；步行不推进，HUD 提示“需要载具”。
- 每完成一个送达：HUD 通知“包裹 1/3 已送达”，播放 `notify.package`。
- 总限时 150 s 在接取对话结束后开始；结算时 `剩余秒 × 2`，上限 300。
- 结算金额 = `floor((600 + bonus) × decay_multiplier)`。
- 失败/放弃后任务可立即重新接取（冷却从完成时开始，不从未完成开始）。

### 2.3 验收（AC-CON-04）

| 项 | 断言 |
| --- | --- |
| 完成 | 3 个送达顺序正确；结算金额 = 600 + min(300, 剩余秒×2) |
| 超时 | 150 s 到点 → 失败面板；可重接 |
| 递减 | 连做 5 次：100%/100%/70%/70%/50% 生效 |
| 冷却 | 完成后 10 分钟内发布者不再显示可接 |
| i18n | 地点文案与当前城市一致（南港码头/圣玛丽医院/海风加油站） |

---

## 3. 支线 S02 新增：夜班义警 / Night Watch

### 3.1 元信息

| 项 | 内容 |
| --- | --- |
| id | `side_vigilante`（沿用旧 id，内容替换） |
| 发布者 | `poi.police`（黑潮市警局） |
| 前置 | `main_01` 完成 |
| 标题/简介 | `mission.s02.title` / `mission.s02.summary` |
| 奖励 | 每点 $400 ×3 = $1200；全程无平民死亡 +$300 |
| 限时 | 每点 90 s |
| 可重复 | 是，冷却 10 分钟 |
| 收益递减 | 同 S01 |
| 失败 | 玩家死亡、单点超时 |
| 检查点 | s2（第一个犯罪点完成后） |

### 3.2 阶段

| # | 类型 | 目标 | 参数 | 目标 key |
| --- | --- | --- | --- | --- |
| s1 | `kill` | `poi.conv` | 2 名 `robber`，90 s | `mission.s02.s2` |
| s2 | `kill` | `poi.pawn` | 2 名 `robber`，90 s | `mission.s02.s3` |
| s3 | `kill` | `poi.gas` | 2 名 `robber`，90 s | `mission.s02.s4` |
| s4 | `goto` | `poi.police` | r=96 | `mission.s02.s5` |

- 接取对话用 `dialog_start`（`mission.s02.d1`），复命对话用 `dialog_done`（`mission.s02.dc1`），不额外加 `dialogue` 阶段。
- 说话人沿用 `npc.captain`：`dialog_start:["npc.captain|mission.s02.d1"]`，`dialog_done:["npc.captain|mission.s02.dc1"]`。
- 记录任务开始时 `stats.civilians_killed`，结算时差值为 0 → 发 $300 奖金；否则不发并在结算面板注明。
- 每点击倒 2 名劫匪后立即推进；不要求清空全城。
- 任务中通缉 ≥3 星时暂停生成新劫匪（避免警察混战），但任务不失败。

### 3.3 验收（AC-CON-05）

| 项 | 断言 |
| --- | --- |
| 完成 | 3 点各击倒 2 人；结算 $1200（或 $1500） |
| 平民死亡 | 奖金不发；结算显示“无奖金” |
| 超时 | 单点 90 s → 失败面板；可重接 |
| 前置 | 未完成 M01 时警局不显示该任务 |
| 冷却/递减 | 同 S01 |
| 回归 | 不影响随机事件 `amb_*` 与主线 |

---

## 4. 随机事件 R02 新增：车祸急救 / Crash Medic

### 4.1 元信息

| 项 | 内容 |
| --- | --- |
| id | `r02_crash_medic` |
| 类型 | `ambient` |
| 触发 | 玩家距 `poi.gas` ≤ 1600 px；无主线进行中；通缉 ≤2；随机 35%；冷却 300 s |
| 标题/简介 | `mission.r02.title` / `mission.r02.summary` |
| 奖励 | $150 |
| 限时 | 60 s |
| 失败 | 超时、伤者死亡（车爆炸）、玩家死亡 |
| 检查点 | 无 |

### 4.2 阶段与场景

| # | 类型 | 目标 | 参数 | 目标 key |
| --- | --- | --- | --- | --- |
| s1 | `goto` | `poi.gas` | r=190 | `mission.r02.s1` |
| s2 | `interact` | 事故点（`poi.gas` 最近道路） | r=64，长按 3.0 s | `mission.r02.s2` |

**hazard 参数**

| 参数 | 值 | 说明 |
| --- | --- | --- |
| `vehicle` | `sedan` | 事故车 |
| `health_pct` | `0.25` | 冒烟、未起火 |
| `explode_in` | `20.0` s | 20 s 后爆炸 |
| `smoke` | `true` | 持续冒烟 |
| `npc` | `injured_civilian` | 车旁伤者 |
| `rescue_radius` | `64` | 玩家需靠近伤者 |
| `fail_on_explode` | `true` | 未救出则失败 |

- 进入 s2 时生成事故车、伤者、2 个锥桶；伤者不移动、不攻击。
- 玩家长按 `E` 3 s 完成救援；期间移动/受伤会中断并重置进度。
- 20 s 内未救出：车爆炸，伤者死亡 → 失败面板（`injured_dead`）；玩家在 190 px 内受 55 伤害。
- 救出后：+$150，播放 `notify.r02_success`，事件结束；车辆可继续冒烟/熄灭，不阻挡玩家。
- 事件 5 分钟未处理自动消失（不生成本次奖励）。

### 4.3 验收（AC-CON-06）

| 项 | 断言 |
| --- | --- |
| 触发 | 在加油站附近等待，事件只生成 1 个；通缉 3 星不触发；主线中不触发 |
| 成功 | 3 s 救援完成 +$150；无失败面板 |
| 失败 | 20 s 未救出 → 车爆炸、伤者死亡、失败原因正确 |
| 中断 | 救援中移动/被撞 → 进度归零，可重试 |
| 冷却 | 完成后 5 分钟内不再触发 |
| 性能 | 冒烟车 + 伤者不影响帧率（≥28 FPS） |

---

## 5. 三种武器：拳 / 球棒 / 手雷

### 5.1 武器总表

| id | 名称 key | 类别 | 槽位 | 伤害 | 射速 | 射程/半径 | 弹药 | 价格 | 解锁 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `fist` | `weapon.fist.name` | melee | 1 | 8 | 90 rpm | 52 px / ±45° | 无 | 0 | 开局 |
| `bat` | `weapon.bat.name` | melee | 1 | 24 | 75 rpm | 74 px / ±50° | 无 | $120 | 开局可买 |
| `grenade` | `weapon.grenade.name` | throwable | 4 | 120 中心 | — | 160 px 半径 | 最多 5 | $150/颗 | M01 后可买 |

> 现有 4 把枪保持参数不变；新增 `slot` 字段：pistol=2，smg/shotgun/rifle=3。
> `name_key` 统一改为 `weapon.<id>.name`（拳/球棒/手雷键已存在；4 把枪补 `.name` 别名，见 §8.1）。

### 5.2 近战规则（拳/球棒）

| 项 | 规则 |
| --- | --- |
| 触发 | 左键单击（`fire`）；无弹药、无换弹 |
| 冷却 | `60 / rpm` 秒（拳 0.67 s，球棒 0.8 s） |
| 判定 | 以玩家为圆心、`range` 为半径、`aim_dir` 为中线、`arc` 为扇形的最近目标；只命中 1 个 |
| 目标 | 行人（平民/帮派/警察）、载具；不含建筑 |
| 伤害 | 拳 8、球棒 24；对载具 ×2（球棒），拳对载具 0 |
| 通缉 | 命中平民 +1 星；命中警察 +2 星；命中帮派不升星 |
| 表现 | 使用角色 `shoot_<dir>` 帧；命中帧 0.08 s；球棒显示程序短棒挥动；命中火花 `fx_impact` |
| 噪音 | 拳 0，球棒 120 px（吸引附近行人注意） |
| 打断 | 受击/死亡/上车/UI 打开时取消挥击 |

### 5.3 手雷规则

| 项 | 规则 |
| --- | --- |
| 持有 | `weapons.grenade.reserve` 作为数量；初始 0，商店每次 +1，上限 5 |
| 投掷 | 按住左键显示抛物线（12 个点，最大 576 px）；松开投掷；松手位置即落点 |
| 飞行 | 0.45 s 到达落点；不可穿墙（碰墙提前落下） |
| 引信 | 出手后 3.0 s 爆炸；不可烹饪（P1） |
| 爆炸 | 半径 160 px；中心 120、边缘 30 线性衰减；对玩家 60% 自伤；对载具 60 |
| 通缉 | 爆炸命中平民/警察 +2 星；无人目击不升星（简化：只要有平民在 300 px 内 +2） |
| 表现 | 投掷用 `shoot_<dir>`；投掷物 6 px 圆点；爆炸用 `fx_explosion` + 光脉冲 + 烟 + scorch |
| HUD | 武器名 + `×N`；数量 0 时显示红色，自动切回手枪 |
| 打断 | 投掷前摇 0.25 s 内受击则取消，不消耗手雷 |

### 5.4 武器槽与切换

| 键 | 槽位 | 行为 |
| --- | --- | --- |
| `1` | 近战 | 拳 ↔ 球棒 循环（已拥有） |
| `2` | 手枪 | 信标 M9 |
| `3` | 长枪 | SMG → 霰弹 → 步枪 循环（已拥有） |
| `4` | 投掷 | 手雷 |
| `Q` / `Tab` / 滚轮 | 全部 | 在已拥有武器间循环 |
| `R` | 换弹 | 仅枪械；近战/投掷忽略 |

- 开局拥有：拳头、手枪；球棒可在军械店购买（$120）；手雷 M01 完成后可在军械店购买。
- 切换到手雷时，若数量 0，提示“无手雷”并保持原武器。

### 5.5 JSON（weapons.json 片段）

```json
{
  "fist": {
    "name_key": "weapon.fist.name",
    "class": "melee",
    "slot": 1,
    "damage": 8.0,
    "rpm": 90,
    "range": 52.0,
    "arc_deg": 90.0,
    "vehicle_damage_mult": 0.0,
    "noise": 0.0,
    "price": 0,
    "sfx": "hit",
    "tracer_color": "#ffffff"
  },
  "bat": {
    "name_key": "weapon.bat.name",
    "class": "melee",
    "slot": 1,
    "damage": 24.0,
    "rpm": 75,
    "range": 74.0,
    "arc_deg": 100.0,
    "vehicle_damage_mult": 2.0,
    "noise": 120.0,
    "price": 120,
    "sfx": "hit",
    "tracer_color": "#ffffff"
  },
  "grenade": {
    "name_key": "weapon.grenade.name",
    "class": "throwable",
    "slot": 4,
    "damage": 120.0,
    "radius": 160.0,
    "fuse": 3.0,
    "throw_range": 576.0,
    "flight_time": 0.45,
    "vehicle_damage": 60.0,
    "self_damage_mult": 0.6,
    "reserve": 0,
    "reserve_max": 5,
    "price": 150,
    "sfx": "explosion",
    "tracer_color": "#ffcf80"
  }
}
```

### 5.6 商店增量（shops.json）

| 商店 | 新增条目 |
| --- | --- |
| `gunshop` | `{"kind":"weapon","id":"bat","price":120}`；`{"kind":"throwable","id":"grenade","amount":1,"price":150}` |
| `pawn` | `{"kind":"weapon","id":"bat","price":140}`（可选） |

- 手雷购买按钮在数量 ≥5 时禁用，文案 `shop.full`（“已满 / Full”）。
- 购买手雷后：`weapons.grenade.reserve += 1`，并 `Game.switch_weapon("grenade")`（若首次购买）。

### 5.7 验收（AC-CON-07~10）

| 项 | 断言 |
| --- | --- |
| 拳 | 命中平民 8 伤害；命中警察 +2 星；对车 0 伤害 |
| 球棒 | 命中 24；对车 ×2；扇形内只命中最近 1 个；挥击动画与命中帧一致 |
| 手雷 | 投掷落点正确；3 s 爆炸；中心/边缘伤害衰减；自伤 60%；数量 -1 |
| 槽位 | 1/2/3/4 与 Q/Tab/滚轮切换正确；手雷 0 时提示并保持原武器 |
| HUD | 近战显示“近战”、手雷显示 `×N`；无弹药不显示 0/0 |
| 动画 | 四方向挥击/投掷使用 shoot 帧；枪口/手持物对齐 |
| 回归 | 4 把枪射击/换弹/切枪不变；商店购买状态正确 |

---

## 6. 任务系统字段扩展汇总

| 字段 | 位置 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- | --- |
| `checkpoint` | step | bool | 否 | 进入即快照 |
| `time_limit` | step | number | 否 | 阶段限时（秒） |
| `offset` | step | [x,y] | 否 | 相对目标 POI 的像素偏移 |
| `vehicle` | step | string | 否 | `mission` / `mission_old` / 载具 id |
| `model` | step | string | 否 | `vehicle_enter` 生成型号 |
| `stop_time` | step | number | 否 | 载具停稳时间 |
| `duration` | step | number | 否 | 长按交互秒数 |
| `spawn_after` | step | object | 否 | 交互完成后生成载具 |
| `hazard` | step | object | 否 | 救援事件的事故车/爆炸参数 |
| `tutorial` | step | string | 否 | 一次性教学 id |
| `fail` | step/mission | array | 否 | 失败条件 |
| `retry_checkpoint` | mission | string | 否 | 默认重试检查点 |
| `repeatable` | mission | bool | 否 | 支线可重复 |
| `auto_start` | mission | bool | 否 | 新游戏自动开始，不经过 POI 接取；每个存档只触发一次 |
| `accept_step` | mission | string | 否 | 放弃后重接的起始阶段，默认第一步 |
| `prerequisites` | mission | object | 否 | 前置条件，如 `{"missions_all":["main_01"]}` |
| `cooldown_minutes` | mission | number | 否 | 完成后冷却 |
| `decay` | mission | array | 否 | 第 n 次奖励倍率 |
| `bonus` | mission | object | 否 | 条件奖励 |
| `trigger` | mission | object | 否 | 随机事件触发规则 |

**新增阶段类型**

| 类型 | 参数 | 完成条件 |
| --- | --- | --- |
| `vehicle_enter` | `target`, `vehicle`, `model`, `radius` | 玩家进入指定任务载具 |
| `vehicle_arrive` | `target`, `radius`, `vehicle`, `stop_time` | 指定载具进入区域并停稳 |
| `interact` | `target`, `offset`, `radius`, `duration` | 长按完成 |
| `rescue`（可由 `interact` + `hazard` 表达） | `hazard` | 长按完成且伤者存活 |

---

## 7. 支线冷却与收益递减

| 规则 | 实现口径 |
| --- | --- |
| 记录 | `payload.side_progress[mission_id] = {count, last_completed_at, last_result}` |
| 可接条件 | 未完成冷却；主线不锁定时 |
| 冷却 | 完成后 10 分钟**游戏时间**（`playtime` 累计） |
| 倍率 | `count=0/1 → 1.0`；`2/3 → 0.7`；`>=4 → 0.5` |
| 结算 | `floor((base + bonus) × multiplier)` |
| UI | 任务列表卡片显示“收益递减”标记与冷却剩余时间 |
| 失败 | 不增加 count，不进入冷却，可立即重接 |

---

## 8. i18n 词条增量

> 目标：zh/en 键集合完全一致；新增约 60 条；总数 ≥ 660。
> 现有设计词条 `mission.m01.*`、`mission.s01.*`、`mission.s02.*`、`mission.r02.*`、`weapon.*.name`、`poi.*` 直接复用。

### 8.1 修改现有词条

| key | 中文 | 英文 |
| --- | --- | --- |
| `mission.m01.s2` | 步行到涡轮工坊 | Walk to Turbo Works |
| `mission.m01.s3` | 与米卡交谈 | Talk to Mika |
| `mission.m01.s5` | 开车到南港码头停车场 | Drive to Southport Pier lot |
| `mission.m01.s8` | 与米卡结算 | Settle up with Mika |
| `mission.m01.summary` | 出狱第一天，米卡让你去南港码头取回一辆旧车。 | Fresh out of prison, Mika sends you to Southport Pier to pick up an old car. |
| `dlg.m01.intro.02` | 米卡。城市变了不少。 | Mika. City's changed. |
| `dlg.m01.intro.03` | 变的是楼，不是人。你的旧车还在南港码头停车场，去把它开回来。 | Buildings changed. People didn't. Your old car's at the Southport Pier lot. Go bring it home. |
| `mission.s01.s2` | 送达南港码头 | Deliver to Southport Pier |
| `mission.s01.s3` | 送达圣玛丽医院 | Deliver to St. Mary's Hospital |
| `mission.s01.s4` | 送达海风加油站 | Deliver to Seabreeze Gas |
| `notify.welcome` | 欢迎来到黑潮市。去涡轮工坊找米卡。 | Welcome to Blacktide. Find Mika at Turbo Works. |
| `menu.save_info` | 现金 ${money} · {missions} · {time} | Cash ${money} · {missions} · {time} |
| `weapon.pistol.name` | 信标 M9 | Beacon M9 |
| `weapon.smg.name` | 蜂鸣 VP9 | Vesper VP9 |
| `weapon.shotgun.name` | 破门者 12 | Breaker 12 |
| `weapon.rifle.name` | 游骑兵 AR | Ranger AR |

### 8.2 新增词条

| key | 中文 | 英文 |
| --- | --- | --- |
| `menu.load_game` | 读取存档 | Load Game |
| `menu.save_game` | 保存游戏 | Save Game |
| `menu.slots_title` | 存档槽位 | Save Slots |
| `menu.slot_auto` | 自动存档 | Autosave |
| `menu.slot_n` | 存档 {n} | Slot {n} |
| `menu.slot_empty` | 空槽位 | Empty |
| `menu.slot_corrupt` | 存档损坏 | Corrupted |
| `menu.slot_recover` | 尝试恢复 | Recover |
| `menu.slot_delete` | 删除 | Delete |
| `menu.slot_overwrite` | 覆盖此存档？ | Overwrite this save? |
| `menu.slot_delete_confirm` | 确认删除此存档？ | Delete this save? |
| `menu.slot_readonly` | 自动存档不可覆盖 | Autosave is read-only |
| `menu.slot_updated` | 更新于 {time} | Updated {time} |
| `menu.slot_playtime` | 游玩 {h}:{m} | Played {h}:{m} |
| `menu.free_roam` | 自由模式 | Free Roam |
| `menu.count_one` | 任务 | mission |
| `menu.count_many` | 任务 | missions |
| `menu.saved_to` | 已保存到 {slot} | Saved to {slot} |
| `menu.load_failed` | 读取失败 | Load failed |
| `menu.save_failed` | 保存失败 | Save failed |
| `prompt.rob` | 抢劫 | Rob |
| `prompt.rob_hold` | 按住 E 抢劫 | Hold E to rob |
| `prompt.rob_cancel` | 松开取消 | Release to cancel |
| `notify.robbed_cash` | 抢劫得手 +${n}，通缉 +1 | Robbed for ${n}. Wanted +1 |
| `notify.wanted_up` | 通缉 +{n} | Wanted +{n} |
| `arrest.title` | 被逮捕 | BUSTED |
| `arrest.sub` | 你在警局醒来 | You wake up at the precinct |
| `arrest.fine` | 罚款 ${n} | Fine ${n} |
| `prompt.surrender` | 按住 G 投降 | Hold G to surrender |
| `prompt.surrender_hold` | 投降中… | Surrendering… |
| `notify.cop_warning` | 警察：站住！ | Police: Freeze! |
| `notify.arrested` | 你被逮捕，罚款 ${n} | Busted. Fine ${n} |
| `notify.checkpoint` | 检查点已保存 | Checkpoint reached |
| `mission.retry` | 从检查点重试 | Retry from Checkpoint |
| `mission.abandon` | 放弃任务 | Abandon Mission |
| `mission.checkpoint` | 检查点 | Checkpoint |
| `mission.failed.arrest` | 你被逮捕 | You were arrested |
| `mission.failed.vehicle` | 任务载具被毁 | Mission vehicle destroyed |
| `mission.failed.injured` | 伤者死亡 | The victim died |
| `mission.failed.left_area` | 离开任务区域 | You left the mission area |
| `mission.repeat_cooldown` | 冷却中 {m}:{s} | Cooldown {m}:{s} |
| `mission.bonus` | 奖励加成 ${n} | Bonus ${n} |
| `mission.decay` | 收益递减 | Reduced payout |
| `tutorial.movement` | WASD 移动，Shift 疾跑 | WASD to move, Shift to sprint |
| `tutorial.dialogue` | 按 E 推进对话 | Press E to continue |
| `tutorial.enter_vehicle` | 靠近车辆按 F 上车 | Press F near a vehicle to get in |
| `tutorial.map` | 按 M 打开地图，金色为任务目标 | Press M for the map. Gold marks your objective |
| `tutorial.interact` | 按住 E 完成交互 | Hold E to interact |
| `tutorial.robbery` | 准星对准行人，按住 E 抢劫（会提升通缉） | Aim at a civilian and hold E to rob (raises wanted) |
| `hud.melee` | 近战 | Melee |
| `hud.throwable` | ×{n} | ×{n} |
| `hud.weapon_empty` | 无弹药 | No ammo |
| `notify.need_vehicle` | 需要载具 | Vehicle required |
| `shop.full` | 已满 | Full |
| `mission.s01.d1` | 三份包裹，三个地点，别迟到。 | Three packages, three stops. Don't be late. |
| `mission.s01.dc1` | 准时。你比外卖平台可靠。 | On time. More reliable than delivery apps. |
| `mission.s02.s2` | 制止便利店抢劫 | Stop the QuickMart robbery |
| `mission.s02.s3` | 制止当铺抢劫 | Stop the pawnshop robbery |
| `mission.s02.s4` | 制止加油站抢劫 | Stop the gas station robbery |
| `mission.s02.s5` | 回警局复命 | Report back to the PD |
| `mission.s02.d1` | 三起抢劫，巡警赶不过来。你去。 | Three robberies, no patrols available. You're up. |
| `mission.s02.dc1` | 我什么都没看见。这是线人费。 | I saw nothing. Here's your informant fee. |
| `mission.r02.s1` | 赶到事故现场 | Reach the crash |
| `mission.r02.s2` | 把伤者拖出车（按住 E） | Pull the victim out (hold E) |
| `notify.r02_success` | 伤者获救 +$150 | Victim rescued +$150 |

### 8.3 校验要求

- zh/en 键集合完全一致；无空值；无重复 key。
- 代码与 JSON 引用的 key 全部存在；`Loc.has_key` 断言通过。
- 英文长度不超过中文 1.6×；按钮自动换行或预留宽度。
- 中文字体子集若不含新增字，重新子集化并记录 README。

---

## 9. 数据校验清单（AC-CON-11）与内容回归（AC-CON-12）

- [ ] `missions.json` 语法合法；所有 `target` 为存在的 POI；所有 `obj` key 存在。
- [ ] 每个主线 ≥2 个 `checkpoint`；检查点阶段可重试。
- [ ] `weapons.json` 所有 id 唯一；`slot` ∈ {1,2,3,4}；`name_key` 存在。
- [ ] `shops.json` 引用的 weapon id 存在；手雷上限逻辑可读。
- [ ] `crime.json` 字段齐全；数值与本文一致。
- [ ] i18n zh/en 键集合一致；新增词条全部落库。
- [ ] 存档 v1→v2 迁移后，M01 完成状态、支线 count 正确。
- [ ] 冒烟 `data_schema_valid`、`i18n_key_parity` 通过。

**AC-CON-12 内容回归**：M02~M05 仍可接取/完成；`amb_*` 随机事件不被 M01/S01/S02/R02 打断；奖励金额与解锁条件正确；任务完成后自动存档不覆盖手动槽。
