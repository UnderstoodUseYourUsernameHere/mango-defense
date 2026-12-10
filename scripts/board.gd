class_name GameBoard
extends Node2D

signal tower_merged(tower: MangoTower)
signal pest_defeated(reward: int, lane: int)
signal pest_escaped(lane: int)

enum DropResult { MOVED, MERGED, RETURNED, TIER_MISMATCH, MAX_TIER }
enum PreviewKind { NONE, VALID, MERGE, INVALID }

@onready var towers_root: Node2D = $Towers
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

func _draw() -> void:
	draw_rect(
		Rect2(0.0, 0.0, 1280.0, 720.0),
		Color("#111b23")
	)
	draw_rect(
		Rect2(82.0, 139.0, 128.0, 429.0),
		Color("#234346")
	)
	draw_rect(
		Rect2(82.0, 139.0, 128.0, 429.0),
		Color("#69a484"),
		false,
		3.0
	)
	
	for row in range(ROW_COUNT):
		var y: float = FIRST_SLOT_CENTER.y + float(row) * SLOT_STEP.y
		var lane_rect: Rect2 = Rect2(224.0, y - 63.0, 1016.0, 126.0)
		
		draw_rect(lane_rect, Color("#1c2b33"))
		draw_rect(lane_rect, Color("#3b5960"), false, 3.0)
		draw_line(
			Vector2(224.0, y),
			Vector2(1240.0, y),
			Color("#31494c"),
			2.0
		)
		
		draw_rect(
			Rect2(188.0, y - 15.0, 36.0, 30.0),
			Color("#f3ae50")
		)
		draw_circle(
			Vector2(135.0, y),
			11.0,
			Color("#ffc767")
		)
		
		for col in range(COLUMN_COUNT):
			var slot: Vector2i = Vector2i(col, row)
			var center: Vector2 = slot_center(slot)
			var slot_rect: Rect2 = Rect2(
				center - SLOT_SIZE * 0.5,
				SLOT_SIZE
			)
			draw_rect(slot_rect, Color("#244440"))
			draw_rect(slot_rect, Color("#5a8173"), false, 3.0)
			
			if drag_active and slot == drag_origin and not has_tower(slot):
				draw_arc(center, 35.0, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.22), 2.0)
			match _preview_kind(slot):
				PreviewKind.VALID:
					draw_rect(slot_rect.grow(5.0), Color("#cbef81"), false, 4.0)
					draw_circle(center, 35.0, Color(0.72, 0.92, 0.40, 0.35))
				PreviewKind.MERGE:
					draw_rect(slot_rect.grow(5.0), Color("#ffd75e"), false, 5.0)
					draw_circle(center, 44.0, Color(1.0, 0.84, 0.35, 0.35))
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
	pest_defeated.emit(reward, pest.lane)

func _on_pest_escaped(pest: Pest) -> void:
	active_pests.erase(pest)
	pest_escaped.emit(pest.lane)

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
		tower.position + Vector2(38.0, -6.0),
		tower.grid_slot.y,
		tower.data()
	)
	active_projectiles.append(projectile)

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
	
	var burst_size: float = 0.45 if projectile.splash_radius > 0.0 else 0.22
	_spawn_combat_burst(impact_position, projectile.tint, burst_size)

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
