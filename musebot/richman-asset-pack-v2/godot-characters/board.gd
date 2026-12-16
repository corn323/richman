extends Node3D
## 技能大富翁 v10（角色精緻化+模組化，技能數值同 v9） — 32 格分岔封閉地圖 + 24 位職業技能全實作
## 流程：select.tscn 選角（玩家 1 位 + AI 隨機 3 位）→ 本棋盤。直接開本場景用預設陣容。
## 自動測試：Godot --headless --path . -- --board-test（24 技能輪替施放 + 全自動一局）
## 截圖：--capture-board → preview_board_v9.png

signal option_made(index: int)

const Professions = preload("res://professions.gd")
const CharacterRig = preload("res://character_rig.gd")

const TILE_COUNT := 32
const START_MONEY := 8000
const START_BONUS := 1000
const MAX_ROUNDS := 30
const MAX_LEVEL := 3
const DEFAULT_PROFS: Array = [0, 8, 12, 20]  # 房仲 / 飛行員 / 廚師 / 魔術師

# [名稱, 類型, 價格或稅額, 區域顏色]  type: start/land/airport/event/tax/rest/jail
const TILE_DEFS: Array = [
	["起點", "start", 0, Color(0.95, 0.85, 0.35)],
	["台北夜市", "land", 600, Color(0.85, 0.45, 0.30)],
	["曼谷市集", "land", 700, Color(0.85, 0.45, 0.30)],
	["事件", "event", 0, Color(0.65, 0.55, 0.85)],
	["首爾弘大", "land", 900, Color(0.85, 0.45, 0.30)],
	["稅金", "tax", 400, Color(0.55, 0.55, 0.58)],
	["新德里市集", "land", 800, Color(0.90, 0.65, 0.25)],
	["杜拜老城", "land", 1100, Color(0.90, 0.65, 0.25)],
	["事件", "event", 0, Color(0.65, 0.55, 0.85)],
	["伊斯坦堡大巴扎", "land", 1200, Color(0.35, 0.65, 0.55)],
	["國際機場", "airport", 0, Color(0.40, 0.70, 0.90)],
	["雅典衛城區", "land", 1300, Color(0.35, 0.65, 0.55)],
	["羅馬競技場區", "land", 1500, Color(0.45, 0.60, 0.85)],
	["巴黎左岸", "land", 1600, Color(0.45, 0.60, 0.85)],
	["稅金", "tax", 600, Color(0.55, 0.55, 0.58)],
	["倫敦蘇活區", "land", 1700, Color(0.45, 0.60, 0.85)],
	["休息站", "rest", 0, Color(0.55, 0.80, 0.55)],
	["紐約布魯克林", "land", 1800, Color(0.80, 0.35, 0.45)],
	["墨西哥城老城", "land", 1400, Color(0.80, 0.35, 0.45)],
	["事件", "event", 0, Color(0.65, 0.55, 0.85)],
	["里約海灘", "land", 1500, Color(0.80, 0.35, 0.45)],
	["多倫多港灣", "land", 1600, Color(0.35, 0.55, 0.75)],
	["拘留所", "jail", 0, Color(0.40, 0.40, 0.45)],
	["洛杉磯市中心", "land", 1900, Color(0.35, 0.55, 0.75)],
	["開羅尼羅河畔", "land", 1000, Color(0.75, 0.60, 0.35)],
	["奈洛比市集", "land", 900, Color(0.75, 0.60, 0.35)],
	["太平洋機場", "airport", 0, Color(0.40, 0.70, 0.90)],
	["雪梨港灣", "land", 1700, Color(0.30, 0.70, 0.75)],
	["奧克蘭海灣", "land", 1500, Color(0.30, 0.70, 0.75)],
	["檀香山海灘", "land", 1600, Color(0.30, 0.70, 0.75)],
	["事件", "event", 0, Color(0.65, 0.55, 0.85)],
	["稅金", "tax", 700, Color(0.55, 0.55, 0.58)],
]

# 地圖是有向圖，不是方形環：主環 0-23 + 三條會重新匯合的支線。
# 每格至少一條出邊、至少一條入邊；所有支線最後都匯回主環，沒有死路。
const TILE_POSITIONS: Array = [
	Vector2(-6.2, 3.6), Vector2(-4.6, 4.2), Vector2(-3.0, 3.7), Vector2(-1.4, 4.3),
	Vector2(-0.1, 3.6), Vector2(1.4, 4.2), Vector2(3.0, 3.7), Vector2(4.6, 4.2),
	Vector2(6.2, 3.4), Vector2(6.8, 1.8), Vector2(6.1, 0.2), Vector2(6.8, -1.5),
	Vector2(6.1, -3.1), Vector2(4.6, -3.9), Vector2(3.0, -3.3), Vector2(1.4, -4.0),
	Vector2(-0.1, -3.4), Vector2(-1.6, -4.0), Vector2(-3.1, -3.4), Vector2(-4.7, -4.0),
	Vector2(-6.2, -3.2), Vector2(-6.9, -1.6), Vector2(-6.2, 0.0), Vector2(-6.9, 1.8),
	Vector2(-0.2, 1.8), Vector2(1.2, 0.9), Vector2(3.2, 0.2), Vector2(-0.7, -2.0),
	Vector2(-2.0, -1.0), Vector2(-3.6, 0.0), Vector2(1.8, -0.8), Vector2(0.7, -1.9),
]
const NEXT_EDGES: Array = [
	[1], [2], [3], [4], [5, 24], [6], [7], [8],
	[9], [10], [11], [12], [13], [14], [15], [16],
	[17, 27], [18], [19], [20], [21], [22], [23], [0],
	[25], [26, 30], [10], [28], [29], [22], [31], [27],
]
const ROUTE_NAMES := {
	4: ["沿主環走（稅金→新德里）", "切入中央支線（開羅→奈洛比）"],
	16: ["沿主環走（紐約→墨西哥城）", "切入南支線（雪梨→奧克蘭）"],
	25: ["往太平洋機場", "切入中央事件線"],
}

const EVENTS: Array = [
	["街頭演出大受歡迎", 500], ["撿到遺失的錢包並歸還，獲得謝禮", 300],
	["投資小賺一筆", 700], ["參加抽獎中獎", 400],
	["手機螢幕摔壞維修", -350], ["被開了一張停車罰單", -300],
	["股票下跌", -600], ["請朋友吃大餐", -250],
	["建築漏水需要維修", -9999],  # 特殊：自己最高級建築降一級並受損（水電師傅可擋）
]

var tiles: Array = []
var players: Array = []
var zone_boost: Dictionary = {}  # zone_id -> 剩餘回合（投資客炒作）
var current := 0
var round_num := 1
var game_over := false
var busy := false
var test_mode := false
var capture_mode := false
var rng := RandomNumberGenerator.new()
var log_lines: Array[String] = []
var stats := {"turns": 0, "buys": 0, "tolls": 0, "skills": 0, "events": 0, "upgrades": 0}
var hud_label: Label
var log_label: Label
var dice_label: Label
var roll_button: Button
var skill_button: Button
var prompt_panel: PanelContainer
var prompt_label: Label
var prompt_options: HBoxContainer


func _ready() -> void:
	var args := OS.get_cmdline_user_args() + OS.get_cmdline_args()
	test_mode = "--board-test" in args
	capture_mode = "--capture-board" in args
	if test_mode:
		rng.seed = 20261214
	else:
		rng.randomize()
	get_viewport().msaa_3d = Viewport.MSAA_8X
	_build_environment()
	_build_board()
	_build_hud()
	var prof_ids: Array = DEFAULT_PROFS.duplicate()
	if GameState.player_prof_id >= 0 and GameState.ai_prof_ids.size() == 3:
		prof_ids = [GameState.player_prof_id] + GameState.ai_prof_ids
	_setup_players(prof_ids)
	if capture_mode:
		_capture_board.call_deferred()
	elif test_mode:
		_run_board_test.call_deferred()
	else:
		var names: Array[String] = []
		for p in players:
			names.append(String(p["name"]))
		_log("遊戲開始！%s。起始資金 $%d，繞完 %d 回合或只剩一人時結算。" % ["、".join(names), START_MONEY, MAX_ROUNDS])
		_log("你的被動：%s" % players[0]["passive"])
		_refresh_hud()
		_begin_human_turn()


func tile_position(index: int) -> Vector3:
	var p: Vector2 = TILE_POSITIONS[index]
	return Vector3(p.x, 0.0, p.y)


func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


var _camera: Camera3D
var _cam_yaw := 0.0
var _cam_pitch := 0.92
var _cam_dist := 15.2
var _dragging := false


func _update_camera() -> void:
	if _camera == null:
		return
	var target := Vector3(0.0, 0.0, 0.2)
	var offset := Vector3(sin(_cam_yaw) * cos(_cam_pitch), sin(_cam_pitch), cos(_cam_yaw) * cos(_cam_pitch)) * _cam_dist
	_camera.position = target + offset
	_camera.look_at(target, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	# 鏡頭：右鍵/中鍵拖曳旋轉、滾輪縮放（goal prompt 要求）
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist * 0.92, 8.0, 24.0)
			_update_camera()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist * 1.08, 8.0, 24.0)
			_update_camera()
		elif mb.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_cam_yaw -= mm.relative.x * 0.005
		_cam_pitch = clampf(_cam_pitch + mm.relative.y * 0.004, 0.45, 1.25)
		_update_camera()


func _build_environment() -> void:
	var camera := Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	camera.current = true
	_camera = camera
	_update_camera()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -30.0, 0.0)
	sun.light_energy = 1.02
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.shadow_blur = 2.5
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-24.0, 38.0, 0.0)
	fill.light_energy = 0.24
	fill.light_color = Color(0.82, 0.90, 1.0)
	add_child(fill)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.62, 0.95)
	sky_mat.sky_horizon_color = Color(0.78, 0.90, 0.98)
	sky_mat.ground_bottom_color = Color(0.45, 0.72, 0.85)
	sky_mat.ground_horizon_color = Color(0.78, 0.90, 0.98)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.90, 0.98)
	env.fog_density = 0.0015
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.16
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.05
	world.environment = env
	add_child(world)


func _build_board() -> void:
	# Richman v2：完整棋盤場景（道路/格面/六地區地標/環境動畫+粒子）
	var ambient_scene := load("res://assets_board/board_scene_ambient.tscn") as PackedScene
	if ambient_scene != null:
		add_child(ambient_scene.instantiate())
	var zone_ids: Dictionary = {}
	for i in TILE_COUNT:
		var def: Array = TILE_DEFS[i]
		var pos := tile_position(i)
		var zone := -1
		if def[1] == "land":
			var key := str(def[3])
			if not zone_ids.has(key):
				zone_ids[key] = zone_ids.size()
			zone = int(zone_ids[key])
		# 擁有者色環（格面前緣）
		var marker := MeshInstance3D.new()
		var ring := CylinderMesh.new()
		ring.top_radius = 0.34
		ring.bottom_radius = 0.34
		ring.height = 0.035
		ring.radial_segments = 28
		marker.mesh = ring
		marker.position = pos + Vector3(0.0, 0.35, 0.38)
		marker.visible = false
		add_child(marker)
		# 動態房屋（Lv1/2/3 模型，擁有後顯示於格後方）
		var building := Node3D.new()
		building.position = pos + Vector3(0.0, 0.33, -0.30)
		building.visible = false
		add_child(building)
		var label := Label3D.new()
		label.text = ""
		label.font_size = 52
		label.pixel_size = 0.0036
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = pos + Vector3(0.0, 1.05, 0.0)
		label.modulate = Color(0.15, 0.13, 0.11)
		label.outline_size = 8
		label.outline_modulate = Color(1, 1, 1, 0.9)
		add_child(label)
		tiles.append({"name": def[0], "type": def[1], "price": int(def[2]), "color": def[3], "zone": zone,
			"owner": -1, "level": 0, "pos": pos, "marker": marker, "building": building, "label": label,
			"frozen": 0, "no_buy": 0, "toll_boost": 0, "damaged": false})


func _build_paths() -> void:
	for from_idx in TILE_COUNT:
		for to_idx in NEXT_EDGES[from_idx]:
			var a := tile_position(from_idx)
			var b := tile_position(int(to_idx))
			var mid := (a + b) / 2.0
			var length := a.distance_to(b)
			var road := MeshInstance3D.new()
			var road_box := BoxMesh.new()
			road_box.size = Vector3(0.34, 0.05, length)
			road_box.material = _material(Color(0.72, 0.66, 0.55))
			road.mesh = road_box
			road.position = mid + Vector3(0, -0.015, 0)
			road.look_at_from_position(road.position, b + Vector3(0, -0.015, 0), Vector3.UP)
			add_child(road)
			var arrow := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.17
			cone.height = 0.42
			cone.radial_segments = 10
			cone.material = _material(Color(0.45, 0.38, 0.28))
			arrow.mesh = cone
			var arrow_pos := a.lerp(b, 0.62) + Vector3(0, 0.035, 0)
			arrow.position = arrow_pos
			arrow.look_at_from_position(arrow_pos, b + Vector3(0, 0.035, 0), Vector3.UP)
			arrow.rotate_object_local(Vector3.RIGHT, deg_to_rad(90.0))
			add_child(arrow)


func _reachable_from(start: int, reverse: bool) -> Dictionary:
	var seen := {start: true}
	var queue: Array[int] = [start]
	while not queue.is_empty():
		var node: int = queue.pop_front()
		var neighbours: Array = []
		if reverse:
			for i in TILE_COUNT:
				if node in NEXT_EDGES[i]:
					neighbours.append(i)
		else:
			neighbours = NEXT_EDGES[node]
		for next_node in neighbours:
			if not seen.has(int(next_node)):
				seen[int(next_node)] = true
				queue.append(int(next_node))
	return seen


func _validate_map() -> bool:
	var indegree: Array[int] = []
	indegree.resize(TILE_COUNT)
	var edge_count := 0
	var fork_count := 0
	for i in TILE_COUNT:
		var outs: Array = NEXT_EDGES[i]
		if outs.is_empty():
			push_error("地圖死路：格子 %d 沒有出邊" % i)
			return false
		if outs.size() > 1:
			fork_count += 1
		edge_count += outs.size()
		for to_idx in outs:
			indegree[int(to_idx)] += 1
	for i in TILE_COUNT:
		if indegree[i] == 0:
			push_error("地圖孤島：格子 %d 沒有入邊" % i)
			return false
	if _reachable_from(0, false).size() != TILE_COUNT:
		push_error("地圖有從起點到不了的格子")
		return false
	if _reachable_from(0, true).size() != TILE_COUNT:
		push_error("地圖有回不到起點的格子（死路）")
		return false
	print("MAP_GRAPH_OK nodes=%d edges=%d forks=%d dead_ends=0" % [TILE_COUNT, edge_count, fork_count])
	return true


func _graph_distance(from_idx: int, to_idx: int) -> int:
	if from_idx == to_idx:
		return 0
	var dist := {from_idx: 0}
	var queue: Array[int] = [from_idx]
	while not queue.is_empty():
		var node: int = queue.pop_front()
		for next_node in NEXT_EDGES[node]:
			var n := int(next_node)
			if not dist.has(n):
				dist[n] = int(dist[node]) + 1
				if n == to_idx:
					return int(dist[n])
				queue.append(n)
	return 999


func _setup_players(prof_ids: Array) -> void:
	for p in players:
		(p["node"] as Node3D).queue_free()
	players.clear()
	zone_boost.clear()
	round_num = 1
	current = 0
	game_over = false
	stats = {"turns": 0, "buys": 0, "tolls": 0, "skills": 0, "events": 0, "upgrades": 0}
	for i in tiles.size():
		tiles[i]["owner"] = -1
		tiles[i]["level"] = 0
		tiles[i]["frozen"] = 0
		tiles[i]["no_buy"] = 0
		tiles[i]["toll_boost"] = 0
		tiles[i]["damaged"] = false
		_refresh_tile_visual(i)
	var offsets := [Vector3(-0.30, 0, 0.28), Vector3(0.30, 0, 0.28), Vector3(-0.30, 0, -0.05), Vector3(0.30, 0, -0.05)]
	for i in prof_ids.size():
		var prof_id := int(prof_ids[i])
		var def: Dictionary = Professions.DATA[prof_id]
		var node := Node3D.new()
		node.position = tile_position(0) + offsets[i] + Vector3(0, 0.33, 0)
		add_child(node)
		var rig = CharacterRig.new()
		rig.scale = Vector3.ONE * 0.52
		node.add_child(rig)
		rig.setup(prof_id, {"enhanced_eyes": false, "blush": false, "prop_scale": 1.0, "idle_life": false})
		var anim: AnimationPlayer = rig.anim
		var name_label := Label3D.new()
		name_label.text = String(def["prof"]) + ("（你）" if i == 0 else "")
		name_label.font_size = 48
		name_label.pixel_size = 0.0038
		name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_label.position = Vector3(0, 1.15, 0)
		name_label.modulate = def["color"]
		name_label.outline_size = 8
		name_label.outline_modulate = Color(1, 1, 1, 0.9)
		node.add_child(name_label)
		players.append({
			"name": String(def["prof"]) + ("（你）" if i == 0 else " AI"),
			"prof": def["prof"], "prof_id": prof_id, "color": def["color"], "human": i == 0,
			"passive": def["passive"], "skill": def["skill"], "skill_cd": int(def["cd"]), "skill_desc": def["skill_desc"],
			"money": START_MONEY, "pos_idx": 0, "node": node, "anim": anim, "rig": rig, "offset": offsets[i],
			"cooldown": 0, "jail": 0, "bankrupt": false,
			"fee_buff": 0, "fee_amount": 0, "sealed": 0, "move_mod": 0,
			"loan_turns": 0, "loan_amount": 0, "doctor_shield": false,
			"parcel_turns": -1, "foresight": -1, "taxi_move": 0, "reroll_round": -1,
			"passed_fee_done": false, "steal_done": false,
		})
	_refresh_hud()


# ---------------------------------------------------------------- HUD / 顯示

func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(12)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud_panel := PanelContainer.new()
	hud_panel.position = Vector2(12, 10)
	hud_panel.size = Vector2(440, 140)
	hud_panel.add_theme_stylebox_override("panel", _panel_style(Color(1, 1, 1, 0.78), Color(0.72, 0.66, 0.55)))
	layer.add_child(hud_panel)
	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 18)
	hud_label.add_theme_color_override("font_color", Color(0.15, 0.13, 0.11))
	hud_panel.add_child(hud_label)
	dice_label = Label.new()
	dice_label.position = Vector2(16, 160)
	dice_label.size = Vector2(700, 36)
	dice_label.add_theme_font_size_override("font_size", 25)
	dice_label.add_theme_color_override("font_color", Color(0.55, 0.20, 0.15))
	layer.add_child(dice_label)
	var log_panel := PanelContainer.new()
	log_panel.position = Vector2(12, 540)
	log_panel.size = Vector2(540, 168)
	log_panel.add_theme_stylebox_override("panel", _panel_style(Color(1, 1, 1, 0.72), Color(0.72, 0.66, 0.55)))
	layer.add_child(log_panel)
	log_label = Label.new()
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	log_label.add_theme_font_size_override("font_size", 15)
	log_label.add_theme_color_override("font_color", Color(0.20, 0.18, 0.15))
	log_panel.add_child(log_label)
	roll_button = Button.new()
	roll_button.text = "擲骰子"
	roll_button.position = Vector2(980, 544)
	roll_button.size = Vector2(284, 58)
	roll_button.add_theme_font_size_override("font_size", 26)
	roll_button.add_theme_stylebox_override("normal", _panel_style(Color(0.80, 0.32, 0.22), Color(0.62, 0.22, 0.15)))
	roll_button.add_theme_stylebox_override("hover", _panel_style(Color(0.88, 0.38, 0.26), Color(0.62, 0.22, 0.15)))
	roll_button.add_theme_stylebox_override("disabled", _panel_style(Color(0.75, 0.72, 0.66), Color(0.60, 0.57, 0.50)))
	roll_button.add_theme_color_override("font_color", Color.WHITE)
	roll_button.add_theme_color_override("font_hover_color", Color.WHITE)
	roll_button.add_theme_color_override("font_disabled_color", Color(0.45, 0.43, 0.40))
	roll_button.pressed.connect(_on_roll_pressed)
	layer.add_child(roll_button)
	skill_button = Button.new()
	skill_button.position = Vector2(980, 614)
	skill_button.size = Vector2(284, 58)
	skill_button.add_theme_font_size_override("font_size", 20)
	skill_button.add_theme_stylebox_override("normal", _panel_style(Color(0.35, 0.50, 0.80), Color(0.25, 0.38, 0.65)))
	skill_button.add_theme_stylebox_override("hover", _panel_style(Color(0.42, 0.57, 0.87), Color(0.25, 0.38, 0.65)))
	skill_button.add_theme_stylebox_override("disabled", _panel_style(Color(0.75, 0.72, 0.66), Color(0.60, 0.57, 0.50)))
	skill_button.add_theme_color_override("font_color", Color.WHITE)
	skill_button.add_theme_color_override("font_hover_color", Color.WHITE)
	skill_button.add_theme_color_override("font_disabled_color", Color(0.45, 0.43, 0.40))
	skill_button.pressed.connect(_on_skill_pressed)
	layer.add_child(skill_button)
	var back_button := Button.new()
	back_button.text = "↩ 重新選角"
	back_button.position = Vector2(1108, 12)
	back_button.size = Vector2(156, 42)
	back_button.add_theme_font_size_override("font_size", 18)
	back_button.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://select.tscn"))
	layer.add_child(back_button)
	prompt_panel = PanelContainer.new()
	prompt_panel.position = Vector2(300, 200)
	prompt_panel.size = Vector2(680, 260)
	prompt_panel.add_theme_stylebox_override("panel", _panel_style(Color(1, 0.99, 0.95, 0.97), Color(0.55, 0.48, 0.38)))
	prompt_panel.visible = false
	layer.add_child(prompt_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	prompt_panel.add_child(vbox)
	prompt_label = Label.new()
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_label.add_theme_font_size_override("font_size", 22)
	prompt_label.add_theme_color_override("font_color", Color(0.16, 0.14, 0.12))
	vbox.add_child(prompt_label)
	prompt_options = HBoxContainer.new()
	prompt_options.add_theme_constant_override("separation", 10)
	vbox.add_child(prompt_options)


func _log(message: String) -> void:
	log_lines.append(message)
	if log_lines.size() > 9:
		log_lines.pop_front()
	if log_label != null:
		log_label.text = "\n".join(log_lines)
	if test_mode:
		print("[棋盤] ", message)


func _own_lands(player_idx: int) -> Array[int]:
	var result: Array[int] = []
	for i in tiles.size():
		if tiles[i]["type"] == "land" and int(tiles[i]["owner"]) == player_idx:
			result.append(i)
	return result


func _land_count(player_idx: int) -> int:
	return _own_lands(player_idx).size()


func _net_worth(player_idx: int) -> int:
	var worth: int = players[player_idx]["money"]
	for tile in tiles:
		if tile["owner"] == player_idx:
			worth += int(tile["price"]) + int(tile["level"]) * int(tile["price"]) / 2
	return worth


func _status_text(p: Dictionary) -> String:
	var parts: Array[String] = []
	if p["bankrupt"]:
		return "（破產）"
	if int(p["jail"]) > 0:
		parts.append("拘留中")
	if int(p["sealed"]) > 0:
		parts.append("被封印")
	if int(p["move_mod"]) != 0:
		parts.append("移動%+d" % int(p["move_mod"]))
	if int(p["loan_turns"]) > 0:
		parts.append("貸款%d回合後還$%d" % [p["loan_turns"], p["loan_amount"]])
	if p["doctor_shield"]:
		parts.append("救治備妥")
	if int(p["parcel_turns"]) >= 0:
		parts.append("包裹寄送中")
	if int(p["fee_buff"]) > 0:
		parts.append("額外收費%d回合" % int(p["fee_buff"]))
	return ("（" + "、".join(parts) + "）") if not parts.is_empty() else ""


func _refresh_hud() -> void:
	if hud_label == null or players.is_empty():
		return
	var lines: Array[String] = ["第 %d / %d 回合" % [round_num, MAX_ROUNDS]]
	for i in players.size():
		var p: Dictionary = players[i]
		var marker := "▶ " if i == current and not game_over else "　"
		var cd := "技能可用" if int(p["cooldown"]) == 0 else "技能冷卻 %d" % int(p["cooldown"])
		lines.append("%s%s：$%d｜土地 %d 塊｜%s%s" % [marker, p["name"], p["money"], _land_count(i), cd, _status_text(p)])
	hud_label.text = "\n".join(lines)
	var human: Dictionary = players[0]
	if int(human["sealed"]) > 0:
		skill_button.text = "%s（被封印）" % human["skill"]
	elif int(human["cooldown"]) == 0:
		skill_button.text = "%s" % human["skill"]
	else:
		skill_button.text = "%s（冷卻 %d）" % [human["skill"], human["cooldown"]]
	skill_button.tooltip_text = "被動：%s\n主動：%s" % [human["passive"], human["skill_desc"]]


const HOUSE_MODELS := ["", "res://assets_board/house_lv1.glb", "res://assets_board/house_lv2.glb", "res://assets_board/house_lv3.glb"]


func _refresh_tile_visual(tile_idx: int) -> void:
	var tile: Dictionary = tiles[tile_idx]
	var owner: int = tile["owner"]
	var marker: MeshInstance3D = tile["marker"]
	var building: Node3D = tile["building"]
	for child in building.get_children():
		child.queue_free()
	if owner < 0 or players.is_empty():
		marker.visible = false
		building.visible = false
	else:
		marker.visible = true
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = players[owner]["color"]
		ring_mat.emission_enabled = true
		ring_mat.emission = players[owner]["color"]
		ring_mat.emission_energy_multiplier = 0.55
		marker.material_override = ring_mat
		var level: int = tile["level"]
		building.visible = level > 0
		if level > 0:
			var packed := load(HOUSE_MODELS[clampi(level, 1, 3)]) as PackedScene
			if packed != null:
				var house := packed.instantiate() as Node3D
				house.scale = Vector3.ONE * 0.62
				if tile["damaged"]:
					house.rotation_degrees.z = 4.0
				building.add_child(house)
				var ap := house.find_child("AnimationPlayer", true, false) as AnimationPlayer
				if ap != null:
					for anim_name in ap.get_animation_list():
						ap.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
						ap.play(anim_name)
	var label: Label3D = tile["label"]
	if owner >= 0 and not players.is_empty():
		var text := String(players[owner]["prof"])
		if int(tile["level"]) > 0:
			text += " Lv%d" % int(tile["level"])
		if tile["damaged"]:
			text += " 受損"
		if int(tile["frozen"]) > 0:
			text += " 凍結"
		label.text = text
		label.modulate = (players[owner]["color"] as Color).darkened(0.25)
	else:
		label.text = ""


func _play_anim(player_idx: int, anim_name: String) -> void:
	var rig = players[player_idx].get("rig")
	if rig != null:
		rig.play_anim(anim_name)


func _wait(seconds: float) -> void:
	if test_mode:
		return
	await get_tree().create_timer(seconds).timeout


func _snap_player(player_idx: int) -> void:
	var p: Dictionary = players[player_idx]
	(p["node"] as Node3D).position = tile_position(int(p["pos_idx"])) + p["offset"] + Vector3(0, 0.33, 0)


# ---------------------------------------------------------------- 金流與價格
# receiver = -1 表示銀行。付款方現金不足時破產：對方只拿到剩餘現金，土地釋出。

func _transfer(payer: int, receiver: int, amount: int, reason: String) -> void:
	if amount <= 0 or players[payer]["bankrupt"]:
		return
	var p: Dictionary = players[payer]
	if p["doctor_shield"] and int(p["money"]) - amount < 0:
		amount = maxi(0, int(p["money"]) - 500)
		p["doctor_shield"] = false
		_log("%s 緊急救治生效：付款降為 $%d，保留 $500 現金" % [p["name"], amount])
		if amount <= 0:
			_refresh_hud()
			return
	var paid: int = mini(amount, maxi(int(p["money"]), 0))
	p["money"] = int(p["money"]) - amount
	if receiver >= 0:
		players[receiver]["money"] = int(players[receiver]["money"]) + paid
	_log("%s %s $%d%s" % [p["name"], reason, amount, ("給 " + String(players[receiver]["name"])) if receiver >= 0 else ""])
	if int(p["money"]) < 0:
		_declare_bankrupt(payer)
	_refresh_hud()


func _gain(player_idx: int, amount: int, reason: String) -> void:
	if amount <= 0:
		return
	players[player_idx]["money"] = int(players[player_idx]["money"]) + amount
	_log("%s %s，獲得 $%d" % [players[player_idx]["name"], reason, amount])
	_refresh_hud()


func _declare_bankrupt(player_idx: int) -> void:
	var p: Dictionary = players[player_idx]
	if p["bankrupt"]:
		return
	p["bankrupt"] = true
	p["money"] = 0
	for i in tiles.size():
		if tiles[i]["owner"] == player_idx:
			tiles[i]["owner"] = -1
			tiles[i]["level"] = 0
			tiles[i]["damaged"] = false
			_refresh_tile_visual(i)
	_play_anim(player_idx, "ual_Defeat")
	_log("%s 破產出局，土地全部釋出！" % p["name"])
	_refresh_hud()


func _alive_count() -> int:
	var count := 0
	for p in players:
		if not p["bankrupt"]:
			count += 1
	return count


func _buy_cost(player_idx: int, tile_idx: int) -> int:
	var tile: Dictionary = tiles[tile_idx]
	var cost := float(tile["price"])
	if int(zone_boost.get(int(tile["zone"]), 0)) > 0:
		cost *= 1.4
	if String(players[player_idx]["prof"]) == "房仲":
		cost *= 0.9
	return int(cost)


func _upgrade_cost(player_idx: int, tile_idx: int) -> int:
	var cost := float(tiles[tile_idx]["price"]) / 2.0
	if String(players[player_idx]["prof"]) == "建築師":
		cost *= 0.8
	return int(cost)


func _acquire_cost(tile_idx: int) -> int:
	var tile: Dictionary = tiles[tile_idx]
	var mult := 1.3
	if int(tile["owner"]) >= 0 and String(players[int(tile["owner"])]["prof"]) == "律師":
		mult = 1.5  # 律師被動：收購價再 +20%（130% × 1.2 ≈ 150%，取整數倍率）
	return int(float(tile["price"]) * mult)


func _calc_toll(payer_idx: int, tile_idx: int) -> int:
	var tile: Dictionary = tiles[tile_idx]
	var owner: int = tile["owner"]
	var toll := float(tile["price"]) * (0.20 + 0.30 * float(tile["level"]))
	if owner >= 0:
		var owner_prof := String(players[owner]["prof"])
		if owner_prof == "畫家":
			toll *= 1.10
		if owner_prof == "室內設計師" and int(tile["level"]) >= 2:
			toll *= 1.15
	if int(tile["toll_boost"]) > 0:
		toll *= 1.50
	if int(zone_boost.get(int(tile["zone"]), 0)) > 0:
		toll *= 1.40
	if tile["damaged"]:
		toll *= 0.50
	var payer: Dictionary = players[payer_idx]
	if String(payer["prof"]) == "導遊":
		toll *= 0.90
	if String(payer["prof"]) == "醫生" and toll > float(payer["money"]) * 0.30:
		toll *= 0.80
	return int(toll)


# ---------------------------------------------------------------- 負面狀態（警察抵抗 / 消防員減免）

func _resisted(target_idx: int, what: String) -> bool:
	if String(players[target_idx]["prof"]) == "警察" and rng.randf() < 0.5:
		_log("%s 警察被動抵抗了%s！" % [players[target_idx]["name"], what])
		return true
	return false


func _apply_sealed(target_idx: int, turns: int) -> bool:
	if _resisted(target_idx, "封印"):
		return false
	if String(players[target_idx]["prof"]) == "消防員":
		turns -= 1
	if turns <= 0:
		_log("%s 消防員被動：封印持續 -1，直接免疫" % players[target_idx]["name"])
		return false
	players[target_idx]["sealed"] = maxi(int(players[target_idx]["sealed"]), turns)
	_log("%s 被封印：下 %d 回合不能使用主動技能" % [players[target_idx]["name"], turns])
	_refresh_hud()
	return true


func _apply_move_mod(target_idx: int, mod: int) -> bool:
	if _resisted(target_idx, "移動干擾"):
		return false
	if String(players[target_idx]["prof"]) == "消防員" and mod < 0:
		mod += 1
	if mod == 0:
		_log("%s 消防員被動：移動懲罰被抵銷" % players[target_idx]["name"])
		return false
	players[target_idx]["move_mod"] = int(players[target_idx]["move_mod"]) + mod
	_log("%s 下回合移動 %+d（最低擲 1 點）" % [players[target_idx]["name"], mod])
	_refresh_hud()
	return true


func _steal(from_idx: int, to_idx: int, amount: int, reason: String, blocked_by_parcel: bool = false) -> void:
	var from_p: Dictionary = players[from_idx]
	if blocked_by_parcel and int(from_p["parcel_turns"]) >= 0:
		from_p["parcel_turns"] = -1
		_log("%s 的包裹擋下了偷竊，包裹遺失但現金保住" % from_p["name"])
		_refresh_hud()
		return
	if _resisted(from_idx, "偷竊"):
		return
	var actual: int = mini(amount, maxi(int(from_p["money"]), 0))
	if actual <= 0:
		_log("%s 身上沒錢可偷" % from_p["name"])
		return
	_transfer(from_idx, to_idx, actual, reason)


# ---------------------------------------------------------------- 技能（24 位）
# 施放時機：自己回合擲骰前（玩家按技能鈕、AI 自動判斷）。需要目標的技能：
# 玩家跳選單選目標（可取消，取消不進冷卻），AI 自動選最有利目標並在 log 顯示。

func _acquirable_lands(player_idx: int) -> Array[int]:
	var result: Array[int] = []
	for i in tiles.size():
		var t: Dictionary = tiles[i]
		if t["type"] == "land" and int(t["owner"]) >= 0 and int(t["owner"]) != player_idx \
				and int(t["frozen"]) == 0 and int(t["no_buy"]) == 0:
			result.append(i)
	return result


func _richest_opponent(player_idx: int) -> int:
	var best := -1
	for i in players.size():
		if i != player_idx and not players[i]["bankrupt"]:
			if best < 0 or int(players[i]["money"]) > int(players[best]["money"]):
				best = i
	return best


func _can_use_skill(player_idx: int) -> bool:
	var p: Dictionary = players[player_idx]
	if p["bankrupt"] or int(p["cooldown"]) > 0 or int(p["sealed"]) > 0 or game_over:
		return false
	match String(p["prof"]):
		"房仲":
			for i in _acquirable_lands(player_idx):
				if int(p["money"]) >= _acquire_cost(i):
					return true
			return false
		"夜市攤主", "廚師":
			return _land_count(player_idx) > 0 and int(p["fee_buff"]) == 0
		"農夫", "室內設計師", "畫家":
			return _land_count(player_idx) > 0
		"建築師":
			for i in _own_lands(player_idx):
				if int(tiles[i]["level"]) < MAX_LEVEL and int(tiles[i]["frozen"]) == 0:
					return true
			return false
		"律師":
			for t in tiles:
				if t["type"] == "land" and int(t["owner"]) >= 0 and int(t["frozen"]) == 0:
					return true
			return false
		"攝影師", "警察", "魔術師", "駭客", "小偷":
			return _richest_opponent(player_idx) >= 0
		"醫生":
			return not p["doctor_shield"]
		"占卜師":
			return int(p["foresight"]) < 0
		"計程車司機":
			return int(p["taxi_move"]) == 0
		_:
			return true


func _ask_options(text: String, options: Array[String]) -> int:
	prompt_label.text = text
	for child in prompt_options.get_children():
		prompt_options.remove_child(child)
		child.queue_free()
	for i in options.size():
		var btn := Button.new()
		btn.text = options[i]
		btn.custom_minimum_size = Vector2((640.0 - 10.0 * float(options.size() - 1)) / float(options.size()), 52)
		btn.add_theme_font_size_override("font_size", 17 if options.size() > 4 else 19)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.pressed.connect(func() -> void: option_made.emit(i))
		prompt_options.add_child(btn)
	prompt_panel.visible = true
	var answer: int = await option_made
	prompt_panel.visible = false
	return answer


func _ask_human(text: String, yes_text := "確定", no_text := "跳過") -> bool:
	var idx := await _ask_options(text, [yes_text, no_text])
	return idx == 0


## 回傳目標玩家 index；玩家取消回傳 -2。AI 自動選最有錢對手。
func _pick_opponent(player_idx: int, title: String) -> int:
	var p: Dictionary = players[player_idx]
	if p["human"] and not test_mode:
		var options: Array[String] = []
		var ids: Array[int] = []
		for i in players.size():
			if i != player_idx and not players[i]["bankrupt"]:
				ids.append(i)
				options.append("%s\n$%d・在「%s」" % [players[i]["name"], players[i]["money"], tiles[int(players[i]["pos_idx"])]["name"]])
		options.append("取消")
		var idx := await _ask_options(title, options)
		if idx >= ids.size():
			return -2
		return ids[idx]
	return _richest_opponent(player_idx)


## 回傳目標土地 index；玩家取消回傳 -2。AI 用 ai_choice。
func _pick_land(player_idx: int, title: String, candidates: Array[int], ai_choice: int) -> int:
	var p: Dictionary = players[player_idx]
	if p["human"] and not test_mode:
		var shown := candidates.slice(0, 5)
		var options: Array[String] = []
		for i in shown:
			var t: Dictionary = tiles[i]
			var owner_text := "無主" if int(t["owner"]) < 0 else String(players[int(t["owner"])]["prof"])
			options.append("%s\n$%d・%s Lv%d" % [t["name"], t["price"], owner_text, t["level"]])
		options.append("取消")
		var idx := await _ask_options(title, options)
		if idx >= shown.size():
			return -2
		return shown[idx]
	return ai_choice


func use_skill(player_idx: int) -> bool:
	if not _can_use_skill(player_idx):
		return false
	var p: Dictionary = players[player_idx]
	var prof := String(p["prof"])
	var target_player := -1
	var target_tile := -1

	# --- 目標選擇（取消不進冷卻） ---
	match prof:
		"房仲":
			var cands := _acquirable_lands(player_idx)
			cands.sort_custom(func(a: int, b: int) -> bool: return _acquire_cost(a) < _acquire_cost(b))
			var affordable: Array[int] = []
			for i in cands:
				if int(p["money"]) >= _acquire_cost(i):
					affordable.append(i)
			target_tile = await _pick_land(player_idx, "強制競標：選一塊要收購的土地（市價 130%，律師的 150%）", affordable, affordable[0])
		"建築師":
			var cands: Array[int] = []
			for i in _own_lands(player_idx):
				if int(tiles[i]["level"]) < MAX_LEVEL and int(tiles[i]["frozen"]) == 0:
					cands.append(i)
			cands.sort_custom(func(a: int, b: int) -> bool: return int(tiles[a]["price"]) > int(tiles[b]["price"]))
			target_tile = await _pick_land(player_idx, "趕工施工：選一棟免費升級的建築", cands, cands[0])
		"室內設計師", "畫家":
			var cands := _own_lands(player_idx)
			cands.sort_custom(func(a: int, b: int) -> bool: return int(tiles[a]["price"]) > int(tiles[b]["price"]))
			target_tile = await _pick_land(player_idx, "%s：選一塊自己的土地（3 回合過路費 +50%%）" % p["skill"], cands, cands[0])
		"律師":
			var cands: Array[int] = []
			for i in tiles.size():
				if tiles[i]["type"] == "land" and int(tiles[i]["owner"]) >= 0 and int(tiles[i]["owner"]) != player_idx and int(tiles[i]["frozen"]) == 0:
					cands.append(i)
			if cands.is_empty():
				cands = _own_lands(player_idx)
			cands.sort_custom(func(a: int, b: int) -> bool: return int(tiles[a]["price"]) > int(tiles[b]["price"]))
			target_tile = await _pick_land(player_idx, "訴訟凍結：選一塊土地凍結 3 回合（不可收購/升級）", cands, cands[0])
		"攝影師":
			target_player = await _pick_opponent(player_idx, "閃光燈：選一名對手，下回合移動 -2")
		"警察":
			target_player = await _pick_opponent(player_idx, "臨檢：選一名對手，下回合不能用主動技能")
		"魔術師":
			target_player = await _pick_opponent(player_idx, "移形換位：選一名對手交換位置")
		"駭客":
			target_player = await _pick_opponent(player_idx, "系統干擾：選一名對手，技能冷卻 +2 回合")
		"小偷":
			target_player = await _pick_opponent(player_idx, "妙手空空：選一名對手偷 $400")
		"計程車司機":
			if p["human"] and not test_mode:
				var idx := await _ask_options("短程接送：本回合指定前進幾格？", ["前進 1 格", "前進 2 格", "前進 3 格", "取消"])
				if idx >= 3:
					return false
				p["taxi_move"] = idx + 1
			else:
				p["taxi_move"] = _ai_taxi_move(player_idx)
	if target_player == -2 or target_tile == -2:
		_log("%s 取消施放 %s" % [p["name"], p["skill"]])
		return false

	# --- 正式施放 ---
	var cd := int(p["skill_cd"])
	if prof == "駭客":
		cd = maxi(3, cd - 1)
	p["cooldown"] = cd
	stats["skills"] += 1
	_log("%s 施放技能：%s！" % [p["name"], p["skill"]])
	# Richman v2：播專業片段 ual_Special，cast_marker 時結算效果；AI 加速、測試跳過
	var rig = p.get("rig")
	if rig != null:
		var opts := {"speed": 1.0 if p["human"] else 1.55, "skip": test_mode}
		if target_player >= 0:
			opts["target_pos"] = (players[target_player]["node"] as Node3D).global_position
		elif target_tile >= 0:
			opts["target_pos"] = tile_position(target_tile)
		await rig.play_special(opts)

	match prof:
		"房仲":
			var tile: Dictionary = tiles[target_tile]
			var cost := _acquire_cost(target_tile)
			var old_owner: int = tile["owner"]
			_transfer(player_idx, old_owner, cost, "強制競標收購「%s」支付" % tile["name"])
			if not p["bankrupt"]:
				tile["owner"] = player_idx
				_refresh_tile_visual(target_tile)
				_log("「%s」改歸 %s 所有（建築等級保留 Lv%d）" % [tile["name"], p["name"], tile["level"]])
		"銀行家":
			p["loan_turns"] = 3
			p["loan_amount"] = 1840
			_gain(player_idx, 1600, "緊急貸款入帳（3 回合後償還 $1,840）")
		"夜市攤主":
			p["fee_buff"] = 3
			p["fee_amount"] = 200
			_log("開張大吉生效：3 回合內對手停在夜市攤主土地額外付 $200 消費")
		"投資客":
			var zone := _best_zone(player_idx)
			zone_boost[zone] = 3
			_log("炒作地段生效：該區域 3 回合地價與過路費 +40%（投資客自己也受影響）")
		"建築師":
			tiles[target_tile]["level"] = int(tiles[target_tile]["level"]) + 1
			stats["upgrades"] += 1
			_refresh_tile_visual(target_tile)
			_log("「%s」趕工完成，免費升級為 Lv%d" % [tiles[target_tile]["name"], tiles[target_tile]["level"]])
		"水電師傅":
			var damaged_tile := -1
			for i in _own_lands(player_idx):
				if tiles[i]["damaged"]:
					damaged_tile = i
					break
			if damaged_tile >= 0:
				tiles[damaged_tile]["damaged"] = false
				_refresh_tile_visual(damaged_tile)
				_log("「%s」修復完成，恢復正常收費" % tiles[damaged_tile]["name"])
			else:
				_gain(player_idx, 300, "緊急維修接案（無受損建築，改賺維修費）")
		"農夫":
			var low := 0
			for i in _own_lands(player_idx):
				if int(tiles[i]["level"]) <= 1:
					low += 1
			_gain(player_idx, mini(900, low * 150), "豐收（低等級土地 %d 塊）" % low)
		"室內設計師":
			tiles[target_tile]["toll_boost"] = 3
			_log("翻新開幕：「%s」3 回合過路費 +50%%" % tiles[target_tile]["name"])
		"飛行員":
			var destination := 10
			var best_dist := 999
			for a in [10, 26]:
				var d := _graph_distance(int(p["pos_idx"]), a)
				if d < best_dist:
					best_dist = d
					destination = a
			p["pos_idx"] = destination
			_snap_player(player_idx)
			_gain(player_idx, 500, "直飛抵達「%s」領取機場獎勵（含飛行員被動）" % tiles[destination]["name"])
		"計程車司機":
			_log("%s 本回合指定前進 %d 格（不擲骰）" % [p["name"], p["taxi_move"]])
		"郵差":
			if int(p["parcel_turns"]) >= 0:
				p["parcel_turns"] = -1
				_gain(player_idx, 500, "包裹提前送達結算")
			else:
				p["parcel_turns"] = 2
				_log("%s 寄出包裹：2 回合後領 $400，期間可擋下一次偷竊" % p["name"])
		"導遊":
			var destination := _nearest_special(int(p["pos_idx"]))
			p["pos_idx"] = destination
			_snap_player(player_idx)
			_log("%s 走熱門路線抵達「%s」" % [p["name"], tiles[destination]["name"]])
			await _resolve_landing(player_idx)
		"廚師":
			p["fee_buff"] = 3
			p["fee_amount"] = 300
			_log("主廚宴席生效：3 回合內對手停在廚師土地額外付 $300 餐費")
		"街頭音樂家":
			var my_zone := int(tiles[int(p["pos_idx"])]["zone"])
			var in_zone: Array[int] = []
			for i in players.size():
				if i != player_idx and not players[i]["bankrupt"] and my_zone >= 0 \
						and int(tiles[int(players[i]["pos_idx"])]["zone"]) == my_zone:
					in_zone.append(i)
			if not in_zone.is_empty():
				for i in in_zone:
					_transfer(i, player_idx, 200, "付街頭演出打賞")
			else:
				for i in players.size():
					if i != player_idx and not players[i]["bankrupt"]:
						_transfer(i, player_idx, 100, "付街頭演出打賞（無同區對手，全場減半）")
			p["move_mod"] = int(p["move_mod"]) - 1
			_log("演出太投入，%s 下回合移動 -1" % p["name"])
		"攝影師":
			_apply_move_mod(target_player, -2)
		"畫家":
			tiles[target_tile]["toll_boost"] = 3
			tiles[target_tile]["no_buy"] = 3
			_log("壁畫熱點：「%s」3 回合過路費 +50%% 且不可被收購" % tiles[target_tile]["name"])
		"消防員":
			var cleared: Array[String] = []
			if int(p["sealed"]) > 0:
				p["sealed"] = 0
				cleared.append("封印")
			if int(p["move_mod"]) < 0:
				p["move_mod"] = 0
				cleared.append("移動懲罰")
			if int(p["jail"]) > 0:
				p["jail"] = 0
				cleared.append("拘留")
			for i in _own_lands(player_idx):
				if tiles[i]["damaged"]:
					tiles[i]["damaged"] = false
					_refresh_tile_visual(i)
					cleared.append("「%s」受損" % tiles[i]["name"])
				if int(tiles[i]["frozen"]) > 0:
					tiles[i]["frozen"] = 0
					_refresh_tile_visual(i)
					cleared.append("「%s」凍結" % tiles[i]["name"])
			if cleared.is_empty():
				_gain(player_idx, 200, "滅火救援待命津貼（目前無負面狀態可解除）")
			else:
				_log("滅火救援解除：%s" % "、".join(cleared))
		"醫生":
			p["doctor_shield"] = true
			_log("%s 備妥緊急救治：下一次足以破產的付款只付到剩 $500" % p["name"])
		"警察":
			_apply_sealed(target_player, 1)
		"律師":
			tiles[target_tile]["frozen"] = 3
			_refresh_tile_visual(target_tile)
			_log("訴訟凍結：「%s」3 回合不可被收購或升級" % tiles[target_tile]["name"])
		"魔術師":
			var tmp: int = p["pos_idx"]
			p["pos_idx"] = players[target_player]["pos_idx"]
			players[target_player]["pos_idx"] = tmp
			_snap_player(player_idx)
			_snap_player(target_player)
			_log("%s 與 %s 交換位置（現在在「%s」）" % [p["name"], players[target_player]["name"], tiles[int(p["pos_idx"])]["name"]])
		"占卜師":
			p["foresight"] = rng.randi_range(1, 6)
			_log("%s 預知下一次骰子是 %d 點，擲骰前可決定是否重擲" % [p["name"], p["foresight"]])
		"駭客":
			if _resisted(target_player, "系統干擾"):
				pass
			else:
				players[target_player]["cooldown"] = int(players[target_player]["cooldown"]) + 2
				_log("%s 技能冷卻 +2 回合（現在冷卻 %d）" % [players[target_player]["name"], players[target_player]["cooldown"]])
		"小偷":
			var amount := 400
			for i in players.size():
				if i != player_idx and not players[i]["bankrupt"] and String(players[i]["prof"]) == "警察":
					amount = 200
					_log("場上有警察坐鎮，小偷下手金額減半")
					break
			_steal(target_player, player_idx, amount, "被妙手空空偷走", true)
	_refresh_hud()
	return true


func _best_zone(player_idx: int) -> int:
	var counts: Dictionary = {}
	for i in _own_lands(player_idx):
		var z := int(tiles[i]["zone"])
		counts[z] = int(counts.get(z, 0)) + 1
	var best_zone := int(tiles[int(players[player_idx]["pos_idx"])]["zone"])
	var best_count := 0
	for z in counts:
		if int(counts[z]) > best_count:
			best_count = int(counts[z])
			best_zone = int(z)
	if best_zone < 0:
		best_zone = 0
	return best_zone


func _nearest_special(from_idx: int) -> int:
	var best := 16
	var best_dist := 999
	for i in TILE_COUNT:
		if tiles[i]["type"] in ["airport", "rest", "start"] and i != from_idx:
			var d := _graph_distance(from_idx, i)
			if d < best_dist:
				best_dist = d
				best = i
	return best


func _ai_taxi_move(player_idx: int) -> int:
	var best_steps := 2
	var best_score := -1.0e9
	for steps in [1, 2, 3]:
		var score := _route_score(player_idx, int(players[player_idx]["pos_idx"]), steps)
		if score > best_score:
			best_score = score
			best_steps = steps
	return best_steps


func _ai_maybe_use_skill(player_idx: int) -> void:
	if not _can_use_skill(player_idx):
		return
	var p: Dictionary = players[player_idx]
	var use := false
	match String(p["prof"]):
		"房仲":
			use = int(p["money"]) > 3500
		"銀行家":
			use = int(p["money"]) < 3000 and int(p["loan_turns"]) == 0
		"夜市攤主", "廚師", "畫家", "占卜師", "郵差":
			use = true
		"投資客":
			use = _land_count(player_idx) >= 2
		"建築師", "室內設計師":
			use = true
		"水電師傅":
			use = int(p["money"]) < 4000
			for i in _own_lands(player_idx):
				if tiles[i]["damaged"]:
					use = true
		"農夫":
			var low := 0
			for i in _own_lands(player_idx):
				if int(tiles[i]["level"]) <= 1:
					low += 1
			use = low >= 2
		"飛行員":
			use = rng.randf() < 0.40
		"計程車司機", "導遊":
			use = rng.randf() < 0.50
		"街頭音樂家", "攝影師", "警察":
			use = rng.randf() < 0.60
		"消防員":
			use = int(p["move_mod"]) < 0 or int(p["jail"]) > 0
			for i in _own_lands(player_idx):
				if tiles[i]["damaged"] or int(tiles[i]["frozen"]) > 0:
					use = true
		"醫生":
			use = int(p["money"]) < 3500
		"律師":
			use = rng.randf() < 0.60
		"魔術師":
			use = round_num >= 2 and rng.randf() < 0.50
		"駭客":
			var target := _richest_opponent(player_idx)
			use = target >= 0 and int(players[target]["cooldown"]) == 0
		"小偷":
			var target := _richest_opponent(player_idx)
			use = target >= 0 and int(players[target]["money"]) > 1000
	if use:
		await use_skill(player_idx)


# ---------------------------------------------------------------- 回合流程

func _begin_human_turn() -> void:
	current = 0
	_refresh_hud()
	roll_button.disabled = false
	skill_button.disabled = not _can_use_skill(0)
	dice_label.text = "輪到你了：可先放技能，再擲骰子"
	if players[0]["bankrupt"]:
		roll_button.disabled = true
		skill_button.disabled = true
		_advance_turns.call_deferred()


func _on_skill_pressed() -> void:
	if busy or game_over or current != 0:
		return
	busy = true
	skill_button.disabled = true
	roll_button.disabled = true
	var ok := await use_skill(0)
	busy = false
	roll_button.disabled = false
	skill_button.disabled = not _can_use_skill(0)
	if not ok:
		_log("目前無法施放 %s：%s（冷卻中／被封印／條件不足，見技能說明）" % [players[0]["skill"], players[0]["skill_desc"]])


func _on_roll_pressed() -> void:
	if busy or game_over:
		return
	roll_button.disabled = true
	skill_button.disabled = true
	_run_round_from_human.call_deferred()


func _tick_round_timers() -> void:
	for i in tiles.size():
		var changed := false
		for key in ["frozen", "no_buy", "toll_boost"]:
			if int(tiles[i][key]) > 0:
				tiles[i][key] = int(tiles[i][key]) - 1
				changed = true
		if changed:
			_refresh_tile_visual(i)
	for z in zone_boost.keys():
		zone_boost[z] = int(zone_boost[z]) - 1
		if int(zone_boost[z]) <= 0:
			zone_boost.erase(z)


func _run_round_from_human() -> void:
	busy = true
	await _take_turn(0)
	for i in range(1, players.size()):
		if game_over:
			break
		await _take_turn(i)
	busy = false
	if game_over:
		return
	round_num += 1
	_tick_round_timers()
	if round_num > MAX_ROUNDS:
		_finish_game("回合上限到達，依總資產結算")
		return
	_begin_human_turn()


func _advance_turns() -> void:
	busy = true
	while not game_over and round_num <= MAX_ROUNDS:
		for i in range(1, players.size()):
			if game_over:
				break
			await _take_turn(i)
		round_num += 1
		_tick_round_timers()
	busy = false
	if not game_over:
		_finish_game("回合上限到達，依總資產結算")


func _take_turn(player_idx: int) -> void:
	if game_over:
		return
	current = player_idx
	var p: Dictionary = players[player_idx]
	_refresh_hud()
	if p["bankrupt"]:
		return
	stats["turns"] += 1
	p["passed_fee_done"] = false
	p["steal_done"] = false
	if int(p["cooldown"]) > 0:
		p["cooldown"] = int(p["cooldown"]) - 1
	if int(p["fee_buff"]) > 0:
		p["fee_buff"] = int(p["fee_buff"]) - 1
	if int(p["loan_turns"]) > 0:
		p["loan_turns"] = int(p["loan_turns"]) - 1
		if int(p["loan_turns"]) == 0:
			_transfer(player_idx, -1, int(p["loan_amount"]), "償還緊急貸款")
			p["loan_amount"] = 0
			if p["bankrupt"]:
				return
	if int(p["parcel_turns"]) > 0:
		p["parcel_turns"] = int(p["parcel_turns"]) - 1
		if int(p["parcel_turns"]) == 0:
			p["parcel_turns"] = -1
			_gain(player_idx, 400, "包裹送達領取貨款")
	if int(p["jail"]) > 0:
		p["jail"] = int(p["jail"]) - 1
		_log("%s 在拘留所，跳過這一回合" % p["name"])
		if int(p["sealed"]) > 0:
			p["sealed"] = int(p["sealed"]) - 1
		await _wait(0.7)
		_refresh_hud()
		return
	if not p["human"] or test_mode:
		await _ai_maybe_use_skill(player_idx)
		await _wait(0.5)
		if p["bankrupt"]:
			return
	# 決定步數：計程車指定 > 占卜預知 > 一般擲骰，再套移動修正
	var steps := 0
	var rolled := -1
	if int(p["taxi_move"]) > 0:
		steps = int(p["taxi_move"])
		p["taxi_move"] = 0
		dice_label.text = "%s 短程接送前進 %d 格" % [p["name"], steps]
	elif int(p["foresight"]) > 0:
		var seen: int = p["foresight"]
		p["foresight"] = -1
		var keep := seen >= 4
		if p["human"] and not test_mode:
			keep = await _ask_human("預知未來：你下一次骰子是 %d 點。要保留這個結果嗎？" % seen, "保留 %d 點" % seen, "重擲")
		if keep:
			rolled = seen
			_log("%s 保留預知的 %d 點" % [p["name"], seen])
		else:
			rolled = rng.randi_range(1, 6)
			_log("%s 放棄預知的 %d 點，重擲出 %d 點" % [p["name"], seen, rolled])
		steps = rolled
	else:
		rolled = rng.randi_range(1, 6)
		steps = rolled
	if rolled > 0:
		dice_label.text = "%s 擲出 %d 點" % [p["name"], rolled]
		_log("%s 擲出 %d 點" % [p["name"], rolled])
		if String(p["prof"]) == "計程車司機" and rolled <= 3:
			_gain(player_idx, 120, "短程車資（計程車司機被動）")
	if int(p["move_mod"]) != 0:
		steps = maxi(1, steps + int(p["move_mod"]))
		_log("%s 移動修正 %+d，本回合前進 %d 格" % [p["name"], p["move_mod"], steps])
		p["move_mod"] = 0
	if rolled > 0 and not test_mode:
		var dice_rig = p.get("rig")
		if dice_rig != null:
			await dice_rig.play_dice_throw(1.35 if p["human"] else 1.8)
	await _move_steps(player_idx, steps)
	if not p["bankrupt"]:
		await _resolve_landing(player_idx)
	if int(p["sealed"]) > 0:
		p["sealed"] = int(p["sealed"]) - 1
	_refresh_hud()
	await _wait(0.5)
	if _alive_count() <= 1:
		_finish_game("只剩一位玩家未破產")


func _landing_score(player_idx: int, tile_idx: int) -> float:
	var tile: Dictionary = tiles[tile_idx]
	match String(tile["type"]):
		"land":
			var owner: int = tile["owner"]
			if owner < 0:
				return float(tile["price"]) * 0.08 if int(players[player_idx]["money"]) >= _buy_cost(player_idx, tile_idx) else -50.0
			if owner == player_idx:
				return 120.0
			return -float(_calc_toll(player_idx, tile_idx))
		"airport", "rest", "start":
			return 220.0
		"tax":
			return -float(tile["price"])
		"jail":
			return -320.0
		_:
			return 0.0


func _route_score(player_idx: int, node: int, remaining: int) -> float:
	if remaining <= 0:
		return _landing_score(player_idx, node)
	var best := -1.0e9
	for next_node in NEXT_EDGES[node]:
		best = maxf(best, _route_score(player_idx, int(next_node), remaining - 1))
	return best


func _choose_next(player_idx: int, options: Array, remaining: int) -> int:
	var p: Dictionary = players[player_idx]
	var from_idx: int = p["pos_idx"]
	if p["human"] and not test_mode:
		var names: Array = ROUTE_NAMES.get(from_idx, ["路線 A", "路線 B"])
		var go_branch: bool = await _ask_human(
			"在「%s」遇到分岔，還剩 %d 步。兩條路最後都會匯回主環，不會是死路。\n\n確定：%s\n跳過：%s" % [tiles[from_idx]["name"], remaining, names[1], names[0]],
			String(names[1]), String(names[0]))
		return int(options[1] if go_branch else options[0])
	var best_idx := int(options[0])
	var best_score := -1.0e9
	for option in options:
		var score := _route_score(player_idx, int(option), remaining - 1) + rng.randf_range(0.0, 60.0)
		if score > best_score:
			best_score = score
			best_idx = int(option)
	_log("%s 在「%s」選擇往「%s」走" % [p["name"], tiles[from_idx]["name"], tiles[best_idx]["name"]])
	return best_idx


func _on_pass_start(player_idx: int) -> void:
	var p: Dictionary = players[player_idx]
	_gain(player_idx, START_BONUS, "經過起點")
	match String(p["prof"]):
		"銀行家":
			_gain(player_idx, mini(500, int(float(p["money"]) * 0.05)), "存款利息（銀行家被動）")
		"投資客":
			_gain(player_idx, mini(400, _land_count(player_idx) * 40), "土地增值分紅（投資客被動）")
		"農夫":
			var low := 0
			for i in _own_lands(player_idx):
				if int(tiles[i]["level"]) <= 1:
					low += 1
			_gain(player_idx, mini(480, low * 80), "農產收入（農夫被動，低等級土地 %d 塊）" % low)
		"郵差":
			_gain(player_idx, 150, "投遞獎勵（郵差被動）")


func _move_steps(player_idx: int, steps: int) -> void:
	var p: Dictionary = players[player_idx]
	_play_anim(player_idx, "ual_Walk")
	for step in steps:
		var options: Array = NEXT_EDGES[int(p["pos_idx"])]
		var next_idx := int(options[0])
		if options.size() > 1:
			next_idx = await _choose_next(player_idx, options, steps - step)
		p["pos_idx"] = next_idx
		if next_idx == 0:
			_on_pass_start(player_idx)
		# 經過型被動：街頭音樂家演出費 / 小偷順手牽羊（各每回合一次）
		if String(p["prof"]) == "街頭音樂家" and not p["passed_fee_done"]:
			var owner: int = tiles[next_idx]["owner"]
			if tiles[next_idx]["type"] == "land" and owner >= 0 and owner != player_idx:
				p["passed_fee_done"] = true
				_gain(player_idx, 60, "經過對手土地的演出費（街頭音樂家被動）")
		if String(p["prof"]) == "小偷" and not p["steal_done"]:
			for i in players.size():
				if i != player_idx and not players[i]["bankrupt"] and int(players[i]["pos_idx"]) == next_idx:
					p["steal_done"] = true
					_steal(i, player_idx, 80, "被小偷經過時順手牽羊")
					break
		var target: Vector3 = tile_position(next_idx) + p["offset"] + Vector3(0, 0.33, 0)
		var face_dir: Vector3 = target - (p["node"] as Node3D).position
		if face_dir.length() > 0.05:
			(p["node"] as Node3D).rotation.y = atan2(face_dir.x, face_dir.z)
		if test_mode:
			(p["node"] as Node3D).position = target
		else:
			var node := p["node"] as Node3D
			var start := node.position
			var tween := create_tween()
			tween.tween_method(func(t: float) -> void: node.position = start.lerp(target, t) + Vector3(0, sin(t * PI) * 0.06, 0), 0.0, 1.0, 0.42)
			await tween.finished
	_play_anim(player_idx, "ual_Idle")
	_log("%s 停在「%s」" % [p["name"], tiles[int(p["pos_idx"])]["name"]])


func _special_tile_passives(player_idx: int) -> void:
	var p: Dictionary = players[player_idx]
	match String(p["prof"]):
		"導遊":
			_gain(player_idx, 250, "帶團收入（導遊被動）")
		"攝影師":
			_gain(player_idx, 200, "景點打卡（攝影師被動）")
		"郵差":
			_gain(player_idx, 100, "投遞獎勵（郵差被動）")
		"夜市攤主":
			_gain(player_idx, 150, "營業收入（夜市攤主被動）")


func _resolve_landing(player_idx: int) -> void:
	var p: Dictionary = players[player_idx]
	var tile_idx: int = p["pos_idx"]
	var tile: Dictionary = tiles[tile_idx]
	match String(tile["type"]):
		"start":
			_gain(player_idx, 300, "剛好停在起點，額外獎勵")
			_special_tile_passives(player_idx)
		"airport":
			var bonus := 500 if String(p["prof"]) == "飛行員" else 200
			_gain(player_idx, bonus, "停在「%s」領取機場獎勵" % tile["name"])
			_special_tile_passives(player_idx)
		"rest":
			_gain(player_idx, 100, "在休息站補給")
			_special_tile_passives(player_idx)
		"jail":
			if String(p["prof"]) == "消防員":
				_log("%s 消防員被動：拘留時間 -1，直接脫困" % p["name"])
			else:
				p["jail"] = 1
				_log("%s 被送進拘留所，下回合跳過" % p["name"])
		"tax":
			_transfer(player_idx, -1, int(tile["price"]), "繳納稅金")
		"event":
			stats["events"] += 1
			var ev: Array = EVENTS[rng.randi_range(0, EVENTS.size() - 1)]
			if int(ev[1]) < 0 and String(p["prof"]) == "占卜師" and int(p["reroll_round"]) != round_num:
				p["reroll_round"] = round_num
				_log("%s 占卜師被動：預見負面事件「%s」，重抽一次" % [p["name"], ev[0]])
				ev = EVENTS[rng.randi_range(0, EVENTS.size() - 1)]
			var amount := int(ev[1])
			if amount == -9999:
				_resolve_damage_event(player_idx, String(ev[0]))
			else:
				if String(p["prof"]) == "魔術師":
					amount = int(float(amount) * 1.5) if amount > 0 else amount / 2
				if amount >= 0:
					_gain(player_idx, amount, "事件「%s」" % ev[0])
				else:
					_transfer(player_idx, -1, -amount, "事件「%s」支付" % ev[0])
		"land":
			await _resolve_land(player_idx, tile_idx)


func _resolve_damage_event(player_idx: int, event_name: String) -> void:
	var p: Dictionary = players[player_idx]
	var lands := _own_lands(player_idx)
	if lands.is_empty():
		_transfer(player_idx, -1, 200, "事件「%s」支付維修費" % event_name)
		return
	lands.sort_custom(func(a: int, b: int) -> bool: return int(tiles[a]["level"]) > int(tiles[b]["level"]))
	var target := lands[0]
	if String(p["prof"]) == "水電師傅":
		_transfer(player_idx, -1, 150, "事件「%s」自己修好（水電師傅被動，建築不降級）" % event_name)
	else:
		tiles[target]["level"] = maxi(0, int(tiles[target]["level"]) - 1)
		tiles[target]["damaged"] = true
		_refresh_tile_visual(target)
		_log("事件「%s」：「%s」降為 Lv%d 且受損（過路費減半，直到水電師傅/消防員修復）" % [event_name, tiles[target]["name"], tiles[target]["level"]])


func _resolve_land(player_idx: int, tile_idx: int) -> void:
	var p: Dictionary = players[player_idx]
	var tile: Dictionary = tiles[tile_idx]
	var owner: int = tile["owner"]
	var price: int = tile["price"]
	if owner < 0:
		if int(tile["frozen"]) > 0:
			_log("「%s」訴訟凍結中，暫時不能購買" % tile["name"])
			return
		var cost := _buy_cost(player_idx, tile_idx)
		if int(p["money"]) < cost:
			_log("%s 現金不足，買不起「%s」（$%d）" % [p["name"], tile["name"], cost])
			return
		var buy := false
		if p["human"] and not test_mode:
			var note := "（含房仲被動 -10%）" if String(p["prof"]) == "房仲" else ""
			buy = await _ask_human("「%s」無人擁有，售價 $%d%s（你持有 $%d）。要買下嗎？" % [tile["name"], cost, note, p["money"]])
		else:
			buy = int(p["money"]) - cost >= 1200 or rng.randf() < 0.35
		if buy:
			_transfer(player_idx, -1, cost, "買下「%s」支付" % tile["name"])
			if not p["bankrupt"]:
				tile["owner"] = player_idx
				tile["level"] = 0
				tile["damaged"] = false
				stats["buys"] += 1
				_refresh_tile_visual(tile_idx)
				_log("「%s」歸 %s 所有" % [tile["name"], p["name"]])
		else:
			_log("%s 跳過購買「%s」" % [p["name"], tile["name"]])
	elif owner == player_idx:
		if String(p["prof"]) == "廚師":
			_gain(player_idx, 200, "停在自己土地的餐廳收入（廚師被動）")
		if String(p["prof"]) == "夜市攤主":
			_gain(player_idx, 150, "停在自己土地的營業收入（夜市攤主被動）")
		var level: int = tile["level"]
		var upgrade_cost := _upgrade_cost(player_idx, tile_idx)
		if int(tile["frozen"]) > 0:
			_log("「%s」訴訟凍結中，不能升級" % tile["name"])
		elif level < MAX_LEVEL and int(p["money"]) >= upgrade_cost:
			var upgrade := false
			if p["human"] and not test_mode:
				var note := "（含建築師被動 -20%）" if String(p["prof"]) == "建築師" else ""
				upgrade = await _ask_human("「%s」是你的土地（Lv%d），花 $%d%s 升級到 Lv%d 嗎？" % [tile["name"], level, upgrade_cost, note, level + 1])
			else:
				upgrade = int(p["money"]) - upgrade_cost >= 1500
			if upgrade:
				_transfer(player_idx, -1, upgrade_cost, "升級「%s」支付" % tile["name"])
				if not p["bankrupt"]:
					tile["level"] = level + 1
					stats["upgrades"] += 1
					_refresh_tile_visual(tile_idx)
					_log("「%s」升級為 Lv%d" % [tile["name"], tile["level"]])
	else:
		var toll := _calc_toll(player_idx, tile_idx)
		stats["tolls"] += 1
		_transfer(player_idx, owner, toll, "付過路費（「%s」Lv%d）" % [tile["name"], tile["level"]])
		if not p["bankrupt"] and int(players[owner]["fee_buff"]) > 0:
			_transfer(player_idx, owner, int(players[owner]["fee_amount"]), "付額外消費（%s）" % players[owner]["skill"])


func _finish_game(reason: String) -> void:
	if game_over:
		return
	game_over = true
	var winner := -1
	var best := -1
	for i in players.size():
		if not players[i]["bankrupt"] and _net_worth(i) > best:
			best = _net_worth(i)
			winner = i
	if winner >= 0:
		_play_anim(winner, "ual_Victory")
		for i in players.size():
			if i != winner and not players[i]["bankrupt"]:
				_play_anim(i, "ual_Defeat")
		_log("遊戲結束（%s）：%s 獲勝！總資產 $%d" % [reason, players[winner]["name"], best])
		dice_label.text = "%s 獲勝！總資產 $%d（按右上「重新選角」再來一局）" % [players[winner]["name"], best]
	roll_button.disabled = true
	skill_button.disabled = true
	_refresh_hud()


# ---------------------------------------------------------------- 自動測試 / 截圖

func _run_board_test() -> void:
	var map_ok := _validate_map()
	# 1) 24 位技能輪替施放：每組 4 位上場，給足現金與土地、預置負面狀態
	var fixture_lands: Array[int] = [1, 2, 4, 6, 7, 9, 11, 12]
	var cast_ok := 0
	var negative_ok := false
	for g in 6:
		var ids: Array = [g * 4, g * 4 + 1, g * 4 + 2, g * 4 + 3]
		_setup_players(ids)
		for i in players.size():
			players[i]["money"] = 20000
			for k in 2:
				var t := fixture_lands[i * 2 + k]
				tiles[t]["owner"] = i
				tiles[t]["level"] = 1
				_refresh_tile_visual(t)
		# 預置：水電師傅的建築受損、消防員身上有移動懲罰+土地凍結
		for i in players.size():
			if String(players[i]["prof"]) == "水電師傅":
				tiles[fixture_lands[i * 2]]["damaged"] = true
				_refresh_tile_visual(fixture_lands[i * 2])
			if String(players[i]["prof"]) == "消防員":
				players[i]["move_mod"] = -2
				tiles[fixture_lands[i * 2]]["frozen"] = 2
				_refresh_tile_visual(fixture_lands[i * 2])
		for i in players.size():
			players[i]["cooldown"] = 0  # 隔離駭客/封印對後續施放的干擾，逐一驗證
			players[i]["sealed"] = 0
			var ok := await use_skill(i)
			print("SKILL_CAST_%s %02d %s（%s）" % ["OK" if ok else "FAIL", int(players[i]["prof_id"]) + 1, players[i]["prof"], players[i]["skill"]])
			if ok:
				cast_ok += 1
			for p in players:
				if int(p["move_mod"]) < 0 or int(p["sealed"]) > 0 or int(p["cooldown"]) >= 2:
					negative_ok = true
	print("SKILL_TEST_%s cast=%d/24 negative_effects=%s" % ["OK" if cast_ok == 24 else "FAIL", cast_ok, str(negative_ok)])
	# 2) 全自動完整一局（預設陣容，30 回合）
	_setup_players(DEFAULT_PROFS)
	var fixture := {1: 1, 9: 2, 17: 3}
	for tile_idx in fixture:
		tiles[tile_idx]["owner"] = fixture[tile_idx]
		_refresh_tile_visual(tile_idx)
	print("[棋盤測試] 開始：4 位玩家全自動，模擬 %d 回合" % MAX_ROUNDS)
	while round_num <= MAX_ROUNDS and not game_over:
		for i in players.size():
			if game_over:
				break
			await _take_turn(i)
		round_num += 1
		_tick_round_timers()
	if not game_over:
		_finish_game("測試結算")
	var summary: Array[String] = []
	for i in players.size():
		summary.append("%s 現金$%d 土地%d 總資產$%d%s" % [players[i]["name"], players[i]["money"], _land_count(i), _net_worth(i), "（破產）" if players[i]["bankrupt"] else ""])
	print("[棋盤測試] 回合數=%d 總行動=%d 買地=%d 升級=%d 過路費次數=%d 事件=%d 技能施放=%d" % [round_num - 1, stats["turns"], stats["buys"], stats["upgrades"], stats["tolls"], stats["events"], stats["skills"]])
	print("[棋盤測試] ", "；".join(summary))
	# 3) 額外兩局不同職業組合，驗證 AI 施放與特殊回合流程不報錯
	var extra_ok := true
	for combo in [[9, 21, 23, 18], [1, 3, 13, 16]]:
		_setup_players(combo)
		while round_num <= MAX_ROUNDS and not game_over:
			for i in players.size():
				if game_over:
					break
				await _take_turn(i)
			round_num += 1
			_tick_round_timers()
		if not game_over:
			_finish_game("測試結算")
		print("EXTRA_GAME_OK combo=%s turns=%d skills=%d tolls=%d" % [str(combo), stats["turns"], stats["skills"], stats["tolls"]])
		extra_ok = extra_ok and int(stats["turns"]) >= 60
	var ok := map_ok and cast_ok == 24 and negative_ok and extra_ok and int(stats["turns"]) >= 80 \
		and int(stats["skills"]) >= 3 and int(stats["buys"]) >= 1 and int(stats["tolls"]) >= 1
	print("BOARD_TEST_OK" if ok else "BOARD_TEST_FAIL")
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(0 if ok else 1)


func _capture_board() -> void:
	# 擺一個進行中的局面截圖：各有土地/建築、玩家分散站位、log 有內容
	var owners := {1: [0, 1], 2: [0, 2], 9: [1, 1], 12: [2, 2], 13: [2, 1], 17: [3, 1], 27: [0, 0], 23: [1, 0]}
	for tile_idx in owners:
		tiles[tile_idx]["owner"] = owners[tile_idx][0]
		tiles[tile_idx]["level"] = owners[tile_idx][1]
		_refresh_tile_visual(tile_idx)
	var positions := [4, 10, 16, 24]
	var moneys := [6230, 5410, 7180, 4890]
	for i in players.size():
		players[i]["pos_idx"] = positions[i]
		players[i]["money"] = moneys[i]
		_snap_player(i)
	round_num = 7
	current = 0
	_log("魔術師 AI 擲出 4 點，停在「開羅尼羅河畔」")
	_log("廚師 AI 施放技能：主廚宴席！3 回合內對手停在其土地額外付 $300")
	_log("「雪梨港灣」歸 房仲（你） 所有")
	_log("輪到你了：可先放技能，再擲骰子")
	dice_label.text = "輪到你了：可先放技能，再擲骰子"
	roll_button.disabled = false
	skill_button.disabled = false
	_refresh_hud()
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://preview_board_v2.png")
	var err := image.save_png(path)
	print("BOARD_CAPTURE=", err, " ", path)
	get_tree().quit(0 if err == OK else 1)
