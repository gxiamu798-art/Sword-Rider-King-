extends CharacterBody3D
class_name VehicleController
## 玩家战车驾驶：CharacterBody3D 街机物理。
## 选型理由：漂移/抓地需要可控的横向速度衰减模型，CharacterBody3D 确定性强、
## 不会像 RigidBody3D 那样翻车穿墙，适合擂台对撞原型；车辆对撞通过独立战斗组件计算损伤和冲量。

const MAX_SPEED := 30.0
const MAX_REVERSE := 11.0
const ENGINE_ACCEL := 20.0
const BRAKE_DECEL := 34.0
const DRAG := 0.55
const ROLL_RESIST := 2.2
const TURN_RATE := 2.35

# 对手战车关闭键盘读取，仅接受 AI/触摸来源输入。
@export var accept_keyboard_input := true

# HUD / 键盘写入的输入
var input_steer := 0.0      # -1 左 .. 1 右
var input_throttle := 0.0   # 0..1
var input_brake := 0.0      # 0..1（只减速，不倒车）
var input_reverse := 0.0    # 0..1（独立倒车输入）
var input_blade := false

var speed_ms := 0.0
var drifting := false
var _blade_speed := 6.0
var _wheel_angle := 0.0
var _model: VehicleModel
var _combat_hit_cooldowns: Dictionary = {}

func _ready() -> void:
	floor_snap_length = 0.4
	_model = $Model as VehicleModel

func _physics_process(delta: float) -> void:
	_read_keyboard(delta)
	_tick_combat_cooldowns(delta)
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := global_transform.basis.x
	right.y = 0.0
	right = right.normalized()

	var fwd_speed := velocity.dot(forward)
	var lat_speed := velocity.dot(right)
	speed_ms = fwd_speed

	# 转向：速度越快转向越钝；倒车反向；静止不转
	var speed_factor := clampf(absf(fwd_speed) / 9.0, 0.0, 1.0)
	var high_speed_damp := lerpf(1.0, 0.55, clampf(absf(fwd_speed) / MAX_SPEED, 0.0, 1.0))
	if absf(fwd_speed) > 0.4:
		var dir := signf(fwd_speed)
		rotate_y(-input_steer * TURN_RATE * speed_factor * high_speed_damp * dir * delta)
		forward = -global_transform.basis.z
		forward.y = 0.0
		forward = forward.normalized()
		right = global_transform.basis.x
		right.y = 0.0
		right = right.normalized()

	# 漂移判定：高速 + 大转向，或刹车+转向
	drifting = absf(fwd_speed) > 13.0 and absf(input_steer) > 0.55 or \
		(absf(fwd_speed) > 10.0 and input_brake > 0.1 and absf(input_steer) > 0.35)

	fwd_speed = _update_forward_speed(fwd_speed, delta)


	# 横向抓地：正常强抓地，漂移时大幅降低形成侧滑
	var grip := 3.2 if drifting else 11.0
	lat_speed = lerpf(lat_speed, 0.0, clampf(grip * delta, 0.0, 1.0))

	var vy := velocity.y
	if not is_on_floor():
		vy -= 22.0 * delta
	else:
		vy = -1.0
	velocity = forward * fwd_speed + right * lat_speed + Vector3(0, vy, 0)
	var velocity_before_collision := velocity
	move_and_slide()
	_resolve_vehicle_collisions(velocity_before_collision)
	_animate(delta, fwd_speed)

func _update_forward_speed(current_speed: float, delta: float) -> float:
	# 刹车永远只把速度拉向 0，绝不产生负速度。
	if input_brake > 0.01:
		current_speed = move_toward(current_speed, 0.0, BRAKE_DECEL * input_brake * delta)
	elif input_reverse > 0.01:
		# 倒车是独立操作：车辆还在前进时先减速，停稳后才开始倒车。
		if current_speed > 0.0:
			current_speed = move_toward(current_speed, 0.0, BRAKE_DECEL * delta)
		else:
			current_speed = move_toward(current_speed, -MAX_REVERSE, ENGINE_ACCEL * 0.65 * delta)
	else:
		if input_throttle > 0.01:
			if current_speed < 0.0:
				current_speed = move_toward(current_speed, 0.0, ENGINE_ACCEL * input_throttle * delta)
			else:
				current_speed += ENGINE_ACCEL * input_throttle * delta * (1.0 - clampf(current_speed / MAX_SPEED, 0.0, 1.0) * 0.75)
		else:
			current_speed = move_toward(current_speed, 0.0, ROLL_RESIST * delta)

	# 轻微空气阻力；限制正向和倒车最高速度。
	current_speed -= current_speed * DRAG * delta * 0.12
	if drifting:
		current_speed = move_toward(current_speed, 0.0, 3.2 * delta)
	return clampf(current_speed, -MAX_REVERSE, MAX_SPEED)

func _read_keyboard(delta) -> void:
	if accept_keyboard_input:
		var steer := 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			steer -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			steer += 1.0
		if steer != 0.0:
			input_steer = steer
		elif not _touch_active:
			# 转向回正时间相关：原 0.2/帧@60fps ≈ 12/秒，乘 delta 保持手感且帧率无关
			input_steer = move_toward(input_steer, 0.0, 12.0 * delta)
		# 键盘与触摸来源取或；AI 战车关闭键盘读取，避免跟随玩家按键。
		input_throttle = 1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or _any_source("throttle")) else 0.0
		input_brake = 1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or _any_source("brake")) else 0.0
		input_reverse = 1.0 if (Input.is_key_pressed(KEY_R) or _any_source("reverse")) else 0.0
		input_blade = Input.is_key_pressed(KEY_SPACE) or _any_source("blade")
	else:
		# 非玩家车辆只接受由 AI 等控制器写入的来源状态。
		if not _touch_active:
			input_steer = move_toward(input_steer, 0.0, 12.0 * delta)
		input_throttle = 1.0 if _any_source("throttle") else 0.0
		input_brake = 1.0 if _any_source("brake") else 0.0
		input_reverse = 1.0 if _any_source("reverse") else 0.0
		input_blade = _any_source("blade")

# HUD 触摸状态：按来源分别记录（摇杆 stick / 按钮 button / 自测 selftest），聚合取或
var _touch_active := false
var _sources := {"throttle": {}, "brake": {}, "reverse": {}, "blade": {}}

func _any_source(kind: String) -> bool:
	for v in _sources[kind].values():
		if v:
			return true
	return false

func set_touch_steer(value: float, active: bool) -> void:
	_touch_active = active
	if active:
		input_steer = clampf(value, -1.0, 1.0)

func set_touch_throttle(pressed: bool, source: String = "button") -> void:
	_sources["throttle"][source] = pressed

func set_touch_brake(pressed: bool, source: String = "button") -> void:
	_sources["brake"][source] = pressed

func set_touch_reverse(pressed: bool, source: String = "button") -> void:
	_sources["reverse"][source] = pressed

func set_touch_blade(pressed: bool, source: String = "button") -> void:
	_sources["blade"][source] = pressed

func _animate(delta: float, fwd_speed: float) -> void:
	if _model == null:
		return
	_wheel_angle += fwd_speed / 0.42 * delta
	for w in _model.wheels:
		w.rotation.x = _wheel_angle
	for p in _model.front_pivots:
		p.rotation.y = -input_steer * 0.45
	# 战刃：常转，攻击时加速 + 气浪环
	var target := 46.0 if input_blade else 7.0
	_blade_speed = lerpf(_blade_speed, target, clampf(6.0 * delta, 0.0, 1.0))
	if _model.blade:
		_model.blade.rotate_y(_blade_speed * delta)  # 圆盘战刃水平旋转
	if _model.aura:
		_model.aura.visible = input_blade
		if input_blade:
			var s := 1.0 + 0.10 * sin(Time.get_ticks_msec() * 0.03)
			_model.aura.scale = Vector3(s, 1.0, s)
			_model.aura.rotation_degrees.y -= 260.0 * delta
	# 车身侧倾/俯仰反馈
	if _model.body_root:
		var target_roll := input_steer * clampf(absf(fwd_speed) / MAX_SPEED, 0.0, 1.0) * 0.035
		_model.body_root.rotation.z = lerpf(_model.body_root.rotation.z, target_roll, clampf(8.0 * delta, 0.0, 1.0))
		var target_pitch := clampf(-input_throttle * 0.03 + input_brake * 0.04, -0.05, 0.06)
		_model.body_root.rotation.x = lerpf(_model.body_root.rotation.x, target_pitch, clampf(8.0 * delta, 0.0, 1.0))

func _tick_combat_cooldowns(delta: float) -> void:
	for key in _combat_hit_cooldowns.keys():
		var remaining := maxf(float(_combat_hit_cooldowns[key]) - delta, 0.0)
		if remaining <= 0.0:
			_combat_hit_cooldowns.erase(key)
		else:
			_combat_hit_cooldowns[key] = remaining

func _resolve_vehicle_collisions(velocity_before_collision: Vector3) -> void:
	var attacker_stats := get_node_or_null("Combatant") as VehicleCombatant
	if attacker_stats == null or attacker_stats.is_disabled:
		return
	for index in range(get_slide_collision_count()):
		var collision := get_slide_collision(index)
		var other := collision.get_collider() as VehicleController
		if other == null or other == self:
			continue
		# 首次检测到接触的一方统一结算双方损伤，并给双方写入冷却，避免重复结算。
		var other_stats := other.get_node_or_null("Combatant") as VehicleCombatant
		if other_stats == null or other_stats.is_disabled:
			continue
		var other_id := other.get_instance_id()
		if _combat_hit_cooldowns.has(other_id):
			continue
		var normal := -collision.get_normal() # 从本车（攻击方）指向对方
		var relative_velocity := velocity_before_collision - other.velocity
		var contact_point := collision.get_position()
		var defender_local_point := other.to_local(contact_point)
		var hit_result := CombatPhysics.resolve_vehicle_contact(
			attacker_stats.mass_kg,
			other_stats.mass_kg,
			relative_velocity,
			normal,
			defender_local_point,
			other_stats.half_extents,
			attacker_stats.attack_power,
			other_stats.defense,
			CombatPhysics.PART_BODY
		)
		if float(hit_result.get("impulse", 0.0)) <= 0.0:
			continue
		_combat_hit_cooldowns[other_id] = 0.35
		other._combat_hit_cooldowns[get_instance_id()] = 0.35
		other_stats.receive_contact(hit_result)
		# 对本车也按反向接触计算一次：双方各自使用自己的受击位置、装甲和防御值。
		var attacker_local_point := to_local(contact_point)
		var reverse_hit_result := CombatPhysics.resolve_vehicle_contact(
			other_stats.mass_kg,
			attacker_stats.mass_kg,
			-relative_velocity,
			-normal,
			attacker_local_point,
			attacker_stats.half_extents,
			other_stats.attack_power,
			attacker_stats.defense,
			CombatPhysics.PART_BODY
		)
		attacker_stats.receive_contact(reverse_hit_result)
		# CharacterBody3D 不会自动推动另一个 CharacterBody3D，按冲量/质量补上速度交换。
		apply_combat_impulse(-normal, float(hit_result.impulse), attacker_stats.mass_kg)
		other.apply_combat_impulse(normal, float(hit_result.impulse), other_stats.mass_kg)

func apply_combat_impulse(direction: Vector3, impulse: float, body_mass: float) -> void:
	var horizontal := direction
	horizontal.y = 0.0
	if horizontal.length_squared() <= 0.0001:
		return
	velocity += horizontal.normalized() * maxf(impulse, 0.0) / maxf(body_mass, 0.1)
