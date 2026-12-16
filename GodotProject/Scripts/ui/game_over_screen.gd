class_name GameOverScreen
extends Control
## Final ranking screen.

signal play_again_pressed
signal main_menu_pressed

var _panel: PanelContainer
var _center: CenterContainer
var _winner: Label
var _title: Label
var _rows: VBoxContainer
var _buttons_row: HBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func show_result(state: Dictionary, session = null) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	visible = true
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.08, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	_center = CenterContainer.new()
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = "ModalPanel"
	_panel.custom_minimum_size = Vector2(660, 0)
	_center.add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	_panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)
	_title = Label.new()
	_title.theme_type_variation = "H2Label"
	_title.text = L.t("gameover.title")
	col.add_child(_title)
	_winner = Label.new()
	_winner.theme_type_variation = "GoldLabel"
	_winner.add_theme_font_size_override("font_size", 30)
	col.add_child(_winner)
	col.add_child(HSeparator.new())
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 4)
	col.add_child(_rows)
	_buttons_row = HBoxContainer.new()
	_buttons_row.add_theme_constant_override("separation", 10)
	col.add_child(_buttons_row)
	var again := Button.new()
	again.text = L.t("gameover.play_again")
	again.theme_type_variation = "PrimaryButton"
	again.custom_minimum_size = Vector2(180, 50)
	again.pressed.connect(func() -> void: play_again_pressed.emit())
	_buttons_row.add_child(again)
	var menu := Button.new()
	menu.text = L.t("gameover.main_menu")
	menu.theme_type_variation = "SecondaryButton"
	menu.custom_minimum_size = Vector2(180, 50)
	menu.pressed.connect(func() -> void: main_menu_pressed.emit())
	_buttons_row.add_child(menu)
	_fill(state, session)

func _fill(state: Dictionary, session) -> void:
	var players: Array = state.get("players", [])
	var winner_id := int(state.get("winner_id", -1))
	if winner_id >= 0 and winner_id < players.size():
		_winner.text = L.t("gameover.winner", {"name": _player_name(players[winner_id])})
	else:
		_winner.text = ""
	var rankings: Array = state.get("rankings", [])
	if rankings.is_empty():
		for i in players.size():
			rankings.append(i)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	for pair in [["gameover.rank", 60], ["", 160], ["gameover.net_worth", 120], ["gameover.cash", 110], ["gameover.properties", 90]]:
		var l := Label.new()
		l.text = L.t(pair[0]) if str(pair[0]) != "" else ""
		l.custom_minimum_size = Vector2(pair[1], 0)
		l.theme_type_variation = "SmallLabel"
		header.add_child(l)
	_rows.add_child(header)
	for rank in rankings.size():
		var pid := int(rankings[rank])
		if pid < 0 or pid >= players.size():
			continue
		var p: Dictionary = players[pid]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var net := 0
		if session != null and session.has_method("get_net_worth"):
			net = int(session.get_net_worth(pid))
		var prop_count := 0
		var props: Dictionary = state.get("properties", {})
		for k in props.keys():
			if int(props[k].get("owner_id", -1)) == pid:
				prop_count += 1
		# Rank medal chip, name, then money columns (net worth leads).
		var medal_colors := [UiTheme.BRASS, UiTheme.SLATE_SOFT, Color("#A9714B"), Color("#8A97A5")]
		var medal := PanelContainer.new()
		var mc: Color = medal_colors[rank] if rank < medal_colors.size() else Color("#8A97A5")
		medal.add_theme_stylebox_override("panel", UiTheme.flat(mc, 8, Color.TRANSPARENT, 0, 0))
		medal.custom_minimum_size = Vector2(40, 30)
		var ml := Label.new()
		ml.text = str(rank + 1)
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ml.add_theme_color_override("font_color", Color.WHITE)
		medal.add_child(ml)
		row.add_child(medal)
		var name_l := Label.new()
		name_l.text = _player_name(p)
		name_l.custom_minimum_size = Vector2(190, 0)
		if rank == 0:
			name_l.add_theme_color_override("font_color", Color("#8A6512"))
		row.add_child(name_l)
		var net_l := Label.new()
		net_l.text = "$%d" % net
		net_l.custom_minimum_size = Vector2(130, 0)
		net_l.theme_type_variation = "MoneyLabel"
		row.add_child(net_l)
		var cash_l := Label.new()
		cash_l.text = "$%d" % int(p.get("cash", 0))
		cash_l.custom_minimum_size = Vector2(110, 0)
		row.add_child(cash_l)
		var prop_l := Label.new()
		prop_l.text = str(prop_count)
		prop_l.custom_minimum_size = Vector2(90, 0)
		row.add_child(prop_l)
		_rows.add_child(row)

func _player_name(p: Dictionary) -> String:
	var nk := str(p.get("name_key", ""))
	if nk != "" and L.has_key(nk):
		return L.t(nk)
	return L.t("character.%s.name" % str(p.get("character_id", "agent")))

func close() -> void:
	visible = false
