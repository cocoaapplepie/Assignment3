extends Area2D

# 旋转速度（弧度/秒）。在 Godot 2D 中，正数为顺时针，负数为逆时针
@export var rotation_speed: float = 1.0


func _physics_process(delta: float) -> void:
	# 匀速顺时针旋转
	rotation += rotation_speed * delta

func _on_body_entered(body: Node2D) -> void:
	if body.has_method("die"):
		body.die()
