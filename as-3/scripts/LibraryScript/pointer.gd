extends Area2D

@export var rotation_speed: float = 1.0

var initial_rotation: float
var is_active: bool = true

func _ready() -> void:
	add_to_group("resettable")
	initial_rotation = rotation

func _physics_process(delta: float) -> void:
	if not is_active:
		return
	rotation += rotation_speed * delta

func reset_and_pause() -> void:
	rotation = initial_rotation
	is_active = false

func resume_moving() -> void:
	is_active = true

func _on_body_entered(body: Node2D) -> void:
	if body.has_method("die"):
		body.die()
