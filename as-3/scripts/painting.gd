extends Area2D
## 魔法学院会说话的画框。
## 靠近显示交互提示，按 E 弹出对话框；台词可以按"已收集钥匙数"切换。
## 全部用 Area2D + 自绘 + HUD 实现，不依赖 Dialogic 等外部插件。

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

func _draw() -> void:
	var half := frame_size * 0.5
	var wobble := sin(_breath * 1.8) * 2.0
	# 画框外框
	draw_rect(Rect2(-half - Vector2(6, 6), frame_size + Vector2(12, 12)), Color(0.42, 0.30, 0.16), true)
	draw_rect(Rect2(-half, frame_size), Color(0.62, 0.47, 0.26), true)
	# 画面
	var inner := Rect2(-half + Vector2(10, 10), frame_size - Vector2(20, 20))
	draw_rect(inner, Color(0.10, 0.13, 0.24), true)
	# 画中人物（呼吸摆动）
	var center := inner.position + inner.size * Vector2(0.5, 0.62) + Vector2(0, wobble)
	var glow := 0.75 + 0.25 * sin(_breath * 1.6)
	draw_circle(center + Vector2(0, -18), 15.0, Color(0.94, 0.86, 0.72, glow))
	draw_colored_polygon(
		PackedVector2Array([
			center + Vector2(-22, 26),
			center + Vector2(22, 26),
			center + Vector2(14, -6),
			center + Vector2(-14, -6),
		]),
		Color(0.36, 0.42, 0.72, glow)
	)
	draw_circle(center + Vector2(-5, -20), 2.0, Color(0.12, 0.12, 0.18))
	draw_circle(center + Vector2(5, -20), 2.0, Color(0.12, 0.12, 0.18))
	# 高光边
	draw_rect(inner, Color(0.85, 0.78, 0.55, 0.6), false, 2.0)
