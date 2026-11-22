extends Area2D
## 钥匙。@export auto_pickup = true 时靠近自动拾取，false 时按交互键拾取。
## 收集后隐藏并计数；关卡死亡重置时由 level.gd 调用 reset_key() 重新出现。

@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
@export var auto_pickup := true
@export var prompt_text := "Press E to pick up the key"
@export var gold := Color(1.0, 0.82, 0.28)

var taken := false
var _player_inside := false

func _ready() -> void:
	add_to_group("keys")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if taken or not body.is_in_group("player"):
		return
	_player_inside = true
	if auto_pickup:
		collect()
	else:
		game_state.set_prompt(self, prompt_text)

func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = false
	if not taken:
		game_state.clear_prompt(self)

func _unhandled_input(event: InputEvent) -> void:
	if taken or auto_pickup or not _player_inside:
		return
	if game_state.dialog_open:
		return
	if event.is_action_pressed("interact"):
		collect()
		get_viewport().set_input_as_handled()

func collect() -> void:
	if taken:
		return
	taken = true
	visible = false
	# 在 body_entered 信号回调里改 monitoring 会被引擎阻塞，必须延迟到帧末
	set_deferred("monitoring", false)
	game_state.clear_prompt(self)
	game_state.collect_key()

func reset_key() -> void:
	taken = false
	visible = true
	set_deferred("monitoring", true)
	_player_inside = false
	queue_redraw()

func _draw() -> void:
	# 钥匙：圆环握把 + 杆 + 齿
	draw_circle(Vector2(0, -10), 8.0, Color(gold, 0.25))
	draw_arc(Vector2(0, -10), 6.5, 0.0, TAU, 20, gold, 3.0)
	draw_line(Vector2(0, -4), Vector2(0, 14), gold, 3.0)
	draw_line(Vector2(0, 9), Vector2(6, 9), gold, 3.0)
	draw_line(Vector2(0, 3), Vector2(5, 3), gold, 3.0)
	draw_circle(Vector2(0, -10), 2.2, gold.lightened(0.35))
