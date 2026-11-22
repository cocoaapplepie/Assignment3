extends CharacterBody2D

@export_group("Move Parameters")
@export var speed: float = 300.0
@export var climb_speed: float = 180.0
@export var gravity: float = 980.0 # 建议配合 delta 使用，手感更稳定
@export var max_fall_speed: float = 1000.0
@export var jump_force: float = 420.0

@export_group("Drop and Life")
@export var max_hp: int = 100
@export var one_floor_height: float = 100.0  # 跨1层楼的像素高度阈值（根据你的地图调整）
@export var two_floor_height: float = 200.0  # 跨2层楼的像素高度阈值

var current_hp: int = 100
var is_on_ladder: bool = false
var fall_start_y: float = 0.0
var is_falling: bool = false

func _ready() -> void:
	current_hp = max_hp
	add_to_group("player") # 加入玩家组，方便灯光和守卫识别

func _physics_process(delta: float) -> void:
	# 1. 梯子攀爬逻辑（魔法藤蔓/悬浮阶梯）
	if is_on_ladder:
		var y_dir = Input.get_axis("move_up", "move_down")
		var x_dir = Input.get_axis("move_left", "move_right")
		velocity.y = y_dir * climb_speed
		velocity.x = x_dir * (speed * 0.6) # 梯子上横向移动稍慢
		is_falling = false # 在梯子上重置跌落状态
		
		# 在梯子上按跳跃键脱离
		if Input.is_action_just_pressed("jump"):
			is_on_ladder = false
			velocity.y = -jump_force * 0.8
	else:
		# 2. 正常重力与跌落高度记录
		if not is_on_floor():
			if not is_falling:
				is_falling = true
				fall_start_y = global_position.y # 记录开始下落的高度
			
			velocity.y = min(velocity.y + gravity * delta, max_fall_speed)
		else:
			# 刚接触地面的瞬间，结算跌落伤害
			if is_falling:
				_check_fall_damage()
				is_falling = false
			
			if Input.is_action_just_pressed("jump"):
				velocity.y = -jump_force

		# 3. 左右移动
		var x_direction = Input.get_axis("move_left", "move_right")
		velocity.x = speed * x_direction

	# 4. 动画与朝向控制
	_update_animations()
	move_and_slide()

# 结算跨层跌落伤害
func _check_fall_damage() -> void:
	var fall_distance = global_position.y - fall_start_y
	if fall_distance >= two_floor_height:
		print("跨2层跌落，魔法护盾破碎，直接死亡！")
		die()
	elif fall_distance >= one_floor_height:
		print("跨1层跌落，扣除一半生命值！")
		take_damage(max_hp / 2)

func take_damage(amount: int) -> void:
	current_hp -= amount
	# 这里可以添加屏幕震动或角色闪烁红光的特效
	if current_hp <= 0:
		die()

func die() -> void:
	print("玩家被抓获或死亡，重新开始关卡")
	# 延迟一小会儿重载当前场景，或者传送回入口存档点
	get_tree().call_deferred("reload_current_scene")

func _update_animations() -> void:
	if velocity.x > 0:
		$Sprite2D.flip_h = false
	elif velocity.x < 0:
		$Sprite2D.flip_h = true
		
	if is_on_ladder:
		# 如果你有攀爬动画就播放 climb
		$AnimationPlayer.play("idle")
	elif not is_on_floor():
		if velocity.y < 0:
			$AnimationPlayer.play("jump")
		else:
			$AnimationPlayer.play("fall")
	else:
		if abs(velocity.x) > 10.0:
			$AnimationPlayer.play("move")
		else:
			$AnimationPlayer.play("idle")
