extends Node2D

@export_group("Moon Light Visual & Sync")
@export var min_alpha: float = 0.65
@export var max_alpha: float = 1.0
@export var pulse_speed: float = 2.0
@export_range(0.0, 0.5, 0.01) var min_lethal_alpha: float = 0.05
@export_range(0.5, 1.0, 0.01) var full_hide_threshold: float = 0.99

@export_group("Window & Detection Settings")
@export var cloud_layer: Node2D
@export var window_open_area: Area2D
@export_flags_2d_physics var detection_mask: int = 0
@export var expose_grace_time: float = 0.12

@export_group("Proximity SFX")
@export var proximity_sfx: AudioStream
@export var loop_while_near: bool = true
@export var min_volume_db: float = -24.0
@export var max_volume_db: float = -4.0
@export var audible_distance: float = 360.0
@export var proximity_audio: Node

@onready var raycast: RayCast2D = $RayCast2D
@onready var moon_light: Sprite2D = get_node_or_null("MoonLight")

var _player_in_window: CharacterBody2D = null
var _pulse_time: float = 0.0
var _exposed_timer: float = 0.0
var _triggered_death: bool = false
var _one_shot_played_in_range: bool = false

func _ready() -> void:
	if moon_light == null:
		moon_light = get_node_or_null("MoonGlow") as Sprite2D

	if cloud_layer == null:
		cloud_layer = get_node_or_null("../Clouds/CloudLayer") as Node2D
		if cloud_layer == null and get_parent() != null:
			cloud_layer = get_parent().find_child("CloudLayer", true, false) as Node2D

	if window_open_area == null:
		window_open_area = get_node_or_null("../WindowOpenArea") as Area2D
		if window_open_area == null and get_parent() != null:
			window_open_area = get_parent().get_node_or_null("WindowOpenArea") as Area2D

	if detection_mask != 0 and is_instance_valid(raycast):
		raycast.collision_mask = detection_mask
	if is_instance_valid(raycast):
		raycast.enabled = true

	if is_instance_valid(window_open_area):
		if not window_open_area.body_entered.is_connected(_on_window_body_entered):
			window_open_area.body_entered.connect(_on_window_body_entered)
		if not window_open_area.body_exited.is_connected(_on_window_body_exited):
			window_open_area.body_exited.connect(_on_window_body_exited)

	_setup_proximity_audio()

func _process(_delta: float) -> void:
	_update_proximity_audio()

func _physics_process(delta: float) -> void:
	# 1. CloudLayer
	var hide_factor: float = 0.0
	if is_instance_valid(cloud_layer) and cloud_layer.has_method("get_light_hide_factor"):
		var raw_factor: Variant = cloud_layer.call("get_light_hide_factor")
		if raw_factor is float or raw_factor is int:
			hide_factor = clampf(float(raw_factor), 0.0, 1.0)

	# 2. Caculate Visibility
	_pulse_time += delta * pulse_speed
	var wave: float = (sin(_pulse_time) + 1.0) * 0.5
	var base_alpha: float = lerpf(min_alpha, max_alpha, wave)
	var final_alpha: float = 0.0 if hide_factor >= full_hide_threshold else base_alpha * (1.0 - hide_factor)

	var light_is_visible: bool = final_alpha > min_lethal_alpha
	if is_instance_valid(moon_light):
		var c: Color = moon_light.modulate
		c.a = final_alpha
		moon_light.modulate = c
		moon_light.visible = light_is_visible

	if _triggered_death or not light_is_visible or _player_in_window == null or not is_instance_valid(_player_in_window):
		_exposed_timer = 0.0
		return

	if not is_instance_valid(raycast):
		return

	var target_world_pos: Vector2 = _player_in_window.global_position + Vector2(0.0, -12.0)
	raycast.target_position = raycast.to_local(target_world_pos)
	raycast.force_raycast_update()

	var is_exposed: bool = false
	if raycast.is_colliding():
		var collider := raycast.get_collider() as Node
		if collider != null and collider.is_in_group("player"):
			is_exposed = true

	if is_exposed:
		_exposed_timer += delta
		if _exposed_timer >= expose_grace_time:
			_triggered_death = true
			print("灯光可见且无云朵遮挡，触发死亡！")
			if _player_in_window.has_method("die"):
				_player_in_window.die()
	else:
		_exposed_timer = 0.0

func _is_audio_player(n: Node) -> bool:
	return is_instance_valid(n) and (n is AudioStreamPlayer or n is AudioStreamPlayer2D)

func _setup_proximity_audio() -> void:
	if not _is_audio_player(proximity_audio):
		proximity_audio = get_node_or_null("ProximityAudio")
	if not _is_audio_player(proximity_audio):
		var p := AudioStreamPlayer.new()
		p.name = "ProximityAudio"
		add_child(p)
		proximity_audio = p

	var player = proximity_audio  
	player.stream = proximity_sfx
	player.volume_db = min_volume_db
	player.autoplay = false
	if proximity_audio is AudioStreamPlayer2D:
		(proximity_audio as AudioStreamPlayer2D).max_distance = maxf(audible_distance, 1.0)

func _update_proximity_audio() -> void:
	if proximity_sfx == null or not _is_audio_player(proximity_audio):
		return

	var player := proximity_audio as AudioStreamPlayer
	if player == null:
		return

	if proximity_audio is AudioStreamPlayer2D:
		var p2d_node := proximity_audio as AudioStreamPlayer2D
		p2d_node.max_distance = maxf(audible_distance, 1.0)

	var nearby_player := _find_player_within_audible_distance()
	if nearby_player != null:
		var dist: float = global_position.distance_to(nearby_player.global_position)
		var closeness: float = clampf(1.0 - (dist / maxf(audible_distance, 1.0)), 0.0, 1.0)
		var target_db: float = lerpf(min_volume_db, max_volume_db, closeness)

		if not loop_while_near and _one_shot_played_in_range:
			return

		if player.stream != proximity_sfx:
			player.stream = proximity_sfx
		if absf(player.volume_db - target_db) > 0.05:
			player.volume_db = target_db
		if not player.playing:
			player.play()
			_one_shot_played_in_range = true
	else:
		_one_shot_played_in_range = false
		if loop_while_near and player.playing:
			player.stop()

func _find_player_within_audible_distance() -> Node2D:
	if _player_in_window != null and is_instance_valid(_player_in_window):
		if global_position.distance_to(_player_in_window.global_position) <= audible_distance:
			return _player_in_window

	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if p is Node2D and is_instance_valid(p):
			var p2d := p as Node2D
			if global_position.distance_to(p2d.global_position) <= audible_distance:
				return p2d
	return null

func _on_window_body_entered(body: Node) -> void:
	if body != null and is_instance_valid(body) and body.is_in_group("player") and body is CharacterBody2D:
		_player_in_window = body as CharacterBody2D
		_exposed_timer = 0.0

func _on_window_body_exited(body: Node) -> void:
	if body == _player_in_window:
		_player_in_window = null
		_exposed_timer = 0.0
