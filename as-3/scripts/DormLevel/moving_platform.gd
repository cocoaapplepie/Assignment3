extends AnimatableBody2D

@export_group("移动参数")
@export var move_offset: Vector2 = Vector2(150.0, 0.0) # 移动偏移量（正数向右，负数向左）
@export var move_speed: float = 100.0                  # 移动速度（像素/秒）
@export var wait_time: float = 2.0                     # 到达两端后的停顿时间（秒）

var start_pos: Vector2
var target_pos: Vector2
var moving_to_target: bool = true
var wait_timer: float = 0.0

func _ready() -> void:
	start_pos = position
	target_pos = start_pos + move_offset

func _physics_process(delta: float) -> void:
	# 到达端点后的短暂缓冲停顿，方便玩家跳跃落脚
	if wait_timer > 0.0:
		wait_timer -= delta
		return

	var dest = target_pos if moving_to_target else start_pos
	position = position.move_toward(dest, move_speed * delta)

	# 到达终点或起点后切换方向并触发停顿
	if position.is_equal_approx(dest):
		moving_to_target = not moving_to_target
		wait_timer = wait_time
