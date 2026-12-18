# 黑潮市 / Blacktide

2D 俯视角开放世界犯罪沙盒 · 单机离线 · Godot 4.7.2 + GDScript · Compatibility 渲染。

原创城市、角色、任务、武器、载具、音乐与音效；不使用任何既有作品的名称、角色、剧情、音乐或素材。
设计文档见 [`docs/design/`](docs/design/)（01~10 号文档与 data-examples）。

当前版本：**v0.1.5**（第六轮迭代：测试三层隔离 + 1440p 延迟清理压测 + 4 车接入 + 安全屋室内样板 + M04 白盒 + 冒烟 70 项）。

---

## 0. v0.1.5 本轮新增

### 测试隔离（QA-1401，按 P0 处理）

- 新增 `Qa` 自动加载（`scripts/core/qa.gd`）：测试运行使用独立 `QA_ROOT`（默认 `user://qa_runs/<run_id>/`，可用 `BLACKTIDE_QA_ROOT` 指定），内含 `save/`、`logs/`、`shots/`、`qa-input/`、`settings.json`；run_id 形如 `YYYYMMDD-HHmmss-<pid>`，保留最近 5 次。
- 测试存档命名空间 `qa_save_0..3.json`；`save_path / has_save / save_info / delete_save / save_game / load_game` 全部走测试分支，`--qa-input` 删除槽 3 只删 QA 根。
- 测试设置写 `QA_ROOT/settings.json`；截图/日志写 `QA_ROOT/shots|logs|qa-input`，不再写 `res://build`；两次 QA 输入日志为 `run-1.log`、`run-2.log`。
- **正式包门禁**：release 构建带 `--smoke`/`--qa-input` 时打印 `test mode disabled in release`、退出码 2、零写入、不进入世界；新增 `Linux QA` 导出预设（`qa` feature）。
- 验收脚本：`scripts/qa/run-smoke.sh`、`run-qa-input.sh`（外部 `XDG_DATA_HOME` + 游戏内 QA 根双重隔离）、`sentinel_check.sh`（预置 4 槽 + `.bak` + settings + sentinel，跑 `--smoke`×2、`--qa-input`×2、`kill -9`×1、正常启动，比对 SHA256/size/mtime）。

### 延迟清理与 1440p 压测（QA-1402）

- 防守撤退/结束改为 `retiring` 标记：立即退出活跃列表、停止 AI/攻击/受伤、`set_deferred` 碰撞、`call_deferred` 释放；不延迟生成与波次计时，撤退仍不计击杀/掉落/通缉。
- 新增 `scripts/qa/m03_stress_10x.sh` 与 `SMOKE_M03_STRESS=1`：1440p 完整 60 s 三波 ×10，断言 `area_set_shape_disabled` 计数 0、waves=3/spawn=9/峰值 ≤6/retreat ≤3。
- 冒烟新增第 70 项 `m03_delayed_cleanup_stress`：强制三波满员/撤退，断言计数与活跃峰值。

### 4 车接入（van / SUV / 帮派 / 拖车）

- `data/vehicles.json`：van/SUV/帮派改用 kit 新图，`sprite_rotation_deg=-90`、`collision_size=[22,70]/[22,54]`、旧图保留为 `legacy_sprite`；新增拖车 `tow`（96×32、血量 620、重量 2.4、`tow_hook` 预留）。
- 贴图回退：新图 → `legacy_sprite` → 空，同一车型只记录一次；`[VEHICLE] fallback id=...` 可审计。
- 交通：van/SUV 按权重生成；帮派/拖车 `traffic_weight` 缺省，不进入普通交通；拖车**不做挂接/拖拽物理、不做 S03**。
- 冒烟 `vehicle_assets_4`：四车四向吸附、碰撞尺寸、出口安全点、旧图回退、交通排除。

### 安全屋室内样板（1 室，12×8）

- 新增 `data/interior_style.json`、`scripts/world/interior.gd`：导入 `assets/art/kit/tiles/interior_tileset.png`（512×320、16×10、32 px、160 格）并建立 TileSet 物理层；12×8 房间（南侧双开门、北侧床、桌/椅/沙发/冰箱/储物）。
- 门外按 E 淡入进入、门内按 E 回到门外安全点；室内相机夹取到房间、小地图显示房间/门/床/玩家点；墙体与家具碰撞；室内暂停室外 AI 与任务计时。
- 床旁按 E 打开存档面板；`Game.indoor` 作为可选存档字段（`save_version` 仍为 2），读档回室内床边，旧档无字段=室外。
- 只做 `poi.safehouse_start` 一个样板；商店/医院/仓库/夜店室内、室内 NPC/战斗均未做。

### M04 白盒（`main_04_wb`）

- 新增 6 阶段白盒：修车厂对话 → 7 号仓库 → 2 波×4 人防守（45 s、同屏 ≤6）→ 长按 E 取货（+2 星）→ 逃脱（240 s）→ 回修车厂交货；检查点 s3 到达、s4 进入。
- 奖励占位 $1,600 + 护甲 60 + 手枪弹药 36；`debug_only=true`、`progression=false`：只在测试/调试入口可见，完成不推进 `main_index`、不解锁 M05；旧 `main_04`（3 步证据链）不变。
- 冒烟 `m04_whitebox`：可见性、2 波/8 生成/峰值 ≤6、检查点、+2 星、奖励、`main_index` 不变、M05 不解锁。

### 冒烟与本地化

- 冒烟 **64 → 70**、截图 **57 → 70 张/档**；新增 `qa_isolation_paths`、`qa_release_gate_sim`、`vehicle_assets_4`、`indoor_safehouse_sample`、`m04_whitebox`、`m03_delayed_cleanup_stress`；旧 64 项断言未改写。
- 中英各 **747** 键：`vehicle.tow`、`npc.mo`、`mission.m04.wb.d1/d2`。

### 平台与人工（口径不变）

- Linux 三档原生：**通过**（70/70，`actual == requested`）；1440p M03 live ×10 零告警。
- Windows 实机、GPU 性能、音频 25 项、人工手测：**BLOCKED**（无环境/需真人），README 写明条件性通过；xdotool/`--qa-input` 均为 scripted，不称人工通过。详见 `docs/qa/v0.1.5/`。

---

## 0.1 v0.1.4 本轮新增（保留）

### 统一模态栈（LIFO / Esc 只关栈顶）

- `Game.ui_stack` 改为 `{kind, pauses_world}` 栈：`push_ui` 同 kind 不重复入栈，`pop_ui(kind)` 幂等且不影响其他层；新增 `top_modal()`、`modal_depth()`、`any_pausing_modal()`、`request_close_top()` 与 `close_modal_requested` 信号。
- Esc 唯一入口移到常驻 `main.gd`（`PROCESS_MODE_ALWAYS`，暂停时也能收到），转发 `game.handle_esc()`：死亡/被捕/载入忽略，否则只请求关闭栈顶；暂停菜单的设置/存档子视图先逐级返回。
- 覆盖 8 种组合：暂停、地图、商店、对话、任务列表、帮助、结果、暂停子视图；补充暂停中 M 不打开地图、结果面板入栈但不暂停世界、双 Esc 同帧、重复关闭同一面板幂等。
- 修复重复 `show_menu()` 会残留旧主菜单、导致点击命中的问题。

### 引擎内 QA 输入（`--qa-input`）

- 新增 `scripts/test/qa_autopilot.gd`：`Input.parse_input_event` 注入鼠标/按键，点击取控件中心，对话用交互键推进，覆盖 F1~F10 十条 UI 流程。
- F1 新游戏、F2 暂停/继续、F3 设置/语言、F4 存档槽 3、F5 读档槽 3、F6 商店购买/关闭、F7 地图、F8 M03 接取/6 行对话、F9 抢车/喷漆/奖励、F10 模态组合。
- 槽位使用临时槽 3，避免污染用户槽 1/2；连续运行 2 次均 `failures=0`。日志与截图均标注 **scripted，不是人工通过（H-01）**。

### M03 完整 60 s 实跑

- 防守波次新增 `wave_spawn_guarantee` 与 `wave_overflow: retreat_oldest`：每波保证生成 3 人，同屏上限 6，空位不足时最老一波撤退/清理（不计击杀、不掉落、不加钱/通缉）。
- 冒烟新增 `m03_defend_live`：真实跑满 60 s，断言 3 波（0/20/40 s，±1.5 s）、总生成 9、同屏峰值 ≤6、无 NaN、s4 检查点、喷漆消星、交付奖励 $1,200 + 护甲 50、`main_index=3`、M04 可接。
- 新增 `defend_spawn_count / defend_retreat_count / defend_wave_log` 只读观测字段，供冒烟与 QA 断言。

### M03 旧档迁移与警察停火

- 四类旧档逐项验证：旧进行中清空并提示一次、旧完成补 `main_index=3`、旧失败保留并在重接时清除、旧摘要“码头火并”仍显示、`mission_revision=2` 正常恢复。
- 新增 `arrest_police_hold_fire`：被捕 0.3 s / 1.2 s 两个采样点警察不开火、玩家血量不变；释放后恢复开火；3 星按 G 仍拒捕。

### 夜间状态型断言

- 23:30：`night_factor=1.0`、角色提亮 1.16、轮廓光 0.34、地面分层 1.06；12:00 恢复；19:30→20:30 过渡 0.32→0.77 单调。
- 新增截图 54 与 `build/night-v0.1.4/1920x1080/00_night_2330.png`。

### 有限美术 P1（只交付，不集成）

- `assets/art/kit/vehicles/`：厢式 van `car_van_utility`（80×32）、城市 SUV `car_suv_urban`（64×32）、帮派低趴车 `car_gang_lowrider`（64×32）、拖车 `truck_tow`（96×32，`TowHook≈(10,16)`）；车头朝右、含阴影与灯光。
- `assets/art/kit/tiles/`：`interior_tileset.png`（512×320，16×10，32 px，160 格）+ `interior_tileset.index.txt` + `interior_preview.png`（12×8 商店/安全屋样板）。
- 规格与旋转预览：`docs/art/ar-01-vehicles.md`、`docs/art/ar-02-interior-tileset.md`、`docs/art/ar-01-rotations.png`。
- **未替换现有贴图、未接入任何场景、未改 `data/vehicles.json`**；生成器 `scripts/tools/gen_art_p1.gd` 可确定性重生成。

### 冒烟与平台

- 冒烟 **55 → 64**：新增 `modal_stack_esc`、`modal_lifo_pause_scope`、`modal_idempotent_double_esc`、`m03_defend_live`、`m03_revision_migration`、`arrest_police_hold_fire`、`night_contrast_state`、`qa_input_menu_flow`、`qa_input_m03_flow`；旧 55 项断言与通过条件未改写。
- 截图 **42 → 57 张/档**（新增 42~56：7 种模态 Esc、LIFO、三波、迁移、夜间、QA 菜单/任务）。
- 三档 64/64，`actual == requested`。
- 平台：Linux 三档 **通过**；Windows 实机 / GPU 性能 / 音频 25 项 / 人工手测 **BLOCKED**；xdotool 外部注入只证明事件可达，不算人工通过。详见 `docs/qa/v0.1.4/`。

---

## 0.1 v0.1.3 本轮新增（保留）

### 状态优先级与伤害门控（QA-1201/1202/1203）

- **通知队列**：`Game.say()` 在 HUD 连接前先入队，HUD `setup()` 后按优先级 drain；同一文本 1.0 s 内去重；`Game.notify_history` 保留最近 20 条供断言。旧档迁移提示改为 `MissionManager` 只记录、由 `game.gd` 在 HUD 就绪且载入结束后延迟 0.55 s 发出一次，不再被读档遮罩吞掉。
- **死亡 / 失败互斥**：优先级固定为 死亡 > 被捕 > 任务失败 > 普通模态。死亡当帧先显示死亡遮罩并把失败参数挂起到 `_pending_failure`；0~3.2 s 只显示 `YOU ARE DOWN` 与倒计时（任务中且存在检查点时显示 `death.sub_mission`），并隐藏任务目标；3.2 s 后有检查点直接重试并提示 `mission.retry_resumed`，无检查点先医院复活再显示持久失败面板。死亡会取消进行中的被捕，不罚款、不释放。
- **被捕免伤**：新增统一 `Game.is_invulnerable()`（保护期 / 被捕 / 载入 / 已死亡）；`Game.damage_player()` 与 `Player.take_damage()` 全部走同一判断，子弹、近战、爆炸、车辆撞击、脚本伤害都不再打断 2.6 s 被捕演出；被捕期间警察停火；3 星仍拒捕。

### 三项 P3

- **QA-1204 暂停态标记 i18n**：`MissionMarker` 连接 `Loc.language_changed`，`_draw()` 实时取词，商店/暂停/设置中切语言即时刷新，不重建世界、不丢目标。
- **QA-1205 空星底板**：通缉星增加 300×56 半透明暗底与描边，空星加深色圆底、alpha 0.65；与金钱/时间/小地图矩形不重叠，草地/红立面/夜景均可读。
- **QA-1206 读档面板**：主菜单与暂停的读档槽增加全屏暗底（alpha 0.62），槽面板改为 0.96 不透明深底 + 2 px 边框，LOGO 不再穿透。

### 美术 Phase 2A 收尾

- **五区普通建筑全部 tile 化**：`data/building_style.json` 启用 `oldtown / residential / downtown / neon / docks`；缺图仍回退程序绘制。
- **夜间对比**：新增 `night` 配置（角色提亮 1.16、1.12 倍冷色轮廓光、路面/人行道/植被分层 1.08/1.05/1.04 地面提亮、亮窗阈值 0.45、最大平均亮度增益 0.08）；轮廓光只对玩家 800 px 内角色生效，远处不增加绘制。
- **救护/巴士定点证据**：冒烟在主干道确定性生成救护车与巴士并截图；调试对象不写入存档、不进入 `traffic` 配额，正常权重仍为 3/2。

### M03「洗车生意」重做

- `main_03` 改为 **6 阶段**：涡轮工坊接取（米卡）→ 霓虹夜店后巷 → 抢下赤蛇帮夜莺 GT（入场无条件 +2 星）→ 7 号仓库到达并停稳 1 s 保存检查点 → 60 s / 3 波防守（每波 3 人、同屏上限 6）→ 长按 E 2 s 喷漆消星 → 送回工坊。
- 2 个检查点（s3 进入、s4 到达）、失败原因新增 `left_area`（离开目标车 280 px 连续 8 s）；奖励 **$1,200 + 护甲 50**，`main_index` 2→3，解锁 M04。
- `revision=2` 迁移：旧进行中 M03 清空并提示重接；旧完成档修正 `main_index>=3`；旧 `mission.main_03.*` 词条保留。
- 读档/重试新增“按检查点恢复目标车位置、朝向、血量与乘员状态”。

### 冒烟与本地化

- 冒烟 **47 → 55**：新增 `notify_before_hud_setup`、`death_fail_no_overlap`、`arrest_invulnerable`、`marker_i18n_paused`、`wanted_star_backplate`、`save_panel_opaque`、`ambulance_bus_visual`、`m03_full_playthrough`；旧 47 项断言未改写。
- 截图 **29 → 42 张/档**（新增 29~41：迁移提示、死亡、复活失败、被捕免伤、暂停态标记、空星、读档面板、救护巴士、M03 开始/防守/完成、码头 tile、空槽）。
- 中英各 **743** 键，键集合一致；新增 M03 对话/目标/通知、`tutorial.defend|spray`、`death.sub_mission`、`mission.retry_resumed`、`mission.failed.left_area`。

### 平台结论（详见 `docs/qa/v0.1.3/platform-verification.md`）

- Linux 三档原生：**通过**，三档 `actual == requested`、55/55。
- Windows 实机：**BLOCKED**（无 Windows 环境）；GPU 性能：**BLOCKED**（仅 llvmpipe）；音频 25 项：**BLOCKED**（无真实音频设备，回退 dummy）。

---

## 1. 怎么启动

### A. 直接运行已导出的 Linux 构建（推荐）

```bash
cd build/linux
./run.sh                 # 或
./Blacktide.x86_64
```

- 可执行文件：`build/linux/Blacktide.x86_64`，资源包：`build/linux/Blacktide.pck`（两者需放在同一目录）。
- 需要 64 位 Linux + OpenGL 3.3 及以上（Compatibility/GL）。
- 首次启动会在用户目录写入设置与存档：
  `~/.local/share/godot/app_userdata/黑潮市：霓虹罪行/`
  （`settings.json`、`save_0.json` 自动存档、`save_1~3.json` 手动存档）

### B. Windows 构建

`build/windows/Blacktide.exe` 与 `Blacktide.pck` 放在同一目录，双击运行。
若当前环境无法导出 Windows（模板缺失），可用 Godot 4.7.2 打开工程后 `项目 → 导出 → Windows Desktop` 自行导出。

### C. 用 Godot 编辑器打开工程

1. 安装 **Godot 4.7.2 (stable)**。
2. 打开 `project.godot`，按 **F5** 运行。
3. 首次打开会导入 `assets/` 下的 PNG / OTF / WAV / OGG（约 1 分钟）。

---

## 2. 操作

| 按键 | 功能 |
| --- | --- |
| WASD / 方向键 | 步行移动；驾驶时油门 / 转向 |
| Shift | 疾跑 |
| 鼠标 | 瞄准；左键射击 / 挥击 / 投掷 |
| R | 换弹；任务失败后按 R 从最近检查点重试 |
| 1 / 2 / 3 / 4 | 信标 M9 / 蜂鸣 VP9 / 破门者 12 / 游骑兵 AR |
| 5 / 6 / 7 | 拳头 / 铝制球棒 / 破片手雷 |
| Q / 滚轮 | 循环切换武器 |
| F | 上车 / 下车 / 抢车 |
| E | 互动：商店、安全屋、接任务、对话继续；**对准行人长按 0.9 秒抢劫** |
| G | 投降（1~2 星时触发被捕流程） |
| M | 全屏城市地图（打开时冻结世界） |
| Space | 手刹 |
| Esc | 暂停菜单（继续 / 保存 / 读取 / 设置 / 放弃任务 / 主菜单） |
| F1 | 操作提示 |
| F11 | 全屏切换 |

---

## 3. 版本完成范围

### v0.1.2 完成范围（保留）

- **V111-01 存档摘要 i18n**：新增 `Loc.save_mission_title(meta)`，主菜单“继续游戏”、读档/存档 4 张卡片、安全屋存档全部按 `mission_title_key` 当前语言重译；旧键 `mission.main_01/02.title` 自动映射到 `mission.m01/m02.title`；旧档无 key 时回退已存文本；已打开面板在切语言时即时重建。
- **V111-04 损坏槽四态**：`Game.save_probe(slot)` 返回 `missing / valid / recovered / corrupt`；主档损坏但 `.bak` 有效时显示“可从备份恢复”、按钮变“恢复”，恢复成功后原子提升 `.bak`；主档与备份都坏显示“无法恢复”，Load 禁用、Delete 二次确认；解析失败日志每槽位每会话只记一次，不再刷屏。
- **V111-02 任务中被捕**：被捕开始即通知 `MissionManager.on_arrest_started()` 停止全部计时并清目标；警局释放后以 `arrest` 原因进入持久失败面板，不会在 30 s 后误报 `timeout`；有检查点显示 R 重试，无检查点指引回发布点。
- **V111-03 被捕提示**：被捕演出 0.3 s 后不再显示“按 G 投降”，改为 `arrest.busted_hint`；释放通知使用 `arrest.release`。
- **V111-06 任意 UI 下 F11**：全屏处理移到常驻入口节点（`PROCESS_MODE_ALWAYS`），主菜单 / 暂停 / 设置 / 存档 / 商店 / 地图 / 对话 / 失败面板均可切换，且不解除暂停、不关闭面板。
- **V111-08 欢迎提示只出现一次**：新增会话来源 `new_game / load / reload / menu`，仅新游戏首次进入显示一次“去涡轮工坊找米卡”，读档与场景重载不再弹。
- **V111-09 失败指引持久化**：任务失败进入 `failed` 状态而非 `idle`；失败面板不再 5 s 自动消失，关闭后 HUD 仍保留“返回发布点重新接取”的目标与标记；回发布点可重新接取，重接时清除 failed 与旧检查点。
- **V111-05 世界标签 i18n**：建筑 POI 招牌保存 i18n key 并在切语言时重译重绘；任务标记保存 key、绘制时翻译；HUD 目标每帧从任务 key 读取；商店、任务列表、对话当前行、结果/失败面板在语言切换时重建，不重建世界、不丢任务与暂停状态。
- **美术 Phase 2A**：新增 `data/building_style.json`，全部 15 个 POI + `residential` / `docks` 普通建筑改为“屋顶 tile + 南立面 tile”混合绘制（屋顶填充/包边/四角/细节、南立面门窗/卷帘/霓虹/雨棚），碰撞与 POI 位置不变，程序绘制保留为回退；23:30 后立面窗切换亮窗（阈值 0.45，只改 cell）；建筑阴影改为右下 (6,6)、3 层柔化、alpha 随夜色 0.26→0.08；路灯 glow 夜间提升到 0.68 / 1.8 倍。
- **救护车 / 巴士进入交通**：交通生成改为按 `traffic_weight` 加权（sedan 30 / sedan2 24 / taxi 18 / suv 14 / van 9 / ambulance 3 / bus 2）；救护车与巴士玩家 2200 px 内同类型上限 1；巴士仅主干道（网格 0/3/6）、路口 80% 直行、转弯段不足 18 tile 改直行、卡住 8 s 回收、速度 0.85；总数仍受 `max_cars` 限制。
- **90° 视觉吸附**：载具新增 `visual_root`，物理旋转保持连续，贴图/车灯只在 0/90/180/270 间切换，带 3° 回差防抖；存档仍只存物理角度，读档重新吸附；步行角色不受影响。
- **M02「第一单」重做**：`main_02` 改为 5 阶段（对话 → 前往霓虹夜店后巷 → 抢车 `carjack` → 送车到 7 号仓库并停稳 → 与买家交接）；抢车生成夜莺 GT 与车主，车主存活且在 260 px 内目击则通缉 +1、逃跑 8 s，先杀车主则“干净抢车”不升星；s3/s4 检查点，s4 完成自动下车；奖励 $800 + 护甲 25，`main_index` 1→2，解锁 M03；旧档 `mission_revision` 不一致时清空进行中 M02 并提示重新接取，已完成/奖励不回滚。
- **冒烟 37→47**：新增 `save_summary_i18n`、`arrest_fails_mission`、`save_probe_corrupt`、`world_labels_i18n`、`fullscreen_any_ui`、`welcome_once`、`mission_fail_guidance`、`traffic_ambulance_bus`、`vehicle_visual_snap`、`m02_full_playthrough`；旧 37 项断言与通过条件未改；日志输出 `[RES] requested=... actual=...`。
- **修复**：`Audio.sfx("ui_click")` 与 `("throw")` 此前指向不存在的键，现已映射到真实音频文件（`throw` 暂用 reload 低音量占位）。

### v0.1.1 完成范围（保留）

#### P0 缺陷修复（BS-01 ~ BS-07）
- **BS-01 抢劫改为显式长按 E**：320 px、±22°、视线遮挡、平民限定；0.9 s 长按结算，松开取消并 0.5 s 锁定；同一目标 30 s 冷却、全局 1.5 s 冷却；HUD 显示提示与进度条；商店 / 对话 / 地图 / 暂停 / 车内 / 死亡 / 读档保护期全部阻断。
- **BS-02 运行时 i18n 完整刷新**：`Loc.bind()` 控件注册表 + 动态列表重建；主菜单、暂停、设置、商店、任务列表、对话、结果、HUD、地图、存档槽全部即时切换；英文修正 `Cash` / `1 mission / N missions` / `$1,200` 千分位 / `YYYY-MM-DD HH:MM`。
- **BS-03 存档 v2**：`save_version=2`、`meta`、`checksum`、`payload`；原子写入（`.tmp` → `.bak` → 替换）、checksum 校验与 `.bak` 自动恢复；自动槽只读 + 1~3 手动槽；主菜单 / 暂停菜单 / 安全屋均可选槽；旧 v1 存档自动迁移（M01 结构变化时旧进行中任务回到可接取，不丢已完成与奖励）。
- **BS-04 载具存读档与安全落点**：保存车型、坐标、朝向、血量；读档恢复驾驶状态；步行存档落在人行道安全点，避免刷在车道中间；读档 3 秒无敌。
- **BS-05 任务检查点与失败重试**：M01 s4 / s6 检查点；载具被毁、超时、玩家死亡均进入失败面板，按 R 或界面重试从检查点恢复（玩家位置、血量、护甲、通缉、任务载具）。
- **BS-06 被捕流程**：1~2 星且有警员接近，或按 G 投降 → 2.6 秒被捕演出 → 罚款 10%、通缉清零、警局门口释放、3 秒保护；3 星以上拒捕。
- **BS-07 模态 UI 冻结世界**：统一 `Game.ui_open / ui_kind / input_blocked`；商店、任务列表、对话、地图、暂停、设置、帮助、存档槽、被捕、死亡全部走同一门控，嵌套关闭不会误恢复世界；HUD / 菜单 `PROCESS_MODE_ALWAYS`。

### 美术 Phase 1（原创美术套件接入）
- 角色：`assets/art/kit/characters/` 四方向 8 列 × 4 行帧表（idle 2 / walk 4 / shoot 2），运行时 `SpriteFrames`；玩家、警察、SWAT（深蓝染色）、帮派、劫匪、平民 6 种染色、救护员。
- 载具：轿车 / 蓝色轿车 / 跑车 / 出租 / 警车 / 箱货 / 救护 / 巴士使用 kit 贴图（朝右，`-90°` 旋转对齐工程车头朝上）；van / SUV / 帮派车保留旧图；`collision_size` 与车灯位置按新尺寸校准。
- 地面：新 16 列 × 10 行 tile 图集，28 个旧 tile id 全部映射；建筑仍程序绘制（Phase 2 再换屋顶/立面）。
- UI：九宫格 panel / button、32px 星级、准星、小地图框接入主题；HUD / 商店 / 菜单统一像素风。
- 特效：枪口焰、命中、烟雾、爆炸改用 kit 序列首帧 + 放大淡出。
- 旧素材继续保留在 `assets/art/`，可随时回退。

### 内容样板
- **M01 归乡重做**：8 阶段（离开公寓 → 到涡轮工坊 → 米卡对话 → 上任务车 → 开到南港码头 → 长按取旧车 → 开回工坊 → 收尾对话），2 个检查点、阶段限时、载具绑定、5 条一次性教学提示。
- **S01 闪送重做**：3 段限时送达，剩余秒数奖励，可重复 + 冷却。
- **S02 夜班义警重做**：3 个犯罪点清剿，90 秒/点，可重复 + 冷却。
- **R02 车祸急救新增**：随机事件，到达事故车 + 长按 3 秒救援。
- **武器扩充**：拳（近战扇形 26 伤害）、铝制球棒（近战 44 伤害）、破片手雷（抛物线、2 秒引信、170 px 爆炸、140 伤害）；军械店与当铺可购买。
- **数据 / i18n**：`data/crime.json` 新增；`missions.json` / `weapons.json` / `vehicles.json` / `shops.json` 扩展；中英词条新增约 100 条并保持键集合一致。

### 保留的 v0.1.0 能力
- 240×240 像素城市、7×7 路网、约 100 栋建筑、15 POI、分块加载、昼夜与天气、交通与行人、通缉追捕、5 主线 + 5 支线 + 3 随机事件、商店 / 安全屋、HUD / 小地图 / 菜单 / 设置、程序音效与 3 首循环音乐。

---

## 4. 目录结构

```
project.godot                 # Godot 4.7.2 工程（主场景 scenes/main.tscn）
export_presets.cfg            # Linux / Windows / Web 导出预设
scenes/                       # main.tscn（入口）、game.tscn（世界）
scripts/
  core/                       # config(设置/输入/主题)、loc(i18n)、data(JSON)、audio、game(状态/存档 v2)
  world/                      # city_data、city_builder、chunk_manager、day_night、weather、
                              # spawner、mission_manager(检查点/重试)、mission_marker、poi_marker、building_node
  actors/                     # player、vehicle、traffic_car、police_car、pedestrian、gun_visual、actor_frames
  combat/                     # combat、effects、pickup、grenade
  ui/                         # hud、main_menu、pause_menu、settings_panel、save_slots_panel
  test/smoke_runner.gd        # 64 项自动冒烟
  test/qa_autopilot.gd        # --qa-input 10 条 UI 流程（引擎注入）
  tools/gen_art_p1.gd         # v0.1.4 P1 美术生成器
data/
  city.json                   # 城市尺寸 / 道路 / 分区 / 配色 / 公园 / POI
  crime.json                  # 抢劫 / 被捕 / 保护期参数
  weapons.json                # 7 种武器（4 枪 + 2 近战 + 1 投掷）
  vehicles.json               # 9 种街面载具 + 救护 / 巴士数据
  shops.json                  # 商店库存
  missions.json               # 主线 / 支线 / 随机事件（M01 8 阶段、M02 5 阶段、M03 6 阶段）
  i18n/zh.json, en.json       # 中英词条（键集合一致）
assets/
  art/                        # 旧版占位素材（保留回退）
  art/kit/                    # 美术套件 Phase 1（characters / vehicles / tiles / ui / weapons / fx）
  art/kit/vehicles/           # v0.1.4 P1：van / SUV / 帮派 / 拖车 4 张（未接入）
  art/kit/tiles/              # v0.1.4 P1：室内 tileset 512×320 + 索引 + 12×8 预览
  audio/                      # 程序合成音效与音乐
  fonts/                      # Noto Sans SC 子集（OFL）
docs/art/                     # P1 规格与旋转预览
docs/design/                  # 策划设计文档（01~10 与 JSON 示例）
docs/qa/v0.1.4/               # 冒烟矩阵 / 平台验证 / 人工回归清单
build/                        # 导出产物（已 gitignore）
```

---

## 5. 素材替换接口

- **地块**：`assets/art/kit/tiles/city_tileset.png`（16 列 × 10 行，32×32）；旧 id → 图集坐标映射在 `scripts/world/city_builder.gd::TILE_ATLAS`。
- **角色**：`assets/art/kit/characters/chr_*.png`（256×128，8 列 × 4 行，帧 32×32；行顺序 down/left/right/up，列 idle/walk/shoot）；阵营映射在 `scripts/actors/pedestrian.gd::_pick_look()`。
- **载具**：`assets/art/kit/vehicles/*.png`（朝右）；`data/vehicles.json` 的 `sprite` / `sprite_rotation_deg` / `collision_size`。
- **UI / 特效**：`assets/art/kit/ui/`、`assets/art/kit/fx/`，路径集中在 `Cfg`、`HUD`、`Effects`。
- **数据**：所有数值 / 文本 / 任务步骤在 `data/*.json` 与 `data/i18n/*.json` 中，改完直接运行，无需改代码。

---

## 6. 测试与验证

工程内置 **70 项**自动冒烟，在 v0.1.4 的 64 项基础上新增：QA 隔离路径、正式包门禁模拟、4 车接入（四向/碰撞/回退/交通排除/逐车存读档）、安全屋室内样板（进/出/碰撞/小地图/床存档/读档回室内/索引与瓦片/非全黑）、M04 白盒（2 波/检查点/奖励含弹药/不进主线）、M03 延迟清理压力。

> r2 复验：冒烟从**导出包**运行（`Linux QA` 预设的 `Blacktide-QA.x86_64 + .pck`），三档 70/70；失败时退出码 1（`SMOKE_FORCE_FAIL=1` 自检）。正式包已包含 `interior_tileset.index.txt`。

```bash
# 推荐：wrapper 自带外部 user 目录 + 游戏内 QA 根隔离
scripts/qa/run-smoke.sh 1280x720
scripts/qa/run-smoke.sh 1920x1080
scripts/qa/run-smoke.sh 2560x1440
scripts/qa/run-qa-input.sh          # 每次写 qa-input/run-N.log
scripts/qa/sentinel_check.sh        # 4 槽哨兵 + kill -9 + 正常启动
scripts/qa/m03_stress_10x.sh        # 1440p M03 live ×10

# 直接调用（自建 QA_ROOT）
BLACKTIDE_QA_ROOT=$PWD/qa_runs/manual SMOKE_SIZE=1920x1080 \
  ./Godot_v4.7.2-stable_linux.x86_64 --path . -- --smoke
# SMOKE_NIGHT=1 夜间对照；SMOKE_FPS=1 帧率采样；SMOKE_SHOTS=1 只出 UI 截图
# 产物：QA_ROOT/{save,settings.json,logs,shots,qa-input}
# 日志 QA_ROOT/logs/smoke-<tier>.log；截图 QA_ROOT/shots/<tier>/<分辨率>/*.png（每档 70 张）
```

结果：**70 / 70 PASS**，三档分辨率均 `actual == requested`：

| 档位 | requested | actual | 结果 |
| --- | --- | --- | --- |
| 720p | 1280×720 | 1280×720 | 70/70 PASS |
| 1080p | 1920×1080 | 1920×1080 | 70/70 PASS |
| 1440p | 2560×1440 | 2560×1440 | 70/70 PASS |

性能（llvmpipe 软件渲染）：720p 中位约 32、1080p 约 19、1440p 约 12；本环境无 GPU，显卡性能结论记为 BLOCKED。1440p M03 live ×10 见 `docs/qa/v0.1.5/platform-verification.md`。

---

## 7. 已知问题与剩余项

1. **车辆贴图仍为单张俯视**：4 车已接入 kit 图并 90° 吸附；斜向行驶仍保持最近 90° 朝向，8 向车按计划不做。
2. **室内只做安全屋 1 室（12×8）**：商店/医院/仓库/夜店室内、室内 NPC/战斗、室内小地图寻路均未做。
3. **拖车不挂接**：`tow` 可生成/驾驶/存档，`tow_hook` 仅预留坐标；S03 挂接与拖拽物理不做。
4. **M04 只有白盒**：`main_04_wb` 为调试可见的 6 阶段占位，正式 M04 剧本/演出/数值未做；`main_04`（证据链）仍是占位。
5. **夜间亮窗**：只在跨越 0.45 阈值时替换南立面窗 cell；POI 招牌占立面下沿大部分高度，亮窗更多出现在普通建筑立面。
6. **中文字体子集**：新增文案已逐字检查；后续若再加大段文本需重新子集化。
7. **Web 版**：可导出，但当前 VNC 自带 Chrome 缺 WebGL2，无法在本环境预览。
8. **平台验证结论**（详见 `docs/qa/v0.1.5/platform-verification.md`）：
   - Linux：本环境 X11 + llvmpipe 三档 `actual == requested`，70/70 PASS。
   - Windows：已导出 `.exe`，但当前沙箱无法运行 Windows 实机，**Windows 启动验证记为 BLOCKED**。
   - GPU：本环境无 GPU，只有 llvmpipe，**显卡帧率与显存结论记为 BLOCKED**。
   - 音频：本环境 ALSA 全部失败并回退 dummy，**真实音频设备下的 25 项听感验证记为 BLOCKED**。
   - 人工手测：需用户按 `docs/qa/v0.1.5/manual-regression.md` 执行；xdotool / `--qa-input` 只证明事件可达，**不替代人工通过（H-01）**。
9. **每档截图 70 张**：旧 57 张编号/顺序不变，新增 57~69；历史各版截图未清洗。
10. **退出期 ObjectDB 告警**：1440p 退出偶发 `ObjectDB instances leaked / resources still in use`，运行期正常，已在平台证据记录。

---

## 8. 版本

- v0.1.5 · 2026-12-18 · 测试三层隔离 + 延迟清理/1440p×10 + 4 车接入 + 安全屋室内 + M04 白盒 + 冒烟 70
- v0.1.4 · 2026-12-18 · 统一模态栈 + `--qa-input` 10 流程 + M03 60 s 实跑 + 有限美术 P1 + 冒烟 64
- v0.1.3 · 2026-12-18 · QA-1201/1202/1203 + 三项 P3 + 美术 Phase 2A 收尾 + M03 重做 + 冒烟 55
- v0.1.2 · 2026-12-18 · V111 遗留修复 + 世界标签 i18n + 美术 Phase 2A + M02 重做 + 冒烟 47
- v0.1.1 · 2026-12-18 · P0 修复 + 美术 Phase 1 + 内容样板
- v0.1.0 · 2026-12-18 · 首轮可玩构建
- 引擎：Godot 4.7.2 stable（`ed1daf0bf`）
- 分支：`feat/v0.1.5`（不直接提交 main）
