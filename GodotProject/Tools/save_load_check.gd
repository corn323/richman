extends SceneTree
## Headless Save/Load verification (no Core needed: uses a raw state dict).
## Usage: godot --headless --path GodotProject --script res://Tools/save_load_check.gd

const SLOT := "verify_tmp"

func _initialize() -> void:
	var failures := 0
	var sample := {
		"schema_version": 1,
		"seed": 20261216,
		"phase": "awaiting_action",
		"round_number": 7,
		"players": [
			{"id": 0, "character_id": "agent", "cash": 1450, "debt": 0, "position": 9,
				"items": ["shield_token"], "detained": null, "eliminated": false},
			{"id": 1, "character_id": "banker", "cash": 900, "debt": 200, "position": 3,
				"items": [], "detained": {"kind": "jail", "turns_left": 2}, "eliminated": false},
		],
		"properties": {"1": {"tile_index": 1, "owner_id": 0, "level": 2, "mortgaged": false}},
		"pending": null,
		"unicode_note": "港灣市集 · テスト",
	}
	# 1. canonical ordering: key order must not change the checksum
	var a := {"b": 1, "a": {"y": [1, 2], "x": "z"}}
	var b := {"a": {"x": "z", "y": [1, 2]}, "b": 1}
	var same := SaveManager.checksum_of(a) == SaveManager.checksum_of(b)
	failures += _check("canonical key order", same)
	# 2. round trip
	var err := SaveManager.save_session(null, SLOT, sample)
	failures += _check("save writes without error (%s)" % err, err == "")
	var res := SaveManager.read_slot(SLOT)
	failures += _check("read ok", bool(res.get("ok", false)))
	# JSON turns ints into floats on read; compare both sides after the same round-trip.
	var sample_rt: Variant = JSON.parse_string(JSON.stringify(sample))
	failures += _check("state round-trip is identical",
		SaveManager.canonical(res.get("state", {})) == SaveManager.canonical(sample_rt))
	failures += _check("meta has round_number", int(res.get("meta", {}).get("round_number", -1)) == 7)
	# 2b. pending-state round trip (a mid-decision save must survive)
	var pending_sample: Dictionary = sample.duplicate(true)
	pending_sample["pending"] = {"type": "buy_property", "decision_id": 3, "player_id": 0,
		"tile_index": 5, "property_id": "5", "price": 150, "discounted": true, "options": []}
	err = SaveManager.save_session(null, SLOT, pending_sample)
	var res_p := SaveManager.read_slot(SLOT)
	var pending_rt: Variant = JSON.parse_string(JSON.stringify(pending_sample))
	failures += _check("pending round-trip is identical",
		bool(res_p.get("ok", false)) and SaveManager.canonical(res_p.get("state", {})) == SaveManager.canonical(pending_rt))
	failures += _check("pending type preserved",
		str(res_p.get("state", {}).get("pending", {}).get("type", "")) == "buy_property")
	# 3. corrupted JSON
	_write_raw("{ this is not json")
	failures += _check("corrupt json rejected", str(SaveManager.read_slot(SLOT).get("error", "")) == "corrupt")
	# 4. unsupported version
	var payload := _valid_payload(sample)
	payload["format_version"] = 99
	_write_payload(payload)
	failures += _check("unsupported version rejected", str(SaveManager.read_slot(SLOT).get("error", "")) == "version")
	# 5. bad checksum
	payload = _valid_payload(sample)
	payload["state"]["players"][0]["cash"] = 999999
	_write_payload(payload)
	failures += _check("checksum mismatch rejected", str(SaveManager.read_slot(SLOT).get("error", "")) == "checksum")
	# 6. missing file
	SaveManager.delete_slot(SLOT)
	failures += _check("missing slot rejected", str(SaveManager.read_slot(SLOT).get("error", "")) == "missing")
	SaveManager.delete_slot(SLOT)
	if failures == 0:
		print("SAVE/LOAD CHECK: ALL PASS")
		quit(0)
	else:
		print("SAVE/LOAD CHECK: %d FAILURE(S)" % failures)
		quit(1)

func _valid_payload(state: Dictionary) -> Dictionary:
	return {
		"format_version": 1, "app_version": "0.1.0", "saved_at_unix": 1,
		"meta": SaveManager.build_meta(state), "checksum": SaveManager.checksum_of(state),
		"state": state,
	}

func _write_payload(payload: Dictionary) -> void:
	_write_raw(JSON.stringify(payload, "\t"))

func _write_raw(text: String) -> void:
	SaveManager.ensure_dir()
	var f := FileAccess.open(SaveManager.slot_path(SLOT), FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _check(label: String, ok: bool) -> int:
	print(("PASS  " if ok else "FAIL  ") + label)
	return 0 if ok else 1
