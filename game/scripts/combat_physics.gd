extends RefCounted
class_name CombatPhysics
## 骑刃王战斗物理：纯计算层，不依赖场景节点，便于自动测试。
## 约定：车辆前方为本地 -Z；contact_normal 从攻击方指向受击方；
## relative_velocity = attacker_velocity - defender_velocity。

const ZONE_FRONT := "front"
const ZONE_REAR := "rear"
const ZONE_LEFT := "left"
const ZONE_RIGHT := "right"
const PART_BODY := "body"
const PART_GUARD := "guard"
const PART_BLADE := "blade"

static func classify_zone(local_contact: Vector3, half_extents: Vector3) -> String:
	# 根据受击点落在车体哪一侧分类。前方为 -Z。
	var nx := absf(local_contact.x) / maxf(half_extents.x, 0.001)
	var nz := absf(local_contact.z) / maxf(half_extents.z, 0.001)
	if nz >= nx:
		return ZONE_FRONT if local_contact.z < 0.0 else ZONE_REAR
	return ZONE_LEFT if local_contact.x < 0.0 else ZONE_RIGHT

static func calculate_collision_impulse(
	mass_a: float,
	mass_b: float,
	relative_velocity: Vector3,
	contact_normal: Vector3,
	restitution: float = 0.15
) -> float:
	# 只计算沿接触法线的闭合速度；擦边或正在分离时冲量为 0。
	var normal := contact_normal.normalized()
	if normal.length_squared() < 0.99:
		return 0.0
	var closing_speed := maxf(relative_velocity.dot(normal), 0.0)
	var safe_mass_a := maxf(mass_a, 0.01)
	var safe_mass_b := maxf(mass_b, 0.01)
	var inverse_mass_sum := 1.0 / safe_mass_a + 1.0 / safe_mass_b
	var e := clampf(restitution, 0.0, 1.0)
	return (1.0 + e) * closing_speed / inverse_mass_sum

static func calculate_contact_result(
	impulse: float,
	attack_power: float,
	defense: float,
	zone: String,
	contact_part: String
) -> Dictionary:
	var zone_multiplier := 1.0
	match zone:
		ZONE_FRONT:
			zone_multiplier = 0.78
		ZONE_REAR:
			zone_multiplier = 1.18
		ZONE_LEFT, ZONE_RIGHT:
			zone_multiplier = 1.0
		_:
			zone_multiplier = 0.85

	var part_multiplier := 1.0
	match contact_part:
		PART_GUARD:
			part_multiplier = 0.72
		PART_BLADE:
			part_multiplier = 0.9
		_:
			part_multiplier = 1.0

	var safe_defense := maxf(defense, 0.1)
	var base_damage := maxf(impulse, 0.0) * maxf(attack_power, 0.1) * 0.035 / safe_defense
	var part_damage := base_damage * zone_multiplier * part_multiplier
	var hull_damage := part_damage
	if contact_part == PART_GUARD:
		hull_damage *= 0.18
	elif contact_part == PART_BLADE:
		hull_damage *= 0.35

	var stability_multiplier := 1.35 if zone == ZONE_LEFT or zone == ZONE_RIGHT else 1.0
	var stability_damage := maxf(impulse, 0.0) * 0.018 * zone_multiplier * stability_multiplier
	return {
		"zone": zone,
		"contact_part": contact_part,
		"impulse": maxf(impulse, 0.0),
		"part_damage": part_damage,
		"hull_damage": hull_damage,
		"stability_damage": stability_damage
	}

static func resolve_vehicle_contact(
	mass_a: float,
	mass_b: float,
	relative_velocity: Vector3,
	contact_normal: Vector3,
	defender_local_contact: Vector3,
	defender_half_extents: Vector3,
	attack_power: float,
	defense: float,
	contact_part: String = PART_BODY,
	restitution: float = 0.15
) -> Dictionary:
	var zone := classify_zone(defender_local_contact, defender_half_extents)
	var impulse := calculate_collision_impulse(
		mass_a, mass_b, relative_velocity, contact_normal, restitution
	)
	return calculate_contact_result(impulse, attack_power, defense, zone, contact_part)

static func resolve_blade_clash(
	angular_velocity_a: Vector3,
	contact_offset_a: Vector3,
	angular_velocity_b: Vector3,
	contact_offset_b: Vector3,
	contact_normal: Vector3,
	mass_a: float,
	mass_b: float,
	blade_strength_a: float,
	blade_strength_b: float
) -> Dictionary:
	# 刀刃接触点速度 v = omega × r。旋转方向、转速和接触半径都会影响结果。
	var point_velocity_a := angular_velocity_a.cross(contact_offset_a)
	var point_velocity_b := angular_velocity_b.cross(contact_offset_b)
	var relative_point_velocity := point_velocity_a - point_velocity_b
	var impulse := calculate_collision_impulse(
		mass_a, mass_b, relative_point_velocity, contact_normal, 0.08
	)
	var strength_a := maxf(blade_strength_a, 0.1)
	var strength_b := maxf(blade_strength_b, 0.1)
	return {
		"impulse": impulse,
		"blade_damage_a": impulse * strength_b * 0.012,
		"blade_damage_b": impulse * strength_a * 0.012,
		"relative_contact_speed": relative_point_velocity.length()
	}
