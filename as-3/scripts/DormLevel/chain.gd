extends Area2D

enum MoveAxis { NONE, HORIZONTAL, VERTICAL }

@export_group("Chain Movement")
@export var move_axis: MoveAxis = MoveAxis.HORIZONTAL
@export var move_distance: float = 100.0
@export var move_speed: float = 100.0

@export_group("Grab & Jump Off")
@export var prompt_text: String = "Press [E] to grab chain"
## 抓住链条时的垂直偏移（正数=更低/偏下，负数=更高/偏上）
@export var grab_y_offset: float = -20.0
@export var jump_off_up_force: float = 340.0
@export var jump_off_side_force: float = 160.0

var _start_pos: Vector2
var _prev_pos: Vector2
var _move_phase: float = 0.0

var _player_in_range: bool = false
var _player: CharacterBody2D = null
var _is_grabbing: bool = false

func _ready() -> void:
	_start_pos = global_position
	_prev_pos = global_position

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

func _physics_process(delta: float) -> void:
	_update_chain_movement(delta)
	var chain_delta := global_position - _prev_pos
	_prev_pos = global_position

	if _is_grabbing:
		_update_grabbed_player(chain_delta)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and _player_in_range and not _is_grabbing:
		if _can_player_interact(_player):
			_grab_chain()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_released("interact") and _is_grabbing:
		_jump_off_chain()
		get_viewport().set_input_as_handled()

func _update_chain_movement(delta: float) -> void:
	if move_axis == MoveAxis.NONE or move_distance <= 0.0 or move_speed <= 0.0:
		return

	var angular_speed: float = move_speed / maxf(move_distance, 1.0)
	_move_phase += delta * angular_speed
	var offset: float = sin(_move_phase) * move_distance

	match move_axis:
		MoveAxis.HORIZONTAL:
			global_position = _start_pos + Vector2(offset, 0.0)
		MoveAxis.VERTICAL:
			global_position = _start_pos + Vector2(0.0, offset)

func _grab_chain() -> void:
	if not _can_player_interact(_player):
		return

	_is_grabbing = true
	_player.is_on_ladder = true
	_player.velocity = Vector2.ZERO
	_player.global_position = Vector2(global_position.x, global_position.y + grab_y_offset)

	var gs := _get_game_state()
	if gs != null and gs.has_method("clear_prompt"):
		gs.clear_prompt(self)

func _update_grabbed_player(chain_delta: Vector2) -> void:
	if _player == null or not is_instance_valid(_player):
		_is_grabbing = false
		return

	if _player.has_method("is_dead_or_respawning") and _player.is_dead_or_respawning():
		_release_grab(false)
		return

	_player.is_on_ladder = true
	_player.velocity = Vector2.ZERO

	var target_pos: Vector2 = _player.global_position + chain_delta
	target_pos.x = global_position.x
	target_pos.y = global_position.y + grab_y_offset
	_player.global_position = target_pos

func _jump_off_chain() -> void:
	if not _is_grabbing:
		return
	_release_grab(true)

	if _player_in_range and _can_player_interact(_player):
		var gs := _get_game_state()
		if gs != null and gs.get("dialog_open") != true and gs.has_method("set_prompt"):
			gs.set_prompt(self, prompt_text)

func _release_grab(apply_jump_force: bool) -> void:
	_is_grabbing = false
	if _player == null or not is_instance_valid(_player):
		return

	_player.is_on_ladder = false
	if apply_jump_force:
		var x_dir: float = Input.get_axis("move_left", "move_right")
		var up_force: float = jump_off_up_force if jump_off_up_force > 0.0 else float(_player.jump_force) * 0.8
		_player.velocity = Vector2(x_dir * jump_off_side_force, -up_force)
	else:
		_player.velocity = Vector2.ZERO

func _on_body_entered(body: Node) -> void:
	if not _is_player(body) or not (body is CharacterBody2D):
		return
	_player_in_range = true
	_player = body as CharacterBody2D

	if not _can_player_interact(_player):
		return

	var gs := _get_game_state()
	if gs != null and not _is_grabbing and gs.get("dialog_open") != true:
		if gs.has_method("set_prompt"):
			gs.set_prompt(self, prompt_text)

func _on_body_exited(body: Node) -> void:
	if body != _player:
		return
	_player_in_range = false

	if _is_grabbing:
		_release_grab(false)

	_player = null
	var gs := _get_game_state()
	if gs != null and gs.has_method("clear_prompt"):
		gs.clear_prompt(self)

func _can_player_interact(body: Node) -> bool:
	if body == null or not is_instance_valid(body) or not (body is CharacterBody2D):
		return false
	if body.has_method("is_dead_or_respawning") and body.is_dead_or_respawning():
		return false
	return true

func _is_player(body: Node) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	return body.is_in_group("player") or body.name.to_lower().contains("player")

func _get_game_state() -> Node:
	return get_tree().get_first_node_in_group("game_state")
