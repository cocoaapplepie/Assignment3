extends Area2D
## 危险物（尖刺 / 魔法陷阱）。碰到立即触发死亡并回到出生点。
## 尺寸由 @export size 决定，位置/旋转由编辑器场景树决定。
@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
@export var size := Vector2(64.0, 24.0):
	set(value):
		size = value
		_refresh_shape()
@export var spikes := 4
@export var spike_color := Color(0.86, 0.30, 0.36)

@onready var _shape: CollisionShape2D = get_node_or_null("CollisionShape2D")

func _ready() -> void:
	add_to_group("hazards")
	_refresh_shape()
	body_entered.connect(_on_body_entered)

func _refresh_shape() -> void:
	var shape_node := _shape if is_instance_valid(_shape) else get_node_or_null("CollisionShape2D")
	if shape_node == null:
		return
	var rect := RectangleShape2D.new()
	rect.size = size
	shape_node.shape = rect
	queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		game_state.kill_player()

func _draw() -> void:
	var half := size * 0.5
	# 底座
	draw_rect(Rect2(Vector2(-half.x, half.y - 6.0), Vector2(size.x, 6.0)), Color(0.30, 0.22, 0.26), true)
	# 三角形尖刺
	var count := maxi(spikes, 1)
	var w := size.x / float(count)
	for i in count:
		var left := -half.x + w * float(i)
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(left, half.y),
				Vector2(left + w, half.y),
				Vector2(left + w * 0.5, -half.y),
			]),
			spike_color
		)
