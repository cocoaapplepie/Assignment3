extends AnimatableBody2D

@export_group("Move Parameter")
@export var move_offset: Vector2 = Vector2(150.0, 0.0) # （+Right向右，-Left）
@export var move_speed: float = 100.0                  
@export var wait_time: float = 2.0                   

var start_pos: Vector2
var target_pos: Vector2
var moving_to_target: bool = true
var wait_timer: float = 0.0

func _ready() -> void:
	start_pos = position
	target_pos = start_pos + move_offset

func _physics_process(delta: float) -> void:
	if wait_timer > 0.0:
		wait_timer -= delta
		return

	var dest = target_pos if moving_to_target else start_pos
	position = position.move_toward(dest, move_speed * delta)

	if position.is_equal_approx(dest):
		moving_to_target = not moving_to_target
		wait_timer = wait_time
