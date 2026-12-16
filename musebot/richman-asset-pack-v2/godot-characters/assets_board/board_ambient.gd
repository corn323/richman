extends Node3D
## Richman 棋盤環境動畫包裝（v2）：直接拖入遊戲場景即可用。
## - 自動播放 board_scene.glb 內建 "ambient" 動畫（摩天輪/旋轉木馬/風車/
##   燈塔光束/雲漂移/噴泉水花/旗幟/氣球/小船，循環）。
## - 附加少量粒子：中央噴泉水花 + 公園落葉（效能友善，可關閉）。
## 用法：instance board_scene_ambient.tscn，或把本腳本掛在 Node3D 上；
## 停用粒子：particles_enabled = false；重播動畫：play_ambient()。

@export var particles_enabled := true

var _player: AnimationPlayer

func _ready() -> void:
	var scene: PackedScene = load("res://assets_board/board_scene.glb")
	if scene:
		var board: Node3D = scene.instantiate()
		board.name = "Board"
		add_child(board)
		_player = _find_anim(board)
	play_ambient()
	if particles_enabled:
		_fountain_particles(Vector3(-1.05, 0.92, 0.15))  # 中央噴泉（棋盤座標）
		_leaf_particles(Vector3(4.55, 1.70, -1.65))     # 中央右公園池塘上方
		_leaf_particles(Vector3(-4.85, 1.55, -2.55))    # 中央左花園上方

func play_ambient() -> void:
	if _player == null:
		return
	for anim_name in _player.get_animation_list():
		if "ambient" in anim_name.to_lower():
			var anim := _player.get_animation(anim_name)
			anim.loop_mode = Animation.LOOP_LINEAR
			_player.play(anim_name)
			return

func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var r := _find_anim(c)
		if r:
			return r
	return null

func _make_particles(pos: Vector3, amount: int, lifetime: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.position = pos
	p.visibility_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 5, 6))
	add_child(p)
	return p

func _fountain_particles(pos: Vector3) -> void:
	var p := _make_particles(pos, 56, 1.15)
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 26.0
	mat.initial_velocity_min = 1.15
	mat.initial_velocity_max = 1.55
	mat.gravity = Vector3(0, -3.4, 0)
	mat.scale_min = 0.55
	mat.scale_max = 1.0
	mat.color = Color(0.55, 0.85, 1.0, 0.85)
	p.process_material = mat
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 8
	mesh.rings = 4
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.55, 0.85, 1.0, 0.85)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = sm
	p.draw_pass_1 = mesh

func _leaf_particles(pos: Vector3) -> void:
	var p := _make_particles(pos, 30, 4.5)
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(1.1, 0.25, 0.9)
	mat.direction = Vector3(0.35, -1, 0.15)
	mat.spread = 32.0
	mat.initial_velocity_min = 0.12
	mat.initial_velocity_max = 0.30
	mat.gravity = Vector3(0.10, -0.28, 0.04)
	mat.angular_velocity_min = -140.0
	mat.angular_velocity_max = 140.0
	mat.scale_min = 0.7
	mat.scale_max = 1.15
	mat.color_ramp = _leaf_gradient()
	p.process_material = mat
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.11, 0.075)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.45, 0.75, 0.30)
	sm.vertex_color_use_as_albedo = true
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = sm
	p.draw_pass_1 = mesh

func _leaf_gradient() -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, Color(0.35, 0.72, 0.28, 0.0))
	g.add_point(0.18, Color(0.45, 0.78, 0.30, 1.0))
	g.add_point(0.65, Color(0.92, 0.76, 0.30, 1.0))
	g.set_color(1, Color(0.92, 0.62, 0.25, 0.0))
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex
