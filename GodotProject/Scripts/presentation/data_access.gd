class_name DataAccess
extends RefCounted
## Reads a field from either a Dictionary or a Core data object (GameData).
## Presentation code must not care which representation it got.

static func field(data, key: String, default: Variant = null) -> Variant:
	if data == null:
		return default
	if data is Dictionary:
		return (data as Dictionary).get(key, default)
	var v: Variant = data.get(key)
	return default if v == null else v
