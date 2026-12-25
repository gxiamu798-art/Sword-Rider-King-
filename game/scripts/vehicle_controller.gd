extends CharacterBody3D
class_name VehicleController
## 玩家战车驾驶：CharacterBody3D 街机物理。
## 选型理由：漂移/抓地需要可控的横向速度衰减模型，CharacterBody3D 确定性强、
## 不会像 RigidBody3D 那样翻车穿墙，适合擂台对撞原型；碰撞推挤后续用速度交换实现。

const MAX_SPEED := 30.0
const MAX_REVERSE := 11.0
const ENGINE_ACCEL := 20.0
const BRAKE_DECEL := 34.0
const DRAG := 0.55
const ROLL_RESIST := 2.2
const TURN_RATE := 2.35

# HUD / 键盘写入的输入
var input_steer := 0.0      # -1 左 .. 1 右
var input_throttle := 0.0   # 0..1
var input_brake := 0.0      # 0..1（刹车/倒车）
var input_blade := false

var speed_ms := 0.0
var drifting := false
var _blade_speed := 6.0
var _wheel_angles: Array[float] = []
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
	move_and_slide()
	_animate(delta, fwd_speed)

func _update_forward_speed(current_speed: float, delta: float) -> float:
	# 刹车优先于油门：只把速度拉向 0，绝不通过刹车制造负速度。
	if input_brake > 0.01:
		current_speed = move_toward(current_speed, 0.0, BRAKE_DECEL * input_brake * delta)
	elif input_throttle > 0.01:
		current_speed += ENGINE_ACCEL * input_throttle * delta * (1.0 - clampf(current_speed / MAX_SPEED, 0.0, 1.0) * 0.75)
	else:
		current_speed = move_toward(current_speed, 0.0, ROLL_RESIST * delta)

	# 阻力、漂移减速与速度边界。当前版本没有独立倒车输入，因此禁止负速度。
	current_speed -= current_speed * DRAG * delta * 0.12
	if drifting:
		current_speed = move_toward(current_speed, 0.0, 3.2 * delta)
	return clampf(current_speed, 0.0, MAX_SPEED)

func _read_key_steer() -> float:
	var steer := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer += 1.0
	return steer

func _read_keyboard(delta: float) -> void:
	var key_steer := _read_key_steer()
	# 转向来源分离：键盘与摇杆互不覆盖对方状态；
	# 键盘按住时优先响应键盘，松开后若摇杆仍按住则无缝恢复摇杆角度，二者皆松开才平滑回中。
	if key_steer != 0.0:
		input_steer = key_steer
	elif _touch_active:
		input_steer = _touch_steer
	else:
		# 转向回正时间相关：原 0.2/帧@60fps ≈ 12/秒，乘 delta 保持手感且帧率无关
		input_steer = move_toward(input_steer, 0.0, 12.0 * delta)
	# 键盘与各触摸来源取或，互不覆盖（多点触控：摇杆松开不能清掉按钮的加速）
	input_throttle = 1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or _any_source("throttle")) else 0.0
	input_brake = 1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or _any_source("brake")) else 0.0
	input_blade = Input.is_key_pressed(KEY_SPACE) or _any_source("blade")

# HUD 触摸状态：按来源分别记录（摇杆 stick / 按钮 button / 自测 selftest），聚合取或
var _touch_active := false
var _touch_steer := 0.0
var _sources := {"throttle": {}, "brake": {}, "blade": {}}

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
		# 车头朝 -Z：右手系绕 +X 正向抬头（加速后仰），负向点头（刹车前倾）
		var target_pitch := clampf(input_throttle * 0.03 - input_brake * 0.04, -0.06, 0.05)
		_model.body_root.rotation.x = lerpf(_model.body_root.rotation.x, target_pitch, clampf(8.0 * delta, 0.0, 1.0))
