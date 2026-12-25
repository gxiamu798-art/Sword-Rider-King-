extends SceneTree
## 独立自动化回归测试套件（Batch 1/2/3，无 GLB 环境也可运行）。
## 运行：~/workspace/godot/godot --headless --path game -s res://tests/run_tests.gd

const ArenaScene := preload("res://scenes/training_arena.tscn")
const VehicleModelScript := preload("res://scripts/vehicle_model.gd")

var _passed := 0
var _failed := 0
var _tick := 0
var _main: Node3D
var _obstacle: StaticBody3D

func _check(label: String, cond: bool, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label, (" | " + detail) if not detail.is_empty() else "")

func _send_key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _initialize() -> void:
	_main = ArenaScene.instantiate() as Node3D
	root.add_child(_main)

func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 3:
		_test_arena_zfighting_and_materials()
		_test_steering_conflict()
		_test_brake_physics()
		_test_hud_multitouch()
		_test_aura_node_reference()
		_test_wheel_radii_and_roll_rates()
		_setup_camera_wall_test()
	elif _tick == 6:
		_test_camera_bounds_and_raycast()
		print("TEST_SUMMARY passed=", _passed, " failed=", _failed, " result=", "PASS" if _failed == 0 else "FAIL")
		quit(0 if _failed == 0 else 1)
	return false

func _test_arena_zfighting_and_materials() -> void:
	var arena := _main.get_node("Arena")
	var ground_body := arena.get_node("GroundBody") as StaticBody3D
	var outer_vis := ground_body.get_node("OuterGroundVisual") as MeshInstance3D
	var inner_vis := arena.get_node("ArenaFloorVisual") as MeshInstance3D
	var center_line := arena.get_node("CenterLine") as MeshInstance3D
	var side_l := arena.get_node("SideLineL") as MeshInstance3D
	var side_r := arena.get_node("SideLineR") as MeshInstance3D
	var ring := arena.get_node("CenterRing") as MeshInstance3D

	var col_shape := ground_body.get_child(0) as CollisionShape3D
	var col_box := col_shape.shape as BoxShape3D
	var col_top := ground_body.position.y + col_shape.position.y + col_box.size.y * 0.5
	_check("arena.ground_collision_top_zero", is_equal_approx(col_top, 0.0), "col_top=%f" % col_top)

	var outer_top := ground_body.position.y + outer_vis.position.y + (outer_vis.mesh as BoxMesh).size.y * 0.5
	var inner_top := inner_vis.position.y + (inner_vis.mesh as BoxMesh).size.y * 0.5
	_check("arena.outer_below_inner_no_zfight", outer_top <= inner_top - 0.02, "outer=%f inner=%f" % [outer_top, inner_top])
	_check("arena.inner_top_matches_collision", is_equal_approx(inner_top, col_top), "inner=%f col=%f" % [inner_top, col_top])

	for line_info in [["center", center_line], ["side_l", side_l], ["side_r", side_r]]:
		var m := line_info[1] as MeshInstance3D
		var bottom := m.position.y - (m.mesh as BoxMesh).size.y * 0.5
		_check("arena.line_above_floor_" + line_info[0], bottom > inner_top + 0.002, "bottom=%f inner_top=%f" % [bottom, inner_top])

	var ring_mesh := ring.mesh as TorusMesh
	var tube_r := (ring_mesh.outer_radius - ring_mesh.inner_radius) * 0.5
	var ring_bottom := ring.position.y - tube_r * ring.scale.y
	_check("arena.ring_above_floor", ring_bottom > inner_top + 0.001, "ring_bottom=%f" % ring_bottom)

	# 围栏墙体与压顶条四角不重叠检查
	var wall_nodes: Array[Node3D] = []
	for c in arena.get_children():
		if c is StaticBody3D and c != ground_body:
			wall_nodes.append(c)
	var ns_len := 0.0
	var ew_len := 0.0
	for w in wall_nodes:
		var sz := ((w.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
		if sz.x > sz.z:
			ns_len = sz.x
		else:
			ew_len = sz.z
	# 东西墙长度应 <= 2*HALF_Z - 1.0，正好收进南北墙厚度 1.0 内侧
	_check("arena.fence_corners_no_overlap",
		is_equal_approx(ns_len, arena.ARENA_HALF_X * 2.0 + 1.0) and ew_len <= arena.ARENA_HALF_Z * 2.0 - 1.0 + 0.001,
		"ns_len=%f ew_len=%f" % [ns_len, ew_len])

	# 材质复用验证：收集所有 MeshInstance3D，检查唯一材质数远小于网格数
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(arena, meshes)
	var unique_mats := {}
	for mi in meshes:
		if mi.mesh and mi.mesh.get_surface_count() > 0:
			var mat := mi.mesh.surface_get_material(0)
			if mat:
				unique_mats[mat.get_instance_id()] = true
	_check("arena.material_reuse", unique_mats.size() < meshes.size() / 2 and arena._mat_cache.size() == unique_mats.size(),
		"meshes=%d unique_mats=%d cache=%d" % [meshes.size(), unique_mats.size(), arena._mat_cache.size()])
	print("INFO arena.materials meshes=", meshes.size(), " unique_mats=", unique_mats.size(), " cache=", arena._mat_cache.size())

func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			out.append(c)
		_collect_meshes(c, out)

func _test_steering_conflict() -> void:
	var p := _main.get_node("Player") as VehicleController
	# 清空按键与触摸
	_send_key(KEY_A, false)
	_send_key(KEY_D, false)
	p.set_touch_steer(0.0, false)
	p.input_steer = 0.0

	# 1) 仅摇杆右推 0.6
	p.set_touch_steer(0.6, true)
	p._read_keyboard(1.0 / 60.0)
	_check("steer.touch_only", is_equal_approx(p.input_steer, 0.6), "got=%f" % p.input_steer)

	# 2) 按住摇杆 0.6 时按下 A (-1.0) -> 键盘优先
	_send_key(KEY_A, true)
	p._read_keyboard(1.0 / 60.0)
	_check("steer.key_overrides_touch", is_equal_approx(p.input_steer, -1.0), "got=%f" % p.input_steer)

	# 3) 按住 A 时拖动摇杆到 0.35 -> 不应单帧跳变到 0.35
	p.set_touch_steer(0.35, true)
	_check("steer.touch_drag_no_flicker_while_key_held", is_equal_approx(p.input_steer, -1.0), "got=%f" % p.input_steer)

	# 4) 松开 A 但摇杆仍按住 0.35 -> 无缝回到 0.35（不卡死在 -1.0！）
	_send_key(KEY_A, false)
	p._read_keyboard(1.0 / 60.0)
	_check("steer.release_key_restores_touch", is_equal_approx(p.input_steer, 0.35), "got=%f" % p.input_steer)

	# 5) 按住 D 时松开摇杆 -> 不应清掉键盘转向
	_send_key(KEY_D, true)
	p._read_keyboard(1.0 / 60.0)
	p.set_touch_steer(0.0, false)
	p._read_keyboard(1.0 / 60.0)
	_check("steer.release_touch_keeps_key", is_equal_approx(p.input_steer, 1.0), "got=%f" % p.input_steer)

	# 6) 两者均松开 -> 按时间平滑回中（不瞬跳也不卡死）
	_send_key(KEY_D, false)
	p._read_keyboard(1.0 / 60.0)
	var after_one := p.input_steer
	_check("steer.both_released_smooth_decay", after_one > 0.0 and after_one < 1.0, "after_one=%f" % after_one)
	for _i in range(15):
		p._read_keyboard(1.0 / 60.0)
	_check("steer.both_released_returns_zero", is_equal_approx(p.input_steer, 0.0), "final=%f" % p.input_steer)

func _test_brake_physics() -> void:
	var p := VehicleController.new()
	p.input_throttle = 0.0
	p.input_brake = 1.0
	p.drifting = false
	var high_speed := p._update_forward_speed(25.0, 1.0 / 60.0)
	_check("brake.high_speed_reduces_without_reverse", high_speed >= 0.0 and high_speed < 25.0, "speed=%f" % high_speed)
	var low_speed := p._update_forward_speed(0.2, 1.0 / 60.0)
	_check("brake.low_speed_stops_at_zero", is_equal_approx(low_speed, 0.0), "speed=%f" % low_speed)
	var stopped := p._update_forward_speed(0.0, 1.0 / 60.0)
	_check("brake.held_at_zero_never_reverses", is_equal_approx(stopped, 0.0), "speed=%f" % stopped)
	var reverse_residual := p._update_forward_speed(-3.0, 1.0 / 60.0)
	_check("brake.cannot_create_or_preserve_reverse", is_equal_approx(reverse_residual, 0.0), "speed=%f" % reverse_residual)
	p.input_throttle = 1.0
	var both_pressed := p._update_forward_speed(12.0, 1.0 / 60.0)
	_check("brake.overrides_simultaneous_throttle", both_pressed < 12.0 and both_pressed >= 0.0, "speed=%f" % both_pressed)
	p.input_brake = 0.0
	var throttle := p._update_forward_speed(0.0, 1.0 / 60.0)
	_check("brake.release_restores_throttle", throttle > 0.0, "speed=%f" % throttle)
	p.free()

func _test_hud_multitouch() -> void:
	var hud := _main.get_node("HUD")
	var p := _main.get_node("Player") as VehicleController
	hud.simulate_button_touch("加速", 21, true)
	hud.simulate_button_touch("刹车", 22, true)
	hud.simulate_button_touch("战刃", 23, true)
	_check("hud.multitouch_three_buttons_on",
		p._any_source("throttle") and p._any_source("brake") and p._any_source("blade"))
	hud.simulate_button_touch("加速", 21, false)
	_check("hud.multitouch_release_one_isolated",
		not p._any_source("throttle") and p._any_source("brake") and p._any_source("blade"))
	hud.simulate_button_touch("刹车", 22, false)
	hud.simulate_button_touch("战刃", 23, false)
	_check("hud.multitouch_all_released",
		not p._any_source("throttle") and not p._any_source("brake") and not p._any_source("blade"))

func _test_aura_node_reference() -> void:
	var vm := VehicleModelScript.new()
	vm.body_root = Node3D.new()
	var mid := Node3D.new()
	mid.position = Vector3(0.0, 0.3, -0.1)
	var mock_blade := Node3D.new()
	mock_blade.name = "BladeRotor"
	mock_blade.position = Vector3(0.0, 0.55, -0.45)
	vm.body_root.add_child(mid)
	mid.add_child(mock_blade)
	vm.blade = mock_blade
	vm._build_aura()
	var expected := mid.position + mock_blade.position
	_check("model.aura_follows_blade_node",
		vm.aura.position.distance_to(expected) < 0.001,
		"aura=%s expected=%s" % [vm.aura.position, expected])
	_check("model.aura_not_child_of_blade", vm.aura.get_parent() == vm.body_root)
	# 无战刃节点时回退默认值
	vm.blade = null
	_check("model.aura_fallback_without_blade",
		vm.get_blade_local_position().distance_to(VehicleModelScript.DEFAULT_AURA_POS) < 0.001)
	vm.body_root.free()
	vm.free()

func _make_mock_wheel_mesh(wheel_name: String, radius: float, width: float, rotated_z: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = wheel_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = width
	mi.mesh = cyl
	if rotated_z:
		mi.quaternion = Quaternion(0.0, 0.0, -0.7071068, 0.7071068)
	return mi

func _test_wheel_radii_and_roll_rates() -> void:
	var vm := VehicleModelScript.new()
	# 1) 模拟 GLB 导出的旋转 -90°(Z) 前小后大车轮，验证自动测算半径与真实网格一致
	var fl := _make_mock_wheel_mesh("WheelFL", 0.2033, 0.24, true)
	var fr := _make_mock_wheel_mesh("WheelFR", 0.2033, 0.24, true)
	var rl := _make_mock_wheel_mesh("WheelRL", 0.3531, 0.30, true)
	var rr := _make_mock_wheel_mesh("WheelRR", 0.3531, 0.30, true)
	var r_fl: float = vm._measure_wheel_radius(fl, VehicleModelScript.DEFAULT_FRONT_WHEEL_RADIUS)
	var r_rl: float = vm._measure_wheel_radius(rl, VehicleModelScript.DEFAULT_REAR_WHEEL_RADIUS)
	_check("wheel.measure_front_radius_rotated_glb", absf(r_fl - 0.2033) < 0.002, "got=%f" % r_fl)
	_check("wheel.measure_rear_radius_rotated_glb", absf(r_rl - 0.3531) < 0.002, "got=%f" % r_rl)

	# 2) 无网格节点回退到 build_longzhanqi.py 名义半径（前 0.19 / 后 0.33）
	var empty_front := Node3D.new()
	empty_front.name = "WheelFL"
	var empty_rear := Node3D.new()
	empty_rear.name = "WheelRL"
	_check("wheel.fallback_front_radius",
		is_equal_approx(vm._measure_wheel_radius(empty_front, VehicleModelScript.DEFAULT_FRONT_WHEEL_RADIUS), 0.19))
	_check("wheel.fallback_rear_radius",
		is_equal_approx(vm._measure_wheel_radius(empty_rear, VehicleModelScript.DEFAULT_REAR_WHEEL_RADIUS), 0.33))

	# 3) _animate 按各轮半径计算独立滚动角速度：前轮应比后轮快 r_rear / r_front 倍，且绕 X 负向滚向前方
	vm.wheels = [fl, fr, rl, rr]
	vm.wheel_radii = [
		vm._measure_wheel_radius(fl, VehicleModelScript.DEFAULT_FRONT_WHEEL_RADIUS),
		vm._measure_wheel_radius(fr, VehicleModelScript.DEFAULT_FRONT_WHEEL_RADIUS),
		vm._measure_wheel_radius(rl, VehicleModelScript.DEFAULT_REAR_WHEEL_RADIUS),
		vm._measure_wheel_radius(rr, VehicleModelScript.DEFAULT_REAR_WHEEL_RADIUS),
	]
	var vc := VehicleController.new()
	vc._model = vm
	var speed := 10.0
	var dt := 0.1
	vc._animate(dt, speed)
	var expected_front := -speed / 0.2033 * dt
	var expected_rear := -speed / 0.3531 * dt
	_check("wheel.front_rolls_at_own_radius", absf(fl.rotation.x - expected_front) < 0.05,
		"got=%f expected=%f" % [fl.rotation.x, expected_front])
	_check("wheel.rear_rolls_at_own_radius", absf(rl.rotation.x - expected_rear) < 0.05,
		"got=%f expected=%f" % [rl.rotation.x, expected_rear])
	_check("wheel.front_spins_faster_than_rear", absf(fl.rotation.x) > absf(rl.rotation.x) * 1.6,
		"front=%f rear=%f ratio=%f" % [fl.rotation.x, rl.rotation.x, fl.rotation.x / rl.rotation.x])
	_check("wheel.rotation_z_preserved", is_equal_approx(fl.rotation.z, -PI * 0.5),
		"rot_z=%f" % fl.rotation.z)

	for n in [fl, fr, rl, rr, empty_front, empty_rear, vc, vm]:
		n.free()

func _setup_camera_wall_test() -> void:
	var arena := _main.get_node("Arena")
	var rig := _main.get_node("CameraRig")
	var p := _main.get_node("Player") as VehicleController
	_check("camera.bounds_wired_from_arena",
		is_equal_approx(rig.bounds_half_size.x, arena.ARENA_HALF_X - 1.2) and
		is_equal_approx(rig.bounds_half_size.y, arena.ARENA_HALF_Z - 1.2),
		"bounds=%s" % rig.bounds_half_size)
	_check("camera.uses_physics_process", rig.is_physics_processing())
	# 在玩家身后 z=5.0 处放一堵测试高墙，用于验证射线避障
	_obstacle = StaticBody3D.new()
	_obstacle.position = Vector3(0.0, 4.0, 5.0)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12.0, 10.0, 1.0)
	col.shape = box
	_obstacle.add_child(col)
	_main.add_child(_obstacle)
	# 暂时冻结玩家移动以免干扰机位检查
	p.set_physics_process(false)

func _test_camera_bounds_and_raycast() -> void:
	var rig := _main.get_node("CameraRig")
	var p := _main.get_node("Player") as VehicleController
	# 1) 边界约束：把玩家贴到南墙内侧，面朝 -Z，期望相机本应落在 z=40.5（看台内）
	p.global_position = Vector3(0.0, 0.0, 29.0)
	p.rotation.y = 0.0
	rig._smooth_yaw = 0.0
	rig._snap()
	_check("camera.clamped_inside_south_wall",
		rig.global_position.z <= rig.bounds_half_size.y + 0.001,
		"cam_pos=%s max_z=%f" % [rig.global_position, rig.bounds_half_size.y])
	_check("camera.compressed_lifts_height",
		rig.global_position.y > rig.HEIGHT + 1.0,
		"cam_y=%f" % rig.global_position.y)

	# 2) 射线避障：玩家在 (0, 0, 0) 面朝 -Z，墙在 z=5.0（前面 z=4.5）
	p.global_position = Vector3(0.0, 0.0, 0.0)
	p.rotation.y = 0.0
	rig._smooth_yaw = 0.0
	rig._snap()
	_check("camera.raycast_blocks_wall_clip",
		rig.global_position.z < 4.5,
		"cam_pos=%s wall_front_z=4.5" % rig.global_position)
	_check("camera.raycast_above_min_height",
		rig.global_position.y >= rig.MIN_HEIGHT,
		"cam_y=%f" % rig.global_position.y)
