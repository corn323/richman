extends RefCounted
## DataLoader (Godot layer): reads the 6 Data JSON files and builds GameData.
## This is the ONLY core-adjacent script allowed to use FileAccess / res://.

const _GAME_DATA_SCRIPT := preload("res://Scripts/core/game_data.gd")
const _FILES := {
	"board": "board.json",
	"properties": "properties.json",
	"characters": "characters.json",
	"items": "items.json",
	"cards": "cards.json",
	"config": "config.json",
}


static func load_game_data(base_dir: String = "res://Data") -> RefCounted:
	var dir := base_dir
	if not dir.ends_with("/"):
		dir += "/"
	var parsed := {}
	var load_errors: Array = []
	for key in _FILES.keys():
		var path := dir + str(_FILES[key])
		if not FileAccess.file_exists(path):
			push_error("DataLoader missing file: " + path)
			load_errors.append("missing_file:" + str(_FILES[key]))
			parsed[key] = {}
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			push_error("DataLoader cannot open: " + path)
			load_errors.append("open_failed:" + str(_FILES[key]))
			parsed[key] = {}
			continue
		var text := f.get_as_text()
		f.close()
		var v: Variant = JSON.parse_string(text)
		if not (v is Dictionary):
			push_error("DataLoader JSON parse failed: " + path)
			load_errors.append("json_parse_failed:" + str(_FILES[key]))
			parsed[key] = {}
		else:
			parsed[key] = v
	var data: RefCounted = _GAME_DATA_SCRIPT.from_dicts(
		parsed.get("board", {}), parsed.get("properties", {}), parsed.get("characters", {}),
		parsed.get("items", {}), parsed.get("cards", {}), parsed.get("config", {}))
	var errs: Array = (data.get("errors") as Array).duplicate()
	for e in load_errors:
		errs.append(str(e))
	data.set("errors", errs)
	if not errs.is_empty():
		push_error("GameData validation errors: %s" % str(errs))
	return data
