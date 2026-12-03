extends Area2D

@export_group("Interaction Prompts (English)")
## 玩家进入区域时的按键提示
@export var prompt_text: String = "Press [E] to talk"
## 按下 E 后显示的引导文字
@export var dialogue_text: String = "Step onto the throne to proceed to the next floor."
## 提示文字相对 Area2D 原点的偏移位置
@export var label_offset: Vector2 = Vector2(-120.0, -48.0)
## 提示文字字体大小
@export var font_size: int = 16

@onready var prompt_label: Label = get_node_or_null("PromptLabel") as Label

var _player_in_range: bool = false
var _has_interacted: bool = false

func _ready() -> void:
	monitoring = true

	# 若场景里没有手动放 PromptLabel，自动创建一个默认 Label
	if not is_instance_valid(prompt_label):
		prompt_label = Label.new()
		prompt_label.name = "PromptLabel"
		prompt_label.position = label_offset
		prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prompt_label.add_theme_font_size_override("font_size", font_size)
		add_child(prompt_label)

	prompt_label.visible = false
	prompt_label.text = prompt_text

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range:
		return

	var is_e_pressed: bool = false
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		is_e_pressed = true
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		is_e_pressed = true

	if is_e_pressed:
		_trigger_dialogue()
		get_viewport().set_input_as_handled()

func _trigger_dialogue() -> void:
	_has_interacted = true
	if is_instance_valid(prompt_label):
		prompt_label.text = dialogue_text
		prompt_label.visible = true

func _on_body_entered(body: Node) -> void:
	if not _is_player(body):
		return
	_player_in_range = true
	_has_interacted = false
	if is_instance_valid(prompt_label):
		prompt_label.text = prompt_text
		prompt_label.visible = true

func _on_body_exited(body: Node) -> void:
	if not _is_player(body):
		return
	_player_in_range = false
	_has_interacted = false
	if is_instance_valid(prompt_label):
		prompt_label.visible = false

func _is_player(body: Node) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	return body.is_in_group("player") or body.name.to_lower().contains("player")
