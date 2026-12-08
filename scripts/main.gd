extends Node2D

@onready var board: GameBoard = $Board

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var click: InputEventMouseButton = event
		
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			var slot: Vector2i = board.slot_at_world_position(click.position)
			
			if board.place_tower(slot):
				print("Planeted at ", slot)
