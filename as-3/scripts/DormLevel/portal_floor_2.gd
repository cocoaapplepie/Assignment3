extends StaticBody2D

@export var trigger_area: Area2D
@export var target_marker: Marker2D
@export var use_player_teleport: bool = true
@export var cooldown: float = 0.35

@export_group("Portal SFX")
@export var portal_sfx: AudioStream
@export var sfx_volume_db: float = -3.0
@export var sfx_player: AudioStreamPlayer

@export_group("Floating Prompt Label")
@export var prompt_label: Label
@export var prompt_text: String = "E"
@export var float_amplitude: float = 5.0
@export var float_speed: float = 2.5

var _player_in_range: bool = false
var _player_body: Node = null
var _cooling_down: bool = false
var _float_time: float = 0.0
var _base_prompt_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	_setup_sfx_player()

	if trigger_area == null:
		for child in get_children():
			if child is Area2D:
				trigger_area = child as Area2D
				break

	_setup_prompt_label()

	if is_instance_valid(trigger_area):
		if not trigger_area.body_entered.is_connected(_on_body_entered):
			trigger_area.body_entered.connect(_on_body_entered)
		if not trigger_area.body_exited.is_connected(_on_body_exited):
			trigger_area.body_exited.connect(_on_body_exited)
	else:
		push_warning("ChairPortal: 未找到触发用的 Area2D 子节点")

func _process(delta: float) -> void:
	if float_amplitude <= 0.0:
		return
	if not _player_in_range or _cooling_down or not is_instance_valid(prompt_label) or not prompt_label.visible:
		return

	_float_time += delta * float_speed * TAU
	prompt_label.position = _base_prompt_pos + Vector2(0.0, sin(_float_time) * float_amplitude)

func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or _cooling_down:
		return
	if not event.is_action_pressed("interact"):
		return

	if _player_body == null or not is_instance_valid(_player_body):
		return
	if target_marker == null or not is_instance_valid(target_marker):
		push_warning("ChairPortal: Not Set Valid target_marker")
		return

	_cooling_down = true
	_hide_prompt()
	_play_portal_sfx()

	call_deferred("_teleport_player", _player_body, target_marker.global_position)
	get_viewport().set_input_as_handled()

func _setup_sfx_player() -> void:
	if sfx_player == null:
		sfx_player = get_node_or_null("SFXPlayer") as AudioStreamPlayer
	if not is_instance_valid(sfx_player):
		sfx_player = AudioStreamPlayer.new()
		sfx_player.name = "SFXPlayer"
		add_child(sfx_player)
	sfx_player.volume_db = sfx_volume_db

func _play_portal_sfx() -> void:
	if portal_sfx == null:
		return
	if not is_instance_valid(sfx_player):
		_setup_sfx_player()
	sfx_player.volume_db = sfx_volume_db
	sfx_player.stream = portal_sfx
	sfx_player.play()

func _setup_prompt_label() -> void:
	if prompt_label == null:
		prompt_label = get_node_or_null("PromptLabel") as Label
	if prompt_label == null and is_instance_valid(trigger_area):
		prompt_label = trigger_area.get_node_or_null("PromptLabel") as Label

	if is_instance_valid(prompt_label):
		_base_prompt_pos = prompt_label.position
		if not prompt_text.is_empty():
			prompt_label.text = prompt_text
		prompt_label.visible = false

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
	if not _is_player(body):
		return
	_player_in_range = true
	_player_body = body

	if not _cooling_down:
		_show_prompt()

func _on_body_exited(body: Node) -> void:
	if not _is_player(body):
		return
	if body == _player_body:
		_player_in_range = false
		_player_body = null

	_hide_prompt()

func _is_player(body: Node) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	return body.is_in_group("player") or body.name.to_lower().contains("player")

func _teleport_player(body: Node, dest_global_pos: Vector2) -> void:
	if not is_instance_valid(body):
		_start_cooldown_timer()
		return

	if use_player_teleport and body.has_method("teleport"):
		body.teleport(dest_global_pos)
	elif body is Node2D:
		(body as Node2D).global_position = dest_global_pos
		if "velocity" in body:
			body.velocity = Vector2.ZERO

	_start_cooldown_timer()

func _start_cooldown_timer() -> void:
	var tree := get_tree()
	if tree == null:
		_cooling_down = false
		return
	await tree.create_timer(cooldown).timeout
	_cooling_down = false
	if _player_in_range and _player_body != null and is_instance_valid(_player_body):
		_show_prompt()
