extends CharacterBody2D
## 巡逻小怪（独立可复用场景，默认不放入主场景）。
##
## 沿"平台切线"巡逻：切线由 gravity_dir 推导，规则与玩家一致
##   tangent = Vector2(gravity_dir.y, -gravity_dir.x)
## 所以把 gravity_dir 设成 (0,1) 就是沿水平地面巡逻，
## 设成 (1,0) / (-1,0) 就是贴着竖墙上下巡逻，斜平台也成立。
##
## 巡边用 RayCast2D 自动检测，不需要手动摆放端点：
##   EdgeRay：朝"脚下"（gravity_dir）探测前方是否还有地面；
##   WallRay：朝前进方向探测是否撞墙。
## 两者任一触发就按配置转身 / 停下。

enum PatrolAxis { AUTO, HORIZONTAL, VERTICAL }
@onready var game_state: Node = get_tree().get_first_node_in_group("game_state")
@export_group("Patrol")
@export var speed := 60.0
@export var patrol_axis: PatrolAxis = PatrolAxis.AUTO
## 小怪所在平台的朝向：默认重力向下（站在水平地面上）
@export var gravity_dir := Vector2.DOWN
## 初始朝向：1 = 沿切线正向，-1 = 反向
@export var start_direction := 1
@export var turn_at_edge := true
@export var loop_patrol := true
@export var gravity_strength := 1200.0

var direction := 1
var _active := true

@onready var edge_ray: RayCast2D = $EdgeRay
@onready var wall_ray: RayCast2D = $WallRay

func _ready() -> void:
	add_to_group("enemies")
	direction = 1 if start_direction >= 0 else -1
	up_direction = -gravity_dir
	# 射线只关心地形：忽略自己与玩家，避免被玩家身体误判为"撞墙/到边缘"
	edge_ray.add_exception(self)
	wall_ray.add_exception(self)
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		edge_ray.add_exception(player)
		wall_ray.add_exception(player)
	if $HitBox.has_signal("body_entered"):
		$HitBox.body_entered.connect(_on_hitbox_body_entered)

func move_axis() -> Vector2:
	match patrol_axis:
		PatrolAxis.HORIZONTAL:
			return Vector2.RIGHT
		PatrolAxis.VERTICAL:
			return Vector2.DOWN
		_:
			return Vector2(gravity_dir.y, -gravity_dir.x)

func _physics_process(delta: float) -> void:
	if not _active:
		velocity = Vector2.ZERO
		return

	var axis := move_axis()
	_update_rays(axis)

	edge_ray.force_raycast_update()
	wall_ray.force_raycast_update()
	var edge_ahead := not edge_ray.is_colliding() and edge_ray.enabled
	var wall_ahead := wall_ray.is_colliding()
	if (edge_ahead and turn_at_edge) or wall_ahead:
		_turn()

	var along := velocity.dot(gravity_dir)
	along = minf(along + gravity_strength * delta, 900.0)
	velocity = gravity_dir * along + axis * float(direction) * speed
	move_and_slide()
	if is_on_floor():
		velocity = velocity.slide(gravity_dir)

func _update_rays(axis: Vector2) -> void:
	# 探测点放在身体前方偏"脚下"的位置
	edge_ray.position = axis * float(direction) * 12.0 + gravity_dir * 4.0
	edge_ray.target_position = gravity_dir * 26.0
	wall_ray.position = Vector2.ZERO
	wall_ray.target_position = axis * float(direction) * 20.0

func _turn() -> void:
	if not loop_patrol:
		_active = false
		velocity = Vector2.ZERO
		return
	direction = -direction

func _on_hitbox_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		game_state.kill_player()

func _draw() -> void:
	var body_col := Color(0.62, 0.28, 0.72)
	draw_circle(Vector2.ZERO, 12.0, body_col)
	draw_circle(Vector2.ZERO, 12.0, body_col.darkened(0.35))
	draw_circle(Vector2.ZERO, 10.0, body_col)
	# 朝向指示（本地 +X 为正方向，整体旋转跟随重力）
	draw_circle(Vector2(5, -2), 2.6, Color(1.0, 0.95, 0.55))
	draw_circle(Vector2(5, 4), 2.6, Color(1.0, 0.95, 0.55))
	draw_line(Vector2(11, 0), Vector2(17, 0), Color(1.0, 0.80, 0.35), 2.0)
