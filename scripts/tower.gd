class_name MangoTower
extends Node2D

var grid_slot: Vector2i = Vector2i(-1, -1)
var tier: int = 0

func _draw() -> void:
	var skin: Color = Color("#86ba4e")
	
	if tier == 1:
		skin = Color("#f2af43")
	elif tier == 2:
		skin = Color("#ffdb67")
	
	draw_circle(Vector2(3.0, 5.0), 38.0, Color("#0c2025"))
	draw_circle(Vector2.ZERO, 35.0, skin)
	draw_circle(
		Vector2(-12.0, -11.0),
		9.0,
		Color(1.0, 1.0, 1.0, 0.25)
	)
	draw_line(
		Vector2(-2.0, -32.0),
		Vector2(5.0, -44.0),
		Color("#68462c"),
		4.0
	)
	draw_circle(
		Vector2(13.0, -40.0),
		8.0,
		Color("#65ad60")
	)
	
	draw_circle(Vector2(-10.0, 3.0), 3.0, Color("#213327"))
	draw_circle(Vector2(10.0, 3.0), 3.0, Color("#213327"))
	draw_line(
		Vector2(-5.0, 15.0),
		Vector2(5.0, 15.0),
		Color("#213327"),
		2.0
	)
	
	if tier == 2:
		draw_circle(
			Vector2.ZERO,
			39.0,
			Color("#ffefa5"),
			false,
			3.0
		)
