extends RefCounted
## GameSession: single authoritative pure-RefCounted game core.
## No Node/SceneTree/FileAccess/OS/Engine/res:// dependencies.
## State contract: docs/ARCHITECTURE.md section 2; rules: docs/GAME_DESIGN.md.

var state: Dictionary = {}
var data: RefCounted = null
var load_error: String = ""
var _ev: Array = []

const _DIFFICULTIES := ["easy", "normal", "hard"]
const _PHASES := ["waiting_roll", "awaiting_decision", "awaiting_action", "finished"]
const _PENDING_TYPES := ["buy_property", "airport_flight", "card_choice", "trade_offer", "fork_choice"]
const _FALLBACK_AIRPORT_DESTS := [1, 8, 15, 23, 29, 33]
const _MASK32 := 0xFFFFFFFF


static func rhu(x: float) -> int:
	return int(floor(x + 0.5))


static func _hash32(v: int) -> int:
	var x: int = v & _MASK32
	if x == 0:
		x = 0x9E3779B9
	x = (x ^ (x >> 16)) & _MASK32
	x = (x * 0x7FEB352D) & _MASK32
	x = (x ^ (x >> 15)) & _MASK32
	x = (x * 0x846CA68B) & _MASK32
	x = (x ^ (x >> 16)) & _MASK32
	if x == 0:
		x = 0x9E3779B9
	return x


static func _normalize_seed(config: Dictionary) -> int:
	if config.has("seed") and config["seed"] is int:
		return int(config["seed"])
	if config.has("seed") and config["seed"] is float:
		return int(config["seed"])
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return int(rng.randi_range(1, 2000000000))


static func _normalize_characters(raw: Variant, data_in: RefCounted, player_count: int) -> Array:
	var out: Array = []
	if raw is Array:
		for v in raw:
			if v is int or (v is float and float(v) == floor(float(v))):
				var cid := str(data_in.call("character_for_number", int(v)))
				out.append(cid)
			elif v is String:
				out.append(str(v))
			else:
				out.append("")
	if out.is_empty() and int(player_count) >= 2:
		var order: Array = data_in.get("character_order") as Array
		for i in range(mini(player_count, order.size())):
			out.append(str(order[i]))
	return out


static func validate_config(config: Dictionary, data_in: RefCounted) -> Array:
	var errs: Array = []
	if data_in == null:
		errs.append("invalid_data:null")
		return errs
	var dconf: Dictionary = data_in.get("config") as Dictionary
	if dconf.is_empty():
		errs.append("invalid_data:empty_config")
	var derrs: Array = data_in.get("errors") as Array
	if not derrs.is_empty():
		errs.append("invalid_data:" + str(derrs[0]))
	if config.is_empty():
		errs.append("config_empty")
		return errs
	var pc: int = int(config.get("player_count", 0))
	if pc < 2 or pc > 4:
		errs.append("player_count_invalid:%d" % pc)
	if config.has("human_index") and int(config["human_index"]) != 0:
		errs.append("human_index_invalid")
	var diff := str(config.get("difficulty", "normal"))
	if not _DIFFICULTIES.has(diff):
		errs.append("difficulty_invalid:" + diff)
	if config.has("character_ids"):
		var chars := _normalize_characters(config["character_ids"], data_in, pc)
		if pc >= 2 and pc <= 4 and chars.size() != pc:
			errs.append("character_ids_length:%d!=%d" % [chars.size(), pc])
		var seen := {}
		for cid_v in chars:
			var cid := str(cid_v)
			if cid == "" or not (data_in.get("characters") as Dictionary).has(cid):
				errs.append("character_unknown:" + cid)
			elif seen.has(cid):
				errs.append("character_duplicate:" + cid)
			seen[cid] = true
	else:
		errs.append("character_ids_missing")
	return errs


static func _default_statuses() -> Dictionary:
	return {
		"shield_active": false, "salary_double": false, "lucky_charm_active": false,
		"loaded_dice_active": false, "advantage": false, "repair_immune": false,
		"bankruptcy_protection_active": false,
		"photo_penalty_turns": 0, "musician_penalty_turns": 0,
		"photo_penalty_applied": 0, "musician_penalty_applied": 0,
		"active_blocked_applied": 0,
		"stall_bonus": null,
		"fortune_redo_used_lap": -1,
		"thief_stolen_this_turn": false, "musician_tip_this_turn": false,
	}


static func _default_prop_state(tile_index: int) -> Dictionary:
	return {
		"tile_index": tile_index, "owner_id": -1, "level": 0, "mortgaged": false,
		"upgrade_unlocked": false,
		"rent_bonus_pct": 0, "temporary_rent_bonus_pct": 0, "temporary_rent_turns": 0,
		"temporary_rent_applied_turn": 0, "temporary_rent_owner_id": -1,
		"protected_turns": 0, "protected_blocks_upgrade": false, "protected_applied_turn": 0,
		"protected_caster_id": -1,
	}


static func new_game(config: Dictionary, data_in: RefCounted) -> RefCounted:
	var errs := validate_config(config, data_in)
	if not errs.is_empty():
		push_error("GameSession.new_game invalid config: %s" % str(errs))
		return null
	var pc := int(config.get("player_count", 0))
	var seed_val := _normalize_seed(config)
	var chars := _normalize_characters(config.get("character_ids", []), data_in, pc)
	var s: RefCounted = new()
	s.data = data_in
	s.load_error = ""
	s._ev = []
	var dconf: Dictionary = data_in.get("config") as Dictionary
	var start_cash := int(dconf.get("starting_cash", 1500))
	var players: Array = []
	for i in range(pc):
		var cid := str(chars[i])
		var cdef: Dictionary = (data_in.get("characters") as Dictionary).get(cid, {})
		var uses := 3
		var act: Dictionary = cdef.get("active", {}) if cdef.get("active", null) is Dictionary else {}
		uses = int(act.get("uses", 3))
		players.append({
			"id": i, "is_human": i == 0, "character_id": cid,
			"name_key": "character.%s.name" % cid,
			"cash": start_cash, "debt": 0, "items": [], "position": 0,
			"detained": null, "eliminated": false, "turns_taken": 0,
			"active_cooldown": 0, "active_uses_left": uses,
			"used_item_this_turn": false, "used_active_this_turn": false,
			"trade_proposals_this_turn": 0, "consecutive_doubles": 0,
			"active_blocked_turns": 0, "emergency_loan": null,
			"statuses": _default_statuses(),
			"stats": {"rents_paid": 0, "rents_collected": 0, "properties_bought": 0, "upgrades": 0, "cards_drawn": 0, "items_used": 0, "skills_used": 0, "loans_taken": 0, "interest_total": 0},
		})
	var props: Dictionary = {}
	for ti_v in (data_in.get("property_tile_indices") as Array):
		var ti := int(ti_v)
		props[str(ti)] = _default_prop_state(ti)
	var merchant: Dictionary = {}
	for iid_v in (data_in.get("item_order") as Array):
		merchant[str(iid_v)] = 0
	var boosts: Dictionary = {}
	for dist_v in (data_in.get("districts") as Array):
		if dist_v is Dictionary:
			boosts[str(dist_v.get("id", ""))] = null
	s.state = {
		"schema_version": int(dconf.get("schema_version", 1)),
		"config": {"player_count": pc, "human_index": 0, "character_ids": chars.duplicate(), "difficulty": str(config.get("difficulty", "normal")), "seed": seed_val},
		"seed": seed_val, "rng_state": _hash32(seed_val),
		"phase": "waiting_roll", "round_number": 1, "turn_count": 0, "lap_count": 0,
		"current_player_index": 0, "players": players, "properties": props,
		"district_boosts": boosts, "merchant_stock": merchant,
		"decks": {
			"chance": {"draw_pile": [], "discard": []},
			"destiny": {"draw_pile": [], "discard": []},
		},
		"pending": null, "hospital_skip": false, "must_end_turn": false,
		"winner_id": -1, "finish_reason": "", "rankings": [],
		"last_dice": [0, 0], "last_move_total": 0, "last_roll_purpose": "",
		"flow": {"next_decision_id": 1, "double": false, "elimination_order": [], "card_chain": 0},
	}
	for deck in ["chance", "destiny"]:
		var pile: Array = ((data_in.get("card_ids_by_deck") as Dictionary).get(deck, []) as Array).duplicate()
		s._shuffle(pile)
		(s.state["decks"] as Dictionary)[deck] = {"draw_pile": pile, "discard": []}
	s._ev.append({"type": "GameStarted", "seed": seed_val, "player_count": pc, "human_index": 0, "difficulty": str(config.get("difficulty", "normal")), "player_ids": _ids_of(players), "character_ids": chars.duplicate()})
	s._start_turn(0)
	s._ev.clear()
	return s


static func _ids_of(players: Array) -> Array:
	var out: Array = []
	for p in players:
		out.append(int(p.get("id", -1)))
	return out


static func from_state(state_in: Dictionary, data_in: RefCounted) -> RefCounted:
	var s: RefCounted = new()
	s.data = data_in
	s._ev = []
	if data_in == null:
		s.load_error = "invalid_state:null_data"
		s.state = state_in.duplicate(true)
		return s
	var derrs: Array = data_in.get("errors") as Array
	if not derrs.is_empty():
		s.load_error = "invalid_state:invalid_data"
		s.state = state_in.duplicate(true)
		return s
	var st: Dictionary = state_in.duplicate(true)
	var err := _validate_state_shape(st, data_in)
	if err != "":
		s.load_error = err
		s.state = st
		return s
	_normalize_state(st, data_in)
	s.state = st
	s.load_error = ""
	return s


static func _validate_state_shape(st: Dictionary, data_in: RefCounted) -> String:
	if int(st.get("schema_version", -1)) != int((data_in.get("config") as Dictionary).get("schema_version", 1)):
		return "unsupported_version"
	for k in ["config", "seed", "rng_state", "phase", "round_number", "turn_count", "current_player_index", "players", "properties", "decks", "pending", "merchant_stock"]:
		if not st.has(k):
			return "invalid_state:missing_" + k
	if int(st.get("rng_state", 0)) == 0:
		return "invalid_state:rng_state_zero"
	var phase := str(st.get("phase", ""))
	if not _PHASES.has(phase):
		return "invalid_state:phase"
	var cfg: Dictionary = st["config"] if st.get("config", null) is Dictionary else {}
	var pc := int(cfg.get("player_count", 0))
	var players: Array = st["players"] if st.get("players", null) is Array else []
	if pc < 2 or pc > 4 or players.size() != pc:
		return "invalid_state:player_count"
	var chars_seen := {}
	var chars_cfg: Array = cfg.get("character_ids", []) if cfg.get("character_ids", null) is Array else []
	for i in range(players.size()):
		var p = players[i]
		if not (p is Dictionary):
			return "invalid_state:player_not_dict"
		if int(p.get("id", -1)) != i:
			return "invalid_state:player_id_order"
		var cid := str(p.get("character_id", ""))
		if not (data_in.get("characters") as Dictionary).has(cid) or chars_seen.has(cid):
			return "invalid_state:character"
		chars_seen[cid] = true
		if chars_cfg.size() == pc and str(chars_cfg[i]) != cid:
			return "invalid_state:character_config_mismatch"
		if int(p.get("cash", -1)) < 0 or int(p.get("debt", -1)) < 0:
			return "invalid_state:negative_money"
		var pos := int(p.get("position", -1))
		var board_n := (data_in.get("board") as Array).size()
		if pos < 0 or (board_n > 0 and pos >= board_n):
			return "invalid_state:position"
		var items: Array = p.get("items", []) if p.get("items", null) is Array else []
		if items.size() > int((data_in.get("config") as Dictionary).get("inventory_capacity", 4)):
			return "invalid_state:inventory"
		for it in items:
			if not (data_in.get("items") as Dictionary).has(str(it)):
				return "invalid_state:item_unknown"
		var det = p.get("detained", null)
		if det != null:
			if not (det is Dictionary) or not ["jail", "island", "hospital"].has(str(det.get("kind", ""))) or int(det.get("turns_left", -1)) < 0:
				return "invalid_state:detained"
	var props_state: Dictionary = st["properties"] if st.get("properties", null) is Dictionary else {}
	var expected_props: Dictionary = data_in.get("properties") as Dictionary
	if props_state.size() != expected_props.size():
		return "invalid_state:properties_count"
	for pid in expected_props.keys():
		if not props_state.has(str(pid)):
			return "invalid_state:property_missing:" + str(pid)
		var ps: Dictionary = props_state[str(pid)]
		var lvl := int(ps.get("level", 0))
		if lvl < 0 or lvl > 3:
			return "invalid_state:property_level"
		var owner := int(ps.get("owner_id", -1))
		if owner < -1 or owner >= pc:
			return "invalid_state:property_owner"
		if bool(ps.get("mortgaged", false)) and lvl != 0:
			return "invalid_state:property_mortgaged_level"
		if ps.has("upgrade_unlocked") and not (ps["upgrade_unlocked"] is bool):
			return "invalid_state:property_upgrade_unlocked"
		if bool(ps.get("upgrade_unlocked", false)) and owner < 0:
			return "invalid_state:property_upgrade_unlocked_unowned"
	var decks: Dictionary = st["decks"] if st.get("decks", null) is Dictionary else {}
	var all_cards: Dictionary = data_in.get("cards") as Dictionary
	for deck in ["chance", "destiny"]:
		if not decks.has(deck) or not (decks[deck] is Dictionary):
			return "invalid_state:deck"
		for pile_key in ["draw_pile", "discard"]:
			var pile: Array = decks[deck].get(pile_key, []) if decks[deck].get(pile_key, null) is Array else []
			for cid2 in pile:
				if not all_cards.has(str(cid2)) or str((all_cards[str(cid2)] as Dictionary).get("deck", "")) != deck:
					return "invalid_state:deck_card"
	var pending = st.get("pending", null)
	if phase == "awaiting_decision" and pending == null:
		return "invalid_state:pending_missing"
	if phase != "awaiting_decision" and pending != null and phase != "finished":
		return "invalid_state:pending_unexpected"
	if pending != null:
		if not (pending is Dictionary):
			return "invalid_state:pending_not_dict"
		if not _PENDING_TYPES.has(str(pending.get("type", ""))):
			return "invalid_state:pending_type"
		var pp := int(pending.get("player_id", -1))
		if pp < 0 or pp >= pc or bool(players[pp].get("eliminated", false)):
			return "invalid_state:pending_player"
		if not pending.has("decision_id"):
			return "invalid_state:pending_decision_id"
	var cur := int(st.get("current_player_index", -1))
	if cur < 0 or cur >= pc:
		return "invalid_state:current_player"
	if phase != "finished" and bool(players[cur].get("eliminated", false)):
		return "invalid_state:current_eliminated"
	if phase == "finished":
		var rankings: Array = st.get("rankings", []) if st.get("rankings", null) is Array else []
		if rankings.is_empty() or int(st.get("winner_id", -1)) < 0:
			return "invalid_state:finished_rankings"
	if int(st.get("round_number", 0)) < 1 or int(st.get("turn_count", -1)) < 0:
		return "invalid_state:counters"
	return ""


static func _normalize_state(st: Dictionary, data_in: RefCounted) -> void:
	var def_status := _default_statuses()
	var players: Array = st.get("players", [])
	var chars_dict: Dictionary = data_in.get("characters") as Dictionary
	for p in players:
		var cid := str(p.get("character_id", ""))
		var act: Dictionary = (chars_dict.get(cid, {}) as Dictionary).get("active", {}) if (chars_dict.get(cid, {}) is Dictionary and (chars_dict.get(cid, {}) as Dictionary).get("active", null) is Dictionary) else {}
		if not p.has("active_uses_left"):
			p["active_uses_left"] = int(act.get("uses", 3))
		if not p.has("active_cooldown"):
			p["active_cooldown"] = 0
		for k in ["used_item_this_turn", "used_active_this_turn"]:
			if not p.has(k):
				p[k] = false
		if not p.has("trade_proposals_this_turn"):
			p["trade_proposals_this_turn"] = 0
		if not p.has("consecutive_doubles"):
			p["consecutive_doubles"] = 0
		if not p.has("active_blocked_turns"):
			p["active_blocked_turns"] = 0
		if not p.has("emergency_loan"):
			p["emergency_loan"] = null
		if not p.has("eliminated"):
			p["eliminated"] = false
		if not p.has("turns_taken"):
			p["turns_taken"] = 0
		var stt: Dictionary = p.get("statuses", {}) if p.get("statuses", null) is Dictionary else {}
		for k in def_status.keys():
			if not stt.has(k):
				stt[k] = def_status[k]
		p["statuses"] = stt
		if not p.has("stats") or not (p["stats"] is Dictionary):
			p["stats"] = {"rents_paid": 0, "rents_collected": 0, "properties_bought": 0, "upgrades": 0, "cards_drawn": 0, "items_used": 0, "skills_used": 0, "loans_taken": 0, "interest_total": 0}
		if not p.has("name_key"):
			p["name_key"] = "character.%s.name" % cid
	var props_state: Dictionary = st.get("properties", {})
	for pid in props_state.keys():
		var ps: Dictionary = props_state[pid]
		var had_unlock := ps.has("upgrade_unlocked")
		var dflt := _default_prop_state(int(str(pid)))
		for k in dflt.keys():
			if not ps.has(k):
				ps[k] = dflt[k]
		if not had_unlock:
			# Pre-rule saves: an upgraded property was necessarily unlocked.
			ps["upgrade_unlocked"] = int(ps.get("level", 0)) > 0
		if int(ps.get("owner_id", -1)) < 0:
			ps["upgrade_unlocked"] = false
		props_state[pid] = ps
	st["properties"] = props_state
	if not st.has("district_boosts") or not (st["district_boosts"] is Dictionary):
		st["district_boosts"] = {}
	for dist_v in (data_in.get("districts") as Array):
		if dist_v is Dictionary and not (st["district_boosts"] as Dictionary).has(str(dist_v.get("id", ""))):
			(st["district_boosts"] as Dictionary)[str(dist_v.get("id", ""))] = null
	if not st.has("hospital_skip"):
		st["hospital_skip"] = false
	if not st.has("must_end_turn"):
		st["must_end_turn"] = false
	if not st.has("winner_id"):
		st["winner_id"] = -1
	if not st.has("finish_reason"):
		st["finish_reason"] = ""
	if not st.has("rankings"):
		st["rankings"] = []
	if not st.has("lap_count"):
		st["lap_count"] = 0
	if not st.has("last_dice"):
		st["last_dice"] = [0, 0]
	if not st.has("last_move_total"):
		st["last_move_total"] = 0
	if not st.has("last_roll_purpose"):
		st["last_roll_purpose"] = ""
	var flow: Dictionary = st.get("flow", {}) if st.get("flow", null) is Dictionary else {}
	if not flow.has("next_decision_id"):
		flow["next_decision_id"] = 1
	if not flow.has("double"):
		flow["double"] = false
	if not flow.has("elimination_order"):
		flow["elimination_order"] = []
	if not flow.has("card_chain"):
		flow["card_chain"] = 0
	st["flow"] = flow
	var merchant: Dictionary = st.get("merchant_stock", {}) if st.get("merchant_stock", null) is Dictionary else {}
	for iid_v in (data_in.get("item_order") as Array):
		if not merchant.has(str(iid_v)):
			merchant[str(iid_v)] = 0
	st["merchant_stock"] = merchant


func serialize() -> Dictionary:
	return state.duplicate(true)


func get_property_id_for_tile(tile_index: int) -> String:
	return str(data.call("get_property_id_for_tile", tile_index))


func _dconf() -> Dictionary:
	return data.get("config") as Dictionary


func _param_int(key: String, dflt: int) -> int:
	return int(_dconf().get(key, dflt))


func _param_float(key: String, dflt: float) -> float:
	return float(_dconf().get(key, dflt))


func _player(pid: int) -> Dictionary:
	var players: Array = state.get("players", [])
	if pid < 0 or pid >= players.size():
		return {}
	return players[pid]


func _statuses(pid: int) -> Dictionary:
	var p := _player(pid)
	var s: Dictionary = p.get("statuses", {}) if p.get("statuses", null) is Dictionary else {}
	p["statuses"] = s
	return s


func _prop_spec(pid: String) -> Dictionary:
	return (data.get("properties") as Dictionary).get(pid, {})


func _prop_state(pid: String) -> Dictionary:
	return (state.get("properties", {}) as Dictionary).get(pid, {})


func _owned_pids(pid: int) -> Array:
	var out: Array = []
	var props: Dictionary = state.get("properties", {})
	var keys := props.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	for k in keys:
		if int((props[k] as Dictionary).get("owner_id", -1)) == pid:
			out.append(str(k))
	return out


func _property_market_value(pid: String) -> int:
	var spec := _prop_spec(pid)
	var ps := _prop_state(pid)
	var base := int(spec.get("price", 0)) + int(spec.get("upgrade_cost", 0)) * int(ps.get("level", 0))
	if bool(ps.get("mortgaged", false)):
		return rhu(float(base) * 0.5)
	return base


func _total_assets(pid: int) -> int:
	var total := int(_player(pid).get("cash", 0))
	for k in _owned_pids(pid):
		total += _property_market_value(str(k))
	return total


func get_net_worth(player_id: int) -> int:
	var p := _player(player_id)
	if p.is_empty():
		return 0
	var nw := _total_assets(player_id) - int(p.get("debt", 0))
	var el = p.get("emergency_loan", null)
	if el is Dictionary:
		nw -= int(el.get("amount_due", 0))
	return nw


func get_available_credit(player_id: int) -> int:
	var p := _player(player_id)
	if p.is_empty():
		return 0
	var ratio := _param_float("loan_ratio_banker", 0.5) if str(p.get("character_id", "")) == "banker" else _param_float("loan_ratio_default", 0.4)
	var credit := int(floor(float(_total_assets(player_id)) * ratio)) - int(p.get("debt", 0))
	return maxi(0, credit)


func _rng_next() -> int:
	var x: int = int(state.get("rng_state", 0x9E3779B9)) & _MASK32
	x ^= (x << 13) & _MASK32
	x ^= x >> 17
	x ^= (x << 7) & _MASK32
	x &= _MASK32
	if x == 0:
		x = 0x9E3779B9
	state["rng_state"] = x
	return x


func _rand_below(n: int) -> int:
	if n <= 1:
		return 0
	return int(_rng_next() % n)


func _die() -> int:
	return _rand_below(6) + 1


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rand_below(i + 1)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _emit(ev: Dictionary) -> void:
	_ev.append(ev)


func _advance_decision_id() -> int:
	var flow: Dictionary = state.get("flow", {})
	var nid := int(flow.get("next_decision_id", 1))
	flow["next_decision_id"] = nid + 1
	state["flow"] = flow
	return nid


func _alive_ids() -> Array:
	var out: Array = []
	for p in (state.get("players", []) as Array):
		if not bool(p.get("eliminated", false)):
			out.append(int(p.get("id", -1)))
	return out


func _gain(pid: int, amount: int, reason: String, extra: Dictionary = {}) -> void:
	if amount <= 0 or pid < 0:
		return
	var p := _player(pid)
	p["cash"] = int(p.get("cash", 0)) + amount
	var ev := {"type": "MoneyGained", "player_id": pid, "amount": amount, "reason": reason}
	for k in extra.keys():
		ev[k] = extra[k]
	_emit(ev)


func _gain_with_passive(pid: int, amount: int, reason: String, effect: String, extra: Dictionary = {}) -> void:
	if amount <= 0:
		return
	var pev := {"type": "PassiveTriggered", "player_id": pid, "character_id": str(_player(pid).get("character_id", "")), "effect": effect, "amount": amount}
	for k in extra.keys():
		pev[k] = extra[k]
	_emit(pev)
	_gain(pid, amount, reason, extra)


func _pay(pid: int, amount_in: int, reason: String, creditor: int, involuntary: bool) -> int:
	var p := _player(pid)
	if p.is_empty() or bool(p.get("eliminated", false)) or amount_in <= 0:
		return 0
	var original := amount_in
	var amount := amount_in
	var stt := _statuses(pid)
	if involuntary and bool(stt.get("shield_active", false)):
		var saved := mini(amount, _param_int("shield_cap", 400))
		amount -= saved
		stt["shield_active"] = false
		_emit({"type": "ItemEffectTriggered", "player_id": pid, "item_id": "shield_token", "saved": saved, "reason": reason})
	if int(p.get("cash", 0)) >= amount:
		p["cash"] = int(p.get("cash", 0)) - amount
		if creditor >= 0 and not _player(creditor).is_empty():
			_player(creditor)["cash"] = int(_player(creditor).get("cash", 0)) + amount
		_emit({"type": "PaymentMade", "from": pid, "to": creditor, "amount": amount, "original_amount": original, "reason": reason, "absorbed": original - amount})
		return amount
	if involuntary and bool(stt.get("bankruptcy_protection_active", false)):
		stt["bankruptcy_protection_active"] = false
		var paid := maxi(0, int(p.get("cash", 0)) - 100)
		p["cash"] = int(p.get("cash", 0)) - paid
		if creditor >= 0 and not _player(creditor).is_empty():
			_player(creditor)["cash"] = int(_player(creditor).get("cash", 0)) + paid
		var forgiven := amount - paid
		_emit({"type": "PassiveTriggered", "player_id": pid, "character_id": "doctor", "effect": "bankruptcy_protection", "forgiven": forgiven, "amount": paid})
		_emit({"type": "PaymentMade", "from": pid, "to": creditor, "amount": paid, "original_amount": original, "reason": reason, "absorbed": forgiven + (original - amount)})
		return paid
	# forced disposal: buildings first (lowest tile first, one level at a time)
	while int(p.get("cash", 0)) < amount:
		var target_pid := ""
		for k in _owned_pids(pid):
			if int(_prop_state(str(k)).get("level", 0)) > 0:
				target_pid = str(k)
				break
		if target_pid == "":
			break
		var ps := _prop_state(target_pid)
		var spec := _prop_spec(target_pid)
		ps["level"] = int(ps.get("level", 0)) - 1
		var gain_amt := rhu(float(int(spec.get("upgrade_cost", 0))) * 0.5)
		p["cash"] = int(p.get("cash", 0)) + gain_amt
		_emit({"type": "BuildingSold", "player_id": pid, "property_id": target_pid, "level": int(ps["level"]), "amount": gain_amt, "forced": true})
	while int(p.get("cash", 0)) < amount:
		var target_pid2 := ""
		for k in _owned_pids(pid):
			var ps2 := _prop_state(str(k))
			if int(ps2.get("level", 0)) == 0 and not bool(ps2.get("mortgaged", false)):
				target_pid2 = str(k)
				break
		if target_pid2 == "":
			break
		var ps3 := _prop_state(target_pid2)
		var spec3 := _prop_spec(target_pid2)
		ps3["mortgaged"] = true
		var gain2 := int(spec3.get("mortgage_value", rhu(float(int(spec3.get("price", 0))) * 0.5)))
		p["cash"] = int(p.get("cash", 0)) + gain2
		_emit({"type": "PropertyMortgaged", "player_id": pid, "property_id": target_pid2, "amount": gain2, "forced": true})
	if int(p.get("cash", 0)) >= amount:
		p["cash"] = int(p.get("cash", 0)) - amount
		if creditor >= 0 and not _player(creditor).is_empty():
			_player(creditor)["cash"] = int(_player(creditor).get("cash", 0)) + amount
		_emit({"type": "PaymentMade", "from": pid, "to": creditor, "amount": amount, "original_amount": original, "reason": reason, "absorbed": original - amount})
		return amount
	var info := _bankrupt(pid, creditor, reason)
	if creditor >= 0:
		return int(info.get("cash_paid", 0)) + int(info.get("building_value", 0))
	return 0


func _reset_prop_after_bankrupt(ps: Dictionary, new_owner: int) -> void:
	ps["owner_id"] = new_owner
	ps["level"] = 0
	ps["mortgaged"] = false
	ps["upgrade_unlocked"] = false
	ps["rent_bonus_pct"] = 0
	ps["temporary_rent_bonus_pct"] = 0
	ps["temporary_rent_turns"] = 0
	ps["temporary_rent_applied_turn"] = 0
	ps["temporary_rent_owner_id"] = -1
	ps["protected_turns"] = 0
	ps["protected_blocks_upgrade"] = false
	ps["protected_applied_turn"] = 0
	ps["protected_caster_id"] = -1


func _bankrupt(pid: int, creditor: int, reason: String) -> Dictionary:
	var p := _player(pid)
	if p.is_empty() or bool(p.get("eliminated", false)):
		return {"cash_paid": 0, "building_value": 0}
	var owned := _owned_pids(pid)
	var cash_before := int(p.get("cash", 0))
	var building_value := 0
	var surcharge_due := 0
	for k in owned:
		var ks := str(k)
		var spec := _prop_spec(ks)
		var ps := _prop_state(ks)
		building_value += rhu(float(int(spec.get("upgrade_cost", 0)) * int(ps.get("level", 0))) * 0.5)
		surcharge_due += rhu(float(int(spec.get("price", 0)) + int(spec.get("upgrade_cost", 0)) * int(ps.get("level", 0))) * 0.2)
	var cash_paid := 0
	var surcharge_paid := 0
	var surcharge_waived := 0
	var creditor_valid := creditor >= 0 and not _player(creditor).is_empty() and not bool(_player(creditor).get("eliminated", false))
	if creditor_valid:
		cash_paid = cash_before
		_player(creditor)["cash"] = int(_player(creditor).get("cash", 0)) + cash_paid + building_value
		for k in owned:
			_reset_prop_after_bankrupt(_prop_state(str(k)), creditor)
		if str(p.get("character_id", "")) == "lawyer":
			surcharge_paid = mini(int(_player(creditor).get("cash", 0)), surcharge_due)
			_player(creditor)["cash"] = int(_player(creditor).get("cash", 0)) - surcharge_paid
			surcharge_waived = surcharge_due - surcharge_paid
			_emit({"type": "PassiveTriggered", "player_id": creditor, "character_id": "lawyer", "effect": "forced_acquisition_surcharge", "amount": surcharge_paid, "waived": surcharge_waived})
	else:
		cash_paid = cash_before
		for k in owned:
			_reset_prop_after_bankrupt(_prop_state(str(k)), -1)
	p["eliminated"] = true
	p["cash"] = 0
	p["debt"] = 0
	p["items"] = []
	p["detained"] = null
	p["emergency_loan"] = null
	var stt := _statuses(pid)
	stt["shield_active"] = false
	stt["bankruptcy_protection_active"] = false
	stt["salary_double"] = false
	stt["lucky_charm_active"] = false
	stt["loaded_dice_active"] = false
	stt["advantage"] = false
	stt["repair_immune"] = false
	var flow: Dictionary = state.get("flow", {})
	var order: Array = flow.get("elimination_order", []) if flow.get("elimination_order", null) is Array else []
	order.append(pid)
	flow["elimination_order"] = order
	state["flow"] = flow
	_emit({"type": "PlayerBankrupt", "player_id": pid, "creditor_id": creditor, "reason": reason, "transferred_property_ids": owned.duplicate(), "cash_paid": cash_paid, "building_value": building_value, "surcharge": surcharge_paid, "surcharge_waived": surcharge_waived})
	if state.get("pending", null) is Dictionary and int((state["pending"] as Dictionary).get("player_id", -99)) == pid:
		state["pending"] = null
	return {"cash_paid": cash_paid, "building_value": building_value, "surcharge": surcharge_paid}


func _check_insolvent(pid: int) -> bool:
	var p := _player(pid)
	if p.is_empty() or bool(p.get("eliminated", false)):
		return false
	if int(p.get("debt", 0)) > _total_assets(pid):
		_bankrupt(pid, -1, "insolvent")
		return true
	return false


func _compute_rankings() -> Array:
	var alive: Array = _alive_ids()
	var players: Array = state.get("players", [])
	var decorated: Array = []
	for pid_v in alive:
		var pid := int(pid_v)
		decorated.append({"id": pid, "nw": get_net_worth(pid), "cash": int(_player(pid).get("cash", 0)), "props": _owned_pids(pid).size()})
	decorated.sort_custom(func(a, b):
		if int(a["nw"]) != int(b["nw"]):
			return int(a["nw"]) > int(b["nw"])
		if int(a["cash"]) != int(b["cash"]):
			return int(a["cash"]) > int(b["cash"])
		if int(a["props"]) != int(b["props"]):
			return int(a["props"]) > int(b["props"])
		return int(a["id"]) < int(b["id"]))
	var out: Array = []
	for d in decorated:
		out.append(int(d["id"]))
	var flow: Dictionary = state.get("flow", {})
	var elim_order: Array = flow.get("elimination_order", []) if flow.get("elimination_order", null) is Array else []
	for i in range(elim_order.size() - 1, -1, -1):
		var epid := int(elim_order[i])
		if not out.has(epid) and bool((players[epid] as Dictionary).get("eliminated", false)):
			out.append(epid)
	for p in players:
		var pid2 := int(p.get("id", -1))
		if not out.has(pid2):
			out.append(pid2)
	return out


func _finish_game(reason: String) -> void:
	if str(state.get("phase", "")) == "finished":
		return
	var rankings := _compute_rankings()
	var winner := int(rankings[0]) if not rankings.is_empty() else -1
	var networths := {}
	for p in (state.get("players", []) as Array):
		networths[str(int(p.get("id", -1)))] = get_net_worth(int(p.get("id", -1)))
	state["phase"] = "finished"
	state["pending"] = null
	state["winner_id"] = winner
	state["finish_reason"] = reason
	state["rankings"] = rankings
	(state.get("flow", {}) as Dictionary)["double"] = false
	_emit({"type": "GameFinished", "winner_id": winner, "rankings": rankings.duplicate(), "reason": reason, "net_worths": networths})


func _detention_turns(kind: String, pid: int) -> int:
	var base := 2
	if kind == "hospital":
		base = _param_int("hospital_turns", 2)
	elif kind == "island":
		base = _param_int("island_turns", 2)
	else:
		base = _param_int("jail_turns", 2)
	if str(_player(pid).get("character_id", "")) == "firefighter":
		base = maxi(1, base - 1)
	return base


func _detain(pid: int, kind: String, source: String) -> void:
	var turns := _detention_turns(kind, pid)
	_player(pid)["detained"] = {"kind": kind, "turns_left": turns}
	_emit({"type": "Detained", "player_id": pid, "kind": kind, "turns_left": turns, "source": source})


func _release(pid: int, kind: String, reason: String) -> void:
	_player(pid)["detained"] = null
	_emit({"type": "Released", "player_id": pid, "kind": kind, "reason": reason})


func _start_turn(pid: int) -> void:
	state["current_player_index"] = pid
	state["hospital_skip"] = false
	state["must_end_turn"] = false
	(state.get("flow", {}) as Dictionary)["double"] = false
	state["turn_count"] = int(state.get("turn_count", 0)) + 1
	var p := _player(pid)
	p["turns_taken"] = int(p.get("turns_taken", 0)) + 1
	p["used_item_this_turn"] = false
	p["used_active_this_turn"] = false
	p["trade_proposals_this_turn"] = 0
	p["consecutive_doubles"] = 0
	var stt := _statuses(pid)
	stt["thief_stolen_this_turn"] = false
	stt["musician_tip_this_turn"] = false
	# emergency loan due
	var el = p.get("emergency_loan", null)
	if el is Dictionary and int(p.get("turns_taken", 0)) >= int(el.get("due_turns_taken", 0)):
		var due := int(el.get("amount_due", 345))
		p["emergency_loan"] = null
		_emit({"type": "EmergencyLoanDue", "player_id": pid, "amount": due})
		_pay(pid, due, "emergency_loan", -1, true)
		if bool(p.get("eliminated", false)):
			_emit({"type": "TurnSkipped", "player_id": pid, "reason": "bankrupt"})
			_goto_next_player()
			return
	var det = p.get("detained", null)
	if det is Dictionary:
		if str(det.get("kind", "")) == "hospital":
			var left := int(det.get("turns_left", 0)) - 1
			if left <= 0:
				_release(pid, "hospital", "served")
				state["phase"] = "waiting_roll"
			else:
				det["turns_left"] = left
				state["hospital_skip"] = true
				state["phase"] = "awaiting_action"
		else:
			state["phase"] = "waiting_roll"
	else:
		state["phase"] = "waiting_roll"
	_emit({"type": "TurnStarted", "player_id": pid, "round_number": int(state.get("round_number", 1)), "turn_count": int(state.get("turn_count", 0))})


func _next_alive_after(pid: int) -> Dictionary:
	var alive: Array = _alive_ids()
	if alive.is_empty():
		return {"pid": -1, "wrapped": true}
	for v in alive:
		if int(v) > pid:
			return {"pid": int(v), "wrapped": false}
	return {"pid": int(alive[0]), "wrapped": true}


func _goto_next_player() -> void:
	if str(state.get("phase", "")) == "finished":
		return
	var alive: Array = _alive_ids()
	if alive.size() <= 1:
		_finish_game("last_player_standing")
		return
	var cur := int(state.get("current_player_index", 0))
	var nxt := _next_alive_after(cur)
	if bool(nxt.get("wrapped", false)):
		if int(state.get("round_number", 1)) >= _param_int("max_rounds", 60):
			_finish_game("round_limit")
			return
		state["round_number"] = int(state.get("round_number", 1)) + 1
	_start_turn(int(nxt["pid"]))


func _countdown_effects(pid: int) -> void:
	var tc := int(state.get("turn_count", 0))
	var stt := _statuses(pid)
	var pairs := [["photo_penalty_turns", "photo_penalty_applied", "photo_penalty"], ["musician_penalty_turns", "musician_penalty_applied", "musician_penalty"], ["active_blocked_turns", "active_blocked_applied", "active_blocked"]]
	for pr in pairs:
		var turns_key := str(pr[0])
		var applied_key := str(pr[1])
		if int(stt.get(turns_key, 0)) > 0 and tc > int(stt.get(applied_key, 0)):
			stt[turns_key] = int(stt.get(turns_key, 0)) - 1
			if int(stt[turns_key]) == 0:
				_emit({"type": "TurnEffectExpired", "player_id": pid, "effect": str(pr[2])})
	var stall = stt.get("stall_bonus", null)
	if stall is Dictionary and int(stall.get("turns_left", 0)) > 0 and tc > int(stall.get("applied_turn", 0)):
		stall["turns_left"] = int(stall.get("turns_left", 0)) - 1
		if int(stall["turns_left"]) <= 0:
			stt["stall_bonus"] = null
			_emit({"type": "TurnEffectExpired", "player_id": pid, "effect": "stall_bonus"})
	var props: Dictionary = state.get("properties", {})
	for k in props.keys():
		var ps: Dictionary = props[k]
		if int(ps.get("temporary_rent_turns", 0)) > 0 and int(ps.get("temporary_rent_owner_id", -99)) == pid and tc > int(ps.get("temporary_rent_applied_turn", 0)):
			ps["temporary_rent_turns"] = int(ps.get("temporary_rent_turns", 0)) - 1
			if int(ps["temporary_rent_turns"]) <= 0:
				ps["temporary_rent_bonus_pct"] = 0
				ps["temporary_rent_owner_id"] = -1
				_emit({"type": "TurnEffectExpired", "player_id": pid, "effect": "temporary_rent_bonus", "property_id": str(k)})
		if int(ps.get("protected_turns", 0)) > 0 and int(ps.get("protected_caster_id", -99)) == pid and tc > int(ps.get("protected_applied_turn", 0)):
			ps["protected_turns"] = int(ps.get("protected_turns", 0)) - 1
			if int(ps["protected_turns"]) <= 0:
				ps["protected_blocks_upgrade"] = false
				ps["protected_caster_id"] = -1
				_emit({"type": "TurnEffectExpired", "player_id": pid, "effect": "property_protected", "property_id": str(k)})
	var boosts: Dictionary = state.get("district_boosts", {})
	for dk in boosts.keys():
		var b = boosts[dk]
		if b is Dictionary and int(b.get("owner_player_id", -99)) == pid and tc > int(b.get("applied_turn", 0)) and int(b.get("turns_left", 0)) > 0:
			b["turns_left"] = int(b.get("turns_left", 0)) - 1
			if int(b["turns_left"]) <= 0:
				boosts[dk] = null
				_emit({"type": "TurnEffectExpired", "player_id": pid, "effect": "district_boost", "district_id": str(dk)})


func _finish_current_turn() -> void:
	var pid := int(state.get("current_player_index", 0))
	var p := _player(pid)
	if not bool(state.get("hospital_skip", false)):
		_countdown_effects(pid)
	p["active_cooldown"] = maxi(0, int(p.get("active_cooldown", 0)) - 1)
	p["consecutive_doubles"] = 0
	state["hospital_skip"] = false
	state["must_end_turn"] = false
	(state.get("flow", {}) as Dictionary)["double"] = false
	_emit({"type": "TurnEnded", "player_id": pid})
	_goto_next_player()


func _advance_after_elimination() -> void:
	var pid := int(state.get("current_player_index", 0))
	_emit({"type": "TurnEnded", "player_id": pid})
	state["hospital_skip"] = false
	state["must_end_turn"] = false
	(state.get("flow", {}) as Dictionary)["double"] = false
	_goto_next_player()


func _pass_start(pid: int) -> void:
	var p := _player(pid)
	state["lap_count"] = int(state.get("lap_count", 0)) + 1
	var cash_before := int(p.get("cash", 0))
	var stt := _statuses(pid)
	var base := _param_int("salary", 200)
	var doubled := false
	if bool(stt.get("salary_double", false)):
		base *= 2
		doubled = true
		stt["salary_double"] = false
	p["cash"] = cash_before + base
	_emit({"type": "SalaryCollected", "player_id": pid, "base": _param_int("salary", 200), "amount": base, "doubled": doubled})
	var cid := str(p.get("character_id", ""))
	var owned := _owned_pids(pid)
	if cid == "investor":
		_gain_with_passive(pid, mini(120, 12 * owned.size()), "investor_salary", "investor_salary")
	elif cid == "farmer":
		var cnt := 0
		for k in owned:
			if int(_prop_state(str(k)).get("level", 0)) <= 1:
				cnt += 1
		_gain_with_passive(pid, mini(160, 20 * cnt), "farmer_salary", "farmer_salary")
	elif cid == "postman":
		_gain_with_passive(pid, 25, "postman_salary", "postman_salary")
	elif cid == "banker":
		_gain_with_passive(pid, mini(_param_int("banker_savings_cap", 100), rhu(float(cash_before) * _param_float("banker_savings_rate", 0.05))), "banker_savings", "banker_savings")
	if int(p.get("debt", 0)) > 0:
		var rate := _param_float("loan_rate_banker", 0.05) if cid == "banker" else _param_float("loan_rate_default", 0.10)
		var interest := rhu(float(int(p.get("debt", 0))) * rate)
		p["debt"] = int(p.get("debt", 0)) + interest
		var stats: Dictionary = p.get("stats", {})
		stats["interest_total"] = int(stats.get("interest_total", 0)) + interest
		_emit({"type": "InterestCharged", "player_id": pid, "rate": rate, "interest": interest, "new_debt": int(p["debt"])})
		if int(p.get("debt", 0)) > _total_assets(pid):
			_bankrupt(pid, -1, "insolvent")


func _thief_passive_check(pid: int, entered_tile: int) -> void:
	if str(_player(pid).get("character_id", "")) != "thief":
		return
	var stt := _statuses(pid)
	if bool(stt.get("thief_stolen_this_turn", false)):
		return
	for other in (state.get("players", []) as Array):
		var oid := int(other.get("id", -1))
		if oid == pid or bool(other.get("eliminated", false)) or int(other.get("position", -1)) != entered_tile:
			continue
		if str(other.get("character_id", "")) == "police":
			continue
		var amt := mini(15, int(other.get("cash", 0)))
		if amt <= 0:
			continue
		other["cash"] = int(other.get("cash", 0)) - amt
		_player(pid)["cash"] = int(_player(pid).get("cash", 0)) + amt
		stt["thief_stolen_this_turn"] = true
		_emit({"type": "PassiveTriggered", "player_id": pid, "character_id": "thief", "effect": "thief_steal", "from": oid, "amount": amt})
		_emit({"type": "MoneyTransferred", "from": oid, "to": pid, "amount": amt, "reason": "thief_steal"})
		return


func _nexts_of(idx: int) -> Array:
	var by: Dictionary = data.get("board_by_index") as Dictionary
	var tile: Dictionary = by.get(idx, {})
	var nx = tile.get("next", null)
	if nx is Array and not (nx as Array).is_empty():
		var out: Array = []
		for v in (nx as Array):
			out.append(int(v))
		return out
	var n := (data.get("board") as Array).size()
	return [(idx + 1) % maxi(1, n)]


func _first_tile_of_type(ttype: String) -> int:
	var by2: Dictionary = data.get("board_by_index") as Dictionary
	for i in range(by2.size()):
		var t: Dictionary = by2.get(i, {})
		if str(t.get("type", "")) == ttype:
			return i
	return -1


func _airport_dests() -> Array:
	var dests: Array = data.get("airport_destinations") as Array
	if dests.is_empty():
		return _FALLBACK_AIRPORT_DESTS.duplicate()
	var out: Array = []
	for v in dests:
		out.append(int(v))
	return out


func _facility_tiles() -> Array:
	var out2: Array = []
	for v in (data.get("facility_tile_indices") as Array):
		out2.append(int(v))
	return out2


func _create_fork_pending(pid: int, from_pos: int, nexts: Array, remaining: int, step: int, total: int, is_double: bool, from_card: bool) -> void:
	var options: Array = []
	for nx_v in nexts:
		var nx := int(nx_v)
		var preview: Array = []
		var cur := nx
		for k in 4:
			preview.append(cur)
			var nn := _nexts_of(cur)
			if nn.is_empty():
				break
			cur = int(nn[0])
		options.append({"next_index": nx, "preview": preview})
	_create_pending({"type": "fork_choice", "player_id": pid, "tile_index": from_pos, "options": options,
		"remaining_steps": remaining, "step_index": step, "total_steps": total,
		"is_double": is_double, "from_card": from_card})


func _move_steps(pid: int, steps: int, start_step: int = 1, forced_first: int = -1, forced_path: Array = [], is_double: bool = false, from_card: bool = false) -> String:
	var p := _player(pid)
	var total := start_step + steps - 1
	var step := start_step
	var remaining := steps
	var first := true
	while remaining > 0:
		if bool(p.get("eliminated", false)):
			return "eliminated"
		var from_pos := int(p.get("position", 0))
		var nexts := _nexts_of(from_pos)
		var to_pos := int(nexts[0]) if not nexts.is_empty() else from_pos
		if first and forced_first >= 0:
			to_pos = forced_first
		elif not forced_path.is_empty():
			var pi := step - start_step
			if pi >= 0 and pi < forced_path.size():
				to_pos = int(forced_path[pi])
		elif nexts.size() > 1:
			_create_fork_pending(pid, from_pos, nexts, remaining, step, total, is_double, from_card)
			return "fork"
		first = false
		p["position"] = to_pos
		_emit({"type": "PawnStepped", "player_id": pid, "from": from_pos, "to": to_pos, "step": step, "total_steps": total})
		_thief_passive_check(pid, to_pos)
		if to_pos == 0:
			_pass_start(pid)
			if bool(p.get("eliminated", false)):
				return "eliminated"
		remaining -= 1
		step += 1
	return "done"


func _bfs_path_to_facility(pid: int) -> Array:
	# Shortest directed path (tiles after the start, including destination) to the
	# nearest facility tile; used by the tour-guide skill (forced route, no fork pause).
	var start := int(_player(pid).get("position", 0))
	var facs := _facility_tiles()
	if facs.is_empty():
		return []
	var prev := {start: -1}
	var queue: Array = [start]
	var found := -1
	while not queue.is_empty() and found < 0:
		var cur := int(queue.pop_front())
		for nv in _nexts_of(cur):
			var nb := int(nv)
			if prev.has(nb):
				continue
			prev[nb] = cur
			if facs.has(nb):
				found = nb
				break
			queue.append(nb)
	if found < 0:
		return []
	var path: Array = []
	var c := found
	while c != start and c >= 0:
		path.push_front(c)
		c = int(prev.get(c, -1))
	return path


func _facility_and_special_passives(pid: int, tile_index: int, tile_type: String) -> void:
	var cid := str(_player(pid).get("character_id", ""))
	if _facility_tiles().has(tile_index):
		if cid == "tour_guide":
			_gain_with_passive(pid, 25, "facility_bonus", "tour_guide_facility")
		elif cid == "photographer":
			_gain_with_passive(pid, 35, "facility_bonus", "photographer_facility")
	if (tile_type == "airport" or tile_type == "rest") and cid == "pilot":
		_gain_with_passive(pid, 60, "pilot_facility", "pilot_facility")
	if tile_type != "property" and tile_index != 0:
		if cid == "vendor":
			_gain_with_passive(pid, 15, "vendor_special", "vendor_own_bonus")
		elif cid == "postman":
			_gain_with_passive(pid, 10, "postman_special", "postman_special")


func _musician_tip(pid: int, owner: int) -> void:
	if str(_player(pid).get("character_id", "")) != "musician" or owner == pid or owner < 0:
		return
	var stt := _statuses(pid)
	if bool(stt.get("musician_tip_this_turn", false)):
		return
	stt["musician_tip_this_turn"] = true
	_gain_with_passive(pid, 10, "musician_tip", "musician_tip")


func _create_pending(pend: Dictionary) -> void:
	var did := _advance_decision_id()
	pend["decision_id"] = did
	state["pending"] = pend
	state["phase"] = "awaiting_decision"
	var ev := {"type": "DecisionRequested", "decision_id": did, "decision_type": str(pend.get("type", "")), "player_id": int(pend.get("player_id", -1))}
	for k in pend.keys():
		if k not in ["type", "decision_id", "player_id"]:
			ev[k] = (pend[k] as Variant).duplicate(true) if pend[k] is Array or pend[k] is Dictionary else pend[k]
	_emit(ev)


func _set_resume(is_double: bool, from_card: bool) -> void:
	var flow: Dictionary = state.get("flow", {})
	flow["resume_double"] = is_double
	flow["resume_from_card"] = from_card
	state["flow"] = flow


func _resolve_property_tile(pid: int, tile_index: int, ctx: Dictionary) -> String:
	var prop_id := get_property_id_for_tile(tile_index)
	var ps := _prop_state(prop_id)
	var spec := _prop_spec(prop_id)
	var owner := int(ps.get("owner_id", -1))
	var p := _player(pid)
	if owner == -1:
		if int(ps.get("protected_turns", 0)) > 0:
			return "done"
		var price := int(spec.get("price", 0))
		var discounted := false
		if str(p.get("character_id", "")) == "agent":
			price = rhu(float(price) * 0.9)
			discounted = true
		_set_resume(bool(ctx.get("is_double", false)), bool(ctx.get("from_card", false)))
		_create_pending({"type": "buy_property", "player_id": pid, "tile_index": tile_index, "property_id": prop_id, "price": price, "discounted": discounted})
		return "pending"
	if owner == pid:
		if not bool(ps.get("upgrade_unlocked", false)):
			ps["upgrade_unlocked"] = true
			_emit({"type": "PropertyUpgradeUnlocked", "player_id": pid, "property_id": prop_id, "tile_index": tile_index})
		var cid := str(p.get("character_id", ""))
		if cid == "vendor":
			_gain_with_passive(pid, 15, "vendor_own", "vendor_own_bonus")
		elif cid == "chef":
			_gain_with_passive(pid, 20, "chef_own", "chef_own_bonus")
		return "done"
	# opponent property
	var owner_p := _player(owner)
	if bool(ps.get("mortgaged", false)):
		_musician_tip(pid, owner)
		return "done"
	if owner_p.is_empty() or bool(owner_p.get("eliminated", false)) or owner_p.get("detained", null) != null:
		_emit({"type": "RentWaived", "player_id": owner, "tenant_id": pid, "property_id": prop_id, "reason": "owner_detained"})
		_musician_tip(pid, owner)
		return "done"
	var level := int(ps.get("level", 0))
	var rent_levels: Array = spec.get("rent_levels", [0, 0, 0, 0])
	var base_rent := int(rent_levels[clampi(level, 0, 3)])
	var pct := 0
	var district := str(spec.get("district_id", ""))
	var district_tiles: Array = (data.get("district_tiles") as Dictionary).get(district, [])
	var full_district := true
	if not district_tiles.is_empty():
		for ti_v in district_tiles:
			var dps := _prop_state(str(int(ti_v)))
			if int(dps.get("owner_id", -1)) != owner or bool(dps.get("mortgaged", false)):
				full_district = false
				break
	else:
		full_district = false
	if full_district:
		pct += _param_int("full_district_bonus_pct", 50)
	var owner_cid := str(owner_p.get("character_id", ""))
	if owner_cid == "designer" and level >= 2:
		pct += 15
	if owner_cid == "painter":
		pct += 10
	pct += int(ps.get("rent_bonus_pct", 0))
	if int(ps.get("temporary_rent_turns", 0)) > 0:
		pct += int(ps.get("temporary_rent_bonus_pct", 0))
	var boost = (state.get("district_boosts", {}) as Dictionary).get(district, null)
	if boost is Dictionary and int(boost.get("turns_left", 0)) > 0:
		pct += int(boost.get("pct", 0))
	var rent := rhu(float(base_rent) * (1.0 + float(pct) / 100.0))
	var after_bonus := rent
	var cash_before := int(p.get("cash", 0))
	var payer_cid := str(p.get("character_id", ""))
	if payer_cid == "tour_guide":
		rent = rhu(float(rent) * 0.9)
	if payer_cid == "doctor" and rent * 10 > cash_before * 3:
		rent = rhu(float(rent) * 0.8)
	var discount_amt := after_bonus - rent
	var flat := 0
	var owner_stt := _statuses(owner)
	var stall = owner_stt.get("stall_bonus", null)
	if stall is Dictionary and int(stall.get("turns_left", 0)) > 0:
		flat = int(stall.get("amount", 0))
		rent += flat
	var breakdown := {"base": base_rent, "pct_total": pct, "after_bonus": after_bonus, "discount": discount_amt, "flat": flat, "payer_id": pid, "level": level, "district_id": district, "full_district": full_district}
	var paid := 0
	if rent > 0:
		paid = _pay(pid, rent, "rent", owner, true)
		_emit({"type": "RentPaid", "from": pid, "to": owner, "property_id": prop_id, "amount": paid, "breakdown": breakdown})
		var ps_stats: Dictionary = p.get("stats", {})
		ps_stats["rents_paid"] = int(ps_stats.get("rents_paid", 0)) + paid
		var os_stats: Dictionary = owner_p.get("stats", {})
		os_stats["rents_collected"] = int(os_stats.get("rents_collected", 0)) + paid
	if bool(p.get("eliminated", false)):
		return "eliminated"
	_musician_tip(pid, owner)
	return "done"


func _resolve_tile(pid: int, tile_index: int, ctx: Dictionary) -> String:
	var tile := (data.get("board_by_index") as Dictionary).get(tile_index, {}) as Dictionary
	var tile_type := str(tile.get("type", ""))
	_emit({"type": "TileResolved", "player_id": pid, "tile_index": tile_index, "tile_type": tile_type})
	var p := _player(pid)
	if tile_type == "property":
		return _resolve_property_tile(pid, tile_index, ctx)
	_facility_and_special_passives(pid, tile_index, tile_type)
	match tile_type:
		"start":
			return "done"
		"bank":
			_gain(pid, _param_int("bank_dividend", 50), "bank_dividend")
			return "done"
		"airport":
			_set_resume(bool(ctx.get("is_double", false)), bool(ctx.get("from_card", false)))
			var free := str(p.get("character_id", "")) == "pilot"
			var fee := 0 if free else _param_int("airport_fee", 60)
			_emit({"type": "AirportFlightOffered", "player_id": pid, "fee": fee, "destinations": _airport_dests(), "free": free})
			_create_pending({"type": "airport_flight", "player_id": pid, "tile_index": tile_index, "fee": fee, "destinations": _airport_dests(), "free": free})
			return "pending"
		"merchant":
			var stock: Dictionary = state.get("merchant_stock", {})
			for iid in items_keys():
				stock[str(iid)] = _param_int("merchant_stock_per_item", 2)
			state["merchant_stock"] = stock
			_emit({"type": "MerchantStockRefreshed", "player_id": pid, "stock": stock.duplicate(true)})
			_emit({"type": "MerchantVisited", "player_id": pid, "stock": stock.duplicate(true)})
			return "done"
		"hospital":
			_detain(pid, "hospital", "tile")
			return "detained"
		"jail":
			return "done"
		"island":
			_detain(pid, "island", "tile")
			return "detained"
		"tax":
			_pay(pid, _param_int("tax_amount", 100), "tax", -1, true)
			return "eliminated" if bool(p.get("eliminated", false)) else "done"
		"rest":
			return "done"
		"chance":
			return _draw_card(pid, "chance", ctx)
		"destiny":
			return _draw_card(pid, "destiny", ctx)
	return "done"


func items_keys() -> Array:
	return (data.get("item_order") as Array).duplicate()


func _after_movement(pid: int, ctx: Dictionary) -> void:
	if str(state.get("phase", "")) == "finished":
		return
	var p := _player(pid)
	if bool(p.get("eliminated", false)):
		state["pending"] = null
		_advance_after_elimination()
		return
	var outcome := str(ctx.get("outcome", "done"))
	if outcome == "detained" or (outcome == "done" and p.get("detained", null) != null and bool(ctx.get("detain_ends", false))):
		_finish_current_turn()
		return
	if state.get("pending", null) != null:
		state["phase"] = "awaiting_decision"
		return
	if bool(ctx.get("is_double", false)) and not bool(ctx.get("from_card", false)):
		state["phase"] = "waiting_roll"
		(state.get("flow", {}) as Dictionary)["double"] = true
		return
	state["phase"] = "awaiting_action"
	(state.get("flow", {}) as Dictionary)["double"] = false


func _draw_card(pid: int, deck: String, ctx: Dictionary) -> String:
	return _draw_card_inner(pid, deck, ctx, true)


func _draw_card_inner(pid: int, deck: String, ctx: Dictionary, allow_redo: bool) -> String:
	var decks: Dictionary = state.get("decks", {})
	var deck_state: Dictionary = decks.get(deck, {"draw_pile": [], "discard": []})
	var draw_pile: Array = deck_state.get("draw_pile", [])
	var discard: Array = deck_state.get("discard", [])
	if draw_pile.is_empty():
		draw_pile = discard.duplicate()
		discard.clear()
		_shuffle(draw_pile)
		_emit({"type": "DeckReshuffled", "deck": deck})
	if draw_pile.is_empty():
		return "done"
	var card_id := str(draw_pile[0])
	draw_pile.remove_at(0)
	deck_state["draw_pile"] = draw_pile
	deck_state["discard"] = discard
	decks[deck] = deck_state
	state["decks"] = decks
	var card: Dictionary = (data.get("cards") as Dictionary).get(card_id, {})
	_emit({"type": "CardDrawn", "player_id": pid, "deck": deck, "card_id": card_id})
	var p := _player(pid)
	var stats: Dictionary = p.get("stats", {})
	stats["cards_drawn"] = int(stats.get("cards_drawn", 0)) + 1
	var stt := _statuses(pid)
	var negative := bool(card.get("negative", false))
	if allow_redo and negative and str(p.get("character_id", "")) == "fortune_teller" and int(stt.get("fortune_redo_used_lap", -1)) != int(state.get("lap_count", 0)):
		stt["fortune_redo_used_lap"] = int(state.get("lap_count", 0))
		_emit({"type": "CardDiscarded", "deck": deck, "card_id": card_id, "reason": "fortune_redo"})
		_push_discard(deck, card_id)
		return _draw_card_inner(pid, deck, ctx, false)
	if negative and bool(stt.get("lucky_charm_active", false)):
		stt["lucky_charm_active"] = false
		_emit({"type": "CardEffectNegated", "player_id": pid, "card_id": card_id, "source": "lucky_charm"})
		_emit({"type": "ItemEffectTriggered", "player_id": pid, "item_id": "lucky_charm", "card_id": card_id})
		_emit({"type": "CardDiscarded", "deck": deck, "card_id": card_id, "reason": "lucky_charm"})
		_push_discard(deck, card_id)
		return "done"
	var effect: Dictionary = card.get("effect", {}) if card.get("effect", null) is Dictionary else {}
	if str(effect.get("type", "")) == "choice":
		_set_resume(false, true)
		var opts: Array = []
		for o in (effect.get("options", []) as Array):
			opts.append({"id": str(o.get("id", "")), "title_key": str(o.get("title_key", ""))})
		_create_pending({"type": "card_choice", "player_id": pid, "deck": deck, "card_id": card_id, "options": opts})
		return "pending"
	var outcome := _apply_card_effect(pid, deck, card_id, effect, ctx)
	_push_discard(deck, card_id)
	_emit({"type": "CardResolved", "player_id": pid, "deck": deck, "card_id": card_id, "effect_type": str(effect.get("type", "")), "details": effect.duplicate(true)})
	return outcome


func _push_discard(deck: String, card_id: String) -> void:
	var decks: Dictionary = state.get("decks", {})
	var ds: Dictionary = decks.get(deck, {"draw_pile": [], "discard": []})
	var discard: Array = ds.get("discard", [])
	discard.append(card_id)
	ds["discard"] = discard
	decks[deck] = ds
	state["decks"] = decks


func _magician_gain(pid: int, amount: int) -> int:
	if str(_player(pid).get("character_id", "")) == "magician":
		return rhu(float(amount) * 1.25)
	return amount


func _magician_loss(pid: int, amount: int) -> int:
	if str(_player(pid).get("character_id", "")) == "magician":
		return rhu(float(amount) * 0.5)
	return amount


func _apply_card_effect(pid: int, deck: String, card_id: String, effect: Dictionary, ctx: Dictionary) -> String:
	var p := _player(pid)
	var etype := str(effect.get("type", ""))
	var flow: Dictionary = state.get("flow", {})
	var chain := int(flow.get("card_chain", 0))
	flow["card_chain"] = chain + 1
	state["flow"] = flow
	match etype:
		"gain_money":
			var amt := _magician_gain(pid, int(effect.get("amount", 0)))
			_gain(pid, amt, "card", {"card_id": card_id})
			return "done"
		"lose_money":
			var amt2 := _magician_loss(pid, int(effect.get("amount", 0)))
			_pay(pid, amt2, "card_loss", -1, true)
			return "eliminated" if bool(p.get("eliminated", false)) else "done"
		"move_forward":
			if chain > 24:
				return "done"
			var steps := int(effect.get("steps", 0))
			var mv := _move_steps(pid, steps, 1, -1, [], false, true)
			if mv == "fork":
				return "pending"
			if mv == "eliminated":
				return "eliminated"
			var cctx := {"is_double": false, "from_card": true, "detain_ends": true}
			var out := _resolve_tile(pid, int(p.get("position", 0)), cctx)
			return out
		"move_to_tile":
			var dest := int(effect.get("tile_index", 0))
			return _teleport_and_resolve(pid, dest, "card", false)
		"go_to_jail", "go_to_island", "go_to_hospital":
			var kind := "jail" if etype == "go_to_jail" else ("island" if etype == "go_to_island" else "hospital")
			var dest2 := maxi(0, _first_tile_of_type(kind))
			var from_pos := int(p.get("position", 0))
			p["position"] = dest2
			_emit({"type": "PawnTeleported", "player_id": pid, "from": from_pos, "to": dest2, "reason": etype})
			_detain(pid, kind, "card")
			return "detained"
		"collect_from_each":
			var amt3 := _magician_gain(pid, int(effect.get("amount", 0)))
			for other in (state.get("players", []) as Array).duplicate():
				var oid := int(other.get("id", -1))
				if oid == pid or bool(other.get("eliminated", false)):
					continue
				_pay(oid, amt3, "card_toll", pid, true)
			return "done"
		"pay_each":
			var amt4 := _magician_loss(pid, int(effect.get("amount", 0)))
			for other in (state.get("players", []) as Array).duplicate():
				var oid2 := int(other.get("id", -1))
				if oid2 == pid or bool(other.get("eliminated", false)):
					continue
				if bool(p.get("eliminated", false)):
					break
				_pay(pid, amt4, "card_split", oid2, true)
			return "eliminated" if bool(p.get("eliminated", false)) else "done"
		"repair_fee":
			var total_levels := 0
			for k in _owned_pids(pid):
				total_levels += int(_prop_state(str(k)).get("level", 0))
			var fee := int(effect.get("per_level", 0)) * total_levels
			var stt := _statuses(pid)
			if str(p.get("character_id", "")) == "plumber":
				if bool(stt.get("repair_immune", false)):
					stt["repair_immune"] = false
					fee = 0
					_emit({"type": "PassiveTriggered", "player_id": pid, "character_id": "plumber", "effect": "repair_immune", "amount": 0})
				else:
					fee = rhu(float(fee) * 0.5)
			if str(p.get("character_id", "")) == "magician":
				fee = rhu(float(fee) * 0.5)
			if fee > 0:
				_pay(pid, fee, "repair_fee", -1, true)
			return "eliminated" if bool(p.get("eliminated", false)) else "done"
		"gain_item":
			var iid := str(effect.get("item_id", "random"))
			if iid == "random":
				var order := items_keys()
				iid = str(order[_rand_below(order.size())]) if not order.is_empty() else "loaded_dice"
			var items_arr: Array = p.get("items", [])
			if items_arr.size() >= _param_int("inventory_capacity", 4):
				_gain(pid, 80, "item_overflow", {"card_id": card_id})
			else:
				items_arr.append(iid)
				p["items"] = items_arr
				_emit({"type": "ItemAcquired", "player_id": pid, "item_id": iid, "source": "card"})
			return "done"
	return "done"


func _teleport_and_resolve(pid: int, dest: int, reason: String, from_card_ctx: bool) -> String:
	var p := _player(pid)
	var from_pos := int(p.get("position", 0))
	p["position"] = dest
	_emit({"type": "PawnTeleported", "player_id": pid, "from": from_pos, "to": dest, "reason": reason})
	var ctx := {"is_double": false, "from_card": from_card_ctx, "detain_ends": true}
	return _resolve_tile(pid, dest, ctx)


func _reset_card_chain() -> void:
	(state.get("flow", {}) as Dictionary)["card_chain"] = 0


func _char_def(pid: int) -> Dictionary:
	return (data.get("characters") as Dictionary).get(str(_player(pid).get("character_id", "")), {})


func _active_def(pid: int) -> Dictionary:
	var c := _char_def(pid)
	var a = c.get("active", null)
	return a if a is Dictionary else {}


func _upgrade_cost(pid: int, prop_id: String) -> int:
	var spec := _prop_spec(prop_id)
	var cost := int(spec.get("upgrade_cost", 0))
	if str(_player(pid).get("character_id", "")) == "architect":
		cost = rhu(float(cost) * 0.8)
	return cost


## Upgrade-lock rule (Richman 2.0): buying a property does NOT unlock
## upgrading. The owner must land on the property again (a later
## _resolve_property_tile with owner == pid) to set upgrade_unlocked.
## Transfers reset it. Every upgrade path (normal + architect free
## upgrade) must check this via _can_upgrade_ps / legal enumeration.
func _can_upgrade_ps(ps: Dictionary) -> bool:
	if not bool(ps.get("upgrade_unlocked", false)):
		return false
	if int(ps.get("level", 0)) >= 3:
		return false
	if bool(ps.get("mortgaged", false)):
		return false
	if int(ps.get("protected_turns", 0)) > 0 and bool(ps.get("protected_blocks_upgrade", false)):
		return false
	return true


func _skill_gates_ok(pid: int) -> bool:
	var p := _player(pid)
	if bool(p.get("used_active_this_turn", false)):
		return false
	if int(p.get("active_cooldown", 0)) != 0:
		return false
	if int(p.get("active_uses_left", 0)) <= 0:
		return false
	if int(p.get("active_blocked_turns", 0)) != 0:
		return false
	return true


func _skill_timing_kind(pid: int) -> String:
	return str(_active_def(pid).get("timing", "action"))


func _in_double_waiting() -> bool:
	return str(state.get("phase", "")) == "waiting_roll" and bool((state.get("flow", {}) as Dictionary).get("double", false)) and _player(int(state.get("current_player_index", 0))).get("detained", null) == null and not bool(state.get("hospital_skip", false))


func _is_action_phase() -> bool:
	if str(state.get("phase", "")) == "awaiting_action" and not bool(state.get("hospital_skip", false)):
		if bool(state.get("must_end_turn", false)):
			return false
		return true
	if _in_double_waiting():
		return true
	return false


func _convert_double_to_action() -> void:
	if _in_double_waiting():
		state["phase"] = "awaiting_action"
		(state.get("flow", {}) as Dictionary)["double"] = false


func _bank_available() -> bool:
	if state.get("pending", null) != null:
		return false
	if bool(state.get("hospital_skip", false)):
		return false
	var ph := str(state.get("phase", ""))
	return ph == "waiting_roll" or ph == "awaiting_action"


func _bank_cmds(pid: int) -> Array:
	var out: Array = []
	if not _bank_available():
		return out
	var cred := get_available_credit(pid)
	if cred >= 1:
		out.append({"type": "bank_loan", "player_id": pid, "min": 1, "max": cred})
	var p := _player(pid)
	var max_repay := mini(int(p.get("cash", 0)), int(p.get("debt", 0)))
	if max_repay >= 1:
		out.append({"type": "bank_repay", "player_id": pid, "min": 1, "max": max_repay})
	return out


func _property_action_cmds(pid: int) -> Array:
	var out: Array = []
	if not _is_action_phase():
		return out
	var p := _player(pid)
	for k in _owned_pids(pid):
		var ks := str(k)
		var ps := _prop_state(ks)
		var spec := _prop_spec(ks)
		var lvl := int(ps.get("level", 0))
		if _can_upgrade_ps(ps) and int(p.get("cash", 0)) >= _upgrade_cost(pid, ks):
			out.append({"type": "upgrade_property", "player_id": pid, "property_id": ks})
		if lvl >= 1:
			out.append({"type": "sell_building", "player_id": pid, "property_id": ks})
		if lvl == 0 and not bool(ps.get("mortgaged", false)):
			out.append({"type": "mortgage_property", "player_id": pid, "property_id": ks})
		if bool(ps.get("mortgaged", false)) and int(p.get("cash", 0)) >= int(spec.get("redeem_cost", 0)):
			out.append({"type": "redeem_property", "player_id": pid, "property_id": ks})
	return out


func _merchant_cmds(pid: int) -> Array:
	var out: Array = []
	var p := _player(pid)
	if not _is_action_phase() or int(p.get("position", -1)) != _first_tile_of_type("merchant") or p.get("detained", null) != null:
		return out
	var items_arr: Array = p.get("items", [])
	var stock: Dictionary = state.get("merchant_stock", {})
	for iid_v in items_keys():
		var iid := str(iid_v)
		var spec: Dictionary = (data.get("items") as Dictionary).get(iid, {})
		if int(stock.get(iid, 0)) > 0 and int(p.get("cash", 0)) >= int(spec.get("price", 0)) and items_arr.size() < _param_int("inventory_capacity", 4):
			out.append({"type": "merchant_buy", "player_id": pid, "item_id": iid})
	return out


func _target_ok(pid: int, target: int, need_non_police: bool) -> bool:
	if target == pid or target < 0:
		return false
	var tp := _player(target)
	if tp.is_empty() or bool(tp.get("eliminated", false)):
		return false
	if need_non_police and str(tp.get("character_id", "")) == "police":
		return false
	return true


func _skill_cmds(pid: int) -> Array:
	var out: Array = []
	if not _skill_gates_ok(pid):
		return out
	var p := _player(pid)
	var cid := str(p.get("character_id", ""))
	var timing := _skill_timing_kind(pid)
	var ph := str(state.get("phase", ""))
	var detained = p.get("detained", null)
	var hospital_skip := bool(state.get("hospital_skip", false))
	if cid == "banker" and p.get("emergency_loan", null) != null:
		return out
	var timing_ok := false
	match timing:
		"action":
			timing_ok = _is_action_phase() and detained == null
		"idle":
			timing_ok = (ph == "waiting_roll" or ph == "awaiting_action") and detained == null and not hospital_skip and not (_in_double_waiting() == false and ph == "awaiting_action" and bool(state.get("must_end_turn", false)))
			if bool(state.get("must_end_turn", false)) and detained != null:
				timing_ok = false
		"idle_detained":
			timing_ok = (ph == "waiting_roll" or ph == "awaiting_action") and not hospital_skip and not bool(state.get("must_end_turn", false))
		"waiting_roll_move":
			timing_ok = ph == "waiting_roll" and detained == null and not hospital_skip
		"release":
			timing_ok = detained != null and (ph == "waiting_roll" or hospital_skip)
	if not timing_ok:
		return out
	var base := {"type": "use_active_skill", "player_id": pid}
	match cid:
		"investor":
			for dist_v in (data.get("districts") as Array):
				if dist_v is Dictionary:
					var c2 := base.duplicate()
					c2["params"] = {"district_id": str(dist_v.get("id", ""))}
					out.append(c2)
		"architect":
			for k in _owned_pids(pid):
				var ps := _prop_state(str(k))
				if _can_upgrade_ps(ps):
					var c3 := base.duplicate()
					c3["params"] = {"property_id": str(k)}
					out.append(c3)
		"designer":
			for k in _owned_pids(pid):
				if int(_prop_state(str(k)).get("rent_bonus_pct", 0)) == 0:
					var c4 := base.duplicate()
					c4["params"] = {"property_id": str(k)}
					out.append(c4)
		"painter":
			for k in _owned_pids(pid):
				var c5 := base.duplicate()
				c5["params"] = {"property_id": str(k)}
				out.append(c5)
		"pilot":
			for ti_v in (data.get("property_tile_indices") as Array):
				var c6 := base.duplicate()
				c6["params"] = {"tile_index": int(ti_v)}
				out.append(c6)
		"taxi_driver":
			for s in [1, 2, 3]:
				var c7 := base.duplicate()
				c7["params"] = {"steps": int(s)}
				out.append(c7)
		"lawyer":
			var props: Dictionary = state.get("properties", {})
			for k in props.keys():
				var own := int((props[k] as Dictionary).get("owner_id", -1))
				if own == pid or own == -1:
					var c8 := base.duplicate()
					c8["params"] = {"property_id": str(k)}
					out.append(c8)
		"photographer", "police", "hacker":
			for tp in (state.get("players", []) as Array):
				var tid := int(tp.get("id", -1))
				if _target_ok(pid, tid, true):
					var c9 := base.duplicate()
					c9["params"] = {"target_player_id": tid}
					out.append(c9)
		"thief":
			var inv: Array = p.get("items", [])
			if inv.size() < _param_int("inventory_capacity", 4):
				for tp2 in (state.get("players", []) as Array):
					var tid2 := int(tp2.get("id", -1))
					if _target_ok(pid, tid2, true) and (tp2.get("items", []) as Array).size() > 0:
						var c10 := base.duplicate()
						c10["params"] = {"target_player_id": tid2}
						out.append(c10)
		"magician":
			for tp3 in (state.get("players", []) as Array):
				var tid3 := int(tp3.get("id", -1))
				if _target_ok(pid, tid3, false) and tp3.get("detained", null) == null and detained == null:
					var c11 := base.duplicate()
					c11["params"] = {"target_player_id": tid3}
					out.append(c11)
		_:
			var c12 := base.duplicate()
			c12["params"] = {}
			out.append(c12)
	return out


func _item_cmds(pid: int) -> Array:
	var out: Array = []
	var p := _player(pid)
	if bool(p.get("used_item_this_turn", false)):
		return out
	var owned: Array = p.get("items", [])
	if owned.is_empty():
		return out
	var counts := {}
	for it in owned:
		counts[str(it)] = int(counts.get(str(it), 0)) + 1
	var stt := _statuses(pid)
	var ph := str(state.get("phase", ""))
	var detained = p.get("detained", null)
	var hospital_skip := bool(state.get("hospital_skip", false))
	for iid_v in counts.keys():
		var iid := str(iid_v)
		if iid == "escape_pass":
			if detained is Dictionary and str(detained.get("kind", "")) != "hospital" and ph == "waiting_roll":
				out.append({"type": "use_item", "player_id": pid, "item_id": iid, "params": {}})
		elif iid == "teleport_ticket":
			if _is_action_phase() and detained == null:
				for ti_v in (data.get("property_tile_indices") as Array):
					out.append({"type": "use_item", "player_id": pid, "item_id": iid, "params": {"tile_index": int(ti_v)}})
		else:
			if ((ph == "waiting_roll" or ph == "awaiting_action") and detained == null and not hospital_skip and not (bool(state.get("must_end_turn", false)) and detained != null)):
				var flag_key: String = str({"loaded_dice": "loaded_dice_active", "shield_token": "shield_active", "salary_coupon": "salary_double", "lucky_charm": "lucky_charm_active"}.get(iid, ""))
				if flag_key == "" or not bool(stt.get(flag_key, false)):
					out.append({"type": "use_item", "player_id": pid, "item_id": iid, "params": {}})
	return out


func get_legal_commands(player_id: int) -> Array:
	if int(state.get("schema_version", -1)) < 0 or str(state.get("phase", "")) == "finished":
		return []
	var players: Array = state.get("players", [])
	if player_id < 0 or player_id >= players.size() or bool((players[player_id] as Dictionary).get("eliminated", false)):
		return []
	var pending = state.get("pending", null)
	if pending != null:
		if not (pending is Dictionary) or int(pending.get("player_id", -99)) != player_id:
			return []
		return _pending_legal_cmds(pending, player_id)
	var cur := int(state.get("current_player_index", -1))
	if player_id != cur:
		return []
	var p := _player(player_id)
	var out: Array = []
	if bool(state.get("hospital_skip", false)):
		out.append_array(_skill_cmds(player_id))
		out.append({"type": "end_turn", "player_id": player_id})
		return out
	var det = p.get("detained", null)
	if det is Dictionary and str(det.get("kind", "")) != "hospital":
		if str(state.get("phase", "")) == "awaiting_action" and bool(state.get("must_end_turn", false)):
			out.append_array(_bank_cmds(player_id))
			out.append({"type": "end_turn", "player_id": player_id})
			return out
		out.append({"type": "roll_dice", "player_id": player_id})
		var fee := _param_int("jail_bail", 150) if str(det.get("kind", "")) == "jail" else _param_int("island_fee", 100)
		if int(p.get("cash", 0)) >= fee:
			out.append({"type": "pay_escape_fee", "player_id": player_id})
		out.append_array(_item_cmds(player_id))
		out.append_array(_skill_cmds(player_id))
		out.append_array(_bank_cmds(player_id))
		return out
	var ph := str(state.get("phase", ""))
	if ph == "waiting_roll":
		out.append({"type": "roll_dice", "player_id": player_id})
		out.append_array(_bank_cmds(player_id))
		out.append_array(_item_cmds(player_id))
		out.append_array(_skill_cmds(player_id))
		if _in_double_waiting():
			out.append_array(_property_action_cmds(player_id))
			out.append_array(_merchant_cmds(player_id))
			if int(p.get("trade_proposals_this_turn", 0)) == 0:
				out.append({"type": "propose_trade", "player_id": player_id, "target_ids": _trade_targets(player_id), "template": true})
			out.append({"type": "end_turn", "player_id": player_id})
		return out
	if ph == "awaiting_action":
		out.append_array(_property_action_cmds(player_id))
		out.append_array(_merchant_cmds(player_id))
		out.append_array(_bank_cmds(player_id))
		out.append_array(_item_cmds(player_id))
		out.append_array(_skill_cmds(player_id))
		if int(p.get("trade_proposals_this_turn", 0)) == 0 and not bool(state.get("must_end_turn", false)):
			out.append({"type": "propose_trade", "player_id": player_id, "target_ids": _trade_targets(player_id), "template": true})
		out.append({"type": "end_turn", "player_id": player_id})
		return out
	return []


func _trade_targets(pid: int) -> Array:
	var out: Array = []
	for oid in _alive_ids():
		if int(oid) != pid:
			out.append(int(oid))
	return out


func _pending_legal_cmds(pending: Dictionary, pid: int) -> Array:
	var out: Array = []
	var did = pending.get("decision_id", null)
	var ptype := str(pending.get("type", ""))
	var me := _player(pid)
	if ptype == "buy_property":
		if int(me.get("cash", 0)) >= int(pending.get("price", 0)):
			out.append({"type": "resolve_decision", "player_id": pid, "decision_id": did, "choice": "buy"})
		out.append({"type": "resolve_decision", "player_id": pid, "decision_id": did, "choice": "decline"})
	elif ptype == "airport_flight":
		var fee := int(pending.get("fee", 0))
		var free := bool(pending.get("free", false))
		for t_v in (pending.get("destinations", _FALLBACK_AIRPORT_DESTS) as Array):
			if free or int(me.get("cash", 0)) >= fee:
				out.append({"type": "resolve_decision", "player_id": pid, "decision_id": did, "choice": {"action": "fly", "tile_index": int(t_v)}})
		out.append({"type": "resolve_decision", "player_id": pid, "decision_id": did, "choice": {"action": "skip"}})
	elif ptype == "card_choice":
		for o in (pending.get("options", []) as Array):
			out.append({"type": "resolve_decision", "player_id": pid, "decision_id": did, "choice": str(o.get("id", ""))})
	elif ptype == "fork_choice":
		for o in (pending.get("options", []) as Array):
			out.append({"type": "resolve_decision", "player_id": pid, "decision_id": did, "choice": {"action": "take_route", "next_index": int((o as Dictionary).get("next_index", -1))}})
	elif ptype == "trade_offer":
		out.append({"type": "resolve_decision", "player_id": pid, "decision_id": did, "choice": "accept"})
		out.append({"type": "resolve_decision", "player_id": pid, "decision_id": did, "choice": "decline"})
	return out


func execute(command: Dictionary) -> Dictionary:
	if state.is_empty():
		return {"ok": false, "error": "invalid_state", "events": []}
	var cmd: Dictionary = command.duplicate(true)
	var backup: Dictionary = state.duplicate(true)
	_ev = []
	var err := _execute_inner(cmd)
	if err != "":
		state = backup
		_ev = []
		return {"ok": false, "error": err, "events": []}
	var events: Array = _ev.duplicate(true)
	_ev = []
	_reset_card_chain()
	return {"ok": true, "error": "", "events": events}


func _acting_player() -> int:
	var pending = state.get("pending", null)
	if pending is Dictionary:
		return int(pending.get("player_id", -1))
	return int(state.get("current_player_index", -1))


func _execute_inner(cmd: Dictionary) -> String:
	if not cmd.has("type") or not (cmd["type"] is String) or str(cmd["type"]) == "":
		return "unknown_command"
	var ctype := str(cmd["type"])
	if str(state.get("phase", "")) == "finished":
		return "game_finished"
	var actor := _acting_player()
	var pid := int(cmd.get("player_id", actor))
	cmd["player_id"] = pid
	var pending = state.get("pending", null)
	if pending != null:
		if ctype != "resolve_decision":
			return "pending_decision"
		return _handle_resolve_decision(cmd)
	if pid != int(state.get("current_player_index", -1)):
		return "not_your_turn"
	match ctype:
		"roll_dice":
			return _handle_roll(pid)
		"pay_escape_fee":
			return _handle_pay_escape(pid)
		"end_turn":
			return _handle_end_turn(pid)
		"bank_loan":
			return _handle_bank_loan(pid, cmd)
		"bank_repay":
			return _handle_bank_repay(pid, cmd)
		"upgrade_property":
			return _handle_upgrade(pid, cmd)
		"sell_building":
			return _handle_sell_building(pid, cmd, false)
		"mortgage_property":
			return _handle_mortgage(pid, cmd, false)
		"redeem_property":
			return _handle_redeem(pid, cmd)
		"merchant_buy":
			return _handle_merchant_buy(pid, cmd)
		"use_item":
			return _handle_use_item(pid, cmd)
		"use_active_skill":
			return _handle_use_skill(pid, cmd)
		"propose_trade":
			return _handle_propose_trade(pid, cmd)
		"resolve_decision":
			return "no_pending_decision"
		_:
			return "unknown_command"


func _handle_end_turn(pid: int) -> String:
	if str(state.get("phase", "")) == "awaiting_action":
		_finish_current_turn()
		return ""
	if _in_double_waiting():
		_finish_current_turn()
		return ""
	var det = _player(pid).get("detained", null)
	if det is Dictionary and str(det.get("kind", "")) != "hospital" and str(state.get("phase", "")) == "waiting_roll":
		return "cannot_end_turn"
	return "cannot_end_turn"


func _handle_pay_escape(pid: int) -> String:
	var p := _player(pid)
	var det = p.get("detained", null)
	if not (det is Dictionary):
		return "not_detained"
	var kind := str(det.get("kind", ""))
	if kind == "hospital":
		return "cannot_escape_hospital"
	if str(state.get("phase", "")) != "waiting_roll":
		return "invalid_phase"
	var fee := _param_int("jail_bail", 150) if kind == "jail" else _param_int("island_fee", 100)
	if int(p.get("cash", 0)) < fee:
		return "insufficient_cash"
	p["cash"] = int(p.get("cash", 0)) - fee
	_emit({"type": "PaymentMade", "from": pid, "to": -1, "amount": fee, "original_amount": fee, "reason": "escape_fee", "absorbed": 0})
	_emit({"type": "EscapeSucceeded", "player_id": pid, "via": "pay"})
	_release(pid, kind, "paid")
	state["phase"] = "waiting_roll"
	return ""


func _roll_pair_raw() -> Array:
	return [_die(), _die()]


func _handle_roll(pid: int) -> String:
	var p := _player(pid)
	var det = p.get("detained", null)
	_reset_card_chain()
	if det is Dictionary and str(det.get("kind", "")) != "hospital":
		if str(state.get("phase", "")) != "waiting_roll":
			return "invalid_phase"
		var pair := _roll_pair_raw()
		var total := int(pair[0]) + int(pair[1])
		state["last_dice"] = pair.duplicate()
		state["last_move_total"] = total
		state["last_roll_purpose"] = "escape"
		_emit({"type": "DiceRolled", "player_id": pid, "dice": pair.duplicate(), "raw_total": total, "total_move": total, "purpose": "escape"})
		var kind := str(det.get("kind", "jail"))
		if int(pair[0]) == int(pair[1]):
			_emit({"type": "EscapeSucceeded", "player_id": pid, "via": "dice"})
			_release(pid, kind, "escaped")
		else:
			var left := int(det.get("turns_left", 0)) - 1
			_emit({"type": "EscapeFailed", "player_id": pid, "turns_left": left})
			if left <= 0:
				_release(pid, kind, "served")
			else:
				det["turns_left"] = left
				state["must_end_turn"] = true
		state["phase"] = "awaiting_action"
		(state.get("flow", {}) as Dictionary)["double"] = false
		return ""
	if bool(state.get("hospital_skip", false)):
		return "invalid_phase"
	if str(state.get("phase", "")) != "waiting_roll":
		return "invalid_phase"
	var stt := _statuses(pid)
	var pair2: Array
	var loaded_now := bool(stt.get("loaded_dice_active", false))
	if loaded_now:
		stt["loaded_dice_active"] = false
	if bool(stt.get("advantage", false)):
		stt["advantage"] = false
		var p1 := _apply_loaded(_roll_pair_raw(), loaded_now)
		var p2 := _apply_loaded(_roll_pair_raw(), loaded_now)
		pair2 = p1 if int(p1[0]) + int(p1[1]) >= int(p2[0]) + int(p2[1]) else p2
	else:
		pair2 = _apply_loaded(_roll_pair_raw(), loaded_now)
	var raw_total := int(pair2[0]) + int(pair2[1])
	var penalty := 0
	if int(stt.get("photo_penalty_turns", 0)) > 0:
		penalty += 2
		stt["photo_penalty_turns"] = 0
	if int(stt.get("musician_penalty_turns", 0)) > 0:
		penalty += 1
		stt["musician_penalty_turns"] = 0
	var total_move := maxi(1, raw_total - penalty)
	state["last_dice"] = pair2.duplicate()
	state["last_move_total"] = total_move
	state["last_roll_purpose"] = "normal"
	_emit({"type": "DiceRolled", "player_id": pid, "dice": pair2.duplicate(), "raw_total": raw_total, "total_move": total_move, "purpose": "normal"})
	if str(p.get("character_id", "")) == "taxi_driver" and raw_total <= 5:
		_gain_with_passive(pid, 20, "taxi_bonus", "taxi_low_roll")
	var is_double := int(pair2[0]) == int(pair2[1])
	if is_double:
		p["consecutive_doubles"] = int(p.get("consecutive_doubles", 0)) + 1
		if int(p.get("consecutive_doubles", 0)) >= 3:
			p["consecutive_doubles"] = 0
			p["position"] = maxi(0, _first_tile_of_type("jail"))
			_detain(pid, "jail", "triple_doubles")
			_finish_current_turn()
			return ""
	else:
		p["consecutive_doubles"] = 0
	var mv := _move_steps(pid, total_move, 1, -1, [], is_double, false)
	if mv == "fork":
		return ""
	if mv == "eliminated":
		_after_movement(pid, {"outcome": "eliminated"})
		return ""
	var outcome := _resolve_tile(pid, int(p.get("position", 0)), {"is_double": is_double, "from_card": false, "detain_ends": true})
	_after_movement(pid, {"outcome": outcome, "is_double": is_double, "from_card": false, "detain_ends": true})
	return ""


func _apply_loaded(pair: Array, loaded_now: bool) -> Array:
	if loaded_now:
		return [mini(6, int(pair[0]) + 1), mini(6, int(pair[1]) + 1)]
	return pair


func _handle_bank_loan(pid: int, cmd: Dictionary) -> String:
	if not _bank_available():
		return "invalid_phase"
	if not cmd.has("amount"):
		return "invalid_params"
	var amount := int(cmd.get("amount", 0))
	if amount <= 0:
		return "invalid_params"
	if amount > get_available_credit(pid):
		return "insufficient_credit"
	_convert_double_to_action()
	var p := _player(pid)
	p["cash"] = int(p.get("cash", 0)) + amount
	p["debt"] = int(p.get("debt", 0)) + amount
	var stats: Dictionary = p.get("stats", {})
	stats["loans_taken"] = int(stats.get("loans_taken", 0)) + 1
	_emit({"type": "BankLoanTaken", "player_id": pid, "amount": amount, "debt": int(p["debt"]), "cash": int(p["cash"])})
	return ""


func _handle_bank_repay(pid: int, cmd: Dictionary) -> String:
	if not _bank_available():
		return "invalid_phase"
	if not cmd.has("amount"):
		return "invalid_params"
	var amount := int(cmd.get("amount", 0))
	var p := _player(pid)
	if amount <= 0 or amount > mini(int(p.get("cash", 0)), int(p.get("debt", 0))):
		return "invalid_params"
	_convert_double_to_action()
	p["cash"] = int(p.get("cash", 0)) - amount
	p["debt"] = int(p.get("debt", 0)) - amount
	_emit({"type": "BankRepaid", "player_id": pid, "amount": amount, "debt": int(p["debt"]), "cash": int(p["cash"])})
	return ""


func _prop_from_cmd(cmd: Dictionary) -> String:
	return str(cmd.get("property_id", ""))


func _check_own_property(pid: int, cmd: Dictionary) -> String:
	var prop_id := _prop_from_cmd(cmd)
	if prop_id == "" or not (state.get("properties", {}) as Dictionary).has(prop_id):
		return "invalid_property"
	if int(_prop_state(prop_id).get("owner_id", -1)) != pid:
		return "not_owner"
	return ""


func _handle_upgrade(pid: int, cmd: Dictionary) -> String:
	if not _is_action_phase():
		return "invalid_phase"
	var err := _check_own_property(pid, cmd)
	if err != "":
		return err
	var prop_id := _prop_from_cmd(cmd)
	var ps := _prop_state(prop_id)
	if int(ps.get("protected_turns", 0)) > 0 and bool(ps.get("protected_blocks_upgrade", false)):
		return "property_protected"
	if bool(ps.get("mortgaged", false)):
		return "property_mortgaged"
	if not bool(ps.get("upgrade_unlocked", false)):
		return "upgrade_locked"
	if int(ps.get("level", 0)) >= 3:
		return "max_level"
	var cost := _upgrade_cost(pid, prop_id)
	var p := _player(pid)
	if int(p.get("cash", 0)) < cost:
		return "insufficient_cash"
	_convert_double_to_action()
	p["cash"] = int(p.get("cash", 0)) - cost
	ps["level"] = int(ps.get("level", 0)) + 1
	var stats: Dictionary = p.get("stats", {})
	stats["upgrades"] = int(stats.get("upgrades", 0)) + 1
	_emit({"type": "PropertyUpgraded", "player_id": pid, "property_id": prop_id, "level": int(ps["level"]), "cost": cost, "free": false})
	return ""


func _handle_sell_building(pid: int, cmd: Dictionary, forced: bool) -> String:
	if not forced and not _is_action_phase():
		return "invalid_phase"
	var err := _check_own_property(pid, cmd)
	if err != "":
		return err
	var prop_id := _prop_from_cmd(cmd)
	var ps := _prop_state(prop_id)
	if int(ps.get("level", 0)) < 1:
		return "no_building"
	_convert_double_to_action()
	var spec := _prop_spec(prop_id)
	var amt := rhu(float(int(spec.get("upgrade_cost", 0))) * 0.5)
	ps["level"] = int(ps.get("level", 0)) - 1
	_player(pid)["cash"] = int(_player(pid).get("cash", 0)) + amt
	_emit({"type": "BuildingSold", "player_id": pid, "property_id": prop_id, "level": int(ps["level"]), "amount": amt, "forced": forced})
	return ""


func _handle_mortgage(pid: int, cmd: Dictionary, forced: bool) -> String:
	if not forced and not _is_action_phase():
		return "invalid_phase"
	var err := _check_own_property(pid, cmd)
	if err != "":
		return err
	var prop_id := _prop_from_cmd(cmd)
	var ps := _prop_state(prop_id)
	if bool(ps.get("mortgaged", false)):
		return "property_mortgaged"
	if int(ps.get("level", 0)) != 0:
		return "property_has_building"
	_convert_double_to_action()
	var spec := _prop_spec(prop_id)
	var amt := int(spec.get("mortgage_value", rhu(float(int(spec.get("price", 0))) * 0.5)))
	ps["mortgaged"] = true
	_player(pid)["cash"] = int(_player(pid).get("cash", 0)) + amt
	_emit({"type": "PropertyMortgaged", "player_id": pid, "property_id": prop_id, "amount": amt, "forced": forced})
	return ""


func _handle_redeem(pid: int, cmd: Dictionary) -> String:
	if not _is_action_phase():
		return "invalid_phase"
	var err := _check_own_property(pid, cmd)
	if err != "":
		return err
	var prop_id := _prop_from_cmd(cmd)
	var ps := _prop_state(prop_id)
	if not bool(ps.get("mortgaged", false)):
		return "not_mortgaged"
	var spec := _prop_spec(prop_id)
	var cost := int(spec.get("redeem_cost", 0))
	var p := _player(pid)
	if int(p.get("cash", 0)) < cost:
		return "insufficient_cash"
	_convert_double_to_action()
	p["cash"] = int(p.get("cash", 0)) - cost
	ps["mortgaged"] = false
	_emit({"type": "PropertyRedeemed", "player_id": pid, "property_id": prop_id, "cost": cost})
	return ""


func _handle_merchant_buy(pid: int, cmd: Dictionary) -> String:
	if not _is_action_phase():
		return "invalid_phase"
	var p := _player(pid)
	if int(p.get("position", -1)) != _first_tile_of_type("merchant"):
		return "not_at_merchant"
	if p.get("detained", null) != null:
		return "invalid_phase"
	var iid := str(cmd.get("item_id", ""))
	var spec: Dictionary = (data.get("items") as Dictionary).get(iid, {})
	if spec.is_empty():
		return "invalid_params"
	var stock: Dictionary = state.get("merchant_stock", {})
	if int(stock.get(iid, 0)) <= 0:
		return "item_not_available"
	var items_arr: Array = p.get("items", [])
	if items_arr.size() >= _param_int("inventory_capacity", 4):
		return "inventory_full"
	var price := int(spec.get("price", 0))
	if int(p.get("cash", 0)) < price:
		return "insufficient_cash"
	_convert_double_to_action()
	p["cash"] = int(p.get("cash", 0)) - price
	stock[iid] = int(stock.get(iid, 0)) - 1
	state["merchant_stock"] = stock
	items_arr.append(iid)
	p["items"] = items_arr
	_emit({"type": "ItemPurchased", "player_id": pid, "item_id": iid, "price": price, "stock_left": int(stock[iid]), "inventory_count": items_arr.size()})
	return ""


func _remove_one_item(pid: int, iid: String) -> bool:
	var items_arr: Array = _player(pid).get("items", [])
	var idx := items_arr.find(iid)
	if idx < 0:
		return false
	items_arr.remove_at(idx)
	_player(pid)["items"] = items_arr
	return true


func _handle_use_item(pid: int, cmd: Dictionary) -> String:
	var p := _player(pid)
	if bool(p.get("used_item_this_turn", false)):
		return "already_used_item"
	var iid := str(cmd.get("item_id", ""))
	if iid == "" or not (p.get("items", []) as Array).has(iid):
		return "item_not_owned"
	var params: Dictionary = cmd.get("params", {}) if cmd.get("params", null) is Dictionary else {}
	if cmd.has("tile_index") and not params.has("tile_index"):
		params["tile_index"] = int(cmd["tile_index"])
	var stt := _statuses(pid)
	var ph := str(state.get("phase", ""))
	var det = p.get("detained", null)
	if iid == "escape_pass":
		if det is Dictionary and str(det.get("kind", "")) == "hospital":
			return "cannot_escape_hospital"
		if not (det is Dictionary):
			return "not_detained"
		if ph != "waiting_roll":
			return "invalid_phase"
		_remove_one_item(pid, iid)
		p["used_item_this_turn"] = true
		var stats: Dictionary = p.get("stats", {})
		stats["items_used"] = int(stats.get("items_used", 0)) + 1
		_emit({"type": "ItemUsed", "player_id": pid, "item_id": iid, "params": params.duplicate(true), "remaining_count": (p.get("items", []) as Array).count(iid)})
		var kind := str(det.get("kind", "jail"))
		_emit({"type": "EscapeSucceeded", "player_id": pid, "via": "item"})
		_release(pid, kind, "item")
		state["phase"] = "waiting_roll"
		return ""
	if iid == "teleport_ticket":
		if not _is_action_phase() or det != null:
			return "invalid_phase"
		var dest := int(params.get("tile_index", -1))
		if not (data.get("property_tile_indices") as Array).has(dest):
			return "invalid_params"
		_convert_double_to_action()
		_reset_card_chain()
		_remove_one_item(pid, iid)
		p["used_item_this_turn"] = true
		var stats2: Dictionary = p.get("stats", {})
		stats2["items_used"] = int(stats2.get("items_used", 0)) + 1
		_emit({"type": "ItemUsed", "player_id": pid, "item_id": iid, "params": params.duplicate(true), "remaining_count": (p.get("items", []) as Array).count(iid)})
		var outcome := _teleport_and_resolve(pid, dest, "teleport_ticket", true)
		_after_movement(pid, {"outcome": outcome, "is_double": false, "from_card": true, "detain_ends": true})
		return ""
	# idle buff items
	if bool(state.get("hospital_skip", false)) or det != null:
		return "invalid_phase"
	if ph != "waiting_roll" and ph != "awaiting_action":
		return "invalid_phase"
	var flag_map := {"loaded_dice": "loaded_dice_active", "shield_token": "shield_active", "salary_coupon": "salary_double", "lucky_charm": "lucky_charm_active"}
	if not flag_map.has(iid):
		return "invalid_params"
	var flag_key := str(flag_map[iid])
	if bool(stt.get(flag_key, false)):
		return "item_not_available"
	_remove_one_item(pid, iid)
	p["used_item_this_turn"] = true
	stt[flag_key] = true
	var stats3: Dictionary = p.get("stats", {})
	stats3["items_used"] = int(stats3.get("items_used", 0)) + 1
	_emit({"type": "ItemUsed", "player_id": pid, "item_id": iid, "params": params.duplicate(true), "remaining_count": (p.get("items", []) as Array).count(iid)})
	return ""


func _consume_skill(pid: int) -> void:
	var p := _player(pid)
	var act := _active_def(pid)
	var cd := int(act.get("cooldown", 0))
	if str(p.get("character_id", "")) == "hacker":
		cd = maxi(3, cd - 1)
	p["used_active_this_turn"] = true
	p["active_uses_left"] = int(p.get("active_uses_left", 0)) - 1
	p["active_cooldown"] = cd
	var stats: Dictionary = p.get("stats", {})
	stats["skills_used"] = int(stats.get("skills_used", 0)) + 1


func _handle_use_skill(pid: int, cmd: Dictionary) -> String:
	var p := _player(pid)
	if bool(p.get("used_active_this_turn", false)):
		return "already_used_active"
	if int(p.get("active_cooldown", 0)) != 0:
		return "skill_on_cooldown"
	if int(p.get("active_uses_left", 0)) <= 0:
		return "skill_no_uses"
	if int(p.get("active_blocked_turns", 0)) != 0:
		return "skill_blocked"
	var cid := str(p.get("character_id", ""))
	if cid == "banker" and p.get("emergency_loan", null) != null:
		return "emergency_loan_outstanding"
	var params: Dictionary = cmd.get("params", {}) if cmd.get("params", null) is Dictionary else {}
	if cid == "architect" and params.has("property_id"):
		var aps := _prop_state(str(params["property_id"]))
		if not aps.is_empty() and int(aps.get("owner_id", -1)) == pid and not bool(aps.get("upgrade_unlocked", false)):
			return "upgrade_locked"
	# validate via legal enumeration (timing + params) before consuming
	var legal := _skill_cmds(pid)
	var matched := false
	for lc in legal:
		var lp: Dictionary = lc.get("params", {})
		if lp == params:
			matched = true
			break
	if not matched:
		# distinguish target errors roughly
		if params.has("target_player_id"):
			return "invalid_target"
		return "skill_unavailable_here"
	var timing := _skill_timing_kind(pid)
	if timing == "action":
		_convert_double_to_action()
	_consume_skill(pid)
	var act := _active_def(pid)
	_emit({"type": "ActiveSkillUsed", "player_id": pid, "character_id": cid, "skill_id": str(act.get("id", cid + "_active")), "params": params.duplicate(true), "uses_left": int(p.get("active_uses_left", 0)), "cooldown": int(p.get("active_cooldown", 0))})
	var outcome := _apply_skill_effect(pid, cid, params)
	if outcome == "move_resolved":
		_after_movement(pid, {"outcome": "done", "is_double": false, "from_card": true, "detain_ends": true})
	elif outcome == "pending":
		state["phase"] = "awaiting_decision"
	elif outcome == "detained":
		_finish_current_turn()
	elif outcome == "eliminated":
		_after_movement(pid, {"outcome": "eliminated"})
	return ""


func _apply_skill_effect(pid: int, cid: String, params: Dictionary) -> String:
	var p := _player(pid)
	var tc := int(state.get("turn_count", 0))
	var stt := _statuses(pid)
	match cid:
		"agent":
			_gain(pid, mini(200, 25 * _owned_pids(pid).size()), "agent_commission")
		"banker":
			var due_turns := int(p.get("turns_taken", 0)) + _param_int("emergency_loan_turns", 3)
			p["emergency_loan"] = {"principal": _param_int("emergency_loan_principal", 300), "amount_due": _param_int("emergency_loan_due", 345), "due_turns_taken": due_turns}
			_gain(pid, _param_int("emergency_loan_principal", 300), "emergency_loan", {"character_id": "banker"})
			_emit({"type": "EmergencyLoanTaken", "player_id": pid, "principal": _param_int("emergency_loan_principal", 300), "amount_due": _param_int("emergency_loan_due", 345), "due_turns_taken": due_turns})
		"vendor":
			stt["stall_bonus"] = {"amount": 25, "turns_left": 3, "applied_turn": tc}
			_emit({"type": "SkillEffectApplied", "player_id": pid, "character_id": cid, "effect": "stall_bonus", "amount": 25, "turns_left": 3})
		"investor":
			var dist := str(params.get("district_id", ""))
			var boosts: Dictionary = state.get("district_boosts", {})
			boosts[dist] = {"pct": 40, "turns_left": 3, "applied_turn": tc, "owner_player_id": pid}
			state["district_boosts"] = boosts
			_emit({"type": "SkillEffectApplied", "player_id": pid, "character_id": cid, "effect": "district_boost", "district_id": dist, "pct": 40, "turns_left": 3})
		"architect":
			var prop_id := str(params.get("property_id", ""))
			var ps := _prop_state(prop_id)
			if not _can_upgrade_ps(ps):
				return "upgrade_locked"
			ps["level"] = int(ps.get("level", 0)) + 1
			var stats: Dictionary = p.get("stats", {})
			stats["upgrades"] = int(stats.get("upgrades", 0)) + 1
			_emit({"type": "PropertyUpgraded", "player_id": pid, "property_id": prop_id, "level": int(ps["level"]), "cost": 0, "free": true})
		"plumber":
			var total_levels := 0
			for k in _owned_pids(pid):
				total_levels += int(_prop_state(str(k)).get("level", 0))
			_gain(pid, mini(200, 20 * total_levels), "plumber_bonus")
			stt["repair_immune"] = true
		"farmer":
			var cnt := 0
			for k2 in _owned_pids(pid):
				if int(_prop_state(str(k2)).get("level", 0)) <= 1:
					cnt += 1
			_gain(pid, mini(200, 25 * cnt), "farmer_harvest")
		"designer":
			var prop_id2 := str(params.get("property_id", ""))
			var ps2 := _prop_state(prop_id2)
			ps2["rent_bonus_pct"] = int(ps2.get("rent_bonus_pct", 0)) + 20
			_emit({"type": "SkillEffectApplied", "player_id": pid, "character_id": cid, "effect": "rent_bonus_pct", "property_id": prop_id2, "amount": 20})
		"pilot":
			_reset_card_chain()
			var dest := int(params.get("tile_index", -1))
			var from_pos := int(p.get("position", 0))
			p["position"] = dest
			_emit({"type": "PawnTeleported", "player_id": pid, "from": from_pos, "to": dest, "reason": "pilot_skill"})
			var out := _resolve_tile(pid, dest, {"is_double": false, "from_card": true, "detain_ends": true})
			return _outcome_to_skill(out, pid)
		"taxi_driver":
			_reset_card_chain()
			var steps := int(params.get("steps", 1))
			var mv := _move_steps(pid, steps, 1, -1, [], false, true)
			if mv == "fork":
				return "pending"
			if mv == "eliminated":
				return "eliminated"
			var out2 := _resolve_tile(pid, int(p.get("position", 0)), {"is_double": false, "from_card": true, "detain_ends": true})
			return _outcome_to_skill(out2, pid)
		"postman":
			_gain(pid, 90, "postman_bonus")
		"tour_guide":
			_reset_card_chain()
			var fac_path := _bfs_path_to_facility(pid)
			var mv2 := _move_steps(pid, fac_path.size(), 1, -1, fac_path, false, true)
			if mv2 == "eliminated":
				return "eliminated"
			var out3 := _resolve_tile(pid, int(p.get("position", 0)), {"is_double": false, "from_card": true, "detain_ends": true})
			return _outcome_to_skill(out3, pid)
		"chef":
			stt["stall_bonus"] = {"amount": 30, "turns_left": 3, "applied_turn": tc}
			_emit({"type": "SkillEffectApplied", "player_id": pid, "character_id": cid, "effect": "stall_bonus", "amount": 30, "turns_left": 3})
		"musician":
			for other in (state.get("players", []) as Array).duplicate():
				var oid := int(other.get("id", -1))
				if oid != pid and not bool(other.get("eliminated", false)):
					_pay(oid, 25, "performance", pid, true)
			if not bool(p.get("eliminated", false)):
				stt["musician_penalty_turns"] = 1
				stt["musician_penalty_applied"] = tc
			return "eliminated" if bool(p.get("eliminated", false)) else "done"
		"photographer":
			var tgt := int(params.get("target_player_id", -1))
			var tstt := _statuses(tgt)
			tstt["photo_penalty_turns"] = 1
			tstt["photo_penalty_applied"] = tc
			_emit({"type": "PassiveTriggered", "player_id": pid, "character_id": cid, "effect": "photo_penalty", "target_player_id": tgt, "amount": 2})
		"painter":
			var prop_id3 := str(params.get("property_id", ""))
			var ps3 := _prop_state(prop_id3)
			ps3["temporary_rent_bonus_pct"] = 50
			ps3["temporary_rent_turns"] = 3
			ps3["temporary_rent_applied_turn"] = tc
			ps3["temporary_rent_owner_id"] = pid
			ps3["protected_turns"] = 3
			ps3["protected_blocks_upgrade"] = false
			ps3["protected_applied_turn"] = tc
			ps3["protected_caster_id"] = pid
			_emit({"type": "SkillEffectApplied", "player_id": pid, "character_id": cid, "effect": "temporary_rent_bonus", "property_id": prop_id3, "amount": 50, "turns_left": 3})
		"firefighter":
			var det = p.get("detained", null)
			var kind := str((det as Dictionary).get("kind", "jail")) if det is Dictionary else "jail"
			if kind == "hospital":
				state["hospital_skip"] = false
				_release(pid, kind, "healed")
			else:
				_emit({"type": "EscapeSucceeded", "player_id": pid, "via": "skill"})
				_release(pid, kind, "skill")
			state["phase"] = "waiting_roll"
		"doctor":
			stt["bankruptcy_protection_active"] = true
		"police":
			var tgt2 := int(params.get("target_player_id", -1))
			var tstt2 := _statuses(tgt2)
			tstt2["active_blocked_turns"] = 1
			tstt2["active_blocked_applied"] = tc
			_emit({"type": "PassiveTriggered", "player_id": pid, "character_id": cid, "effect": "active_blocked", "target_player_id": tgt2, "amount": 1})
		"lawyer":
			var prop_id4 := str(params.get("property_id", ""))
			var ps4 := _prop_state(prop_id4)
			ps4["protected_turns"] = 3
			ps4["protected_blocks_upgrade"] = true
			ps4["protected_applied_turn"] = tc
			ps4["protected_caster_id"] = pid
			_emit({"type": "SkillEffectApplied", "player_id": pid, "character_id": cid, "effect": "property_protected", "property_id": prop_id4, "turns_left": 3})
		"magician":
			var tgt3 := int(params.get("target_player_id", -1))
			var tp := _player(tgt3)
			var my_pos := int(p.get("position", 0))
			var tp_pos := int(tp.get("position", 0))
			p["position"] = tp_pos
			tp["position"] = my_pos
			_emit({"type": "PawnTeleported", "player_id": pid, "from": my_pos, "to": tp_pos, "reason": "magician_swap"})
			_emit({"type": "PawnTeleported", "player_id": tgt3, "from": tp_pos, "to": my_pos, "reason": "magician_swap"})
		"fortune_teller":
			stt["advantage"] = true
		"hacker":
			var tgt4 := int(params.get("target_player_id", -1))
			var tp4 := _player(tgt4)
			tp4["active_cooldown"] = int(tp4.get("active_cooldown", 0)) + 2
			_emit({"type": "PassiveTriggered", "player_id": pid, "character_id": cid, "effect": "cooldown_increase", "target_player_id": tgt4, "amount": 2})
		"thief":
			var tgt5 := int(params.get("target_player_id", -1))
			var tp5 := _player(tgt5)
			var titems: Array = tp5.get("items", [])
			if not titems.is_empty():
				var pick := str(titems[_rand_below(titems.size())])
				titems.erase(pick)
				tp5["items"] = titems
				(p.get("items", []) as Array).append(pick)
				_emit({"type": "ItemStolen", "from": tgt5, "to": pid, "item_id": pick})
				_emit({"type": "ItemAcquired", "player_id": pid, "item_id": pick, "source": "skill"})
	return "done"


func _outcome_to_skill(outcome: String, pid: int) -> String:
	if outcome == "pending":
		return "pending"
	if outcome == "detained":
		return "detained"
	if outcome == "eliminated" or bool(_player(pid).get("eliminated", false)):
		return "eliminated"
	return "move_resolved"


func _validate_trade_side(owner_pid: int, side: Dictionary) -> String:
	if not (side is Dictionary):
		return "trade_invalid"
	var cash := int(side.get("cash", 0))
	if cash < 0:
		return "trade_invalid"
	if cash > int(_player(owner_pid).get("cash", 0)):
		return "insufficient_cash"
	var ids: Array = side.get("property_ids", []) if side.get("property_ids", null) is Array else []
	var seen := {}
	for v in ids:
		var prop_id := str(v)
		if seen.has(prop_id):
			return "trade_invalid"
		seen[prop_id] = true
		if not (state.get("properties", {}) as Dictionary).has(prop_id):
			return "invalid_property"
		var ps := _prop_state(prop_id)
		if int(ps.get("owner_id", -1)) != owner_pid:
			return "not_owner"
		if bool(ps.get("mortgaged", false)):
			return "property_mortgaged"
		if int(ps.get("protected_turns", 0)) > 0:
			return "property_protected"
	return ""


func _handle_propose_trade(pid: int, cmd: Dictionary) -> String:
	if not _is_action_phase():
		return "invalid_phase"
	var p := _player(pid)
	if int(p.get("trade_proposals_this_turn", 0)) != 0:
		return "trade_invalid"
	var target := int(cmd.get("target_id", -1))
	if target == pid or target < 0 or _player(target).is_empty() or bool(_player(target).get("eliminated", false)):
		return "trade_invalid"
	var offer: Dictionary = cmd.get("offer", {}) if cmd.get("offer", null) is Dictionary else {}
	var request: Dictionary = cmd.get("request", {}) if cmd.get("request", null) is Dictionary else {}
	var e1 := _validate_trade_side(pid, offer)
	if e1 != "":
		return e1
	var e2 := _validate_trade_side(target, request)
	if e2 != "":
		return e2
	var offer_empty := int(offer.get("cash", 0)) == 0 and (offer.get("property_ids", []) as Array).is_empty()
	var request_empty := int(request.get("cash", 0)) == 0 and (request.get("property_ids", []) as Array).is_empty()
	if offer_empty and request_empty:
		return "trade_invalid"
	_convert_double_to_action()
	p["trade_proposals_this_turn"] = 1
	_set_resume(false, false)
	var clean_offer := {"cash": int(offer.get("cash", 0)), "property_ids": (offer.get("property_ids", []) as Array).duplicate()}
	var clean_request := {"cash": int(request.get("cash", 0)), "property_ids": (request.get("property_ids", []) as Array).duplicate()}
	# decision_id must be known for TradeProposed; peek next id then create pending uses it
	var did_peek := int((state.get("flow", {}) as Dictionary).get("next_decision_id", 1))
	_emit({"type": "TradeProposed", "from_id": pid, "target_id": target, "offer": clean_offer.duplicate(true), "request": clean_request.duplicate(true), "decision_id": did_peek})
	_create_pending({"type": "trade_offer", "player_id": target, "from_id": pid, "offer": clean_offer, "request": clean_request})
	return ""


func _handle_resolve_decision(cmd: Dictionary) -> String:
	var pending: Dictionary = state.get("pending", {}).duplicate(true)
	if int(cmd.get("player_id", -99)) != int(pending.get("player_id", -98)):
		return "wrong_decision_player"
	if not cmd.has("decision_id") or cmd.get("decision_id") != pending.get("decision_id"):
		return "decision_mismatch"
	var choice = cmd.get("choice", null)
	var ptype := str(pending.get("type", ""))
	var pid := int(pending.get("player_id", -1))
	var flow: Dictionary = state.get("flow", {})
	var resume_double := bool(flow.get("resume_double", false))
	var resume_from_card := bool(flow.get("resume_from_card", false))
	match ptype:
		"buy_property":
			if choice != "buy" and choice != "decline":
				return "invalid_choice"
			var price := int(pending.get("price", 0))
			var me := _player(pid)
			if str(choice) == "buy" and int(me.get("cash", 0)) < price:
				return "insufficient_cash"
			state["pending"] = null
			_emit({"type": "DecisionResolved", "player_id": pid, "decision_id": pending.get("decision_id"), "decision_type": ptype, "choice": choice})
			var prop_id := str(pending.get("property_id", ""))
			if str(choice) == "buy":
				me["cash"] = int(me.get("cash", 0)) - price
				var ps := _prop_state(prop_id)
				ps["owner_id"] = pid
				ps["level"] = 0
				ps["mortgaged"] = false
				ps["upgrade_unlocked"] = false
				var stats: Dictionary = me.get("stats", {})
				stats["properties_bought"] = int(stats.get("properties_bought", 0)) + 1
				_emit({"type": "PropertyPurchased", "player_id": pid, "property_id": prop_id, "tile_index": int(pending.get("tile_index", -1)), "price": price})
			else:
				_emit({"type": "PurchaseDeclined", "player_id": pid, "property_id": prop_id})
			_after_movement(pid, {"outcome": "done", "is_double": resume_double, "from_card": resume_from_card})
			return ""
		"airport_flight":
			if not (choice is Dictionary):
				return "invalid_choice"
			var action := str((choice as Dictionary).get("action", ""))
			if action != "skip" and action != "fly":
				return "invalid_choice"
			var dest := int((choice as Dictionary).get("tile_index", -1)) if action == "fly" else -1
			var fee := int(pending.get("fee", 0))
			var free := bool(pending.get("free", false))
			var me2 := _player(pid)
			if action == "fly":
				if not (pending.get("destinations", []) as Array).has(dest):
					return "invalid_choice"
				if not free and int(me2.get("cash", 0)) < fee:
					return "insufficient_cash"
			state["pending"] = null
			_emit({"type": "DecisionResolved", "player_id": pid, "decision_id": pending.get("decision_id"), "decision_type": ptype, "choice": (choice as Variant).duplicate(true)})
			if action == "skip":
				_emit({"type": "AirportFlightDeclined", "player_id": pid})
				_after_movement(pid, {"outcome": "done", "is_double": resume_double, "from_card": resume_from_card})
				return ""
			var from_pos := int(me2.get("position", 0))
			if not free:
				me2["cash"] = int(me2.get("cash", 0)) - fee
			me2["position"] = dest
			_emit({"type": "PawnTeleported", "player_id": pid, "from": from_pos, "to": dest, "reason": "airport"})
			_emit({"type": "PlayerFlew", "player_id": pid, "from": from_pos, "to": dest, "fee": 0 if free else fee})
			_reset_card_chain()
			var out := _resolve_tile(pid, dest, {"is_double": resume_double, "from_card": resume_from_card, "detain_ends": true})
			_after_movement(pid, {"outcome": out, "is_double": resume_double, "from_card": resume_from_card, "detain_ends": true})
			return ""
		"card_choice":
			if not (choice is String):
				return "invalid_choice"
			var chosen_id := str(choice)
			var card_id := str(pending.get("card_id", ""))
			var deck := str(pending.get("deck", "chance"))
			var card: Dictionary = (data.get("cards") as Dictionary).get(card_id, {})
			var eff: Dictionary = card.get("effect", {}) if card.get("effect", null) is Dictionary else {}
			var opt_eff: Dictionary = {}
			var found := false
			for o in (eff.get("options", []) as Array):
				if str(o.get("id", "")) == chosen_id:
					opt_eff = o.get("effect", {}) if o.get("effect", null) is Dictionary else {}
					found = true
			if not found:
				return "invalid_choice"
			state["pending"] = null
			_emit({"type": "DecisionResolved", "player_id": pid, "decision_id": pending.get("decision_id"), "decision_type": ptype, "choice": chosen_id})
			_reset_card_chain()
			var out2 := _apply_card_effect(pid, deck, card_id, opt_eff, {"is_double": false, "from_card": true})
			_push_discard(deck, card_id)
			var details := {"choice": chosen_id, "applied_effect": opt_eff.duplicate(true)}
			_emit({"type": "CardResolved", "player_id": pid, "deck": deck, "card_id": card_id, "effect_type": "choice", "details": details})
			_after_movement(pid, {"outcome": out2, "is_double": false, "from_card": true, "detain_ends": true})
			return ""
		"fork_choice":
			if not (choice is Dictionary):
				return "invalid_choice"
			var fch: Dictionary = choice as Dictionary
			if str(fch.get("action", "")) != "take_route":
				return "invalid_choice"
			var chosen := int(fch.get("next_index", -1))
			if not _nexts_of(int(pending.get("tile_index", -1))).has(chosen):
				return "invalid_choice"
			var remaining := int(pending.get("remaining_steps", 0))
			var step_idx := int(pending.get("step_index", 1))
			var fork_double := bool(pending.get("is_double", false))
			var fork_card := bool(pending.get("from_card", false))
			state["pending"] = null
			_emit({"type": "DecisionResolved", "player_id": pid, "decision_id": pending.get("decision_id"), "decision_type": ptype, "choice": (choice as Variant).duplicate(true)})
			_emit({"type": "ForkRouteChosen", "player_id": pid, "from_tile": int(pending.get("tile_index", -1)), "to_tile": chosen})
			var mvf := _move_steps(pid, remaining, step_idx, chosen, [], fork_double, fork_card)
			if mvf == "fork":
				return ""
			if mvf == "eliminated":
				_after_movement(pid, {"outcome": "eliminated"})
				return ""
			var outf := _resolve_tile(pid, int(_player(pid).get("position", 0)), {"is_double": fork_double, "from_card": fork_card, "detain_ends": true})
			_after_movement(pid, {"outcome": outf, "is_double": fork_double, "from_card": fork_card, "detain_ends": true})
			return ""
		"trade_offer":
			if choice != "accept" and choice != "decline":
				return "invalid_choice"
			var from_id := int(pending.get("from_id", -1))
			var offer: Dictionary = pending.get("offer", {})
			var request: Dictionary = pending.get("request", {})
			state["pending"] = null
			_emit({"type": "DecisionResolved", "player_id": pid, "decision_id": pending.get("decision_id"), "decision_type": ptype, "choice": choice})
			if str(choice) == "decline":
				_emit({"type": "TradeDeclined", "from_id": from_id, "target_id": pid})
				_emit({"type": "TradeResolved", "accepted": false, "from_id": from_id, "target_id": pid, "offer": offer.duplicate(true), "request": request.duplicate(true), "reason": "declined"})
				if not _player(from_id).is_empty() and not bool(_player(from_id).get("eliminated", false)):
					state["phase"] = "awaiting_action"
				return ""
			var valid := true
			var reason_invalid := "invalid"
			if _player(from_id).is_empty() or _player(pid).is_empty() or bool(_player(from_id).get("eliminated", false)) or bool(_player(pid).get("eliminated", false)):
				valid = false
			elif _validate_trade_side(from_id, offer) != "" or _validate_trade_side(pid, request) != "":
				valid = false
			if not valid:
				_emit({"type": "TradeDeclined", "from_id": from_id, "target_id": pid})
				_emit({"type": "TradeResolved", "accepted": false, "from_id": from_id, "target_id": pid, "offer": offer.duplicate(true), "request": request.duplicate(true), "reason": reason_invalid})
				if not _player(from_id).is_empty() and not bool(_player(from_id).get("eliminated", false)):
					state["phase"] = "awaiting_action"
				return ""
			var fp := _player(from_id)
			var tp := _player(pid)
			fp["cash"] = int(fp.get("cash", 0)) - int(offer.get("cash", 0)) + int(request.get("cash", 0))
			tp["cash"] = int(tp.get("cash", 0)) - int(request.get("cash", 0)) + int(offer.get("cash", 0))
			for v in (offer.get("property_ids", []) as Array):
				_prop_state(str(v))["owner_id"] = pid
				_prop_state(str(v))["upgrade_unlocked"] = false
			for v2 in (request.get("property_ids", []) as Array):
				_prop_state(str(v2))["owner_id"] = from_id
				_prop_state(str(v2))["upgrade_unlocked"] = false
			_emit({"type": "TradeResolved", "accepted": true, "from_id": from_id, "target_id": pid, "offer": offer.duplicate(true), "request": request.duplicate(true)})
			var proposer_bankrupt := _check_insolvent(from_id)
			var target_bankrupt := false
			if not bool(tp.get("eliminated", false)):
				target_bankrupt = _check_insolvent(pid)
			if proposer_bankrupt:
				_advance_after_elimination()
				return ""
			if str(state.get("phase", "")) != "finished":
				state["phase"] = "awaiting_action"
			return ""
	return "invalid_choice"







