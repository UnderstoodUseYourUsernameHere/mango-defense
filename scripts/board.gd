class_name GameBoard
extends Node2D

signal tower_merged(tower: MangoTower)
signal pest_defeated(reward: int, lane: int)
signal pest_escaped(lane: int, damage: int)

enum DropResult { MOVED, MERGED, RETURNED, TIER_MISMATCH, MAX_TIER }
enum PreviewKind { NONE, VALID, MERGE, INVALID }

@onready var towers_root: Node2D = $Towers
@onready var splats_root: Node2D = $Splats
@onready var pests_root: Node2D = $Pests
@onready var projectiles_root: Node2D = $Projectiles
@onready var effects_root: Node2D = $Effects

const TOWER_SCENE: PackedScene = preload("res://scenes/tower.tscn")
const PEST_SCENE: PackedScene = preload("res://scenes/pests.tscn")
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectile.tscn")
const MAX_PROJECTILE_POOL: int = 48
const PEST_SPAWN_X: float = 1200.0

const ROW_COUNT: int = 3
const COLUMN_COUNT: int = 5

const FIRST_SLOT_CENTER: Vector2 = Vector2(340.0, 205.0)
const SLOT_STEP: Vector2 = Vector2(120.0, 150.0)
const SLOT_SIZE: Vector2 = Vector2(94.0, 94.0)
const INVALID_SLOT: Vector2i = Vector2i(-1, -1)

const REFUND_BY_TIER: Array[int] = [10, 20, 40]
const MAX_SPLATS: int = 28

var towers_by_slot: Dictionary = {}
var active_pests: Array[Pest] = []
var active_projectiles: Array[JuiceProjectile] = []
var projectile_pool: Array[JuiceProjectile] = []
var placement_active: bool = false
var preview_slot: Vector2i = INVALID_SLOT
var drag_active: bool = false
var drag_tier: int = -1
var drag_origin: Vector2i = INVALID_SLOT
var inspected_slot: Vector2i = INVALID_SLOT
var tank_health: int = 15
var max_tank_health: int = 15
var tank_hit_flash: float = 0.0
var _base_position: Vector2 = Vector2.ZERO
var _shake_strength: float = 0.0
var _anim_time: float = 0.0
var lane_threats: Array[Dictionary] = []


func slot_center(slot: Vector2i) -> Vector2:
	return FIRST_SLOT_CENTER + Vector2(
		float(slot.x) * SLOT_STEP.x,
		float(slot.y) * SLOT_STEP.y
	)

func is_valid_slot(slot: Vector2i) -> bool:
	return (
		slot.x >= 0
		and slot.x < COLUMN_COUNT
		and slot.y >= 0
		and slot.y < ROW_COUNT
	)

func slot_at_world_position(world_position: Vector2) -> Vector2i:
	var point: Vector2 = to_local(world_position)
	
	for row in range(ROW_COUNT):
		for col in range(COLUMN_COUNT):
			var slot: Vector2i = Vector2i(col, row)
			var hitbox: Rect2 = Rect2(
				slot_center(slot) - SLOT_SIZE * 0.5,
				SLOT_SIZE
			)
			
			if hitbox.has_point(point):
				return slot
	return INVALID_SLOT

func _ready() -> void:
	_base_position = position

func _process(delta: float) -> void:
	_anim_time = wrapf(_anim_time + delta, 0.0, TAU * 100.0)
	
	if _shake_strength > 0.01:
		_shake_strength = lerpf(_shake_strength, 0.0, minf(1.0, delta * 18.0))
		position = _base_position + Vector2(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength, _shake_strength)
		)
	elif position != _base_position:
		_shake_strength = 0.0
		position = _base_position
	
	if tank_health <= 0.0:
		return
	
	if tank_hit_flash > 0.0:
		tank_hit_flash = maxf(0.0, tank_hit_flash - delta * 3.0)
	
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color("#101b22"))
	draw_rect(Rect2(0.0, 0.0, 1280.0, 130.0), Color("#172930"))
	draw_rect(Rect2(0.0, 588.0, 1280.0, 132.0), Color("#172930"))
	draw_line(Vector2(0.0, 130.0), Vector2(1280.0, 130.0), Color("#41605b"), 2.0)
	draw_line(Vector2(0.0, 588.0), Vector2(1280.0, 588.0), Color("#41605b"), 2.0)
	
	for dot_x in range(20, 1280, 40):
		draw_circle(Vector2(float(dot_x), 119.0), 1.5, Color(1.0, 1.0, 1.0, 0.09))
		draw_circle(Vector2(float(dot_x), 600.0), 1.5, Color(1.0, 1.0, 1.0, 0.09))
	
	var tank_frame: Rect2 = Rect2(78.0, 147.0, 136.0, 418.0)
	var tank_inside: Rect2 = Rect2(91.0, 161.0, 110.0, 390.0)
	var fraction: float = clampf(
		float(tank_health) / float(max_tank_health),
		0.0,
		1.0
	)
	draw_rect(tank_frame, Color("#09181d"))
	draw_rect(tank_inside, Color("#1a3335"))
	
	var fill_height: float = tank_inside.size.y * fraction
	var fill_color: Color = Color("#60c782") if fraction > 0.33 else Color("#ed7970")
	var surface_y: float = tank_inside.end.y - fill_height
	
	if fill_height > 4.0:
		var wave_points: PackedVector2Array = PackedVector2Array()
		var segments: int = 10
		for i in range(segments + 1):
			var wx: float = tank_inside.position.x + (float(i) / float(segments)) * tank_inside.size.x
			var wave: float = sin(_anim_time * 3.4 + float(i) * 0.75) * minf(3.0, fill_height * 0.25)
			wave_points.append(Vector2(wx, clampf(surface_y + wave, tank_inside.position.y, tank_inside.end.y)))
		wave_points.append(Vector2(tank_inside.end.x, tank_inside.end.y))
		wave_points.append(Vector2(tank_inside.position.x, tank_inside.end.y))
		draw_colored_polygon(wave_points, fill_color)
		
		draw_rect(
			Rect2(tank_inside.position.x, surface_y, tank_inside.size.x, minf(5.0, fill_height)),
			fill_color.lightened(0.28)
		)
		
		for b in range(5):
			var b_prog: float = fmod(_anim_time * (0.28 + float(b) * 0.07) + float(b) * 0.21, 1.0)
			var bx: float = tank_inside.position.x + 16.0 + float((b * 23) % 78)
			var by: float = lerpf(tank_inside.end.y - 8.0, surface_y + 8.0, b_prog)
			if by > surface_y + 4.0 and by < tank_inside.end.y - 4.0:
				draw_circle(Vector2(bx, by), 2.5 + float(b % 2), Color(1.0, 1.0, 1.0, 0.25))
	
	for mark in range(1, 5):
		var mark_y: float = tank_inside.position.y + float(mark) * tank_inside.size.y / 5.0
		draw_line(
			Vector2(tank_inside.position.x + 6.0, mark_y),
			Vector2(tank_inside.end.x - 6.0, mark_y),
			Color(1.0, 1.0, 1.0, 0.22),
			2.0
		)
	
	draw_rect(
		Rect2(tank_inside.position.x + 7.0, tank_inside.position.y + 8.0, 10.0, tank_inside.size.y - 16.0),
		Color(1.0, 1.0, 1.0, 0.07)
	)
	
	if tank_hit_flash > 0.0:
		draw_rect(
			tank_inside,
			Color(1.0, 0.25, 0.20, tank_hit_flash * 0.45)
		)
	
	var frame_color: Color = Color("#a3c8a7")
	if tank_health > 0 and tank_health <= 4:
		var warn: float = 0.5 + 0.5 * sin(_anim_time * 7.0)
		frame_color = frame_color.lerp(Color("#ff6b6b"), warn * 0.85)
	
	draw_rect(tank_frame, frame_color, false, 5.0)
	draw_rect(Rect2(98.0, 138.0, 96.0, 9.0), Color("#ddb966"))
	draw_rect(Rect2(98.0, 565.0, 96.0, 9.0), Color("#ddb966"))
	draw_circle(Vector2(106.0, 142.5), 2.2, Color("#5f451e"))
	draw_circle(Vector2(186.0, 142.5), 2.2, Color("#5f451e"))
	 
	for row in range(ROW_COUNT):
		var y: float = FIRST_SLOT_CENTER.y + float(row) * SLOT_STEP.y
		var lane_rect: Rect2 = Rect2(224.0, y - 63.0, 1016.0, 126.0)
		
		draw_rect(lane_rect.grow(3.0), Color("#09191e"))
		draw_rect(
			lane_rect,
			Color("#21343a") if row % 2 == 0 else Color("#253b3f")
		)
		draw_rect(lane_rect, Color("#496c67"), false, 2.0)
		draw_line(
			Vector2(225.0, y - 54.0),
			Vector2(1239.0, y - 54.0),
			Color("#35534f"),
			2.0
		)
		draw_line(
			Vector2(225.0, y + 54.0),
			Vector2(1239.0, y + 54.0),
			Color("#35534f"),
			2.0
		)
		draw_line(
			Vector2(225.0, y),
			Vector2(1239.0, y),
			Color("#315056"),
			3.0
		)
		
		var belt_offset: float = fmod(_anim_time * 36.0, 64.0)
		var chevron_x: float = 250.0 + (64.0 - belt_offset)
		while chevron_x < 1205.0:
			var chev_color: Color = Color("#2f4c4d")
			draw_line(Vector2(chevron_x + 9.0, y - 38.0), Vector2(chevron_x - 6.0, y), chev_color, 2.0)
			draw_line(Vector2(chevron_x - 6.0, y), Vector2(chevron_x + 9.0, y + 38.0), chev_color, 2.0)
			chevron_x += 64.0
		
		var lane_danger: bool = false
		for pest in active_pests:
			if pest.alive and pest.lane == row and pest.position.x < 360.0:
				lane_danger = true
				break
		
		if lane_danger:
			var danger_alpha: float = 0.16 + 0.14 * sin(_anim_time * 10.0)
			draw_rect(Rect2(226.0, y - 56.0, 76.0, 112.0), Color(1.0, 0.30, 0.25, danger_alpha))
		draw_string(
			ThemeDB.fallback_font,
			Vector2(239.0, y - 37.0),
			"0%d" % [row + 1],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			16,
			Color("#a9cbbd")
		)
		
		var chute_rect: Rect2 = Rect2(1214.0, y - 50.0, 28.0, 100.0)
		draw_rect(chute_rect, Color("#0d1a20"))
		draw_rect(chute_rect, Color("#567972"), false, 2.0)
		draw_rect(Rect2(1218.0, y - 42.0, 6.0, 84.0), Color("#f2af43", 0.35))
		
		if row < lane_threats.size():
			var threat: Dictionary = lane_threats[row]
			var total: int = int(threat.get("total", 0))
			if total > 0:
				var pip_y: float = y - 24.0
				var kinds_order: Array[Dictionary] = [
					{"key": "N", "color": Pest.KIND_DATA[Pest.Kind.NORMAL]["color"]},
					{"key": "F", "color": Pest.KIND_DATA[Pest.Kind.FAST]["color"]},
					{"key": "T", "color": Pest.KIND_DATA[Pest.Kind.TANK]["color"]},
					{"key": "B", "color": Pest.KIND_DATA[Pest.Kind.BOSS]["color"]},
				]
				for item in kinds_order:
					var count: int = int(threat.get(item["key"], 0))
					if count > 0:
						var tag_color: Color = item["color"]
						draw_circle(Vector2(1174.0, pip_y), 6.0, tag_color)
						if item["key"] == "B":
							draw_circle(Vector2(1174.0, pip_y), 8.5, Color("#ffd893"), false, 2.0)
						draw_string(
							ThemeDB.fallback_font,
							Vector2(1184.0, pip_y + 5.0),
							"x%d" % count,
							HORIZONTAL_ALIGNMENT_LEFT,
							-1.0,
							14,
							Color("#eef6e0")
						)
						pip_y += 17.0
		
		draw_rect(Rect2(194.0, y - 16.0, 36.0, 32.0), Color("#a86d34"))
		draw_rect(Rect2(194.0, y - 10.0, 36.0, 20.0), Color("#ffbf69"))
		var pulse_x: float = 224.0 - fmod(_anim_time * 32.0 + float(row) * 11.0, 28.0)
		draw_circle(Vector2(pulse_x, y), 5.0, Color(1.0, 0.96, 0.72, 0.65))
		draw_circle(Vector2(202.0, y), 16.0, Color("#e6a54e"))
		draw_circle(Vector2(202.0, y), 7.0, Color("#fff0af"))
		
		for col in range(COLUMN_COUNT):
			var slot: Vector2i = Vector2i(col, row)
			var center: Vector2 = slot_center(slot)
			var slot_rect: Rect2 = Rect2(
				center - SLOT_SIZE * 0.5,
				SLOT_SIZE
			)
			draw_rect(slot_rect.grow(4.0), Color("#0b1d21"))
			draw_rect(slot_rect, Color("#25443e"))
			draw_rect(slot_rect.grow(-5.0), Color("#648d79"), false, 2.0)
			
			draw_line(
				slot_rect.position + Vector2(10.0, 9.0),
				Vector2(slot_rect.end.x - 10.0, slot_rect.position.y + 9.0),
				Color("#638b78"),
				2.0
			)
			draw_circle(
				slot_rect.position + Vector2(10.0, 83.0),
				2.5,
				Color("#8db69b")
			)
			draw_circle(
				slot_rect.position + Vector2(84.0, 83.0),
				2.5,
				Color("#8db69b")
			)
			
			if drag_active and slot == drag_origin and not has_tower(slot):
				draw_arc(center, 35.0, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.22), 2.0)
			match _preview_kind(slot):
				PreviewKind.VALID:
					var preview_tier: int = drag_tier if drag_active else 0
					var ghost_skin: Color = MangoTower.TIER_DATA[preview_tier]["skin"]
					var pulse: float = 0.75 + 0.25 * sin(_anim_time * 7.0)
					draw_rect(slot_rect.grow(5.0), Color("#cbef81", pulse), false, 4.0)
					draw_circle(center, 33.0, Color(ghost_skin, 0.45))
					draw_circle(center + Vector2(20.0, 6.0), 4.0, Color(1.0, 1.0, 1.0, 0.45))
				PreviewKind.MERGE:
					var m_pulse: float = 42.0 + sin(_anim_time * 9.0) * 3.0
					draw_rect(slot_rect.grow(6.0), Color("#ffd75e"), false, 5.0)
					draw_circle(center, m_pulse, Color(1.0, 0.84, 0.35, 0.28))
					draw_string(
						ThemeDB.fallback_font,
						center + Vector2(-36.0, -49.0),
						"MERGE!",
						HORIZONTAL_ALIGNMENT_CENTER,
						72.0,
						15,
						Color("#ffe885")
					)
				PreviewKind.INVALID:
					draw_rect(slot_rect.grow(5.0), Color("#f17480"), false, 4.0)
	
	if is_valid_slot(inspected_slot):
		var inspected: MangoTower = get_tower(inspected_slot)
		
		if inspected != null:
			var origin: Vector2 = slot_center(inspected_slot)
			var rail_start: float = origin.x + 38.0
			var rail_end: float = minf(
				1235.0,
				origin.x + float(inspected.data()["range"])
			)
			
			draw_rect(
				Rect2(
					rail_start,
					origin.y - 9.0,
					maxf(0.0, rail_end - rail_start),
					18.0
				),
				Color(1.0, 0.83, 0.37, 0.12)
			)
			draw_line(
				Vector2(rail_start, origin.y),
				Vector2(rail_end, origin.y),
				Color(1.0, 0.86, 0.44, 0.58),
				2.0
			)
	
			var splash_r: float = float(inspected.data()["splash_radius"])
			if splash_r > 0.0:
				draw_arc(
				Vector2(rail_end, origin.y),
				splash_r,
				0.0,
				TAU,
				32,
				Color(1.0, 0.86, 0.44, 0.36),
				2.0
			)
		
	if placement_active and not is_valid_slot(preview_slot):
		var mouse_pos: Vector2 = get_local_mouse_position()
		if Rect2(16.0, 130.0, 1248.0, 458.0).has_point(mouse_pos):
			var green_skin: Color = MangoTower.TIER_DATA[0]["skin"]
			draw_circle(mouse_pos, 30.0, Color(green_skin, 0.48))
			draw_circle(mouse_pos, 32.0, Color("#cbef81", 0.55), false, 2.0)

func has_tower(slot: Vector2i) -> bool:
	return towers_by_slot.has(slot)

func place_tower(slot: Vector2i) -> bool:
	if not is_valid_slot(slot) or has_tower(slot):
		return false
	
	var tower: MangoTower = TOWER_SCENE.instantiate() as MangoTower
	towers_root.add_child(tower)
	
	return place_existing_tower(tower, slot)

func set_preview(
	slot: Vector2i,
	placing: bool,
	dragged_tier: int = -1,
	origin: Vector2i = INVALID_SLOT
) -> void:
	var dragging: bool = dragged_tier >= 0
	
	if (
		preview_slot == slot
		and placement_active == placing
		and drag_active == dragging
		and drag_tier == dragged_tier
		and drag_origin == origin
	):
		return
	
	preview_slot = slot
	placement_active = placing
	drag_active = dragging
	drag_tier = dragged_tier
	drag_origin = origin
	queue_redraw()

func clear_preview() -> void:
	set_preview(INVALID_SLOT, false)

func _preview_kind(slot: Vector2i) -> PreviewKind:
	if slot != preview_slot:
		return PreviewKind.NONE
	
	if placement_active:
		return PreviewKind.INVALID if has_tower(slot) else PreviewKind.VALID
	
	if drag_active:
		if not has_tower(slot):
			return PreviewKind.VALID
		
		var target: MangoTower = get_tower(slot)
		
		if target.tier == drag_tier and drag_tier < MangoTower.MAX_TIER:
			return PreviewKind.MERGE
		return PreviewKind.INVALID
	return PreviewKind.NONE

func get_tower(slot: Vector2i) -> MangoTower:
	return towers_by_slot.get(slot, null) as MangoTower

func pick_up_tower(slot: Vector2i) -> MangoTower:
	var tower: MangoTower = get_tower(slot)
	
	if tower == null:
		return null
	
	towers_by_slot.erase(slot)
	tower.grid_slot = INVALID_SLOT
	tower.cancel_pop()
	return tower

func place_existing_tower(tower: MangoTower, slot: Vector2i) -> bool:
	if tower == null or not is_valid_slot(slot) or has_tower(slot):
		return false
	
	towers_by_slot[slot] = tower
	tower.grid_slot = slot
	tower.position = slot_center(slot)
	tower.scale = Vector2.ONE
	tower.z_index = 0
	return true

func resolve_drop(
	tower: MangoTower,
	from_slot: Vector2i,
	to_slot: Vector2i
) -> DropResult:
	if is_valid_slot(to_slot) and to_slot != from_slot:
		if not has_tower(to_slot):
			place_existing_tower(tower, to_slot)
			return DropResult.MOVED
		
		var target: MangoTower = get_tower(to_slot)
		
		if tower.can_merge_with(target):
			_merge_into(target, tower)
			return DropResult.MERGED
		_return_home(tower, from_slot)
		
		if target.tier == tower.tier:
			return DropResult.MAX_TIER
		return DropResult.TIER_MISMATCH
	
	_return_home(tower, from_slot)
	return DropResult.RETURNED

func _return_home(tower: MangoTower, from_slot: Vector2i) -> void:
	if not place_existing_tower(tower, from_slot):
		push_error("Could not return tower to %s; slot was taken" % from_slot)

func _merge_into(target: MangoTower, consumed: MangoTower) -> void:
	target.set_tier(target.tier + 1)
	consumed.queue_free()
	target.play_merge_pop()
	_spawn_merge_burst(target.position, target.data()["skin"], target.tier)
	add_shake(4.0)
	tower_merged.emit(target)

func _spawn_merge_burst(at: Vector2, color: Color, tier: int) -> void:
	var burst: MergeBurst = MergeBurst.new()
	burst.color = color
	burst.position = at
	burst.scale = Vector2.ONE * (1.0 + 0.35 * float(tier))
	effects_root.add_child(burst)

func spawn_pest(
	lane: int,
	kind: Pest.Kind = Pest.Kind.NORMAL,
) -> Pest:
	if lane < 0 or lane >= ROW_COUNT:
		push_error("Tried to spawn a pest in an invalid lane %d!" % lane)
		return null
	
	var pest: Pest = PEST_SCENE.instantiate() as Pest
	pest.configure(kind, lane)
	pest.position =Vector2(
		PEST_SPAWN_X,
		FIRST_SLOT_CENTER.y + float(lane) * SLOT_STEP.y
	)
	
	pest.defeated.connect(_on_pest_defeated)
	pest.escaped.connect(_on_pest_escaped)
	
	pests_root.add_child(pest)
	active_pests.append(pest)
	return pest

func _on_pest_defeated(pest: Pest, reward: int) -> void:
	active_pests.erase(pest)
	_spawn_combat_burst(pest.position, pest.body_color(), 0.65)
	_spawn_juice_splash(
		pest.position,
		pest.body_color(),
		0.0,
		PI,
		12 if pest.kind == Pest.Kind.BOSS else 8,
		72.0 if pest.kind == Pest.Kind.BOSS else 52.0,
		6.5,
		46.0 if pest.kind == Pest.Kind.BOSS else 30.0,
		0.34
	)
	_spawn_splat(pest.position + Vector2(0.0, 8.0), pest.body_color(), pest.radius * 0.9)
	add_shake(7.0 if pest.kind == Pest.Kind.BOSS else 2.2)
	_show_juice_reward(pest.position, reward)
	pest_defeated.emit(reward, pest.lane)

func _on_pest_escaped(pest: Pest) -> void:
	active_pests.erase(pest)
	add_shake(6.5)
	pest_escaped.emit(pest.lane, pest.leak_damage)

func _physics_process(delta: float) -> void:
	for value in towers_by_slot.values():
		var tower: MangoTower = value as MangoTower
		tower.advance_cooldown(delta)
		
		if not tower.ready_to_fire():
			continue
		
		var target: Pest = find_target(
			tower.grid_slot.y,
			tower.position.x,
			float(tower.data()["range"])
		)
		
		if target != null:
			tower.record_shot()
			fire_projectile(tower)
	
	for value in active_projectiles.duplicate():
		var projectile: JuiceProjectile = value as JuiceProjectile
		var old_x: float = projectile.position.x
		var next_x: float = old_x + JuiceProjectile.SPEED * delta
		
		var hit_pest: Pest = _find_projectile_hit(
			projectile.lane,
			old_x,
			next_x,
			projectile.position.y
		)
		
		if hit_pest != null:
			projectile.position.x = clampf(
				hit_pest.position.x,
				old_x,
				next_x
			)
			_apply_projectile_hit(hit_pest, projectile)
			_recycle_projectile(projectile)
		else:
			projectile.position.x = next_x
			
			if next_x >= 1280.0:
				_recycle_projectile(projectile)

func find_target(
	lane: int,
	tower_x: float,
	attack_range: float
) -> Pest:
	var chosen: Pest = null
	
	for pest in active_pests:
		if not pest.alive or pest.lane != lane:
			continue
		
		var distance_ahead: float = pest.position.x - tower_x
		
		if distance_ahead <= 30.0 or distance_ahead > attack_range:
			continue
		
		if chosen == null or pest.position.x < chosen.position.x:
			chosen = pest
	return chosen

func fire_projectile(tower: MangoTower) -> void:
	var projectile: JuiceProjectile
	
	if projectile_pool.is_empty():
		projectile = PROJECTILE_SCENE.instantiate() as JuiceProjectile
		projectiles_root.add_child(projectile)
	else:
		projectile = projectile_pool.pop_back()
	
	projectile.launch(
		tower.position + Vector2(38.0, 6.0),
		tower.grid_slot.y,
		tower.data()
	)
	active_projectiles.append(projectile)
	var muzzle_pos: Vector2 = tower.position + Vector2(32.0, 6.0)
	_spawn_juice_splash(muzzle_pos, tower.data()["skin"], 0.0, 0.55, 6, 40.0, 4.2, 18.0, 0.20)

func _recycle_projectile(projectile: JuiceProjectile) -> void:
	if not projectile.active:
		return
	
	active_projectiles.erase(projectile)
	projectile.park()
	
	if projectile_pool.size() < MAX_PROJECTILE_POOL:
		projectile_pool.append(projectile)
	else:
		projectile.queue_free()

func _find_projectile_hit(
	lane: int,
	start_x: float,
	end_x: float,
	projectile_y: float,
) -> Pest:
	var chosen: Pest = null
	
	for pest in active_pests:
		if not pest.alive or pest.lane != lane:
			continue
		
		var reach: float = pest.radius + JuiceProjectile.HIT_RADIUS
		
		if pest.position.x + reach < start_x:
			continue
		
		if pest.position.x - reach > end_x:
			continue
		
		if absf(pest.position.y - projectile_y) > reach:
			continue
		
		if chosen == null or pest.position.x < chosen.position.x:
			chosen = pest
	return chosen

func _apply_projectile_hit(
	primary: Pest,
	projectile: JuiceProjectile
) -> void:
	var impact_position: Vector2 = primary.position
	
	if projectile.splash_radius > 0.0:
		var victims: Array[Pest] = active_pests.duplicate()
		
		for pest in victims:
			if not pest.alive or pest.lane != projectile.lane:
				continue
			
			if pest.position.distance_to(impact_position) <= projectile.splash_radius:
				pest.take_damage(projectile.damage)
	else:
		primary.take_damage(projectile.damage)
	
	if projectile.splash_radius > 0.0:
		_spawn_juice_splash(
			impact_position,
			projectile.tint,
			0.0,
			PI,
			14,
			projectile.splash_radius * 0.95,
			6.5,
			projectile.splash_radius,
			0.34
		)
		_spawn_splat(impact_position + Vector2(0.0, 6.0), projectile.tint, 24.0)
		add_shake(2.8)
	else:
		_spawn_juice_splash(
			impact_position,
			projectile.tint,
			0.0,
			1.15,
			7,
			46.0,
			4.8,
			22.0,
			0.24
		)
	

func _spawn_combat_burst(
	at: Vector2,
	color: Color,
	size: float
) -> void:
	var burst: MergeBurst = MergeBurst.new()
	burst.position = at
	burst.color = color
	burst.scale = Vector2.ONE * size
	effects_root.add_child(burst)

func set_inspection(slot: Vector2i) -> void:
	if inspected_slot == slot:
		return
	
	inspected_slot = slot
	queue_redraw()

func set_tank_health(current: int, maximum: int) -> void:
	max_tank_health = maxi(1, maximum)
	var next_health: int = clampi(current, 0, max_tank_health)
	
	if next_health < tank_health:
		tank_hit_flash = 1.0
	
	tank_health = next_health
	queue_redraw()

func sell_tower(slot: Vector2i) -> int:
	var tower: MangoTower = get_tower(slot)
	
	if tower == null:
		return 0 
	
	var refund: int = REFUND_BY_TIER[tower.tier]
	var old_position: Vector2 = tower.position
	var old_color: Color = tower.data()["skin"]
	
	towers_by_slot.erase(slot)
	tower.cancel_pop()
	tower.queue_free()
	
	_spawn_combat_burst(old_position, old_color, 0.35)
	_show_juice_reward(old_position, refund)
	queue_redraw()
	return refund

func _show_juice_reward(at: Vector2, amount: int) -> void:
	var text: JuiceFloatText = JuiceFloatText.new()
	text.amount = amount
	text.position = at + Vector2(0.0, -31.0)
	effects_root.add_child(text)

func _spawn_juice_splash(
	at: Vector2,
	color: Color,
	direction: float,
	spread: float,
	count: int,
	distance: float,
	size: float,
	ring_radius: float,
	lifetime: float
) -> void:
	var splash: JuiceSplash = JuiceSplash.new()
	splash.position = at
	splash.color = color
	splash.direction = direction
	splash.spread = spread
	splash.droplet_count = count
	splash.max_distance = distance
	splash.droplet_size = size
	splash.ring_radius = ring_radius
	splash.lifetime = lifetime
	effects_root.add_child(splash)

func add_shake(amount: float) -> void:
	_shake_strength = minf(7.5, maxf(_shake_strength, amount))

func reset_shake() -> void:
	_shake_strength = 0.0
	position = _base_position

func _spawn_splat(at: Vector2, color: Color, size: float) -> void:
	if splats_root.get_child_count() >= MAX_SPLATS:
		splats_root.get_child(0).queue_free()
	
	var splat: JuiceSplat = JuiceSplat.new()
	splat.position = at
	splat.color = color
	splat.base_radius = size
	splats_root.add_child(splat)

func set_lane_threats(threats: Array[Dictionary]) -> void:
	lane_threats = threats
	queue_redraw()
