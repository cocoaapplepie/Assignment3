extends Area2D

@export_file("*.tscn") var target_scene_path: String = "res://scenes/CorridorScene/Level.tscn"
@export var target_spawn_name: String = "SpawnFromDorm"
@export var fade_overlay: ColorRect

var _triggered: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if fade_overlay:
		fade_overlay.modulate.a = 0.0
		fade_overlay.hide()

func _on_body_entered(body: Node) -> void:
	if _triggered:
		return
	if body.is_in_group("player") or body.name.to_lower().contains("player"):
		_triggered = true
		if fade_overlay:
			fade_overlay.show()
			var tween := create_tween()
			tween.tween_property(fade_overlay, "modulate:a", 1.0, 0.8)
			await tween.finished
		GravityLoadingScreen.load_scene(target_scene_path)
		# 如果项目有全局单例 SceneTransition（见下方），可记录目标出生点
		if Engine.has_singleton("SceneTransition") or get_node_or_null("/root/SceneTransition") != null:
			get_node("/root/SceneTransition").next_spawn_name = target_spawn_name
		call_deferred("_switch_scene")

func _switch_scene() -> void:
	if target_scene_path.is_empty():
		push_warning("Portal: target_scene_path 未设置")
		_triggered = false
		return
	var err := get_tree().change_scene_to_file(target_scene_path)
	if err != OK:
		push_error("Portal: 切换场景失败 -> " + target_scene_path)
		_triggered = false
