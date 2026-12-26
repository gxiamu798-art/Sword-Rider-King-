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
# 2026-12-26 用户与 GPT 商定的战斗规则（数值均为游戏内部参数，非动画官方设定）：
# 普通冲撞伤害封顶 75，战刃气浪命中封顶 120；全力正撞约 40~60，擦碰 5~20。
const DAMAGE_CAP_NORMAL := 75.0
const DAMAGE_CAP_AURA := 120.0
const DAMAGE_PER_IMPULSE := 0.0035
const AURA_TIER_EVEN_MAX_DIFF := 0.10
const AURA_TIER_SLIGHT_MAX_DIFF := 0.25
const AURA_TIER_CLEAR_MAX_DIFF := 0.45
const AURA_KNOCKBACK_EVEN := 1.0
const AURA_KNOCKBACK_SLIGHT := 1.15
const AURA_KNOCKBACK_CLEAR := 1.35
const AURA_KNOCKBACK_DOMINANT := 1.60

static func get_zone_multiplier(zone: String) -> float:
	match zone:
		ZONE_FRONT:
			return 0.8
		ZONE_REAR:
			return 1.15
		ZONE_LEFT, ZONE_RIGHT:
			return 1.0
		_:
			return 0.85

static func apply_zone_multiplier(damage: float, zone: String) -> float:
	return damage * get_zone_multiplier(zone)

static func cap_damage(damage: float, aura_active: bool) -> float:
	return minf(maxf(damage, 0.0), DAMAGE_CAP_AURA if aura_active else DAMAGE_CAP_NORMAL)

static func classify_aura_contest(power_a: float, power_b: float) -> Dictionary:
	# 与 resolve_aura_clash 相同语义：按强度差绝对值分级（非归一化）。
	return resolve_aura_clash(power_a, power_b)

static func should_aura_clash(ratio_a: float, power_a: float, ratio_b: float, power_b: float) -> bool:
	# 气浪对抗触发条件与气浪显示一致：双方转速比例 >0.25 且有效强度 >0。
	# 低转速（刚启动/衰减中）或能量归零时不触发对抗/稳定性损失。
	return ratio_a > 0.25 and ratio_b > 0.25 and power_a > 0.0 and power_b > 0.0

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
	contact_part: String,
	aura_power: float = 0.0
) -> Dictionary:
	var zone_multiplier := get_zone_multiplier(zone)

	var part_multiplier := 1.0
	match contact_part:
		PART_GUARD:
			part_multiplier = 0.72
		PART_BLADE:
			part_multiplier = 0.9
		_:
			part_multiplier = 1.0

	# 气浪加成：单方开战刃时按有效气浪强度放大，但最终伤害封顶，不无限叠乘。
	var aura := clampf(aura_power, 0.0, 1.0)
	var aura_multiplier := 1.0 + 0.9 * aura
	var cap := DAMAGE_CAP_AURA if aura > 0.05 else DAMAGE_CAP_NORMAL
	var safe_defense := maxf(defense, 0.1)
	var base_damage := maxf(impulse, 0.0) * DAMAGE_PER_IMPULSE * maxf(attack_power, 0.1) / safe_defense
	var part_damage := minf(base_damage * zone_multiplier * part_multiplier * aura_multiplier, cap)
	var hull_damage := part_damage
	if contact_part == PART_GUARD:
		hull_damage *= 0.18
	elif contact_part == PART_BLADE:
		hull_damage *= 0.35
	hull_damage = minf(hull_damage, cap)

	var stability_multiplier := 1.35 if zone == ZONE_LEFT or zone == ZONE_RIGHT else 1.0
	var stability_damage := maxf(impulse, 0.0) * 0.0012 * zone_multiplier * stability_multiplier
	return {
		"zone": zone,
		"contact_part": contact_part,
		"impulse": maxf(impulse, 0.0),
		"aura_power": aura,
		"damage_cap": cap,
		"part_damage": part_damage,
		"hull_damage": hull_damage,
		"stability_damage": stability_damage
	}

static func energy_factor(energy: float) -> float:
	# 能量修正 E：低能量气浪变弱（原著能量棒概念的游戏化参数）。
	if energy >= 60.0:
		return 1.0
	if energy >= 30.0:
		return 0.8
	if energy >= 10.0:
		return 0.6
	if energy > 0.0:
		return 0.4
	return 0.0

static func aura_power(blade_ratio: float, energy: float, blade_health_ratio: float) -> float:
	# 有效气浪强度 P = 转速比例 R × 能量修正 E × 战刃状态 H。
	return clampf(blade_ratio, 0.0, 1.0) * energy_factor(energy) * clampf(blade_health_ratio, 0.0, 1.0)

static func resolve_aura_clash(power_a: float, power_b: float) -> Dictionary:
	# 双方开战刃相撞的气浪对抗分级。advantage: 1=A 占优，-1=B 占优，0=势均力敌。
	var diff := power_a - power_b
	var adiff := absf(diff)
	var tier := "even"
	var knockback := 1.0
	var stability_loss := 3.0
	if adiff >= 0.45:
		tier = "dominant"
		knockback = 1.60
		stability_loss = 16.0
	elif adiff >= 0.25:
		tier = "clear"
		knockback = 1.35
		stability_loss = 10.0
	elif adiff >= 0.10:
		tier = "slight"
		knockback = 1.15
		stability_loss = 6.0
	var advantage := 0
	if tier != "even":
		advantage = 1 if diff > 0.0 else -1
	return {
		"tier": tier,
		"advantage": advantage,
		"diff": diff,
		"knockback_multiplier": knockback,
		"stability_loss_loser": stability_loss,
		"stability_loss_a": stability_loss if advantage <= 0 else 0.0,
		"stability_loss_b": stability_loss if advantage >= 0 else 0.0,
	}

static func evaluate_outcome(player_defeated: Dictionary, opponent_defeated: Dictionary) -> Dictionary:
	# 胜负判定：出界 out / 掀翻 overturn / 严重损坏 destroyed，任一判负；同时发生平局。
	var p_reason := _defeat_reason(player_defeated)
	var o_reason := _defeat_reason(opponent_defeated)
	if p_reason.is_empty() and o_reason.is_empty():
		return {"result": "", "reason": ""}
	if not p_reason.is_empty() and not o_reason.is_empty():
		return {"result": "draw", "reason": "你" + p_reason + "，对手" + o_reason}
	if not o_reason.is_empty():
		return {"result": "win", "reason": "对手" + o_reason}
	return {"result": "lose", "reason": "你" + p_reason}

static func _defeat_reason(flags: Dictionary) -> String:
	if bool(flags.get("out", false)):
		return "被击出场外"
	if bool(flags.get("overturn", false)):
		return "被掀翻无法恢复"
	if bool(flags.get("destroyed", false)):
		return "严重损坏无法战斗"
	return ""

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
	restitution: float = 0.15,
	aura_power_value: float = 0.0
) -> Dictionary:
	var zone := classify_zone(defender_local_contact, defender_half_extents)
	var impulse := calculate_collision_impulse(
		mass_a, mass_b, relative_velocity, contact_normal, restitution
	)
	return calculate_contact_result(impulse, attack_power, defense, zone, contact_part, aura_power_value)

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
