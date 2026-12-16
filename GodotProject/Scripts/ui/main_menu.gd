class_name MainMenu
extends Control
## Title screen laid over the slowly orbiting 3D toy city.

signal new_game_pressed
signal continue_pressed
signal load_pressed
signal settings_pressed
signal quit_pressed

var _buttons: Dictionary = {}
var _continue_btn: Button
var _title: Label
var _subtitle: Label
var _badges: Label
var _footer: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()

func _build() -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "DarkPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_right = 520
	panel.offset_top = 36
	panel.offset_bottom = -36
	panel.offset_left = 36
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 26)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	_title.add_theme_font_size_override("font_size", 54)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_title)
	var rule := ColorRect.new()
	rule.color = UiTheme.BRASS
	rule.custom_minimum_size = Vector2(56, 4)
	col.add_child(rule)
	_subtitle = Label.new()
	_subtitle.theme_type_variation = "MutedLightLabel"
	_subtitle.add_theme_font_size_override("font_size", 16)
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_subtitle)
	_badges = Label.new()
	_badges.theme_type_variation = "GoldLightLabel"
	_badges.add_theme_font_size_override("font_size", 14)
	col.add_child(_badges)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	col.add_child(spacer)
	_add_button(col, "new", "menu.new_game", "PrimaryButton", func() -> void: new_game_pressed.emit())
	_continue_btn = _add_button(col, "continue", "menu.continue", "", func() -> void: continue_pressed.emit())
	_add_button(col, "load", "menu.load", "", func() -> void: load_pressed.emit())
	_add_button(col, "settings", "menu.settings", "", func() -> void: settings_pressed.emit())
	_add_button(col, "quit", "menu.quit", "DangerButton", func() -> void: quit_pressed.emit())
	var spacer2 := Control.new()
	spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer2)
	_footer = Label.new()
	_footer.theme_type_variation = "MutedLightLabel"
	col.add_child(_footer)
	_retranslate()

func _add_button(parent: Node, id: String, key: String, variation: String, cb: Callable) -> Button:
	var b := Button.new()
	b.theme_type_variation = variation if variation != "" else "GhostButton"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 54)
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(cb)
	parent.add_child(b)
	_buttons[id] = {"button": b, "key": key}
	return b

func _retranslate() -> void:
	if _title == null:
		return
	_title.text = L.t("ui.app_title")
	_subtitle.text = L.t("menu.subtitle")
	if _badges != null:
		_badges.text = L.t("menu.badges")
	for id in _buttons.keys():
		_buttons[id]["button"].text = L.t(_buttons[id]["key"])
	_footer.text = "v0.1.0  •  Godot 4.7  •  " + L.t("ui.app_subtitle")

func retranslate() -> void:
	_retranslate()

func set_continue_enabled(enabled: bool) -> void:
	if _continue_btn != null:
		_continue_btn.disabled = not enabled
