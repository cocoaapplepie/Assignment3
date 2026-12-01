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

@onready var sprite: Sprite2D = $Sprite2D
@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var current_hp: int = 100
var is_on_ladder: bool = false
var fall_start_y: float = 0.0
var is_falling: bool = false
var respawn_position: Vector2 = Vector2.ZERO
var _is_respawning: bool = false

func _ready() -> void:
	current_hp = max_hp
	respawn_position = global_position # 初始出生点作为默认重生点
	add_to_group("player") # 加入玩家组，方便灯光和守卫识别

func _physics_process(delta: float) -> void:
	if _is_respawning:
		return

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

## 传送方法：供椅子等传送点调用，并自动更新上一次传送点为重生点
func teleport(dest_global_pos: Vector2) -> void:
	if _is_respawning:
		return
	global_position = dest_global_pos
	respawn_position = dest_global_pos
	velocity = Vector2.ZERO
	is_falling = false
	fall_start_y = dest_global_pos.y
	is_on_ladder = false

## 外部也可单独调用此方法设置新的重生点
func set_respawn_point(pos: Vector2) -> void:
	respawn_position = pos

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
	if _is_respawning:
		return
	current_hp -= amount
	# 这里可以添加屏幕震动或角色闪烁红光的特效
	if current_hp <= 0:
		die()

func die() -> void:
	if _is_respawning:
		return
	_is_respawning = true
	velocity = Vector2.ZERO
	is_on_ladder = false
	is_falling = false
	print("玩家死亡，播放消失动画并在最近一次传送点重生：", respawn_position)
	_play_die_and_respawn()

func _play_die_and_respawn() -> void:
	# 禁用碰撞，防止消失动画期间再次被判定受击
	if is_instance_valid(collision_shape):
		collision_shape.set_deferred("disabled", true)

	if is_instance_valid(anim_player) and anim_player.has_animation("die"):
		anim_player.play("die")
		await anim_player.animation_finished
	else:
		await get_tree().create_timer(0.4).timeout

	# 动画播完后瞬移回上一次传送点并恢复状态
	global_position = respawn_position
	velocity = Vector2.ZERO
	current_hp = max_hp
	fall_start_y = global_position.y

	if is_instance_valid(collision_shape):
		collision_shape.set_deferred("disabled", false)
	if is_instance_valid(anim_player) and anim_player.has_animation("idle"):
		anim_player.play("idle")

	_is_respawning = false

func _update_animations() -> void:
	if _is_respawning:
		return

	if velocity.x > 0:
		sprite.flip_h = false
	elif velocity.x < 0:
		sprite.flip_h = true
		
	if is_on_ladder:
		anim_player.play("idle")
	elif not is_on_floor():
		if velocity.y < 0:
			anim_player.play("jump")
		else:
			anim_player.play("fall")
	else:
		if abs(velocity.x) > 10.0:
			anim_player.play("move")
		else:
			anim_player.play("idle")
