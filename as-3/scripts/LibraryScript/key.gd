extends Area2D
@onready var glow: Sprite2D = $aura


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if glow:
		var base_scale: Vector2 = glow.scale
		var tween = create_tween().set_loops()
		tween.tween_property(glow, "scale", base_scale * 1.05, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(glow, "scale", base_scale * 0.95, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
