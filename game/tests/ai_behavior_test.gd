extends SceneTree
## AI behavior contract tests.
## These tests exercise deterministic reference calculations only. They do NOT
## instantiate OpponentAI or VehicleController; see docs/ai_strategy.md for the
## required scene-level integration tests and provisional parameter caveats.

const HALF_X := 45.0
const HALF_Z := 30.0
const BRAKE_DECEL := 34.0
const REACTION_TIME := 0.15
const FOOTPRINT_MARGIN := 2.0
const EXTRA_MARGIN := 3.0
const HORIZON := 0.60

var _passed := 0
var _failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_braking_envelope()
	_test_four_edges()
	_test_corner_prediction()
	_test_baited_pursuit_cancels()
	_test_attack_cannot_override_safety()
	_test_push_requires_own_safety()
	_test_energy_policy_contract()
	print("AI_BEHAVIOR_CONTRACT passed=", _passed, " failed=", _failed)
	quit(0 if _failed == 0 else 1)

func _check(name: String, condition: bool, detail: String = "") -> void:
	if condition:
		_passed += 1
		print("PASS ", name)
	else:
		_failed += 1
		push_error("FAIL %s %s" % [name, detail])

func _stopping_envelope(speed: float) -> float:
	var v := absf(speed)
	return v * REACTION_TIME + (v * v) / (2.0 * BRAKE_DECEL) + FOOTPRINT_MARGIN + EXTRA_MARGIN

func _predicted_position(position: Vector2, velocity: Vector2, horizon: float = HORIZON) -> Vector2:
	return position + velocity * horizon

func _inside_safe_rectangle(position: Vector2, margin: float) -> bool:
	return absf(position.x) <= HALF_X - margin and absf(position.y) <= HALF_Z - margin

func _path_is_safe(position: Vector2, velocity: Vector2, speed: float) -> bool:
	var margin := _stopping_envelope(speed)
	var predicted := _predicted_position(position, velocity)
	return _inside_safe_rectangle(position, margin) and _inside_safe_rectangle(predicted, FOOTPRINT_MARGIN + EXTRA_MARGIN)

func _choose_safety_override(path_safe: bool, edge_envelope_safe: bool) -> StringName:
	if not path_safe or not edge_envelope_safe:
		return &"EDGE_GUARD"
	return &"TACTICAL"

func _push_allowed(own_safe: bool, target_edge_risk_higher: bool) -> bool:
	return own_safe and target_edge_risk_higher

func _blade_allowed(energy: float, attack_window: bool) -> bool:
	return attack_window and energy > 0.0

func _test_braking_envelope() -> void:
	var d10 := _stopping_envelope(10.0)
	var d20 := _stopping_envelope(20.0)
	var d30 := _stopping_envelope(30.0)
	_check("safety.braking_distance_monotonic", d10 < d20 and d20 < d30,
		"d10=%f d20=%f d30=%f" % [d10, d20, d30])
	_check("safety.max_speed_envelope_is_not_fixed_threshold", d30 > d10 * 3.0,
		"d10=%f d30=%f" % [d10, d30])

func _test_four_edges() -> void:
	var cases := [
		[Vector2(40.0, 0.0), Vector2(30.0, 0.0)],
		[Vector2(-40.0, 0.0), Vector2(-30.0, 0.0)],
		[Vector2(0.0, 25.0), Vector2(0.0, 20.0)],
		[Vector2(0.0, -25.0), Vector2(0.0, -20.0)],
	]
	var all_guard := true
	for c in cases:
		var pos: Vector2 = c[0]
		var vel: Vector2 = c[1]
		var risk := not _path_is_safe(pos, vel, vel.length())
		all_guard = all_guard and risk and _choose_safety_override(not risk, false) == &"EDGE_GUARD"
	_check("safety.all_four_edges_trigger_guard", all_guard)

func _test_corner_prediction() -> void:
	var pos := Vector2(40.0, 25.0)
	var vel := Vector2(12.0, 8.0)
	var predicted := _predicted_position(pos, vel)
	_check("safety.corner_checks_both_axes",
		predicted.x > pos.x and predicted.y > pos.y and
		(not _inside_safe_rectangle(predicted, FOOTPRINT_MARGIN + EXTRA_MARGIN)),
		"predicted=%s" % str(predicted))

func _test_baited_pursuit_cancels() -> void:
	# Synthetic bait: the target reverses inward, but the AI's momentum still
	# predicts an outward crossing. The safety layer must ignore the seek target.
	var own_pos := Vector2(38.0, 0.0)
	var own_velocity := Vector2(25.0, 0.0)
	var target_turns_inward := Vector2(-8.0, 0.0)
	var target_future := _predicted_position(Vector2(42.0, 0.0), target_turns_inward)
	var own_path_safe := _path_is_safe(own_pos, own_velocity, own_velocity.length())
	var selected := _choose_safety_override(own_path_safe, false)
	_check("bait.direct_pursuit_cancelled_despite_target_turn",
		target_future.x < 42.0 and selected == &"EDGE_GUARD",
		"target_future=%s selected=%s" % [str(target_future), str(selected)])

func _test_attack_cannot_override_safety() -> void:
	var state := _choose_safety_override(false, false)
	_check("priority.edge_guard_overrides_attack", state == &"EDGE_GUARD")

func _test_push_requires_own_safety() -> void:
	_check("push.allowed_when_self_safe_and_target_risky", _push_allowed(true, true))
	_check("push.denied_when_self_unsafe", not _push_allowed(false, true))
	_check("push_denied_without_target_edge_advantage", not _push_allowed(true, false))

func _test_energy_policy_contract() -> void:
	_check("energy.blade_off_without_attack_window", not _blade_allowed(100.0, false))
	_check("energy.blade_allowed_in_attack_window", _blade_allowed(50.0, true))
	_check("energy.zero_never_requests_blade", not _blade_allowed(0.0, true))
