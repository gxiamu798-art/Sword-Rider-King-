extends Node3D
class_name VehicleModel
## 龙战骑模型：加载 Blender 导出的 GLB（assets/vehicles/longzhanqi.glb）。
## 节点命名约定（Blender tools/build_longzhanqi.py 生成，车头朝 -Z）：
##   WheelFL/WheelFR/WheelRL/WheelRR  车轮网格，原点在轮心，绕 X 轴滚动
##   WheelFL_Pivot/WheelFR_Pivot      前轮转向枢轴，绕 Y 轴转向
##   BladeRotor                       银色横向大圆盘战刃，绕 Y 轴水平旋转
##   Chassis/UpperArmor               下层底盘/上层红金装甲静态分件
## 造型按用户提供的动画与多角度参考图重做，见 docs/longzhanqi_reference.md。

const MODEL_PATH := "res://assets/vehicles/longzhanqi.glb"
const DEFAULT_AURA_POS := Vector3(0.0, 0.78, -0.50)  # 回退值：build_longzhanqi.py (0,0.50,0.78) -> Godot (0,0.78,-0.50)
# 车轮名义半径回退值（与 build_longzhanqi.py 一致：前轮 0.19、后轮 0.33；含胎齿外径约 0.2033 / 0.3531）
const DEFAULT_FRONT_WHEEL_RADIUS := 0.19
const DEFAULT_REAR_WHEEL_RADIUS := 0.33
const MIN_WHEEL_RADIUS := 0.05

var wheels: Array[Node3D] = []
var wheel_radii: Array[float] = []
var front_pivots: Array[Node3D] = []
var blade: Node3D
var aura: MeshInstance3D
var body_root: Node3D
var model_complete := false  # 四轮/双枢轴/战刃齐全才为 true
var using_placeholder := false

func _ready() -> void:
	body_root = Node3D.new()
	add_child(body_root)
	var packed := load(MODEL_PATH) as PackedScene
	if packed == null:
		push_error("龙战骑模型加载失败: " + MODEL_PATH + "（请先运行 tools/build_longzhanqi.py 生成 GLB）")
		_build_placeholder()
		_build_aura()
		return
	var model := packed.instantiate() as Node3D
	body_root.add_child(model)
	for wheel_name in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var w := model.find_child(wheel_name, true, false) as Node3D
		if w:
			wheels.append(w)
			var is_front: bool = wheel_name.begins_with("WheelF")
			var fallback := DEFAULT_FRONT_WHEEL_RADIUS if is_front else DEFAULT_REAR_WHEEL_RADIUS
			wheel_radii.append(_measure_wheel_radius(w, fallback))
		else:
			push_error("模型缺少车轮节点: " + wheel_name)
	for pivot_name in ["WheelFL_Pivot", "WheelFR_Pivot"]:
		var p := model.find_child(pivot_name, true, false) as Node3D
		if p:
			front_pivots.append(p)
		else:
			push_error("模型缺少前轮转向枢轴节点: " + pivot_name)
	blade = model.find_child("BladeRotor", true, false) as Node3D
	if blade == null:
		push_error("模型缺少战刃节点 BladeRotor")
	model_complete = wheels.size() == 4 and front_pivots.size() == 2 and blade != null
	if not model_complete:
		push_error("龙战骑模型不完整: 车轮 %d/4 枢轴 %d/2 战刃 %s" % [wheels.size(), front_pivots.size(), "有" if blade else "缺"])
	_build_aura()

## GLB 缺失时的占位车体（红金配色，车头朝 -Z，轮底贴地），避免只剩隐形碰撞盒。
func _build_placeholder() -> void:
	using_placeholder = true
	var chassis := _placeholder_box(Vector3(2.4, 0.8, 4.6), Vector3(0, 0.55, 0), Color(0.45, 0.05, 0.05))
	_placeholder_box(Vector3(1.8, 0.5, 2.8), Vector3(0, 1.15, 0.2), Color(0.72, 0.02, 0.02))
	chassis.name = "PlaceholderChassis"
	# 占位圆盘战刃，保证 BladeRotor 逻辑与视觉反馈可用
	var rotor := MeshInstance3D.new()
	rotor.name = "BladeRotor"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.24
	cyl.bottom_radius = 1.24
	cyl.height = 0.18
	rotor.mesh = cyl
	var silver := StandardMaterial3D.new()
	silver.albedo_color = Color(0.78, 0.8, 0.84)
	silver.metallic = 0.85
	rotor.material_override = silver
	rotor.position = Vector3(0, 0.78, -0.50)
	body_root.add_child(rotor)
	blade = rotor
	# 占位四轮（轮心高度=半径，轮底贴地），保留转向枢轴层级
	var wheel_defs := [
		["WheelFL", Vector3(-1.0, 0.19, -1.30), 0.19, true],
		["WheelFR", Vector3(1.0, 0.19, -1.30), 0.19, true],
		["WheelRL", Vector3(-1.0, 0.33, 1.22), 0.33, false],
		["WheelRR", Vector3(1.0, 0.33, 1.22), 0.33, false],
	]
	for wheel_def in wheel_defs:
		var pos: Vector3 = wheel_def[1]
		var r: float = wheel_def[2]
		var parent_node: Node3D = body_root
		if wheel_def[3]:
			var pivot := Node3D.new()
			pivot.name = String(wheel_def[0]) + "_Pivot"
			pivot.position = pos
			body_root.add_child(pivot)
			parent_node = pivot
			front_pivots.append(pivot)
		var mi := MeshInstance3D.new()
		mi.name = wheel_def[0]
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.2
		mi.mesh = cm
		# 圆柱默认沿 Y，转成沿 X 的车轮轴
		mi.rotation_degrees.z = 90.0
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.04, 0.10, 0.32)
		mi.material_override = wm
		if parent_node == body_root:
			mi.position = pos
		else:
			mi.position = Vector3.ZERO
		parent_node.add_child(mi)
		wheels.append(mi)
		wheel_radii.append(r)
	model_complete = true

func _placeholder_box(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	mi.material_override = m
	mi.position = pos
	body_root.add_child(mi)
	return mi
func get_wheel_radius(index: int) -> float:
	if index >= 0 and index < wheel_radii.size():
		return maxf(wheel_radii[index], MIN_WHEEL_RADIUS)
	if index >= 0 and index < wheels.size():
		var is_front := String(wheels[index].name).begins_with("WheelF")
		return DEFAULT_FRONT_WHEEL_RADIUS if is_front else DEFAULT_REAR_WHEEL_RADIUS
	return DEFAULT_REAR_WHEEL_RADIUS

func _measure_wheel_radius(wheel: Node3D, fallback: float) -> float:
	if wheel == null:
		return maxf(fallback, MIN_WHEEL_RADIUS)
	var bounds := [INF, -INF, INF, -INF]  # min_y, max_y, min_z, max_z（轮轴父空间）
	var base_xf := Transform3D(wheel.transform.basis, Vector3.ZERO)
	_collect_wheel_yz_bounds(wheel, base_xf, bounds)
	if bounds[0] == INF:
		return maxf(fallback, MIN_WHEEL_RADIUS)
	var r := maxf(bounds[1] - bounds[0], bounds[3] - bounds[2]) * 0.5
	return r if r >= MIN_WHEEL_RADIUS else maxf(fallback, MIN_WHEEL_RADIUS)

func _collect_wheel_yz_bounds(node: Node, rel_xf: Transform3D, bounds: Array) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var aabb := mi.mesh.get_aabb()
			for i in range(8):
				var p := rel_xf * aabb.get_endpoint(i)
				bounds[0] = minf(bounds[0], p.y)
				bounds[1] = maxf(bounds[1], p.y)
				bounds[2] = minf(bounds[2], p.z)
				bounds[3] = maxf(bounds[3], p.z)
	for child in node.get_children():
		if child is Node3D:
			_collect_wheel_yz_bounds(child, rel_xf * (child as Node3D).transform, bounds)

func get_blade_local_position() -> Vector3:
	if blade == null or body_root == null:
		return DEFAULT_AURA_POS
	var xf := Transform3D.IDENTITY
	var cur: Node = blade
	while cur != null and cur != body_root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	if cur != body_root:
		return DEFAULT_AURA_POS
	return xf.origin

func _build_aura() -> void:
	# 气浪环（攻击时显形，程序生成，不在 GLB 内）
	aura = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.28
	torus.outer_radius = 1.62
	torus.rings = 48
	torus.ring_segments = 10
	var m := StandardMaterial3D.new()
	var c := Color(1.0, 0.45, 0.12, 0.35)
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = Color(1.0, 0.45, 0.12)
	m.emission_energy_multiplier = 1.6
	torus.material = m
	aura.mesh = torus
	# 优先引用 BladeRotor 节点在 body_root 下的本地坐标（GLB 中心约 (0, 0.78, -0.50)），避免随战刃重复自转
	# TorusMesh 默认躺在 XZ 平面，正好水平环绕圆盘战刃
	aura.position = get_blade_local_position()
	aura.visible = false
	body_root.add_child(aura)
