extends StaticBody2D
## 白色格纹「不稳定板」。
##
## 循环：存在 exist_time 秒 → 闪烁 blink_time 秒（预警）→ 消失 gone_time 秒 → 重新出现。
## 消失时禁用碰撞体，玩家可以直接穿过。
## 格纹用 _draw() 程序化绘制，并按节点缩放反向补偿，保证平台放大缩小时
## 格子保持固定世界尺寸、平铺而不拉伸。
@onready var sprite: Sprite2D = get_node_or_null("Sprite")
@export var size := Vector2(96.0, 16.0):
	set(value):
		size = value
		_refresh_shape()
@export var exist_time := 1.0
@export var blink_time := 0.2
@export var gone_time := 1.0
## 起始相位偏移：让多块板子错开节奏（0 = 与关卡同时开始）
@export var start_offset := 0.0
## 一个格子的世界尺寸（像素）
@export var cell_world := 16.0

enum Phase { EXISTING, BLINKING, GONE }

var _phase: int = Phase.EXISTING
var _time := 0.0
var _pulse := 0.0

@onready var _shape: CollisionShape2D = get_node_or_null("CollisionShape2D")

func _ready() -> void:
	add_to_group("white_x_platform")
	_refresh_shape()
	_time = fmod(maxf(start_offset, 0.0), cycle_length())
	_set_solid(true)
	queue_redraw()

func cycle_length() -> float:
	return maxf(exist_time, 0.01) + maxf(blink_time, 0.0) + maxf(gone_time, 0.01)

func _refresh_shape() -> void:
	var shape_node := _shape if is_instance_valid(_shape) else get_node_or_null("CollisionShape2D")
	if shape_node == null:
		return
	var rect := RectangleShape2D.new()
	rect.size = size
	shape_node.shape = rect
	queue_redraw()
	
	if is_instance_valid(sprite) and sprite.texture != null:
		var ts := sprite.texture.get_size()
		sprite.scale = Vector2(size.x / ts.x, size.y / ts.y)

func _process(delta: float) -> void:
	_time += delta
	var cycle := cycle_length()
	var local := fmod(_time, cycle)
	var phase := Phase.EXISTING
	if local < exist_time:
		phase = Phase.EXISTING
	elif local < exist_time + blink_time:
		phase = Phase.BLINKING
	else:
		phase = Phase.GONE

	if phase != _phase:
		_phase = phase
		_set_solid(phase != Phase.GONE)

	if phase == Phase.BLINKING:
		# 整块板子做亮度/透明度脉冲（不只闪 ×）
		_pulse = absf(sin(local * 42.0))
		modulate.a = 0.40 + 0.55 * _pulse
		queue_redraw()
	elif phase == Phase.EXISTING:
		_pulse = 0.0
		modulate.a = 1.0
	else:
		modulate.a = 0.0

func _set_solid(solid: bool) -> void:
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		return
	shape_node.set_deferred("disabled", not solid)

func _draw() -> void:
	pass
