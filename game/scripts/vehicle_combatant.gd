extends Node
class_name VehicleCombatant
## 挂在每台战车根节点下的战斗状态组件。
## 本组件只接收 CombatPhysics 的计算结果，不负责自行检测碰撞。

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

var hull := 1000.0
var guard := 350.0
var blade_durability := 300.0
var stability := 100.0
var is_disabled := false
var is_unstable := false

func _ready() -> void:
	hull = max_hull
	guard = max_guard
	blade_durability = max_blade_durability
	stability = max_stability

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
	stability = maxf(stability - stability_damage, 0.0)
	is_unstable = stability <= max_stability * 0.25
	damaged.emit(result)
	if hull <= 0.0 and not is_disabled:
		is_disabled = true
		disabled.emit()

func restore() -> void:
	hull = max_hull
	guard = max_guard
	blade_durability = max_blade_durability
	stability = max_stability
	is_disabled = false
	is_unstable = false
