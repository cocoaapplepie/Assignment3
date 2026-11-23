extends CharacterBody2D
## 玩家：马里奥式左右移动 + 跳跃，外加「定向重力」魔杖。
##
## 魔杖交互是一个显式状态机（见 WandState）：
##   IDLE   —— 未按左键：虚线隐藏，不发射。
##   AIMING —— 按住左键：每帧刷新虚线预览，绝不产生位移。
##   松开左键 —— 用"松开瞬间"的鼠标位置重新射线判定：有效则吸附 + 切换重力，无效则失败反馈；
##              无论如何立即回到 IDLE 并隐藏虚线。
## 禁止"按下即位移"：按下只进入 AIMING。
##
## —— gravity_dir 的维护（核心）——
## gravity_dir 是当前世界的重力方向单位向量，默认 (0, 1)（屏幕向下）。
## 每帧把重力加速度沿 gravity_dir 累加进 velocity。
## up_direction 始终等于 -gravity_dir，于是 is_on_floor()/is_on_ceiling()
## 判定的是"脚踩在哪一面"，角色贴到天花板或竖墙后语义依然正确。
## 跳跃方向 = -gravity_dir（背离当前地面）。
##
## —— 切向移动 ——
## tangent = Vector2(gravity_dir.y, -gravity_dir.x) 是当前地面的切线。
## 左右输入沿 tangent 移动：竖墙上按左右就是沿墙上下移动，逻辑自洽。
## 视觉节点按 gravity_dir 旋转，相机在世界坐标下不旋转。
##
## —— 碰撞体选择 ——
## 用 CircleShape2D（半径 collision_radius）。圆形旋转后不发生形状变化，
## 因此重力切到竖墙/斜向时不会像胶囊体那样卡在转角。

signal gravity_changed(new_dir: Vector2)

## 魔杖交互状态
enum WandState { IDLE, AIMING }
@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
@export_group("Movement")
@export var move_speed := 250.0
@export var ground_accel := 2400.0
@export var air_accel := 1500.0
## 跳跃初速 620 + 重力 1500 → 跳跃高度约 128px，可跨上 90~120px 的台阶
@export var jump_speed := 620.0
@export var gravity_strength := 1500.0
@export var terminal_speed := 1100.0
@export var coyote_time := 0.10
@export var jump_buffer := 0.12
@export var jump_cut := 0.45

@export_group("Wand")
## 魔杖射线最大长度（像素），可在编辑器里调
@export var wand_range := 400.0
## 射线只与这一层发生碰撞（默认第 1 层：蓝平面 / 平台 / 地面）
@export var wand_collision_mask := 1
@export var snap_duration := 0.14
@export var collision_radius := 14.0

@export_group("Wand Preview")
@export var preview_enabled := true

# 角色动画
@onready var visual: Node2D = $Visual
@onready var anim: AnimatedSprite2D = get_node_or_null("Visual/Player")
@onready var preview: Node2D = get_node_or_null("WandPreview")
@onready var _shape: CollisionShape2D = $CollisionShape2D

var gravity_dir: Vector2 = Vector2.DOWN
var facing := 1
var wand_state: int = WandState.IDLE

var _coyote := 0.0
var _buffer := 0.0
var _snapping := false
var _spawn := Vector2.ZERO

var _blink_tween: Tween = null

func _ready() -> void:
	add_to_group("player")
	_spawn = global_position
	if _shape.shape is CircleShape2D:
		var circle := (_shape.shape as CircleShape2D).duplicate() as CircleShape2D
		circle.radius = collision_radius
		_shape.shape = circle
	_apply_gravity_orientation()
	
	# 关键：延迟一帧连接，且要判空
	_connect_game_state.call_deferred()

	# 窗口失焦 / 鼠标移出窗口时取消瞄准，避免漏掉松开事件后残留状态
	var win := get_window()
	if win != null:
		if win.has_signal("focus_exited"):
			win.connect("focus_exited", _cancel_aim)
		if win.has_signal("mouse_exited"):
			win.connect("mouse_exited", _cancel_aim)
	_hide_preview()
	_play_anim("idle", true)

# ------------------------------------------------------------------ 状态查询
func is_aiming() -> bool:
	return wand_state == WandState.AIMING

## 只在游戏暂停时禁用瞄准（对话是非模态的，不阻塞魔杖操作）
func is_aim_blocked() -> bool:
	return get_tree().paused

## 是否允许进入 AIMING：对话/暂停/吸附动画中都不允许
func can_aim() -> bool:
	return not is_aim_blocked() and not _snapping

func gravity_tangent() -> Vector2:
	return Vector2(gravity_dir.y, -gravity_dir.x)

func _apply_gravity_orientation() -> void:
	up_direction = -gravity_dir
	floor_snap_length = 6.0
	if is_instance_valid(visual):
		visual.rotation = gravity_dir.angle() - PI * 0.5
		visual.scale = Vector2(float(facing), 1.0)

# ------------------------------------------------------------------ 魔杖：几何计算
## 瞄准方向：从玩家指向鼠标世界坐标。
func aim_direction() -> Vector2:
	var to_mouse := get_global_mouse_position() - global_position
	if to_mouse.length() < 4.0:
		return gravity_tangent() * float(facing)
	return to_mouse.normalized()

## 吸附落点公式（唯一实现）：命中点沿法线外移「角色半径 + 2px」。
## 虚线预览与真正的吸附位移都调用它，保证"虚线指哪，人就落到哪"。
func landing_position(hit_point: Vector2, hit_normal: Vector2) -> Vector2:
	return hit_point + hit_normal.normalized() * (collision_radius + 2.0)

## 沿给定方向做一条 wand_range 长的射线。
## hit：射线上是否有东西；valid：命中的是不是蓝色重力锚点。
func cast_wand(dir: Vector2) -> Dictionary:
	var space := get_world_2d().direct_space_state
	var from := global_position
	var to := from + dir.normalized() * wand_range
	var params := PhysicsRayQueryParameters2D.create(from, to, wand_collision_mask)
	params.exclude = [get_rid()]
	params.collide_with_areas = false
	params.collide_with_bodies = true
	var result := space.intersect_ray(params)
	if result.is_empty():
		return {"hit": false, "valid": false, "point": to, "normal": Vector2.ZERO, "collider": null}
	var collider: Object = result.get("collider")
	var valid := collider != null and is_instance_valid(collider) and (collider as Node).is_in_group("blue_plane")
	return {
		"hit": true,
		"valid": valid,
		"point": result.get("position", to),
		"normal": result.get("normal", Vector2.ZERO),
		"collider": collider,
	}

# ------------------------------------------------------------------ 魔杖：状态机
func _hide_preview() -> void:
	if preview != null:
		preview.visible = false

## 立即取消瞄准：回到 IDLE、隐藏虚线，不产生位移。
func _cancel_aim() -> void:
	wand_state = WandState.IDLE
	_hide_preview()

func _start_aim() -> void:
	if not can_aim():
		return
	wand_state = WandState.AIMING
	_refresh_preview()

## AIMING 期间每帧刷新虚线（不产生任何物理副作用）
func _refresh_preview() -> void:
	if preview == null:
		return
	if not preview_enabled:
		preview.visible = false
		return
	var dir := aim_direction()
	var cast := cast_wand(dir)
	var limit_point: Vector2 = global_position + dir * wand_range
	var landing := Vector2.ZERO
	var has_landing := false
	if cast.valid:
		landing = landing_position(cast.point, cast.normal)
		# 已经站在该平面上时不再显示落点标记，避免标记与角色重叠
		has_landing = landing.distance_to(global_position) > collision_radius * 2.5
	preview.visible = true
	preview.update_path(global_position, cast.hit, cast.point, has_landing, landing, limit_point)

## 松开左键：用松开瞬间的鼠标位置重新判定，有效才执行位移。
func _release_wand() -> void:
	wand_state = WandState.IDLE
	_hide_preview()  # 松开后虚线立即消失，不在位移动画期间残留
	if is_aim_blocked() or _snapping:
		return
	var dir := aim_direction()
	var cast := cast_wand(dir)
	if not cast.valid:
		# 未命中蓝色平面 / 超出 wand_range：不位移，给失败反馈
		if preview != null and preview.has_method("play_failure"):
			preview.play_failure()
		return
	var target := landing_position(cast.point, cast.normal)
	if preview != null and preview.has_method("play_success"):
		preview.play_success(target)
	_attach_to_plane(cast.point, cast.normal)

## 命中蓝色平面：短距离平滑吸附 + 切换重力。
func _attach_to_plane(point: Vector2, normal: Vector2) -> void:
	var n := normal.normalized()
	var new_gravity := -n
	# 与虚线预览共用同一落点公式
	var target_pos := landing_position(point, normal)

	# 吸附开始时检查一次：落点若落在致死墙里，直接判定死亡而不是钻进去
	if overlaps_kill_wall(target_pos):
		if is_instance_valid(game_state):
			game_state.kill_player()
			return

	_snapping = true
	velocity = Vector2.ZERO
	_hide_preview()
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "global_position", target_pos, snap_duration)
	tween.parallel().tween_property(visual, "rotation", new_gravity.angle() - PI * 0.5, snap_duration)
	await tween.finished
	if not is_inside_tree():
		return
	gravity_dir = new_gravity
	velocity = Vector2.ZERO
	_coyote = 0.0
	_buffer = 0.0
	_apply_gravity_orientation()
	_snapping = false
	gravity_changed.emit(gravity_dir)

	# 吸附结束时再检查一次：防止落点被人为塞进致死墙而卡住
	if overlaps_kill_wall(global_position):
		if is_instance_valid(game_state):
			game_state.kill_player()

# ------------------------------------------------------------------ 致死墙 / 重力兜底
## 用与角色碰撞体等大的圆形做一次形状查询，只看 KillWall。
## 注意：普通墙体（StaticBody2D / StoneBlock）不在 "kill_wall" 组里，
## 所以贴墙行走永远不会被误判致死。
func overlaps_kill_wall(at_position: Vector2) -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_2d().direct_space_state
	if space == null:
		return false
	var shape := CircleShape2D.new()
	shape.radius = maxf(collision_radius - 0.5, 1.0)
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape
	params.transform = Transform2D(0.0, at_position)
	params.collide_with_areas = true
	params.collide_with_bodies = false
	params.collision_mask = 1
	params.exclude = [get_rid()]
	var hits := space.intersect_shape(params, 8)
	for hit in hits:
		var collider: Object = hit.get("collider")
		if collider != null and is_instance_valid(collider) and (collider as Node).is_in_group("kill_wall"):
			return true
	return false

## 死亡反馈：角色短暂闪烁（配合 KillWall 的红闪）
func _on_player_died() -> void:
	_cancel_aim()
	if not is_instance_valid(visual):
		return
	if _blink_tween != null and _blink_tween.is_valid():
		_blink_tween.kill()
	_blink_tween = create_tween()
	for i in 3:
		_blink_tween.tween_property(visual, "modulate:a", 0.15, 0.05)
		_blink_tween.tween_property(visual, "modulate:a", 1.0, 0.05)
	_blink_tween.finished.connect(_on_blink_finished)

func _on_blink_finished() -> void:
	_blink_tween = null
	if is_instance_valid(visual):
		visual.modulate.a = 1.0

func _update_wand_state() -> void:
	var held := Input.is_action_pressed("use_wand")

	if wand_state == WandState.IDLE:
		# 只在"刚按下"进入 AIMING，绝不在按下瞬间位移
		if Input.is_action_just_pressed("use_wand") and can_aim():
			_start_aim()
		else:
			_hide_preview()
		return

	# ---- AIMING ----
	# 对话 / 暂停 / 吸附动画中：立即取消，且不会位移
	if is_aim_blocked() or _snapping:
		_cancel_aim()
		return
	# 正常松开：执行释放逻辑
	if Input.is_action_just_released("use_wand"):
		_release_wand()
		return
	# 兜底：按键已经松开但没收到松开事件（失焦等）→ 只取消，不位移
	if not held:
		_cancel_aim()
		return
	# 按住期间每帧刷新虚线，允许同时移动/跳跃
	_refresh_preview()

# ------------------------------------------------------------------ 主循环
func _process(_delta: float) -> void:
	_update_wand_state()

func _physics_process(delta: float) -> void:
	if _snapping:
		return

	var tangent := gravity_tangent()
	var axis := Input.get_axis("move_left", "move_right")

	# 把速度分解为"沿重力方向"和"沿地面切线"两个分量
	var along := velocity.dot(gravity_dir)
	var side := velocity.dot(tangent)
	var accel := ground_accel if is_on_floor() else air_accel
	side = move_toward(side, axis * move_speed, accel * delta)

	# 跳跃缓冲：落地前按跳跃也会缓冲
	if Input.is_action_just_pressed("jump"):
		_buffer = jump_buffer
	else:
		_buffer = maxf(_buffer - delta, 0.0)
	# 土狼时间：离开平台后仍允许短暂起跳
	if is_on_floor():
		_coyote = coyote_time
	else:
		_coyote = maxf(_coyote - delta, 0.0)

	var jumped := false
	if _buffer > 0.0 and _coyote > 0.0:
		along = -jump_speed
		_buffer = 0.0
		_coyote = 0.0
		jumped = true

	if not jumped:
		along = minf(along + gravity_strength * delta, terminal_speed)
	# 松开跳跃键截断上升速度，实现可变跳跃高度
	if Input.is_action_just_released("jump") and along < 0.0:
		along *= jump_cut

	velocity = gravity_dir * along + tangent * side

	if absf(axis) > 0.01:
		facing = 1 if axis > 0.0 else -1
		visual.scale = Vector2(float(facing), 1.0)

	move_and_slide()

	# 贴地时清掉沿重力方向的残留分量，避免离地瞬间"粘"在表面上
	if is_on_floor():
		velocity = velocity.slide(gravity_dir)
		
	_update_animation(velocity.dot(tangent))

## 传送到指定位置（死亡重生用）。会取消瞄准、清掉重力恢复 Tween 并恢复默认重力。
func teleport(pos: Vector2) -> void:
	_cancel_aim()
	_snapping = false
	global_position = pos
	velocity = Vector2.ZERO
	_coyote = 0.0
	_buffer = 0.0
	if is_instance_valid(visual):
		if _blink_tween != null and _blink_tween.is_valid():
			_blink_tween.kill()
		_blink_tween = null
		visual.modulate.a = 1.0
	if not gravity_dir.is_equal_approx(Vector2.DOWN):
		gravity_dir = Vector2.DOWN
		_apply_gravity_orientation()
		gravity_changed.emit(gravity_dir)

func _connect_game_state() -> void:
	if not is_instance_valid(game_state):
		game_state = get_tree().get_first_node_in_group("game_state")
	if is_instance_valid(game_state) and game_state.has_signal("player_died"):
		if not game_state.player_died.is_connected(_on_player_died):
			game_state.player_died.connect(_on_player_died)
			
func _play_anim(name: StringName, force: bool = false) -> void:
	if anim == null:
		return
	if anim.sprite_frames == null or not anim.sprite_frames.has_animation(name):
		return
	if force or anim.animation != name:
		anim.play(name)

func _update_animation(side_speed: float) -> void:
	if anim == null:
		return
	if _snapping:
		_play_anim("idle")
		return
	if not is_on_floor():
		if anim.sprite_frames != null and anim.sprite_frames.has_animation("jump"):
			_play_anim("jump")
		else:
			_play_anim("run" if absf(side_speed) > 1.0 else "idle")
		return
	if absf(side_speed) > 1.0:
		_play_anim("run")
	else:
		_play_anim("idle")
