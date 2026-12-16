extends Node3D
## 角色模組化包裝（v10）：在 Quaternius CC0 底模 GLB 之上，提供 runtime 可調整模組，
## 不必重匯出 GLB。之後做技能動畫時，用 sockets 掛特效、用 cast_marker 訊號抓施放時機。
##
## 可調整：髮型(hair_style) / 髮色 / 膚色 / 上衣主色 / 下身副色 / 帽子 / 表情 /
##         道具顯示與大小 / 底座與色環 / 描邊 / 強化眼睛 / 腮紅
## 掛點 sockets：head_top, face, hand_r, hand_l, back, chest, foot_fx, overhead
## 動畫：idle/hop/win/lose/cast + 原包 PickUp/RecieveHit/Shoot_OneHanded/SitDown/StandUp/Walk_Carry

signal cast_marker(prof_id: int)
signal cast_finished(prof_id: int)

const Professions = preload("res://professions.gd")
const SkillActions = preload("res://skill_actions.gd")

const HAIR_STYLES := ["原造型", "瀏海帽", "尖刺頭", "馬尾", "丸子頭", "莫西干"]
const HAT_STYLES := ["無帽子", "棒球帽", "高帽", "皇冠", "頭帶", "廚師帽"]
const EXPRESSIONS := ["正常", "開心", "生氣", "驚訝", "暈眩"]

# 材質名稱 -> 可調整角色（依 24 位 GLB 實際材質名盤點）
const MATERIAL_ROLES := {
	"Skin": "skin",
	"Hair": "hair", "Moustache": "hair",
	"Shirt": "primary", "Clothes": "primary", "Main": "primary",
	"Vest": "primary", "Jacket": "primary", "Top": "primary",
	"Pants": "secondary", "DarkClothes": "secondary", "Grey": "secondary",
	"DarkGreen": "secondary", "Beige": "secondary",
	"Hat": "hat", "HatBrown": "hat", "HatLightBrown": "hat", "Helmet": "hat",
	"Belt": "detail", "Details": "detail", "Detail": "detail",
	"Band": "detail", "Scarf": "detail", "Gold": "detail", "Red": "detail",
	"Face": "face",
	"TokenBase": "token", "TokenRing": "token_ring",
}

# v11 弱項修整：魔術師降低巫師感（深色髮鬍+酒紅袍+黑帽）、小偷降低海盜感（深色 stealth 配色）、
# 占卜師帽色與袍色統一。使用者 config 仍可覆寫。
const PROF_POLISH := {
	20: {"hair_color": Color(0.23, 0.15, 0.10), "primary_color": Color(0.38, 0.16, 0.30), "hat_color": Color(0.16, 0.13, 0.22)},
	21: {"hat_color": Color(0.20, 0.55, 0.58)},
	23: {"primary_color": Color(0.22, 0.26, 0.30), "secondary_color": Color(0.16, 0.18, 0.22), "hat_color": Color(0.14, 0.15, 0.18)},
}

var prof_id := 0
var config: Dictionary = {}
var model: Node3D
var anim: AnimationPlayer
var skeleton: Skeleton3D
var sockets: Dictionary = {}
var _surface_mats: Array = []  # {mesh, surface, role, original:Color, name}
var _prop_nodes: Array[Node3D] = []
var _hair_node: Node3D
var _hat_node: Node3D
var _face_node: Node3D
var _base_node: Node3D
var _base_ring_mat: StandardMaterial3D
var _eye_nodes: Array[Node3D] = []
var _time := 0.0
var _phase := 0.0
var _casting := false
# v11 四肢技能動作狀態
var _action_active := false
var _action_paused := false
var _action_t := 0.0
var _action_duration := 1.6
var _action_speed := 1.0
var _action_amplitude := 1.0
var _action_repeat := 1
var _action_marker := 0.55
var _action_marker_fired := false
var _action_keys: Array = []
var _action_base_pos := Vector3.ZERO
var _action_base_rot_y := 0.0
var _action_target_yaw := 0.0
var _action_has_target := false
var _bone_idx: Dictionary = {}
var _last_offsets: Dictionary = {}  # bone_name -> 上一幀疊加的 offset，避免逐幀累積
var _model_base_scale := Vector3.ONE


static func default_config() -> Dictionary:
	return {
		"hair_style": 0, "hair_color": null, "skin_color": null,
		"primary_color": null, "secondary_color": null, "hat_color": null,
		"hat_style": 0, "expression": 0,
		"prop_visible": true, "prop_scale": 1.22,
		"premium_base": true, "base_color": null,
		"outline": true, "enhanced_eyes": true, "blush": true,
		"idle_life": true,
	}


func setup(p_prof_id: int, p_config: Dictionary = {}) -> void:
	prof_id = p_prof_id
	config = default_config()
	if PROF_POLISH.has(prof_id):
		for k in PROF_POLISH[prof_id]:
			config[k] = PROF_POLISH[prof_id][k]
	for k in p_config:
		config[k] = p_config[k]
	process_priority = 50  # 在 AnimationPlayer 之後套用四肢姿勢疊加
	_phase = randf() * TAU
	var def: Dictionary = Professions.DATA[prof_id]
	var packed := load("res://" + String(def["model"])) as PackedScene
	if packed == null:
		push_warning("無法載入模型：" + String(def["model"]))
		return
	model = packed.instantiate() as Node3D
	add_child(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim != null:
		# 手動推進動畫，確保四肢姿勢疊加在動畫更新之後套用（不被覆寫）
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	_cache_bones()
	_collect_surfaces()
	_collect_props()
	_build_sockets()
	apply_config()
	play_anim("idle")


func accent_color() -> Color:
	return Professions.DATA[prof_id]["color"]


# ------------------------------------------------------------------ 材質精緻化
func _collect_surfaces() -> void:
	_surface_mats.clear()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null:
				continue
			var role := String(MATERIAL_ROLES.get(mat.resource_name, "other"))
			if mat.resource_name == "Black":
				role = "primary" if prof_id in [0, 3] else "secondary"
			if mat.resource_name == "Shirt" and prof_id in [0, 3, 4, 16]:
				role = "detail"  # 西裝/背心內襯衫不跟主色走
			if mi.name.begins_with("prop_"):
				role = "prop"
			var mesh_scale := 1.0
			var n: Node = mi
			while n != null and n != self:
				if n is Node3D:
					mesh_scale *= (n as Node3D).scale.x
				n = n.get_parent()
			_surface_mats.append({"mesh": mi, "surface": s, "role": role,
				"original": mat.albedo_color, "name": mat.resource_name, "src": mat,
				"mesh_scale": maxf(mesh_scale, 0.001)})


func _polished_material(src: StandardMaterial3D, color: Color, role: String, mesh_scale := 1.0) -> StandardMaterial3D:
	var m := src.duplicate() as StandardMaterial3D
	m.albedo_color = color
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.rim_enabled = true
	m.rim = 0.34
	m.rim_tint = 0.55
	match role:
		"skin":
			m.roughness = 0.55
		"hair", "hat":
			m.roughness = 0.62
		"prop":
			# 金屬道具光澤；水晶類材質給自發光
			if src.resource_name in ["PropGold", "Prop#e9b93a", "Gold"]:
				m.metallic = 0.35
				m.roughness = 0.32
				m.emission_enabled = true
				m.emission = color
				m.emission_energy_multiplier = 0.38
			elif src.resource_name == "PropCrystal":
				m.metallic = 0.1
				m.roughness = 0.15
				m.emission_enabled = true
				m.emission = color
				m.emission_energy_multiplier = 0.55
			else:
				m.roughness = 0.5
		"face":
			m.roughness = 0.4
		_:
			m.roughness = 0.72
	if config.get("outline", true) and role not in ["token", "token_ring", "face", "prop"]:
		var outline := StandardMaterial3D.new()
		outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		outline.albedo_color = Color(0.16, 0.11, 0.09)
		outline.cull_mode = BaseMaterial3D.CULL_FRONT
		outline.grow_enabled = true
		outline.grow_amount = 0.0026 / mesh_scale
		m.next_pass = outline
	else:
		m.next_pass = null
	return m


func _role_color(role: String, original: Color) -> Color:
	var key := ""
	match role:
		"skin": key = "skin_color"
		"hair": key = "hair_color"
		"primary": key = "primary_color"
		"secondary": key = "secondary_color"
		"hat": key = "hat_color"
	if key != "" and config.get(key) != null:
		return config[key]
	return original


func _apply_materials() -> void:
	for entry in _surface_mats:
		var mi: MeshInstance3D = entry["mesh"]
		if not is_instance_valid(mi):
			continue
		var color := _role_color(entry["role"], entry["original"])
		mi.set_surface_override_material(entry["surface"],
			_polished_material(entry["src"], color, entry["role"], entry["mesh_scale"]))


func _collect_props() -> void:
	_prop_nodes.clear()
	for node in model.find_children("prop_*", "Node3D", true, false):
		var prop := node as Node3D
		prop.set_meta("orig_scale", prop.scale)
		_prop_nodes.append(prop)


func _apply_props() -> void:
	for prop in _prop_nodes:
		prop.visible = bool(config.get("prop_visible", true))
		var s := float(config.get("prop_scale", 1.18))
		prop.scale = (prop.get_meta("orig_scale", Vector3.ONE) as Vector3) * s


# ------------------------------------------------------------------ 掛點 sockets
func _skeleton_scale() -> float:
	var result := 1.0
	var n: Node = skeleton
	while n != null and n != self:
		if n is Node3D:
			result *= (n as Node3D).scale.x
		n = n.get_parent()
	return maxf(result, 0.001)


func _bone_socket(socket_name: String, bone_name: String, offset: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.name = "socket_" + socket_name
	if skeleton != null and skeleton.find_bone(bone_name) >= 0:
		var attach := BoneAttachment3D.new()
		attach.bone_name = bone_name
		skeleton.add_child(attach)
		attach.add_child(holder)
		# 骨架全域縮放約 55 倍（模型單位），反縮放讓模組用公尺座標
		var s := _skeleton_scale()
		holder.scale = Vector3.ONE / s
		holder.position = offset / s
	else:
		model.add_child(holder)
		holder.position = offset
	sockets[socket_name] = holder
	return holder


func _build_sockets() -> void:
	sockets.clear()
	# 骨骼：Head / Fist.R / Fist.L / Torso / Hips（原包 23 骨，無手指骨）
	_bone_socket("head_top", "Head", Vector3(0, 0.52, 0))
	_bone_socket("face", "Head", Vector3(0, 0.30, 0.205))
	_bone_socket("hand_r", "Fist.R", Vector3.ZERO)
	_bone_socket("hand_l", "Fist.L", Vector3.ZERO)
	_bone_socket("chest", "Torso", Vector3(0, 0.10, 0.24))
	_bone_socket("back", "Torso", Vector3(0, 0.12, -0.26))
	var foot := Node3D.new()
	foot.name = "socket_foot_fx"
	foot.position = Vector3(0, 0.03, 0)
	add_child(foot)
	sockets["foot_fx"] = foot
	var overhead := Node3D.new()
	overhead.name = "socket_overhead"
	overhead.position = Vector3(0, 2.05, 0)
	add_child(overhead)
	sockets["overhead"] = overhead


func get_socket(socket_name: String) -> Node3D:
	return sockets.get(socket_name, null)


func show_socket_gizmos(duration := 1.2) -> void:
	## 展示掛點位置（調整面板/未來技能動畫對位用），短暫顯示發光小環。
	for key in sockets:
		var holder: Node3D = sockets[key]
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.055
		torus.outer_radius = 0.075
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = accent_color().lightened(0.25)
		mat.emission_enabled = true
		mat.emission = accent_color()
		mat.emission_energy_multiplier = 1.4
		torus.material = mat
		ring.mesh = torus
		holder.add_child(ring)
		var tw := create_tween()
		tw.tween_interval(duration)
		tw.tween_callback(ring.queue_free)


# ------------------------------------------------------------------ 模組零件
func _mat(color: Color, rough := 0.6, metallic := 0.0, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.rim_enabled = true
	m.rim = 0.4
	m.rim_tint = 0.5
	m.roughness = rough
	m.metallic = metallic
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


func _part(parent: Node3D, mesh: Mesh, pos: Vector3, scale: Vector3,
		color: Color, rot := Vector3.ZERO, rough := 0.6) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale
	mi.rotation_degrees = rot
	mi.material_override = _mat(color, rough)
	parent.add_child(mi)
	return mi


func _sphere() -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 24
	s.rings = 16
	return s


func _box() -> BoxMesh:
	return BoxMesh.new()


func _cylinder(top_r: float, bottom_r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bottom_r
	c.height = h
	c.radial_segments = 28
	return c


func _hair_color() -> Color:
	if config.get("hair_color") != null:
		return config["hair_color"]
	for entry in _surface_mats:
		if entry["role"] == "hair":
			return entry["original"]
	return Color(0.25, 0.16, 0.11)


func _rebuild_hair() -> void:
	if _hair_node != null:
		_hair_node.queue_free()
		_hair_node = null
	var style := int(config.get("hair_style", 0))
	if style == 0:
		return
	_hair_node = Node3D.new()
	_hair_node.name = "module_hair"
	get_socket("head_top").add_child(_hair_node)
	var c := _hair_color()
	var light := c.lightened(0.22)
	match style:
		1:  # 瀏海帽：髮蓋 + 三片瀏海 + 側髮
			_part(_hair_node, _sphere(), Vector3(0, 0.02, -0.03), Vector3(0.52, 0.42, 0.52), c)
			for dx in [-0.15, 0.0, 0.15]:
				_part(_hair_node, _sphere(), Vector3(dx, -0.10, 0.19), Vector3(0.20, 0.24, 0.16), light if dx == 0.0 else c)
			for sign in [-1.0, 1.0]:
				_part(_hair_node, _sphere(), Vector3(sign * 0.24, -0.20, 0.02), Vector3(0.15, 0.42, 0.20), c)
		2:  # 尖刺頭
			_part(_hair_node, _sphere(), Vector3(0, 0.0, -0.02), Vector3(0.50, 0.36, 0.50), c)
			for i in 7:
				var a := -0.9 + float(i) * 0.3
				_part(_hair_node, _cylinder(0.0, 0.075, 0.34),
					Vector3(sin(a) * 0.20, 0.22, cos(a) * 0.10 - 0.03),
					Vector3.ONE, light if i % 2 else c, Vector3(cos(a) * 28.0, 0, -sin(a) * 42.0))
		3:  # 馬尾
			_part(_hair_node, _sphere(), Vector3(0, 0.02, -0.03), Vector3(0.52, 0.42, 0.52), c)
			_part(_hair_node, _sphere(), Vector3(0.05, 0.16, -0.22), Vector3(0.16, 0.16, 0.16), accent_color())
			for i in 4:
				var t := float(i) / 3.0
				_part(_hair_node, _sphere(), Vector3(0.08 + 0.10 * t, 0.08 - 0.34 * t, -0.30 - 0.05 * sin(t * PI)),
					Vector3(0.24 - 0.08 * t, 0.34 - 0.10 * t, 0.24 - 0.08 * t), c if i % 2 == 0 else light)
			for dx in [-0.14, 0.02, 0.16]:
				_part(_hair_node, _sphere(), Vector3(dx, -0.09, 0.20), Vector3(0.18, 0.20, 0.14), c)
		4:  # 丸子頭
			_part(_hair_node, _sphere(), Vector3(0, 0.02, -0.03), Vector3(0.52, 0.40, 0.52), c)
			_part(_hair_node, _sphere(), Vector3(0, 0.30, -0.06), Vector3(0.30, 0.28, 0.30), light)
			_part(_hair_node, _sphere(), Vector3(0, -0.08, 0.20), Vector3(0.34, 0.18, 0.14), c)
		5:  # 莫西干
			for i in 6:
				var t := float(i) / 5.0
				_part(_hair_node, _box(), Vector3(0, 0.20 - 0.05 * absf(t - 0.4), 0.16 - 0.34 * t),
					Vector3(0.07, 0.34 - 0.12 * absf(t - 0.4), 0.13), accent_color() if i % 2 else c,
					Vector3(-18.0 + 30.0 * t, 0, 0))


func _rebuild_hat() -> void:
	if _hat_node != null:
		_hat_node.queue_free()
		_hat_node = null
	var style := int(config.get("hat_style", 0))
	if style == 0:
		return
	_hat_node = Node3D.new()
	_hat_node.name = "module_hat"
	get_socket("head_top").add_child(_hat_node)
	var c: Color = config["hat_color"] if config.get("hat_color") != null else accent_color()
	match style:
		1:  # 棒球帽
			_part(_hat_node, _sphere(), Vector3(0, 0.10, -0.02), Vector3(0.52, 0.34, 0.52), c)
			_part(_hat_node, _cylinder(0.20, 0.24, 0.035), Vector3(0, 0.03, 0.30), Vector3(1.15, 1, 1.5), c.darkened(0.12))
			_part(_hat_node, _sphere(), Vector3(0, 0.28, -0.02), Vector3(0.09, 0.07, 0.09), Color.WHITE)
		2:  # 高帽
			_part(_hat_node, _cylinder(0.34, 0.34, 0.04), Vector3(0, 0.10, 0), Vector3.ONE, Color(0.16, 0.14, 0.18))
			_part(_hat_node, _cylinder(0.23, 0.25, 0.42), Vector3(0, 0.32, 0), Vector3.ONE, Color(0.20, 0.17, 0.24))
			_part(_hat_node, _cylinder(0.255, 0.255, 0.09), Vector3(0, 0.16, 0), Vector3.ONE, c)
		3:  # 皇冠
			_part(_hat_node, _cylinder(0.24, 0.27, 0.14), Vector3(0, 0.18, 0), Vector3.ONE, Color(0.95, 0.72, 0.18), Vector3.ZERO, 0.3)
			for i in 6:
				var a := TAU * float(i) / 6.0
				_part(_hat_node, _cylinder(0.0, 0.055, 0.17),
					Vector3(sin(a) * 0.24, 0.32, cos(a) * 0.24), Vector3.ONE, Color(0.98, 0.78, 0.22), Vector3.ZERO, 0.3)
			_part(_hat_node, _sphere(), Vector3(0, 0.19, 0.26), Vector3(0.08, 0.10, 0.05), Color(0.85, 0.20, 0.30), Vector3.ZERO, 0.2)
		4:  # 頭帶
			var torus := TorusMesh.new()
			torus.inner_radius = 0.24
			torus.outer_radius = 0.29
			_part(_hat_node, torus, Vector3(0, 0.08, -0.01), Vector3(1, 1, 1), c)
			_part(_hat_node, _sphere(), Vector3(0.24, 0.10, 0.10), Vector3(0.10, 0.10, 0.10), Color.WHITE)
		5:  # 廚師帽
			_part(_hat_node, _cylinder(0.26, 0.27, 0.16), Vector3(0, 0.16, 0), Vector3.ONE, Color.WHITE)
			for dx in [-0.13, 0.0, 0.13]:
				_part(_hat_node, _sphere(), Vector3(dx, 0.36, 0), Vector3(0.30, 0.30, 0.30), Color.WHITE)
			_part(_hat_node, _sphere(), Vector3(0, 0.44, -0.05), Vector3(0.34, 0.30, 0.34), Color.WHITE)


func _rebuild_face() -> void:
	if _face_node != null:
		_face_node.queue_free()
		_face_node = null
	_eye_nodes.clear()
	_face_node = Node3D.new()
	_face_node.name = "module_face"
	get_socket("face").add_child(_face_node)
	var expr := int(config.get("expression", 0))
	var dark := Color(0.14, 0.10, 0.09)
	# 強化眼睛（白眼+虹膜+高光），覆蓋原實心眼，棋盤距離更讀得到
	if config.get("enhanced_eyes", true):
		for sign in [-1.0, 1.0]:
			var eye := Node3D.new()
			eye.position = Vector3(sign * 0.105, 0.035, 0.035)
			_face_node.add_child(eye)
			_eye_nodes.append(eye)
			if expr == 4:  # 暈眩 X 眼
				for rz in [-42.0, 42.0]:
					_part(eye, _box(), Vector3.ZERO, Vector3(0.085, 0.020, 0.016), dark, Vector3(0, 0, rz))
			elif expr == 1:  # 開心 ^ 眼
				for rz in [-32.0, 32.0]:
					_part(eye, _box(), Vector3(sign * -0.022 if rz < 0 else sign * 0.022, 0.012, 0.01),
						Vector3(0.062, 0.018, 0.016), dark, Vector3(0, 0, rz * sign))
			else:
				var big := 1.35 if expr == 3 else 1.0
				_part(eye, _sphere(), Vector3.ZERO, Vector3(0.085 * big, 0.105 * big, 0.045), Color.WHITE, Vector3.ZERO, 0.35)
				_part(eye, _sphere(), Vector3(0, -0.006, 0.030), Vector3(0.048 * big, 0.066 * big, 0.030),
					Color(0.30, 0.17, 0.09), Vector3.ZERO, 0.3)
				_part(eye, _sphere(), Vector3(-0.014, 0.022, 0.052), Vector3(0.020, 0.026, 0.012), Color.WHITE, Vector3.ZERO, 0.25)
	# 眉毛（表情主導）
	var brow_y := 0.135
	var brow_tilt := 0.0
	match expr:
		1: brow_y = 0.150
		2: brow_tilt = 34.0; brow_y = 0.125
		3: brow_y = 0.170
		4: brow_tilt = -18.0
	for sign in [-1.0, 1.0]:
		_part(_face_node, _box(), Vector3(sign * 0.105, brow_y, 0.045),
			Vector3(0.105, 0.022, 0.020), _hair_color().darkened(0.15),
			Vector3(0, 0, sign * brow_tilt))
	# 嘴型
	match expr:
		0, 1:
			var smile := 1.35 if expr == 1 else 1.0
			for i in 5:
				var t := float(i) / 4.0
				var a := PI * (0.15 + 0.7 * t)
				_part(_face_node, _sphere(),
					Vector3(cos(a) * 0.055 * smile, -0.105 - sin(a) * 0.030 * smile + 0.030, 0.045),
					Vector3(0.030, 0.022, 0.018), Color(0.62, 0.30, 0.26))
		2:
			for i in 5:
				var t := float(i) / 4.0
				var a := PI * (0.15 + 0.7 * t)
				_part(_face_node, _sphere(),
					Vector3(cos(a) * 0.050, -0.135 + sin(a) * 0.028, 0.045),
					Vector3(0.028, 0.020, 0.018), Color(0.55, 0.26, 0.24))
		3:
			_part(_face_node, _sphere(), Vector3(0, -0.115, 0.045), Vector3(0.055, 0.075, 0.035),
				Color(0.45, 0.18, 0.18))
		4:
			for i in 6:
				var a := TAU * float(i) / 6.0
				_part(_face_node, _sphere(), Vector3(cos(a) * 0.032, -0.115 + sin(a) * 0.032, 0.045),
					Vector3(0.024, 0.024, 0.016), Color(0.55, 0.28, 0.26))
	# 腮紅
	if config.get("blush", true):
		for sign in [-1.0, 1.0]:
			var blush := _part(_face_node, _sphere(), Vector3(sign * 0.165, -0.045, 0.030),
				Vector3(0.085, 0.045, 0.030), Color(0.96, 0.62, 0.55), Vector3.ZERO, 0.8)
			(blush.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			(blush.material_override as StandardMaterial3D).albedo_color.a = 0.75


func _rebuild_base() -> void:
	if _base_node != null:
		_base_node.queue_free()
		_base_node = null
	var premium := bool(config.get("premium_base", true))
	for node in model.find_children("token_*", "Node3D", true, false):
		(node as Node3D).visible = not premium
	if not premium:
		return
	_base_node = Node3D.new()
	_base_node.name = "module_premium_base"
	add_child(_base_node)
	var accent: Color = config["base_color"] if config.get("base_color") != null else accent_color()
	_part(_base_node, _cylinder(0.40, 0.45, 0.07), Vector3(0, 0.035, 0), Vector3.ONE, Color(0.23, 0.20, 0.18), Vector3.ZERO, 0.45)
	_part(_base_node, _cylinder(0.34, 0.38, 0.06), Vector3(0, 0.095, 0), Vector3.ONE, Color(0.32, 0.28, 0.25), Vector3.ZERO, 0.4)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.345
	torus.outer_radius = 0.385
	ring.mesh = torus
	ring.position = Vector3(0, 0.125, 0)
	_base_ring_mat = _mat(accent, 0.3, 0.2, 0.85)
	ring.material_override = _base_ring_mat
	_base_node.add_child(ring)
	# 名字牌（前方小牌 + 職業名）
	_part(_base_node, _box(), Vector3(0, 0.075, 0.415), Vector3(0.34, 0.11, 0.035), accent.darkened(0.08), Vector3(-12, 0, 0), 0.4)
	var plate := Label3D.new()
	plate.text = String(Professions.DATA[prof_id]["prof"])
	plate.font_size = 64
	plate.pixel_size = 0.0016
	plate.position = Vector3(0, 0.082, 0.445)
	plate.rotation_degrees.x = -12
	plate.modulate = Color.WHITE
	plate.outline_size = 8
	plate.outline_modulate = Color(0.12, 0.10, 0.09, 0.9)
	_base_node.add_child(plate)


func apply_config() -> void:
	if model == null:
		return
	_apply_materials()
	_apply_props()
	_rebuild_hair()
	_rebuild_hat()
	_rebuild_face()
	_rebuild_base()


func set_option(key: String, value: Variant) -> void:
	config[key] = value
	apply_config()


func config_json() -> String:
	var out := {}
	for k in config:
		var v = config[k]
		out[k] = ("#" + (v as Color).to_html(false)) if v is Color else v
	return JSON.stringify(out, "\t")


# ------------------------------------------------------------------ 動畫 / 生命感
func play_anim(anim_name: String) -> void:
	if anim != null and anim.has_animation(anim_name):
		anim.get_animation(anim_name).loop_mode = \
			Animation.LOOP_LINEAR if anim_name in ["idle", "hop", "ual_Idle", "ual_Walk", "ual_Run", "ual_Victory", "ual_Defeat"] else Animation.LOOP_NONE
		anim.play(anim_name)


func play_clip(anim_name: String, speed := 1.0) -> void:
	## 播放專業片段（UAL 重定向），循環類自動 loop。
	if anim != null and anim.has_animation(anim_name):
		anim.get_animation(anim_name).loop_mode = \
			Animation.LOOP_LINEAR if anim_name in ["idle", "hop", "ual_Idle", "ual_Walk", "ual_Run", "ual_Victory", "ual_Defeat"] else Animation.LOOP_NONE
		anim.play(anim_name, 0.15, speed)


func play_special(opts: Dictionary = {}) -> void:
	## Richman v2：技能動作改播專業片段 ual_Special（取代程序化 FK）。
	## opts: speed / target_pos（轉身面向）/ skip（測試）
	if bool(opts.get("skip", false)) or anim == null or not anim.has_animation("ual_Special"):
		cast_marker.emit(prof_id)
		cast_finished.emit(prof_id)
		return
	var speed := float(opts.get("speed", 1.0))
	if opts.has("target_pos") and model != null:
		var tp: Vector3 = opts["target_pos"]
		var dir := tp - global_position
		if dir.length() > 0.05:
			model.rotation.y = atan2(dir.x, dir.z)
	play_clip("ual_Special", speed)
	var length := anim.get_animation("ual_Special").length / maxf(speed, 0.01)
	# 長片段（跪地維修 5.2s）截到 2.6s 內，避免拖慢節奏
	var wait_t := minf(length, 2.6)
	await get_tree().create_timer(wait_t * 0.55).timeout
	cast_marker.emit(prof_id)
	await get_tree().create_timer(wait_t * 0.45).timeout
	play_clip("ual_Idle")
	cast_finished.emit(prof_id)


func play_dice_throw(speed := 1.35) -> void:
	if anim != null and anim.has_animation("ual_DiceThrow"):
		play_clip("ual_DiceThrow", speed)
		await get_tree().create_timer(anim.get_animation("ual_DiceThrow").length / speed).timeout
		play_clip("ual_Idle")


func _cache_bones() -> void:
	_bone_idx.clear()
	if skeleton == null:
		return
	for bone_name in ["Hips", "Abdomen", "Torso", "Neck", "Head",
			"Shoulder.L", "UpperArm.L", "LowerArm.L", "Fist.L",
			"Shoulder.R", "UpperArm.R", "LowerArm.R", "Fist.R",
			"UpperLeg.L", "LowerLeg.L", "UpperLeg.R", "LowerLeg.R"]:
		var idx := skeleton.find_bone(bone_name)
		if idx >= 0:
			_bone_idx[bone_name] = idx


func skill_action_name() -> String:
	return String(SkillActions.action_for(prof_id).get("name", ""))


func play_cast_preview() -> void:
	## 調整面板預覽：播放該職業四肢技能動作 + 顯示掛點。
	show_socket_gizmos(1.2)
	play_skill_action()


func play_skill_action(opts: Dictionary = {}) -> void:
	## 播放該職業專屬四肢技能動作（預備→施放→收尾），疊加在 idle 之上。
	## opts: speed 速度倍率 / amplitude 幅度倍率 / repeat 重複次數 /
	##       target_pos 目標全域座標（轉身面向目標）/ skip 直接跳過（測試用）
	## 施放幀發 cast_marker，結束發 cast_finished；await 此函數即等動作播完。
	if model == null or skeleton == null:
		cast_marker.emit(prof_id)
		cast_finished.emit(prof_id)
		return
	if bool(opts.get("skip", false)):
		cast_marker.emit(prof_id)
		cast_finished.emit(prof_id)
		return
	if _action_active:
		await cast_finished
		return
	var def: Dictionary = SkillActions.action_for(prof_id)
	_action_keys = def["keys"]
	_action_duration = float(def.get("duration", 1.6))
	_action_marker = float(def.get("marker", 0.55))
	_action_speed = maxf(float(opts.get("speed", 1.0)), 0.05)
	_action_amplitude = clampf(float(opts.get("amplitude", 1.0)), 0.0, 2.0)
	_action_repeat = maxi(int(opts.get("repeat", def.get("repeat", 1))), 1)
	_action_t = 0.0
	_last_offsets.clear()
	_action_marker_fired = false
	_action_paused = false
	_action_active = true
	_casting = true
	_action_base_pos = model.position
	_action_base_rot_y = model.rotation.y
	_action_has_target = opts.has("target_pos")
	if _action_has_target:
		var dir: Vector3 = (opts["target_pos"] as Vector3) - global_position
		dir.y = 0.0
		if dir.length() > 0.05:
			var desired_global_yaw := atan2(dir.x, dir.z)
			_action_target_yaw = desired_global_yaw - global_rotation.y
		else:
			_action_has_target = false
	play_anim("idle")
	await cast_finished


func pose_at_fraction(frac: float, amplitude := 1.0) -> void:
	## 靜態套用技能動作在某時間比例的姿勢（截圖/預覽對位用，不播放）。
	var def: Dictionary = SkillActions.action_for(prof_id)
	_action_keys = def["keys"]
	_action_amplitude = amplitude
	_action_active = true
	_action_paused = true
	_action_t = clampf(frac, 0.0, 1.0) * float(def.get("duration", 1.6))
	_action_duration = float(def.get("duration", 1.6))
	_action_repeat = 1
	_action_base_pos = model.position
	_action_base_rot_y = model.rotation.y
	_action_has_target = false
	_apply_skill_pose(clampf(frac, 0.0, 1.0))


func _pose_at(frac: float) -> Dictionary:
	# 在關鍵幀之間 smoothstep 插值，回傳完整通道表
	var keys := _action_keys
	if keys.is_empty():
		return {}
	var channels := {}
	for key in keys:
		for ch in (key[1] as Dictionary):
			channels[ch] = 0.0
	var t := clampf(frac, 0.0, 1.0)
	var prev: Array = keys[0]
	var next: Array = keys[keys.size() - 1]
	for i in keys.size():
		if float(keys[i][0]) <= t:
			prev = keys[i]
		if float(keys[i][0]) >= t:
			next = keys[i]
			break
	var span := float(next[0]) - float(prev[0])
	var local := 1.0 if span <= 0.0001 else clampf((t - float(prev[0])) / span, 0.0, 1.0)
	local = local * local * (3.0 - 2.0 * local)
	var out := {}
	for ch in channels:
		var a := float((prev[1] as Dictionary).get(ch, 0.0))
		var b := float((next[1] as Dictionary).get(ch, 0.0))
		out[ch] = lerpf(a, b, local)
	return out


func _offset_bone(bone_name: String, euler_deg: Vector3) -> void:
	if not _bone_idx.has(bone_name):
		return
	var idx: int = _bone_idx[bone_name]
	var off := Quaternion(Vector3.RIGHT, deg_to_rad(euler_deg.x)) \
		* Quaternion(Vector3.UP, deg_to_rad(euler_deg.y)) \
		* Quaternion(Vector3.BACK, deg_to_rad(euler_deg.z))
	# anim.advance() 每幀先把骨骼重置為動畫姿勢，再疊加 offset，不會累積
	skeleton.set_bone_pose_rotation(idx, skeleton.get_bone_pose_rotation(idx) * off)
	_last_offsets[bone_name] = off


## 解剖角度上限（v12）：系統層 clamp，資料表寫超過也會被截住。
## 肩：側舉 ≤140°、前舉 -40°(後擺)~150°，且側舉+前舉合成量 ≤150°
##     （兩通道同時大角度疊加會讓上臂繞圈，是 v11「360度轉」的主因）
## 肘：0~140° 不可反折；腕 ≤60°
## 軀幹：前傾總量 -8~20°、扭轉總量 ±20°、側傾總量 ±12°，分配到
##       Hips/Abdomen/Torso 三層（v11 三層各加一次，總量達 60°+ 壓掉脖子）
## 頭：前傾 -20~25° 並反向補償軀幹前傾，頭頸保持自然、不沉進肩膀
## 髖：前擺 ≤90°；膝：0~120°；root_y：-0.10(蹲)~+0.12(跳)，蹲下自動彎膝
const LIMITS := {
	"side_raise": 140.0, "front_raise": 150.0, "back_swing": -40.0,
	"arm_total": 150.0, "elbow": 140.0, "wrist": 60.0,
	"bow_min": -8.0, "bow_max": 20.0, "twist": 20.0, "lean": 12.0,
	"hips_tilt": 10.0, "head_bow_min": -20.0, "head_bow_max": 25.0,
	"head_turn": 35.0, "leg_swing": 60.0, "knee": 120.0,
	"root_down": -0.10, "root_up": 0.12,
}


func _clamp_arm(side_deg: float, front_deg: float) -> Vector2:
	var s := clampf(side_deg, 0.0, LIMITS["side_raise"])
	var f := clampf(front_deg, LIMITS["back_swing"], LIMITS["front_raise"])
	var total := sqrt(s * s + f * f)
	if total > LIMITS["arm_total"]:
		var k: float = LIMITS["arm_total"] / total
		s *= k
		f *= k
	return Vector2(s, f)


func _apply_skill_pose(frac: float) -> void:
	if skeleton == null or model == null:
		return
	var pose := _pose_at(frac)
	var amp := _action_amplitude
	var g := func(ch: String) -> float: return float(pose.get(ch, 0.0)) * amp
	# --- 手臂：解剖 clamp 後才套用；肩骨只給小量跟隨，不再疊加放大 ---
	var arm_r := _clamp_arm(g.call("sr"), g.call("fr"))
	var arm_l := _clamp_arm(g.call("sl"), g.call("fl"))
	var elbow_r := clampf(g.call("br"), 0.0, LIMITS["elbow"])
	var elbow_l := clampf(g.call("bl"), 0.0, LIMITS["elbow"])
	# 語意通道 -> 骨骼軸向（實測：上臂 X=側舉、Z=前舉(右正左負)、前臂 Z=彎曲(右正左負)）
	_offset_bone("UpperArm.R", Vector3(arm_r.x, 0, arm_r.y))
	_offset_bone("UpperArm.L", Vector3(arm_l.x, 0, -arm_l.y))
	_offset_bone("LowerArm.R", Vector3(elbow_r * 0.20, 0, elbow_r))
	_offset_bone("LowerArm.L", Vector3(elbow_l * 0.20, 0, -elbow_l))
	_offset_bone("Fist.R", Vector3(clampf(elbow_r * 0.25, 0.0, LIMITS["wrist"]), 0, 0))
	_offset_bone("Fist.L", Vector3(clampf(elbow_l * 0.25, 0.0, LIMITS["wrist"]), 0, 0))
	_offset_bone("Shoulder.R", Vector3(arm_r.x * 0.08, 0, arm_r.y * 0.05))
	_offset_bone("Shoulder.L", Vector3(arm_l.x * 0.08, 0, -arm_l.y * 0.05))
	# --- 軀幹：總量先 clamp 再分配三層，避免疊加壓掉脖子/扭細體型 ---
	var bow := clampf(g.call("bow"), LIMITS["bow_min"], LIMITS["bow_max"])
	var twist := clampf(g.call("twist"), -LIMITS["twist"], LIMITS["twist"])
	var lean := clampf(g.call("lean"), -LIMITS["lean"], LIMITS["lean"])
	var hips_tilt := clampf(g.call("hips"), 0.0, LIMITS["hips_tilt"])
	_offset_bone("Hips", Vector3(hips_tilt, twist * 0.20, lean * 0.20))
	_offset_bone("Abdomen", Vector3(bow * 0.35, twist * 0.30, lean * 0.30))
	_offset_bone("Torso", Vector3(bow * 0.65, twist * 0.50, lean * 0.50))
	# --- 頭頸：反向補償軀幹前傾/側傾，脖子保持可見、視線自然 ---
	var hbow := clampf(g.call("hbow"), LIMITS["head_bow_min"], LIMITS["head_bow_max"])
	var hturn := clampf(g.call("hturn"), -LIMITS["head_turn"], LIMITS["head_turn"])
	_offset_bone("Neck", Vector3(hbow * 0.30 - bow * 0.25, hturn * 0.35, -lean * 0.20))
	_offset_bone("Head", Vector3(hbow * 0.70 - bow * 0.35, hturn * 0.65, -lean * 0.30))
	# --- 腿：擺動 clamp；蹲下（root_y<0）自動彎膝+髖前屈，不壓縮身體 ---
	var root_y := clampf(float(pose.get("root_y", 0.0)) * amp,
		LIMITS["root_down"], LIMITS["root_up"])
	var crouch := clampf(-root_y / 0.10, 0.0, 1.0)  # 0~1
	var leg_r := clampf(g.call("lgr"), -LIMITS["leg_swing"], LIMITS["leg_swing"])
	var leg_l := clampf(g.call("lgl"), -LIMITS["leg_swing"], LIMITS["leg_swing"])
	# 蹲姿：雙髖前屈（負=向前抬）+ 雙膝彎曲，與原本擺腿取較大者
	var thigh_r := minf(leg_r, -38.0 * crouch) if crouch > 0.05 else leg_r
	var thigh_l := minf(leg_l, -38.0 * crouch) if crouch > 0.05 else leg_l
	_offset_bone("UpperLeg.R", Vector3(0, 0, thigh_r))
	_offset_bone("UpperLeg.L", Vector3(0, 0, thigh_l))
	var knee_r := clampf(absf(leg_r) * 0.45 + 62.0 * crouch, 0.0, LIMITS["knee"])
	var knee_l := clampf(absf(leg_l) * 0.45 + 62.0 * crouch, 0.0, LIMITS["knee"])
	_offset_bone("LowerLeg.R", Vector3(0, 0, -knee_r))
	_offset_bone("LowerLeg.L", Vector3(0, 0, -knee_l))
	# 全身位移/旋轉/面向目標
	var spin := deg_to_rad(float(pose.get("spin", 0.0)))
	var yaw := _action_base_rot_y + spin
	if _action_has_target:
		var face_t := clampf(frac / 0.30, 0.0, 1.0)
		face_t = face_t * face_t * (3.0 - 2.0 * face_t)
		yaw = lerpf(_action_base_rot_y, _action_target_yaw, face_t) + spin
	model.rotation.y = yaw
	model.position.y = _action_base_pos.y + root_y


func _finish_skill_action() -> void:
	_action_keys = [[0.0, {}]]
	_apply_skill_pose(0.0)
	_last_offsets.clear()
	_action_active = false
	_action_paused = false
	_casting = false
	if model != null:
		model.position = _action_base_pos
		model.rotation.y = _action_base_rot_y
	play_anim("idle")
	cast_finished.emit(prof_id)


func _process(delta: float) -> void:
	if model == null:
		return
	if anim != null:
		anim.advance(delta)
	if _action_active:
		if not _action_paused:
			_action_t += delta * _action_speed
			var total := _action_duration * float(_action_repeat)
			if not _action_marker_fired and _action_t >= _action_duration * _action_marker:
				_action_marker_fired = true
				cast_marker.emit(prof_id)
			if _action_t >= total:
				_finish_skill_action()
				return
		var frac := fmod(_action_t, _action_duration) / _action_duration
		_apply_skill_pose(frac)
		return
	if _casting or not config.get("idle_life", true):
		return
	_time += delta
	var t := _time + _phase
	# 呼吸起伏：只做等比微位移，禁止非等比縮放（v11 會讓體型忽胖忽瘦）
	model.scale = _model_base_scale
	model.position.y = sin(t * 2.1) * 0.006
	model.rotation.z = sin(t * 0.9) * 0.012
	# 眨眼（強化眼睛每 ~3.4 秒縮放）
	var blink := fmod(t, 3.4)
	var eye_scale_y := 0.12 if blink > 3.28 else 1.0
	for eye in _eye_nodes:
		if is_instance_valid(eye):
			eye.scale.y = eye_scale_y
	# 底座色環呼吸發光
	if _base_ring_mat != null:
		_base_ring_mat.emission_energy_multiplier = 0.75 + sin(t * 2.4) * 0.30
