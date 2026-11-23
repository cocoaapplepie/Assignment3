extends CharacterBody2D

@export var speed = 300.0
@export var move = 200.0

var respawn_position: Vector2
# 1. 新增：控制游戏是否开始的开关
var has_started: bool = false 

# 获取刚才创建的文字节点
@onready var start_label = $StartLabel 

func _ready() -> void:
	respawn_position = global_position
	# 确保开局时文字是显示的
	start_label.show() 

func _physics_process(delta: float) -> void:
	# 2. 如果还没有开始，仅监听空格键
	if not has_started:
		if Input.is_action_just_pressed("ui_accept"): # Godot 默认空格/回车键
			has_started = true
			start_label.hide() # 隐藏文字
		else:
			# 没按空格时，确保玩家停在原地不动
			velocity = Vector2.ZERO 
			move_and_slide()
		return # 直接退出函数，不执行下方的移动逻辑

	# 3. 按下空格后，才会执行原本的移动逻辑
	velocity.x = speed
	var y_direction = Input.get_axis("move_up", "move_down")
	velocity.y = move * y_direction
	move_and_slide()
	global_position.y = clamp(global_position.y, 30, 618)

# 4. 更新死亡函数，重置开始状态
func die() -> void:
	global_position = respawn_position
	velocity = Vector2.ZERO
	
	# 重置状态，要求再次按空格才能移动
	has_started = false 
	start_label.show()
