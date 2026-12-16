class_name EventAnimator
extends Node
## Plays the Core event stream as an animation queue. Input stays locked while
## a queue is running; unknown event types only warn.

signal queue_started
signal queue_finished
signal event_played(event: Dictionary)
signal card_shown(card_id: String, deck: String)
signal focus_requested(world_pos: Vector3)
signal follow_pawn_requested(pawn: Node3D)

var board: BoardView
var hud: Node
var data = null
var speed := 1.0
var _playing := false
var _skipping := false
var _names: Dictionary = {}

func setup(board_ref: BoardView, hud_ref: Node, data_ref = null) -> void:
	board = board_ref
	hud = hud_ref
	data = data_ref

func set_player_names(names: Dictionary) -> void:
	_names = names

func is_playing() -> bool:
	return _playing

func skip() -> void:
	_skipping = true

func play(events: Array, instant := false) -> void:
	if events == null or events.is_empty():
		return
	_playing = true
	_skipping = instant
	queue_started.emit()
	for ev in events:
		if ev is Dictionary:
			if _skipping:
				event_played.emit(ev)
				continue
			await _play_event(ev)
			event_played.emit(ev)
	_playing = false
	_skipping = false
	board.hide_dice()
	queue_finished.emit()

func _wait(seconds: float) -> void:
	if _skipping:
		return
	await get_tree().create_timer(seconds / max(0.25, speed)).timeout

func _player_name(pid: int) -> String:
	return str(_names.get(pid, "P%d" % (pid + 1)))

func _tile_of(ev: Dictionary) -> int:
	if ev.has("tile_index"):
		return int(ev["tile_index"])
	if ev.has("to"):
		return int(ev["to"])
	return -1

func _player_pos(pid: int) -> Vector3:
	var pawn := board.pawn_at(pid)
	if pawn != null:
		return pawn.position
	return Vector3.ZERO

func _log(ev: Dictionary) -> void:
	if hud != null and hud.has_method("log_event"):
		hud.log_event(ev)

func _float(pid: int, text: String, color: Color) -> void:
	board.floating_money(_player_pos(pid), text, color)

func _play_event(ev: Dictionary) -> void:
	_log(ev)
	var t := str(ev.get("type", ""))
	match t:
		"DiceRolled":
			var dice: Array = ev.get("dice", [1, 1])
			var pawn := board.pawn_at(int(ev.get("player_id", 0)))
			if pawn != null:
				follow_pawn_requested.emit(pawn)
			if pawn != null and str(ev.get("purpose", "normal")) == "normal":
				pawn.play_emote("dice_throw")
			await board.roll_dice(int(dice[0]), int(dice[1]), 0.8 / maxf(0.25, speed), pawn.position if pawn != null else Vector3(0, 1.0, 0))
		"PawnStepped":
			# Follow the pawn that is actually moving (still at its start
			# spot), never the destination tile.
			var step_pawn := board.pawn_at(int(ev.get("player_id", 0)))
			if step_pawn != null:
				follow_pawn_requested.emit(step_pawn)
			await board.hop_pawn(int(ev.get("player_id", 0)), int(ev.get("to", 0)), 0.28, speed)
		"PawnTeleported":
			var tp_pawn := board.pawn_at(int(ev.get("player_id", 0)))
			if tp_pawn != null:
				follow_pawn_requested.emit(tp_pawn)
			await board.teleport_pawn(int(ev.get("player_id", 0)), int(ev.get("to", 0)))
		"SalaryCollected":
			var amount := int(ev.get("amount", ev.get("base", 200)))
			_float(int(ev.get("player_id", 0)), "+$%d" % amount, Color("#4fa65b"))
			await _wait(0.35)
		"MoneyGained":
			_float(int(ev.get("player_id", 0)), "+$%d" % int(ev.get("amount", 0)), Color("#4fa65b"))
			await _wait(0.30)
		"PaymentMade":
			var amt := int(ev.get("amount", 0))
			if amt > 0:
				_float(int(ev.get("from", 0)), "-$%d" % amt, Color("#e8634a"))
			await _wait(0.30)
		"RentPaid":
			var rent := int(ev.get("amount", 0))
			_float(int(ev.get("from", 0)), "-$%d" % rent, Color("#e8634a"))
			_float(int(ev.get("to", 0)), "+$%d" % rent, Color("#4fa65b"))
			await _wait(0.40)
		"MoneyTransferred":
			var mamt := int(ev.get("amount", 0))
			_float(int(ev.get("from", 0)), "-$%d" % mamt, Color("#e8634a"))
			_float(int(ev.get("to", 0)), "+$%d" % mamt, Color("#4fa65b"))
			await _wait(0.35)
		"InterestCharged":
			_float(int(ev.get("player_id", 0)), "-$%d" % int(ev.get("interest", 0)), Color("#e8634a"))
			await _wait(0.30)
		"PropertyPurchased":
			_celebrate_tile(_tile_of(ev), Color("#e8b53a"))
			await _wait(0.35)
		"PropertyUpgraded":
			_celebrate_tile(_tile_of(ev), Color("#2f8fd8"))
			await _wait(0.35)
		"PropertyUpgradeUnlocked":
			_celebrate_tile(_tile_of(ev), Color("#4fa65b"))
			await _wait(0.35)
		"BuildingSold":
			_celebrate_tile(_tile_of(ev), Color("#8a97a3"))
			await _wait(0.25)
		"PropertyMortgaged":
			_celebrate_tile(_tile_of(ev), Color("#8a97a3"))
			await _wait(0.25)
		"PropertyRedeemed":
			_celebrate_tile(_tile_of(ev), Color("#4fa65b"))
			await _wait(0.25)
		"CardDrawn":
			var deck := str(ev.get("deck", "chance"))
			var cid := str(ev.get("card_id", ""))
			card_shown.emit(cid, deck)
			await _wait(0.9)
		"CardResolved":
			await _wait(0.2)
		"CardEffectNegated":
			await _wait(0.3)
		"Detained":
			var pawn_d := board.pawn_at(int(ev.get("player_id", 0)))
			if pawn_d != null:
				pawn_d.play_emote("detained")
			await _wait(0.5)
		"Released":
			var pawn_r := board.pawn_at(int(ev.get("player_id", 0)))
			if pawn_r != null:
				pawn_r.land_bounce()
			await _wait(0.3)
		"EscapeSucceeded":
			var pawn_e := board.pawn_at(int(ev.get("player_id", 0)))
			if pawn_e != null:
				pawn_e.play_emote("victory")
			await _wait(0.4)
		"EscapeFailed":
			var pawn_f := board.pawn_at(int(ev.get("player_id", 0)))
			if pawn_f != null:
				pawn_f.play_emote("defeat")
			await _wait(0.4)
		"PlayerFlew":
			var fly_pawn := board.pawn_at(int(ev.get("player_id", 0)))
			if fly_pawn != null:
				follow_pawn_requested.emit(fly_pawn)
			await board.fly_plane(int(ev.get("from", 5)), int(ev.get("to", 1)), 1.0 / maxf(0.25, speed))
		"AirportFlightOffered":
			await _wait(0.4)
		"ActiveSkillUsed":
			var pawn_a := board.pawn_at(int(ev.get("player_id", 0)))
			if pawn_a != null:
				pawn_a.play_emote("cast")
				board.burst_confetti(pawn_a.position, Color("#8b5fbf"), 10)
			await _wait(0.5)
		"PassiveTriggered":
			_float(int(ev.get("player_id", 0)), "!", Color("#e8b53a"))
			await _wait(0.25)
		"TileResolved":
			var ti := int(ev.get("tile_index", -1))
			if ti >= 0 and ti < board.tile_positions.size():
				focus_requested.emit(board.tile_positions[ti])
			await _wait(0.2)
		"TurnStarted":
			var pstart := board.pawn_at(int(ev.get("player_id", 0)))
			if pstart != null:
				focus_requested.emit(pstart.position)
			await _wait(0.25)
		"PlayerBankrupt":
			var pb := board.pawn_at(int(ev.get("player_id", 0)))
			if pb != null:
				pb.play_emote("defeat")
				board.floating_money(pb.position, L.t("hud.bankrupt"), Color("#e8634a"))
			await _wait(0.7)
		"GameFinished":
			for pawn in board.get_pawns():
				board.burst_confetti(pawn.position, Color("#e8b53a"), 14)
			await _wait(0.8)
		"DecisionRequested":
			await _wait(0.15)
		"DecisionResolved":
			await _wait(0.15)
		"ItemPurchased", "ItemUsed", "ItemAcquired", "ItemStolen":
			_float(int(ev.get("player_id", 0)), "*", Color("#8b5fbf"))
			await _wait(0.25)
		"BankLoanTaken":
			_float(int(ev.get("player_id", 0)), "+$%d" % int(ev.get("amount", 0)), Color("#4fa65b"))
			await _wait(0.25)
		"BankRepaid":
			_float(int(ev.get("player_id", 0)), "-$%d" % int(ev.get("amount", 0)), Color("#e8634a"))
			await _wait(0.25)
		"TradeProposed", "TradeResolved":
			await _wait(0.3)
		"DeckReshuffled", "MerchantStockRefreshed", "MerchantVisited":
			await _wait(0.2)
		_:
			if not KNOWN_QUIET.has(t):
				push_warning("EventAnimator: unhandled event type '%s'" % t)
			await _wait(0.1)

const KNOWN_QUIET := ["GameStarted", "TurnEnded", "TurnSkipped", "PurchaseDeclined",
	"PurchaseUnavailable", "RentWaived", "CardDiscarded", "ItemEffectTriggered",
	"AirportFlightDeclined", "EmergencyLoanTaken", "EmergencyLoanDue", "DeckReshuffled",
	"MerchantStockRefreshed", "MerchantVisited", "ForkRouteChosen", "SkillEffectApplied"]

func _celebrate_tile(tile_index: int, color: Color) -> void:
	if tile_index < 0 or tile_index >= board.tile_positions.size():
		return
	var pos := board.tile_positions[tile_index]
	board.burst_confetti(pos, color, 8)
	board.floating_money(pos, "*", color)
