extends Area2D

@export_file("*.tscn") var target_scene_path: String = "res://scenes/LibraryScene/library.tscn"
@export var target_spawn_name: String = "SpawnFromDorm"

@export_group("Floating Prompt Label")
## 拖入你在节点下手动添加的 Label（留空则自动查找子节点 PromptLabel）
@export var prompt_label: Label
## 浮动提示文本（默认单个 "E"）
@export var prompt_text: String = "E"
## 上下浮动幅度（像素，设为 0 则不浮动）
@export var float_amplitude: float = 5.0
## 上下浮动速度（每秒周期数）
@export var float_speed: float = 2.5

var _player_in_range: bool = false
var _triggered: bool = false
var _float_time: float = 0.0
var _base_prompt_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	if prompt_label == null:
		prompt_label = get_node_or_null("PromptLabel") as Label

	if is_instance_valid(prompt_label):
		_base_prompt_pos = prompt_label.position
		if not prompt_text.is_empty():
			prompt_label.text = prompt_text
		prompt_label.visible = false

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

func _process(delta: float) -> void:
	if float_amplitude <= 0.0:
		return
	if _triggered or not _player_in_range or not is_instance_valid(prompt_label) or not prompt_label.visible:
		return

	_float_time += delta * float_speed * TAU
	prompt_label.position = _base_prompt_pos + Vector2(0.0, sin(_float_time) * float_amplitude)

func _unhandled_input(event: InputEvent) -> void:
	if _triggered or not _player_in_range:
		return

	if event.is_action_pressed("interact"):
		_triggered = true
		_hide_prompt()

		if Engine.has_singleton("SceneTransition") or get_node_or_null("/root/SceneTransition") != null:
			get_node("/root/SceneTransition").next_spawn_name = target_spawn_name

		call_deferred("_switch_scene")
		get_viewport().set_input_as_handled()

func _switch_scene() -> void:
	if target_scene_path.is_empty():
		push_warning("Portal: target_scene_path 未设置")
		_triggered = false
		if _player_in_range:
			_show_prompt()
		return

	LoadingScreen.load_scene(target_scene_path)
	var err := get_tree().change_scene_to_file(target_scene_path)
	if err != OK:
		push_error("Portal: 切换场景失败 -> " + target_scene_path)
		_triggered = false
		if _player_in_range:
			_show_prompt()

func _show_prompt() -> void:
	if not is_instance_valid(prompt_label):
		return
	if not prompt_text.is_empty():
		prompt_label.text = prompt_text
	_float_time = 0.0
	prompt_label.position = _base_prompt_pos
	prompt_label.visible = true

func _hide_prompt() -> void:
	if is_instance_valid(prompt_label):
		prompt_label.visible = false
		prompt_label.position = _base_prompt_pos

func _on_body_entered(body: Node) -> void:
	if _triggered:
		return
	if _is_player(body):
		_player_in_range = true
		_show_prompt()

func _on_body_exited(body: Node) -> void:
	if _is_player(body):
		_player_in_range = false
		_hide_prompt()

func _is_player(body: Node) -> bool:
	return body != null and is_instance_valid(body) and (body.is_in_group("player") or body.name.to_lower().contains("player"))
