extends Area2D

@export var target_portal: Area2D
@onready var teleport_SFX:AudioStreamPlayer = $teleport

var can_teleport: bool = true

func _on_body_entered(body: Node2D) -> void:
	if body.name == "Player" and can_teleport and target_portal != null:
		teleport_SFX.play()
		target_portal.lock_temporarily()
		
		body.global_position = target_portal.global_position + Vector2(50, 0)

func lock_temporarily() -> void:
	can_teleport = false
	await get_tree().create_timer(0.5).timeout
	can_teleport = true
