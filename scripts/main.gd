extends Node2D

enum Mode { IDLE, PLACING, DRAGGING }

@onready var board: GameBoard = $Board
@onready var juice_label: Label = $HUD/JuiceLabel
@onready var buy_button: Button = $HUD/BuyButton
@onready var status_label: Label = $HUD/StatusLabel

const BUY_COST: int = 20
const STARTING_JUICE: int = 60
const DEBUG_JUICE_GRANT: int = 100

var juice: int = STARTING_JUICE
var mode: Mode = Mode.IDLE

func _ready() -> void:
	buy_button.pressed.connect(_on_buy_button_pressed)
	_refresh_hud()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		_handle_key(event as InputEventKey)
	elif event is InputEventMouseMotion:
		_handle_motion((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)

func _handle_key(key: InputEventKey) -> void:
	if not key.pressed or key.echo:
		return
	
	if key.keycode == KEY_J and OS.is_debug_build():
		juice += DEBUG_JUICE_GRANT
		status_label.text = "[DEBUG] +%d juice." % DEBUG_JUICE_GRANT
		_refresh_hud()
	elif key.keycode == KEY_ESCAPE:
		_cancel_current_action()

func _handle_motion(mouse_position: Vector2) -> void:
	_update_previews(mouse_position)

func _handle_mouse_button(click: InputEventMouseButton) -> void:
	if click.button_index == MOUSE_BUTTON_RIGHT:
		if click.pressed:
			_cancel_current_action()
		return
	
	if click.button_index != MOUSE_BUTTON_LEFT or not click.pressed:
		return
	
	match mode:
		Mode.PLACING:
			_try_place(board.slot_at_world_position(click.position))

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

func _set_mode(new_mode: Mode) -> void:
	mode = new_mode
	_update_previews(get_global_mouse_position())

func _update_previews(mouse_position: Vector2) -> void:
	if mode == Mode.PLACING:
		board.set_placement_preview(true, board.slot_at_world_position(mouse_position))
	else:
		board.set_placement_preview(false)
	

func _on_buy_button_pressed() -> void:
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
	
	if mode == Mode.PLACING:
		buy_button.text = "CANCEL PLACEMENT!"
	else:
		buy_button.text = "BUY MANGO - %d JUICE" % BUY_COST
	buy_button.disabled = juice < BUY_COST and mode != Mode.PLACING
