extends Node3D
## Richman 超大地圖 v3 展示：全景 / 六地區近景 / 格上比例近景。
## 執行：godot --path . res://assets_board/board_asset_showcase_v3.tscn -- --shot=overview --capture
## shot: overview | region_city | region_seaside | region_shopping | region_farm |
##       region_culture | region_entertainment | closeup
## 截圖輸出 preview_<shot>_v3.png（region_* -> preview_region_*_v3.png）。
## 規格驗證：格座標 = TILE_POS x2.6、格面頂 y=0.55、角色 scale 0.92 站 z+0.55、
## 房屋 scale 1.65 放 z-0.72。

var shot := "overview"
var capture := false
var wait_sec := 2.6

const TILE_POS_V3 := [
	Vector2(-16.12, 9.36), Vector2(-11.96, 10.92), Vector2(-7.8, 9.62),
	Vector2(-3.64, 11.18), Vector2(-0.26, 9.36), Vector2(3.64, 10.92),
	Vector2(7.8, 9.62), Vector2(11.96, 10.92), Vector2(16.12, 8.84),
	Vector2(17.68, 4.68), Vector2(15.86, 0.52), Vector2(17.68, -3.9),
	Vector2(15.86, -8.06), Vector2(11.96, -10.14), Vector2(7.8, -8.58),
	Vector2(3.64, -10.4), Vector2(-0.26, -8.84), Vector2(-4.16, -10.4),
	Vector2(-8.06, -8.84), Vector2(-12.22, -10.4), Vector2(-16.12, -8.32),
	Vector2(-17.94, -4.16), Vector2(-16.12, 0.0), Vector2(-17.94, 4.68),
	Vector2(-0.52, 4.68), Vector2(3.12, 2.34), Vector2(8.32, 0.52),
	Vector2(-1.82, -5.2), Vector2(-5.2, -2.6), Vector2(-9.36, 0.0),
	Vector2(4.68, -2.08), Vector2(1.82, -4.94),
]
const CHAR_FILES := [
	"res://models_richman/01_real_estate_agent.glb",
	"res://models_richman/03_night_market_vendor.glb",
	"res://models_richman/07_farmer.glb",
	"res://models_richman/09_pilot.glb",
	"res://models_richman/13_chef.glb",
	"res://models_richman/02_banker.glb",
]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.trim_prefix("--shot=")
		if a.begins_with("--wait="):
			wait_sec = float(a.trim_prefix("--wait="))
		if a == "--capture":
			capture = true
	get_window().size = Vector2i(1920, 1200)
	get_viewport().msaa_3d = Viewport.MSAA_8X
	_environment()
	_ambient_board()
	match shot:
		"closeup":
			# 格 13 巴黎左岸：house_lv2 scale1.65 後半 + 角色 scale0.92 前半
			_house_on_tile(13, "house_lv2.glb")
			_character_on_tile(13, 1)
			_house_on_tile(12, "house_lv3.glb")
			_house_on_tile(14, "house_lv1.glb")
			var t: Vector2 = TILE_POS_V3[13]
			_camera(Vector3(t.x + 2.4, 6.0, t.y + 7.8), Vector3(t.x, 0.8, t.y - 0.2), 42.0)
		"region_city":
			_populate()
			_camera(Vector3(11.0, 18.0, 27.0), Vector3(14.5, 0.4, 3.5), 46.0)
		"region_seaside":
			_populate()
			_camera(Vector3(-7.0, 17.0, 21.0), Vector3(-21.0, 0.6, -0.5), 46.0)
		"region_shopping":
			_populate()
			_camera(Vector3(-10.0, 17.5, 30.0), Vector3(-10.0, 0.5, 12.6), 46.0)
		"region_farm":
			_populate()
			_camera(Vector3(9.5, 17.5, 18.0), Vector3(9.5, 0.4, 0.5), 46.0)
		"region_culture":
			_populate()
			_camera(Vector3(10.5, 16.5, 3.5), Vector3(10.5, 0.8, -13.2), 46.0)
		"region_entertainment":
			_populate()
			_camera(Vector3(-11.0, 17.0, 3.5), Vector3(-11.0, 1.2, -13.8), 46.0)
		_:  # overview
			_populate()
			_camera(Vector3(0, 40.0, 35.0), Vector3(0, 0, -1.2), 46.0)
	if capture:
		_capture.call_deferred()

func _populate() -> void:
	# 幾格放房屋 + 角色站格，證明比例與不遮擋
	_house_on_tile(1, "house_lv2.glb")
	_house_on_tile(6, "house_lv3_city.glb")
	_house_on_tile(13, "house_lv2.glb")
	_house_on_tile(20, "house_lv1_seaside.glb")
	_house_on_tile(25, "house_lv1_farm.glb")
	_character_on_tile(1, 0)
	_character_on_tile(7, 1)
	_character_on_tile(10, 2)
	_character_on_tile(16, 3)
	_character_on_tile(24, 4)
	_character_on_tile(22, 5)

func _ambient_board() -> void:
	var node := Node3D.new()
	node.set_script(load("res://assets_board/board_ambient_v3.gd"))
	add_child(node)

func _house_on_tile(tile: int, file: String) -> void:
	var t: Vector2 = TILE_POS_V3[tile]
	_place("res://assets_board/" + file, Vector3(t.x, 0.55, t.y - 0.72), 0.0, 1.65)

func _character_on_tile(tile: int, idx: int) -> void:
	var t: Vector2 = TILE_POS_V3[tile]
	var scene: PackedScene = load(CHAR_FILES[idx % CHAR_FILES.size()])
	if scene == null:
		push_error("missing character " + CHAR_FILES[idx % CHAR_FILES.size()])
		return
	var node: Node3D = scene.instantiate()
	node.position = Vector3(t.x, 0.55, t.y + 0.55)
	node.rotation.y = deg_to_rad(14.0)
	node.scale = Vector3.ONE * 0.92
	add_child(node)
	var ap := _find_anim(node)
	if ap:
		for n in ap.get_animation_list():
			if "idle" in n.to_lower():
				ap.play(n)
				break

func _place(path: String, pos: Vector3, rot_y_deg: float, scl: float) -> void:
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

func _environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -34.0, 0.0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.02
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_max_distance = 120.0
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
	camera.far = 300.0
	add_child(camera)
	camera.look_at(target, Vector3.UP)
	camera.current = true

func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var r := _find_anim(c)
		if r:
			return r
	return null

func _capture() -> void:
	if wait_sec > 0.0:
		await get_tree().create_timer(wait_sec).timeout
	for i in 8:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var out := "res://assets_board/preview_" + shot + "_v3.png"
	img.save_png(out)
	print("CAPTURED ", out, " ", img.get_size())
	get_tree().quit()
