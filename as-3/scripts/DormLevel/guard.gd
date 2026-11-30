extends Node2D

@export_group("Guard Breath Light")
## 呼吸光最低透明度（建议 > 0，保证始终可见、无不可见时间）
@export_range(0.05, 1.0, 0.01) var min_alpha: float = 0.45
## 呼吸光最高透明度
@export_range(0.05, 1.0, 0.01) var max_alpha: float = 0.95
## 呼吸频率/速度
@export var pulse_speed: float = 2.0

@export_group("Beam Height (Keep Width Fixed)")
## 光束投射方向：默认向下 (0, 1)；若光束向上照改为 (0, -1)
@export var beam_direction: Vector2 = Vector2.DOWN
## 呼吸时最短光束高度（像素）
@export var min_beam_height: float = 120.0
## 呼吸时最长光束高度（像素）
@export var max_beam_height: float = 260.0
## BeamSprite 贴图在未拉伸时的原始高度（像素，即贴图自身的 height）
@export var base_sprite_height: float = 64.0
## 是否让光束高度随 RayCast2D 撞到地面/障碍物时自动缩短
@export var clip_by_raycast: bool = true
## 是否让 RayCast2D 长度与当前呼吸高度同步
@export var sync_raycast_length: bool = true

@onready var beam_sprite: Sprite2D = get_node_or_null("BeamSprite") as Sprite2D
@onready var beam_area: Area2D = get_node_or_null("BeamArea") as Area2D
@onready var raycast: RayCast2D = get_node_or_null("RayCast2D") as RayCast2D

var _pulse_time: float = 0.0
var _base_beam_sprite_pos: Vector2 = Vector2.ZERO
var _base_beam_sprite_scale_x: float = 1.0
var _base_area_pos: Vector2 = Vector2.ZERO
var _base_area_shape_size: Vector2 = Vector2.ZERO

func _ready() -> void:
	if is_instance_valid(beam_sprite):
		beam_sprite.visible = true
		_base_beam_sprite_pos = beam_sprite.position
		_base_beam_sprite_scale_x = beam_sprite.scale.x

	if is_instance_valid(beam_area):
		_base_area_pos = beam_area.position
		var shape_node := beam_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if is_instance_valid(shape_node) and shape_node.shape is RectangleShape2D:
			_base_area_shape_size = (shape_node.shape as RectangleShape2D).size

	if is_instance_valid(raycast):
		raycast.enabled = true

	_update_beam_and_light(0.0)

func _physics_process(delta: float) -> void:
	_update_beam_and_light(delta)

func _update_beam_and_light(delta: float) -> void:
	var dir: Vector2 = beam_direction.normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN

	_pulse_time += delta * pulse_speed
	var wave: float = (sin(_pulse_time) + 1.0) * 0.5

	# 1. 计算当前呼吸目标高度
	var low_h: float = minf(min_beam_height, max_beam_height)
	var high_h: float = maxf(min_beam_height, max_beam_height)
	var current_height: float = lerpf(low_h, high_h, wave)

	# 2. 若有 RayCast2D 且开启遮挡截断，则按实际射线碰撞距离缩短光束高度
	if clip_by_raycast and is_instance_valid(raycast):
		if sync_raycast_length:
			raycast.target_position = raycast.to_local(raycast.global_position + dir * current_height)
		raycast.force_raycast_update()
		if raycast.is_colliding():
			var hit_dist: float = raycast.global_position.distance_to(raycast.get_collision_point())
			current_height = minf(current_height, maxf(hit_dist, 0.0))

	# 3. 保持光束宽度（scale.x）不变，仅改变高度（scale.y）与纵向偏移
	if is_instance_valid(beam_sprite):
		beam_sprite.visible = true
		var low_a: float = maxf(minf(min_alpha, max_alpha), 0.05)
		var high_a: float = maxf(min_alpha, max_alpha)
		var c: Color = beam_sprite.modulate
		c.a = lerpf(low_a, high_a, wave)
		beam_sprite.modulate = c

		var safe_base_h: float = maxf(base_sprite_height, 1.0)
		var height_scale: float = current_height / safe_base_h
		beam_sprite.position = _base_beam_sprite_pos + dir * (current_height * 0.5)
		beam_sprite.scale = Vector2(_base_beam_sprite_scale_x, height_scale)

	# 4. 同步 BeamArea 的高度（size.y）与中心位置，保持宽度（size.x）不变
	if is_instance_valid(beam_area):
		beam_area.position = _base_area_pos + dir * (current_height * 0.5)
		var shape_node := beam_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if is_instance_valid(shape_node) and shape_node.shape is RectangleShape2D and _base_area_shape_size != Vector2.ZERO:
			var rect := shape_node.shape as RectangleShape2D
			rect.size = Vector2(_base_area_shape_size.x, current_height)
