extends Node2D

enum LanternState { NORMAL, FLICKER_PRE, BLACKOUT, FLICKER_RECOVER }

@export_group("Swing & Light Visuals")
## 摇晃动画名称（需与 AnimatedSprite2D 的 SpriteFrames 动画名一致）
@export var swing_anim_name: StringName = &"default"
## 随序列帧摆动的附加角度幅度（弧度，可选；若序列帧本身已包含完整摆动可设为 0.0）
@export var extra_swing_angle: float = 0.03
## 闪烁时灯光透明度下限与上限
@export var flicker_min_alpha: float = 0.08
@export var flicker_max_alpha: float = 0.85
## 闪烁频率（每秒明灭次数）
@export var flicker_frequency: float = 12.0
## 闪烁时灯光缩放轻微波动幅度
@export var flicker_scale_jitter: float = 0.06

@export_group("Cycle Durations & Pass Hazard")
## 正常亮灯持续时间（秒）
@export var normal_duration: float = 2.6
## 黑屏前的闪烁时长（秒，此阶段不可通过）
@export var pre_flicker_duration: float = 1.4
## 闪烁后黑屏安全窗口时长（秒，固定 2.0s 可按需微调；此阶段可安全通过）
@export var blackout_duration: float = 2.0
## 黑屏后再闪时长（秒，默认 1.0s 后恢复 NORMAL；此阶段不可通过）
@export var recover_flicker_duration: float = 1.0
## 玩家在不可通过阶段被拦截/命中后的冷却时间（秒）
@export var block_cooldown: float = 0.6

@onready var lamp_anim: AnimatedSprite2D = $LampAnim
@onready var light_sprite: Sprite2D = get_node_or_null("LightSprite")
@onready var pass_area: Area2D = $PassZoneArea

var _state: LanternState = LanternState.NORMAL
var _state_timer: float = 0.0
var _flicker_phase: float = 0.0
var _block_cooldown_timer: float = 0.0
var _players_in_zone: Array[Node] = []
var _base_light_scale: Vector2 = Vector2.ONE

func _ready() -> void:
	if is_instance_valid(light_sprite):
		_base_light_scale = light_sprite.scale

	if is_instance_valid(lamp_anim) and lamp_anim.sprite_frames != null:
		if lamp_anim.sprite_frames.has_animation(swing_anim_name):
			lamp_anim.play(swing_anim_name)
		else:
			lamp_anim.play()

	if is_instance_valid(pass_area):
		if not pass_area.body_entered.is_connected(_on_body_entered):
			pass_area.body_entered.connect(_on_body_entered)
		if not pass_area.body_exited.is_connected(_on_body_exited):
			pass_area.body_exited.connect(_on_body_exited)

	_enter_state(LanternState.NORMAL)

func _process(delta: float) -> void:
	if _block_cooldown_timer > 0.0:
		_block_cooldown_timer = maxf(_block_cooldown_timer - delta, 0.0)

	_state_timer -= delta
	if _state_timer <= 0.0:
		match _state:
			LanternState.NORMAL:
				_enter_state(LanternState.FLICKER_PRE)
			LanternState.FLICKER_PRE:
				_enter_state(LanternState.BLACKOUT)
			LanternState.BLACKOUT:
				_enter_state(LanternState.FLICKER_RECOVER)
			LanternState.FLICKER_RECOVER:
				_enter_state(LanternState.NORMAL)

	_update_visuals(delta)
	_check_players_in_zone()

## 仅在完全黑屏（熄灭）时允许安全通过；常亮与两次闪烁期间均不可通过
func is_safe_to_pass() -> bool:
	return _state == LanternState.BLACKOUT or _state == LanternState.FLICKER_RECOVER

func is_flickering() -> bool:
	return _state == LanternState.FLICKER_PRE or _state == LanternState.FLICKER_RECOVER

func _enter_state(new_state: LanternState) -> void:
	_state = new_state
	_flicker_phase = 0.0
	match _state:
		LanternState.NORMAL:
			_state_timer = normal_duration
		LanternState.FLICKER_PRE:
			_state_timer = pre_flicker_duration
		LanternState.BLACKOUT:
			_state_timer = blackout_duration
		LanternState.FLICKER_RECOVER:
			_state_timer = recover_flicker_duration

func _update_visuals(delta: float) -> void:
	if extra_swing_angle > 0.0 and is_instance_valid(lamp_anim):
		var swing_t: float = Time.get_ticks_msec() * 0.0022
		var angle: float = sin(swing_t) * extra_swing_angle
		lamp_anim.rotation = angle
		if is_instance_valid(light_sprite):
			light_sprite.rotation = angle

	if not is_instance_valid(light_sprite):
		return

	var c: Color = light_sprite.modulate
	match _state:
		LanternState.NORMAL:
			light_sprite.visible = true
			c.a = 1.0
			light_sprite.modulate = c
			light_sprite.scale = _base_light_scale
		LanternState.BLACKOUT:
			c.a = 0.0
			light_sprite.modulate = c
			light_sprite.visible = false
			light_sprite.scale = _base_light_scale
		LanternState.FLICKER_PRE, LanternState.FLICKER_RECOVER:
			light_sprite.visible = true
			_flicker_phase += delta * flicker_frequency * TAU
			var wave_a: float = sin(_flicker_phase)
			var wave_b: float = sin(_flicker_phase * 2.3 + 1.1)
			var combined: float = wave_a * 0.65 + wave_b * 0.35
			var norm: float = clampf((combined + 1.0) * 0.5, 0.0, 1.0)
			var stepped: float = pow(norm, 1.4)

			c.a = lerpf(flicker_min_alpha, flicker_max_alpha, stepped)
			light_sprite.modulate = c

			var scale_factor: float = 1.0 + sin(_flicker_phase * 1.7) * flicker_scale_jitter
			light_sprite.scale = _base_light_scale * scale_factor

func _check_players_in_zone() -> void:
	if is_safe_to_pass() or _block_cooldown_timer > 0.0:
		return

	for i in range(_players_in_zone.size() - 1, -1, -1):
		var player := _players_in_zone[i]
		if player == null or not is_instance_valid(player):
			_players_in_zone.remove_at(i)
			continue

		_on_player_blocked(player)
		_block_cooldown_timer = block_cooldown
		break

func _on_player_blocked(player: Node) -> void:
	print("吊灯未处于黑屏安全窗口（常亮或闪烁中），玩家被拦截/命中！")
	if player.has_method("on_lantern_blocked"):
		player.on_lantern_blocked()
	elif player.has_method("die"):
		player.die()

func _on_body_entered(body: Node) -> void:
	if body != null and is_instance_valid(body) and body.is_in_group("player"):
		if not _players_in_zone.has(body):
			_players_in_zone.append(body)
		if not is_safe_to_pass() and _block_cooldown_timer <= 0.0:
			_on_player_blocked(body)
			_block_cooldown_timer = block_cooldown

func _on_body_exited(body: Node) -> void:
	var idx := _players_in_zone.find(body)
	if idx != -1:
		_players_in_zone.remove_at(idx)
