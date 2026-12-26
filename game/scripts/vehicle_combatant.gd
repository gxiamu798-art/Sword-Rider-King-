extends Node
class_name VehicleCombatant
## 挂在每台战车根节点下的战斗状态组件。
## 本组件只接收 CombatPhysics 的计算结果，不负责自行检测碰撞。
## 2026-12-26 战斗规则：能量 0~100 驱动战刃气浪；稳定性模拟掀翻
## （CharacterBody3D 不真翻滚，稳定性归零进入翻覆演出+3 秒判定）。

signal damaged(result: Dictionary)
signal disabled

@export var mass_kg := 1200.0
@export var half_extents := Vector3(1.27, 0.8, 2.5)
@export var attack_power := 100.0
@export var defense := 100.0
@export var max_hull := 1000.0
@export var max_guard := 350.0
@export var max_blade_durability := 300.0
@export var max_stability := 100.0
@export var max_energy := 100.0

var hull := 1000.0
var guard := 350.0
var blade_durability := 300.0
var stability := 100.0
var energy := 100.0
var blade_ratio := 0.0  # 战刃转速比例 0~1（按住爬升、松开衰减）
var is_disabled := false
var is_unstable := false
var tilt_deg := 0.0  # 模拟姿态角（模型倾斜演出用）
var overturn_timer := 0.0  # ≥75° 持续计时，满 3 秒判掀翻
var _stability_regen_delay := 0.0
var _blade_enabled := false
const LOW_ENERGY_THRESHOLD := 10.0  # 商量定：能量 <10 转速上限 50%
const MAX_BLADE_RPM := 3000.0  # 内部参数，非原著数值

func set_blade_enabled(enabled: bool) -> void:
	_blade_enabled = enabled

func blade_energy_drain_per_second() -> float:
	return 5.0 + 10.0 * blade_ratio

func get_max_blade_rpm() -> float:
	return MAX_BLADE_RPM * (0.5 if energy < LOW_ENERGY_THRESHOLD else 1.0)

func is_defeated() -> bool:
	return is_disabled or hull <= 0.0 or overturn_timer >= 3.0

func tick_energy(delta: float) -> void:
	tick(delta, _blade_enabled)

func _ready() -> void:
	restore()

func blade_health_ratio() -> float:
	return clampf(blade_durability / maxf(max_blade_durability, 0.1), 0.0, 1.0)

func current_aura_power() -> float:
	return CombatPhysics.aura_power(blade_ratio, energy, blade_health_ratio())

func tick(delta: float, blade_on: bool) -> void:
	if delta <= 0.0:
		return
	energy = clampf(energy, 0.0, max_energy)
	# 战刃转速与能量：开刃按转速耗能 5~15/秒，只有明确关刃才恢复 4/秒；
	# 能量 <10 实际转速立即钳制到 50%（视觉转速读 blade_ratio，同步受限）；
	# 开刃但能量归零不恢复、气浪停（驾驶/普通冲撞不受影响，不因能量判负）。
	var cap := 0.5 if energy < LOW_ENERGY_THRESHOLD else 1.0
	blade_ratio = minf(blade_ratio, cap)
	if blade_on:
		if energy > 0.0 and blade_durability > 0.0:
			blade_ratio = minf(move_toward(blade_ratio, cap, 0.45 * delta), cap)
			energy = clampf(energy - (5.0 + 10.0 * blade_ratio) * delta, 0.0, max_energy)
		else:
			blade_ratio = move_toward(blade_ratio, 0.0, 0.35 * delta)
	else:
		blade_ratio = move_toward(blade_ratio, 0.0, 0.35 * delta)
		energy = clampf(energy + 4.0 * delta, 0.0, max_energy)
	if energy < LOW_ENERGY_THRESHOLD:
		blade_ratio = minf(blade_ratio, 0.5)
	# 稳定性恢复（受击后短暂延迟）；翻覆候选（倾斜 ≥75° 或稳定性归零）期间
	# 暂停恢复，确保稳定性归零能真正走完 3 秒掀翻判负。
	_stability_regen_delay = maxf(_stability_regen_delay - delta, 0.0)
	if _stability_regen_delay <= 0.0 and stability > 0.0 and tilt_deg < 75.0 and not is_disabled:
		stability = minf(stability + 2.5 * delta, max_stability)
	is_unstable = stability <= max_stability * 0.3
	# 模拟姿态：稳定性越低倾斜越大；归零进入 ≥75° 翻覆候选并计时。
	var target_tilt := 0.0
	if stability <= 0.0 and not is_disabled:
		target_tilt = 85.0
	elif stability < 40.0:
		target_tilt = (40.0 - stability) * 1.1
	tilt_deg = move_toward(tilt_deg, target_tilt, 55.0 * delta)
	if tilt_deg >= 75.0:
		overturn_timer += delta
	else:
		overturn_timer = 0.0

func apply_stability_loss(amount: float) -> void:
	if is_disabled or amount <= 0.0:
		return
	stability = maxf(stability - amount, 0.0)
	_stability_regen_delay = 1.2
	is_unstable = stability <= max_stability * 0.3

func receive_contact(result: Dictionary) -> void:
	if is_disabled:
		return
	var part := str(result.get("contact_part", CombatPhysics.PART_BODY))
	var part_damage := maxf(float(result.get("part_damage", 0.0)), 0.0)
	var hull_damage := maxf(float(result.get("hull_damage", 0.0)), 0.0)
	var stability_damage := maxf(float(result.get("stability_damage", 0.0)), 0.0)

	match part:
		CombatPhysics.PART_GUARD:
			guard = maxf(guard - part_damage, 0.0)
		CombatPhysics.PART_BLADE:
			blade_durability = maxf(blade_durability - part_damage, 0.0)
		_:
			pass

	# 护杠和战刃仍会把一部分冲击传入车身；车身命中也只扣一次。
	hull = maxf(hull - hull_damage, 0.0)
	apply_stability_loss(stability_damage)
	damaged.emit(result)
	if hull <= 0.0 and not is_disabled:
		is_disabled = true
		disabled.emit()

func restore() -> void:
	hull = max_hull
	guard = max_guard
	blade_durability = max_blade_durability
	stability = max_stability
	energy = max_energy
	blade_ratio = 0.0
	tilt_deg = 0.0
	overturn_timer = 0.0
	_stability_regen_delay = 0.0
	is_disabled = false
	is_unstable = false
