extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _aabb(node: Node) -> AABB:
	var out := AABB()
	var first := true
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var box := mi.global_transform * mi.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out

func _run() -> void:
	await process_frame
	for path in ["res://Assets/characters/char_01_agent.glb", "res://Assets/characters/char_19_police.glb"]:
		var inst := (load(path) as PackedScene).instantiate() as Node3D
		root.add_child(inst)
		await process_frame
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		print("CHAR ", path, " aabb=", _aabb(inst).size)
		if ap != null:
			var names := ap.get_animation_list()
			print("  anims(", names.size(), "): ", names)
			for nm in ["Idle", "Walk", "Run", "Victory", "Defeat", "DiceThrow", "Special"]:
				if ap.has_animation(nm):
					var a := ap.get_animation(nm)
					print("   ", nm, " len=", snapped(a.length, 0.01), " loop=", a.loop_mode)
		inst.queue_free()
	for fname in ["facility_bank", "facility_hospital", "facility_prison", "facility_island", "facility_airport", "facility_merchant",
			"house_lv1", "house_lv2", "house_lv3", "house_lv1_seaside", "house_lv2_city", "house_lv3_farm", "card_chance", "card_fate"]:
		var path := "res://Assets/musebot/board/%s.glb" % fname
		var inst := (load(path) as PackedScene).instantiate() as Node3D
		root.add_child(inst)
		await process_frame
		var ab := _aabb(inst)
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		print("BOARD ", fname, " size=", ab.size, " pos=", ab.position, " anims=", ap.get_animation_list() if ap != null else [])
		inst.queue_free()
	quit()
