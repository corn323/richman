class_name GameHud
extends Control
## In-game HUD (Richman 2.1): slim slate top bar, compact player rail,
## quiet event log, and a bottom bar with two primary actions plus a
## "more" menu for secondary systems. The 3D board stays the centre.

signal action_requested(action: String, command: Dictionary)
signal pause_requested

const MAX_LOG_LINES := 5
const IMPORTANT_EVENTS := ["PropertyPurchased", "RentPaid", "PropertyUpgraded",
	"PropertyUpgradeUnlocked", "PlayerBankrupt", "PassiveTriggered", "EscapeSucceeded", "GameFinished"]

var session = null
var _state: Dictionary = {}
var _legal: Array = []
var _log_entries: Array = []  # each: [text, important]

var _round_label: Label
var _phase_label: Label
var _player_label: Label
var _turn_label: Label
var _dice_label: Label
var _hint_label: Label
var _hint_panel: PanelContainer
var _animating := false
var _players_box: VBoxContainer
var _log_box: VBoxContainer
var _log_panel: PanelContainer
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _ai_label: Label
var _skip_label: Label
var _roll_btn: Button
var _end_btn: Button
var _pause_btn: Button
var _more_btn: MenuButton
var _more_popup: PopupMenu
var _more_items: Array = []  # [{id, key, index}]
var _camera_hint: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()

func _build() -> void:
	# --- top bar (slim slate strip)
	var top := PanelContainer.new()
	top.theme_type_variation = "DarkPanel"
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 56
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(top)
	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	top_margin.add_theme_constant_override("margin_top", 4)
	top_margin.add_theme_constant_override("margin_bottom", 4)
	top.add_child(top_margin)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 18)
	top_margin.add_child(top_row)
	_round_label = _label("", "GoldLightLabel")
	_round_label.add_theme_font_size_override("font_size", 20)
	top_row.add_child(_round_label)
	_turn_label = _label("", "MutedLightLabel")
	top_row.add_child(_turn_label)
	top_row.add_child(VSeparator.new())
	_dice_label = _label("", "LightLabel")
	top_row.add_child(_dice_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)
	_player_label = _label("", "LightLabel")
	_player_label.add_theme_font_size_override("font_size", 20)
	top_row.add_child(_player_label)
	_phase_label = _label("", "MutedLightLabel")
	top_row.add_child(_phase_label)

	# --- player rail (left, compact)
	var left := VBoxContainer.new()
	left.name = "PlayerCards"
	left.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	left.offset_left = 12
	left.offset_top = 68
	left.offset_right = 286
	left.offset_bottom = 560
	left.add_theme_constant_override("separation", 7)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)
	_players_box = left

	# --- event log (right, quiet; last 5, important lines brighter)
	var log_panel := PanelContainer.new()
	log_panel.theme_type_variation = "HudPanel"
	log_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	log_panel.offset_left = -322
	log_panel.offset_top = 68
	log_panel.offset_right = -12
	log_panel.offset_bottom = 238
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
	_log_box.add_theme_constant_override("separation", 3)
	log_margin.add_child(_log_box)

	# --- turn hint pill (centred under the top bar)
	_hint_panel = PanelContainer.new()
	_hint_panel.theme_type_variation = "HudPanel"
	_hint_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_hint_panel.offset_left = -230
	_hint_panel.offset_right = 230
	_hint_panel.offset_top = 66
	_hint_panel.offset_bottom = 100
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.visible = false
	add_child(_hint_panel)
	_hint_label = _label("", "LightLabel")
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_panel.add_child(_hint_label)

	# --- action bar (bottom): pause | primary actions | more menu
	var action_panel := PanelContainer.new()
	action_panel.theme_type_variation = "DarkPanel"
	action_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	action_panel.offset_top = -78
	action_panel.offset_bottom = -10
	action_panel.offset_left = 12
	action_panel.offset_right = -12
	action_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(action_panel)
	var bar_margin := MarginContainer.new()
	bar_margin.add_theme_constant_override("margin_left", 12)
	bar_margin.add_theme_constant_override("margin_right", 12)
	bar_margin.add_theme_constant_override("margin_top", 6)
	bar_margin.add_theme_constant_override("margin_bottom", 6)
	action_panel.add_child(bar_margin)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	bar_margin.add_child(bar)
	_pause_btn = _bar_button(bar, "hud.pause", "GhostButton", Vector2(64, 48))
	_pause_btn.pressed.connect(func() -> void: pause_requested.emit())
	var mid := HBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 10)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(mid)
	_roll_btn = _bar_button(mid, "hud.roll", "PrimaryButton", Vector2(176, 50))
	_roll_btn.pressed.connect(func() -> void: action_requested.emit("roll_dice", _find_legal_for("roll_dice")))
	_end_btn = _bar_button(mid, "hud.end_turn", "PrimaryButton", Vector2(176, 50))
	_end_btn.pressed.connect(func() -> void: action_requested.emit("end_turn", _find_legal_for("end_turn")))
	_more_btn = MenuButton.new()
	_more_btn.custom_minimum_size = Vector2(128, 48)
	_more_btn.focus_mode = Control.FOCUS_NONE
	bar.add_child(_more_btn)
	_more_popup = _more_btn.get_popup()
	_add_more_item("assets", "hud.assets")
	_add_more_item("bank", "hud.bank")
	_add_more_item("merchant", "hud.shop")
	_add_more_item("trade", "hud.trade")
	_add_more_item("skill", "hud.skill")
	_add_more_item("item", "hud.item")
	_add_more_item("property", "panel.property")
	_more_popup.id_pressed.connect(_on_more_selected)

	# --- camera hint / skip / ai / toast
	_camera_hint = _label("", "MutedLightLabel")
	_camera_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_camera_hint.offset_left = 16
	_camera_hint.offset_top = -104
	_camera_hint.offset_bottom = -82
	add_child(_camera_hint)
	_skip_label = _label("", "LightLabel")
	_skip_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_skip_label.offset_top = -122
	_skip_label.offset_bottom = -98
	_skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_label.visible = false
	add_child(_skip_label)
	_ai_label = _label("", "GoldLightLabel")
	_ai_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_ai_label.offset_left = -300
	_ai_label.offset_right = 300
	_ai_label.offset_top = 106
	_ai_label.offset_bottom = 132
	_ai_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ai_label.visible = false
	add_child(_ai_label)
	_toast_panel = PanelContainer.new()
	_toast_panel.theme_type_variation = "ToastPanel"
	_toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_top = 140
	_toast_panel.offset_left = -260
	_toast_panel.offset_right = 260
	_toast_panel.offset_bottom = 188
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.modulate.a = 0.0
	add_child(_toast_panel)
	_toast_label = _label("", "LightLabel")
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast_label)

func _bar_button(parent: Container, key: String, variation: String, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = L.t(key)
	b.theme_type_variation = variation
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	parent.add_child(b)
	return b

func _add_more_item(id: String, key: String) -> void:
	var idx := _more_popup.item_count
	_more_popup.add_item(L.t(key), idx)
	_more_items.append({"id": id, "key": key, "index": idx})

func _on_more_selected(idx: int) -> void:
	for it in _more_items:
		if int(it["index"]) == idx:
			var id := str(it["id"])
			action_requested.emit(id, _find_legal_for(id))
			return

func _label(text: String, variation := "") -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	return l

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
	var pending = state.get("pending", null)
	if pending is Dictionary:
		cur = int((pending as Dictionary).get("player_id", cur))
	var cur_name := ""
	if cur < players.size():
		cur_name = _player_name(players[cur])
	_player_label.text = cur_name
	var pcol: Color = BoardView.PLAYER_COLORS[cur % BoardView.PLAYER_COLORS.size()] if players.size() > cur else Color.WHITE
	_player_label.add_theme_color_override("font_color", pcol.lightened(0.35))
	_phase_label.text = L.t("phase.%s" % str(state.get("phase", "waiting_roll")))
	var dice: Array = state.get("last_dice", [0, 0]) if state.get("last_dice", null) is Array else [0, 0]
	var dtotal := int(state.get("last_move_total", 0))
	if dice.size() >= 2 and (int(dice[0]) > 0 or int(dice[1]) > 0) and dtotal > 0:
		_dice_label.text = L.t("hud.dice", {"dice": "%d+%d" % [int(dice[0]), int(dice[1])], "total": dtotal})
	else:
		_dice_label.text = ""
	var cur_is_human := cur < players.size() and bool((players[cur] as Dictionary).get("is_human", false))
	if pending is Dictionary and int(pending.get("player_id", -1)) == 0:
		_hint_label.text = L.t("hud.decision_needed")
	elif cur_is_human and str(state.get("phase", "")) == "waiting_roll":
		_hint_label.text = L.t("hud.your_turn")
	elif cur_is_human and str(state.get("phase", "")) == "awaiting_action":
		_hint_label.text = L.t("hud.actions")
	else:
		_hint_label.text = ""
	_hint_panel.visible = _hint_label.text != ""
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
		card.theme_type_variation = "CurrentHudPanel" if is_cur else "HudPanel"
		if eliminated:
			card.modulate.a = 0.5
		if is_human and not eliminated:
			card.mouse_filter = Control.MOUSE_FILTER_STOP
			card.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					action_requested.emit("assets", {}))
		else:
			card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col: Color = BoardView.PLAYER_COLORS[i % BoardView.PLAYER_COLORS.size()]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		card.add_child(row)
		var stripe := ColorRect.new()
		stripe.color = col
		stripe.custom_minimum_size = Vector2(6, 0)
		row.add_child(stripe)
		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", 1)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		# Name + seat tag.
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 7)
		var name_l := _label(_player_name(p), "SmallLabel" if is_cur else "LightLabel")
		name_l.add_theme_font_size_override("font_size", 18)
		if is_cur:
			name_l.add_theme_color_override("font_color", UiTheme.INK)
		head.add_child(name_l)
		var tag := _label(L.t("ui.human") if is_human else "AI", "CaptionLabel")
		head.add_child(tag)
		info.add_child(head)
		# Money: cash leads, net worth follows; debt turns red.
		var net := 0
		if session != null and session.has_method("get_net_worth"):
			net = int(session.get_net_worth(i))
		var money_row := HBoxContainer.new()
		money_row.add_theme_constant_override("separation", 10)
		var cash_l := _label("$%d" % int(p.get("cash", 0)), "GoldLabel" if is_cur else "LightLabel")
		cash_l.add_theme_font_size_override("font_size", 20)
		if is_cur:
			cash_l.add_theme_color_override("font_color", Color("#8A6512"))
		money_row.add_child(cash_l)
		var net_l := _label(L.t("hud.net_worth") + " $%d" % net, "CaptionLabel")
		money_row.add_child(net_l)
		info.add_child(money_row)
		# Counts.
		var props := _count_properties(p)
		var items: Array = p.get("items", [])
		var debt := int(p.get("debt", 0))
		var el = p.get("emergency_loan", null)
		var el_due := int((el as Dictionary).get("amount_due", 0)) if el is Dictionary else 0
		var counts_text := "%s %d · %s %d/%d" % [L.t("hud.properties"), props, L.t("hud.items"), items.size(), 4]
		var counts := _label(counts_text, "CaptionLabel")
		info.add_child(counts)
		# Status line.
		var extras: Array[String] = []
		if debt + el_due > 0:
			extras.append("%s $%d" % [L.t("hud.debt"), debt + el_due])
		var det = p.get("detained", null)
		if det is Dictionary:
			extras.append(L.t("hud.detained", {"kind": L.t("detention.kind.%s" % str(det.get("kind", "jail"))),
				"turns": int(det.get("turns_left", 0))}))
		if eliminated:
			extras.append(L.t("hud.bankrupt"))
		if not extras.is_empty():
			var extra_label := _label(" · ".join(extras), "DangerLabel")
			extra_label.add_theme_font_size_override("font_size", 13)
			info.add_child(extra_label)
		elif is_human:
			var cd := int(p.get("active_cooldown", 0))
			var uses_left := int(p.get("active_uses_left", 0))
			var skill_text := L.t("assets.skill_ready") if cd == 0 and uses_left > 0 else \
				L.t("assets.skill_cooldown", {"n": cd}) if cd > 0 else \
				L.t("assets.skill_used", {"n": uses_left})
			var skill_label := _label(skill_text, "CaptionLabel")
			info.add_child(skill_label)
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
	var has_pending: bool = _state.get("pending", null) is Dictionary
	_roll_btn.visible = types.has("roll_dice")
	_end_btn.visible = types.has("end_turn")
	_roll_btn.disabled = _animating
	_end_btn.disabled = _animating
	_pause_btn.disabled = false
	_more_btn.text = L.t("hud.more")
	var any_more := false
	for it in _more_items:
		var id := str(it["id"])
		var idx := int(it["index"])
		var enabled := false
		match id:
			"assets":
				enabled = not is_empty(_state) and not has_pending
			"bank":
				enabled = types.has("bank_loan") or types.has("bank_repay")
			"merchant":
				enabled = types.has("merchant_buy")
			"trade":
				enabled = types.has("propose_trade")
			"skill":
				enabled = types.has("use_active_skill")
			"item":
				enabled = types.has("use_item")
			"property":
				enabled = not is_empty(_state)
		if _animating:
			enabled = false
		_more_popup.set_item_disabled(idx, not enabled)
		any_more = any_more or enabled
	_more_btn.disabled = not any_more

func is_empty(d: Dictionary) -> bool:
	return d.is_empty()

# -------------------------------------------------------------------- log
func log_event(ev: Dictionary) -> void:
	var t := str(ev.get("type", ""))
	var fields := _event_fields(ev)
	var line := L.t("event.%s" % t, fields)
	if L.is_missing("event.%s" % t):
		line = t + " " + str(ev)
	_log_entries.append([line, IMPORTANT_EVENTS.has(t)])
	while _log_entries.size() > 12:
		_log_entries.pop_front()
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
		_log_panel.visible = not _log_entries.is_empty()
	for c in _log_box.get_children():
		c.queue_free()
	var start := maxi(0, _log_entries.size() - MAX_LOG_LINES)
	for i in range(start, _log_entries.size()):
		var entry: Array = _log_entries[i]
		var important := bool(entry[1])
		var l := _label(str(entry[0]), "LightLabel" if important else "MutedLightLabel")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 13 if important else 12)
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
	_roll_btn.text = L.t("hud.roll")
	_end_btn.text = L.t("hud.end_turn")
	_pause_btn.text = L.t("hud.pause")
	_more_btn.text = L.t("hud.more")
	for it in _more_items:
		_more_popup.set_item_text(int(it["index"]), L.t(str(it["key"])))
	refresh(state, _legal)
	_rebuild_log()

func clear_log() -> void:
	_log_entries.clear()
	_rebuild_log()
