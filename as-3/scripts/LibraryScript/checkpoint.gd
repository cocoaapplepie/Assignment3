extends Area2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_body_entered(body: Node2D) -> void:
	if body.name == "Player":
		# 直接把玩家的新复活点设为当前存档点的位置
		body.respawn_position = global_position
		# 可选：为了防止玩家反复触发，触发一次后可以把存档点自己删掉
		if body.has_method("play_checkpoint_effect"):
			body.play_checkpoint_effect()
		queue_free()
