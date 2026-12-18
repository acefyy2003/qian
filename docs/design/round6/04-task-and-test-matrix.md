# v0.1.5 任务拆分、依赖顺序与测试矩阵

> 本文把 `00~03` 的需求拆成可派给 Godot 开发/美术/QA 的任务，并给出测试矩阵、冒烟 70 项、每档 70 张截图与 Definition of Done。
> 工作量口径：**S** 单点/1 文件；**M** 跨 2~4 文件、一个系统内闭环；**L** 跨系统/需要新数据/UI/测试；**XL** 新子系统或内容管线。

---

## 1. 任务总表

| ID | 任务 | 主要文件/数据 | 依赖 | 工作量 | 验收 ID |
| --- | --- | --- | --- | --- | --- |
| **T01** | QA-1401 隔离根/测试槽/输出迁移：`QA_ROOT`、`qa_save_*`、日志/截图 | `game.gd`、`main.gd`、测试脚本、wrapper | — | M | AC-R6-01 |
| **T02** | 正式包门禁 + 哨兵/`kill -9` 验收脚本 | `main.gd`、`export_presets.cfg`、`run-smoke.sh/.bat` | T01 | M | AC-R6-01 |
| **T03** | QA-1402 延迟清理 + `m03_delayed_cleanup_stress` + 1440p 10× 脚本 | `mission_manager.gd`、`pedestrian.gd`、`smoke_runner.gd`、压测脚本 | — | S/M | AC-R6-02 |
| **T04** | 4 车数据/视觉：van/SUV/帮派替换；tow 新增；legacy_sprite | `vehicles.json`、`vehicle.gd`、`spawner.gd`、i18n | — | M | AC-R6-03 |
| **T05** | 4 车验证：四向/碰撞/出口/交通/存档/旧图回退 | 测试脚本、截图 | T04 | M | AC-R6-03 |
| **T06** | 室内 TileSet/场景：160 格导入、安全屋 12×8、碰撞 | `interior_tileset`、`interior_style.json`、`safehouse_start.tscn` | — | L | AC-R6-04 |
| **T07** | 室内门/相机/小地图/床存档/读档 | `interior_*.gd`、`game.gd`、`hud.gd`、存档 | T06 | M/L | AC-R6-04 |
| **T08** | M04 白盒数据：`main_04_wb` 6 阶段、`debug_only`、不推进 | `missions.json`、`mission_manager.gd`、i18n | — | M | AC-R6-05 |
| **T09** | M04 白盒检查点/奖励/失败/重试/测试 | `mission_manager.gd`、`smoke_runner.gd` | T08 | M | AC-R6-05 |
| **T10** | 冒烟 64→70 + 70 张/档 + 三档日志 | `smoke_runner.gd`、构建脚本、README | T01~T09 | L | AC-R6-06 |
| **T11** | 平台证据：Windows/GPU/音频 PASS/FAIL/BLOCKED | 环境、profiler、听测表 | T10 前准备 | L | AC-R6-07 |
| **T12** | 手动/用户清单：30~45 min、签字/录屏 | `05-user-playtest-checklist.md`、包 | T10 | M | AC-R6-07 |
| **T13** | 文档修正/README/已知问题/变更记录/出包 | `README.md`、`CHANGELOG`、`export_presets.cfg` | T10~T12 | M | AC-R6-08 |
| **T14** | 交用户试玩、反馈、按反馈复验 | 包、反馈记录 | T13 | S | AC-R6-08 |

---

## 2. 依赖顺序与并行

### 2.1 硬依赖链

```
T01 隔离根/槽/输出 ── T02 门禁/哨兵/kill -9 ──┐
T03 延迟清理/10× ──────────────────────────────┤
T04 4 车数据/视觉 ── T05 四车验证 ─────────────┤
T06 室内 TileSet/场景 ── T07 门/相机/小地图/存档 ─┤
T08 M04 白盒数据 ── T09 检查点/奖励/测试 ──────┤
T01~T09 ── T10 冒烟 70/截图 ── T11 平台 ── T12 手动/用户 ── T13 出包 ── T14 交用户
```

### 2.2 推荐并行轨

| 轨 | 任务 | 说明 |
| --- | --- | --- |
| 隔离轨 | T01 → T02 | 先路径/门禁，再哨兵/崩溃；不要先改测试脚本 |
| 物理轨 | T03 → 10× 压测 | 延迟清理 + verbose；与隔离并行 |
| 车辆轨 | T04 → T05 | 单车接入 + 四向 Gate，再全量/交通 |
| 室内轨 | T06 → T07 | 先白盒碰撞，再门/相机/小地图/存档 |
| 内容轨 | T08 → T09 | 只白盒，不写正式剧情/不推进主线 |
| 回归轨 | T10 → T11 → T12 → T13 → T14 | 70/70 与用户签字后才能交包 |
| 平台轨 | T11 提前准备环境 | 无环境尽早写 BLOCKED + 解除条件 |

### 2.3 提交粒度

- 每任务一个提交/一组小提交：`feat(v0.1.5): T04 vehicle art integration`。
- 隔离路径与门禁分开；哨兵/`kill -9` 单独。
- 4 车每车型单独提交；室内 TileSet/场景分开；M04 白盒数据单独。
- 冒烟断言与功能同提交；旧 64 项断言不改。
- 保留旧 PNG；不得为接入新图删除旧图。

---

## 3. 模块验收标准

### 3.1 隔离（T01/T02）

| 验收 | 测试要点 |
| --- | --- |
| QA 根 | `QA_ROOT`/run_id；save/logs/shots/qa-input；每次唯一 |
| 测试槽 | `qa_save_0..3`；`save_path/has_save/delete_save` 全走分支；不碰用户槽 |
| 输出 | 日志/截图不写 `res://build`；两次 QA 输入独立 |
| 正式包 | `--smoke`/`--qa-input` 退出码 2；零写入；不进入世界 |
| 哨兵 | save 0~3 + `.bak` + settings SHA256/mtime/size 前后不变 |
| `kill -9` | 用户哨兵不变；QA 根可残留；下次新 run_id |
| 正常模式 | 存档/设置/摘要不变；旧 64 项 PASS |

### 3.2 物理（T03）

| 验收 | 测试要点 |
| --- | --- |
| 延迟清理 | retiring 立即移出活跃；延迟释放；形状 deferred |
| 10×1440p | 零 `area_set_shape_disabled`；spawn=9/peak=6/3 波/retreat≤3 |
| 压力用例 | 强制满员/撤退；无伤害/掉落；无 SCRIPT ERROR |
| 回归 | M03 live/检查点/喷漆/奖励/迁移不变 |

### 3.3 车辆（T04/T05）

| 验收 | 测试要点 |
| --- | --- |
| 数据 | 4 车 sprite/legacy/size/collision/rotation/tow 值 |
| 四向 | 0/90/180/270 无斜切；车头方向/灯光正确 |
| 碰撞/出口 | 墙/车/人；长车不卡；下车不穿墙 |
| 交通 | van/SUV 权重；gang/tow 不进普通交通；bus/ambulance 不变 |
| 存档/回退 | 4 车保存/读取；新图缺失回退旧图；不崩溃 |
| 拖车 | 可生成/驾驶/碰撞/存档；不挂接、不进交通 |

### 3.4 室内（T06/T07）

| 验收 | 测试要点 |
| --- | --- |
| 进入/离开 | E 进/出；0.25 s 淡出；门外安全点 |
| 碰撞/相机 | 无穿墙/卡门；固定/夹取；不显示城市远景 |
| 小地图 | 房间/门/玩家点/床图标；不显示城市 |
| 存档 | 床存档；读档回室内；旧档室外 |
| 状态 | 无双玩家/双碰撞；室外时间/任务/通缉保持 |
| 范围 | 只 safehouse_start；无商店/医院/仓库/夜店 |

### 3.5 M04 白盒（T08/T09）

| 验收 | 测试要点 |
| --- | --- |
| 可见性 | 正常模式不显示；debug-only；旧 M04 不变 |
| 阶段 | 6 阶段；2 波 4 人；45 s；s4 取货 +2 星；s5 逃脱 |
| 检查点 | s3 到达、s4 进入；失败重试 |
| 奖励 | $1,600/护甲 60/手枪 36；`main_index` 不变；M05 不解锁 |
| 重复 | repeatable；不写主线进度 |
| i18n | 4 新键；747 齐平 |

---

## 4. 测试矩阵

### 4.1 隔离（I）

| ID | 用例 | 期望 | 证据 |
| --- | --- | --- | --- |
| I-01 | 预置哨兵 | save 0~3 + `.bak` + settings + sentinel | manifest |
| I-02 | `--smoke`×2 | 只写 QA 根；哨兵不变 | 目录树/对比表 |
| I-03 | `--qa-input`×2 | 独立 run_id/日志；槽 3 不删用户 | 日志 |
| I-04 | `kill -9` | 哨兵 SHA256/mtime 不变 | 对比表 |
| I-05 | 正常启动/读档 | 4 槽/摘要/金钱不变 | 截图 |
| I-06 | 正式包 `--smoke` | 退出码 2；零写入 | 日志 |
| I-07 | 正式包 `--qa-input` | 退出码 2；零写入 | 日志 |
| I-08 | 输出路径 | 不写 `res://build` | 目录检查 |
| I-09 | 干净新装 | 无用户 save；只 QA 根 | 目录树 |
| I-10 | Windows 非 ASCII | 不崩；路径正确 | 截图/BLOCKED |

### 4.2 物理（P）

| ID | 用例 | 期望 | 证据 |
| --- | --- | --- | --- |
| P-01 | 延迟清理 | retiring 不计活跃/不伤害/不掉落 | 日志 |
| P-02 | 1440p M03×1 | 零告警；9/6/3 | 日志 |
| P-03 | 1440p M03×10 | 10/10 零告警 | 10 份日志 |
| P-04 | 压力用例 | 满员/连续撤退无报错 | 冒烟 70 |
| P-05 | 结束防守 | 延迟释放；s5 不被阻塞 | 日志 |
| P-06 | 失败/重试 | 死亡/车毁/离开正确 | 手动 |
| P-07 | 退出期告警 | 单独记录，不混淆 | 报告 |
| P-08 | 旧 64 项 | 不回归 | 70/70 |

### 4.3 车辆（V）

| ID | 用例 | 期望 | 证据 |
| --- | --- | --- | --- |
| V-01 | van 四向/碰撞/出口 | 正常；长车不卡 | `59` |
| V-02 | SUV 四向/碰撞 | 正常 | `60` |
| V-03 | 帮派四向/任务生成 | 正常；不进交通 | `61` |
| V-04 | 拖车四向/碰撞/存档 | 正常；不挂接 | `62` |
| V-05 | 碰撞墙/车/人 | 无穿墙/挤出 | `63` |
| V-06 | 交通权重 | van/SUV 生成；gang/tow 不生成 | 统计 |
| V-07 | 长车路口 | 不堵死/不卡路缘 | 手动 |
| V-08 | 4 车存档 | id/位置/朝向/血量 | 冒烟 |
| V-09 | 旧图回退 | 新图缺失回退旧图 | 日志 |
| V-10 | 灯光/阴影 | 位置正确/无双阴影 | 截图 |
| V-11 | 三档 | 无裁切/错位 | 截图 |
| V-12 | bus/ambulance | 不回归 | 冒烟 |

### 4.4 室内（R）

| ID | 用例 | 期望 | 证据 |
| --- | --- | --- | --- |
| R-01 | 进入 | E→淡出→室内；无卡门 | `64` |
| R-02 | 房间 | 床/桌/储物/门正确 | `65` |
| R-03 | 离开 | E→门外安全点 | `66` |
| R-04 | 碰撞 | 墙/家具不可穿 | 手动 |
| R-05 | 相机 | 固定/夹取；无城市远景 | 截图 |
| R-06 | 小地图 | 房间/门/玩家/床 | 截图 |
| R-07 | 床存档 | 存档面板/写入 | 存档 |
| R-08 | 读档 | 回室内；旧档室外 | 冒烟 |
| R-09 | 状态 | 无双玩家；时间/任务/通缉保持 | 手动 |
| R-10 | 范围/三档 | 只 1 室；无裁切 | 截图 |

### 4.5 M04 白盒（M）

| ID | 用例 | 期望 | 证据 |
| --- | --- | --- | --- |
| M-01 | 可见性 | 正常不显示；旧 M04 不变 | 任务列表 |
| M-02 | 6 阶段 | s1→s6；对话/目标正确 | `67` |
| M-03 | 2 波 | 0/20；4/4；峰值 ≤6；45 s | `68` |
| M-04 | 检查点 | s3 到达、s4 进入 | 冒烟 |
| M-05 | 取货 +2 星 | wanted=2；通知 | 数值 |
| M-06 | 逃脱 | wanted=0；240 s | 手动 |
| M-07 | 奖励 | $1,600/60/36；`main_index` 不变；M05 不解锁 | 截图/存档 |
| M-08 | 失败/重试 | 死亡/超时→s3/s4 | 手动 |
| M-09 | 重复/进度 | repeatable；不写主线 | 存档 |
| M-10 | i18n | 747；无混排 | 冒烟 |

### 4.6 平台/回归（PL/REG）

| ID | 用例 | 期望 |
| --- | --- | --- |
| PL-01 | Windows | PASS/FAIL/BLOCKED + 解除条件 |
| PL-02 | GPU 1080/1440 | PASS/FAIL/BLOCKED |
| PL-03 | 音频 25 | PASS/FAIL/BLOCKED |
| PL-04 | 人工 30~45 min | 签字/录屏或 BLOCKED |
| PL-05 | 4 车/室内/白盒平台复测 | 有记录 |
| PL-06 | 条件性通过写法 | README 明确 |
| REG-01 | 旧 64 项 | 全 PASS，断言不改 |
| REG-02 | QA-1301 模态 | 8 组合/LIFO/幂等 |
| REG-03 | M03 | 60 s/检查点/喷漆/奖励/迁移 |
| REG-04 | 存档 v2 | 槽/`.bak`/v1 迁移 |
| REG-05 | 美术 2A/夜间/交通 | 不回归 |
| REG-06 | i18n | 747 齐平 |

---

## 5. 冒烟 70 项

### 5.1 旧 64 项（保留）

| # | 用例 | # | 用例 |
| --- | --- | --- | --- |
| 1 | i18n_menu_buttons | 33 | traffic_ambulance_bus |
| 2 | game scene created | 34 | vehicle_visual_snap |
| 3 | spawn health 100 | 35 | mission packages spawned |
| 4 | player movement tick | 36 | mission completed |
| 5 | gunshop opens | 37 | mission_checkpoint_retry |
| 6 | player enters vehicle | 38 | mission_death_no_hospital |
| 7 | vehicle drives | 39 | mission_abandon_reavailable |
| 8 | mission active after dialog | 40 | mission_fail_guidance |
| 9 | robbery_no_input_no_wanted | 41 | arrest_by_cop |
| 10 | robbery_hold_e_once | 42 | arrest_surrender |
| 11 | robbery_blocked_in_ui | 43 | arrest_blocked_3stars |
| 12 | shop_freezes_world | 44 | arrest_fails_mission |
| 13 | map_freezes_world | 45 | weapons_melee_grenade |
| 14 | pause menu opens | 46 | m01_full_playthrough |
| 15 | modal_nested_close | 47 | m02_full_playthrough |
| 16 | fullscreen_any_ui | 48 | notify_before_hud_setup |
| 17 | i18n_pause | 49 | death_fail_no_overlap |
| 18 | i18n_settings | 50 | arrest_invulnerable |
| 19 | i18n_shop | 51 | marker_i18n_paused |
| 20 | world_labels_i18n | 52 | wanted_star_backplate |
| 21 | i18n_key_parity | 53 | save_panel_opaque |
| 22 | no_hardcoded_ui_text | 54 | ambulance_bus_visual |
| 23 | save_slots_independent | 55 | m03_full_playthrough |
| 24 | autosave_readonly | 56 | modal_stack_esc |
| 25 | save_bak_recover | 57 | modal_lifo_pause_scope |
| 26 | save_v1_migration | 58 | modal_idempotent_double_esc |
| 27 | save_summary_i18n | 59 | m03_defend_live |
| 28 | save_probe_corrupt | 60 | m03_revision_migration |
| 29 | load_vehicle_restores | 61 | arrest_police_hold_fire |
| 30 | welcome_once | 62 | night_contrast_state |
| 31 | load_safe_spawn | 63 | qa_input_menu_flow |
| 32 | load_invuln | 64 | qa_input_m03_flow |

### 5.2 新增 6 项（65~70）

| # | label | 断言 |
| --- | --- | --- |
| 65 | `qa_isolation_paths` | `QA_ROOT`/run_id 存在；`save_path` 全在 `qa_save_*`；`delete_save(3)` 不碰用户槽；日志/截图不在 `res://build`；正常模式路径不变 |
| 66 | `qa_release_gate_sim` | 模拟正式包：拒绝 `--smoke`/`--qa-input`，退出码 2，零写入，不进入世界；QA 模式仍可用 |
| 67 | `vehicle_assets_4` | 4 车数据/ sprite/legacy/size/collision/rotation 正确；4 车可生成/存档；gang/tow 不进普通交通；旧图回退可用 |
| 68 | `indoor_safehouse_sample` | 进/出、碰撞、相机、小地图、床存档/读档；无穿墙/双玩家；旧档室外 |
| 69 | `m04_whitebox` | `main_04_wb` 6 阶段、2 检查点、2 波、+2 星、逃脱、奖励占位；`main_index` 不变、M05 不解锁、正常不显示 |
| 70 | `m03_delayed_cleanup_stress` | 强制满员/撤退：零 `area_set_shape_disabled`；spawn=9/peak=6/retreat≤3；无伤害/掉落/SCRIPT ERROR |

### 5.3 运行与输出

- 三档 `SMOKE_SIZE=1280x720/1920x1080/2560x1440`；均 `actual==requested`。
- 70/70 PASS；旧 64 不改；无 SCRIPT ERROR。
- 日志/截图写 `QA_ROOT`；收集到共享盘 `qa_runs/<run_id>/`。
- 1440p M03 live ×10 为独立压测；不属于 70 项，但为 G-B 必过。
- `kill -9`/哨兵为独立验收脚本，不属于 70 项，但为 G-A 必过。

---

## 6. 截图基线（每档 70 张）

| 范围 | 数量 | 说明 |
| --- | --- | --- |
| 00~56 | 57 | 沿用 v0.1.4 命名/顺序 |
| 57 | 1 | `57_qa_root_tree.png` |
| 58 | 1 | `58_release_gate.png` |
| 59 | 1 | `59_van_rotations.png` |
| 60 | 1 | `60_suv_rotations.png` |
| 61 | 1 | `61_gang_rotations.png` |
| 62 | 1 | `62_tow_rotations.png` |
| 63 | 1 | `63_vehicle_collision.png` |
| 64 | 1 | `64_indoor_enter.png` |
| 65 | 1 | `65_indoor_room.png` |
| 66 | 1 | `66_indoor_exit.png` |
| 67 | 1 | `67_m04_whitebox_start.png` |
| 68 | 1 | `68_m04_whitebox_waves.png` |
| 69 | 1 | `69_m03_cleanup_stress.png` |
| 合计 | **70** | 三档各 70 张 |

- 夜间对照：`build/night-v0.1.5/<res>/00_night_2330.png` 每档 1 张。
- 室内/白盒不在夜间对照；可另存室内三档。
- 三档数量/命名一致；不得手工补拍冒充冒烟产物。

---

## 7. 手动回归、文档与出包

### 7.1 手动回归 30~45 分钟

见 [05-user-playtest-checklist.md](05-user-playtest-checklist.md)，开发/QA 另跑：

| 时段 | 内容 | 通过标准 |
| --- | --- | --- |
| 0~5 | 启动/新游戏/暂停/设置/读档 | 隔离/模态正常 |
| 5~12 | 4 车驾驶/碰撞/交通/存档 | 无斜切/卡位；gang/tow 不生成 |
| 12~18 | 安全屋进出/床存档/读档 | 无穿墙/双玩家 |
| 18~26 | M01/M02 | 不回归 |
| 26~36 | M03 60 s | 9/6/3 波；无告警 |
| 36~42 | M04 白盒 | 6 阶段/奖励/不推进 |
| 42~45 | 三档/夜间/平台 | 无重叠/裁切；平台表 |

### 7.2 文档修正/出包

| 产物 | 内容 |
| --- | --- |
| 文档修正 | `retreat≤3`、夜间截图干净、xdotool 口径更正（scripted，不称真人） |
| `README.md` | 启动/操作/范围/已知问题/平台结论/隔离说明 |
| `CHANGELOG-v0.1.5.md` | 隔离/物理/4 车/室内/白盒/测试 |
| `platform-v0.1.5.md` | Windows/GPU/音频 PASS/FAIL/BLOCKED + 解除条件 |
| `manual-regression-v0.1.5.md` | 30~45 min + 用户签字/录屏 |
| `sentinel-manifest.json` + 对比表 | 隔离证据 |
| 包 | 源码/Linux/Windows/截图/日志 |

---

## 8. Definition of Done

| 类别 | 门槛 |
| --- | --- |
| 隔离 | 哨兵不变；`kill -9` 不变；正式包拒绝测试参数；输出不进 `res://build` |
| 物理 | 1440p M03×10 零告警；9/6/3/retreat≤3 |
| 4 车 | 四向/碰撞/出口/交通/存档/旧图回退；拖车不挂接 |
| 室内 | 1 个安全屋样板；进/出/碰撞/相机/小地图/存档 |
| M04 白盒 | 6 阶段/2 检查点/奖励占位/不推进/正常不显示 |
| 自动化 | 70/70 × 三档；旧 64 不改；70 张/档；无 SCRIPT ERROR |
| 本地化 | 747 键齐平；无混排 |
| 平台/人工 | PASS/FAIL/BLOCKED + 证据 + 解除条件；用户签字/录屏或 BLOCKED |
| 交付 | 包/README/已知问题/平台报告/用户清单；先交用户 |

---

## 9. 风险与应对

| 风险 | 应对 |
| --- | --- |
| 隔离改动影响正常存档 | 正式路径不变；哨兵 + 正常模式回归 |
| `kill -9` 后哨兵变化 | 测试只写 QA 根；wrapper 外部根；崩溃对比 |
| 延迟清理改变计数 | 只延迟释放；spawn/peak/3 波断言不变 |
| 长车卡路口/碰撞错位 | 单车 Gate；van 长车参数；旧图回退 |
| 室内门/相机/小地图复杂 | 只 1 室；先白盒碰撞；不做商店/多房间 |
| 白盒误推进主线 | `main_04_wb` + debug_only + 不推进；旧 M04 不改 |
| 平台/人工仍 BLOCKED | 写清缺什么/解除条件；功能条件性通过 |
| 范围膨胀 | 冻结路线 A；白盒/1 室/不挂接为上限 |
