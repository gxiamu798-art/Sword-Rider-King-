extends Node
class_name OpponentAI
## 训练场基础对手 AI：持续接近玩家，调整车头方向，在近距离启动战刃。
## 这是第一版可测试 AI，不代表最终竞技级战术。

@export var target_path: NodePath = NodePath("../../Player")
@export var attack_distance := 10.0
@export var attack_angle := 0.72
@export var steering_gain := 1.7

var _vehicle: VehicleController
var _target: VehicleController

func _ready() -> void:
	_vehicle = get_parent() as VehicleController
	_target = get_node_or_null(target_path) as VehicleController
	if _vehicle == null:
		push_error("OpponentAI 必须挂在 VehicleController 子节点下")
	if _target == null:
		push_error("OpponentAI 找不到目标战车: " + str(target_path))

func _physics_process(_delta: float) -> void:
	if _vehicle == null or _target == null:
		return
	var own_stats := _vehicle.get_node_or_null("Combatant") as VehicleCombatant
	var target_stats := _target.get_node_or_null("Combatant") as VehicleCombatant
	if own_stats == null or own_stats.is_disabled or target_stats == null or target_stats.is_disabled:
		_vehicle.set_touch_steer(0.0, false)
		_vehicle.set_touch_throttle(false, "ai")
		_vehicle.set_touch_brake(true, "ai")
		_vehicle.set_touch_reverse(false, "ai")
		_vehicle.set_touch_blade(false, "ai")
		return

	# 玩家在场边时瞄准玩家外侧，把玩家往场外推（出界判负战术）
	var aim_position := _target.global_position
	var arena := get_node_or_null("../../Arena")
	if arena:
		var edge_dist := minf(arena.ARENA_HALF_X - absf(aim_position.x), arena.ARENA_HALF_Z - absf(aim_position.z))
		if edge_dist < 8.0:
			var outward := Vector3(aim_position.x, 0, aim_position.z)
			if outward.length() > 0.1:
				aim_position += outward.normalized() * 9.0
	var local_target := _vehicle.to_local(aim_position)
	var distance := Vector2(local_target.x, local_target.z).length()
	# 车头朝本地 -Z。目标位于右侧时需要正转向输入，因为控制器用 -steer 旋转。
	var angle_to_target := atan2(local_target.x, -local_target.z)
	var steering := clampf(angle_to_target * steering_gain, -1.0, 1.0)
	# 必须通过触摸输入来源写入；VehicleController 每帧会重新聚合键盘和触摸输入。
	# 低血保守：拉开距离、正面朝向对手、开刃防御；能量不足时不开刃攒能量（与玩家同规则）
	var low_hull := own_stats.hull < own_stats.max_hull * 0.3
	var cautious := low_hull and distance < 14.0
	_vehicle.set_touch_steer(steering, true)
	_vehicle.set_touch_throttle(not cautious, "ai")
	_vehicle.set_touch_brake(cautious, "ai")
	_vehicle.set_touch_reverse(false, "ai")
	var want_blade := (distance <= attack_distance and absf(angle_to_target) <= attack_angle) or cautious
	_vehicle.set_touch_blade(want_blade and own_stats.energy > 12.0, "ai")
