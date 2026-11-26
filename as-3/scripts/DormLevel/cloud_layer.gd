extends AnimatableBody2D

signal light_hide_factor_changed(factor: float)

@export_group("Four-Cloud Drift")
## 左右往返的单侧最大距离（像素）
@export var move_distance: float = 140.0
## 左右移动速度
@export var move_speed: float = 60.0
## 轻微上下浮动幅度（像素）
@export var bob_amplitude: float = 3.0
@export var bob_speed: float = 1.5

@export_group("Light Hide Zone (Relative X Offset)")
## 开始渐隐的 X 偏移下限（相对初始位置）
@export var hide_zone_min_x: float = -200.0
## 渐隐区间的 X 偏移上限（相对初始位置）
@export var hide_zone_max_x: float = -40.0
## 到达区间中点时，hide_factor 达到多少视为“完全隐藏”（1.0 = 正中点完全隐藏）
@export_range(0.5, 1.0, 0.05) var full_hide_at_center_factor: float = 1.0

var _start_pos: Vector2
var _time: float = 0.0
var _light_hide_factor: float = 0.0

func _ready() -> void:
	_start_pos = global_position
	sync_to_physics = true

func _physics_process(delta: float) -> void:
	if move_distance <= 0.0 or move_speed <= 0.0:
		_set_hide_factor(0.0)
		return

	var angular_speed: float = move_speed / maxf(move_distance, 1.0)
	_time += delta * angular_speed

	var offset_x: float = sin(_time) * move_distance
	var offset_y: float = sin(_time * bob_speed) * bob_amplitude
	global_position = _start_pos + Vector2(offset_x, offset_y)

	_set_hide_factor(_compute_hide_factor(offset_x))

func _compute_hide_factor(current_x: float) -> float:
	var min_x: float = minf(hide_zone_min_x, hide_zone_max_x)
	var max_x: float = maxf(hide_zone_min_x, hide_zone_max_x)
	if current_x < min_x or current_x > max_x:
		return 0.0

	var half_span: float = (max_x - min_x) * 0.5
	if half_span <= 0.001:
		return 1.0

	var center_x: float = (min_x + max_x) * 0.5
	# 区间边缘为 0.0，区间正中间为 1.0
	var proximity: float = clampf(1.0 - absf(current_x - center_x) / half_span, 0.0, 1.0)
	# 用平滑曲线让进入区间时更自然
	var smooth_proximity: float = smoothstep(0.0, 1.0, proximity)
	return clampf(smooth_proximity / maxf(full_hide_at_center_factor, 0.05), 0.0, 1.0)

func get_light_hide_factor() -> float:
	return _light_hide_factor

func _set_hide_factor(value: float) -> void:
	if is_equal_approx(_light_hide_factor, value):
		return
	_light_hide_factor = value
	light_hide_factor_changed.emit(_light_hide_factor)
