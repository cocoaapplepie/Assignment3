extends Node2D

@export_flags_2d_physics var detection_mask: int = 0
@onready var raycast: RayCast2D = $RayCast2D
var player_in_zone: Node2D = null

func _ready() -> void:
	if detection_mask != 0:
		raycast.collision_mask = detection_mask
	raycast.enabled = true

func _physics_process(_delta: float) -> void:
	if player_in_zone == null:
		return

	# 将射线终点实时指向玩家中心
	raycast.target_position = raycast.to_local(player_in_zone.global_position)
	raycast.force_raycast_update() # 立即刷新射线碰撞

	if raycast.is_colliding():
		var collider := raycast.get_collider()
		# 只有射线最先命中的是玩家（未被 Environment 或 Shelter 挡住）才算照到
		if collider != null and collider.is_in_group("player"):
			print("被魔法探照灯照到了！")
			collider.die()

func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_zone = body

func _on_area_2d_body_exited(body: Node2D) -> void:
	if body == player_in_zone:
		player_in_zone = null
