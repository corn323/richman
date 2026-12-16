class_name CameraRig
extends Camera3D
## Smooth 3/4 isometric orbit camera.

const MIN_PITCH := -82.0
const MAX_PITCH := -18.0
const MIN_DISTANCE := 5.0
const MAX_DISTANCE := 170.0

var focus := Vector3.ZERO
var yaw := 45.0
var pitch := -52.0
var distance := 85.0
var follow_node: Node3D

var _target_focus := Vector3.ZERO
var _target_yaw := 45.0
var _target_pitch := -52.0
var _target_distance := 85.0
var _dragging := false
var _menu_mode := false
var _menu_time := 0.0
var _follow_enabled := true

func _ready() -> void:
	projection = Camera3D.PROJECTION_PERSPECTIVE
	fov = 42.0
	near = 0.2
	far = 800.0
	_apply_instant()

func _apply_instant() -> void:
	focus = _target_focus
	yaw = _target_yaw
	pitch = _target_pitch
	distance = _target_distance
	_update_transform()

func set_menu_mode(enabled: bool) -> void:
	_menu_mode = enabled
	_menu_time = 0.0
	if enabled:
		_target_focus = Vector3(0, 0.4, 0)
		_target_pitch = -42.0
		_target_distance = 105.0

func set_follow_enabled(enabled: bool) -> void:
	_follow_enabled = enabled

func set_follow_node(node: Node3D) -> void:
	follow_node = node
	if node != null and _follow_enabled and _target_distance > 20.0:
		_target_distance = 12.0

func focus_on(world_pos: Vector3, zoom := -1.0) -> void:
	_target_focus = Vector3(world_pos.x, world_pos.y * 0.4, world_pos.z)
	if zoom > 0.0:
		_target_distance = clampf(zoom, MIN_DISTANCE, MAX_DISTANCE)

func reset_view() -> void:
	_target_focus = Vector3.ZERO
	_target_yaw = 45.0
	_target_pitch = -52.0
	_target_distance = 85.0
	follow_node = null

func _process(delta: float) -> void:
	if _menu_mode:
		_menu_time += delta
		_target_yaw = 45.0 + sin(_menu_time * 0.12) * 35.0
	elif _follow_enabled and is_instance_valid(follow_node):
		var fp := follow_node.global_position
		_target_focus = Vector3(fp.x, fp.y * 0.4, fp.z)
		if _target_distance > 20.0:
			_target_distance = 12.0
	var speed := 1.0 - pow(0.0008, delta)
	focus = focus.lerp(_target_focus, speed)
	yaw = lerp_angle(deg_to_rad(yaw), deg_to_rad(_target_yaw), speed)
	yaw = rad_to_deg(yaw)
	pitch = lerpf(pitch, _target_pitch, speed)
	distance = lerpf(distance, _target_distance, speed)
	_update_transform()

func _update_transform() -> void:
	var y := deg_to_rad(yaw)
	var p := deg_to_rad(pitch)
	var offset := Vector3(cos(y) * cos(p), -sin(p), sin(y) * cos(p)) * distance
	position = focus + offset
	look_at(focus, Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_distance = clampf(_target_distance - 2.0, MIN_DISTANCE, MAX_DISTANCE)
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_distance = clampf(_target_distance + 2.0, MIN_DISTANCE, MAX_DISTANCE)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_target_yaw -= mm.relative.x * 0.25
		_target_pitch = clampf(_target_pitch - mm.relative.y * 0.18, MIN_PITCH, MAX_PITCH)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.physical_keycode == KEY_R:
			reset_view()
			get_viewport().set_input_as_handled()
		elif key.pressed and not key.echo and key.physical_keycode == KEY_T:
			_follow_enabled = not _follow_enabled
			if _follow_enabled and is_instance_valid(follow_node):
				_target_distance = 11.0
			get_viewport().set_input_as_handled()
