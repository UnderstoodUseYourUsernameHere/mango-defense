class_name MangoTower
extends Node2D

const MAX_TIER: int = 2
const TIER_DATA: Array[Dictionary] = [
	{
		"name": "Green",
		"skin": Color("#86ba4e"),
		"damage": 10,
		"fire_interval": 0.9,
		"range": 600.0,
		"splash_radius": 0.0,
	},
	{
		"name": "Ripe",
		"skin": Color("#f2af43"),
		"damage": 26,
		"fire_interval": 0.7,
		"range": 700.0,
		"splash_radius": 0.0,
	},
	{
		"name": "Golden",
		"skin": Color("#ffdb67"), ##  I mightve searched for somethigg that was 67, i am sorry.
		"damage": 60,
		"fire_interval": 1.1,
		"range": 800.0,
		"splash_radius": 70.0
	}
]

var grid_slot: Vector2i = Vector2i(-1, -1)
var tier: int = 0
var fire_cooldown: float = 0.0
var flash_amount: float = 0.0:
	set(value):
		flash_amount = value
		queue_redraw()

var _pop_tween: Tween = null

func _draw() -> void:
	var skin: Color = data()["skin"]
	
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
	
	if tier == MAX_TIER:
		draw_circle(
			Vector2.ZERO,
			39.0,
			Color("#ffefa5"),
			false,
			3.0
		)
	
	for i in range(tier + 1):
		var pip_x: float = (float(i) - float(tier) * 0.5) * 12.0
		draw_circle(Vector2(pip_x, 41.0), 3.5, Color("#fff4c9"))
	if flash_amount > 0.0:
		draw_circle(Vector2.ZERO, 36.0, Color(1.0, 1.0, 1.0, flash_amount * 0.85))

func data() -> Dictionary:
	return TIER_DATA[tier]

func tier_name() -> String:
	return data()["name"]

func set_tier(new_tier: int) -> void:
	tier = clampi(new_tier, 0, MAX_TIER)
	queue_redraw()

func can_merge_with(other: MangoTower) -> bool:
	return (
		other != null
		and other != self
		and other.tier == tier
		and tier < MAX_TIER
	)

func play_merge_pop() -> void:
	cancel_pop()
	scale = Vector2(1.45, 0.6)
	flash_amount = 1.0
	
	_pop_tween = create_tween()
	_pop_tween.tween_property(self, "scale", Vector2(0.88, 1.18), 0.08)
	_pop_tween.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_pop_tween.parallel().tween_property(self, "flash_amount", 0.0, 0.3)

func cancel_pop() -> void:
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	
	_pop_tween = null
	scale = Vector2.ONE
	flash_amount = 0.0

static func describe_tier(tier_index: int) -> String:
	var d: Dictionary = TIER_DATA[tier_index]
	var text: String = "%s: %d dmg / %.1fs, %dpx range" % [
		d["name"],
		d["damage"],
		d["fire_interval"],
		int(d["range"])
	]
	if d["splash_radius"] > 0.0:
		text += ", %dpx splash" % int(d["splash_radius"])
	
	return text

func advance_cooldown(delta: float) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - delta)

func ready_to_fire() -> bool:
	return fire_cooldown <= 0.0

func record_shot() -> void:
	fire_cooldown = float(data()["fire_interval"])
