extends Area2D
## 出口门禁。收集 required_keys 把钥匙后自动解锁；解锁后玩家进入即通关。
@onready var sprite_locked: Sprite2D = get_node_or_null("GateLocked")
@onready var sprite_unlocked: Sprite2D = get_node_or_null("GateUnlocked")

@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
@export var required_keys := 3
@export var size := Vector2(92.0, 150.0):
	set(value):
		size = value
		_refresh_shape()

var unlocked := false
var _player_inside := false
var _t := 0.0

## 锁定状态显示的钥匙孔位置（本地坐标）。png 门框大小不同时，在 Inspector 里调这里对齐
@export var keyhole_offsets: Array[Vector2] = [
	Vector2(-20, -20), Vector2(0, -20), Vector2(20, -20)
]
@export var keyhole_radius := 6.0
@export var keyhole_filled_color := Color(1.0, 0.84, 0.30)
@export var keyhole_empty_color := Color(0.38, 0.34, 0.40)
@export var seal_color := Color(0.85, 0.28, 0.32)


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
	if is_instance_valid(sprite_locked):
		sprite_locked.visible = not unlocked
	if is_instance_valid(sprite_unlocked):
		sprite_unlocked.visible = unlocked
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
	# 解锁后不再显示钥匙孔 / 封印环
	if unlocked:
		return
	if not is_instance_valid(game_state):
		return

	var half := size * 0.5
	var collected: int = game_state.collected_keys

	# —— 三个钥匙孔（按收集数填色）——
	for i in keyhole_offsets.size():
		var p: Vector2 = keyhole_offsets[i]
		var filled := i < collected
		var col := keyhole_filled_color if filled else keyhole_empty_color
		# 孔位：内圆 + 下方的"钥匙杆"
		draw_circle(p, keyhole_radius, col)
		draw_line(
			p + Vector2(0, keyhole_radius),
			p + Vector2(0, keyhole_radius + 8.0),
			col, 3.0
		)
		# 已收集的孔加一圈微光，更显眼
		if filled:
			draw_arc(p, keyhole_radius + 2.0, 0.0, TAU, 20,
				Color(1.0, 0.95, 0.70, 0.55), 1.5)

	# —— 红色封印环（脉动）——
	var seal := 0.5 + 0.5 * sin(_t * 4.0)
	draw_arc(Vector2.ZERO, half.x * 0.62, 0.0, TAU, 32,
		Color(seal_color.r, seal_color.g, seal_color.b, 0.35 + 0.30 * seal), 4.0)
