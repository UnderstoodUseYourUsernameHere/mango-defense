extends Node2D

enum Mode { IDLE, PLACING, DRAGGING }
enum RunPhase { PREP, SPAWNING, CLEANUP, WON, LOST }

@onready var board: GameBoard = $Board
@onready var juice_label: Label = $HUD/JuiceLabel
@onready var buy_button: Button = $HUD/BuyButton
@onready var status_label: Label = $HUD/StatusLabel
@onready var info_label: Label = $HUD/InfoLabel
@onready var tank_label: Label = $HUD/TankLabel
@onready var end_overlay: ColorRect = $HUD/EndOverlay
@onready var result_label: Label = $HUD/EndOverlay/EndPanel/ResultLabel
@onready var summary_label: Label = $HUD/EndOverlay/EndPanel/SummaryLabel
@onready var restart_button: Button = $HUD/EndOverlay/EndPanel/RestartButton
@onready var wave_label: Label = $HUD/WaveLabel
@onready var wave_detail_label: Label = $HUD/WaveDetailLabel
@onready var start_wave_button: Button = $HUD/StartWaveButton
@onready var pause_button: Button = $HUD/PauseButton
@onready var speed_button: Button = $HUD/SpeedButton

const BUY_COST: int = 20
const STARTING_JUICE: int = 60
const MAX_TANK_HP: int = 15
const PASSIVE_JUICE_PER_SECOND: float = 1.0
const WAVE_CLEAR_BONUS: int = 20
const CLEAR_DELAY: float = 0.6
const DEBUG_JUICE_GRANT: int = 100
const DRAG_SCALE := 1.15

const WAVES: Array[Dictionary] = [
	{
		"name": "FIRST ADDICTING SIP",
		"spawns": [
			"0N:0.2", "2N:1.1", "1N:1.1", "0N:1.3",
			"1N:1.1", "2N:1.1", "1N:1.5", "1N:0.45",
		],
	},
	{
		"name": "FASTER FRUITS",
		"spawns": [
			"0N:0.2", "2N:0.9", "1F:1.1", "0F:0.8",
			"2N:1.1", "2F:0.45", "1N:1.3", "0N:0.4",
			"1F:1.1", "2F:0.45", "0F:0.45",
		],
	},
	{
		"name": "THICKER SKINNED BASTARDS",
		"spawns": [
			"1T:0.2", "1N:0.5", "0F:1.3",
			"2T:1.4", "2N:0.5", "2N:0.45",
			"0N:1.5", "1F:0.5", "1F:0.4",
			"0T:1.4", "0F:0.5", "2F:0.9"
		],
	},
	{
		"name": "PULP FICTION",
		"spawns": [
			"0N:0.2", "0N:0.35", "0N:0.35",
			"2T:1.4", "2N:0.4", "2N:0.4",
			"1F:1.2", "1F:0.35", "1F:0.35",
			"0T:1.5", "0F:0.4", "2T:1.2", "2F:0.4",
			"1T:1.3", "1N:0.35", "1N:0.35"
		],
	},
	{
		"name": "OUR LAST SQUEEZE",
		"spawns": [
			"0T:0.2", "2T:0.3", "1F:1.0", "1F:0.35",
			"0N:1.1", "0N:0.35", "2N:0.35", "2N:0.35",
			"1T:1.6", "1B:0.8", "0F:1.0", "2F:0.3",
			"1N:0.9", "1N:0.35", "0T:1.1", "2T:0.35"
		]
	}
]

var juice: int = STARTING_JUICE
var mode: Mode = Mode.IDLE
var dragged_tower: MangoTower = null
var drag_from_slot: Vector2i = GameBoard.INVALID_SLOT
var run_phase: RunPhase = RunPhase.PREP
var tank_hp: int = MAX_TANK_HP
var defeated_count: int = 0
var leaked_count: int = 0
var wave_index: int = 0
var spawn_index: int = 0
var spawn_timer: float = 0.0
var clear_timer: float = CLEAR_DELAY
var passive_fraction: float = 0.0

func _ready() -> void:
	buy_button.pressed.connect(_on_buy_button_pressed)
	board.pest_escaped.connect(_on_pest_escaped)
	board.pest_defeated.connect(_on_pest_defeated)
	restart_button.pressed.connect(_restart_run)
	board.set_tank_health(tank_hp, MAX_TANK_HP)
	end_overlay.hide()
	start_wave_button.pressed.connect(_on_start_wave_pressed)
	pause_button.pressed.connect(_toggle_pause)
	speed_button.pressed.connect(_toggle_speed)
	_refresh_lane_threats()
	_refresh_hud()

func _unhandled_input(event: InputEvent) -> void:
	if (_run_finished() or get_tree().paused) and not event is InputEventKey:
		return
	
	if event is InputEventKey:
		_handle_key(event as InputEventKey)
	elif event is InputEventMouseMotion:
		if mode != Mode.DRAGGING:
			_handle_motion(get_global_mouse_position())
	elif event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)

func _handle_key(key: InputEventKey) -> void:
	if not key.pressed or key.echo:
		return
	
	if _run_finished():
		if key.keycode == KEY_R:
			_restart_run()
		return
	
	if key.keycode == KEY_P:
		_toggle_pause()
		return
	
	if get_tree().paused:
		return
	
	if key.keycode == KEY_F:
		_toggle_speed()
		return
	
	if key.keycode == KEY_X:
		if mode == Mode.IDLE:
			_sell_at_slot(
				board.slot_at_world_position(get_global_mouse_position())
			)
		return
	
	if OS.is_debug_build() and key.keycode == KEY_K:
		for pest in board.active_pests.duplicate():
			pest.take_damage(pest.health)
		return
	
	if OS.is_debug_build() and key.keycode in [KEY_U, KEY_I, KEY_O]:
		var lane: int = 0
		
		match key.keycode:
			KEY_I:
				lane = 1
			KEY_O:
				lane = 2
		
		var kind: Pest.Kind = Pest.Kind.NORMAL
		
		if key.ctrl_pressed and key.shift_pressed:
			kind = Pest.Kind.BOSS
		elif key.ctrl_pressed:
			kind = Pest.Kind.TANK
		elif key.shift_pressed:
			kind = Pest.Kind.FAST
		
		board.spawn_pest(lane, kind)
		status_label.text = "[DEBUG] %s spawned in lane %d" % [
			Pest.KIND_DATA[kind]["name"],
			lane + 1
		]
		return
	
	if key.keycode == KEY_J and OS.is_debug_build():
		juice += DEBUG_JUICE_GRANT
		status_label.text = "[DEBUG] +%d juice." % DEBUG_JUICE_GRANT
		_refresh_hud()
	elif key.keycode == KEY_ESCAPE:
		_cancel_current_action()

func _handle_motion(mouse_position: Vector2) -> void:
	if mode == Mode.DRAGGING and dragged_tower != null:
		dragged_tower.global_position = mouse_position
	_update_previews(mouse_position)

func _handle_mouse_button(click: InputEventMouseButton) -> void:
	if click.button_index == MOUSE_BUTTON_RIGHT:
		if click.pressed:
			_cancel_current_action()
		return
	
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	
	if click.pressed:
		match mode:
			Mode.PLACING:
				_try_place(board.slot_at_world_position(get_global_mouse_position()))
			Mode.IDLE:
				var clicked_slot: Vector2i = board.slot_at_world_position(get_global_mouse_position())
				if click.shift_pressed:
					_sell_at_slot(clicked_slot)
				else:
					_try_start_drag(clicked_slot)

func _try_place(slot: Vector2i) -> void:
	if juice < BUY_COST:
		_set_mode(Mode.IDLE)
		status_label.text = "Not enough juice"
		_refresh_hud()
		return
	
	if not board.place_tower(slot):
		status_label.text = "Choose an EMPTY build slot!"
		return
	
	juice -= BUY_COST
	_set_mode(Mode.IDLE)
	status_label.text = "Planted in lane %d, slot %d" % [slot.y + 1, slot.x + 1]
	_refresh_hud()

func _cancel_current_action() -> void:
	match mode:
		Mode.PLACING:
			_set_mode(Mode.IDLE)
			status_label.text = "Placement CANCELLED"
			_refresh_hud()
		Mode.DRAGGING:
			_finish_drag(GameBoard.INVALID_SLOT)

func _set_mode(new_mode: Mode) -> void:
	mode = new_mode
	_update_previews(get_global_mouse_position())

func _update_previews(mouse_position: Vector2) -> void:
	var hovered: Vector2i = board.slot_at_world_position(mouse_position)
	
	match mode:
		Mode.PLACING:
			board.set_preview(hovered, true)
		Mode.DRAGGING:
			board.set_preview(hovered, false, dragged_tower.tier, drag_from_slot)
		_:
			board.clear_preview()
	
	_update_info(hovered)
	
	if mode == Mode.IDLE and board.has_tower(hovered):
		board.set_inspection(hovered)
	else:
		board.set_inspection(GameBoard.INVALID_SLOT)

func _on_buy_button_pressed() -> void:
	if _run_finished() or get_tree().paused:
		return
	
	if mode == Mode.DRAGGING:
		return
	
	if mode == Mode.PLACING:
		_cancel_current_action()
		return
	
	if juice < BUY_COST:
		return
	
	_set_mode(Mode.PLACING)
	status_label.text = "Click an empty square! Right click or esc to cancel"
	_refresh_hud()


func _refresh_hud() -> void:
	juice_label.text = "JUICE: %d" % juice
	
	tank_label.text = "TANK: %d/%d" % [tank_hp, MAX_TANK_HP]
	tank_label.add_theme_color_override("font_color", Color("#ff8377") if tank_hp <= 4 else Color("#e2efc9"))
	
	if mode == Mode.PLACING:
		buy_button.text = "CANCEL PLACEMENT!"
	else:
		buy_button.text = "BUY MANGO - %d JUICE" % BUY_COST
	buy_button.disabled = (
		_run_finished()
		or get_tree().paused
		or mode == Mode.DRAGGING
		or (juice < BUY_COST and mode != Mode.PLACING)
	)
	
	var shown_index: int = mini(wave_index, WAVES.size() - 1)
	var shown_plan: Dictionary = WAVES[shown_index]
	
	wave_label.text = "WAVE %d/%d - %s" % [
		shown_index + 1,
		WAVES.size(),
		shown_plan["name"]
	]
	
	match run_phase:
		RunPhase.PREP:
			var summary: Dictionary = _summarize_wave(shown_plan["spawns"])
			wave_detail_label.text = "INCOMING: %d!  |  Fast %d  Tank %d  Boss %d" % [
				summary["total"],
				summary["F"],
				summary["T"],
				summary["B"]
			] 
			start_wave_button.text = "START WAVE %d" % [wave_index + 1]
		RunPhase.SPAWNING, RunPhase.CLEANUP:
			var spawns: Array = shown_plan["spawns"]
			var remaining_spawns: int = spawns.size() - spawn_index
			wave_detail_label.text = "ON FIELD! %d  |  IN QUEUE: %d" % [
				board.active_pests.size(),
				remaining_spawns
			]
			start_wave_button.text = "WAVE RUNNING"
		_:
			wave_detail_label.text = "RUN ENDED" if run_phase == RunPhase.WON else "TANK LOSTTTTT!"
			start_wave_button.text = "RUN ENDED"
	
	start_wave_button.disabled = (
		run_phase != RunPhase.PREP
		or mode != Mode.IDLE
		or get_tree().paused
	)
	
	pause_button.text = "RESUME (P)" if get_tree().paused else "PAUSE (P)"
	pause_button.disabled = _run_finished()
	
	speed_button.text = (
		"SPEED x2 (F)"
		if is_equal_approx(Engine.time_scale, 1.0)
		else "SPEED x1 (F)"
	)
	speed_button.disabled = _run_finished() or get_tree().paused

func _try_start_drag(slot: Vector2i) -> void:
	var tower: MangoTower = board.pick_up_tower(slot)
	
	if tower == null:
		return
	
	dragged_tower = tower
	drag_from_slot = slot
	dragged_tower.z_index = 10
	dragged_tower.scale = Vector2.ONE * DRAG_SCALE
	dragged_tower.global_position = get_global_mouse_position()
	
	_set_mode(Mode.DRAGGING)
	status_label.text = "Holding %s mango. EMPTY slot = move, matching mango = MERGE, got it?" % dragged_tower.tier_name()
	_refresh_hud()

func _finish_drag(target_slot: Vector2i) -> void:
	if dragged_tower == null:
		_set_mode(Mode.IDLE)
		return
	
	var tower: MangoTower = dragged_tower
	var from_slot: Vector2i = drag_from_slot
	dragged_tower = null
	drag_from_slot = GameBoard.INVALID_SLOT
	
	var result: GameBoard.DropResult = board.resolve_drop(tower, from_slot, target_slot)
	_set_mode(Mode.IDLE)
	status_label.text = _drop_message(result, target_slot)
	_refresh_hud()

func _drop_message(result: GameBoard.DropResult, slot: Vector2i) -> String:
	match result:
		GameBoard.DropResult.MOVED:
			return "Moved to lane %d, slot %d" % [slot.y + 1, slot.x + 1]
		GameBoard.DropResult.MERGED:
			return "Merged into %s mango!" % board.get_tower(slot).tier_name()
		GameBoard.DropResult.TIER_MISMATCH:
			return "Only matching mangoes can merge, hombrero, RETURNED!"
		GameBoard.DropResult.MAX_TIER:
			return "Youve reached the MAX TIER! There is NO HIGHER! RETURNED!"
		_:
			return "Returned an... Huh, just... returned to the slot."

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == Mode.DRAGGING:
		_finish_drag(GameBoard.INVALID_SLOT)

func _update_info(hovered_slot: Vector2i) -> void:
	var hovered: MangoTower = board.get_tower(hovered_slot)
	
	match mode:
		Mode.DRAGGING:
			if dragged_tower.can_merge_with(hovered):
				info_label.text = "MERGE -> " + MangoTower.describe_tier(hovered.tier + 1)
			else:
				info_label.text = "Holding " + MangoTower.describe_tier(dragged_tower.tier)
		Mode.IDLE:
			info_label.text = MangoTower.describe_tier(hovered.tier) if hovered != null else ""
		_:
			info_label.text = ""

func _input(event: InputEvent) -> void:
	if mode != Mode.DRAGGING:
		return
	
	if event is InputEventMouseMotion:
		_handle_motion(get_global_mouse_position())
	elif event is InputEventMouseButton:
		var click: InputEventMouseButton = event as InputEventMouseButton
		
		if click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
			_finish_drag(
				board.slot_at_world_position(get_global_mouse_position())
			)
			get_viewport().set_input_as_handled()
		elif click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
			_cancel_current_action()
			get_viewport().set_input_as_handled()

func _on_pest_escaped(lane: int, damage: int) -> void:
	if _run_finished():
		return
	
	leaked_count += 1
	tank_hp = maxi(0, tank_hp - damage)
	board.set_tank_health(tank_hp, MAX_TANK_HP)
	status_label.text = "Lane %d leak: -%d tank HPPPP!" % [lane + 1, damage]
	_refresh_hud()
	
	if tank_hp == 0:
		_end_run(false)

func _on_pest_defeated(reward: int, lane: int) -> void:
	if _run_finished():
		return
	
	defeated_count += 1
	juice += reward
	status_label.text = "Pest juiced in lane %d! +%d juice" % [lane + 1, reward]
	_refresh_hud() 

func _run_finished() -> bool:
	return run_phase == RunPhase.WON or run_phase == RunPhase.LOST

func _end_run(won: bool) -> void:
	if _run_finished():
		return
	
	if mode == Mode.DRAGGING:
		_finish_drag(GameBoard.INVALID_SLOT)
	elif mode == Mode.PLACING:
		_set_mode(Mode.IDLE)
	
	run_phase = RunPhase.WON if won else RunPhase.LOST
	board.clear_preview()
	board.set_lane_threats([])
	board.set_inspection(GameBoard.INVALID_SLOT)
	board.reset_shake()
	
	board.process_mode = Node.PROCESS_MODE_DISABLED
	
	result_label.text = "TANK DEFENDEED!" if won else "Tank is... empty."
	summary_label.text = "Pests juiced: %d   Leaks: %d\nJuice remaining: %d" % [
		defeated_count,
		leaked_count,
		juice
	]
	end_overlay.show()
	_refresh_hud()

func _restart_run() -> void:
	var tree: SceneTree = get_tree()
	tree.paused = false
	Engine.time_scale = 1.0
	
	if tree.reload_current_scene() != OK:
		push_error("Couldnt restart the current scene?!")

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	
	if run_phase != RunPhase.SPAWNING and run_phase != RunPhase.CLEANUP:
		return
	
	passive_fraction += delta * PASSIVE_JUICE_PER_SECOND
	
	if passive_fraction >= 1.0:
		var gained: int = int(passive_fraction)
		passive_fraction -= float(gained)
		juice += gained
		_refresh_hud()
	_tick_wave(delta)

func _on_start_wave_pressed() -> void:
	if (
		_run_finished()
		or get_tree().paused
		or run_phase != RunPhase.PREP
		or mode != Mode.IDLE
	):
		return
	
	var plan: Dictionary = WAVES[wave_index]
	var spawns: Array = plan["spawns"]
	if spawns.is_empty():
		push_error("Wave %d has nos pawns!" % [wave_index + 1])
		return
	
	for token in spawns:
		if _parse_spawn_token(str(token)).is_empty():
			push_error("Wave %d has an invalid spawn token: %s" % [wave_index + 1, str(token)])
			return
	
	var first: Dictionary = _parse_spawn_token(str(spawns[0]))
	run_phase = RunPhase.SPAWNING
	spawn_index = 0
	spawn_timer = float(first["delay"])
	clear_timer = CLEAR_DELAY
	board.set_lane_threats([])
	status_label.text = "Wave %d: %s!" % [wave_index + 1, plan["name"]]
	_refresh_hud()

func _tick_wave(delta: float) -> void:
	match run_phase:
		RunPhase.SPAWNING:
			spawn_timer -= delta
			
			if spawn_timer <= 0.0:
				_spawn_next_pest()
		RunPhase.CLEANUP:
			if not board.active_pests.is_empty():
				clear_timer = CLEAR_DELAY
				return
			
			clear_timer -= delta
			
			if clear_timer <= 0.0:
				_complete_wave()

func _spawn_next_pest() -> void:
	var spawns: Array = WAVES[wave_index]["spawns"]
	var entry: Dictionary = _parse_spawn_token(str(spawns[spawn_index]))
	
	board.spawn_pest(int(entry["lane"]), entry["kind"] as Pest.Kind)
	spawn_index += 1
	
	if spawn_index == spawns.size():
		run_phase = RunPhase.CLEANUP
		clear_timer = CLEAR_DELAY
	else:
		var next_entry: Dictionary = _parse_spawn_token(str(spawns[spawn_index]))
		spawn_timer = float(next_entry["delay"])
	
	_refresh_hud()

func _complete_wave() -> void:
	juice += WAVE_CLEAR_BONUS
	var completed_number: int = wave_index + 1
	wave_index += 1
	
	if wave_index == WAVES.size():
		_end_run(true)
		return
	
	run_phase = RunPhase.PREP
	status_label.text = "Wave %d survived! +%d juice! Rearrange your stuff before the next wave" % [completed_number, WAVE_CLEAR_BONUS]
	_refresh_lane_threats()
	_refresh_hud()

func _sell_at_slot(slot: Vector2i) -> void:
	if _run_finished() or get_tree().paused or mode != Mode.IDLE:
		return
	
	var refund: int = board.sell_tower(slot)
	
	if refund == 0:
		return
	
	juice += refund
	status_label.text = "Sold mango for %d juice" % refund
	_update_previews(get_global_mouse_position())
	_refresh_hud()

func _toggle_pause() -> void:
	if _run_finished():
		return
	
	if not get_tree().paused:
		if mode == Mode.DRAGGING:
			_finish_drag(GameBoard.INVALID_SLOT)
		elif mode == Mode.PLACING:
			_cancel_current_action()
		board.reset_shake()
	
	get_tree().paused = not get_tree().paused
	status_label.text = "PAUSED - press P or Resume" if get_tree().paused else "Youre back!"
	_refresh_hud()

func _toggle_speed() -> void:
	if _run_finished() or get_tree().paused:
		return
	
	Engine.time_scale = 2.0 if is_equal_approx(Engine.time_scale, 1.0) else 1.0
	status_label.text = "Simulation speed: x%d" % [int(Engine.time_scale)]
	_refresh_hud()

func _parse_spawn_token(token: String) -> Dictionary:
	var parts: PackedStringArray = token.split(":")
	if parts.size() != 2 or parts[0].length() != 2:
		return {}
	
	var lane_str: String = parts[0].substr(0, 1)
	var kind_str: String = parts[0].substr(1, 1)
	if not "012".contains(lane_str) or not "NFTB".contains(kind_str):
		return {}
	
	if not parts[1].is_valid_float():
		return {}
	
	var kind: Pest.Kind = Pest.Kind.NORMAL
	match kind_str:
		"F":
			kind = Pest.Kind.FAST
		"T": 
			kind = Pest.Kind.TANK
		"B":
			kind = Pest.Kind.BOSS
	
	return {
		"lane": int(lane_str),
		"kind": kind,
		"code": kind_str,
		"delay": maxf(0.05, float(parts[1]))
	}

func _summarize_wave(spawns: Array) -> Dictionary:
	var counts: Dictionary = {"total": 0, "N": 0, "F": 0, "T": 0, "B": 0}
	for token in spawns:
		var parsed: Dictionary = _parse_spawn_token(str(token))
		if parsed.is_empty():
			continue
		var code: String = str(parsed["code"])
		counts["total"] = int(counts["total"]) + 1
		counts[code] = int(counts[code]) + 1
	return counts

func _refresh_lane_threats() -> void:
	if run_phase != RunPhase.PREP or wave_index >= WAVES.size():
		board.set_lane_threats([])
		return
	
	var threats: Array[Dictionary] = [
		{"total": 0, "N": 0, "F": 0, "T": 0, "B": 0},
		{"total": 0, "N": 0, "F": 0, "T": 0, "B": 0},
		{"total": 0, "N": 0, "F": 0, "T": 0, "B": 0},
	]
	for token in WAVES[wave_index]["spawns"]:
		var parsed: Dictionary = _parse_spawn_token(str(token))
		if parsed.is_empty():
			continue
		var lane: int = int(parsed["lane"])
		var code: String = str(parsed["code"])
		threats[lane]["total"] = int(threats[lane]["total"]) + 1
		threats[lane][code] = int(threats[lane][code]) + 1
	board.set_lane_threats(threats)
