extends CanvasLayer
## Interactive parchment-style world map. Target data remains local demo data until backend integration.
signal action_requested(target_type: String, target_id: String, action: String)

const TARGETS := [
	{"type":"castle","id":"قلعه بازیکن ۱","detail":"سطح ۱۲ • قدرت دفاعی: نامشخص • سپر: بررسی سرور","point":Vector2(0.48,0.34),"level":12},
	{"type":"castle","id":"قلعه بازیکن ۲","detail":"سطح ۹ • قدرت دفاعی: نامشخص • سپر: بررسی سرور","point":Vector2(0.27,0.34),"level":9},
	{"type":"castle","id":"قلعه بازیکن ۳","detail":"سطح ۱۵ • قدرت دفاعی: نامشخص • سپر: بررسی سرور","point":Vector2(0.78,0.26),"level":15},
	{"type":"demon","id":"اردوگاه دیوهای کوهستان","detail":"دشمن محیطی • سطح تهدید: متوسط","point":Vector2(0.19,0.72),"level":6},
	{"type":"demon","id":"لانه دیوهای سرخ","detail":"دشمن محیطی • سطح تهدید: بالا","point":Vector2(0.69,0.76),"level":10},
	{"type":"demon","id":"ویرانه نگهبانان تاریک","detail":"دشمن محیطی • سطح تهدید: بالا","point":Vector2(0.88,0.57),"level":13}
]
const SETTLEMENTS := [
	Vector2(0.12,0.22),Vector2(0.38,0.16),Vector2(0.59,0.14),Vector2(0.91,0.18),
	Vector2(0.08,0.48),Vector2(0.39,0.39),Vector2(0.63,0.39),Vector2(0.94,0.39),
	Vector2(0.11,0.86),Vector2(0.34,0.87),Vector2(0.51,0.91),Vector2(0.83,0.88),
	Vector2(0.42,0.62),Vector2(0.57,0.57),Vector2(0.32,0.56),Vector2(0.75,0.48)
]
var selected_index := -1
var map_view: Control
var info_label: Label
var action_box: HBoxContainer
var zoom := 1.0
var pan := Vector2.ZERO
var dragging := false
var drag_origin := Vector2.ZERO
var pan_origin := Vector2.ZERO

func _ready() -> void:
	layer = 20
	_build_ui()
	visible = false

func show_map() -> void:
	visible = true
	selected_index = -1
	zoom = 1.0
	pan = Vector2.ZERO
	map_view.queue_redraw()
	_update_details()

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("#171d1bea")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#28352f")
	panel_style.border_color = Color("#c3a36a")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel", panel_style)
	margin.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = "نقشه جهان — سرزمین‌های پارس"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var zoom_out := Button.new()
	zoom_out.text = "−"
	zoom_out.pressed.connect(func(): _change_zoom(0.85))
	header.add_child(zoom_out)
	var zoom_in := Button.new()
	zoom_in.text = "+"
	zoom_in.pressed.connect(func(): _change_zoom(1.18))
	header.add_child(zoom_in)
	var close := Button.new()
	close.text = "بازگشت به شهر"
	close.pressed.connect(func(): visible = false)
	header.add_child(close)

	var hint := Label.new()
	hint.text = "نقشه را بکشید و برای نزدیک‌شدن از دکمه‌های بزرگ‌نمایی استفاده کنید. نقاط مشخص‌شده اهداف نمایشی فعلی‌اند."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(hint)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(columns)

	map_view = Control.new()
	map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_view.custom_minimum_size = Vector2(420, 300)
	map_view.mouse_filter = Control.MOUSE_FILTER_STOP
	map_view.draw.connect(_draw_map)
	map_view.gui_input.connect(_on_map_input)
	columns.add_child(map_view)

	var details_panel := PanelContainer.new()
	details_panel.custom_minimum_size.x = 245
	details_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(details_panel)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 10)
	details_panel.add_child(details)
	var details_title := Label.new()
	details_title.text = "اطلاعات هدف"
	details_title.add_theme_font_size_override("font_size", 18)
	details.add_child(details_title)
	info_label = Label.new()
	info_label.text = "برای مشاهده اطلاعات، یکی از نشانگرهای نقشه را انتخاب کنید."
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_child(info_label)
	action_box = HBoxContainer.new()
	action_box.add_theme_constant_override("separation", 6)
	details.add_child(action_box)
	var legend := Label.new()
	legend.text = "◆ قلعه بازیکن\n● اردوگاه دشمن\n⌂ آبادی‌های دوردست"
	legend.add_theme_color_override("font_color", Color("#d6c9a7"))
	details.add_child(legend)
	var disclaimer := Label.new()
	disclaimer.text = "داده‌های بازیکنان و مختصات واقعی پس از اتصال سرویس آنلاین جایگزین این نمونه می‌شوند."
	disclaimer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	disclaimer.add_theme_font_size_override("font_size", 11)
	details.add_child(disclaimer)

func _change_zoom(multiplier: float) -> void:
	zoom = clampf(zoom * multiplier, 0.75, 2.5)
	map_view.queue_redraw()

func _map_rect() -> Rect2:
	return Rect2(Vector2.ZERO, map_view.size)

func _world_to_screen(point: Vector2) -> Vector2:
	var rect := _map_rect()
	var base := rect.size * point
	return rect.size * 0.5 + (base - rect.size * 0.5 + pan) * zoom

func _screen_to_world(point: Vector2) -> Vector2:
	var rect := _map_rect()
	return ((point - rect.size * 0.5) / zoom - pan + rect.size * 0.5) / rect.size

func _on_map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				dragging = true
				drag_origin = mb.position
				pan_origin = pan
			else:
				dragging = false
				if mb.position.distance_to(drag_origin) < 8.0:
					_select_at(mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_change_zoom(1.12)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_change_zoom(0.89)
	elif event is InputEventMouseMotion and dragging:
		pan = pan_origin + (event.position - drag_origin) / zoom
		map_view.queue_redraw()
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			dragging = true
			drag_origin = touch.position
			pan_origin = pan
		else:
			dragging = false
			if touch.position.distance_to(drag_origin) < 10.0:
				_select_at(touch.position)
	elif event is InputEventScreenDrag and dragging:
		pan = pan_origin + (event.position - drag_origin) / zoom
		map_view.queue_redraw()

func _select_at(screen_point: Vector2) -> void:
	var best := -1
	var best_distance := 28.0
	for i in range(TARGETS.size()):
		var distance := _world_to_screen(TARGETS[i].point).distance_to(screen_point)
		if distance < best_distance:
			best = i
			best_distance = distance
	if best >= 0:
		selected_index = best
		_update_details()
		map_view.queue_redraw()

func _draw_map() -> void:
	var r := _map_rect()
	map_view.draw_rect(r, Color("#777b58"))
	# Layered terrain regions, contour ridges and old caravan routes.
	var hills := PackedVector2Array([
		_world_to_screen(Vector2(0.02,0.02)),_world_to_screen(Vector2(0.43,0.02)),
		_world_to_screen(Vector2(0.34,0.30)),_world_to_screen(Vector2(0.08,0.42))
	])
	map_view.draw_colored_polygon(hills, Color("#8d8a65"))
	var lowland := PackedVector2Array([
		_world_to_screen(Vector2(0.02,0.62)),_world_to_screen(Vector2(0.45,0.52)),
		_world_to_screen(Vector2(0.68,0.68)),_world_to_screen(Vector2(0.98,0.58)),
		_world_to_screen(Vector2(0.98,0.98)),_world_to_screen(Vector2(0.02,0.98))
	])
	map_view.draw_colored_polygon(lowland, Color("#85845f"))
	for i in range(5):
		var y := 0.10 + float(i) * 0.055
		var contour := PackedVector2Array()
		for j in range(13):
			var x := float(j) / 12.0
			contour.append(_world_to_screen(Vector2(x, y + sin(x * 8.0 + float(i)) * 0.025)))
		map_view.draw_polyline(contour, Color("#c1b58a66"), 1.2, true)
	for i in range(4):
		var ridge := PackedVector2Array()
		for j in range(9):
			var x := 0.04 + float(j) * 0.115
			var y := 0.16 + float(i) * 0.12 + cos(x * 7.0 + i) * 0.035
			ridge.append(_world_to_screen(Vector2(x,y)))
		map_view.draw_polyline(ridge, Color("#565c4a99"), 2.0, true)
	# Caravan roads connect the main region without implying a river.
	var road := PackedVector2Array()
	for p in [Vector2(0.05,0.55),Vector2(0.22,0.48),Vector2(0.40,0.54),Vector2(0.52,0.48),Vector2(0.70,0.53),Vector2(0.94,0.44)]:
		road.append(_world_to_screen(p))
	map_view.draw_polyline(road, Color("#4b4032"), 8.0 * zoom, true)
	map_view.draw_polyline(road, Color("#c7b28a"), 4.0 * zoom, true)
	for p in SETTLEMENTS:
		_draw_settlement(_world_to_screen(p), 0.62)
	for i in range(TARGETS.size()):
		var point := _world_to_screen(TARGETS[i].point)
		_draw_target(point, TARGETS[i], i == selected_index)
	# Player's home castle is distinct and centered.
	_draw_home(_world_to_screen(Vector2(0.52,0.48)))
	map_view.draw_string(ThemeDB.fallback_font, Vector2(16, 28), "شمال", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f1e5c4"))
	map_view.draw_line(Vector2(28, 54), Vector2(28, 34), Color("#f1e5c4"), 2.0)
	map_view.draw_colored_polygon(PackedVector2Array([Vector2(28,30),Vector2(22,40),Vector2(34,40)]), Color("#f1e5c4"))

func _draw_settlement(point: Vector2, scale_factor: float) -> void:
	var s := scale_factor * zoom
	var base := PackedVector2Array([point+Vector2(-9,-2)*s,point+Vector2(0,-7)*s,point+Vector2(9,-2)*s,point+Vector2(0,4)*s])
	map_view.draw_colored_polygon(base, Color("#514b3c"))
	map_view.draw_rect(Rect2(point+Vector2(-5,-10)*s,Vector2(10,9)*s), Color("#b6a27b"))
	map_view.draw_colored_polygon(PackedVector2Array([point+Vector2(-7,-10)*s,point+Vector2(0,-16)*s,point+Vector2(7,-10)*s]), Color("#754d3b"))

func _draw_target(point: Vector2, target: Dictionary, selected: bool) -> void:
	var color := Color("#d8b15d") if target.type == "castle" else Color("#bd7056")
	var s := clampf(zoom, 0.85, 1.7)
	if selected:
		map_view.draw_arc(point, 19.0*s, 0, TAU, 32, Color("#fff0b5"), 3.0)
	map_view.draw_colored_polygon(PackedVector2Array([
		point+Vector2(-12,-1)*s,point+Vector2(0,-9)*s,point+Vector2(12,-1)*s,
		point+Vector2(10,8)*s,point+Vector2(-10,8)*s
	]), Color("#473f32"))
	map_view.draw_rect(Rect2(point+Vector2(-7,-12)*s,Vector2(14,18)*s), color)
	for x in [-8.0,0.0,8.0]:
		map_view.draw_rect(Rect2(point+Vector2(x-2,-17)*s,Vector2(4,7)*s), color.lightened(0.12))
	map_view.draw_circle(point+Vector2(0,2)*s, 2.2*s, Color("#34342e"))
	map_view.draw_string(ThemeDB.fallback_font, point+Vector2(15,4)*s, str(target.id), HORIZONTAL_ALIGNMENT_LEFT, 190, 11, Color("#fff1d2"))

func _draw_home(point: Vector2) -> void:
	var s := clampf(zoom, 0.9, 1.8)
	map_view.draw_arc(point, 23*s, 0, TAU, 36, Color("#74d4c6"), 2.5)
	map_view.draw_colored_polygon(PackedVector2Array([
		point+Vector2(-15,0)*s,point+Vector2(0,-12)*s,point+Vector2(15,0)*s,
		point+Vector2(12,12)*s,point+Vector2(-12,12)*s
	]), Color("#3d4035"))
	map_view.draw_rect(Rect2(point+Vector2(-8,-13)*s,Vector2(16,24)*s), Color("#e0c58b"))
	map_view.draw_colored_polygon(PackedVector2Array([
		point+Vector2(-10,-13)*s,point+Vector2(0,-23)*s,point+Vector2(10,-13)*s
	]), Color("#287f83"))
	map_view.draw_string(ThemeDB.fallback_font, point+Vector2(20,-12)*s, "قلعه شما", HORIZONTAL_ALIGNMENT_LEFT, 100, 12, Color("#e9dfc2"))

func _update_details() -> void:
	for child in action_box.get_children():
		child.queue_free()
	if selected_index < 0:
		info_label.text = "برای مشاهده اطلاعات، یکی از نشانگرهای نقشه را انتخاب کنید."
		return
	var target: Dictionary = TARGETS[selected_index]
	info_label.text = "%s\n%s\nمختصات نقشه: %.2f ، %.2f\n\nاین اطلاعات نمونه است و هنوز از سرور دریافت نمی‌شود." % [
		target.id,target.detail,target.point.x,target.point.y
	]
	_add_action_button("حمله","attack")
	_add_action_button("رالی","rally")
	if target.type == "castle":
		_add_action_button("جاسوسی","spy")

func _add_action_button(caption: String, action: String) -> void:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func(): action_requested.emit(str(TARGETS[selected_index].type), str(TARGETS[selected_index].id), action))
	action_box.add_child(button)
