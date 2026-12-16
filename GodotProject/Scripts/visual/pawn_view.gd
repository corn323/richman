class_name PawnView
extends Node3D
## One player token. Loads the 24 MuseBot skeletal character GLBs, normalises
## them to the board scale with feet on the tile surface and plays their
## bundled UAL animations (ual_Idle / ual_Walk / ual_Run / ual_Victory /
## ual_Defeat / ual_DiceThrow / ual_Special).

const TARGET_HEIGHT := 1.36
const CHARACTER_DIR := "res://Assets/characters/"
const LOOP_CLIPS: Array[String] = ["ual_Idle", "ual_Walk", "ual_Run", "ual_Victory", "ual_Special"]

var player_id: int = 0
var color: Color = Color.WHITE
var asset_id: String = ""
var _visual: Node3D
var _model_root: Node3D
var _anim: AnimationPlayer
var _tween: Tween
var _loaded: bool = false
var _facing: Vector3 = Vector3(0, 0, -1)

func setup(p_player_id: int, p_asset_id: String, p_color: Color) -> void:
	player_id = p_player_id
	asset_id = p_asset_id
	color = p_color
	name = "Pawn_%d_%s" % [player_id, asset_id]
	_build_base()
	_load_model()

func _build_base() -> void:
	var base := MeshFactory.pawn_base(color)
	base.name = "Base"
	add_child(base)

func _load_model() -> void:
	if _model_root != null:
		_model_root.queue_free()
		_model_root = null
	_loaded = false
	var path := CHARACTER_DIR + asset_id + ".glb"
	var scene: PackedScene = null
	if ResourceLoader.exists(path):
		scene = load(path) as PackedScene
	_model_root = Node3D.new()
	_model_root.name = "Model"
	add_child(_model_root)
	if scene != null:
		var inst := scene.instantiate() as Node3D
		inst.rotation.y = PI
		_model_root.add_child(inst)
		_normalize(inst)
		_anim = _find_animation_player(inst)
		if _anim != null:
			_prepare_animations()
			_play_anim("ual_Idle", 1.0)
		_loaded = true
	else:
		_build_placeholder()
	_add_color_ring()
	_start_idle()

func _build_placeholder() -> void:
	var body := MeshFactory.cylinder(0.18, 0.26, 0.75, color, Vector3(0, 0.55, 0), 12)
	_model_root.add_child(body)
	_model_root.add_child(MeshFactory.sphere(0.30, color.lerp(Color.WHITE, 0.35), Vector3(0, 1.15, 0)))
	_model_root.add_child(MeshFactory.box(Vector3(0.5, 0.08, 0.5), color.darkened(0.2), Vector3(0, 0.04, 0)))
	_model_root.add_child(MeshFactory.label3d("?", Color.WHITE, Vector3(0, 1.18, 0.32), 48))

func _normalize(inst: Node3D) -> void:
	var aabb := _compute_aabb(inst)
	if aabb.size.y <= 0.0001:
		return
	var s := TARGET_HEIGHT / aabb.size.y
	inst.scale = Vector3(s, s, s)
	# recompute in local space of _model_root after scaling
	var aabb2 := _compute_aabb(inst)
	inst.position.y -= aabb2.position.y
	inst.position.x -= aabb2.position.x + aabb2.size.x * 0.5
	inst.position.z -= aabb2.position.z + aabb2.size.z * 0.5

func _compute_aabb(root: Node) -> AABB:
	var result := AABB()
	var first := true
	for mi in _collect_meshes(root):
		var box: AABB = mi.get_aabb()
		var xf: Transform3D = mi.global_transform
		var world := xf * box
		if first:
			result = world
			first = false
		else:
			result = result.merge(world)
	if first:
		return AABB()
	# transform back into _model_root space
	if _model_root != null:
		result = _model_root.global_transform.affine_inverse() * result
	return result

func _collect_meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		out.append_array(_collect_meshes(child))
	return out

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null

func _prepare_animations() -> void:
	for clip in _anim.get_animation_list():
		var anim := _anim.get_animation(clip)
		if anim == null:
			continue
		if clip in LOOP_CLIPS:
			anim.loop_mode = Animation.LOOP_LINEAR
		else:
			anim.loop_mode = Animation.LOOP_NONE

func _play_anim(clip: String, speed := 1.0) -> void:
	if _anim == null:
		return
	if not _anim.has_animation(clip):
		if clip == "ual_Idle" and _anim.has_animation("idle"):
			_anim.play("idle", 0.12, 1.0)
		return
	_anim.play(clip, 0.12, speed)

func _clip_duration(clip: String, fallback: float) -> float:
	if _anim != null and _anim.has_animation(clip):
		return _anim.get_animation(clip).length
	return fallback

func _add_color_ring() -> void:
	var ring := MeshFactory.color_ring(color, 0.05)
	ring.name = "ColorRing"
	add_child(ring)

# ------------------------------------------------------------------ facing
func face_towards(dir: Vector3) -> void:
	if dir.length() < 0.001:
		return
	_facing = dir.normalized()
	rotation.y = atan2(-_facing.x, -_facing.z)

func set_tile_position(pos: Vector3, instant := false) -> void:
	if instant:
		position = pos
	else:
		var tw := create_tween()
		tw.tween_property(self, "position", pos, 0.25)

# ------------------------------------------------------------------ anims
func _start_idle() -> void:
	_play_anim("ual_Idle", 1.0)

func _kill_action_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

func _reset_model_root() -> void:
	if _model_root != null:
		_model_root.position = Vector3.ZERO
		_model_root.rotation = Vector3.ZERO
		_model_root.scale = Vector3.ONE

## Natural walk: feet stay on the ground line between start/target (the
## walk cycle supplies the bob), facing the travel direction, walk-clip
## playback rate matched to the travel duration so stride cadence follows
## distance/speed. No vertical hop arc, no sway, no squash-and-stretch.
func walk_to(target: Vector3, duration := 0.35) -> void:
	_kill_action_tween()
	_reset_model_root()
	var start := position
	var dir := target - start
	face_towards(Vector3(dir.x, 0, dir.z))
	var dist := Vector2(dir.x, dir.z).length()
	var dur := maxf(duration, 0.12)
	var clip_len := _clip_duration("ual_Walk", 0.9)
	var rate := clampf(clip_len / dur, 0.55, 2.4)
	if dist > 0.01:
		_play_anim("ual_Walk", rate)
	else:
		_play_anim("ual_Idle", 1.0)
	_tween = create_tween()
	_tween.tween_property(self, "position", target, dur)
	_tween.tween_callback(func() -> void:
		position = target
		rotation.z = 0.0
		_play_anim("ual_Idle", 1.0))

## Legacy name kept for callers; now walks instead of hopping.
func hop_to(target: Vector3, duration := 0.30, arc := 0.55) -> void:
	walk_to(target, duration)

func land_bounce() -> void:
	_kill_action_tween()
	_reset_model_root()
	_play_anim("ual_Idle", 1.0)

func play_emote(kind: String) -> void:
	_kill_action_tween()
	_reset_model_root()
	_tween = create_tween()
	match kind:
		"victory":
			_play_anim("ual_Victory", 1.0)
			_tween.tween_property(_model_root, "scale", Vector3(1.06, 1.06, 1.06), 0.16)
			_tween.tween_property(_model_root, "scale", Vector3.ONE, 0.24)
			_tween.tween_interval(maxf(_clip_duration("ual_Victory", 1.0) - 0.4, 0.4))
			_tween.tween_callback(func() -> void:
				_reset_model_root()
				_play_anim("ual_Idle", 1.0))
		"defeat":
			_play_anim("ual_Defeat", 1.0)
			_tween.tween_interval(clampf(_clip_duration("ual_Defeat", 1.6), 0.9, 1.8))
			_tween.tween_callback(func() -> void: _play_anim("ual_Idle", 1.0))
		"cast":
			_play_anim("ual_Special", 1.0)
			_tween.tween_property(_model_root, "position:y", 0.12, 0.16).set_trans(Tween.TRANS_QUAD)
			_tween.tween_property(_model_root, "position:y", 0.0, 0.20).set_trans(Tween.TRANS_BOUNCE)
			var extra := maxf(clampf(_clip_duration("ual_Special", 1.2), 0.5, 1.6) - 0.36, 0.1)
			_tween.tween_interval(extra)
			_tween.tween_callback(func() -> void: _play_anim("ual_Idle", 1.0))
		"dice_throw":
			_play_anim("ual_DiceThrow", 1.25)
			_tween.tween_interval(clampf(_clip_duration("ual_DiceThrow", 1.0) / 1.25, 0.5, 1.2))
			_tween.tween_callback(func() -> void: _play_anim("ual_Idle", 1.0))
		"detained":
			_play_anim("ual_Idle", 1.0)
			_tween.set_loops(3)
			_tween.tween_property(_model_root, "rotation:y", 0.25, 0.12)
			_tween.tween_property(_model_root, "rotation:y", -0.25, 0.12)
			_tween.tween_property(_model_root, "rotation:y", 0.0, 0.10)
		"money":
			_tween.tween_property(_model_root, "scale", Vector3(1.12, 1.12, 1.12), 0.12)
			_tween.tween_property(_model_root, "scale", Vector3.ONE, 0.16)

func is_model_loaded() -> bool:
	return _loaded
