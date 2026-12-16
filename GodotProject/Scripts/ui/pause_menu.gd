class_name PauseMenu
extends Control
## Pause overlay with save / load / settings / main-menu shortcuts.

signal resume_pressed
signal save_pressed
signal load_pressed
signal settings_pressed
signal main_menu_pressed

var _buttons: Dictionary = {}
var _title: Label
var _panel: PanelContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build()

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.08, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = "CardPanel"
	_panel.custom_minimum_size = Vector2(380, 0)
	center.add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	_panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)
	_title = Label.new()
	_title.theme_type_variation = "H2Label"
	col.add_child(_title)
	_add(col, "resume", "pause.resume", "PrimaryButton", func() -> void: resume_pressed.emit())
	_add(col, "save", "pause.save", "", func() -> void: save_pressed.emit())
	_add(col, "load", "pause.load", "", func() -> void: load_pressed.emit())
	_add(col, "settings", "pause.settings", "", func() -> void: settings_pressed.emit())
	_add(col, "main_menu", "pause.main_menu", "DangerButton", func() -> void: main_menu_pressed.emit())
	retranslate()

func _add(parent: Node, id: String, key: String, variation: String, cb: Callable) -> void:
	var b := Button.new()
	b.theme_type_variation = variation if variation != "" else "GhostButton"
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(cb)
	parent.add_child(b)
	_buttons[id] = {"button": b, "key": key}

func retranslate() -> void:
	if _title == null:
		return
	_title.text = L.t("pause.title")
	for id in _buttons.keys():
		_buttons[id]["button"].text = L.t(_buttons[id]["key"])

func open() -> void:
	visible = true
	retranslate()

func close() -> void:
	visible = false
