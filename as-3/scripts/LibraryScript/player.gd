extends CharacterBody2D

@export var walk_speed = 150.0  # 平地走路速度
@export var speed = 300.0       # 骑扫帚飞行速度
@export var move = 200.0        # 上下移动速度
@export var control_guide: Control

# 定义三个状态：走路去拿扫帚 -> 骑上扫帚等空格 -> 正式飞行
enum State { WALK_TO_BROOM, WAIT_FOR_SPACE, FLYING, DYING}
var current_state: State = State.WALK_TO_BROOM

var respawn_position: Vector2
var can_phase: bool = false

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var start_label: Label = $StartLabel

func _ready() -> void:
	respawn_position = global_position
	start_label.hide()
	if control_guide:
		control_guide.hide() # 确保平地走路阶段不显示
	anim_sprite.animation = "walk"
	anim_sprite.stop()
	
func _physics_process(delta: float) -> void:
	match current_state:
		State.DYING:
			# 死亡闪烁期间定在原地，不接收任何操作
			velocity = Vector2.ZERO
			move_and_slide()
		State.WALK_TO_BROOM:
			var x_direction = Input.get_axis("move_left", "move_right")
			velocity.x = walk_speed * x_direction
			velocity.y = 0
			
			if x_direction != 0:
				anim_sprite.flip_h = x_direction < 0 # 往左走时自动翻转朝向
				anim_sprite.play("walk")
			else:
				# 没按方向键时停在站立帧（如果你后续切了专门的 idle 动画，这里改成 anim_sprite.play("idle") 即可）
				anim_sprite.stop()
				anim_sprite.frame = 1
				
			move_and_slide()
			
		State.WAIT_FOR_SPACE:
			# 2. 已骑上扫帚，悬停原地等待玩家按空格
			anim_sprite.play("fly")
			velocity = Vector2.ZERO
			move_and_slide()
			if Input.is_action_just_pressed("ui_accept"):
				current_state = State.FLYING
				start_label.hide()
				get_tree().call_group("resettable", "resume_moving")
				
		State.FLYING:
			# 3. 正式飞行阶段，根据上下方向切换三种姿态
			velocity.x = speed
			var y_direction = Input.get_axis("move_up", "move_down")
			velocity.y = move * y_direction
			
			if y_direction < 0:
				anim_sprite.play("fly_up")
			elif y_direction > 0:
				anim_sprite.play("fly_down")
			else:
				anim_sprite.play("fly")
				
			move_and_slide()
			global_position.y = clamp(global_position.y, 30, 618)

# 碰到悬浮扫帚时由 BroomPickup 调用
func mount_broom() -> void:
	if current_state == State.WALK_TO_BROOM:
		current_state = State.WAIT_FOR_SPACE
		respawn_position = global_position
		anim_sprite.flip_h = false # 防止玩家倒着走撞到扫帚，强制改回朝右飞行
		anim_sprite.play("fly")
		start_label.show()
		if control_guide:
			control_guide.show()
		get_tree().call_group("resettable", "reset_and_pause")

# 穿透药水相关函数（保留原有功能）
func activate_phase() -> void:
	can_phase = true
	modulate.a = 0.5

func deactivate_phase() -> void:
	can_phase = false
	modulate.a = 1.0

# 死亡重生函数
func die() -> void:
	# 防止在闪烁期间重复触发死亡逻辑
	if current_state == State.DYING:
		return
		
	current_state = State.DYING
	velocity = Vector2.ZERO
	
	# 先取消半透明药水效果，确保闪烁效果清晰可见
	deactivate_phase()
	
	# 创建闪烁两下的动画（每次变淡 0.1 秒 + 恢复 0.1 秒，共耗时 0.4 秒）
	var tween = create_tween()
	for i in range(2):
		tween.tween_property(self, "modulate:a", 0.1, 0.1)
		tween.tween_property(self, "modulate:a", 1.0, 0.1)
	
	# 等待闪烁动画完全播放完毕后，再执行传送与重置
	await tween.finished
	
	# 传回存档点并恢复待机状态
	global_position = respawn_position
	current_state = State.WAIT_FOR_SPACE
	anim_sprite.play("fly")
	start_label.show()
	
	# 刷新场景里的穿透药水
	deactivate_phase()
	get_tree().call_group("potions", "reset_potion")
	get_tree().call_group("resettable", "reset_and_pause")
