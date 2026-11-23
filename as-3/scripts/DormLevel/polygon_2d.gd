@tool
extends Polygon2D

@export_range(5.0, 180.0) var angle_degrees: float = 45.0:
	set(value):
		angle_degrees = value
		_update_fan_shape()

@export var radius: float = 350.0:
	set(value):
		radius = value
		_update_fan_shape()

@export_range(3, 64) var arc_segments: int = 24:
	set(value):
		arc_segments = value
		_update_fan_shape()

@export_flags_2d_physics var occluder_mask: int = 0 # 在 Inspector 勾选 Environment 和 Shelter 层
@export var sync_collision_polygon: bool = false

func _ready() -> void:
	_update_fan_shape()

func _physics_process(_delta: float) -> void:
	if not Engine.is_editor_hint() and occluder_mask != 0:
		_update_fan_shape()

func _update_fan_shape() -> void:
	var points := PackedVector2Array()
	points.append(Vector2.ZERO)

	var half_angle := deg_to_rad(angle_degrees / 2.0)
	var start_angle := -half_angle
	var angle_step := deg_to_rad(angle_degrees) / arc_segments

	var space_state := get_world_2d().direct_space_state if (is_inside_tree() and not Engine.is_editor_hint() and occluder_mask != 0) else null

	for i in range(arc_segments + 1):
		var current_angle := start_angle + i * angle_step
		var dir := Vector2(cos(current_angle), sin(current_angle))
		var local_end := dir * radius
		var final_local_point := local_end

		if space_state != null:
			var from_global := to_global(Vector2.ZERO)
			var to_global_pos := to_global(local_end)
			var query := PhysicsRayQueryParameters2D.create(from_global, to_global_pos, occluder_mask)
			var hit := space_state.intersect_ray(query)
			if not hit.is_empty():
				final_local_point = to_local(hit.position)

		points.append(final_local_point)

	polygon = points

	if sync_collision_polygon and has_node("../Area2D/CollisionPolygon2D"):
		get_node("../Area2D/CollisionPolygon2D").polygon = points
