extends Area2D

@export var speed = 200
@export var top_limit = 60       
@export var bottom_limit = 588   

func _process(delta: float) -> void:
	# 1. 向当前方向移动
	position.y += speed * delta
	
	# 2. 边界检测与反弹
	if position.y <= top_limit:
		position.y = top_limit      
		speed = abs(speed)          
	elif position.y >= bottom_limit:
		position.y = bottom_limit   
		speed = -abs(speed)         


func _on_body_entered(body: Node2D) -> void:
	if body.name == "Player":
		body.die()
