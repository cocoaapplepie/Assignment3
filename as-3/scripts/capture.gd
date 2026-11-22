extends Node
## 截图脚本：以窗口模式运行真实关卡，在若干机制状态下抓图后退出。
## 用法：godot --path <project> res://tools/capture.tscn
##
## 取景方式：本环境里 Viewport.warp_mouse 不可靠，因此不动系统光标，
## 而是「控制相机 → 决定光标的世界坐标」再摆放玩家，使
## 「玩家 → 光标」方向正好穿过想命中的目标点。
## 瞄准方向、射线、落点、吸附全部走游戏真实逻辑。
@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")

const LEVEL := preload("res://scenes/Level.tscn")

var _level: Node2D
var _player: CharacterBody2D
var _camera: Camera2D
var _dir := "res://_captures"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_level = LEVEL.instantiate()
	add_child(_level)
	await _frames(20)
	_player = get_tree().get_first_node_in_group("player")
	_camera = _level.get_node_or_null("Camera2D")
	# 相机改为脚本控制，并放开限位以便摆放取景
	_level.set_process(false)
	if _camera != null:
		_camera.limit_left = -100000
		_camera.limit_top = -100000
		_camera.limit_right = 100000
		_camera.limit_bottom = 100000

	# 1) 全景
	if _camera != null:
		_camera.global_position = Vector2(1230, 450)
		_camera.zoom = Vector2(0.48, 0.48)
	await _frames(4)
	await _shot("01_level_overview.png")

	if _camera != null:
		_camera.zoom = Vector2(1.0, 1.0)

	# 2) 横放平面：按住左键瞄准（AIMING）
	_player.gravity_strength = 0.0
	var preview: Node2D = _player.get_node("WandPreview")
	await _lmb(false)
	await _stage_aim(Vector2(620, 800), Vector2(620, 700), 260.0)
	await _lmb(true)
	await _idle(3)
	print("CAP ceiling aiming=", _player.is_aiming(), " valid=", preview.has_valid_landing(),
		" landing=", preview.landing_point(), " visible=", preview.visible)
	await _shot("02a_wand_aiming.png")

	# 松开 → 吸附到天花板
	await _lmb(false)
	_player.gravity_strength = 1500.0
	await _frames(22)
	Input.action_press("move_right")
	await _frames(10)
	Input.action_release("move_right")
	await _frames(3)
	print("CAP ceiling gravity=", _player.gravity_dir, " pos=", _player.global_position)
	await _shot("02_ceiling_walk_horizontal_plane.png")

	# 3) 竖放平面：按住 → 松开 → 沿墙行走
	_player.gravity_strength = 0.0
	await _lmb(false)
	await _stage_aim(Vector2(1020, 620), Vector2(1140, 620), 220.0)
	await _lmb(true)
	await _idle(3)
	print("CAP wall aiming=", _player.is_aiming(), " valid=", preview.has_valid_landing(), " landing=", preview.landing_point())
	await _lmb(false)
	_player.gravity_strength = 1500.0
	await _frames(22)
	Input.action_press("move_right")
	await _frames(12)
	Input.action_release("move_right")
	await _frames(3)
	print("CAP wall gravity=", _player.gravity_dir, " pos=", _player.global_position)
	await _shot("03_wall_walk_vertical_plane.png")

	# 3b) 顶部致死边界（红符文石梁，横跨整个关卡）
	if _camera != null:
		_camera.global_position = Vector2(620, 190)
	await _frames(6)
	await _shot("10_top_kill_wall.png")

	# 4) 白色格纹平台
	_player.gravity_strength = 1500.0
	await _place_player(Vector2(1652, 600))
	await _frames(30)
	await _shot("04_checker_platforms.png")

	# 5) 画框对话
	await _place_player(Vector2(300, 760))
	await _frames(12)
	await _send_interact()
	await _frames(6)
	await _shot("05_painting_dialog.png")
	print("CAP dialog_open=", game_state.dialog_open)
	game_state.close_dialog()
	await _frames(6)

	# 6) 按住左键瞄准：命中蓝色平面（青蓝虚线 + 落点标记）
	_player.gravity_strength = 0.0
	await _lmb(false)
	await _stage_aim(Vector2(620, 800), Vector2(620, 700), 240.0)
	await _lmb(true)
	await _idle(3)
	print("CAP preview_valid=", preview.has_valid_landing(), " landing=", preview.landing_point(),
		" visible=", preview.visible, " aiming=", _player.is_aiming())
	await _shot("07_wand_preview_valid.png")

	# 7) 保持瞄准，把方向改成打到地面（非蓝色平面）→ 灰色、无落点标记
	await _lmb(false)
	await _stage_aim(Vector2(620, 790), Vector2(1000, 830), 300.0)
	await _lmb(true)
	await _idle(3)
	print("CAP preview_invalid=", not preview.has_valid_landing(), " visible=", preview.visible, " hit=", preview.hit_point())
	await _shot("08_wand_preview_invalid.png")

	# 8) 松开左键：吸附到松开前最后一帧虚线指示的落点 + 切换重力
	await _lmb(false)
	await _stage_aim(Vector2(620, 800), Vector2(620, 700), 240.0)
	await _lmb(true)
	await _idle(3)
	var predicted: Vector2 = preview.landing_point()
	var had_landing: bool = preview.has_valid_landing()
	print("CAP shot9 aiming=", _player.is_aiming(), " visible=", preview.visible, " mouse=", _player.get_global_mouse_position(),
		" player=", _player.global_position, " dir=", _player.aim_direction())
	await _lmb(false)
	print("CAP released had_landing=", had_landing, " preview_visible=", preview.visible)
	await _frames(24)
	_player.gravity_strength = 1500.0
	print("CAP landed_at=", _player.global_position, " predicted=", predicted, " gravity=", _player.gravity_dir)
	await _shot("09_wand_attach_result.png")

	# 9) 巡逻小怪预览（不放进关卡，只在截图里临时实例化）
	var enemy: CharacterBody2D = preload("res://scenes/EnemyPatrol.tscn").instantiate()
	_level.add_child(enemy)
	enemy.global_position = Vector2(1250, 640)
	await _place_player(Vector2(1450, 760))
	await _frames(40)
	await _shot("06_enemy_patrol.png")
	print("CAP enemy pos=", enemy.global_position, " dir=", enemy.direction)
	print("CAP DONE")
	get_tree().quit(0)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _idle(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _send_interact() -> void:
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)

## 截图用：直接驱动 use_wand 动作状态。
## （真实 InputEventMouseButton 的注入在窗口模式下会被系统事件批处理合并，
##   测试脚本走的是真实事件通道；截图只需要稳定复现画面，这里用动作级输入。）
func _lmb(pressed: bool) -> void:
	if pressed:
		Input.action_press("use_wand")
	else:
		Input.action_release("use_wand")
	await _idle(3)
	if pressed and not _player.is_aiming():
		Input.action_release("use_wand")
		await _idle(2)
		Input.action_press("use_wand")
		await _idle(3)
		print("CAP lmb retry aiming=", _player.is_aiming())

## 相机跟随玩家（不改变光标世界坐标之外的取景）
func _place_player(world: Vector2) -> void:
	_player.teleport(world)
	if _camera != null:
		_camera.global_position = world
	await _frames(8)

## 通过摆相机把「光标世界坐标」放到 want_mouse，再把玩家放到 player_pos，
## 于是「玩家 → 光标」正好指向 target（等价于玩家把鼠标移到 target 方向）。
func _stage_aim(player_pos: Vector2, target: Vector2, mouse_distance: float) -> void:
	_player.teleport(player_pos)
	var dir: Vector2 = (target - player_pos).normalized()
	var want_mouse: Vector2 = player_pos + dir * mouse_distance
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var mouse_screen: Vector2 = get_viewport().get_mouse_position()
	if _camera != null:
		# zoom=1 时：world = screen - vp/2 + cam  →  cam = world - screen + vp/2
		_camera.global_position = want_mouse - mouse_screen + vp_size * 0.5
	await _frames(4)
	# 相机生效可能有一帧延迟：闭环修正 3 次
	for i in 3:
		if _camera == null:
			break
		var got: Vector2 = _player.get_global_mouse_position()
		var err: Vector2 = want_mouse - got
		if err.length() < 0.5:
			break
		_camera.global_position += err
		await _frames(3)
	await _frames(2)
	var aim: Vector2 = (_player.get_global_mouse_position() - _player.global_position).normalized()
	var want: Vector2 = (target - _player.global_position).normalized()
	print("CAP stage player=", _player.global_position, " target=", target, " angle_err_deg=",
		snappedf(rad_to_deg(aim.angle_to(want)), 0.01))

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _dir + "/" + name
	var err := img.save_png(path)
	print("CAP ", name, " save=", err, " size=", img.get_width(), "x", img.get_height())
