extends Area2D

@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
@export var frame_size := Vector2(120.0, 150.0):
	set(value):
		frame_size = value
		queue_redraw()
@export var speaker := "The Talking Portrait"
@export_multiline var lines: PackedStringArray = PackedStringArray([
	"Young wizard, your wand can hold onto the blue plane—try casting a spell on it.",
])
@export var unlock_keys := 3
@export var lines_after_unlock: PackedStringArray = PackedStringArray()

var _player_inside := false
var _breath := 0.0

func _ready() -> void:
	add_to_group("paintings")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(delta: float) -> void:
	# 画中人物的"呼吸"：轻微上下浮动 + 亮度变化
	_breath += delta
	queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = true
	game_state.set_prompt(self, "Press E to chat")

func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = false
	game_state.clear_prompt(self)
	# 离开交互范围就自动关闭由本画框打开的对话（12.3）
	if game_state.dialog_open and game_state.dialog_owner == self:
		game_state.close_dialog()

func _unhandled_input(event: InputEvent) -> void:
	if not _player_inside or game_state.dialog_open:
		return
	if event.is_action_pressed("interact"):
		game_state.request_dialog(speaker, active_lines(), self)
		get_viewport().set_input_as_handled()

## 按钥匙数量切换台词
func active_lines() -> PackedStringArray:
	if lines_after_unlock.size() > 0 and game_state.collected_keys >= unlock_keys:
		return lines_after_unlock
	return lines
