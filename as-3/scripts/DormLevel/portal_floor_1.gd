extends Area2D

## 传送到的目标 Marker2D 节点（在 Inspector 中拖入场景里的 Marker2D）
@export var target_marker: Marker2D
## 若玩家有 teleport(pos) 方法，是否优先调用（推荐开启，可顺便重置速度/状态）
@export var use_player_teleport: bool = true
## 传送冷却时间（秒），防止落点紧挨传送门时反复触发
@export var cooldown: float = 0.35
## 走近传送门时的交互提示文本
@export var prompt_text: String = "Press [E] to enter portal"

var _player_in_range: bool = false
var _player_body: Node = null
var _cooling_down: bool = false

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or _cooling_down:
		return
	if not event.is_action_pressed("interact"):
		return

	var gs := _get_game_state()
	if gs != null and gs.get("dialog_open") == true:
		return

	if _player_body == null or not is_instance_valid(_player_body):
		return
	if target_marker == null or not is_instance_valid(target_marker):
		push_warning("PortalInLevel: 未设置有效的 target_marker")
		return

	_cooling_down = true
	if gs != null and gs.has_method("clear_prompt"):
		gs.clear_prompt(self)

	call_deferred("_teleport_player", _player_body, target_marker.global_position)
	get_viewport().set_input_as_handled()

func _on_body_entered(body: Node) -> void:
	if not _is_player(body):
		return
	_player_in_range = true
	_player_body = body

	var gs := _get_game_state()
	if gs != null and not _cooling_down and gs.get("dialog_open") != true:
		if gs.has_method("set_prompt"):
			gs.set_prompt(self, prompt_text)

func _on_body_exited(body: Node) -> void:
	if not _is_player(body):
		return
	if body == _player_body:
		_player_in_range = false
		_player_body = null

	var gs := _get_game_state()
	if gs != null and gs.has_method("clear_prompt"):
		gs.clear_prompt(self)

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
	# 冷却结束后若玩家仍在门内，重新恢复提示
	if _player_in_range and _player_body != null and is_instance_valid(_player_body):
		var gs := _get_game_state()
		if gs != null and gs.get("dialog_open") != true and gs.has_method("set_prompt"):
			gs.set_prompt(self, prompt_text)

func _get_game_state() -> Node:
	return get_tree().get_first_node_in_group("game_state")
