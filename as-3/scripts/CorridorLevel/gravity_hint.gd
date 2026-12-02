extends Area2D

@export var label_path: NodePath = ^"../GravityShiftLabel"
@export var fade_duration := 0.15

@onready var label: Label = get_node_or_null(label_path) as Label
var _tween: Tween

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if label == null:
		push_warning("GravityHint: 找不到 Label，检查 label_path")
		return

	label.visible = false
	label.modulate.a = 0.0

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_fade_to(1.0, true)

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_fade_to(0.0, false)

func _fade_to(alpha: float, show_it: bool) -> void:
	if label == null:
		return

	if _tween != null and _tween.is_valid():
		_tween.kill()

	_tween = create_tween()

	if show_it:
		label.visible = true

	_tween.tween_property(label, "modulate:a", alpha, fade_duration)

	if not show_it:
		_tween.tween_callback(func() -> void:
			if label != null:
				label.visible = false
)
