extends Area2D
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
@export_group("像素风")
@export var pixel := 1.0:
	set(value):
		pixel = maxf(value, 0.5)
		queue_redraw()
@export var brick_px := Vector2i(16, 8):
	set(value):
		brick_px = Vector2i(maxi(value.x, 2), maxi(value.y, 2))
		queue_redraw()
@export var seam_px := 2:
	set(value):
		seam_px = maxi(value, 1)
		queue_redraw()
@export var rune_color := Color(1.0, 0.26, 0.30)
@export var pulse_speed := 2.2
@export_range(2, 8) var pulse_steps := 4
@export var flash_time := 0.35

var _flash := 0.0
var _time := 0.0
var _last_pulse_frame := -1
var _shape: CollisionShape2D
var _blocker: StaticBody2D

func _ready() -> void:
	add_to_group("kill_wall")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
		var frame := int(floor(_quantized_pulse() * pulse_steps + 0.0001))
		if frame != _last_pulse_frame:
			_last_pulse_frame = frame
		queue_redraw()

func _pixel_rect() -> Rect2:
	var sz := Vector2(
		floor(size.x / pixel) * pixel,
		floor(size.y / pixel) * pixel
	)
	return Rect2(-sz * 0.5, sz)

func _snap(v: float) -> float:
	return floor(v / pixel) * pixel

func _quantized_pulse() -> float:
	var raw := 0.5 + 0.5 * sin(_time * pulse_speed)
	return floor(raw * pulse_steps) / float(pulse_steps)

func _draw() -> void:
	var p := pixel
	var r := _pixel_rect()
	var origin := r.position
	var w := r.size.x
	var h := r.size.y
	if w <= 0.0 or h <= 0.0:
		return

	var fill := wall_color.lightened(0.04)
	var light := wall_color.lightened(0.18)
	var dark := wall_color.darkened(0.45)

	# 1. 墙底
	draw_rect(r, fill, true)

	# 2. 像素砖块
	var bw := float(brick_px.x) * p
	var bh := float(brick_px.y) * p
	var gap := float(seam_px) * p
	var row_h := bh + gap
	var col_w := bw + gap

	var row := 0
	var y := origin.y
	while y < origin.y + h:
		var stagger := col_w * 0.5 if (row % 2) == 1 else 0.0
		var row_bottom := minf(y + bh, origin.y + h)

		draw_rect(Rect2(origin.x, y, w, minf(p, row_bottom - y)), light, true)

		var x := origin.x - col_w + stagger
		while x < origin.x + w:
			var vx := maxf(x, origin.x)
			var vw := minf(x + gap, origin.x + w) - vx
			if vw > 0.0:
				draw_rect(Rect2(vx, y, vw, row_bottom - y), dark, true)
			x += col_w

		var sy := y + bh
		if sy < origin.y + h:
			draw_rect(Rect2(origin.x, sy, w, minf(gap, origin.y + h - sy)), dark, true)

		y += row_h
		row += 1

	# 3. 符文
	if show_runes:
		var pulse := _quantized_pulse()
		var rune := Color(rune_color.r, rune_color.g, rune_color.b, 0.45 + 0.40 * pulse)
		var rune_dim := Color(rune_color.r, rune_color.g, rune_color.b, 0.12 + 0.18 * pulse)

		var inset := p * 4.0
		_draw_pixel_frame(
			Rect2(origin + Vector2(inset, inset), Vector2(w, h) - Vector2(inset, inset) * 2.0),
			p * 2.0, rune)

		var inset2 := p * 10.0
		_draw_dotted_frame(
			Rect2(origin + Vector2(inset2, inset2), Vector2(w, h) - Vector2(inset2, inset2) * 2.0),
			p * 2.0, p * 4.0, rune_dim)

		var step := p * 48.0
		var cx := origin.x + p * 24.0
		while cx < origin.x + w - p * 20.0:
			_draw_pixel_stroke(Vector2(cx, origin.y + p * 24.0),
				Vector2(cx + p * 10.0, origin.y + p * 38.0), rune)
			_draw_pixel_stroke(Vector2(cx + p * 10.0, origin.y + h - p * 38.0),
				Vector2(cx, origin.y + h - p * 24.0), rune)
			cx += step

		var spike_hw := p * 5.0
		var sx := origin.x + spike_hw * 2.0
		var base_y := origin.y + h
		while sx < origin.x + w - spike_hw * 2.0:
			_draw_pixel_triangle(sx, base_y, spike_hw, p * 8.0,
				Color(rune_color.r, rune_color.g, rune_color.b, 0.40 + 0.30 * pulse))
			sx += spike_hw * 4.0

	# 4. 闪红
	if _flash > 0.0:
		var a := clampf(_flash / maxf(flash_time, 0.01), 0.0, 1.0)
		a = ceil(a * 3.0) / 3.0
		draw_rect(r, Color(1.0, 0.15, 0.18, 0.55 * a), true)

# ---------------------------------------------------------------- 像素工具

func _draw_pixel_frame(r: Rect2, t: float, color: Color) -> void:
	if r.size.x <= t * 2.0 or r.size.y <= t * 2.0:
		return
	draw_rect(Rect2(r.position, Vector2(r.size.x, t)), color, true)
	draw_rect(Rect2(Vector2(r.position.x, r.end.y - t), Vector2(r.size.x, t)), color, true)
	draw_rect(Rect2(r.position, Vector2(t, r.size.y)), color, true)
	draw_rect(Rect2(Vector2(r.end.x - t, r.position.y), Vector2(t, r.size.y)), color, true)

func _draw_dotted_frame(r: Rect2, dot: float, spacing: float, color: Color) -> void:
	if r.size.x <= dot or r.size.y <= dot:
		return
	var x := _snap(r.position.x)
	while x < r.end.x - dot * 0.5:
		draw_rect(Rect2(x, r.position.y, dot, dot), color, true)
		draw_rect(Rect2(x, r.end.y - dot, dot, dot), color, true)
		x += spacing
	var y := _snap(r.position.y) + spacing
	while y < r.end.y - dot * 0.5:
		draw_rect(Rect2(r.position.x, y, dot, dot), color, true)
		draw_rect(Rect2(r.end.x - dot, y, dot, dot), color, true)
		y += spacing

func _draw_pixel_stroke(from: Vector2, to: Vector2, color: Color) -> void:
	var p := pixel
	var delta := to - from
	var steps := maxi(int(maxf(abs(delta.x), abs(delta.y)) / p), 1)
	for i in steps + 1:
		var t := float(i) / float(steps)
		var pos := from + delta * t
		draw_rect(Rect2(_snap(pos.x), _snap(pos.y), p, p), color, true)

func _draw_pixel_triangle(x: float, top_y: float, half_w: float, height: float, color: Color) -> void:
	var p := pixel
	var rows := maxi(int(round(height / p)), 1)
	for i in rows:
		var t := float(i) / float(rows)
		var hw := maxf(p, round(half_w * (1.0 - t) / p) * p)
		var rx: float = round((x - hw) / p) * p
		draw_rect(Rect2(rx, top_y + i * p, hw * 2.0, p), color, true)
