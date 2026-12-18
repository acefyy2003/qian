extends Node2D
## 入口：主菜单 ↔ 游戏世界切换。

var menu: MainMenu
var game: Node2D


func _ready() -> void:
	randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS
	# 正式包门禁（QA-1401）：拒绝测试参数，零写入，退出码 2。
	if Qa.blocked:
		print("[QA] release build refuses test arguments")
		get_tree().quit(2)
		return
	var args := OS.get_cmdline_args()
	if "--smoke" in args or "--smoke" in OS.get_cmdline_user_args():
		show_menu()
		var runner := preload("res://scripts/test/smoke_runner.gd").new()
		runner.name = "SmokeRunner"
		add_child(runner)
		await get_tree().process_frame
		runner.run()
		return
	if "--qa-input" in args or "--qa-input" in OS.get_cmdline_user_args():
		show_menu()
		var ap := preload("res://scripts/test/qa_autopilot.gd").new()
		ap.name = "QaAutopilot"
		add_child(ap)
		await get_tree().process_frame
		ap.attach(self)
		ap.run_all()
		return
	if "--autostart" in args or "--autostart" in OS.get_cmdline_user_args():
		_start_new()
		return
	show_menu()


func show_menu() -> void:
	get_tree().paused = false
	if is_instance_valid(game):
		game.queue_free()
		game = null
	if is_instance_valid(menu):
		menu.queue_free()
		menu = null
	menu = MainMenu.new()
	menu.name = "MainMenu"
	add_child(menu)
	menu.start_new.connect(_start_new)
	menu.continue_game.connect(_continue_game)
	menu.load_slot_requested.connect(_load_slot)
	menu.quit_game.connect(func() -> void: get_tree().quit())
	Audio.stop_ambient()
	Audio.music("menu", 1.0)


func _start_new() -> void:
	Game.session_source = "new_game"
	Game.new_game_start()
	Game.time_of_day = 19.5
	Game.weather = "clear"
	Game.player_pos = Game.DEFAULT_START_POS
	Game.safehouse = "poi.safehouse_start"
	_launch_game()


func _continue_game() -> void:
	var slot := Game.latest_save_slot()
	if slot < 0:
		return
	if not Game.load_game(slot):
		return
	Game.session_source = "load"
	_launch_game()


func _load_slot(slot: int) -> void:
	if not Game.load_game(slot):
		return
	Game.session_source = "load"
	_launch_game()


func _launch_game() -> void:
	if is_instance_valid(menu):
		menu.queue_free()
		menu = null
	Audio.stop_music(0.4)
	get_tree().paused = false
	Game.loading = true
	var scene: PackedScene = load("res://scenes/game.tscn")
	game = scene.instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	game.exit_to_menu.connect(_back_to_menu)
	game.reload_requested.connect(_reload_game)


func _back_to_menu() -> void:
	get_tree().paused = false
	if is_instance_valid(game):
		game.queue_free()
		game = null
	show_menu()


func _reload_game() -> void:
	Game.session_source = "reload"
	get_tree().paused = false
	if is_instance_valid(game):
		game.queue_free()
		game = null
	_launch_game()


## F11 全屏：放在常驻入口节点，任意 UI/暂停下都可用。
## Esc 唯一入口：入口节点始终 PROCESS_MODE_ALWAYS，暂停时也能收到，再转发给世界/菜单。
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		Cfg.set_setting("fullscreen", not bool(Cfg.settings.get("fullscreen", false)))
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		if is_instance_valid(game):
			game.handle_esc()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(menu):
			menu.handle_esc()
			get_viewport().set_input_as_handled()
