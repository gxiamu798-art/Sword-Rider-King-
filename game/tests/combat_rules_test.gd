extends SceneTree
## Combat rules contract tests aligned with the implementation API.
## Run: godot --headless --path game --script res://tests/combat_rules_test.gd
## These tests are intended to expose contract regressions; they have not been run here.

const Combat = preload("res://scripts/combat_physics.gd")
const Combatant = preload("res://scripts/vehicle_combatant.gd")

var _passed := 0
var _failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_damage_caps_and_zone_order()
	_test_aura_contest_boundaries()
	_test_energy_and_rpm_boundaries()
	_test_hull_defeat_and_simultaneous_draw()
	print("COMBAT_RULES_TEST: passed=", _passed, " failed=", _failed)
	quit(0 if _failed == 0 else 1)

func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		push_error("FAIL " + label)

func _test_damage_caps_and_zone_order() -> void:
	_check(Combat.cap_damage(500.0, false) == 75.0, "ordinary impact cap 75")
	_check(Combat.cap_damage(500.0, true) == 120.0, "aura impact cap 120")
	_check(Combat.cap_damage(12.0, false) == 12.0, "damage below cap unchanged")
	_check(Combat.cap_damage(-5.0, false) == 0.0, "negative damage clamps to zero")

	_check(is_equal_approx(Combat.get_zone_multiplier(Combat.ZONE_FRONT), 0.8), "front multiplier 0.8")
	_check(is_equal_approx(Combat.get_zone_multiplier(Combat.ZONE_LEFT), 1.0), "left multiplier 1.0")
	_check(is_equal_approx(Combat.get_zone_multiplier(Combat.ZONE_RIGHT), 1.0), "right multiplier 1.0")
	_check(is_equal_approx(Combat.get_zone_multiplier(Combat.ZONE_REAR), 1.15), "rear multiplier 1.15")

	# 基础伤害 70：尾部倍率后为 80.5，最终普通伤害必须封顶 75。
	var rear_scaled := Combat.apply_zone_multiplier(70.0, Combat.ZONE_REAR)
	_check(is_equal_approx(rear_scaled, 80.5), "rear multiplier is applied before cap")
	_check(Combat.cap_damage(rear_scaled, false) == 75.0, "rear-scaled ordinary damage remains capped at 75")

	# 走完整计算路径：base = impulse * 0.0035 * attack / defense = 70。
	var rear_hit := Combat.calculate_contact_result(
		20000.0, 100.0, 100.0, Combat.ZONE_REAR, Combat.PART_BODY, 0.0
	)
	_check(is_equal_approx(float(rear_hit.part_damage), 75.0), "full contact path applies rear multiplier then ordinary cap")
	var aura_rear_hit := Combat.calculate_contact_result(
		20000.0, 100.0, 100.0, Combat.ZONE_REAR, Combat.PART_BODY, 1.0
	)
	_check(is_equal_approx(float(aura_rear_hit.part_damage), 120.0), "full contact path applies aura multiplier then aura cap")

func _test_aura_contest_boundaries() -> void:
	_check(Combat.classify_aura_contest(0.099999, 0.0).tier == "even", "absolute gap below 0.10 is even")
	_check(Combat.classify_aura_contest(0.10, 0.0).tier == "slight", "absolute gap 0.10 enters slight")
	_check(Combat.classify_aura_contest(0.249999, 0.0).tier == "slight", "absolute gap below 0.25 remains slight")
	_check(Combat.classify_aura_contest(0.25, 0.0).tier == "clear", "absolute gap 0.25 enters clear")
	_check(Combat.classify_aura_contest(0.449999, 0.0).tier == "clear", "absolute gap below 0.45 remains clear")
	_check(Combat.classify_aura_contest(0.45, 0.0).tier == "dominant", "absolute gap 0.45 enters dominant")
	_check(Combat.classify_aura_contest(0.0, 0.45).tier == "dominant", "aura result is symmetric when sides swap")
	_check(Combat.classify_aura_contest(0.0, 0.0).tier == "even", "zero versus zero is even")

func _test_energy_and_rpm_boundaries() -> void:
	var c := Combatant.new()
	root.add_child(c)

	c.energy = 50.0
	c.blade_ratio = 1.0
	_check(is_equal_approx(c.blade_energy_drain_per_second(), 15.0), "blade drain rate reaches configured maximum 15/s")
	c.set_blade_enabled(true)
	c.tick_energy(1.0)
	_check(is_equal_approx(c.energy, 35.0), "enabled blade drains energy")
	c.set_blade_enabled(false)
	c.tick_energy(1.0)
	_check(is_equal_approx(c.energy, 39.0), "disabled blade restores 4 energy/s")

	c.energy = 1.0
	c.blade_ratio = 1.0
	c.set_blade_enabled(true)
	c.tick_energy(1.0)
	_check(is_zero_approx(c.energy), "energy clamps at zero")
	c.tick_energy(1.0)
	_check(is_zero_approx(c.energy), "held enabled blade does not regenerate energy at zero")
	_check(not c.is_defeated(), "zero energy alone is not defeat")

	c.set_blade_enabled(false)
	c.energy = 99.0
	c.tick_energy(1.0)
	_check(is_equal_approx(c.energy, 100.0), "energy clamps at maximum 100")

	var normal_rpm: float
	c.energy = 10.01
	normal_rpm = c.get_max_blade_rpm()
	_check(is_equal_approx(normal_rpm, 3000.0), "energy above 10 percent keeps normal RPM")
	c.energy = 10.0
	_check(is_equal_approx(c.get_max_blade_rpm(), normal_rpm), "exactly 10 percent keeps normal RPM")
	c.energy = 9.99
	_check(is_equal_approx(c.get_max_blade_rpm(), normal_rpm * 0.5), "strictly below 10 percent caps RPM at exactly 50 percent")
	c.energy = 0.0
	_check(is_equal_approx(c.get_max_blade_rpm(), normal_rpm * 0.5), "zero energy retains 50 percent RPM ceiling")

	# 非正 delta 不应反向增加/减少能量或破坏转速比例。
	c.energy = 50.0
	c.blade_ratio = 0.4
	c.set_blade_enabled(true)
	c.tick_energy(0.0)
	_check(is_equal_approx(c.energy, 50.0) and is_equal_approx(c.blade_ratio, 0.4), "zero delta leaves combat state unchanged")
	c.tick_energy(-0.1)
	_check(is_equal_approx(c.energy, 50.0) and is_equal_approx(c.blade_ratio, 0.4), "negative delta leaves combat state unchanged")
	c.queue_free()

func _test_hull_defeat_and_simultaneous_draw() -> void:
	var c := Combatant.new()
	root.add_child(c)
	c.hull = 1.0
	c.receive_contact({
		"contact_part": Combat.PART_BODY,
		"part_damage": 75.0,
		"hull_damage": 1.0,
		"stability_damage": 0.0
	})
	_check(c.hull == 0.0 and c.is_defeated(), "zero hull marks combatant defeated")
	c.queue_free()

	var draw := Combat.evaluate_outcome(
		{"destroyed": true},
		{"out": true}
	)
	_check(draw.result == "draw", "different simultaneous defeat causes resolve as draw")
	var simultaneous := Combat.evaluate_outcome(
		{"out": true, "overturn": true, "destroyed": true},
		{"out": true, "overturn": true, "destroyed": true}
	)
	_check(simultaneous.result == "draw", "both sides defeated in same evaluation resolve as draw")
