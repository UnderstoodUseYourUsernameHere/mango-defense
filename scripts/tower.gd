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
var _idle_phase: float = 0.0
var _recoil_offset: float = 0.0
var _shoot_squash: Vector2 = Vector2.ONE
var _mouth_open: float = 0.0
var _shoot_tween: Tween = null

func _ready() -> void:
	_idle_phase = randf() * TAU

func _process(delta: float) -> void:
	_idle_phase += delta * 3.4
	queue_redraw()

func _draw() -> void:
	var skin: Color = data()["skin"]
	var breath: float = sin(_idle_phase)
	var idle_scale: Vector2 = Vector2(
		1.0 + breath * 0.025,
		1.0 - breath * 0.025
	)
	var bob_y: float = -breath * 1.6
	var lean: float = _recoil_offset * 0.012
	
	draw_circle(Vector2(3.0, 6.0), 38.0, Color("#0c2025"))
	for i in range(tier + 1):
		var pip_x: float = (float(i) - float(tier) * 0.5) * 12.0
		draw_circle(Vector2(pip_x, 42.0), 3.5, Color("#fff4c9"))
	
	draw_set_transform(
		Vector2(_recoil_offset, bob_y),
		lean,
		_shoot_squash * idle_scale
	)
	
	if tier == MAX_TIER:
		var pulse_radius: float = 40.0 + sin(_idle_phase * 2.0) * 1.5
		draw_circle(
			Vector2.ZERO,
			pulse_radius,
			Color(1.0, 0.94, 0.65, 0.45),
			false,
			3.0
		)
	draw_circle(Vector2.ZERO, 35.0, skin)
	
	if tier >= 1:
		draw_circle(Vector2(14.0, 10.0), 11.0, Color(1.0, 0.48, 0.35, 0.28))
	
	draw_circle(
		Vector2(-12.0, -12.0),
		9.0,
		Color(1.0, 1.0, 1.0, 0.25)
	)
	
	var leaf_sway: float = sin(_idle_phase * 1.2) * 2.0
	draw_line(
		Vector2(-2.0, -32.0),
		Vector2(5.0, -44.0),
		Color("#68462c"),
		4.0
	)
	draw_circle(
		Vector2(13.0, -40.0 + leaf_sway),
		8.0 if tier == 0 else 9.5,
		Color("#65ad60")
	)
	
	if tier == MAX_TIER:
		var crown: PackedVector2Array = PackedVector2Array([
			Vector2(-12.0, -32.0),
			Vector2(-7.0, -43.0),
			Vector2(0.0, -36.0),
			Vector2(7.0, -44.0),
			Vector2(12.0, -32.0)
		])
		draw_polyline(crown, Color("#fff3b0"), 3.0)
	
	draw_circle(Vector2(4.0, -5.0), 3.5, Color("#213327"))
	draw_circle(Vector2(17.0, -4.0), 3.5, Color("#213327"))
	draw_circle(Vector2(5.0, -6.0), 1.3, Color("#ffffff"))
	draw_circle(Vector2(18.0, -5.0), 1.3, Color("#ffffff"))
	
	if tier >= 1:
		draw_line(Vector2(1.0, -11.0), Vector2(8.0, -9.0), Color("#213327"), 2.0)
		draw_line(Vector2(13.0, -9.0), Vector2(21.0, -11.0), Color("#213327"), 2.0)
	
	var mouth_pos: Vector2 = Vector2(22.0, 7.0)
	var mouth_radius: float = lerpf(3.8, 9.5, _mouth_open)
	draw_circle(mouth_pos, mouth_radius + 2.0, Color("#213327"))
	draw_circle(mouth_pos, mouth_radius, skin.lightened(0.35))
	
	if _mouth_open > 0.1:
		draw_circle(
			mouth_pos,
			mouth_radius * 0.65,
			Color(1.0, 0.98, 0.80, _mouth_open)
		)
	
	if flash_amount > 0.0:
		draw_circle(Vector2.ZERO, 36.0, Color(1.0, 1.0, 1.0, flash_amount * 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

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

func play_shoot() -> void:
	if _shoot_tween != null and _shoot_tween.is_valid():
		_shoot_tween.kill()
	
	_recoil_offset = -9.0
	_shoot_squash = Vector2(0.80, 1.22)
	_mouth_open = 1.0
	flash_amount = maxf(flash_amount, 0.35)
	
	_shoot_tween = create_tween()
	_shoot_tween.tween_property(self, "_recoil_offset", 3.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_shoot_tween.parallel().tween_property(self, "_shoot_squash", Vector2(1.12, 0.90), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_shoot_tween.parallel().tween_property(self, "_mouth_open", 0.45, 0.08)
	_shoot_tween.parallel().tween_property(self, "flash_amount", 0.0, 0.08)
	_shoot_tween.tween_property(self, "_recoil_offset", 0.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shoot_tween.parallel().tween_property(self, "_shoot_squash", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shoot_tween.parallel().tween_property(self, "_mouth_open", 0.0, 0.14)

func cancel_pop() -> void:
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	
	if _shoot_tween != null and _shoot_tween.is_valid():
		_shoot_tween.kill()
	
	_pop_tween = null
	_shoot_tween = null
	scale = Vector2.ONE
	_recoil_offset = 0.0
	_shoot_squash = Vector2.ONE
	_mouth_open = 0.0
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
	play_shoot()
