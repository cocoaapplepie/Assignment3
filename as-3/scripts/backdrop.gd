extends Node2D
## 魔法学院内部占位背景：石墙、拱窗、烛台、漂浮的书本。
## 纯 _draw() 程序化绘制，尺寸由 @export level_size 决定。

@export var level_size := Vector2(2460.0, 900.0):
	set(value):
		level_size = value
		queue_redraw()
@export var wall_color := Color(0.11, 0.13, 0.24)
@export var stone_color := Color(0.17, 0.19, 0.32)
@export var mortar_color := Color(0.10, 0.11, 0.20)
@export var window_color := Color(0.30, 0.42, 0.78)

func _draw() -> void:
	var full := Rect2(Vector2.ZERO, level_size)
	draw_rect(full, wall_color, true)

	# 石砖墙（浅色砖块 + 深色勾缝）
	var brick := Vector2(96.0, 48.0)
	var row := 0
	var y := 0.0
	while y < level_size.y:
		var offset := 0.0 if row % 2 == 0 else brick.x * 0.5
		var x := -offset
		while x < level_size.x:
			draw_rect(
				Rect2(Vector2(x + 2.0, y + 2.0), brick - Vector2(4.0, 4.0)),
				stone_color.lerp(mortar_color, fmod(float(row * 7 + int(x / brick.x) * 3), 5.0) / 10.0),
				true
			)
			x += brick.x
		y += brick.y
		row += 1

	# 拱窗
	var window_x := 260.0
	while window_x < level_size.x - 200.0:
		_draw_arch_window(Vector2(window_x, 220.0))
		window_x += 620.0

	# 烛台
	var candle_x := 150.0
	while candle_x < level_size.x - 120.0:
		_draw_candle(Vector2(candle_x, 470.0))
		candle_x += 290.0

	# 漂浮的书本
	var book_x := 430.0
	while book_x < level_size.x - 200.0:
		_draw_floating_book(Vector2(book_x, 330.0 + fmod(book_x, 120.0) * 0.4))
		book_x += 520.0

func _draw_arch_window(pos: Vector2) -> void:
	var w := 150.0
	var h := 260.0
	# 窗框
	draw_rect(Rect2(pos - Vector2(w * 0.5, 0.0), Vector2(w, h)), Color(0.09, 0.10, 0.18), true)
	draw_arc(pos + Vector2(0.0, 0.0), w * 0.5, PI, TAU, 28, Color(0.09, 0.10, 0.18), 10.0)
	# 玻璃
	var glass := Rect2(pos + Vector2(-w * 0.5 + 8.0, 8.0), Vector2(w - 16.0, h - 16.0))
	draw_rect(glass, Color(window_color, 0.55), true)
	draw_circle(pos + Vector2(0.0, -6.0), w * 0.42, Color(window_color, 0.35))
	# 窗棂
	draw_line(pos + Vector2(0.0, 0.0), pos + Vector2(0.0, h - 8.0), Color(0.09, 0.10, 0.18), 5.0)
	draw_line(pos + Vector2(-w * 0.5 + 8.0, h * 0.5), pos + Vector2(w * 0.5 - 8.0, h * 0.5), Color(0.09, 0.10, 0.18), 5.0)

func _draw_candle(pos: Vector2) -> void:
	draw_rect(Rect2(pos + Vector2(-4.0, 0.0), Vector2(8.0, 46.0)), Color(0.90, 0.87, 0.72), true)
	draw_rect(Rect2(pos + Vector2(-14.0, 46.0), Vector2(28.0, 6.0)), Color(0.45, 0.34, 0.20), true)
	draw_circle(pos + Vector2(0.0, -12.0), 12.0, Color(1.0, 0.78, 0.35, 0.18))
	draw_circle(pos + Vector2(0.0, -9.0), 5.0, Color(1.0, 0.85, 0.45, 0.95))

func _draw_floating_book(pos: Vector2) -> void:
	draw_colored_polygon(
		PackedVector2Array([pos + Vector2(-18, 0), pos + Vector2(18, 0), pos + Vector2(22, 12), pos + Vector2(-14, 12)]),
		Color(0.72, 0.58, 0.36, 0.85)
	)
	draw_line(pos + Vector2(-16, 2), pos + Vector2(-12, 16), Color(0.92, 0.89, 0.80, 0.7), 2.0)
	draw_line(pos + Vector2(16, 2), pos + Vector2(20, 16), Color(0.92, 0.89, 0.80, 0.7), 2.0)
