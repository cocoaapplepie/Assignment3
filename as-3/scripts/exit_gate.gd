extends Area2D
## 出口门禁。收集 required_keys 把钥匙后自动解锁；解锁后玩家进入即通关。
@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
@export var required_keys := 3
@export var size := Vector2(92.0, 150.0):
	set(value):
		size = value
		_refresh_shape()

var unlocked := false
var _player_inside := false
var _t := 0.0

@onready var _shape: CollisionShape2D = get_node_or_null("CollisionShape2D")

func _ready() -> void:
	add_to_group("exit_gate")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	game_state.keys_changed.connect(_on_keys_changed)
	_refresh_shape()
	_refresh_state()

func _refresh_shape() -> void:
	var shape_node := _shape if is_instance_valid(_shape) else get_node_or_null("CollisionShape2D")
	if shape_node == null:
		return
	var rect := RectangleShape2D.new()
	rect.size = size
	shape_node.shape = rect
	queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _refresh_state() -> void:
	unlocked = game_state.collected_keys >= required_keys and required_keys > 0
	queue_redraw()

func _on_keys_changed(_collected: int, _total: int) -> void:
	_refresh_state()

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = true
	if unlocked:
		game_state.complete_level()
	else:
		var need := maxi(required_keys - game_state.collected_keys, 0)
		game_state.set_prompt(self, "Seal Not Broken: %d more keys are needed" % need)

func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = false
	game_state.clear_prompt(self)

func _draw() -> void:
	var half := size * 0.5
	# 门洞
	draw_rect(Rect2(-half, size), Color(0.16, 0.14, 0.22), true)
	# 拱形门框
	draw_arc(Vector2(0, -half.y + 34.0), half.x - 4.0, PI, TAU, 24, Color(0.55, 0.45, 0.30), 6.0)
	draw_line(Vector2(-half.x + 4, -half.y + 34.0), Vector2(-half.x + 4, half.y), Color(0.55, 0.45, 0.30), 6.0)
	draw_line(Vector2(half.x - 4, -half.y + 34.0), Vector2(half.x - 4, half.y), Color(0.55, 0.45, 0.30), 6.0)

	if unlocked:
		# 解封：暖光与门缝光
		var pulse := 0.55 + 0.45 * sin(_t * 3.0)
		draw_rect(Rect2(-half + Vector2(10, 10), size - Vector2(20, 20)), Color(0.55, 0.90, 0.70, 0.30 + 0.25 * pulse), true)
		draw_circle(Vector2(0, 0), 12.0, Color(0.80, 1.0, 0.85, 0.35 * pulse))
	else:
		# 封印：三枚钥匙孔 + 红色封印环
		var key_holes := [
			Vector2(-20, -20), Vector2(0, -20), Vector2(20, -20)
		]
		for i in key_holes.size():
			var p: Vector2 = key_holes[i]
			var filled = i < game_state.collected_keys
			var col := Color(1.0, 0.84, 0.30) if filled else Color(0.38, 0.34, 0.40)
			draw_circle(p, 6.0, col)
			draw_line(p + Vector2(0, 6), p + Vector2(0, 14), col, 3.0)
		var seal := 0.5 + 0.5 * sin(_t * 4.0)
		draw_arc(Vector2.ZERO, half.x * 0.62, 0.0, TAU, 32, Color(0.85, 0.28, 0.32, 0.35 + 0.3 * seal), 4.0)
