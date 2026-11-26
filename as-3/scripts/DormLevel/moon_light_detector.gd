extends Node2D

@export_group("Moon Light Visual & Sync")
@export var min_alpha: float = 0.65
@export var max_alpha: float = 1.0
@export var pulse_speed: float = 2.0
## 灯光透明度低于该值时视为“不可见/不构成照射伤害”
@export_range(0.0, 0.5, 0.01) var min_lethal_alpha: float = 0.05
## 判定为“完全隐藏/安全”的遮挡因子阈值
@export_range(0.5, 1.0, 0.01) var full_hide_threshold: float = 0.99

@export_group("Window & Detection Settings")
## 可在 Inspector 拖入 CloudLayer；留空则自动查找
@export var cloud_layer: Node2D
## 可在 Inspector 拖入 WindowOpenArea；留空则自动查找
@export var window_open_area: Area2D
## 勾选 Player 所在物理层 + 云朵（CloudLayer）所在的遮挡层
@export_flags_2d_physics var detection_mask: int = 0
## 暴露在有效月光下多久触发死亡
@export var expose_grace_time: float = 0.12

@onready var raycast: RayCast2D = $RayCast2D
@onready var moon_light: Sprite2D = get_node_or_null("MoonLight")

var _player_in_window: CharacterBody2D = null
var _pulse_time: float = 0.0
var _exposed_timer: float = 0.0
var _triggered_death: bool = false

func _ready() -> void:
	if moon_light == null:
		moon_light = get_node_or_null("MoonGlow") as Sprite2D

	if cloud_layer == null:
		cloud_layer = get_node_or_null("../Clouds/CloudLayer") as Node2D
		if cloud_layer == null and get_parent() != null:
			cloud_layer = get_parent().find_child("CloudLayer", true, false) as Node2D

	if window_open_area == null:
		window_open_area = get_node_or_null("../WindowOpenArea") as Area2D
		if window_open_area == null and get_parent() != null:
			window_open_area = get_parent().get_node_or_null("WindowOpenArea") as Area2D

	if detection_mask != 0 and is_instance_valid(raycast):
		raycast.collision_mask = detection_mask
	if is_instance_valid(raycast):
		raycast.enabled = true

	if is_instance_valid(window_open_area):
		if not window_open_area.body_entered.is_connected(_on_window_body_entered):
			window_open_area.body_entered.connect(_on_window_body_entered)
		if not window_open_area.body_exited.is_connected(_on_window_body_exited):
			window_open_area.body_exited.connect(_on_window_body_exited)

func _physics_process(delta: float) -> void:
	# 1. 安全读取 CloudLayer 的渐隐因子
	var hide_factor: float = 0.0
	if is_instance_valid(cloud_layer) and cloud_layer.has_method("get_light_hide_factor"):
		var raw_factor: Variant = cloud_layer.call("get_light_hide_factor")
		if raw_factor is float or raw_factor is int:
			hide_factor = clampf(float(raw_factor), 0.0, 1.0)

	# 2. 计算当前帧灯光透明度与显隐状态（唯一同步真源）
	_pulse_time += delta * pulse_speed
	var wave: float = (sin(_pulse_time) + 1.0) * 0.5
	var base_alpha: float = lerpf(min_alpha, max_alpha, wave)
	var final_alpha: float = 0.0 if hide_factor >= full_hide_threshold else base_alpha * (1.0 - hide_factor)

	var light_is_visible: bool = final_alpha > min_lethal_alpha
	if is_instance_valid(moon_light):
		var c: Color = moon_light.modulate
		c.a = final_alpha
		moon_light.modulate = c
		moon_light.visible = light_is_visible

	# 3. 灯光不可见、不在窗边光区、或已触发死亡时，立即清零计时并跳过伤害判定
	if _triggered_death or not light_is_visible or _player_in_window == null or not is_instance_valid(_player_in_window):
		_exposed_timer = 0.0
		return

	if not is_instance_valid(raycast):
		return

	# 4. 仅在灯光可见且玩家在窗边光区内时，检测是否被云朵遮挡
	var target_world_pos: Vector2 = _player_in_window.global_position + Vector2(0.0, -12.0)
	raycast.target_position = raycast.to_local(target_world_pos)
	raycast.force_raycast_update()

	var is_exposed: bool = false
	if raycast.is_colliding():
		var collider := raycast.get_collider() as Node
		if collider != null and collider.is_in_group("player"):
			is_exposed = true

	if is_exposed:
		_exposed_timer += delta
		if _exposed_timer >= expose_grace_time:
			_triggered_death = true
			print("灯光可见且无云朵遮挡，触发死亡！")
			if _player_in_window.has_method("die"):
				_player_in_window.die()
	else:
		_exposed_timer = 0.0

func _on_window_body_entered(body: Node) -> void:
	if body != null and is_instance_valid(body) and body.is_in_group("player") and body is CharacterBody2D:
		_player_in_window = body as CharacterBody2D
		_exposed_timer = 0.0

func _on_window_body_exited(body: Node) -> void:
	if body == _player_in_window:
		_player_in_window = null
		_exposed_timer = 0.0
