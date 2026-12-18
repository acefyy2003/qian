# v0.1.5 4 车接入、安全屋室内样板与 M04 白盒

> 本文覆盖 ART-01~05、4 车数据/视觉/交通、1 个安全屋室内样板、M04 白盒。
> 目标：把 v0.1.4 交付但未接入的资产真正接进游戏，同时用 1 个室内样板和 M04 白盒验证下一阶段管线；**不写正式 M04 剧情、不做室内全量、不做 S03 挂接物理**。
> 本文只写行为、数据、验收，不写实现代码。

---

## 1. 4 车接入（van / SUV / 帮派 / 拖车）

### 1.1 接入范围

| 车辆 | 本轮 | 不做 |
| --- | --- | --- |
| van | 新图替换、数据、交通、碰撞、存档、旧图回退 | 不做厢式车内饰/后门动画 |
| SUV | 新图替换、数据、交通、碰撞、存档、旧图回退 | 不做 4WD/悬挂 |
| 帮派车 | 新图替换、数据、任务/调试生成、存档、旧图回退 | **不加入普通交通**；不做帮派地盘 |
| 拖车 | 新图 + 新数据 + 调试生成 + `TowHook` 预留 | **不做挂接/拖拽物理、不做 S03、不进普通交通** |

### 1.2 数据映射

`data/vehicles.json` 目标字段：

| id | sprite | legacy_sprite | sprite_rotation_deg | size | collision_size | traffic_weight | 其他 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `van` | `res://assets/art/kit/vehicles/car_van_utility.png` | `res://assets/art/car_van.png` | `-90` | `[24,72]` | `[22,70]` | `9` | `long_vehicle=true`、`min_segment_tiles=12`、`straight_bias=0.65`、`traffic_speed_scale=0.9` |
| `suv` | `res://assets/art/kit/vehicles/car_suv_urban.png` | `res://assets/art/car_suv.png` | `-90` | `[24,56]` | `[22,54]` | `14` | 保持普通交通 |
| `gang` | `res://assets/art/kit/vehicles/car_gang_lowrider.png` | `res://assets/art/car_gang.png` | `-90` | `[24,56]` | `[22,54]` | `0`/不写 | 不加入 `TRAFFIC_TYPES`；任务/调试生成 |
| `tow` | `res://assets/art/kit/vehicles/truck_tow.png` | 无 | `-90` | `[24,88]` | `[22,86]` | `0`/不写 | `health=620`、`weight=2.4`、`max_speed=360`、`value=22000`；`TowHook` 预留 |

- 保持原有速度/加速/刹车/血量/价值（除 tow 新增值），不借机改平衡。
- `sprite_rotation_deg=-90` 与 kit 其它车一致：贴图车头朝右，节点本地朝上。
- `size` 用于视觉/出口/灯光长度；`collision_size` 用于物理；不得用贴图尺寸直接当碰撞。
- 旧 PNG 保留在 `assets/art/`；不删除、不覆盖。

### 1.3 旧图回退

1. 加载顺序：新 sprite → 若文件不存在/加载失败 → `legacy_sprite` → 若仍失败：该车不参与生成，记录一次错误，不崩溃。
2. 回退时日志：`[VEHICLE] fallback id=van sprite=...`，同一车型只记一次。
3. 允许按车型回退：玩家可只把 van 数据行改回旧图，不影响 SUV/帮派/拖车。
4. 回退后碰撞/出口/灯光仍按同一 `collision_size`，不得用旧图尺寸改物理。
5. 验收时临时重命名新图（QA 副本）触发回退，再恢复；不得在正式包删图。

### 1.4 视觉/碰撞/出口/灯光

| 检查 | 要求 |
| --- | --- |
| 四向 | 0/90/180/270 只出现 0/90/180/270；无 45° 斜切；车头/车尾方向正确 |
| 视觉中心 | 车身中心与节点中心一致；不偏移/不抖动 |
| 碰撞 | 墙/车/行人碰撞正常；长车（van/tow）不穿墙、不卡路缘、不把玩家挤出 |
| 出口 | 下车点在车侧安全位置；长车不得把玩家放进墙/车底；车门侧与贴图一致 |
| 灯光 | 前灯/尾灯位置在车身内；长车灯距按 `collision_size[1]` 计算，不悬空 |
| 阴影 | 使用贴图烘焙阴影；不出现双层硬阴影 |
| 转向 | 视觉吸附与物理旋转解耦；转向时不出现斜切；倒车方向正确 |
| 存档 | 4 车型保存/读取：id/位置/朝向/血量正确；旧档 van/SUV/帮派读新图不坏 |
| 交通 | van/SUV 按权重生成；gang/tow 不进普通交通；bus/ambulance 不受影响 |
| 性能 | 4 车同屏/交通场景无异常掉帧；贴图导入无 mipmap/黑边 |

### 1.5 拖车范围（明确）

| 做 | 不做 |
| --- | --- |
| `tow` 数据、贴图、碰撞、调试生成、四向、存档 | 挂接/脱钩、拖拽物理、被拖车辆、拖车任务 S03 |
| `TowHook` 位置标注（贴图后部/数据预留） | 挂接 UI、拖车路线、拖车奖励 |
| 调试生成仅 `--smoke`/debug | 普通交通、商店/车库购买 |

> 拖车挂接物理若要做，必须作为 S03 独立任务；本轮只保证“能生成、能开、能撞、能存读档”，不保证“能拖车”。

### 1.6 验收标准（AC-R6-03）

| # | 验收 | 方法 |
| --- | --- | --- |
| 1 | 4 车数据/贴图/旋转/尺寸正确 | 数据检查 + 预览 |
| 2 | 四向无斜切、方向正确 | 4×4 截图 `59~62` |
| 3 | 碰撞/出口/灯光/阴影正常 | 手动 + 截图 `63` |
| 4 | van/SUV 交通正常；gang/tow 不生成 | 交通统计/截图 |
| 5 | 4 车存档/读档正确 | 冒烟/手动 |
| 6 | 旧图回退可用 | 临时重命名 + 日志 |
| 7 | 拖车不挂接、不进交通 | 代码/数据/运行检查 |
| 8 | 三档分辨率无裁切/错位 | 720p/1080p/1440p |
| 9 | 旧 64 项不回归 | 70/70 |

---

## 2. 室内 tileset 导入 + 1 个安全屋样板

### 2.1 范围

| 项 | 决策 |
| --- | --- |
| 样板 | **`poi.safehouse_start`（南滩阁楼）1 室** |
| 尺寸 | 12×8 tile（384×256），门在南侧中央，床在北侧，储物/桌子/冰箱为装饰 |
| 进入 | 门外按 E（沿用 `prompt.safehouse`/`prompt.enter`）→ 0.25 s 淡出 → 室内 |
| 离开 | 门内按 E → 0.25 s 淡出 → 门外安全点 |
| 相机 | 室内固定/夹取，不显示城市远景；不跟随到室外 |
| 小地图 | 室内房间矩形 + 墙 + 门/出口图标 + 玩家点；不显示城市地图 |
| 存档 | 床边交互打开现有安全屋 UI/存档；保存 `indoor` 状态；读档回室内 |
| 不做 | 商店/医院/仓库/夜店室内、NPC/店员、战斗、柜台抢劫、多房间、电梯 |

### 2.2 室内 tileset 导入

- `assets/art/kit/tiles/interior_tileset.png`（512×320，16×10，32 px）；
- `interior_tileset.index.txt` 坐标/名称；
- 新建 `TileSet`，物理层：墙/柜台/家具 solid，地板/装饰 non-solid；
- 导入：Lossless、Nearest、mipmap off、Fix Alpha Border、1:1；
- 只使用已有 160 格；不新增 tile；
- 样板外不生成其他室内。

### 2.3 室内状态与存档

| 项 | 要求 |
| --- | --- |
| `Game.indoor` | `""` 或 `"safehouse_start"`；室内时禁止车辆/外部交互 |
| 玩家 | 进入时隐藏室外玩家或切换同一玩家；不得出现双玩家/双碰撞 |
| 室外世界 | 保持状态（时间/交通/任务），但不渲染/不更新远处 AI（可暂停室外 AI） |
| 存档 payload | `indoor: {id, x, y}` 可选；`save_version` 仍为 2；旧档无字段=室外 |
| 读档 | 室内档回到室内床/门附近；室外档回原位；不重复生成玩家 |
| 退出 | 回门外安全点；还原相机/HUD/小地图；不把玩家留在墙内 |
| 任务 | 室内允许暂停/设置/存档；任务目标标记可指向室外；不开始室内战斗 |
| 模态 | 室内 Esc/暂停/读档沿用 QA-1301 栈 |

### 2.4 布局样板

```
12×8（384×256）
北：床（2×3）、床头柜、储物柜、海报
中：桌子+椅、冰箱/水槽（装饰）、地毯
南：门（2 tile 宽）+ 门垫；两侧墙
碰撞：四周墙、床、桌子、储物柜；地板/地毯可走
```

- 玩家从南门进入，出生点在门内 1 tile；出门回南侧人行道安全点。
- 相机固定显示整室或轻微夹取；三档分辨率不裁切门/床。
- 小地图：房间外框、门缺口、玩家点、床图标（存档点）。

### 2.5 验收标准（AC-R6-04）

| # | 验收 | 方法 |
| --- | --- | --- |
| 1 | 门外 E 进入、门内 E 离开 | 截图 `64~66` |
| 2 | 无穿墙/卡门/双玩家/双碰撞 | 手动 3 次进出 |
| 3 | 相机/小地图正确 | 三档截图 |
| 4 | 床存档、读档回室内 | 存档/读档 |
| 5 | 室外状态不丢失（时间/任务/通缉） | 进出前后对比 |
| 6 | 暂停/设置/读档模态在室内正常 | 冒烟/手动 |
| 7 | 三档分辨率布局正确 | 720p/1080p/1440p |
| 8 | 60 s 室内稳定，无报错 | 日志 |
| 9 | 商店/医院/仓库室内未生成 | 场景/数据检查 |
| 10 | 旧档（无 `indoor`）正常室外加载 | 冒烟 |

---

## 3. M04 白盒（`main_04_wb`）

### 3.1 定位

- **白盒，不是正式 M04**：验证“仓库外围波次 → 取货 → 2 星逃脱 → 回修车厂交货”的任务结构、检查点、失败/重试、奖励占位。
- **不改旧 `main_04`**（当前仍是 3 步「证据链」），**不推进 `main_index`**，**不解锁 M05**。
- `debug_only=true`、`repeatable=true`：只在 `--smoke`/`--qa-input`/调试入口可见，正常模式不显示。
- 不写正式剧情；2 行占位对话可后续替换。
- 不使用仓库室内；所有阶段在 `poi.warehouse` 外围/门口完成。

### 3.2 6 阶段

| # | id | 类型 | 目标 | 完成 | 检查点 |
| --- | --- | --- | --- | --- | --- |
| 1 | s1 | dialogue | 在修车厂听老莫说明 | 2 行对话 | — |
| 2 | s2 | goto | 到 7 号仓库外围 | 半径 180 px；300 s | — |
| 3 | s3 | defend | 清除仓库外围枪手 | 到达后 45 s、2 波×4 人、同屏 ≤6 | ✅ 到达 |
| 4 | s4 | interact | 在仓库门口取回货箱 | 半径 140 px、长按 1.5 s；完成 +2 星 | ✅ 进入 |
| 5 | s5 | escape | 甩掉警察，返回修车厂 | 通缉 0；240 s | 沿用 s4 |
| 6 | s6 | goto | 向老莫交货 | 修车厂半径 160 px | 沿用 s4 |

### 3.3 数据示例

```json
{
  "id": "main_04_wb",
  "kind": "main",
  "order": 99,
  "giver": "poi.garage",
  "title": "mission.m04.title",
  "brief": "mission.m04.summary",
  "reward": {
    "money": 1600,
    "armor": 60,
    "ammo": {"pistol": 36}
  },
  "repeatable": true,
  "debug_only": true,
  "progression": false,
  "revision": 1,
  "return_poi": "poi.garage",
  "fail": {
    "conditions": ["player_dead", "time_expired"]
  },
  "steps": [
    {
      "id": "s1",
      "type": "dialogue",
      "obj": "mission.m04.s1",
      "dialog": [
        "npc.mo|mission.m04.wb.d1",
        "npc.player|mission.m04.wb.d2"
      ]
    },
    {
      "id": "s2",
      "type": "goto",
      "target": "poi.warehouse",
      "radius": 180,
      "time_limit": 300,
      "obj": "mission.m04.s2"
    },
    {
      "id": "s3",
      "type": "defend",
      "target": "poi.warehouse",
      "arrive_radius": 180,
      "stop_seconds": 1.0,
      "require_vehicle": "",
      "duration": 45.0,
      "waves": [
        {"at": 0.0, "count": 4, "type": "gang"},
        {"at": 20.0, "count": 4, "type": "gang"}
      ],
      "max_alive": 6,
      "checkpoint_on": "arrive",
      "obj": "mission.m04.s3"
    },
    {
      "id": "s4",
      "type": "interact",
      "target": "poi.warehouse",
      "radius": 140,
      "hold_seconds": 1.5,
      "wanted_on_complete": 2,
      "checkpoint": true,
      "obj": "mission.m04.s6"
    },
    {
      "id": "s5",
      "type": "escape",
      "time_limit": 240,
      "obj": "mission.m04.s7"
    },
    {
      "id": "s6",
      "type": "goto",
      "target": "poi.garage",
      "radius": 160,
      "obj": "mission.m04.s8"
    }
  ]
}
```

### 3.4 字段语义与新增能力

| 字段 | 语义 |
| --- | --- |
| `debug_only` | 仅测试/调试可见；正常模式不列出、不可接取 |
| `progression` | `false`：完成不解锁下一主线、不改 `main_index`；只发占位奖励/统计 |
| `defend.require_vehicle=""` | 无载具防守：玩家进入半径/停稳即开始；不检查车辆被毁 |
| `interact.wanted_on_complete` | 交互完成时设置通缉星数；M04 白盒取货 +2 |
| `escape` | 沿用现有通缉清零判定；240 s 限时 |
| `reward` | 占位：$1,600 + 护甲 60 + 手枪弹药 36；不推进主线 |

- `defend` 无载具时波次围绕 `target` 生成；`checkpoint_on:"arrive"` 保存玩家位置/状态；失败重试回仓库到达点。
- `interact` 的 `checkpoint:true` 在进入阶段保存（仓库门口）；逃脱失败重试回 s4，需重新取货/再升星；白盒可接受。
- `main_04_wb` 不写 `main_revision` 主线迁移；旧 `main_04` 数据不动。
- 正常模式不显示；`--smoke`/`--qa-input` 通过调试入口接取。

### 3.5 i18n 增量（4 键，743→747）

| # | key | zh | en |
| --- | --- | --- | --- |
| 1 | `vehicle.tow` | 拖车 | Tow Truck |
| 2 | `npc.mo` | 老莫 | Old Mo |
| 3 | `mission.m04.wb.d1` | 老莫：货被赤蛇帮劫了，在 7 号仓库。 | Old Mo: The Red Serpents hit our shipment. It's at Warehouse 7. |
| 4 | `mission.m04.wb.d2` | 凯尔：我去拿回来。 | Kyle: I'll get it back. |

- 复用已有 `mission.m04.title`、`mission.m04.summary`、`mission.m04.s1/s2/s3/s6/s7/s8`。
- `mission.m04.s4/s5`（进入仓库/清除仓库内敌人）白盒不使用，留给 v0.1.6 正式 M04/室内仓库。
- 白盒 2 行文案明确标“占位”，正式 M04 可替换；不新增正式剧情。

### 3.6 验收标准（AC-R6-05）

| # | 验收 | 方法 |
| --- | --- | --- |
| 1 | 正常模式不显示 `main_04_wb`；旧 `main_04` 不变 | 任务列表/数据 diff |
| 2 | 6 阶段、2 检查点（s3 到达、s4 进入） | 冒烟/日志 |
| 3 | 2 波 0/20 s、每波 4、同屏 ≤6、45 s | 日志/截图 `67/68` |
| 4 | 取货 +2 星；逃脱 0 星；240 s | 数值断言 |
| 5 | 奖励占位 $1,600/护甲 60/手枪 36 | 结算截图 |
| 6 | `main_index` 不变、M05 不解锁、可重复 | 存档/任务列表 |
| 7 | 失败/重试回 s3/s4 检查点 | 手动/冒烟 |
| 8 | 不写正式剧情/不使用仓库室内 | 数据/场景检查 |
| 9 | 三档分辨率 HUD/目标正确 | 720p/1080p/1440p |
| 10 | i18n 747 键齐平，无混排 | `i18n_key_parity` |

---

## 4. 数据/i18n 增量汇总

| 文件 | 增量 |
| --- | --- |
| `data/vehicles.json` | van/SUV/帮派替换 sprite/size/collision/rotation/legacy_sprite；新增 tow 条目；不改平衡 |
| `data/missions.json` | 新增 `main_04_wb` 白盒；旧 `main_04` 不改 |
| `data/interior_style.json` | 新增 `safehouse_start` 1 室布局/材质/碰撞 |
| `data/i18n/zh.json`、`en.json` | +4 键，743→747 |
| 存档 | 不升 v2；新增可选 `indoor`；白盒不写主线进度 |
| 美术 | 4 车/室内 tileset 已在 v0.1.4 交付；本轮只接入，不新增贴图 |

---

## 5. 明确不做（本模块）

| 不做 | 原因 |
| --- | --- |
| 拖车挂接/拖拽物理/S03 | S03 P2；本轮只数据/视觉/调试生成 |
| van/SUV/帮派 8 向贴图 | 套件无；继续 90° 吸附 |
| 车辆损毁三态/改装/车库 | P1/P2 |
| 商店/医院/仓库/夜店室内 | 只做安全屋 1 室 |
| 室内 NPC/店员/柜台抢劫/战斗 | P2；样板只验证门/相机/小地图/存档 |
| M04 正式剧情/8 阶段/仓库室内 | 白盒只 6 阶段外围；正式 v0.1.6 |
| M05 解锁/正式主线推进 | 白盒不推进 |
| 新 POI/新地图 | 复用现有 POI |
