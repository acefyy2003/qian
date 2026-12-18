# 变更记录 / CHANGELOG

## v0.1.5 — 2026-12-18

### 新增

- **测试三层隔离（QA-1401）**：新增 `Qa` 自动加载（`scripts/core/qa.gd`），每次测试运行生成 `QA_ROOT=user://qa_runs/<run_id>/`（可用 `BLACKTIDE_QA_ROOT` 覆盖），含 `save/logs/shots/qa-input/settings.json`；测试存档改为 `qa_save_0..3.json`，`save_path/has_save/save_info/delete_save/save_game/load_game` 全部走同一分支；测试设置写 `QA_ROOT/settings.json`；日志/截图不再写 `res://build`。
- **正式包门禁**：release 构建检测到 `--smoke`/`--qa-input` 时打印 `test mode disabled in release`、退出码 2、零写入、不进入世界；新增 `Linux QA` 导出预设（`qa` feature）。
- **哨兵与崩溃验收**：`scripts/qa/sentinel_check.sh` 预置 `save_0..3`、`save_2.json.bak`、`settings.json`、`sentinel.txt`，依次跑 `--smoke`×2、`--qa-input`×2、`kill -9`×1、正常启动×1，比对 SHA256/size/mtime。
- **延迟清理（QA-1402）**：撤退/结束防守改为 `retiring` 标记 + 退出活跃列表 + `set_deferred` 碰撞 + `call_deferred` 释放；`Pedestrian.retiring` 不再 AI/受伤/可抢。
- **1440p M03 压测**：`scripts/qa/m03_stress_10x.sh` 与 `SMOKE_M03_STRESS=1` 入口，完整 60 s 三波 ×10，断言零 `area_set_shape_disabled`、3 波/9 生成/峰值 ≤6/retreat ≤3。
- **4 车接入**：van/SUV/帮派换 kit 新图（`sprite_rotation_deg=-90`、`collision_size[22,*]`、旧图 `legacy_sprite` 回退）；新增拖车 `tow` 数据/贴图/碰撞/存档（不挂接、不进交通、`tow_hook` 预留）；gang/tow 不参与普通交通。
- **安全屋室内样板**：`data/interior_style.json` + `scripts/world/interior.gd`，导入 512×320/16×10 interior tileset，12×8 房间（南门、北床、桌/椅/沙发/冰箱/储物），墙体家具碰撞、相机夹取、室内小地图、床存档、`Game.indoor` 可选存档字段、读档回室内。
- **M04 白盒**：`main_04_wb`（6 阶段：对话→仓库→2 波防守→取货 +2 星→逃脱→交货；2 检查点；奖励占位 $1,600/护甲 60/手枪 36；`debug_only`、`progression=false`，不推进 `main_index`、不解锁 M05、正常模式不可见）。
- **i18n 743→747**：`vehicle.tow`、`npc.mo`、`mission.m04.wb.d1/d2`。
- **冒烟 64→70**、截图 57→70/档：新增 `qa_isolation_paths`、`qa_release_gate_sim`、`vehicle_assets_4`、`indoor_safehouse_sample`、`m04_whitebox`、`m03_delayed_cleanup_stress`。

### 修复

- 测试模式不再覆盖/损坏用户存档与设置；两次 `--qa-input` 日志分 `run-1.log/run-2.log`。
- 1440p 第 3 波附近 `area_set_shape_disabled`：改为延迟清理，不再在物理 flush 中移除敌人碰撞。
- 文档口径：M03 撤退数写 `retreat ≤ 3`（不固定 3）。

### 验证

- Linux 三档 70/70（详见 `docs/qa/v0.1.5/`）；1440p M03 live ×10；哨兵/`kill -9` 对比。
- Windows 实机、GPU 性能、音频 25 项、人工手测：**BLOCKED**（无环境/需真人），README 写明条件性通过。

### 复验修复（r2）

- **P1 正式包缺室内索引**：导出过滤 `*.json` → `*.json,*.txt`，Linux/Windows/QA 三种 pck 均含 `assets/art/kit/tiles/interior_tileset.index.txt`；`Interior` 增加 19 格内置回退，索引缺失时不再空黑/无碰撞；室内相机按分辨率放大，截图不再只占屏幕中心一小块。
- **P1 实包验证**：冒烟改从**导出包**（`Blacktide-QA.x86_64` + pck）运行，并新增断言：索引在包内、室内瓦片数（地板 ≥96 / 道具 ≥20）、中央区域非全黑；三档实包 70/70。
- **P2 冒烟退出码**：`_finish()` 失败时 `quit(1)`；新增 `SMOKE_FORCE_FAIL=1` 门禁自检（导出包实测退出码 1）。
- **P3 断言补齐**：M04 白盒奖励断言手枪备弹 +36（含 300 上限）；4 车（van/SUV/帮派/拖车）逐车保存槽 2 → 读档重载，断言车型/位置/朝向/血量。

## v0.1.4 — 2026-12-18

### 新增

- **统一模态栈**：`Game.ui_stack` 改为 `{kind, pauses_world}` 栈；`top_modal/modal_depth/any_pausing_modal/request_close_top` 与 `close_modal_requested`；Esc 唯一入口移到常驻 `main.gd`，死亡/被捕/载入忽略，否则只关栈顶。
- **模态组合**：暂停、地图、商店、对话、任务列表、帮助、结果、暂停子视图 8 类；暂停中 M 不打开地图；结果面板入栈但不暂停世界；暂停设置/槽位 Esc 逐级返回；双 Esc 同帧与重复关闭幂等。
- **`--qa-input`**：`scripts/test/qa_autopilot.gd` 以 `Input.parse_input_event` 跑 F1~F10 十条 UI 流程，使用稳定 `qa_id`，临时槽 3，不覆盖槽 1/2；日志/截图标注 scripted。
- **M03 波次保证**：`wave_spawn_guarantee=true`、`wave_overflow=retreat_oldest`；每波 3 人、同屏 ≤6、总 9；撤退不计击杀/掉落/通缉。
- **M03 60 s 实跑**：0/20/40 s 三波、峰值 ≤6、s4 检查点、喷漆、奖励 $1,200 + 护甲 50、`main_index=3`、M04 可接。
- **旧档迁移**：旧进行中清空并提示一次；旧完成补 `main_index=3` 且不回滚奖励；旧失败保留并在重接清除；旧摘要“码头火并”保留；`mission_revision=2` 正常恢复。
- **被捕停火**：arrest 0.3/1.2 s 两个采样点不射击、血量不变；释放后恢复；3 星拒捕不回归。
- **夜间状态断言**：23:30 提亮 1.16 / rim 0.34 / 地面 1.06；12:00 恢复；19:30→20:30 单调过渡。
- **有限美术 P1**：van / SUV / 帮派 / 拖车 4 张 32 px 车辆图；室内 512×320、16×10、32 px、160 格 tileset + 索引 + 12×8 预览；规格与 0/90/180/270 旋转预览；**未接入游戏**。
- **冒烟 55→64**、**截图 42→57/档**；三档 64/64、`actual == requested`。

### 修复

- `main.show_menu()` 未释放旧主菜单，导致重复主菜单与点击命中错误（QA 输入首轮发现）。
- HUD 结果面板改为入栈/出栈，成功 5 s 自动关闭与失败持久关闭都不再残留栈层。
- 死亡/被捕收起结果面板时同步弹栈；地图关闭同步弹栈，避免 `ui_open` 与 `ui_stack` 脱节。

### 验证

- Linux 三档 64/64；`--qa-input` 连跑 2 次 F1~F10 全 PASS。
- Windows 实机、GPU 性能、音频 25 项、人工手测：**BLOCKED**（无环境/需真人），详见 `docs/qa/v0.1.4/platform-verification.md`。

## v0.1.3 — 2026-12-18

- QA-1201/1202/1203：通知队列、死亡/失败互斥、被捕免伤。
- 三项 P3：暂停态标记 i18n、空星底板、读档面板暗底。
- 美术 Phase 2A 收尾：五区建筑 tile、夜间对比、救护/巴士定点。
- M03 重做 6 阶段、检查点、revision 迁移；冒烟 47→55。

## v0.1.2 — 2026-12-18

- V111-01~09：存档摘要 i18n、损坏槽四态、任务中被捕、被捕提示、任意 UI F11、欢迎提示一次、失败指引持久化、世界标签 i18n。
- 美术 Phase 2A：屋顶/立面、救护/巴士进交通、90° 吸附、夜间阴影。
- M02 重做 5 阶段；冒烟 37→47。

## v0.1.1 — 2026-12-18

- BS-01~07：长按 E 抢劫、运行时 i18n、存档 v2、载具存读档、检查点重试、被捕流程、模态 UI 冻结世界。
- 美术 Phase 1 接入；M01/S01/S02/R02 样板；武器扩充；冒烟 47。

## v0.1.0 — 2026-12-18

- 首个可玩构建：城市/道路/分块、步行/驾驶/抢车、枪战/通缉、金钱/生命/护甲/弹药、商店/安全屋/存档、M01~M05 与支线/随机事件、NPC/交通、昼夜/天气、HUD/小地图/菜单、中英双语、程序音效与 3 首音乐。
