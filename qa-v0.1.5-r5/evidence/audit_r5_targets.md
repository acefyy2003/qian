# v0.1.5-r5 任务目标与道具净空逐项审计

生成方式：`Godot --headless -- --audit-props`（CityData 确定性重建），原始日志见 `audit_r5_props.log`。

字段：`walk`=CityData 可行走（非水域/非建筑/世界内）；`water`=目标 tile 是否水域；`bld`=是否在建筑碰撞内；`roadD`=到最近道路面带距离(px)；`propGap`=到最近 blocking 道具 AABB 的净空(px)。

## 1. 主线/支线/随机事件目标点

| 任务 | 阶段 | 类型 | 目标 | 坐标 | walk | 阻挡 | roadD | propGap | 结论 |
|---|---|---|---|---|---|---|---|---|---|
| main_01 | s1 | goto | poi.safehouse_start | (1968,5709) | true | water=false bld=false | roadD=0 | propGap=403 | OK |
| main_01 | s2 | goto | poi.garage | (6320,6669) | true | water=false bld=false | roadD=115 | propGap=403 | OK |
| main_01 | s3 | dialogue | — | — | — | — | — | — | 无坐标/非地点目标 |
| main_01 | s4 | vehicle_enter | poi.garage | (6320,6669) | true | water=false bld=false | roadD=115 | propGap=403 | OK |
| main_01 | s5 | vehicle_arrive | poi.pier | (4144,6995) | true | water=false bld=false | roadD=51 | propGap=400 | OK |
| main_01 | s6 | interact | poi.pier | (4144,6995) | true | water=false bld=false | roadD=51 | propGap=400 | OK |
| main_01 | s7 | vehicle_arrive | poi.garage | (6320,6669) | true | water=false bld=false | roadD=115 | propGap=403 | OK |
| main_01 | s8 | dialogue | — | — | — | — | — | — | 无坐标/非地点目标 |
| main_02 | s1 | dialogue | — | — | — | — | — | — | 无坐标/非地点目标 |
| main_02 | s2 | goto | poi.club | (4144,4613) | true | water=false bld=false | roadD=0 | propGap=402 | OK |
| main_02 | s3 | carjack | poi.club | (4144,4613) | true | water=false bld=false | roadD=0 | propGap=402 | OK |
| main_02 | s4 | vehicle_arrive | poi.warehouse | (6320,5581) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| main_02 | s5 | dialogue | — | — | — | — | — | — | 无坐标/非地点目标 |
| main_03 | s1 | dialogue | — | — | — | — | — | — | 无坐标/非地点目标 |
| main_03 | s2 | goto | poi.club | (4144,4613) | true | water=false bld=false | roadD=0 | propGap=402 | OK |
| main_03 | s3 | carjack | poi.club | (4144,4613) | true | water=false bld=false | roadD=0 | propGap=402 | OK |
| main_03 | s4 | defend | poi.warehouse | (6320,5581) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| main_03 | s5 | spray | — | — | — | — | — | — | 无坐标/非地点目标 |
| main_03 | s6 | vehicle_arrive | poi.garage | (6320,6669) | true | water=false bld=false | roadD=115 | propGap=403 | OK |
| main_04 | 0 | goto | poi.police | (4144,2317) | true | water=false bld=false | roadD=115 | propGap=176 | OK |
| main_04 | 1 | collect | poi.police | (4144,2317) | true | water=false bld=false | roadD=115 | propGap=176 | OK |
| main_04 | 2 | escape | — | — | — | — | — | — | 无坐标/非地点目标 |
| main_05 | 0 | goto | poi.construction | (3056,6669) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| main_05 | 1 | kill | poi.construction | (3056,6669) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| main_05 | 2 | escape | — | — | — | — | — | — | 无坐标/非地点目标 |
| side_courier | s1 | dialogue | — | — | — | — | — | — | 无坐标/非地点目标 |
| side_courier | s2 | goto | poi.pier | (4144,6995) | true | water=false bld=false | roadD=51 | propGap=400 | OK |
| side_courier | s3 | goto | poi.hospital | (5232,2317) | true | water=false bld=false | roadD=115 | propGap=208 | OK |
| side_courier | s4 | goto | poi.gas | (7312,6669) | true | water=false bld=false | roadD=115 | propGap=176 | OK |
| side_courier | s5 | goto | poi.cafe | (5232,4493) | true | water=false bld=false | roadD=115 | propGap=403 | OK |
| side_bounty | 0 | goto | poi.warehouse | (6320,5581) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| side_bounty | 1 | kill | poi.warehouse | (6320,5581) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| side_bounty | 2 | goto | poi.club | (4144,4493) | true | water=false bld=false | roadD=115 | propGap=403 | OK |
| side_delivery | 0 | steal | poi.garage | (6320,6669) | true | water=false bld=false | roadD=115 | propGap=403 | OK |
| side_delivery | 1 | deliver | poi.warehouse | (6320,5581) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| side_vigilante | s1 | goto | poi.conv | (912,2317) | true | water=false bld=false | roadD=115 | propGap=372 | OK |
| side_vigilante | s2 | kill | poi.conv | (912,2317) | true | water=false bld=false | roadD=115 | propGap=372 | OK |
| side_vigilante | s3 | goto | poi.warehouse | (6320,5581) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| side_vigilante | s4 | kill | poi.warehouse | (6320,5581) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| side_vigilante | s5 | goto | poi.pier | (4144,6995) | true | water=false bld=false | roadD=51 | propGap=400 | OK |
| side_vigilante | s6 | kill | poi.pier | (4144,6995) | true | water=false bld=false | roadD=51 | propGap=400 | OK |
| side_vigilante | s7 | goto | poi.police | (4144,2317) | true | water=false bld=false | roadD=115 | propGap=176 | OK |
| side_race | 0 | goto | poi.gas | (7312,6669) | true | water=false bld=false | roadD=115 | propGap=176 | OK |
| side_race | 1 | goto | poi.pier | (4144,6995) | true | water=false bld=false | roadD=51 | propGap=400 | OK |
| side_race | 2 | goto | poi.hospital | (5232,2317) | true | water=false bld=false | roadD=115 | propGap=208 | OK |
| side_race | 3 | goto | poi.garage | (6320,6669) | true | water=false bld=false | roadD=115 | propGap=403 | OK |
| amb_robbery | 0 | goto | poi.conv | (912,2317) | true | water=false bld=false | roadD=115 | propGap=372 | OK |
| amb_robbery | 1 | kill | poi.conv | (912,2317) | true | water=false bld=false | roadD=115 | propGap=372 | OK |
| amb_gangfight | 0 | goto | poi.warehouse | (6320,5581) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| amb_gangfight | 1 | kill | poi.warehouse | (6320,5581) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| amb_drop | 0 | collect | poi.construction | (3056,6669) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| r02_crash_medic | s1 | goto | poi.gas | (7312,6669) | true | water=false bld=false | roadD=115 | propGap=176 | OK |
| r02_crash_medic | s2 | interact | poi.gas | (7312,6669) | true | water=false bld=false | roadD=115 | propGap=176 | OK |
| main_04_wb | s1 | dialogue | — | — | — | — | — | — | 无坐标/非地点目标 |
| main_04_wb | s2 | goto | poi.warehouse | (6320,5581) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| main_04_wb | s3 | defend | poi.warehouse | (6320,5581) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| main_04_wb | s4 | interact | poi.warehouse | (6320,5581) | true | water=false bld=false | roadD=115 | propGap=96 | OK |
| main_04_wb | s5 | escape | — | — | — | — | — | — | 无坐标/非地点目标 |
| main_04_wb | s6 | goto | poi.garage | (6320,6669) | true | water=false bld=false | roadD=115 | propGap=403 | OK |

## 2. POI 出入口

| POI | 类型 | 坐标 | tile | tile id | walk | 最近 blocking 道具(px) |
|---|---|---|---|---|---|---|
| poi.safehouse_start | safehouse | (1968,5581) | (61,174) | 1 | true | 1331 |
| poi.safehouse_downtown | safehouse | (7312,2317) | (228,72) | 6 | true | 3321 |
| poi.gunshop | gunshop | (4144,1229) | (129,38) | 15 | true | 4530 |
| poi.conv | shop | (912,2317) | (28,72) | 7 | true | 4712 |
| poi.hospital | hospital | (5232,2317) | (163,72) | 15 | true | 3271 |
| poi.club | club | (4144,4493) | (129,140) | 27 | true | 1658 |
| poi.cafe | cafe | (5232,4493) | (163,140) | 26 | true | 1103 |
| poi.police | police | (4144,2317) | (129,72) | 6 | true | 3497 |
| poi.warehouse | warehouse | (6320,5581) | (197,174) | 9 | true | 114 |
| poi.pier | pier | (4144,6995) | (129,218) | 4 | true | 886 |
| poi.garage | garage | (6320,6669) | (197,208) | 15 | true | 1101 |
| poi.gas | gas | (7312,6669) | (228,208) | 20 | true | 1305 |
| poi.pawn | pawn | (912,1229) | (28,38) | 5 | true | 5729 |
| poi.construction | construction | (3056,6669) | (95,208) | 1 | true | 120 |
| poi.food | food | (5232,5581) | (163,174) | 27 | true | 160 |

## 3. 集装箱落位

| 坐标 | tile | tile id |
|---|---|---|
| (6160,5564) | (192,173) | 9 |
| (6480,5564) | (202,173) | 15 |
| (6022,5564) | (188,173) | 15 |
| (6618,5564) | (206,173) | 15 |
| (2896,6652) | (90,207) | 1 |
| (3216,6652) | (100,207) | 1 |
| (2758,6652) | (86,207) | 2 |

## 4. 汇总

- `total=503 road_bad=0 road_near=0 kinds={  } container=7 overlap=0`
- 目标点 `CHECK` 行数：0（0 表示全部可行走、无建筑/水域阻挡）。
- 道路带上的 blocking 道具：0（traffic_light 已移到人行道转角）。
- 集装箱总数 7，全部位于 construction/warehouse 街区南侧堆场，互不堆叠，距 POI 出入口 AABB 净空 >= 24px。
