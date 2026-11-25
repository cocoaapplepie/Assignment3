extends Node2D

@export_group("椭圆基础比例与呼吸缩放")
## 椭圆的基础 X/Y 缩放比例（例如 (1.6, 0.85) 为横向椭圆）
@export var base_ellipse_scale: Vector2 = Vector2(1, 1)
## 呼吸缩放最小倍率
@export var min_pulse: float = 0.75
## 呼吸缩放最大倍率
@export var max_pulse: float = 1.25
## 放大缩小速度
@export var pulse_speed: float = 2.5

@export_group("遮挡与检测层")
## 勾选 Environment、Shelter 和 Player 所在物理层
@export_flags_2d_physics var detection_mask: int = 0

@onready var raycast: RayCast2D = $RayCast2D
var player_in_zone: Node2D = null
var _pulse_time: float = 0.0

func _ready() -> void:
	scale = base_ellipse_scale
	if detection_mask != 0:
		raycast.collision_mask = detection_mask
	raycast.enabled = true

func _physics_process(delta: float) -> void:
	# 1. 周期性放大缩小（保持椭圆宽高比）
	_pulse_time += delta * pulse_speed
	var wave := (sin(_pulse_time) + 1.0) * 0.5
	var mult := lerpf(min_pulse, max_pulse, wave)
	scale = base_ellipse_scale * mult

	# 2. 玩家在光亮范围内时，用射线确认未被墙壁/掩体遮挡
	if player_in_zone != null and is_instance_valid(player_in_zone):
		raycast.target_position = raycast.to_local(player_in_zone.global_position)
		raycast.force_raycast_update()

		if raycast.is_colliding():
			var collider := raycast.get_collider()
			# 只有射线最先命中的是玩家（未被 Environment 或 Shelter 挡住）才算照到
			if collider != null and collider.is_in_group("player"):
				print("被烛光照到了！")
				collider.die()

func _kill_detected_player(player_node: Node) -> void:
	# 兼容两套玩家死亡接口（game_state.kill_player 或 player.die）
	var gs := get_tree().get_first_node_in_group("game_state")
	if is_instance_valid(gs) and gs.has_method("kill_player"):
		gs.kill_player()
	elif player_node.has_method("die"):
		player_node.die()

func _on_area_2d_body_entered(body: Node2D) -> void:
	print("entered: ", body.name)
	if body.is_in_group("player"):
		player_in_zone = body

func _on_area_2d_body_exited(body: Node2D) -> void:
	print("[Candle调试] body_exited: ", body.name)
	if body == player_in_zone:
		player_in_zone = null
