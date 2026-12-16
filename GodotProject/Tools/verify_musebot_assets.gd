extends SceneTree
## Verifies the formal MuseBot assets actually load in Godot:
## - all 24 characters (asset ids from Data/characters.json) load via PawnView,
##   have a skeleton, and expose the ual_* clips PawnView plays.
## - board facilities / houses / cards load and have sane AABBs.
## Usage: godot --headless --path GodotProject --script res://Tools/verify_musebot_assets.gd
## Exit code 0 = all pass, 1 = at least one failure. One line per asset.

const REQUIRED_CLIPS: Array[String] = ["ual_Idle", "ual_Walk", "ual_Run", "ual_Victory", "ual_Defeat", "ual_DiceThrow", "ual_Special"]
const BOARD_ASSETS: Array[String] = [
	"card_chance", "card_fate",
	"facility_airport", "facility_bank", "facility_hospital", "facility_island", "facility_merchant", "facility_prison",
	"house_lv1", "house_lv1_city", "house_lv1_farm", "house_lv1_seaside",
	"house_lv2", "house_lv2_city", "house_lv2_farm", "house_lv2_seaside",
	"house_lv3", "house_lv3_city", "house_lv3_farm", "house_lv3_seaside",
]

var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	await process_frame
	var asset_ids := _character_asset_ids()
	print("VERIFY characters=%d board=%d" % [asset_ids.size(), BOARD_ASSETS.size()])
	for asset_id in asset_ids:
		_check_character(asset_id)
		await process_frame
	for name in BOARD_ASSETS:
		await _check_board_asset(name)
	await _check_map_asset()
	print("VERIFY_RESULT failures=%d" % _failures)
	quit(1 if _failures > 0 else 0)

func _character_asset_ids() -> Array[String]:
	var out: Array[String] = []
	var f := FileAccess.open("res://Data/characters.json", FileAccess.READ)
	if f == null:
		return out
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		for c in (parsed as Dictionary).get("characters", []):
			if c is Dictionary and str(c.get("model_asset_id", "")) != "":
				out.append(str(c["model_asset_id"]))
	return out

func _check_character(asset_id: String) -> void:
	var path := "res://Assets/characters/%s.glb" % asset_id
	if not ResourceLoader.exists(path):
		print("CHAR %s FAIL missing %s" % [asset_id, path])
		_failures += 1
		return
	var pawn := PawnView.new()
	root.add_child(pawn)
	pawn.setup(0, asset_id, Color.WHITE)
	var loaded: bool = pawn.is_model_loaded()
	var bones := 0
	var clips: Array = []
	var tris := 0
	var stack: Array = [pawn]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Skeleton3D:
			bones += (n as Skeleton3D).get_bone_count()
		elif n is AnimationPlayer:
			clips.append_array((n as AnimationPlayer).get_animation_list())
		elif n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			tris += (n as MeshInstance3D).mesh.get_faces().size() / 3
		for child in n.get_children():
			stack.append(child)
	var missing: Array[String] = []
	for clip in REQUIRED_CLIPS:
		if not clips.has(clip):
			missing.append(clip)
	if not loaded or bones == 0 or not missing.is_empty():
		print("CHAR %s FAIL loaded=%s bones=%d tris=%d missing=%s clips=%s" % [asset_id, loaded, bones, tris, missing, clips])
		_failures += 1
	else:
		print("CHAR %s OK bones=%d tris=%d clips=%d" % [asset_id, bones, tris, clips.size()])
	pawn.queue_free()

func _check_map_asset() -> void:
	var path := "res://Assets/board/board_blender_map.glb"
	if not ResourceLoader.exists(path):
		print("MAP board_blender_map FAIL missing")
		_failures += 1
		return
	var houses := 0
	var scene := load(path) as PackedScene
	if scene == null:
		print("MAP board_blender_map FAIL load")
		_failures += 1
		return
	var inst := scene.instantiate() as Node3D
	var stack: Array = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if str(n.name).begins_with("house_"):
			houses += 1
		for c in n.get_children():
			stack.append(c)
	inst.free()
	if houses < 35:
		print("MAP board_blender_map FAIL baked_houses=%d" % houses)
		_failures += 1
	else:
		print("MAP board_blender_map OK baked_houses=%d" % houses)


func _check_board_asset(asset_name: String) -> void:
	var path := "res://Assets/musebot/board/%s.glb" % asset_name
	if not ResourceLoader.exists(path):
		print("BOARD %s FAIL missing %s" % [asset_name, path])
		_failures += 1
		return
	var scene := load(path) as PackedScene
	if scene == null:
		print("BOARD %s FAIL load" % asset_name)
		_failures += 1
		return
	var inst := scene.instantiate() as Node3D
	root.add_child(inst)
	await process_frame
	var aabb := AABB()
	var has := false
	var tris := 0
	var stack: Array = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			tris += (n as MeshInstance3D).mesh.get_faces().size() / 3
			var box: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
			aabb = box if not has else aabb.merge(box)
			has = true
		for child in n.get_children():
			stack.append(child)
	inst.queue_free()
	if not has or aabb.size.y <= 0.0 or aabb.size.x <= 0.0:
		print("BOARD %s FAIL empty aabb=%s" % [asset_name, aabb.size])
		_failures += 1
	else:
		print("BOARD %s OK size=%s tris=%d" % [asset_name, Vector3(snappedf(aabb.size.x, 0.01), snappedf(aabb.size.y, 0.01), snappedf(aabb.size.z, 0.01)), tris])
