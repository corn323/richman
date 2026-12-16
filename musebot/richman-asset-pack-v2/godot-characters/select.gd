extends Control
## 選角畫面：24 位職業依 6 組分類呈現，右側 3D 模型預覽 + 被動/主動/冷卻說明。
## 玩家選 1 位，AI 隨機選 3 位不重複，確認後進棋盤。
## 測試：--capture-select 截圖；--board-test / --capture-board 直接轉棋盤。

const Professions = preload("res://professions.gd")
const CharacterRig = preload("res://character_rig.gd")

var selected_id := 0
var card_buttons: Array[Button] = []
var detail_label: Label
var confirm_button: Button
var preview_pivot: Node3D
var preview_model: Node3D = null


func _ready() -> void:
	var args := OS.get_cmdline_user_args() + OS.get_cmdline_args()
	if "--board-test" in args or "--capture-board" in args:
		get_tree().change_scene_to_file.call_deferred("res://board.tscn")
		return
	get_viewport().msaa_3d = Viewport.MSAA_8X
	_build_ui()
	_select(0)
	if "--capture-select" in args:
		_capture.call_deferred()


func _style(bg: Color, border: Color, border_w: int, radius: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _label(text: String, pos: Vector2, size: Vector2, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	add_child(l)
	return l


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.72, 0.86, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_label("技能大富翁 — 選擇你的職業", Vector2(20, 12), Vector2(760, 44), 34, Color(0.16, 0.14, 0.12))
	_label("點選職業卡查看技能；確認後 AI 隨機選 3 位不重複職業陪打（30 回合結算）", Vector2(20, 54), Vector2(760, 26), 16, Color(0.42, 0.38, 0.32))
	var y := 88.0
	for cat in Professions.CATEGORIES:
		var cat_color: Color = Professions.CATEGORY_COLORS[cat]
		_label("● " + cat, Vector2(20, y), Vector2(200, 24), 18, cat_color.darkened(0.15))
		var x := 20.0
		for i in Professions.DATA.size():
			var d: Dictionary = Professions.DATA[i]
			if d["cat"] != cat:
				continue
			var btn := Button.new()
			btn.position = Vector2(x, y + 26)
			btn.size = Vector2(186, 62)
			btn.text = "%s\n主動：%s（冷卻 %d）" % [d["prof"], d["skill"], d["cd"]]
			btn.add_theme_font_size_override("font_size", 15)
			btn.add_theme_color_override("font_color", Color(0.16, 0.14, 0.12))
			btn.add_theme_color_override("font_hover_color", Color(0.10, 0.09, 0.08))
			btn.pressed.connect(_select.bind(i))
			add_child(btn)
			while card_buttons.size() <= i:
				card_buttons.append(null)
			card_buttons[i] = btn
			x += 194.0
		y += 96.0
	var panel := PanelContainer.new()
	panel.position = Vector2(812, 16)
	panel.size = Vector2(452, 688)
	panel.add_theme_stylebox_override("panel", _style(Color(1, 1, 1, 0.72), Color(0.72, 0.66, 0.55), 2, 14))
	add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)
	var viewport_container := SubViewportContainer.new()
	viewport_container.custom_minimum_size = Vector2(424, 360)
	viewport_container.stretch = true
	vbox.add_child(viewport_container)
	var sub := SubViewport.new()
	sub.size = Vector2i(424, 360)
	sub.own_world_3d = true
	sub.msaa_3d = Viewport.MSAA_8X
	viewport_container.add_child(sub)
	_build_preview_scene(sub)
	detail_label = Label.new()
	detail_label.custom_minimum_size = Vector2(424, 124)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	detail_label.add_theme_font_size_override("font_size", 18)
	detail_label.add_theme_color_override("font_color", Color(0.16, 0.14, 0.12))
	vbox.add_child(detail_label)
	confirm_button = Button.new()
	confirm_button.custom_minimum_size = Vector2(424, 58)
	confirm_button.add_theme_font_size_override("font_size", 24)
	confirm_button.add_theme_color_override("font_color", Color.WHITE)
	confirm_button.add_theme_color_override("font_hover_color", Color.WHITE)
	confirm_button.add_theme_stylebox_override("normal", _style(Color(0.80, 0.32, 0.22), Color(0.62, 0.22, 0.15), 2, 12))
	confirm_button.add_theme_stylebox_override("hover", _style(Color(0.88, 0.38, 0.26), Color(0.62, 0.22, 0.15), 2, 12))
	confirm_button.add_theme_stylebox_override("pressed", _style(Color(0.70, 0.27, 0.18), Color(0.62, 0.22, 0.15), 2, 12))
	confirm_button.pressed.connect(_on_confirm)
	vbox.add_child(confirm_button)
	var customize_button := Button.new()
	customize_button.text = "角色調整（髮型/顏色/表情）"
	customize_button.custom_minimum_size = Vector2(424, 44)
	customize_button.add_theme_font_size_override("font_size", 19)
	customize_button.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://customizer.tscn"))
	vbox.add_child(customize_button)


func _build_preview_scene(sub: SubViewport) -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.72, 0.86, 0.96)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.90, 0.94)
	env.ambient_light_energy = 0.36
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.04
	world.environment = env
	sub.add_child(world)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 1.15, 2.35)
	sub.add_child(camera)
	camera.look_at(Vector3(0.0, 0.80, 0.0), Vector3.UP)
	camera.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45.0, -30.0, 0.0)
	sun.light_energy = 0.88
	sun.shadow_enabled = true
	sun.shadow_blur = 2.5
	sub.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20.0, 40.0, 0.0)
	fill.light_energy = 0.30
	sub.add_child(fill)
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.85
	disc.bottom_radius = 0.95
	disc.height = 0.08
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.80, 0.75, 0.63)
	disc.material = gm
	ground.mesh = disc
	ground.position.y = -0.04
	sub.add_child(ground)
	preview_pivot = Node3D.new()
	preview_pivot.rotation.y = -1.15
	sub.add_child(preview_pivot)


func _process(delta: float) -> void:
	if preview_pivot!= null:
		preview_pivot.rotation.y += delta * 0.45


func _select(prof_id: int) -> void:
	selected_id = prof_id
	var d: Dictionary = Professions.DATA[prof_id]
	for i in card_buttons.size():
		var btn:= card_buttons[i]
		if btn == null:
			continue
		var cd: Dictionary = Professions.DATA[i]
		var cat_color: Color = Professions.CATEGORY_COLORS[cd["cat"]]
		if i == prof_id:
			btn.add_theme_stylebox_override("normal", _style(cat_color.lightened(0.45), Color(0.16, 0.14, 0.12), 3))
			btn.add_theme_stylebox_override("hover", _style(cat_color.lightened(0.55), Color(0.16, 0.14, 0.12), 3))
		else:
			btn.add_theme_stylebox_override("normal", _style(cat_color.lightened(0.72), cat_color.darkened(0.05), 1))
			btn.add_theme_stylebox_override("hover", _style(cat_color.lightened(0.58), cat_color.darkened(0.15), 2))
		btn.add_theme_stylebox_override("pressed", _style(cat_color.lightened(0.40), Color(0.16, 0.14, 0.12), 3))
	detail_label.text = "%s（%s）\n\n\u3010被動\u3011%s\n\n\u3010主動\u3011%s（冷卻 %d 回合）\n%s" % [
		d["prof"], d["cat"], d["passive"], d["skill"], d["cd"], d["skill_desc"]]
	confirm_button.text = "以\u3010%s\u3011開始遊戲 ▶" % d["prof"]
	if preview_model!= null:
		preview_model.queue_free()
		preview_model = null
	preview_model = CharacterRig.new()
	preview_pivot.add_child(preview_model)
	preview_model.setup(prof_id, {"enhanced_eyes": false, "blush": false, "prop_scale": 1.0, "idle_life": false})


func _on_confirm() -> void:
	var pool: Array = []
	for i in Professions.DATA.size():
		if i!= selected_id:
			pool.append(i)
	pool.shuffle()
	GameState.player_prof_id = selected_id
	GameState.ai_prof_ids = [pool[0], pool[1], pool[2]]
	get_tree().change_scene_to_file("res://board.tscn")


func _capture() -> void:
	_select(20)
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:= get_viewport().get_texture().get_image()
	var path:= ProjectSettings.globalize_path("res://preview_select_v2.png")
	var err:= image.save_png(path)
	print("SELECT_CAPTURE=", err, " ", path)
	get_tree().quit(0 if err == OK else 1)
