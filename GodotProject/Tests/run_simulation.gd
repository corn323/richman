extends SceneTree
## 1000-game headless simulation: godot --headless --path GodotProject --script res://Tests/run_simulation.gd -- --games=1000 --seed=20261216 [--quick=N]

var _data = null
var _sess = null
var _ai = null
var _failures: Array = []


func _initialize() -> void:
	var games := 1000
	var base_seed := 20261216
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if s.begins_with("--games="):
			games = int(s.trim_prefix("--games="))
		elif s.begins_with("--quick="):
			games = int(s.trim_prefix("--quick="))
		elif s.begins_with("--seed="):
			base_seed = int(s.trim_prefix("--seed="))
	var loader = load("res://Scripts/data/data_loader.gd")
	_data = loader.load_game_data()
	_sess = load("res://Scripts/core/game_session.gd")
	_ai = load("res://Scripts/ai/ai_controller.gd")
	if _data == null or not (_data.errors as Array).is_empty():
		print("SIM_FAIL data errors=", _data.errors if _data != null else "null")
		quit(1)
		return
	var t0 := Time.get_ticks_msec()
	var order: Array = _data.character_order
	var rows: Array = []
	var agg := {
		"games": 0, "total_turns": 0, "total_rounds": 0, "total_commands": 0, "total_events": 0,
		"bankruptcies": 0, "loans_taken": 0, "interest_total": 0, "properties_bought": 0,
		"upgrades": 0, "mortgages": 0, "cards_drawn": 0, "items_bought": 0, "items_used": 0,
		"trades_proposed": 0, "trades_accepted": 0, "skills_used": 0,
		"reason_last": 0, "reason_round": 0, "max_cash_overall": 0,
	}
	var wins_by_char := {}
	var appearances_by_char := {}
	var diff_counts := {"easy": 0, "normal": 0, "hard": 0}
	var pc_counts := {"2": 0, "3": 0, "4": 0}
	for gi in range(games):
		if not _failures.is_empty():
			break
		var pc: int = [2, 3, 4][gi % 3]
		var diff: String = ["easy", "normal", "hard"][(gi / 3) % 3]
		var seed_i: int = base_seed + gi * 1000003
		var chars: Array = []
		var start_idx: int = (gi * 7) % 24
		for k in range(pc):
			chars.append(str(order[(start_idx + k) % 24]))
		for cval in chars:
			appearances_by_char[str(cval)] = int(appearances_by_char.get(str(cval), 0)) + 1
		diff_counts[diff] = int(diff_counts.get(diff, 0)) + 1
		pc_counts[str(pc)] = int(pc_counts.get(str(pc), 0)) + 1
		var cfg := {"player_count": pc, "character_ids": chars, "difficulty": diff, "seed": seed_i}
		var session = _sess.new_game(cfg, _data)
		if session == null:
			_failures.append("game %d new_game null cfg=%s" % [gi, str(cfg)])
			break
		var stats := {"bankruptcies": 0, "loans_taken": 0, "interest_total": 0, "properties_bought": 0, "upgrades": 0, "mortgages": 0, "cards_drawn": 0, "items_bought": 0, "items_used": 0, "trades_proposed": 0, "trades_accepted": 0, "skills_used": 0, "events": 0, "max_cash": 0}
		var cmds := 0
		var guard := 100000
		var ok_game := true
		while str(session.state.phase) != "finished" and cmds < guard:
			var actor: int = int(session.state.pending.player_id) if session.state.pending != null else int(session.state.current_player_index)
			var cmd: Dictionary = _ai.choose_command(session, actor)
			if cmd.is_empty():
				_failures.append("game %d empty AI cmd actor=%d phase=%s pending=%s" % [gi, actor, str(session.state.phase), str(session.state.pending)])
				ok_game = false
				break
			if str(cmd.get("type", "")) == "end_turn" and session.state.pending == null:
				var trade: Dictionary = _ai.choose_trade(session, actor)
				if not trade.is_empty():
					cmd = trade
			var r: Dictionary = session.execute(cmd)
			cmds += 1
			if not bool(r.get("ok", false)):
				_failures.append("game %d illegal AI cmd=%s err=%s phase=%s" % [gi, str(cmd), str(r.get("error", "")), str(session.state.phase)])
				ok_game = false
				break
			var evs: Array = r.get("events", [])
			stats["events"] = int(stats["events"]) + evs.size()
			for e in evs:
				_count_event(stats, e)
			var inv := _check_invariants(session)
			if inv != "":
				_failures.append("game %d invariant %s after cmd=%s" % [gi, inv, str(cmd)])
				ok_game = false
				break
			for p in (session.state.players as Array):
				stats["max_cash"] = maxi(int(stats["max_cash"]), int(p.get("cash", 0)))
		if ok_game and str(session.state.phase) != "finished":
			_failures.append("game %d deadlock cmds=%d phase=%s turn=%d" % [gi, cmds, str(session.state.phase), int(session.state.turn_count)])
			ok_game = false
		if not ok_game:
			break
		agg["games"] = int(agg["games"]) + 1
		agg["total_turns"] = int(agg["total_turns"]) + int(session.state.turn_count)
		agg["total_rounds"] = int(agg["total_rounds"]) + int(session.state.round_number)
		agg["total_commands"] = int(agg["total_commands"]) + cmds
		agg["total_events"] = int(agg["total_events"]) + int(stats["events"])
		for kk in ["bankruptcies", "loans_taken", "interest_total", "properties_bought", "upgrades", "mortgages", "cards_drawn", "items_bought", "items_used", "trades_proposed", "trades_accepted", "skills_used"]:
			agg[kk] = int(agg[kk]) + int(stats[kk])
		agg["max_cash_overall"] = maxi(int(agg["max_cash_overall"]), int(stats["max_cash"]))
		var winner := int(session.state.winner_id)
		var reason := str(session.state.finish_reason)
		if reason == "last_player_standing":
			agg["reason_last"] = int(agg["reason_last"]) + 1
		elif reason == "round_limit":
			agg["reason_round"] = int(agg["reason_round"]) + 1
		if winner >= 0 and winner < chars.size():
			wins_by_char[str(chars[winner])] = int(wins_by_char.get(str(chars[winner]), 0)) + 1
		rows.append({
			"game_index": gi, "seed": seed_i, "player_count": pc, "difficulty": diff,
			"characters": "|".join(chars), "winner": winner, "reason": reason,
			"rounds": int(session.state.round_number), "turns": int(session.state.turn_count),
			"commands": cmds, "events": int(stats["events"]), "bankruptcies": int(stats["bankruptcies"]),
			"loans_taken": int(stats["loans_taken"]), "interest_total": int(stats["interest_total"]),
			"properties_bought": int(stats["properties_bought"]), "upgrades": int(stats["upgrades"]),
			"mortgages": int(stats["mortgages"]), "cards_drawn": int(stats["cards_drawn"]),
			"items_bought": int(stats["items_bought"]), "items_used": int(stats["items_used"]),
			"trades_proposed": int(stats["trades_proposed"]), "trades_accepted": int(stats["trades_accepted"]),
			"skills_used": int(stats["skills_used"]), "max_cash": int(stats["max_cash"]), "error": "",
		})
		if (gi + 1) % 100 == 0:
			print("SIM progress %d/%d elapsed_ms=%d" % [gi + 1, games, Time.get_ticks_msec() - t0])
	var elapsed_ms := Time.get_ticks_msec() - t0
	var gdone: int = int(agg["games"])
	var summary := {
		"games_requested": games, "games_completed": gdone, "base_seed": base_seed,
		"failures": _failures.size(), "failure_details": _failures.slice(0, 20),
		"elapsed_ms": elapsed_ms,
		"avg_turns": float(int(agg["total_turns"])) / float(maxi(1, gdone)),
		"avg_rounds": float(int(agg["total_rounds"])) / float(maxi(1, gdone)),
		"avg_commands": float(int(agg["total_commands"])) / float(maxi(1, gdone)),
		"avg_events": float(int(agg["total_events"])) / float(maxi(1, gdone)),
		"bankruptcies_per_game": float(int(agg["bankruptcies"])) / float(maxi(1, gdone)),
		"totals": agg, "wins_by_character": wins_by_char, "appearances_by_character": appearances_by_char,
		"difficulty_counts": diff_counts, "player_count_counts": pc_counts,
	}
	var csv := "game_index,seed,player_count,difficulty,characters,winner,reason,rounds,turns,commands,events,bankruptcies,loans_taken,interest_total,properties_bought,upgrades,mortgages,cards_drawn,items_bought,items_used,trades_proposed,trades_accepted,skills_used,max_cash,error\n"
	for row in rows:
		csv += "%d,%d,%d,%s,%s,%d,%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%s\n" % [int(row.game_index), int(row.seed), int(row.player_count), str(row.difficulty), str(row.characters), int(row.winner), str(row.reason), int(row.rounds), int(row.turns), int(row.commands), int(row.events), int(row.bankruptcies), int(row.loans_taken), int(row.interest_total), int(row.properties_bought), int(row.upgrades), int(row.mortgages), int(row.cards_drawn), int(row.items_bought), int(row.items_used), int(row.trades_proposed), int(row.trades_accepted), int(row.skills_used), int(row.max_cash), str(row.error)]
	var dirs: Array = _output_dirs()
	for d in dirs:
		DirAccess.make_dir_recursive_absolute(str(d))
		var fj := FileAccess.open(str(d) + "/summary.json", FileAccess.WRITE)
		if fj != null:
			fj.store_string(JSON.stringify(summary, "  "))
			fj.close()
		var fc := FileAccess.open(str(d) + "/games.csv", FileAccess.WRITE)
		if fc != null:
			fc.store_string(csv)
			fc.close()
	print("SIM_RESULT games=%d/%d failures=%d elapsed_ms=%d avg_turns=%.1f avg_commands=%.1f bankruptcies_per_game=%.2f loans=%d trades=%d/%d skills=%d items=%d/%d cards=%d" % [gdone, games, _failures.size(), elapsed_ms, float(summary["avg_turns"]), float(summary["avg_commands"]), float(summary["bankruptcies_per_game"]), int(agg["loans_taken"]), int(agg["trades_proposed"]), int(agg["trades_accepted"]), int(agg["skills_used"]), int(agg["items_bought"]), int(agg["items_used"]), int(agg["cards_drawn"])])
	print("SIM_OUTPUT_DIRS ", str(dirs))
	for f in _failures.slice(0, 10):
		print("SIM_FAILURE: ", f)
	quit(1 if not _failures.is_empty() else 0)


func _count_event(stats: Dictionary, e: Dictionary) -> void:
	match str(e.get("type", "")):
		"PlayerBankrupt":
			stats["bankruptcies"] = int(stats["bankruptcies"]) + 1
		"BankLoanTaken":
			stats["loans_taken"] = int(stats["loans_taken"]) + 1
		"InterestCharged":
			stats["interest_total"] = int(stats["interest_total"]) + int(e.get("interest", 0))
		"PropertyPurchased":
			stats["properties_bought"] = int(stats["properties_bought"]) + 1
		"PropertyUpgraded":
			stats["upgrades"] = int(stats["upgrades"]) + 1
		"PropertyMortgaged":
			stats["mortgages"] = int(stats["mortgages"]) + 1
		"CardDrawn":
			stats["cards_drawn"] = int(stats["cards_drawn"]) + 1
		"ItemPurchased":
			stats["items_bought"] = int(stats["items_bought"]) + 1
		"ItemUsed":
			stats["items_used"] = int(stats["items_used"]) + 1
		"TradeProposed":
			stats["trades_proposed"] = int(stats["trades_proposed"]) + 1
		"TradeResolved":
			if bool(e.get("accepted", false)):
				stats["trades_accepted"] = int(stats["trades_accepted"]) + 1
		"ActiveSkillUsed":
			stats["skills_used"] = int(stats["skills_used"]) + 1


func _check_invariants(session) -> String:
	var st: Dictionary = session.state
	var players: Array = st.get("players", [])
	for p in players:
		var pid := int(p.get("id", -1))
		if not bool(p.get("eliminated", false)) and int(p.get("cash", -1)) < 0:
			return "negative_cash_p%d" % pid
		if int(p.get("debt", -1)) < 0:
			return "negative_debt_p%d" % pid
		if (p.get("items", []) as Array).size() > 4:
			return "inventory_over_p%d" % pid
		var pos := int(p.get("position", -1))
		if pos < 0 or pos >= (session.data.get("board") as Array).size():
			return "bad_position_p%d" % pid
	var props: Dictionary = st.get("properties", {})
	for k in props.keys():
		var ps: Dictionary = props[k]
		var lvl := int(ps.get("level", 0))
		if lvl < 0 or lvl > 3:
			return "bad_level_" + str(k)
		if bool(ps.get("mortgaged", false)) and lvl != 0:
			return "mortgaged_with_level_" + str(k)
		var owner := int(ps.get("owner_id", -1))
		if owner < -1 or owner >= players.size():
			return "bad_owner_" + str(k)
		if owner >= 0 and bool((players[owner] as Dictionary).get("eliminated", false)):
			return "eliminated_owns_" + str(k)
	var phase := str(st.get("phase", ""))
	var pending = st.get("pending", null)
	if phase == "awaiting_decision" and pending == null:
		return "decision_without_pending"
	if phase != "awaiting_decision" and phase != "finished" and pending != null:
		return "pending_outside_decision"
	if int(st.get("rng_state", 0)) == 0:
		return "rng_zero"
	if phase != "finished":
		var cur := int(st.get("current_player_index", -1))
		if cur < 0 or cur >= players.size():
			return "bad_current"
		if bool((players[cur] as Dictionary).get("eliminated", false)):
			return "current_eliminated"
	else:
		if (st.get("rankings", []) as Array).size() != players.size():
			return "bad_rankings"
	return ""


func _output_dirs() -> Array:
	var primary := ProjectSettings.globalize_path("res://artifacts/simulation")
	var out: Array = [primary]
	var suffix := "GodotProject/artifacts/simulation"
	if primary.replace("\\", "/").ends_with(suffix):
		var base := primary.replace("\\", "/").substr(0, primary.replace("\\", "/").length() - suffix.length())
		out.append(base + "artifacts/simulation")
	return out
