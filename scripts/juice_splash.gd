class_name JuiceSplash
extends Node2D

var color: Color = Color("#ffdb67")
var lifetime: float = 0.28
var direction: float = 0.0
var spread: float = 0.7
var droplet_count: int = 8
var max_distance: float = 54.0
var droplet_size: float = 5.5
var ring_radius: float = 26.0

var age: float = 0.0
var _droplets: Array[Dictionary] = []

func _ready() -> void:
	for i in range(droplet_count):
		var angle: float
		if spread >= PI - 0.01:
			angle = TAU * float(i) / float(maxi(1, droplet_count)) + randf_range(-0.22, 0.22)
		else:
			angle = direction + randf_range(-spread, spread)
		
		_droplets.append({
			"dir": Vector2.from_angle(angle),
			"dist": max_distance * randf_range(0.55, 1.15),
			"size": droplet_size * randf_range(0.7, 1.25)
		})

func _process(delta: float) -> void:
	age += delta
	
	if age >= lifetime:
		queue_free()
		return
	
	queue_redraw()

func _draw() -> void:
	var t: float = clampf(age / lifetime, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - t, 3.0)
	var alpha: float = 1.0 - t
	
	if ring_radius > 0.0:
		var r: float = lerpf(8.0, ring_radius, eased)
		draw_circle(Vector2.ZERO, r, Color(color, alpha * 0.14))
		draw_arc(
			Vector2.ZERO,
			r,
			0.0,
			TAU,
			36,
			Color(color, alpha * 0.88),
			lerpf(5.0, 1.2, t)
		)
	for drop in _droplets:
		var pos: Vector2 = (drop["dir"] as Vector2) * (float(drop["dist"]) * eased)
		var size: float = lerpf(float(drop["size"]), 1.2, t)
		draw_circle(pos, size, Color(color, alpha))
		draw_circle(pos, size * 0.45, Color(1.0, 1.0, 1.0, alpha * 0.55))
