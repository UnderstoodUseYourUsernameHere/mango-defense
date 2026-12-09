class_name GameBoard
extends Node2D

signal tower_merged(tower: MangoTower)

enum DropResult { MOVED, MERGED, RETURNED, TIER_MISMATCH, MAX_TIER }

@onready var towers_root: Node2D = $Towers

const TOWER_SCENE: PackedScene = preload("res://scenes/tower.tscn")

const ROW_COUNT: int = 3
const COLUMN_COUNT: int = 5

const FIRST_SLOT_CENTER: Vector2 = Vector2(340.0, 205.0)
const SLOT_STEP: Vector2 = Vector2(120.0, 150.0)
const SLOT_SIZE: Vector2 = Vector2(94.0, 94.0)
const INVALID_SLOT: Vector2i = Vector2i(-1, -1)

var towers_by_slot: Dictionary = {}
var placement_active: bool = false
var preview_slot: Vector2i = INVALID_SLOT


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
			
			if placement_active and slot == preview_slot:
				if has_tower(slot):
					draw_rect(
						slot_rect.grow(5.0),
						Color("#f17480"),
						false,
						4.0
					)
				else:
					draw_rect(
						slot_rect.grow(5.0),
						Color("#cbef81"),
						false,
						4.0
					)
					draw_circle(
						center,
						35.0,
						Color(0.72, 0.92, 0.40, 0.35)
					)

func has_tower(slot: Vector2i) -> bool:
	return towers_by_slot.has(slot)

func place_tower(slot: Vector2i) -> bool:
	if not is_valid_slot(slot) or has_tower(slot):
		return false
	
	var tower: MangoTower = TOWER_SCENE.instantiate() as MangoTower
	towers_root.add_child(tower)
	
	return place_existing_tower(tower, slot)

func set_placement_preview(
	active: bool,
	slot: Vector2i = INVALID_SLOT
) -> void:
	if placement_active == active and preview_slot == slot:
		return
	
	placement_active = active
	preview_slot = slot
	queue_redraw()

func get_tower(slot: Vector2i) -> MangoTower:
	return towers_by_slot.get(slot, null) as MangoTower

func pick_up_tower(slot: Vector2i) -> MangoTower:
	var tower: MangoTower = get_tower(slot)
	
	if tower == null:
		return null
	
	towers_by_slot.erase(slot)
	tower.grid_slot = INVALID_SLOT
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
	tower_merged.emit(target)
