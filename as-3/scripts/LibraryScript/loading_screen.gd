extends CanvasLayer

@onready var progress_bar: TextureProgressBar = $VBoxContainer/ProgressBar
@onready var loading_label: Label = $VBoxContainer/LoadingLabel
@onready var witch_anim: AnimatedSprite2D = $VBoxContainer/WitchHolder/WitchAnim

var _target_path: String = ""
var _is_loading: bool = false
var _elapsed_time: float = 0.0
var _min_display_time: float = 3
var _base_witch_y: float = 0.0

func _ready() -> void:
	hide()
	set_process(false)
	if witch_anim:
		_base_witch_y = witch_anim.position.y

func load_scene(target_path: String) -> void:
	if _is_loading or target_path.is_empty():
		return
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	
	_target_path = target_path
	_is_loading = true
	_elapsed_time = 0.0
	progress_bar.value = 0.0
	loading_label.text = "Loading..."
	
	show()
	if witch_anim:
		witch_anim.play()
		
	ResourceLoader.load_threaded_request(_target_path)
	set_process(true)

func _process(delta: float) -> void:
	if not _is_loading:
		return
		
	_elapsed_time += delta
	
	if witch_anim:
		witch_anim.position.y = _base_witch_y + sin(_elapsed_time * 5.0) * 5.0
		
	var dot_count := int(_elapsed_time * 3.0) % 4
	loading_label.text = "Loading" + ".".repeat(dot_count)
	
	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(_target_path, progress)
	
	var real_progress: float = progress[0] * 100.0 if progress.size() > 0 else 0.0
	var fake_progress: float = min((_elapsed_time / _min_display_time) * 100.0, 100.0)
	
	progress_bar.value = min(real_progress, fake_progress)
	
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
		push_error("LoadingScreen: 场景加载失败 -> " + _target_path)
		_is_loading = false
		set_process(false)
		hide()
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
