extends Node
## 机制验收脚本：直接实例化真实场景，用输入/物理帧驱动，读回状态断言。
## 用法：godot --headless --path <project> res://tools/verify_mechanics.tscn
@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
const PLAYER := preload("res://scenes/Player.tscn")
const PLANE := preload("res://scenes/BluePlane.tscn")
const PLATFORM := preload("res://scenes/WhiteXPlatform.tscn")
const LEVEL := preload("res://scenes/Level.tscn")
const ENEMY := preload("res://scenes/EnemyPatrol.tscn")
const KILL_WALL := preload("res://scenes/KillWall.tscn")

var _pass := 0
var _fail := 0
var _arena: Node2D = null
var _level_completed_flag := false
var _death_count := 0
## 无头模式下 Input 会按窗口缩放因子放大事件坐标，这里自动标定
var _mouse_scale := 1.0

var _mouse_calibrated := false

## 延迟标定：必须在场景树跑起来之后才读得到视口鼠标
func _ensure_mouse_calibration() -> void:
	if _mouse_calibrated:
		return
	_mouse_calibrated = true
	var ev := InputEventMouseMotion.new()
	ev.position = Vector2(100, 100)
	ev.global_position = Vector2(100, 100)
	Input.parse_input_event(ev)
	await _frames(3)
	var got: Vector2 = get_viewport().get_mouse_position()
	print("MOUSE_CAL_READBACK=", got)
	_mouse_scale = got.x / 100.0 if absf(got.x) > 0.5 else 1.0
	print("MOUSE_SCALE=", _mouse_scale)

## 把鼠标移动到指定世界坐标（走真实 InputEventMouseMotion 通道）
func _aim_at_world(player: Node2D, world: Vector2) -> void:
	await _ensure_mouse_calibration()
	# get_global_mouse_position() 走的是视口 canvas 变换：world = canvas_inverse * viewport_mouse
	var xform: Transform2D = get_viewport().get_canvas_transform()
	var screen: Vector2 = xform * world
	var raw: Vector2 = screen / _mouse_scale
	var ev := InputEventMouseMotion.new()
	ev.position = raw
	ev.global_position = raw
	Input.parse_input_event(ev)
	await _frames(2)

## 按住鼠标左键 → 进入 AIMING（走真实的 InputEventMouseButton 通道）
## 注入一次真实按键（用于验证"某个键已经没有任何作用"）
func _press_key(code: Key) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = code
	down.pressed = true
	Input.parse_input_event(down)
	await _frames(3)
	var up := InputEventKey.new()
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)

func _press_wand() -> void:
	await _ensure_mouse_calibration()
	var raw: Vector2 = get_viewport().get_mouse_position() / _mouse_scale
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = raw
	ev.global_position = raw
	Input.parse_input_event(ev)
	await _frames(3)

## 松开鼠标左键 → 执行位移或失败反馈
func _release_wand_button() -> void:
	await _ensure_mouse_calibration()
	var raw: Vector2 = get_viewport().get_mouse_position() / _mouse_scale
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	ev.position = raw
	ev.global_position = raw
	Input.parse_input_event(ev)
	await _frames(3)

func _on_level_completed_flag() -> void:
	_level_completed_flag = true

func _on_any_death() -> void:
	_death_count += 1

func _ready() -> void:
	await _frames(2)
	await test_white_platform_cycle()
	await test_platform_passthrough()
	await test_horizontal_plane()
	await test_vertical_plane()
	await test_diagonal_plane()
	await test_wand_preview_invalid()
	await test_wand_hold_release()
	await test_dialog_non_blocking()
	await test_level_flow()
	await test_death_reset()
	await test_painting_dialog()
	await test_enemy_patrol()
	await test_kill_wall_does_not_block()
	await test_kill_wall_resets_progress()
	await test_attached_walking_not_lethal()
	await test_kill_wall_blocks_bad_snap()
	await test_top_boundary_catches_flight()
	await test_no_gravity_recovery()
	await test_boundaries_closed()
	await test_playthrough_route()
	print("=== RESULT: %d passed, %d failed ===" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)

func check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_pass += 1
		print("PASS  " + name + ("  [" + detail + "]" if detail != "" else ""))
	else:
		_fail += 1
		print("FAIL  " + name + "  [" + detail + "]")

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _release_all() -> void:
	for a in ["move_left", "move_right", "jump", "interact", "use_wand"]:
		Input.action_release(a)

func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(1)

func _send_action_event(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(3)
	var ev2 := InputEventAction.new()
	ev2.action = action
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await _frames(2)

func _make_arena() -> void:
	_release_all()
	_arena = Node2D.new()
	add_child(_arena)

func _drop_arena() -> void:
	if _arena != null:
		_arena.queue_free()
		_arena = null
	await _frames(3)

func _add_floor(pos: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	cs.shape = rect
	body.add_child(cs)
	body.position = pos
	_arena.add_child(body)

func _add_plane(pos: Vector2, size: Vector2, rot: float) -> StaticBody2D:
	var plane: StaticBody2D = PLANE.instantiate()
	plane.size = size
	plane.rotation = rot
	_arena.add_child(plane)
	plane.global_position = pos
	return plane

func _add_player(pos: Vector2) -> CharacterBody2D:
	var player: CharacterBody2D = PLAYER.instantiate()
	_arena.add_child(player)
	player.global_position = pos
	return player

# ---------------------------------------------------------------- 1. 格纹平台循环
func test_white_platform_cycle() -> void:
	_make_arena()
	var plat: StaticBody2D = PLATFORM.instantiate()
	_arena.add_child(plat)
	plat.global_position = Vector2(0, 0)
	await _frames(3)

	var marks: Array = []
	var last_phase: int = plat._phase
	marks.append([0.0, last_phase, not plat._shape.disabled])
	var solid_states: Array = []
	for i in 210:
		await get_tree().physics_frame
		if plat._phase != last_phase:
			last_phase = plat._phase
			marks.append([float(i + 1) / 60.0, last_phase, not plat._shape.disabled])
		if i % 3 == 0:
			solid_states.append([float(i + 1) / 60.0, plat._phase, not plat._shape.disabled])

	var exist_end := -1.0
	var gone_start := -1.0
	var gone_end := -1.0
	for m in marks:
		if m[1] == 1 and exist_end < 0.0:
			exist_end = m[0]
		if m[1] == 2 and gone_start < 0.0:
			gone_start = m[0]
		if gone_start > 0.0 and m[1] == 0 and gone_end < 0.0 and m[0] > gone_start:
			gone_end = m[0]

	check("平台：存在时长约 1.0s", absf(exist_end - 1.0) <= 0.08, "exist_end=%.2f" % exist_end)
	check("平台：闪烁时长约 0.2s", absf((gone_start - exist_end) - 0.2) <= 0.08, "blink=%.2f" % (gone_start - exist_end))
	check("平台：消失时长约 1.0s", absf((gone_end - gone_start) - 1.0) <= 0.1, "gone=%.2f" % (gone_end - gone_start))

	var solid_in_gone := true
	var solid_in_exist := true
	for s in solid_states:
		if s[1] == 2 and s[2]:
			solid_in_gone = false
		if s[1] == 0 and not s[2]:
			solid_in_exist = false
	check("平台：消失时碰撞体被禁用", solid_in_gone)
	check("平台：存在时碰撞体启用", solid_in_exist)
	await _drop_arena()

# ---------------------------------------------------------------- 2. 横放平面
func test_horizontal_plane() -> void:
	_make_arena()
	_add_floor(Vector2(400, 640), Vector2(900, 60))
	_add_plane(Vector2(400, 460), Vector2(400, 20), 0.0)
	var player: CharacterBody2D = _add_player(Vector2(400, 596))
	await _frames(12)

	# 鼠标瞄准：把光标移到平面中心，冻结重力避免瞄准期间位置漂移
	var preview: Node2D = player.get_node_or_null("WandPreview")
	check("预览：玩家场景内含 WandPreview 节点", preview != null)
	player.gravity_strength = 0.0
	await _aim_at_world(player, Vector2(400, 460))
	check("IDLE：未按键时虚线隐藏", not preview.visible)
	await _press_wand()
	check("按住左键：进入 AIMING", player.is_aiming())
	check("瞄准中：虚线可见", preview.visible)
	var predicted: Vector2 = preview.landing_point()
	check("瞄准中：命中蓝色平面时有落点", preview.has_valid_landing(), "landing=%.1f,%.1f" % [predicted.x, predicted.y])
	check("瞄准中：按下不产生位移", player.global_position.distance_to(Vector2(400, 596)) < 2.0,
		"pos=%.1f,%.1f" % [player.global_position.x, player.global_position.y])
	await _release_wand_button()
	await _frames(16)
	player.gravity_strength = 1500.0

	var g: Vector2 = player.gravity_dir
	check("横放平面：重力翻成向上", g.is_equal_approx(Vector2(0, -1)), "gravity=%s" % g)
	check("预览与实际落点一致（横放）", player.global_position.distance_to(predicted) <= 5.0,
		"actual=%.1f,%.1f predicted=%.1f,%.1f" % [player.global_position.x, player.global_position.y, predicted.x, predicted.y])
	check("横放平面：吸附到天花板下方", absf(player.global_position.y - 486.0) <= 8.0 and absf(player.global_position.x - 400.0) <= 12.0,
		"pos=%.1f,%.1f (expect ~400,486)" % [player.global_position.x, player.global_position.y])

	var x0: float = player.global_position.x
	Input.action_press("move_right")
	await _frames(20)
	Input.action_release("move_right")
	var dx: float = player.global_position.x - x0
	check("横放平面：切向移动生效（角色本地右方）", absf(dx) > 20.0, "dx=%.1f" % dx)
	check("横放平面：贴附不下坠", absf(player.global_position.y - 486.0) <= 12.0, "y=%.1f" % player.global_position.y)

	await _frames(8)
	Input.action_press("jump")
	await _frames(2)
	var vy: float = player.velocity.y
	Input.action_release("jump")
	check("横放平面：跳跃方向 = -gravity_dir", vy > 120.0, "velocity.y=%.1f (应 >0，即朝屏幕下方)" % vy)
	await _drop_arena()

# ---------------------------------------------------------------- 3. 竖放平面
func test_vertical_plane() -> void:
	_make_arena()
	_add_plane(Vector2(700, 400), Vector2(300, 20), -PI * 0.5)
	var player: CharacterBody2D = _add_player(Vector2(600, 400))
	player.facing = 1
	await _frames(4)

	var preview: Node2D = player.get_node_or_null("WandPreview")
	player.gravity_strength = 0.0
	await _aim_at_world(player, Vector2(700, 400))
	await _press_wand()
	var predicted: Vector2 = preview.landing_point()
	check("预览：竖放平面有落点", preview.has_valid_landing(), "landing=%.1f,%.1f" % [predicted.x, predicted.y])
	await _release_wand_button()
	await _frames(16)
	player.gravity_strength = 1500.0
	var g: Vector2 = player.gravity_dir
	check("竖放平面：重力变成水平向右", g.is_equal_approx(Vector2(1, 0)), "gravity=%s" % g)
	check("预览与实际落点一致（竖放）", player.global_position.distance_to(predicted) <= 5.0,
		"actual=%.1f,%.1f predicted=%.1f,%.1f" % [player.global_position.x, player.global_position.y, predicted.x, predicted.y])
	var expected_rot: float = g.angle() - PI * 0.5
	check("竖放平面：角色朝向随重力旋转 90°", absf(angle_difference(player.visual.rotation, expected_rot)) < 0.05,
		"visual_rot=%.3f expect=%.3f" % [player.visual.rotation, expected_rot])
	check("竖放平面：吸附到墙面外 16px", absf(player.global_position.x - 674.0) <= 8.0,
		"x=%.1f (expect ~674)" % player.global_position.x)

	var y0: float = player.global_position.y
	Input.action_press("move_right")
	await _frames(24)
	Input.action_release("move_right")
	var dy: float = player.global_position.y - y0
	check("竖放平面：按右沿墙向上移动", dy < -20.0, "dy=%.1f" % dy)
	check("竖放平面：贴墙不嵌入", absf(player.global_position.x - 674.0) <= 12.0, "x=%.1f" % player.global_position.x)
	await _drop_arena()

# ---------------------------------------------------------------- 4. 斜放平面
func test_diagonal_plane() -> void:
	_make_arena()
	_add_plane(Vector2(1000, 300), Vector2(240, 18), PI * 0.25)
	var player: CharacterBody2D = _add_player(Vector2(1000, 380))
	await _frames(4)

	var preview: Node2D = player.get_node_or_null("WandPreview")
	player.gravity_strength = 0.0
	await _aim_at_world(player, Vector2(1000, 300))
	await _press_wand()
	var predicted: Vector2 = preview.landing_point()
	check("预览：斜放平面有落点", preview.has_valid_landing(), "landing=%.1f,%.1f" % [predicted.x, predicted.y])
	await _release_wand_button()
	await _frames(16)
	player.gravity_strength = 1500.0
	var g: Vector2 = player.gravity_dir
	check("预览与实际落点一致（斜放）", player.global_position.distance_to(predicted) <= 5.0,
		"actual=%.1f,%.1f predicted=%.1f,%.1f" % [player.global_position.x, player.global_position.y, predicted.x, predicted.y])
	# 平面本地 -Y 旋转 45° = (0.707,-0.707)；玩家从下方命中朝下的那一面，
	# 因此重力指向该面的外侧 = (0.707,-0.707) 的相反方向
	var expect := Vector2(1, -1).normalized()
	check("斜放平面：重力沿法线（斜向）", g.dot(expect) > 0.96, "gravity=%s expect=%s" % [g, expect])
	check("斜放平面：角色落在命中面一侧", player.global_position.x < 1000.0 and player.global_position.y > 300.0,
		"pos=%.1f,%.1f" % [player.global_position.x, player.global_position.y])
	var off: float = (player.global_position - Vector2(1000, 300)).length()
	check("斜放平面：吸附到平面附近而非嵌入", off > 8.0 and off < 30.0, "distance=%.1f" % off)
	await _drop_arena()

# ---------------------------------------------------------------- 4b. 未命中 / 超出射程
func test_wand_preview_invalid() -> void:
	_make_arena()
	_add_floor(Vector2(400, 700), Vector2(900, 60))
	_add_plane(Vector2(800, 400), Vector2(200, 20), 0.0)
	var player: CharacterBody2D = _add_player(Vector2(200, 660))
	await _frames(12)
	var preview: Node2D = player.get_node_or_null("WandPreview")
	player.gravity_strength = 0.0

	# (1) 按住并朝天空瞄准：射线上什么都没有
	await _aim_at_world(player, Vector2(200, 200))
	await _press_wand()
	check("预览：未命中时不显示落点", not preview.has_valid_landing())

	# (2) 按住期间把鼠标移到超出 wand_range 的蓝色平面上
	await _aim_at_world(player, Vector2(800, 400))
	check("预览：超出 wand_range 不算命中", not preview.has_valid_landing(),
		"dist=%.0f wand_range=%.0f" % [player.global_position.distance_to(Vector2(800, 400)), player.wand_range])

	var before: Vector2 = player.global_position
	var g_before: Vector2 = player.gravity_dir
	await _release_wand_button()
	var failing: bool = preview.failure_active()
	await _frames(10)
	player.gravity_strength = 1500.0
	check("未命中：不触发吸附位移", player.global_position.distance_to(before) <= 1.5,
		"moved=%.2f" % player.global_position.distance_to(before))
	check("未命中：重力方向保持不变", player.gravity_dir.is_equal_approx(g_before), "gravity=%s" % player.gravity_dir)
	check("未命中：给出失败反馈", failing)
	await _drop_arena()

# ---------------------------------------------------------------- 4c. 按住-松开状态机
func test_wand_hold_release() -> void:
	_make_arena()
	_add_floor(Vector2(400, 640), Vector2(900, 60))
	_add_plane(Vector2(400, 460), Vector2(400, 20), 0.0)
	var player: CharacterBody2D = _add_player(Vector2(400, 596))
	await _frames(12)
	var preview: Node2D = player.get_node_or_null("WandPreview")
	player.gravity_strength = 0.0

	# 1) 按住不动：虚线出现，玩家不移动
	await _aim_at_world(player, Vector2(400, 460))
	var pos_before: Vector2 = player.global_position
	await _press_wand()
	var landing_a: Vector2 = preview.landing_point()
	check("按住不动：进入 AIMING 且虚线显示", player.is_aiming() and preview.visible)
	await _frames(12)
	check("按住不动：玩家不产生位移", player.global_position.distance_to(pos_before) < 2.0,
		"moved=%.2f" % player.global_position.distance_to(pos_before))

	# 2) 按住并移动鼠标：虚线/落点实时跟随
	await _aim_at_world(player, Vector2(320, 460))
	var landing_b: Vector2 = preview.landing_point()
	check("按住移动鼠标：落点实时刷新", absf(landing_b.x - landing_a.x) > 40.0,
		"a.x=%.1f b.x=%.1f" % [landing_a.x, landing_b.x])

	# 3) 按住期间仍可左右移动，且保持 AIMING
	var x_before: float = player.global_position.x
	Input.action_press("move_right")
	await _frames(10)
	Input.action_release("move_right")
	check("按住左键期间仍可移动", player.global_position.x - x_before > 8.0,
		"dx=%.1f" % (player.global_position.x - x_before))
	check("移动过程中仍处于 AIMING", player.is_aiming())

	# 4) 松开：吸附到松开前最后一帧的落点，虚线立即消失
	await _frames(2)
	var predicted: Vector2 = preview.landing_point()
	await _release_wand_button()
	check("松开左键：虚线立即隐藏", not preview.visible)
	await _frames(16)
	player.gravity_strength = 1500.0
	check("松开左键：重力切到天花板", player.gravity_dir.is_equal_approx(Vector2(0, -1)),
		"gravity=%s" % player.gravity_dir)
	check("松开左键：实际落点 = 松开前虚线落点", player.global_position.distance_to(predicted) <= 5.0,
		"actual=%.1f,%.1f predicted=%.1f,%.1f" % [player.global_position.x, player.global_position.y, predicted.x, predicted.y])
	await _drop_arena()

# ---------------------------------------------------------------- 4d. 对话非模态
func test_dialog_non_blocking() -> void:
	_make_arena()
	_add_floor(Vector2(400, 640), Vector2(900, 60))
	_add_plane(Vector2(700, 400), Vector2(300, 20), -PI * 0.5)  # 竖墙
	var player: CharacterBody2D = _add_player(Vector2(600, 400))
	player.gravity_strength = 0.0
	await _frames(6)

	# 先贴到竖墙上，得到非默认重力
	await _aim_at_world(player, Vector2(700, 400))
	await _press_wand()
	await _release_wand_button()
	await _frames(16)
	check("取消测试：已切换到非默认重力", player.gravity_dir.is_equal_approx(Vector2(1, 0)),
		"gravity=%s" % player.gravity_dir)

	var pos_before: Vector2 = player.global_position
	await _aim_at_world(player, Vector2(700, 400))
	await _press_wand()
	check("瞄准中：进入 AIMING", player.is_aiming())

	# 11.4.1 回归保护：R 键（原 reset_gravity）已彻底移除，按下去不应有任何反应。
	# 这里刻意保留一次按键注入，就是为了长期证明"这个键不再有任何作用"。
	await _press_key(KEY_R)
	check("R 键已移除：不重置重力", player.gravity_dir.is_equal_approx(Vector2(1, 0)),
		"gravity=%s" % player.gravity_dir)
	check("R 键已移除：不影响瞄准状态", player.is_aiming())

	# 12.4：对话显示期间 AIMING 不应被打断
	game_state.request_dialog("测试画框", PackedStringArray(["内容"]))
	await _frames(4)
	check("12.4：对话打开后仍处于 AIMING", player.is_aiming())
	check("12.4：对话打开后虚线仍显示", player.get_node("WandPreview").visible)

	# 12.5.3：对话期间松开左键照常位移（这里瞄准墙面另一处，位移可测量）
	game_state.close_dialog()
	await _frames(2)
	await _release_wand_button()
	await _frames(10)

	game_state.request_dialog("测试画框", PackedStringArray(["内容"]))
	await _frames(3)
	await _aim_at_world(player, Vector2(700, 520))
	await _press_wand()
	var preview: Node2D = player.get_node("WandPreview")
	var predicted: Vector2 = preview.landing_point()
	check("12.5.3：对话显示期间进入 AIMING", player.is_aiming())
	check("12.5.3：对话显示期间虚线有落点", preview.has_valid_landing(),
		"landing=%.1f,%.1f" % [predicted.x, predicted.y])
	check("12.5.4：对话未被魔杖操作打断", game_state.dialog_open)
	await _release_wand_button()
	await _frames(18)
	check("12.5.3：对话显示期间松开左键正常位移", player.global_position.distance_to(predicted) <= 6.0,
		"actual=%.1f,%.1f predicted=%.1f,%.1f" % [player.global_position.x, player.global_position.y, predicted.x, predicted.y])
	check("位移后重力仍为贴墙方向", player.gravity_dir.is_equal_approx(Vector2(1, 0)),
		"gravity=%s" % player.gravity_dir)
	game_state.close_dialog()
	await _frames(3)
	check("关闭对话后无需额外操作即可继续操作", not game_state.dialog_open and not player.is_aiming())
	await _drop_arena()

# ---------------------------------------------------------------- 5. 钥匙 / 门禁 / 通关
func test_level_flow() -> void:
	_release_all()
	var level: Node2D = LEVEL.instantiate()
	add_child(level)
	await _frames(10)

	var player: CharacterBody2D = get_tree().get_first_node_in_group("player")
	var gate: Area2D = null
	for n in level.find_children("*", "Area2D", true, false):
		if n.is_in_group("exit_gate"):
			gate = n
	var hud: CanvasLayer = null
	for n in level.find_children("*", "CanvasLayer", true, false):
		if n is CanvasLayer:
			hud = n
			break

	check("关卡：识别到 3 把钥匙", game_state.total_keys == 3, "total=%d" % game_state.total_keys)
	check("关卡：玩家已生成", player != null)
	check("关卡：出口门禁存在", gate != null)

	var keys := []
	for n in level.find_children("*", "Area2D", true, false):
		if n.is_in_group("keys"):
			keys.append(n)
	check("关卡：钥匙实例数量 = 3", keys.size() == 3, "count=%d" % keys.size())

	for k in keys:
		player.teleport(k.global_position)
		await _frames(8)

	check("钥匙：自动拾取后计数为 3", game_state.collected_keys == 3, "collected=%d" % game_state.collected_keys)
	check("门禁：集齐后解锁", gate.unlocked)
	var visible_keys := 0
	for k in keys:
		if k.visible:
			visible_keys += 1
	check("钥匙：拾取后隐藏", visible_keys == 0, "still_visible=%d" % visible_keys)

	_level_completed_flag = false
	game_state.level_completed.connect(_on_level_completed_flag)
	player.teleport(gate.global_position)
	await _frames(10)
	game_state.level_completed.disconnect(_on_level_completed_flag)
	check("通关：进入解锁的门禁触发通关", _level_completed_flag)
	if hud != null and hud.has_method("_on_keys_changed"):
		check("HUD：钥匙计数显示 3/3", String(hud.get("key_label").text).find("3/3") != -1,
			"label=%s" % hud.get("key_label").text)
		check("HUD：通关面板显示", hud.get("complete_panel").visible)
	level.queue_free()
	await _frames(5)

# ---------------------------------------------------------------- 6. 死亡重置
func test_death_reset() -> void:
	_release_all()
	var level: Node2D = LEVEL.instantiate()
	add_child(level)
	await _frames(10)
	var player: CharacterBody2D = get_tree().get_first_node_in_group("player")
	var keys := []
	for n in level.find_children("*", "Area2D", true, false):
		if n.is_in_group("keys"):
			keys.append(n)
	var key1: Area2D = keys[0]
	player.teleport(key1.global_position)
	await _frames(8)
	check("死亡前：已收集 1 把钥匙", game_state.collected_keys == 1, "collected=%d" % game_state.collected_keys)

	game_state.kill_player()
	await _frames(40)
	check("死亡：钥匙进度归零", game_state.collected_keys == 0, "collected=%d" % game_state.collected_keys)
	check("死亡：已拾取钥匙重新出现", key1.visible)
	check("死亡：玩家回到出生点", absf(player.global_position.x - 140.0) <= 6.0 and player.global_position.y > 700.0 and player.global_position.y <= 824.0,
		"pos=%.1f,%.1f" % [player.global_position.x, player.global_position.y])

	# 预览：重生后立即消失，不残留旧路径
	var preview: Node2D = player.get_node_or_null("WandPreview")
	await _aim_at_world(player, Vector2(620, 690))
	await _press_wand()
	check("瞄准中：死亡前虚线可见", preview.visible)
	game_state.kill_player()
	await _frames(45)
	check("死亡：瞄准被取消回 IDLE", not player.is_aiming())
	check("死亡重生后预览不残留", not preview.visible)
	await _release_wand_button()
	await _frames(6)
	check("死亡后松开左键不会补触发位移", absf(player.global_position.x - 140.0) <= 20.0,
		"pos=%.1f,%.1f" % [player.global_position.x, player.global_position.y])

	# 深渊危险物同样触发死亡
	player.teleport(Vector2(1640, 900))
	await _frames(30)
	check("深渊：掉入即回出生点", absf(player.global_position.x - 140.0) <= 6.0,
		"pos=%.1f,%.1f" % [player.global_position.x, player.global_position.y])
	level.queue_free()
	await _frames(5)

# ---------------------------------------------------------------- 7. 画框对话
func test_painting_dialog() -> void:
	_release_all()
	var level: Node2D = LEVEL.instantiate()
	add_child(level)
	await _frames(10)
	var player: CharacterBody2D = get_tree().get_first_node_in_group("player")
	var painting: Area2D = null
	for n in level.find_children("*", "Area2D", true, false):
		if n.is_in_group("paintings"):
			painting = n
			break
	var hud: CanvasLayer = null
	for n in level.find_children("*", "CanvasLayer", true, false):
		if n is CanvasLayer:
			hud = n
			break
	check("画框：场景中存在画框", painting != null)

	player.teleport(painting.global_position + Vector2(0, 60))
	await _frames(8)
	var prompt: Label = hud.get("prompt_label")
	check("画框：靠近显示交互提示", prompt.visible and prompt.text.find("E") != -1, "prompt='%s'" % prompt.text)

	await _send_action_event("interact")
	check("画框：按 E 打开对话", game_state.dialog_open and hud.get("dialog_panel").visible,
		"open=%s" % str(game_state.dialog_open))
	var body: RichTextLabel = hud.get("body_label")
	check("画框：对话内容非空", body.text.length() > 4, "text='%s'" % body.text.substr(0, 30))

	# 12.5.3 / 12.5.4：对话显示期间魔杖照常可用，且对话不被打断
	var preview: Node2D = player.get_node("WandPreview")
	await _aim_at_world(player, Vector2(620, 690))
	await _press_wand()
	check("12.5.3：对话显示期间可进入 AIMING", player.is_aiming())
	check("12.5.3：对话显示期间虚线可见", preview.visible)
	check("12.5.4：对话未被魔杖操作关闭", game_state.dialog_open)
	await _frames(20)
	await _send_action_event("interact")
	check("画框：再次按 E 关闭对话", not game_state.dialog_open, "open=%s" % str(game_state.dialog_open))

	# 12.5.4：对话期间按 E 关闭后，AIMING 不受影响
	check("12.4：关闭对话后仍可继续瞄准", player.is_aiming())
	await _release_wand_button()
	await _frames(20)

	# 12.5.5：离开画框范围自动关闭对话
	player.teleport(painting.global_position + Vector2(0, 60))
	await _frames(10)
	await _send_action_event("interact")
	check("12.5.5：重新打开对话", game_state.dialog_open)
	player.teleport(Vector2(900, 800))
	await _frames(14)
	check("12.5.5：离开交互范围后对话自动关闭", not game_state.dialog_open, "open=%s" % str(game_state.dialog_open))

	# 12.5.6：对话期间死亡 → 对话关闭、瞄准取消、无残留
	player.teleport(painting.global_position + Vector2(0, 60))
	await _frames(10)
	await _send_action_event("interact")
	await _frames(4)
	await _aim_at_world(player, Vector2(620, 690))
	await _press_wand()
	check("12.5.6：死亡前对话与瞄准同时存在", game_state.dialog_open and player.is_aiming())
	game_state.kill_player()
	await _frames(50)
	check("12.5.6：死亡后对话立即关闭", not game_state.dialog_open)
	check("12.5.6：死亡后 AIMING 已取消", not player.is_aiming())
	check("12.5.6：死亡后虚线不残留", not preview.visible)
	check("12.5.6：死亡后回到出生点", absf(player.global_position.x - 140.0) <= 8.0,
		"pos=%.1f,%.1f" % [player.global_position.x, player.global_position.y])
	level.queue_free()
	await _frames(5)

# ---------------------------------------------------------------- 8. 平台消失可穿过
func test_platform_passthrough() -> void:
	_make_arena()
	_add_floor(Vector2(0, 820), Vector2(400, 40))
	var plat: StaticBody2D = PLATFORM.instantiate()
	plat.size = Vector2(120, 16)
	_arena.add_child(plat)
	plat.global_position = Vector2(0, 700)
	var player: CharacterBody2D = _add_player(Vector2(0, 640))
	await _frames(3)

	# 等待"存在"阶段：站在板上
	for i in 200:
		if plat._phase == 0:
			break
		await get_tree().physics_frame
	player.teleport(Vector2(0, 640))
	await _frames(25)
	check("平台：存在时可站立（顶面 692，圆心 678）", absf(player.global_position.y - 678.0) <= 8.0,
		"y=%.1f" % player.global_position.y)

	# 等待"消失"阶段：直接穿过去
	for i in 200:
		if plat._phase == 2:
			break
		await get_tree().physics_frame
	player.teleport(Vector2(0, 640))
	await _frames(30)
	check("平台：消失时玩家可穿过", player.global_position.y > 730.0, "y=%.1f" % player.global_position.y)
	await _drop_arena()

# ---------------------------------------------------------------- 9. 巡逻小怪
func test_enemy_patrol() -> void:
	_make_arena()
	_add_floor(Vector2(0, 700), Vector2(300, 40))
	var enemy: CharacterBody2D = ENEMY.instantiate()
	_arena.add_child(enemy)
	enemy.global_position = Vector2(-100, 660)
	await _frames(30)

	var x0: float = enemy.global_position.x
	await _frames(40)
	check("小怪：沿水平平台巡逻移动", absf(enemy.global_position.x - x0) > 20.0,
		"dx=%.1f" % (enemy.global_position.x - x0))

	var dir0: int = enemy.direction
	var turned := false
	for i in 400:
		await get_tree().physics_frame
		if enemy.direction != dir0:
			turned = true
			break
	check("小怪：到达边缘自动转身", turned, "direction=%d" % enemy.direction)
	check("小怪：不会掉下平台", absf(enemy.global_position.x) <= 165.0 and enemy.global_position.y < 700.0,
		"pos=%.1f,%.1f" % [enemy.global_position.x, enemy.global_position.y])

	# 竖墙模式：gravity_dir 指向右，小怪应沿墙上下巡逻
	enemy.queue_free()
	await _frames(3)
	_add_floor(Vector2(250, 600), Vector2(40, 400))
	var wall_enemy: CharacterBody2D = ENEMY.instantiate()
	wall_enemy.gravity_dir = Vector2(1, 0)
	_arena.add_child(wall_enemy)
	wall_enemy.global_position = Vector2(215, 700)
	await _frames(25)
	var y0: float = wall_enemy.global_position.y
	await _frames(35)
	check("小怪：贴在竖墙上沿墙巡逻", absf(wall_enemy.global_position.y - y0) > 15.0 and wall_enemy.global_position.x < 235.0,
		"pos=%.1f,%.1f" % [wall_enemy.global_position.x, wall_enemy.global_position.y])
	await _drop_arena()

# ---------------------------------------------------------------- 11. 致死墙
func _find_group(root: Node, group: String) -> Array:
	var out := []
	for n in root.find_children("*", "Node", true, false):
		if n.is_in_group(group):
			out.append(n)
	return out

func _plane_aabb(plane: Node2D) -> Rect2:
	var half: Vector2 = plane.size * 0.5
	var pts := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]
	var xf: Transform2D = plane.global_transform
	var rect := Rect2(xf * pts[0], Vector2.ZERO)
	for i in pts.size():
		rect = rect.expand(xf * pts[i])
	return rect

## 9.6.1：碰 KillWall 立即死亡；KillWall 不阻挡移动
func test_kill_wall_does_not_block() -> void:
	_make_arena()
	_death_count = 0
	game_state.player_died.connect(_on_any_death)
	_add_floor(Vector2(400, 640), Vector2(900, 60))
	var wall: Area2D = KILL_WALL.instantiate()
	wall.size = Vector2(60, 240)
	_arena.add_child(wall)
	wall.global_position = Vector2(700, 480)
	var player: CharacterBody2D = _add_player(Vector2(600, 596))
	await _frames(10)

	Input.action_press("move_right")
	for i in 120:
		await get_tree().physics_frame
		if _death_count > 0:
			break
	Input.action_release("move_right")
	await _frames(6)
	check("致死墙：碰到即触发死亡", _death_count > 0, "deaths=%d" % _death_count)
	check("致死墙：不阻挡玩家移动", player.global_position.x > 660.0, "x=%.1f" % player.global_position.x)

	# block_player = true 时应额外生成挡路的 StaticBody2D
	var blocking: Area2D = KILL_WALL.instantiate()
	blocking.size = Vector2(40, 200)
	blocking.block_player = true
	_arena.add_child(blocking)
	blocking.global_position = Vector2(200, 380)
	await _frames(4)
	var has_blocker := false
	for child in blocking.get_children():
		if child is StaticBody2D:
			has_blocker = true
	check("致死墙：block_player 时生成挡路 StaticBody2D", has_blocker)
	game_state.player_died.disconnect(_on_any_death)
	await _drop_arena()

## 9.6.1：死亡走同一条链路 → 钥匙进度与 HUD 归零
func test_kill_wall_resets_progress() -> void:
	_release_all()
	_death_count = 0
	var level: Node2D = LEVEL.instantiate()
	add_child(level)
	await _frames(10)
	game_state.player_died.connect(_on_any_death)
	var player: CharacterBody2D = get_tree().get_first_node_in_group("player")
	var keys := _find_group(level, "keys")
	var hud: CanvasLayer = null
	for n in level.find_children("*", "CanvasLayer", true, false):
		hud = n
		break

	player.teleport(keys[0].global_position)
	await _frames(10)
	check("致死墙死亡前：已收集 1 把钥匙", game_state.collected_keys == 1, "collected=%d" % game_state.collected_keys)

	var walls := _find_group(level, "kill_wall")
	check("关卡内存在致死墙", walls.size() >= 1, "count=%d" % walls.size())
	var top: Area2D = null
	for w in walls:
		if String(w.name) == "TopBoundary":
			top = w
	check("关卡内存在顶部致死墙 TopBoundary", top != null)
	player.teleport(top.global_position)
	await _frames(45)
	check("致死墙：玩家回到出生点", absf(player.global_position.x - 140.0) <= 8.0,
		"pos=%.1f,%.1f" % [player.global_position.x, player.global_position.y])
	check("致死墙死亡：钥匙进度归零", game_state.collected_keys == 0, "collected=%d" % game_state.collected_keys)
	check("致死墙死亡：钥匙重新出现", keys[0].visible)
	if hud != null:
		check("致死墙死亡：HUD 归零", String(hud.get("key_label").text).find("0/3") != -1,
			"label=%s" % hud.get("key_label").text)
	game_state.player_died.disconnect(_on_any_death)
	level.queue_free()
	await _frames(5)

## 9.6.2：贴附在蓝色平面上沿墙行走不会误判致死
func test_attached_walking_not_lethal() -> void:
	_release_all()
	_death_count = 0
	var level: Node2D = LEVEL.instantiate()
	add_child(level)
	await _frames(10)
	game_state.player_died.connect(_on_any_death)
	var player: CharacterBody2D = get_tree().get_first_node_in_group("player")

	player.teleport(Vector2(1020, 620))
	await _frames(6)
	await _aim_at_world(player, Vector2(1140, 620))
	await _press_wand()
	await _release_wand_button()
	await _frames(20)
	check("贴墙：重力变为水平", player.gravity_dir.is_equal_approx(Vector2(1, 0)), "gravity=%s" % player.gravity_dir)

	Input.action_press("move_right")
	await _frames(40)
	Input.action_release("move_right")
	await _frames(10)
	check("贴附普通墙体/天花板行走不触发死亡", _death_count == 0, "deaths=%d" % _death_count)
	check("贴墙行走后仍贴在墙上", player.global_position.x > 1100.0 and player.global_position.x < 1150.0,
		"pos=%.1f,%.1f" % [player.global_position.x, player.global_position.y])
	game_state.player_died.disconnect(_on_any_death)
	level.queue_free()
	await _frames(5)

## 9.6.3：落点若落在致死墙内，判定死亡而不是卡住/吸附
func test_kill_wall_blocks_bad_snap() -> void:
	_make_arena()
	_death_count = 0
	game_state.player_died.connect(_on_any_death)
	_add_floor(Vector2(400, 640), Vector2(900, 60))
	_add_plane(Vector2(400, 460), Vector2(400, 20), 0.0)
	# 故意把致死墙摆在吸附落点 (400,486) 上
	var wall: Area2D = KILL_WALL.instantiate()
	wall.size = Vector2(90, 80)
	_arena.add_child(wall)
	wall.global_position = Vector2(400, 486)
	var player: CharacterBody2D = _add_player(Vector2(400, 596))
	await _frames(10)
	player.gravity_strength = 0.0

	await _aim_at_world(player, Vector2(400, 460))
	await _press_wand()
	await _release_wand_button()
	await _frames(16)
	check("吸附落点与致死墙重叠：判定死亡", _death_count > 0, "deaths=%d" % _death_count)
	check("吸附落点与致死墙重叠：不会切成天花板重力", player.gravity_dir.is_equal_approx(Vector2.DOWN),
		"gravity=%s" % player.gravity_dir)
	check("吸附落点与致死墙重叠：玩家没被卡进墙里", player.overlaps_kill_wall(player.global_position) == false or _death_count > 0)
	game_state.player_died.disconnect(_on_any_death)
	await _drop_arena()

## 9.6.4 / 9.6.5：顶部致死墙覆盖整个可活动区域，并接住向上飞出的玩家
func test_top_boundary_catches_flight() -> void:
	_release_all()
	_death_count = 0
	var level: Node2D = LEVEL.instantiate()
	add_child(level)
	await _frames(10)
	game_state.player_died.connect(_on_any_death)
	var player: CharacterBody2D = get_tree().get_first_node_in_group("player")
	var walls := _find_group(level, "kill_wall")
	var top: Area2D = null
	for w in walls:
		if String(w.name) == "TopBoundary":
			top = w
	check("顶部致死墙存在", top != null)
	if top != null:
		var half: Vector2 = top.size * 0.5
		var left: float = top.global_position.x - half.x
		var right: float = top.global_position.x + half.x
		check("顶部致死墙横跨整个可活动区域", left <= 0.0 and right >= 2460.0,
			"x=%.0f..%.0f" % [left, right])
		check("顶部致死墙高度适中", half.y * 2.0 >= 60.0, "height=%.0f" % (half.y * 2.0))
		# 顶部墙范围内不能有蓝色平面
		var wall_bottom: float = top.global_position.y + half.y
		var covered := false
		for plane in _find_group(level, "blue_plane"):
			if _plane_aabb(plane).position.y < wall_bottom:
				covered = true
		check("顶部致死墙范围内没有蓝色平面", not covered)

	# 重力不再自动恢复，玩家会沿当前重力方向持续飞出，正好验证顶部墙
	player.teleport(Vector2(620, 800))
	await _frames(6)
	await _aim_at_world(player, Vector2(620, 690))
	await _press_wand()
	await _release_wand_button()
	await _frames(20)
	check("顶部兜底测试：已贴到天花板", player.gravity_dir.is_equal_approx(Vector2(0, -1)),
		"gravity=%s" % player.gravity_dir)

	# 沿天花板向屏幕右方走出平面 → 沿当前重力(向上)持续飞出
	Input.action_press("move_left")
	for i in 220:
		await get_tree().physics_frame
		if _death_count > 0:
			break
	Input.action_release("move_left")
	await _frames(10)
	check("顶部致死墙：接住飞出边界的玩家", _death_count > 0, "deaths=%d y=%.1f" % [_death_count, player.global_position.y])
	# 等关卡的重生延迟（0.3s）走完
	await _frames(40)
	check("顶部致死墙死亡后回到出生点", absf(player.global_position.x - 140.0) <= 20.0,
		"pos=%.1f,%.1f" % [player.global_position.x, player.global_position.y])
	game_state.player_died.disconnect(_on_any_death)
	level.queue_free()
	await _frames(5)

## 12.5.1：脱离蓝色平面后重力不再自动恢复，保持最后一次锚定方向
func test_no_gravity_recovery() -> void:
	_make_arena()
	_add_plane(Vector2(700, 400), Vector2(300, 20), -PI * 0.5)
	var player: CharacterBody2D = _add_player(Vector2(600, 400))
	player.gravity_strength = 0.0
	await _frames(6)

	await _aim_at_world(player, Vector2(700, 400))
	await _press_wand()
	await _release_wand_button()
	await _frames(16)
	check("无自动恢复：已贴到竖墙", player.gravity_dir.is_equal_approx(Vector2(1, 0)),
		"gravity=%s" % player.gravity_dir)

	player.gravity_strength = 1500.0
	# 沿墙向上走出平面边缘，彻底脱离贴附
	Input.action_press("move_right")
	await _frames(80)
	Input.action_release("move_right")
	await _frames(60)
	check("12.5.1：脱离蓝色平面后重力保持原方向", player.gravity_dir.is_equal_approx(Vector2(1, 0)),
		"gravity=%s pos=%.1f,%.1f" % [player.gravity_dir, player.global_position.x, player.global_position.y])
	check("12.5.1：视觉旋转保持贴附朝向不转回", absf(angle_difference(player.visual.rotation, -PI * 0.5)) < 0.05,
		"rot=%.3f" % player.visual.rotation)
	await _drop_arena()

## 12.5.2：四周边界闭合，玩家从任何方向飞出都会碰到 KillWall
func test_boundaries_closed() -> void:
	_release_all()
	var level: Node2D = LEVEL.instantiate()
	add_child(level)
	await _frames(10)
	var walls := _find_group(level, "kill_wall")
	var rects: Array[Rect2] = []
	for w in walls:
		var half: Vector2 = w.size * 0.5
		rects.append(Rect2(w.global_position - half, w.size))
	check("边界：上下左右四条致死边界齐全", walls.size() >= 4, "count=%d" % walls.size())

	# 每条边都要覆盖整个可活动区域并越过边缘（可活动区域 = 0,0 ~ 2460,900）
	var area_end := Vector2(2460.0, 900.0)
	var below := 960.0  # 关卡下方的探测点（掉落区）
	var covers := { "左": false, "右": false, "上": false, "下": false }
	for r in rects:
		# 左右边界：竖向覆盖活动高度，且横跨该侧边缘
		if r.position.x <= 0.0 and r.end.x >= 0.0 and r.position.y <= 0.0 and r.end.y >= area_end.y:
			covers["左"] = true
		if r.end.x >= area_end.x and r.position.x <= area_end.x and r.position.y <= 0.0 and r.end.y >= area_end.y:
			covers["右"] = true
		# 上下边界：横向覆盖活动宽度，且压到该侧边缘
		if r.position.y <= 0.0 and r.end.y >= 0.0 and r.position.x <= 0.0 and r.end.x >= area_end.x:
			covers["上"] = true
		if r.position.y <= below and r.end.y >= below and r.position.x <= 0.0 and r.end.x >= area_end.x:
			covers["下"] = true
	for key in covers:
		check("边界：%s侧无缝隙" % key, covers[key])

	# 角上是否有两两重叠（左上/右上/左下/右下）
	var corners := [Vector2(0, 0), Vector2(2460, 0), Vector2(0, 900), Vector2(2460, 900)]
	var corner_names := ["左上", "右上", "左下", "右下"]
	for i in corners.size():
		var c: Vector2 = corners[i]
		var hits := 0
		for r in rects:
			if r.has_point(c) or r.grow(1.0).has_point(c):
				hits += 1
		check("边界：%s角被覆盖" % corner_names[i], hits >= 1, "walls=%d" % hits)

	# 内部可通行区域不应有致死墙
	var inner := Rect2(200.0, 200.0, 1900.0, 500.0)
	var inner_hit := 0
	for r in rects:
		if r.intersects(inner):
			inner_hit += 1
	check("边界：内部可通行区域没有致死墙", inner_hit == 0, "intersections=%d" % inner_hit)

	level.queue_free()
	await _frames(5)

# ---------------------------------------------------------------- 10. 试玩路线（非传送）
func test_playthrough_route() -> void:
	_release_all()
	_death_count = 0
	var level: Node2D = LEVEL.instantiate()
	add_child(level)
	await _frames(10)
	var player: CharacterBody2D = get_tree().get_first_node_in_group("player")
	game_state.player_died.connect(_on_any_death)

	# 1) 向右走，在尖刺前起跳越过
	Input.action_press("move_right")
	var jumped := false
	for i in 420:
		await get_tree().physics_frame
		if not jumped and player.global_position.x > 372.0:
			jumped = true
			Input.action_press("jump")
		if jumped and player.global_position.x > 540.0:
			Input.action_release("jump")
		if player.global_position.x > 616.0:
			break
	Input.action_release("move_right")
	await _frames(12)
	check("试玩：助跑起跳越过尖刺且未死亡", _death_count == 0, "deaths=%d x=%.1f" % [_death_count, player.global_position.x])
	check("试玩：到达蓝色平面下方", player.global_position.x > 560.0 and player.global_position.x < 710.0,
		"x=%.1f" % player.global_position.x)

	# 2) W + Q：命中横放平面，切到天花板行走
	await _aim_at_world(player, Vector2(620, 690))
	await _press_wand()
	await _frames(3)
	await _release_wand_button()
	await _frames(18)
	check("试玩：魔杖把重力切到天花板", player.gravity_dir.is_equal_approx(Vector2(0, -1)), "gravity=%s" % player.gravity_dir)

	# 3) 重力翻转后"左"在屏幕上等于向右，走到钥匙
	var keys := []
	for n in level.find_children("*", "Area2D", true, false):
		if n.is_in_group("keys"):
			keys.append(n)
	Input.action_press("move_left")
	await _frames(45)
	Input.action_release("move_left")
	check("试玩：沿天花板拾取到第一把钥匙", game_state.collected_keys >= 1,
		"collected=%d x=%.1f" % [game_state.collected_keys, player.global_position.x])

	# 4) 12.1：重力不会自动恢复，必须再对另一块蓝平面施法。
	#    关卡为此在天花板路线旁放了「返回垫」BluePlaneReturnA。
	check("试玩：脱手后重力仍是向上（未自动恢复）", player.gravity_dir.is_equal_approx(Vector2(0, -1)),
		"gravity=%s" % player.gravity_dir)
	await _aim_at_world(player, Vector2(1000, 773))
	await _press_wand()
	var preview: Node2D = player.get_node("WandPreview")
	check("试玩：能瞄准返回垫", preview.has_valid_landing(),
		"landing=%.1f,%.1f" % [preview.landing_point().x, preview.landing_point().y])
	await _release_wand_button()
	await _frames(24)
	check("试玩：再次施法把重力切回向下", player.gravity_dir.is_equal_approx(Vector2(0, 1)),
		"gravity=%s pos=%.1f,%.1f" % [player.gravity_dir, player.global_position.x, player.global_position.y])

	game_state.player_died.disconnect(_on_any_death)
	level.queue_free()
	await _frames(5)
