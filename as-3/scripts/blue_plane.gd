extends StaticBody2D
## 蓝色重力锚点。
##
## 约定：平面的"外法线"永远是本地的 -Y 方向（和 Godot 里地板的朝向一致）。
## 在编辑器里旋转本节点就能决定法线朝向：
##   rotation = 0      → 横放平面（法线朝上，重力向下 / 上下翻转用）
##   rotation = 90°    → 竖放平面（法线朝左右，重力变水平，可贴墙）
##   rotation = 任意   → 斜放平面（重力沿法线方向，角色斜向贴附）
## 每个实例的脚本完全一样，玩家射线直接读取命中点的世界法线，无需逐面配置。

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
	# 外发光
	draw_rect(Rect2(-half - Vector2(4, 4), size + Vector2(8, 8)), Color(glow_color, 0.18), true)
	# 面板本体（半透明蓝）
	draw_rect(Rect2(-half, size), Color(glow_color.r, glow_color.g, glow_color.b, 0.55), true)
	# 能量斜纹
	var step := 18.0
	var x := -half.x + 6.0
	while x <= half.x - 4.0:
		draw_line(Vector2(x, -half.y + 3.0), Vector2(x, half.y - 3.0), Color(0.88, 0.97, 1.0, 0.55), 1.5)
		x += step
	# 边缘高光
	draw_rect(Rect2(-half, size), Color(glow_color.lightened(0.4), 0.95), false, 2.0)
	# 法线指示箭头（本地 -Y）
	if show_normal_arrow:
		var tip := Vector2(0.0, -half.y - 18.0)
		var base := Vector2(0.0, -half.y - 3.0)
		var arrow := Color(0.92, 1.0, 1.0, 0.9)
		draw_line(base, tip, arrow, 2.0)
		draw_colored_polygon(
			PackedVector2Array([tip, tip + Vector2(-5.5, 8.0), tip + Vector2(5.5, 8.0)]), arrow
		)
