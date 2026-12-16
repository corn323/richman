extends SceneTree
## Headless auto-play probe: drives a full game with Core + AiController only.
## Confirms the rules engine reaches "finished" and measures how many commands
## a capture playthrough would need.
## Usage: godot --headless --path GodotProject --script res://Tools/auto_play_probe.gd

const DATA_LOADER_PATH := "res://Scripts/data/data_loader.gd"
const SESSION_PATH := "res://Scripts/core/game_session.gd"
const AI_PATH := "res://Scripts/ai/ai_controller.gd"

func _initialize() -> void:
	var data_loader: GDScript = load(DATA_LOADER_PATH)
	var session_script: GDScript = load(SESSION_PATH)
	var ai: GDScript = load(AI_PATH)
	var data = data_loader.load_game_data()
	if data == null:
		print("PROBE: data missing")
		quit(1)
		return
	var errs: Array = data.get("errors")
	if not errs.is_empty():
		print("PROBE: data errors: %s" % str(errs))
	var session = session_script.new_game({
		"player_count": 2, "human_index": 0,
		"character_ids": ["agent", "banker"], "difficulty": "normal", "seed": 20261216,
	}, data)
	if session == null:
		print("PROBE: new_game returned null")
		quit(1)
		return
	var commands := 0
	var guard := 0
	var phase_counts := {}
	while str(session.state.get("phase", "")) != "finished" and guard < 20000:
		guard += 1
		var pid := _acting_player(session)
		var cmd: Dictionary = ai.choose_command(session, pid)
		if cmd.is_empty():
			print("PROBE: AI returned no command at guard=%d phase=%s pid=%d" % [guard, str(session.state.get("phase", "")), pid])
			break
		var res: Dictionary = session.execute(cmd)
		if not bool(res.get("ok", false)):
			print("PROBE: command failed %s -> %s" % [str(cmd), str(res.get("error", ""))])
			break
		commands += 1
		var ph := str(session.state.get("phase", ""))
		phase_counts[ph] = int(phase_counts.get(ph, 0)) + 1
	print("PROBE: commands=%d guard=%d phase=%s round=%d turns=%d winner=%d reason=%s" % [
		commands, guard, str(session.state.get("phase", "")),
		int(session.state.get("round_number", 0)), int(session.state.get("turn_count", 0)),
		int(session.state.get("winner_id", -1)), str(session.state.get("finish_reason", ""))])
	print("PROBE: phases=%s" % str(phase_counts))
	quit(0)

func _acting_player(session) -> int:
	var pending = session.state.get("pending", null)
	if pending is Dictionary:
		return int(pending.get("player_id", -1))
	return int(session.state.get("current_player_index", -1))
