extends CharacterBody3D
class_name VehicleController
## 玩家战车驾驶：CharacterBody3D 街机物理。
## 选型理由：漂移/抓地需要可控的横向速度衰减模型，CharacterBody3D 确定性强、
## 不会像 RigidBody3D 那样翻车穿墙，适合擂台对撞原型；碰撞推挤后续用速度交换实现。

const MAX_SPEED := 30.0
const MAX_REVERSE := 11.0
const ENGINE_ACCEL := 20.0
const BRAKE_DECEL := 34.0
const DRAG := 0.18            # 一阶空气阻力系数（1/s），直接乘速度使用
const ROLL_RESIST := 3.5      # 松油门时的线性滚动减速（m/s^2）
const TURN_RATE := 2.35
const WHEEL_RADIUS_FRONT := 0.19  # 与 build_longzhanqi.py 中前轮半径一致
const WHEEL_RADIUS_REAR := 0.33   # 后轮半径

# HUD / 键盘写入的输入
var input_steer := 0.0      # -1 左 .. 1 右
var input_throttle := 0.0   # 0..1
var input_brake := 0.0      # 0..1（刹车/倒车）
var input_blade := false

var speed_ms := 0.0
var lateral_speed_ms := 0.0 # 横向滑移速度（世界水平速度在车身右向上的投影），供自测/调试
var drifting := false
var _blade_speed := 6.0
var _wheel_angles: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _model: VehicleModel

func _ready() -> void:
	floor_snap_length = 0.4
	_model = $Model as VehicleModel

func _physics_process(delta: float) -> void:
	_read_keyboard(delta)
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

	# 纵向动力：接近 MAX_SPEED 时加速度平滑趋零，不撞硬上限
	if input_throttle > 0.01:
		var headroom := clampf(1.0 - maxf(fwd_speed, 0.0) / MAX_SPEED, 0.0, 1.0)
		fwd_speed += ENGINE_ACCEL * input_throttle * delta * headroom
	if input_brake > 0.01:
		if fwd_speed > 0.6:
			fwd_speed -= BRAKE_DECEL * input_brake * delta
		else:
			fwd_speed -= ENGINE_ACCEL * 0.65 * input_brake * delta
	# 空气阻力与松油门滚动减速
	fwd_speed -= fwd_speed * DRAG * delta
	if input_throttle < 0.01 and input_brake < 0.01:
		fwd_speed = move_toward(fwd_speed, 0.0, ROLL_RESIST * delta)
	if drifting:
		fwd_speed = move_toward(fwd_speed, 0.0, 3.2 * delta)
	fwd_speed = clampf(fwd_speed, -MAX_REVERSE, MAX_SPEED)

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
	move_and_slide()
	speed_ms = fwd_speed
	_animate(delta, fwd_speed)

func _read_keyboard(delta: float) -> void:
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
	# 键盘与各触摸来源取或，互不覆盖（多点触控：摇杆松开不能清掉按钮的加速）
	input_throttle = 1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or _any_source("throttle")) else 0.0
	input_brake = 1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or _any_source("brake")) else 0.0
	input_blade = Input.is_key_pressed(KEY_SPACE) or _any_source("blade")

# HUD 触摸状态：按来源分别记录（摇杆 stick / 按钮 button / 自测 selftest），聚合取或
var _touch_active := false
var _sources := {"throttle": {}, "brake": {}, "blade": {}}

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

func set_touch_blade(pressed: bool, source: String = "button") -> void:
	_sources["blade"][source] = pressed

func _animate(delta: float, fwd_speed: float) -> void:
	if _model == null:
		return
	# 车头朝 -Z 前进时，车轮绕 +X 角速度应为负（接触点相对地面速度为零），
	# 因此负向累计；各轮按自身半径折算角速度（wheels 顺序 FL/FR/RL/RR）。
	for i in range(_model.wheels.size()):
		var radius := WHEEL_RADIUS_FRONT if i < 2 else WHEEL_RADIUS_REAR
		_wheel_angles[i] -= fwd_speed / radius * delta
		_model.wheels[i].rotation.x = _wheel_angles[i]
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
