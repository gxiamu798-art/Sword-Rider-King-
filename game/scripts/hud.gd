extends CanvasLayer
## 手机操作 HUD：左侧虚拟摇杆（多点触控按 index 跟踪），右侧加速/刹车/战刃按钮。

@export var vehicle_path: NodePath
var _vehicle: Node
var _speed_label: Label
var _stick_base: Control
var _stick_knob: Control
var _stick_touch := -1
var _stick_center := Vector2.ZERO
const STICK_RADIUS := 110.0

func _ready() -> void:
	_vehicle = get_node_or_null(vehicle_path)
	_build_title()
	_build_stick()
	_build_buttons()
	_build_speed()

func _label(text: String, size: int, pos: Vector2, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.position = pos
	add_child(l)
	return l

func _build_title() -> void:
	_label("骑刃王 · 训练场", 40, Vector2(36, 24), Color(1.0, 0.75, 0.35))
	_label("龙战骑（灰模）  WASD/空格也可驾驶", 24, Vector2(38, 78), Color(0.9, 0.93, 0.97))

func _build_speed() -> void:
	_speed_label = _label("0 km/h", 44, Vector2.ZERO)
	_speed_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_speed_label.offset_left = -300
	_speed_label.offset_top = 24
	_speed_label.offset_right = -36
	_speed_label.offset_bottom = 84
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _circle(color: Color, radius: float) -> Panel:
	var p := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = int(radius)
	style.corner_radius_top_right = int(radius)
	style.corner_radius_bottom_left = int(radius)
	style.corner_radius_bottom_right = int(radius)
	p.add_theme_stylebox_override("panel", style)
	p.size = Vector2(radius * 2, radius * 2)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _build_stick() -> void:
	_stick_base = _circle(Color(1, 1, 1, 0.14), STICK_RADIUS)
	_stick_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_stick_base.position = Vector2(70, -STICK_RADIUS * 2 - 70)
	add_child(_stick_base)
	_stick_knob = _circle(Color(1, 0.55, 0.15, 0.75), 48.0)
	_stick_knob.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	add_child(_stick_knob)
	_reset_knob()

func _reset_knob() -> void:
	var vp := get_viewport().get_visible_rect().size
	_stick_center = Vector2(70 + STICK_RADIUS, vp.y - 70 - STICK_RADIUS)
	_stick_knob.position = _stick_center - Vector2(48, 48)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _stick_touch == -1 and t.position.x < get_viewport().get_visible_rect().size.x * 0.45:
			_stick_touch = t.index
			_update_stick(t.position)
		elif not t.pressed and t.index == _stick_touch:
			_stick_touch = -1
			_reset_knob()
			if _vehicle:
				_vehicle.set_touch_steer(0.0, false)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _stick_touch:
			_update_stick(d.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _stick_touch == -1 and mb.position.x < get_viewport().get_visible_rect().size.x * 0.45:
				_stick_touch = 999
				_update_stick(mb.position)
			elif not mb.pressed and _stick_touch == 999:
				_stick_touch = -1
				_reset_knob()
				if _vehicle:
					_vehicle.set_touch_steer(0.0, false)
	elif event is InputEventMouseMotion and _stick_touch == 999:
		_update_stick((event as InputEventMouseMotion).position)

func _update_stick(pos: Vector2) -> void:
	var offset := pos - _stick_center
	if offset.length() > STICK_RADIUS:
		offset = offset.normalized() * STICK_RADIUS
	_stick_knob.position = _stick_center + offset - Vector2(48, 48)
	if _vehicle:
		_vehicle.set_touch_steer(offset.x / STICK_RADIUS, true)
		# 摇杆上推也可加速，下拉刹车（与右侧按钮并存）
		if offset.y < -STICK_RADIUS * 0.45:
			_vehicle.set_touch_throttle(true)
		elif offset.y > STICK_RADIUS * 0.45:
			_vehicle.set_touch_brake(true)

func _make_button(text: String, anchor_pos: Vector2, color: Color, method: String) -> void:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 34)
	b.custom_minimum_size = Vector2(150, 150)
	b.size = Vector2(150, 150)
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 75
	style.corner_radius_top_right = 75
	style.corner_radius_bottom_left = 75
	style.corner_radius_bottom_right = 75
	b.add_theme_stylebox_override("normal", style)
	var pressed := style.duplicate() as StyleBoxFlat
	pressed.bg_color = color.lightened(0.35)
	b.add_theme_stylebox_override("pressed", pressed)
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.position = anchor_pos
	add_child(b)
	b.button_down.connect(func() -> void:
		if _vehicle:
			_vehicle.call(method, true))
	b.button_up.connect(func() -> void:
		if _vehicle:
			_vehicle.call(method, false))

func _build_buttons() -> void:
	_make_button("战刃", Vector2(-190, -430), Color(0.85, 0.45, 0.08, 0.85), "set_touch_blade")
	_make_button("刹车", Vector2(-380, -250), Color(0.65, 0.12, 0.10, 0.85), "set_touch_brake")
	_make_button("加速", Vector2(-190, -250), Color(0.10, 0.55, 0.25, 0.85), "set_touch_throttle")

func _process(_delta: float) -> void:
	if _vehicle and _speed_label:
		var kmh := int(round(absf(_vehicle.speed_ms) * 3.6))
		_speed_label.text = "%d km/h%s" % [kmh, "  漂移" if _vehicle.drifting else ""]
