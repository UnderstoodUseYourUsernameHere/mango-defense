class_name JuiceProjectile
extends Node2D

const SPEED: float = 960.0
const HIT_RADIUS: float = 8.0

var active: bool = false
var lane: int = -1
var damage: int = 0
var splash_radius: float = 0.0
var tint: Color = Color.WHITE

func launch(
	at: Vector2,
	lane_index: int,
	tower_data: Dictionary,
) -> void:
	position = at
	lane = lane_index
	damage = int(tower_data["damage"])
	splash_radius = float(tower_data["splash_radius"])
	tint = tower_data["skin"]
	active = true
	show()
	queue_redraw()

func park() -> void:
	active = false
	hide()

func _draw() -> void:
	draw_line(
		Vector2(-13.0, 0.0),
		Vector2(4.0, 0.0),
		Color(tint, 0.45),
		4.0
	)
	
	var head_radius: float = 8.0 if splash_radius > 0.0 else 6.0
	draw_circle(Vector2.ZERO, head_radius, tint)
	
	if splash_radius > 0.0:
		draw_arc(
			Vector2.ZERO,
			11.0,
			0.0,
			TAU,
			24,
			Color(tint, 0.7),
			2.0
		)
