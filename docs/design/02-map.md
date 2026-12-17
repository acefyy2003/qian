# 02 地图设计

## 1. 世界坐标与边界

| 项目 | 数值 |
| --- | --- |
| 世界尺寸 | 1280×1280 tile（40 960×40 960 px） |
| 可通行陆地 | 约 1200×1200 tile，边缘 24~64 tile 为海岸/水域 |
| 逻辑比例 | 1 tile = 1 m，全图约 1.6 km² |
| 区块 | 64×64 tile，全图 20×20 = 400 个区块 |
| 地图边界 | 水域不可通行；水下边界用碰撞墙 + 视觉防波堤；越过边界 5 m 触发“回到最近道路” |
| 高度 | 无真实 Z 轴；用视觉立面、层级 tile 与碰撞层模拟 3/4 视角 |

坐标原点在地图左上角。所有点位坐标使用 tile 中心点，例如 `[210, 520]` 表示老莫修车厂门口。门触发器为 2×2 tile，室内场景独立加载。

---

## 2. 分区边界

| 分区 ID | 区域（x 范围, y 范围） | 面积占比 | 路网密度 | 建筑密度 | 夜晚照明 |
| --- | --- | --- | --- | --- | --- |
| `dist_crown_hills` | 0–420, 0–320 | 7.7% | 低 | 低 | 庭院暖灯，局部暗 |
| `dist_northshore` | 420–860, 0–320 | 10.3% | 中 | 中 | 路灯均匀 |
| `dist_saltmarsh` | 860–1280, 0–320 | 9.8% | 极低 | 极低 | 几乎无灯 |
| `dist_oldtown` | 0–420, 320–880 | 18.4% | 高 | 高 | 暖黄路灯 + 霓虹招牌 |
| `dist_downtown` | 420–860, 320–880 | 19.4% | 极高 | 极高 | 冷白 + 广告屏 |
| `dist_ironport` | 860–1280, 320–880 | 18.4% | 中 | 中（大体量） | 钠灯橙 |
| `dist_south_beach` | 0–520, 880–1280 | 9.6% | 高 | 中 | 品红霓虹 |
| `dist_blackwater` | 520–980, 880–1280 | 6.7% | 极低 | 极低 | 无 |
| `dist_southport` | 980–1280, 880–1280 | 5.7% | 中 | 低（集装箱） | 高杆冷白 |

### 2.1 区块归属

区块 `(cx, cy)` 的归属按区块中心点落入的分区矩形判定；边界道路与桥梁按“两侧各保留 1 个区块”处理，避免接缝空洞。每个区块包含 `district_id`、`road_mask`（四向连接位）、`building_mask` 三个元数据，供小地图与 AI 使用。

---

## 3. 道路网

### 3.1 道路等级

| 等级 | 中文 | 车道 | 总宽 | 限速 | 路灯 | 红绿灯 | 用途 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `expressway` | 环湾高速 | 双向 4 车道 | 16 tile | 100 km/h | 有 | 无 | 绕城、追逐、劫案 |
| `arterial` | 主干道 | 双向 4 车道 | 12 tile | 80 km/h | 有 | 有 | 跨区 |
| `collector` | 次干道 | 双向 2 车道 | 8~10 tile | 60 km/h | 有 | 部分 | 区内主路 |
| `local` | 支路 | 双向 2 车道 | 6~8 tile | 40 km/h | 有 | 少数 | 街区内部 |
| `alley` | 巷道 | 单车道/步行 | 4~6 tile | 20 km/h | 无 | 无 | 捷径、潜行、逃逸 |
| `dirt` | 土路 | 单车道 | 6 tile | 40 km/h | 无 | 无 | 盐沼/黑水 |
| `service` | 场地道路 | 无标线 | 8 tile | 30 km/h | 局部 | 无 | 港口、停车场 |

车道宽度 3.5~4 tile；两侧人行道 3 tile；建筑退线 2~4 tile。道路与人行道高差仅视觉，不阻挡车辆（可冲上人行道，行人会躲避并增加 10 通缉点）。

### 3.2 命名的骨干道路

| ID | 中文 | 英文 | 走向 | 位置 | 等级 |
| --- | --- | --- | --- | --- | --- |
| `road_ring` | 环湾高速 | Ring Bay Expressway | 矩形环 | x=64/1216, y=64/1216 | expressway |
| `road_tide_ave` | 潮汐大道 | Tide Avenue | 东西 | y=600 | arterial |
| `road_central_blvd` | 中央大道 | Central Boulevard | 南北 | x=640 | arterial |
| `road_northshore_rd` | 北岸路 | Northshore Road | 东西 | y=240 | arterial |
| `road_southbank_rd` | 南滨路 | Southbank Road | 东西 | y=1040 | arterial |
| `road_oldtown_st` | 老城路 | Old Town Street | 南北 | x=240 | collector |
| `road_port_ave` | 港口大道 | Port Avenue | 南北 | x=1040 | arterial |
| `road_crown_ridge` | 云顶山路 | Crown Ridge Road | 南北弯曲 | x≈160, y=0–600 | collector |
| `road_southport_rd` | 南港路 | Southport Road | 南北 | x=1120, y=880–1216 | collector |
| `road_ocean_drive` | 海滨大道 | Ocean Drive | 东西 | y=1140, x=0–980 | collector |
| `road_marsh_trail` | 沼泽土路 | Marsh Trail | 弯曲 | 黑水区内 | dirt |
| `road_airstrip` | 盐沼跑道 | Saltmarsh Strip | 东西 | y=180, x=880–1240 | service |

### 3.3 路网拓扑

- **环 + 放射 + 棋盘**：环湾高速承担跨区高速移动；潮汐大道/中央大道构成十字骨架；各区内为棋盘或有机路网。
- 高速出入口 8 个：`(64,240)`、`(64,600)`、`(64,1040)`、`(640,64)`、`(1216,320)`、`(1216,600)`、`(640,1216)`、`(240,1216)`，入口匝道 120 m 内完成加速/减速。
- 老城单行道 6 条，用路面箭头与导航箭头提示；逆行不违法，但 AI 会鸣笛。
- 死胡同 14 处，用于藏车、随机事件与逃脱；小地图显示“封闭”端。
- 桥梁 3 座：潮汐大桥（南滨路跨黑水，x=640, y=1040）、铁港运河桥（港口大道，y=600）、南港跨线桥（x=1120, y=1040）。
- 隧道 1 条：云顶山隧道（x=160, y=320–420），内部灯光独立，通缉时警察不进入（可脱逃，但出口有路障概率）。

### 3.4 路口与红绿灯

| 项目 | 规则 |
| --- | --- |
| 信号周期 | 36 s：18 s 绿、3 s 黄、3 s 全红，对向相位错开 18 s |
| 触发 | 仅 `arterial × arterial`、`arterial × collector` 设置；高速与巷道无灯 |
| 行人相位 | 同向绿灯最后 12 s 与全红 3 s 开放斑马线 |
| AI 规则 | 黄灯 1.5 s 内可过，否则停；全红必须停；警车鸣笛时可闯红灯 |
| 玩家规则 | 闯红灯不直接通缉，但被警察目击加 5 通缉点；撞行人加 30 |
| 故障 | 任务可脚本设置“全红/全绿/断电”，断电时路口变为让行 |

主要路口坐标（用于交通灯与路障生成）：
`(64,64)`、`(640,64)`、`(1216,64)`、`(240,240)`、`(640,240)`、`(1040,240)`、`(64,600)`、`(240,600)`、`(640,600)`、`(1040,600)`、`(1216,600)`、`(240,1040)`、`(640,1040)`、`(1040,1040)`、`(64,1216)`、`(640,1216)`、`(1216,1216)`。

### 3.5 人行与穿越

- 人行道宽 3 tile，路口设斑马线；行人优先使用斑马线与天桥。
- 天桥 2 座：中环中央广场、南滩栈道入口。
- 玩家可步行穿过巷道、公园、海滩与部分建筑后巷；不可穿越围墙、铁路与水域。
- 载具可冲上人行道与公园草地，速度受 0.75 倍摩擦影响。

---

## 4. 室内与兴趣点（POI）

### 4.1 POI 总表

| ID | 名称（i18n 键） | 分区 | 门坐标 | 类型 | 室内场景 | 解锁 |
| --- | --- | --- | --- | --- | --- | --- |
| `poi_mo_garage` | `poi.mo_garage` | oldtown | (210, 520) | 改车/任务/安全屋 | `int_mo_garage` | 开局 |
| `poi_kyle_apartment` | `poi.kyle_apartment` | oldtown | (252, 560) | 安全屋（免费） | `int_apartment_small` | 开局 |
| `poi_quickmart_oldtown` | `poi.quickmart_oldtown` | oldtown | (330, 470) | 便利店 | `int_convenience` | 开局 |
| `poi_quickmart_north` | `poi.quickmart_north` | northshore | (680, 280) | 便利店 | `int_convenience` | 开局 |
| `poi_quickmart_beach` | `poi.quickmart_beach` | south_beach | (420, 1020) | 便利店 | `int_convenience` | 开局 |
| `poi_pawn_oldtown` | `poi.pawn_oldtown` | oldtown | (180, 760) | 当铺/收赃 | `int_pawnshop` | 开局 |
| `poi_pawn_ironport` | `poi.pawn_ironport` | ironport | (900, 600) | 当铺/收赃 | `int_pawnshop` | 开局 |
| `poi_clinic_oldtown` | `poi.clinic_oldtown` | oldtown | (120, 540) | 诊所/治疗 | `int_clinic` | 开局 |
| `poi_iron_arms_oldtown` | `poi.iron_arms_oldtown` | oldtown | (300, 700) | 武器店 | `int_gunshop` | M04 后 |
| `poi_impound` | `poi.impound` | oldtown | (380, 840) | 拖车场/取车 | `int_office` | 开局 |
| `poi_police_hq` | `poi.police_hq` | downtown | (600, 420) | 警局/任务 | `int_police_hq` | M07 |
| `poi_tide_tower` | `poi.tide_tower` | downtown | (690, 540) | 地标/任务 | `int_tide_lobby` | M11 |
| `poi_central_mall` | `poi.central_mall` | downtown | (560, 620) | 服装/百货 | `int_mall` | 开局 |
| `poi_hospital` | `poi.hospital` | northshore | (600, 200) | 医院/复活 | `int_hospital` | 开局 |
| `poi_north_apartment` | `poi.north_apartment` | northshore | (700, 260) | 安全屋（$25,000） | `int_apartment_medium` | 可购买 |
| `poi_golf_club` | `poi.golf_club` | crown_hills | (300, 140) | 高尔夫/晚宴 | `int_golf_club` | M11 |
| `poi_crown_villa` | `poi.crown_villa` | crown_hills | (180, 100) | 安全屋（$120,000） | `int_villa` | 可购买 |
| `poi_cable_car` | `poi.cable_car` | crown_hills | (380, 260) | 缆车站/观景 | `int_cable_station` | 开局 |
| `poi_trailer_park` | `poi.trailer_park` | saltmarsh | (1000, 220) | 拖车公园/随机事件 | `int_trailer` | 开局 |
| `poi_airstrip` | `poi.airstrip` | saltmarsh | (1060, 180) | 跑道/走私 | 室外 | 开局 |
| `poi_iron_arms_ironport` | `poi.iron_arms_ironport` | ironport | (940, 650) | 武器店 | `int_gunshop` | M04 后 |
| `poi_turbo_garage` | `poi.turbo_garage` | ironport | (1100, 720) | 改车/喷漆 | `int_turbo_garage` | M03 |
| `poi_docks_warehouse` | `poi.docks_warehouse` | ironport | (1140, 470) | 7 号仓库/任务 | `int_warehouse` | M04 |
| `poi_serpent_hq` | `poi.serpent_hq` | ironport | (1180, 780) | 赤蛇帮总部 | `int_warehouse_large` | M10 |
| `poi_port_loft` | `poi.port_loft` | ironport | (1200, 820) | 安全屋（$45,000） | `int_loft` | 可购买 |
| `poi_neon_club` | `poi.neon_club` | south_beach | (460, 1120) | 夜店/任务 | `int_nightclub` | M06 |
| `poi_beach_loft` | `poi.beach_loft` | south_beach | (350, 1080) | 安全屋（$65,000） | `int_loft` | 可购买 |
| `poi_iron_arms_beach` | `poi.iron_arms_beach` | south_beach | (300, 1000) | 武器店 | `int_gunshop` | M04 后 |
| `poi_south_clinic` | `poi.south_clinic` | south_beach | (480, 1050) | 急救站 | `int_clinic` | 开局 |
| `poi_southport_coldstore` | `poi.southport_coldstore` | southport | (1100, 1120) | 冷库/走私 | `int_coldstore` | M12 |
| `poi_blackwater_chapel` | `poi.blackwater_chapel` | blackwater | (760, 1080) | 废弃教堂/任务 | `int_chapel` | M09 |

### 4.2 商店与安全屋配置

| 类型 | 数量 | 规则 |
| --- | --- | --- |
| 便利店 | 3（老城/北岸/南滩） | 食物回血、饮料、报纸（提示）、口罩（降 10 通缉点） |
| 当铺 | 2（老城/铁港） | 出售收集品、赃物；每日价格浮动 ±10% |
| 武器店 | 3（老城/铁港/南滩） | 武器、弹药、护甲；M04 后解锁，铁港店货更全 |
| 改车店 | 2（老莫/涡轮） | 维修、喷漆消星、性能升级、颜色 |
| 安全屋 | 5 | 存档、换衣、休息到整点、车库；购买后地图常驻图标 |
| 医院/诊所 | 3 | 死亡复活、付费治疗、购买护甲 |
| 夜店 | 1 | 支线、情报、DJ 电台切换 |
| 任务点 | 见 05 | 任务期间临时图标，完成后消失 |

安全屋价格与功能：

| 安全屋 | 价格 | 车库 | 休息 | 特殊 |
| --- | --- | --- | --- | --- |
| 老城公寓 | 免费 | 1 辆 | 是 | 开局据点 |
| 北岸公寓 | $25,000 | 2 辆 | 是 | 靠近医院 |
| 港口阁楼 | $45,000 | 2 辆 | 是 | 靠近铁港任务 |
| 南滩阁楼 | $65,000 | 2 辆 | 是 | 夜店折扣 |
| 云顶别墅 | $120,000 | 4 辆 | 是 | 终点奖励、直升机坪（后续） |

### 4.3 室内设计原则

- 单个室内 1~3 个房间，面积 20×15 ~ 40×30 tile，独立场景，带独立碰撞与光照。
- 门内外各 1 个标记点；进入时淡入 0.25 s，退出回到门外 1.5 tile 处。
- 室内禁止驾驶（车库除外）；室内开枪会触发通缉，商店内开枪立即 2 星。
- 商店柜台为交互点，交互半径 1.5 tile，面向柜台才可交互。
- 室内外载具保留：停在门外的载具在室内期间不被清除（任务载具锁定）。

---

## 5. 地图规模与分块加载

### 5.1 区块规格

| 项目 | 规则 |
| --- | --- |
| 区块尺寸 | 64×64 tile（2048×2048 px） |
| 全图区块 | 20×20 = 400 |
| 单区块 TileMapLayer | ground / road / sidewalk / detail / overlay / collision 共 6 层 |
| 单区块内容 | tile + 静态碰撞 + 路灯/招牌等静态道具 + 区块元数据 |
| 动态内容 | 载具、行人、警察、拾取物、任务标记由全局管理器生成，不烘焙进区块 |
| 内存预算 | 常驻区块 ≤ 49 个，峰值 ≤ 64 个；tile 数据 ≤ 180 MB |

### 5.2 加载策略

```
玩家所在区块 (cx, cy)
视觉半径 2：加载 (2*2+1)^2 = 25 个区块
碰撞/导航半径 2：同视觉半径
预备半径 3：仅异步预取资源，不实例化
卸载半径 3（滞回）：离开 3 格后释放
```

- 使用 `WorkerThreadPool` 异步读取区块场景与数据；主线程每帧最多实例化 1 个区块，避免卡顿。
- 区块加载优先级：前方 120° 扇形 > 两侧 > 后方；高速移动时按速度方向提前 1 个区块。
- 未加载区域用低分辨率烘焙底图（每区块 256×256 px）占位，避免黑屏。
- 区块内静态碰撞合并为 1 个 `StaticBody2D`（多 `CollisionPolygon2D`），减少节点数。
- 路灯、招牌使用 `PointLight2D` 池化，同屏最多 24 盏；远处切换为自发光贴图。
- 进入室内时暂停室外区块流式加载，保留当前 3×3。
- 快速旅行（出租车/读档）时清空并重建周围区块，显示 0.5 s 加载遮罩。

### 5.3 区块元数据示例

```json
{
  "cx": 6,
  "cy": 9,
  "district_id": "dist_oldtown",
  "road_mask": 5,
  "building_mask": 2,
  "pois": ["poi_mo_garage", "poi_kyle_apartment"],
  "ambient": "urban_oldtown",
  "weather_exposed": true
}
```

`road_mask` 位：1 北、2 东、4 南、8 西。用于小地图道路拼接与 AI 寻路降级。

### 5.4 寻路数据

- 载具：道路有向图，节点位于车道中心，间距 8 tile；`AStar2D` 计算路线，权重含限速、转弯惩罚、拥堵。
- 行人：区块导航多边形（`NavigationRegion2D`），仅加载区块内有效；跨区块时使用人行道图。
- 警察步行：同行人导航 + 门点连接图。
- 任务 NPC：允许离网行走，使用直线 + 避障，不做全图寻路。

---

## 6. 小地图与世界地图

### 6.1 小地图（HUD）

| 项目 | 规则 |
| --- | --- |
| 位置 | 左下角，圆心 `(200, 880)`，直径 300 px（1080p 基准） |
| 形状 | 圆形遮罩，外圈 3 px 边框，北向固定（默认）或随车旋转（设置项） |
| 比例 | 2.2 px/m，显示半径约 68 m；高速时自动缩放到 1.4 px/m（显示 107 m） |
| 内容 | 道路、街区轮廓、水域、当前目标、商店/安全屋图标、警察视野锥、GPS 路线 |
| 玩家 | 白色三角箭头，朝向即车头/身体朝向 |
| 警察 | 红蓝闪烁圆点；搜索圈用红色虚线圆显示 |
| 任务 | 黄色菱形；主线金色、支线蓝色、随机事件白色感叹号 |
| 商店 | 绿色 `$`；武器店红黑十字；安全屋蓝色房子；医院白十字 |
| 边缘图标 | 超出范围的图标贴边显示，带方向与距离（m/km） |
| 更新频率 | 图标 10 Hz，玩家/警察 20 Hz，GPS 路线 5 Hz |

### 6.2 世界地图（暂停菜单）

- 全屏 1920×1080，地图区域 1520×1000，右侧信息栏 320 px。
- 默认缩放 0.75 px/m（全图 960×960 px），可缩放 0.5~3.0 px/m；鼠标滚轮/手柄肩键。
- 图例：任务、商店、武器、安全屋、医院、警局、改车、收集品、玩家位置。
- 悬停图标显示名称、距离、营业时间、是否已解锁；点击设置 GPS。
- 已发现分区显示细节，未发现分区用低饱和底图 + “未探索”。
- 支持筛选层：任务 / 服务 / 收集 / 全部。
- GPS 路线：黄色主线 + 白色描边，显示总距离与预计时间；到达 20 m 内自动清除。

### 6.3 图标优先级

同屏图标最多 12 个，按优先级裁剪：

1. 当前任务目标
2. 警察与搜索圈
3. 生命/护甲相关的医院
4. 玩家设置的自定义 GPS
5. 已购买安全屋
6. 商店/武器店
7. 收集品
8. 随机事件

同一位置重叠时合并为一个图标，并在世界地图信息栏列出全部条目。

### 6.4 探索与发现

- 分区首次进入：显示区名横幅 2.5 s + 电台切换 + 地图解锁。
- POI 首次靠近 30 m：显示“发现”提示，加入地图。
- 未发现 POI 不出现在小地图；主线相关 POI 任务期间强制显示。
- 收集品仅在小地图 40 m 内显示微光，不显示图标；世界地图不显示未收集品。

---

## 7. 地图制作规范

### 7.1 Tile 与图层

| 图层 | 内容 | 碰撞 |
| --- | --- | --- |
| ground | 草地、泥地、沙地、水泥底 | 无 |
| road | 沥青、标线、斑马线、土路 | 无（载具用独立道路物理层） |
| sidewalk | 人行道、路缘、台阶 | 无 |
| detail | 井盖、裂缝、垃圾、水洼、涂鸦 | 无 |
| overlay | 建筑屋顶、树冠、雨棚、桥面 | 建筑/围墙单独碰撞层 |
| collision | 墙体、围栏、水域、边界 | 有 |

- tile 32×32，建筑以 2×2 / 3×3 tile 模块拼装；单栋建筑 6×6 ~ 16×12 tile。
- 建筑立面高 16~48 px，用顶部偏移绘制；玩家走到建筑后方时建筑顶部半透明（`modulate.a = 0.55`），避免遮挡。
- 道路标线使用独立 tile，不烘死在沥青里，便于任务改道与损坏。
- 同屏 tile 上限约 6 000；超出用 chunk 合并绘制。

### 7.2 命名与目录

```
res://assets/tiles/{district}/{layer}_{theme}_{variant}.png
res://assets/props/{category}/{name}_{variant}.png
res://scenes/world/chunks/chunk_{cx:02d}_{cy:02d}.tscn
res://scenes/interiors/{interior_id}.tscn
res://data/world/districts.json
res://data/world/pois.json
res://data/world/roads.json
```

### 7.3 地标与可读性

每个分区至少 3 个远距离可辨认地标：

| 分区 | 地标 |
| --- | --- |
| 云顶山 | 缆车塔、白色别墅群、山顶信号塔 |
| 北岸 | 圣玛丽医院十字、滨海摩天轮（远眺）、学校钟楼 |
| 盐沼 | 废弃水塔、跑道风向袋、拖车公园招牌 |
| 老城 | 老莫修车厂霓虹扳手、红砖教堂、消防梯群 |
| 中环 | 潮汐资本大厦、中央广场喷泉、警局蓝灯 |
| 铁港 | 龙门吊、红色 7 号仓库、烟囱 |
| 南滩 | 霓虹“NEON”招牌、摩天轮、栈道拱门 |
| 黑水 | 半沉教堂尖顶、枯树、弃船 |
| 南港 | 冷库白塔、集装箱彩虹墙、海关灯桥 |

### 7.4 性能与可测试性

- 每个区块提供调试视图：碰撞、道路图、POI、交通灯、导航多边形。
- 地图编辑器内放置 `DebugSpawn` 节点可快速跳转：`spawn_downtown`、`spawn_ironport`、`spawn_marsh` 等。
- 所有 POI 门坐标必须与 `pois.json` 一致，偏差 > 1 tile 视为数据错误。
- 主线任务点位必须位于可通行 tile，且 3×3 范围内无静态碰撞；由自动校验脚本检查。

---

## 8. 地图验收清单

- [ ] 9 个分区边界与本文坐标一致，接缝无空洞、无重叠。
- [ ] 环湾高速完整闭合，8 个出入口可正常上下，AI 不逆行。
- [ ] 任一主干道可从头到尾驾驶通过，无非法碰撞阻挡。
- [ ] 31 个 POI 门均可进入，退出位置正确，不会卡在门内。
- [ ] 区块流式加载在 1080p/60 FPS 下无 > 16 ms 卡顿；连续驾驶 5 分钟内存不增长。
- [ ] 小地图图标、GPS 路线、搜索圈显示正确，缩放与旋转设置生效。
- [ ] 世界地图可缩放、筛选、设置 GPS，未发现区域正确遮罩。
- [ ] 夜间所有主路可见，黑水沼泽无明显“全黑”不可玩区域。
- [ ] 中英切换后所有 POI 名称无截断。
