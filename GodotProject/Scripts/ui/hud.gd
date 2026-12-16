class_name GameHud
extends Control
## In-game HUD: round/phase header, player cards, action bar, event log.

signal action_requested(action: String, command: Dictionary)
signal pause_requested

const MAX_LOG_LINES := 9

var session = null
var _state: Dictionary = {}
var _legal: Array = []
var _log_lines: Array[String] = []

var _round_label: Label
var _phase_label: Label
var _player_label: Label
var _turn_label: Label
var _dice_label: Label
var _hint_label: Label
var _animating := false
var _players_box: VBoxContainer
var _log_box: VBoxContainer
var _log_panel: PanelContainer
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _ai_label: Label
var _skip_label: Label
var _buttons: Dictionary = {}
var _action_bar: HBoxContainer
var _camera_hint: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()

func _build() -> void:
	# --- top bar
	var top := PanelContainer.new()
	top.theme_type_variation = "DarkPanel"
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 64
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(top)
	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_left", 18)
	top_margin.add_theme_constant_override("margin_right", 18)
	top_margin.add_theme_constant_override("margin_top", 6)
	top_margin.add_theme_constant_override("margin_bottom", 6)
	top.add_child(top_margin)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 22)
	top_margin.add_child(top_row)
	_round_label = _label("", "LightLabel")
	_round_label.add_theme_font_size_override("font_size", 22)
	top_row.add_child(_round_label)
	_turn_label = _label("", "MutedLightLabel")
	top_row.add_child(_turn_label)
	_dice_label = _label("", "LightLabel")
	top_row.add_child(_dice_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)
	_player_label = _label("", "LightLabel")
	_player_label.add_theme_font_size_override("font_size", 22)
	top_row.add_child(_player_label)
	_phase_label = _label("", "MutedLightLabel")
	top_row.add_child(_phase_label)

	# --- player cards (left column)
	var left := VBoxContainer.new()
	left.name = "PlayerCards"
	left.position = Vector2(16, 80)
	left.custom_minimum_size = Vector2(320, 0)
	left.add_theme_constant_override("separation", 8)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)
	_players_box = left

	# --- event log (right)
	var log_panel := PanelContainer.new()
	log_panel.theme_type_variation = "DarkPanel"
	log_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	log_panel.offset_left = -396
	log_panel.offset_top = 80
	log_panel.offset_right = -16
	log_panel.offset_bottom = 330
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.visible = false
	_log_panel = log_panel
	add_child(log_panel)
	var log_margin := MarginContainer.new()
	log_margin.add_theme_constant_override("margin_left", 10)
	log_margin.add_theme_constant_override("margin_right", 10)
	log_margin.add_theme_constant_override("margin_top", 6)
	log_margin.add_theme_constant_override("margin_bottom", 6)
	log_panel.add_child(log_margin)
	_log_box = VBoxContainer.new()
	_log_box.add_theme_constant_override("separation", 2)
	log_margin.add_child(_log_box)

	# --- current-turn hint (under the top bar, clear of the board centre)
	_hint_label = _label("", "LightLabel")
	_hint_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_hint_label.offset_left = -340
	_hint_label.offset_right = 340
	_hint_label.offset_top = 72
	_hint_label.offset_bottom = 100
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 20)
	add_child(_hint_label)

	# --- action bar (bottom, stretches with the window)
	var action_panel := PanelContainer.new()
	action_panel.theme_type_variation = "DarkPanel"
	action_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	action_panel.offset_top = -84
	action_panel.offset_bottom = -12
	action_panel.offset_left = 12
	action_panel.offset_right = -12
	action_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(action_panel)
	_action_bar = HBoxContainer.new()
	_action_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_action_bar.add_theme_constant_override("separation", 8)
	action_panel.add_child(_action_bar)
	_add_action("roll_dice", "hud.roll", "PrimaryButton")
	_add_action("end_turn", "hud.end_turn", "PrimaryButton")
	_add_action("assets", "hud.assets", "")
	_add_action("bank", "hud.bank", "GhostButton")
	_add_action("merchant", "hud.shop", "GhostButton")
	_add_action("trade", "hud.trade", "GhostButton")
	_add_action("skill", "hud.skill", "GhostButton")
	_add_action("item", "hud.item", "GhostButton")
	_add_action("property", "panel.property", "GhostButton")
	_add_action("pause", "hud.pause", "GhostButton")

	# --- camera hint / skip / ai / toast
	_camera_hint = _label("", "MutedLightLabel")
	_camera_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_camera_hint.offset_left = 16
	_camera_hint.offset_top = -112
	_camera_hint.offset_bottom = -88
	add_child(_camera_hint)
	_skip_label = _label("", "LightLabel")
	_skip_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_skip_label.offset_top = -128
	_skip_label.offset_bottom = -100
	_skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_label.visible = false
	add_child(_skip_label)
	_ai_label = _label("", "LightLabel")
	_ai_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_ai_label.offset_top = 84
	_ai_label.offset_bottom = 116
	_ai_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ai_label.visible = false
	add_child(_ai_label)
	_toast_panel = PanelContainer.new()
	_toast_panel.theme_type_variation = "ToastPanel"
	_toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_top = 130
	_toast_panel.offset_left = -260
	_toast_panel.offset_right = 260
	_toast_panel.offset_bottom = 180
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.modulate.a = 0.0
	add_child(_toast_panel)
	_toast_label = _label("", "LightLabel")
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_label)

func _label(text: String, variation := "") -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	return l

func _add_action(id: String, text_key: String, variation: String) -> void:
	var b := Button.new()
	b.text = L.t(text_key)
	b.theme_type_variation = variation
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(132, 44) if id in ["roll_dice", "end_turn"] else Vector2(96, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: action_requested.emit(id, _find_legal_for(id)))
	_action_bar.add_child(b)
	_buttons[id] = {"button": b, "key": text_key}

func _find_legal_for(action: String) -> Dictionary:
	var wanted := ""
	match action:
		"roll_dice": wanted = "roll_dice"
		"end_turn": wanted = "end_turn"
		"trade": wanted = "propose_trade"
		"merchant": wanted = "merchant_buy"
	for cmd in _legal:
		if str(cmd.get("type", "")) == wanted:
			return cmd
	return {}

# ------------------------------------------------------------------ update
func setup(session_ref) -> void:
	session = session_ref

func refresh(state: Dictionary, legal: Array) -> void:
	_state = state
	_legal = legal
	if _round_label == null:
		return
	_round_label.text = L.t("hud.round", {"round": int(state.get("round_number", 1))})
	_turn_label.text = L.t("hud.turn", {"turn": int(state.get("turn_count", 0))})
	var cur := int(state.get("current_player_index", 0))
	var players: Array = state.get("players", [])
	var cur_name := ""
	if cur < players.size():
		cur_name = _player_name(players[cur])
	_player_label.text = cur_name
	var pcol: Color = BoardView.PLAYER_COLORS[cur % BoardView.PLAYER_COLORS.size()] if players.size() > cur else Color.WHITE
	_player_label.add_theme_color_override("font_color", pcol.lightened(0.45))
	_phase_label.text = L.t("phase.%s" % str(state.get("phase", "waiting_roll")))
	var dice: Array = state.get("last_dice", [0, 0]) if state.get("last_dice", null) is Array else [0, 0]
	var dtotal := int(state.get("last_move_total", 0))
	if dice.size() >= 2 and (int(dice[0]) > 0 or int(dice[1]) > 0) and dtotal > 0:
		_dice_label.text = L.t("hud.dice", {"dice": "%d+%d" % [int(dice[0]), int(dice[1])], "total": dtotal})
	else:
		_dice_label.text = ""
	var pending = state.get("pending", null)
	var cur_is_human := cur < players.size() and bool((players[cur] as Dictionary).get("is_human", false))
	if pending is Dictionary and int(pending.get("player_id", -1)) == 0:
		_hint_label.text = L.t("hud.decision_needed")
	elif cur_is_human and str(state.get("phase", "")) == "waiting_roll":
		_hint_label.text = L.t("hud.your_turn")
	elif cur_is_human and str(state.get("phase", "")) == "awaiting_action":
		_hint_label.text = L.t("hud.actions")
	else:
		_hint_label.text = ""
	_refresh_players(players, cur)
	_refresh_buttons()
	_camera_hint.text = L.t("hud.camera_hint")
	_skip_label.text = L.t("hud.skip_animation")

func _player_name(p: Dictionary) -> String:
	var cid := str(p.get("character_id", ""))
	var nk := str(p.get("name_key", ""))
	if nk != "" and L.has_key(nk):
		return L.t(nk)
	return L.t("character.%s.name" % cid)

func _refresh_players(players: Array, current: int) -> void:
	for c in _players_box.get_children():
		c.queue_free()
	for i in players.size():
		var p: Dictionary = players[i]
		var card := PanelContainer.new()
		var is_cur := i == current
		var is_human := bool(p.get("is_human", false))
		var eliminated := bool(p.get("eliminated", false))
		card.theme_type_variation = "CardPanel" if is_cur else "DarkPanel"
		if eliminated:
			card.modulate.a = 0.55
		if is_human and not eliminated:
			card.mouse_filter = Control.MOUSE_FILTER_STOP
			var pid := i
			card.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					action_requested.emit("assets", {}))
		else:
			card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col: Color = BoardView.PLAYER_COLORS[i % BoardView.PLAYER_COLORS.size()]
		var stripe := ColorRect.new()
		stripe.color = col
		stripe.custom_minimum_size = Vector2(8, 0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		row.add_child(stripe)
		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", 1)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var headline := _label(_player_name(p) + ("  (" + L.t("ui.human") + ")" if is_human else "  AI"), "" if is_cur else "LightLabel")
		headline.add_theme_font_size_override("font_size", 18)
		info.add_child(headline)
		var sub := _label("", "MutedLightLabel" if not is_cur else "SmallLabel")
		var net := 0
		if session != null and session.has_method("get_net_worth"):
			net = int(session.get_net_worth(i))
		var props := _count_properties(p)
		var items: Array = p.get("items", [])
		sub.text = "%s $%d   %s $%d" % [
			L.t("hud.cash"), int(p.get("cash", 0)),
			L.t("hud.net_worth"), net,
		]
		info.add_child(sub)
		var sub2 := _label("%s %d   %s %d/%d" % [
			L.t("hud.properties"), props,
			L.t("hud.items"), items.size(), 4,
		], "MutedLightLabel" if not is_cur else "SmallLabel")
		sub2.add_theme_font_size_override("font_size", 14)
		info.add_child(sub2)
		if is_human and not eliminated:
			var cd := int(p.get("active_cooldown", 0))
			var uses_left := int(p.get("active_uses_left", 0))
			var skill_text := L.t("assets.skill_ready") if cd == 0 and uses_left > 0 else \
				L.t("assets.skill_cooldown", {"n": cd}) if cd > 0 else \
				L.t("assets.skill_used", {"n": uses_left})
			var skill_label := _label(skill_text, "SmallLabel")
			skill_label.add_theme_font_size_override("font_size", 13)
			info.add_child(skill_label)
		var extras: Array[String] = []
		var debt := int(p.get("debt", 0))
		var el = p.get("emergency_loan", null)
		var el_due := int((el as Dictionary).get("amount_due", 0)) if el is Dictionary else 0
		if debt + el_due > 0:
			extras.append("%s $%d" % [L.t("hud.debt"), debt + el_due])
		var det = p.get("detained", null)
		if det is Dictionary:
			extras.append(L.t("hud.detained", {"kind": L.t("detention.kind.%s" % str(det.get("kind", "jail"))),
				"turns": int(det.get("turns_left", 0))}))
		if eliminated:
			extras.append(L.t("hud.bankrupt"))
		if not extras.is_empty():
			var extra_label := _label("  ".join(extras), "DangerLabel")
			extra_label.add_theme_font_size_override("font_size", 14)
			info.add_child(extra_label)
		_players_box.add_child(card)

func _count_properties(p: Dictionary) -> int:
	var props: Dictionary = _state.get("properties", {})
	var pid := int(p.get("id", -1))
	var n := 0
	for k in props.keys():
		if int(props[k].get("owner_id", -1)) == pid:
			n += 1
	return n

func _refresh_buttons() -> void:
	var types := {}
	for cmd in _legal:
		types[str(cmd.get("type", ""))] = true
	var human_active: bool = types.has("roll_dice") or types.has("end_turn") or types.has("merchant_buy") \
		or types.has("propose_trade") or types.has("upgrade_property") or types.has("bank_loan") \
		or types.has("bank_repay") or types.has("use_active_skill") or types.has("use_item")
	var has_pending: bool = _state.get("pending", null) is Dictionary
	for id in _buttons.keys():
		var b: Button = _buttons[id]["button"]
		match id:
			"roll_dice":
				b.visible = types.has("roll_dice")
			"end_turn":
				b.visible = types.has("end_turn")
			"assets":
				b.disabled = is_empty(_state) or has_pending
			"bank":
				b.disabled = not (types.has("bank_loan") or types.has("bank_repay"))
			"merchant":
				b.disabled = not types.has("merchant_buy")
			"trade":
				b.disabled = not types.has("propose_trade")
			"skill":
				b.disabled = not types.has("use_active_skill")
			"item":
				b.disabled = not types.has("use_item")
			"property":
				b.disabled = is_empty(_state)
			"pause":
				b.disabled = false
		# hide main action buttons while an animation or decision is on screen
		if id in ["roll_dice", "end_turn"]:
			b.disabled = not human_active
		if _animating and id != "pause":
			b.disabled = true

func is_empty(d: Dictionary) -> bool:
	return d.is_empty()

# -------------------------------------------------------------------- log
func log_event(ev: Dictionary) -> void:
	var t := str(ev.get("type", ""))
	var fields := _event_fields(ev)
	var line := L.t("event.%s" % t, fields)
	if L.is_missing("event.%s" % t):
		line = t + " " + str(ev)
	_log_lines.append(line)
	while _log_lines.size() > MAX_LOG_LINES:
		_log_lines.pop_front()
	_rebuild_log()

func _event_fields(ev: Dictionary) -> Dictionary:
	var f := {
		"player": "-", "from": "-", "to": "-", "amount": "-", "property": "-",
		"card": "-", "tile": "-", "level": "-", "reason": "-", "total": "-",
		"seed": "-", "item": "-", "accepted": "-", "round": "-", "turn": "-",
	}
	for k in ["amount", "level", "total", "seed", "round", "turn"]:
		if ev.has(k):
			f[k] = ev[k]
	for k in ["player_id", "from", "to", "target_id", "owner_id"]:
		if ev.has(k) and ev[k] is int:
			f["player" if k == "player_id" else k] = _name_by_id(int(ev[k]))
	if ev.has("from"):
		f["from"] = _name_by_id(int(ev["from"]))
	if ev.has("to"):
		f["to"] = _name_by_id(int(ev["to"]))
	if ev.has("player_id"):
		f["player"] = _name_by_id(int(ev["player_id"]))
	if ev.has("property_id"):
		f["property"] = L.t("property.%s.name" % str(ev["property_id"]))
	if ev.has("card_id"):
		f["card"] = L.t("card.%s.title" % str(ev["card_id"]))
	if ev.has("tile_index"):
		f["tile"] = L.t("tile.%d.name" % int(ev["tile_index"]))
	elif ev.has("to"):
		f["tile"] = L.t("tile.%d.name" % int(ev["to"]))
	if ev.has("reason"):
		var r := str(ev["reason"])
		f["reason"] = L.t("reason.%s" % r) if L.has_key("reason.%s" % r) else r
	if ev.has("item_id"):
		f["item"] = L.t("item.%s.name" % str(ev["item_id"]))
	if ev.has("accepted"):
		f["accepted"] = L.t("ui.yes") if bool(ev["accepted"]) else L.t("ui.no")
	return f

func _name_by_id(pid: int) -> String:
	var players: Array = _state.get("players", [])
	if pid >= 0 and pid < players.size():
		return _player_name(players[pid])
	return "P%d" % (pid + 1)

func _rebuild_log() -> void:
	if _log_panel != null:
		_log_panel.visible = not _log_lines.is_empty()
	for c in _log_box.get_children():
		c.queue_free()
	for line in _log_lines:
		var l := _label(line, "MutedLightLabel")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 13)
		_log_box.add_child(l)

# ------------------------------------------------------------------ misc
func toast(text: String) -> void:
	_toast_label.text = text
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_panel.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.4)

func set_animating(animating: bool) -> void:
	_animating = animating
	_skip_label.visible = animating
	_refresh_buttons()

func set_ai_thinking(thinking: bool, player_name := "") -> void:
	_ai_label.visible = thinking
	_ai_label.text = L.t("hud.ai_thinking") if player_name == "" else "%s：%s" % [player_name, L.t("hud.ai_thinking")]

func retranslate(state: Dictionary) -> void:
	for id in _buttons.keys():
		_buttons[id]["button"].text = L.t(_buttons[id]["key"])
	refresh(state, _legal)
	_rebuild_log()

func clear_log() -> void:
	_log_lines.clear()
	_rebuild_log()
