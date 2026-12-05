extends Node

@export var level_scenes: Array[String] = [
	"res://scenes/DormScene/DormLevel.tscn",
	"res://scenes/LibraryScene/library.tscn",
	"res://scenes/CorridorScene/Level.tscn"
]
@export var main_menu_scene: String = "res://scenes/DormScene/main_menu.tscn"
## 是否连同脚本变量（bool/int/float/String/Vector2 等基础类型）一起保存
@export var save_script_variables: bool = true
## 调试日志，确认没问题后可以关掉
@export var debug_log: bool = true

const SAFE_TYPES := [
	TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME,
	TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_VECTOR3I, TYPE_COLOR, TYPE_RECT2
]

var current_level_index: int = 0
var can_continue: bool = false

## { 关卡索引: 快照 Dictionary }
var _level_snapshots: Dictionary = {}
## { 关卡索引: 关卡刚加载时 persist_state 分组里的节点路径 }，用来判断哪些节点被删掉了
var _initial_persist_paths: Dictionary = {}
## 当前激活的关卡根节点（兼容加载界面用 add_child 挂关卡的情况）
var _active_level: Node = null
## 每次切关 +1，防止旧的恢复协程作用到新场景上
var _load_token: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# 不管关卡是谁加载的（GameManager / LoadingScreen / 门），都能追踪到
	get_tree().node_added.connect(_on_node_added)
	var scene := get_tree().current_scene
	if scene != null:
		_on_node_added(scene)
		if scene.is_node_ready():
			_record_initial_persist(scene, current_level_index)


# ==================== 对外接口 ====================

func is_in_gameplay() -> bool:
	return _get_active_level_root() != null

func start_new_game() -> void:
	get_tree().paused = false
	_level_snapshots.clear()
	can_continue = false
	_load_level_by_index(0, false)

func continue_game() -> void:
	if not can_continue:
		return
	get_tree().paused = false
	var idx := current_level_index
	var has_snap := _level_snapshots.has(idx)
	_log("继续游戏 → 关卡 %d（%s）%s" % [idx, _get_level_path(idx), "，有快照" if has_snap else "，无快照"])
	_load_level_by_index(idx, has_snap)

func restart_current_level() -> void:
	get_tree().paused = false
	_sync_level_index()
	_level_snapshots.erase(current_level_index)
	_load_level_by_index(current_level_index, false)

func skip_to_next_level() -> void:
	get_tree().paused = false
	_sync_level_index()
	if level_scenes.is_empty():
		return
	var next_idx := (current_level_index + 1) % level_scenes.size()
	_level_snapshots.erase(next_idx)
	_load_level_by_index(next_idx, false)

func return_to_main_menu() -> void:
	var level := _get_active_level_root()
	if level != null:
		current_level_index = _find_level_index(level.scene_file_path)
		_save_snapshot(level, current_level_index)
		can_continue = true
	else:
		_log("返回主菜单：当前不在任何关卡中，未保存（current_scene=%s）" % _scene_desc())
	get_tree().paused = false
	if not main_menu_scene.is_empty() and ResourceLoader.exists(main_menu_scene):
		get_tree().change_scene_to_file(main_menu_scene)

func quit_game() -> void:
	get_tree().paused = false
	get_tree().quit()


# ==================== 关卡追踪 ====================

func _on_node_added(node: Node) -> void:
	if node.scene_file_path.is_empty():
		return
	var idx := _find_level_index(node.scene_file_path)
	if idx == -1:
		return
	_active_level = node
	current_level_index = idx
	if not node.tree_exiting.is_connected(_on_level_exiting):
		node.tree_exiting.connect(_on_level_exiting.bind(node))
	if not node.is_node_ready():
		node.ready.connect(_record_initial_persist.bind(node, idx), CONNECT_ONE_SHOT)
	_log("进入关卡 %d：%s" % [idx, node.scene_file_path])

func _on_level_exiting(node: Node) -> void:
	if _active_level == node:
		_active_level = null

func _record_initial_persist(level: Node, idx: int) -> void:
	var paths: Array[String] = []
	for n in get_tree().get_nodes_in_group("persist_state"):
		if level.is_ancestor_of(n):
			paths.append(str(level.get_path_to(n)))
	_initial_persist_paths[idx] = paths

func _get_active_level_root() -> Node:
	var scene := get_tree().current_scene
	if scene != null and _find_level_index(scene.scene_file_path) != -1:
		return scene
	if _active_level != null and is_instance_valid(_active_level) and _active_level.is_inside_tree():
		return _active_level
	return null

func _sync_level_index() -> void:
	var level := _get_active_level_root()
	if level != null:
		current_level_index = _find_level_index(level.scene_file_path)


# ==================== 保存 ====================

func _save_snapshot(level: Node, idx: int) -> void:
	var snap: Dictionary = {}

	# 1. 关卡根节点的自定义状态
	if level.has_method("get_save_state"):
		var custom = level.call("get_save_state")
		if custom is Dictionary:
			snap["custom"] = custom.duplicate(true)
	# 2. 关卡根节点的脚本变量
	if save_script_variables:
		snap["root_vars"] = _collect_script_vars(level)

	# 3. 玩家
	var player := _find_player_node(level)
	if player != null:
		snap["player"] = _capture_player(player)
		_log("保存玩家：%s  位置 %s" % [level.get_path_to(player), player.global_position])
	else:
		_log("⚠ 关卡 %d 找不到玩家节点！请把玩家加入 \"player\" 分组" % idx)

	# 4. persist_state 分组的节点
	var nodes_state: Dictionary = {}
	var existing: Dictionary = {}
	for n in get_tree().get_nodes_in_group("persist_state"):
		if not (is_instance_valid(n) and level.is_ancestor_of(n)):
			continue
		var rel := str(level.get_path_to(n))
		existing[rel] = true
		nodes_state[rel] = _capture_node(n)
	snap["nodes"] = nodes_state

	# 5. 已被删掉的节点（比如捡走的道具），恢复时也删掉
	var removed: Array[String] = []
	for rel in _initial_persist_paths.get(idx, []):
		if not existing.has(rel):
			removed.append(rel)
	snap["removed"] = removed

	_level_snapshots[idx] = snap
	_log("已保存关卡 %d 快照（节点 %d 个，已移除 %d 个）" % [idx, nodes_state.size(), removed.size()])

func _capture_player(player: Node2D) -> Dictionary:
	var d: Dictionary = {
		"pos": player.global_position,
		"rot": player.global_rotation,
	}
	if player is CharacterBody2D:
		var cb := player as CharacterBody2D
		d["vel"] = cb.velocity
		d["up"] = cb.up_direction
	elif player is RigidBody2D:
		var rb := player as RigidBody2D
		d["vel"] = rb.linear_velocity
		d["ang_vel"] = rb.angular_velocity
		d["gravity_scale"] = rb.gravity_scale
	if save_script_variables:
		d["vars"] = _collect_script_vars(player)
	return d

func _capture_node(n: Node) -> Dictionary:
	var d: Dictionary = {}
	if n is CanvasItem:
		d["visible"] = (n as CanvasItem).visible
	if n is Node2D:
		d["pos"] = (n as Node2D).global_position
		d["rot"] = (n as Node2D).global_rotation
	if n is CollisionShape2D:
		d["disabled"] = (n as CollisionShape2D).disabled
	elif n is Area2D:
		d["monitoring"] = (n as Area2D).monitoring
	if save_script_variables:
		d["vars"] = _collect_script_vars(n)
	return d


# ==================== 恢复 ====================

func _restore_after_load(idx: int, token: int) -> void:
	# 等新关卡真正进入场景树并完成 _ready（最多等约 5 秒）
	var level: Node = null
	for i in 300:
		await get_tree().process_frame
		if token != _load_token:
			return
		var cand := _get_active_level_root()
		if cand != null and cand.is_node_ready() and _find_level_index(cand.scene_file_path) == idx:
			level = cand
			break
	if level == null:
		_log("⚠ 恢复失败：等不到关卡 %d 加载完成" % idx)
		return

	# 让关卡自己的 _ready / call_deferred / 出生点逻辑先执行完
	await get_tree().physics_frame
	await get_tree().physics_frame
	if token != _load_token or not is_instance_valid(level):
		return

	var snap: Dictionary = _level_snapshots.get(idx, {})
	_apply_snapshot(level, snap)
	_log("已恢复关卡 %d 快照" % idx)

	# 有些关卡开场几帧后又会把玩家放回出生点，这里再补一次玩家状态
	for i in 6:
		await get_tree().physics_frame
	if token == _load_token and is_instance_valid(level) and snap.has("player"):
		_apply_player(level, snap["player"])

func _apply_snapshot(level: Node, snap: Dictionary) -> void:
	for rel in snap.get("removed", []):
		var n := level.get_node_or_null(NodePath(rel))
		if n != null:
			n.queue_free()

	var nodes_state: Dictionary = snap.get("nodes", {})
	for rel in nodes_state.keys():
		var n := level.get_node_or_null(NodePath(rel))
		if n != null and is_instance_valid(n):
			_apply_node(n, nodes_state[rel])

	if snap.has("root_vars"):
		_apply_script_vars(level, snap["root_vars"])

	if snap.has("player"):
		_apply_player(level, snap["player"])

	if snap.has("custom") and level.has_method("apply_save_state"):
		level.call("apply_save_state", snap["custom"])

func _apply_player(level: Node, d: Dictionary) -> void:
	var player := _find_player_node(level)
	if player == null:
		_log("⚠ 恢复时找不到玩家节点")
		return

	if d.has("vars"):
		_apply_script_vars(player, d["vars"])

	var pos: Vector2 = d.get("pos", player.global_position)
	var rot: float = d.get("rot", player.global_rotation)

	if player is RigidBody2D:
		# 刚体必须通过物理服务器设置位置，否则下一帧会被物理引擎覆盖
		var rb := player as RigidBody2D
		var t := Transform2D(rot, pos)
		PhysicsServer2D.body_set_state(rb.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, t)
		rb.global_transform = t
		rb.linear_velocity = d.get("vel", Vector2.ZERO)
		rb.angular_velocity = d.get("ang_vel", 0.0)
		if d.has("gravity_scale"):
			rb.gravity_scale = d["gravity_scale"]
	else:
		player.global_position = pos
		player.global_rotation = rot
		if player is CharacterBody2D:
			var cb := player as CharacterBody2D
			cb.velocity = d.get("vel", Vector2.ZERO)
			if d.has("up"):
				cb.up_direction = d["up"]

	# 镜头直接跳到玩家位置，不从出生点慢慢平滑过去
	var cam := player.get_viewport().get_camera_2d()
	if cam != null:
		cam.reset_smoothing()

func _apply_node(n: Node, d: Dictionary) -> void:
	if d.has("vars"):
		_apply_script_vars(n, d["vars"])
	if n is CanvasItem and d.has("visible"):
		(n as CanvasItem).visible = d["visible"]
	if n is Node2D and not (n is RigidBody2D):
		if d.has("pos"):
			(n as Node2D).global_position = d["pos"]
		if d.has("rot"):
			(n as Node2D).global_rotation = d["rot"]
	if n is CollisionShape2D and d.has("disabled"):
		(n as CollisionShape2D).set_deferred("disabled", d["disabled"])
	elif n is Area2D and d.has("monitoring"):
		(n as Area2D).set_deferred("monitoring", d["monitoring"])


# ==================== 工具函数 ====================

func _collect_script_vars(obj: Object) -> Dictionary:
	var out: Dictionary = {}
	for prop in obj.get_property_list():
		if (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var v = obj.get(prop["name"])
		if typeof(v) in SAFE_TYPES:
			out[prop["name"]] = v
	return out

func _apply_script_vars(obj: Object, vars: Dictionary) -> void:
	for k in vars.keys():
		obj.set(k, vars[k])

func _find_player_node(root: Node) -> Node2D:
	# 第 1 优先：player 分组（推荐做法）
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node2D and is_instance_valid(p) and (p == root or root.is_ancestor_of(p)):
			return p as Node2D
	# 第 2：名字带 player 的物理体
	var found := _find_node_recursive(root, true, true)
	if found != null:
		return found
	# 第 3：名字带 player 的 Node2D（排除出生点、镜头、精灵）
	found = _find_node_recursive(root, false, true)
	if found != null:
		return found
	# 第 4：第一个 CharacterBody2D / RigidBody2D
	found = _find_node_recursive(root, true, false)
	if found != null:
		_log("⚠ 按名字找不到玩家，暂时使用 %s。建议把玩家加入 \"player\" 分组" % found.name)
	return found

func _find_node_recursive(node: Node, need_body: bool, need_name: bool) -> Node2D:
	var is_body := node is CharacterBody2D or node is RigidBody2D
	var name_ok := node.name.to_lower().contains("player")
	var excluded := node is Marker2D or node is Camera2D or node is Sprite2D \
		or node is AnimatedSprite2D or node is CollisionShape2D
	if node is Node2D and not excluded \
			and (not need_body or is_body) and (not need_name or name_ok):
		return node as Node2D
	for c in node.get_children():
		var f := _find_node_recursive(c, need_body, need_name)
		if f != null:
			return f
	return null

func _get_level_path(index: int) -> String:
	if level_scenes.is_empty():
		return ""
	return level_scenes[clampi(index, 0, level_scenes.size() - 1)]

func _load_level_by_index(index: int, restore: bool = false) -> void:
	if level_scenes.is_empty():
		push_warning("GameManager: level_scenes 为空，无法加载关卡。")
		return
	current_level_index = clampi(index, 0, level_scenes.size() - 1)
	var path := level_scenes[current_level_index]
	if path.is_empty() or not ResourceLoader.exists(path):
		push_error("GameManager: 关卡路径不存在 -> " + path)
		return
	_load_token += 1
	var token := _load_token
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("GameManager: 切换场景失败 %s，错误码 %d" % [path, err])
		return
	if restore:
		_restore_after_load(current_level_index, token)

func _normalize_path(p: String) -> String:
	if p.begins_with("uid://"):
		var id := ResourceUID.text_to_id(p)
		if ResourceUID.has_id(id):
			p = ResourceUID.get_id_path(id)
	return p.simplify_path().to_lower()

func _find_level_index(scene_path: String) -> int:
	if scene_path.is_empty():
		return -1
	var target := _normalize_path(scene_path)
	for i in range(level_scenes.size()):
		if _normalize_path(level_scenes[i]) == target:
			return i
	return -1

func _scene_desc() -> String:
	var s := get_tree().current_scene
	return "null" if s == null else "%s (%s)" % [s.name, s.scene_file_path]

func _log(msg: String) -> void:
	if debug_log:
		print("[GameManager] ", msg)
