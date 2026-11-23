extends Node2D
## 关卡装配脚本（只负责"把组件串起来"）：
##   - 把玩家放到 SpawnPoint
##   - 相机平滑跟随玩家（相机不随重力旋转，保持世界坐标视角）
##   - 死亡 → 回出生点 + 重置全部钥匙进度
##   - 通关提示
## 所有可摆放对象（平面/平台/钥匙/危险物/画框/门禁）都是独立场景实例，
## 位置与旋转完全由编辑器场景树决定，这里不写任何硬编码坐标。
@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
@export var respawn_delay := 0.30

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
	# 死亡重置全部钥匙收集进度（强制完整通关）
	for key_node in _keys:
		if is_instance_valid(key_node) and key_node.has_method("reset_key"):
			key_node.reset_key()
	if is_instance_valid(game_state):
		game_state.reset_progress()
	if _camera != null:
		_camera.global_position = _player.global_position

func _on_level_completed() -> void:
	_completed = true
