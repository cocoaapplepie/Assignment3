extends Node2D

@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
@export var respawn_delay := 0.30

@export_group("Level Complete")
@export var level_complete_scene: PackedScene
@export var complete_delay := 4.0

@export_group("Camera Zoom")
## 教程阶段的小视野（zoom 越大，视野越小）
@export var tutorial_camera_zoom := Vector2(2.0, 2.0)
## 教程结束后的正常视野
@export var default_camera_zoom := Vector2(1.0, 1.0)
## 放大回正常视野的过渡时长
@export var camera_zoom_duration := 0.6

var _tutorial_camera_done := false

var _spawn: Marker2D
var _player: Node2D
var _keys: Array[Node] = []
var _camera: Camera2D

var _respawn_timer := 0.0
var _pending_respawn := false
var _completed := false

func _ready() -> void:
	_spawn = get_node_or_null("SpawnFromDorm") as Marker2D
	_camera = get_node_or_null("Camera2D") as Camera2D
	
	if _camera != null:
		_camera.zoom = tutorial_camera_zoom
	_connect_tutorial_gate.call_deferred()

	_keys.clear()
	for node in get_tree().get_nodes_in_group("keys"):
		if is_ancestor_of(node):
			_keys.append(node)

	# 关键：延迟一帧，等 Player 的 _ready 跑完再加组
	_bind_player.call_deferred()

	if is_instance_valid(game_state):
		game_state.begin_level(_keys.size())
		if not game_state.player_died.is_connected(_on_player_died):
			game_state.player_died.connect(_on_player_died)
		if not game_state.level_completed.is_connected(_on_level_completed):
			game_state.level_completed.connect(_on_level_completed)

func _bind_player() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if _player != null and _spawn != null:
		_player.global_position = _spawn.global_position
	if _camera != null and _player != null:
		_camera.global_position = _player.global_position
		_camera.rotation = 0.0

func _connect_tutorial_gate() -> void:
	var gate := get_tree().get_first_node_in_group("tutorial_gate")
	if gate == null:
		return
	if gate.has_signal("tutorial_completed"):
		if not gate.is_connected("tutorial_completed", _on_tutorial_completed):
			gate.connect("tutorial_completed", _on_tutorial_completed)

func _on_tutorial_completed() -> void:
	if _tutorial_camera_done:
		return
	_tutorial_camera_done = true
	if _camera == null:
		return
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_camera, "zoom", default_camera_zoom, camera_zoom_duration)

func _process(delta: float) -> void:
	if _camera != null and _player != null and not _pending_respawn:
		# 指数平滑跟随，相机不旋转
		var t := 1.0 - exp(-8.0 * delta)
		_camera.global_position = _camera.global_position.lerp(_player.global_position, t)
		_camera.rotation = 0.0

	if _pending_respawn:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_do_respawn()

func _on_player_died() -> void:
	if _completed or _pending_respawn:
		return
	_pending_respawn = true
	_respawn_timer = respawn_delay
	if is_instance_valid(game_state):
		game_state.close_dialog()

func _do_respawn() -> void:
	_pending_respawn = false
	# 保险：如果 _player 还没拿到，再补一次查找
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	if _player == null or _spawn == null:
		return
	if _player.has_method("teleport"):
		_player.teleport(_spawn.global_position)
	else:
		_player.global_position = _spawn.global_position
	# 死亡不再重置钥匙进度：已收集的钥匙保持已收集
	if _camera != null:
		_camera.global_position = _player.global_position

func _on_level_completed() -> void:
	if _completed:
		return
	_completed = true
	_show_complete_later()

func _show_complete_later() -> void:
	if level_complete_scene == null:
		push_warning("Level: 未设置 level_complete_scene")
		return
	await get_tree().create_timer(complete_delay).timeout
	if not is_inside_tree():
		return

	var ui := level_complete_scene.instantiate()

	# 关键：用 CanvasLayer 包一层，脱离 Camera2D 影响
	var layer := CanvasLayer.new()
	layer.layer = 100          # 比 HUD 的 CanvasLayer 高
	get_tree().root.add_child(layer)
	layer.add_child(ui)

	if ui is Control:
		var c := ui as Control
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.visible = true

	get_tree().paused = true
