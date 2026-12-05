extends CanvasLayer

var top_bar: Control
var menu_button: BaseButton
var pause_button: BaseButton
var pause_panel: Control

var continue_btn: BaseButton
var restart_btn: BaseButton
var skip_next_btn: BaseButton
var quit_btn: BaseButton

var _last_in_game: int = -1 # 用于只在状态变化时打印日志

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100 # 保证绘制在关卡内所有 UI 之上

	top_bar = get_node_or_null("TopBar") as Control
	menu_button = get_node_or_null("TopBar/MenuButton") as BaseButton
	pause_button = get_node_or_null("TopBar/PauseButton") as BaseButton
	pause_panel = get_node_or_null("PausePanel") as Control

	continue_btn = get_node_or_null("PausePanel/VBoxContainer/ContinueBtn") as BaseButton
	restart_btn = get_node_or_null("PausePanel/VBoxContainer/RestartBtn") as BaseButton
	skip_next_btn = get_node_or_null("PausePanel/VBoxContainer/SkipNextBtn") as BaseButton
	quit_btn = get_node_or_null("PausePanel/VBoxContainer/QuitBtn") as BaseButton

	_check_nodes()

	if is_instance_valid(pause_panel):
		pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
		pause_panel.visible = false

	if is_instance_valid(menu_button):
		menu_button.pressed.connect(_on_menu_pressed)
	if is_instance_valid(pause_button):
		pause_button.pressed.connect(_on_pause_pressed)

	if is_instance_valid(continue_btn):
		continue_btn.pressed.connect(_on_continue_pressed)
	if is_instance_valid(restart_btn):
		restart_btn.pressed.connect(_on_restart_pressed)
	if is_instance_valid(skip_next_btn):
		skip_next_btn.pressed.connect(_on_skip_next_pressed)
	if is_instance_valid(quit_btn):
		quit_btn.pressed.connect(_on_quit_pressed)

## 检查子节点是否存在，缺失时在输出面板报警告
func _check_nodes() -> void:
	if get_child_count() == 0:
		push_error("HUD 没有任何子节点！自动加载里填的可能是 .gd 脚本，请改成 HUD 的 .tscn 场景。")
		return
	var checks := {
		"TopBar": top_bar,
		"TopBar/MenuButton": menu_button,
		"TopBar/PauseButton": pause_button,
		"PausePanel": pause_panel,
		"PausePanel/VBoxContainer/ContinueBtn": continue_btn,
		"PausePanel/VBoxContainer/RestartBtn": restart_btn,
		"PausePanel/VBoxContainer/SkipNextBtn": skip_next_btn,
		"PausePanel/VBoxContainer/QuitBtn": quit_btn,
	}
	for path in checks:
		if not is_instance_valid(checks[path]):
			push_warning("HUD 找不到节点：%s（检查节点名和层级，或节点类型是否正确）" % path)

func _process(_delta: float) -> void:
	var in_game := _is_in_gameplay()

	# 状态变化时打印一次，便于排查
	var state := 1 if in_game else 0
	if state != _last_in_game:
		_last_in_game = state
		var cur := get_tree().current_scene
		print("[HUD] 当前场景：", cur.scene_file_path if cur else "<null>", "  是否在关卡中：", in_game)

	if is_instance_valid(top_bar):
		top_bar.visible = in_game
	if not in_game and is_instance_valid(pause_panel) and pause_panel.visible:
		_set_paused(false)

func _unhandled_input(event: InputEvent) -> void:
	# 按 Esc 也能暂停/继续
	if event.is_action_pressed("ui_cancel") and _is_in_gameplay():
		_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()

func _is_in_gameplay() -> bool:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("is_in_gameplay"):
		return bool(gm.call("is_in_gameplay"))
	var cur := get_tree().current_scene
	if cur == null:
		return false
	return not cur.scene_file_path.to_lower().contains("main_menu") \
		and not cur.scene_file_path.to_lower().contains("mainmenu")

func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if is_instance_valid(pause_panel):
		pause_panel.visible = paused

func _close_panel_and_unpause() -> void:
	if is_instance_valid(pause_panel):
		pause_panel.visible = false
	get_tree().paused = false

func _call_gm(method: String) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method(method):
		gm.call(method)
	else:
		push_warning("找不到 GameManager 或其方法：%s" % method)

func _on_pause_pressed() -> void:
	if not _is_in_gameplay():
		return
	_set_paused(not get_tree().paused)

func _on_menu_pressed() -> void:
	_close_panel_and_unpause()
	_call_gm("return_to_main_menu")

func _on_continue_pressed() -> void:
	_set_paused(false)

func _on_restart_pressed() -> void:
	_close_panel_and_unpause()
	_call_gm("restart_current_level")

func _on_skip_next_pressed() -> void:
	_close_panel_and_unpause()
	_call_gm("skip_to_next_level")

func _on_quit_pressed() -> void:
	_close_panel_and_unpause()
	_call_gm("quit_game")
