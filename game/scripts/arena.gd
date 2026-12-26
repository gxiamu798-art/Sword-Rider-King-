extends Node3D
## 封闭式骑刃王竞技场：地面、围栏、天空、灯光。程序化构建，便于迭代尺寸。

const ARENA_HALF_X := 45.0
const ARENA_HALF_Z := 30.0
const FENCE_HEIGHT := 2.2

var _mat_cache := {}  # key -> StandardMaterial3D，同参材质复用

func _ready() -> void:
	_build_environment()
	_build_ground()
	_build_fence()
	_build_decor()

func _mat(color: Color, roughness: float = 0.85, emission: float = 0.0) -> StandardMaterial3D:
	var key := "%.4f,%.4f,%.4f,%.4f|%.4f|%.4f" % [color.r, color.g, color.b, color.a, roughness, emission]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mat_cache[key] = m
	return m

func _box(parent: Node, pos: Vector3, size: Vector3, color: Color, emission: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color, 0.85, emission)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

func _static_box(pos: Vector3, size: Vector3, color: Color, emission: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	_box(body, Vector3.ZERO, size, color, emission)

func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.12, 0.32, 0.62)
	sky_mat.sky_horizon_color = Color(0.75, 0.85, 0.95)
	sky_mat.ground_bottom_color = Color(0.08, 0.10, 0.12)
	sky_mat.ground_horizon_color = Color(0.55, 0.62, 0.68)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.62)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = env
	add_child(env_node)

func _build_ground() -> void:
	# 外层地面碰撞（顶面严格在 y=0.0，保证车辆接地高度不变）
	var ground_body := StaticBody3D.new()
	ground_body.name = "GroundBody"
	ground_body.position = Vector3(0, -0.25, 0)
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(ARENA_HALF_X * 2 + 30, 0.5, ARENA_HALF_Z * 2 + 30)
	ground_shape.shape = ground_box
	ground_body.add_child(ground_shape)
	add_child(ground_body)
	# 外层视觉顶面压低到 y=-0.04，与场内地面板顶面 y=0.0 拉开间距，消除 z-fighting
	var outer_vis := _box(ground_body, Vector3(0, -0.04, 0), Vector3(ARENA_HALF_X * 2 + 30, 0.5, ARENA_HALF_Z * 2 + 30), Color(0.16, 0.20, 0.24))
	outer_vis.name = "OuterGroundVisual"
	# 场内地面板：顶面在 y=0.0，底面在 y=-0.04，与碰撞面一致且不与外层地面共面
	var inner_vis := _box(self, Vector3(0, -0.02, 0), Vector3(ARENA_HALF_X * 2, 0.04, ARENA_HALF_Z * 2), Color(0.15, 0.19, 0.23))
	inner_vis.name = "ArenaFloorVisual"
	# 中圈与中线标记（底面抬高至 y=0.004，避免移动端深度缓冲精度下与地面闪面）
	var ring := MeshInstance3D.new()
	ring.name = "CenterRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 7.6
	torus.outer_radius = 8.0
	torus.rings = 64
	torus.ring_segments = 8
	torus.material = _mat(Color(1.0, 0.55, 0.15), 0.6, 0.25)
	ring.mesh = torus
	ring.position = Vector3(0, 0.028, 0)
	ring.scale = Vector3(1, 0.12, 1)
	add_child(ring)
	var center_line := _box(self, Vector3(0, 0.010, 0), Vector3(0.35, 0.012, ARENA_HALF_Z * 2 - 2), Color(0.9, 0.92, 0.95))
	center_line.name = "CenterLine"
	for sx in [-1.0, 1.0]:
		var side_line := _box(self, Vector3(sx * (ARENA_HALF_X - 4.0), 0.010, 0), Vector3(0.35, 0.012, ARENA_HALF_Z * 2 - 2), Color(1.0, 0.55, 0.15), 0.4)
		side_line.name = "SideLineL" if sx < 0.0 else "SideLineR"

func _build_fence() -> void:
	var wall := Color(0.35, 0.42, 0.52)
	var trim := Color(1.0, 0.45, 0.10)
	# 四面围栏（带碰撞）：东西墙收进南北墙内侧，避免四角共面重叠闪面
	_static_box(Vector3(0, FENCE_HEIGHT / 2, -ARENA_HALF_Z), Vector3(ARENA_HALF_X * 2 + 1.0, FENCE_HEIGHT, 1.0), wall)
	_static_box(Vector3(0, FENCE_HEIGHT / 2, ARENA_HALF_Z), Vector3(ARENA_HALF_X * 2 + 1.0, FENCE_HEIGHT, 1.0), wall)
	_static_box(Vector3(-ARENA_HALF_X, FENCE_HEIGHT / 2, 0), Vector3(1.0, FENCE_HEIGHT, ARENA_HALF_Z * 2 - 1.0), wall)
	_static_box(Vector3(ARENA_HALF_X, FENCE_HEIGHT / 2, 0), Vector3(1.0, FENCE_HEIGHT, ARENA_HALF_Z * 2 - 1.0), wall)
	# 发光压顶条（同样在四角避开重叠）
	_box(self, Vector3(0, FENCE_HEIGHT + 0.12, -ARENA_HALF_Z), Vector3(ARENA_HALF_X * 2 + 1.1, 0.24, 1.1), trim, 0.45)
	_box(self, Vector3(0, FENCE_HEIGHT + 0.12, ARENA_HALF_Z), Vector3(ARENA_HALF_X * 2 + 1.1, 0.24, 1.1), trim, 0.45)
	_box(self, Vector3(-ARENA_HALF_X, FENCE_HEIGHT + 0.12, 0), Vector3(1.1, 0.24, ARENA_HALF_Z * 2 - 1.1), trim, 0.45)
	_box(self, Vector3(ARENA_HALF_X, FENCE_HEIGHT + 0.12, 0), Vector3(1.1, 0.24, ARENA_HALF_Z * 2 - 1.1), trim, 0.45)
	# 立柱
	for i in range(-4, 5):
		var x := float(i) * 11.0
		_box(self, Vector3(x, 1.6, -ARENA_HALF_Z - 0.4), Vector3(0.7, 3.2, 0.7), Color(0.20, 0.24, 0.30))
		_box(self, Vector3(x, 1.6, ARENA_HALF_Z + 0.4), Vector3(0.7, 3.2, 0.7), Color(0.20, 0.24, 0.30))

func _build_decor() -> void:
	# 场外看台剪影（占位）
	for side in [-1.0, 1.0]:
		for row in range(3):
			_box(self, Vector3(0, 2.0 + row * 1.6, side * (ARENA_HALF_Z + 7.0 + row * 2.4)),
				Vector3(ARENA_HALF_X * 2 + 16, 1.5, 2.2), Color(0.13 + row * 0.04, 0.17 + row * 0.04, 0.24 + row * 0.05))
	# 四角灯塔
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * (ARENA_HALF_X + 4.0), 0, sz * (ARENA_HALF_Z + 4.0))
			_box(self, p + Vector3(0, 6, 0), Vector3(0.6, 12, 0.6), Color(0.25, 0.28, 0.33))
			_box(self, p + Vector3(0, 12.4, 0), Vector3(3.2, 1.4, 0.5), Color(1.0, 0.95, 0.80), 2.0)
