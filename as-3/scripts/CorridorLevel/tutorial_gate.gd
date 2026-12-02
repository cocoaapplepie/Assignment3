extends Node2D
signal tutorial_completed

@export var gate_path: NodePath = ^"Gate"
@export var finish_zone_path: NodePath = ^"FinishZone"
@export var open_offset := Vector2(0, -140)
@export var open_duration := 0.35

@onready var gate: StaticBody2D = get_node_or_null(gate_path) as StaticBody2D
@onready var finish_zone: Area2D = get_node_or_null(finish_zone_path) as Area2D

var gate_shape: CollisionShape2D = null
var _player: Node = null
var _has_shifted := false
var _player_in_finish := false
var _opened := false

func _ready() -> void:
	add_to_group("tutorial_gate")
	if gate != null:
		gate_shape = gate.get_node_or_null("CollisionShape2D") as CollisionShape2D

	if finish_zone != null:
		finish_zone.body_entered.connect(_on_finish_body_entered)
		finish_zone.body_exited.connect(_on_finish_body_exited)
	else:
		push_warning("TutorialGate: 找不到 FinishZone")

	_bind_player.call_deferred()

func _bind_player() -> void:
	_player = get_tree().get_first_node_in_group("player")

	if _player == null:
		await get_tree().process_frame
		_player = get_tree().get_first_node_in_group("player")

	if _player != null and _player.has_signal("gravity_changed"):
		if not _player.is_connected("gravity_changed", _on_gravity_changed):
			_player.connect("gravity_changed", _on_gravity_changed)

func _on_gravity_changed(new_dir: Vector2) -> void:
	if _opened:
		return

	# 只有非默认向下重力才算成功改变重力
	if not new_dir.is_equal_approx(Vector2.DOWN):
		_has_shifted = true
		_try_open()

func _on_finish_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_in_finish = true
		_try_open()

func _on_finish_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_in_finish = false

func _try_open() -> void:
	if _opened:
		return

	if _has_shifted and _player_in_finish:
		_open_gate()

func _open_gate() -> void:
	_opened = true
	tutorial_completed.emit()

	if gate_shape != null:
		gate_shape.set_deferred("disabled", true)

	if gate != null:
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(gate, "position", gate.position + open_offset, open_duration)
		tween.tween_callback(func() -> void:
			if is_instance_valid(gate):
				gate.visible = false
)
