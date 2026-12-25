extends Node3D
## First-pass stadium architecture for the standard combat arena.
## Decorative meshes only: the existing Arena script remains responsible for gameplay floor/fence collision.
## Dimensions are aligned to the current 90 x 60 arena footprint.

const HALF_X := 45.0
const HALF_Z := 30.0

var _materials: Dictionary = {}

func _ready() -> void:
	_build_grandstands()
	_build_roof_frames()
	_build_scoreboards()
	_build_entrances()
	_build_facade_details()
	_build_lighting_towers()
	_build_main_gate()
	_build_center_emblem()
	_build_floor_panels()
	_build_crowd_detail()

func _material(color: Color, roughness: float = 0.78, emission: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(true), roughness, emission]
	if _materials.has(key):
		return _materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	_materials[key] = material
	return material

func _box(parent: Node3D, node_name: String, position: Vector3, size: Vector3, color: Color, emission: float = 0.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _material(color, 0.78, emission)
	instance.mesh = mesh
	instance.position = position
	parent.add_child(instance)
	return instance

func _build_grandstands() -> void:
	var structure := Color(0.075, 0.105, 0.16)
	var riser := Color(0.16, 0.20, 0.28)
	var seat_colors := [
		Color(0.72, 0.18, 0.12),
		Color(0.10, 0.34, 0.62),
		Color(0.82, 0.62, 0.16),
		Color(0.18, 0.48, 0.34)
	]
	for side in [-1.0, 1.0]:
		var side_name := "North" if side < 0.0 else "South"
		for row in range(5):
			var z := side * (HALF_Z + 7.0 + float(row) * 2.15)
			var y := 2.9 + float(row) * 1.12
			_box(self, side_name + "StandBase" + str(row), Vector3(0, y - 0.42, z),
				Vector3(104.0, 0.85, 2.0), structure)
			_box(self, side_name + "StandRiser" + str(row), Vector3(0, y, z + side * 0.55),
				Vector3(104.0, 0.18, 0.24), riser)
			for segment in range(13):
				var x := -48.0 + float(segment) * 8.0
				var seat_color: Color = seat_colors[(segment + row * 2) % seat_colors.size()]
				_box(self, side_name + "Seat" + str(row) + "_" + str(segment),
					Vector3(x, y + 0.18, z), Vector3(6.8, 0.38, 1.15), seat_color)
		# A continuous upper fascia gives the seating a readable stadium silhouette.
		_box(self, side_name + "StandFascia", Vector3(0, 9.1, side * 48.2),
			Vector3(108.0, 1.0, 1.0), structure)
		_box(self, side_name + "StandAccent", Vector3(0, 9.68, side * 48.2),
			Vector3(108.0, 0.16, 1.08), Color(0.95, 0.48, 0.12), 0.45)

func _build_roof_frames() -> void:
	var dark_metal := Color(0.09, 0.13, 0.19)
	var light_metal := Color(0.28, 0.34, 0.42)
	var accent := Color(0.92, 0.48, 0.12)
	for side in [-1.0, 1.0]:
		var side_name := "North" if side < 0.0 else "South"
		for i in range(6):
			var x := -45.0 + float(i) * 18.0
			_box(self, side_name + "Pillar" + str(i), Vector3(x, 7.4, side * 50.0),
				Vector3(1.5, 14.8, 1.5), dark_metal)
			_box(self, side_name + "PillarCap" + str(i), Vector3(x, 14.9, side * 50.0),
				Vector3(2.3, 0.55, 2.3), accent, 0.2)
		_box(self, side_name + "RoofBeam", Vector3(0, 15.0, side * 50.0),
			Vector3(110.0, 1.3, 2.2), light_metal)
		_box(self, side_name + "RoofTrim", Vector3(0, 15.75, side * 50.0),
			Vector3(110.0, 0.22, 2.35), accent, 0.35)
	# Cross braces add depth without covering the arena or blocking the camera.
	for x in [-36.0, -18.0, 0.0, 18.0, 36.0]:
		_box(self, "RoofCrossBrace" + str(int(x)), Vector3(x, 14.4, 0),
			Vector3(0.75, 0.75, 92.0), dark_metal)

func _build_scoreboards() -> void:
	var frame := Color(0.055, 0.075, 0.11)
	var screen := Color(0.035, 0.16, 0.23)
	var glow := Color(0.16, 0.82, 0.95)
	for end in [-1.0, 1.0]:
		var label := "West" if end < 0.0 else "East"
		var panel := _box(self, label + "ScoreboardFrame", Vector3(end * 48.0, 12.0, 0),
			Vector3(1.8, 7.0, 18.0), frame)
		panel.rotation_degrees.y = 90.0
		var display := _box(self, label + "ScoreboardDisplay", Vector3(end * 46.95, 12.0, 0),
			Vector3(0.28, 5.2, 14.0), screen, 0.12)
		display.rotation_degrees.y = 90.0
		for z in [-5.0, 0.0, 5.0]:
			var light_bar := _box(self, label + "ScoreLight" + str(int(z)),
				Vector3(end * 46.72, 12.0, z), Vector3(0.12, 0.28, 2.2), glow, 1.0)
		light_bar.rotation_degrees.y = 90.0

func _build_entrances() -> void:
	var frame := Color(0.11, 0.16, 0.23)
	var trim := Color(0.94, 0.48, 0.12)
	for end in [-1.0, 1.0]:
		var label := "West" if end < 0.0 else "East"
		var z := end * 55.0
		_box(self, label + "GateLeft", Vector3(-8.0, 4.2, z), Vector3(1.6, 8.4, 2.0), frame)
		_box(self, label + "GateRight", Vector3(8.0, 4.2, z), Vector3(1.6, 8.4, 2.0), frame)
		_box(self, label + "GateHeader", Vector3(0, 8.4, z), Vector3(17.6, 1.6, 2.0), frame)
		_box(self, label + "GateAccent", Vector3(0, 9.28, z - end * 0.08),
			Vector3(14.0, 0.18, 2.15), trim, 0.45)
		_box(self, label + "TunnelFloor", Vector3(0, 0.05, z),
			Vector3(14.0, 0.1, 12.0), Color(0.12, 0.16, 0.21))

func _build_facade_details() -> void:
	var dark := Color(0.07, 0.10, 0.15)
	var banner_colors := [Color(0.72, 0.16, 0.12), Color(0.10, 0.32, 0.62), Color(0.82, 0.58, 0.12)]
	for side in [-1.0, 1.0]:
		for i in range(5):
			var x := -36.0 + float(i) * 18.0
			var color: Color = banner_colors[i % banner_colors.size()]
			_box(self, "BannerPanel" + str(int(side)) + "_" + str(i),
				Vector3(x, 11.0, side * 47.1), Vector3(7.0, 2.2, 0.28), color, 0.08)
			_box(self, "BannerFrame" + str(int(side)) + "_" + str(i),
				Vector3(x, 12.25, side * 47.1), Vector3(7.4, 0.16, 0.4), dark)
	# Lower outer retaining wall visually connects the separate stand modules.
	for side in [-1.0, 1.0]:
		_box(self, "OuterRetainingWall" + str(int(side)),
			Vector3(0, 1.2, side * 43.8), Vector3(108.0, 2.4, 1.2), dark)

func _build_lighting_towers() -> void:
	var tower := Color(0.12, 0.16, 0.22)
	var lamp := Color(0.92, 0.96, 1.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x := sx * 54.0
			var z := sz * 39.0
			var id := str(int(sx)) + "_" + str(int(sz))
			_box(self, "FloodlightTower" + id, Vector3(x, 8.0, z),
				Vector3(1.1, 16.0, 1.1), tower)
			_box(self, "FloodlightHead" + id, Vector3(x, 16.4, z),
				Vector3(4.0, 0.8, 2.2), lamp, 0.65)

func _build_main_gate() -> void:
	# Main presentation wall faces the arena from the north end.
	var dark := Color(0.035, 0.055, 0.09)
	var steel := Color(0.22, 0.29, 0.39)
	var gold := Color(0.96, 0.66, 0.16)
	var blue := Color(0.08, 0.42, 0.86)
	_box(self, "MainGateBackdrop", Vector3(0, 11.5, -49.0), Vector3(34.0, 17.0, 2.2), dark)
	_box(self, "MainGateInnerWall", Vector3(0, 7.0, -47.65), Vector3(22.0, 8.5, 0.8), steel)
	_box(self, "MainGateOpening", Vector3(0, 3.2, -46.95), Vector3(13.0, 6.4, 0.35), dark)
	_box(self, "MainGateLeftTrim", Vector3(-7.0, 6.5, -46.5), Vector3(0.65, 10.0, 0.8), blue, 0.8)
	_box(self, "MainGateRightTrim", Vector3(7.0, 6.5, -46.5), Vector3(0.65, 10.0, 0.8), blue, 0.8)
	_box(self, "MainGateHeader", Vector3(0, 11.8, -46.4), Vector3(16.0, 0.75, 0.9), gold, 0.45)
	# Large angular crest silhouette above the entrance.
	var left_horn := _box(self, "CrestLeftHorn", Vector3(-5.0, 19.0, -47.0), Vector3(2.2, 11.0, 1.5), gold, 0.18)
	left_horn.rotation_degrees.z = -24.0
	var right_horn := _box(self, "CrestRightHorn", Vector3(5.0, 19.0, -47.0), Vector3(2.2, 11.0, 1.5), gold, 0.18)
	right_horn.rotation_degrees.z = 24.0
	_box(self, "CrestCenter", Vector3(0, 16.5, -47.1), Vector3(5.8, 5.8, 1.7), steel)
	_box(self, "CrestCore", Vector3(0, 16.7, -46.15), Vector3(2.5, 3.4, 0.25), gold, 0.25)

func _build_center_emblem() -> void:
	# A simple custom angular insignia, made from low-poly bars for mobile rendering.
	var gold := Color(0.98, 0.68, 0.18)
	var dark := Color(0.12, 0.17, 0.25)
	var outer := _box(self, "CenterEmblemOuter", Vector3(0, 0.075, 0), Vector3(15.0, 0.12, 8.0), gold)
	var inner := _box(self, "CenterEmblemInner", Vector3(0, 0.15, 0), Vector3(12.8, 0.10, 6.0), dark)
	var left := _box(self, "CenterEmblemLeftWing", Vector3(-3.0, 0.22, 0), Vector3(6.2, 0.12, 1.0), gold)
	left.rotation_degrees.y = -28.0
	var right := _box(self, "CenterEmblemRightWing", Vector3(3.0, 0.22, 0), Vector3(6.2, 0.12, 1.0), gold)
	right.rotation_degrees.y = 28.0
	var center := _box(self, "CenterEmblemCore", Vector3(0, 0.25, 0), Vector3(2.0, 0.14, 4.6), gold)
	center.rotation_degrees.y = 0.0

func _build_floor_panels() -> void:
	var panel_a := Color(0.22, 0.28, 0.36)
	var panel_b := Color(0.16, 0.21, 0.29)
	var seam := Color(0.055, 0.075, 0.10)
	var yellow := Color(0.98, 0.67, 0.16)
	# Modular plates are kept shallow so they do not interfere with vehicle collision.
	for row in range(7):
		var z := -24.0 + float(row) * 8.0
		for col in range(9):
			var x := -40.0 + float(col) * 10.0
			var color: Color = panel_a if (row + col) % 2 == 0 else panel_b
			_box(self, "FloorPlate_" + str(row) + "_" + str(col),
				Vector3(x, 0.026, z), Vector3(9.7, 0.045, 7.7), color)
	# Perimeter warning bands.
	_box(self, "FloorWarningNorth", Vector3(0, 0.055, -27.0), Vector3(82.0, 0.035, 0.42), yellow, 0.12)
	_box(self, "FloorWarningSouth", Vector3(0, 0.055, 27.0), Vector3(82.0, 0.035, 0.42), yellow, 0.12)
	_box(self, "FloorSeamWest", Vector3(-42.0, 0.056, 0), Vector3(0.35, 0.035, 52.0), seam)
	_box(self, "FloorSeamEast", Vector3(42.0, 0.056, 0), Vector3(0.35, 0.035, 52.0), seam)

func _build_crowd_detail() -> void:
	# Repeated low-cost colored crowd blocks suggest a full audience without individual characters.
	var crowd_colors := [
		Color(0.86, 0.76, 0.56),
		Color(0.22, 0.48, 0.78),
		Color(0.78, 0.24, 0.18),
		Color(0.92, 0.82, 0.30),
		Color(0.25, 0.66, 0.43)
	]
	for side in [-1.0, 1.0]:
		for row in range(4):
			for i in range(35):
				var x := -50.0 + float(i) * 2.9
				var z := side * (38.0 + float(row) * 2.15)
				var y := 3.7 + float(row) * 1.05
				var color: Color = crowd_colors[(i * 3 + row * 2) % crowd_colors.size()]
				_box(self, "Crowd_" + str(int(side)) + "_" + str(row) + "_" + str(i),
					Vector3(x, y, z), Vector3(0.42, 0.62, 0.34), color)
