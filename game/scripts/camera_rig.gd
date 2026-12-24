extends Node3D
## 第三人称跟随相机：位置平滑跟随，朝向跟随车头（带滞后，漂移时能看到侧滑）。

@export var target_path: NodePath
var _target: Node3D
var _camera: Camera3D
var _smooth_yaw := 0.0

const DISTANCE := 11.5
const HEIGHT := 5.6

func _ready() -> void:
	_target = get_node_or_null(target_path)
	_camera = $Camera3D
	if _target:
		_smooth_yaw = _target.rotation.y
		_snap()

func _snap() -> void:
	if _target == null:
		return
	var back := Vector3(sin(_smooth_yaw), 0, cos(_smooth_yaw))
	global_position = _target.global_position + back * DISTANCE + Vector3(0, HEIGHT, 0)
	_camera.look_at(_target.global_position + Vector3(0, 1.2, 0) - back * 4.0, Vector3.UP)

func _process(delta: float) -> void:
	if _target == null:
		return
	_smooth_yaw = lerp_angle(_smooth_yaw, _target.rotation.y, clampf(2.6 * delta, 0.0, 1.0))
	var back := Vector3(sin(_smooth_yaw), 0, cos(_smooth_yaw))
	var desired := _target.global_position + back * DISTANCE + Vector3(0, HEIGHT, 0)
	global_position = global_position.lerp(desired, clampf(6.0 * delta, 0.0, 1.0))
	_camera.look_at(_target.global_position + Vector3(0, 1.2, 0) - back * 4.0, Vector3.UP)
