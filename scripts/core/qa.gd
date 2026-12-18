extends Node
## 测试隔离环境（QA-1401）：QA 根 / run_id / 测试槽命名空间 / 正式包门禁 / 日志与截图目录。
## 正式模式不创建任何目录，路径与 v0.1.4 完全一致。

const TEST_ARGS := ["--smoke", "--qa-input"]
const MAX_KEPT_RUNS := 5

## 是否请求了测试参数，以及是否允许测试模式。
var requested_arg := ""
var test_mode := false
## 正式包误带测试参数：拒绝执行且不写任何文件。
var blocked := false
var run_id := ""
var root_abs := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args: Array = OS.get_cmdline_args()
	for a in OS.get_cmdline_user_args():
		args.append(a)
	for a in TEST_ARGS:
		if a in args:
			requested_arg = a
	if requested_arg == "":
		return
	if not _test_allowed():
		blocked = true
		print("[QA] test mode disabled in release (arg=%s)" % requested_arg)
		return
	test_mode = true
	_init_root()
	print("[QA] arg=%s root=%s run_id=%s tier=%s" % [requested_arg, root_abs, run_id, tier_name()])
	var manifest := root_abs.path_join("sentinel_manifest.json")
	if FileAccess.file_exists(manifest):
		print("[QA] sentinel manifest=", manifest)
	var sentinel := OS.get_environment("BLACKTIDE_QA_SENTINEL_NOTE")
	if sentinel != "":
		print("[QA] sentinel note=", sentinel)


## 正式包（release 且无 qa feature）禁止测试参数；开发/QA 包允许。
func _test_allowed() -> bool:
	return OS.is_debug_build() or OS.has_feature("qa") or OS.has_feature("editor")


func _init_root() -> void:
	var env_root := OS.get_environment("BLACKTIDE_QA_ROOT")
	if env_root != "":
		root_abs = env_root
		if not root_abs.is_absolute_path():
			var cwd := OS.get_environment("PWD")
			root_abs = cwd.path_join(root_abs) if cwd != "" else root_abs
		run_id = OS.get_environment("BLACKTIDE_RUN_ID")
		if run_id == "":
			run_id = _make_id()
	else:
		root_abs = _unique_run_dir()
		run_id = root_abs.get_file()
	DirAccess.make_dir_recursive_absolute(root_abs)
	for sub in ["save", "logs", "shots", "qa-input"]:
		DirAccess.make_dir_recursive_absolute(root_abs.path_join(sub))
	if env_root == "":
		_cleanup_old_runs()


func _make_id() -> String:
	var dt := Time.get_datetime_string_from_system()
	var date := dt.substr(0, 10).replace("-", "")
	var tm := dt.substr(11, 8).replace(":", "")
	return "%s-%s-%d" % [date, tm, OS.get_process_id()]


func _unique_run_dir() -> String:
	var base := ProjectSettings.globalize_path("user://qa_runs")
	var id := _make_id()
	var candidate := base.path_join(id)
	var n := 2
	while DirAccess.dir_exists_absolute(candidate):
		candidate = base.path_join("%s-%d" % [id, n])
		n += 1
	return candidate


## 保留最近 5 次运行，旧目录由 wrapper/构建侧清理；运行中不清理当前运行。
func _cleanup_old_runs() -> void:
	var base := ProjectSettings.globalize_path("user://qa_runs")
	var d := DirAccess.open(base)
	if d == null:
		return
	var runs: Array = []
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if not n.begins_with(".") and d.current_is_dir():
			runs.append(n)
		n = d.get_next()
	d.list_dir_end()
	runs.sort()
	if runs.size() <= MAX_KEPT_RUNS:
		return
	var cur := root_abs.get_file()
	for i in runs.size() - MAX_KEPT_RUNS:
		if str(runs[i]) == cur:
			continue
		_remove_dir(base.path_join(str(runs[i])))
		print("[QA] cleanup old run=", runs[i])


func _remove_dir(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		var full := path.path_join(n)
		if d.current_is_dir():
			_remove_dir(full)
		else:
			DirAccess.remove_absolute(full)
		n = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)


# ------------------------------------------------------------------ 路径
func save_path(slot: int) -> String:
	if test_mode:
		return root_abs.path_join("save").path_join("qa_save_%d.json" % slot)
	return "user://save_%d.json" % slot


func settings_path() -> String:
	if test_mode:
		return root_abs.path_join("settings.json")
	return "user://settings.json"


func logs_dir() -> String:
	return root_abs.path_join("logs") if test_mode else ProjectSettings.globalize_path("user://qa_logs")


func shots_dir(sub: String = "") -> String:
	var base := root_abs.path_join("shots") if test_mode else ProjectSettings.globalize_path("user://qa_shots")
	return base.path_join(sub) if sub != "" else base


func qa_input_dir() -> String:
	return root_abs.path_join("qa-input") if test_mode else ProjectSettings.globalize_path("user://qa_input")


## 两次 QA 输入运行日志不互相覆盖：run-1.log / run-2.log …
func qa_input_log_path() -> String:
	var dir := qa_input_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	for i in range(1, 100):
		var p := dir.path_join("run-%d.log" % i)
		if not FileAccess.file_exists(p):
			return p
	return dir.path_join("run-100.log")


func smoke_log_name() -> String:
	return "smoke-%s.log" % tier_name()


func tier_name() -> String:
	var forced := OS.get_environment("SMOKE_SIZE")
	if forced == "":
		return "1080p"
	match forced:
		"1280x720": return "720p"
		"1920x1080": return "1080p"
		"2560x1440": return "1440p"
	return forced.replace("x", "_")


## 冒烟内部结构化日志（stdout 之外留一份在 QA_ROOT/logs）。
func append_log(name: String, line: String) -> void:
	if not test_mode:
		return
	var path := logs_dir().path_join(name)
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(line)
	f.close()


## 正式包门禁判定（纯函数，供冒烟模拟与真实包验证共用）。
func gate_exit_code(args: Array, is_release: bool, has_qa_feature: bool) -> int:
	var wants := "--smoke" in args or "--qa-input" in args
	if wants and is_release and not has_qa_feature:
		return 2
	return 0
