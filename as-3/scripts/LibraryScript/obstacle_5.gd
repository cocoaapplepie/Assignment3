extends Area2D

@export var max_angle_degrees: float = 12.0 
@export var swing_speed: float = 2.0
@export var time_offset: float = 0.0

var time_passed: float = 0.0

func _ready() -> void:
	time_passed = time_offset

func _physics_process(delta: float) -> void:
	time_passed += delta
	
	rotation_degrees = sin(time_passed * swing_speed) * max_angle_degrees

func _on_body_entered(body: Node2D) -> void:
	if body.has_method("die"):
		body.die()
