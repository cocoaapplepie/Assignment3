extends Area2D
# 尖刺，碰到立即触发死亡并回到出生点。
@onready var sprite: Sprite2D = get_node_or_null("Sprite")
@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
@export var size := Vector2(64.0, 24.0):
	set(value):
		size = value
		_refresh_shape()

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
	if is_instance_valid(sprite) and sprite.texture != null:
		var ts := sprite.texture.get_size()
		sprite.scale = Vector2(size.x / ts.x, size.y / ts.y)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		game_state.kill_player()
