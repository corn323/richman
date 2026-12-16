extends Node3D
## Richman 棋盤資產展示 v2：全景 / 近景(scale=1上格) / 設施 / 房屋三階 / 地區變體
## 執行：godot --path . res://assets_board/board_asset_showcase.tscn -- --shot=overview --capture
## shot: overview | closeup | facilities | houses | variants
## 截圖輸出 preview_<shot>_v2.png；--wait=秒數 控制截圖前動畫播放時間。

var shot := "overview"
var capture := false
var wait_sec := 2.6

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.trim_prefix("--shot=")
		if a.begins_with("--wait="):
			wait_sec = float(a.trim_prefix("--wait="))
		if a == "--capture":
			capture = true
	get_viewport().msaa_3d = Viewport.MSAA_8X
	_environment()
	match shot:
		"closeup":
			# 近景驗證：房屋/設施 GLB scale=1 放 1.22 格面中心，角色站前庭不被遮擋
			var setups := [["house_lv2.glb", "Lv2 房屋", Color(0.12, 0.65, 0.58)],
				["facility_bank.glb", "銀行", Color(0.85, 0.62, 0.10)],
				["facility_merchant.glb", "神秘商人", Color(0.42, 0.30, 0.78)]]
			for i in setups.size():
				var px := (float(i) - 1.0) * 2.15
				_tile_plate(Vector3(px, 0, 0), setups[i][2])
				_place(setups[i][0], Vector3(px, 0.10, 0), 0.0, 1.0)
				_label(setups[i][1], Vector3(px, 1.86, 0))
				_character(i, Vector3(px + 0.30, 0.22, 0.36))
			_diorama_base(3.9, 1.85)
			_camera(Vector3(0, 2.75, 6.1), Vector3(0, 0.68, 0), 44.0)
		"facilities":
			var names := ["facility_bank.glb", "facility_hospital.glb", "facility_prison.glb",
				"facility_island.glb", "facility_airport.glb", "facility_merchant.glb"]
			var labels := ["銀行", "醫院", "監獄", "無人島", "機場", "神秘商人"]
			var cols := [Color(0.85, 0.62, 0.10), Color(0.85, 0.20, 0.16), Color(0.30, 0.34, 0.42),
				Color(0.10, 0.62, 0.80), Color(0.20, 0.58, 0.85), Color(0.42, 0.30, 0.78)]
			for i in names.size():
				var px := (float(i % 3) - 1.0) * 2.05
				var pz := (float(i / 3) - 0.5) * 2.30
				_tile_plate(Vector3(px, 0, pz), cols[i])
				_place(names[i], Vector3(px, 0.10, pz), 0.0, 1.0)
				_label(labels[i], Vector3(px, 1.92, pz + (0.62 if i >= 3 else 0.0)))
			_tile_plate(Vector3(-3.15, 0, 1.15), Color(0.94, 0.49, 0.12))
			_place("card_chance.glb", Vector3(-3.15, 0.10, 1.15), -10.0, 1.0)
			_tile_plate(Vector3(3.15, 0, 1.15), Color(0.36, 0.25, 0.72))
			_place("card_fate.glb", Vector3(3.15, 0.10, 1.15), 10.0, 1.0)
			_label("機會", Vector3(-3.15, 1.55, 1.15))
			_label("命運", Vector3(3.15, 1.55, 1.15))
			_diorama_base(4.9, 2.65)
			_camera(Vector3(0, 4.9, 7.6), Vector3(0, 0.42, 0.15), 43.0)
		"houses":
			var names := ["house_lv1.glb", "house_lv2.glb", "house_lv3.glb"]
			var labels := ["Lv1 小型住宅", "Lv2 中型建築", "Lv3 高級建築"]
			var cols := [Color(0.85, 0.42, 0.30), Color(0.12, 0.65, 0.58), Color(0.92, 0.68, 0.12)]
			for i in 3:
				var px := (float(i) - 1.0) * 2.15
				_tile_plate(Vector3(px, 0, 0), cols[i])
				_place(names[i], Vector3(px, 0.10, 0), 0.0, 1.0)
				_label(labels[i], Vector3(px, 1.92, 0))
				_character(i, Vector3(px + 0.88, 0.10, 0.52))
			_diorama_base(3.9, 1.85)
			_camera(Vector3(0, 2.55, 5.9), Vector3(0, 0.66, 0), 44.0)
		"variants":
			var variants := ["seaside", "city", "farm"]
			var vlabels := ["海濱", "城市", "農業"]
			for r in 3:
				for c in 3:
					var px := (float(c) - 1.0) * 1.95
					var pz := (float(r) - 1.0) * 2.05
					_tile_plate(Vector3(px, 0, pz), Color(0.55, 0.60, 0.66))
					_place("house_lv%d_%s.glb" % [c + 1, variants[r]],
						Vector3(px, 0.10, pz), 0.0, 1.0)
				_label(vlabels[r], Vector3(-3.35, 0.85, (float(r) - 1.0) * 2.05))
			_label("Lv1", Vector3(-1.95, 1.95, -2.05))
			_label("Lv2", Vector3(0, 1.95, -2.05))
			_label("Lv3", Vector3(1.95, 2.30, -2.05))
			_diorama_base(4.1, 3.6)
			_camera(Vector3(0, 5.4, 7.5), Vector3(0, 0.32, 0), 43.0)
		_:  # overview：完整棋盤（ambient 動畫+粒子）+ 角色站格
			_ambient_board()
			_character(0, Vector3(-4.6, 0.33, 4.2))
			_character(1, Vector3(3.0, 0.33, 3.7))
			_character(2, Vector3(6.1, 0.33, 0.2))
			_character(3, Vector3(-0.1, 0.33, -3.4))
			_character(4, Vector3(1.2, 0.33, 0.9))
			_character(5, Vector3(-6.2, 0.33, 0.0))
			_camera(Vector3(0, 12.6, 11.4), Vector3(0, 0, -0.35), 46.0)
	if capture:
		_capture.call_deferred()

func _ambient_board() -> void:
	var node := Node3D.new()
	node.set_script(load("res://assets_board/board_ambient.gd"))
	add_child(node)

func _environment() -> void:
	# 建議光影（README 同步）：暖陽主光+冷補光+天空環境光，飽和/對比微升不過曝
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -34.0, 0.0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.02
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-26.0, 42.0, 0.0)
	fill.light_color = Color(0.78, 0.88, 1.0)
	fill.light_energy = 0.24
	add_child(fill)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.30, 0.62, 0.92)
	sky_mat.sky_horizon_color = Color(0.82, 0.93, 0.97)
	sky_mat.sky_curve = 0.06
	sky_mat.ground_curve = 0.06
	sky_mat.ground_bottom_color = Color(0.42, 0.70, 0.86)
	sky_mat.ground_horizon_color = Color(0.78, 0.91, 0.96)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.16
	world.environment = env
	add_child(world)

func _camera(pos: Vector3, target: Vector3, fov: float) -> void:
	var camera := Camera3D.new()
	camera.position = pos
	camera.fov = fov
	add_child(camera)
	camera.look_at(target, Vector3.UP)
	camera.current = true

func _diorama_base(rx: float, rz: float) -> void:
	# 橢圓玩具底座（奶油邊 + 草地），避免大片空綠地/空藍天
	for spec in [[rx + 0.35, rz + 0.35, -0.16, Color(0.96, 0.87, 0.62)],
			[rx, rz, -0.07, Color(0.23, 0.57, 0.21)]]:
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.0
		cyl.bottom_radius = 1.0
		cyl.height = 0.18
		cyl.radial_segments = 56
		var mat := StandardMaterial3D.new()
		mat.albedo_color = spec[3]
		cyl.material = mat
		mi.mesh = cyl
		mi.scale = Vector3(spec[0], 1.0, spec[1])
		mi.position.y = spec[2]
		add_child(mi)

func _tile_plate(pos: Vector3, color: Color) -> void:
	# 1.22 格面示意板：證明資產 scale=1 上格尺寸
	for spec in [[1.34, 0.06, 0.03, Color.WHITE], [1.22, 0.09, 0.055, color]]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(spec[0], spec[1], spec[0])
		var mat := StandardMaterial3D.new()
		mat.albedo_color = spec[3]
		box.material = mat
		mi.mesh = box
		mi.position = pos + Vector3(0, spec[2], 0)
		add_child(mi)

func _place(file: String, pos: Vector3, rot_y_deg: float, scl: float) -> void:
	var path := "res://assets_board/" + file
	var scene: PackedScene = load(path)
	if scene == null:
		push_error("missing " + path)
		return
	var node: Node3D = scene.instantiate()
	node.position = pos
	node.rotation.y = deg_to_rad(rot_y_deg)
	node.scale = Vector3.ONE * scl
	add_child(node)
	var ap := _find_anim(node)
	if ap:
		for n in ap.get_animation_list():
			if "ambient" in n.to_lower():
				ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
				ap.play(n)
				break

const CHAR_FILES := [
	"res://models_pro/01_real_estate_agent.glb",
	"res://models_pro/09_pilot.glb",
	"res://models_pro/13_chef.glb",
	"res://models_pro/21_magician.glb",
	"res://models_pro/07_farmer.glb",
	"res://models_pro/17_firefighter.glb",
]

func _character(idx: int, pos: Vector3) -> void:
	var scene: PackedScene = load(CHAR_FILES[idx % CHAR_FILES.size()])
	if scene == null:
		return
	var node: Node3D = scene.instantiate()
	node.position = pos
	node.rotation.y = deg_to_rad(12.0)
	node.scale = Vector3.ONE * 0.52
	add_child(node)
	var ap := _find_anim(node)
	if ap:
		for n in ap.get_animation_list():
			if "idle" in n.to_lower():
				ap.play(n)
				break

func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var r := _find_anim(c)
		if r:
			return r
	return null

func _label(text: String, pos: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 72
	label.pixel_size = 0.0038
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = pos
	label.modulate = Color(0.14, 0.12, 0.10)
	label.outline_size = 12
	label.outline_modulate = Color(1, 1, 1, 0.95)
	add_child(label)

func _capture() -> void:
	if wait_sec > 0.0:
		await get_tree().create_timer(wait_sec).timeout
	for i in 8:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var out := "res://assets_board/preview_" + shot + "_v2.png"
	img.save_png(out)
	print("CAPTURED ", out, " ", img.get_size())
	get_tree().quit()
