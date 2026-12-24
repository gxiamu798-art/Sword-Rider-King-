extends Node3D
## 龙战骑占位灰模：几何体组合。车头朝 -Z。主色红、战刃金（docs/vehicles.md 画面推断，待截图核对）。
## 战刃 4 片（原作事实：龙牙刃 4 片）。

var wheels: Array[Node3D] = []
var front_pivots: Array[Node3D] = []
var blade: Node3D
var aura: MeshInstance3D
var body_root: Node3D

func _ready() -> void:
	body_root = Node3D.new()
	add_child(body_root)
	_build_body()
	_build_wheels()
	_build_blade()

func _mat(color: Color, metallic: float = 0.1, roughness: float = 0.55, emission: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var c := color
	c.a = alpha
	m.albedo_color = c
	m.metallic = metallic
	m.roughness = roughness
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m

func _box(parent: Node, pos: Vector3, size: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color, 0.25, 0.45)
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _build_body() -> void:
	var red := Color(0.78, 0.10, 0.08)
	var dark_red := Color(0.45, 0.05, 0.05)
	var black := Color(0.08, 0.08, 0.10)
	var gold := Color(0.95, 0.72, 0.20)
	# 底盘与主车身（前 -Z）
	_box(body_root, Vector3(0, 0.42, 0.1), Vector3(1.9, 0.35, 3.9), black)
	_box(body_root, Vector3(0, 0.78, 0.35), Vector3(1.75, 0.55, 2.9), red)
	# 车头楔形（龙形车头占位）：前低后高斜面 + 双角
	_box(body_root, Vector3(0, 0.66, -1.55), Vector3(1.55, 0.42, 1.15), red, Vector3(-14, 0, 0))
	_box(body_root, Vector3(-0.62, 1.02, -1.72), Vector3(0.18, 0.55, 0.7), gold, Vector3(-28, 0, 12))
	_box(body_root, Vector3(0.62, 1.02, -1.72), Vector3(0.18, 0.55, 0.7), gold, Vector3(-28, 0, -12))
	# 眼睛灯带（明确车头方向）
	_box(body_root, Vector3(-0.45, 0.78, -2.08), Vector3(0.42, 0.13, 0.08), Color(1.0, 0.85, 0.3))
	_box(body_root, Vector3(0.45, 0.78, -2.08), Vector3(0.42, 0.13, 0.08), Color(1.0, 0.85, 0.3))
	# 驾驶舱盖
	_box(body_root, Vector3(0, 1.18, 0.25), Vector3(1.05, 0.42, 1.45), Color(0.10, 0.16, 0.24), Vector3(-6, 0, 0))
	_box(body_root, Vector3(0, 1.42, 0.55), Vector3(0.5, 0.18, 0.9), dark_red)
	# 侧装甲与金色条纹
	for sx in [-1.0, 1.0]:
		_box(body_root, Vector3(sx * 0.98, 0.68, 0.2), Vector3(0.22, 0.5, 2.5), dark_red)
		_box(body_root, Vector3(sx * 1.02, 0.92, -0.3), Vector3(0.1, 0.16, 1.7), gold)
	# 尾翼
	_box(body_root, Vector3(-0.7, 1.05, 1.78), Vector3(0.14, 0.55, 0.4), black)
	_box(body_root, Vector3(0.7, 1.05, 1.78), Vector3(0.14, 0.55, 0.4), black)
	_box(body_root, Vector3(0, 1.36, 1.86), Vector3(2.05, 0.12, 0.62), red, Vector3(10, 0, 0))
	# 尾灯
	_box(body_root, Vector3(0, 0.82, 1.98), Vector3(1.3, 0.16, 0.08), Color(1.0, 0.15, 0.1))

func _make_wheel() -> Node3D:
	var pivot := Node3D.new()
	var spin := Node3D.new()
	pivot.add_child(spin)
	var tire := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.42
	cyl.height = 0.34
	cyl.radial_segments = 24
	cyl.material = _mat(Color(0.05, 0.05, 0.06), 0.0, 0.9)
	tire.mesh = cyl
	tire.rotation_degrees = Vector3(0, 0, 90)
	spin.add_child(tire)
	var hub := MeshInstance3D.new()
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.2
	hub_mesh.bottom_radius = 0.2
	hub_mesh.height = 0.38
	hub_mesh.radial_segments = 12
	hub_mesh.material = _mat(Color(0.95, 0.72, 0.20), 0.7, 0.3)
	hub.mesh = hub_mesh
	hub.rotation_degrees = Vector3(0, 0, 90)
	spin.add_child(hub)
	# 辐条标记，便于看出转动
	_box(spin, Vector3(0, 0, 0), Vector3(0.4, 0.72, 0.12), Color(0.85, 0.85, 0.88))
	wheels.append(spin)
	return pivot

func _build_wheels() -> void:
	var positions := [
		Vector3(-1.02, 0.42, -1.28), Vector3(1.02, 0.42, -1.28),
		Vector3(-1.02, 0.42, 1.32), Vector3(1.02, 0.42, 1.32),
	]
	for i in positions.size():
		var pivot := _make_wheel()
		pivot.position = positions[i]
		body_root.add_child(pivot)
		if i < 2:
			front_pivots.append(pivot)

func _build_blade() -> void:
	# 前置战刃：4 片金色刃绕车头前方 Z 轴旋转
	blade = Node3D.new()
	blade.position = Vector3(0, 0.72, -2.45)
	body_root.add_child(blade)
	var gold := Color(0.98, 0.76, 0.22)
	for i in range(4):
		var holder := Node3D.new()
		holder.rotation_degrees = Vector3(0, 0, i * 90.0)
		blade.add_child(holder)
		var b := _box(holder, Vector3(0, 0.78, 0), Vector3(0.30, 1.15, 0.10), gold, Vector3(0, 0, 18))
		b.mesh.material = _mat(gold, 0.85, 0.25, 0.35)
	var hub := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.30
	cyl.bottom_radius = 0.30
	cyl.height = 0.30
	cyl.radial_segments = 20
	cyl.material = _mat(Color(0.55, 0.08, 0.06), 0.6, 0.35)
	hub.mesh = cyl
	hub.rotation_degrees = Vector3(90, 0, 0)
	blade.add_child(hub)
	# 气浪环（攻击时显形）
	aura = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.25
	torus.outer_radius = 1.55
	torus.rings = 48
	torus.ring_segments = 10
	torus.material = _mat(Color(1.0, 0.45, 0.12), 0.0, 1.0, 1.6, 0.35)
	aura.mesh = torus
	aura.position = blade.position
	aura.rotation_degrees = Vector3(90, 0, 0)  # TorusMesh 默认环在 XZ 平面，转到 XY 平面正对车头
	aura.visible = false
	body_root.add_child(aura)
