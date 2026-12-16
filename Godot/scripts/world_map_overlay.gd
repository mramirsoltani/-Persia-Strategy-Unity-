extends CanvasLayer
## Earth-first world navigation prototype.
## Geographic labels are curated UI data; player/shard allocation is not live until backend integration.
signal action_requested(target_type: String, target_id: String, action: String)

const CITY_DATA := {
	"ایران": ["تهران", "اصفهان", "شیراز", "تبریز", "مشهد"],
	"آلمان": ["فرانکفورت", "برلین", "مونیخ", "هامبورگ", "کلن"],
	"ترکیه": ["استانبول", "آنکارا", "ازمیر", "آنتالیا"],
	"فرانسه": ["پاریس", "لیون", "مارسی", "تولوز"],
	"ایتالیا": ["رم", "میلان", "ناپل", "تورین"],
	"ایالات متحده": ["نیویورک", "لس‌آنجلس", "شیکاگو", "هیوستون"],
	"ژاپن": ["توکیو", "اوساکا", "کیوتو", "یوکوهاما"],
	"هند": ["دهلی نو", "بمبئی", "بنگلور", "حیدرآباد"]
}
const COUNTRY_CENTERS := {
	"ایران": Vector2(53.0, 32.0), "آلمان": Vector2(10.0, 51.0),
	"ترکیه": Vector2(35.0, 39.0), "فرانسه": Vector2(2.0, 46.0),
	"ایتالیا": Vector2(12.5, 42.5), "ایالات متحده": Vector2(-98.0, 39.0),
	"ژاپن": Vector2(138.0, 37.0), "هند": Vector2(79.0, 22.0)
}
const LANDMASSES := [
	[Vector2(-168, 70),Vector2(-140, 72),Vector2(-120, 58),Vector2(-105, 50),Vector2(-82, 48),Vector2(-60, 55),Vector2(-80, 10),Vector2(-96, 15),Vector2(-110, 30),Vector2(-130, 48)],
	[Vector2(-82, 12),Vector2(-65, 8),Vector2(-50, -5),Vector2(-42, -22),Vector2(-55, -55),Vector2(-72, -40),Vector2(-78, -10)],
	[Vector2(-12, 72),Vector2(35, 70),Vector2(65, 58),Vector2(100, 60),Vector2(145, 50),Vector2(160, 62),Vector2(178, 48),Vector2(150, 8),Vector2(120, -5),Vector2(105, 10),Vector2(78, 5),Vector2(60, 25),Vector2(40, 35),Vector2(20, 35),Vector2(5, 45),Vector2(-10, 35)],
		[Vector2(-18, 35),Vector2(10, 38),Vector2(35, 30),Vector2(50, 10),Vector2(38, -35),Vector2(18, -35),Vector2(5, -25),Vector2(-10, 0)],
		[Vector2(112, -10),Vector2(155, -10),Vector2(153, -40),Vector2(130, -45),Vector2(115, -30)],
		[Vector2(-50, 80),Vector2(-20, 78),Vector2(-35, 58)]
]
var selected_country := ""
var selected_city := ""
var rotation_degrees := 0.0
var dragging := false
var drag_last := Vector2.ZERO
var globe_view: Control
var detail_label: Label
var country_list: VBoxContainer
var city_list: VBoxContainer
var content_box: VBoxContainer
var back_button: Button
var current_level := "globe"
## Route entries carry start/destination lon-lat coordinates, owner and event.
var march_routes: Array[Dictionary] = []

func set_march_routes(routes: Array[Dictionary]) -> void:
	march_routes = routes.duplicate(true)
	if is_instance_valid(globe_view):
		globe_view.queue_redraw()

func _route_color(route: Dictionary) -> Color:
	var event_type := str(route.get("event", "march"))
	if event_type == "attack" or event_type == "spy":
		return Color("#ef4444")
	match str(route.get("owner", "other")):
		"player": return Color("#21d4cf")
		"ally": return Color("#35c66b")
		_: return Color("#f2f4f7")

func _draw_route_arrow(points: PackedVector2Array, color: Color) -> void:
	if points.size() < 2:
		return
	var step := maxi(2, int(points.size() / 5))
	for i in range(step, points.size() - 1, step):
		var direction := (points[i] - points[i - 1]).normalized()
		if direction.length_squared() < 0.01:
			continue
		var side := Vector2(-direction.y, direction.x)
		var tip := points[i]
		var back := tip - direction * 7.0
		globe_view.draw_colored_polygon(PackedVector2Array([tip, back + side * 3.5, back - side * 3.5]), color)

func _draw_geo_route(start: Vector2, finish: Vector2, center: Vector2, radius: float, color: Color, width: float) -> void:
	# Draw only continuous visible-side segments. Never bridge the hidden hemisphere.
	var segment := PackedVector2Array()
	for i in range(81):
		var t := float(i) / 80.0
		var geo := start.lerp(finish, t)
		var projected := _project_geo(geo.x, geo.y, center, radius)
		if projected.visible:
			segment.append(projected.point)
		elif segment.size() > 1:
			globe_view.draw_polyline(segment, color, width, true)
			if width > 2.0:
				_draw_route_arrow(segment, color)
			segment = PackedVector2Array()
	if segment.size() > 1:
		globe_view.draw_polyline(segment, color, width, true)
		if width > 2.0:
			_draw_route_arrow(segment, color)

func _draw_march_route(route: Dictionary, center: Vector2, radius: float) -> void:
	if not route.has("start") or not route.has("destination"):
		return
	var start: Vector2 = route.start
	var finish: Vector2 = route.destination
	var color := _route_color(route)
	_draw_geo_route(start, finish, center, radius, color, 2.2)
	_draw_geo_route(finish, start, center, radius, color.darkened(0.12), 1.5)
	# Optional server timestamps animate a marker along the outbound and return legs.
	var duration := int(route.get("duration_seconds", 0))
	if duration > 0 and route.has("started_at"):
		var elapsed := maxf(0.0, float(Time.get_unix_time_from_system()) - float(route.started_at))
		var leg_progress := fposmod(elapsed, float(duration) * 2.0) / float(duration)
		var t := leg_progress if leg_progress <= 1.0 else 2.0 - leg_progress
		var moving_geo := start.lerp(finish, clampf(t, 0.0, 1.0))
		var moving_point := _project_geo(moving_geo.x, moving_geo.y, center, radius)
		if moving_point.visible:
			globe_view.draw_circle(moving_point.point, 5.0, color)
			globe_view.draw_arc(moving_point.point, 8.0, 0.0, TAU, 24, color.lightened(0.25), 1.5, true)

func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(globe_view):
		return
	for route in march_routes:
		if route.has("started_at") and route.has("duration_seconds") and int(route.duration_seconds) > 0:
			globe_view.queue_redraw()
			return

func _ready() -> void:
	layer = 20
	_build_ui()
	visible = false

func show_map() -> void:
	visible = true
	current_level = "globe"
	selected_country = ""
	selected_city = ""
	_refresh_navigation()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#101b27")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#172a3a")
	style.border_color = Color("#b99a61")
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	panel.add_theme_stylebox_override("panel", style)
	margin.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = "جهان Persia Strategy"
	title.add_theme_font_size_override("font_size", 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	back_button = Button.new()
	back_button.text = "بازگشت"
	back_button.pressed.connect(_go_back)
	header.add_child(back_button)
	var subtitle := Label.new()
	subtitle.text = "زمین واقعی • انتخاب کشور • انتخاب شهر • قلمروهای مستقل بازی"
	subtitle.add_theme_color_override("font_color", Color("#c9d6dc"))
	layout.add_child(subtitle)
	content_box = VBoxContainer.new()
	content_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(content_box)

func _clear_content() -> void:
	for child in content_box.get_children():
		child.queue_free()

func _refresh_navigation() -> void:
	_clear_content()
	back_button.visible = current_level != "globe"
	if current_level == "globe":
		_show_globe()
	elif current_level == "country":
		_show_countries()
	elif current_level == "city":
		_show_cities()
	else:
		_show_shard_info()

func _show_globe() -> void:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_box.add_child(row)
	globe_view = Control.new()
	globe_view.custom_minimum_size = Vector2(360, 330)
	globe_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	globe_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	globe_view.draw.connect(_draw_globe)
	globe_view.gui_input.connect(_on_globe_input)
	row.add_child(globe_view)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 230
	row.add_child(side)
	var heading := Label.new()
	heading.text = "انتخاب کشور"
	heading.add_theme_font_size_override("font_size", 19)
	side.add_child(heading)
	var note := Label.new()
	note.text = "کره را بکشید تا بچرخد. برای ورود به فهرست کشورها، دکمه زیر را بزنید."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(note)
	var choose := Button.new()
	choose.text = "مشاهده کشورها"
	choose.custom_minimum_size.y = 48
	choose.pressed.connect(func():
		current_level = "country"
		_refresh_navigation()
	)
	side.add_child(choose)
	var scale_note := Label.new()
	scale_note.text = "نمایش کره زمین در این مرحله یک نمونه تعاملی است؛ داده‌های جغرافیایی کامل و اتصال سرور در مراحل بعد تکمیل می‌شوند."
	scale_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scale_note.add_theme_font_size_override("font_size", 12)
	side.add_child(scale_note)
	var route_legend := Label.new()
	route_legend.text = "مسیرها: فیروزه‌ای شما • سبز متحدان • سفید سایرین • قرمز حمله/جاسوسی"
	route_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	route_legend.add_theme_font_size_override("font_size", 12)
	route_legend.add_theme_color_override("font_color", Color("#d6e1e7"))
	side.add_child(route_legend)

func _project_geo(lon: float, lat: float, center: Vector2, radius: float) -> Dictionary:
	var lon_r := deg_to_rad(lon + rotation_degrees)
	var lat_r := deg_to_rad(lat)
	var cx := deg_to_rad(0.0)
	var x := cos(lat_r) * sin(lon_r)
	var y := sin(lat_r)
	var z := cos(lat_r) * cos(lon_r)
	var visible_point := z >= -0.02
	return {"point": center + Vector2(x, -y) * radius, "visible": visible_point, "depth": z}

func _draw_globe() -> void:
	var center := globe_view.size * 0.5
	var radius := minf(globe_view.size.x * 0.43, globe_view.size.y * 0.43)
	globe_view.draw_circle(center + Vector2(0, 8), radius + 5, Color("#08121d"))
	globe_view.draw_circle(center, radius, Color("#245b78"))
	globe_view.draw_arc(center, radius, 0, TAU, 96, Color("#91c8d6"), 2.2, true)
	for lat in [-60,-30,0,30,60]:
		var pts := PackedVector2Array()
		for lon in range(-90, 91, 4):
			var p := _project_geo(float(lon), float(lat), center, radius)
			if p.visible:
				pts.append(p.point)
		if pts.size() > 1:
			globe_view.draw_polyline(pts, Color("#9ac4ce55"), 1.0, true)
	for lon in range(-150, 181, 30):
		var pts := PackedVector2Array()
		for lat in range(-88, 89, 3):
			var p := _project_geo(float(lon), float(lat), center, radius)
			if p.visible:
				pts.append(p.point)
		if pts.size() > 1:
			globe_view.draw_polyline(pts, Color("#9ac4ce44"), 1.0, true)
	for mass in LANDMASSES:
		var poly := PackedVector2Array()
		for geo in mass:
			var p := _project_geo(geo.x, geo.y, center, radius)
			if p.visible:
				poly.append(p.point)
		if poly.size() >= 3:
			globe_view.draw_colored_polygon(poly, Color("#77966e"))
			globe_view.draw_polyline(poly, Color("#b5c29a"), 1.0, true)
	globe_view.draw_circle(center + Vector2(-radius*0.28,-radius*0.3), radius*0.13, Color("#ffffff0b"))
	for route in march_routes:
		_draw_march_route(route, center, radius)
	for country in COUNTRY_CENTERS:
		var geo: Vector2 = COUNTRY_CENTERS[country]
		var p := _project_geo(geo.x, geo.y, center, radius)
		if p.visible:
			globe_view.draw_circle(p.point, 4.0, Color("#f0c777"))
			globe_view.draw_circle(p.point, 7.0, Color("#f0c77744"))

func _on_globe_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		dragging = t.pressed
		drag_last = t.position
	elif event is InputEventScreenDrag and dragging:
		var d := (event as InputEventScreenDrag).relative
		rotation_degrees += d.x * 0.45
		globe_view.queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		drag_last = event.position
	elif event is InputEventMouseMotion and dragging:
		rotation_degrees += event.relative.x * 0.45
		globe_view.queue_redraw()

func _show_countries() -> void:
	var heading := Label.new()
	heading.text = "کشور را انتخاب کنید"
	heading.add_theme_font_size_override("font_size", 20)
	content_box.add_child(heading)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_box.add_child(grid)
	for country in CITY_DATA.keys():
		var b := Button.new()
		b.text = country + "  •  " + str(CITY_DATA[country].size()) + " شهر نمونه"
		b.custom_minimum_size = Vector2(0, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			selected_country = country
			current_level = "city"
			_refresh_navigation()
		)
		grid.add_child(b)

func _show_cities() -> void:
	var heading := Label.new()
	heading.text = "شهرهای " + selected_country
	heading.add_theme_font_size_override("font_size", 20)
	content_box.add_child(heading)
	var hint := Label.new()
	hint.text = "هر شهر می‌تواند چند نمونه مستقل داشته باشد. ظرفیت هدف هر نمونه حدود ۲٬۰۰۰ حساب بازیکن است."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content_box.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for city in CITY_DATA[selected_country]:
		var b := Button.new()
		b.text = city + "  •  قلمرو ۱"
		b.custom_minimum_size.y = 48
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			selected_city = city
			current_level = "shard"
			_refresh_navigation()
		)
		list.add_child(b)

func _show_shard_info() -> void:
	var title := Label.new()
	title.text = selected_city + " — " + selected_country
	title.add_theme_font_size_override("font_size", 22)
	content_box.add_child(title)
	var info := Label.new()
	info.text = "نمونه قلمرو: ۱\nظرفیت هدف: ۲٬۰۰۰ حساب بازیکن\nتخصیص خودکار نمونه بعدی پس از تکمیل ظرفیت\n\nوضعیت فعلی: رابط نمایشی؛ هنوز ثبت‌نام، شمارش ظرفیت و تخصیص بازیکن به backend متصل نیست."
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_box.add_child(info)
	var enter := Button.new()
	enter.text = "بازگشت به فهرست شهرها"
	enter.pressed.connect(func():
		current_level = "city"
		_refresh_navigation()
	)
	content_box.add_child(enter)

func _go_back() -> void:
	match current_level:
		"shard": current_level = "city"
		"city": current_level = "country"
		"country": current_level = "globe"
	_refresh_navigation()
