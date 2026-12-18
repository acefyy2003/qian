class_name SaveSlotsPanel
extends PanelContainer
## 存档槽面板：自动存档 + 3 个手动槽；四态（空/正常/可恢复/损坏）+ 读取/保存/恢复/删除二次确认。

signal slot_selected(slot: int, mode: String)
signal closed

const MODE_RECOVER := "recover"

var mode := "load"
var _list: VBoxContainer
var _title: Label
var _hint: Label
var _confirm_slot := -1
var _confirm_delete := -1


func _ready() -> void:
	custom_minimum_size = Vector2(760, 640)
	# 不透明深底，避免主菜单 LOGO 穿透槽位文字（QA-1206）。
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.085, 0.96)
	sb.border_color = Color(0.32, 0.36, 0.44, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 34)
	_title.add_theme_color_override("font_color", Cfg.ACCENT)
	v.add_child(_title)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Cfg.TEXT_DIM)
	v.add_child(_hint)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(720, 480)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(700, 0)
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	var close := Button.new()
	Loc.bind(close, "menu.close")
	close.pressed.connect(func() -> void: closed.emit())
	v.add_child(close)
	visible = false
	Loc.language_changed.connect(func(_l: String) -> void:
		if visible:
			rebuild())


func open(m: String) -> void:
	mode = m
	_confirm_slot = -1
	_confirm_delete = -1
	visible = true
	rebuild()


## 供冒烟断言：面板底不透明度。
func panel_alpha() -> float:
	var sb := get_theme_stylebox("panel")
	if sb is StyleBoxFlat:
		return (sb as StyleBoxFlat).bg_color.a
	return 1.0


## Esc：先取消二次确认；未消费时由上层关闭槽位面板。
func handle_esc() -> bool:
	if _confirm_slot != -1 or _confirm_delete != -1:
		_confirm_slot = -1
		_confirm_delete = -1
		rebuild()
		return true
	return false


func rebuild() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()
	_title.text = Loc.t("menu.load" if mode == "load" else "menu.save")
	_hint.text = Loc.t("menu.slot_hint")
	var slots: Array = [0, 1, 2, 3] if mode == "load" else [1, 2, 3]
	for slot in slots:
		_list.add_child(_card(int(slot)))


func _card(slot: int) -> PanelContainer:
	var card := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	var name_lbl := Label.new()
	name_lbl.text = Loc.slot_name(slot)
	name_lbl.add_theme_font_size_override("font_size", 22)
	name_lbl.add_theme_color_override("font_color", Cfg.ACCENT)
	name_lbl.custom_minimum_size = Vector2(220, 0)
	head.add_child(name_lbl)

	var probe := Game.save_probe(slot)
	var state := str(probe.get("state", "missing"))
	var info: Dictionary = probe.get("info", {})
	var status := Label.new()
	status.add_theme_font_size_override("font_size", 16)
	match state:
		"missing":
			status.text = Loc.t("save.empty")
			status.add_theme_color_override("font_color", Cfg.TEXT_DIM)
		"valid":
			status.text = Loc.t("save.slot_auto") if slot == 0 else ""
			status.add_theme_color_override("font_color", Cfg.TEXT_DIM)
		"recovered":
			status.text = Loc.t("save.corrupt_recoverable")
			status.add_theme_color_override("font_color", Cfg.ACCENT)
		_:
			status.text = Loc.t("save.corrupt_unrecoverable")
			status.add_theme_color_override("font_color", Cfg.RED)
	head.add_child(status)

	var detail := ""
	if state in ["valid", "recovered"]:
		detail = _detail(info)
	var body := Label.new()
	if state == "corrupt":
		body.text = Loc.t("save.corrupt_hint")
	elif detail != "":
		body.text = detail
	else:
		body.text = Loc.t("save.empty")
	body.add_theme_font_size_override("font_size", 17)
	body.add_theme_color_override("font_color", Cfg.TEXT if detail != "" else Cfg.TEXT_DIM)
	v.add_child(body)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var action := Button.new()
	var disabled := false
	if state == "recovered":
		action.text = Loc.t("save.recover")
	elif state == "corrupt":
		action.text = Loc.t("save.readonly")
		disabled = true
	elif state == "missing":
		action.text = Loc.t("menu.save") if mode == "save" else Loc.t("menu.load")
		if mode == "load":
			disabled = true
	elif mode == "save" and slot == 0:
		action.text = Loc.t("save.readonly")
		disabled = true
	elif mode == "save" and _confirm_slot == slot:
		action.text = Loc.t("save.confirm")
	elif mode == "save":
		action.text = Loc.t("save.overwrite_title")
	else:
		action.text = Loc.t("menu.load")
	action.disabled = disabled
	action.set_meta("qa_id", "slot.%d.action" % slot)
	action.pressed.connect(func() -> void:
		if state == "recovered":
			slot_selected.emit(slot, MODE_RECOVER)
			return
		if mode == "save" and state in ["valid", "recovered"] and _confirm_slot != slot:
			_confirm_slot = slot
			rebuild()
			return
		slot_selected.emit(slot, mode))
	row.add_child(action)

	if mode == "load" and slot > 0 and state != "missing":
		var del := Button.new()
		del.text = Loc.t("save.delete") if _confirm_delete != slot else Loc.t("save.delete_confirm")
		del.set_meta("qa_id", "slot.%d.delete" % slot)
		del.pressed.connect(func() -> void:
			if _confirm_delete != slot:
				_confirm_delete = slot
				rebuild()
				return
			Game.delete_save(slot)
			Game.say(Loc.t("save.deleted"), Cfg.TEXT_DIM)
			_confirm_delete = -1
			rebuild())
		row.add_child(del)
	return card


func _detail(info: Dictionary) -> String:
	var meta: Dictionary = info.get("meta", {})
	var payload: Dictionary = info.get("payload", {})
	var summary: Dictionary = meta.get("summary", {})
	var title := Loc.save_mission_title(meta)
	var money := int(payload.get("money", summary.get("money", 0)))
	var mins := int(meta.get("playtime_seconds", 0)) / 60
	var when := Loc.format_datetime(str(meta.get("updated_at", "")))
	return "%s · $%s · %02d:%02d · %s" % [title, Loc.thousands(money), mins / 60, mins % 60, when]
