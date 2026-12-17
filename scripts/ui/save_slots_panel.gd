class_name SaveSlotsPanel
extends PanelContainer
## 存档槽面板：自动存档 + 3 个手动槽；读取/保存两种模式，覆盖二次确认。

signal slot_selected(slot: int, mode: String)
signal closed

var mode := "load"
var _list: VBoxContainer
var _title: Label
var _hint: Label
var _confirm_slot := -1
var _confirm_delete := -1


func _ready() -> void:
	custom_minimum_size = Vector2(760, 640)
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


func open(m: String) -> void:
	mode = m
	_confirm_slot = -1
	_confirm_delete = -1
	visible = true
	rebuild()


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
	var info := Game.save_info(slot)
	var corrupt := Game.is_corrupt(slot)
	var status := Label.new()
	status.add_theme_font_size_override("font_size", 16)
	if not Game.has_save(slot):
		status.text = Loc.t("save.empty")
		status.add_theme_color_override("font_color", Cfg.TEXT_DIM)
	elif corrupt:
		status.text = Loc.t("save.corrupt")
		status.add_theme_color_override("font_color", Cfg.RED)
	else:
		status.text = Loc.t("save.slot_auto") if slot == 0 else ""
		status.add_theme_color_override("font_color", Cfg.TEXT_DIM)
	head.add_child(status)

	var meta: Dictionary = info.get("meta", {})
	var payload: Dictionary = info.get("payload", {})
	var summary: Dictionary = meta.get("summary", {})
	var detail := ""
	if not info.is_empty():
		var title := str(summary.get("mission_title", ""))
		if title == "":
			title = Loc.t("menu.free_mode")
		var money := int(payload.get("money", summary.get("money", 0)))
		var mins := int(meta.get("playtime_seconds", 0)) / 60
		var when := Loc.format_datetime(str(meta.get("updated_at", "")))
		detail = "%s · $%s · %02d:%02d · %s" % [title, Loc.thousands(money), mins / 60, mins % 60, when]
	var body := Label.new()
	body.text = detail if detail != "" else Loc.t("save.empty")
	body.add_theme_font_size_override("font_size", 17)
	body.add_theme_color_override("font_color", Cfg.TEXT)
	v.add_child(body)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var action := Button.new()
	action.text = Loc.t("menu.load" if mode == "load" else "menu.save")
	var disabled := false
	if corrupt:
		action.text = Loc.t("save.recovered")
	elif mode == "save" and slot == 0:
		disabled = true
		action.text = Loc.t("save.readonly")
	elif mode == "load" and not Game.has_save(slot):
		disabled = true
	if mode == "save" and Game.has_save(slot) and _confirm_slot == slot:
		action.text = Loc.t("save.confirm")
	elif mode == "save" and Game.has_save(slot):
		action.text = Loc.t("save.overwrite_title")
	action.disabled = disabled
	action.pressed.connect(func() -> void:
		if mode == "save" and Game.has_save(slot) and _confirm_slot != slot:
			_confirm_slot = slot
			rebuild()
			return
		slot_selected.emit(slot, mode))
	row.add_child(action)
	if mode == "load" and slot > 0 and Game.has_save(slot):
		var del := Button.new()
		del.text = Loc.t("save.delete") if _confirm_delete != slot else Loc.t("save.delete_confirm")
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
