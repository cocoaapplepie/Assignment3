extends Area2D

enum TotemType { LIGHT, WIND, EARTH }

@export var totem_type: TotemType = TotemType.LIGHT
@export var prompt_text: String = "Press [E] to inspect mural"
@export var speaker_name: String = ""
@export_multiline var dialog_text: String = ""

@export_group("Interaction SFX")
## 按 E 打开壁画弹窗时播放的音效
@export var interact_sfx: AudioStream
## 音效音量（dB）
@export var sfx_volume_db: float = -5.0
## 可选：手动指定 AudioStreamPlayer 节点（留空则自动查找或创建）
@export var sfx_player: AudioStreamPlayer

@export_group("Prompt Settings (Manual Supported)")
## 勾选后：完全使用你在编辑器里摆好的位置、大小、字体与样式，脚本不覆盖 position 与字号
@export var manual_prompt_mode: bool = true
## 手动指定提示 Label 节点（留空则自动查找子节点 PromptLabel）
@export var prompt_label: Label
## 仅在 manual_prompt_mode = false 时生效：相对壁画中心的基准偏移
@export var prompt_offset: Vector2 = Vector2.ZERO
## 仅在 manual_prompt_mode = false 时生效：自动创建的字号
@export var prompt_font_size: int = 16
## 上下浮动幅度（像素，设为 0 则不浮动）
@export var float_amplitude: float = 6.0
## 上下浮动速度（每秒周期数）
@export var float_speed: float = 2.5

@export_group("Custom Dialog Box")
## 拖入你在编辑器里手动做好背景/样式的对话框节点（Control / PanelContainer / TextureRect 等）
@export var dialog_box: Control
## 对话框内显示说话人/壁画名的 Label（可选）
@export var speaker_label: Label
## 对话框内显示正文的 Label（可选）
@export var body_label: Label
## 对话框内显示正文的 RichTextLabel（可选，与 body_label 二选一或同时填写）
@export var body_rich_label: RichTextLabel
## 标题字体大小（可选，<= 0 则保持节点原有字号）
@export var speaker_font_size: int = 26
## 正文字体大小（可选，<= 0 则保持节点原有字号）
@export var body_font_size: int = 16

@export_group("GlowSprite Settings")
@export var glow_sprite: Sprite2D
@export var light_color: Color = Color(0.95, 0.85, 0.15, 0.2) # Light
@export var wind_color: Color = Color(0.15, 0.95, 0.55, 0.2) # Wind
@export var earth_color: Color = Color(0.95, 0.15, 0.25, 0.2) # Earth
@export var lit_alpha: float = 0.5
@export var fade_duration: float = 0.35

var _player_in_range: bool = false
var _dialog_visible: bool = false
var _float_time: float = 0.0
var _base_prompt_pos: Vector2 = Vector2.ZERO
var _glow_tween: Tween

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

	_apply_default_totem_content()
	_setup_sfx_player()
	_setup_prompt_label()
	_setup_dialog_box()
	_setup_glow_sprite()

func _process(delta: float) -> void:
	if float_amplitude <= 0.0:
		return
	if not _player_in_range or _dialog_visible or not is_instance_valid(prompt_label) or not prompt_label.visible:
		return

	_float_time += delta * float_speed * TAU
	var y_offset := sin(_float_time) * float_amplitude
	if manual_prompt_mode:
		prompt_label.position = _base_prompt_pos + Vector2(0.0, y_offset)
	else:
		prompt_label.reset_size()
		prompt_label.position = prompt_offset + Vector2(0.0, y_offset) - prompt_label.size * 0.5

func _setup_sfx_player() -> void:
	if sfx_player == null:
		sfx_player = get_node_or_null("AudioStreamPlayer") as AudioStreamPlayer
	if sfx_player == null:
		sfx_player = get_node_or_null("SFXPlayer") as AudioStreamPlayer
	if not is_instance_valid(sfx_player):
		sfx_player = AudioStreamPlayer.new()
		sfx_player.name = "AudioStreamPlayer"
		add_child(sfx_player)
	sfx_player.volume_db = sfx_volume_db

func _play_interact_sfx() -> void:
	if interact_sfx == null:
		return
	if not is_instance_valid(sfx_player):
		_setup_sfx_player()
	sfx_player.volume_db = sfx_volume_db
	sfx_player.stream = interact_sfx
	sfx_player.play()

func _setup_prompt_label() -> void:
	if prompt_label == null:
		prompt_label = get_node_or_null("PromptLabel") as Label

	if not is_instance_valid(prompt_label):
		if manual_prompt_mode:
			return
		prompt_label = Label.new()
		prompt_label.name = "PromptLabel"
		prompt_label.add_theme_font_size_override("font_size", prompt_font_size)
		add_child(prompt_label)

	if not prompt_text.is_empty():
		prompt_label.text = prompt_text

	if manual_prompt_mode:
		_base_prompt_pos = prompt_label.position
	else:
		prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		prompt_label.reset_size()
		prompt_label.position = prompt_offset - prompt_label.size * 0.5

	prompt_label.visible = false

func _show_prompt() -> void:
	if not is_instance_valid(prompt_label):
		return
	if not prompt_text.is_empty():
		prompt_label.text = prompt_text
	_float_time = 0.0
	if manual_prompt_mode:
		prompt_label.position = _base_prompt_pos
	else:
		prompt_label.reset_size()
		prompt_label.position = prompt_offset - prompt_label.size * 0.5
	prompt_label.visible = true

func _hide_prompt() -> void:
	if not is_instance_valid(prompt_label):
		return
	prompt_label.visible = false
	if manual_prompt_mode:
		prompt_label.position = _base_prompt_pos

func _setup_dialog_box() -> void:
	if is_instance_valid(dialog_box):
		dialog_box.visible = false
		if speaker_label == null:
			speaker_label = dialog_box.find_child("SpeakerLabel", true, false) as Label
		if body_label == null:
			body_label = dialog_box.find_child("BodyLabel", true, false) as Label
		if body_rich_label == null:
			body_rich_label = dialog_box.find_child("BodyRichLabel", true, false) as RichTextLabel

	if is_instance_valid(body_label):
		body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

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
			dialog_text = "Where light shines, shadows cannot hide."
		TotemType.WIND:
			if speaker_name.is_empty():
				speaker_name = "Totem of Wind"
			dialog_text = "Ride the wind and leap across chasms and high walls."
		TotemType.EARTH:
			if speaker_name.is_empty():
				speaker_name = "Totem of Earth"
			dialog_text = "Command the earth and gravity to invert the world and walk along walls."

func _open_custom_dialog() -> void:
	_dialog_visible = true
	_hide_prompt()
	_set_glow_active(true)
	_play_interact_sfx()

	if is_instance_valid(dialog_box):
		if is_instance_valid(speaker_label):
			speaker_label.text = speaker_name
			if speaker_font_size > 0:
				speaker_label.add_theme_font_size_override("font_size", speaker_font_size)
		if is_instance_valid(body_label):
			body_label.text = dialog_text
			body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if body_font_size > 0:
				body_label.add_theme_font_size_override("font_size", body_font_size)
		if is_instance_valid(body_rich_label):
			body_rich_label.text = dialog_text
		dialog_box.visible = true

func _close_custom_dialog() -> void:
	_dialog_visible = false
	_set_glow_active(false)

	if is_instance_valid(dialog_box):
		dialog_box.visible = false
	if _player_in_range:
		_show_prompt()

func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range:
		return
	if event.is_action_pressed("interact"):
		if _dialog_visible:
			_close_custom_dialog()
		else:
			_open_custom_dialog()
		get_viewport().set_input_as_handled()

func _on_body_entered(body: Node) -> void:
	if not _is_player(body):
		return
	_player_in_range = true
	if not _dialog_visible:
		_show_prompt()

func _on_body_exited(body: Node) -> void:
	if not _is_player(body):
		return
	_player_in_range = false
	_dialog_visible = false
	_set_glow_active(false)
	_hide_prompt()
	if is_instance_valid(dialog_box):
		dialog_box.visible = false

func _is_player(body: Node) -> bool:
	return body != null and is_instance_valid(body) and (body.is_in_group("player") or body.name.to_lower().contains("player"))
