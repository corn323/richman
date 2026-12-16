class_name GamePanels
extends Control
## Modal panels: property, bank, merchant, trade, card, decisions, detention,
## skill/item pickers, settings and save/load. Everything is driven by the
## Core state + get_legal_commands; no rule is re-implemented here.

signal command_requested(cmd: Dictionary)
signal save_requested(slot: String)
signal load_requested(slot: String)
signal delete_requested(slot: String)
signal closed(panel_name: String)
signal focus_tile_requested(tile_index: int)

var session = null
var data = null
var state: Dictionary = {}
var selected_tile: int = -1

var _current: String = ""
var _content: VBoxContainer
var _pending_card: Dictionary = {}
var _confirm: Dictionary = {}
var _pending_confirm_cmd: Dictionary = {}
var _raw_cache: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func setup(session_ref, data_ref = null) -> void:
	session = session_ref
	data = data_ref

func is_open() -> bool:
	return _current != ""

func current_name() -> String:
	return _current

func close() -> void:
	if _current == "":
		return
	var old := _current
	_current = ""
	_pending_confirm_cmd = {}
	visible = false
	for c in get_children():
		c.queue_free()
	closed.emit(old)

## True when this panel requires a decision choice: ESC / outside-click
## must not dismiss it (the Core pending would lose its UI).
func is_modal_decision() -> bool:
	if _current in ["decision", "buy", "airport"]:
		return true
	var pending = state.get("pending", null)
	if pending is Dictionary and int(pending.get("player_id", -1)) == 0:
		var pt := str(pending.get("type", ""))
		if pt == "card_choice" and _current == "card":
			return true
		if pt == "trade_offer" and _current == "trade":
			return true
	return false

func open(panel_name: String, p_state: Dictionary = {}, extra: Dictionary = {}) -> void:
	if panel_name != _current:
		_pending_confirm_cmd = {}
	if p_state is Dictionary and not p_state.is_empty():
		state = p_state
	if extra.has("tile_index"):
		selected_tile = int(extra["tile_index"])
	if extra.has("card_id"):
		_pending_card = {"card_id": str(extra["card_id"]), "deck": str(extra.get("deck", "chance"))}
	_current = panel_name
	_rebuild()

func reopen() -> void:
	if _current != "":
		_rebuild()

# ------------------------------------------------------------------ layout
func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	visible = true
	var vp := get_viewport_rect().size
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.08, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	# Clicking outside dismisses informational panels only; decision
	# panels stay until the choice itself is made.
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not is_modal_decision():
				close())
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "ModalPanel"
	panel.custom_minimum_size = Vector2(clampf(vp.x * 0.62, 540.0, 920.0), 0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	margin.add_child(outer)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	outer.add_child(header)
	var title := Label.new()
	title.theme_type_variation = "H2Label"
	title.text = _panel_title()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = L.t("ui.close")
	close_btn.custom_minimum_size = Vector2(88, 40)
	close_btn.pressed.connect(close)
	# Decision panels have no close affordance: the choice itself is the exit.
	close_btn.visible = not is_modal_decision()
	header.add_child(close_btn)
	outer.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, clampf(vp.y * 0.52, 260.0, 620.0))
	outer.add_child(scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 7)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.16)
	match _current:
		"property": _build_property()
		"assets": _build_assets()
		"bank": _build_bank()
		"merchant": _build_merchant()
		"trade": _build_trade()
		"card": _build_card()
		"decision": _build_decision()
		"buy": _build_buy()
		"airport": _build_airport()
		"detention": _build_detention()
		"skill": _build_skill()
		"item": _build_item()
		"settings": _build_settings()
		"save": _build_save(true)
		"load": _build_save(false)
		_: _content.add_child(_label("?", "SmallLabel"))

func _panel_title() -> String:
	if _current == "decision":
		var pt := str(_pending_type())
		if pt == "buy_property":
			return L.t("panel.property")
		if pt == "airport_flight":
			return L.t("panel.airport")
		if pt == "fork_choice":
			return L.t("fork.title")
	return L.t("panel.%s" % _current) if L.has_key("panel.%s" % _current) else L.t("panel.decision")

func _pending_type() -> String:
	var pending = state.get("pending", null)
	return str(pending.get("type", "")) if pending is Dictionary else ""

func _label(text: String, variation := "") -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _button(text: String, cb: Callable, variation := "") -> Button:
	var b := Button.new()
	b.text = text
	if variation != "":
		b.theme_type_variation = variation
	b.pressed.connect(cb)
	return b

func _kv(key_text: String, value_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var k := _label(key_text, "SmallLabel")
	k.custom_minimum_size = Vector2(180, 0)
	row.add_child(k)
	var v := _label(value_text)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	return row

func _section(text_key: String) -> void:
	var l := _label(L.t(text_key))
	l.add_theme_font_size_override("font_size", 19)
	_content.add_child(HSeparator.new())
	_content.add_child(l)

# ---------------------------------------------------------------- helpers
func _players() -> Array:
	return state.get("players", [])

func _player(pid: int) -> Dictionary:
	var ps := _players()
	return ps[pid] if pid >= 0 and pid < ps.size() else {}

func _player_name(pid: int) -> String:
	var p := _player(pid)
	if p.is_empty():
		return "P%d" % (pid + 1)
	var nk := str(p.get("name_key", ""))
	if nk != "" and L.has_key(nk):
		return L.t(nk)
	return L.t("character.%s.name" % str(p.get("character_id", "agent")))

func _legal() -> Array:
	if session == null or not session.has_method("get_legal_commands"):
		return []
	return session.get_legal_commands(0)

func _legal_of_types(types: Array) -> Array:
	var out: Array = []
	for cmd in _legal():
		if types.has(str(cmd.get("type", ""))):
			out.append(cmd)
	return out

## Legal commands for the pending decision maker (not always player 0:
## AI decisions are also rendered, e.g. by the capture playthrough).
func _decision_pid() -> int:
	var pending = state.get("pending", null)
	if pending is Dictionary:
		return int(pending.get("player_id", 0))
	return 0

func _legal_choice(choice_value: Variant) -> Dictionary:
	var pid := _decision_pid()
	var cmds: Array = _legal()
	if session != null and session.has_method("get_legal_commands") and pid != 0:
		cmds = session.get_legal_commands(pid)
	for cmd in cmds:
		if str(cmd.get("type", "")) != "resolve_decision":
			continue
		var c: Variant = cmd.get("choice", null)
		if _choice_matches(c, choice_value):
			return cmd
	return {}

func _choice_matches(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for k in b.keys():
			if not a.has(k) or a[k] != b[k]:
				return false
		return true
	return a == b

func _raw_json(path: String) -> Dictionary:
	if _raw_cache.has(path):
		return _raw_cache[path]
	var out := {}
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				out = parsed
	_raw_cache[path] = out
	return out

func _property_spec(pid: String) -> Dictionary:
	if data != null:
		var props: Variant = DataAccess.field(data, "properties", null)
		if props is Dictionary and (props as Dictionary).has(pid):
			return props[pid]
	var raw := _raw_json("res://Data/properties.json")
	for p in raw.get("properties", []):
		if str(p.get("id", "")) == pid:
			return p
	return {}

func _items_data() -> Array:
	if data != null:
		var items: Variant = DataAccess.field(data, "items", null)
		if items is Dictionary:
			var out: Array = []
			for k in (items as Dictionary).keys():
				out.append(items[k])
			return out
	return _raw_json("res://Data/items.json").get("items", [])

func _config_value(key: String, def: Variant = 0) -> Variant:
	if data != null:
		var cfg: Variant = DataAccess.field(data, "config", null)
		if cfg is Dictionary:
			return (cfg as Dictionary).get(key, def)
	return _raw_json("res://Data/config.json").get(key, def)

func _property_name(pid: String) -> String:
	return L.t("property.%s.name" % pid)

## All property ids (tile indices) in a district, from the specs.
func _district_property_ids(district: String) -> Array:
	var raw := _raw_json("res://Data/properties.json")
	var out: Array = []
	for p in raw.get("properties", []):
		if str(p.get("district_id", "")) == district:
			out.append(str(p.get("id", "")))
	out.sort_custom(func(a, b): return int(a) < int(b))
	return out

func _prop_dict(pid: String) -> Dictionary:
	var props: Dictionary = state.get("properties", {})
	var pd = props.get(pid, null)
	return pd if pd is Dictionary else {}

## Market value mirror for display (Core formula): price + upgrades,
## mortgaged properties count half. Net worth itself comes from
## session.get_net_worth() (authoritative).
func _display_market_value(pid: String) -> int:
	var spec := _property_spec(pid)
	var pd := _prop_dict(pid)
	var base := int(spec.get("price", 0)) + int(spec.get("upgrade_cost", 0)) * int(pd.get("level", 0))
	if bool(pd.get("mortgaged", false)):
		return int(floor(float(base) * 0.5 + 0.5))
	return base

func _district_ids() -> Array:
	if data != null:
		var dists: Variant = DataAccess.field(data, "districts", null)
		if dists is Array and not (dists as Array).is_empty():
			var out: Array = []
			for d in dists:
				out.append(str((d as Dictionary).get("id", "")))
			return out
	return ["harbor", "oldtown", "arts", "skyline", "tech", "green"]

# ---------------------------------------------------------------- property
func _build_property() -> void:
	if selected_tile < 0:
		_content.add_child(_label(L.t("property.select_hint"), "SmallLabel"))
		return
	var pid := str(selected_tile)
	var spec := _property_spec(pid)
	var name_text := _property_name(pid)
	var district := str(spec.get("district_id", ""))
	var title := _label(name_text)
	title.add_theme_font_size_override("font_size", 24)
	_content.add_child(title)
	var pd := _prop_dict(pid)
	var owner_id := int(pd.get("owner_id", -1))
	var level := int(pd.get("level", 0))
	var mortgaged := bool(pd.get("mortgaged", false))
	if district != "":
		var d_ids := _district_property_ids(district)
		var have := 0
		var all_unmortgaged := true
		for did in d_ids:
			var dpd := _prop_dict(str(did))
			if owner_id >= 0 and int(dpd.get("owner_id", -1)) == owner_id:
				have += 1
				if bool(dpd.get("mortgaged", false)):
					all_unmortgaged = false
		var progress := L.t("property.district_progress", {"have": have, "total": d_ids.size()}) if owner_id >= 0 else ""
		_content.add_child(_kv(L.t("property.district"), "%s  %s" % [L.t("district.%s.name" % district), progress]))
		if owner_id >= 0 and have == d_ids.size() and d_ids.size() > 0 and all_unmortgaged:
			_content.add_child(_label(L.t("property.district_complete"), "MoneyLabel"))
	if not spec.is_empty():
		_content.add_child(_kv(L.t("property.price"), "$%d" % int(spec.get("price", 0))))
		var rents: Array = spec.get("rent_levels", [])
		if rents.size() >= 4:
			_content.add_child(_kv(L.t("property.rent"), "Lv0 $%d / Lv1 $%d / Lv2 $%d / Lv3 $%d" % [
				int(rents[0]), int(rents[1]), int(rents[2]), int(rents[3])]))
		var upg_cost := int(spec.get("upgrade_cost", 0))
		if owner_id >= 0:
			var op := _player(owner_id)
			if str(op.get("character_id", "")) == "architect":
				upg_cost = int(floor(float(upg_cost) * 0.8 + 0.5))
		_content.add_child(_kv(L.t("property.upgrade_cost"), "$%d" % upg_cost))
		_content.add_child(_kv(L.t("property.mortgage_value"), "$%d" % int(spec.get("mortgage_value", 0))))
		_content.add_child(_kv(L.t("property.redeem_cost"), "$%d" % int(spec.get("redeem_cost", 0))))
		_content.add_child(_kv(L.t("property.sell_value"), "$%d" % int(floor(float(int(spec.get("upgrade_cost", 0))) * 0.5 + 0.5))))
	_content.add_child(_kv(L.t("property.owner"), L.t("property.no_owner") if owner_id < 0 else _player_name(owner_id)))
	_content.add_child(_kv(L.t("property.level"), "%d / 3" % level))
	if mortgaged:
		_content.add_child(_label(L.t("property.mortgaged"), "DangerLabel"))
	if owner_id >= 0:
		if bool(pd.get("upgrade_unlocked", false)):
			_content.add_child(_label(L.t("property.upgrade_unlocked"), "MoneyLabel"))
		else:
			_content.add_child(_label(L.t("property.upgrade_locked"), "DangerLabel"))
	if int(pd.get("protected_turns", 0)) > 0:
		_content.add_child(_label(L.t("property.protected", {"turns": int(pd.get("protected_turns", 0))}), "SmallLabel"))
	if int(pd.get("rent_bonus_pct", 0)) > 0:
		_content.add_child(_label(L.t("property.rent_bonus", {"pct": int(pd.get("rent_bonus_pct", 0))}), "SmallLabel"))
	var actions := _legal_of_types(["upgrade_property", "sell_building", "mortgage_property", "redeem_property"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var any := false
	var has_upgrade := false
	for cmd in actions:
		if str(cmd.get("property_id", "")) != pid:
			continue
		any = true
		var t := str(cmd.get("type", ""))
		var text := L.t("property.upgrade") if t == "upgrade_property" else \
			L.t("property.sell") if t == "sell_building" else \
			L.t("property.mortgage") if t == "mortgage_property" else L.t("property.redeem")
		if t == "upgrade_property":
			has_upgrade = true
			row.add_child(_button(text, func() -> void: command_requested.emit(cmd), "PrimaryButton"))
		else:
			# Asset-changing actions ask first (inline confirmation below).
			var ccmd: Dictionary = cmd.duplicate(true)
			row.add_child(_button(text, func() -> void:
				_pending_confirm_cmd = ccmd
				reopen()))
	if any:
		_content.add_child(row)
	# Why nothing (more) can be done here, without guessing.
	if owner_id == 0 and not has_upgrade and level < 3 and not mortgaged and bool(pd.get("upgrade_unlocked", false)):
		var need := int(spec.get("upgrade_cost", 0))
		if str(_player(0).get("character_id", "")) == "architect":
			need = int(floor(float(need) * 0.8 + 0.5))
		if int(_player(0).get("cash", 0)) < need:
			_content.add_child(_label(L.t("error.insufficient_cash"), "DangerLabel"))
	if owner_id == 0 and level >= 3:
		_content.add_child(_label(L.t("error.max_level"), "SmallLabel"))
	if not _pending_confirm_cmd.is_empty() and str(_pending_confirm_cmd.get("property_id", "")) == pid:
		_content.add_child(HSeparator.new())
		_content.add_child(_label(L.t("confirm.title")))
		var ct := str(_pending_confirm_cmd.get("type", ""))
		var confirm_text := ""
		if ct == "sell_building":
			var samt := int(floor(float(int(spec.get("upgrade_cost", 0))) * 0.5 + 0.5))
			confirm_text = L.t("confirm.sell_building", {"amount": samt, "level": level - 1})
		elif ct == "mortgage_property":
			confirm_text = L.t("confirm.mortgage", {"amount": int(spec.get("mortgage_value", 0))})
		elif ct == "redeem_property":
			confirm_text = L.t("confirm.redeem", {"amount": int(spec.get("redeem_cost", 0))})
		_content.add_child(_label(confirm_text, "SmallLabel"))
		var crow := HBoxContainer.new()
		crow.add_theme_constant_override("separation", 8)
		var fin_cmd := _pending_confirm_cmd.duplicate(true)
		crow.add_child(_button(L.t("ui.confirm"), func() -> void:
			_pending_confirm_cmd = {}
			command_requested.emit(fin_cmd), "PrimaryButton"))
		crow.add_child(_button(L.t("ui.cancel"), func() -> void:
			_pending_confirm_cmd = {}
			reopen()))
		_content.add_child(crow)
	var tile_idx := selected_tile
	var loc_row := HBoxContainer.new()
	loc_row.add_child(_button(L.t("property.locate"), func() -> void:
		focus_tile_requested.emit(tile_idx)
		close()))
	_content.add_child(loc_row)

# ------------------------------------------------------------------ assets
func _build_assets() -> void:
	var p := _player(0)
	if p.is_empty():
		_content.add_child(_label(L.t("hud.no_actions"), "SmallLabel"))
		return
	var cash := int(p.get("cash", 0))
	var debt := int(p.get("debt", 0))
	var el = p.get("emergency_loan", null)
	var el_due := int((el as Dictionary).get("amount_due", 0)) if el is Dictionary else 0
	var props: Dictionary = state.get("properties", {})
	var owned: Array = []
	var pv := 0
	var bv := 0
	var keys := props.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	for k in keys:
		var pd: Dictionary = props[k]
		if int(pd.get("owner_id", -1)) == 0:
			owned.append(str(k))
			pv += _display_market_value(str(k))
			bv += int(_property_spec(str(k)).get("upgrade_cost", 0)) * int(pd.get("level", 0))
	_content.add_child(_kv(L.t("hud.cash"), "$%d" % cash))
	if debt + el_due > 0:
		_content.add_child(_kv(L.t("hud.debt"), "$%d" % (debt + el_due)))
	if el is Dictionary:
		_content.add_child(_kv(L.t("assets.emergency"), "$%d" % el_due))
	_content.add_child(_kv(L.t("assets.property_value"), "$%d" % pv))
	_content.add_child(_kv(L.t("assets.building_value"), "$%d" % bv))
	_content.add_child(_kv(L.t("assets.total_assets"), "$%d" % (cash + pv)))
	var net := 0
	if session != null and session.has_method("get_net_worth"):
		net = int(session.get_net_worth(0))
	else:
		net = cash + pv - debt - el_due
	_content.add_child(_kv(L.t("hud.net_worth"), "$%d" % net))
	_section("assets.owned")
	if owned.is_empty():
		_content.add_child(_label(L.t("assets.empty"), "SmallLabel"))
	else:
		for dist_v in _district_ids():
			var dist := str(dist_v)
			var d_ids := _district_property_ids(dist)
			var mine: Array = []
			for did in d_ids:
				if owned.has(str(did)):
					mine.append(str(did))
			if mine.is_empty():
				continue
			var complete := mine.size() == d_ids.size()
			if complete:
				for did in d_ids:
					if bool(_prop_dict(str(did)).get("mortgaged", false)):
						complete = false
			var head := "%s  %s" % [L.t("district.%s.name" % dist),
				L.t("property.district_progress", {"have": mine.size(), "total": d_ids.size()})]
			if complete:
				head += "  " + L.t("assets.district_done")
			var hl := _label(head)
			hl.add_theme_font_size_override("font_size", 19)
			_content.add_child(hl)
			for did2 in mine:
				var dpid := str(did2)
				var dpd := _prop_dict(dpid)
				var prow := HBoxContainer.new()
				prow.add_theme_constant_override("separation", 8)
				var tile_of := int(dpid)
				var name_btn := _button(_property_name(dpid), func() -> void:
					open("property", state, {"tile_index": tile_of}))
				name_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				prow.add_child(name_btn)
				prow.add_child(_label("Lv%d" % int(dpd.get("level", 0)), "SmallLabel"))
				if bool(dpd.get("mortgaged", false)):
					prow.add_child(_label(L.t("property.mortgaged"), "DangerLabel"))
				elif not bool(dpd.get("upgrade_unlocked", false)):
					prow.add_child(_label(L.t("assets.locked_short"), "DangerLabel"))
				prow.add_child(_label("$%d" % _display_market_value(dpid), "MoneyLabel"))
				var loc := _button(L.t("assets.focus"), func() -> void:
					focus_tile_requested.emit(tile_of)
					close())
				prow.add_child(loc)
				_content.add_child(prow)
	_section("assets.items_title")
	var items: Array = p.get("items", [])
	if items.is_empty():
		_content.add_child(_label(L.t("assets.none"), "SmallLabel"))
	else:
		var counts := {}
		for it in items:
			counts[str(it)] = int(counts.get(str(it), 0)) + 1
		for iid in counts.keys():
			_content.add_child(_kv(L.t("item.%s.name" % str(iid)), "x%d" % int(counts[iid])))
	_section("hud.skill")
	var cid := str(p.get("character_id", "agent"))
	var sk_name := _label(L.t("skill.%s.active.name" % cid))
	sk_name.add_theme_font_size_override("font_size", 19)
	_content.add_child(sk_name)
	_content.add_child(_label(L.t("skill.%s.active.desc" % cid), "SmallLabel"))
	_content.add_child(_kv(L.t("skill.%s.passive.name" % cid), L.t("skill.%s.passive.desc" % cid)))
	var cd := int(p.get("active_cooldown", 0))
	var uses_left := int(p.get("active_uses_left", 0))
	var skill_text := L.t("assets.skill_ready") if cd == 0 and uses_left > 0 else \
		L.t("assets.skill_cooldown", {"n": cd}) if cd > 0 else \
		L.t("assets.skill_used", {"n": uses_left})
	_content.add_child(_label(skill_text, "SmallLabel"))

# ------------------------------------------------------------------- bank
func _build_bank() -> void:
	var p := _player(0)
	_content.add_child(_kv(L.t("bank.cash"), "$%d" % int(p.get("cash", 0))))
	_content.add_child(_kv(L.t("bank.debt"), "$%d" % int(p.get("debt", 0))))
	var credit := 0
	if session != null and session.has_method("get_available_credit"):
		credit = int(session.get_available_credit(0))
	_content.add_child(_kv(L.t("bank.credit"), "$%d" % credit))
	var cid := str(p.get("character_id", ""))
	var rate: float = _config_value("loan_rate_banker", 0.05) if cid == "banker" else _config_value("loan_rate_default", 0.10)
	_content.add_child(_kv(L.t("bank.rate"), "%d%%" % int(round(rate * 100))))
	var loan_cmd := {}
	var repay_cmd := {}
	for cmd in _legal_of_types(["bank_loan", "bank_repay"]):
		if str(cmd.get("type", "")) == "bank_loan":
			loan_cmd = cmd
		else:
			repay_cmd = cmd
	var max_loan := int(loan_cmd.get("max", 0))
	var max_repay := int(repay_cmd.get("max", 0))
	var amount_row := HBoxContainer.new()
	amount_row.add_child(_label(L.t("bank.amount"), "SmallLabel"))
	var spin := SpinBox.new()
	spin.min_value = 1
	spin.max_value = max(1, max(max_loan, max_repay))
	spin.value = min(100, spin.max_value)
	spin.step = 10
	amount_row.add_child(spin)
	_content.add_child(amount_row)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	if not loan_cmd.is_empty():
		buttons.add_child(_button(L.t("bank.loan"), func() -> void:
			command_requested.emit({"type": "bank_loan", "player_id": 0, "amount": int(spin.value)}), "PrimaryButton"))
	if not repay_cmd.is_empty():
		buttons.add_child(_button(L.t("bank.repay"), func() -> void:
			command_requested.emit({"type": "bank_repay", "player_id": 0, "amount": int(spin.value)})))
		buttons.add_child(_button(L.t("bank.repay_all"), func() -> void:
			command_requested.emit({"type": "bank_repay", "player_id": 0, "amount": max_repay})))
	_content.add_child(buttons)
	if max_loan <= 0 and max_repay <= 0:
		_content.add_child(_label(L.t("hud.no_actions"), "SmallLabel"))

# --------------------------------------------------------------- merchant
func _build_merchant() -> void:
	var p := _player(0)
	var inv: Array = p.get("items", [])
	_content.add_child(_kv(L.t("merchant.inventory", {"n": inv.size(), "max": 4}), "%d / 4" % inv.size()))
	var stock: Dictionary = state.get("merchant_stock", {})
	var buy_cmds := _legal_of_types(["merchant_buy"])
	var items := _items_data()
	var merchant_tiles: Array = []
	if data != null:
		var bbi: Variant = DataAccess.field(data, "board_by_index", null)
		if bbi is Dictionary:
			for kk in (bbi as Dictionary).keys():
				if str((bbi[kk] as Dictionary).get("type", "")) == "merchant":
					merchant_tiles.append(int(kk))
	if merchant_tiles.is_empty():
		merchant_tiles = [42]
	var at_merchant := merchant_tiles.has(int(p.get("position", -1)))
	if not at_merchant:
		_content.add_child(_label(L.t("merchant.empty"), "SmallLabel"))
	for item in items:
		var iid := str(item.get("id", ""))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := _label(L.t("item.%s.name" % iid))
		info.add_child(nm)
		var sub := _label(L.t("item.%s.desc" % iid), "SmallLabel")
		info.add_child(sub)
		row.add_child(info)
		row.add_child(_label("$%d" % int(item.get("price", 0)), "MoneyLabel"))
		row.add_child(_label(L.t("merchant.stock", {"n": int(stock.get(iid, 0))}), "SmallLabel"))
		var cmd := {}
		for c in buy_cmds:
			if str(c.get("item_id", "")) == iid:
				cmd = c
				break
		if not cmd.is_empty():
			row.add_child(_button(L.t("merchant.buy", {"price": int(item.get("price", 0))}),
				func() -> void: command_requested.emit(cmd)))
		_content.add_child(row)

# ------------------------------------------------------------------ trade
func _build_trade() -> void:
	var pending = state.get("pending", null)
	if pending is Dictionary and str(pending.get("type", "")) == "trade_offer" and int(pending.get("player_id", -1)) == 0:
		var from_id := int(pending.get("from_id", -1))
		_content.add_child(_label(L.t("trade.incoming", {"from": _player_name(from_id)})))
		_content.add_child(_offer_summary(pending.get("offer", {}), "trade.offer"))
		_content.add_child(_offer_summary(pending.get("request", {}), "trade.request"))
		var row := HBoxContainer.new()
		var accept := _legal_choice("accept")
		var decline := _legal_choice("decline")
		if not accept.is_empty():
			row.add_child(_button(L.t("trade.accept"), func() -> void: command_requested.emit(accept), "PrimaryButton"))
		if not decline.is_empty():
			row.add_child(_button(L.t("trade.decline"), func() -> void: command_requested.emit(decline)))
		_content.add_child(row)
		return
	var propose_cmds := _legal_of_types(["propose_trade"])
	if propose_cmds.is_empty():
		_content.add_child(_label(L.t("hud.no_actions"), "SmallLabel"))
		return
	var target_opt := OptionButton.new()
	var targets: Array = propose_cmds[0].get("target_ids", [])
	for tid in targets:
		target_opt.add_item(_player_name(int(tid)), int(tid))
	_content.add_child(target_opt)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	var left_col := _trade_side(0, "trade.offer")
	var right_col := _trade_side(int(target_opt.get_item_id(0)) if target_opt.item_count > 0 else 1, "trade.request")
	cols.add_child(left_col["box"])
	cols.add_child(right_col["box"])
	target_opt.item_selected.connect(func(_i: int) -> void:
		reopen())
	_content.add_child(cols)
	var row2 := HBoxContainer.new()
	row2.add_child(_button(L.t("trade.propose"), func() -> void:
		var target_id: int = target_opt.get_item_id(target_opt.selected)
		command_requested.emit({"type": "propose_trade", "player_id": 0, "target_id": target_id,
			"offer": _collect_side(left_col), "request": _collect_side(right_col)}), "PrimaryButton"))
	_content.add_child(row2)

func _collect_side(side: Dictionary) -> Dictionary:
	var ids: Array = []
	for cb in side.get("checks", []):
		if cb.button_pressed:
			ids.append(str(cb.get_meta("property_id")))
	var edit: LineEdit = side.get("cash_edit")
	var cash := 0
	if edit != null and edit.text.is_valid_int():
		cash = int(edit.text)
	return {"cash": cash, "property_ids": ids}

func _trade_side(owner_id: int, title_key: String) -> Dictionary:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(330, 0)
	box.add_child(_label(L.t(title_key)))
	var cash_edit := LineEdit.new()
	cash_edit.placeholder_text = L.t("trade.cash")
	cash_edit.text = "0"
	box.add_child(cash_edit)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(320, 190)
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var checks: Array = []
	var props: Dictionary = state.get("properties", {})
	for key in props.keys():
		var pd: Dictionary = props[key]
		if int(pd.get("owner_id", -1)) != owner_id:
			continue
		var cb := CheckBox.new()
		cb.text = _property_name(str(key))
		var blocked := bool(pd.get("mortgaged", false)) or int(pd.get("protected_turns", 0)) > 0
		cb.disabled = blocked
		if blocked:
			cb.text += "  (" + (L.t("property.mortgaged") if bool(pd.get("mortgaged", false)) else L.t("property.protected", {"turns": int(pd.get("protected_turns", 0))})) + ")"
		cb.set_meta("property_id", str(key))
		list.add_child(cb)
		checks.append(cb)
	if checks.is_empty():
		list.add_child(_label(L.t("trade.no_properties"), "SmallLabel"))
	return {"box": box, "checks": checks, "cash_edit": cash_edit}

func _offer_summary(offer: Dictionary, title_key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var parts: Array[String] = [L.t(title_key)]
	var cash := int(offer.get("cash", 0))
	if cash > 0:
		parts.append("$%d" % cash)
	for pid in offer.get("property_ids", []):
		parts.append(_property_name(str(pid)))
	row.add_child(_label("  ".join(parts), "SmallLabel"))
	return row

# ------------------------------------------------------------------- card
func _build_card() -> void:
	var cid := str(_pending_card.get("card_id", ""))
	_content.add_child(_label(L.t("card.%s.title" % cid)))
	_content.add_child(_label(L.t("card.%s.desc" % cid), "SmallLabel"))
	var pending = state.get("pending", null)
	if pending is Dictionary and str(pending.get("type", "")) == "card_choice" and int(pending.get("player_id", -1)) == 0:
		_content.add_child(_label(L.t("card.choice"), "SmallLabel"))
		for opt in pending.get("options", []):
			var oid := str(opt.get("id", ""))
			var cmd := _legal_choice(oid)
			var text := L.t(str(opt.get("title_key", oid)))
			if not cmd.is_empty():
				_content.add_child(_button(text, func() -> void: command_requested.emit(cmd), "PrimaryButton"))
	else:
		_content.add_child(_button(L.t("ui.ok"), close, "PrimaryButton"))

# --------------------------------------------------------------- decision
func _build_decision() -> void:
	var pending = state.get("pending", null)
	if not (pending is Dictionary):
		_content.add_child(_label(L.t("hud.no_actions"), "SmallLabel"))
		return
	match str(pending.get("type", "")):
		"buy_property":
			_build_buy()
		"airport_flight":
			_build_airport()
		"card_choice":
			_pending_card = {"card_id": str(pending.get("card_id", "")), "deck": str(pending.get("deck", "chance"))}
			_build_card()
		"trade_offer":
			_build_trade()
		"fork_choice":
			_build_fork()
		_:
			_content.add_child(_label(str(pending.get("type", "")), "SmallLabel"))

func _build_buy() -> void:
	var pending: Dictionary = state.get("pending", {})
	var pid := str(pending.get("property_id", ""))
	_content.add_child(_label(L.t("decision.buy_title")))
	var bname := _label(_property_name(pid))
	bname.add_theme_font_size_override("font_size", 22)
	_content.add_child(bname)
	var bspec := _property_spec(pid)
	var bdist := str(bspec.get("district_id", ""))
	if bdist != "":
		_content.add_child(_kv(L.t("property.district"), L.t("district.%s.name" % bdist)))
	_content.add_child(_kv(L.t("property.price"), "$%d" % int(pending.get("price", 0))))
	var brents: Array = bspec.get("rent_levels", [])
	if brents.size() >= 4:
		_content.add_child(_kv(L.t("property.rent"), "Lv0 $%d / Lv1 $%d / Lv2 $%d / Lv3 $%d" % [
			int(brents[0]), int(brents[1]), int(brents[2]), int(brents[3])]))
	_content.add_child(_label(L.t("decision.buy_note"), "SmallLabel"))
	if bool(pending.get("discounted", false)):
		_content.add_child(_label(L.t("decision.discounted"), "MoneyLabel"))
	var row := HBoxContainer.new()
	var buy := _legal_choice("buy")
	var decline := _legal_choice("decline")
	if not buy.is_empty():
		row.add_child(_button(L.t("decision.buy", {"price": int(pending.get("price", 0))}),
			func() -> void: command_requested.emit(buy), "PrimaryButton"))
	else:
		var b := _button(L.t("decision.buy", {"price": int(pending.get("price", 0))}), func() -> void: pass)
		b.disabled = true
		row.add_child(b)
	if not decline.is_empty():
		row.add_child(_button(L.t("decision.decline"), func() -> void: command_requested.emit(decline)))
	_content.add_child(row)

func _build_airport() -> void:
	var pending: Dictionary = state.get("pending", {})
	_content.add_child(_label(L.t("decision.airport_title")))
	var fee := int(pending.get("fee", 60))
	var free := bool(pending.get("free", false))
	_content.add_child(_label(L.t("decision.fee", {"fee": fee}) if not free else L.t("decision.fly_free"), "SmallLabel"))
	for dest in pending.get("destinations", []):
		var t := int(dest)
		var choice := {"action": "fly", "tile_index": t}
		var cmd := _legal_choice(choice)
		if cmd.is_empty():
			continue
		var label := "%s  %s" % [L.t("tile.%d.name" % t), L.t("decision.fly_free") if free else L.t("decision.fly", {"fee": fee})]
		_content.add_child(_button(label, func() -> void: command_requested.emit(cmd)))
	var skip := _legal_choice({"action": "skip"})
	if not skip.is_empty():
		_content.add_child(_button(L.t("decision.skip"), func() -> void: command_requested.emit(skip)))

func _build_fork() -> void:
	var pending: Dictionary = state.get("pending", {})
	var from_tile := int(pending.get("tile_index", -1))
	_content.add_child(_label(L.t("fork.current", {"tile": L.t("tile.%d.name" % from_tile) if from_tile >= 0 else "-"})))
	_content.add_child(_label(L.t("fork.remaining", {"n": int(pending.get("remaining_steps", 0))})))
	_content.add_child(_label(L.t("fork.step", {"step": int(pending.get("step_index", 1)), "total": int(pending.get("total_steps", 1))}), "SmallLabel"))
	_content.add_child(_label(L.t("fork.hint"), "SmallLabel"))
	var options: Array = pending.get("options", [])
	for oi in options.size():
		var opt: Dictionary = options[oi]
		var nx := int(opt.get("next_index", -1))
		if nx < 0:
			continue
		var cmd := _legal_choice({"action": "take_route", "next_index": nx})
		if cmd.is_empty():
			continue
		var route_name := L.t("fork.main") if oi == 0 else L.t("fork.branch")
		var box := PanelContainer.new()
		box.theme_type_variation = "CardPanel"
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 4)
		box.add_child(bv)
		var head := _label("%s → %s" % [route_name, L.t("tile.%d.name" % nx)])
		head.add_theme_font_size_override("font_size", 20)
		bv.add_child(head)
		var parts: Array[String] = []
		for ti_v in (opt.get("preview", []) as Array):
			var ti := int(ti_v)
			var part := L.t("tile.%d.name" % ti)
			var pspec := _property_spec(str(ti))
			if not pspec.is_empty():
				part += " $%d" % int(pspec.get("price", 0))
			if ti == 0:
				part += " (" + L.t("fork.pass_start") + ")"
			parts.append(part)
		bv.add_child(_label(L.t("fork.preview", {"tiles": " → ".join(PackedStringArray(parts))}), "SmallLabel"))
		var btn := _button("%s：%s" % [route_name, L.t("tile.%d.name" % nx)],
			func() -> void: command_requested.emit(cmd), "PrimaryButton" if oi == 0 else "")
		btn.custom_minimum_size = Vector2(0, 48)
		bv.add_child(btn)
		_content.add_child(box)

# --------------------------------------------------------------- detention
func _build_detention() -> void:
	var p := _player(0)
	var det = p.get("detained", null)
	if not (det is Dictionary):
		_content.add_child(_label(L.t("error.not_detained"), "SmallLabel"))
		return
	_content.add_child(_label(L.t("detention.kind.%s" % str(det.get("kind", "jail")))))
	_content.add_child(_kv("", L.t("detention.turns_left", {"n": int(det.get("turns_left", 0))})))
	var kinds := {}
	for cmd in _legal():
		var t := str(cmd.get("type", ""))
		var key := t
		if t == "use_item":
			key += ":" + str(cmd.get("item_id", ""))
		if kinds.has(key):
			continue
		kinds[key] = true
		match t:
			"roll_dice":
				_content.add_child(_button(L.t("detention.roll_escape"), func() -> void: command_requested.emit(cmd), "PrimaryButton"))
			"pay_escape_fee":
				var fee := 150 if str(det.get("kind", "jail")) == "jail" else 100
				var key_text := "detention.pay_bail" if str(det.get("kind", "jail")) == "jail" else "detention.pay_fee"
				_content.add_child(_button(L.t(key_text), func() -> void: command_requested.emit(cmd)))
			"use_item":
				_content.add_child(_button(L.t("detention.escape_pass"), func() -> void: command_requested.emit(cmd)))
			"use_active_skill":
				_content.add_child(_button(L.t("detention.skill"), func() -> void: command_requested.emit(cmd)))
			"end_turn":
				_content.add_child(_button(L.t("detention.end_turn"), func() -> void: command_requested.emit(cmd)))

# ------------------------------------------------------------ skill / item
func _build_skill() -> void:
	var p := _player(0)
	var cid := str(p.get("character_id", ""))
	_content.add_child(_label(L.t("skill.%s.active.name" % cid)))
	_content.add_child(_label(L.t("skill.%s.active.desc" % cid), "SmallLabel"))
	_content.add_child(_kv("CD", "%d" % int(p.get("active_cooldown", 0))))
	_content.add_child(_kv(L.t("newgame.active"), "%d" % int(p.get("active_uses_left", 0))))
	var cmds := _legal_of_types(["use_active_skill"])
	if cmds.is_empty():
		_content.add_child(_label(L.t("hud.no_actions"), "SmallLabel"))
	var seen := {}
	for cmd in cmds:
		var params: Dictionary = cmd.get("params", {})
		var key := str(params)
		if seen.has(key):
			continue
		seen[key] = true
		var text := L.t("hud.skill") + (": " + _describe_params(params) if not params.is_empty() else "")
		_content.add_child(_button(text, func() -> void: command_requested.emit(cmd), "PrimaryButton"))

func _describe_params(params: Dictionary) -> String:
	var parts: Array[String] = []
	if params.has("district_id"):
		parts.append(L.t("district.%s.name" % str(params["district_id"])))
	if params.has("property_id"):
		parts.append(_property_name(str(params["property_id"])))
	if params.has("own_property_id"):
		parts.append(_property_name(str(params["own_property_id"])))
	if params.has("tile_index"):
		parts.append(L.t("tile.%d.name" % int(params["tile_index"])))
	if params.has("steps"):
		parts.append(str(int(params["steps"])))
	if params.has("target_player_id"):
		parts.append(_player_name(int(params["target_player_id"])))
	return " / ".join(parts)

func _build_item() -> void:
	var p := _player(0)
	var owned: Array = p.get("items", [])
	var counts := {}
	for it in owned:
		counts[str(it)] = int(counts.get(str(it), 0)) + 1
	_content.add_child(_kv(L.t("merchant.inventory", {"n": owned.size(), "max": 4}), "%d / 4" % owned.size()))
	for iid in counts.keys():
		var row := VBoxContainer.new()
		row.add_child(_label("%s x%d" % [L.t("item.%s.name" % iid), int(counts[iid])]))
		row.add_child(_label(L.t("item.%s.desc" % iid), "SmallLabel"))
		var cmds: Array = []
		for cmd in _legal_of_types(["use_item"]):
			if str(cmd.get("item_id", "")) == iid:
				cmds.append(cmd)
		if cmds.size() == 1:
			row.add_child(_button(L.t("hud.item"), func() -> void: command_requested.emit(cmds[0])))
		elif cmds.size() > 1:
			var opt := OptionButton.new()
			for cmd in cmds:
				var params: Dictionary = cmd.get("params", {})
				opt.add_item(_describe_params(params) if not params.is_empty() else L.t("hud.item"))
			row.add_child(opt)
			row.add_child(_button(L.t("hud.item"), func() -> void:
				command_requested.emit(cmds[opt.selected])))
		_content.add_child(row)
	if owned.is_empty():
		_content.add_child(_label(L.t("hud.no_actions"), "SmallLabel"))

# ---------------------------------------------------------------- settings
func _setting_label(key: String) -> Label:
	var l := _label(L.t(key), "SmallLabel")
	l.custom_minimum_size = Vector2(190, 0)
	return l

func _build_settings() -> void:
	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 10)
	lang_row.add_child(_setting_label("settings.language"))
	var lang_opt := OptionButton.new()
	var langs := ["zh_TW", "en", "ja"]
	var lang_names := ["繁體中文", "English", "日本語"]
	for i in langs.size():
		lang_opt.add_item(lang_names[i], i)
	lang_opt.selected = max(0, langs.find(str(AppSettings.get_value("language", "zh_TW"))))
	lang_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_opt.custom_minimum_size = Vector2(220, 38)
	lang_opt.item_selected.connect(func(i: int) -> void:
		AppSettings.set_value("language", langs[i]))
	lang_row.add_child(lang_opt)
	_content.add_child(lang_row)
	_content.add_child(_slider_row("settings.master_volume", "master_volume"))
	_content.add_child(_slider_row("settings.sfx_volume", "sfx_volume"))
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 10)
	speed_row.add_child(_setting_label("settings.anim_speed"))
	var speed_opt := OptionButton.new()
	var speeds := [0.5, 1.0, 1.5, 2.0]
	for i in speeds.size():
		speed_opt.add_item("%sx" % str(speeds[i]), i)
	var cur_speed := float(AppSettings.get_value("anim_speed", 1.0))
	speed_opt.selected = max(0, speeds.find(cur_speed))
	speed_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_opt.custom_minimum_size = Vector2(220, 38)
	speed_opt.item_selected.connect(func(i: int) -> void:
		AppSettings.set_value("anim_speed", speeds[i]))
	speed_row.add_child(speed_opt)
	_content.add_child(speed_row)
	var fs := CheckButton.new()
	fs.text = L.t("settings.fullscreen")
	fs.button_pressed = bool(AppSettings.get_value("fullscreen", false))
	fs.custom_minimum_size = Vector2(0, 38)
	fs.toggled.connect(func(on: bool) -> void: AppSettings.set_value("fullscreen", on))
	_content.add_child(fs)
	var follow := CheckButton.new()
	follow.text = L.t("settings.camera_follow")
	follow.button_pressed = bool(AppSettings.get_value("camera_follow", true))
	follow.custom_minimum_size = Vector2(0, 38)
	follow.toggled.connect(func(on: bool) -> void: AppSettings.set_value("camera_follow", on))
	_content.add_child(follow)
	_section("settings.controls")
	_content.add_child(_label(L.t("settings.controls_body"), "SmallLabel"))
	_content.add_child(_label(L.t("hud.camera_hint"), "SmallLabel"))
	var back_btn := _button(L.t("settings.back"), close, "PrimaryButton")
	back_btn.custom_minimum_size = Vector2(0, 44)
	_content.add_child(back_btn)

func _slider_row(label_key: String, setting_key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(_setting_label(label_key))
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = float(AppSettings.get_value(setting_key, 0.8)) * 100.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(200, 30)
	slider.value_changed.connect(func(v: float) -> void:
		AppSettings.set_value(setting_key, v / 100.0))
	row.add_child(slider)
	var value_label := _label("%d%%" % int(slider.value), "SmallLabel")
	value_label.custom_minimum_size = Vector2(54, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(v: float) -> void: value_label.text = "%d%%" % int(v))
	row.add_child(value_label)
	return row

# --------------------------------------------------------------- save/load
func _build_save(is_save: bool) -> void:
	var saves := SaveManager.list_saves()
	for entry in saves:
		var slot := str(entry.get("slot", ""))
		var row := PanelContainer.new()
		row.theme_type_variation = "CardPanel"
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := L.t("save.autosave") if slot == "autosave" else L.t("save.slot", {"n": slot.replace("slot_", "")})
		info.add_child(_label(title))
		var meta_text := L.t("save.empty")
		if bool(entry.get("exists", false)):
			var meta: Dictionary = entry.get("meta", {})
			if not meta.is_empty():
				var cid := str(meta.get("human_character", ""))
				meta_text = L.t("save.meta", {
					"character": L.t("character.%s.name" % cid) if cid != "" else "-",
					"round": int(meta.get("round_number", 1)),
					"difficulty": L.t("difficulty.%s" % str(meta.get("difficulty", "normal"))),
				})
			if str(entry.get("error", "")) != "":
				meta_text = L.t("save.error.%s" % str(entry.get("error", "corrupt")))
		info.add_child(_label(meta_text, "SmallLabel"))
		hb.add_child(info)
		if is_save and slot != "autosave":
			var confirm_key := "save:" + slot
			var btn := _button(L.t("save.save"), func() -> void: pass)
			btn.pressed.connect(func() -> void:
				if bool(entry.get("exists", false)) and not _confirm.has(confirm_key):
					_confirm[confirm_key] = true
					btn.text = L.t("save.overwrite")
				else:
					_confirm.erase(confirm_key)
					save_requested.emit(slot))
			hb.add_child(btn)
		if bool(entry.get("exists", false)):
			hb.add_child(_button(L.t("save.load"), func() -> void: load_requested.emit(slot)))
			hb.add_child(_button(L.t("save.delete"), func() -> void: delete_requested.emit(slot), "DangerButton"))
		_content.add_child(row)

func submit_save(slot: String) -> void:
	save_requested.emit(slot)

func confirm_pending(slot: String) -> bool:
	return _confirm.has("save:" + slot)
