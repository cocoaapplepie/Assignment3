extends StaticBody2D
## 可复用的石台 / 地板块。
## 尺寸由 @export size 决定，位置与旋转完全由编辑器场景树决定，
## 因此可以在关卡里随意拖放、缩放、旋转（竖墙、天花板都行）。
## 外观用 _draw() 程序化绘制，竖缝按世界尺寸平铺，缩放时不拉伸。

@export var size := Vector2(320.0, 60.0):
	set(value):
		size = value
		_refresh()
@export var stone_color := Color(0.23, 0.25, 0.41)
@export var top_color := Color(0.41, 0.45, 0.66)
@export var seam_world := 64.0

@onready var _shape: CollisionShape2D = get_node_or_null("CollisionShape2D")

func _ready() -> void:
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
	draw_rect(Rect2(-half, size), stone_color, true)
	# 顶面高光，强调"可以站立"的那一面
	draw_rect(Rect2(-half, Vector2(size.x, 6.0)), top_color, true)
	# 竖向石缝（按世界尺寸平铺）
	var sx := maxf(absf(scale.x), 0.001)
	var step := maxf(seam_world / sx, 8.0)
	var x := -half.x + step
	while x < half.x - 2.0:
		draw_line(Vector2(x, -half.y + 6.0), Vector2(x, half.y - 4.0), stone_color.darkened(0.4), maxf(1.5 / sx, 0.4))
		x += step
	# 底部暗边 + 外框
	draw_rect(Rect2(Vector2(-half.x, half.y - 4.0), Vector2(size.x, 4.0)), stone_color.darkened(0.5), true)
	draw_rect(Rect2(-half, size), stone_color.darkened(0.3), false, 1.5)
