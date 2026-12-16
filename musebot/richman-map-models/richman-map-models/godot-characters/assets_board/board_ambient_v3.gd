extends Node3D
## Richman 超大地圖環境動畫包裝 v3：直接拖入遊戲場景即可用。
## - 自動播放 board_scene_v3.glb 內建 "ambient" 動畫（摩天輪/旋轉木馬/風車/
##   燈塔光束/雲漂移/噴泉水花/旗幟/氣球/小船/水紋，循環）。
## - 附加粒子（座標配合 v3 大圖）：中央噴泉 + 文化廣場噴泉水花、
##   西北公園/中央花園落葉、海濱浪花微粒（效能友善，可關閉）。
## 用法：instance board_scene_v3_ambient.tscn，或把本腳本掛在 Node3D 上；
## 停用粒子：particles_enabled = false；重播動畫：play_ambient()。
## 整合規格：格座標 = board.gd TILE_POS x2.6、格面 3.0x3.0 頂面 y=0.55、
## 角色站格中心 z+0.55（scale 0.92）、房屋放 z-0.72（scale 1.65）。

@export var particles_enabled := true

var _player: AnimationPlayer

func _ready() -> void:
	var scene: PackedScene = load("res://assets_board/board_scene_v3.glb")
	if scene:
		var board: Node3D = scene.instantiate()
		board.name = "BoardV3"
		add_child(board)
		_player = _find_anim(board)
	play_ambient()
	if particles_enabled:
		_fountain_particles(Vector3(-1.8, 3.0, -0.8), 90, 1.6)   # 中央大噴泉
		_fountain_particles(Vector3(4.2, 2.35, -14.6), 56, 1.25) # 文化廣場噴泉
		_leaf_particles(Vector3(-11.8, 3.4, 4.6))                # 西北公園池塘
		_leaf_particles(Vector3(-1.8, 3.6, -0.8))                # 中央花園
		_leaf_particles(Vector3(11.6, 3.2, 5.6))                 # 農田上方（花粉/落葉）
		_spray_particles(Vector3(-24.5, 1.1, 1.2))               # 海濱碼頭浪花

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
	p.visibility_aabb = AABB(Vector3(-6, -4, -6), Vector3(12, 9, 12))
	add_child(p)
	return p

func _fountain_particles(pos: Vector3, amount: int, speed: float) -> void:
	var p := _make_particles(pos, amount, 1.35)
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 30.0
	mat.initial_velocity_min = speed * 0.8
	mat.initial_velocity_max = speed * 1.15
	mat.gravity = Vector3(0, -4.2, 0)
	mat.scale_min = 0.7
	mat.scale_max = 1.3
	mat.color = Color(0.55, 0.85, 1.0, 0.85)
	p.process_material = mat
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	mesh.radial_segments = 8
	mesh.rings = 4
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.55, 0.85, 1.0, 0.85)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = sm
	p.draw_pass_1 = mesh

func _spray_particles(pos: Vector3) -> void:
	var p := _make_particles(pos, 40, 1.6)
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(1.6, 0.2, 1.2)
	mat.direction = Vector3(-0.4, 1, 0)
	mat.spread = 36.0
	mat.initial_velocity_min = 0.7
	mat.initial_velocity_max = 1.3
	mat.gravity = Vector3(0, -2.6, 0)
	mat.scale_min = 0.6
	mat.scale_max = 1.2
	mat.color = Color(0.85, 0.95, 1.0, 0.7)
	p.process_material = mat
	var mesh := SphereMesh.new()
	mesh.radius = 0.045
	mesh.height = 0.09
	mesh.radial_segments = 8
	mesh.rings = 4
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.85, 0.95, 1.0, 0.7)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = sm
	p.draw_pass_1 = mesh

func _leaf_particles(pos: Vector3) -> void:
	var p := _make_particles(pos, 36, 4.5)
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(2.4, 0.4, 2.0)
	mat.direction = Vector3(0.35, -1, 0.15)
	mat.spread = 32.0
	mat.initial_velocity_min = 0.22
	mat.initial_velocity_max = 0.5
	mat.gravity = Vector3(0.12, -0.42, 0.05)
	mat.angular_velocity_min = -140.0
	mat.angular_velocity_max = 140.0
	mat.scale_min = 0.9
	mat.scale_max = 1.5
	mat.color_ramp = _leaf_gradient()
	p.process_material = mat
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.16, 0.11)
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
