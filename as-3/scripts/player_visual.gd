extends Node2D
## 玩家占位美术：小巫师。绘制在本地坐标系中，本地 +Y 指向角色脚底。
## 该节点由 player.gd 负责旋转，使"脚底"始终朝向当前重力方向。

@export var robe_color := Color(0.25, 0.36, 0.80)
@export var hat_color := Color(0.16, 0.20, 0.52)
@export var skin_color := Color(1.0, 0.84, 0.70)

func _draw() -> void:
	# 袍子
	draw_colored_polygon(
		PackedVector2Array([Vector2(-13, 2), Vector2(13, 2), Vector2(9, 18), Vector2(-9, 18)]),
		robe_color
	)
	draw_rect(Rect2(-13, 0, 26, 5), robe_color.darkened(0.18))
	# 头
	draw_circle(Vector2(0, -4), 8.5, skin_color)
	# 眼睛（默认朝 +X）
	draw_circle(Vector2(3.0, -5), 1.7, Color(0.10, 0.10, 0.16))
	draw_circle(Vector2(6.8, -5), 1.5, Color(0.10, 0.10, 0.16))
	# 巫师帽
	draw_colored_polygon(
		PackedVector2Array([Vector2(-10, -11), Vector2(10, -11), Vector2(1, -28)]),
		hat_color
	)
	draw_line(Vector2(-11, -11), Vector2(11, -11), hat_color.lightened(0.25), 3.0)
	# 魔杖（朝前方）
	draw_line(Vector2(7, 6), Vector2(18, -3), Color(0.56, 0.37, 0.20), 2.5)
	draw_circle(Vector2(18, -3), 2.6, Color(0.40, 0.88, 1.0))
