extends CanvasLayer
signal action_requested(target_type: String, target_id: String, action: String)

var selected_type := ""
var selected_id := ""
var info_label: Label
var action_box: HBoxContainer
var target_buttons: Array[Button] = []

const TARGETS := [
	{"type":"castle","id":"قلعه بازیکن ۱","detail":"سطح ۱۲ • قدرت دفاعی: نامشخص • سپر: بررسی سرور"},
	{"type":"castle","id":"قلعه بازیکن ۲","detail":"سطح ۹ • قدرت دفاعی: نامشخص • سپر: بررسی سرور"},
	{"type":"castle","id":"قلعه بازیکن ۳","detail":"سطح ۱۵ • قدرت دفاعی: نامشخص • سپر: بررسی سرور"},
	{"type":"demon","id":"اردوگاه دیوهای کوهستان","detail":"دشمن محیطی • سطح تهدید: متوسط"},
	{"type":"demon","id":"لانه دیوهای سرخ","detail":"دشمن محیطی • سطح تهدید: بالا"},
	{"type":"demon","id":"ویرانه نگهبانان تاریک","detail":"دشمن محیطی • سطح تهدید: بالا"}
]

func _ready() -> void:
	layer = 20
	_build_ui()
	visible = false

func show_map() -> void:
	visible = true
	selected_type = ""
	selected_id = ""
	_update_selection()

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("#171d1bea")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#303a32")
	style.border_color = Color("#c3a36a")
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel", style)
	margin.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = "نقشه جهان — لشکرکشی"
	title.add_theme_font_size_override("font_size", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "بازگشت به شهر"
	close.pressed.connect(func(): visible = false)
	header.add_child(close)

	var hint := Label.new()
	hint.text = "هدف را انتخاب کنید. قلعه‌های بازیکنان و اردوگاه‌های دشمن در بیرون شهر قرار دارند."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(hint)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(columns)

	var list_panel := VBoxContainer.new()
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(list_panel)
	var list_title := Label.new()
	list_title.text = "اهداف شناسایی‌شده"
	list_title.add_theme_font_size_override("font_size", 18)
	list_panel.add_child(list_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	var details := VBoxContainer.new()
	details.custom_minimum_size.x = 280
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(details)
	var details_title := Label.new()
	details_title.text = "اطلاعات هدف"
	details_title.add_theme_font_size_override("font_size", 18)
	details.add_child(details_title)
	info_label = Label.new()
	info_label.text = "برای دیدن گزینه‌های مأموریت، یک هدف را انتخاب کنید."
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_child(info_label)
	action_box = HBoxContainer.new()
	action_box.add_theme_constant_override("separation", 8)
	details.add_child(action_box)

	for target in TARGETS:
		var button := Button.new()
		var icon_text := "قلعه" if target.type == "castle" else "دیو"
		button.text = "%s  |  %s" % [icon_text, target.id]
		button.custom_minimum_size.y = 54
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_select_target.bind(str(target.type), str(target.id), str(target.detail)))
		list.add_child(button)
		target_buttons.append(button)

func _select_target(target_type: String, target_id: String, detail: String) -> void:
	selected_type = target_type
	selected_id = target_id
	info_label.text = "%s\n%s\n\nوضعیت واقعی سپر، منابع و قدرت دفاعی باید هنگام اتصال به سرور دریافت شود." % [target_id, detail]
	_update_selection()

func _update_selection() -> void:
	for child in action_box.get_children():
		child.queue_free()
	if selected_id.is_empty():
		return
	_add_action_button("حمله", "attack")
	_add_action_button("رالی", "rally")
	if selected_type == "castle":
		_add_action_button("جاسوسی", "spy")

func _add_action_button(caption: String, action: String) -> void:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func(): action_requested.emit(selected_type, selected_id, action))
	action_box.add_child(button)
