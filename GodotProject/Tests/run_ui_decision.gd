extends Node
## UI decision-flow test (Richman 2.1): drives the REAL Main scene, real
## GamePanels buttons and real Core session — no fabricated commands for
## choices. Verifies the fork window lifecycle by decision_id:
##   open -> choose -> window gone immediately (before the walk) ->
##   double/stale signals ignored -> chained decision opens fresh ->
##   AI fork leaves no window behind.
## Run: godot --path GodotProject res://Tests/run_ui_decision.tscn

var _pass := 0
var _fail := 0
var _fails: Array = []

func check(cond: bool, name: String) -> void:
	if cond:
		_pass += 1
		print("PASS: ", name)
	else:
		_fail += 1
		_fails.append(name)
		print("FAIL: ", name)

func _ready() -> void:
	_run()

func _wait_idle(main, max_frames := 2400) -> bool:
	for i in max_frames:
		if not main._busy and not main.animator.is_playing():
			return true
		await get_tree().process_frame
	return not main._busy and not main.animator.is_playing()

func _setup_roll(main, sess, pid: int) -> void:
	var players: Array = sess.state.get("players", [])
	(players[pid] as Dictionary)["position"] = 6
	(players[pid] as Dictionary)["detained"] = null
	(players[pid] as Dictionary)["consecutive_doubles"] = 0
	(players[pid] as Dictionary)["cash"] = 3000
	sess.state["current_player_index"] = pid
	sess.state["phase"] = "waiting_roll"
	sess.state["pending"] = null
	sess.state["hospital_skip"] = false
	sess.state["must_end_turn"] = false
	(sess.state.get("flow", {}) as Dictionary)["double"] = false
	main._force_dice_pair(sess, 1, 2)
	main.panels.close()

func _run() -> void:
	var packed: PackedScene = load("res://Scenes/Main.tscn")
	var main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	check(main.core_ready and main.data_ready, "main: core+data ready")
	check(main.panels != null, "main: panels exist")
	AppSettings.set_value("anim_speed", 4.0)
	main._start_game({"player_count": 2, "human_index": 0,
		"character_ids": ["agent", "banker"], "difficulty": "normal", "seed": 20261216})
	await get_tree().process_frame
	await get_tree().process_frame
	await _wait_idle(main)
	var sess = main.session
	check(sess != null, "game: session started")

	# ---- Scenario A: main route, chained buy decision -------------------
	_setup_roll(main, sess, 0)
	var roll_a: Dictionary = main._find_legal("roll_dice")
	check(not roll_a.is_empty(), "A: roll legal from tile 6")
	main._execute_command(roll_a)
	check(await _wait_idle(main), "A: roll animation finished")
	var pend_a = sess.state.get("pending", null)
	check(pend_a is Dictionary and str((pend_a as Dictionary).get("type", "")) == "fork_choice",
		"A: fork pending after 1+2 from tile 6")
	var fid_a := int((pend_a as Dictionary).get("decision_id", -1))
	check(main.panels.is_decision_open(fid_a), "A: fork window bound to its decision_id")
	check(main.panels.decision_type() == "fork_choice", "A: window records decision_type")
	check(main.panels.decision_player_id() == 0, "A: window records player_id")
	var btn_main: Button = main._find_button_by_meta(main.panels, "choice_next_index", 9)
	var btn_branch_a: Button = main._find_button_by_meta(main.panels, "choice_next_index", 36)
	check(btn_main != null, "A: main-route button exists")
	check(btn_branch_a != null, "A: branch-route button exists")
	if btn_main != null:
		btn_main.pressed.emit()
		# Core confirmed the choice synchronously; the window must already
		# be gone while the movement animation is still playing.
		check(not main.panels.is_decision_open(fid_a), "A: fork window closed immediately on choice")
		check(main._busy or main.animator.is_playing(), "A: walk animation follows the close")
		var pos_after_choice := int((sess.state.get("players", [])[0] as Dictionary).get("position", -1))
		btn_main.pressed.emit()  # stale/double trigger from the spent window
		await get_tree().process_frame
		await get_tree().process_frame
		check(int((sess.state.get("players", [])[0] as Dictionary).get("position", -1)) == pos_after_choice,
			"A: double-trigger on spent button ignored")
	check(await _wait_idle(main), "A: walk finished")
	var pend_buy = sess.state.get("pending", null)
	check(pend_buy is Dictionary and str((pend_buy as Dictionary).get("type", "")) == "buy_property",
		"A: chained buy decision after landing on tile 9")
	var bid := int((pend_buy as Dictionary).get("decision_id", -1)) if pend_buy is Dictionary else -1
	check(bid > 0 and bid != fid_a, "A: buy decision has a fresh decision_id")
	check(main.panels.is_decision_open(bid), "A: buy window bound to the new id")
	check(not main.panels.is_decision_open(fid_a), "A: old fork id stays closed")
	# Stale fork signal must not touch state or the new window.
	var before := JSON.stringify(sess.serialize())
	var stale_cmd := {"type": "resolve_decision", "player_id": 0, "decision_id": fid_a,
		"choice": {"action": "take_route", "next_index": 9}}
	main.panels.emit_decision_choice(stale_cmd)
	main._execute_command(stale_cmd)
	await get_tree().process_frame
	await get_tree().process_frame
	check(JSON.stringify(sess.serialize()) == before, "A: stale fork signal ignored by panels+main")
	check(main.panels.is_decision_open(bid), "A: buy window unaffected by stale fork signal")
	# Decline the purchase via the real button.
	var btn_decline: Button = main._find_button_by_meta(main.panels, "choice_action", "decline")
	check(btn_decline != null, "A: decline button exists on buy window")
	if btn_decline != null:
		btn_decline.pressed.emit()
		check(not main.panels.is_decision_open(bid), "A: buy window closed immediately on decline")
	check(await _wait_idle(main), "A: idle after decline")
	check(not main.panels.is_decision_open(), "A: no decision window left open")

	# ---- Scenario B: branch route to the bank ---------------------------
	_setup_roll(main, sess, 0)
	var roll_b: Dictionary = main._find_legal("roll_dice")
	main._execute_command(roll_b)
	check(await _wait_idle(main), "B: roll animation finished")
	var pend_b = sess.state.get("pending", null)
	check(pend_b is Dictionary and str((pend_b as Dictionary).get("type", "")) == "fork_choice",
		"B: fork pending")
	var fid_b := int((pend_b as Dictionary).get("decision_id", -1))
	var btn_branch: Button = main._find_button_by_meta(main.panels, "choice_next_index", 36)
	check(btn_branch != null, "B: branch button exists")
	if btn_branch != null:
		btn_branch.pressed.emit()
		check(not main.panels.is_decision_open(fid_b), "B: fork window closed immediately on branch choice")
	check(await _wait_idle(main), "B: walk finished")
	check(int((sess.state.get("players", [])[0] as Dictionary).get("position", -1)) == 36,
		"B: pawn landed on bank tile 36 via branch")
	check(not main.panels.is_decision_open(), "B: no decision window left open")

	# ---- Scenario C: AI fork leaves no window behind --------------------
	_setup_roll(main, sess, 1)
	main._maybe_run_ai()
	var leaked := false
	var deadline := Time.get_ticks_msec() + 90000
	while main._ai_running and Time.get_ticks_msec() < deadline:
		if main.panels.is_decision_open() and main.panels.decision_player_id() == 1:
			leaked = true
		await get_tree().create_timer(0.1).timeout
	check(not main._ai_running, "C: AI loop finished")
	check(not leaked, "C: no AI decision window ever leaked on screen")
	check(await _wait_idle(main), "C: idle after AI turn")
	var pend_c = sess.state.get("pending", null)
	if pend_c is Dictionary:
		check(int((pend_c as Dictionary).get("player_id", -1)) == 0,
			"C: any remaining pending belongs to the human")
		check(main.panels.is_decision_open(int((pend_c as Dictionary).get("decision_id", -1))),
			"C: human pending (if any) has its own window")
	else:
		check(not main.panels.is_decision_open(), "C: no stale window after AI fork turn")

	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	for f in _fails:
		print("FAILED: ", f)
	get_tree().quit(1 if _fail > 0 else 0)
