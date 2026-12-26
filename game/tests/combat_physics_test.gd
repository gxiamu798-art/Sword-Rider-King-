extends SceneTree
## 无需加载训练场的纯计算回归测试：
## godot --headless --path game --script res://tests/combat_physics_test.gd

const Combat = preload("res://scripts/combat_physics.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures: Array[String] = []

	# 同质量、同相对速度、反向交换双方后，碰撞冲量应相同。
	var impulse_ab := Combat.calculate_collision_impulse(
		1200.0, 1200.0, Vector3(0, 0, 20), Vector3(0, 0, 1)
	)
	var impulse_ba := Combat.calculate_collision_impulse(
		1200.0, 1200.0, Vector3(0, 0, -20), Vector3(0, 0, -1)
	)
	_check(is_equal_approx(impulse_ab, impulse_ba), "equal-mass collision symmetry", failures)

	# 反向交换攻击/受击双方后，冲量应一致，双方都应产生车身损伤结果。
	var forward_hit := Combat.resolve_vehicle_contact(
		1200.0, 1200.0, Vector3(0, 0, 20), Vector3(0, 0, 1),
		Vector3(0, 0, 2), Vector3(1.2, 0.8, 2.5), 100.0, 100.0
	)
	var reverse_hit := Combat.resolve_vehicle_contact(
		1200.0, 1200.0, Vector3(0, 0, -20), Vector3(0, 0, -1),
		Vector3(0, 0, -2), Vector3(1.2, 0.8, 2.5), 100.0, 100.0
	)
	_check(is_equal_approx(float(forward_hit.impulse), float(reverse_hit.impulse)), "reverse contact impulse symmetry", failures)
	_check(float(forward_hit.hull_damage) > 0.0 and float(reverse_hit.hull_damage) > 0.0, "both vehicles receive body damage results", failures)

	# 分离或纯切向滑过不能产生法向冲量。
	var separating := Combat.calculate_collision_impulse(
		1200.0, 1200.0, Vector3(0, 0, -20), Vector3(0, 0, 1)
	)
	var glancing := Combat.calculate_collision_impulse(
		1200.0, 1200.0, Vector3(20, 0, 0), Vector3(0, 0, 1)
	)
	_check(is_zero_approx(separating), "separating contact has zero impulse", failures)
	_check(is_zero_approx(glancing), "pure tangential contact has zero normal impulse", failures)

	# 受击方向：车头为本地 -Z，车尾为 +Z。
	var front := Combat.classify_zone(Vector3(0, 0, -2), Vector3(1.2, 0.8, 2.5))
	var rear := Combat.classify_zone(Vector3(0, 0, 2), Vector3(1.2, 0.8, 2.5))
	var side := Combat.classify_zone(Vector3(1.2, 0, 0), Vector3(1.2, 0.8, 2.5))
	_check(front == Combat.ZONE_FRONT, "front zone classification", failures)
	_check(rear == Combat.ZONE_REAR, "rear zone classification", failures)
	_check(side == Combat.ZONE_RIGHT, "right-side zone classification", failures)

	# 相同冲量下，后方伤害倍率高于正面；护杠能降低传入车身的伤害。
	var front_hit := Combat.calculate_contact_result(1000.0, 100.0, 100.0, Combat.ZONE_FRONT, Combat.PART_BODY)
	var rear_hit := Combat.calculate_contact_result(1000.0, 100.0, 100.0, Combat.ZONE_REAR, Combat.PART_BODY)
	var guard_hit := Combat.calculate_contact_result(1000.0, 100.0, 100.0, Combat.ZONE_FRONT, Combat.PART_GUARD)
	_check(float(rear_hit.hull_damage) > float(front_hit.hull_damage), "rear damage exceeds front damage", failures)
	_check(float(guard_hit.hull_damage) < float(front_hit.hull_damage), "guard reduces hull transfer", failures)

	# 两个战刃接触点的相对运动必须参与计算。
	var blade_hit := Combat.resolve_blade_clash(
		Vector3(0, 10, 0), Vector3(1, 0, 0),
		Vector3(0, -10, 0), Vector3(1, 0, 0),
		Vector3(0, 0, -1), 1200.0, 1200.0, 100.0, 100.0
	)
	_check(float(blade_hit.impulse) > 0.0, "opposing blade rotation creates contact impulse", failures)

	if failures.is_empty():
		print("COMBAT_PHYSICS_TEST: PASS (11 checks)")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("COMBAT_PHYSICS_TEST: FAIL (", failures.size(), " failures)")
		quit(1)

func _check(condition: bool, label: String, failures: Array[String]) -> void:
	if not condition:
		failures.append(label)
