extends Node2D

@export_group("旋转扫描参数")
@export var min_angle: float = 100.0   # 扫射最左侧角度（度，90度为正下方，180度为正左方）
@export var max_angle: float = 155.0   # 扫射最右侧角度（度）
@export var rotate_speed: float = 25.0 # 旋转速度（度/秒）

@onready var light: Node2D = $LightDetector
var dir: int = 1 # 1 表示角度增大，-1 表示角度减小

func _ready() -> void:
	# 初始对齐到起始角度
	light.rotation_degrees = min_angle

func _physics_process(delta: float) -> void:
	# 每一帧平稳旋转灯光
	light.rotation_degrees += rotate_speed * dir * delta
	
	# 到达最大角度后反向旋转
	if dir == 1 and light.rotation_degrees >= max_angle:
		light.rotation_degrees = max_angle
		dir = -1
	# 到达最小角度后正向旋转
	elif dir == -1 and light.rotation_degrees <= min_angle:
		light.rotation_degrees = min_angle
		dir = 1
