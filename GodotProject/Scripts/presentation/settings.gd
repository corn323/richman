extends Node
## Player settings autoload (AppSettings) + runtime input map.
## Persists to user://settings.json. Safe in headless mode.

const SETTINGS_PATH := "user://settings.json"
const DEFAULT_SETTINGS := {
	"language": "zh_TW",
	"master_volume": 0.8,
	"sfx_volume": 0.8,
	"anim_speed": 1.0,
	"fullscreen": false,
	"camera_follow": true,
}

const INPUT_ACTIONS := {
	"roll_dice": [KEY_SPACE],
	"end_turn": [KEY_ENTER],
	"pause": [KEY_ESCAPE],
	"camera_reset": [KEY_R],
	"focus_player": [KEY_F],
	"open_bank": [KEY_B],
	"open_trade": [KEY_T],
	"open_assets": [KEY_A],
}

signal setting_changed(key: String, value: Variant)

var values: Dictionary = DEFAULT_SETTINGS.duplicate(true)

func _ready() -> void:
	_register_input_actions()
	load_settings()
	_apply_language()
	_apply_display_mode()
	_apply_volumes()

func _register_input_actions() -> void:
	for action in INPUT_ACTIONS.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in INPUT_ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)

func load_settings() -> void:
	values = DEFAULT_SETTINGS.duplicate(true)
	if FileAccess.file_exists(SETTINGS_PATH):
		var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				for k in parsed.keys():
					values[k] = parsed[k]

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("AppSettings: cannot write %s" % SETTINGS_PATH)
		return
	f.store_string(JSON.stringify(values, "\t"))
	f.close()

func get_value(key: String, def: Variant = null) -> Variant:
	return values.get(key, def)

func set_value(key: String, value: Variant) -> void:
	values[key] = value
	if key == "language":
		_apply_language()
	elif key == "fullscreen":
		_apply_display_mode()
	elif key == "master_volume" or key == "sfx_volume":
		_apply_volumes()
	save_settings()
	setting_changed.emit(key, value)


func _apply_volumes() -> void:
	var master := clampf(float(values.get("master_volume", 0.8)), 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, master)))
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		var sfx := clampf(float(values.get("sfx_volume", 0.8)), 0.0, 1.0)
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(0.0001, sfx)))

func anim_speed() -> float:
	return max(0.1, float(values.get("anim_speed", 1.0)))

func _apply_language() -> void:
	if has_node("/root/L"):
		L.set_language(str(values.get("language", "zh_TW")))

func _apply_display_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want_fs: bool = bool(values.get("fullscreen", false))
	var mode := DisplayServer.window_get_mode()
	var is_fs := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if want_fs != is_fs:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if want_fs else DisplayServer.WINDOW_MODE_WINDOWED)
