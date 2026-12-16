class_name MeshFactory
extends RefCounted
## Procedural toy-city geometry. All models are built from primitive meshes
## with shared cached materials, so the whole board reuses a handful of
## SurfaceMaterials. Asset IDs mirror docs/ART_ASSET_SPEC.md where possible.

const DISTRICT_COLORS := {
	"harbor": Color("#e8634a"), "oldtown": Color("#d9942e"),
	"tech": Color("#2f8fd8"), "arts": Color("#8b5fbf"),
	"green": Color("#4fa65b"), "skyline": Color("#e8b53a"),
}
const DISTRICT_SOFT := {
	"harbor": Color("#f2d7b6"), "oldtown": Color("#8a5a3b"),
	"tech": Color("#b8c4d0"), "arts": Color("#e8c7d8"),
	"green": Color("#f1ead7"), "skyline": Color("#243b55"),
}

const MODEL_DIR := "res://Assets/musebot/board/"

static var _materials: Dictionary = {}
static var _meshes: Dictionary = {}
static var _label_font: SystemFont
static var _scenes: Dictionary = {}

# ------------------------------------------------------------------ GLB assets
## Instantiates a MuseBot board GLB scaled to our 1.8 m tiles and starts its
## looping `ambient` animation (bank coin, airport beacon, mercantile flags...).
static func glb_asset(asset_name: String, scale_factor := 1.0, anim := "ambient") -> Node3D:
	var path := MODEL_DIR + asset_name + ".glb"
	var scene: PackedScene = null
	if _scenes.has(path):
		scene = _scenes[path]
	elif ResourceLoader.exists(path):
		scene = load(path) as PackedScene
		_scenes[path] = scene
	if scene == null:
		return null
	var root := Node3D.new()
	root.name = "GLB_" + asset_name
	var inst := scene.instantiate() as Node3D
	root.add_child(inst)
	if not is_equal_approx(scale_factor, 1.0):
		root.scale = Vector3(scale_factor, scale_factor, scale_factor)
	if anim != "":
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and ap.has_animation(anim):
			var a := ap.get_animation(anim)
			a.loop_mode = Animation.LOOP_LINEAR
			ap.play(anim)
	return root

# ---------------------------------------------------------------- materials
static func material(color: Color, metallic := 0.0, roughness := 0.82,
		emission := Color(0, 0, 0, 0)) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s" % [color.to_html(), metallic, roughness, emission.to_html()]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if emission.a > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = 1.2
	_materials[key] = m
	return m

static func glossy(color: Color) -> StandardMaterial3D:
	return material(color, 0.15, 0.35)

static func gold() -> StandardMaterial3D:
	return material(Color("#e8b53a"), 0.75, 0.32)

static func glass() -> StandardMaterial3D:
	var m := material(Color("#8fc7e8"), 0.2, 0.15)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.62, 0.82, 0.92, 0.55)
	return m

static func window_mat() -> StandardMaterial3D:
	return material(Color("#ffd889"), 0.0, 0.4, Color("#ffc966"))

# ------------------------------------------------------------------ helpers
static func box(size: Vector3, color: Color, pos := Vector3.ZERO,
		rot := Vector3.ZERO, m: Material = null) -> MeshInstance3D:
	var key := "b%s" % str(size)
	var mesh: BoxMesh
	if _meshes.has(key):
		mesh = _meshes[key]
	else:
		mesh = BoxMesh.new()
		mesh.size = size
		_meshes[key] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m if m != null else material(color)
	mi.position = pos
	mi.rotation_degrees = rot
	return mi

static func cylinder(top_r: float, bottom_r: float, height: float, color: Color,
		pos := Vector3.ZERO, segments := 16, m: Material = null) -> MeshInstance3D:
	var key := "c%.3f_%.3f_%.3f_%d" % [top_r, bottom_r, height, segments]
	var mesh: CylinderMesh
	if _meshes.has(key):
		mesh = _meshes[key]
	else:
		mesh = CylinderMesh.new()
		mesh.top_radius = top_r
		mesh.bottom_radius = bottom_r
		mesh.height = height
		mesh.radial_segments = segments
		mesh.rings = 1
		_meshes[key] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m if m != null else material(color)
	mi.position = pos
	return mi

static func sphere(radius: float, color: Color, pos := Vector3.ZERO,
		hemi := false, m: Material = null) -> MeshInstance3D:
	var key := "s%.3f_%s" % [radius, str(hemi)]
	var mesh: SphereMesh
	if _meshes.has(key):
		mesh = _meshes[key]
	else:
		mesh = SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * (1.0 if hemi else 2.0)
		mesh.is_hemisphere = hemi
		mesh.radial_segments = 20
		mesh.rings = hemi if false else 10
		_meshes[key] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m if m != null else material(color)
	mi.position = pos
	return mi

static func prism(size: Vector3, color: Color, pos := Vector3.ZERO,
		rot := Vector3.ZERO, m: Material = null) -> MeshInstance3D:
	var key := "p%s" % str(size)
	var mesh: PrismMesh
	if _meshes.has(key):
		mesh = _meshes[key]
	else:
		mesh = PrismMesh.new()
		mesh.size = size
		_meshes[key] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m if m != null else material(color)
	mi.position = pos
	mi.rotation_degrees = rot
	return mi

static func torus(inner: float, outer: float, color: Color, pos := Vector3.ZERO,
		rot := Vector3.ZERO, m: Material = null) -> MeshInstance3D:
	var key := "t%.3f_%.3f" % [inner, outer]
	var mesh: TorusMesh
	if _meshes.has(key):
		mesh = _meshes[key]
	else:
		mesh = TorusMesh.new()
		mesh.inner_radius = inner
		mesh.outer_radius = outer
		mesh.rings = 24
		mesh.ring_segments = 8
		_meshes[key] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m if m != null else material(color)
	mi.position = pos
	mi.rotation_degrees = rot
	return mi

static func label_font() -> SystemFont:
	if _label_font == null:
		_label_font = SystemFont.new()
		_label_font.font_names = PackedStringArray([
			"Microsoft JhengHei UI", "Microsoft JhengHei", "Noto Sans TC",
			"Yu Gothic UI", "Segoe UI", "Arial",
		])
	return _label_font

static func label3d(text: String, color: Color, pos := Vector3.ZERO, size := 40,
		rot := Vector3.ZERO) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = label_font()
	l.modulate = color
	l.font_size = size
	l.outline_size = 6
	l.outline_modulate = Color(0.1, 0.12, 0.16, 0.85)
	l.pixel_size = 0.004
	l.position = pos
	l.rotation_degrees = rot
	l.no_depth_test = false
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	return l

# ------------------------------------------------------------------- tiles
## Builds one tile slab (1.8 x 0.30 x 1.8, pivot bottom center).
static func tile_slab(tile_type: String, accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "TileSlab"
	var top_colors := {
		"property": Color("#f7efdd"), "chance": Color("#f3d98a"),
		"destiny": Color("#b7a8dd"), "airport": Color("#b9c8d6"),
		"bank": Color("#e7ddc8"), "merchant": Color("#8a6bb5"),
		"jail": Color("#9aa8b5"), "hospital": Color("#f4f2ec"),
		"tax": Color("#d8bf8f"), "rest": Color("#bfd6a8"),
		"island": Color("#ead6a3"), "start": Color("#9fd8d2"),
	}
	var top: Color = top_colors.get(tile_type, Color("#f2e9d6"))
	root.add_child(box(Vector3(1.8, 0.30, 1.8), Color("#d9cbb0"), Vector3(0, 0.15, 0)))
	root.add_child(box(Vector3(1.72, 0.04, 1.72), top, Vector3(0, 0.315, 0)))
	# accent frame on top (district / type colour)
	var frame_col := accent
	var h := 0.335
	for off in [Vector3(0, 0, 0.83), Vector3(0, 0, -0.83)]:
		root.add_child(box(Vector3(1.72, 0.03, 0.08), frame_col, Vector3(off.x, h, off.z)))
	for off in [Vector3(0.83, 0, 0), Vector3(-0.83, 0, 0)]:
		root.add_child(box(Vector3(0.08, 0.03, 1.72), frame_col, Vector3(off.x, h, off.z)))
	match tile_type:
		"tax":
			for i in 3:
				root.add_child(cylinder(0.16, 0.16, 0.07, Color("#e8b53a"), Vector3(0, 0.38 + i * 0.07, 0.15), 16, gold()))
			root.add_child(box(Vector3(0.7, 0.42, 0.55), Color("#d8bf8f"), Vector3(0, 0.52, -0.2)))
		"rest":
			root.add_child(box(Vector3(0.55, 0.08, 0.14), Color("#8a5a3b"), Vector3(0, 0.40, 0.25)))
			root.add_child(box(Vector3(0.55, 0.22, 0.06), Color("#8a5a3b"), Vector3(0, 0.50, 0.31)))
			root.add_child(cylinder(0.03, 0.04, 0.5, Color("#7a5233"), Vector3(0.5, 0.55, -0.3)))
			root.add_child(sphere(0.26, Color("#6fbf7a"), Vector3(0.5, 0.9, -0.3)))
		"start":
			for sx in [-0.55, 0.55]:
				root.add_child(cylinder(0.08, 0.10, 0.75, Color("#e8b53a"), Vector3(sx, 0.68, 0), 10))
			root.add_child(box(Vector3(1.35, 0.18, 0.20), Color("#e8b53a"), Vector3(0, 1.10, 0)))
			root.add_child(prism(Vector3(0.4, 0.22, 0.06), Color("#e8634a"), Vector3(0, 1.24, 0), Vector3(0, 0, 90)))
	return root

# --------------------------------------------------------------- buildings
static func building(level: int, accent: Color, district: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Building"
	if level <= 0:
		return root
	var wall := Color("#f6ecd8").lerp(accent, 0.10)
	var roof := accent
	var trim := Color("#fdf8ec")
	match level:
		1:
			root.add_child(box(Vector3(0.86, 0.42, 0.86), wall, Vector3(0, 0.21, 0)))
			root.add_child(_roof(district, roof, 0.44, 0.55))
			root.add_child(box(Vector3(0.22, 0.26, 0.05), Color("#6b4b33"), Vector3(0, 0.13, 0.44)))
			for sx in [-0.26, 0.26]:
				root.add_child(box(Vector3(0.15, 0.14, 0.04), Color("#ffd889"), Vector3(sx, 0.28, 0.44), Vector3.ZERO, window_mat()))
			root.add_child(box(Vector3(0.92, 0.06, 0.92), trim, Vector3(0, 0.03, 0)))
		2:
			root.add_child(box(Vector3(0.92, 0.72, 0.92), wall, Vector3(0, 0.36, 0)))
			root.add_child(box(Vector3(0.72, 0.40, 0.72), wall.lerp(trim, 0.3), Vector3(0, 0.92, 0)))
			root.add_child(_roof(district, roof, 0.35, 1.30))
			root.add_child(box(Vector3(0.24, 0.30, 0.05), Color("#6b4b33"), Vector3(0, 0.16, 0.47)))
			for i in 3:
				root.add_child(box(Vector3(0.14, 0.16, 0.04), Color("#ffd889"),
					Vector3(-0.28 + i * 0.28, 0.48, 0.47), Vector3.ZERO, window_mat()))
				root.add_child(box(Vector3(0.14, 0.14, 0.04), Color("#ffd889"),
					Vector3(-0.22 + i * 0.22, 0.98, 0.37), Vector3.ZERO, window_mat()))
			root.add_child(box(Vector3(0.98, 0.06, 0.98), trim, Vector3(0, 0.03, 0)))
			root.add_child(box(Vector3(0.52, 0.05, 0.10), roof, Vector3(0, 0.76, 0.52)))
		3:
			root.add_child(box(Vector3(0.88, 1.05, 0.88), wall, Vector3(0, 0.52, 0)))
			root.add_child(box(Vector3(0.68, 0.40, 0.68), wall.lerp(trim, 0.25), Vector3(0, 1.25, 0)))
			root.add_child(_roof(district, roof, 0.30, 1.52))
			root.add_child(box(Vector3(0.26, 0.34, 0.05), Color("#6b4b33"), Vector3(0, 0.18, 0.45)))
			for floor in 3:
				for i in 3:
					root.add_child(box(Vector3(0.12, 0.16, 0.04), Color("#ffd889"),
						Vector3(-0.25 + i * 0.25, 0.30 + floor * 0.30, 0.45), Vector3.ZERO, window_mat()))
			root.add_child(box(Vector3(0.94, 0.06, 0.94), trim, Vector3(0, 0.03, 0)))
			root.add_child(cylinder(0.025, 0.025, 0.30, Color("#7c8791"), Vector3(0.15, 1.72, 0)))
			root.add_child(sphere(0.06, accent, Vector3(0.15, 1.88, 0)))
	return root

static func _roof(district: String, color: Color, width: float, y: float) -> MeshInstance3D:
	match district:
		"tech":
			return box(Vector3(width * 1.5, 0.08, width * 1.5), Color("#b8c4d0"), Vector3(0, y, 0))
		"skyline":
			return prism(Vector3(width * 1.6, 0.28, width * 1.6), color, Vector3(0, y + 0.06, 0))
		"arts":
			return prism(Vector3(width * 1.8, 0.30, width * 1.2), color, Vector3(0, y + 0.06, 0), Vector3(0, 30, 0))
		"harbor":
			return prism(Vector3(width * 1.8, 0.26, width * 1.8), color, Vector3(0, y + 0.05, 0))
		"green":
			return prism(Vector3(width * 1.7, 0.30, width * 1.7), color, Vector3(0, y + 0.06, 0))
		_:
			return prism(Vector3(width * 1.7, 0.24, width * 1.7), color, Vector3(0, y + 0.05, 0))

# --------------------------------------------------------------- landmarks
static func landmark(district: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Landmark_" + district
	var c: Color = DISTRICT_COLORS.get(district, Color("#8b5fbf"))
	var soft: Color = DISTRICT_SOFT.get(district, Color("#e8c7d8"))
	root.add_child(cylinder(0.95, 1.05, 0.10, Color("#e6dcc6"), Vector3(0, 0.05, 0), 24))
	match district:
		"harbor":
			var stripes := [Color("#e8634a"), Color("#f7f1e3")]
			for i in 6:
				root.add_child(cylinder(0.20 - i * 0.022, 0.24 - i * 0.022, 0.26, stripes[i % 2],
					Vector3(-0.35, 0.26 + i * 0.26, -0.1), 14))
			root.add_child(cylinder(0.10, 0.12, 0.12, Color("#ffd27a"), Vector3(-0.35, 1.85, -0.1), 10,
				material(Color("#ffd27a"), 0, 0.5, Color("#ffc45e"))))
			root.add_child(box(Vector3(0.9, 0.14, 0.5), Color("#8a5a3b"), Vector3(0.45, 0.12, 0.25)))
			root.add_child(box(Vector3(0.8, 0.10, 0.14), Color("#f2d7b6"), Vector3(0.45, 0.24, 0.5)))
			root.add_child(prism(Vector3(0.85, 0.35, 0.55), c, Vector3(0.45, 0.36, 0.2)))
		"oldtown":
			root.add_child(box(Vector3(0.7, 1.5, 0.7), Color("#c9a071"), Vector3(0, 0.75, 0)))
			root.add_child(box(Vector3(0.86, 0.16, 0.86), Color("#8a5a3b"), Vector3(0, 1.52, 0)))
			root.add_child(prism(Vector3(1.0, 0.5, 1.0), c, Vector3(0, 1.80, 0)))
			root.add_child(cylinder(0.22, 0.22, 0.06, Color("#f7f1e3"), Vector3(0, 1.15, 0.36), 20))
			root.add_child(box(Vector3(0.04, 0.16, 0.02), Color("#3a2d24"), Vector3(0, 1.19, 0.40)))
			root.add_child(box(Vector3(0.10, 0.04, 0.02), Color("#3a2d24"), Vector3(0.02, 1.15, 0.40)))
			root.add_child(box(Vector3(0.5, 0.4, 0.45), Color("#d9b284"), Vector3(0.62, 0.20, 0.3)))
			root.add_child(prism(Vector3(0.6, 0.22, 0.55), Color("#8a5a3b"), Vector3(0.62, 0.44, 0.3)))
		"tech":
			root.add_child(cylinder(0.28, 0.55, 1.15, Color("#dfe7ee"), Vector3(0, 0.58, 0), 20))
			root.add_child(sphere(0.55, Color("#b8d8f0"), Vector3(0, 1.18, 0), true, glass()))
			root.add_child(torus(0.30, 0.36, c, Vector3(0, 1.22, 0), Vector3(90, 0, 0)))
			root.add_child(cylinder(0.03, 0.03, 0.6, Color("#8a97a3"), Vector3(0, 1.55, 0), 8))
			root.add_child(sphere(0.08, c, Vector3(0, 1.88, 0)))
			root.add_child(box(Vector3(0.26, 0.34, 0.22), Color("#f2f5f8"), Vector3(0.62, 0.17, 0.42)))
			root.add_child(sphere(0.13, Color("#9fd8d2"), Vector3(0.62, 0.40, 0.42)))
			root.add_child(box(Vector3(0.05, 0.16, 0.05), Color("#8a97a3"), Vector3(0.62, 0.50, 0.42)))
		"arts":
			for i in 4:
				root.add_child(box(Vector3(0.42 - i * 0.06, 0.22, 0.42 - i * 0.06),
					[c, soft, Color("#f2e7c9"), c.lerp(Color.WHITE, 0.3)][i],
					Vector3(0, 0.28 + i * 0.24, 0), Vector3(0, 40 * i, 0)))
			root.add_child(box(Vector3(0.9, 0.05, 0.9), Color("#d6c9ad"), Vector3(0, 0.04, 0)))
			root.add_child(box(Vector3(0.06, 0.8, 0.06), Color("#8a5a3b"), Vector3(0.7, 0.42, -0.45)))
			root.add_child(box(Vector3(0.55, 0.42, 0.05), Color("#f7f1e3"), Vector3(0.7, 0.9, -0.45)))
			root.add_child(box(Vector3(0.4, 0.28, 0.03), c, Vector3(0.7, 0.9, -0.41)))
		"green":
			root.add_child(sphere(0.85, Color("#8ccf7a"), Vector3(0, 0.1, 0), true))
			root.add_child(box(Vector3(0.55, 0.42, 0.5), Color("#f1ead7"), Vector3(-0.3, 0.52, 0.2)))
			root.add_child(prism(Vector3(0.68, 0.3, 0.6), Color("#4fa65b"), Vector3(-0.3, 0.72, 0.2)))
			root.add_child(box(Vector3(0.4, 0.3, 0.4), Color("#cfe8de"), Vector3(0.4, 0.5, 0.35), Vector3.ZERO, glass()))
			root.add_child(prism(Vector3(0.46, 0.2, 0.46), Color("#e8e0c8"), Vector3(0.4, 0.74, 0.35)))
			root.add_child(cylinder(0.03, 0.04, 0.35, Color("#7a5233"), Vector3(0.65, 0.36, -0.4)))
			root.add_child(sphere(0.2, Color("#5cb765"), Vector3(0.65, 0.55, -0.4)))
		"skyline":
			var heights := [1.05, 1.65, 1.30]
			for i in 3:
				var h: float = heights[i]
				root.add_child(box(Vector3(0.38, h, 0.38), Color("#3b4d63").lerp(c, 0.12 + i * 0.1),
					Vector3(-0.45 + i * 0.44, h * 0.5, -0.1)))
				for f in int(h / 0.22):
					root.add_child(box(Vector3(0.26, 0.07, 0.04), Color("#ffd889"),
						Vector3(-0.45 + i * 0.44, 0.18 + f * 0.22, 0.10)))
				root.add_child(box(Vector3(0.42, 0.05, 0.42), c, Vector3(-0.45 + i * 0.44, h + 0.03, -0.1)))
			root.add_child(sphere(0.16, Color("#dfe9f2"), Vector3(0.0, 1.82, 0.1), false, glass()))
			root.add_child(cylinder(0.02, 0.02, 0.4, Color("#8a97a3"), Vector3(0.0, 1.62, 0.1), 6))
	return root

# --------------------------------------------------------------- facilities
static func facility(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Facility_" + kind
	match kind:
		"airport":
			root.add_child(box(Vector3(1.3, 0.35, 0.7), Color("#e8eef2"), Vector3(0, 0.18, -0.35)))
			root.add_child(box(Vector3(1.35, 0.06, 0.75), Color("#2f8fd8"), Vector3(0, 0.38, -0.35)))
			root.add_child(cylinder(0.08, 0.1, 0.55, Color("#c3ccd4"), Vector3(0.45, 0.5, -0.4), 10))
			root.add_child(box(Vector3(0.28, 0.14, 0.24), Color("#8fc7e8"), Vector3(0.45, 0.82, -0.4), Vector3.ZERO, glass()))
			root.add_child(box(Vector3(1.55, 0.02, 0.55), Color("#5c6873"), Vector3(0, 0.315, 0.45)))
			for i in 4:
				root.add_child(box(Vector3(0.24, 0.02, 0.04), Color("#f6f2e8"), Vector3(-0.5 + i * 0.33, 0.33, 0.45)))
		"bank":
			root.add_child(box(Vector3(1.2, 0.55, 0.85), Color("#e9dfc9"), Vector3(0, 0.28, -0.1)))
			for i in 4:
				root.add_child(cylinder(0.06, 0.07, 0.5, Color("#f7f1e3"), Vector3(-0.45 + i * 0.3, 0.5, 0.3), 10))
			root.add_child(box(Vector3(1.3, 0.14, 0.6), Color("#f7f1e3"), Vector3(0, 0.82, 0.15)))
			root.add_child(prism(Vector3(1.25, 0.3, 0.7), Color("#d9cba8"), Vector3(0, 0.99, 0.15)))
			root.add_child(sphere(0.14, Color("#e8b53a"), Vector3(0, 0.92, 0.5), false, gold()))
		"merchant":
			for sx in [-0.65, 0.65]:
				root.add_child(cylinder(0.04, 0.05, 0.9, Color("#4a3358"), Vector3(sx, 0.45, 0.35), 8))
			root.add_child(prism(Vector3(1.5, 0.55, 1.2), Color("#7a54a8"), Vector3(0, 0.82, 0.15)))
			for i in 3:
				root.add_child(box(Vector3(1.45 - i * 0.02, 0.16, 0.02), [Color("#f2c65a"), Color("#e8634a"), Color("#f2c65a")][i],
					Vector3(0, 0.86, 0.78 - i * 0.11)))
			root.add_child(box(Vector3(0.5, 0.3, 0.35), Color("#7a5233"), Vector3(0, 0.33, 0.3)))
			root.add_child(box(Vector3(0.52, 0.06, 0.37), Color("#e8b53a"), Vector3(0, 0.50, 0.3)))
			for sx in [-0.55, 0.55]:
				root.add_child(sphere(0.08, Color("#ffcf6b"), Vector3(sx, 1.0, 0.7), false,
					material(Color("#ffcf6b"), 0, 0.4, Color("#ffb347"))))
		"hospital":
			root.add_child(box(Vector3(1.2, 0.85, 0.9), Color("#fbf8f1"), Vector3(0, 0.42, -0.15)))
			root.add_child(box(Vector3(0.34, 0.10, 0.05), Color("#d9483b"), Vector3(0, 0.66, 0.31)))
			root.add_child(box(Vector3(0.10, 0.34, 0.05), Color("#d9483b"), Vector3(0, 0.66, 0.31)))
			root.add_child(box(Vector3(0.5, 0.06, 0.5), Color("#b8d8f0"), Vector3(0.35, 0.88, -0.1), Vector3.ZERO, glass()))
			root.add_child(box(Vector3(0.55, 0.22, 0.3), Color("#e04a3a"), Vector3(-0.35, 0.36, 0.45)))
			root.add_child(box(Vector3(0.3, 0.15, 0.2), Color("#f6f2e8"), Vector3(-0.35, 0.50, 0.45)))
		"jail":
			root.add_child(box(Vector3(1.25, 0.45, 0.9), Color("#8a97a3"), Vector3(0, 0.22, -0.2)))
			for i in 5:
				root.add_child(cylinder(0.025, 0.025, 0.55, Color("#4d5964"), Vector3(-0.45 + i * 0.225, 0.62, 0.28)))
			root.add_child(box(Vector3(1.2, 0.06, 0.06), Color("#4d5964"), Vector3(0, 0.9, 0.28)))
			root.add_child(box(Vector3(0.22, 0.18, 0.22), Color("#6d7b88"), Vector3(-0.55, 1.0, -0.4)))
			root.add_child(prism(Vector3(0.32, 0.18, 0.32), Color("#4d5964"), Vector3(-0.55, 1.18, -0.4)))
		"island":
			root.add_child(sphere(0.8, Color("#e8d49a"), Vector3(0, 0.15, 0), true))
			root.add_child(box(Vector3(0.6, 0.18, 0.35), Color("#8a5a3b"), Vector3(0.15, 0.42, 0.25), Vector3(0, 20, 0)))
			root.add_child(cylinder(0.05, 0.07, 1.0, Color("#7a5233"), Vector3(-0.15, 0.65, -0.2), 8))
			for a in [0.0, 120.0, 240.0]:
				root.add_child(prism(Vector3(0.7, 0.07, 0.26), Color("#3f8c4a"),
					Vector3(-0.15, 1.12, -0.2), Vector3(0, a, 20)))
			root.add_child(cylinder(0.14, 0.18, 0.25, Color("#8a5a3b"), Vector3(-0.5, 0.28, 0.35), 8))
		"tax":
			root.add_child(box(Vector3(1.0, 0.6, 0.8), Color("#d8bf8f"), Vector3(0, 0.3, -0.15)))
			for i in 4:
				root.add_child(cylinder(0.06, 0.06, 0.42, Color("#f2e7cf"), Vector3(-0.36 + i * 0.24, 0.5, 0.3), 8))
			root.add_child(box(Vector3(1.05, 0.12, 0.55), Color("#f2e7cf"), Vector3(0, 0.75, 0.1)))
			root.add_child(prism(Vector3(1.0, 0.25, 0.6), Color("#c9a95e"), Vector3(0, 0.92, 0.1)))
			for i in 4:
				root.add_child(cylinder(0.12, 0.12, 0.05, Color("#e8b53a"), Vector3(0.5, 0.34 + i * 0.05, 0.35), 14, gold()))
		"rest":
			root.add_child(box(Vector3(0.9, 0.08, 0.2), Color("#8a5a3b"), Vector3(-0.1, 0.36, 0.35)))
			root.add_child(box(Vector3(0.9, 0.25, 0.06), Color("#8a5a3b"), Vector3(-0.1, 0.48, 0.45)))
			root.add_child(cylinder(0.04, 0.05, 0.9, Color("#7a5233"), Vector3(-0.55, 0.45, -0.4), 8))
			root.add_child(sphere(0.32, Color("#6fbf7a"), Vector3(-0.55, 0.95, -0.4)))
			root.add_child(cylinder(0.04, 0.05, 0.9, Color("#7a5233"), Vector3(0.55, 0.45, -0.3), 8))
			root.add_child(prism(Vector3(0.65, 0.18, 0.65), Color("#e8634a"), Vector3(0.55, 0.92, -0.3)))
		"start":
			for sx in [-0.55, 0.55]:
				root.add_child(cylinder(0.09, 0.11, 0.95, Color("#e8b53a"), Vector3(sx, 0.48, 0), 10))
			root.add_child(box(Vector3(1.35, 0.22, 0.22), Color("#e8b53a"), Vector3(0, 1.05, 0)))
			root.add_child(prism(Vector3(0.5, 0.26, 0.08), Color("#e8634a"), Vector3(0, 1.28, 0), Vector3(0, 0, 90)))
			root.add_child(torus(0.32, 0.42, Color("#2f8fd8"), Vector3(0, 1.05, 0.2), Vector3(90, 0, 0)))
	return root

# ------------------------------------------------------------- decoration
static func decoration(kind: String) -> Node3D:
	var root := Node3D.new()
	match kind:
		"tree_a":
			root.add_child(cylinder(0.05, 0.07, 0.6, Color("#7a5233"), Vector3(0, 0.3, 0), 8))
			root.add_child(sphere(0.34, Color("#4fa65b"), Vector3(0, 0.75, 0)))
		"tree_b":
			root.add_child(cylinder(0.04, 0.06, 0.45, Color("#7a5233"), Vector3(0, 0.22, 0), 8))
			root.add_child(prism(Vector3(0.6, 0.55, 0.6), Color("#3f8c4a"), Vector3(0, 0.72, 0)))
		"lamp":
			root.add_child(cylinder(0.03, 0.05, 0.95, Color("#3d4b59"), Vector3(0, 0.48, 0), 8))
			root.add_child(sphere(0.12, Color("#ffe6a8"), Vector3(0, 1.0, 0), false,
				material(Color("#ffe6a8"), 0, 0.4, Color("#ffcf6b"))))
		"bench":
			root.add_child(box(Vector3(0.7, 0.06, 0.22), Color("#8a5a3b"), Vector3(0, 0.28, 0)))
			root.add_child(box(Vector3(0.7, 0.22, 0.05), Color("#8a5a3b"), Vector3(0, 0.38, 0.1)))
			for sx in [-0.28, 0.28]:
				root.add_child(box(Vector3(0.06, 0.26, 0.2), Color("#5c6873"), Vector3(sx, 0.13, 0)))
		"fountain":
			root.add_child(cylinder(0.6, 0.7, 0.18, Color("#d6c9ad"), Vector3(0, 0.09, 0), 20))
			root.add_child(cylinder(0.5, 0.55, 0.05, Color("#7fc4dc"), Vector3(0, 0.18, 0), 20))
			root.add_child(cylinder(0.07, 0.1, 0.45, Color("#d6c9ad"), Vector3(0, 0.38, 0), 10))
			root.add_child(sphere(0.16, Color("#a8dcee"), Vector3(0, 0.62, 0), false, glass()))
		"bush":
			root.add_child(sphere(0.24, Color("#5cb765"), Vector3(0, 0.2, 0), true))
			root.add_child(sphere(0.18, Color("#4fa65b"), Vector3(0.2, 0.16, 0.1), true))
	return root

# ------------------------------------------------------------------ props
static func owner_flag(color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "OwnerFlag"
	root.add_child(cylinder(0.015, 0.02, 0.62, Color("#8a6a48"), Vector3(0, 0.31, 0), 6))
	var cloth := box(Vector3(0.26, 0.18, 0.02), color, Vector3(0.14, 0.52, 0))
	cloth.name = "FlagCloth"
	root.add_child(cloth)
	return root

static func selection_ring(color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "SelectionRing"
	var m := material(color, 0.0, 0.4, color)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(color.r, color.g, color.b, 0.55)
	root.add_child(torus(0.62, 0.76, color, Vector3(0, 0.015, 0), Vector3(0, 0, 0), m))
	root.visible = false
	return root

static func level_pips(level: int, color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "LevelPips"
	for i in level:
		root.add_child(box(Vector3(0.12, 0.05, 0.12), color, Vector3(-0.2 + i * 0.2, 0.03, 0)))
	return root

static func mortgage_sign() -> Node3D:
	var root := Node3D.new()
	root.name = "MortgageSign"
	root.add_child(box(Vector3(0.05, 0.4, 0.05), Color("#6b4b33"), Vector3(0, 0.2, 0)))
	root.add_child(box(Vector3(0.34, 0.24, 0.03), Color("#8f9aa5"), Vector3(0, 0.3, 0)))
	root.add_child(box(Vector3(0.24, 0.04, 0.04), Color("#d9483b"), Vector3(0, 0.32, 0.02), Vector3(0, 0, 45)))
	return root

# ------------------------------------------------------------------- dice
static func dice(body: Color, pip: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Dice"
	root.add_child(box(Vector3(0.34, 0.34, 0.34), body, Vector3.ZERO, Vector3.ZERO, glossy(body)))
	var face_defs := [
		[1, Vector3.RIGHT, Vector3.BACK, Vector3.UP],
		[6, Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
		[2, Vector3.UP, Vector3.RIGHT, Vector3.BACK],
		[5, Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
		[3, Vector3.BACK, Vector3.RIGHT, Vector3.UP],
		[4, Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
	]
	var a := 0.088
	var layouts := {
		1: [Vector2(0, 0)],
		2: [Vector2(-a, -a), Vector2(a, a)],
		3: [Vector2(-a, -a), Vector2(0, 0), Vector2(a, a)],
		4: [Vector2(-a, -a), Vector2(-a, a), Vector2(a, -a), Vector2(a, a)],
		5: [Vector2(-a, -a), Vector2(-a, a), Vector2(0, 0), Vector2(a, -a), Vector2(a, a)],
		6: [Vector2(-a, -a), Vector2(-a, 0), Vector2(-a, a), Vector2(a, -a), Vector2(a, 0), Vector2(a, a)],
	}
	for fd in face_defs:
		var value: int = fd[0]
		var n: Vector3 = fd[1]
		var u: Vector3 = fd[2]
		var v: Vector3 = fd[3]
		for p in layouts[value]:
			var pos: Vector3 = n * 0.172 + u * p.x + v * p.y
			var pip_mesh := cylinder(0.028, 0.028, 0.018, pip, pos, 10)
			# orient the disc so its +Y axis follows the face normal
			pip_mesh.basis = Basis(Quaternion(Vector3.UP, n))
			root.add_child(pip_mesh)
	root.set_meta("faces", {1: Vector3.RIGHT, 6: Vector3.LEFT, 2: Vector3.UP, 5: Vector3.DOWN,
		3: Vector3.BACK, 4: Vector3.FORWARD})
	return root

static func face_up_basis(face_normal: Vector3) -> Basis:
	return Basis(Quaternion(face_normal, Vector3.UP))

# ------------------------------------------------------------------ plane
static func plane() -> Node3D:
	var root := Node3D.new()
	root.name = "VehiclePlane"
	var body := cylinder(0.16, 0.22, 1.4, Color("#f6f2e8"), Vector3(0, 0.25, 0), 10)
	body.rotation_degrees = Vector3(90, 0, 0)
	root.add_child(body)
	root.add_child(sphere(0.16, Color("#8fc7e8"), Vector3(0, 0.28, -0.45), false, glass()))
	root.add_child(box(Vector3(2.4, 0.06, 0.5), Color("#e8634a"), Vector3(0, 0.16, 0.05)))
	root.add_child(box(Vector3(0.1, 0.1, 0.5), Color("#f6f2e8"), Vector3(0, 0.34, 0.62)))
	root.add_child(box(Vector3(0.7, 0.05, 0.18), Color("#f6f2e8"), Vector3(0, 0.34, 0.66)))
	var propeller := cylinder(0.04, 0.04, 0.2, Color("#3d4b59"), Vector3(0, 0.25, -0.78), 6)
	propeller.rotation_degrees = Vector3(90, 0, 0)
	propeller.name = "Prop_Propeller"
	root.add_child(propeller)
	root.add_child(box(Vector3(0.5, 0.02, 0.08), Color("#3d4b59"), Vector3(0, 0.25, -0.86)))
	root.add_child(box(Vector3(0.06, 0.18, 0.04), Color("#3d4b59"), Vector3(0.22, 0.34, -0.66)))
	root.add_child(box(Vector3(0.06, 0.18, 0.04), Color("#3d4b59"), Vector3(-0.22, 0.34, -0.66)))
	root.add_child(box(Vector3(0.3, 0.03, 0.08), Color("#3d4b59"), Vector3(0.38, 0.39, -0.68)))
	root.add_child(box(Vector3(0.3, 0.03, 0.08), Color("#3d4b59"), Vector3(-0.38, 0.39, -0.68)))
	return root

# ------------------------------------------------------------------ pawn
static func pawn_base(color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "PawnBase"
	root.add_child(cylinder(0.34, 0.38, 0.05, color, Vector3(0, 0.025, 0), 24, glossy(color)))
	root.add_child(torus(0.30, 0.36, Color(color.r, color.g, color.b, 0.9), Vector3(0, 0.06, 0)))
	return root

static func color_ring(color: Color, y: float) -> Node3D:
	var root := Node3D.new()
	root.name = "PlayerColorRing"
	root.add_child(torus(0.24, 0.29, color, Vector3(0, y, 0), Vector3(90, 0, 0)))
	return root
