extends Node
## 全局状态与事件总线。
## 所有组件场景（钥匙 / 出口 / 画框 / HUD / 关卡）只通过这里的信号通信，
## 因此每个组件都能独立实例化、独立工作，不需要知道主场景脚本的存在。

signal keys_changed(collected: int, total: int)
signal player_died
signal level_completed
signal prompt_changed(text: String)
signal dialog_requested(speaker: String, lines: PackedStringArray)
signal dialog_closed

var total_keys: int = 0
var collected_keys: int = 0
var dialog_open: bool = false
## 当前对话的发起者（画框），离开交互范围时可据此自动关闭
var dialog_owner: Node = null

var _prompt_owner: Object = null

func begin_level(total: int) -> void:
	total_keys = total
	collected_keys = 0
	dialog_open = false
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

## 交互提示采用「持有者」机制：只有当前持有者可以清除提示，
## 避免钥匙与画框同时在范围内时提示闪烁。
func set_prompt(owner: Object, text: String) -> void:
	_prompt_owner = owner
	prompt_changed.emit(text)

func clear_prompt(owner: Object) -> void:
	if _prompt_owner == owner:
		_prompt_owner = null
		prompt_changed.emit("")

## owner 用于记录"这段对话是谁打开的"，画框离开交互范围时可以自动关闭自己的对话。
func request_dialog(speaker: String, lines: PackedStringArray, owner: Node = null) -> void:
	if dialog_open:
		return
	dialog_open = true
	dialog_owner = owner
	dialog_requested.emit(speaker, lines)

func close_dialog() -> void:
	if not dialog_open:
		return
	dialog_open = false
	dialog_owner = null
	dialog_closed.emit()
