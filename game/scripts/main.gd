extends Node3D
## 训练场主场景：组装竞技场、玩家战车、相机、HUD。
## 调试参数：--capture=<png路径> 渲染若干帧后截图退出；--autodrive 自动加速+战刃（截图/冒烟测试用）。

var _capture_path := ""
var _frames := 0
var _selftest := false
var _tick := 0
var _max_speed := 0.0
var _saw_drift := false
var _start_yaw := 0.0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_capture_path = arg.trim_prefix("--capture=")
		if arg == "--selftest":
			_selftest = true
			_start_yaw = $Player.rotation.y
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
	if _frames == 30:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var err := img.save_png(_capture_path)
		print("CAPTURE_SAVED ", _capture_path, " err=", err, " size=", img.get_size())
		get_tree().quit()


func _physics_process(_delta: float) -> void:
	if not _selftest:
		return
	_tick += 1
	var player := $Player
	_max_speed = maxf(_max_speed, player.speed_ms)
	_saw_drift = _saw_drift or player.drifting
	if _tick == 1:
		player.set_touch_throttle(true)
	elif _tick == 90:
		player.set_touch_steer(1.0, true)  # 高速大转向触发漂移
	elif _tick == 210:
		player.set_touch_throttle(false)
		player.set_touch_steer(0.0, false)
		player.set_touch_brake(true)
	elif _tick == 380:
		var turned := absf(angle_difference(_start_yaw, player.rotation.y))
		var ok: bool = _max_speed > 14.0 and turned > 0.5 and player.speed_ms < -2.0
		print("SELFTEST max_speed=", snappedf(_max_speed, 0.1), " turned_rad=", snappedf(turned, 0.01),
			" drift=", _saw_drift, " final_speed=", snappedf(player.speed_ms, 0.1),
			" pos=", player.global_position, " result=", "PASS" if ok else "FAIL")
		get_tree().quit(0 if ok else 1)
