extends StaticBody2D

@export var size := Vector2(160.0, 20.0):
	set(value):
		size = value
		_refresh()
@export var glow_color := Color(0.30, 0.72, 1.0)
@export var show_normal_arrow := true

@onready var _shape: CollisionShape2D = get_node_or_null("CollisionShape2D")

func _ready() -> void:
	add_to_group("blue_plane")
	_refresh()

func _refresh() -> void:
	var shape_node := _shape if is_instance_valid(_shape) else get_node_or_null("CollisionShape2D")
	if shape_node == null:
		return
	var rect := RectangleShape2D.new()
	rect.size = size
	shape_node.shape = rect
	queue_redraw()

func _draw() -> void:
	var half := size * 0.5
	if show_normal_arrow:
		var tip := Vector2(0.0, -half.y - 18.0)
		var base := Vector2(0.0, -half.y - 3.0)
		var arrow := Color(0.92, 1.0, 1.0, 0.9)
		draw_line(base, tip, arrow, 2.0)
		draw_colored_polygon(
			PackedVector2Array([tip, tip + Vector2(-5.5, 8.0), tip + Vector2(5.5, 8.0)]), arrow
		)
