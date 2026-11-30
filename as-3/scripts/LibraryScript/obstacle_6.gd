extends Area2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_body_entered(body: Node2D) -> void:
	if body.has_method("die"):
		# 如果没有穿透状态，直接死亡；如果有，则放行
		if not body.can_phase:
			body.die()


func _on_body_exited(body: Node2D) -> void:
	if body.has_method("deactivate_phase") and body.can_phase:
		body.deactivate_phase()
