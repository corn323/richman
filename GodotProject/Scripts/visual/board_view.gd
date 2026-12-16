class_name BoardView
extends Node3D
## The 3D toy-city board: 32 tile slabs, 6 district landmarks, facilities,
## buildable property lots, 24-character pawns, 3D dice and the airport plane.
## Pure presentation: it only reads Core state (or static Data for the menu).

signal tile_selected(index: int)

const TILE_SPACING := 2.0
const SLAB_TOP := 0.30
const BOARD_ASSET_SCALE := 1.45
const CARD_ASSET_SCALE := 1.32
const PLAYER_COLORS: Array[Color] = [Color("#e8634a"), Color("#2f8fd8"), Color("#4fa65b"), Color("#8b5fbf")]
const PAWN_OFFSETS: Array[Vector3] = [Vector3(-0.34, 0, -0.3), Vector3(0.34, 0, -0.3),
	Vector3(-0.34, 0, 0.3), Vector3(0.34, 0, 0.3)]

var tile_positions: Array[Vector3] = []
var tile_defs: Array[Dictionary] = []
var district_defs: Dictionary = {}

var _tiles: Array[Node3D] = []
var _buildings: Dictionary = {}
var _flags: Dictionary = {}
var _pips: Dictionary = {}
var _mortgages: Dictionary = {}
var _tile_accents: Array[Color] = []
var _pawns: Array[PawnView] = []
var _preview_pawn: PawnView
var _dice: Array[Node3D] = []
var _plane: Node3D
var _selection_ring: Node3D
var _current_ring: Node3D
var _pawn_root: Node3D
var _fx_root: Node3D
var _district_labels: Array = []
var showcase_mode := false
var _last_player_positions: Dictionary = {}

# ------------------------------------------------------------------- build
func build(data = null) -> void:
	name = "BoardView"
	_load_layout(data)
	_build_ground()
	_build_base()
	_build_tiles()
	_build_plaza()
	_build_decorations()
	_build_dice()
	_build_plane()
	_pawn_root = Node3D.new()
	_pawn_root.name = "Pawns"
	add_child(_pawn_root)
	_fx_root = Node3D.new()
	_fx_root.name = "FX"
	add_child(_fx_root)
	_selection_ring = MeshFactory.selection_ring(Color("#e8b53a"))
	add_child(_selection_ring)
	_current_ring = MeshFactory.selection_ring(Color("#ffffff"))
	add_child(_current_ring)

func is_built() -> bool:
	return not _tiles.is_empty()

func _load_layout(data) -> void:
	tile_defs.clear()
	tile_positions.clear()
	district_defs.clear()
	var board: Array = []
	var districts: Array = []
	if data != null:
		var b: Variant = DataAccess.field(data, "board", [])
		if b is Array:
			board = b
		var d: Variant = DataAccess.field(data, "districts", [])
		if d is Array:
			districts = d
	if board.is_empty():
		var parsed := _read_json("res://Data/board.json")
		board = parsed.get("tiles", [])
		districts = parsed.get("districts", [])
	if board.is_empty():
		board = _default_layout()
	for d in districts:
		district_defs[str(d.get("id", ""))] = d
	board.sort_custom(func(a, b): return int(a.get("index", 0)) < int(b.get("index", 0)))
	for t in board:
		var col := int(t.get("col", 0))
		var row := int(t.get("row", 0))
		var pos := Vector3((col - 4) * TILE_SPACING, 0, (row - 4) * TILE_SPACING)
		tile_defs.append(t)
		tile_positions.append(pos)

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}

## Static fallback matching docs/GAME_DESIGN.md section 2 (display only).
func _default_layout() -> Array:
	var types := ["start", "property", "property", "chance", "property", "airport",
		"property", "property", "bank", "property", "property", "property", "destiny",
		"property", "merchant", "property", "jail", "property", "property", "chance",
		"property", "hospital", "property", "property", "island", "property", "property",
		"tax", "property", "rest", "chance", "destiny"]
	var coords := [Vector2i(0, 8), Vector2i(1, 8), Vector2i(2, 8), Vector2i(3, 8), Vector2i(4, 8),
		Vector2i(5, 8), Vector2i(6, 8), Vector2i(7, 8), Vector2i(8, 8), Vector2i(8, 7),
		Vector2i(8, 6), Vector2i(8, 5), Vector2i(8, 4), Vector2i(8, 3), Vector2i(8, 2),
		Vector2i(8, 1), Vector2i(8, 0), Vector2i(7, 0), Vector2i(6, 0), Vector2i(5, 0),
		Vector2i(4, 0), Vector2i(3, 0), Vector2i(2, 0), Vector2i(1, 0), Vector2i(0, 0),
		Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4), Vector2i(0, 5),
		Vector2i(0, 6), Vector2i(0, 7)]
	var district_by_index := {1: "harbor", 2: "harbor", 4: "harbor", 6: "oldtown", 7: "oldtown",
		9: "oldtown", 10: "tech", 11: "tech", 13: "tech", 15: "arts", 17: "arts", 18: "arts",
		20: "green", 22: "green", 23: "green", 25: "skyline", 26: "skyline", 28: "skyline"}
	var out: Array = []
	for i in 32:
		out.append({"index": i, "type": types[i], "col": coords[i].x, "row": coords[i].y,
			"district": district_by_index.get(i, ""), "property_id": str(i) if district_by_index.has(i) else ""})
	return out

func _build_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(70, 70)
	ground.mesh = plane
	ground.material_override = MeshFactory.material(Color("#cfd9c4"))
	ground.position = Vector3(0, -0.02, 0)
	add_child(ground)
	# soft table cloth ring
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 20.0
	tor.outer_radius = 20.4
	ring.mesh = tor
	ring.material_override = MeshFactory.material(Color("#b9c6ad"))
	ring.position.y = 0.02
	add_child(ring)

func _build_base() -> void:
	add_child(MeshFactory.box(Vector3(18.4, 0.25, 18.4), Color("#a8794e"), Vector3(0, 0.125, 0)))
	add_child(MeshFactory.box(Vector3(17.8, 0.06, 17.8), Color("#e7ddc6"), Vector3(0, 0.26, 0)))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			add_child(MeshFactory.cylinder(0.22, 0.26, 0.32, Color("#8a5a3b"),
				Vector3(sx * 9.0, 0.16, sz * 9.0), 12))

func _tile_accent(def: Dictionary) -> Color:
	var t := str(def.get("type", "property"))
	var district := str(def.get("district", ""))
	if t == "property" and MeshFactory.DISTRICT_COLORS.has(district):
		return MeshFactory.DISTRICT_COLORS[district]
	match t:
		"chance": return Color("#e8a33a")
		"destiny": return Color("#8b5fbf")
		"airport": return Color("#2f8fd8")
		"bank": return Color("#c9a95e")
		"merchant": return Color("#7a54a8")
		"jail": return Color("#5c6873")
		"hospital": return Color("#d9483b")
		"tax": return Color("#b78a3c")
		"rest": return Color("#4fa65b")
		"island": return Color("#d8b56a")
		"start": return Color("#2f9c94")
	return Color("#8a97a3")

func _build_tiles() -> void:
	_tiles.clear()
	_tile_accents.clear()
	for i in tile_defs.size():
		var def := tile_defs[i]
		var t := str(def.get("type", "property"))
		var accent := _tile_accent(def)
		_tile_accents.append(accent)
		var root := Node3D.new()
		root.name = "Tile_%02d_%s" % [i, t]
		root.position = tile_positions[i]
		add_child(root)
		root.add_child(MeshFactory.tile_slab(t, accent))
		if t == "property":
			var holder := Node3D.new()
			holder.name = "BuildingHolder"
			holder.position.y = SLAB_TOP
			root.add_child(holder)
			_buildings[i] = holder
			var flag := MeshFactory.owner_flag(Color("#9aa8b5"))
			flag.position = Vector3(-0.62, SLAB_TOP, 0.62)
			root.add_child(flag)
			_flags[i] = flag
			var pips := MeshFactory.level_pips(0, accent)
			pips.position = Vector3(0, SLAB_TOP, -0.72)
			root.add_child(pips)
			_pips[i] = pips
			var mort := MeshFactory.mortgage_sign()
			mort.position = Vector3(-0.62, SLAB_TOP, -0.62)
			mort.visible = false
			root.add_child(mort)
			_mortgages[i] = mort
		else:
			var model := _facility_model(t)
			if model != null:
				if t == "chance" or t == "destiny":
					model.position = Vector3(0, SLAB_TOP, 0.06)
				else:
					model.position = Vector3(0, SLAB_TOP, 0)
				root.add_child(model)
			else:
				root.add_child(MeshFactory.facility(t))
		_tiles.append(root)

func _facility_model(tile_type: String) -> Node3D:
	if tile_type == "chance":
		return MeshFactory.glb_asset("card_chance", CARD_ASSET_SCALE)
	if tile_type == "destiny":
		return MeshFactory.glb_asset("card_fate", CARD_ASSET_SCALE)
	var mapping := {
		"airport": "facility_airport", "bank": "facility_bank", "merchant": "facility_merchant",
		"jail": "facility_prison", "hospital": "facility_hospital", "island": "facility_island",
	}
	if mapping.has(tile_type):
		return MeshFactory.glb_asset(str(mapping[tile_type]), BOARD_ASSET_SCALE)
	return null

func _house_variant(district: String) -> String:
	match district:
		"harbor":
			return "seaside"
		"green", "oldtown":
			return "farm"
	return "city"

func _plaza_position(i: int, count: int, radius: float) -> Vector3:
	var angle := TAU * float(i) / float(count) - PI / 2.0
	return Vector3(cos(angle) * radius, SLAB_TOP, sin(angle) * radius)

func _build_plaza() -> void:
	add_child(MeshFactory.box(Vector3(14.0, 0.06, 14.0), Color("#efe6d2"), Vector3(0, 0.27, 0)))
	add_child(MeshFactory.cylinder(5.6, 5.6, 0.04, Color("#e2d6bc"), Vector3(0, 0.30, 0), 48))
	add_child(MeshFactory.cylinder(4.2, 4.2, 0.05, Color("#d9c9a8"), Vector3(0, 0.305, 0), 48))
	add_child(MeshFactory.cylinder(2.4, 2.4, 0.05, Color("#e8dfc8"), Vector3(0, 0.31, 0), 40))
	var fountain := MeshFactory.decoration("fountain")
	fountain.position = Vector3(0, SLAB_TOP, 0)
	add_child(fountain)
	var districts := ["harbor", "oldtown", "tech", "arts", "green", "skyline"]
	for i in districts.size():
		var lm := MeshFactory.landmark(districts[i])
		lm.position = _plaza_position(i, 6, 4.6)
		add_child(lm)
		# face the plaza centre
		lm.look_at(Vector3(0, lm.position.y, 0), Vector3.UP)
		var tag := MeshFactory.label3d(L.t("district.%s.name" % districts[i]),
			MeshFactory.DISTRICT_COLORS[districts[i]], lm.position + Vector3(0, 0.12, 0), 34)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(tag)
		_district_labels.append({"label": tag, "district": districts[i]})

func retranslate_labels() -> void:
	for entry in _district_labels:
		var tag = entry.get("label")
		if is_instance_valid(tag):
			tag.text = L.t("district.%s.name" % str(entry.get("district", "")))

func get_pawns() -> Array:
	return _pawns.duplicate()

func _build_decorations() -> void:
	var spots := [
		[Vector3(-6.2, SLAB_TOP, -6.2), "tree_a"], [Vector3(6.2, SLAB_TOP, -6.2), "tree_b"],
		[Vector3(-6.2, SLAB_TOP, 6.2), "tree_b"], [Vector3(6.2, SLAB_TOP, 6.2), "tree_a"],
		[Vector3(-6.4, SLAB_TOP, 0), "lamp"], [Vector3(6.4, SLAB_TOP, 0), "lamp"],
		[Vector3(0, SLAB_TOP, -6.4), "lamp"], [Vector3(0, SLAB_TOP, 6.4), "lamp"],
		[Vector3(-3.0, SLAB_TOP, 4.6), "bench"], [Vector3(3.0, SLAB_TOP, 4.6), "bench"],
		[Vector3(-4.6, SLAB_TOP, -3.0), "bench"], [Vector3(4.6, SLAB_TOP, -3.0), "bench"],
		[Vector3(-2.2, SLAB_TOP, -5.4), "bush"], [Vector3(2.2, SLAB_TOP, -5.4), "bush"],
		[Vector3(5.4, SLAB_TOP, 2.2), "bush"], [Vector3(-5.4, SLAB_TOP, 2.2), "bush"],
		[Vector3(-7.6, SLAB_TOP, 3.4), "tree_a"], [Vector3(7.6, SLAB_TOP, 3.4), "tree_b"],
		[Vector3(-7.6, SLAB_TOP, -3.4), "tree_b"], [Vector3(7.6, SLAB_TOP, -3.4), "tree_a"],
	]
	for s in spots:
		var deco := MeshFactory.decoration(s[1])
		deco.position = s[0]
		add_child(deco)

func _build_dice() -> void:
	_dice.clear()
	for i in 2:
		var d := MeshFactory.dice(Color("#f7f1e3") if i == 0 else Color("#e8b53a"),
			Color("#2b3440"))
		d.position = Vector3(-1.2 + i * 2.4, 3.2, 1.2)
		d.visible = false
		add_child(d)
		_dice.append(d)

func _build_plane() -> void:
	_plane = MeshFactory.plane()
	_plane.position = Vector3(0, 2.5, 0)
	_plane.visible = false
	add_child(_plane)

# ------------------------------------------------------------------ pawns
func setup_pawns(player_count: int, character_ids: Array, data = null) -> void:
	for p in _pawns:
		p.queue_free()
	_pawns.clear()
	for i in player_count:
		var cid := str(character_ids[i]) if i < character_ids.size() else "agent"
		var asset := asset_id_for_character(cid, data)
		var pawn := PawnView.new()
		_pawn_root.add_child(pawn)
		pawn.setup(i, asset, PLAYER_COLORS[i % PLAYER_COLORS.size()])
		pawn.position = tile_positions[0] + PAWN_OFFSETS[i % PAWN_OFFSETS.size()] + Vector3(0, SLAB_TOP, 0)
		_pawns.append(pawn)
	showcase_mode = false

static func asset_id_for_character(cid: String, data = null) -> String:
	if data != null:
		var chars: Variant = DataAccess.field(data, "characters", null)
		if chars is Dictionary and chars.has(cid):
			var def: Dictionary = chars[cid]
			var mid := str(def.get("model_asset_id", ""))
			if mid != "":
				return mid
	# stable fallback: character order in docs/ART_ASSET_SPEC.md section 2.4
	var order := ["agent", "banker", "vendor", "investor", "architect", "plumber", "farmer",
		"designer", "pilot", "taxi_driver", "postman", "tour_guide", "chef", "musician",
		"photographer", "painter", "firefighter", "doctor", "police", "lawyer", "magician",
		"fortune_teller", "hacker", "thief"]
	var idx := order.find(cid)
	if idx < 0:
		return "char_01_agent"
	var slugs := ["agent", "banker", "vendor", "investor", "architect", "plumber", "farmer",
		"designer", "pilot", "taxi_driver", "postman", "tour_guide", "chef", "musician",
		"photographer", "painter", "firefighter", "doctor", "police", "lawyer", "magician",
		"fortune_teller", "hacker", "thief"]
	return "char_%02d_%s" % [idx + 1, slugs[idx]]

func set_preview_character(cid: String, data = null) -> void:
	if _preview_pawn != null:
		_preview_pawn.queue_free()
		_preview_pawn = null
	var asset := asset_id_for_character(cid, data)
	_preview_pawn = PawnView.new()
	_pawn_root.add_child(_preview_pawn)
	_preview_pawn.setup(9, asset, Color("#e8b53a"))
	_preview_pawn.position = tile_positions[0] + Vector3(0, SLAB_TOP, 0)

func clear_preview() -> void:
	if _preview_pawn != null:
		_preview_pawn.queue_free()
		_preview_pawn = null

# ------------------------------------------------------------ state sync
func sync_state(state: Dictionary, data = null) -> void:
	if state.is_empty():
		return
	var players: Array = state.get("players", [])
	if _pawns.size() != players.size():
		var cids: Array = []
		for p in players:
			cids.append(str(p.get("character_id", "agent")))
		setup_pawns(players.size(), cids, data)
	var occupancy := {}
	for p in players:
		var pid := int(p.get("id", 0))
		var pos := int(p.get("position", 0))
		if not occupancy.has(pos):
			occupancy[pos] = 0
		var slot: int = occupancy[pos]
		occupancy[pos] = slot + 1
		if pid < _pawns.size():
			var pawn: PawnView = _pawns[pid]
			var target: Vector3 = tile_positions[pos] + PAWN_OFFSETS[slot % PAWN_OFFSETS.size()] + Vector3(0, SLAB_TOP, 0)
			pawn.position = target
			var next_dir := _board_direction(pos)
			pawn.face_towards(next_dir)
			pawn.visible = not bool(p.get("eliminated", false))
			pawn.color = PLAYER_COLORS[pid % PLAYER_COLORS.size()]
			if p.get("detained", null) != null:
				pawn.play_emote("detained")
	# current player ring
	var cur := int(state.get("current_player_index", 0))
	if players.size() > 0 and cur < players.size():
		var cpos := int(players[cur].get("position", 0))
		_current_ring.visible = true
		_current_ring.position = tile_positions[cpos] + Vector3(0, SLAB_TOP + 0.01, 0)
	# properties
	var props: Dictionary = state.get("properties", {})
	for key in props.keys():
		var tile_index := int(key)
		var pd: Dictionary = props[key]
		if pd.has("tile_index"):
			tile_index = int(pd["tile_index"])
		_update_property_visual(tile_index, pd, players)
	# selection ring follows selected tile only
	if not _selection_ring.get_meta("selected", false):
		_selection_ring.visible = false

func _board_direction(index: int) -> Vector3:
	var next := (index + 1) % tile_positions.size()
	if tile_positions.size() < 2:
		return Vector3(0, 0, -1)
	var d := tile_positions[next] - tile_positions[index]
	d.y = 0
	return d.normalized()

func _update_property_visual(tile_index: int, pd: Dictionary, players: Array) -> void:
	if not _buildings.has(tile_index):
		return
	var level := int(pd.get("level", 0))
	var holder: Node3D = _buildings[tile_index]
	if int(holder.get_meta("level", -1)) != level:
		holder.set_meta("level", level)
		for c in holder.get_children():
			c.queue_free()
		if level > 0:
			var owner_id := int(pd.get("owner_id", -1))
			var accent := _tile_accents[tile_index] if tile_index < _tile_accents.size() else Color("#8b5fbf")
			var district := str(tile_defs[tile_index].get("district", ""))
			var lv := clampi(level, 1, 3)
			var b := MeshFactory.glb_asset("house_lv%d_%s" % [lv, _house_variant(district)], BOARD_ASSET_SCALE)
			if b == null:
				b = MeshFactory.glb_asset("house_lv%d" % lv, BOARD_ASSET_SCALE)
			if b == null:
				b = MeshFactory.building(level, accent, district)
			holder.add_child(b)
	var owner_id := int(pd.get("owner_id", -1))
	var flag: Node3D = _flags.get(tile_index)
	if flag != null:
		flag.visible = owner_id >= 0
		if owner_id >= 0:
			var col := PLAYER_COLORS[owner_id % PLAYER_COLORS.size()]
			var cloth := flag.get_node_or_null("FlagCloth")
			if cloth is MeshInstance3D:
				(cloth as MeshInstance3D).material_override = MeshFactory.material(col)
	var pips: Node3D = _pips.get(tile_index)
	if pips != null:
		for c in pips.get_children():
			pips.remove_child(c)
			c.queue_free()
		if level > 0:
			var col2 := PLAYER_COLORS[owner_id % PLAYER_COLORS.size()] if owner_id >= 0 else Color("#8a97a3")
			for i in level:
				pips.add_child(MeshFactory.box(Vector3(0.12, 0.05, 0.12), col2, Vector3(-0.2 + i * 0.2, 0.03, 0)))
	var mort: Node3D = _mortgages.get(tile_index)
	if mort != null:
		mort.visible = bool(pd.get("mortgaged", false))

func _recolor(node: Node, color: Color) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = MeshFactory.material(color)
	for c in node.get_children():
		_recolor(c, color)

# -------------------------------------------------------------- selection
func select_tile(index: int) -> void:
	if index < 0 or index >= tile_positions.size():
		return
	_selection_ring.set_meta("selected", true)
	_selection_ring.visible = true
	_selection_ring.position = tile_positions[index] + Vector3(0, SLAB_TOP + 0.02, 0)
	tile_selected.emit(index)

func clear_selection() -> void:
	_selection_ring.set_meta("selected", false)
	_selection_ring.visible = false

func tile_at_world(point: Vector3) -> int:
	var best := -1
	var best_d := 1.15
	for i in tile_positions.size():
		var d := Vector2(point.x - tile_positions[i].x, point.z - tile_positions[i].z).length()
		if d < best_d:
			best_d = d
			best = i
	return best

# ------------------------------------------------------------- animations
func pawn_at(player_id: int) -> PawnView:
	if player_id >= 0 and player_id < _pawns.size():
		return _pawns[player_id]
	return null

func hop_pawn(player_id: int, to_index: int, duration := 0.28) -> void:
	var pawn := pawn_at(player_id)
	if pawn == null:
		return
	var target: Vector3 = tile_positions[to_index] + PAWN_OFFSETS[player_id % PAWN_OFFSETS.size()] + Vector3(0, SLAB_TOP, 0)
	pawn.hop_to(target, duration)
	await get_tree().create_timer(duration).timeout

func teleport_pawn(player_id: int, to_index: int, duration := 0.6) -> void:
	var pawn := pawn_at(player_id)
	if pawn == null:
		return
	var from := pawn.position
	var target: Vector3 = tile_positions[to_index] + PAWN_OFFSETS[player_id % PAWN_OFFSETS.size()] + Vector3(0, SLAB_TOP, 0)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		var p := from.lerp(target, t)
		p.y += sin(t * PI) * 2.4
		pawn.position = p
		pawn.rotation.y = t * TAU
	, 0.0, 1.0, duration)
	await tw.finished
	pawn.rotation.y = 0.0
	pawn.position = target
	pawn.land_bounce()

func floating_money(world_pos: Vector3, text: String, color: Color) -> void:
	var label := MeshFactory.label3d(text, color, world_pos + Vector3(0, 2.3, 0), 64)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_fx_root.add_child(label)
	var tw := create_tween()
	tw.tween_property(label, "position:y", label.position.y + 1.0, 0.9).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.9)
	tw.tween_callback(label.queue_free)

func burst_confetti(world_pos: Vector3, color: Color, count := 18) -> void:
	for i in count:
		var bit := MeshFactory.box(Vector3(0.08, 0.03, 0.12), color.lerp(Color.WHITE, randf() * 0.5),
			world_pos + Vector3(0, 1.0, 0))
		_fx_root.add_child(bit)
		var dir := Vector3(randf_range(-1.4, 1.4), randf_range(1.6, 3.2), randf_range(-1.4, 1.4))
		var tw := create_tween()
		tw.tween_property(bit, "position", bit.position + dir, 0.9).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(bit, "rotation", Vector3(randf() * TAU, randf() * TAU, randf() * TAU), 0.9)
		tw.parallel().tween_property(bit, "scale", Vector3.ZERO, 0.9)
		tw.tween_callback(bit.queue_free)

func roll_dice(a: int, b: int, duration := 0.9) -> void:
	for i in _dice.size():
		_dice[i].visible = true
	var tw := create_tween()
	tw.set_parallel(true)
	for i in _dice.size():
		var die: Node3D = _dice[i]
		var value: int = a if i == 0 else b
		var faces: Dictionary = die.get_meta("faces")
		var target := MeshFactory.face_up_basis(faces.get(value, Vector3.UP))
		var start := Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU))
		var start_q := start.get_rotation_quaternion()
		var target_q := target.get_rotation_quaternion()
		die.basis = start
		die.position = Vector3(-1.2 + i * 2.4, 3.2, 1.2)
		tw.tween_method(func(t: float) -> void:
			die.basis = Basis(start_q.slerp(target_q, ease(t, 0.45)))
		, 0.0, 1.0, duration)
		tw.tween_property(die, "position:y", 0.45, duration * 0.8).set_trans(Tween.TRANS_BOUNCE)
	await get_tree().create_timer(duration + 0.05).timeout

func hide_dice() -> void:
	for d in _dice:
		d.visible = false

func fly_plane(from_index: int, to_index: int, duration := 1.2) -> void:
	if _plane == null:
		return
	var from := tile_positions[from_index] + Vector3(0, 2.2, 0)
	var to := tile_positions[to_index] + Vector3(0, 2.2, 0)
	_plane.visible = true
	_plane.position = from
	var mid := from.lerp(to, 0.5) + Vector3(0, 4.0, 0)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		var p := _quad_bezier(from, mid, to, t)
		_plane.position = p
		var tangent := _quad_tangent(from, mid, to, t)
		if tangent.length() > 0.001:
			_plane.look_at(_plane.position + tangent.normalized(), Vector3.UP)
	, 0.0, 1.0, duration)
	await tw.finished
	_plane.visible = false

func _quad_bezier(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	return a.lerp(b, t).lerp(b.lerp(c, t), t)

func _quad_tangent(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	return (b - a).lerp(c - b, t) * 2.0

# --------------------------------------------------------------- showcase
## Decorative menu backdrop: random buildings/pawns, clearly not game state.
func show_menu_showcase(data = null) -> void:
	showcase_mode = true
	var chars := ["agent", "chef", "pilot", "magician"]
	setup_pawns(chars.size(), chars, data)
	for i in _pawns.size():
		var tile: int = [0, 5, 14, 24][i]
		_pawns[i].position = tile_positions[tile] + PAWN_OFFSETS[i] + Vector3(0, SLAB_TOP, 0)
		_pawns[i].face_towards(_board_direction(tile))
	var showcase_tiles: Array[int] = [1, 4, 10, 18, 25]
	for i in showcase_tiles:
		_update_property_visual(i, {"level": (i % 3) + 1, "owner_id": i % 4, "mortgaged": false}, [])
	_current_ring.visible = false
	_selection_ring.visible = false
