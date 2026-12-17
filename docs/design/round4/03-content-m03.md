# v0.1.3 内容与数据：M03「洗车生意」重做、JSON 与 i18n 增量

> 目标：把 v0.1.2 仍是 3 步旧模板的 `main_03` 重做成一条可完整游玩的 6 阶段主线，验证“抢车 → 2 星通缉 → 60 s/3 波防守 → 喷漆消星 → 交付”的第二条任务结构，同时不扩地图、不新增 POI、不做车主追车 AI、不做室内喷漆房。
> 本文只写任务行为、数据字段、i18n 词条、迁移与验收，不写实现代码。

---

## 0. 设计口径

| 项 | 决策 |
| --- | --- |
| 任务 ID | **保持 `main_03`**，不改成 `m03_car_wash`；避免旧存档完成列表失效 |
| i18n 命名 | 新文案用 `mission.m03.*` / `dlg.m03.*` / `tutorial.*` / `notify.m03_*`；旧 `mission.main_03.*` **保留不删** |
| 发布者 | `poi.garage`（涡轮工坊，米卡） |
| 前置 | M02 完成（`main_index >= 2`） |
| 地点 | 涡轮工坊 → 霓虹夜店后巷 → 7 号仓库喷漆间 → 涡轮工坊 |
| 奖励 | **$1,200 + 护甲 50**；`main_index` 2→3；解锁 M04（`poi.cafe`，`order=3`） |
| 阶段 | **6 阶段**；检查点 s3、s4（s4 在“到达仓库”时保存，不是进入阶段瞬间） |
| 目标车 | `sports`（夜莺 GT 贴图/参数）；不新增车型 |
| 车主 | 赤蛇帮成员，武装；`mission_npc=true`、`robbable=false`；进入目标车**无条件 +2 星** |
| 防守 | 60 s、3 波、每波 3 人、同屏上限 6；复用现有 gang AI/武器；不新增 Boss |
| 喷漆 | 靠近目标车长按 E **2.0 s**；开始即消星，2 s 淡出淡入完成；不修车 |
| 失败 | 玩家死亡、目标车被毁、超时、被捕、离开防守区 8 s |
| 可重复 | 否；完成/失败后可回发布点重接（失败）或不再出现（完成） |

### 0.1 与迭代清单/GDD 的差异（必须记录，避免开发误解）

| 来源 | 本方案 | 原因 |
| --- | --- | --- |
| 迭代清单 C-01：修车厂接取 → 抢/收目标车 → 送到喷漆点 → 守住 60 s/3 波 → 喷漆消星 → 送回安全屋 | 修车厂接取 → 夜店抢车 → 7 号仓库防守 → 喷漆 → 送回**涡轮工坊** | 复用现有 POI；不新增 `poi.spray`，不把车送进安全屋（安全屋不是交车点） |
| 迭代清单 C-02：优先复用 `poi.garage` 工位做喷漆 | 喷漆放在 `poi.warehouse` 喷漆间 | 仓库已有车库门/工业立面，叙事更合理；仍不新增 POI；工坊作为接取/交付点 |
| GDD：M03 码头火并（薇拉/赤蛇帮交易） | 洗车生意（米卡/赤蛇帮跑车） | 旧 M03 仍是 3 步模板且无喷漆/防守；本轮按迭代清单重做；旧标题/词条保留给旧档 |
| 防守可复用 gang/police AI | 波次只生成 gang；警察按正常通缉规则出现，不专用抑制 | 不新增“警察抑制”系统；若实测过难，只调每波人数/同屏上限，不改结构 |
| 喷漆 2 s 黑屏 | 长按 E 2.0 s + 0.85 黑屏淡出淡入；开始即消星 | 避免玩家在喷漆动画中被警察击杀导致重打防守；2 s 仍是“黑屏”体验 |

> 如果后续要加“车主驾车追车”“室内喷漆房”“多波 Boss”，必须作为 P1/P2 独立任务，不得塞进本轮 `main_03`。

---

## 1. M03 六阶段

### 1.1 流程总表

| # | ID | 类型 | 目标 | 完成条件 | 失败 | 检查点 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `s1` | `dialogue` | 在涡轮工坊接受米卡的“洗车”委托 | 6 行对话结束 | — | — |
| 2 | `s2` | `goto` | 到霓虹夜店后巷 | 进入半径 96 px；限时 300 s | 超时 | — |
| 3 | `s3` | `carjack` | 从赤蛇帮手里抢下夜莺 GT | 玩家进入目标车 | 目标车被毁/玩家死亡/超时 | ✅（进入阶段时） |
| 4 | `s4` | `defend` | 把车开到 7 号仓库并守住 60 s | 车进入半径 192 px、停稳 1 s；防守 60 s 结束且车存活 | 车被毁/玩家死亡/到达超时/离开防守区 8 s | ✅（**到达并停稳后**） |
| 5 | `s5` | `spray` | 给跑车喷漆换牌 | 靠近车长按 E 2.0 s | 车被毁/玩家死亡 | 沿用 s4 |
| 6 | `s6` | `vehicle_arrive` | 把车开回涡轮工坊 | 目标车进入半径 160 px、停稳 1.5 s | 车被毁/玩家死亡/超时 360 s | 沿用 s4 |

### 1.2 阶段细节

#### s1 接受委托

- 玩家在涡轮工坊任务列表接取 M03（`giver=poi.garage`，`order=2`，M02 完成后出现）。
- 对话 6 行：客户要“干净”的跑车；目标是赤蛇帮停在霓虹后巷的夜莺 GT；开到 7 号仓库喷漆换牌；动作要快。
- 对话结束进入 s2；不传送玩家。
- 若玩家在对话中按 Esc，关闭对话但不接取；任务仍在列表。
- 接取时清除 `main_03` 的 failed 标记与旧检查点；不重置 `main_index`。

#### s2 到霓虹夜店后巷

- 目标：`poi.club` + `offset [0,120]`，半径 96 px。
- 限时 300 s；HUD 显示倒计时。
- 到达后进入 s3；不清除通缉、不强制战斗。
- 超时：失败 `timeout`；无检查点 → 回涡轮工坊重接（V111-09）。

#### s3 抢下夜莺 GT

- 进入阶段时生成：
  - 目标车：`sports`，停在夜店后巷目标点附近；`key=target`；不可被任务外逻辑回收。
  - 车主：赤蛇帮成员，站在目标车驾驶侧 40 px 内；`mission_npc=true`、`robbable=false`、`armed=true`；不显示抢劫提示；会攻击玩家。
- HUD 提示 `[F] 抢车`（`prompt.carjack`）；目标标记跟随目标车。
- 玩家进入目标车：
  - **无条件**通缉 +2（不检查车主是否存活/目击），通知 `notify.m03_alarm`；
  - 车主若存活，逃跑/继续攻击按现有 gang AI；不重复加星；
  - 目标车归玩家驾驶；不自动扣钱、不自动清除通缉；
  - `_m03_alarm_applied=true`，阶段内只加一次。
- 玩家可先杀车主再上车：仍然 +2 星（与 M02 的“干净抢车”不同；M03 是帮派车，有警报）。
- 目标车在 s3 被毁：失败 `vehicle_destroyed`；检查点 s3 重试必须重新生成目标车与车主，不能引用已销毁实例。
- s3 检查点在进入阶段时保存；重试 s3 重置 `_m03_alarm_applied=false`。

#### s4 7 号仓库防守

- 玩家驾驶目标车进入 `poi.warehouse` 半径 192 px，速度 <26 px/s 持续 1.0 s：
  - 保存检查点（**到达检查点**，不是进入阶段瞬间）：玩家位置、生命、护甲、通缉=2、目标车位置/朝向/血量、step=3（s4 索引）；
  - 开始 60 s 防守；
  - HUD 目标切换为“守住 60 秒”；显示倒计时。
- 波次：
  - 第 1 波：t=0，3 名 gang，从目标车 360~520 px 外生成；
  - 第 2 波：t=20 s，3 名 gang；
  - 第 3 波：t=40 s，3 名 gang；
  - 同屏敌人上限 6；上一波未清空时，下一波只补到上限，不额外叠加；
  - 敌人优先攻击玩家；玩家在车内时攻击车辆/玩家；复用现有 gang AI，不新增专用 AI。
- 防守期间：
  - 通缉保持 2；警察按正常通缉规则出现/攻击，不做专用抑制；
  - 目标车血量 <40% 时提示 `notify.m03_car_critical` 一次；
  - 玩家离开目标车 280 px 超过 4 s：提示 `mission.defend_return`；
  - 玩家离开 280 px 连续 8 s：失败 `left_area`；
  - 目标车被毁：失败 `vehicle_destroyed`；
  - 玩家死亡：失败 `death`（有检查点，按 QA-1201 死亡序列，3.2 s 后自动重试 s4 到达检查点）。
- 60 s 结束：
  - 存活敌人停止追击并在 3 s 内撤退/清理；
  - 进入 s5；目标车保留当前位置/血量；
  - 不自动清通缉（喷漆才清）。
- 到达超时：`time_limit=360` 仅用于“开车到仓库”；到达后防守 60 s 不受该限时影响。
- 重试 s4：从到达检查点恢复，目标车回到仓库前、血量/朝向右检查点、通缉=2、玩家在仓库安全点、生命/护甲恢复；清空波次/敌人；防守计时重置 60 s。

#### s5 喷漆换牌

- 玩家需在目标车 140 px 内，长按 E 2.0 s：
  - 开始时：通缉清零（`set_wanted(0)`），警察失去目标，通知 `notify.m03_police_clear`；播放 0.85 黑屏淡出/淡入（总时长 2.0 s）；
  - 完成时：通知 `notify.m03_sprayed`；目标车保留当前血量（不修车）；进入 s6；
  - 松开 E / 离开 140 px / 上车：取消，不消星，可重试；
  - 目标车被毁/玩家死亡：失败；沿用 s4 检查点（低风险：此时通缉已清零，通常无警察）。
- 喷漆期间不生成新敌人；已存在的子弹/爆炸仍可造成伤害（但玩家已消星，警察停火）。
- 喷漆不扣钱、不需要材料、不改变车牌数据（视觉换牌即可）。

#### s6 送回涡轮工坊

- 目标：`poi.garage`，半径 160 px；必须驾驶 `target`；停稳 1.5 s。
- 限时 360 s；HUD 显示倒计时与“车辆受损”提示（`tutorial.vehicle_damage` 已看过则不重复）。
- 目标车被毁：失败 `vehicle_destroyed`；沿用 s4 检查点（重打防守+喷漆）。
- 到达并停稳：
  - 自动让玩家下车（`exit_vehicle`），玩家落在车侧安全点；
  - 目标车留在工坊前，任务不再追踪；
  - 进入结算。
- 结算：
  - 奖励 $1,200 + 护甲 50；
  - `stats.missions +1`；
  - `completed` 加入 `main_03`；
  - `main_index` 2→3；
  - 自动存档；
  - M04 变为可接取（`poi.cafe`，`order=3`）；
  - 目标车保留，可再次上车开走，但任务已完成，不再结算。
- 成功后不强制清除通缉（此时已为 0）。

### 1.3 状态机

```
idle
  └─ offer(main_03) → s1 dialogue
        └─ active s1 → s2 → s3(CP1) → s4(CP2 on arrive) → s5 → s6 → completed
              ├─ timeout/death/vehicle_destroyed/left_area → failed
              │     ├─ checkpoint(s3/s4) → retry checkpoint → active
              │     └─ no checkpoint(s1/s2) → failed → 回发布点重接 → active s1
              └─ arrest → failed_pending_release → failed(arrest) → retry/重接
```

- `fail_mission` 幂等；同一帧被捕优先于 timeout；死亡优先于被捕（QA-1201/1202）。
- 重试 s3/s4 时，目标车/车主/敌人/拾取物必须重新实例化；不能引用已 `queue_free` 的节点。
- 完成/失败后清理敌人/拾取物；目标车按上述规则保留/恢复。
- 存档/读档：M03 active 时，读档后从最近检查点恢复；若当前 step 高于检查点 step，回到检查点 step；若没有检查点，回到发布点重新接取，并提示 `mission.revision_reset`（避免半波次/半喷漆的坏状态）。不重复发奖励。

---

## 2. 数据增量：`data/missions.json`

### 2.1 M03 完整示例（可直接落库）

```json
{
  "id": "main_03",
  "kind": "main",
  "order": 2,
  "giver": "poi.garage",
  "title": "mission.m03.title",
  "brief": "mission.m03.summary",
  "reward": {
    "money": 1200,
    "armor": 50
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
      "time_expired",
      "left_area"
    ]
  },
  "steps": [
    {
      "id": "s1",
      "type": "dialogue",
      "obj": "mission.m03.s1",
      "tutorial": "dialogue",
      "dialog": [
        "npc.mika|dlg.m03.intro.01",
        "npc.player|dlg.m03.intro.02",
        "npc.mika|dlg.m03.intro.03",
        "npc.player|dlg.m03.intro.04",
        "npc.mika|dlg.m03.intro.05",
        "npc.mika|dlg.m03.intro.06"
      ]
    },
    {
      "id": "s2",
      "type": "goto",
      "target": "poi.club",
      "offset": [0, 120],
      "radius": 96,
      "time_limit": 300,
      "obj": "mission.m03.s2",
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
        "faction": "gang",
        "offset": [-40, 0],
        "armed": true,
        "mission_npc": true,
        "robbable": false,
        "flee_seconds": 0.0
      },
      "wanted_on_enter": 2,
      "require_witness": false,
      "checkpoint": true,
      "time_limit": 240,
      "obj": "mission.m03.s3",
      "tutorial": "carjack"
    },
    {
      "id": "s4",
      "type": "defend",
      "target": "poi.warehouse",
      "arrive_radius": 192,
      "stop_seconds": 1.0,
      "time_limit": 360,
      "require_vehicle": "target",
      "duration": 60.0,
      "waves": [
        {"at": 0.0, "count": 3, "type": "gang"},
        {"at": 20.0, "count": 3, "type": "gang"},
        {"at": 40.0, "count": 3, "type": "gang"}
      ],
      "max_alive": 6,
      "spawn_radius": [360, 520],
      "leash_radius": 280,
      "leash_grace": 8.0,
      "checkpoint_on": "arrive",
      "obj": "mission.m03.s4",
      "tutorial": "defend"
    },
    {
      "id": "s5",
      "type": "spray",
      "target_vehicle": "target",
      "radius": 140,
      "hold_seconds": 2.0,
      "clear_wanted": true,
      "fade": true,
      "obj": "mission.m03.s5",
      "tutorial": "spray"
    },
    {
      "id": "s6",
      "type": "vehicle_arrive",
      "target": "poi.garage",
      "radius": 160,
      "stop_seconds": 1.5,
      "time_limit": 360,
      "require_vehicle": "target",
      "exit_vehicle": true,
      "obj": "mission.m03.s6",
      "tutorial": "vehicle_damage"
    }
  ]
}
```

### 2.2 字段语义

| 字段 | 语义 | 必须 |
| --- | --- | --- |
| `id` | 保持 `main_03` | 是 |
| `revision` | 任务结构版本；M03=2；用于旧档迁移 | 是 |
| `return_poi` | 失败/无检查点时指引的 POI；缺省用 `giver` | 否 |
| `accept_step` | 接取后从哪个 step 开始；M03 从 s1 对话开始 | 否 |
| `step.type = defend` | 新步骤类型：到达 + 停稳 + 防守波次 | 是 |
| `defend.arrive_radius` | 目标车进入仓库的到达半径 | 是 |
| `defend.stop_seconds` | 到达后停稳时间，才保存检查点/开始计时 | 是 |
| `defend.time_limit` | 只限制“开车到仓库”的时间；不含防守 60 s | 是 |
| `defend.duration` | 防守时长；M03=60 s | 是 |
| `defend.waves` | 波次数组；`at` 为开始后秒数，`count` 为人数，`type` 为敌人类型 | 是 |
| `defend.max_alive` | 同屏敌人上限；M03=6 | 是 |
| `defend.spawn_radius` | 敌人距目标车的生成半径范围 | 是 |
| `defend.leash_radius` | 玩家离目标车超过该半径开始计时 | 是 |
| `defend.leash_grace` | 离开防守区允许秒数；M03=8 s | 是 |
| `defend.checkpoint_on` | `"arrive"`：到达并停稳后才保存检查点 | 是 |
| `step.type = spray` | 新步骤类型：长按 E 喷漆、消星、淡出淡入 | 是 |
| `spray.target_vehicle` | 需要喷漆的载具 key；M03=`target` | 是 |
| `spray.radius` | 玩家距车半径 | 是 |
| `spray.hold_seconds` | 长按秒数；M03=2.0 | 是 |
| `spray.clear_wanted` | 开始时清通缉；M03=true | 是 |
| `spray.fade` | 是否黑屏淡出淡入；M03=true | 是 |
| `carjack.owner.faction` | M03 用 `gang`（不是 `civilian`） | 是 |
| `carjack.owner.armed` | 车主武装并攻击玩家 | 是 |
| `carjack.require_witness` | `false`：无论车主是否目击/存活都加星；M02 不写或 true | 是 |
| `carjack.wanted_on_enter` | M03=2；阶段内只加一次 | 是 |
| `vehicle_arrive.exit_vehicle` | 完成后自动下车；M03 s6=true | 否 |

### 2.3 现有字段兼容

- `MissionManager` 已支持 `goto / dialogue / vehicle_enter / vehicle_arrive / interact / steal / deliver / escape / kill / collect`；`defend`、`spray` 是新增类型，只服务 M03，不影响旧任务。
- `carjack` 已由 M02 验证；M03 只扩展 `owner.faction=gang`、`owner.armed=true`、`require_witness=false`、`wanted_on_enter=2`。
- `checkpoint` 已保存玩家位置、生命、护甲、通缉、载具（id/pos/rotation/health）；M03 的 s4 到达检查点复用该结构，不新增存档版本。
- `exit_vehicle` 只对 `vehicle_arrive` 生效；调用现有 `request_exit()`，不新增下车动画。
- 旧 `main_03` 的 3 步结构与 `mission.main_03.*` 词条保留在数据/词条历史中，但新任务数据不再引用。

### 2.4 不新增的字段

| 字段 | 不做的原因 |
| --- | --- |
| `pursuit_car` / `owner_chase` | 需要新车辆 AI；M03 用帮派车主 + 2 星警察 |
| `spray_shop` / `new_poi` | 复用 `poi.warehouse`，不新增 POI/地图改动 |
| `defend_boss` / `wave_boss` | 本轮不做 Boss；只做 3 波普通 gang |
| `police_suppress` | 不新增警察抑制系统；沿用正常通缉 |
| `mission_reward_vehicle` | 目标车不奖励给玩家；完成即交付 |
| `branch_choice` | M03 无分支；三选一留给 M05/P2 |
| `interior_spray` | 无室内；喷漆在仓库门口完成 |

---

## 3. 数据增量汇总

| 文件 | 增量 | 说明 |
| --- | --- | --- |
| `data/missions.json` | `main_03` 替换为 6 阶段；新增 `revision:2`、`return_poi`、`defend/spray` 字段；giver 改 `poi.garage`；奖励 $1,200 + 护甲 50 | 旧 `main_03` 完成/失败列表保留 |
| `data/i18n/zh.json`、`en.json` | 新增 **31** 键；不删除旧 `mission.main_03.*` 9 键 | 总数 **712 + 31 = 743** |
| `data/vehicles.json` | 不改 | 目标车用现有 `sports`；救护/巴士权重不变 |
| `data/city.json` | 不改 | 不新增 POI；`poi.club`/`poi.warehouse`/`poi.garage` 已有 |
| `data/crime.json` | 不改 | 被捕/通缉参数沿用 |
| `data/building_style.json` | 只加 `night` 视觉参数与 `enabled_districts` | 见 `02-art-phase2a-closeout.md` |
| 存档 payload | `mission_state.mission_revision["main_03"]=2`；不升 `save_version` | 迁移见 §5 |

---

## 4. i18n 增量（中英各 31 个新键）

> 目标：`712 + 31 = 743` 键；zh/en 键集合完全一致、无空值。
> 旧 `mission.main_03.*`（title/brief/o1/o2/o3/d1/d2/d3/dc1）**保留不删**，仅用于旧档摘要；**不做 `main_03 → m03` 的标题映射**，旧完成档继续显示“码头火并”，新任务显示“洗车生意”。

| # | key | zh | en |
| --- | --- | --- | --- |
| 1 | `mission.m03.title` | 洗车生意 | Car Wash |
| 2 | `mission.m03.summary` | 米卡接了一单“洗车”生意：从赤蛇帮手里弄到一辆跑车，在 7 号仓库喷漆换牌，再开回涡轮工坊。 | Mika took a "car wash" job: take a sports car from the Red Serpents, respray it at Warehouse 7, and bring it back to the garage. |
| 3 | `mission.m03.s1` | 在涡轮工坊接受米卡的委托 | Take Mika's job at the garage |
| 4 | `mission.m03.s2` | 前往霓虹夜店后巷 | Go to the Neon Club back alley |
| 5 | `mission.m03.s3` | 从赤蛇帮手里抢下跑车 | Take the sports car from the Red Serpents |
| 6 | `mission.m03.s4` | 把车开到 7 号仓库，守住 60 秒 | Drive to Warehouse 7 and hold for 60 seconds |
| 7 | `mission.m03.s5` | 给跑车喷漆换牌 | Respray the car and change its plates |
| 8 | `mission.m03.s6` | 把车开回涡轮工坊 | Drive the car back to the garage |
| 9 | `dlg.m03.intro.01` | 米卡：有个客户想要一辆“干净”的跑车。 | Mika: A client wants a "clean" sports car. |
| 10 | `dlg.m03.intro.02` | 凯尔：干净是指没撞过，还是没主人？ | Kyle: Clean as in no scratches, or no owner? |
| 11 | `dlg.m03.intro.03` | 米卡：都没主人了，还谈什么撞没撞。赤蛇帮的夜莺 GT，停在霓虹后巷。 | Mika: It has no owner now, so scratches don't matter. A Red Serpent Nightingale GT, parked in the Neon back alley. |
| 12 | `dlg.m03.intro.04` | 凯尔：你让我去偷赤蛇帮的车？ | Kyle: You want me to steal from the Red Serpents? |
| 13 | `dlg.m03.intro.05` | 米卡：偷是难听的说法。客户管这叫“洗车”。开到 7 号仓库，喷漆换牌，再开回来。 | Mika: "Steal" is such an ugly word. The client calls it a car wash. Take it to Warehouse 7, respray it, bring it back. |
| 14 | `dlg.m03.intro.06` | 米卡：动作快点。他们发现车不见之前，你最好已经上路。 | Mika: Move fast. You want to be gone before they notice. |
| 15 | `dlg.m03.outro.01` | 米卡：漆面不错，牌子也干净。客户会满意的。 | Mika: Paint's good, plates are clean. The client will be happy. |
| 16 | `dlg.m03.outro.02` | 凯尔：赤蛇帮不会满意。 | Kyle: The Red Serpents won't be. |
| 17 | `dlg.m03.outro.03` | 米卡：那就别让他们找到车。钱和护甲在桌上。 | Mika: Then don't let them find the car. Money and armor are on the table. |
| 18 | `dlg.m03.radio.01` | 米卡（无线电）：第一波人往仓库去了，别让他们碰车。 | Mika (radio): First wave is heading to the warehouse. Keep them off the car. |
| 19 | `dlg.m03.radio.02` | 米卡（无线电）：还有两波。撑住。 | Mika (radio): Two more waves. Hold the line. |
| 20 | `dlg.m03.radio.03` | 米卡（无线电）：最后一波。喷漆快干了。 | Mika (radio): Last wave. The paint is almost dry. |
| 21 | `tutorial.defend` | 留在车附近，撑过 3 波进攻；车被毁任务失败 | Stay near the car and survive 3 waves; if the car is destroyed, the mission fails |
| 22 | `tutorial.spray` | 靠近车按住 E 喷漆；喷漆会清除通缉 | Hold E near the car to respray; respraying clears your wanted level |
| 23 | `notify.m03_wave` | 第 {n}/3 波进攻 | Wave {n}/3 incoming |
| 24 | `notify.m03_sprayed` | 喷漆完成，通缉已清除 | Respray complete. Wanted level cleared |
| 25 | `notify.m03_police_clear` | 警察失去了目标 | Police lost your trail |
| 26 | `notify.m03_car_critical` | 目标车快撑不住了 | The target car is falling apart |
| 27 | `mission.defend_return` | 回到车附近，否则任务失败 | Return to the car or the mission will fail |
| 28 | `mission.retry_resumed` | 已从检查点恢复 | Resumed from checkpoint |
| 29 | `death.sub_mission` | 3 秒后从最近检查点恢复 | Respawning at the last checkpoint in 3 seconds |
| 30 | `notify.m03_alarm` | 车主是赤蛇帮的人，通缉 +2 | The owner runs with the Red Serpents. Wanted +2. |
| 31 | `mission.failed.left_area` | 你离开了防守区域 | You left the defense area |

> 开发若额外加键，必须同步更新本表、`i18n_key_parity` 与 README 的键数；不得只加英文或只加中文。

### 4.1 词条使用规则

| 场景 | key |
| --- | --- |
| 任务标题/摘要 | `mission.m03.title` / `mission.m03.summary` |
| HUD 阶段目标 | `mission.m03.s1..s6` |
| 对话 | `dlg.m03.intro/outro/radio.*` |
| 一次性教学 | `tutorial.defend` / `tutorial.spray` |
| 波次/喷漆/警察/车辆临界 | `notify.m03_*` |
| 离开防守区警告 | `mission.defend_return` |
| 失败原因 `left_area` | `mission.failed.left_area` |
| 检查点恢复 | `mission.retry_resumed` |
| 任务中死亡倒计时 | `death.sub_mission`（有检查点） |
| 旧档迁移 | `mission.revision_reset`（已有） |

---

## 5. 迁移规则

### 5.1 `mission_revision` 迁移

| 情况 | 行为 |
| --- | --- |
| 存档 active 为空 | 不处理 |
| active 任务数据没有 `revision` 字段（如 M01/M02 已完成） | 不比较，不重置 |
| active 任务数据有 `revision`，存档 `mission_revision[id]` 相同 | 正常恢复 |
| active `main_03`，存档没有/小于 2（旧 3 步模板） | 清空 `active/step/progress/checkpoint`；`revision_reset=main_03`；`completed`/奖励/`main_index` 不回滚；任务回到 `poi.garage` 可接取 |
| 旧 `main_03` 已完成 | `completed` 保留；`main_index` 不回退；新 M03 不再出现（已完成不回滚） |
| 旧 `main_03` 已完成但 `main_index < 3` | 迁移时把 `main_index` 修正为 3，保证 M04 可接；不重复发奖励 |
| 旧 `main_03` 在 failed 列表 | 保留；重新接取时清除该 id 的 failed |
| 旧 `main_03` 摘要 | 旧 `mission.main_03.title` 直接显示“码头火并”；**不映射**到 `mission.m03.title`，避免改写玩家已完成的历史 |

- 迁移在 `Game.load_game()` 读完 `mission_state` 后执行；`MissionManager.setup()` 消费 `revision_reset`，通过 QA-1203 的通知队列在读档后显示一次，然后清除该临时字段。
- 迁移不修改 `save_version`；下次保存自然写入 `mission_revision["main_03"]=2`。
- M02 的 `revision=2` 迁移规则保持不变；不得因 M03 改动而重置 M02 已完成/进行中状态。

### 5.2 M03 运行时状态

| 状态 | 是否存档 | 说明 |
| --- | --- | --- |
| 目标车引用 | 检查点保存 id/pos/rotation/health | s4 到达检查点保存；s3 重试重新生成 |
| 车主引用 | 否 | 失败/重试清理；死亡后置空 |
| 是否已加星 | 否（阶段内临时） | `_m03_alarm_applied`；阶段切换/重试重置 |
| 防守计时/波次 | 否 | 读档从检查点重打 s4；不保存半波次 |
| 防守存活敌人 | 否 | 重试/读档清理 |
| 喷漆进度 | 否 | 读档回到 s4 检查点；不保存半喷漆 |
| 目标车是否被毁 | 否 | 失败并清理 |

### 5.3 读档行为

- M03 active 且存在检查点：从检查点恢复；若当前 step 高于检查点 step，回到检查点 step；不重复发奖励。
- M03 active 但没有检查点：清空 active，回到发布点重新接取，并提示 `mission.revision_reset`；避免 s4/s5 半状态坏档。
- 手动存档在 s4 防守/ s5 喷漆期间允许，但读档按上述规则回到最近检查点，不恢复半波次/半喷漆。
- 自动存档在 M03 完成时触发；失败/放弃不自动存档（沿用现有规则）。
- 冒烟专用：允许在 `--smoke` 下提供“快进防守计时/强制下一波”的调试入口，用于 55 项自动测试；正常游玩不得暴露，不得写入存档，不得改变波次/人数/时长配置。

---

## 6. 验收标准（AC-M03-01~12）

| # | 验收 | 方法 |
| --- | --- | --- |
| 1 | M02 完成后，涡轮工坊列表出现 M03；M02 未完成不出现 | 截图 + 任务列表 |
| 2 | s1 6 行对话；结束不传送；Esc 关闭不接取 | 截图 |
| 3 | s2 目标夜店后巷；300 s 倒计时；超时失败 `timeout` | 截图/日志 |
| 4 | s3 生成 `sports` + 武装帮派车主；`[F] 抢车`；无抢劫提示；进入车 +2 星且只一次；先杀车主仍 +2 | 截图 + 数值断言 |
| 5 | s3 目标车被毁：失败 `vehicle_destroyed`；R 重试重新生成车/车主，step=s3 | 截图 + 冒烟 |
| 6 | s4 到达仓库停稳后保存检查点；60 s/3 波（0/20/40）；同屏 ≤6；车血量 <40% 提示一次 | 截图 + 日志 |
| 7 | s4 目标车被毁/玩家死亡/离开 280 px 连续 8 s：对应失败；重试回到到达检查点，车/玩家/通缉=2 恢复 | 截图 + 冒烟 |
| 8 | s5 长按 E 2.0 s：开始消星、警察失去目标、黑屏淡出淡入；完成通知；不修车；松开取消 | 截图 + 数值断言 |
| 9 | s6 送到工坊停稳 1.5 s：自动下车；奖励 $1,200 + 护甲 50；`completed`、`main_index=3`、M04 可接、自动存档 | 截图 + 存档检查 |
| 10 | 任务中被捕：停表、`arrest` 失败、释放后面板；被捕期间免伤；有检查点可重试 | 截图 + 冒烟 |
| 11 | 任务中死亡：只显示死亡遮罩/倒计时；有检查点 3.2 s 后自动重试 s4；无失败面板重叠 | 截图 + 冒烟 |
| 12 | 旧 M03 进行中：清空回可接；旧完成不回滚且 M04 可接；提示只一次；中英/摘要正确 | 截图 + 日志 + 存档 |

### 6.1 回归

| 回归项 | 通过标准 |
| --- | --- |
| M01 8 阶段 | 完成/检查点/奖励不变 |
| M02 5 阶段 | 完成/2 检查点/奖励/迁移不变 |
| M03 完成后 M04 | `poi.cafe` 可接，任务链不断 |
| 旧 M03 完成档 | 摘要显示“码头火并”，不显示“洗车生意” |
| 任务失败/放弃/重接 | 失败面板持久；放弃后可重接；重接清 failed/检查点 |
| 存档 v2 | 槽 1/2/3、自动槽、`.bak`、v1 迁移不变 |
| 被捕/死亡 | QA-1201/1202 修复后不回归 |
| 交通/通缉 | 2 星警察追捕、救护/巴士、90° 吸附不变 |

---

## 7. 明确不做（M03 范围）

| 不做 | 原因 |
| --- | --- |
| 车主驾车追车 AI | 需要新车辆 AI/寻路；用帮派车主 + 2 星警察制造压力 |
| 撬锁/砸窗小游戏 | 新交互系统；F 上车即完成 |
| 新增 `poi.spray` 或任何新 POI | 复用 `poi.warehouse`；不改地图/小地图/存档坐标 |
| 室内喷漆房/仓库室内 | 无室内 tileset；P1 |
| 防守 Boss/精英怪 | 本轮只做 3 波普通 gang；Boss 留给后续 |
| 多分支/多结局 | 任务状态机无分支旗标；留给 M05/P2 |
| 警察抑制/专用追捕脚本 | 沿用正常通缉；不做专用系统 |
| 目标车奖励/可出售 | 完成即交付；不新增车辆归属/出售 |
| 夜莺 GT 专属新贴图 | 套件无；用现有 `sports` 贴图/参数 |
| 新武器/新敌人类型 | 复用现有 gang/武器 |
| 新音频资产 | 复用 `mission_complete`/`mission_fail`/`engine`/`siren` 等 |
