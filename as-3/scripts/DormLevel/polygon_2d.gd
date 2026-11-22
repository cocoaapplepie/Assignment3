@tool # 加上 @tool 后，在编辑器里改参数时能实时看到扇形变化！
extends Polygon2D

@export_range(5.0, 180.0) var angle_degrees: float = 45.0: # 扇形张开角度
	set(value):
		angle_degrees = value
		_update_fan_shape()

@export var radius: float = 350.0: # 灯光照射距离（半径）
	set(value):
		radius = value
		_update_fan_shape()

@export_range(3, 32) var arc_segments: int = 12: # 圆弧平滑度（分段数）
	set(value):
		arc_segments = value
		_update_fan_shape()

func _ready() -> void:
	_update_fan_shape()

func _update_fan_shape() -> void:
	var points = PackedVector2Array()
	# 第一个点为扇形圆心（原点）
	points.append(Vector2.ZERO)
	
	var half_angle = deg_to_rad(angle_degrees / 2.0)
	var start_angle = -half_angle
	var angle_step = deg_to_rad(angle_degrees) / arc_segments
	
	# 依次计算圆弧上的每个顶点
	for i in range(arc_segments + 1):
		var current_angle = start_angle + i * angle_step
		var point = Vector2(cos(current_angle), sin(current_angle)) * radius
		points.append(point)
		
	polygon = points
	
	# 如果同级目录下有 CollisionPolygon2D，顺便自动同步它的碰撞形状！
	if has_node("../Area2D/CollisionPolygon2D"):
		get_node("../Area2D/CollisionPolygon2D").polygon = points
