class_name Pest
extends Node2D

signal defeated(pest: Pest, reward: int)
signal escaped(pest: Pest)

enum Kind { NORMAL, FAST, TANK }

const ESCAPE_X: float = 220.0
const KIND_DATA: Array[Dictionary] = [
	{
		"name": "Gnawer",
		"health": 30,
		"speed": 60.0,
		"reward": 10,
		"radius": 22.0,
		"color": Color("#e36b70"),
	},
	{
		"name": "Skitter",
		"health": 22,
		"speed": 115.0,
		"reward": 12,
		"radius": 19.0,
		"color": Color("#ca86e8")
	},
	{
		"name": "Bruiser",
		"health": 95,
		"speed": 38.0,
		"reward": 25,
		"radius": 29.0,
		"color": Color("#75a8dd"),
	},
]

var kind: Kind = Kind.NORMAL
var lane: int = 0
var health: int = 0
var max_health: int = 0
var speed: float = 0.0
var reward: int = 0
var radius: float = 0.0
var alive: bool = true
var hit_flash: float = 0.0:
	set(value):
		hit_flash = value
		queue_redraw()
var _hit_tween: Tween = null

func configure(pest_kind: Kind, lane_index: int) -> void:
	kind = pest_kind
	lane = lane_index
	
	var stats: Dictionary = KIND_DATA[kind]
	max_health = int(stats["health"])
	health = max_health
	speed = float(stats["speed"])
	reward = int(stats["reward"])
	radius = float(stats["radius"])
	alive = true

func _ready() -> void:
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not alive:
		return
	
	position.x -= speed * delta
	
	if position.x <= ESCAPE_X:
		alive = false
		escaped.emit(self)
		queue_free()

func _draw() -> void:
	var body: Color = body_color()
	
	draw_circle(Vector2(3.0, 4.0), radius + 4.0, Color("#0c2025"))
	draw_circle(Vector2.ZERO, radius, body)
	
	if kind == Kind.FAST:
		draw_line(
			Vector2(10.0, -13.0),
			Vector2(30.0, -27.0),
			Color("#efd3f5"),
			4.0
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
	
	draw_circle(Vector2(-8.0, -5.0), 3.0, Color("#17252b"))
	draw_circle(Vector2(-8.0, 6.0), 3.0, Color("#17252b"))
	
	if hit_flash > 0.0:
		draw_circle(
			Vector2.ZERO,
			radius,
			Color(1.0, 1.0, 1.0, hit_flash * 0.75)
		)
	
	var bar_back: Rect2 = Rect2(
		-24.0,
		-radius - 17.0,
		48.0, 
		6.0
	)
	draw_rect(bar_back, Color("#132126"))
	
	var health_fraction: float = float(health) / float(max_health)
	draw_rect(
		Rect2(
			bar_back.position,
			Vector2(48.0 * health_fraction, 6.0)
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
