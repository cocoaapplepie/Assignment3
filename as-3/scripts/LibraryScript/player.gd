extends CharacterBody2D

@onready var death_sfx: AudioStreamPlayer = $DeathSFX
@onready var checkpoint_sfx: AudioStreamPlayer = $CheckpointSFX
@onready var ride_sfx: AudioStreamPlayer = $RideSFX
@export var walk_speed = 150.0
@export var speed = 300.0
@export var move = 200.0
@export var control_guide: Control
@export var jump_velocity = -420.0
@export var gravity = 980.0
@onready var checkpoint_halo: Sprite2D = $Halo
var halo_base_scale: Vector2
var halo_tween: Tween


enum State { WALK_TO_BROOM, WAIT_FOR_SPACE, FLYING, DYING}
var current_state: State = State.WALK_TO_BROOM

var respawn_position: Vector2
var can_phase: bool = false

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var start_label: Label = $StartLabel

func _ready() -> void:
	respawn_position = global_position
	start_label.hide()
	if control_guide:
		control_guide.hide()
	if checkpoint_halo:
		halo_base_scale = checkpoint_halo.scale
		checkpoint_halo.hide()
	anim_sprite.animation = "walk"
	anim_sprite.stop()
	
func _physics_process(delta: float) -> void:
	match current_state:
		State.DYING:
			velocity = Vector2.ZERO
			move_and_slide()
		State.WALK_TO_BROOM:
			if not is_on_floor():
				velocity.y += gravity * delta
			
			if is_on_floor() and Input.is_action_just_pressed("ui_accept"):
				velocity.y = jump_velocity
			
			var x_direction = Input.get_axis("move_left", "move_right")
			velocity.x = walk_speed * x_direction
			
			if not is_on_floor():
				anim_sprite.stop()
				anim_sprite.frame = 1
			elif x_direction != 0:
				anim_sprite.flip_h = x_direction < 0
				anim_sprite.play("walk")
			else:
				anim_sprite.stop()
				anim_sprite.frame = 0
				
			move_and_slide()
			
		State.WAIT_FOR_SPACE:
			anim_sprite.play("fly")
			velocity = Vector2.ZERO
			move_and_slide()
			if Input.is_action_just_pressed("ui_accept"):
				current_state = State.FLYING
				start_label.hide()
				get_tree().call_group("resettable", "resume_moving")
				
		State.FLYING:
			velocity.x = speed
			var y_direction = Input.get_axis("move_up", "move_down")
			velocity.y = move * y_direction
			
			if y_direction < 0:
				anim_sprite.play("fly_up")
			elif y_direction > 0:
				anim_sprite.play("fly_down")
			else:
				anim_sprite.play("fly")
				
			move_and_slide()
			global_position.y = clamp(global_position.y, 30, 618)

func mount_broom() -> void:
	ride_sfx.play()
	if current_state == State.WALK_TO_BROOM:
		current_state = State.WAIT_FOR_SPACE
		respawn_position = global_position
		anim_sprite.flip_h = false
		anim_sprite.play("fly")
		start_label.show()
		if control_guide:
			control_guide.show()
		get_tree().call_group("resettable", "reset_and_pause")

func activate_phase() -> void:
	can_phase = true
	modulate.a = 0.5

func deactivate_phase() -> void:
	can_phase = false
	modulate.a = 1.0

func die() -> void:
	if current_state == State.DYING:
		return
		
	current_state = State.DYING
	velocity = Vector2.ZERO
	death_sfx.play()
	
	deactivate_phase()
	
	var tween = create_tween()
	for i in range(2):
		tween.tween_property(self, "modulate:a", 0.1, 0.1)
		tween.tween_property(self, "modulate:a", 1.0, 0.1)
	
	await tween.finished
	
	global_position = respawn_position
	current_state = State.WAIT_FOR_SPACE
	anim_sprite.play("fly")
	start_label.show()
	
	deactivate_phase()
	get_tree().call_group("potions", "reset_potion")
	get_tree().call_group("resettable", "reset_and_pause")

func play_checkpoint_effect() -> void:
	checkpoint_sfx.play()
	if not checkpoint_halo:
		return
		
	if halo_tween:
		halo_tween.kill()
		
	checkpoint_halo.scale = halo_base_scale * 0.5
	checkpoint_halo.modulate.a = 1.0
	checkpoint_halo.show()
	
	halo_tween = create_tween().set_parallel(true)
	halo_tween.tween_property(checkpoint_halo, "scale", halo_base_scale * 2.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	halo_tween.tween_property(checkpoint_halo, "modulate:a", 0.0, 0.65)
	
	halo_tween.chain().tween_callback(checkpoint_halo.hide)
