extends Node3D
class_name VehicleModel
## 龙战骑模型：优先加载 Blender 导出的 GLB；缺失时生成可驾驶的程序化占位模型。
## GLB 节点约定：WheelFL/WheelFR/WheelRL/WheelRR、WheelFL_Pivot/WheelFR_Pivot、BladeRotor。
## Godot 坐标约定：车头朝 -Z，车轮绕 X 轴滚动，战刃绕 Y 轴水平旋转。

const MODEL_PATH := "res://assets/vehicles/longzhanqi.glb"

var wheels: Array[Node3D] = []
var front_pivots: Array[Node3D] = []
var blade: Node3D
var aura: MeshInstance3D
var body_root: Node3D
var model_complete := false
var using_placeholder := false

func _ready() -> void:
	body_root = Node3D.new()
	body_root.name = "VehicleVisualRoot"
	add_child(body_root)

	var packed := load(MODEL_PATH) as PackedScene if ResourceLoader.exists(MODEL_PATH) else null
	var model: Node3D
	if packed != null:
		model = packed.instantiate() as Node3D
	else:
		push_warning("未找到龙战骑 GLB，启用程序化占位模型: " + MODEL_PATH)
		model = _build_placeholder_model()
		using_placeholder = true

	if model == null:
		push_error("龙战骑模型实例化失败，启用程序化占位模型")
		model = _build_placeholder_model()
		using_placeholder = true

	body_root.add_child(model)
	for wheel_name in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var w := model.find_child(wheel_name, true, false) as Node3D
		if w:
			wheels.append(w)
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
		push_error("龙战骑模型结构不完整: 车轮 %d/4 枢轴 %d/2 战刃 %s" % [wheels.size(), front_pivots.size(), "有" if blade else "缺"])
	_build_aura()

func _build_placeholder_model() -> Node3D:
	# 仅用于保证缺少二进制 GLB 时游戏仍可启动和测试驾驶逻辑。
	# 这是低精度占位外形，不代表正式龙战骑资产。
	var root := Node3D.new()
	root.name = "LongZhanQiPlaceholder"
	_add_box(root, "Chassis", Vector3(0, 0.42, 0.0), Vector3(1.75, 0.48, 4.2), Color(0.12, 0.13, 0.16))
	_add_box(root, "UpperArmor", Vector3(0, 0.82, -0.12), Vector3(1.48, 0.42, 2.85), Color(0.72, 0.035, 0.025))
	_add_box(root, "DragonNose", Vector3(0, 0.83, -1.72), Vector3(0.92, 0.34, 0.72), Color(0.88, 0.58, 0.08))
	_add_box(root, "Cockpit", Vector3(0, 1.08, -0.28), Vector3(0.78, 0.30, 0.88), Color(0.035, 0.055, 0.075))

	for side in [-1.0, 1.0]:
		_add_box(root, "RedClaw", Vector3(side * 0.68, 0.68, -2.02), Vector3(0.28, 0.22, 0.78), Color(0.78, 0.025, 0.02))
		_add_box(root, "TailWing", Vector3(side * 0.68, 1.03, 1.55), Vector3(0.16, 0.48, 0.78), Color(0.88, 0.86, 0.80))

		# 前轮放在独立转向枢轴下，后轮直接挂在模型根节点。
		var front_pivot := Node3D.new()
		front_pivot.name = "WheelFL_Pivot" if side < 0.0 else "WheelFR_Pivot"
		front_pivot.position = Vector3(side * 0.96, 0.32, -1.28)
		root.add_child(front_pivot)
		_add_wheel(front_pivot, "WheelFL" if side < 0.0 else "WheelFR")

		_add_wheel_at(root, "WheelRL" if side < 0.0 else "WheelRR", Vector3(side * 0.96, 0.38, 1.22))

	# 水平圆盘战刃：CylinderMesh 的轴向为 Y，绕 Y 轴旋转。
	var rotor := Node3D.new()
	rotor.name = "BladeRotor"
	rotor.position = Vector3(0, 1.12, 0.48)
	root.add_child(rotor)
	var disc := MeshInstance3D.new()
	disc.name = "BladeDisc"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.78
	cylinder.bottom_radius = 0.78
	cylinder.height = 0.16
	cylinder.radial_segments = 32
	disc.mesh = cylinder
	disc.material_override = _material(Color(0.76, 0.79, 0.84), 0.82)
	rotor.add_child(disc)
	for i in range(4):
		var tooth := MeshInstance3D.new()
		tooth.name = "BladeTooth_%d" % i
		var box_mesh := BoxMesh.new()
		box_mesh.size = Vector3(0.25, 0.18, 0.48)
		tooth.mesh = box_mesh
		tooth.position = Vector3(0, 0, -0.72)
		tooth.rotation.y = TAU * float(i) / 4.0
		tooth.material_override = _material(Color(0.82, 0.84, 0.88), 0.75)
		rotor.add_child(tooth)
	return root

func _add_wheel(parent: Node3D, wheel_name: String) -> void:
	var wheel := MeshInstance3D.new()
	wheel.name = wheel_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.34
	mesh.bottom_radius = 0.34
	mesh.height = 0.22
	mesh.radial_segments = 20
	wheel.mesh = mesh
	wheel.rotation.z = PI * 0.5
	wheel.material_override = _material(Color(0.035, 0.09, 0.30), 0.25)
	parent.add_child(wheel)

func _add_wheel_at(parent: Node3D, wheel_name: String, wheel_position: Vector3) -> void:
	var pivot := Node3D.new()
	pivot.name = wheel_name + "_Mount"
	pivot.position = wheel_position
	parent.add_child(pivot)
	_add_wheel(pivot, wheel_name)

func _add_box(parent: Node3D, node_name: String, box_position: Vector3, box_size: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	part.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = box_size
	part.mesh = mesh
	part.position = box_position
	part.material_override = _material(color, 0.3)
	parent.add_child(part)

func _material(color: Color, metallic: float = 0.2) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.34
	return material

func _build_aura() -> void:
	# 气浪环（攻击时显形，程序生成，不在 GLB 内）
	aura = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.28
	torus.outer_radius = 1.62
	torus.rings = 48
	torus.ring_segments = 10
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.45, 0.12, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = Color(1.0, 0.45, 0.12)
	m.emission_energy_multiplier = 1.6
	torus.material = m
	aura.mesh = torus
	aura.position = Vector3(0, 0.78, -0.50)
	aura.visible = false
	body_root.add_child(aura)
