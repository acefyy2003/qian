# v0.1.2 内容与数据：M02「第一单」重做、JSON 与 i18n 增量

> 目标：把 v0.1.1 仍是 3 步旧模板的 `main_02` 重做成一条可完整游玩的 5 阶段主线，验证“抢车 → 通缉追逐 → 送车 → 交接”的 carjack 管线，同时不扩地图、不新增 POI、不做车主驾车追车 AI。
> 本文只写任务行为、数据字段、i18n 词条、迁移与验收，不写实现代码。

---

## 0. 设计口径

| 项 | 决策 |
| --- | --- |
| 任务 ID | **保持 `main_02`**，不改成 `m02_first_job`；避免 v0.1.1 存档/完成列表失效 |
| i18n 命名 | 新文案用 `mission.m02.*` / `dlg.m02.*`；旧 `mission.main_02.*` 保留一版，仅用于旧档摘要回退 |
| 发布者 | `poi.garage`（涡轮工坊，米卡） |
| 前置 | M01 完成（`main_index >= 1`） |
| 地点 | 涡轮工坊 → 霓虹夜店后巷 → 7 号仓库 |
| 奖励 | $800 + 护甲 25；解锁 M03（`main_index` 变为 2） |
| 阶段 | 5 阶段；检查点 s3、s4 |
| 追逐 | 抢车时若车主在场且存活 → 通缉 +1，复用现有警察追捕；**不做车主驾车追车 AI** |
| 车辆 | 目标车 `sports`（夜莺 GT 对应现有跑车贴图/参数）；不新增车型 |
| 失败 | 玩家死亡、目标车被毁、超时、被捕；被捕走 V111-02 |
| 可重复 | 否；完成/失败后可回发布点重接（失败）或不再出现（完成） |

### 0.1 与 GDD 的差异（必须记录，避免开发误解）

| GDD | v0.1.2 实现 | 原因 |
| --- | --- | --- |
| 发布者老莫 | 米卡（`npc.mika`，涡轮工坊） | 当前工程 M01 已把修车厂对话统一为米卡；不新增老莫 NPC |
| 北岸富人区 `(800,180)` | 霓虹夜店 `poi.club` 后巷 | 现有城市无“北岸富人区”POI；`neon` 分区即“北岸” |
| 铁港 7 号仓库 `(1140,470)` | `poi.warehouse` | 已有 POI，不新增 |
| `carjack` 车主可能驾车追 20 s | 抢车升 1 星 + 警察追捕 | 车主驾车 AI 不在本轮范围；用现有通缉系统制造追逐压力 |
| 检查点阶段 3/4 | s3（抢车前）、s4（抢车后/送车前） | 与现有 `checkpoint` 在进入阶段时保存的语义一致 |

> 如果后续要把“车主驾车追车”补回来，应作为 P1/P2 独立任务，不要在本轮塞进 `carjack` 分支。

---

## 1. M02 五阶段

### 1.1 流程总表

| # | ID | 类型 | 目标 | 完成条件 | 失败 | 检查点 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `s1` | `dialogue` | 在涡轮工坊接受米卡的收车委托 | 对话结束 | — | — |
| 2 | `s2` | `goto` | 到霓虹夜店后巷 | 进入半径 96 px；限时 6 min | 超时 | — |
| 3 | `s3` | `carjack` | 抢下夜莺 GT | 玩家进入目标车 | 目标车被毁/玩家死亡/超时 | ✅ |
| 4 | `s4` | `vehicle_arrive` | 把车开到 7 号仓库并停稳 | 目标车进入半径、速度 <26 px/s 持续 1.5 s；限时 7 min | 目标车被毁/超时/玩家死亡 | ✅ |
| 5 | `s5` | `dialogue` | 与买家交接 | 对话结束 → 结算 | — | — |

### 1.2 阶段细节

#### s1 接受委托

- 玩家在涡轮工坊任务列表接取 M02（`giver=poi.garage`，`order=1`，M01 完成后出现）。
- 对话 5 行：米卡说明车主拖欠贷款、车停在霓虹夜店后巷、别刮花、车主可能报警。
- 对话结束进入 s2；不传送玩家。
- 若玩家在对话中按 Esc，关闭对话但不接取；任务仍在列表。

#### s2 到霓虹夜店后巷

- 目标：`poi.club` + `offset [0,120]`，半径 96 px。
- 限时 360 s；HUD 显示倒计时。
- 到达后进入 s3；不清除通缉、不强制战斗。
- 若超时：失败原因 `timeout`；无检查点 → 回涡轮工坊重接（V111-09）。

#### s3 抢下夜莺 GT

- 进入阶段时生成：
  - 目标车：`sports`，停在夜店后巷目标点附近；`key=target`；不可被任务外逻辑回收。
  - 车主：平民，站在目标车驾驶侧 40 px 内；`mission_npc=true`、`robbable=false`；不显示抢劫提示。
- HUD 提示 `[F] 抢车`（`prompt.carjack`）；目标标记跟随目标车。
- 玩家进入目标车：
  - 若车主存活且在 260 px 内：通缉 +1，车主逃跑 8 s，通知 `notify.carjack_witness`；播放 `notify.carjack` 也可，但不得重复加星。
  - 若车主已死亡/不在范围：不通缉，通知“抢车成功”。
  - 目标车归玩家驾驶；不自动扣钱、不自动清除通缉。
- 目标车在 s3 被毁：失败 `vehicle_destroyed`；有检查点 s3，重试重新生成目标车与车主。
- s3 检查点在进入阶段时保存；重试 s3 必须重新生成目标车/车主，不能引用已销毁实例。
- 玩家可先杀车主再抢车：不算失败；通缉不增加；这是“干净抢车”路径，但会留下尸体/目击风险（现有行人报警逻辑可触发）。

#### s4 送车到 7 号仓库

- 目标：`poi.warehouse`，半径 192 px；必须驾驶 `target`；停稳 1.5 s。
- 限时 420 s；HUD 显示倒计时与“车辆受损”提示。
- 目标车血量低于 40% 时提示 `tutorial.vehicle_damage`（只一次）；不强制失败。
- 目标车被毁：失败 `vehicle_destroyed`；有检查点 s4，重试恢复目标车位置/血量/朝向（来自 s4 检查点）。
- 到达并停稳后：
  - 自动让玩家下车（`exit_vehicle`），玩家落在车侧安全点；
  - 目标车留在仓库前，任务不再追踪；
  - 进入 s5 对话。
- 若玩家在 s4 被警察逮捕：走 V111-02；有检查点 s4，释放后可重试。
- 若玩家在 s4 死亡：失败 `death`；有检查点 s4，重试。
- 若玩家把目标车开出任务区域/丢弃：不额外失败；只要限时内送回即可；超时失败。

#### s5 与买家交接

- 买家 NPC 可只作为对话 speaker（`npc.buyer`），不需要生成世界 NPC；对话 3 行。
- 对话结束：
  - 奖励 $800 + 护甲 25；
  - `stats.missions +1`；
  - `completed` 加入 `main_02`；
  - `main_index` 从 1 变为 2；
  - 自动存档；
  - M03 变为可接取（`poi.cafe`，`order=2`）。
- 目标车保留在仓库前，不自动消失；玩家可再次上车开走，但任务已完成，不再结算。
- 成功后不强制清除通缉；若玩家带着 1 星完成，通缉继续按现有规则衰减。

### 1.3 状态机

```
idle
  └─ offer(main_02) → s1 dialogue
        └─ active s1 → s2 → s3 → s4 → s5 → completed
              ├─ timeout/death/vehicle_destroyed → failed
              │     ├─ checkpoint(s3/s4) → retry checkpoint → active
              │     └─ no checkpoint(s1/s2) → failed → 回发布点重接 → active s1
              └─ arrest → failed_pending_release → failed(arrest) → retry/重接
```

- `fail_mission` 幂等；同一帧被捕优先于 timeout。
- 重试 s3/s4 时，目标车/车主/检查点车辆必须重新实例化；不能引用已 `queue_free` 的节点。
- 完成/失败后清理敌人/拾取物；目标车按上述规则保留/恢复。

---

## 2. 数据增量：`data/missions.json`

### 2.1 M02 完整示例（可直接落库）

```json
{
  "id": "main_02",
  "kind": "main",
  "order": 1,
  "giver": "poi.garage",
  "title": "mission.m02.title",
  "brief": "mission.m02.summary",
  "reward": {
    "money": 800,
    "armor": 25
  },
  "repeatable": false,
  "auto_start": false,
  "accept_step": "s1",
  "revision": 2,
  "return_poi": "poi.garage",
  "fail": {
    "conditions": [
      "player_dead",
      "vehicle_destroyed:target",
      "time_expired"
    ]
  },
  "steps": [
    {
      "id": "s1",
      "type": "dialogue",
      "obj": "mission.m02.s1",
      "tutorial": "dialogue",
      "dialog": [
        "npc.mika|dlg.m02.intro.01",
        "npc.player|dlg.m02.intro.02",
        "npc.mika|dlg.m02.intro.03",
        "npc.player|dlg.m02.intro.04",
        "npc.mika|dlg.m02.intro.05"
      ]
    },
    {
      "id": "s2",
      "type": "goto",
      "target": "poi.club",
      "offset": [0, 120],
      "radius": 96,
      "time_limit": 360,
      "obj": "mission.m02.s2",
      "tutorial": "map"
    },
    {
      "id": "s3",
      "type": "carjack",
      "target": "poi.club",
      "offset": [0, 120],
      "radius": 180,
      "spawn_vehicle": {
        "key": "target",
        "id": "sports",
        "exact_spawn": true
      },
      "owner": {
        "faction": "civilian",
        "offset": [-40, 0],
        "witness_radius": 260,
        "flee_seconds": 8.0,
        "mission_npc": true,
        "robbable": false
      },
      "wanted_on_enter": 1,
      "checkpoint": true,
      "obj": "mission.m02.s3",
      "tutorial": "carjack"
    },
    {
      "id": "s4",
      "type": "vehicle_arrive",
      "target": "poi.warehouse",
      "radius": 192,
      "stop_seconds": 1.5,
      "time_limit": 420,
      "require_vehicle": "target",
      "exit_vehicle": true,
      "checkpoint": true,
      "obj": "mission.m02.s4",
      "tutorial": "vehicle_damage"
    },
    {
      "id": "s5",
      "type": "dialogue",
      "obj": "mission.m02.s5",
      "dialog": [
        "npc.buyer|dlg.m02.outro.01",
        "npc.player|dlg.m02.outro.02",
        "npc.buyer|dlg.m02.outro.03"
      ]
    }
  ]
}
```

### 2.2 字段语义

| 字段 | 语义 | 必须 |
| --- | --- | --- |
| `id` | 保持 `main_02` | 是 |
| `revision` | 任务结构版本；M02=2；用于旧档迁移 | 是 |
| `return_poi` | 失败/无检查点时指引的 POI；缺省用 `giver` | 否 |
| `accept_step` | 接取后从哪个 step 开始；M02 从 s1 对话开始 | 否 |
| `step.type = carjack` | 新步骤类型：生成目标车 + 车主，玩家进入目标车即完成 | 是 |
| `spawn_vehicle.key` | 任务内载具 key；`target` | 是 |
| `spawn_vehicle.id` | `sports`（夜莺 GT） | 是 |
| `spawn_vehicle.exact_spawn` | 优先在目标点生成；被占/阻挡时回退最近道路点 | 否 |
| `owner` | 车主 NPC 参数；无此字段则只生成空车 | 否 |
| `owner.mission_npc` | 不参与抢劫/普通行人 AI；不显示抢劫提示 | 是 |
| `owner.robbable` | `false`，防止被长按 E 抢 | 是 |
| `wanted_on_enter` | 满足目击条件时增加的通缉星数；默认 1 | 否 |
| `witness_radius` | 车主目击半径；超出则不通缉 | 否 |
| `flee_seconds` | 车主逃跑时长 | 否 |
| `exit_vehicle` | `vehicle_arrive` 完成后自动下车 | 否 |
| `checkpoint` | 进入阶段时保存检查点 | s3/s4 是 |
| `tutorial` | 一次性教学 key | 否 |

### 2.3 现有字段兼容

- `MissionManager` 已支持 `goto / dialogue / vehicle_enter / vehicle_arrive / interact / steal / deliver / escape / kill / collect`；`carjack` 是新增类型，只服务 M02，不影响旧任务。
- `carjack` 的 `_step_target` 与 `vehicle_arrive` 一致：优先返回任务载具位置；没有载具时返回 `target + offset`。
- `checkpoint` 的 `_save_checkpoint` 已保存 `_vehicle_map` 中的车辆；s4 检查点会保存目标车位置/血量/朝向；s3 检查点保存时目标车尚未生成，重试 s3 必须重新生成。
- `exit_vehicle` 只对 `vehicle_arrive` 生效；调用现有 `request_exit()`，不新增下车动画。

### 2.4 不新增的字段

| 字段 | 不做的原因 |
| --- | --- |
| `pursuit_car` / `owner_chase` | 需要新车辆 AI；本轮用警察通缉代替 |
| `carjack_minigame` | 不做撬锁/车窗小游戏；F 上车即完成 |
| `delivery_buyer_npc` | 买家只做对话 speaker，不生成世界 NPC |
| `mission_reward_vehicle` | 目标车不奖励给玩家；完成即交付 |
| `branch_choice` | M02 无分支；三选一留给 M05/P2 |

---

## 3. 数据增量汇总

| 文件 | 增量 | 说明 |
| --- | --- | --- |
| `data/missions.json` | M02 替换为 5 阶段；新增 `revision:2`、`return_poi`；M01 不加 `revision` | 旧 `main_02` 完成/失败列表保留 |
| `data/vehicles.json` | 新增交通画像字段：`traffic_weight`、`traffic_max_near`、`long_vehicle`、`arterial_only`、`straight_bias`、`min_segment_tiles`、`stuck_despawn`、`traffic_speed_scale` | 见 `02-art-phase2a.md` §3 |
| `data/building_style.json` | 新增建筑 2A 映射 | 见 `02-art-phase2a.md` §2 |
| `data/i18n/zh.json`、`en.json` | 新增 29 键；改写 2 键 | 见 §4 |
| `data/crime.json` | 不改 | 被捕/抢劫参数沿用 |
| `data/shops.json` | 不改 | M02 无新商品 |
| `data/city.json` | 不改 | 不新增 POI；`poi.club`/`poi.warehouse` 已有 |
| 存档 payload | `mission_state.mission_revision`（map）、`mission_state.revision_reset`（临时） | 不升 `save_version` |

### 3.1 `mission_revision` 迁移规则

| 情况 | 行为 |
| --- | --- |
| 存档 active 为空 | 不处理 |
| active 任务数据没有 `revision` 字段（如 M01） | 不比较，不重置 |
| active 任务数据有 `revision`，存档 `mission_revision[id]` 相同 | 正常恢复 |
| active 任务数据有 `revision`，存档没有/不同（旧 M02） | 清空 `active/step/progress/checkpoint`；把 `revision_reset=main_02`；`completed`/奖励不回滚；任务回到可接取 |
| 玩家在旧 M02 已完成 | `completed` 保留；`main_index` 不回退；新 M02 不再出现（符合“已完成不回滚”） |
| 旧 M02 失败列表 | 保留；重新接取时清除该 id 的 failed |

- 迁移在 `Game.load_game()` 读完 `mission_state` 后执行；`MissionManager.setup()` 消费 `revision_reset` 并提示 `mission.revision_reset`，然后清除该临时字段。
- 迁移不修改 `save_version`；下次保存自然写入新 `mission_revision`。
- 旧档摘要 key `mission.main_02.title` 由 `Loc.save_mission_title()` 映射到 `mission.m02.title`（见 `01-legacy-and-ui.md` §1）。

### 3.2 `carjack` 运行时状态

| 状态 | 需要保存 | 说明 |
| --- | --- | --- |
| 目标车引用 | `_vehicle_map["target"]` | s4 检查点保存车辆；s3 重试重新生成 |
| 车主引用 | `_mission_owner` | 不进入存档；重试/失败清理；死亡后置空 |
| 是否已升星 | `_carjack_wanted_applied` | 防止重复加星；阶段切换时重置 |
| 目标车是否被摧毁 | `destroyed_flag` | 失败并清理 |

---

## 4. i18n 增量（中英各 29 个新键）

> 目标：`682 + 29 = 711` 键；zh/en 键集合完全一致、无空值。若开发额外加键，必须同步更新本表与冒烟 `i18n_key_parity`。
> 旧 `mission.main_02.*`（title/brief/o1/o2/o3/d1/d2/d3/dc1）**保留不删**，仅用于旧档回退；新任务数据不再引用。

### 4.1 新增键（29）

| # | key | zh | en |
| --- | --- | --- | --- |
| 1 | `mission.failed.arrest` | 你被逮捕了 | You were arrested |
| 2 | `arrest.busted_hint` | 你已被捕，不要抵抗 | You're under arrest. Don't resist. |
| 3 | `arrest.release` | 你在警局门口被释放 | Released outside the precinct |
| 4 | `save.corrupt_recoverable` | 存档损坏，可从备份恢复 | Save corrupted; backup available |
| 5 | `save.corrupt_unrecoverable` | 存档损坏，无法恢复 | Save corrupted; unrecoverable |
| 6 | `save.recover` | 恢复 | Recover |
| 7 | `mission.retry_none` | 没有可用检查点，请回任务发布点重新接取 | No checkpoint. Return to the mission giver. |
| 8 | `mission.retry_restart` | 按 R 从任务开头重试 | Press R to restart from the beginning |
| 9 | `mission.return_giver` | 返回任务发布点重新接取 | Return to the mission giver to restart |
| 10 | `mission.revision_reset` | 任务结构已更新，请重新接取 | Mission updated. Please accept it again. |
| 11 | `mission.m02.s1` | 接受米卡的收车委托 | Accept Mika's repo job |
| 12 | `mission.m02.s2` | 前往霓虹夜店后巷 | Go to the Neon Club back alley |
| 13 | `mission.m02.s3` | 抢下夜莺 GT | Steal the Nightingale GT |
| 14 | `mission.m02.s4` | 把车送到 7 号仓库 | Deliver the car to Warehouse 7 |
| 15 | `mission.m02.s5` | 与买家交接 | Hand the car to the buyer |
| 16 | `dlg.m02.intro.01` | 有个车主欠钱不还，车停在霓虹夜店后巷。 | An owner is behind on payments. The car is in the Neon Club back alley. |
| 17 | `dlg.m02.intro.02` | 夜莺 GT？那车可不便宜。 | A Nightingale GT? That's not cheap. |
| 18 | `dlg.m02.intro.03` | 所以才值钱。抢下来，送到 7 号仓库，别刮花。 | That's why it's worth it. Take it to Warehouse 7. Don't scratch it. |
| 19 | `dlg.m02.intro.04` | 车主会报警吗？ | Will the owner call the cops? |
| 20 | `dlg.m02.intro.05` | 会。所以动作快点。 | He will. So move fast. |
| 21 | `dlg.m02.outro.01` | 车到了？钥匙给我。 | The car's here? Keys. |
| 22 | `dlg.m02.outro.02` | 车况完好，一分没少。 | Full condition. Not a scratch missing. |
| 23 | `dlg.m02.outro.03` | 很好。钱已经转给米卡了。 | Good. Payment's already with Mika. |
| 24 | `npc.buyer` | 买家 | Buyer |
| 25 | `tutorial.carjack` | 靠近目标车按 F 抢车；车主可能报警 | Press F near the target car; the owner may call the cops |
| 26 | `tutorial.vehicle_damage` | 车辆受损会冒烟，撞毁就任务失败 | Damage makes the car smoke. Wreck it and the job fails. |
| 27 | `tutorial.chase` | 被警察追时甩开视野，通缉会逐渐下降 | Break line of sight to lose the cops; wanted decays over time |
| 28 | `prompt.carjack` | 抢车 | Steal car |
| 29 | `notify.carjack_witness` | 车主报警，通缉 +1 | The owner called the cops. Wanted +1. |

### 4.2 改写键（2）

| key | 旧 zh | 新 zh | 旧 en | 新 en |
| --- | --- | --- | --- | --- |
| `notify.welcome` | 欢迎来到黑潮市。去霓虹夜店找老陈。 | 欢迎来到黑潮市。去涡轮工坊找米卡。 | Welcome to Blacktide. Find Chen at the Neon Club. | Welcome to Blacktide. Find Mika at Turbo Works. |
| `mission.m02.summary` | 一辆夜莺 GT 的车主拖欠贷款，老莫让你把车收回来。 | 一辆夜莺 GT 的车主拖欠贷款，米卡让你把车收回来，送到 7 号仓库。 | A Nightingale GT owner is behind on payments. Mo wants the car back. | A Nightingale GT owner is behind on payments. Mika wants it delivered to Warehouse 7. |

### 4.3 保留但不再引用的旧键

| key | 用途 |
| --- | --- |
| `mission.main_02.title` / `.brief` | 旧档摘要回退；`Loc.save_mission_title` 映射到 `mission.m02.title` |
| `mission.main_02.o1..o3` | 旧任务数据不再使用；保留一版避免旧档/截图/文档断链 |
| `mission.main_02.d1..d3` / `.dc1` | 同上 |
| `arrest.hint` | 被捕演出不再使用；保留给未来“未触发前投降提示” |
| `save.corrupt` / `save.recovered` | 短标签/恢复完成提示继续使用 |

### 4.4 文案规则

- 任务目标一律用动词开头、不超过 18 个汉字/60 英文字符；HUD 单行显示不截断。
- 对话每行不超过 42 个汉字/110 英文字符；超出用现有对话框自动换行。
- 英文使用 `Nightingale GT` 作为车型专名；中文“夜莺 GT”保持一致。
- 金额用 `$800`；不写“八百美元”。
- 不在任务目标里写“按 F/E/R”以外的长操作说明；操作放 tutorial。
- 英文不使用中文标点；中文不使用英文句号。

### 4.5 字体子集

- 新增中文逐字检查是否在现有 Noto Sans SC 子集内；重点字：夜、莺、巷、抢、刮、钥、匙、捕、释、恢、复、毁、警、察、追、甩、踪。
- 若缺字：优先换用子集内同义字；仍缺则重新子集化并记录 README；不得显示方框/空白。
- 英文 U+0020~U+007E + `·`/`—` 由现有字体覆盖，不需要子集化。

---

## 5. 任务与系统交互

| 系统 | 交互 | 要求 |
| --- | --- | --- |
| 通缉 | 抢车目击 +1 | 复用 `Game.add_wanted`；不重复加星；3 星以上仍拒捕 |
| 警察 | 追捕/开枪/逮捕 | 复用现有 `Spawner._police_logic`；M02 不新增警察 AI |
| 被捕 | 任务失败 `arrest` | 走 V111-02；有检查点 s4 可重试 |
| 死亡 | 失败 `death` | 任务中不进医院；检查点重试 |
| 载具 | 目标车/检查点 | 目标车不被交通系统回收；s4 检查点保存目标车 |
| 交通 | 目标车/救护/巴士 | 目标车生成不占用交通上限；救护/巴士不阻塞仓库入口 |
| 商店/安全屋 | 无 | M02 不新增商店/安全屋交互 |
| 存档 | 任务进度/检查点 | 进入 s3/s4 保存 checkpoint；完成自动存档；失败不自动存档 |
| 随机事件 | 不打断主线 | 有 active/failed 任务时不启动 ambient |
| i18n | 目标/对话/失败 | 全部 key 化；语言切换即时刷新 |

---

## 6. 验收标准（AC-M02-01~08）

| ID | 步骤 | 断言 |
| --- | --- | --- |
| AC-M02-01 | M01 完成后回涡轮工坊 | 任务列表出现“第一单”；奖励显示 $800 + 护甲 25；M03 不出现 |
| AC-M02-02 | 接取 M02 | s1 对话 5 行；对话结束目标变“前往霓虹夜店后巷”；无传送 |
| AC-M02-03 | 到夜店后巷 | 目标车（跑车）与车主出现；HUD 提示 `[F] 抢车`；车主无抢劫提示 |
| AC-M02-04 | 在车主存活且 260 px 内上车 | 通缉 +1；车主逃跑；通知 `车主报警，通缉 +1`；只加一次 |
| AC-M02-05 | 先杀车主再上车 | 通缉不增加；通知“抢车成功”；任务继续 |
| AC-M02-06 | 送车到 7 号仓库并停稳 1.5 s | 自动下车；进入 s5 对话；目标车留在仓库前 |
| AC-M02-07 | 完成 s5 | 奖励 $800、护甲 +25；`stats.missions+1`；`completed` 含 `main_02`；`main_index=2`；M03 可接；自动存档 |
| AC-M02-08 | 失败/重试 | s3 目标车被毁 → 检查点重试重新生成车/车主；s4 被毁/被捕 → s4 检查点恢复目标车；s2 超时 → 回涡轮工坊重接；无 timeout 叠加 |

### 6.1 手动全流程脚本（QA/开发共用）

1. 读取 M01 完成后的存档，或新游戏完成 M01。
2. 到涡轮工坊，确认 M02 在列表；接取，记录金钱/护甲/通缉。
3. 按 M 看目标在霓虹夜店；开车或步行到后巷。
4. 确认目标车/车主/`[F] 抢车`；先不杀车主，直接上车。
5. 确认通缉 +1、车主逃跑、HUD 目标变 7 号仓库、倒计时 7:00。
6. 故意撞目标车到低血量，确认冒烟/提示；不要撞毁。
7. 到仓库，停稳 1.5 s，确认自动下车与交接对话。
8. 完成对话，确认 $800、护甲 +25、M03 出现在咖啡馆。
9. 重读 s3 检查点/失败路径：
   - 回夜店阶段，用枪打爆目标车 → 失败；按 R 重试 → 车/车主重新出现；
   - s4 被警察逮捕 → 任务失败 `arrest`；释放后按 R 从 s4 恢复；
   - s2 超时 → 失败面板持久，目标指向涡轮工坊；回工坊重接。

### 6.2 回归点

- M01 8 阶段全流程不受影响；奖励 $300 不变。
- S01/S02/R02 数据与冒烟不受影响。
- M03~M05 旧模板仍可接取（本轮不重做）；M02 完成后 `main_index=2`，M03 可接。
- 旧 M02 存档：
  - 进行中 → 清空 active，回可接取，提示“任务结构已更新”；
  - 已完成 → 不重复出现，`main_index` 不回退；
  - 旧摘要 key → 显示“第一单/First Job”。
- 车辆/检查点/被捕/失败面板/自动存档全部按 v0.1.1 机制。

---

## 7. 明确不做（M02 范围内）

| 项 | 原因 | 去向 |
| --- | --- | --- |
| 车主驾车追车 AI | 需要新车辆 AI/寻路/碰撞 | P1/P2 |
| 撬锁/砸窗小游戏 | 新交互系统 | P2 |
| 目标车损毁三阶段贴图 | 新美术 | P2 |
| 买家世界 NPC/仓库室内交接 | 无室内 | P1/P2 |
| M02 分支/多结局 | 任务状态机需分支旗标 | P2 |
| M03 重做 | 本轮只做 M02 | P1（v0.1.3） |
| 新车型/夜莺 GT 专属贴图 | 套件无；用现有 `sports` | P1 美术 |
| 任务中电台/电话 | 无电话系统 | P2 |

---

## 8. 交付检查表

- [ ] `data/missions.json` 中 `main_02` 为 5 阶段，`revision=2`，`giver=poi.garage`。
- [ ] `carjack` 步骤能被 `MissionManager` 识别，s3/s4 检查点有效。
- [ ] 目标车/车主生成、目击升星、先杀车主路径、重复加星保护全部验证。
- [ ] s4 自动下车、s5 对话、奖励/解锁/自动存档验证。
- [ ] 旧 M02 进行中/已完成两种存档迁移验证。
- [ ] zh/en 各 711 键，键集合一致，无空值；旧 `mission.main_02.*` 保留。
- [ ] 字体子集覆盖新增中文；无方框/缺字。
- [ ] 冒烟 `m02_full_playthrough` PASS；旧 `m01_full_playthrough` 仍 PASS。
