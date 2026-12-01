extends Area2D

@export var speed = 200
@export var top_limit = 60
@export var bottom_limit = 588

var initial_position: Vector2
var initial_speed: float
var is_active: bool = true

func _ready() -> void:
	add_to_group("resettable")
	initial_position = position
	initial_speed = speed

func _physics_process(delta: float) -> void:
	if not is_active:
		return
		
	position.y += speed * delta
	
	if position.y <= top_limit:
		position.y = top_limit
		speed = abs(speed)
	elif position.y >= bottom_limit:
		position.y = bottom_limit
		speed = -abs(speed)

func reset_and_pause() -> void:
	position = initial_position
	speed = initial_speed
	is_active = false

func resume_moving() -> void:
	is_active = true

func _on_body_entered(body: Node2D) -> void:
	if body.name == "Player":
		body.die()
