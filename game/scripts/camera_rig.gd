extends Node3D
## 第三人称跟随相机：与物理帧同步跟随（消除抖动），带射线防穿墙与竞技场边界约束。

@export var target_path: NodePath
@export var bounds_half_size := Vector2.ZERO  # 若 >0，限制相机留在场内避免穿入看台
var _target: Node3D
var _camera: Camera3D
var _smooth_yaw := 0.0
var _exclude_rids: Array[RID] = []

const DISTANCE := 11.5
const HEIGHT := 5.6
const PIVOT_HEIGHT := 1.8
const LOOK_HEIGHT := 1.2
const LOOK_AHEAD := 4.0
const WALL_MARGIN := 0.65
const MIN_HEIGHT := 1.6
const MAX_COMPRESS_LIFT := 2.8
const YAW_SMOOTH := 2.6
const POS_SMOOTH := 6.0

func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	_camera = $Camera3D
	_exclude_rids.clear()
	if _target is CollisionObject3D:
		_exclude_rids.append((_target as CollisionObject3D).get_rid())
	if _target:
		_smooth_yaw = _target.rotation.y
		_snap()

func _snap() -> void:
	if _target == null:
		return
	var desired := _compute_desired_position(_target.global_position, _smooth_yaw)
	global_position = _resolve_collision(_target.global_position, desired)
	_aim_camera(_target.global_position, _smooth_yaw)

func _compute_desired_position(target_pos: Vector3, yaw: float) -> Vector3:
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	return target_pos + back * DISTANCE + Vector3(0.0, HEIGHT, 0.0)

func _resolve_collision(target_pos: Vector3, candidate: Vector3) -> Vector3:
	var pos := candidate
	# 1) 场内边界约束（防止围栏较低时相机越界穿入场外看台）
	if bounds_half_size.x > 0.0 and bounds_half_size.y > 0.0:
		pos.x = clampf(pos.x, -bounds_half_size.x, bounds_half_size.x)
		pos.z = clampf(pos.z, -bounds_half_size.y, bounds_half_size.y)
	# 2) 物理射线避障（防止穿入围栏或后续新增障碍物）
	var pivot := target_pos + Vector3(0.0, PIVOT_HEIGHT, 0.0)
	var world := get_world_3d()
	if world and pos.distance_squared_to(pivot) > 0.01:
		var query := PhysicsRayQueryParameters3D.create(pivot, pos)
		query.exclude = _exclude_rids
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := world.direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			var back_dir := (pivot - pos).normalized()
			var max_pull := pivot.distance_to(hit_pos)
			var pulled := hit_pos + back_dir * minf(WALL_MARGIN, max_pull * 0.5)
			pos = pulled
	# 3) 水平距离被压缩（贴墙/倒车）时适当抬高机位，保持视野可用
	var horiz_dist := Vector2(pos.x - target_pos.x, pos.z - target_pos.z).length()
	var compress := clampf(1.0 - horiz_dist / DISTANCE, 0.0, 1.0)
	pos.y = maxf(pos.y, target_pos.y + HEIGHT + compress * MAX_COMPRESS_LIFT)
	pos.y = maxf(pos.y, target_pos.y + MIN_HEIGHT)
	return pos

func _aim_camera(target_pos: Vector3, yaw: float) -> void:
	if _camera == null:
		return
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	var horiz_dist := Vector2(global_position.x - target_pos.x, global_position.z - target_pos.z).length()
	var ahead_scale := clampf(horiz_dist / DISTANCE, 0.0, 1.0)
	var look_target := target_pos + Vector3(0.0, LOOK_HEIGHT, 0.0) - back * (LOOK_AHEAD * ahead_scale)
	var dir := look_target - global_position
	if dir.length_squared() < 0.01:
		return
	var up := Vector3.UP if absf(dir.normalized().dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
	_camera.look_at(look_target, up)

func _physics_process(delta: float) -> void:
	if _target == null:
		return
	var yaw_t := 1.0 - exp(-YAW_SMOOTH * delta)
	_smooth_yaw = lerp_angle(_smooth_yaw, _target.rotation.y, yaw_t)
	var desired := _resolve_collision(_target.global_position, _compute_desired_position(_target.global_position, _smooth_yaw))
	var pos_t := 1.0 - exp(-POS_SMOOTH * delta)
	global_position = _resolve_collision(_target.global_position, global_position.lerp(desired, pos_t))
	_aim_camera(_target.global_position, _smooth_yaw)
