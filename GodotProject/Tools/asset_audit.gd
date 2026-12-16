extends SceneTree
## Measures the legacy character GLBs (AABB, triangles, materials, rig, clips)
## and writes artifacts/screens/asset_audit.json for Assets/manifest.json.
## Usage: godot --headless --path GodotProject --script res://Tools/asset_audit.gd

const CHAR_DIR := "res://Assets/characters/"
const OUT_PATH := "res://../artifacts/screens/asset_audit.json"

func _initialize() -> void:
	var entries := []
	var dir := DirAccess.open(CHAR_DIR)
	if dir == null:
		push_error("asset_audit: cannot open " + CHAR_DIR)
		quit(1)
		return
	var files: Array[String] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if fname.ends_with(".glb"):
			files.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	files.sort()
	for f in files:
		entries.append(_audit(f))
	var out := {"generated_at_unix": int(Time.get_unix_time_from_system()),
		"godot_version": str(Engine.get_version_info().get("string", "")),
		"characters": entries}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../artifacts/screens"))
	var fh := FileAccess.open(ProjectSettings.globalize_path(OUT_PATH), FileAccess.WRITE)
	if fh != null:
		fh.store_string(JSON.stringify(out, "\t"))
		fh.close()
	print("asset_audit: %d characters -> %s" % [entries.size(), OUT_PATH])
	for e in entries:
		print("%s  h=%.3f  tris=%d  mats=%d  rig=%s  anims=%s" % [e["asset_id"],
			float(e["dimensions_m"]["y"]), int(e["triangles"]), int(e["material_count"]),
			str(e["rig"]), str(e["animations"])])
	quit(0)

func _audit(file: String) -> Dictionary:
	var asset_id := file.get_basename()
	var path := CHAR_DIR + file
	var entry := {"asset_id": asset_id, "filename": "characters/" + file,
		"category": "character", "format": "glb",
		"dimensions_m": {"x": 0.0, "y": 0.0, "z": 0.0}, "origin": "bottom_center",
		"facing": "-Z", "materials": [], "material_count": 0, "textures": [],
		"animations": [], "rig": "none", "bones": 0, "collision": "none (runtime box)",
		"triangles": 0, "godot_import": "ok", "status": "integrated-musebot-rigged",
		"license_source": "MuseBot richman-asset-pack-v2 (Quaternius UAL, CC0; see docs/ASSET_LICENSES.md)", "used_in": "Scripts/visual/pawn_view.gd"}
	if not ResourceLoader.exists(path):
		entry["godot_import"] = "failed:missing"
		return entry
	var packed: PackedScene = load(path)
	if packed == null:
		entry["godot_import"] = "failed:load"
		return entry
	var inst: Node = packed.instantiate()
	var aabb := AABB()
	var has_aabb := false
	var tris := 0
	var mats := {}
	var bones := 0
	var clips := []
	var with_script := 0
	var stack: Array = [[inst, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var node: Node = pair[0]
		var xf: Transform3D = pair[1]
		if node is Node3D:
			xf = xf * (node as Node3D).transform
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh != null:
				tris += mi.mesh.get_faces().size() / 3
				var box := xf * mi.get_aabb()
				aabb = box if not has_aabb else aabb.merge(box)
				has_aabb = true
				for s in mi.mesh.get_surface_count():
					var mat := mi.mesh.surface_get_material(s)
					if mat != null:
						mats[mat.resource_name if mat.resource_name != "" else mat.get_class()] = true
		elif node is Skeleton3D:
			bones += (node as Skeleton3D).get_bone_count()
		elif node is AnimationPlayer:
			clips.append_array((node as AnimationPlayer).get_animation_list())
		if node.get_script() != null:
			with_script += 1
		for child in node.get_children():
			stack.append([child, xf])
	entry["dimensions_m"] = {"x": snappedf(aabb.size.x, 0.001), "y": snappedf(aabb.size.y, 0.001),
		"z": snappedf(aabb.size.z, 0.001)}
	entry["aabb_min_y"] = snappedf(aabb.position.y, 0.001)
	entry["triangles"] = tris
	entry["materials"] = mats.keys()
	entry["material_count"] = mats.size()
	entry["bones"] = bones
	entry["rig"] = "skeleton:%d" % bones if bones > 0 else "none (static meshes)"
	if bones == 0:
		entry["status"] = "integrated-legacy-unrigged"
	entry["animations"] = clips
	entry["embedded_scripts"] = with_script
	inst.free()
	return entry
