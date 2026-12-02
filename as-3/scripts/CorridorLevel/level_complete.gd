extends Control

@export_file("*.tscn") var level1_scene: String = ""
@export_file("*.tscn") var level2_scene: String = ""
@export_file("*.tscn") var level3_scene: String = ""

@onready var btn1: Button = get_node_or_null("CenterContainer/VBoxContainer/BtnLevel1")
@onready var btn2: Button = get_node_or_null("CenterContainer/VBoxContainer/BtnLevel2")
@onready var btn3: Button = get_node_or_null("CenterContainer/VBoxContainer/BtnLevel3")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if btn1 != null:
		btn1.pressed.connect(func() -> void: _goto(level1_scene))
	if btn2 != null:
		btn2.pressed.connect(func() -> void: _goto(level2_scene))
	if btn3 != null:
		btn3.pressed.connect(func() -> void: _goto(level3_scene))

func _goto(path: String) -> void:
	if path.is_empty():
		push_warning("LevelComplete: 关卡场景路径未填写")
		return

	get_tree().paused = false

	# 先把自己所在的容器从 root 下移除，避免切场景后仍盖在上面
	var parent := get_parent()
	if parent is CanvasLayer:
		parent.queue_free()
	else:
		queue_free()

	get_tree().change_scene_to_file(path)
