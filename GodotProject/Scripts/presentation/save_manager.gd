class_name SaveManager
extends RefCounted
## Save/load slots. Format per docs/ARCHITECTURE.md section 5.
## user://saves/slot_1..3.json + autosave.json, canonical SHA-256 checksum.

const SAVE_DIR := "user://saves"
const SLOTS := ["slot_1", "slot_2", "slot_3", "autosave"]
const FORMAT_VERSION := 1
const APP_VERSION := "0.1.0"

static func ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

static func slot_path(slot: String) -> String:
	return SAVE_DIR.path_join(slot + ".json")

static func canonical(value: Variant) -> String:
	return JSON.stringify(_sorted(value), "", true)

static func _sorted(value: Variant) -> Variant:
	if value is Dictionary:
		var d: Dictionary = value
		var keys := d.keys()
		keys.sort()
		var out := {}
		for k in keys:
			out[str(k)] = _sorted(d[k])
		return out
	elif value is Array:
		var arr: Array = value
		var out_arr: Array = []
		for v in arr:
			out_arr.append(_sorted(v))
		return out_arr
	return value

static func checksum_of(state: Dictionary) -> String:
	# A JSON round-trip turns integers into floats, so normalise through JSON
	# first: the checksum then matches exactly what read_slot sees on load.
	var normalized: Variant = JSON.parse_string(JSON.stringify(state))
	if normalized is Dictionary:
		return canonical(normalized).sha256_text()
	return canonical(state).sha256_text()

static func save_session(session, slot: String, state_override: Dictionary = {}) -> String:
	ensure_dir()
	if session == null and state_override.is_empty():
		return "no_session"
	var state: Dictionary = state_override
	if session != null and session.has_method("serialize"):
		state = session.serialize()
	if state.is_empty():
		return "empty_state"
	var payload := {
		"format_version": FORMAT_VERSION,
		"app_version": APP_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"meta": build_meta(state),
		"checksum": checksum_of(state),
		"state": state,
	}
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f == null:
		return "write_failed"
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return ""

static func build_meta(state: Dictionary) -> Dictionary:
	var players: Array = state.get("players", [])
	var human_index := int(state.get("config", {}).get("human_index", 0))
	var human_character := ""
	if human_index < players.size():
		human_character = str(players[human_index].get("character_id", ""))
	return {
		"human_character": human_character,
		"player_count": int(state.get("config", {}).get("player_count", players.size())),
		"round_number": int(state.get("round_number", 1)),
		"turn_count": int(state.get("turn_count", 0)),
		"difficulty": str(state.get("config", {}).get("difficulty", "normal")),
		"seed": int(state.get("seed", 0)),
		"phase": str(state.get("phase", "")),
	}

## Returns {ok:bool, state:Dictionary, meta:Dictionary, error:String}
static func read_slot(slot: String) -> Dictionary:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "missing", "state": {}, "meta": {}}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "corrupt", "state": {}, "meta": {}}
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return {"ok": false, "error": "corrupt", "state": {}, "meta": {}}
	var payload: Dictionary = parsed
	if int(payload.get("format_version", -1)) != FORMAT_VERSION:
		return {"ok": false, "error": "version", "state": {}, "meta": {}}
	var state: Dictionary = payload.get("state", {})
	if state.is_empty():
		return {"ok": false, "error": "invalid", "state": {}, "meta": {}}
	var expected := str(payload.get("checksum", ""))
	if expected != "" and checksum_of(state) != expected:
		return {"ok": false, "error": "checksum", "state": {}, "meta": {}}
	return {"ok": true, "error": "", "state": state, "meta": payload.get("meta", {})}

static func list_saves() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot in SLOTS:
		var entry := {"slot": slot, "exists": FileAccess.file_exists(slot_path(slot)),
			"meta": {}, "saved_at_unix": 0, "error": ""}
		if entry["exists"]:
			var res := read_slot(slot)
			entry["meta"] = res.get("meta", {})
			entry["error"] = res.get("error", "")
		out.append(entry)
	return out

static func delete_slot(slot: String) -> void:
	var path := slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func has_autosave() -> bool:
	return FileAccess.file_exists(slot_path("autosave"))
