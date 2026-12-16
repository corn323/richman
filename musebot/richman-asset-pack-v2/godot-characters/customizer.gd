extends Control
## 角色調整面板（v10）：即時切換髮型/髮色/膚色/服裝色/帽子/表情/道具/底座，
## 不必重匯出 GLB。cast 預覽示範未來技能動畫的掛點與施放時機 marker。

const Professions = preload("res://professions.gd")
const CharacterRig = preload("res://character_rig.gd")

const HAIR_COLORS := [null, Color(0.16, 0.11, 0.09), Color(0.45, 0.26, 0.14),
	Color(0.85, 0.62, 0.30), Color(0.85, 0.35, 0.45), Color(0.30, 0.55, 0.95),
	Color(0.45, 0.85, 0.45), Color(0.75, 0.75, 0.80)]
const SKIN_COLORS := [null, Color(0.98, 0.80, 0.64), Color(0.92, 0.68, 0.50),
	Color(0.78, 0.52, 0.36), Color(0.58, 0.38, 0.26), Color(0.40, 0.26, 0.18)]
const CLOTH_COLORS := [null, Color(0.85, 0.30, 0.28), Color(0.25, 0.50, 0.90),
	Color(0.25, 0.70, 0.45), Color(0.95, 0.70, 0.20), Color(0.65, 0.40, 0.90),
	Color(0.95, 0.55, 0.70), Color(0.20, 0.22, 0.28), Color(0.95, 0.93, 0.88)]

var rig: Node3D
var preview_pivot: Node3D
var prof_id := 0
var status_label: Label
var auto_rotate := true
var action_speed := 1.0
var action_amplitude := 1.0


func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_8X
	_build_ui()
	_load_character(0)
	# 示範一組調整後的外觀，方便截圖與第一眼理解可調整性
	rig.set_option("hair_style", 3)
	rig.set_option("expression", 1)
	if "--capture-customizer" in OS.get_cmdline_user_args():
		_capture.call_deferred()


func _style(bg: Color, border: Color, radius := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.93, 0.90, 0.83)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var title := Label.new()
	title.text = "角色調整 — 模組化外觀（即時生效，不必重匯出模型）"
	title.position = Vector2(24, 14)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.16, 0.14, 0.12))
	add_child(title)

	var viewport_container := SubViewportContainer.new()
	viewport_container.position = Vector2(24, 60)
	viewport_container.size = Vector2(560, 560)
	viewport_container.stretch = true
	add_child(viewport_container)
	var sub := SubViewport.new()
	sub.size = Vector2i(560, 560)
	sub.own_world_3d = true
	sub.msaa_3d = Viewport.MSAA_8X
	viewport_container.add_child(sub)
	_build_preview_scene(sub)

	status_label = Label.new()
	status_label.position = Vector2(24, 632)
	status_label.size = Vector2(560, 64)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 16)
	status_label.add_theme_color_override("font_color", Color(0.35, 0.30, 0.25))
	status_label.text = "技能動作：每位職業專屬四肢動作（skill_actions.gd 資料表），速度/幅度滑桿即時調整。掛點 head_top/face/hand_r/hand_l/chest/back/foot_fx/overhead。"
	add_child(status_label)

	var panel := PanelContainer.new()
	panel.position = Vector2(608, 60)
	panel.size = Vector2(648, 636)
	panel.add_theme_stylebox_override("panel", _style(Color(1, 1, 1, 0.78), Color(0.72, 0.66, 0.55), 14))
	add_child(panel)
	var scroll := ScrollContainer.new()
	panel.add_child(scroll)
	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(612, 0)
	vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox)

	_add_option_row(vbox, "角色", _prof_names(), func(idx: int) -> void: _load_character(idx))
	_add_option_row(vbox, "髮型", CharacterRig.HAIR_STYLES, func(idx: int) -> void: rig.set_option("hair_style", idx))
	_add_swatch_row(vbox, "髮色", HAIR_COLORS, "hair_color")
	_add_swatch_row(vbox, "膚色", SKIN_COLORS, "skin_color")
	_add_swatch_row(vbox, "上衣主色", CLOTH_COLORS, "primary_color")
	_add_swatch_row(vbox, "下身副色", CLOTH_COLORS, "secondary_color")
	_add_option_row(vbox, "帽子", CharacterRig.HAT_STYLES, func(idx: int) -> void: rig.set_option("hat_style", idx))
	_add_swatch_row(vbox, "帽子/底座色", CLOTH_COLORS, "hat_color")
	_add_option_row(vbox, "表情", CharacterRig.EXPRESSIONS, func(idx: int) -> void: rig.set_option("expression", idx))
	_add_slider_row(vbox, "技能動作速度", 0.4, 2.0, 1.0, func(v: float) -> void: action_speed = v)
	_add_slider_row(vbox, "技能動作幅度", 0.4, 1.6, 1.0, func(v: float) -> void: action_amplitude = v)
	_add_toggle_row(vbox, "職業道具", true, func(on: bool) -> void: rig.set_option("prop_visible", on))
	_add_toggle_row(vbox, "精緻底座+發光色環", true, func(on: bool) -> void: rig.set_option("premium_base", on))
	_add_toggle_row(vbox, "描邊", true, func(on: bool) -> void: rig.set_option("outline", on))
	_add_toggle_row(vbox, "強化眼睛", true, func(on: bool) -> void: rig.set_option("enhanced_eyes", on))
	_add_toggle_row(vbox, "腮紅", true, func(on: bool) -> void: rig.set_option("blush", on))
	_add_toggle_row(vbox, "待機生命感（呼吸/眨眼）", true, func(on: bool) -> void: rig.set_option("idle_life", on))
	_add_toggle_row(vbox, "預覽自動旋轉", true, func(on: bool) -> void: auto_rotate = on)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	vbox.add_child(buttons)
	_add_button(buttons, "▶ 技能動作預覽", func() -> void:
		status_label.text = "播放 %s 技能動作：%s（速度 %.1fx / 幅度 %.1fx）" % [Professions.DATA[prof_id]["prof"], rig.skill_action_name(), action_speed, action_amplitude]
		rig.play_skill_action({"speed": action_speed, "amplitude": action_amplitude}))
	_add_button(buttons, "掛點示範", func() -> void: rig.show_socket_gizmos(1.4))
	_add_button(buttons, "隨機外觀", _randomize_look)
	_add_button(buttons, "↺ 重置", func() -> void: _load_character(prof_id))
	_add_button(buttons, "複製設定 JSON", func() -> void:
		DisplayServer.clipboard_set(rig.config_json())
		status_label.text = "已複製目前角色設定 JSON，可貼回程式用 config 套用。")
	_add_button(buttons, "← 回選角", func() -> void: get_tree().change_scene_to_file("res://select.tscn"))


func _prof_names() -> Array:
	var names := []
	for d in Professions.DATA:
		names.append("%s（%s）" % [d["prof"], d["cat"]])
	return names


func _row_label(vbox: VBoxContainer, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(150, 34)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(0.18, 0.15, 0.13))
	row.add_child(label)
	vbox.add_child(row)
	return row


func _add_option_row(vbox: VBoxContainer, text: String, items: Array, on_pick: Callable) -> void:
	var row := _row_label(vbox, text)
	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(320, 38)
	opt.add_theme_font_size_override("font_size", 18)
	for item in items:
		opt.add_item(String(item))
	opt.item_selected.connect(on_pick)
	row.add_child(opt)


func _add_swatch_row(vbox: VBoxContainer, text: String, colors: Array, key: String) -> void:
	var row := _row_label(vbox, text)
	for c in colors:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(42, 36)
		btn.text = "原" if c == null else ""
		var bg: Color = Color(0.92, 0.90, 0.85) if c == null else c
		btn.add_theme_stylebox_override("normal", _style(bg, Color(0.45, 0.40, 0.34), 8))
		btn.add_theme_stylebox_override("hover", _style(bg.lightened(0.12), Color(0.16, 0.14, 0.12), 8))
		btn.pressed.connect(func() -> void:
			rig.set_option(key, c)
			if key == "hat_color":
				rig.set_option("base_color", c))
		row.add_child(btn)


func _add_toggle_row(vbox: VBoxContainer, text: String, initial: bool, on_toggle: Callable) -> void:
	var row := _row_label(vbox, text)
	var check := CheckButton.new()
	check.button_pressed = initial
	check.toggled.connect(on_toggle)
	row.add_child(check)


func _add_slider_row(vbox: VBoxContainer, text: String, min_v: float, max_v: float,
		initial: float, on_change: Callable) -> void:
	var row := _row_label(vbox, text)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = 0.1
	slider.value = initial
	slider.custom_minimum_size = Vector2(260, 34)
	var value_label := Label.new()
	value_label.text = "%.1fx" % initial
	value_label.add_theme_font_size_override("font_size", 17)
	slider.value_changed.connect(func(v: float) -> void:
		value_label.text = "%.1fx" % v
		on_change.call(v))
	row.add_child(slider)
	row.add_child(value_label)


func _add_button(parent: Container, text: String, on_press: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, 44)
	btn.add_theme_font_size_override("font_size", 17)
	btn.pressed.connect(on_press)
	parent.add_child(btn)


func _build_preview_scene(sub: SubViewport) -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.90, 0.88, 0.80)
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
	camera.position = Vector3(0.0, 1.25, 3.1)
	sub.add_child(camera)
	camera.look_at(Vector3(0.0, 0.92, 0.0), Vector3.UP)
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
	disc.top_radius = 0.95
	disc.bottom_radius = 1.05
	disc.height = 0.08
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.80, 0.75, 0.63)
	gm.roughness = 0.8
	disc.material = gm
	ground.mesh = disc
	ground.position.y = -0.04
	sub.add_child(ground)
	preview_pivot = Node3D.new()
	preview_pivot.rotation.y = 0.18
	sub.add_child(preview_pivot)


func _load_character(p_prof_id: int) -> void:
	prof_id = p_prof_id
	if rig != null:
		rig.queue_free()
	rig = CharacterRig.new()
	preview_pivot.add_child(rig)
	rig.setup(prof_id)
	rig.cast_marker.connect(func(id: int) -> void:
		status_label.text = "cast_marker 觸發（%s）：未來技能特效在這一刻掛到 hand_r / foot_fx 等掛點。" % Professions.DATA[id]["prof"])


func _randomize_look() -> void:
	rig.set_option("hair_style", randi_range(0, CharacterRig.HAIR_STYLES.size() - 1))
	rig.set_option("hair_color", HAIR_COLORS[randi_range(1, HAIR_COLORS.size() - 1)])
	rig.set_option("skin_color", SKIN_COLORS[randi_range(1, SKIN_COLORS.size() - 1)])
	rig.set_option("primary_color", CLOTH_COLORS[randi_range(1, CLOTH_COLORS.size() - 1)])
	rig.set_option("secondary_color", CLOTH_COLORS[randi_range(1, CLOTH_COLORS.size() - 1)])
	rig.set_option("hat_style", randi_range(0, CharacterRig.HAT_STYLES.size() - 1))
	rig.set_option("expression", randi_range(0, CharacterRig.EXPRESSIONS.size() - 1))


func _process(delta: float) -> void:
	if auto_rotate and preview_pivot != null:
		preview_pivot.rotation.y += delta * 0.55


func _capture() -> void:
	auto_rotate = false
	preview_pivot.rotation.y = 0.18
	for i in 24:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://preview_customizer.png")
	var err := image.save_png(path)
	print("CUSTOMIZER_CAPTURE=", err, " ", path)
	get_tree().quit(0 if err == OK else 1)
