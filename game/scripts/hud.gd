extends CanvasLayer
## 手机操作 HUD：左侧虚拟摇杆（多点触控按 index 跟踪），右侧加速/刹车/倒车/战刃按钮。
## 坐标规范：所有控件用锚点 + offset 定位（offset 相对锚点），禁止把视口绝对坐标
## 写进带锚点的控件 position（旧版摇杆旋钮因此飞出屏幕）。摇杆中心在视口坐标
## 中单独维护，窗口尺寸变化时重算。

@export var vehicle_path: NodePath
var _vehicle: VehicleController
var _speed_label: Label
var _stick_base: Panel
var _stick_knob: Panel
var _stick_touch := -1
var _stick_center := Vector2.ZERO  # 视口坐标
var _buttons := {}
var _button_methods := {}
var _button_touches := {}  # 触控 index -> 按钮名称
var _button_icons := {}  # 按钮名称 -> TextureRect（贴图）
var _player_stats: VehicleCombatant
var _opponent_stats: VehicleCombatant
var _bars := {}  # "player"/"opponent" -> {hull_fill, hull_ghost, energy_fill, ghost_value}
var _warning_label: Label
var _result_panel: Panel
var _result_title: Label
var _result_reason: Label
var on_restart: Callable
const STICK_RADIUS := 110.0
const KNOB_RADIUS := 48.0
const STICK_MARGIN := 70.0
const DEADZONE := 0.12

func _ready() -> void:
	_vehicle = get_node_or_null(vehicle_path) as VehicleController
	_build_title()
	_build_combat_bars()
	_build_result_panel()
	_build_stick()
	_build_buttons()
	_build_speed()
	get_viewport().size_changed.connect(_layout)
	_layout()

func _label(text: String, size: int, pos: Vector2, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.set_anchors_preset(Control.PRESET_TOP_LEFT)
	l.offset_left = pos.x
	l.offset_top = pos.y
	add_child(l)
	return l

func _build_title() -> void:
	_label("骑刃王 · 竞技场", 28, Vector2(36, 104), Color(1.0, 0.75, 0.35))

func bind_combat(player_stats: VehicleCombatant, opponent_stats: VehicleCombatant) -> void:
	_player_stats = player_stats
	_opponent_stats = opponent_stats

func _bar_panel(color: Color, skew_left: bool) -> Panel:
	var p := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	# 斜切角：外侧大圆角、内侧小圆角，营造斜切血条观感
	style.corner_radius_top_left = 16 if skew_left else 4
	style.corner_radius_bottom_left = 16 if skew_left else 4
	style.corner_radius_top_right = 4 if skew_left else 16
	style.corner_radius_bottom_right = 4 if skew_left else 16
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _make_side_bars(key: String, display_name: String, right_side: bool, accent: Color) -> void:
	var width := 540.0
	var name_label := _label(display_name, 30, Vector2.ZERO, accent)
	var bg := _bar_panel(Color(0.03, 0.05, 0.09, 0.78), not right_side)
	var ghost := _bar_panel(Color(1, 1, 1, 0.75), not right_side)
	var fill := _bar_panel(accent, not right_side)
	var energy_bg := _bar_panel(Color(0.03, 0.05, 0.09, 0.7), not right_side)
	var energy_fill := _bar_panel(Color(0.25, 0.85, 1.0), not right_side)
	for c in [bg, ghost, fill, energy_bg, energy_fill]:
		add_child(c)
	var anchor := Control.PRESET_TOP_RIGHT if right_side else Control.PRESET_TOP_LEFT
	for c in [name_label, bg, ghost, fill, energy_bg, energy_fill]:
		(c as Control).set_anchors_preset(anchor)
	var x0 := -36.0 - width if right_side else 36.0
	name_label.offset_left = x0
	name_label.offset_top = 14
	name_label.offset_right = x0 + width
	name_label.offset_bottom = 50
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right_side else HORIZONTAL_ALIGNMENT_LEFT
	for pair in [[bg, 52.0, 30.0], [ghost, 52.0, 30.0], [fill, 52.0, 30.0], [energy_bg, 86.0, 12.0], [energy_fill, 86.0, 12.0]]:
		var c := pair[0] as Control
		c.offset_left = x0
		c.offset_top = pair[1]
		c.offset_right = x0 + width
		c.offset_bottom = pair[1] + pair[2]
	_bars[key] = {"width": width, "x0": x0, "right": right_side, "fill": fill, "ghost": ghost,
		"energy": energy_fill, "ghost_value": 1.0, "accent": accent}

func _build_combat_bars() -> void:
	_make_side_bars("player", "龙战骑", false, Color(0.92, 0.25, 0.12))
	_make_side_bars("opponent", "对手战车", true, Color(0.35, 0.55, 0.95))
	_warning_label = _label("", 40, Vector2.ZERO, Color(1.0, 0.25, 0.15))
	_warning_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_warning_label.offset_left = -300
	_warning_label.offset_top = 110
	_warning_label.offset_right = 300
	_warning_label.offset_bottom = 160
	_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _set_bar_width(bar: Dictionary, panel: Panel, frac: float) -> void:
	var width := float(bar.width) * clampf(frac, 0.0, 1.0)
	if bool(bar.right):
		panel.offset_left = float(bar.x0) + float(bar.width) - width
		panel.offset_right = float(bar.x0) + float(bar.width)
	else:
		panel.offset_left = float(bar.x0)
		panel.offset_right = float(bar.x0) + width

func _update_side_bar(key: String, stats: VehicleCombatant, delta: float) -> void:
	if stats == null or not _bars.has(key):
		return
	var bar: Dictionary = _bars[key]
	var frac := clampf(stats.hull / maxf(stats.max_hull, 1.0), 0.0, 1.0)
	_set_bar_width(bar, bar.fill, frac)
	# 掉血残影：白色条缓慢追赶实际血量
	bar.ghost_value = maxf(frac, float(bar.ghost_value) - delta * 0.18)
	_set_bar_width(bar, bar.ghost, float(bar.ghost_value))
	var fill_style := (bar.fill as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	fill_style.bg_color = Color(0.92, 0.25, 0.12) if frac < 0.25 else (Color(0.95, 0.65, 0.15) if frac < 0.55 else bar.accent)
	_set_bar_width(bar, bar.energy, stats.energy / maxf(stats.max_energy, 1.0))

func set_edge_warning(text: String) -> void:
	if _warning_label:
		_warning_label.text = text

func _build_result_panel() -> void:
	_result_panel = Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.04, 0.08, 0.88)
	style.set_corner_radius_all(24)
	style.set_border_width_all(3)
	style.border_color = Color(0.95, 0.72, 0.25)
	_result_panel.add_theme_stylebox_override("panel", style)
	_result_panel.set_anchors_preset(Control.PRESET_CENTER)
	_result_panel.offset_left = -330
	_result_panel.offset_top = -210
	_result_panel.offset_right = 330
	_result_panel.offset_bottom = 210
	_result_panel.visible = false
	add_child(_result_panel)
	_result_title = Label.new()
	_result_title.add_theme_font_size_override("font_size", 84)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_result_title.offset_top = 36
	_result_title.offset_bottom = 140
	_result_panel.add_child(_result_title)
	_result_reason = Label.new()
	_result_reason.add_theme_font_size_override("font_size", 36)
	_result_reason.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	_result_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_reason.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_result_reason.offset_top = 150
	_result_reason.offset_bottom = 210
	_result_panel.add_child(_result_reason)
	var restart := Button.new()
	restart.text = "再来一局"
	restart.add_theme_font_size_override("font_size", 40)
	var restart_style := StyleBoxFlat.new()
	restart_style.bg_color = Color(0.72, 0.10, 0.06, 0.95)
	restart_style.set_corner_radius_all(18)
	restart_style.set_border_width_all(3)
	restart_style.border_color = Color(0.98, 0.80, 0.40)
	restart.add_theme_stylebox_override("normal", restart_style)
	restart.add_theme_stylebox_override("hover", restart_style)
	restart.add_theme_stylebox_override("pressed", restart_style)
	restart.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	restart.offset_left = -150
	restart.offset_top = -130
	restart.offset_right = 150
	restart.offset_bottom = -50
	restart.pressed.connect(func() -> void:
		if on_restart.is_valid():
			on_restart.call())
	_result_panel.add_child(restart)

func show_result(result: String, reason: String) -> void:
	_result_title.text = "胜利" if result == "win" else ("失败" if result == "lose" else "平局")
	_result_title.add_theme_color_override("font_color",
		Color(1.0, 0.80, 0.25) if result == "win" else (Color(0.95, 0.30, 0.20) if result == "lose" else Color(0.9, 0.92, 0.95)))
	_result_reason.text = reason
	_result_panel.visible = true

func hide_result() -> void:
	_result_panel.visible = false
	for key in _bars:
		_bars[key].ghost_value = 1.0

func _build_speed() -> void:
	_speed_label = _label("0 km/h", 44, Vector2.ZERO)
	_speed_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_speed_label.offset_left = -340
	_speed_label.offset_top = 104
	_speed_label.offset_right = -36
	_speed_label.offset_bottom = 164
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _circle(color: Color, radius: float, border := Color(1, 1, 1, 0.35), border_w := 2) -> Panel:
	var p := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(radius))
	style.set_border_width_all(border_w)
	style.border_color = border
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 4)
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _build_stick() -> void:
	_stick_base = _circle(Color(0.10, 0.20, 0.32, 0.45), STICK_RADIUS, Color(0.25, 0.85, 1.0, 0.85), 3)
	_stick_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_stick_base.offset_left = STICK_MARGIN
	_stick_base.offset_top = -STICK_MARGIN - STICK_RADIUS * 2
	_stick_base.offset_right = STICK_MARGIN + STICK_RADIUS * 2
	_stick_base.offset_bottom = -STICK_MARGIN
	add_child(_stick_base)
	_stick_knob = _circle(Color(0.96, 0.98, 1.0, 0.95), KNOB_RADIUS, Color(0.25, 0.85, 1.0, 0.9), 3)
	_stick_knob.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	add_child(_stick_knob)

## 窗口尺寸变化（含不同手机分辨率）时重算摇杆中心并回中旋钮
func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	_stick_center = Vector2(STICK_MARGIN + STICK_RADIUS, vp.y - STICK_MARGIN - STICK_RADIUS)
	if _stick_touch == -1:
		_set_knob_offset(Vector2.ZERO)

func _set_knob_offset(offset: Vector2) -> void:
	# offset 相对摇杆中心；旋钮锚点在左下角，offset 相对该锚点
	var cx := STICK_MARGIN + STICK_RADIUS + offset.x
	var cy := -STICK_MARGIN - STICK_RADIUS + offset.y
	_stick_knob.offset_left = cx - KNOB_RADIUS
	_stick_knob.offset_top = cy - KNOB_RADIUS
	_stick_knob.offset_right = cx + KNOB_RADIUS
	_stick_knob.offset_bottom = cy + KNOB_RADIUS

func _reset_stick() -> void:
	_stick_touch = -1
	_set_knob_offset(Vector2.ZERO)
	if _vehicle:
		_vehicle.set_touch_steer(0.0, false)
		_vehicle.set_touch_throttle(false, "stick")
		_vehicle.set_touch_brake(false, "stick")

func _hit_button(pos: Vector2) -> String:
	for btn_name: String in _buttons:
		var b := _buttons[btn_name] as Button
		if b and b.get_global_rect().has_point(pos):
			return btn_name
	return ""

func _is_button_held(btn_name: String) -> bool:
	for held_name in _button_touches.values():
		if held_name == btn_name:
			return true
	return false

func _update_button_visual(btn_name: String) -> void:
	var b := _buttons.get(btn_name) as Button
	if b:
		var held := _is_button_held(btn_name)
		b.set_pressed_no_signal(held)
		var icon := _button_icons.get(btn_name) as TextureRect
		if icon:
			var suffix := "_pressed" if held else ""
			icon.texture = load("res://assets/ui/" + String(icon.get_meta("texture_name")) + suffix + ".png") as Texture2D

func _press_button_touch(index: int, btn_name: String) -> void:
	_button_touches[index] = btn_name
	_update_button_visual(btn_name)
	if _vehicle:
		_vehicle.call(_button_methods[btn_name], true, "button_%d" % index)

func _release_button_touch(index: int) -> void:
	var btn_name: String = _button_touches[index]
	_button_touches.erase(index)
	_update_button_visual(btn_name)
	if _vehicle:
		_vehicle.call(_button_methods[btn_name], false, "button_%d" % index)

func _input(event: InputEvent) -> void:
	# 只处理触摸事件：桌面鼠标经 emulate_touch_from_mouse 转成触摸；
	# 右侧按钮设为 MOUSE_FILTER_IGNORE，统一在此按 index 做命中与释放跟踪，避免模拟鼠标干扰多点触控
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and not t.canceled:
			if _button_touches.has(t.index):
				_release_button_touch(t.index)
			var vp := get_viewport().get_visible_rect().size
			if _stick_touch == -1 and t.position.x < vp.x * 0.45 and t.position.distance_to(_stick_center) < STICK_RADIUS * 2.4:
				_stick_touch = t.index
				_update_stick(t.position)
			elif t.index != _stick_touch:
				var btn_name := _hit_button(t.position)
				if not btn_name.is_empty():
					_press_button_touch(t.index, btn_name)
		elif not t.pressed or t.canceled:
			if t.index == _stick_touch:
				_reset_stick()
			if _button_touches.has(t.index):
				_release_button_touch(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _stick_touch:
			_update_stick(d.position)

func _update_stick(pos: Vector2) -> void:
	var offset := pos - _stick_center
	if offset.length() > STICK_RADIUS:
		offset = offset.normalized() * STICK_RADIUS
	_set_knob_offset(offset)
	if _vehicle == null:
		return
	var nx := offset.x / STICK_RADIUS
	var ny := offset.y / STICK_RADIUS
	if absf(nx) < DEADZONE:
		nx = 0.0
	_vehicle.set_touch_steer(nx, true)
	# 上推加速/下拉刹车；回中（死区内）必须双双复位，旧版只置 true 不复位是 bug
	_vehicle.set_touch_throttle(ny < -0.45, "stick")
	_vehicle.set_touch_brake(ny > 0.45, "stick")

## 调试/截图用：模拟摇杆推到指定偏移（-1..1），不经过真实触摸
func simulate_stick(nx: float, ny: float) -> void:
	_stick_touch = 4242
	_update_stick(_stick_center + Vector2(nx, ny) * STICK_RADIUS)

## 调试/自测用：模拟按钮触控按下/释放，走与真实触控相同的 _input 处理路径
func simulate_button_touch(btn_name: String, index: int, pressed: bool) -> void:
	var b := _buttons.get(btn_name) as Button
	if b == null:
		return
	var t := InputEventScreenTouch.new()
	t.index = index
	t.pressed = pressed
	t.position = b.get_global_rect().get_center()
	_input(t)

func _make_button(text: String, texture_name: String, offset_pos: Vector2, diameter: float, method: String) -> void:
	var b := Button.new()
	b.text = ""
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 按键贴图：用户提供的设计图切图（tools/crop_user_buttons.py），含标签牌，普通/按下两态
	b.flat = true
	var icon := TextureRect.new()
	icon.texture = load("res://assets/ui/" + texture_name + ".png") as Texture2D
	icon.set_meta("texture_name", texture_name)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(icon)
	_button_icons[text] = icon
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = offset_pos.x
	b.offset_top = offset_pos.y
	b.offset_right = offset_pos.x + diameter
	b.offset_bottom = offset_pos.y + diameter * 400.0 / 390.0
	add_child(b)
	_buttons[text] = b
	_button_methods[text] = method

func _build_buttons() -> void:
	_make_button("加速", "btn_throttle", Vector2(-230, -260), 185, "set_touch_throttle")
	_make_button("战刃", "btn_blade", Vector2(-220, -480), 165, "set_touch_blade")
	_make_button("刹车", "btn_brake", Vector2(-450, -250), 155, "set_touch_brake")
	_make_button("倒车", "btn_reverse", Vector2(-440, -445), 135, "set_touch_reverse")

func _process(delta: float) -> void:
	_update_side_bar("player", _player_stats, delta)
	_update_side_bar("opponent", _opponent_stats, delta)
	if _vehicle and _speed_label:
		var kmh := int(round(absf(_vehicle.speed_ms) * 3.6))
		_speed_label.text = "%d km/h%s" % [kmh, "  漂移" if _vehicle.drifting else ""]
