class_name CameraRig
extends Camera3D
## Smooth 3/4 orbit camera.
##
## Controls (single consistent scheme, no conflicts):
## - Left click: pick tiles/objects (handled by Main, not here).
## - Right-drag: orbit (yaw/pitch).
## - Middle-drag: pan across the board (suspends follow until re-engaged).
## - Wheel: zoom.
## - R: reset to the whole-board overview.
## - F: focus the acting player (handled by Main via focus_player action).
## T is NOT used here (it opens Trade). Follow is controlled by the
## AppSettings "camera_follow" value via set_follow_enabled().

const MIN_PITCH := -82.0
const MAX_PITCH := -18.0
const MIN_DISTANCE := 5.0
const MAX_DISTANCE := 170.0
const OVERVIEW_DISTANCE := 85.0
const FOLLOW_MIN_DISTANCE := 16.0
const FOLLOW_MAX_DISTANCE := 34.0
const BOARD_FOCUS_RADIUS := 95.0

var focus := Vector3.ZERO
var yaw := 45.0
var pitch := -52.0
var distance := OVERVIEW_DISTANCE
var follow_node: Node3D

var _target_focus := Vector3.ZERO
var _target_yaw := 45.0
var _target_pitch := -52.0
var _target_distance := OVERVIEW_DISTANCE
var _drag_mode := "" # "", "rotate", "pan"
var _menu_mode := false
var _menu_time := 0.0
var _follow_enabled := true
var _follow_suspended := false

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

func is_follow_enabled() -> bool:
	return _follow_enabled

func set_follow_enabled(enabled: bool) -> void:
	_follow_enabled = enabled
	if enabled:
		_follow_suspended = false

## Track `node` as the follow subject. Manual zoom is never overridden:
## with engage=true the distance is only clamped into the readable
## follow band [16, 34] (overview 85 eases to 34, very close eases to 16).
func set_follow_node(node: Node3D, engage := false, force := false) -> void:
	if node != follow_node or force:
		_follow_suspended = false
	follow_node = node
	if engage and _follow_enabled and not _menu_mode and node != null:
		_target_distance = clampf(_target_distance, FOLLOW_MIN_DISTANCE, FOLLOW_MAX_DISTANCE)

## Stop tracking until a new follow subject / F / settings re-engage.
## Used by "locate on board" so the camera stays where the player asked.
func suspend_follow() -> void:
	_follow_suspended = true

func focus_on(world_pos: Vector3, zoom := -1.0) -> void:
	_target_focus = _clamp_focus(Vector3(world_pos.x, world_pos.y * 0.4, world_pos.z))
	if zoom > 0.0:
		_target_distance = clampf(zoom, MIN_DISTANCE, MAX_DISTANCE)

func reset_view() -> void:
	_target_focus = Vector3.ZERO
	_target_yaw = 45.0
	_target_pitch = -52.0
	_target_distance = OVERVIEW_DISTANCE
	follow_node = null
	_follow_suspended = false

func _clamp_focus(p: Vector3) -> Vector3:
	var flat := Vector2(p.x, p.z)
	var len := flat.length()
	if len > BOARD_FOCUS_RADIUS and len > 0.001:
		flat = flat / len * BOARD_FOCUS_RADIUS
		p.x = flat.x
		p.z = flat.y
	return p

func _process(delta: float) -> void:
	if _menu_mode:
		_menu_time += delta
		_target_yaw = 45.0 + sin(_menu_time * 0.12) * 35.0
	elif _follow_enabled and not _follow_suspended and is_instance_valid(follow_node):
		var fp := follow_node.global_position
		_target_focus = _clamp_focus(Vector3(fp.x, fp.y * 0.4, fp.z))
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
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_drag_mode = "rotate" if mb.pressed else ""
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_drag_mode = "pan" if mb.pressed else ""
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_distance = clampf(_target_distance * 0.9, MIN_DISTANCE, MAX_DISTANCE)
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_distance = clampf(_target_distance * 1.11, MIN_DISTANCE, MAX_DISTANCE)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _drag_mode != "":
		var mm := event as InputEventMouseMotion
		if _drag_mode == "rotate":
			_target_yaw -= mm.relative.x * 0.25
			_target_pitch = clampf(_target_pitch - mm.relative.y * 0.18, MIN_PITCH, MAX_PITCH)
		else:
			_pan_by(mm.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.physical_keycode == KEY_R and not _menu_mode:
			reset_view()
			get_viewport().set_input_as_handled()

func _pan_by(relative: Vector2) -> void:
	if relative.length() < 0.01:
		return
	var right := global_transform.basis.x
	right.y = 0.0
	if right.length() < 0.001:
		right = Vector3.RIGHT
	right = right.normalized()
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.001:
		fwd = Vector3(0, 0, -1)
	fwd = fwd.normalized()
	var s := _target_distance * 0.0016
	_target_focus = _clamp_focus(_target_focus - right * relative.x * s - fwd * relative.y * s)
	_follow_suspended = true
