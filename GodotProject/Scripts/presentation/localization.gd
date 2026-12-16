extends Node
## Localization autoload (L).
## Loads res://Localization/<lang>.json and exposes L.t(key, params).
## Missing keys fall back to English, then to the key itself (with one warning).

const LANGS := ["zh_TW", "en", "ja"]
const DEFAULT_LANG := "zh_TW"
const FALLBACK_LANG := "en"

signal language_changed(lang: String)

var language: String = DEFAULT_LANG
var _tables: Dictionary = {}
var _warned: Dictionary = {}

func _ready() -> void:
	for l in LANGS:
		_load_table(l)
	set_language(DEFAULT_LANG, false)

func _load_table(lang: String) -> void:
	var path := "res://Localization/%s.json" % lang
	if not FileAccess.file_exists(path):
		_tables[lang] = {}
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_tables[lang] = {}
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	_tables[lang] = parsed if parsed is Dictionary else {}

func set_language(lang: String, notify := true) -> void:
	if not LANGS.has(lang):
		lang = DEFAULT_LANG
	if lang == language and notify:
		return
	language = lang
	if notify:
		language_changed.emit(lang)

func get_language() -> String:
	return language

func has_key(key: String) -> bool:
	return _lookup(key) != null

func _lookup(key: String) -> Variant:
	var table: Dictionary = _tables.get(language, {})
	if table.has(key):
		return table[key]
	var fallback: Dictionary = _tables.get(FALLBACK_LANG, {})
	if fallback.has(key):
		return fallback[key]
	return null

func t(key: String, params: Dictionary = {}) -> String:
	var value: Variant = _lookup(key)
	var text: String
	if value == null:
		if not _warned.has(key):
			_warned[key] = true
			push_warning("Localization: missing key '%s' (lang=%s)" % [key, language])
		text = key
	else:
		text = str(value)
	if not params.is_empty():
		for k in params.keys():
			text = text.replace("{%s}" % str(k), str(params[k]))
	return text

## Language of a key, used to list missing keys in tools.
func is_missing(key: String) -> bool:
	return _lookup(key) == null

func load_json_for(lang: String) -> Dictionary:
	return _tables.get(lang, {})
