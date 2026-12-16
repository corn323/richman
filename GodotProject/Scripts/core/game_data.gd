extends RefCounted
## GameData: pure data container + validation for board/properties/characters/items/cards/config.
## No Godot environment dependencies (no Node/FileAccess/res://). Loaded via data_loader.gd.

var config: Dictionary = {}
var board: Array = []
var board_by_index: Dictionary = {}
var district_tiles: Dictionary = {}
var districts: Array = []
var airport_destinations: Array = []
var facility_tile_indices: Array = []
var property_tile_indices: Array = []
var properties: Dictionary = {}
var characters: Dictionary = {}
var character_order: Array = []
var items: Dictionary = {}
var item_order: Array = []
var cards: Dictionary = {}
var card_ids_by_deck: Dictionary = {"chance": [], "destiny": []}
var errors: Array = []

const _TIMINGS := ["action", "idle", "idle_detained", "waiting_roll_move", "release"]
const _CARD_EFFECTS := ["gain_money", "lose_money", "move_forward", "move_to_tile", "go_to_jail", "go_to_hospital", "go_to_island", "collect_from_each", "pay_each", "repair_fee", "gain_item", "choice"]
const _CONFIG_KEYS := ["schema_version", "starting_cash", "salary", "max_rounds", "tax_amount", "bank_dividend", "jail_turns", "jail_bail", "island_turns", "island_fee", "hospital_turns", "airport_fee", "loan_ratio_default", "loan_ratio_banker", "loan_rate_default", "loan_rate_banker", "emergency_loan_principal", "emergency_loan_due", "emergency_loan_turns", "full_district_bonus_pct", "inventory_capacity", "merchant_stock_per_item", "shield_cap", "default_character"]


static func rhu(x: float) -> int:
	return int(floor(x + 0.5))


static func from_dicts(board_in: Variant, properties_in: Variant, characters_in: Variant, items_in: Variant, cards_in: Variant, config_in: Variant) -> RefCounted:
	var d: RefCounted = new()
	return d._build(board_in, properties_in, characters_in, items_in, cards_in, config_in)


func _build(board_in: Variant, properties_in: Variant, characters_in: Variant, items_in: Variant, cards_in: Variant, config_in: Variant) -> RefCounted:
	config = (config_in.duplicate(true) if config_in is Dictionary else {})
	var board_d: Dictionary = board_in if board_in is Dictionary else {}
	var tiles: Array = board_d.get("tiles", []) if board_d.get("tiles", null) is Array else []
	board = tiles.duplicate(true)
	board_by_index.clear()
	for t in board:
		if t is Dictionary:
			board_by_index[int(t.get("index", -1))] = t
	districts = (board_d.get("districts", []) if board_d.get("districts", null) is Array else []).duplicate(true)
	airport_destinations = (board_d.get("airport_destinations", []) if board_d.get("airport_destinations", null) is Array else []).duplicate(true)
	district_tiles.clear()
	for dist in districts:
		if dist is Dictionary:
			district_tiles[str(dist.get("id", ""))] = (dist.get("tiles", []) as Array).duplicate()
	if config.has("airport_destinations") and airport_destinations.is_empty():
		airport_destinations = (config["airport_destinations"] as Array).duplicate()
	if config.has("facility_tiles"):
		facility_tile_indices = (config["facility_tiles"] as Array).duplicate()
	else:
		for t in board:
			if t is Dictionary and str(t.get("type", "")) in ["airport", "bank", "hospital", "merchant", "rest"]:
				facility_tile_indices.append(int(t.get("index", -1)))

	var props_arr: Array = []
	if properties_in is Dictionary and properties_in.get("properties", null) is Array:
		props_arr = properties_in["properties"]
	elif properties_in is Array:
		props_arr = properties_in
	properties.clear()
	property_tile_indices.clear()
	for p in props_arr:
		if p is Dictionary:
			var pid := str(p.get("id", ""))
			properties[pid] = p.duplicate(true)
			property_tile_indices.append(int(p.get("tile_index", -1)))
	property_tile_indices.sort()

	var chars_arr: Array = []
	if characters_in is Dictionary and characters_in.get("characters", null) is Array:
		chars_arr = characters_in["characters"]
	elif characters_in is Array:
		chars_arr = characters_in
	characters.clear()
	character_order.clear()
	for c in chars_arr:
		if c is Dictionary:
			var cid := str(c.get("id", ""))
			var cc: Dictionary = c.duplicate(true)
			var act: Dictionary = cc.get("active", {}) if cc.get("active", null) is Dictionary else {}
			if not act.has("params") and act.has("requires_params"):
				act["params"] = (act["requires_params"] as Array).duplicate()
			if act.has("params") and not act.has("requires_params"):
				act["requires_params"] = (act["params"] as Array).duplicate()
			cc["active"] = act
			characters[cid] = cc
			character_order.append(cid)

	var items_arr: Array = []
	if items_in is Dictionary and items_in.get("items", null) is Array:
		items_arr = items_in["items"]
	elif items_in is Array:
		items_arr = items_in
	items.clear()
	item_order.clear()
	for it in items_arr:
		if it is Dictionary:
			var iid := str(it.get("id", ""))
			items[iid] = it.duplicate(true)
			item_order.append(iid)

	var cards_arr: Array = []
	if cards_in is Dictionary and cards_in.get("cards", null) is Array:
		cards_arr = cards_in["cards"]
	elif cards_in is Array:
		cards_arr = cards_in
	cards.clear()
	card_ids_by_deck = {"chance": [], "destiny": []}
	for c in cards_arr:
		if c is Dictionary:
			var cid2 := str(c.get("id", ""))
			cards[cid2] = c.duplicate(true)
			var deck := str(c.get("deck", ""))
			if not card_ids_by_deck.has(deck):
				card_ids_by_deck[deck] = []
			(card_ids_by_deck[deck] as Array).append(cid2)

	errors = validate()
	return self


func validate() -> Array:
	var errs: Array = []
	# config
	for k in _CONFIG_KEYS:
		if not config.has(k):
			errs.append("config_missing:" + k)
	# board (directed graph: every tile has >=1 next edge; forks have 2. No dead ends,
	# every tile reachable from start and able to return to start.)
	var n_tiles := board.size()
	if n_tiles < 8:
		errs.append("board_tile_count:%d" % n_tiles)
	var seen_idx := {}
	for t in board:
		if not (t is Dictionary):
			errs.append("board_tile_not_dict")
			continue
		var idx := int(t.get("index", -999))
		if idx < 0 or idx >= n_tiles:
			errs.append("board_tile_index_range:%d" % idx)
		if seen_idx.has(idx):
			errs.append("board_tile_index_dup:%d" % idx)
		seen_idx[idx] = true
		var nx = t.get("next", null)
		if not (nx is Array) or (nx as Array).is_empty():
			errs.append("board_tile_no_next:%d" % idx)
		else:
			for nv in (nx as Array):
				if int(nv) < 0 or int(nv) >= n_tiles or int(nv) == idx:
					errs.append("board_tile_next_invalid:%d->%s" % [idx, str(nv)])
	for i in range(n_tiles):
		if not seen_idx.has(i):
			errs.append("board_tile_missing:%d" % i)
	if seen_idx.size() == n_tiles and n_tiles > 0:
		var fwd := _reachable_from(0, false)
		var rev := _reachable_from(0, true)
		for i in range(n_tiles):
			if not fwd.has(i):
				errs.append("board_graph_unreachable_from_start:%d" % i)
			if not rev.has(i):
				errs.append("board_graph_cannot_return_start:%d" % i)
	if districts.size() != 6:
		errs.append("district_count:%d" % districts.size())
	for dist in districts:
		if not (dist is Dictionary):
			errs.append("district_not_dict")
			continue
		var tiles: Array = dist.get("tiles", [])
		if tiles.size() < 3 or tiles.size() > 8:
			errs.append("district_tiles:%s=%d" % [str(dist.get("id", "")), tiles.size()])
		for ti in tiles:
			var tile: Dictionary = board_by_index.get(int(ti), {})
			if str(tile.get("district", "")) != str(dist.get("id", "")):
				errs.append("district_tile_mismatch:%s@%d" % [str(dist.get("id", "")), int(ti)])
	if airport_destinations.is_empty():
		errs.append("airport_destinations_invalid:empty")
	var airport_seen := {}
	for a in airport_destinations:
		var ai := int(a)
		if ai < 0 or ai >= n_tiles or airport_seen.has(ai):
			errs.append("airport_destinations_invalid:%s" % str(airport_destinations))
		airport_seen[ai] = true
	# properties + formulas (count must match the board's property tiles)
	var prop_tile_count := 0
	for t in board:
		if t is Dictionary and str(t.get("type", "")) == "property":
			prop_tile_count += 1
	if properties.size() != prop_tile_count:
		errs.append("property_count:%d!=%d" % [properties.size(), prop_tile_count])
	for pid in properties.keys():
		var p: Dictionary = properties[pid]
		var price := int(p.get("price", 0))
		var ti2 := int(p.get("tile_index", -1))
		if str(pid) != str(ti2):
			errs.append("property_id_tile_mismatch:%s!=%d" % [str(pid), ti2])
		var tile2: Dictionary = board_by_index.get(ti2, {})
		if str(tile2.get("type", "")) != "property" or str(tile2.get("property_id", "")) != str(pid):
			errs.append("property_tile_mismatch:%s" % str(pid))
		if str(tile2.get("district", "")) != str(p.get("district_id", "")):
			errs.append("property_district_mismatch:%s" % str(pid))
		var base := rhu(float(price) * 0.10)
		var upg := rhu(float(price) * 0.50 / 5.0) * 5
		if int(p.get("base_rent", -1)) != base:
			errs.append("property_formula_base_rent:%s" % str(pid))
		if int(p.get("upgrade_cost", -1)) != upg:
			errs.append("property_formula_upgrade_cost:%s" % str(pid))
		var rl: Array = p.get("rent_levels", [])
		var expect := [base, rhu(float(base) * 2.2), rhu(float(base) * 4.0), rhu(float(base) * 6.0)]
		if rl.size() != 4:
			errs.append("property_rent_levels_size:%s" % str(pid))
		else:
			for i in range(4):
				if int(rl[i]) != int(expect[i]):
					errs.append("property_formula_rent_level:%s@%d" % [str(pid), i])
		if int(p.get("mortgage_value", -1)) != rhu(float(price) * 0.5):
			errs.append("property_formula_mortgage:%s" % str(pid))
		if int(p.get("redeem_cost", -1)) != rhu(float(price) * 0.55):
			errs.append("property_formula_redeem:%s" % str(pid))
		if int(p.get("building_sell_value", -1)) != rhu(float(upg) * 0.5):
			errs.append("property_formula_sell:%s" % str(pid))
	# characters
	if characters.size() != 24:
		errs.append("character_count:%d" % characters.size())
	var seen_num := {}
	for cid in characters.keys():
		var c: Dictionary = characters[cid]
		var num := int(c.get("number", 0))
		if num < 1 or num > 24 or seen_num.has(num):
			errs.append("character_number_invalid:%s" % str(cid))
		seen_num[num] = true
		var act: Dictionary = c.get("active", {}) if c.get("active", null) is Dictionary else {}
		if not (c.get("passive", null) is Dictionary):
			errs.append("character_passive_missing:%s" % str(cid))
		if not _TIMINGS.has(str(act.get("timing", ""))):
			errs.append("character_timing_invalid:%s:%s" % [str(cid), str(act.get("timing", ""))])
		if int(act.get("cooldown", -1)) < 0:
			errs.append("character_cooldown_invalid:%s" % str(cid))
		if int(act.get("uses", 0)) < 1:
			errs.append("character_uses_invalid:%s" % str(cid))
		if not (act.get("params", []) is Array):
			errs.append("character_params_not_array:%s" % str(cid))
	# items
	if items.size() != 6:
		errs.append("item_count:%d" % items.size())
	for iid in items.keys():
		if int(items[iid].get("price", 0)) <= 0:
			errs.append("item_price_invalid:%s" % str(iid))
	# cards
	if cards.size() != 24:
		errs.append("card_count:%d" % cards.size())
	for deck in ["chance", "destiny"]:
		if (card_ids_by_deck.get(deck, []) as Array).size() != 12:
			errs.append("card_deck_count:%s=%d" % [deck, (card_ids_by_deck.get(deck, []) as Array).size()])
	for cid3 in cards.keys():
		var card: Dictionary = cards[cid3]
		var eff: Dictionary = card.get("effect", {}) if card.get("effect", null) is Dictionary else {}
		if not _CARD_EFFECTS.has(str(eff.get("type", ""))):
			errs.append("card_effect_invalid:%s" % str(cid3))
		if str(eff.get("type", "")) == "choice":
			var opts: Array = eff.get("options", [])
			if opts.size() < 2:
				errs.append("card_choice_options:%s" % str(cid3))
			var seen_opt := {}
			for o in opts:
				if seen_opt.has(str(o.get("id", ""))):
					errs.append("card_choice_dup:%s" % str(cid3))
				seen_opt[str(o.get("id", ""))] = true
		if str(eff.get("type", "")) == "gain_item":
			var gi := str(eff.get("item_id", ""))
			if gi != "random" and not items.has(gi):
				errs.append("card_gain_item_unknown:%s:%s" % [str(cid3), gi])
	return errs


func _reachable_from(start: int, reverse: bool) -> Dictionary:
	# BFS over board next-edges (reverse=true walks edges backwards).
	var seen := {start: true}
	var queue: Array = [start]
	while not queue.is_empty():
		var cur := int(queue.pop_front())
		var neigh: Array = []
		if reverse:
			for t in board:
				if t is Dictionary:
					for nv in (t.get("next", []) as Array):
						if int(nv) == cur:
							neigh.append(int(t.get("index", -1)))
							break
		else:
			var tile: Dictionary = board_by_index.get(cur, {})
			for nv in (tile.get("next", []) as Array):
				neigh.append(int(nv))
		for nb in neigh:
			if not seen.has(nb):
				seen[nb] = true
				queue.append(nb)
	return seen


func has_character(cid: String) -> bool:
	return characters.has(cid)


func character_for_number(n: int) -> String:
	for cid in character_order:
		if int(characters[cid].get("number", 0)) == n:
			return str(cid)
	return ""


func get_character(cid: String) -> Dictionary:
	return (characters.get(cid, {}) as Dictionary).duplicate(true)


func get_property(pid: String) -> Dictionary:
	return (properties.get(pid, {}) as Dictionary).duplicate(true)


func get_property_id_for_tile(tile_index: int) -> String:
	var t: Dictionary = board_by_index.get(tile_index, {})
	var pid := str(t.get("property_id", ""))
	if pid != "" and properties.has(pid):
		return pid
	return ""


func get_tile(tile_index: int) -> Dictionary:
	return (board_by_index.get(tile_index, {}) as Dictionary).duplicate(true)
