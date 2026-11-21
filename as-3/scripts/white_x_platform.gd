extends StaticBody2D
## 白色格纹「不稳定板」。
##
## 循环：存在 exist_time 秒 → 闪烁 blink_time 秒（预警）→ 消失 gone_time 秒 → 重新出现。
## 消失时禁用碰撞体，玩家可以直接穿过。
## 格纹用 _draw() 程序化绘制，并按节点缩放反向补偿，保证平台放大缩小时
## 格子保持固定世界尺寸、平铺而不拉伸。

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
	var half := size * 0.5
	var sx := maxf(absf(scale.x), 0.001)
	var sy := maxf(absf(scale.y), 0.001)
	# 缩放反向补偿：本地格子尺寸 = 世界格子尺寸 / 缩放
	var cell_w := maxf(cell_world / sx, 2.0)
	var cell_h := maxf(cell_world / sy, 2.0)

	# 白色底（闪烁时整体提亮）
	var base := Color(0.97, 0.97, 1.0).lerp(Color(1.0, 1.0, 1.0), _pulse)
	draw_rect(Rect2(-half, size), base, true)

	# 浅灰格纹
	var grid := Color(0.70, 0.74, 0.83)
	var line_w := maxf(1.3 / sx, 0.4)
	var x := -half.x
	while x <= half.x + 0.001:
		draw_line(Vector2(x, -half.y), Vector2(x, half.y), grid, line_w)
		x += cell_w
	var y := -half.y
	while y <= half.y + 0.001:
		draw_line(Vector2(-half.x, y), Vector2(half.x, y), grid, line_w)
		y += cell_h

	# 叠加 × 标记
	var mark := Color(0.86, 0.34, 0.40)
	var mark_w := maxf(3.0 / sx, 1.0)
	var ex := half.x * 0.82
	var ey := half.y * 0.72
	draw_line(Vector2(-ex, -ey), Vector2(ex, ey), mark, mark_w)
	draw_line(Vector2(-ex, ey), Vector2(ex, -ey), mark, mark_w)

	# 边框
	draw_rect(Rect2(-half, size), Color(0.52, 0.56, 0.68), false, maxf(2.0 / sx, 0.8))
