extends Node

@export var level_scenes: Array[String] = [
	"res://scenes/DormScene/DormLevel.tscn",
	"res://scenes/LibraryScene/library.tscn",
	"res://scenes/CorridorScene/Level.tscn"
]
@export var main_menu_scene: String = "res://scenes/DormScene/main_menu.tscn"
@export var third_level_index: int = 2
@export var save_script_variables: bool = true
@export var debug_log: bool = true

const SAFE_TYPES := [
	TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME,
	TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_VECTOR3I, TYPE_COLOR, TYPE_RECT2
]

var current_level_index: int = 0
var can_continue: bool = false

var _level_snapshots: Dictionary = {}
var _initial_persist_paths: Dictionary = {}
var _active_level: Node = null
var _load_token: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	var scene := get_tree().current_scene
	if scene != null:
		_on_node_added(scene)
		if scene.is_node_ready():
			_record_initial_persist(scene, current_level_index)


# ==================== Public API ====================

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
	if idx == third_level_index:
		_level_snapshots.erase(idx)
		_log("Continue game -> Level 3 (%s): restarting from the beginning (no snapshot/key progress restored)" % _get_level_path(idx))
		_load_level_by_index(idx, false)
		return
	var has_snap := _level_snapshots.has(idx)
	_log("Continue game -> Level %d (%s)%s" % [idx, _get_level_path(idx), ", with snapshot" if has_snap else ", no snapshot"])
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
		if current_level_index != third_level_index:
			_save_snapshot(level, current_level_index)
		else:
			_level_snapshots.erase(current_level_index)
			_log("Returning to main menu: currently in Level 3, skipping snapshot so next Continue starts from the beginning")
		can_continue = true
	else:
		_log("Returning to main menu: not in any level, nothing saved (current_scene=%s)" % _scene_desc())
	get_tree().paused = false
	if not main_menu_scene.is_empty() and ResourceLoader.exists(main_menu_scene):
		get_tree().change_scene_to_file(main_menu_scene)

func quit_game() -> void:
	get_tree().paused = false
	get_tree().quit()


# ==================== Level Tracking ====================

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
	_log("Entered level %d: %s" % [idx, node.scene_file_path])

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


# ==================== Save ====================

func _save_snapshot(level: Node, idx: int) -> void:
	var snap: Dictionary = {}

	# 1. Custom state from the level root node
	if level.has_method("get_save_state"):
		var custom = level.call("get_save_state")
		if custom is Dictionary:
			snap["custom"] = custom.duplicate(true)
	# 2. Script variables on the level root node
	if save_script_variables:
		snap["root_vars"] = _collect_script_vars(level)

	# 3. Player state
	var player := _find_player_node(level)
	if player != null:
		snap["player"] = _capture_player(player)
		_log("Saved player: %s at position %s" % [level.get_path_to(player), player.global_position])
	else:
		_log("Warning: Player node not found in level %d! Please add the player to the \"player\" group" % idx)

	# 4. Nodes in the "persist_state" group
	var nodes_state: Dictionary = {}
	var existing: Dictionary = {}
	for n in get_tree().get_nodes_in_group("persist_state"):
		if not (is_instance_valid(n) and level.is_ancestor_of(n)):
			continue
		var rel := str(level.get_path_to(n))
		existing[rel] = true
		nodes_state[rel] = _capture_node(n)
	snap["nodes"] = nodes_state

	# 5. Nodes removed since initial load (e.g., collected items)
	var removed: Array[String] = []
	for rel in _initial_persist_paths.get(idx, []):
		if not existing.has(rel):
			removed.append(rel)
	snap["removed"] = removed

	_level_snapshots[idx] = snap
	_log("Saved snapshot for level %d (nodes: %d, removed: %d)" % [idx, nodes_state.size(), removed.size()])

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


# ==================== Restore ====================

func _restore_after_load(idx: int, token: int) -> void:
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
		_log("Warning: Restore failed, timed out waiting for level %d to finish loading" % idx)
		return

	await get_tree().physics_frame
	await get_tree().physics_frame
	if token != _load_token or not is_instance_valid(level):
		return

	var snap: Dictionary = _level_snapshots.get(idx, {})
	_apply_snapshot(level, snap)
	_log("Restored snapshot for level %d" % idx)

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
		_log("Warning: Player node not found during restore")
		return

	if d.has("vars"):
		_apply_script_vars(player, d["vars"])

	var pos: Vector2 = d.get("pos", player.global_position)
	var rot: float = d.get("rot", player.global_rotation)

	if player is RigidBody2D:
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


# ==================== Helpers ====================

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
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node2D and is_instance_valid(p) and (p == root or root.is_ancestor_of(p)):
			return p as Node2D
	var found := _find_node_recursive(root, true, true)
	if found != null:
		return found
	found = _find_node_recursive(root, false, true)
	if found != null:
		return found
	found = _find_node_recursive(root, true, false)
	if found != null:
		_log("Warning: Player not found by name, temporarily using %s. Consider adding the player to the \"player\" group" % found.name)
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
		push_warning("GameManager: level_scenes is empty, cannot load level.")
		return
	current_level_index = clampi(index, 0, level_scenes.size() - 1)
	var path := level_scenes[current_level_index]
	if path.is_empty() or not ResourceLoader.exists(path):
		push_error("GameManager: Level path does not exist -> " + path)
		return
	_load_token += 1
	var token := _load_token
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("GameManager: Failed to change scene to %s, error code %d" % [path, err])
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
