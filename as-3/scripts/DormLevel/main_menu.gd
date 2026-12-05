extends Control

@export var background_texture: Texture2D
@export var menu_bgm_stream: AudioStream

@onready var bg_rect: TextureRect = $Background
@onready var start_button: Button = $StartButton
@onready var continue_button: Button = $ContinueButton
@onready var quit_button: Button = $QuitButton
@onready var menu_bgm: AudioStreamPlayer = $MenuBGM

func _ready() -> void:
	get_tree().paused = false

	if is_instance_valid(bg_rect) and background_texture != null:
		bg_rect.texture = background_texture

	if is_instance_valid(start_button):
		start_button.pressed.connect(_on_start_pressed)

	if is_instance_valid(continue_button):
		continue_button.disabled = not GameManager.can_continue
		continue_button.pressed.connect(_on_continue_pressed)

	if is_instance_valid(quit_button):
		quit_button.pressed.connect(_on_quit_pressed)

	_setup_and_play_bgm()

func _setup_and_play_bgm() -> void:
	if not is_instance_valid(menu_bgm):
		return
	if menu_bgm_stream != null:
		menu_bgm.stream = menu_bgm_stream
	if menu_bgm.stream != null and not menu_bgm.playing:
		menu_bgm.play()

func _on_start_pressed() -> void:
	if is_instance_valid(menu_bgm):
		menu_bgm.stop()
	GameManager.start_new_game()

func _on_continue_pressed() -> void:
	if not GameManager.can_continue:
		return
	if is_instance_valid(menu_bgm):
		menu_bgm.stop()
	GameManager.continue_game()

func _on_quit_pressed() -> void:
	if is_instance_valid(menu_bgm):
		menu_bgm.stop()
	GameManager.quit_game()
