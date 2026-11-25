extends Node

signal keys_changed(collected: int, total: int)
signal player_died
signal level_completed
signal prompt_changed(text: String)
signal dialog_requested(speaker: String, lines: PackedStringArray)
signal dialog_closed

var total_keys: int = 0
var collected_keys: int = 0
var dialog_open: bool = false
var dialog_owner: Node = null

var _prompt_owner: Object = null

func _ready() -> void:
	if not is_in_group("game_state"):
		add_to_group("game_state")

func begin_level(total: int) -> void:
	total_keys = total
	collected_keys = 0
	dialog_open = false
	dialog_owner = null
	_prompt_owner = null
	prompt_changed.emit("")
	keys_changed.emit(collected_keys, total_keys)

func collect_key() -> void:
	if total_keys > 0 and collected_keys >= total_keys:
		return
	collected_keys += 1
	keys_changed.emit(collected_keys, total_keys)

func reset_progress() -> void:
	collected_keys = 0
	keys_changed.emit(collected_keys, total_keys)

func has_all_keys() -> bool:
	return total_keys > 0 and collected_keys >= total_keys

func kill_player() -> void:
	player_died.emit()

func complete_level() -> void:
	level_completed.emit()

func set_prompt(dialog_requester: Object, text: String) -> void:
	_prompt_owner = dialog_requester
	prompt_changed.emit(text)

func clear_prompt(dialog_requester: Object) -> void:
	if _prompt_owner == dialog_requester:
		_prompt_owner = null
		prompt_changed.emit("")

func request_dialog(speaker: String, lines: PackedStringArray, dialog_requester: Node = null) -> void:
	if dialog_open:
		return
	dialog_open = true
	dialog_owner = dialog_requester
	dialog_requested.emit(speaker, lines)

func close_dialog() -> void:
	if not dialog_open:
		return
	dialog_open = false
	dialog_owner = null
	dialog_closed.emit()
