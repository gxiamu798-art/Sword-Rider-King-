# Opponent AI Strategy Specification

Status: design/contract proposal; implementation intentionally out of scope.
Engine: Godot 4.8; vehicle controller: `CharacterBody3D`.
Branch: `chatgpt/ai-strategy`.

## 1. Goals and non-goals

The current opponent script uses direct pursuit: it steers toward the player's current position, applies throttle except when low-hull cautious, and enables the blade at short range. This is a useful baseline but has no predictive edge safety, no steering target selection, and no explicit recovery from a failed charge. The existing "aim beyond an edge-side player" heuristic can increase the opponent's own risk.

This proposal replaces neither the vehicle physics nor combat rules. It defines a tactical policy and an integration contract for a later implementation by the project owner.

Preserve:
- Godot 4.8 and the existing `VehicleController` arcade model.
- CharacterBody3D collision/contact and the existing combat resolution.
- Match defeat rules: vehicle center outside `ARENA_HALF_X/Z` continuously for 0.25 s; overturn timer 3 s; hull <= 0. No wall collision is assumed.
- Aura clash, blade, energy, damage caps and their existing effects.
- Anime presentation: blade spin-up, aura confrontation, collision, push/knockback and overturn remain the presentation vocabulary. The numerical AI thresholds below are game-tuning values, not claims about canon.

Non-goals:
- Do not change `opponent_ai.gd` in this PR.
- Do not change vehicle physics, collision resolution, combatant energy rules, or match adjudication.
- Do not claim that a scripted test proves the live vehicle can physically stop until integrated and run in the actual scene.

## 2. Evidence-based design references

The design uses established, publicly documented techniques rather than claiming access to commercial game source:
- Craig Reynolds, *Steering Behaviors for Autonomous Characters* (1999): seek, pursuit, arrival, obstacle/constraint avoidance, and combining steering forces. Use predicted interception and arrive/decelerate rather than seeking the player's instantaneous position.
  - https://www.red3d.com/cwr/steer/
- Reynolds, *Flocks, Herds, and Schools: A Distributed Behavioral Model* (1987): local movement rules and separation/alignment/cohesion. Only the general local-steering principle is relevant; this game is a two-vehicle duel, not a flock.
  - https://www.red3d.com/cwr/boids/
- Nintendo's *Super Smash Bros. Ultimate* official game documentation establishes ring-outs as a core win condition, but does not publish CPU decision code. Therefore the edge-recovery design here is a general safety-controller pattern, not a claim about Nintendo's implementation.
  - https://www.smashbros.com/en_US/
- BattleBots publishes judging criteria emphasizing aggression, control and damage. These support separating deliberate attack and positional control from passive chasing; the rules are not imported as this game's win rules.
  - https://battlebots.com/rules/

## 3. Architecture and arbitration

Use three layers:

1. **Safety supervisor (hard override):** edge prediction, brake/turn-to-interior, disabled/defeated handling. It may cancel any tactical action.
2. **Tactical selector:** choose APPROACH, ORBIT, ATTACK_DASH, DISENGAGE_RESET, PUSH_OUT, or recovery. It uses hysteresis/minimum dwell to prevent frame-to-frame state flicker.
3. **Actuator adapter:** translate desired steering [-1,1], throttle, brake, reverse and blade booleans to existing `VehicleController.set_touch_*` source `"ai"`.

Energy management is an orthogonal policy consulted before blade activation, not a mutually exclusive locomotion state.

Priority, highest first:
1. Invalid/disabled/defeated vehicle: neutral steering, no throttle, brake, blade off.
2. Predicted edge danger: EDGE_GUARD / ANTI_BAIT.
3. Immediate valid push-out opportunity, but only if self edge risk is low.
4. Valid attack window.
5. Disengage/reset if badly aligned or post-contact.
6. Orbit when close without a safe attack line.
7. Approach otherwise.

Safety always beats attack. A target near the boundary is not permission to drive through the boundary.

## 4. Arena geometry and safety model

Current `Arena` constants read from `game/scripts/arena.gd`:
- `ARENA_HALF_X = 45.0`
- `ARENA_HALF_Z = 30.0`

Current match adjudication in `main.gd::_defeat_flags` tests the vehicle **center** against those half extents and accumulates 0.25 s outside. The arena has no collision wall to stop the vehicle. Do not mistake the decorative boundary strips for physical barriers.

For an axis-aligned rectangular arena, compute conservative center clearance:
`clearance_x = ARENA_HALF_X - abs(position.x)`
`clearance_z = ARENA_HALF_Z - abs(position.z)`
`edge_clearance = min(clearance_x, clearance_z)`

For direction-aware prediction, compute time to each relevant boundary from position and planar velocity. Predict the center trajectory over a short horizon (e.g. 0.3–0.8 s) and include vehicle footprint plus safety margin. Use the actual controller braking model as the initial estimate:
- `BRAKE_DECEL = 34.0 m/s²`
- `MAX_SPEED = 30.0 m/s`
- approximate stopping distance `v²/(2 * BRAKE_DECEL)`, plus reaction distance `v * reaction_time`.
This is an estimate: the controller also has steering, lateral velocity, drag and collision impulses. Tune against measured simulation traces, not just this formula.

Recommended initial, **unvalidated** tuning values:
| Parameter | Initial value | Notes |
|---|---:|---|
| prediction horizon | 0.60 s | evaluate 0.30–0.80 s |
| reaction time | 0.15 s | AI runs in physics tick; tune with actual update cadence |
| edge footprint margin | 2.0 m | vehicle half-extents are 1.27 x 2.5 m; use directional support distance where possible |
| extra safety margin | 3.0 m | tune from max-speed stopping tests |
| enter EDGE_GUARD | predicted clearance <= stopping distance + margins | not a fixed edge-distance trigger |
| leave EDGE_GUARD | safe predicted clearance for >= 0.50 s and heading inward | hysteresis prevents oscillation |

The existing 0.25 s out-of-bounds timer is adjudication grace, not an AI braking allowance. The AI should aim never to start that timer.

## 5. Behavior states

All thresholds in this section are **initial game parameters requiring validation**. Distance is in Godot world units (currently treated as metres); heading error is radians. Scale distances against the vehicle's current half-extents (1.27 x 2.5) and arena dimensions.

### 5.1 EDGE_GUARD — field-edge self-preservation

Entry:
- predicted vehicle-center/footprint path crosses the safe rectangle within the prediction horizon; or
- estimated stopping distance plus margins is greater than remaining clearance; or
- current velocity points outward and edge clearance is below the calculated stopping envelope.

Actions:
- Cancel attack and push-out intent immediately.
- Blade off unless a confirmed contact is already being resolved; no new blade activation.
- Brake proportional to urgency; steering target points toward the arena interior, not simply toward the player's position.
- Do not use reverse as a substitute for braking. Existing controller has a separate reverse input and brake never creates reverse speed.
- If the vehicle has substantial lateral velocity, steer toward a safe interior waypoint while allowing the controller's grip model to dissipate lateral motion.

Exit:
- predicted path remains inside safety envelope for >= 0.50 s;
- forward velocity is no longer outward toward the nearest edge;
- clearance exceeds stopping distance + margin + hysteresis.

Initial values: prediction 0.60 s; safe-clearance margin 3 m; exit stable duration 0.50 s. Validate on all four sides and corners at several speeds.

### 5.2 ANTI_BAIT — baited pursuit cancellation

This is a trigger/reason for EDGE_GUARD, not a separate actuator system.

Entry:
- a pursuit/attack target point lies outside the safe envelope; or
- player's lateral/heading change makes the direct intercept path unsafe; or
- predicted own path crosses the edge before a safe braking point.

Actions:
- Discard the direct player-position seek vector.
- Brake first; choose an inward waypoint; rotate only as fast as the vehicle can safely turn under its current speed.
- Recompute target/intercept only after the own path is safe.
- Do not blindly mirror the player's sudden direction reversal.

Exit:
- same safety release criteria as EDGE_GUARD; then resume APPROACH/ORBIT, not automatically ATTACK_DASH.

Initial values: target prediction horizon 0.50 s; anti-bait unsafe-path trigger on any predicted footprint crossing; 0.50 s safe dwell before resuming pursuit. Test multiple bait speeds, edge distances, and player turn timings.

### 5.3 APPROACH — controlled interception

Entry:
- no safety override;
- distance > attack acquisition range or no valid attack geometry.

Actions:
- Pursuit target is predicted player position: `player.position + player.planar_velocity * lead_time`, clamped to a bounded lead.
- Use ARRIVAL-style throttle reduction as distance to the intercept point shrinks.
- Prefer a point that leaves the opponent facing inward and preserves escape clearance.
- Do not aim at an arbitrary point beyond an edge-side player.

Exit:
- close but poor attack geometry -> ORBIT;
- valid attack window and safe path -> ATTACK_DASH;
- own edge risk -> EDGE_GUARD.

Initial values: lead time 0.35 s (test 0.2–0.6); acquisition distance 3.5 vehicle lengths; arrival slowdown begins at 2.5 vehicle lengths. These scale-based values are preferred to hard-coded world distances.

### 5.4 ORBIT — standoff and angle search

Entry:
- close enough to engage but frontal attack path is unsafe or angle is poor.

Actions:
- Pick clockwise/counter-clockwise orbit direction and hold it for a minimum dwell to avoid jitter.
- Target a standoff point offset tangentially from the player's predicted position.
- Prefer side/rear approach angles only when the path and own edge margin are safe.
- Do not circle indefinitely: periodically score attack windows and approach distance.

Exit:
- safe attack geometry -> ATTACK_DASH;
- distance opens -> APPROACH;
- unsafe own path -> EDGE_GUARD;
- excessive speed/poor alignment -> DISENGAGE_RESET.

Initial values: standoff 2.5–3.5 vehicle lengths; direction dwell 1.5 s; attack heading tolerance 30 degrees. Validate with vehicle turning response.

### 5.5 ATTACK_DASH — committed attack

Entry:
- distance in attack window;
- relative bearing within attack tolerance;
- predicted contact point is inside the safe envelope for both vehicles;
- sufficient energy/blade durability for the chosen attack;
- own predicted edge risk is low.

Actions:
- Short, committed acceleration toward the predicted contact point.
- Enable blade only for the actual attack window, respecting current aura/energy rules.
- Keep the original aura clash and contact resolution untouched.
- Cancel immediately if target evades and the predicted path becomes unsafe.

Exit:
- contact -> DISENGAGE_RESET or a newly evaluated PUSH_OUT;
- miss/angle loss -> ORBIT;
- edge risk -> EDGE_GUARD;
- energy threshold reached -> ENERGY policy requests blade off.

Initial values: dash commitment 0.35–0.60 s; attack tolerance ±30 degrees; attack distance 2.5–3.5 vehicle lengths. These are tuning candidates, not fixed truths.

### 5.6 DISENGAGE_RESET — recover after contact or failed attack

Entry:
- attack miss, bad contact angle, excessive lateral velocity, or close-range overlap without useful push direction.

Actions:
- Blade off unless the opponent remains in an active contact window.
- Reduce speed; steer toward an interior reset point.
- Reacquire player only after heading and lateral motion are controllable.

Exit:
- speed/heading stable and safe -> APPROACH or ORBIT;
- edge risk -> EDGE_GUARD.

Initial values: reset dwell 0.40 s; resume when heading error <45 degrees and lateral speed is below a measured threshold. Tune to actual vehicle handling.

### 5.7 PUSH_OUT — deliberate positional pressure

Entry:
- player has a higher predicted edge risk than the opponent;
- opponent has enough own clearance and a safe approach corridor;
- contact point/normal can push the player toward the nearest edge;
- no predicted self-out path.

Actions:
- Select a behind/side contact point so the impulse direction has an outward component for the player.
- Keep the opponent's own escape corridor directed inward.
- Re-evaluate edge risk every physics tick; cancel push immediately if self risk becomes high.
- Push is a tactical opportunity, not continuous full-throttle pursuit.

Exit:
- player escapes or contact geometry is lost -> ORBIT/APPROACH;
- self edge risk -> EDGE_GUARD;
- contact resolves and opponent is misaligned -> DISENGAGE_RESET.

Initial values: require player edge clearance <= 1.5x opponent's own clearance; require own clearance > stopping envelope + margin; approach from rear-side bearing 25–60 degrees. All are provisional and must be tuned with collision impulse direction.

### 5.8 ENERGY_MANAGER — blade resource policy

This policy is evaluated before every blade-on request:
- Preserve existing combatant mechanics: energy 0–100; blade-on drain 5–15/s based on blade ratio; blade-off recovery 4/s; energy below 10 limits blade ratio to 50%; zero energy is not itself defeat.
- Never request blade merely because distance is short. Require an actual attack or defensive contact window.
- Avoid starting a long dash if predicted energy cannot cover the attack window.
- At energy <20, prefer approach/orbit and short high-confidence attacks; blade off outside those windows.
- At energy <10, obey the existing low-energy cap; do not assume the cap prevents drain.
- Do not implement energy regeneration in AI. The Combatant component owns energy.

Initial thresholds: 70/40/20/10 bands are strategy tuning only. The existing hard threshold <10 is authoritative.

## 6. State hysteresis and deterministic behavior

- Evaluate the safety supervisor every physics frame.
- Tactical state selection may be throttled (e.g. 5–10 Hz) but actuator safety override must remain per physics frame.
- Use explicit state-entry timestamps and minimum dwell to prevent flicker.
- Add a small score margin before switching orbit direction or attack target.
- Keep randomness seeded/deterministic if used; avoid random steering as a substitute for decision-making.
- Log state transitions with reason, edge clearance, speed, stopping envelope, target bearing, and energy during development.

## 7. Anime presentation constraints

Keep the original battle language:
- A valid two-sided blade engagement can trigger the existing aura clash presentation.
- A successful attack can produce collision, aura pressure and knockback.
- A successful push can drive the opponent toward the arena edge.
- Overturn and out-of-bounds remain adjudicated by existing rules.

AI strategy controls *when and where* it attempts these interactions. It must not fabricate aura clashes, apply damage directly, alter the 0.25 s out timer, or bypass the collision system. The anime-inspired spectacle is preserved through existing combat systems, while numerical AI values remain original game parameters.

## 8. Proposed integration contract (assumptions, not existing APIs)

Verified current APIs:
- `VehicleController`: `velocity: Vector3`, `speed_ms: float`, `lateral_speed_ms: float`, `drifting: bool`, `global_position`, `global_transform`, `set_touch_steer(value, active)`, `set_touch_throttle(pressed, source="button")`, `set_touch_brake(pressed, source="button")`, `set_touch_reverse(pressed, source="button")`, `set_touch_blade(pressed, source="button")`.
- `VehicleController` constants: `MAX_SPEED=30`, `BRAKE_DECEL=34`, `TURN_RATE=2.35`, `ENGINE_ACCEL=20`.
- `VehicleCombatant`: `hull`, `max_hull`, `energy`, `blade_ratio`, `blade_durability`, `current_aura_power()`, `is_disabled`, `is_defeated()`.
- `Arena`: `ARENA_HALF_X=45`, `ARENA_HALF_Z=30`.
- `main.gd` currently adjudicates center out-of-bounds after 0.25 s; no physical wall collision is used.

Proposed adapter/data contract for implementation (names are suggestions, not claimed to exist):
- `_read_vehicle_state(vehicle) -> Dictionary`: position, planar velocity, forward, right, speed, lateral speed, heading, combatant stats.
- `_read_arena_bounds(arena) -> Vector2`: half extents.
- `_predict_edge_risk(position, planar_velocity, braking, horizon, footprint) -> Dictionary`: clearance, stopping distance, predicted crossing, risk score.
- `_choose_interior_waypoint(position, bounds) -> Vector3`.
- `_select_tactical_state(own_state, target_state, edge_risk) -> StringName`.
- `_apply_ai_controls(steer, throttle, brake, reverse, blade)`: writes through existing `set_touch_*` methods with source `"ai"`.

Do not add these methods to production scripts as part of this documentation/test-only PR unless the implementation owner chooses to adopt them.

## 9. Behavior test plan and acceptance criteria

The companion `game/tests/ai_behavior_test.gd` is a contract/specification test. It checks safety calculations and scenario expectations using deterministic synthetic states. It does **not** instantiate the production AI or prove the vehicle stops in a live Godot scene. After integration, add scene-level tests that drive the actual `VehicleController` and inspect actual out-of-bounds flags.

Mandatory acceptance scenarios:
1. **No self ring-out:** approach each of the four edges at low/medium/max speed; brake/turn before the vehicle center crosses the adjudication boundary.
2. **Corner approach:** diagonal velocity toward each corner; safety uses the nearer predicted boundary, not only radial distance.
3. **Bait test:** player runs near an edge, then turns inward at varied timing; AI cancels direct pursuit and stays inside.
4. **Bait at max speed:** repeat at 20, 25 and 30 m/s with different starting clearances.
5. **No false attack priority:** a valid attack opportunity is cancelled when own predicted edge risk is unsafe.
6. **Push-out safety:** AI may push an edge-side player only when its own stopping envelope remains safe; otherwise it disengages.
7. **No endless orbit:** orbit direction is stable for its dwell interval, but a valid safe attack window eventually exits ORBIT.
8. **Energy discipline:** blade is off outside attack/defense windows; existing Combatant owns drain/recovery and low-energy cap.
9. **Combat preservation:** no direct damage or aura calls from AI; real contact still flows through existing collision/combat scripts.
10. **State recovery:** failed dash and contact lead to reset/reacquisition rather than continued straight-line acceleration.

## 10. Tuning and telemetry checklist

Record for each test: frame/time, own position, planar velocity, heading, edge clearance, predicted boundary crossing, stopping distance, safety margin, state, state reason, throttle, brake, steer, blade, target position and energy.

Tune in this order:
1. Verify measured braking distance at 10/20/30 m/s and lateral drift.
2. Calibrate edge footprint and margin against the actual vehicle collision shape and center-based defeat rule.
3. Pass all edge/corner/bait tests before enabling attack.
4. Tune approach/orbit/dash distances using vehicle dimensions and turn response.
5. Tune push geometry from observed collision impulse vectors.
6. Tune energy thresholds from match duration and blade drain.

Do not tune the AI to exploit the 0.25 s defeat grace period. Target zero out-of-bounds events in ordinary play.
