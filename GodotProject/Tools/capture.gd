extends SceneTree
## Screenshot entry point.
## Usage (desktop mode, a renderer is required):
##   godot --path GodotProject --script res://Tools/capture.gd -- --capture
## The Main scene runs in capture mode: it walks the real UI and writes
## artifacts/screens/*.png. Equivalent without this wrapper:
##   godot --path GodotProject -- --capture

func _initialize() -> void:
	var packed: PackedScene = load("res://Scenes/Main.tscn")
	if packed == null:
		push_error("capture: cannot load Main.tscn")
		quit(1)
		return
	var main := packed.instantiate()
	root.add_child(main)
