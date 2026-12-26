extends Node3D
## 训练场主场景：组装竞技场、玩家战车、相机、HUD。
## 调试参数：--capture=<png路径> 渲染若干帧后截图退出；--autodrive 自动加速+战刃（截图/冒烟测试用）。

var _capture_path := ""
var _frames := 0
var _capture_frame := 30
var _selftest := false
var _tick := 0
var _max_speed := 0.0
var _saw_drift := false
var _max_drift_lat := 0.0
var _wheel_moved := false
var _blade_moved := false
var _start_yaw := 0.0
var _blade_y0 := 0.0
var _wheel_x0 := 0.0
var _wheel_dir_ok := false
var _pitch_accel_ok := false
var _base_checks_ok := false
var _brake_no_reverse := false
var _match_over := false
var _out_timer := {"player": 0.0, "opponent": 0.0}
var _combat_demo := false
var _player_start := Transform3D.IDENTITY
var _opponent_start := Transform3D.IDENTITY

func _ready() -> void:
	_player_start = $Player.global_transform
	_opponent_start = $Opponent.global_transform
	$HUD.bind_combat($Player/Combatant, $Opponent/Combatant)
	$HUD.on_restart = restart_match
	var arena := $Arena
	var rig := $CameraRig
	if arena and rig:
		rig.bounds_half_size = Vector2(arena.ARENA_HALF_X - 1.2, arena.ARENA_HALF_Z - 1.2)
		rig._snap()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_capture_path = arg.trim_prefix("--capture=")
		if arg.begins_with("--capture-frame="):
			_capture_frame = int(arg.trim_prefix("--capture-frame="))
		if arg == "--selftest":
			_selftest = true
			_start_yaw = $Player.rotation.y
			# 自测只验玩家驾驶：隔离对手 AI 与碰撞，避免迎面撞击搅乱转向/漂移断言
			var opponent := get_node_or_null("Opponent")
			if opponent:
				opponent.set_physics_process(false)
				var ai := opponent.get_node_or_null("AI")
				if ai:
					ai.set_physics_process(false)
				if opponent is CollisionObject3D:
					(opponent as CollisionObject3D).collision_layer = 0
					(opponent as CollisionObject3D).collision_mask = 0
				opponent.visible = false
		if arg == "--capture-closeup":
			# 近距离侧面机位，验证四轮接地
			rig.set_physics_process(false)
			var cam := $CameraRig/Camera3D
			rig.global_position = $Player.global_position + Vector3(7.5, 1.6, 0)
			cam.look_at($Player.global_position + Vector3(0, 0.55, 0), Vector3.UP)
		if arg == "--capture-stick":
			# 模拟摇杆右上推 + 右手加速/战刃按钮按下（走真实多点触控路径）
			$HUD.simulate_stick(0.75, -0.65)
			$HUD.simulate_button_touch("加速", 91, true)
			$HUD.simulate_button_touch("战刃", 92, true)
			for btn_name in ["加速", "战刃"]:
				var b: Button = $HUD._buttons[btn_name]
				b.toggle_mode = true
				b.button_pressed = true
		if arg == "--combat-demo":
			_combat_demo = true
		if arg.begins_with("--force-result="):
			var forced := arg.trim_prefix("--force-result=")
			call_deferred("_force_result", forced)
		if arg == "--autodrive":
			var player := $Player
			player.set_touch_throttle(true)
			player.set_touch_blade(true)
			player.set_touch_steer(0.35, true)
	print("SWORD_RIDER_KING_TRAINING_OK")

func _process(_delta: float) -> void:
	if _capture_path.is_empty():
		return
	_frames += 1
	if _frames == _capture_frame:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var err := img.save_png(_capture_path)
		print("CAPTURE_SAVED ", _capture_path, " err=", err, " size=", img.get_size())
		get_tree().quit()


func _force_result(result: String) -> void:
	# 调试/截图：强制结算（win 时把对手耐久打空走真实判定路径）
	if result == "win":
		$Opponent/Combatant.hull = 0.0
		$Opponent/Combatant.is_disabled = true
	elif result == "lose":
		$Player/Combatant.hull = 0.0
		$Player/Combatant.is_disabled = true
	else:
		$Player/Combatant.hull = 0.0
		$Opponent/Combatant.hull = 0.0
	_tick_match(0.0)

func restart_match() -> void:
	_match_over = false
	_out_timer = {"player": 0.0, "opponent": 0.0}
	for pair in [[$Player, _player_start], [$Opponent, _opponent_start]]:
		var vehicle := pair[0] as VehicleController
		vehicle.global_transform = pair[1]
		vehicle.velocity = Vector3.ZERO
		vehicle.speed_ms = 0.0
		vehicle.controls_locked = false
		(vehicle.get_node("Combatant") as VehicleCombatant).restore()
	$HUD.hide_result()
	$HUD.set_edge_warning("")
	print("MATCH_RESTART")

func _defeat_flags(vehicle: VehicleController, key: String, delta: float) -> Dictionary:
	var arena := $Arena
	var pos: Vector3 = vehicle.global_position
	var out: bool = absf(pos.x) > arena.ARENA_HALF_X or absf(pos.z) > arena.ARENA_HALF_Z
	_out_timer[key] = float(_out_timer[key]) + delta if out else 0.0
	var stats := vehicle.get_node("Combatant") as VehicleCombatant
	return {
		"out": float(_out_timer[key]) >= 0.25,
		"overturn": stats.overturn_timer >= 3.0,
		"destroyed": stats.hull <= 0.0,
	}

func _tick_match(delta: float) -> void:
	if _match_over or _selftest:
		return
	var outcome := CombatPhysics.evaluate_outcome(
		_defeat_flags($Player, "player", delta),
		_defeat_flags($Opponent, "opponent", delta))
	# 场边警告
	var pos: Vector3 = $Player.global_position
	var arena := $Arena
	var edge_dist := minf(arena.ARENA_HALF_X - absf(pos.x), arena.ARENA_HALF_Z - absf(pos.z))
	$HUD.set_edge_warning("危险！接近场边" if edge_dist < 4.0 else "")
	if str(outcome.result).is_empty():
		return
	_match_over = true
	$Player.controls_locked = true
	$Opponent.controls_locked = true
	$HUD.set_edge_warning("")
	$HUD.show_result(str(outcome.result), str(outcome.reason))
	print("MATCH_RESULT result=", outcome.result, " reason=", outcome.reason,
		" player_hull=", snappedf($Player/Combatant.hull, 0),
		" opponent_hull=", snappedf($Opponent/Combatant.hull, 0))

func _physics_process(_delta: float) -> void:
	_tick_match(_delta)
	if _combat_demo and not _match_over:
		# 冒烟验证：玩家自动朝对手冲撞并开战刃（走真实输入来源）
		var player := $Player
		var local_target: Vector3 = player.to_local($Opponent.global_position)
		var angle := atan2(local_target.x, -local_target.z)
		player.set_touch_steer(clampf(angle * 1.7, -1.0, 1.0), true)
		player.set_touch_throttle(true, "demo")
		player.set_touch_blade(true, "demo")
	if not _selftest:
		return
	_tick += 1
	var player := $Player
	_max_speed = maxf(_max_speed, player.speed_ms)
	_saw_drift = _saw_drift or player.drifting
	if player.drifting:
		_max_drift_lat = maxf(_max_drift_lat, absf(player.lateral_speed_ms))
	if _tick > 1 and player._model and player._model.blade:
		# 持续累计“曾经转过足够角度”，避免直接对比首尾角度因 2π 回绕造成假 FAIL
		_blade_moved = _blade_moved or absf(angle_difference(_blade_y0, player._model.blade.rotation.y)) > 0.5
	if _tick > 1 and player._model and player._model.wheels.size() > 0:
		_wheel_moved = _wheel_moved or absf(angle_difference(_wheel_x0, player._model.wheels[0].rotation.x)) > 0.5
	if _tick == 1:
		player.set_touch_throttle(true)
		player.set_touch_blade(true)
		if player._model and player._model.blade:
			_blade_y0 = player._model.blade.rotation.y
		if player._model and player._model.wheels.size() > 0:
			_wheel_x0 = player._model.wheels[0].rotation.x
	elif _tick == 90:
		# 前进阶段：车轮绕 X 应负转（车头 -Z 前进滚动），加速俯仰应抬头为正
		if player._model and player._model.wheels.size() > 0:
			_wheel_dir_ok = player._model.wheels[0].rotation.x < _wheel_x0 - 0.5
		if player._model and player._model.body_root:
			_pitch_accel_ok = player._model.body_root.rotation.x > 0.005
		player.set_touch_steer(1.0, true)  # 高速大转向触发漂移
	elif _tick == 210:
		player.set_touch_throttle(false)
		player.set_touch_steer(0.0, false)
		player.set_touch_brake(true)
	elif _tick == 380:
		_brake_no_reverse = player.speed_ms >= -0.05
		# 修复断言1：四轮接地（车体原点贴地，轮底=原点）
		var grounded: bool = absf(player.global_position.y) < 0.05 and player.is_on_floor()
		# 修复断言2：摇杆上推置加速、回中复位、释放复位（先松开自测的刹车按钮来源）
		player.set_touch_brake(false, "button")
		$HUD.simulate_stick(0.0, -1.0)
		var stick_on: bool = player._any_source("throttle")
		$HUD.simulate_stick(0.0, 0.0)
		var stick_reset: bool = not player._any_source("throttle") and not player._any_source("brake")
		# 修复断言3：多点触控来源聚合，摇杆松开不清按钮加速
		player.set_touch_throttle(true, "button")
		$HUD._reset_stick()
		var multi_ok: bool = player._any_source("throttle")
		player.set_touch_throttle(false, "button")
		# 第一批断言：三按钮多指同时按住，释放一指不清除其他来源
		$HUD.simulate_button_touch("加速", 11, true)
		$HUD.simulate_button_touch("刹车", 12, true)
		$HUD.simulate_button_touch("战刃", 13, true)
		var btn_all: bool = player._any_source("throttle") and player._any_source("brake") and player._any_source("blade")
		$HUD.simulate_button_touch("加速", 11, false)
		var btn_release_ok: bool = not player._any_source("throttle") and player._any_source("brake") and player._any_source("blade")
		$HUD.simulate_button_touch("刹车", 12, false)
		$HUD.simulate_button_touch("战刃", 13, false)
		var pitch_brake_ok: bool = player._model != null and player._model.body_root != null \
			and player._model.body_root.rotation.x < -0.005
		# 修复断言4：摇杆旋钮在视口内且与底座同心（锚点坐标修复）
		var knob_c: Vector2 = $HUD._stick_knob.get_global_rect().get_center()
		var base_c: Vector2 = $HUD._stick_base.get_global_rect().get_center()
		var hud_ok: bool = knob_c.distance_to(base_c) < 2.0
		var turned := absf(angle_difference(_start_yaw, player.rotation.y))
		# 方向断言：GLB 车头朝 -Z（前轮 z 小于后轮 z），与驾驶 forward=-basis.z 一致
		var heading_ok := false
		if player._model and player._model.wheels.size() == 4:
			# 用模型本地坐标判定前后（不受车体转向影响）
			var fl: Vector3 = player.to_local(player._model.wheels[0].global_position)
			var rl: Vector3 = player.to_local(player._model.wheels[2].global_position)
			heading_ok = fl.z < rl.z and player._model.blade != null
		var drift_grip_ok := _max_drift_lat > 0.8  # 漂移必须产生横向滑移，而非只改标志位
		_base_checks_ok = _max_speed > 14.0 and turned > 0.5 and _brake_no_reverse \
			and _saw_drift and drift_grip_ok and grounded and stick_on and stick_reset and multi_ok and hud_ok \
			and heading_ok and _blade_moved and _wheel_moved \
			and btn_all and btn_release_ok and _wheel_dir_ok and _pitch_accel_ok and pitch_brake_ok
		# 刹车不倒车已在上面断言；再单独验独立倒车输入
		player.set_touch_brake(false)
		player.set_touch_reverse(true, "selftest")
	elif _tick == 430:
		var reverse_works: bool = player.speed_ms < -0.5
		player.set_touch_reverse(false, "selftest")
		var final_ok: bool = _base_checks_ok and reverse_works
		print("SELFTEST max_speed=", snappedf(_max_speed, 0.1),
			" drift=", _saw_drift, " drift_lat_max=", snappedf(_max_drift_lat, 0.1),
			" brake_no_reverse=", _brake_no_reverse, " reverse_works=", reverse_works,
			" final_speed=", snappedf(player.speed_ms, 0.1),
			" base_checks=", _base_checks_ok, " result=", "PASS" if final_ok else "FAIL")
		get_tree().quit(0 if final_ok else 1)
