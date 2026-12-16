extends Node3D
## Richman 動畫自檢 / 展示場景（models_richman，v2 精修版）。
## 模式（user args, key=value）:
##  mode=poses file=res://models_richman/01_....glb label=房仲
##             poses=ual_Special@0.2,ual_Special@0.5,ual_Special@0.8 out=/abs/x.png
##  mode=single file=... anim=ual_Special frac=0.5 label=計程車司機 out=/abs/x.png
##  mode=preview24 out=/abs/preview_richman_24_v2.png   24 位全員展示圖
##  mode=closeup6 out=/abs/x.png                        6 位近景
##  mode=grid_video   24 位同時循環 ual_Special（錄影用，9 秒後結束）
##  mode=common_video 6 位各播一支共同動畫（錄影用，8 秒後結束）

const PROFS := ["房仲","銀行家","夜市攤主","投資客","建築師","水電師傅","農夫","室內設計師",
	"飛行員","計程車司機","郵差","導遊","廚師","街頭音樂家","攝影師","畫家",
	"消防員","醫生","警察","律師","魔術師","占卜師","駭客","小偷"]
const FILES := ["01_real_estate_agent","02_banker","03_night_market_vendor","04_investor",
	"05_architect","06_plumber_electrician","07_farmer","08_interior_designer",
	"09_pilot","10_taxi_driver","11_post_carrier","12_tour_guide",
	"13_chef","14_street_musician","15_photographer","16_painter",
	"17_firefighter","18_doctor","19_police_officer","20_lawyer",
	"21_magician","22_fortune_teller","23_hacker","24_thief"]
const CATS := ["經濟","建設","移動","文化","公共","特殊"]
const CAT_COLORS := [Color(0.96, 0.72, 0.20), Color(0.95, 0.52, 0.22),
	Color(0.18, 0.72, 0.66), Color(0.91, 0.42, 0.60),
	Color(0.30, 0.58, 0.88), Color(0.62, 0.42, 0.88)]

var args := {}
var t := 0.0
var quit_at := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_setup_stage()
	match String(args.get("mode", "poses")):
		"poses":
			_mode_poses()
		"single":
			_mode_single()
		"preview24":
			_mode_preview24()
		"closeup6":
			_mode_closeup6()
		"grid_video":
			_mode_grid_video()
		"common_video":
			_mode_common_video()

func _setup_stage() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44.0, -30.0, 0.0)
	sun.light_energy = 0.95
	sun.light_color = Color(1.0, 0.99, 0.97)
	sun.shadow_enabled = true
	sun.shadow_blur = 2.2
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-24.0, 42.0, 0.0)
	fill.light_energy = 0.34
	fill.light_color = Color(0.88, 0.93, 1.0)
	add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-30.0, 160.0, 0.0)
	rim.light_energy = 0.30
	add_child(rim)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.83, 0.90, 0.94)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.94, 0.98)
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.03
	world.environment = env
	add_child(world)
	# 漸層背景牆（上空藍 -> 下暖白）
	var backdrop := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(60.0, 26.0)
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, cull_disabled;\n" \
		+ "void fragment() { vec3 top = vec3(0.62, 0.80, 0.92);" \
		+ " vec3 mid = vec3(0.88, 0.93, 0.95); vec3 bot = vec3(0.99, 0.94, 0.85);" \
		+ " vec3 c = UV.y < 0.45 ? mix(bot, mid, UV.y / 0.45)" \
		+ " : mix(mid, top, (UV.y - 0.45) / 0.55); ALBEDO = c; }"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	quad.material = sm
	backdrop.mesh = quad
	backdrop.position = Vector3(0, 7.0, -11.0)
	add_child(backdrop)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60.0, 34.0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.81, 0.77, 0.67)
	gm.roughness = 0.9
	plane.material = gm
	ground.mesh = plane
	ground.position.y = -0.01
	add_child(ground)

func _camera(pos: Vector3, look: Vector3, fov: float) -> void:
	var camera := Camera3D.new()
	camera.position = pos
	camera.fov = fov
	add_child(camera)
	camera.look_at(look, Vector3.UP)
	camera.current = true

func _spawn(file: String, pos: Vector3, rot_y_deg: float = -14.0) -> AnimationPlayer:
	var packed := load(file) as PackedScene
	var model := packed.instantiate() as Node3D
	model.position = pos
	model.rotation.y = deg_to_rad(rot_y_deg)
	add_child(model)
	return model.find_child("AnimationPlayer", true, false) as AnimationPlayer

func _play(ap: AnimationPlayer, anim_name: String, frac: float, loop: bool) -> void:
	if ap == null or not ap.has_animation(anim_name):
		printerr("MISSING_ANIM ", anim_name,
			" have=", ap.get_animation_list() if ap else "NO_PLAYER")
		return
	var anim := ap.get_animation(anim_name)
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	ap.play(anim_name)
	ap.seek(frac * anim.length, true)
	if not loop:
		ap.speed_scale = 0.0

func _label(text: String, pos: Vector3, size: int = 56,
		color: Color = Color(0.16, 0.14, 0.12)) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.pixel_size = 0.0027
	label.outline_size = 12
	label.outline_modulate = Color(1, 1, 1, 0.92)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = pos
	label.modulate = color
	add_child(label)

func _title(text: String, sub: String = "") -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var title := Label.new()
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.offset_top = 14.0
	title.text = text
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.13, 0.16, 0.20))
	title.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.92))
	title.add_theme_constant_override("outline_size", 9)
	layer.add_child(title)
	if sub != "":
		var s := Label.new()
		s.set_anchors_preset(Control.PRESET_TOP_WIDE)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.offset_top = 64.0
		s.text = sub
		s.add_theme_font_size_override("font_size", 24)
		s.add_theme_color_override("font_color", Color(0.32, 0.36, 0.40))
		s.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
		s.add_theme_constant_override("outline_size", 7)
		layer.add_child(s)

func _tier(row: int, width: float, depth: float, z: float, height: float) -> void:
	if height <= 0.01:
		return
	var step := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(width, height, depth)
	var step_mat := StandardMaterial3D.new()
	step_mat.albedo_color = Color(0.87, 0.83, 0.74).darkened(0.05 * float(row))
	step_mat.roughness = 0.85
	box_mesh.material = step_mat
	step.mesh = box_mesh
	step.position = Vector3(0.0, height * 0.5 - 0.01, z)
	add_child(step)

func _capture(path: String) -> void:
	for i in 24:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png(path)
	print("RICHMAN_CAPTURE=", err, " ", path)
	get_tree().quit(0 if err == OK else 1)

func _mode_poses() -> void:
	var file := String(args["file"])
	var poses: Array = String(args["poses"]).split(",")
	var n := poses.size()
	var spacing := 1.85
	var width := float(n - 1) * spacing
	_camera(Vector3(0, 1.50, maxf(4.8, width * 0.72 + 2.8)), Vector3(0, 0.98, 0), 34.0)
	_title(String(args.get("label", "")))
	for i in n:
		var parts: Array = String(poses[i]).split("@")
		var anim_name := String(parts[0])
		var frac := float(parts[1]) if parts.size() > 1 else 0.5
		var px := (float(i) - float(n - 1) / 2.0) * spacing
		var ap := _spawn(file, Vector3(px, 0, 0))
		_play(ap, anim_name, frac, false)
		_label("%s %.0f%%" % [anim_name, frac * 100.0], Vector3(px, 0.10, 1.02), 42)
	_capture(String(args["out"]))

func _mode_single() -> void:
	var dist := float(args.get("dist", "3.4"))
	_camera(Vector3(0.55, 1.35, dist), Vector3(0, 0.82, 0.08), 34.0)
	_title(String(args.get("label", "")))
	var ap := _spawn(String(args["file"]), Vector3.ZERO, -18.0)
	_play(ap, String(args.get("anim", "ual_Special")),
		float(args.get("frac", "0.5")), false)
	_capture(String(args["out"]))

func _mode_preview24() -> void:
	# 6 欄 = 六大類別，4 列 = 類別成員（後排墊高）
	_camera(Vector3(0, 4.20, 14.2), Vector3(0, 2.12, -0.4), 37.0)
	_title("Richman・24 位職業角色", "經濟 / 建設 / 移動 / 文化 / 公共 / 特殊")
	var col_x := 1.62
	var row_z := 2.12
	for row in 4:
		var pz := (float(row) - 1.5) * row_z
		var py := float(3 - row) * 0.66
		_tier(row, 10.6, 2.12, pz, py)
	for cat in 6:
		var px := (float(cat) - 2.5) * col_x
		_label(CATS[cat] + "類", Vector3(px, 5.30, -3.18), 58,
			CAT_COLORS[cat].darkened(0.25))
		for member in 4:
			var i := cat * 4 + member
			var pz := (float(member) - 1.5) * row_z
			var py := float(3 - member) * 0.66
			var ap := _spawn("res://models_richman/%s.glb" % FILES[i],
				Vector3(px, py, pz), -11.0)
			_play(ap, "idle", fmod(float(i) * 0.23, 1.0), false)
			_label(PROFS[i], Vector3(px, py + 2.24, pz), 47)
	_capture(String(args["out"]))

func _mode_closeup6() -> void:
	var picks := [0, 12, 20, 16, 11, 23]  # 房仲 廚師 魔術師 消防員 導遊 小偷
	_camera(Vector3(0, 2.35, 8.6), Vector3(0, 1.55, 0), 36.0)
	_title("Richman 角色近景（v2 精修）")
	for i in 6:
		var col := i % 3
		var row := i / 3
		var px := (float(col) - 1.0) * 2.35 + (-0.45 if row == 0 else 0.45)
		var pz := -0.95 if row == 0 else 1.0
		var py := 0.92 if row == 0 else 0.0
		if row == 0 and col == 0:
			_tier(0, 7.8, 1.9, pz, py)
		var ap := _spawn("res://models_richman/%s.glb" % FILES[picks[i]],
			Vector3(px, py, pz), -11.0)
		_play(ap, "idle", fmod(float(i) * 0.31, 1.0), false)
		_label(PROFS[picks[i]], Vector3(px, py + 0.13, pz + 0.70), 54)
	_capture(String(args["out"]))

func _mode_grid_video() -> void:
	_camera(Vector3(0, 4.15, 13.4), Vector3(0, 1.95, -0.3), 40.0)
	_title("24 位角色・職業 Special 動作", "UAL CC0 專業片段重定向・v2 精修")
	for row in 4:
		_tier(row, 11.2, 1.92, (float(row) - 1.5) * 1.92, float(3 - row) * 0.58)
	for cat in 6:
		for member in 4:
			var i := cat * 4 + member
			var px := (float(cat) - 2.5) * 1.72
			var pz := (float(member) - 1.5) * 1.92
			var py := float(3 - member) * 0.58
			var ap := _spawn("res://models_richman/%s.glb" % FILES[i],
				Vector3(px, py, pz), -12.0)
			_play(ap, "ual_Special", fmod(float(i) * 0.37, 1.0), true)
			_label(PROFS[i], Vector3(px, py + 2.02, pz), 50)
	quit_at = 9.0

func _mode_common_video() -> void:
	_camera(Vector3(0, 1.95, 9.8), Vector3(0, 1.08, 0), 36.0)
	_title("共同動畫組", "Idle / Walk / Run / Victory / DiceThrow / Defeat")
	var picks := [0, 6, 8, 12, 16, 20]
	var anims := ["ual_Idle", "ual_Walk", "ual_Run", "ual_Victory", "ual_DiceThrow", "ual_Defeat"]
	var names := ["Idle 待機", "Walk 走路", "Run 衝刺", "Victory 勝利", "DiceThrow 擲骰", "Defeat 敗北"]
	for i in 6:
		var px := (float(i) - 2.5) * 1.78
		var ap := _spawn("res://models_richman/%s.glb" % FILES[picks[i]],
			Vector3(px, 0, 0), -12.0)
		_play(ap, anims[i], 0.0, true)
		_label("%s・%s" % [PROFS[picks[i]], names[i]], Vector3(px, 2.08, 0), 46)
	quit_at = 8.0

func _process(delta: float) -> void:
	t += delta
	if quit_at > 0.0 and t > quit_at:
		print("RICHMAN_VIDEO_DONE")
		get_tree().quit(0)
