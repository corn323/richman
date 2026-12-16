extends SceneTree
## One-off layout probe: finds the bright modal-panel span on a screenshot row.
## Usage: godot --headless --path GodotProject --script res://Tools/panel_probe.gd -- trade bank

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var names: Array = args if not args.is_empty() else ["trade", "bank", "game_over"]
	for n in names:
		var path := ProjectSettings.globalize_path("res://../artifacts/screens/%s.png" % str(n))
		if not FileAccess.file_exists(path):
			print("%s: missing" % str(n))
			continue
		var img := Image.load_from_file(path)
		if img == null:
			print("%s: cannot load" % str(n))
			continue
		var w := img.get_width()
		var h := img.get_height()
		var y := int(h * 0.5)
		var minx := -1
		var maxx := -1
		for x in w:
			var c := img.get_pixel(x, y)
			if c.r > 0.72 and c.g > 0.66:  # light paper panel vs dimmed board
				if minx < 0:
					minx = x
				maxx = x
		print("%s %dx%d  y=%d  panel span x=%d..%d  (centre=%.0f, screen centre=%d)" % [
			str(n), w, h, y, minx, maxx, (minx + maxx) * 0.5, int(w / 2)])
	quit(0)
