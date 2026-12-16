extends Node
## Richman app controller: 3D board + UI + Core session wiring.
## Core is loaded from Scripts/core at runtime; if it is not there yet the
## presentation still runs (menus, board backdrop, character browser) and
## shows a clear localized error instead of crashing.

enum AppState { MENU, NEW_GAME, PLAYING, PAUSED, GAME_OVER }

const SESSION_PATH := "res://Scripts/core/game_session.gd"
const DATA_LOADER_PATH := "res://Scripts/data/data_loader.gd"
const AI_PATH := "res://Scripts/ai/ai_controller.gd"
const SCREEN_DIR := "artifacts/screens"

var app_state: AppState = AppState.MENU
var board: BoardView
var camera: CameraRig
var hud: GameHud
var main_menu: MainMenu
var new_game: NewGameScreen
var pause_menu: PauseMenu
var game_over: GameOverScreen
var panels: GamePanels
var animator: EventAnimator
var _ui_root: Control
var _world: Node3D

var data = null
var session = null
var core_ready := false
var data_ready := false
var _session_script: GDScript
var _data_loader: GDScript
var _ai_script: GDScript
var _busy := false
var _ai_running := false
var _paused := false
var _follow_pid := -2
var _selected_tile := -1
var _demo_mode := false
var _captured: Dictionary = {}

# --------------------------------------------------------------------- boot
func _ready() -> void:
	print("Richman presentation booting (Godot %s)" % Engine.get_version_info().get("string", "?"))
	_build_world()
	_build_ui()
	_load_core()
	_load_data()
	_enter_menu()
	L.language_changed.connect(_on_language_changed)
	var args := OS.get_cmdline_user_args()
	if args.has("--capture"):
		_run_capture()
	elif args.has("--shot-menu"):
		_shot_menu_only()
	elif args.has("--benchmark"):
		_run_benchmark()

func _build_world() -> void:
	_world = Node3D.new()
	_world.name = "World"
	add_child(_world)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _make_environment()
	_world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 0.9
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_max_distance = 160.0
	_world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.rotation_degrees = Vector3(-32, 140, 0)
	fill.light_energy = 0.12
	fill.light_color = Color(0.78, 0.88, 1.0)
	fill.shadow_enabled = false
	_world.add_child(fill)
	board = BoardView.new()
	_world.add_child(board)
	camera = CameraRig.new()
	camera.name = "CameraRig"
	_world.add_child(camera)
	camera.make_current()

func _make_environment() -> Environment:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#4D9EEB")
	sky_mat.sky_horizon_color = Color("#D1E8F5")
	sky_mat.ground_bottom_color = Color("#3f7fa0")
	sky_mat.ground_horizon_color = Color("#D1E8F5")
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dfe8f2")
	env.ambient_light_energy = 0.35
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.16
	env.adjustment_contrast = 1.05
	env.adjustment_brightness = 1.0
	env.fog_enabled = false
	return env

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "UILayer"
	add_child(layer)
	_ui_root = Control.new()
	_ui_root.name = "UIRoot"
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.theme = UiTheme.build()
	layer.add_child(_ui_root)

	hud = GameHud.new()
	_ui_root.add_child(hud)
	main_menu = MainMenu.new()
	_ui_root.add_child(main_menu)
	new_game = NewGameScreen.new()
	new_game.visible = false
	_ui_root.add_child(new_game)
	pause_menu = PauseMenu.new()
	_ui_root.add_child(pause_menu)
	game_over = GameOverScreen.new()
	_ui_root.add_child(game_over)
	panels = GamePanels.new()
	_ui_root.add_child(panels)

	animator = EventAnimator.new()
	animator.name = "EventAnimator"
	add_child(animator)
	animator.card_shown.connect(_on_card_shown)
	animator.focus_requested.connect(func(pos: Vector3) -> void:
		if AppSettings.get_value("camera_follow", true):
			camera.focus_on(pos))
	animator.follow_pawn_requested.connect(func(pawn: Node3D) -> void:
		if pawn != null:
			# Engage only clamps distance into the readable follow band.
			camera.set_follow_node(pawn, true))
	animator.queue_started.connect(func() -> void: hud.set_animating(true))
	animator.queue_finished.connect(func() -> void: hud.set_animating(false))
	AppSettings.setting_changed.connect(_on_setting_changed)

	main_menu.new_game_pressed.connect(_show_new_game)
	main_menu.continue_pressed.connect(func() -> void: _load_slot("autosave"))
	main_menu.load_pressed.connect(func() -> void: panels.open("load"))
	main_menu.settings_pressed.connect(func() -> void: panels.open("settings"))
	main_menu.quit_pressed.connect(func() -> void: get_tree().quit())

	new_game.back_pressed.connect(_enter_menu)
	new_game.start_pressed.connect(_start_game)
	new_game.character_preview.connect(func(cid: String) -> void:
		board.set_preview_character(cid, data))

	pause_menu.resume_pressed.connect(_resume)
	pause_menu.save_pressed.connect(func() -> void: panels.open("save", session.state if session != null else {}))
	pause_menu.load_pressed.connect(func() -> void: panels.open("load"))
	pause_menu.settings_pressed.connect(func() -> void: panels.open("settings"))
	pause_menu.main_menu_pressed.connect(_enter_menu)

	game_over.play_again_pressed.connect(_show_new_game)
	game_over.main_menu_pressed.connect(_enter_menu)

	hud.action_requested.connect(_on_hud_action)
	hud.pause_requested.connect(_open_pause)
	panels.focus_tile_requested.connect(_on_focus_tile)
	panels.command_requested.connect(_execute_command)
	panels.save_requested.connect(_save_slot)
	panels.load_requested.connect(_load_slot)
	panels.delete_requested.connect(_delete_slot)

	panels.setup(null, null)

func _load_core() -> void:
	_session_script = _load_script(SESSION_PATH)
	_data_loader = _load_script(DATA_LOADER_PATH)
	_ai_script = _load_script(AI_PATH)
	core_ready = _session_script != null
	if not core_ready:
		push_warning("Core not ready: %s missing" % SESSION_PATH)

func _load_script(path: String) -> GDScript:
	if ResourceLoader.exists(path):
		return load(path) as GDScript
	return null

func _load_data() -> void:
	data = null
	data_ready = false
	if _data_loader != null:
		data = _data_loader.load_game_data()
		data_ready = data != null
		if data != null:
			var errs: Variant = DataAccess.field(data, "errors", [])
			if errs is Array and not (errs as Array).is_empty():
				push_warning("GameData validation errors: %s" % str(errs))
	if not data_ready:
		push_warning("GameData not available; menus fall back to raw Data JSON")

# -------------------------------------------------------------------- menu
func _enter_menu() -> void:
	app_state = AppState.MENU
	session = null
	_paused = false
	if not board.is_built():
		board.build(data)
	hud.visible = false
	hud.set_ai_thinking(false)
	pause_menu.close()
	game_over.close()
	panels.close()
	new_game.visible = false
	main_menu.visible = true
	main_menu.set_continue_enabled(SaveManager.has_autosave())
	board.show_menu_showcase(data)
	board.clear_preview()
	camera.set_menu_mode(true)
	camera.set_follow_enabled(false)
	hud.clear_log()

func _show_new_game() -> void:
	app_state = AppState.NEW_GAME
	main_menu.visible = false
	game_over.close()
	pause_menu.close()
	panels.close()
	var table := _character_table()
	new_game.setup(table["characters"], table["order"], data)
	new_game.visible = true
	camera.set_menu_mode(false)
	camera.focus_on(Vector3(0, 0.3, 0), 100)
	board.show_menu_showcase(data)

func _character_table() -> Dictionary:
	var chars := {}
	var order: Array = []
	if data != null:
		var d: Variant = DataAccess.field(data, "characters", {})
		if d is Dictionary:
			for k in (d as Dictionary).keys():
				chars[str(k)] = d[k]
		var ordered: Variant = DataAccess.field(data, "character_order", [])
		if ordered is Array:
			for cid in ordered:
				if chars.has(str(cid)):
					order.append(str(cid))
		if order.is_empty():
			order = chars.keys()
	if chars.is_empty():
		var raw := _read_data_json("characters.json")
		for c in raw.get("characters", []):
			var cid := str(c.get("id", ""))
			if cid != "":
				chars[cid] = c
				order.append(cid)
	return {"characters": chars, "order": order}

func _read_data_json(file: String) -> Dictionary:
	var path := "res://Data/" + file
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}

# ------------------------------------------------------------------- game
func _start_game(config: Dictionary) -> void:
	if not core_ready:
		_toast(L.t("ui.core_missing_title") + "  " + L.t("newgame.core_needed"))
		return
	if not data_ready:
		_toast(L.t("error.data_missing"))
		return
	session = _session_script.new_game(config, data)
	if session == null:
		_toast(L.t("error.invalid_params"))
		return
	_enter_playing()

func _enter_playing() -> void:
	app_state = AppState.PLAYING
	_paused = false
	main_menu.visible = false
	new_game.visible = false
	pause_menu.close()
	game_over.close()
	panels.close()
	board.clear_preview()
	hud.visible = true
	hud.setup(session)
	hud.clear_log()
	animator.setup(board, hud, data)
	animator.set_player_names(_player_names())
	panels.setup(session, data)
	var state: Dictionary = session.state
	var players: Array = state.get("players", [])
	var cids: Array = []
	for p in players:
		cids.append(str(p.get("character_id", "agent")))
	board.setup_pawns(players.size(), cids, data)
	board.sync_state(state, data)
	hud.refresh(state, session.get_legal_commands(0))
	camera.set_menu_mode(false)
	camera.set_follow_enabled(bool(AppSettings.get_value("camera_follow", true)))
	if not players.is_empty():
		# Opening view: whole-board overview centred on the island.
		# Follow engages (distance clamp) on the first roll / handoff.
		camera.reset_view()
		camera.focus_on(Vector3.ZERO, 105.0)
		camera.set_follow_node(null)
		_follow_pid = _acting_player(state)
	_maybe_open_decision()
	_maybe_run_ai()

func _player_names() -> Dictionary:
	var names := {}
	if session == null:
		return names
	var players: Array = session.state.get("players", [])
	for p in players:
		var pid := int(p.get("id", 0))
		var nk := str(p.get("name_key", ""))
		if nk != "" and L.has_key(nk):
			names[pid] = L.t(nk)
		else:
			names[pid] = L.t("character.%s.name" % str(p.get("character_id", "agent")))
	return names

## instant=true: snap pawns to Core positions and update the follow
## subject (load / post-animation correction). instant=false: update
## buildings/HUD only, pawn transforms and follow subject stay put so
## the animator walks pawns from their pre-command positions.
func _sync_presentation(instant := true) -> void:
	if session == null:
		return
	var st: Dictionary = session.state
	board.sync_state(st, data, instant)
	hud.refresh(st, session.get_legal_commands(0))
	animator.set_player_names(_player_names())
	if instant:
		_update_follow_after_sync()

func _update_follow_after_sync() -> void:
	if session == null or camera == null or board == null:
		return
	var actor := _acting_player(session.state)
	var pawn = board.pawn_at(actor)
	if pawn != null:
		camera.set_follow_node(pawn, actor != _follow_pid)
	_follow_pid = actor

func _on_setting_changed(key: String, value: Variant) -> void:
	if key == "camera_follow":
		camera.set_follow_enabled(bool(value))
		if bool(value):
			_follow_pid = -2
			_update_follow_after_sync()
	elif key == "anim_speed":
		animator.speed = float(value)

func _on_focus_tile(tile_index: int) -> void:
	if tile_index < 0 or tile_index >= board.tile_positions.size():
		return
	board.select_tile(tile_index)
	camera.suspend_follow()
	camera.focus_on(board.tile_positions[tile_index], 18.0)

func _execute_command(cmd: Dictionary) -> void:
	if session == null or cmd.is_empty():
		return
	if _busy or animator.is_playing() or app_state != AppState.PLAYING:
		return
	# Stale decision signals (an old decision_id from a previous window)
	# never reach Core and never disturb the window now on screen.
	if str(cmd.get("type", "")) == "resolve_decision":
		var pend_now = session.state.get("pending", null)
		if not (pend_now is Dictionary) or int(cmd.get("decision_id", -1)) != int((pend_now as Dictionary).get("decision_id", -1)):
			return
	_busy = true
	var result: Dictionary = session.execute(cmd)
	if not bool(result.get("ok", false)):
		_busy = false
		_toast_error(str(result.get("error", "")))
		return
	var events: Array = result.get("events", [])
	# Close the resolved decision window(s) by id the moment Core confirms
	# the resolution — before any movement animation plays — so the player
	# never sees a spent choice lingering (or clickable) during the walk.
	for rid in _resolved_decision_ids(events):
		panels.close_decision(int(rid))
	animator.speed = AppSettings.anim_speed()
	# Pawns stay at their pre-command spots until the animator walks them.
	_sync_presentation(false)
	await animator.play(events, _demo_mode)
	_sync_presentation(true)
	_busy = false
	_finish_action()

## decision_ids confirmed resolved by an event batch (DecisionResolved).
func _resolved_decision_ids(events: Array) -> Array:
	var out: Array = []
	for ev in events:
		if ev is Dictionary and str((ev as Dictionary).get("type", "")) == "DecisionResolved":
			out.append(int((ev as Dictionary).get("decision_id", -1)))
	return out

func _finish_action() -> void:
	if session == null:
		return
	var st: Dictionary = session.state
	if str(st.get("phase", "")) == "finished":
		_show_game_over()
		return
	_reconcile_panels_after_action()
	_maybe_open_decision()
	_maybe_run_ai()
	_autosave()

## Keeps an open panel in sync by decision_id, never by panel name: the
## same pending decision refreshes in place; a resolved/stale window is
## closed (by its own id); informational panels refresh with fresh state.
func _reconcile_panels_after_action() -> void:
	if panels == null or session == null:
		return
	if panels.is_decision_open():
		if panels.reconcile_decision(session.state):
			panels.state = session.state
			panels.reopen()
		return
	if panels.is_open():
		panels.state = session.state
		panels.reopen()

func _maybe_open_decision() -> void:
	if _demo_mode:
		return
	if session == null or panels == null:
		return
	if animator.is_playing():
		return
	var pending = session.state.get("pending", null)
	if not (pending is Dictionary) or int((pending as Dictionary).get("player_id", -1)) != 0:
		return
	var did := int((pending as Dictionary).get("decision_id", -1))
	if panels.is_decision_open(did):
		return
	# A fresh decision (possibly chained in the same move) gets a fresh
	# window bound to its own decision_id.
	panels.open_decision(session.state)

# --------------------------------------------------------------------- AI
func _maybe_run_ai() -> void:
	if _demo_mode:
		return
	if _ai_running or session == null or app_state != AppState.PLAYING:
		return
	if _ai_script == null:
		return
	var st: Dictionary = session.state
	if str(st.get("phase", "")) == "finished":
		return
	var actor := _acting_player(st)
	var players: Array = st.get("players", [])
	if actor < 0 or actor >= players.size():
		return
	if bool(players[actor].get("is_human", false)):
		return
	_run_ai_loop()

func _acting_player(st: Dictionary) -> int:
	var pending = st.get("pending", null)
	if pending is Dictionary:
		return int(pending.get("player_id", -1))
	return int(st.get("current_player_index", -1))

func _run_ai_loop() -> void:
	_ai_running = true
	var guard := 0
	while app_state == AppState.PLAYING and guard < 600:
		guard += 1
		while _paused:
			await get_tree().create_timer(0.2).timeout
			if app_state != AppState.PLAYING:
				break
		if app_state != AppState.PLAYING:
			break
		if animator.is_playing():
			await get_tree().create_timer(0.1).timeout
			continue
		var st: Dictionary = session.state
		if str(st.get("phase", "")) == "finished":
			break
		var actor := _acting_player(st)
		var players: Array = st.get("players", [])
		if actor < 0 or actor >= players.size() or bool(players[actor].get("is_human", false)):
			break
		var ai_name: String = str(_player_names().get(actor, "AI"))
		hud.set_ai_thinking(true, ai_name)
		await get_tree().create_timer(0.45).timeout
		var cmd: Dictionary = _ai_script.choose_command(session, actor)
		if cmd is Dictionary and str(cmd.get("type", "")) == "end_turn" and _ai_script.has_method("choose_trade"):
			var trade: Dictionary = _ai_script.choose_trade(session, actor)
			if trade is Dictionary and not trade.is_empty():
				cmd = trade
		if not (cmd is Dictionary) or cmd.is_empty():
			push_warning("AiController returned no command for player %d" % actor)
			break
		var result: Dictionary = session.execute(cmd)
		if not bool(result.get("ok", false)):
			push_warning("AI command failed: %s -> %s" % [str(cmd), str(result.get("error", ""))])
			break
		# AI-resolved decisions close their window by id too; no panel for
		# an AI decision is ever left behind.
		for rid in _resolved_decision_ids(result.get("events", [])):
			panels.close_decision(int(rid))
		animator.speed = AppSettings.anim_speed()
		_sync_presentation(false)
		await animator.play(result.get("events", []))
		_sync_presentation(true)
		await get_tree().create_timer(0.25).timeout
	hud.set_ai_thinking(false)
	_ai_running = false
	if session != null and app_state == AppState.PLAYING:
		if str(session.state.get("phase", "")) == "finished":
			_show_game_over()
		else:
			_maybe_open_decision()
			_autosave()

# -------------------------------------------------------------------- HUD
func _on_hud_action(action: String, cmd: Dictionary) -> void:
	if session == null:
		return
	match action:
		"roll_dice", "end_turn":
			await _execute_command(cmd)
		"assets":
			var pend = session.state.get("pending", null)
			if pend is Dictionary and int(pend.get("player_id", -1)) == 0:
				return
			panels.open("assets", session.state)
		"bank":
			panels.open("bank", session.state)
		"merchant":
			panels.open("merchant", session.state)
		"trade":
			panels.open("trade", session.state)
		"skill":
			panels.open("skill", session.state)
		"item":
			panels.open("item", session.state)
		"property":
			var tile := _selected_tile
			if tile < 0:
				var p: Array = session.state.get("players", [])
				if not p.is_empty():
					tile = int(p[0].get("position", 0))
			panels.open("property", session.state, {"tile_index": tile})
		"pause":
			_open_pause()

func _on_card_shown(card_id: String, deck: String) -> void:
	if session == null:
		return
	var pending = session.state.get("pending", null)
	# A choice card is a decision: show it through the decision window
	# (bound to its decision_id) instead of an informational card panel
	# that _finish_action would later have to guess-close by name.
	if pending is Dictionary and str((pending as Dictionary).get("type", "")) == "card_choice" \
			and int((pending as Dictionary).get("player_id", -1)) == 0:
		panels.open_decision(session.state)
		return
	# Never overwrite a decision window that is already on screen.
	if panels.is_decision_open():
		return
	panels.open("card", session.state, {"card_id": card_id, "deck": deck})

func _on_tile_selected(tile_index: int) -> void:
	_selected_tile = tile_index
	board.select_tile(tile_index)
	if session != null:
		panels.open("property", session.state, {"tile_index": tile_index})

# ------------------------------------------------------------------ pause
func _open_pause() -> void:
	if app_state != AppState.PLAYING:
		return
	_paused = true
	pause_menu.open()

func _resume() -> void:
	_paused = false
	pause_menu.close()

# --------------------------------------------------------------- save/load
func _save_slot(slot: String) -> void:
	if session == null:
		return
	var err := SaveManager.save_session(session, slot)
	if err != "":
		_toast(L.t("save.error.corrupt"))
		return
	_toast(L.t("save.saved"))
	if slot == "autosave":
		main_menu.set_continue_enabled(true)
	panels.reopen()

func _load_slot(slot: String) -> void:
	var res := SaveManager.read_slot(slot)
	if not bool(res.get("ok", false)):
		var err := str(res.get("error", "corrupt"))
		_toast(L.t("save.error.%s" % err))
		return
	if not core_ready:
		_toast(L.t("save.error.core"))
		return
	var new_session = _session_script.from_state(res["state"], data)
	if new_session == null or str(new_session.load_error) != "":
		_toast(L.t("save.error.invalid"))
		return
	session = new_session
	panels.close()
	_enter_playing()
	_toast(L.t("save.loaded"))

func _delete_slot(slot: String) -> void:
	SaveManager.delete_slot(slot)
	panels.reopen()

func _autosave() -> void:
	if session == null or animator.is_playing():
		return
	var st: Dictionary = session.state
	if st.is_empty() or str(st.get("phase", "")) == "finished":
		return
	SaveManager.save_session(session, "autosave")
	main_menu.set_continue_enabled(true)

# ------------------------------------------------------------- game over
func _show_game_over() -> void:
	if session == null:
		return
	app_state = AppState.GAME_OVER
	hud.set_ai_thinking(false)
	panels.close()
	pause_menu.close()
	game_over.show_result(session.state, session)
	camera.set_follow_enabled(false)
	camera.focus_on(Vector3(0, 0.3, 0), 110)

# ------------------------------------------------------------------ input
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if panels.is_open():
			# Never dismiss a panel that is waiting for a decision choice.
			if not panels.is_modal_decision():
				panels.close()
		elif app_state == AppState.PLAYING:
			if _paused:
				_resume()
			else:
				_open_pause()
		get_viewport().set_input_as_handled()
		return
	if app_state != AppState.PLAYING or _paused:
		return
	# Camera focus stays available during panels/animations.
	if event.is_action_pressed("focus_player"):
		if session != null:
			var actor := _acting_player(session.state)
			var pawn = board.pawn_at(actor)
			if pawn != null:
				camera.set_follow_node(pawn, true, true)
				camera.focus_on(pawn.position, 24.0)
				_follow_pid = actor
		get_viewport().set_input_as_handled()
		return
	if panels.is_open() or _busy:
		return
	if event.is_action_pressed("roll_dice"):
		var cmd := _find_legal("roll_dice")
		if not cmd.is_empty():
			_execute_command(cmd)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("end_turn"):
		var cmd2 := _find_legal("end_turn")
		if not cmd2.is_empty():
			_execute_command(cmd2)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_bank"):
		panels.open("bank", session.state)
	elif event.is_action_pressed("open_trade"):
		panels.open("trade", session.state)
	elif event.is_action_pressed("open_assets"):
		var pend = session.state.get("pending", null)
		if not (pend is Dictionary and int(pend.get("player_id", -1)) == 0):
			panels.open("assets", session.state)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_try_pick_tile(mb.position)

func _try_pick_tile(screen_pos: Vector2) -> void:
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	# Per-tile ground heights (48-tile terrain), not one fixed plane.
	var ti := board.tile_at_ray(from, dir)
	if ti >= 0:
		_on_tile_selected(ti)

func _find_legal(type: String) -> Dictionary:
	if session == null or not session.has_method("get_legal_commands"):
		return {}
	for cmd in session.get_legal_commands(0):
		if str(cmd.get("type", "")) == type:
			return cmd
	return {}

## Capture/test helper: finds an RNG state whose next two dice are (a, b)
## (same xorshift search as the core tests) so fork scenarios are stable.
func _force_dice_pair(sess, a: int, b: int) -> void:
	var x := 1
	for cand in range(1, 400000):
		var y := cand
		y ^= (y << 13) & 0xFFFFFFFF
		y ^= (y >> 17)
		y ^= (y << 7) & 0xFFFFFFFF
		var d1 := y % 6 + 1
		y ^= (y << 13) & 0xFFFFFFFF
		y ^= (y >> 17)
		y ^= (y << 7) & 0xFFFFFFFF
		var d2 := y % 6 + 1
		if d1 == a and d2 == b:
			x = cand
			break
	sess.state["rng_state"] = x

## Finds a Button under `node` carrying meta key == value (capture drives
## the real fork route buttons instead of fabricating commands).
func _find_button_by_meta(node: Node, key: String, value: Variant) -> Button:
	if node is Button and (node as Button).has_meta(key) and (node as Button).get_meta(key) == value:
		return node as Button
	for c in node.get_children():
		var found := _find_button_by_meta(c, key, value)
		if found != null:
			return found
	return null

# ------------------------------------------------------------------ toast
func _toast(text: String) -> void:
	if _ui_root == null:
		return
	var panel := PanelContainer.new()
	panel.theme_type_variation = "ToastPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -300
	panel.offset_right = 300
	panel.offset_top = -150
	panel.offset_bottom = -104
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.theme_type_variation = "LightLabel"
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(label)
	_ui_root.add_child(panel)
	var tw := create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(panel, "modulate:a", 0.0, 0.5)
	tw.tween_callback(panel.queue_free)

func _toast_error(code: String) -> void:
	var key := "error.%s" % code
	var text := L.t(key) if L.has_key(key) else code
	_toast(text)

# -------------------------------------------------------------- language
func _on_language_changed(_lang: String) -> void:
	main_menu.retranslate()
	pause_menu.retranslate()
	if new_game.visible:
		new_game.retranslate()
	if hud.visible and session != null:
		hud.retranslate(session.state)
	board.retranslate_labels()
	if panels.is_open():
		panels.reopen()
	if app_state == AppState.GAME_OVER and session != null:
		game_over.show_result(session.state, session)

# --------------------------------------------------------------- capture
func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var base := ProjectSettings.globalize_path("res://")
	var dir := base.path_join("..").path_join(SCREEN_DIR).simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(shot_name + ".png")
	var err := img.save_png(path)
	print("capture: %s -> %s (err=%d)" % [shot_name, path, err])

func _run_benchmark() -> void:
	print("benchmark mode: warming up")
	if DisplayServer.get_name() != "headless":
		# Measure at a true 1080p framebuffer (the windowed default is 720p).
		DisplayServer.window_set_size(Vector2i(1920, 1080))
	var scene_desc := "menu showcase (decorative 3D board)"
	if core_ready and data_ready:
		# Measure the real gameplay scene (3D board + HUD) with the AI paused,
		# so render load is stable and reproducible.
		_demo_mode = true
		_start_game({"player_count": 2, "human_index": 0, "character_ids": ["agent", "banker"],
			"difficulty": "normal", "seed": 20261216})
		scene_desc = "gameplay (3D board + HUD, 2 players, AI paused)"
	await get_tree().create_timer(1.0).timeout
	var samples: Array[float] = []
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000:
		await get_tree().process_frame
		samples.append(float(Performance.get_monitor(Performance.TIME_FPS)))
	var total := 0.0
	var minf := 99999.0
	for s in samples:
		total += s
		minf = min(minf, s)
	var avg: float = total / float(maxi(1, samples.size()))
	var vp := get_viewport().get_visible_rect().size
	var report := {
		"godot_version": str(Engine.get_version_info().get("string", "")),
		"renderer": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")),
		"os": OS.get_name(),
		"gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"gpu": RenderingServer.get_video_adapter_name(),
		"gpu_api": RenderingServer.get_video_adapter_api_version(),
		"resolution": "%dx%d" % [int(vp.x), int(vp.y)],
		"window_size": "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
		"frames": samples.size(),
		"avg_fps": snappedf(avg, 0.1),
		"min_fps": snappedf(minf, 0.1),
		"avg_frame_ms": snappedf(1000.0 / max(0.001, avg), 0.01),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"node_count": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"video_mem_mb": snappedf(float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0, 0.1),
		"timestamp_unix": int(Time.get_unix_time_from_system()),
		"scene": scene_desc,
	}
	var base := ProjectSettings.globalize_path("res://")
	var dir := base.path_join("..").path_join(SCREEN_DIR).simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("benchmark.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
	print("benchmark: %s" % JSON.stringify(report))
	get_tree().quit()

func _shot_menu_only() -> void:
	await get_tree().create_timer(1.2).timeout
	await _shot("main_menu")
	get_tree().quit()

func _run_capture() -> void:
	print("capture mode: starting")
	await get_tree().create_timer(1.2).timeout
	await _shot("main_menu")
	_show_new_game()
	await get_tree().create_timer(0.8).timeout
	await _shot("new_game")
	panels.open("settings")
	await get_tree().create_timer(0.5).timeout
	await _shot("settings")
	# Real-time language switching (the settings panel reopens translated).
	AppSettings.set_value("language", "en")
	await get_tree().create_timer(0.4).timeout
	await _shot("settings_en")
	AppSettings.set_value("language", "ja")
	await get_tree().create_timer(0.4).timeout
	await _shot("settings_ja")
	AppSettings.set_value("language", "zh_TW")
	await get_tree().create_timer(0.3).timeout
	panels.close()
	if not core_ready:
		_toast(L.t("ui.core_missing_title"))
		await get_tree().create_timer(0.6).timeout
		await _shot("core_missing")
		print("capture mode: core missing, captured menus only")
		get_tree().quit()
		return
	_start_game({"player_count": 2, "human_index": 0, "character_ids": ["agent", "banker"],
		"difficulty": "normal", "seed": 20261216})
	await get_tree().create_timer(1.2).timeout
	await _shot("gameplay_board")
	# One animated roll for dice / pawn-motion evidence.
	var roll := _find_legal("roll_dice")
	if not roll.is_empty():
		await _execute_command(roll)
		await get_tree().create_timer(0.4).timeout
		await _shot("after_roll")
	# Street-level follow view: numbered discs must be countable from behind the pawn.
	for guard2 in 4:
		if session == null:
			break
		var pend_now = session.state.get("pending", null)
		if not (pend_now is Dictionary) or int((pend_now as Dictionary).get("player_id", -1)) != 0:
			break
		var fcmd := _demo_command(0)
		if fcmd.is_empty():
			break
		await _execute_command(fcmd)
		await get_tree().create_timer(0.4).timeout
	camera.set_follow_node(board.pawn_at(0))
	camera.set_follow_enabled(true)
	camera._target_distance = 9.0
	camera._target_pitch = -38.0
	await get_tree().create_timer(1.4).timeout
	await _shot("follow_street")
	# Panels opened by hand (all driven by the real session state).
	panels.open("property", session.state, {"tile_index": 1})
	await get_tree().create_timer(0.4).timeout
	await _shot("property_panel")
	panels.close()
	panels.open("assets", session.state)
	await get_tree().create_timer(0.4).timeout
	await _shot("assets_panel")
	panels.close()
	panels.open("bank", session.state)
	await get_tree().create_timer(0.4).timeout
	await _shot("bank")
	panels.close()
	panels.open("save", session.state)
	await get_tree().create_timer(0.4).timeout
	await _shot("save_load")
	panels.close()
	# Pause menu shot.
	_open_pause()
	await get_tree().create_timer(0.4).timeout
	await _shot("pause")
	_resume()
	# Deterministic fork shot: fresh game, human at tile 6, forced 1+2 roll
	# lands on fork 8 with steps remaining, then the real route button is
	# pressed (branch) and the window must be gone for the walk.
	_start_game({"player_count": 2, "human_index": 0, "character_ids": ["agent", "banker"],
		"difficulty": "normal", "seed": 20261216})
	await get_tree().create_timer(0.5).timeout
	if session != null:
		var fp: Array = session.state.get("players", [])
		if not fp.is_empty():
			(fp[0] as Dictionary)["position"] = 6
		session.state["current_player_index"] = 0
		session.state["phase"] = "waiting_roll"
		session.state["pending"] = null
		_force_dice_pair(session, 1, 2)
		var froll := _find_legal("roll_dice")
		if not froll.is_empty():
			await _execute_command(froll)
			await get_tree().create_timer(0.4).timeout
			var fpend = session.state.get("pending", null)
			if fpend is Dictionary and str((fpend as Dictionary).get("type", "")) == "fork_choice" \
					and panels.is_decision_open(int((fpend as Dictionary).get("decision_id", -1))):
				_captured["fork"] = true
				await _shot("fork")
				var branch := _find_button_by_meta(panels, "choice_next_index", 36)
				if branch != null:
					branch.pressed.emit()
					for guard3 in 400:
						if not _busy and not animator.is_playing():
							break
						await get_tree().process_frame
					print("capture fork: old decision closed=%s" % str(not panels.is_decision_open(int((fpend as Dictionary).get("decision_id", -1)))))
	# Fast full playthrough: every seat is driven by the real AiController so a
	# complete game (with decisions, cards, detention, trades, bankruptcy or the
	# round limit) runs through the real presentation, capturing key moments.
	_demo_mode = true
	animator.speed = 8.0
	if _ai_script == null:
		print("capture mode: ai_controller missing, stopping after board capture")
		get_tree().quit()
		return
	var guard := 0
	while app_state == AppState.PLAYING and guard < 3000:
		guard += 1
		if _busy or animator.is_playing():
			await get_tree().process_frame
			continue
		var st: Dictionary = session.state
		if str(st.get("phase", "")) == "finished":
			break
		var actor := _acting_player(st)
		if actor < 0:
			break
		await _capture_key_moment(st, actor)
		var cmd := _demo_command(actor)
		if cmd.is_empty():
			push_warning("capture: no demo command at guard %d" % guard)
			break
		await _execute_command(cmd)
	await get_tree().create_timer(0.8).timeout
	await _shot("game_over")
	# Real save/load path: continue the autosave written during the playthrough.
	_load_slot("autosave")
	await get_tree().create_timer(1.0).timeout
	await _shot("loaded_autosave")
	# Corrupt-file handling through the same UI path: must show an error, not crash.
	var bad := FileAccess.open("user://saves/slot_2.json", FileAccess.WRITE)
	if bad != null:
		bad.store_string("{ this is not valid json")
		bad.close()
	_load_slot("slot_2")
	await get_tree().create_timer(0.6).timeout
	await _shot("save_error")
	SaveManager.delete_slot("slot_2")
	print("capture mode: done (guard=%d)" % guard)
	get_tree().quit()

## Opens (and captures) a panel for the first time a notable state is reached.
func _capture_key_moment(st: Dictionary, actor: int) -> void:
	if actor == 1 and not _captured.has("hud_ai_turn"):
		_captured["hud_ai_turn"] = true
		await _shot("hud_ai_turn")
	var pending = st.get("pending", null)
	if pending is Dictionary:
		var pt := str(pending.get("type", ""))
		var shot_name := ""
		match pt:
			"buy_property": shot_name = "decision_buy"
			"card_choice": shot_name = "card"
			"trade_offer": shot_name = "trade"
			"airport_flight": shot_name = "airport"
			"fork_choice": shot_name = "fork"
		if shot_name != "" and not _captured.has(shot_name):
			_captured[shot_name] = true
			panels.open("decision", st)
			await get_tree().create_timer(0.2).timeout
			await _shot(shot_name)
			panels.close()
		return
	var players: Array = st.get("players", [])
	if actor < 0 or actor >= players.size():
		return
	var p: Dictionary = players[actor]
	if p.get("detained", null) != null and not _captured.has("detained"):
		_captured["detained"] = true
		panels.open("detention", st)
		await get_tree().create_timer(0.2).timeout
		await _shot("detained")
		panels.close()
	var pos_now := int(p.get("position", -1))
	var is_merchant := false
	if data != null and pos_now >= 0:
		var bbi: Variant = DataAccess.field(data, "board_by_index", {})
		if bbi is Dictionary and (bbi as Dictionary).has(pos_now):
			is_merchant = str(((bbi as Dictionary)[pos_now] as Dictionary).get("type", "")) == "merchant"
	if is_merchant and not _captured.has("merchant"):
		_captured["merchant"] = true
		panels.open("merchant", st)
		await get_tree().create_timer(0.2).timeout
		await _shot("merchant")
		panels.close()

## AI command, plus one forced (valid) trade proposal so the trade panel is
## exercised in the playthrough.
func _demo_command(actor: int) -> Dictionary:
	var cmd: Dictionary = _ai_script.choose_command(session, actor)
	if not _captured.has("trade_proposed") and str(cmd.get("type", "")) == "end_turn":
		var players: Array = session.state.get("players", [])
		var cash := int(players[actor].get("cash", 0)) if actor < players.size() else 0
		for c in session.get_legal_commands(actor):
			if str(c.get("type", "")) != "propose_trade":
				continue
			var targets: Array = c.get("target_ids", [])
			if targets.is_empty() or cash < 10:
				continue
			# Prefer a trade towards the human seat so the accept/decline UI is shown.
			var target := int(targets[0])
			if actor != 0 and targets.has(0):
				target = 0
			_captured["trade_proposed"] = true
			return {"type": "propose_trade", "player_id": actor, "target_id": target,
				"offer": {"cash": 10, "property_ids": []}, "request": {"cash": 0, "property_ids": []}}
	return cmd

