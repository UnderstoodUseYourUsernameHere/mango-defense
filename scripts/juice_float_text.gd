class_name JuiceFloatText
extends Node2D

const LIFETIME: float = 0.85

var amount: int = 0
var age: float = 0.0

func _process(delta: float) -> void:
	age += delta
	
	if age >= LIFETIME:
		queue_free()
		return
	
	position.y -= 43.0 * delta
	queue_redraw()

func _draw() -> void:
	var alpha: float = 1.0 - age / LIFETIME
	var message: String = "+%d" % [amount]
	var text_position: Vector2 = Vector2(-31.0, 0.0)
	
	draw_string(
		ThemeDB.fallback_font,
		text_position + Vector2(1.0, 2.0),
		message,
		HORIZONTAL_ALIGNMENT_CENTER,
		62.0,
		19,
		Color(0.02, 0.08, 0.09, alpha)
	)
	draw_string(
		ThemeDB.fallback_font,
		text_position,
		message,
		HORIZONTAL_ALIGNMENT_CENTER,
		62.0,
		19,
		Color(0.94, 1.0, 0.62, alpha)
	)
