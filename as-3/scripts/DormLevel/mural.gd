extends Area2D

enum TotemType { LIGHT, WIND, EARTH }

@export var totem_type: TotemType = TotemType.LIGHT
@export var prompt_text: String = "Press [E] to inspect mural"
@export var speaker_name: String = ""
@export_multiline var dialog_text: String = ""

@export_group("GlowSprite Settings")
@export var glow_sprite: Sprite2D
@export var light_color: Color = Color(0.95, 0.85, 0.15, 0.2) # Light
@export var wind_color: Color = Color(0.15, 0.95, 0.55, 0.2) # Wind
@export var earth_color: Color = Color(0.95, 0.15, 0.25, 0.2) # Earth
@export var lit_alpha: float = 0.5
@export var fade_duration: float = 0.35

var _player_in_range: bool = false
var _glow_tween: Tween

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_apply_default_totem_content()
	_setup_glow_sprite()

func _setup_glow_sprite() -> void:
	if glow_sprite == null and has_node("GlowSprite"):
		glow_sprite = $GlowSprite
	if glow_sprite == null:
		return

	var c := _get_totem_color()
	c.a = 0.0
	glow_sprite.modulate = c
	glow_sprite.visible = false

func _get_totem_color() -> Color:
	match totem_type:
		TotemType.LIGHT:
			return light_color
		TotemType.WIND:
			return wind_color
		TotemType.EARTH:
			return earth_color
	return Color.WHITE

func _set_glow_active(active: bool) -> void:
	if glow_sprite == null:
		return

	if _glow_tween != null and _glow_tween.is_valid():
		_glow_tween.kill()

	var target := _get_totem_color()
	if active:
		glow_sprite.visible = true
		target.a = lit_alpha
	else:
		target.a = 0.0

	_glow_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_glow_tween.tween_property(glow_sprite, "modulate", target, fade_duration)
	if not active:
		_glow_tween.finished.connect(func() -> void:
			if is_instance_valid(glow_sprite) and glow_sprite.modulate.a <= 0.01:
				glow_sprite.visible = false
		, CONNECT_ONE_SHOT)

func _apply_default_totem_content() -> void:
	if not dialog_text.is_empty():
		return
	match totem_type:
		TotemType.LIGHT:
			if speaker_name.is_empty():
				speaker_name = "Totem of Light"
			dialog_text = "A beam of light pierces the darkness on the wall. Where light shines, shadows cannot hide."
		TotemType.WIND:
			if speaker_name.is_empty():
				speaker_name = "Totem of Wind"
			dialog_text = "Updrafts lifting a traveler are carved into the stone. Ride the wind and leap across chasms and high walls."
		TotemType.EARTH:
			if speaker_name.is_empty():
				speaker_name = "Totem of Earth"
			dialog_text = "Suspended boulders and glowing runes pull toward one another. Command the earth and gravity to invert the world and walk along walls."

func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range:
		return
	if event.is_action_pressed("interact"):
		var gs := _get_game_state()
		if gs == null:
			return
		# 再次按 E：关闭弹窗并关掉灯光
		if gs.dialog_open and gs.dialog_owner == self:
			gs.close_dialog()
			_set_glow_active(false)
			gs.set_prompt(self, prompt_text)
		# 首次按 E：点亮对应颜色灯光并弹出提示框
		elif not gs.dialog_open:
			_set_glow_active(true)
			gs.clear_prompt(self)
			var payload := PackedStringArray([dialog_text])
			gs.request_dialog(speaker_name, payload, self)
		get_viewport().set_input_as_handled()

func _on_body_entered(body: Node) -> void:
	if not _is_player(body):
		return
	_player_in_range = true
	var gs := _get_game_state()
	if gs != null and not gs.dialog_open:
		gs.set_prompt(self, prompt_text)

func _on_body_exited(body: Node) -> void:
	if not _is_player(body):
		return
	_player_in_range = false
	# 离开碰撞区域时无条件关掉灯光
	_set_glow_active(false)
	var gs := _get_game_state()
	if gs != null:
		gs.clear_prompt(self)
		if gs.dialog_owner == self:
			gs.close_dialog()

func _is_player(body: Node) -> bool:
	return body != null and is_instance_valid(body) and (body.is_in_group("player") or body.name.to_lower().contains("player"))

func _get_game_state() -> Node:
	return get_tree().get_first_node_in_group("game_state")
