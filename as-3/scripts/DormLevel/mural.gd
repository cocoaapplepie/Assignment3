extends Area2D

enum TotemType { LIGHT, WIND, EARTH }

@export var totem_type: TotemType = TotemType.LIGHT
@export var prompt_text: String = "Press [E] to inspect mural"
@export var speaker_name: String = ""
@export_multiline var dialog_text: String = ""

var _player_in_range: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_apply_default_totem_content()

func _apply_default_totem_content() -> void:
	# Fill default English text based on totem type if left empty in the Inspector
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
		# Toggle closed if this mural's dialog is already open; otherwise open it
		if gs.dialog_open and gs.dialog_owner == self:
			gs.close_dialog()
			gs.set_prompt(self, prompt_text)
		elif not gs.dialog_open:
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
	var gs := _get_game_state()
	if gs != null:
		gs.clear_prompt(self)
		# Automatically close dialog when the player walks away
		if gs.dialog_owner == self:
			gs.close_dialog()

func _is_player(body: Node) -> bool:
	return body != null and is_instance_valid(body) and (body.is_in_group("player") or body.name.to_lower().contains("player"))

func _get_game_state() -> Node:
	return get_tree().get_first_node_in_group("game_state")
