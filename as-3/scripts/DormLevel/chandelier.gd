extends Node2D

enum LanternState { NORMAL, FLICKER_PRE, BLACKOUT, FLICKER_RECOVER }

@export_group("Swing & Light Visuals")
## 摇晃动画名称（需与 AnimatedSprite2D 的 SpriteFrames 动画名一致）
@export var swing_anim_name: StringName = &"default"
## 随序列帧摆动的附加角度幅度（弧度；若序列帧本身已包含完整摆动可设为 0.0）
@export var extra_swing_angle: float = 0.03
## 闪烁时灯光透明度下限与上限
@export var flicker_min_alpha: float = 0.08
@export var flicker_max_alpha: float = 0.5
## 闪烁频率（每秒明灭次数）
@export var flicker_frequency: float = 3.0
## 闪烁时灯光缩放轻微波动幅度
@export var flicker_scale_jitter: float = 0.08

@export_group("Cycle Durations & Pass Hazard")
## 正常亮灯持续时间（秒，不可通过）
@export var normal_duration: float = 4.0
## 黑屏前的闪烁时长（秒，不可通过）
@export var pre_flicker_duration: float = 0.5
## 闪烁后黑屏安全窗口时长（秒，仅此阶段可安全通过）
@export var blackout_duration: float = 2.0
## 黑屏后再闪时长（秒，恢复 NORMAL 前的闪烁，不可通过）
@export var recover_flicker_duration: float = 1.5
## 玩家在不可通过阶段被拦截/命中后的冷却时间（秒）
@export var block_cooldown: float = 0.6

@export_group("Flicker SFX")
## 灯闪烁时播放的音效（电流滋滋声、灯火噼啪声等）
@export var flicker_sfx: AudioStream
## 闪烁期间循环播放（音效比闪烁短时会自动重播）；false 则每次闪烁只播一次
@export var loop_during_flicker: bool = true
## 黑屏前的闪烁是否发声
@export var sfx_on_pre_flicker: bool = true
## 恢复前的闪烁是否发声
@export var sfx_on_recover_flicker: bool = true
## true：只有玩家靠近才听得到，音量随距离变化；false：始终以最大音量播放
@export var require_proximity: bool = true
## 刚好进入可听距离时的音量（dB）
@export var min_volume_db: float = -24.0
## 贴近吊灯时的音量（dB）
@export var max_volume_db: float = -4.0
## 能听到声音的最大距离（像素）
@export var audible_distance: float = 320.0
## 每次开始闪烁时的随机音高幅度（0 = 不随机），让多次闪烁听起来不那么重复
@export var pitch_random_range: float = 0.08
## 可选：手动指定 AudioStreamPlayer（推荐）或 AudioStreamPlayer2D；留空则自动查找或创建
@export var sfx_player: Node

@onready var lamp_anim: AnimatedSprite2D = $LampAnim
@onready var light_sprite: Sprite2D = get_node_or_null("LightSprite")
@onready var pass_area: Area2D = $PassZoneArea

var _state: LanternState = LanternState.NORMAL
var _state_timer: float = 0.0
var _flicker_phase: float = 0.0
var _block_cooldown_timer: float = 0.0
var _players_in_zone: Array[Node] = []
var _base_light_scale: Vector2 = Vector2.ONE
var _sfx_played_this_flicker: bool = false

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

	_setup_sfx_player()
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
	_update_flicker_audio()   # 放在状态切换之后，切换当帧就能起音/停音
	_check_players_in_zone()

## 仅在完全黑屏（熄灭）时允许安全通过
func is_safe_to_pass() -> bool:
	return _state == LanternState.BLACKOUT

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
	_on_audio_state_changed()

# ---------------- 视觉 ----------------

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

# ---------------- 闪烁音效 ----------------

func _is_audio_player(n: Node) -> bool:
	return is_instance_valid(n) and (n is AudioStreamPlayer or n is AudioStreamPlayer2D)

func _setup_sfx_player() -> void:
	if not _is_audio_player(sfx_player):
		sfx_player = get_node_or_null("FlickerAudio")
	if not _is_audio_player(sfx_player):
		# 音量由脚本按距离计算，用普通播放器，避免 2D 播放器再衰减一次
		var p := AudioStreamPlayer.new()
		p.name = "FlickerAudio"
		add_child(p)
		sfx_player = p

	var player = sfx_player   # 不标类型：两种播放器都有 stream / volume_db / play()
	player.stream = flicker_sfx
	player.volume_db = min_volume_db
	player.autoplay = false
	if sfx_player is AudioStreamPlayer2D:
		(sfx_player as AudioStreamPlayer2D).max_distance = maxf(audible_distance, 1.0)

## 当前阶段是否应该发声
func _should_flicker_sfx_play() -> bool:
	match _state:
		LanternState.FLICKER_PRE:
			return sfx_on_pre_flicker
		LanternState.FLICKER_RECOVER:
			return sfx_on_recover_flicker
	return false

## 每次切换状态时调用：进入闪烁就重置并准备起音，离开闪烁就立即停止
func _on_audio_state_changed() -> void:
	if not _is_audio_player(sfx_player):
		return
	var player = sfx_player

	if player.playing:
		player.stop()
	_sfx_played_this_flicker = false

	if _should_flicker_sfx_play() and pitch_random_range > 0.0:
		player.pitch_scale = 1.0 + randf_range(-pitch_random_range, pitch_random_range)

func _update_flicker_audio() -> void:
	if flicker_sfx == null or not _is_audio_player(sfx_player):
		return
	if not _should_flicker_sfx_play():
		return

	var player = sfx_player

	var target_db: float = max_volume_db
	if require_proximity:
		var dist: float = _nearest_player_distance()
		if dist > audible_distance:
			# 玩家不在可听范围内：不播放（单次模式下，玩家在闪烁期间走近仍能听到一次）
			if player.playing:
				player.stop()
			return
		var closeness: float = clampf(1.0 - dist / maxf(audible_distance, 1.0), 0.0, 1.0)
		target_db = lerpf(min_volume_db, max_volume_db, closeness)

	if player.stream != flicker_sfx:
		player.stream = flicker_sfx
	if absf(player.volume_db - target_db) > 0.05:
		player.volume_db = target_db

	if not player.playing:
		if loop_during_flicker or not _sfx_played_this_flicker:
			player.play()
			_sfx_played_this_flicker = true

## 返回最近玩家的距离；没有玩家时返回 INF
func _nearest_player_distance() -> float:
	var best: float = INF
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and p is Node2D:   # 先检查有效性，再用 is
			best = minf(best, global_position.distance_to((p as Node2D).global_position))
	return best

# ---------------- 通过判定 ----------------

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
