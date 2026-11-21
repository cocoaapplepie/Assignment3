extends SceneTree
## 一次性项目配置脚本：写入输入映射、自动加载、主场景与窗口设置。
## 用法：godot --headless --path <project> --script res://tools/setup_project.gd

func _initialize() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("jump", [KEY_SPACE])
	_add_action("interact", [KEY_E])
	_add_mouse_action("use_wand", MOUSE_BUTTON_LEFT)
	# 已移除：键盘瞄准（由鼠标瞄准取代）
	for stale in ["aim_up", "aim_down"]:
		ProjectSettings.set_setting("input/" + stale, null)

	ProjectSettings.set_setting("application/run/main_scene", "res://scenes/Level.tscn")
	ProjectSettings.set_setting("autoload/GameState", "*res://scripts/game_state.gd")
	ProjectSettings.set_setting("display/window/size/viewport_width", 1152)
	ProjectSettings.set_setting("display/window/size/viewport_height", 648)
	ProjectSettings.set_setting("display/window/stretch/mode", "canvas_items")
	ProjectSettings.set_setting("display/window/stretch/aspect", "expand")
	ProjectSettings.set_setting("rendering/2d/snap/snap_2d_transforms_to_pixel", false)
	ProjectSettings.set_setting("rendering/environment/defaults/default_clear_color", Color(0.05, 0.06, 0.11))

	var err := ProjectSettings.save()
	print("SETUP_SAVE_ERROR=", err)
	print("SETUP_ACTIONS=", InputMap.get_actions().size())
	quit()

func _add_mouse_action(action: String, button: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ProjectSettings.set_setting("input/" + action, {"deadzone": 0.5, "events": [ev]})

func _add_action(action: String, keys: Array) -> void:
	var events: Array = []
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		events.append(ev)
	ProjectSettings.set_setting("input/" + action, {"deadzone": 0.5, "events": events})
