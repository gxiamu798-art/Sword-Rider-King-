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

var wheels: Array[Node3D] = []
var front_pivots: Array[Node3D] = []
var blade: Node3D
var aura: MeshInstance3D
var body_root: Node3D
var model_complete := false  # 四轮/双枢轴/战刃齐全才为 true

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
		else:
			push_error("模型缺少前轮转向枢轴节点: " + pivot_name)
	blade = model.find_child("BladeRotor", true, false) as Node3D
	if blade == null:
		push_error("模型缺少战刃节点 BladeRotor")
	model_complete = wheels.size() == 4 and front_pivots.size() == 2 and blade != null
	if not model_complete:
		push_error("龙战骑模型不完整: 车轮 %d/4 枢轴 %d/2 战刃 %s" % [wheels.size(), front_pivots.size(), "有" if blade else "缺"])
	_build_aura()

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
	# 战刃圆盘中心（与 GLB BladeRotor 一致：Blender (0,0.42,0.80) -> Godot (0,0.80,-0.42)）
	# TorusMesh 默认躺在 XZ 平面，正好水平环绕圆盘战刃
	aura.position = Vector3(0, 0.78, -0.50)
	aura.visible = false
	body_root.add_child(aura)
