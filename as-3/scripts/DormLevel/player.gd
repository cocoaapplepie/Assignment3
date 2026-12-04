extends CharacterBody2D

@export_group("Move Parameters")
@export var speed: float = 300.0
@export var climb_speed: float = 180.0
@export var gravity: float = 980.0 # 建议配合 delta 使用，手感更稳定
@export var max_fall_speed: float = 1000.0
@export var jump_force: float = 420.0

@export_group("Death & Respawn")
@export var death_anim_duration: float = 0.4 # 死亡动画时长（秒）
## 重生后的无敌时间（秒），防止重生瞬间再次被判定死亡
@export var respawn_invincible_time: float = 0.5

@export_group("SFX")
## 跳跃音效（地面起跳、梯子上跳离时播放）
@export var jump_sfx: AudioStream
## 死亡音效（死亡动画开始时播放）
@export var die_sfx: AudioStream
## 跳跃音量（dB）
@export var jump_volume_db: float = -6.0
## 死亡音量（dB）
@export var die_volume_db: float = -2.0
## 跳跃音高随机幅度（0 = 不随机），连续跳跃听起来不那么机械
@export var jump_pitch_random: float = 0.08
## 从梯子上跳离时是否也播放跳跃音效
@export var jump_sfx_on_ladder: bool = true

@onready var sprite: Sprite2D = $Sprite2D
@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var is_on_ladder: bool = false
var respawn_position: Vector2 = Vector2.ZERO
var _is_respawning: bool = false

var _jump_audio: AudioStreamPlayer
var _die_audio: AudioStreamPlayer

var _invincible_until_ms: int = 0

# Sprite 初始状态，用来清除死亡动画留下的效果
var _sprite_default_modulate: Color
var _sprite_default_scale: Vector2
var _sprite_default_rotation: float
var _sprite_default_visible: bool

func _ready() -> void:
	respawn_position = global_position # 初始出生点作为默认重生点
	add_to_group("player") # 加入玩家组，方便灯光和守卫识别

	_jump_audio = _setup_sfx_player("JumpAudio", jump_sfx, jump_volume_db)
	_jump_audio.max_polyphony = 2 # 连续快速跳跃时上一声不会被硬切
	_die_audio = _setup_sfx_player("DieAudio", die_sfx, die_volume_db)

	# 记录 Sprite 初始外观
	_sprite_default_modulate = sprite.modulate
	_sprite_default_scale = sprite.scale
	_sprite_default_rotation = sprite.rotation
	_sprite_default_visible = sprite.visible

func _physics_process(delta: float) -> void:
	if _is_respawning:
		return

	# 1. 梯子攀爬逻辑（魔法藤蔓/悬浮阶梯）
	if is_on_ladder:
		var y_dir = Input.get_axis("move_up", "move_down")
		var x_dir = Input.get_axis("move_left", "move_right")
		velocity.y = y_dir * climb_speed
		velocity.x = x_dir * (speed * 0.6) # 梯子上横向移动稍慢

		# 在梯子上按跳跃键脱离
		if Input.is_action_just_pressed("jump"):
			is_on_ladder = false
			velocity.y = -jump_force * 0.8
			if jump_sfx_on_ladder:
				_play_jump_sfx()
	else:
		# 2. 正常重力与跳跃
		if not is_on_floor():
			velocity.y = min(velocity.y + gravity * delta, max_fall_speed)
		elif Input.is_action_just_pressed("jump"):
			velocity.y = -jump_force
			_play_jump_sfx()

		# 3. 左右移动
		var x_direction = Input.get_axis("move_left", "move_right")
		velocity.x = speed * x_direction

	# 4. 动画与朝向控制
	_update_animations()
	move_and_slide()

## 传送方法：供椅子等传送点调用，并自动更新上一次传送点为重生点
func teleport(dest_global_pos: Vector2) -> void:
	if _is_respawning:
		return
	global_position = dest_global_pos
	respawn_position = dest_global_pos
	velocity = Vector2.ZERO
	is_on_ladder = false

## 外部也可单独调用此方法设置新的重生点
func set_respawn_point(pos: Vector2) -> void:
	respawn_position = pos

func die() -> void:
	if _is_respawning:
		return
	# 重生无敌期间不触发死亡
	if Time.get_ticks_msec() < _invincible_until_ms:
		return
	_is_respawning = true
	velocity = Vector2.ZERO
	is_on_ladder = false
	print("玩家被光照到死亡，播放消失动画并在最近一次传送点重生：", respawn_position)
	_play_die_sfx()
	_play_die_and_respawn()

func _play_die_and_respawn() -> void:
	# 禁用碰撞，防止消失动画期间再次被判定受击
	if is_instance_valid(collision_shape):
		collision_shape.set_deferred("disabled", true)

	var wait_time: float = maxf(death_anim_duration, 0.0)
	if is_instance_valid(anim_player) and anim_player.has_animation("die"):
		var die_anim := anim_player.get_animation("die")
		if die_anim != null:
			var speed_scale := maxf(absf(anim_player.speed_scale), 0.01)
			wait_time = maxf(wait_time, die_anim.length / speed_scale)
		anim_player.stop()
		anim_player.play("die")

	# 严格等待死亡动画完整结束（至少 0.4s）
	if wait_time > 0.0:
		await get_tree().create_timer(wait_time, false).timeout

	# 瞬移前先彻底停掉死亡动画和音效
	_stop_death_effects()

	# 瞬移回上一次传送点
	global_position = respawn_position
	velocity = Vector2.ZERO
	_invincible_until_ms = Time.get_ticks_msec() + int(respawn_invincible_time * 1000.0)

	# 等一个物理帧，让物理检测更新到新位置后再恢复碰撞
	await get_tree().physics_frame

	if is_instance_valid(collision_shape):
		collision_shape.disabled = false
	if is_instance_valid(anim_player) and anim_player.has_animation("idle"):
		anim_player.play("idle")

	_is_respawning = false

func _update_animations() -> void:
	if _is_respawning:
		return

	if velocity.x > 0:
		sprite.flip_h = false
	elif velocity.x < 0:
		sprite.flip_h = true

	if is_on_ladder:
		anim_player.play("idle")
	elif not is_on_floor():
		if velocity.y < 0:
			anim_player.play("jump")
		else:
			anim_player.play("fall")
	else:
		if abs(velocity.x) > 10.0:
			anim_player.play("move")
		else:
			anim_player.play("idle")

# ---------------- 音效 ----------------

## 查找同名子节点，没有就自动创建；Inspector 里填了音效则覆盖节点上的 stream
func _setup_sfx_player(node_name: String, stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var p := get_node_or_null(node_name) as AudioStreamPlayer
	if p == null:
		p = AudioStreamPlayer.new()
		p.name = node_name
		add_child(p)
	if stream != null:
		p.stream = stream
	p.volume_db = volume_db
	p.autoplay = false
	return p

func _play_jump_sfx() -> void:
	if _jump_audio == null or _jump_audio.stream == null:
		return
	_jump_audio.pitch_scale = 1.0
	if jump_pitch_random > 0.0:
		_jump_audio.pitch_scale = 1.0 + randf_range(-jump_pitch_random, jump_pitch_random)
	_jump_audio.play()

func _play_die_sfx() -> void:
	if _jump_audio != null and _jump_audio.playing:
		_jump_audio.stop() # 死亡时切掉还没播完的跳跃声
	if _die_audio == null or _die_audio.stream == null:
		return
	_die_audio.play()

## 停止死亡音效和死亡动画，并清除死亡动画留下的外观变化
func _stop_death_effects() -> void:
	# 停止死亡音效
	if _die_audio != null and _die_audio.playing:
		_die_audio.stop()

	# 停止死亡动画并清空队列
	if is_instance_valid(anim_player):
		anim_player.stop()
		anim_player.clear_queue()
		# 如果有 RESET 动画，用它把属性恢复成默认值
		if anim_player.has_animation("RESET"):
			anim_player.play("RESET")
			anim_player.advance(0.0)
			anim_player.stop()

	# 再手动恢复 Sprite 外观（防止 RESET 不存在或没覆盖这些轨道）
	if is_instance_valid(sprite):
		sprite.modulate = _sprite_default_modulate
		sprite.scale = _sprite_default_scale
		sprite.rotation = _sprite_default_rotation
		sprite.visible = _sprite_default_visible
