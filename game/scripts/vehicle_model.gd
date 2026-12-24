extends Node3D
## 龙战骑模型：加载 Blender 导出的 GLB（assets/vehicles/longzhanqi.glb）。
## 节点命名约定（Blender tools/build_longzhanqi.py 生成，车头朝 -Z）：
##   WheelFL/WheelFR/WheelRL/WheelRR  车轮网格，原点在轮心，绕 X 轴滚动
##   WheelFL_Pivot/WheelFR_Pivot      前轮转向枢轴，绕 Y 轴转向
##   BladeRotor                       四片龙牙刃转子，绕 Z 轴旋转
##   Body/DragonHead/Cockpit/SideArmor/RearWing/BladeMechanism  静态分件
## 造型依据与参考缺口见 docs/longzhanqi_reference.md。

const MODEL_PATH := "res://assets/vehicles/longzhanqi.glb"

var wheels: Array[Node3D] = []
var front_pivots: Array[Node3D] = []
var blade: Node3D
var aura: MeshInstance3D
var body_root: Node3D

func _ready() -> void:
	body_root = Node3D.new()
	add_child(body_root)
	var packed := load(MODEL_PATH) as PackedScene
	if packed == null:
		push_error("龙战骑模型加载失败: " + MODEL_PATH)
		return
	var model := packed.instantiate() as Node3D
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
	blade = model.find_child("BladeRotor", true, false) as Node3D
	if blade == null:
		push_error("模型缺少战刃节点 BladeRotor")
	_build_aura()

func _build_aura() -> void:
	# 气浪环（攻击时显形，程序生成，不在 GLB 内）
	aura = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.25
	torus.outer_radius = 1.55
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
	# 战刃中心（与 GLB BladeRotor 位置一致，车头 -Z）
	aura.position = Vector3(0, 0.72, -2.52)
	aura.rotation_degrees = Vector3(90, 0, 0)
	aura.visible = false
	body_root.add_child(aura)
