extends CharacterBody3D
class_name VehicleController
## 玩家战车驾驶：CharacterBody3D 街机物理。
## 选型理由：漂移/抓地需要可控的横向速度衰减模型，CharacterBody3D 确定性强、
## 不会像 RigidBody3D 那样翻车穿墙，适合擂台对撞原型；车辆对撞通过独立战斗组件计算损伤和冲量。

const MAX_SPEED := 30.0
const MAX_REVERSE := 11.0
const ENGINE_ACCEL := 20.0
const BRAKE_DECEL := 34.0
const DRAG := 0.18            # 一阶空气阻力系数（1/s），直接乘速度使用
const ROLL_RESIST := 3.5      # 松油门时的线性滚动减速（m/s^2）
const TURN_RATE := 2.35
const WHEEL_RADIUS_FRONT := 0.19  # 与 build_longzhanqi.py 中前轮半径一致
const WHEEL_RADIUS_REAR := 0.33   # 后轮半径

# 对手战车关闭键盘读取，仅接受 AI/触摸来源输入。
@export var accept_keyboard_input := true

# HUD / 键盘写入的输入
var input_steer := 0.0      # -1 左 .. 1 右
var input_throttle := 0.0   # 0..1
var input_brake := 0.0      # 0..1（只减速，不倒车）
var input_reverse := 0.0    # 0..1（独立倒车输入）
var input_blade := false

var speed_ms := 0.0
var lateral_speed_ms := 0.0 # 横向滑移速度（世界水平速度在车身右向上的投影），供自测/调试
var drifting := false
var controls_locked := false  # 结算冻结：输入清零并刹车
var _blade_speed := 6.0
var _wheel_angles: Array[float] = []
var _model: VehicleModel
var _combat_hit_cooldowns: Dictionary = {}

func _ready() -> void:
	floor_snap_length = 0.4
	_model = $Model as VehicleModel

func _physics_process(delta: float) -> void:
	_read_keyboard(delta)
	if controls_locked:
		input_steer = 0.0
		input_throttle = 0.0
		input_reverse = 0.0
		input_blade = false
		input_brake = 1.0
	_tick_combat_cooldowns(delta)
	var stats := get_node_or_null("Combatant") as VehicleCombatant
	if stats:
		stats.tick(delta, input_blade and not controls_locked)
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := global_transform.basis.x
	right.y = 0.0
	right = right.normalized()

	# 持久的世界水平速度：转向只转车头，不直接把速度向量拧到新方向，
	# 这样转向自然产生横向分量，抓地/漂移 grip 才有对象可衰减。
	var planar_vel := Vector3(velocity.x, 0.0, velocity.z)
	var prev_fwd_speed := planar_vel.dot(forward)

	# 转向：速度越快转向越钝；倒车反向；静止不转（按转向前的纵向速度判定）
	var speed_factor := clampf(absf(prev_fwd_speed) / 9.0, 0.0, 1.0)
	var high_speed_damp := lerpf(1.0, 0.55, clampf(absf(prev_fwd_speed) / MAX_SPEED, 0.0, 1.0))
	if absf(prev_fwd_speed) > 0.4:
		var dir := signf(prev_fwd_speed)
		rotate_y(-input_steer * TURN_RATE * speed_factor * high_speed_damp * dir * delta)
		forward = -global_transform.basis.z
		forward.y = 0.0
		forward = forward.normalized()
		right = global_transform.basis.x
		right.y = 0.0
		right = right.normalized()

	# 在新车身坐标系下投影，得到纵向速度与横向滑移
	var fwd_speed := planar_vel.dot(forward)
	var lat_speed := planar_vel.dot(right)

	# 漂移判定：高速 + 大转向，或刹车+转向
	drifting = (absf(fwd_speed) > 13.0 and absf(input_steer) > 0.55) or \
		(absf(fwd_speed) > 10.0 and input_brake > 0.1 and absf(input_steer) > 0.35)

	fwd_speed = _update_forward_speed(fwd_speed, delta)

	# 横向抓地：正常强抓地，漂移时大幅降低形成侧滑
	var grip := 3.2 if drifting else 11.0
	lat_speed = lerpf(lat_speed, 0.0, clampf(grip * delta, 0.0, 1.0))
	lateral_speed_ms = lat_speed

	var vy := velocity.y
	if not is_on_floor():
		vy -= 22.0 * delta
	else:
		vy = -1.0
	velocity = forward * fwd_speed + right * lat_speed + Vector3(0, vy, 0)
	var velocity_before_collision := velocity
	move_and_slide()
	speed_ms = fwd_speed
	_resolve_vehicle_collisions(velocity_before_collision)
	_animate(delta, fwd_speed)

func _update_forward_speed(current_speed: float, delta: float) -> float:
	# 刹车永远只把速度拉向 0，绝不产生负速度；倒车是独立输入。
	if input_brake > 0.01:
		current_speed = move_toward(current_speed, 0.0, BRAKE_DECEL * input_brake * delta)
	elif input_reverse > 0.01:
		if current_speed > 0.0:
			current_speed = move_toward(current_speed, 0.0, BRAKE_DECEL * delta)
		else:
			current_speed = move_toward(current_speed, -MAX_REVERSE, ENGINE_ACCEL * 0.65 * delta)
	elif input_throttle > 0.01:
		if current_speed < 0.0:
			current_speed = move_toward(current_speed, 0.0, ENGINE_ACCEL * input_throttle * delta)
		else:
			# 接近 MAX_SPEED 时加速度平滑趋零，不撞硬上限（保留 main 手感）
			var headroom := clampf(1.0 - current_speed / MAX_SPEED, 0.0, 1.0)
			current_speed += ENGINE_ACCEL * input_throttle * delta * headroom
	elif input_throttle < 0.01:
		current_speed = move_toward(current_speed, 0.0, ROLL_RESIST * delta)
	current_speed -= current_speed * DRAG * delta
	if drifting:
		current_speed = move_toward(current_speed, 0.0, 3.2 * delta)
	return clampf(current_speed, -MAX_REVERSE, MAX_SPEED)

func _read_key_steer() -> float:
	if not accept_keyboard_input:
		return 0.0
	var steer := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer += 1.0
	return steer

func _read_keyboard(delta: float) -> void:
	# 转向来源分离：键盘与摇杆/AI 互不覆盖；键盘优先，松开恢复触摸转向，皆松开平滑回中。
	# 对手战车 accept_keyboard_input=false，只接受 AI 写入的来源状态。
	var key_steer := _read_key_steer()
	if key_steer != 0.0:
		input_steer = key_steer
	elif _touch_active:
		input_steer = _touch_steer
	else:
		input_steer = move_toward(input_steer, 0.0, 12.0 * delta)
	if accept_keyboard_input:
		input_throttle = 1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or _any_source("throttle")) else 0.0
		input_brake = 1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or _any_source("brake")) else 0.0
		input_reverse = 1.0 if (Input.is_key_pressed(KEY_R) or _any_source("reverse")) else 0.0
		input_blade = Input.is_key_pressed(KEY_SPACE) or _any_source("blade")
	else:
		input_throttle = 1.0 if _any_source("throttle") else 0.0
		input_brake = 1.0 if _any_source("brake") else 0.0
		input_reverse = 1.0 if _any_source("reverse") else 0.0
		input_blade = _any_source("blade")

# HUD 触摸状态：按来源分别记录（摇杆 stick / 按钮 button / AI ai / 自测 selftest），聚合取或
var _touch_active := false
var _touch_steer := 0.0
var _sources := {"throttle": {}, "brake": {}, "reverse": {}, "blade": {}}

func _any_source(kind: String) -> bool:
	for v in _sources[kind].values():
		if v:
			return true
	return false

func set_touch_steer(value: float, active: bool) -> void:
	_touch_active = active
	_touch_steer = clampf(value, -1.0, 1.0) if active else 0.0
	# 仅在没有键盘转向输入时立即同步，避免键盘按住时拖摇杆造成单帧跳变
	if _touch_active and _read_key_steer() == 0.0:
		input_steer = _touch_steer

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
	# 车头朝 -Z：右手系绕 +X 负向旋转使车轮顶部向 -Z 前滚；前后轮尺寸不同，按各轮半径独立计算角速度
	if _wheel_angles.size() != _model.wheels.size():
		_wheel_angles.resize(_model.wheels.size())
		for i in _model.wheels.size():
			_wheel_angles[i] = _model.wheels[i].rotation.x
	for i in _model.wheels.size():
		var radius := _model.get_wheel_radius(i)
		_wheel_angles[i] -= fwd_speed / radius * delta
		_model.wheels[i].rotation.x = _wheel_angles[i]
	for p in _model.front_pivots:
		p.rotation.y = -input_steer * 0.45
	# 战刃：转速比例由战斗组件管理（按住爬升/松开衰减/能量约束），映射到视觉转速
	var stats := get_node_or_null("Combatant") as VehicleCombatant
	var ratio := stats.blade_ratio if stats else (1.0 if input_blade else 0.0)
	_blade_speed = 7.0 + 39.0 * ratio
	if _model.blade:
		_model.blade.rotate_y(_blade_speed * delta)  # 圆盘战刃水平旋转
	# 气浪显示按实际有效气浪强度：能量归零时转速还在衰减，但气浪已停，不再显示
	var aura_active := ratio > 0.25 and (stats.current_aura_power() > 0.0 if stats else input_blade)
	if _model.aura:
		_model.aura.visible = aura_active
		if aura_active:
			var s := 1.0 + 0.10 * sin(Time.get_ticks_msec() * 0.03)
			_model.aura.scale = Vector3(s, 1.0, s)
			_model.aura.rotation_degrees.y -= 260.0 * delta
	# 车身侧倾/俯仰反馈
	if _model.body_root:
		var tilt_roll := deg_to_rad(stats.tilt_deg) if stats else 0.0
		var target_roll := input_steer * clampf(absf(fwd_speed) / MAX_SPEED, 0.0, 1.0) * 0.035 + tilt_roll
		_model.body_root.rotation.z = lerpf(_model.body_root.rotation.z, target_roll, clampf(8.0 * delta, 0.0, 1.0))
		# 车头朝 -Z：右手系绕 +X 正向抬头（加速后仰），负向点头（刹车前倾）
		var target_pitch := clampf(input_throttle * 0.03 - input_brake * 0.04, -0.06, 0.05)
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
		var other_stats := other.get_node_or_null("Combatant") as VehicleCombatant
		if other_stats == null or other_stats.is_disabled:
			continue
		var other_id := other.get_instance_id()
		if _combat_hit_cooldowns.has(other_id):
			continue
		var normal := -collision.get_normal() # 从本车（攻击方）指向对方
		var relative_velocity := velocity_before_collision - other.velocity
		var defender_local_point := other.to_local(collision.get_position())
		# 气浪：单方开刃获得加成；双方开刃先做气浪对抗（每 0.4 秒最多结算一次，
		# 本次碰撞冷却 0.25 秒保证一次接触只结算一次伤害）。
		var power_a := attacker_stats.current_aura_power()
		var power_b := other_stats.current_aura_power()
		var effective_aura := power_a
		var knockback_a := 1.0  # 作用于对方的击退倍率
		var knockback_b := 1.0  # 作用于本车的击退倍率
		var clash_tier := ""
		# 气浪对抗与显示统一判定：双方转速比例 >0.25 且有效强度 >0。
		# 低转速或能量归零时不触发对抗/稳定性损失（普通碰撞伤害照常结算）
		if CombatPhysics.should_aura_clash(attacker_stats.blade_ratio, power_a, other_stats.blade_ratio, power_b):
			var clash := CombatPhysics.resolve_aura_clash(power_a, power_b)
			clash_tier = str(clash.tier)
			attacker_stats.apply_stability_loss(float(clash.stability_loss_a))
			other_stats.apply_stability_loss(float(clash.stability_loss_b))
			attacker_stats.blade_durability = maxf(attacker_stats.blade_durability - 5.0, 0.0)
			other_stats.blade_durability = maxf(other_stats.blade_durability - 5.0, 0.0)
			if int(clash.advantage) == 1:
				knockback_a = float(clash.knockback_multiplier)
			elif int(clash.advantage) == -1:
				knockback_b = float(clash.knockback_multiplier)
				effective_aura = maxf(power_a - power_b * 0.7, 0.0)
		var hit_result := CombatPhysics.resolve_vehicle_contact(
			attacker_stats.mass_kg,
			other_stats.mass_kg,
			relative_velocity,
			normal,
			defender_local_point,
			other_stats.half_extents,
			attacker_stats.attack_power,
			other_stats.defense,
			CombatPhysics.PART_BODY,
			0.15,
			effective_aura
		)
		if float(hit_result.get("impulse", 0.0)) <= 0.0:
			continue
		_combat_hit_cooldowns[other_id] = 0.25
		other._combat_hit_cooldowns[get_instance_id()] = 0.25
		other_stats.receive_contact(hit_result)
		# 反作用：攻击方承受 40% 反冲伤害，避免先检测到碰撞的一方无伤。
		var recoil := hit_result.duplicate()
		recoil["hull_damage"] = float(hit_result.hull_damage) * 0.4
		recoil["part_damage"] = float(hit_result.part_damage) * 0.4
		recoil["stability_damage"] = float(hit_result.stability_damage) * 0.4
		attacker_stats.receive_contact(recoil)
		print("COMBAT_HIT dmg=", snappedf(float(hit_result.hull_damage), 1),
			" aura=", snappedf(effective_aura, 0.01), " cap=", hit_result.damage_cap, " clash=", clash_tier,
			" defender_hull=", snappedf(other_stats.hull, 0),
			" attacker_hull=", snappedf(attacker_stats.hull, 0))
		apply_combat_impulse(-normal, float(hit_result.impulse) * knockback_b, attacker_stats.mass_kg)
		other.apply_combat_impulse(normal, float(hit_result.impulse) * knockback_a, other_stats.mass_kg)

func apply_combat_impulse(direction: Vector3, impulse: float, body_mass: float) -> void:
	var horizontal := direction
	horizontal.y = 0.0
	if horizontal.length_squared() <= 0.0001:
		return
	velocity += horizontal.normalized() * maxf(impulse, 0.0) / maxf(body_mass, 0.1)
