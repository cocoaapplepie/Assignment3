extends Area2D

@export var speed: float = 120.0       # 上下移动速度（正数先向下，负数先向上）
@export var move_range: float = 80.0   # 上下浮动的最大距离（像素）

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var glow: Sprite2D = $Glow
@onready var magic_SFX: AudioStreamPlayer = $magic

var initial_position: Vector2
var initial_speed: float
var is_active: bool = true

func _ready() -> void:
	# 同时加入两个分组：potions 负责显隐刷新，resettable 负责位置与动作同步
	add_to_group("potions")
	add_to_group("resettable")
	
	initial_position = position
	initial_speed = speed
	
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
		
	# 给光晕加上持续呼吸缩放效果（基于你在编辑器里设好的初始缩放比例）
	if glow:
		var base_scale: Vector2 = glow.scale
		var tween = create_tween().set_loops()
		tween.tween_property(glow, "scale", base_scale * 1.15, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(glow, "scale", base_scale * 0.9, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _physics_process(delta: float) -> void:
	if not is_active:
		return
		
	position.y += speed * delta
	
	# 到达上下幅度边界后反向移动
	if position.y <= initial_position.y - move_range:
		position.y = initial_position.y - move_range
		speed = abs(speed)
	elif position.y >= initial_position.y + move_range:
		position.y = initial_position.y + move_range
		speed = -abs(speed)

func _on_body_entered(body: Node2D) -> void:
	if body.has_method("activate_phase"):
		magic_SFX.play()
		body.activate_phase()
		# hide() 会连同子节点 Glow 一起隐藏
		hide()
		collision.set_deferred("disabled", true)

# 由 potions 分组调用：恢复显示与碰撞
func reset_potion() -> void:
	show()
	collision.set_deferred("disabled", false)

# 由 resettable 分组调用：回到初始位置并等待按空格起飞
func reset_and_pause() -> void:
	position = initial_position
	speed = initial_speed
	is_active = false

# 由 resettable 分组调用：按下空格后同步开始移动
func resume_moving() -> void:
	is_active = true
