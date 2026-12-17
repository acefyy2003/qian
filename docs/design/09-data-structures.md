# 09 数据结构

## 1. 总则

- 所有内容数据为 UTF-8 JSON，顶层 `schema_version: 1`。
- 文件位于 `res://data/`，示例位于 `docs/design/data-examples/`，可直接复制到工程。
- 代码只实现通用规则；新增载具/武器/商店/任务/对话不需要改代码。
- ID 全局唯一，跨文件引用使用字符串 ID；禁止内嵌重复对象。
- 所有可见文本只存 i18n 键，不存中文/英文原文。
- 加载时进行 schema 校验：必填字段、类型、枚举、引用完整性、坐标范围、i18n 键存在性。校验失败在开发构建中报错并阻止进入游戏，发行构建回退默认值并记录日志。

### 1.1 文件清单

| 文件 | 内容 | 加载顺序 |
| --- | --- | --- |
| `data/i18n/zh_CN.json` | 中文词条 | 1 |
| `data/i18n/en_US.json` | 英文词条 | 1 |
| `data/world/world.json` | 分区、POI、道路、出生点、时间天气 | 2 |
| `data/vehicles.json` | 13 辆载具 | 3 |
| `data/weapons.json` | 9 种武器 + 弹药 | 3 |
| `data/shops.json` | 商店、货架、价格 | 4 |
| `data/police.json` | 通缉、犯罪、警察响应 | 4 |
| `data/dialogues.json` | 对话与过场 | 5 |
| `data/missions.json` | 主线/支线/随机事件 | 6 |
| `user://settings.json` | 设置 | 运行时 |
| `user://saves/slot_*.json` | 存档 | 运行时 |

### 1.2 通用类型

| 类型 | 表示 | 示例 |
| --- | --- | --- |
| ID | 小写字符串，`[a-z0-9_]` | `"veh_tide_lx"` |
| 坐标 | `[x, y]`，tile，保留 1 位小数 | `[210.0, 520.0]` |
| 颜色 | `"#RRGGBB"` | `"#2E6F95"` |
| 时间 | `"HH:MM"` | `"20:00"` |
| 百分比 | 0.0~1.0 | `0.7` |
| 枚举 | 固定小写字符串 | `"sedan"` |
| 引用 | 字符串 ID | `"wpn_pistol_m9"` |

---

## 2. 载具 schema（`vehicles.json`）

### 2.1 字段

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `id` | string | 是 | `veh_*` |
| `name_key` | string | 是 | i18n 键 |
| `class` | enum | 是 | sedan/taxi/sports/muscle/suv/pickup/van/truck/motorcycle/police/emergency |
| `seats` | int | 是 | 1~4 |
| `mass` | int | 是 | kg，200~8000 |
| `top_speed` | float | 是 | km/h |
| `accel` | float | 是 | m/s² |
| `brake` | float | 是 | m/s² |
| `reverse_speed` | float | 是 | km/h |
| `handling` | float | 是 | 1~10 |
| `grip` | float | 是 | 1~10 |
| `durability` | int | 是 | 车身 HP |
| `value` | int | 是 | $ |
| `sprite` | string | 是 | 资源路径 |
| `sounds` | object | 是 | engine/horn/crash |
| `spawn_weight` | object | 否 | 分区权重 0~1 |
| `flags` | string[] | 否 | civilian/police/emergency/radio/locked |

### 2.2 示例

```json
{
  "schema_version": 1,
  "vehicles": [
    {
      "id": "veh_tide_lx",
      "name_key": "vehicle.tide_lx.name",
      "class": "sedan",
      "seats": 4,
      "mass": 1400,
      "top_speed": 150,
      "accel": 6.5,
      "brake": 12,
      "reverse_speed": 40,
      "handling": 7,
      "grip": 7,
      "durability": 100,
      "value": 9000,
      "sprite": "res://assets/vehicles/tide_lx.png",
      "sounds": {
        "engine": "sfx_engine_sedan",
        "horn": "sfx_horn_car",
        "crash": "sfx_crash_medium"
      },
      "spawn_weight": { "oldtown": 0.9, "downtown": 0.7, "northshore": 0.8 },
      "flags": ["civilian", "radio"]
    }
  ]
}
```

完整数据见 `data-examples/vehicles.json`。

---

## 3. 武器 schema（`weapons.json`）

### 3.1 字段

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `id` | string | 是 | `wpn_*` |
| `name_key` | string | 是 | i18n 键 |
| `class` | enum | 是 | melee/sidearm/primary/throwable |
| `slot` | enum | 是 | melee/sidearm/primary/throwable |
| `damage` | float | 是 | 单发/单次伤害 |
| `pellet_count` | int | 否 | 霰弹弹丸数，默认 1 |
| `weakpoint_mult` | float | 是 | 弱点倍率 |
| `rpm` | int | 否 | 射速；近战为挥击/分钟 |
| `magazine` | int | 否 | 弹匣；近战/投掷为 0 |
| `reserve_max` | int | 否 | 备弹上限 |
| `reload_sec` | float | 否 | 换弹时间 |
| `range_m` | float | 是 | 有效射程/近战距离 |
| `spread_deg` | float | 否 | 基础散布（度） |
| `recoil_deg` | float | 否 | 单发后坐 |
| `vehicle_damage` | float | 否 | 对载具伤害 |
| `effect_radius` | float | 否 | 投掷物爆炸/燃烧半径（m） |
| `burn_dps` / `burn_seconds` | float | 否 | 燃烧持续伤害与时长 |
| `ammo_id` | string/null | 否 | `ammo_*` |
| `price` | int | 是 | $，0 表示不可购买 |
| `unlock` | string | 是 | 解锁条件/任务 ID/`start` |
| `flags` | string[] | 否 | auto/semi/pump/bolt/throwable/silent |

### 3.2 弹药

```json
{
  "schema_version": 1,
  "ammo": [
    { "id": "ammo_9mm", "name_key": "ammo.9mm.name", "price": 2, "bundle": 24, "bundle_price": 48 }
  ],
  "weapons": [
    {
      "id": "wpn_pistol_m9",
      "name_key": "weapon.pistol_m9.name",
      "class": "sidearm",
      "slot": "sidearm",
      "damage": 18,
      "pellet_count": 1,
      "weakpoint_mult": 1.5,
      "rpm": 300,
      "magazine": 12,
      "reserve_max": 120,
      "reload_sec": 1.3,
      "range_m": 45,
      "spread_deg": 1.2,
      "recoil_deg": 0.8,
      "vehicle_damage": 1.5,
      "ammo_id": "ammo_9mm",
      "price": 450,
      "unlock": "mission.m01_homecoming.done",
      "flags": ["semi"]
    }
  ]
}
```

完整数据见 `data-examples/weapons.json`。

---

## 4. 任务 schema（`missions.json`）

### 4.1 字段

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `id` | string | 是 | `m*` / `s*` / `r*` |
| `type` | enum | 是 | main/side/random |
| `act` | int | 是 | 1~3；支线/随机为 0 |
| `title_key` | string | 是 | i18n |
| `summary_key` | string | 是 | i18n |
| `giver` | string/null | 是 | NPC/POI ID |
| `repeatable` | bool | 是 | — |
| `cooldown_minutes` | int | 是 | 0 表示无冷却 |
| `prerequisites` | object | 是 | flags/missions/wanted/time |
| `start` | object | 是 | trigger/position/radius/icon |
| `stages` | array | 是 | 至少 1 个 |
| `fail` | object | 是 | conditions/retry_checkpoint/penalty |
| `rewards` | object | 是 | cash/items/unlocks/flags/respect |
| `bonus` | array | 否 | id/condition/cash 等条件奖励 |
| `dialogues` | object | 否 | intro/outro/confront/ending 等 |

`start.trigger` 枚举：`auto`（自动开始）、`marker`（地图标记接取）、`proximity`（靠近触发）、`phone`（电话触发）。

### 4.2 阶段字段

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `id` | string | 是 | 任务内唯一，如 `s1` |
| `type` | enum | 是 | 见 05 第 5.1 节 |
| `objective_key` | string | 是 | i18n |
| `checkpoint` | bool | 是 | 是否检查点 |
| `marker` | object | 否 | position/radius/icon |
| `params` | object | 是 | 类型参数 |
| `time_limit` | int/null | 否 | 秒 |
| `fail_conditions` | string[] | 否 | 覆盖任务级失败 |
| `on_enter` | object | 否 | dialogue/set_flags/spawn/wanted/give/tutorial |
| `on_complete` | object | 否 | set_flags/spawn/wanted/cash |
| `next` | string/null | 是 | 下一阶段，null 表示结束；`choice` 阶段可由选项的 `next` 覆盖 |

### 4.3 示例

见 05 第 6 节与 `data-examples/missions.json`。

---

## 5. 商店 schema（`shops.json`）

### 5.1 字段

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `id` | string | 是 | `shop_*` |
| `name_key` | string | 是 | i18n |
| `type` | enum | 是 | convenience/pawn/weapon/garage/clothes/hospital |
| `district` | string | 是 | 分区 ID |
| `door` | [x,y] | 是 | 门坐标 |
| `interior` | string | 是 | 室内场景 |
| `hours` | object | 是 | open/close，`"00:00"`~`"23:59"` |
| `unlock` | string | 是 | 解锁条件 |
| `buy_multiplier` | float | 否 | 买入价倍率，默认 1.0 |
| `sell_multiplier` | float | 否 | 卖出价倍率，默认 0.5 |
| `inventory` | array | 是 | item_id/kind/price/stock/unlock |

`inventory[].kind` 枚举：`weapon` / `ammo` / `consumable` / `service` / `upgrade` / `cosmetic`。`stock = -1` 表示无限量。

### 5.2 示例

```json
{
  "schema_version": 1,
  "shops": [
    {
      "id": "shop_iron_arms_oldtown",
      "name_key": "shop.iron_arms_oldtown.name",
      "type": "weapon",
      "district": "dist_oldtown",
      "door": [300.0, 700.0],
      "interior": "int_gunshop",
      "hours": { "open": "08:00", "close": "22:00" },
      "unlock": "mission.m04_dockside_heat.done",
      "buy_multiplier": 1.0,
      "sell_multiplier": 0.5,
      "inventory": [
        { "item_id": "wpn_pistol_m9", "price": 450, "stock": -1, "unlock": "mission.m01_homecoming.done" },
        { "item_id": "ammo_9mm", "price": 48, "stock": -1, "unlock": "mission.m01_homecoming.done" },
        { "item_id": "armor_pack_50", "price": 250, "stock": -1, "unlock": "mission.m04_dockside_heat.done" }
      ]
    }
  ]
}
```

完整数据见 `data-examples/shops.json`。

---

## 6. 对话 schema（`dialogues.json`）

### 6.1 字段

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `id` | string | 是 | `dlg_*` |
| `scene` | enum | 是 | cutscene/dialogue/phone/radio |
| `skippable` | bool | 是 | 是否可跳过 |
| `camera` | array | 否 | target/zoom/duration |
| `nodes` | array | 是 | 对话节点 |
| `on_end` | object | 否 | set_flags/give/unlock |

### 6.2 节点字段

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `id` | string | 否 | 默认按数组索引 |
| `speaker` | string | 是 | NPC ID 或 `narrator` |
| `portrait` | string | 否 | 头像表情 |
| `text_key` | string | 是 | i18n |
| `duration` | float | 是 | 自动推进秒数；有 `next` 时到点推进 |
| `next` | string/null | 否 | 下一节点 |
| `choices` | array | 否 | text_key/next/set_flag |
| `voice_key` | string | 否 | 预留配音 |
| `sfx` | string | 否 | 节点音效 |

### 6.3 示例

见 05 第 7.2 节与 `data-examples/dialogues.json`。

---

## 7. 世界 schema（`world.json`）

### 7.1 分区

```json
{
  "id": "dist_oldtown",
  "name_key": "district.oldtown.name",
  "rect": [0, 320, 420, 880],
  "palette": ["#7A3B2E", "#3A2A24", "#E8B86A"],
  "ambient": "sfx_traffic_ambience",
  "danger": 2,
  "control": 2
}
```

`rect = [x1, y1, x2, y2]`，单位 tile，右开区间。

### 7.2 POI

```json
{
  "id": "poi_mo_garage",
  "name_key": "poi.mo_garage.name",
  "district": "dist_oldtown",
  "door": [210.0, 520.0],
  "interior": "int_mo_garage",
  "type": "garage",
  "unlock": "start",
  "icon": "garage"
}
```

### 7.3 道路

```json
{
  "id": "road_tide_ave",
  "name_key": "road.tide_ave.name",
  "level": "arterial",
  "axis": "ew",
  "center": 600,
  "from": [0, 600],
  "to": [1280, 600],
  "width": 12,
  "speed_limit": 80,
  "lanes": 4,
  "traffic_lights": true
}
```

### 7.4 世界配置

```json
{
  "world_size": [1280, 1280],
  "chunk_size": 64,
  "spawn": [252.0, 560.0],
  "start_time": "08:00",
  "day_length_minutes": 24,
  "weather_weights": { "clear": 0.45, "cloudy": 0.25, "rain": 0.18, "storm": 0.07, "fog": 0.05 }
}
```

完整数据见 `data-examples/world.json`。

---

## 8. 通缉 schema（`police.json`）

### 8.1 字段

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `wanted.thresholds` | int[5] | 1~5 星阈值 |
| `wanted.response` | object[] | 星级/车辆/路障/直升机/搜索半径/逃脱时间/上限 |
| `crimes` | object[] | id/points/cooldown/witness_required |
| `escape` | object | 计时、降星间隔、洗白价格 |
| `roadblocks` | object | 距离/组成/概率 |
| `helicopter` | object | HP/速度/视野 |

### 8.2 示例

```json
{
  "schema_version": 1,
  "wanted": {
    "max_points": 1500,
    "thresholds": [100, 250, 500, 800, 1200],
    "response": [
      { "stars": 1, "cruisers": 2, "interceptors": 0, "foot_per_car": 2, "roadblock": false, "helicopters": 0, "search_radius": 80, "escape_seconds": 15, "spawn_interval": 8, "max_units": 3 }
    ],
    "escape": { "star_down_interval": 5, "bribe_per_star": 500, "cooldown_seconds": 10 }
  },
  "crimes": [
    { "id": "carjack", "points": 35, "cooldown": 2, "witness_required": true }
  ]
}
```

完整数据见 `data-examples/police.json`。

---

## 9. i18n schema（`zh_CN.json` / `en_US.json`）

### 9.1 结构

```json
{
  "schema_version": 1,
  "locale": "zh_CN",
  "fallback": "zh_CN",
  "entries": {
    "ui.menu.continue": "继续",
    "ui.menu.new_game": "新游戏",
    "mission.m01.title": "归乡",
    "mission.m01.summary": "出狱第一天，老莫让你去北岸取回一辆旧车。",
    "weapon.pistol_m9.name": "信标 M9",
    "vehicle.tide_lx.name": "潮汐 LX"
  }
}
```

### 9.2 规则

- `entries` 为扁平键值，键名小写点分；中英文件键集合必须完全一致。
- 占位符 `{name}`、`{count}`、`{money}` 必须保留；英文复数用 `{count} item/items` 规则由代码处理。
- 不允许空字符串；缺键回退中文并记录警告。
- 文本内不写颜色/换行标记；富文本只允许 `[b]`、`[color=...]`，由 UI 层解析。
- 任务阶段目标键命名：`mission.<mission_id>.<stage_id>`。
- 对话键命名：`dlg.<dialogue_id>.<node_id>`。
- 商店/POI/载具/武器名称：`<type>.<id_without_prefix>.name`。

### 9.3 关键键表（节选）

| 键 | 中文 | English |
| --- | --- | --- |
| `ui.menu.continue` | 继续 | Continue |
| `ui.menu.new_game` | 新游戏 | New Game |
| `ui.menu.load` | 读取存档 | Load Game |
| `ui.menu.settings` | 设置 | Settings |
| `ui.hud.money` | 金钱 | Cash |
| `ui.hud.wanted` | 通缉 | Wanted |
| `ui.hud.health` | 生命 | Health |
| `ui.hud.armor` | 护甲 | Armor |
| `ui.hud.escape` | 摆脱追捕 {seconds}s | Lose the cops {seconds}s |
| `ui.mission.failed` | 任务失败 | Mission Failed |
| `ui.mission.retry` | 从检查点重试 | Retry from Checkpoint |
| `ui.shop.buy` | 购买 | Buy |
| `ui.shop.owned` | 已拥有 | Owned |
| `mission.m01.title` | 归乡 | Homecoming |
| `mission.m01.summary` | 出狱第一天，老莫让你去北岸取回一辆旧车。 | Fresh out of prison, Mo sends you to Northshore to pick up an old car. |
| `mission.m01.s1` | 离开公寓 | Leave the apartment |
| `mission.m01.s2` | 步行到老莫修车厂 | Walk to Mo's Garage |
| `mission.m04.title` | 码头火并 | Dockside Heat |
| `mission.m12.title` | 最后一程 | Last Ride |
| `weapon.pistol_m9.name` | 信标 M9 | Beacon M9 |
| `vehicle.tide_lx.name` | 潮汐 LX | Tide LX |
| `district.oldtown.name` | 老城 | Old Town |
| `poi.mo_garage.name` | 老莫修车厂 | Mo's Garage |
| `dlg.m01.intro.01` | 五年了，凯尔。欢迎回来。 | Five years, Kyle. Welcome back. |

完整双语词条见 `data-examples/i18n-zh-CN.json` 与 `data-examples/i18n-en-US.json`。

---

## 10. 加载与校验

### 10.1 加载流程

```
Boot
 → 读取 settings.json（失败用默认）
 → 读取 i18n zh_CN/en_US，建立键集合
 → 读取 world.json，构建分区/POI/道路
 → 读取 vehicles.json / weapons.json / shops.json
 → 读取 police.json
 → 读取 dialogues.json / missions.json
 → 校验所有引用与 i18n 键
 → 进入主菜单
```

### 10.2 校验规则

| 规则 | 处理 |
| --- | --- |
| ID 唯一 | 重复报错，保留第一个 |
| 必填字段缺失 | 报错并跳过该条目 |
| 枚举越界 | 报错并使用默认值 |
| 数值范围（速度/伤害 > 0） | 报错并夹取 |
| 坐标越界（0~1280） | 报错并夹取 |
| 引用不存在（武器/任务/对话/商店） | 报错并移除该引用 |
| i18n 键缺失 | 英文回退中文；中文缺键显示 `[key]` 并记录 |
| 任务阶段 `next` 不存在 | 报错并设为 null |
| 任务无 `stages` | 跳过任务 |
| 商店 `door` 与 POI 不一致 | 警告（允许任务临时商店） |

### 10.3 热重载（开发构建）

- 按 `F6` 重新加载 JSON，不重启游戏。
- 热重载只更新数据，不重置玩家位置/任务进度；任务阶段变更需重新接取。
- 发布构建禁用热重载。

### 10.4 加载规范

1. 使用 Godot 的 JSON 解析接口读取文件，失败时记录文件路径并返回空字典。
2. 解析结果必须是 Dictionary；否则视为无效数据。
3. 解析后立即进行 schema 校验，不把原始 Dictionary 直接散落到业务层。
4. 运行时数据使用 Typed Array / Resource 缓存，避免每帧查字典。
5. 任务/存档写入使用带缩进的 JSON 序列化，保证可读与可 diff。

---

## 11. 数据验收清单

- [ ] 8 个 JSON 文件均通过 JSON 语法校验与 schema 校验。
- [ ] 所有 ID 唯一，所有跨文件引用可解析。
- [ ] 中英 i18n 键集合完全一致，无空值。
- [ ] 所有坐标在 0~1280 内，门坐标与 world.json 一致。
- [ ] 载具/武器参数与 03/04 文档一致。
- [ ] 主线 12、支线 6 组、随机 4 类在 missions.json 中结构正确（示例至少覆盖 4 主线 + 2 支线 + 2 随机）。
- [ ] 商店货架引用的武器/弹药/护甲 ID 均存在。
- [ ] 任务阶段 `next` 链路无断点，最终阶段 `next: null`。
- [ ] 热重载可用，校验错误有明确文件名与 ID。
- [ ] 发行构建缺键回退不崩溃。
