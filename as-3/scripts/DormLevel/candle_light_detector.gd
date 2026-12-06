extends Node2D

@export_group("base_ellipse_scale")
@export var base_ellipse_scale: Vector2 = Vector2(1, 1)
@export var min_pulse: float = 0.75
@export var max_pulse: float = 1.25
@export var pulse_speed: float = 2.5

@export_group("cover and detection")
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
	# 1. scale cycle
	_pulse_time += delta * pulse_speed
	var wave := (sin(_pulse_time) + 1.0) * 0.5
	var mult := lerpf(min_pulse, max_pulse, wave)
	scale = base_ellipse_scale * mult

	# 2. raycast detection
	if player_in_zone != null and is_instance_valid(player_in_zone):
		raycast.target_position = raycast.to_local(player_in_zone.global_position)
		raycast.force_raycast_update()

		if raycast.is_colliding():
			var collider := raycast.get_collider()
			if collider != null and collider.is_in_group("player"):
				print("Light Hit！")
				collider.die()

func _kill_detected_player(player_node: Node) -> void:
	# game_state.kill_player or player.die）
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
