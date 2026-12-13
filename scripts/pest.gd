class_name Pest
extends Node2D

signal defeated(pest: Pest, reward: int)
signal escaped(pest: Pest)

enum Kind { NORMAL, FAST, TANK, BOSS }

const ESCAPE_X: float = 220.0
const KIND_DATA: Array[Dictionary] = [
	{
		"name": "Gnawer",
		"health": 30,
		"speed": 60.0,
		"reward": 10,
		"leak_damage": 1,
		"radius": 22.0,
		"color": Color("#e36b70"),
	},
	{
		"name": "Skitter",
		"health": 22,
		"speed": 115.0,
		"reward": 12,
		"leak_damage": 1,
		"radius": 19.0,
		"color": Color("#ca86e8")
	},
	{
		"name": "Bruiser",
		"health": 95,
		"speed": 38.0,
		"reward": 25,
		"leak_damage": 4,
		"radius": 29.0,
		"color": Color("#75a8dd"),
	},
	{
		"name": "Mango Maw",
		"health": 340,
		"speed": 38.0,
		"reward": 70,
		"leak_damage": 5,
		"radius": 39.0,
		"color": Color("#d870ae")
	}
]

var kind: Kind = Kind.NORMAL
var lane: int = 0
var health: int = 0
var max_health: int = 0
var speed: float = 0.0
var reward: int = 0
var leak_damage: int = 0
var radius: float = 0.0
var alive: bool = true
var hit_flash: float = 0.0:
	set(value):
		hit_flash = value
		queue_redraw()
var _hit_tween: Tween = null
var _walk_phase: float = 0.0
var hit_squish: Vector2 = Vector2.ONE
var hit_nudge: float = 0.0
var _squish_tween: Tween = null

func configure(pest_kind: Kind, lane_index: int) -> void:
	kind = pest_kind
	lane = lane_index
	
	var stats: Dictionary = KIND_DATA[kind]
	max_health = int(stats["health"])
	health = max_health
	speed = float(stats["speed"])
	reward = int(stats["reward"])
	leak_damage = int(stats["leak_damage"])
	radius = float(stats["radius"])
	alive = true

func _ready() -> void:
	_walk_phase = randf() * TAU
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not alive:
		return
	
	position.x -= speed * delta
	_walk_phase += delta * (speed * 0.14)
	queue_redraw()
	
	if position.x <= ESCAPE_X:
		alive = false
		escaped.emit(self)
		queue_free()

func _draw() -> void:
	var body: Color = body_color()
	var hop: float = -absf(sin(_walk_phase)) * (5.0 if kind == Kind.FAST else 3.0)
	var tilt: float = sin(_walk_phase) * (0.09 if kind == Kind.FAST else 0.05)
	
	draw_circle(
		Vector2(2.0, radius * 0.25 + 4.0),
		radius * 0.96,
		Color(0.04, 0.11, 0.13, 0.65)
	)
	draw_set_transform(Vector2(hit_nudge, hop), tilt, hit_squish)
	
	var stride: float = sin(_walk_phase) * 5.0
	draw_circle(Vector2(-radius * 0.45 + stride, radius * 0.72), 4.5, body.darkened(0.35))
	draw_circle(Vector2(radius * 0.35 - stride, radius * 0.72), 4.5, body.darkened(0.35))
	
	draw_circle(Vector2.ZERO, radius, body)
	draw_circle(Vector2(-radius * 0.28, -radius * 0.32), radius * 0.30, Color(1.0, 1.0, 1.0, 0.18))
	
	if kind == Kind.FAST:
		draw_line(
			Vector2(10.0, -13.0),
			Vector2(31.0, -27.0),
			Color("#efd3f5"),
			4.0
		)
		draw_line(
			Vector2(14.0, -4.0),
			Vector2(34.0, -10.0),
			Color("#efd3f5"),
			3.0
		)
	elif kind == Kind.TANK:
		draw_arc(
			Vector2.ZERO,
			radius + 3.0,
			0.0,
			TAU,
			32,
			Color("#c4d9ee"),
			4.0
		)
		draw_arc(
			Vector2(4.0, 0.0),
			radius * 0.65,
			-1.1,
			1.1,
			16,
			Color("#a7c4e3"),
			3.0
		)
	elif kind == Kind.BOSS:
		draw_arc(
			Vector2.ZERO,
			radius + 5.0,
			0.0,
			TAU,
			40,
			Color("#ffd893"),
			5.0
		)
		draw_line(
			Vector2(-21.0, -35.0),
			Vector2(-29.0, -51.0),
			Color("#ffd893"),
			5.0
		)
		draw_line(
			Vector2(0.0, -40.0),
			Vector2(0.0, -58.0),
			Color("#ffd893"),
			5.0
		)
		draw_line(
			Vector2(21.0, -35.0),
			Vector2(29.0, -51.0),
			Color("#ffd893"),
			5.0
		)
	
	if hit_flash > 0.25:
		draw_line(Vector2(-12.0, -9.0), Vector2(-5.0, -5.0), Color("#17252b"), 2.5)
		draw_line(Vector2(-12.0, -1.0), Vector2(-5.0, -5.0), Color("#17252b"), 2.5)
		draw_line(Vector2(-12.0, 3.0), Vector2(-5.0, 7.0), Color("#17252b"), 2.5)
		draw_line(Vector2(-12.0, 11.0), Vector2(-5.0, 7.0), Color("#17252b"), 2.5)
	else:
		draw_circle(Vector2(-8.0, -5.0), 3.3, Color("#17252b"))
		draw_circle(Vector2(-8.0, 6.0), 3.3, Color("#17252b"))
		draw_line(Vector2(-13.0, -11.0), Vector2(-4.0, -8.0), Color("#17252b"), 2.0)
	
	if hit_flash > 0.0:
		draw_circle(
			Vector2.ZERO,
			radius,
			Color(1.0, 1.0, 1.0, hit_flash * 0.75)
		)
	
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	
	var bar_width: float = 66.0 if kind == Kind.BOSS else 40.0
	var bar_back: Rect2 = Rect2(
		-bar_width * 0.5,
		-radius - 19.0,
		bar_width,
		6.0
	)
	draw_rect(bar_back, Color("#132126"))
	
	var health_fraction: float = float(health) / float(max_health)
	draw_rect(
		Rect2(
			bar_back.position,
			Vector2(bar_width * health_fraction, 6.0)
		),
		Color("#e9f48f")
	)

func body_color() -> Color:
	return KIND_DATA[kind]["color"]

func take_damage(amount: int) -> void:
	if not alive or amount <= 0:
		return
	
	health = maxi(0, health - amount)
	queue_redraw()
	
	if health == 0:
		alive = false
		defeated.emit(self, reward)
		queue_free()
		return
	
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	
	hit_flash = 1.0
	_hit_tween = create_tween()
	_hit_tween.tween_property(self, "hit_flash", 0.0, 0.15)
	if _squish_tween != null and _squish_tween.is_valid():
		_squish_tween.kill()
	
	hit_squish = Vector2(0.76, 1.24)
	hit_nudge = 5.0
	_squish_tween = create_tween()
	_squish_tween.tween_property(self, "hit_squish", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_squish_tween.parallel().tween_property(self, "hit_nudge", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
