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

const BUY_COST: int = 20
const STARTING_JUICE: int = 60
const MAX_TANK_HP: int = 15
const DEBUG_JUICE_GRANT: int = 100
const DRAG_SCALE := 1.15

var juice: int = STARTING_JUICE
var mode: Mode = Mode.IDLE
var dragged_tower: MangoTower = null
var drag_from_slot: Vector2i = GameBoard.INVALID_SLOT
var run_phase: RunPhase = RunPhase.PREP
var tank_hp: int = MAX_TANK_HP
var defeated_count: int = 0
var leaked_count: int = 0

func _ready() -> void:
	buy_button.pressed.connect(_on_buy_button_pressed)
	board.pest_escaped.connect(_on_pest_escaped)
	board.pest_defeated.connect(_on_pest_defeated)
	restart_button.pressed.connect(_restart_run)
	board.set_tank_health(tank_hp, MAX_TANK_HP)
	end_overlay.hide()
	_refresh_hud()

func _unhandled_input(event: InputEvent) -> void:
	if _run_finished() and not event is InputEventKey:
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
		elif key.shift_pressed:
			kind = Pest.Kind.TANK
		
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
				_try_start_drag(board.slot_at_world_position(get_global_mouse_position()))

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
	if _run_finished():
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
	buy_button.disabled = (_run_finished() or mode == Mode.DRAGGING or (juice < BUY_COST and mode != Mode.PLACING))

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
	board.set_inspection(GameBoard.INVALID_SLOT)
	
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
