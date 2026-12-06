extends StaticBody2D

@export var size := Vector2(320.0, 60.0):
	set(value):
		size = value
		_refresh()
@export var stone_color := Color(0.23, 0.25, 0.41)
@export var top_color := Color(0.41, 0.45, 0.66)
@export var seam_world := 64.0

@export_group("像素风")
@export var pixel := 2.0:
	set(value):
		pixel = maxf(value, 0.5)
		queue_redraw()
@export var brick_px := Vector2i(8, 4):
	set(value):
		brick_px = Vector2i(maxi(value.x, 2), maxi(value.y, 2))
		queue_redraw()
@export var seam_px := 2:
	set(value):
		seam_px = maxi(value, 1)
		queue_redraw()
@export var top_px := 2:
	set(value):
		top_px = maxi(value, 1)
		queue_redraw()

@onready var _shape: CollisionShape2D = get_node_or_null("CollisionShape2D")

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_refresh()

func _refresh() -> void:
	var shape_node := _shape if is_instance_valid(_shape) else get_node_or_null("CollisionShape2D")
	if shape_node == null:
		return
	var rect := RectangleShape2D.new()
	rect.size = size
	shape_node.shape = rect
	queue_redraw()

func _draw() -> void:
	var px := _local_px()
	var r := _pixel_rect(px)
	var o := r.position
	var w := r.size.x
	var h := r.size.y
	if w <= 0.0 or h <= 0.0:
		return

	var fill := stone_color
	var light := top_color
	var dark := stone_color.darkened(0.4)
	var darker := stone_color.darkened(0.55)

	draw_rect(r, fill, true)

	var top_h := minf(float(top_px) * px.y, h)
	draw_rect(Rect2(o, Vector2(w, top_h)), light, true)

	var bw := float(brick_px.x) * px.x
	var bh := float(brick_px.y) * px.y
	var gap_x := float(seam_px) * px.x
	var gap_y := float(seam_px) * px.y
	var col_w := bw + gap_x
	var row_h := bh + gap_y

	var y := o.y + top_h
	var row := 0
	while y < o.y + h:
		var stagger: float = col_w * 0.5 if (row % 2) == 1 else 0.0
		var row_bottom := minf(y + bh, o.y + h)
		if row_bottom <= y:
			break

		draw_rect(Rect2(o.x, y, w, minf(px.y, row_bottom - y)),
			light.darkened(0.12), true)

		var x := o.x - col_w + stagger
		while x < o.x + w:
			var vx := maxf(x, o.x)
			var vw := minf(x + gap_x, o.x + w) - vx
			if vw > 0.0:
				draw_rect(Rect2(vx, y, vw, row_bottom - y), dark, true)
			x += col_w

		var sy := y + bh
		if sy < o.y + h:
			draw_rect(Rect2(o.x, sy, w, minf(gap_y, o.y + h - sy)), dark, true)

		y += row_h
		row += 1

	var bot_h := minf(float(seam_px) * px.y, h)
	draw_rect(Rect2(Vector2(o.x, o.y + h - bot_h), Vector2(w, bot_h)), darker, true)

	_draw_pixel_frame(r, px.x, darker)
	
func _local_px() -> Vector2:
	var sx := maxf(absf(scale.x), 0.001)
	var sy := maxf(absf(scale.y), 0.001)
	return Vector2(pixel / sx, pixel / sy)

func _pixel_rect(px: Vector2) -> Rect2:
	var sz := Vector2(
		floorf(size.x / px.x) * px.x,
		floorf(size.y / px.y) * px.y
	)
	return Rect2(-sz * 0.5, sz)

func _draw_pixel_frame(r: Rect2, t: float, color: Color) -> void:
	if r.size.x <= t * 2.0 or r.size.y <= t * 2.0:
		return
	draw_rect(Rect2(r.position, Vector2(r.size.x, t)), color, true)
	draw_rect(Rect2(Vector2(r.position.x, r.end.y - t), Vector2(r.size.x, t)), color, true)
	draw_rect(Rect2(r.position, Vector2(t, r.size.y)), color, true)
	draw_rect(Rect2(Vector2(r.end.x - t, r.position.y), Vector2(t, r.size.y)), color, true)
