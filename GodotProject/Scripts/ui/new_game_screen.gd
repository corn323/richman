class_name NewGameScreen
extends Control
## New game setup: player count, character browser (24), difficulty, seed.

signal back_pressed
signal start_pressed(config: Dictionary)
signal character_preview(character_id: String)

var _characters: Dictionary = {}
var _ordered_ids: Array = []
var _data = null
var _selected_character := "agent"
var _cards: Dictionary = {}
var _group: ButtonGroup
var _player_count_opt: OptionButton
var _difficulty_opt: OptionButton
var _seed_edit: LineEdit
var _seed_random: CheckBox
var _ai_label: Label
var _title: Label
var _start_btn: Button
var _back_btn: Button
var _grid: GridContainer
var _char_title: Label
var _char_hint: Label
var _char_scroll: ScrollContainer
var _model_note: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func setup(characters: Dictionary, ordered_ids: Array, data = null) -> void:
	_characters = characters
	_ordered_ids = ordered_ids
	_data = data
	if _ordered_ids.is_empty():
		_ordered_ids = characters.keys()
	if not _ordered_ids.is_empty():
		_selected_character = str(_ordered_ids[0])
	_build()

func _build() -> void:
	var prev_count := 2
	var prev_diff := 1
	var prev_seed := ""
	var prev_random := true
	if _player_count_opt != null:
		prev_count = int(_player_count_opt.get_item_id(_player_count_opt.selected))
		prev_diff = _difficulty_opt.selected
		prev_seed = _seed_edit.text
		prev_random = _seed_random.button_pressed
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_cards.clear()
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.07, 0.1, 0.72)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 48)
	outer.add_theme_constant_override("margin_right", 48)
	outer.add_theme_constant_override("margin_top", 32)
	outer.add_theme_constant_override("margin_bottom", 32)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(outer)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "DarkPanel"
	outer.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	_title.add_theme_font_size_override("font_size", 36)
	_title.text = L.t("newgame.title")
	root.add_child(_title)
	var rule := ColorRect.new()
	rule.color = UiTheme.BRASS
	rule.custom_minimum_size = Vector2(52, 4)
	root.add_child(rule)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	# ---- left column: settings
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(330, 0)
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	left.add_child(_section_label("newgame.players"))
	_player_count_opt = OptionButton.new()
	for n in [2, 3, 4]:
		_player_count_opt.add_item(L.t("newgame.player_count", {"count": n}), n)
	_player_count_opt.item_selected.connect(func(_i: int) -> void: _refresh_ai_roster())
	left.add_child(_player_count_opt)
	left.add_child(_section_label("newgame.difficulty"))
	_difficulty_opt = OptionButton.new()
	var difficulties := ["easy", "normal", "hard"]
	for i in difficulties.size():
		_difficulty_opt.add_item(L.t("difficulty.%s" % difficulties[i]), i)
	_difficulty_opt.selected = 1
	left.add_child(_difficulty_opt)
	left.add_child(_section_label("newgame.ai_roster"))
	_ai_label = Label.new()
	_ai_label.theme_type_variation = "MutedLightLabel"
	_ai_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_ai_label)
	left.add_child(_section_label("newgame.seed"))
	var seed_row := HBoxContainer.new()
	_seed_edit = LineEdit.new()
	_seed_edit.placeholder_text = "12345"
	_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_edit.editable = false
	seed_row.add_child(_seed_edit)
	_seed_random = CheckBox.new()
	_seed_random.text = L.t("newgame.seed_random")
	_seed_random.button_pressed = true
	_seed_random.toggled.connect(func(on: bool) -> void: _seed_edit.editable = not on)
	seed_row.add_child(_seed_random)
	left.add_child(seed_row)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	_back_btn = Button.new()
	_back_btn.text = L.t("ui.back")
	_back_btn.theme_type_variation = "GhostButton"
	_back_btn.pressed.connect(func() -> void: back_pressed.emit())
	buttons.add_child(_back_btn)
	_start_btn = Button.new()
	_start_btn.text = L.t("newgame.start")
	_start_btn.theme_type_variation = "PrimaryButton"
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.pressed.connect(_on_start)
	buttons.add_child(_start_btn)
	left.add_child(buttons)
	# ---- right column: character browser
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	_char_title = Label.new()
	_char_title.theme_type_variation = "LightLabel"
	_char_title.text = L.t("newgame.character")
	right.add_child(_char_title)
	_char_hint = Label.new()
	_char_hint.theme_type_variation = "MutedLightLabel"
	_char_hint.text = L.t("newgame.character_hint")
	right.add_child(_char_hint)
	_char_scroll = ScrollContainer.new()
	_char_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_char_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_char_scroll)
	_grid = GridContainer.new()
	var vw := get_viewport_rect().size.x
	_grid.columns = 4 if vw >= 1500.0 else (3 if vw >= 1050.0 else 2)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_char_scroll.add_child(_grid)
	_model_note = Label.new()
	_model_note.theme_type_variation = "MutedLightLabel"
	_model_note.text = L.t("newgame.model_note")
	right.add_child(_model_note)
	_group = ButtonGroup.new()
	for cid in _ordered_ids:
		_add_character_card(str(cid))
	_player_count_opt.select(_player_count_opt.get_item_index(prev_count))
	_difficulty_opt.selected = prev_diff
	_seed_edit.text = prev_seed
	_seed_random.button_pressed = prev_random
	_seed_edit.editable = not prev_random
	_refresh_ai_roster()
	character_preview.emit(_selected_character)

func _section_label(key: String) -> Label:
	var l := Label.new()
	l.theme_type_variation = "MutedLightLabel"
	l.text = L.t(key)
	return l

func _add_character_card(cid: String) -> void:
	var def: Dictionary = _characters.get(cid, {})
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = _group
	b.button_pressed = cid == _selected_character
	b.custom_minimum_size = Vector2(196, 112)
	b.clip_contents = true
	b.pressed.connect(func() -> void:
		_selected_character = cid
		character_preview.emit(cid))
	_grid.add_child(b)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 8
	vb.offset_top = 4
	vb.offset_right = -8
	vb.offset_bottom = -4
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 0)
	b.add_child(vb)
	var stripe := ColorRect.new()
	stripe.color = Color(str(def.get("color", "#C9962E")))
	stripe.custom_minimum_size = Vector2(0, 5)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(stripe)
	var name_l := Label.new()
	name_l.text = L.t("character.%s.name" % cid)
	name_l.add_theme_font_size_override("font_size", 17)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_l)
	var cat := Label.new()
	cat.text = L.t("character.%s.category" % cid)
	cat.add_theme_font_size_override("font_size", 11)
	cat.modulate = Color("#8a6f4a")
	cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(cat)
	var title := Label.new()
	title.text = L.t("character.%s.title" % cid)
	title.add_theme_font_size_override("font_size", 12)
	title.modulate = Color("#4b5a68")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(title)
	var passive := Label.new()
	passive.text = L.t("newgame.passive") + ": " + L.t("skill.%s.passive.name" % cid)
	passive.add_theme_font_size_override("font_size", 11)
	passive.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(passive)
	var active := Label.new()
	active.text = L.t("newgame.active") + ": " + L.t("skill.%s.active.name" % cid)
	active.add_theme_font_size_override("font_size", 11)
	active.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(active)
	_cards[cid] = b

func _player_count() -> int:
	return int(_player_count_opt.get_item_id(_player_count_opt.selected))

func _difficulty() -> String:
	return ["easy", "normal", "hard"][_difficulty_opt.selected]

func _ai_ids() -> Array:
	var out: Array = []
	for cid in _ordered_ids:
		if str(cid) == _selected_character:
			continue
		out.append(str(cid))
		if out.size() >= _player_count() - 1:
			break
	return out

func _refresh_ai_roster() -> void:
	if _ai_label == null:
		return
	var names: Array[String] = []
	for cid in _ai_ids():
		names.append(L.t("character.%s.name" % cid))
	_ai_label.text = "、".join(names) if L.language == "zh_TW" else ", ".join(names)

func _on_start() -> void:
	var config := {
		"player_count": _player_count(),
		"human_index": 0,
		"character_ids": [_selected_character] + _ai_ids(),
		"difficulty": _difficulty(),
	}
	if not _seed_random.button_pressed and _seed_edit.text.is_valid_int():
		config["seed"] = int(_seed_edit.text)
	start_pressed.emit(config)

func selected_character() -> String:
	return _selected_character

func retranslate() -> void:
	_build()
