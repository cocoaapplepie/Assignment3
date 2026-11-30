extends Node2D

@export_group("Ghost Fire Animation")
## 鬼火循环动画名称
@export var fire_anim_name: StringName = &"default"
## 鬼火轻微上下浮动幅度（像素，设为 0 则纯靠序列帧动画）
@export var float_amplitude: float = 3.0
## 鬼火浮动速度
@export var float_speed: float = 2.5

@onready var fire_anim: AnimatedSprite2D = get_node_or_null("FireAnim") as AnimatedSprite2D

var _base_anim_pos: Vector2 = Vector2.ZERO
var _float_time: float = 0.0

func _ready() -> void:
	if fire_anim == null:
		for child in get_children():
			if child is AnimatedSprite2D:
				fire_anim = child as AnimatedSprite2D
				break

	if is_instance_valid(fire_anim):
		_base_anim_pos = fire_anim.position
		if fire_anim.sprite_frames != null:
			if fire_anim.sprite_frames.has_animation(fire_anim_name):
				fire_anim.play(fire_anim_name)
			else:
				fire_anim.play()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(fire_anim):
		return
	if float_amplitude > 0.0:
		_float_time += delta * float_speed
		fire_anim.position = _base_anim_pos + Vector2(0.0, sin(_float_time) * float_amplitude)
