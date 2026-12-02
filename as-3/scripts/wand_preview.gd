extends Node2D

@export var dash_width := 4.0
@export var dash_length := 9.0
@export var aim_color := Color(0.38, 0.92, 1.0, 0.98)
@export var invalid_color := Color(0.66, 0.69, 0.76, 0.55)
@export var fail_color := Color(1.0, 0.32, 0.32, 0.98)
@export var landing_color := Color(1.0, 0.93, 0.45)
@export var marker_radius := 9.0
@export var glow_alpha := 0.16

@export_group("Invalid Target")
@export var invalid_marker_color := Color(1.0, 0.28, 0.28, 0.98)
@export var invalid_marker_size := 10.0
@export var invalid_marker_line_width := 3.0
@export_multiline var invalid_warning_text := ""
@export var invalid_warning_alignment := HORIZONTAL_ALIGNMENT_CENTER
@export var invalid_warning_font_size := 14
@export var invalid_warning_offset := Vector2(16, 4)
@export var invalid_warning_font: Font

var _origin := Vector2.ZERO
var _limit := Vector2.ZERO
var _hit := false
var _hit_point := Vector2.ZERO
var _landing := Vector2.ZERO
var _has_valid := false
var _flash := 0.0
var _fail := 0.0
var _hit_valid := false
var _hit_silent := false

func _ready() -> void:
	z_index = 5
	visible = false

## 每帧由 player.gd 调用：origin=玩家世界坐标，limit_point=射程末端（世界坐标）
func update_path(origin: Vector2, hit: bool, hit_valid: bool, hit_silent: bool, hit_point: Vector2, has_landing: bool, landing: Vector2, limit_point: Vector2) -> void:
	_origin = origin
	_hit = hit
	_hit_valid = hit_valid
	_hit_silent = hit_silent
	_hit_point = hit_point
	_has_valid = has_landing
	_landing = landing
	_limit = limit_point
	queue_redraw()

func play_success(landing: Vector2) -> void:
	_landing = landing
	_flash = 1.0
	queue_redraw()

func play_failure() -> void:
	_fail = 1.0
	queue_redraw()

func has_valid_landing() -> bool:
	return _has_valid

func landing_point() -> Vector2:
	return _landing

func hit_point() -> Vector2:
	return _hit_point

func failure_active() -> bool:
	return _fail > 0.0

func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 4.0, 0.0)
		queue_redraw()
	if _fail > 0.0:
		_fail = maxf(_fail - delta * 4.0, 0.0)
		queue_redraw()

## 当前虚线颜色：有效=青蓝，失败=红，无效=灰
func _line_color() -> Color:
	if _fail > 0.0:
		return fail_color.lerp(aim_color, maxf(1.0 - _fail, 0.0)) if _has_valid else fail_color.lerp(invalid_color, maxf(1.0 - _fail, 0.0))
	return aim_color if _has_valid else invalid_color

func _draw() -> void:
	var from := to_local(_origin)
	var to := to_local(_hit_point if _hit else _limit)
	var col := _line_color()

	# 外发光：宽而淡的实线，保证暗色背景下也能看清
	draw_line(from, to, Color(col.r, col.g, col.b, glow_alpha), dash_width * 3.0, true)

	# 主虚线（玩家 → 命中点 / 射程末端）
	draw_dashed_line(from, to, col, dash_width, dash_length, true, true)
	
	# 命中非蓝色平台：在命中点画红 × 和警告文字
	if _hit and not _hit_valid and not _hit_silent:
		_draw_invalid_target(to_local(_hit_point))
	if not _has_valid:
		return

	# 命中点到落点的短虚线（与主虚线区分颜色）
	var hit_l := to_local(_hit_point)
	var land_l := to_local(_landing)
	draw_line(hit_l, land_l, Color(landing_color.r, landing_color.g, landing_color.b, glow_alpha), dash_width * 3.0, true)
	draw_dashed_line(hit_l, land_l, landing_color, dash_width, dash_length * 0.6, true, true)

	# 落点标记：圆环 + 十字，大小随角色尺寸
	var p := land_l
	var r := marker_radius * (1.0 + 0.6 * _flash)
	draw_arc(p, r, 0.0, TAU, 28, Color(landing_color, 0.95), 2.5, true)
	draw_arc(p, r * 0.45, 0.0, TAU, 20, Color(landing_color, 0.9), 2.0, true)
	var c := Color(landing_color, 0.9)
	draw_line(p + Vector2(-r - 4, 0), p + Vector2(-r + 3, 0), c, 2.0)
	draw_line(p + Vector2(r - 3, 0), p + Vector2(r + 4, 0), c, 2.0)
	draw_line(p + Vector2(0, -r - 4), p + Vector2(0, -r + 3), c, 2.0)
	draw_line(p + Vector2(0, r - 3), p + Vector2(0, r + 4), c, 2.0)

	# 命中成功的扩散光环
	if _flash > 0.0:
		var fr := r * (1.0 + 2.2 * (1.0 - _flash))
		draw_arc(p, fr, 0.0, TAU, 32, Color(1.0, 1.0, 0.85, 0.55 * _flash), 3.0, true)

func _draw_invalid_target(p: Vector2) -> void:
	var r := invalid_marker_size
	var c := invalid_marker_color

	# 红 ×
	draw_line(p + Vector2(-r, -r), p + Vector2(r, r), c, invalid_marker_line_width, true)
	draw_line(p + Vector2(r, -r), p + Vector2(-r, r), c, invalid_marker_line_width, true)

	# 警告文字
	var font: Font = invalid_warning_font if invalid_warning_font != null else ThemeDB.fallback_font
	if font == null:
		return
	var text_pos := p + invalid_warning_offset
	var outline := Color(0.0, 0.0, 0.0, 0.85)
	draw_multiline_string_outline(font, text_pos, invalid_warning_text, invalid_warning_alignment, -1, invalid_warning_font_size, -1, 4, outline)
	draw_multiline_string(font, text_pos, invalid_warning_text, invalid_warning_alignment, -1, invalid_warning_font_size, -1, c)
