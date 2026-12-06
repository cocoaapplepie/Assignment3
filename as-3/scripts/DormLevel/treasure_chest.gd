extends Area2D

@export_group("Manual Labels")
@export var prompt_label: Label
@export var dialogue_label: Label

@export_group("Interaction Prompts (English)")
@export var prompt_text: String = "Press [E]"
@export var dialogue_text: String = "Ascend the throne."

@export_group("Interact SFX")
@export var interact_sfx: AudioStream
@export var interact_sfx_volume_db: float = 0.0
@export var interact_audio: Node

@export_group("Floating Animation")
@export var float_amplitude: float = 4.0
@export var float_speed: float = 2.5

var _player_in_range: bool = false
var _has_interacted: bool = false
var _float_time: float = 0.0
var _base_prompt_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	monitoring = true

	if prompt_label == null:
		prompt_label = get_node_or_null("PromptLabel") as Label
	if dialogue_label == null:
		dialogue_label = get_node_or_null("DialogueLabel") as Label

	if is_instance_valid(prompt_label):
		_base_prompt_pos = prompt_label.position
		if not prompt_text.is_empty():
			prompt_label.text = prompt_text
		prompt_label.visible = false

	if is_instance_valid(dialogue_label):
		if not dialogue_text.is_empty():
			dialogue_label.text = dialogue_text
		dialogue_label.visible = false

	_setup_interact_audio()

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

func _process(delta: float) -> void:
	if float_amplitude <= 0.0:
		return
	if not _player_in_range or _has_interacted or not is_instance_valid(prompt_label) or not prompt_label.visible:
		return

	_float_time += delta * float_speed * TAU
	prompt_label.position = _base_prompt_pos + Vector2(0.0, sin(_float_time) * float_amplitude)

func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or _has_interacted:
		return

	var is_e_pressed: bool = false
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		is_e_pressed = true
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		is_e_pressed = true

	if is_e_pressed:
		_trigger_dialogue()
		get_viewport().set_input_as_handled()

func _setup_interact_audio() -> void:
	if interact_audio == null:
		interact_audio = get_node_or_null("InteractAudio")
	if not is_instance_valid(interact_audio) or not (interact_audio is AudioStreamPlayer):
		var p2d := AudioStreamPlayer2D.new()
		p2d.name = "InteractAudio"
		add_child(p2d)
		interact_audio = p2d

	var player := interact_audio as AudioStreamPlayer
	if player == null:
		return

	player.stream = interact_sfx
	player.volume_db = interact_sfx_volume_db
	player.autoplay = false

func _play_interact_sfx() -> void:
	if interact_sfx == null or not is_instance_valid(interact_audio) or not (interact_audio is AudioStreamPlayer):
		return

	var player := interact_audio as AudioStreamPlayer
	if player == null:
		return

	player.stream = interact_sfx
	player.volume_db = interact_sfx_volume_db
	player.play()

func _trigger_dialogue() -> void:
	_has_interacted = true
	_play_interact_sfx()

	if is_instance_valid(prompt_label):
		prompt_label.visible = false
		prompt_label.position = _base_prompt_pos

	if is_instance_valid(dialogue_label):
		if not dialogue_text.is_empty():
			dialogue_label.text = dialogue_text
		dialogue_label.visible = true

func _on_body_entered(body: Node) -> void:
	if not _is_player(body):
		return
	_player_in_range = true
	_has_interacted = false
	_float_time = 0.0

	if is_instance_valid(dialogue_label):
		dialogue_label.visible = false

	if is_instance_valid(prompt_label):
		if not prompt_text.is_empty():
			prompt_label.text = prompt_text
		prompt_label.position = _base_prompt_pos
		prompt_label.visible = true

func _on_body_exited(body: Node) -> void:
	if not _is_player(body):
		return
	_player_in_range = false
	_has_interacted = false

	if is_instance_valid(prompt_label):
		prompt_label.visible = false
		prompt_label.position = _base_prompt_pos

	if is_instance_valid(dialogue_label):
		dialogue_label.visible = false

func _is_player(body: Node) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	return body.is_in_group("player") or body.name.to_lower().contains("player")
