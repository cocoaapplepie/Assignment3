extends CanvasLayer

var _dialog_lock := 0.0

@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
@onready var key_label: Label = $Root/KeyUI/KeyLabel
@onready var prompt_label: Label = $Root/PromptUI/PromptLabel
@onready var prompt_icon: TextureRect = $Root/PromptUI/PromptIcon
@onready var dialog_panel: PanelContainer = $Root/DialogPanel
@onready var speaker_label: Label = $Root/DialogPanel/VBox/SpeakerLabel
@onready var body_label: RichTextLabel = $Root/DialogPanel/VBox/BodyLabel
@onready var complete_panel: PanelContainer = $Root/CompletePanel

func _ready() -> void:
	game_state.keys_changed.connect(_on_keys_changed)
	game_state.prompt_changed.connect(_on_prompt_changed)
	game_state.dialog_requested.connect(_on_dialog_requested)
	game_state.dialog_closed.connect(_on_dialog_closed)
	game_state.level_completed.connect(_on_level_completed)
	prompt_label.text = ""
	dialog_panel.visible = false
	complete_panel.visible = false
	_on_keys_changed(game_state.collected_keys, game_state.total_keys)

func _process(delta: float) -> void:
	_dialog_lock = maxf(_dialog_lock - delta, 0.0)

func _on_keys_changed(collected: int, total: int) -> void:
	key_label.text = "Key %d/%d" % [collected, total]
	if total > 0 and collected >= total:
		key_label.modulate = Color(0.65, 1.0, 0.70)
	else:
		key_label.modulate = Color(1, 1, 1)

func _on_prompt_changed(text: String) -> void:
	prompt_label.text = text
	var show := text != ""
	prompt_label.visible = show
	if prompt_icon != null:
		# 门未开的提示不显示图标
		prompt_icon.visible = show and not text.begins_with("Seal Not Broken")

func _on_dialog_requested(speaker: String, lines: PackedStringArray) -> void:
	speaker_label.text = speaker
	body_label.text = "\n".join(lines)
	dialog_panel.visible = true
	_dialog_lock = 0.25

func _on_dialog_closed() -> void:
	dialog_panel.visible = false

func _on_level_completed() -> void:
	# complete_panel.visible = true
	pass

func _unhandled_input(event: InputEvent) -> void:
	if not dialog_panel.visible or _dialog_lock > 0.0:
		return
	if event.is_action_pressed("interact"):
		game_state.close_dialog()
		get_viewport().set_input_as_handled()
