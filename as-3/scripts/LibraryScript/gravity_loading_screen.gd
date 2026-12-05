extends CanvasLayer

@onready var progress_bar: TextureProgressBar = $VBoxContainer/ProgressBar
@onready var loading_label: Label = $VBoxContainer/LoadingLabel
@onready var witch_anim: AnimatedSprite2D = $VBoxContainer/WitchHolder/WitchAnim

var _target_path: String = ""
var _is_loading: bool = false
var _elapsed_time: float = 0.0
var _min_display_time: float = 3.5  # 稍微延长到 2 秒，让玩家看清两三次重力翻转

# 重力翻转动画参数
var _flip_timer: float = 0.0
var _is_ceiling: bool = false
const FLOOR_Y: float = 160.5
const CEILING_Y: float = 56.5

func _ready() -> void:
	hide()
	set_process(false)

func load_scene(target_path: String) -> void:
	if _is_loading or target_path.is_empty():
		return
		
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	
	_target_path = target_path
	_is_loading = true
	_elapsed_time = 0.0
	_flip_timer = 0.0
	_is_ceiling = false
	progress_bar.value = 0.0
	loading_label.text = "Loading..."
	
	show()
	if witch_anim:
		witch_anim.flip_v = false
		witch_anim.position.y = FLOOR_Y
		witch_anim.play("default")
		
	ResourceLoader.load_threaded_request(_target_path)
	set_process(true)

func _process(delta: float) -> void:
	if not _is_loading:
		return
		
	_elapsed_time += delta
	_flip_timer += delta
	
	# 1. 每隔 0.55 秒触发一次重力反转：小人上下倒置并迅速吸向另一侧平台
	if _flip_timer >= 0.7:
		_flip_timer = 0.0
		_is_ceiling = not _is_ceiling
		if witch_anim:
			witch_anim.flip_v = _is_ceiling
			var target_y := CEILING_Y if _is_ceiling else FLOOR_Y
			var flip_tween := create_tween()
			flip_tween.tween_property(witch_anim, "position:y", target_y, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			
	# 2. 动态省略号
	var dot_count := int(_elapsed_time * 3.0) % 4
	loading_label.text = "Loading" + ".".repeat(dot_count)
	
	# 3. 进度条更新
	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(_target_path, progress)
	var real_progress: float = progress[0] * 100.0 if progress.size() > 0 else 0.0
	var fake_progress: float = min((_elapsed_time / _min_display_time) * 100.0, 100.0)
	progress_bar.value = min(real_progress, fake_progress)
	
	# 4. 加载完成切换场景
	if status == ResourceLoader.THREAD_LOAD_LOADED and _elapsed_time >= _min_display_time:
		progress_bar.value = 100.0
		_is_loading = false
		set_process(false)
		
		var packed_scene := ResourceLoader.load_threaded_get(_target_path) as PackedScene
		if packed_scene:
			get_tree().change_scene_to_packed(packed_scene)
		hide()
		
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
	elif status == ResourceLoader.THREAD_LOAD_FAILED:
		push_error("GravityLoadingScreen: 场景加载失败 -> " + _target_path)
		_is_loading = false
		set_process(false)
		hide()
		
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
