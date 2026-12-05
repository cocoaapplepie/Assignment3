extends CanvasLayer

@onready var progress_bar: TextureProgressBar = $VBoxContainer/ProgressBar
@onready var loading_label: Label = $VBoxContainer/LoadingLabel
@onready var witch_anim: AnimatedSprite2D = $VBoxContainer/WitchHolder/WitchAnim

var _target_path: String = ""
var _is_loading: bool = false
var _elapsed_time: float = 0.0
var _min_display_time: float = 3  # 最短显示时间（秒），防止一闪而过
var _base_witch_y: float = 0.0

func _ready() -> void:
	hide()
	set_process(false)
	if witch_anim:
		_base_witch_y = witch_anim.position.y

# 供外部传送门调用的入口函数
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
		witch_anim.play() # 确保骑扫帚动画开始播放
		
	# 发起后台多线程加载请求
	ResourceLoader.load_threaded_request(_target_path)
	set_process(true)

func _process(delta: float) -> void:
	if not _is_loading:
		return
		
	_elapsed_time += delta
	
	# 1. 让女巫在加载期间上下微微悬浮，增加飞行动感
	if witch_anim:
		witch_anim.position.y = _base_witch_y + sin(_elapsed_time * 5.0) * 5.0
		
	# 2. 让 "Loading..." 尾部的点动态变化
	var dot_count := int(_elapsed_time * 3.0) % 4
	loading_label.text = "Loading" + ".".repeat(dot_count)
	
	# 3. 获取真实后台加载进度 (0.0 ~ 1.0)
	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(_target_path, progress)
	
	var real_progress: float = progress[0] * 100.0 if progress.size() > 0 else 0.0
	var fake_progress: float = min((_elapsed_time / _min_display_time) * 100.0, 100.0)
	
	# 取真实进度与平滑动画进度的较小值，避免进度条瞬间跳满
	progress_bar.value = min(real_progress, fake_progress)
	
	# 4. 当真实资源加载完成，且最短展示时间已到，正式切换场景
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
