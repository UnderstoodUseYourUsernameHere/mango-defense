class_name MergeBurst
extends Node2D

const LIFETIME: float = 0.45
const DROPLET_COUNT: int = 10

var color: Color = Color("#ffd75e")
var age: float = 0.0
var droplet_dirs: Array[Vector2] = []

func _ready() -> void:
	for i in range(DROPLET_COUNT):
		var angle: float = TAU * float(i) / float(DROPLET_COUNT) + randf_range(-0.25, 0.25)
		droplet_dirs.append(Vector2.from_angle(angle) * randf_range(0.7, 1.2))

func _process(delta: float) -> void:
	age += delta
	
	if age >= LIFETIME:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t: float = age / LIFETIME
	var eased: float = 1.0 - pow(1.0 - t, 3.0)
	var faded: Color = Color(color, 1.0 - t)
	
	draw_arc(Vector2.ZERO, lerpf(30.0, 80.0, eased), 0.0, TAU, 40, faded, lerpf(8.0, 1.0, t))
	for dir in droplet_dirs:
		draw_circle(dir * lerpf(20.0, 90.0, eased), lerpf(7.0, 1.5, t), faded)
