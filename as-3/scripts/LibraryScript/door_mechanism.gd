extends Node2D

@onready var key = $Key
@onready var top_door = $TopDoor
@onready var bottom_door = $BottomDoor
@onready var open_sfx: AudioStreamPlayer = $OpenSFX

func _ready() -> void:
	# 1. 连接两扇门的碰撞信号：未开门前碰到会触发死亡
	if not top_door.body_entered.is_connected(_on_door_body_entered):
		top_door.body_entered.connect(_on_door_body_entered)
	if not bottom_door.body_entered.is_connected(_on_door_body_entered):
		bottom_door.body_entered.connect(_on_door_body_entered)

func _on_door_body_entered(body: Node2D) -> void:
	if body.has_method("die"):
		body.die()

func _on_key_body_entered(body: Node2D) -> void:
	if body.name == "Player":
		# 1. 消除钥匙
		key.queue_free()
		open_sfx.play()
		
		# 2. 禁用门的致命碰撞（防止玩家在穿过敞开的门时，蹭到边缘暴毙）
		# 注意：在物理帧中禁用碰撞必须使用 set_deferred
		top_door.get_node("CollisionShape2D").set_deferred("disabled", true)
		bottom_door.get_node("CollisionShape2D").set_deferred("disabled", true)
		
		# 3. 使用 Tween 制作平滑开门动画 (Godot 4 的精髓)
		var tween = create_tween()
		tween.set_parallel(true) # 设为并行，两扇门同时动作
		
		# 假设上门向上翻转 -90 度，下门向下翻转 90 度，耗时 0.5 秒
		tween.tween_property(top_door, "rotation_degrees", -90.0, 1)
		tween.tween_property(bottom_door, "rotation_degrees", 90.0, 1)
