class_name JuiceProjectile
extends Node2D

const SPEED: float = 960.0
const HIT_RADIUS: float = 8.0

var active: bool = false
var lane: int = -1
var damage: int = 0
var splash_radius: float = 0.0
var tint: Color = Color.WHITE
var _pulse: float = 0.0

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

func _process(delta: float) -> void:
	if not active:
		return
	
	_pulse += delta * 18.0
	queue_redraw()

func _draw() -> void:
	var head_radius: float = 9.0 if splash_radius > 0.0 else 6.5
	draw_line(
		Vector2(-20.0, 0.0),
		Vector2(-3.0, 0.0),
		Color(tint, 0.35),
		5.0 if splash_radius > 0.0 else 3.5
	)
	draw_circle(Vector2(-15.0, -3.0), 2.3, Color(tint, 0.65))
	draw_circle(Vector2(-22.0, 2.5), 1.7, Color(tint, 0.45))
	
	var tail_tip: Vector2 = Vector2(-head_radius * 1.9, 0.0)
	draw_polygon(
		PackedVector2Array([
			tail_tip,
			Vector2(0.0, -head_radius * 0.85),
			Vector2(head_radius * 0.7, 0.0),
			Vector2(0.0, head_radius * 0.85)
		]),
		PackedColorArray([tint, tint, tint, tint])
	)
	draw_circle(Vector2.ZERO, head_radius, tint)
	draw_circle(
		Vector2(2.0, -2.0),
		head_radius * 0.42,
		Color(1.0, 1.0, 1.0, 0.65)
	)
	
	if splash_radius > 0.0:
		var halo: float = 12.0 + sin(_pulse) * 1.8
		draw_arc(
			Vector2.ZERO,
			halo,
			0.0,
			TAU,
			24,
			Color(1.0, 0.94, 0.65, 0.75),
			2.2
		)
