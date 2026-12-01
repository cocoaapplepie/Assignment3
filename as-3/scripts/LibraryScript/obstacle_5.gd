extends Area2D

@export var max_angle_degrees: float = 12.0  # 左右最大摆动角度（8~15度为小幅度自然晃动）
@export var swing_speed: float = 2.0         # 晃动快慢
@export var time_offset: float = 0.0         # 初始相位偏移

var time_passed: float = 0.0

func _ready() -> void:
	time_passed = time_offset

func _physics_process(delta: float) -> void:
	time_passed += delta
	# 使用 sin 函数模拟自然钟摆（越靠近最高点速度越慢，经过最低点时最快）
	rotation_degrees = sin(time_passed * swing_speed) * max_angle_degrees

func _on_body_entered(body: Node2D) -> void:
	if body.has_method("die"):
		body.die()
