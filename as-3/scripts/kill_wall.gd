extends Area2D
## 致死墙：只做致死判定，**不阻挡玩家移动**（避免与玩家物理推挤）。
## 需要在挡路时把 block_player 打开，会额外生成一个 StaticBody2D 子节点。
##
## 用法：在编辑器里拖进关卡、拖动 / 缩放 / 复制即可，
## 尺寸由 @export size 决定（也可直接改节点 scale，判定与视觉一起缩放）。
## 致死逻辑复用 GameState.kill_player()，与尖刺 Hazard 完全同一条死亡链路。
@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
@export var size := Vector2(64.0, 256.0):
	set(value):
		size = value
		_refresh()
## 是否同时阻挡玩家（默认关闭：只致死、不推挤）
@export var block_player := false:
	set(value):
		block_player = value
		_refresh_blocker()
## 是否绘制红色符文警示（底部兜底墙可以关掉）
@export var show_runes := true:
	set(value):
		show_runes = value
		queue_redraw()
@export var wall_color := Color(0.14, 0.12, 0.20)
@export var rune_color := Color(1.0, 0.26, 0.30)
@export var pulse_speed := 2.2
@export var flash_time := 0.35

var _flash := 0.0
var _time := 0.0
var _shape: CollisionShape2D
var _blocker: StaticBody2D

func _ready() -> void:
	add_to_group("kill_wall")
	_shape = get_node_or_null("CollisionShape2D") as CollisionShape2D
	_refresh()
	_refresh_blocker()
	body_entered.connect(_on_body_entered)

func _refresh() -> void:
	var shape_node := _shape if is_instance_valid(_shape) else get_node_or_null("CollisionShape2D")
	if shape_node != null:
		var rect := RectangleShape2D.new()
		rect.size = size
		shape_node.shape = rect
	_shape = shape_node as CollisionShape2D
	_refresh_blocker()
	queue_redraw()

## 需要挡路时才创建 StaticBody2D（默认不给玩家推挤）
func _refresh_blocker() -> void:
	if not is_inside_tree():
		return
	if _blocker == null:
		_blocker = get_node_or_null("Blocker") as StaticBody2D
	if block_player:
		if _blocker == null:
			_blocker = StaticBody2D.new()
			_blocker.name = "Blocker"
			_blocker.collision_layer = 1
			_blocker.collision_mask = 1
			var cs := CollisionShape2D.new()
			cs.name = "CollisionShape2D"
			_blocker.add_child(cs)
			add_child(_blocker)
		var cs := _blocker.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if cs != null:
			var rect := RectangleShape2D.new()
			rect.size = size
			cs.shape = rect
	elif _blocker != null:
		_blocker.queue_free()
		_blocker = null

func _on_body_entered(body: Node2D) -> void:
	if body == null or not body.is_in_group("player"):
		return
	_flash = flash_time
	queue_redraw()
	# 与尖刺 Hazard 完全同一条死亡链路（GameState.kill_player）
	game_state.kill_player()

func _process(delta: float) -> void:
	_time += delta
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
		queue_redraw()
	elif show_runes:
		# 轻微脉冲发光，让玩家一眼看出这面墙不能碰
		queue_redraw()

func _draw() -> void:
	var half := size * 0.5
	draw_rect(Rect2(-half, size), wall_color, true)

	# 深色石缝
	var seam := wall_color.lightened(0.10)
	var y := -half.y + 36.0
	while y < half.y:
		draw_line(Vector2(-half.x, y), Vector2(half.x, y), seam, 2.0)
		y += 36.0

	if show_runes:
		var pulse := 0.5 + 0.5 * sin(_time * pulse_speed)
		var rune := Color(rune_color.r, rune_color.g, rune_color.b, 0.45 + 0.40 * pulse)
		# 内外两层警示边框
		draw_rect(Rect2(-half + Vector2(5, 5), size - Vector2(10, 10)), rune, false, 3.0)
		draw_rect(Rect2(-half + Vector2(12, 12), size - Vector2(24, 24)),
			Color(rune_color.r, rune_color.g, rune_color.b, 0.15 + 0.2 * pulse), false, 2.0)
		# 符文刻痕：斜向短划
		var step := 48.0
		var x := -half.x + 24.0
		while x < half.x - 10.0:
			var top := -half.y + 18.0
			var bottom := half.y - 18.0
			draw_line(Vector2(x, top), Vector2(x + 10.0, top + 14.0), rune, 2.5)
			draw_line(Vector2(x + 10.0, bottom - 14.0), Vector2(x, bottom), rune, 2.5)
			x += step
		# 底边朝下（朝向玩家一侧）的尖刺暗示
		var spike := 10.0
		var sy := half.y
		var sx := -half.x + spike
		while sx < half.x - spike:
			draw_colored_polygon(
				PackedVector2Array([
					Vector2(sx - spike * 0.5, sy),
					Vector2(sx + spike * 0.5, sy),
					Vector2(sx, sy + spike * 1.15),
				]),
				Color(rune_color.r, rune_color.g, rune_color.b, 0.40 + 0.30 * pulse)
			)
			sx += spike * 2.0

	# 触发瞬间整面墙闪红
	if _flash > 0.0:
		var a := clampf(_flash / maxf(flash_time, 0.01), 0.0, 1.0)
		draw_rect(Rect2(-half, size), Color(1.0, 0.15, 0.18, 0.55 * a), true)
