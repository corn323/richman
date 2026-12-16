extends SceneTree
## Headless localization coverage check (SubQ tool).
## - Collects every *_key reference in Data/*.json.
## - Collects literal L.t("...") / L.has_key("...") keys from presentation scripts.
## - Adds dynamic key families (events, error codes, phases, panels, ...).
## - Verifies zh_TW, en and ja tables contain every collected key.
## Usage: godot --headless --path GodotProject --script res://Tools/check_localization.gd
## Exit code 0 = all keys present, 1 = missing keys (printed).

const LANGS := ["zh_TW", "en", "ja"]
const DATA_DIR := "res://Data"
const SCRIPT_DIRS := ["res://Scripts/presentation", "res://Scripts/ui", "res://Scripts/visual"]

## docs/ARCHITECTURE.md section 2.2 (+ optional events Core may emit later).
const EVENT_TYPES := [
	"GameStarted", "TurnStarted", "TurnEnded", "TurnSkipped", "DiceRolled",
	"PawnStepped", "PawnTeleported", "SalaryCollected", "InterestCharged",
	"TileResolved", "PropertyPurchased", "PurchaseDeclined", "PurchaseUnavailable",
	"PropertyUpgraded", "BuildingSold", "PropertyMortgaged", "PropertyRedeemed",
	"RentWaived", "RentPaid", "PaymentMade", "MoneyGained", "MoneyTransferred",
	"PlayerBankrupt", "CardDrawn", "CardResolved", "CardDiscarded",
	"CardEffectNegated", "DeckReshuffled", "DecisionRequested", "DecisionResolved",
	"ItemPurchased", "ItemUsed", "ItemEffectTriggered", "ItemAcquired",
	"ItemStolen", "ActiveSkillUsed", "PassiveTriggered", "Detained", "Released",
	"EscapeSucceeded", "EscapeFailed", "AirportFlightOffered",
	"AirportFlightDeclined", "PlayerFlew", "MerchantStockRefreshed",
	"MerchantVisited", "BankLoanTaken", "BankRepaid", "EmergencyLoanTaken",
	"EmergencyLoanDue", "TradeProposed", "TradeResolved", "TradeDeclined",
	"GameFinished", "TurnEffectExpired", "PropertyUpgradeUnlocked",
	"ForkRouteChosen", "SkillEffectApplied",
]

## docs/GAME_DESIGN.md section 5.1 stable error codes.
const ERROR_CODES := [
	"game_finished", "unknown_command", "not_your_turn", "invalid_phase",
	"pending_decision", "no_pending_decision", "wrong_decision_player",
	"invalid_choice", "decision_mismatch", "insufficient_cash",
	"insufficient_credit", "invalid_property", "not_owner",
	"property_mortgaged", "not_mortgaged", "property_protected",
	"property_has_building", "max_level", "no_building", "item_not_owned",
	"item_not_available", "already_used_item", "already_used_active",
	"inventory_full", "not_at_merchant", "skill_on_cooldown", "skill_no_uses",
	"skill_blocked", "skill_unavailable_here", "invalid_target",
	"invalid_params", "not_detained", "cannot_escape_hospital",
	"cannot_end_turn", "trade_invalid", "no_pending_trade",
	"emergency_loan_outstanding", "invalid_config", "data_missing",
	"upgrade_locked",
]

const PHASES := ["waiting_roll", "awaiting_decision", "awaiting_action", "finished"]
const DIFFICULTIES := ["easy", "normal", "hard"]
const DETENTION_KINDS := ["jail", "island", "hospital"]
const SAVE_ERRORS := ["corrupt", "version", "checksum", "missing", "invalid", "core"]
const PANELS := ["property", "bank", "merchant", "trade", "card", "decision", "airport",
	"detention", "skill", "item", "settings", "save", "load", "buy", "assets"]

func _initialize() -> void:
	var keys := {}
	_collect_data_keys(keys)
	_collect_script_keys(keys)
	for e in EVENT_TYPES:
		keys["event." + e] = true
	for e in ERROR_CODES:
		keys["error." + e] = true
	for p in PHASES:
		keys["phase." + p] = true
	for d in DIFFICULTIES:
		keys["difficulty." + d] = true
	for d in DETENTION_KINDS:
		keys["detention.kind." + d] = true
	for s in SAVE_ERRORS:
		keys["save.error." + s] = true
	for p in PANELS:
		keys["panel." + p] = true

	var tables := {}
	for lang in LANGS:
		tables[lang] = _read_json("res://Localization/%s.json" % lang)
	var all_keys := keys.keys()
	all_keys.sort()
	var total_missing := 0
	for lang in LANGS:
		var table: Dictionary = tables[lang]
		var missing: Array[String] = []
		for k in all_keys:
			if not table.has(k):
				missing.append(str(k))
		total_missing += missing.size()
		if missing.is_empty():
			print("LOCALIZATION %s: OK (%d keys)" % [lang, all_keys.size()])
		else:
			print("LOCALIZATION %s: MISSING %d / %d" % [lang, missing.size(), all_keys.size()])
			for m in missing:
				print("  missing: " + m)
	# Also report keys that exist only in en (ja fallback is allowed but must be present).
	print("LOCALIZATION CHECK: %s (%d referenced keys)" % [
		"ALL PASS" if total_missing == 0 else "%d MISSING" % total_missing, all_keys.size()])
	quit(0 if total_missing == 0 else 1)

func _collect_data_keys(keys: Dictionary) -> void:
	var dir := DirAccess.open(DATA_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if fname.ends_with(".json"):
			var d := _read_json(DATA_DIR.path_join(fname))
			_walk(d, keys)
		fname = dir.get_next()
	dir.list_dir_end()

## Any string value stored under a key ending in "_key" is a localization key.
func _walk(value: Variant, keys: Dictionary) -> void:
	if value is Dictionary:
		var d: Dictionary = value
		for k in d.keys():
			var v: Variant = d[k]
			if str(k).ends_with("_key") and v is String and str(v) != "":
				keys[str(v)] = true
			_walk(v, keys)
	elif value is Array:
		for v in value:
			_walk(v, keys)

func _collect_script_keys(keys: Dictionary) -> void:
	var re := RegEx.new()
	re.compile("L\\.(?:t|has_key)\\(\"([^\"]+)\"")
	var re2 := RegEx.new()
	re2.compile("\"((?:event|error|phase|panel|difficulty|detention|save|tile|property|character|skill|item|card|ui|hud|menu|newgame|settings|trade|bank|merchant|gameover|reason)\\.[A-Za-z0-9_\\.]+)\"")
	for d in SCRIPT_DIRS:
		_scan_dir(d, [re, re2], keys)

func _scan_dir(dir_path: String, regexes: Array, keys: Dictionary) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		var full := dir_path.path_join(fname)
		if dir.current_is_dir():
			if not fname.begins_with("."):
				_scan_dir(full, regexes, keys)
		elif fname.ends_with(".gd"):
			var f := FileAccess.open(full, FileAccess.READ)
			if f != null:
				var text := f.get_as_text()
				f.close()
				for re in regexes:
					for m in (re as RegEx).search_all(text):
						var k := m.get_string(1)
						# Skip format templates; they are checked through their family.
						if not k.contains("%"):
							keys[k] = true
		fname = dir.get_next()
	dir.list_dir_end()

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}
