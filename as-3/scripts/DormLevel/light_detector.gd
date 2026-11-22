extends Node2D

@onready var raycast: RayCast2D = $RayCast2D
var player_in_zone: Node2D = null

func _physics_process(_delta: float) -> void:
	if player_in_zone != null:
		# 将射线终点实时指向玩家中心
		raycast.target_position = to_local(player_in_zone.global_position)
		raycast.force_raycast_update() # 立即刷新射线碰撞
		
		if raycast.is_colliding():
			var collider = raycast.get_collider()
			# 如果射线最先碰到的不是掩体，而是玩家，说明没有遮挡！
			if collider.is_in_group("player"):
				print("被魔法探照灯照到了！")
				collider.die()

func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_zone = body

func _on_area_2d_body_exited(body: Node2D) -> void:
	if body == player_in_zone:
		player_in_zone = null
