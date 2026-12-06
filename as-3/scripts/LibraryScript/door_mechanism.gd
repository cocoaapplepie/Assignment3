extends Node2D

@onready var key = $Key
@onready var top_door = $TopDoor
@onready var bottom_door = $BottomDoor
@onready var open_sfx: AudioStreamPlayer = $OpenSFX

func _ready() -> void:
	top_door.body_entered.connect(_on_door_body_entered)
	bottom_door.body_entered.connect(_on_door_body_entered)

func _on_door_body_entered(body: Node2D) -> void:
	if body.has_method("die"):
		body.die()

func _on_key_body_entered(body: Node2D) -> void:
	if body.name == "Player":
		key.queue_free()
		open_sfx.play()
		
		top_door.get_node("CollisionShape2D").set_deferred("disabled", true)
		bottom_door.get_node("CollisionShape2D").set_deferred("disabled", true)
		
		var tween = create_tween()
		tween.set_parallel(true)
		
		tween.tween_property(top_door, "rotation_degrees", -90.0, 1)
		tween.tween_property(bottom_door, "rotation_degrees", 90.0, 1)
