class_name JuiceSplat
extends Node2D

const LIFETIME: float = 4.0

var color: Color = Color("#e36b70")
var base_radius: float = 20.0
var age: float = 0.0
var _blobs: Array[Dictionary] = []

func _ready() -> void:
	for i in range(6):
		var angle: float = randf() * TAU
		var offset_dist: float = randf_range(0.0, base_radius * 0.65)
		_blobs.append({
			"offset": Vector2(cos(angle) * offset_dist, sin(angle) * offset_dist * 0.6),
			"radius": base_radius * randf_range(0.32, 0.72)
		})
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	
	if age >= LIFETIME:
		queue_free()
		return
	
	if age >= LIFETIME * 0.45:
		queue_redraw()

func _draw() -> void:
	var fade: float = 1.0
	if age > LIFETIME * 0.45:
		fade = 1.0 - (age - LIFETIME * 0.45) / (LIFETIME * 0.55)
	
	var puddle_color: Color = Color(color, 0.48 * fade)
	var shine_color: Color = Color(1.0, 1.0, 1.0, 0.16 * fade)
	
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.15, 0.68))
	
	for blob in _blobs:
		draw_circle(blob["offset"], float(blob["radius"]), puddle_color)
	
	draw_circle(Vector2(-base_radius * 0.2, -base_radius * 0.15), base_radius * 0.24, shine_color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
