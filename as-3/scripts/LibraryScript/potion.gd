extends Area2D

@onready var collision = $CollisionShape2D
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_body_entered(body: Node2D) -> void:
	if body.has_method("activate_phase"):
		body.activate_phase()
		# 不要 queue_free()，而是隐藏并关闭碰撞，方便重生时刷新
		hide()
		collision.set_deferred("disabled", true)
		
func reset_potion() -> void:
	show()
	collision.set_deferred("disabled", false)
