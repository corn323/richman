extends SceneTree
## Headless 48-tile pawn stand check: every tile must provide 4 stand
## slots, pairwise separated, on the numbered disc (no overlap, no
## off-disc stands). Mirrors BoardView._stand_pos inputs (board.json
## position + stand_offsets).
## Usage: godot --headless --path GodotProject --script res://Tools/check_board_stands.gd
## Exit code 0 = all 48 tiles OK, 1 = violations (printed).

const MIN_PAIR_DIST := 0.55
const MAX_CENTER_DIST := 2.4

func _initialize() -> void:
	var board := _read_json("res://Data/board.json")
	var tiles: Array = board.get("tiles", []) if board.get("tiles", null) is Array else []
	var failures := 0
	var checked := 0
	for t_v in tiles:
		var t: Dictionary = t_v
		var idx := int(t.get("index", -1))
		checked += 1
		var offs = t.get("stand_offsets", null)
		if not (offs is Array) or (offs as Array).size() != 4:
			print("FAIL tile=%d stand_offsets count=%s" % [idx, str((offs as Array).size() if offs is Array else -1)])
			failures += 1
			continue
		var pts: Array[Vector2] = []
		for oi in (offs as Array).size():
			var o: Array = (offs as Array)[oi]
			if o.size() < 2:
				print("FAIL tile=%d slot=%d malformed offset %s" % [idx, oi, str(o)])
				failures += 1
				continue
			var p := Vector2(float(o[0]), float(o[1]))
			pts.append(p)
			if p.length() > MAX_CENTER_DIST:
				print("FAIL tile=%d slot=%d off_disc dist=%.2f" % [idx, oi, p.length()])
				failures += 1
		for i in pts.size():
			for j in range(i + 1, pts.size()):
				var d := pts[i].distance_to(pts[j])
				if d < MIN_PAIR_DIST:
					print("FAIL tile=%d slots=%d/%d too_close dist=%.2f" % [idx, i, j, d])
					failures += 1
	print("STAND_CHECK tiles=%d failures=%d" % [checked, failures])
	print("STAND_CHECK RESULT: %s" % ("ALL PASS" if failures == 0 and checked == 48 else "FAIL"))
	quit(0 if failures == 0 and checked == 48 else 1)

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}
