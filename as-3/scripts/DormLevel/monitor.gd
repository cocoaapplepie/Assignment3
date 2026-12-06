extends Node2D

@export_group("Rotate Parameter")
@export var min_angle: float = 100.0  
@export var max_angle: float = 155.0
@export var rotate_speed: float = 25.0

@onready var light: Node2D = $LightDetector
var dir: int = 1 # 1 Big Degree，-1 Small Degree

func _ready() -> void:
	light.rotation_degrees = min_angle

func _physics_process(delta: float) -> void:
	light.rotation_degrees += rotate_speed * dir * delta
	
	if dir == 1 and light.rotation_degrees >= max_angle:
		light.rotation_degrees = max_angle
		dir = -1

	elif dir == -1 and light.rotation_degrees <= min_angle:
		light.rotation_degrees = min_angle
		dir = 1
