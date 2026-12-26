extends SceneTree
## Combat rules contract tests.
## Run: godot --headless --path game --script res://tests/combat_rules_test.gd
## Proposed API contract; tests remain pending until the parallel implementation lands.

const Combat = preload("res://scripts/combat_physics.gd")
const Combatant = preload("res://scripts/vehicle_combatant.gd")
var _passed := 0
var _failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_damage_caps()
	_test_zone_multipliers()
	_test_aura_clash_tiers()
	_test_energy_and_rpm()
	_test_hull_defeat()
	print("COMBAT_RULES_TEST: passed=", _passed, " failed=", _failed)
	quit(0 if _failed == 0 else 1)

func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		push_error("FAIL " + label)

func _test_damage_caps() -> void:
	_check(Combat.cap_damage(500.0, Combat.PART_BODY) == 75.0, "ordinary impact cap 75")
	_check(Combat.cap_damage(500.0, Combat.PART_BLADE) == 120.0, "blade damage cap 120")
	_check(Combat.cap_damage(12.0, Combat.PART_BODY) == 12.0, "damage below cap unchanged")
	_check(Combat.cap_damage(-5.0, Combat.PART_BODY) == 0.0, "negative damage clamps to zero")

func _test_zone_multipliers() -> void:
	_check(is_equal_approx(Combat.get_zone_multiplier(Combat.ZONE_FRONT), 0.8), "front multiplier 0.8")
	_check(is_equal_approx(Combat.get_zone_multiplier(Combat.ZONE_LEFT), 1.0), "left multiplier 1.0")
	_check(is_equal_approx(Combat.get_zone_multiplier(Combat.ZONE_RIGHT), 1.0), "right multiplier 1.0")
	_check(is_equal_approx(Combat.get_zone_multiplier(Combat.ZONE_REAR), 1.15), "rear multiplier 1.15")

func _test_aura_clash_tiers() -> void:
	_check(Combat.classify_aura_clash(1.0, 0.91) == Combat.AURA_EVEN, "gap below 0.10 is even")
	_check(Combat.classify_aura_clash(1.0, 0.90) == Combat.AURA_SLIGHT, "gap 0.10 enters slight tier")
	_check(Combat.classify_aura_clash(1.0, 0.76) == Combat.AURA_SLIGHT, "gap below 0.25 remains slight")
	_check(Combat.classify_aura_clash(1.0, 0.75) == Combat.AURA_CLEAR, "gap 0.25 enters clear tier")
	_check(Combat.classify_aura_clash(1.0, 0.56) == Combat.AURA_CLEAR, "gap below 0.45 remains clear")
	_check(Combat.classify_aura_clash(1.0, 0.55) == Combat.AURA_SUPPRESS, "gap 0.45 enters suppression tier")

func _test_energy_and_rpm() -> void:
	var c := Combatant.new()
	root.add_child(c)
	c.energy = 100.0
	c.blade_energy_drain_per_second = 10.0
	c.set_blade_active(true)
	c.tick_energy(2.0)
	_check(is_equal_approx(c.energy, 80.0), "active blade drains configured energy per second")
	c.set_blade_active(false)
	c.tick_energy(2.0)
	_check(is_equal_approx(c.energy, 88.0), "inactive blade restores 4 energy per second")
	c.energy = 0.0
	c.tick_energy(1.0)
	_check(is_zero_approx(c.energy), "energy clamps at zero")
	_check(not c.is_defeated(), "zero energy alone is not defeat")
	c.energy = 100.0
	var normal_limit: float = c.get_rpm_limit()
	c.energy = c.LOW_ENERGY_THRESHOLD
	var low_limit: float = c.get_rpm_limit()
	_check(low_limit < normal_limit, "low energy reduces maximum blade RPM")
	c.queue_free()

func _test_hull_defeat() -> void:
	var c := Combatant.new()
	root.add_child(c)
	c.hull = 1.0
	c.receive_contact({"contact_part": Combat.PART_BODY, "part_damage": 75.0, "hull_damage": 1.0, "stability_damage": 0.0})
	_check(c.hull == 0.0 and c.is_defeated(), "zero hull marks combatant defeated")
	c.queue_free()
