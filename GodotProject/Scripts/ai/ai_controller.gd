extends RefCounted
## AiController: deterministic AI using only session.state / get_legal_commands / execute contract.
## No nondeterministic RNG: pseudo-random choices hash (seed, turn_count, player, salt).

const _MASK32 := 0xFFFFFFFF


static func _hash_pick(session, salt: int, n: int) -> int:
	if n <= 1:
		return 0
	var st: Dictionary = session.state
	var x: int = int(st.get("seed", 0)) & _MASK32
	x ^= int(st.get("turn_count", 0)) * 0x9E3779B9 & _MASK32
	x ^= (salt + 1) * 0x85EBCA6B & _MASK32
	x ^= (x >> 16)
	x = (x * 0x7FEB352D) & _MASK32
	x ^= x >> 15
	return int(x % n)


static func _chance(session, salt: int, percent: int) -> bool:
	return _hash_pick(session, salt, 100) < percent


static func _difficulty(session) -> String:
	var cfg: Dictionary = session.state.get("config", {}) if session.state.get("config", null) is Dictionary else {}
	var d := str(cfg.get("difficulty", "normal"))
	return d if d in ["easy", "normal", "hard"] else "normal"


static func _reserve(session) -> int:
	match _difficulty(session):
		"easy":
			return 300
		"hard":
			return 150
	return 220


static func _player(session, pid: int) -> Dictionary:
	var players: Array = session.state.get("players", [])
	return players[pid] if pid >= 0 and pid < players.size() else {}


static func _prop_value(session, prop_id: String) -> int:
	var spec: Dictionary = (session.data.get("properties") as Dictionary).get(prop_id, {})
	var ps: Dictionary = (session.state.get("properties", {}) as Dictionary).get(prop_id, {})
	var lvl := int(ps.get("level", 0))
	var v := int(spec.get("price", 0)) + int(spec.get("upgrade_cost", 0)) * lvl
	if bool(ps.get("mortgaged", false)):
		v = int(floor(float(v) * 0.5 + 0.5))
	return v


static func _side_value(session, side: Dictionary) -> int:
	var total := int(side.get("cash", 0))
	for v in (side.get("property_ids", []) as Array):
		total += _prop_value(session, str(v))
	return total


static func _owns(session, pid: int, prop_id: String) -> bool:
	var ps: Dictionary = (session.state.get("properties", {}) as Dictionary).get(prop_id, {})
	return int(ps.get("owner_id", -1)) == pid


static func _tile_score(session, pid: int, tile_index: int) -> int:
	var prop_id: String = session.get_property_id_for_tile(tile_index)
	if prop_id == "":
		var tname := str(((session.data.get("board_by_index") as Dictionary).get(tile_index, {}) as Dictionary).get("type", ""))
		match tname:
			"merchant":
				return 60
			"airport":
				return 40
			"bank":
				return 30
			"hospital", "island":
				return -200
			"tax":
				return -60
			"chance", "destiny":
				return 10
		return 0
	var spec: Dictionary = (session.data.get("properties") as Dictionary).get(prop_id, {})
	var ps: Dictionary = (session.state.get("properties", {}) as Dictionary).get(prop_id, {})
	var owner := int(ps.get("owner_id", -1))
	if owner == pid:
		return 25
	if owner == -1:
		var score := 60 + int(spec.get("base_rent", 0))
		var district := str(spec.get("district_id", ""))
		var tiles: Array = (session.data.get("district_tiles") as Dictionary).get(district, [])
		var mine := 0
		for ti_v in tiles:
			var tid: String = session.get_property_id_for_tile(int(ti_v))
			if _owns(session, pid, tid):
				mine += 1
		if mine == 2:
			score += 150
		return score
	if bool(ps.get("mortgaged", false)):
		return 5
	var rent_levels: Array = spec.get("rent_levels", [0, 0, 0, 0])
	return -int(rent_levels[clampi(int(ps.get("level", 0)), 0, 3)]) * 2


static func _nexts_of(session, idx: int) -> Array:
	var by: Dictionary = session.data.get("board_by_index") as Dictionary
	var tile: Dictionary = by.get(idx, {})
	var nx = tile.get("next", null)
	if nx is Array and not (nx as Array).is_empty():
		return (nx as Array).duplicate()
	var n := (session.data.get("board") as Array).size()
	return [(idx + 1) % maxi(1, n)]


static func _walk_main(session, pos: int, steps: int) -> Array:
	# Tiles visited walking `steps` edges always taking the first next edge.
	var out: Array = []
	var cur := pos
	for i in steps:
		var nn := _nexts_of(session, cur)
		if nn.is_empty():
			break
		cur = int(nn[0])
		out.append(cur)
	return out


static func _bfs_path(session, from_idx: int, to_idx: int) -> Array:
	if from_idx == to_idx:
		return []
	var prev := {from_idx: -1}
	var queue: Array = [from_idx]
	while not queue.is_empty():
		var cur := int(queue.pop_front())
		for nv in _nexts_of(session, cur):
			var nb := int(nv)
			if prev.has(nb):
				continue
			prev[nb] = cur
			if nb == to_idx:
				var path: Array = []
				var c := nb
				while c != from_idx and c >= 0:
					path.push_front(c)
					c = int(prev.get(c, -1))
				return path
			queue.append(nb)
	return []


static func _find_cmd(legal: Array, ctype: String) -> Dictionary:
	for c in legal:
		if str(c.get("type", "")) == ctype:
			return c
	return {}


static func choose_command(session, player_id: int) -> Dictionary:
	if session == null or session.state.is_empty():
		return {}
	var st: Dictionary = session.state
	if str(st.get("phase", "")) == "finished":
		return {}
	var pending = st.get("pending", null)
	if pending is Dictionary:
		if int(pending.get("player_id", -99)) != player_id:
			return {}
		return _choose_pending(session, player_id, pending)
	if int(st.get("current_player_index", -1)) != player_id:
		return {}
	var legal: Array = session.get_legal_commands(player_id)
	if legal.is_empty():
		return {}
	var me := _player(session, player_id)
	var cid := str(me.get("character_id", ""))
	var cash := int(me.get("cash", 0))
	var diff := _difficulty(session)
	var reserve := _reserve(session)
	# hospital skip: firefighter skill or end
	if bool(st.get("hospital_skip", false)):
		var sk := _find_cmd(legal, "use_active_skill")
		return sk if not sk.is_empty() else _find_cmd(legal, "end_turn")
	# detained (jail/island)
	var det = me.get("detained", null)
	if det is Dictionary and str(det.get("kind", "")) != "hospital":
		if bool(st.get("must_end_turn", false)):
			var repay0 := _bank_repay_cmd(session, player_id, legal, reserve)
			return repay0 if not repay0.is_empty() else _find_cmd(legal, "end_turn")
		var fee := 150 if str(det.get("kind", "")) == "jail" else 100
		var comfort := 60 if diff == "easy" else (180 if diff == "hard" else 120)
		if cash >= fee + comfort:
			var pf := _find_cmd(legal, "pay_escape_fee")
			if not pf.is_empty():
				return pf
		var fskill := _find_cmd(legal, "use_active_skill")
		if cid == "firefighter" and not fskill.is_empty():
			return fskill
		for c in legal:
			if str(c.get("type", "")) == "use_item" and str(c.get("item_id", "")) == "escape_pass":
				return c
		if cash >= fee and diff != "easy":
			var pf2 := _find_cmd(legal, "pay_escape_fee")
			if not pf2.is_empty():
				return pf2
		return _find_cmd(legal, "roll_dice")
	var phase := str(st.get("phase", ""))
	# waiting_roll (not detained): prep skills/items, then move skills maybe, then roll
	if phase == "waiting_roll" and not _in_double(session):
		# advantage / loaded dice before rolling
		for c in legal:
			if str(c.get("type", "")) == "use_item" and str(c.get("item_id", "")) == "loaded_dice":
				if diff == "hard" or _chance(session, 11, 70 if diff == "normal" else 40):
					return c
		var sk_adv := _find_skill(session, legal, cid)
		if cid == "fortune_teller" and not sk_adv.is_empty():
			return sk_adv
		if cid == "banker" and not sk_adv.is_empty() and cash < 500:
			return sk_adv
		if cid == "doctor" and not sk_adv.is_empty() and (cash < 700 or int(me.get("debt", 0)) > 0):
			return sk_adv
		var move_cmd := _choose_move_skill(session, player_id, legal, diff)
		if not move_cmd.is_empty():
			return move_cmd
		var loan0 := _bank_loan_cmd(session, player_id, legal, cash)
		if not loan0.is_empty():
			return loan0
		return _find_cmd(legal, "roll_dice")
	# awaiting_action or double waiting: act, then end
	var act := _choose_action(session, player_id, legal, diff, reserve, cid, cash)
	if not act.is_empty():
		return act
	var endc := _find_cmd(legal, "end_turn")
	if not endc.is_empty():
		return endc
	var rollc := _find_cmd(legal, "roll_dice")
	if not rollc.is_empty():
		return rollc
	return legal[0]


static func _in_double(session) -> bool:
	var flow: Dictionary = session.state.get("flow", {}) if session.state.get("flow", null) is Dictionary else {}
	return bool(flow.get("double", false)) and str(session.state.get("phase", "")) == "waiting_roll"


static func _find_skill(_session, legal: Array, _cid: String) -> Dictionary:
	return _find_cmd(legal, "use_active_skill")


static func _bank_loan_cmd(session, pid: int, legal: Array, cash: int) -> Dictionary:
	var tpl := _find_cmd(legal, "bank_loan")
	if tpl.is_empty():
		return {}
	var me := _player(session, pid)
	var need := 0
	var el = me.get("emergency_loan", null)
	if el is Dictionary and cash < int(el.get("amount_due", 345)):
		need = int(el.get("amount_due", 345)) - cash + 50
	elif cash < 100:
		# Borrow only when critically low (was: cash<220 -> top up to 380, which
		# produced ~52 loans/game of churn). Emergency-loan dues handled above.
		need = 300 - cash
	if need <= 0:
		return {}
	var amt := mini(int(tpl.get("max", 0)), need)
	if amt < 1:
		return {}
	return {"type": "bank_loan", "player_id": pid, "amount": amt}


static func _bank_repay_cmd(session, pid: int, legal: Array, reserve: int) -> Dictionary:
	var tpl := _find_cmd(legal, "bank_repay")
	if tpl.is_empty():
		return {}
	var me := _player(session, pid)
	var max_r := int(tpl.get("max", 0))
	if max_r < 1:
		return {}
	var cash := int(me.get("cash", 0))
	var amt := mini(max_r, maxi(0, cash - reserve))
	if int(me.get("debt", 0)) > 0 and cash - int(me.get("debt", 0)) >= reserve:
		amt = max_r
	if amt < 1:
		return {}
	return {"type": "bank_repay", "player_id": pid, "amount": amt}


static func _choose_move_skill(session, pid: int, legal: Array, diff: String) -> Dictionary:
	var me := _player(session, pid)
	var cid := str(me.get("character_id", ""))
	var pos := int(me.get("position", 0))
	var prob := 35 if diff == "easy" else (65 if diff == "normal" else 85)
	if cid == "pilot":
		var best := {}
		var best_score := -9999
		for c in legal:
			if str(c.get("type", "")) != "use_active_skill":
				continue
			var params: Dictionary = c.get("params", {})
			var ti := int(params.get("tile_index", -1))
			var sc := _tile_score(session, pid, ti)
			if sc > best_score:
				best_score = sc
				best = c
		if not best.is_empty() and best_score >= 70 and _chance(session, 21, prob):
			return best
	elif cid == "taxi_driver":
		for c in legal:
			if str(c.get("type", "")) != "use_active_skill":
				continue
			var params2: Dictionary = c.get("params", {})
			var steps := int(params2.get("steps", 1))
			var walked := _walk_main(session, pos, steps)
			var dest := int(walked[walked.size() - 1]) if not walked.is_empty() else pos
			if _tile_score(session, pid, dest) >= 70 and _chance(session, 22 + steps, prob):
				return c
	elif cid == "tour_guide":
		var sk := _find_cmd(legal, "use_active_skill")
		if sk.is_empty():
			return {}
		var best_len := 999999
		for f_v in (session.data.get("facility_tile_indices") as Array):
			var pth := _bfs_path(session, pos, int(f_v))
			if not pth.is_empty() and pth.size() < best_len:
				best_len = pth.size()
		if best_len <= 12 and _chance(session, 23, prob):
			return sk
	return {}


static func _choose_action(session, pid: int, legal: Array, diff: String, reserve: int, cid: String, cash: int) -> Dictionary:
	var me := _player(session, pid)
	var st: Dictionary = session.state
	# redeem mortgaged when comfortably rich
	for c in legal:
		if str(c.get("type", "")) == "redeem_property":
			var spec: Dictionary = (session.data.get("properties") as Dictionary).get(str(c.get("property_id", "")), {})
			if cash - int(spec.get("redeem_cost", 0)) >= reserve + 100:
				return c
	# repay debt: only when it can be fully cleared while keeping reserve,
	# or a very large partial repayment (avoids loan/repay loops)
	var repay := _bank_repay_cmd(session, pid, legal, reserve)
	var debt_now := int(me.get("debt", 0))
	if not repay.is_empty() and debt_now > 0:
		var amt := int(repay.get("amount", 0))
		if cash - debt_now >= 400 or amt >= 400:
			return repay
	# upgrades: best rent gain / cost, keep reserve
	var best_up := {}
	var best_ratio := -1.0
	for c in legal:
		if str(c.get("type", "")) != "upgrade_property":
			continue
		var prop_id := str(c.get("property_id", ""))
		var spec2: Dictionary = (session.data.get("properties") as Dictionary).get(prop_id, {})
		var ps: Dictionary = (session.state.get("properties", {}) as Dictionary).get(prop_id, {})
		var lvl := int(ps.get("level", 0))
		var levels: Array = spec2.get("rent_levels", [0, 0, 0, 0])
		var gain_rent := int(levels[mini(3, lvl + 1)]) - int(levels[lvl])
		var cost := int(spec2.get("upgrade_cost", 1))
		if str(me.get("character_id", "")) == "architect":
			cost = int(floor(float(cost) * 0.8 + 0.5))
		if cash - cost < reserve:
			continue
		var ratio := float(gain_rent) / float(maxi(1, cost))
		if ratio > best_ratio:
			best_ratio = ratio
			best_up = c
	if not best_up.is_empty():
		return best_up
	# merchant purchases
	var shop := _choose_merchant(session, pid, legal, reserve)
	if not shop.is_empty():
		return shop
	# teleport ticket destination choice (before generic item use)
	for c in legal:
		if str(c.get("type", "")) == "use_item" and str(c.get("item_id", "")) == "teleport_ticket":
			var params: Dictionary = c.get("params", {})
			var ti := int(params.get("tile_index", -1))
			var prop_id2: String = session.get_property_id_for_tile(ti)
			var spec3: Dictionary = (session.data.get("properties") as Dictionary).get(prop_id2, {})
			var ps3: Dictionary = (session.state.get("properties", {}) as Dictionary).get(prop_id2, {})
			if int(ps3.get("owner_id", -1)) == -1 and cash >= int(spec3.get("price", 0)) + reserve and _tile_score(session, pid, ti) >= 90:
				return c
	# active skills (action phase)
	var sk := _choose_skill(session, pid, legal, cid, cash, diff)
	if not sk.is_empty():
		return sk
	# idle buff items in action phase
	for c in legal:
		if str(c.get("type", "")) != "use_item":
			continue
		var iid := str(c.get("item_id", ""))
		if iid == "teleport_ticket" or iid == "escape_pass":
			continue
		if iid == "shield_token" and (cash < 800 or int(me.get("debt", 0)) > 0):
			return c
		if iid in ["salary_coupon", "lucky_charm"] and _chance(session, 31, 80):
			return c
		if iid == "loaded_dice" and _in_double(session):
			return c
	# loan when broke (guarded by cash threshold; repay above requires keeping reserve)
	var loan := _bank_loan_cmd(session, pid, legal, cash)
	if not loan.is_empty():
		return loan
	# large-surplus partial repay only
	if not repay.is_empty() and int(repay.get("amount", 0)) >= 400:
		return repay
	# sell a building only when critically low on cash and in debt danger
	if cash < 80:
		for c in legal:
			if str(c.get("type", "")) == "sell_building":
				return c
	return {}


static func _choose_merchant(session, pid: int, legal: Array, reserve: int) -> Dictionary:
	var me := _player(session, pid)
	var stt: Dictionary = me.get("statuses", {})
	var priority := ["shield_token", "loaded_dice", "salary_coupon", "lucky_charm", "escape_pass", "teleport_ticket"]
	var flag_map := {"shield_token": "shield_active", "loaded_dice": "loaded_dice_active", "salary_coupon": "salary_double", "lucky_charm": "lucky_charm_active"}
	for iid in priority:
		for c in legal:
			if str(c.get("type", "")) == "merchant_buy" and str(c.get("item_id", "")) == iid:
				if flag_map.has(iid) and bool(stt.get(str(flag_map[iid]), false)):
					continue
				if flag_map.has(iid) and (me.get("items", []) as Array).has(iid):
					continue
				var spec: Dictionary = (session.data.get("items") as Dictionary).get(iid, {})
				if int(me.get("cash", 0)) - int(spec.get("price", 0)) >= reserve:
					return c
	return {}


static func _leader_id(session, pid: int) -> int:
	var best := -1
	var best_nw := -999999
	for p in (session.state.get("players", []) as Array):
		var oid := int(p.get("id", -1))
		if oid == pid or bool(p.get("eliminated", false)):
			continue
		var nw: int = session.get_net_worth(oid)
		if nw > best_nw:
			best_nw = nw
			best = oid
	return best


static func _choose_skill(session, pid: int, legal: Array, cid: String, cash: int, diff: String) -> Dictionary:
	var me := _player(session, pid)
	var skills: Array = []
	for c in legal:
		if str(c.get("type", "")) == "use_active_skill":
			skills.append(c)
	if skills.is_empty():
		return {}
	match cid:
		"agent", "farmer", "plumber", "postman":
			var gain_est := 0
			if cid == "agent":
				gain_est = mini(200, 25 * _owned_count(session, pid))
			elif cid == "farmer":
				gain_est = mini(200, 25 * _owned_low_count(session, pid))
			elif cid == "plumber":
				gain_est = mini(200, 20 * _total_levels(session, pid))
			else:
				gain_est = 90
			if cid == "postman":
				# Hold the flat +90 for cash trouble instead of spending it on
				# cooldown (postman also has the salary/special passives).
				return skills[0] if gain_est > 0 and (cash < 700 or int(me.get("debt", 0)) > 0) else {}
			return skills[0] if gain_est > 0 else {}
		"musician":
			return skills[0] if _alive_others(session, pid) > 0 else {}
		"doctor":
			return skills[0] if cash < 900 or int(me.get("debt", 0)) > 0 else {}
		"fortune_teller":
			return skills[0] if _in_double(session) or str(session.state.get("phase", "")) == "awaiting_action" else {}
		"banker":
			return skills[0] if cash < 600 else {}
		"vendor", "chef":
			return skills[0] if _owned_count(session, pid) > 0 else {}
		"investor":
			var best := {}
			var best_sc := -1
			for c in skills:
				var params: Dictionary = c.get("params", {})
				var dist := str(params.get("district_id", ""))
				var sc := 0
				var tiles: Array = (session.data.get("district_tiles") as Dictionary).get(dist, [])
				for ti_v in tiles:
					var ppid: String = session.get_property_id_for_tile(int(ti_v))
					var ps: Dictionary = (session.state.get("properties", {}) as Dictionary).get(ppid, {})
					if int(ps.get("owner_id", -1)) >= 0:
						sc += 10
					if _owns(session, pid, ppid):
						sc += 20
				if sc > best_sc:
					best_sc = sc
					best = c
			return best if best_sc > 0 else {}
		"architect", "designer", "painter":
			if skills.is_empty():
				return {}
			var pick: Dictionary = skills[_hash_pick(session, 41, skills.size())]
			if cid == "architect":
				return pick
			return pick if _chance(session, 42, 60 if diff == "easy" else 90) else {}
		"lawyer":
			var best2 := {}
			var best_sc2 := -1
			for c in skills:
				var params2: Dictionary = c.get("params", {})
				var prop_id: String = str(params2.get("property_id", ""))
				var spec: Dictionary = (session.data.get("properties") as Dictionary).get(prop_id, {})
				var ps2: Dictionary = (session.state.get("properties", {}) as Dictionary).get(prop_id, {})
				var sc2 := int(spec.get("price", 0)) + (100 if int(ps2.get("owner_id", -1)) == pid else 0)
				if sc2 > best_sc2:
					best_sc2 = sc2
					best2 = c
			return best2
		"photographer", "police", "hacker":
			var leader := _leader_id(session, pid)
			for c in skills:
				var params3: Dictionary = c.get("params", {})
				if int(params3.get("target_player_id", -99)) == leader:
					return c
			return skills[0]
		"thief":
			var best3 := {}
			var best_items := -1
			for c in skills:
				var params4: Dictionary = c.get("params", {})
				var tid := int(params4.get("target_player_id", -1))
				var n := (_player(session, tid).get("items", []) as Array).size()
				if n > best_items:
					best_items = n
					best3 = c
			return best3
		"magician":
			var my_pos := int(me.get("position", 0))
			var my_sc := _tile_score(session, pid, my_pos)
			for c in skills:
				var params5: Dictionary = c.get("params", {})
				var tid2 := int(params5.get("target_player_id", -1))
				var tsc := _tile_score(session, pid, int(_player(session, tid2).get("position", 0)))
				if tsc > my_sc + 40:
					return c
			return {}
	return {}


static func _owned_count(session, pid: int) -> int:
	var n := 0
	for k in (session.state.get("properties", {}) as Dictionary).keys():
		if int(((session.state.get("properties", {}) as Dictionary)[k] as Dictionary).get("owner_id", -1)) == pid:
			n += 1
	return n


static func _owned_low_count(session, pid: int) -> int:
	var n := 0
	for k in (session.state.get("properties", {}) as Dictionary).keys():
		var ps: Dictionary = (session.state.get("properties", {}) as Dictionary)[k]
		if int(ps.get("owner_id", -1)) == pid and int(ps.get("level", 0)) <= 1:
			n += 1
	return n


static func _total_levels(session, pid: int) -> int:
	var n := 0
	for k in (session.state.get("properties", {}) as Dictionary).keys():
		var ps: Dictionary = (session.state.get("properties", {}) as Dictionary)[k]
		if int(ps.get("owner_id", -1)) == pid:
			n += int(ps.get("level", 0))
	return n


static func _alive_others(session, pid: int) -> int:
	var n := 0
	for p in (session.state.get("players", []) as Array):
		if int(p.get("id", -1)) != pid and not bool(p.get("eliminated", false)):
			n += 1
	return n


static func _choose_pending(session, pid: int, pending: Dictionary) -> Dictionary:
	var legal: Array = session.get_legal_commands(pid)
	var me := _player(session, pid)
	var cash := int(me.get("cash", 0))
	var diff := _difficulty(session)
	var reserve := _reserve(session)
	var ptype := str(pending.get("type", ""))
	if ptype == "buy_property":
		var price := int(pending.get("price", 0))
		var prop_id := str(pending.get("property_id", ""))
		var want := false
		if cash >= price:
			var district := str(((session.data.get("properties") as Dictionary).get(prop_id, {}) as Dictionary).get("district_id", ""))
			var tiles: Array = (session.data.get("district_tiles") as Dictionary).get(district, [])
			var completes := true
			for ti_v in tiles:
				var tid: String = session.get_property_id_for_tile(int(ti_v))
				if tid != prop_id and not _owns(session, pid, tid):
					completes = false
			var surplus := cash - price
			if completes and surplus >= 0:
				want = true
			elif surplus >= reserve:
				want = true
			elif diff == "hard" and surplus >= 80:
				want = true
			elif diff == "easy" and surplus >= 500 and _chance(session, 51, 40):
				want = false
		for c in legal:
			if str(c.get("choice", "")) == ("buy" if want else "decline"):
				return c
		return legal[0] if not legal.is_empty() else {}
	if ptype == "airport_flight":
		var fee := int(pending.get("fee", 0))
		var free := bool(pending.get("free", false))
		var best := {}
		var best_sc := 60
		for c in legal:
			var choice = c.get("choice", null)
			if choice is Dictionary and str((choice as Dictionary).get("action", "")) == "fly":
				var ti := int((choice as Dictionary).get("tile_index", -1))
				var sc := _tile_score(session, pid, ti)
				var prop_id2: String = session.get_property_id_for_tile(ti)
				var ps: Dictionary = (session.state.get("properties", {}) as Dictionary).get(prop_id2, {})
				if int(ps.get("owner_id", -1)) == -1:
					var spec: Dictionary = (session.data.get("properties") as Dictionary).get(prop_id2, {})
					if cash - fee < int(spec.get("price", 0)) + 60 and not free:
						sc -= 40
				if sc > best_sc and (free or cash - fee >= reserve - 100):
					best_sc = sc
					best = c
		if not best.is_empty():
			return best
		for c in legal:
			var choice2 = c.get("choice", null)
			if choice2 is Dictionary and str((choice2 as Dictionary).get("action", "")) == "skip":
				return c
		return legal[0] if not legal.is_empty() else {}
	if ptype == "card_choice":
		var card_id := str(pending.get("card_id", ""))
		var card: Dictionary = (session.data.get("cards") as Dictionary).get(card_id, {})
		var eff: Dictionary = card.get("effect", {})
		var best_id := ""
		var best_val := -999999
		for o in (eff.get("options", []) as Array):
			var oe: Dictionary = o.get("effect", {})
			var val := _option_value(session, pid, oe)
			if val > best_val:
				best_val = val
				best_id = str(o.get("id", ""))
		for c in legal:
			if str(c.get("choice", "")) == best_id:
				return c
		return legal[0] if not legal.is_empty() else {}
	if ptype == "trade_offer":
		var offer: Dictionary = pending.get("offer", {})
		var request: Dictionary = pending.get("request", {})
		var offer_val := _side_value(session, offer)
		var request_val := _side_value(session, request)
		var me_now := _player(session, pid)
		var need_cash := int(me_now.get("cash", 0)) < 180 or int(me_now.get("debt", 0)) > 0
		var tol := 0.12 if diff == "easy" else (0.03 if diff == "hard" else 0.07)
		if need_cash:
			tol += 0.08
		# Accept only if what we receive fairly covers what we give up.
		# (Previously inverted: request >= offer*(1-tol) accepted ~everything.)
		var accept := request_val > 0 and offer_val >= int(float(request_val) * (1.0 - tol))
		# District-completion premium: a property that completes the proposer's
		# district (or breaks our own 2-of-3) is worth more than market value.
		if accept and request_val > 0:
			var proposer_id := int(pending.get("from_id", -1))
			var premium := 1.10 if diff == "easy" else (1.25 if diff == "hard" else 1.18)
			if need_cash:
				premium = 1.05
			for v in (request.get("property_ids", []) as Array):
				var spec2: Dictionary = (session.data.get("properties") as Dictionary).get(str(v), {})
				var district2 := str(spec2.get("district_id", ""))
				var tiles2: Array = (session.data.get("district_tiles") as Dictionary).get(district2, [])
				var proposer_other := 0
				var mine := 0
				for ti_v2 in tiles2:
					var ott2: String = session.get_property_id_for_tile(int(ti_v2))
					if ott2 != str(v) and proposer_id >= 0 and _owns(session, proposer_id, ott2):
						proposer_other += 1
					if ott2 != str(v) and _owns(session, pid, ott2):
						mine += 1
				if tiles2.size() >= 3 and (proposer_other == tiles2.size() - 1 or mine == tiles2.size() - 1):
					accept = offer_val >= int(float(request_val) * premium)
					break
		for c in legal:
			if str(c.get("choice", "")) == ("accept" if accept else "decline"):
				return c
		return legal[0] if not legal.is_empty() else {}
	if ptype == "fork_choice":
		var remaining := int(pending.get("remaining_steps", 1))
		var best_next := -1
		var best_sc := -999999
		for o in (pending.get("options", []) as Array):
			var nx := int((o as Dictionary).get("next_index", -1))
			if nx < 0:
				continue
			var path: Array = [nx]
			var cur := nx
			for k2 in maxi(0, remaining - 1):
				var nn2 := _nexts_of(session, cur)
				if nn2.is_empty():
					break
				cur = int(nn2[0])
				path.append(cur)
			var sc := _tile_score(session, pid, cur)
			if path.has(0):
				sc += 60
			for t_v3 in path:
				sc += maxi(0, _tile_score(session, pid, int(t_v3))) / 8
			if sc > best_sc:
				best_sc = sc
				best_next = nx
		for c2 in legal:
			var ch2 = c2.get("choice", null)
			if ch2 is Dictionary and int((ch2 as Dictionary).get("next_index", -99)) == best_next:
				return c2
		return legal[0] if not legal.is_empty() else {}
	# generic fallback: decline/skip preference
	for pref in ["decline", "skip"]:
		for c in legal:
			var ch = c.get("choice", null)
			if str(ch) == pref or (ch is Dictionary and str((ch as Dictionary).get("action", "")) == pref):
				return c
	return legal[0] if not legal.is_empty() else {}


static func _option_value(session, pid: int, eff: Dictionary) -> int:
	var etype := str(eff.get("type", ""))
	match etype:
		"gain_money":
			return int(eff.get("amount", 0))
		"gain_item":
			var items_arr: Array = _player(session, pid).get("items", [])
			if items_arr.size() >= 4:
				return 80
			var iid := str(eff.get("item_id", "random"))
			if iid == "random":
				return 120
			var spec: Dictionary = (session.data.get("items") as Dictionary).get(iid, {})
			return int(spec.get("price", 100))
		"move_forward":
			var pos := int(_player(session, pid).get("position", 0))
			var walked2 := _walk_main(session, pos, int(eff.get("steps", 0)))
			var dest := int(walked2[walked2.size() - 1]) if not walked2.is_empty() else pos
			return 40 + _tile_score(session, pid, dest)
		"lose_money":
			return -int(eff.get("amount", 0))
	return 0


static func choose_trade(session, player_id: int) -> Dictionary:
	if session == null or session.state.is_empty():
		return {}
	var st: Dictionary = session.state
	if str(st.get("phase", "")) == "finished" or st.get("pending", null) != null:
		return {}
	if int(st.get("current_player_index", -1)) != player_id:
		return {}
	var legal: Array = session.get_legal_commands(player_id)
	var tpl := _find_cmd(legal, "propose_trade")
	if tpl.is_empty():
		return {}
	var me := _player(session, player_id)
	var cash := int(me.get("cash", 0))
	var diff := _difficulty(session)
	# Propose rarely (was easy 1/6, normal 1/3, hard 1/2 of turns, plus an
	# unthrottled district path: ~39 proposals/game, 100% accepted).
	var throttle := 12 if diff == "easy" else (5 if diff == "hard" else 8)
	if _hash_pick(session, 71 + player_id, throttle) != 0:
		return {}
	# find district-completing purchase first
	var targets: Array = tpl.get("target_ids", [])
	for tid_v in targets:
		var tid := int(tid_v)
		var tp := _player(session, tid)
		if tp.is_empty() or bool(tp.get("eliminated", false)):
			continue
		for k in (st.get("properties", {}) as Dictionary).keys():
			var ps: Dictionary = (st.get("properties", {}) as Dictionary)[k]
			if int(ps.get("owner_id", -1)) != tid or bool(ps.get("mortgaged", false)) or int(ps.get("protected_turns", 0)) > 0:
				continue
			var spec: Dictionary = (session.data.get("properties") as Dictionary).get(str(k), {})
			var district := str(spec.get("district_id", ""))
			var tiles: Array = (session.data.get("district_tiles") as Dictionary).get(district, [])
			var mine_other := 0
			for ti_v in tiles:
				var ott: String = session.get_property_id_for_tile(int(ti_v))
				if ott != str(k) and _owns(session, player_id, ott):
					mine_other += 1
			if tiles.size() >= 3 and mine_other == tiles.size() - 1:
				var market := _prop_value(session, str(k))
				# Pay the completion premium the acceptor demands; skip the
				# trade entirely if we cannot afford it (no lowball spam).
				var premium_factor := 1.12 if diff == "easy" else (1.30 if diff == "hard" else 1.20)
				var offer_cash := int(float(market) * premium_factor)
				if offer_cash > 0 and offer_cash <= cash:
					return {"type": "propose_trade", "player_id": player_id, "target_id": tid, "offer": {"cash": offer_cash, "property_ids": []}, "request": {"cash": 0, "property_ids": [str(k)]}}
	# generic: buy cheapest unprotected property of richest affordable target at market
	var best_prop := ""
	var best_price := 999999
	var best_target := -1
	for tid_v2 in targets:
		var tid2 := int(tid_v2)
		var tp2 := _player(session, tid2)
		if tp2.is_empty() or bool(tp2.get("eliminated", false)):
			continue
		for k2 in (st.get("properties", {}) as Dictionary).keys():
			var ps2: Dictionary = (st.get("properties", {}) as Dictionary)[k2]
			if int(ps2.get("owner_id", -1)) != tid2 or bool(ps2.get("mortgaged", false)) or int(ps2.get("protected_turns", 0)) > 0:
				continue
			var market2 := _prop_value(session, str(k2))
			if market2 < best_price:
				best_price = market2
				best_prop = str(k2)
				best_target = tid2
	if best_prop != "" and cash >= best_price:
		var factor := 0.92 if diff == "easy" else (1.02 if diff == "hard" else 0.97)
		var offer_cash2 := mini(cash, int(float(best_price) * factor))
		if offer_cash2 > 0:
			return {"type": "propose_trade", "player_id": player_id, "target_id": best_target, "offer": {"cash": offer_cash2, "property_ids": []}, "request": {"cash": 0, "property_ids": [best_prop]}}
	return {}
