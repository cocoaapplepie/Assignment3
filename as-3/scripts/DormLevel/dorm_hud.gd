extends CanvasLayer

@onready var prompt_label: Label = get_node_or_null("PromptLabel") as Label
@onready var dialog_panel: Control = get_node_or_null("DialogPanel") as Control
@onready var speaker_label: Label = get_node_or_null("DialogPanel/MarginContainer/VBoxContainer/SpeakerLabel") as Label
@onready var body_label: Label = get_node_or_null("DialogPanel/MarginContainer/VBoxContainer/BodyLabel") as Label
@onready var hint_label: Label = get_node_or_null("DialogPanel/MarginContainer/VBoxContainer/HintLabel") as Label

var _game_state: Node = null
var _lines: PackedStringArray = PackedStringArray()
var _line_index: int = 0

func _ready() -> void:
	if dialog_panel != null:
		dialog_panel.visible = false
	if prompt_label != null:
		prompt_label.text = ""
		prompt_label.visible = false

	_game_state = get_tree().get_first_node_in_group("game_state")
	if not is_instance_valid(_game_state):
		push_warning("HUD: game_state Not Found")
		return

	if _game_state.has_signal("prompt_changed") and not _game_state.prompt_changed.is_connected(_on_prompt_changed):
		_game_state.prompt_changed.connect(_on_prompt_changed)
	if _game_state.has_signal("dialog_requested") and not _game_state.dialog_requested.is_connected(_on_dialog_requested):
		_game_state.dialog_requested.connect(_on_dialog_requested)
	if _game_state.has_signal("dialog_closed") and not _game_state.dialog_closed.is_connected(_on_dialog_closed):
		_game_state.dialog_closed.connect(_on_dialog_closed)

func _unhandled_input(event: InputEvent) -> void:
	if dialog_panel == null or not dialog_panel.visible:
		return
	if event.is_action_pressed("interact"):
		_advance_or_close()
		get_viewport().set_input_as_handled()

func _on_prompt_changed(text: String) -> void:
	if prompt_label == null:
		return
	prompt_label.text = text
	prompt_label.visible = not text.is_empty() and (dialog_panel == null or not dialog_panel.visible)

func _on_dialog_requested(speaker: String, lines: PackedStringArray) -> void:
	_lines = lines
	_line_index = 0

	if speaker_label != null:
		speaker_label.text = speaker
	if prompt_label != null:
		prompt_label.visible = false
	if dialog_panel != null:
		dialog_panel.visible = true

	_refresh_page()

func _refresh_page() -> void:
	if body_label == null:
		return
	if _lines.is_empty():
		body_label.text = ""
	else:
		_line_index = clampi(_line_index, 0, _lines.size() - 1)
		body_label.text = _lines[_line_index]

	if hint_label != null:
			hint_label.text = "[E] Close"

func _advance_or_close() -> void:
	if _line_index < _lines.size() - 1:
		_line_index += 1
		_refresh_page()
		return

	if is_instance_valid(_game_state) and _game_state.has_method("close_dialog"):
		_game_state.close_dialog()
	else:
		_on_dialog_closed()

func _on_dialog_closed() -> void:
	_lines = PackedStringArray()
	_line_index = 0
	if dialog_panel != null:
		dialog_panel.visible = false
