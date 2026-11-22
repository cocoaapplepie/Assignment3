extends Node2D

@export_group("巡逻移动参数")
@export var patrol_distance: float = 400.0    # 巡逻移动距离（像素）
@export var move_speed: float = 70.0         # 巡逻移动速度
@export var start_facing_right: bool = true   # 初始是否面朝右边

@export_group("手电筒摇摆与转向参数")
@export var swing_angle: float = 0.0         # 行走时上下摆动幅度（度）
@export var swing_speed: float = 1.5          # 行走时摇摆速度
@export var turn_rotate_speed: float = 30.0  # 转身时灯光举过头顶的旋转速度（度/秒）
@export var pause_while_turning: bool = true  # 转身举灯时是否原地停顿一下（更有巡逻感）

@onready var sprite: Sprite2D = $Sprite2D
@onready var light: Node2D = $LightDetector

var start_x: float
var direction: int = 1
var swing_time: float = 0.0

var current_base_angle: float = 0.0 # 当前基准角度（0为右，-90为上，-180为左）
var target_base_angle: float = 0.0  # 目标基准角度

func _ready() -> void:
	start_x = position.x
	if not start_facing_right:
		direction = -1
		sprite.flip_h = true
		current_base_angle = -180.0
		target_base_angle = -180.0
		light.position.x = -abs(light.position.x)

func _physics_process(delta: float) -> void:
	# 判断是否正在执行“举过头顶”的转向动作
	var is_turning = not is_equal_approx(current_base_angle, target_base_angle)

	# 1. 水平巡逻移动（如果开启了转身停顿，转灯期间暂不迈步）
	if not (pause_while_turning and is_turning):
		position.x += move_speed * direction * delta
		
		# 到达右边界，准备向左转
		if direction == 1 and position.x >= start_x + patrol_distance:
			direction = -1
			sprite.flip_h = true
			target_base_angle = -180.0 # 目标设为-180度，确保往上经过-90度转过去
			light.position.x = -abs(light.position.x) # 手电筒握持点切换到左手
			
		# 到达左边界，准备向右转
		elif direction == -1 and position.x <= start_x:
			direction = 1
			sprite.flip_h = false
			target_base_angle = 0.0    # 目标设回0度，同样往上经过-90度转回来
			light.position.x = abs(light.position.x)  # 手电筒握持点切换回右手

	# 2. 平滑更新基准角度（实现向上经过头顶的旋转过渡）
	current_base_angle = move_toward(current_base_angle, target_base_angle, turn_rotate_speed * delta)

	# 3. 叠加行走时的上下微幅摆动（转身过程中自动减弱摆动，让过头顶的动作更干脆）
	swing_time += delta * swing_speed
	var active_swing = 0.0 if is_turning else sin(swing_time) * swing_angle
	
	light.rotation_degrees = current_base_angle + active_swing
