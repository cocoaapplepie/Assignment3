extends Area2D

# 核心：使用 @export 暴露出目标节点，方便在编辑器里连线
@export var target_portal: Area2D
@onready var teleport_SFX:AudioStreamPlayer = $teleport

# 防止无限循环的开关
var can_teleport: bool = true

func _on_body_entered(body: Node2D) -> void:
	# 检查碰到的是不是玩家，当前门是否可用，以及是否设置了目标门
	if body.name == "Player" and can_teleport and target_portal != null:
		teleport_SFX.play()
		# 1. 提前把目标传送门“锁上”，防止它立刻把玩家传回来
		target_portal.lock_temporarily()
		
		# 2. 瞬间移动玩家的坐标到目标传送门的位置
		body.global_position = target_portal.global_position + Vector2(50, 0)

# 目标门用来“上锁并自动解锁”的函数
func lock_temporarily() -> void:
	can_teleport = false
	
	# 暂停0.5秒（因为你的女巫是一直向右飞的，0.5秒足够她飞出传送门的碰撞范围了）
	await get_tree().create_timer(0.5).timeout
	
	# 0.5秒后重新开启传送门
	can_teleport = true
