extends Node2D

@onready var board: GameBoard = $Board
@onready var juice_label: Label = $HUD/JuiceLabel
@onready var buy_button: Button = $HUD/BuyButton
@onready var status_label: Label = $HUD/StatusLabel

const BUY_COST: int = 20
const STARTING_JUICE: int = 60

var juice: int = STARTING_JUICE
var placing_mango: bool = false

func _ready() -> void:
	buy_button.pressed.connect(_on_buy_button_pressed)
	_refresh_hud()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		
		if placing_mango:
			board.set_placement_preview(
				true,
				board.slot_at_world_position(motion.position)
			)
		return
	
	if not event is InputEventMouseButton:
		return
	
	var click: InputEventMouseButton = event
	
	if not click.pressed:
		return
	
	if click.button_index == MOUSE_BUTTON_RIGHT and placing_mango:
		placing_mango = false
		board.set_placement_preview(false)
		status_label.text = "Placement cancelled."
		_refresh_hud()
		return
	
	if click.button_index != MOUSE_BUTTON_LEFT or not placing_mango:
		return
	
	var slot: Vector2i = board.slot_at_world_position(click.position)
	
	if not board.place_tower(slot):
		status_label.text = "Choose an empty build slot!!"
		return
	
	juice -= BUY_COST
	placing_mango = false
	board.set_placement_preview(false)
	status_label.text = "Planetd in lane %d, slot %d" % [
		slot.y + 1,
		slot.x + 1
	]
	_refresh_hud()

func _on_buy_button_pressed() -> void:
	placing_mango = not placing_mango
	
	if placing_mango:
		board.set_placement_preview(
			true,
			board.slot_at_world_position(get_global_mouse_position())
		)
	else:
		board.set_placement_preview(false)
	
	if placing_mango:
		status_label.text = "Click an empty square. Right click it to cancel!!!!!!"
	else:
		status_label.text = "Placement cancelled!"
	_refresh_hud()

func _refresh_hud() -> void:
	juice_label.text = "JUICE: %d" % juice
	
	if placing_mango:
		buy_button.text = "Cancel PLACEMENT NOW"
	else:
		buy_button.text = "BUY MANGO - %d JUICE" % BUY_COST
	buy_button.disabled = juice < BUY_COST and not placing_mango
