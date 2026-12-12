extends Control

const SAVE_PATH := "user://persia_save.json"
const GRID_SIZE := 12
const BUILDINGS := {
	"mine": {"title": "معدن سکه", "cost": 120, "rate": 12, "color": Color("#d5a83b")},
	"well": {"title": "آب‌انبار حیات", "cost": 100, "rate": 9, "color": Color("#398eb0")},
	"barracks": {"title": "لشکرگاه", "cost": 160, "rate": 0, "color": Color("#9a6948")},
	"tower": {"title": "برج کمانداران", "cost": 210, "rate": 0, "color": Color("#888b83")},
	"wall": {"title": "دیوار خشتی", "cost": 25, "rate": 0, "color": Color("#b58c63")}
}

var gold := 650
var life_water := 350
var troops := 0
var training_left := 0
var training_queue := 0
var last_save_unix := 0
var buildings: Array[Dictionary] = []
var selected_cell := Vector2i(-1, -1)
var build_mode := ""
var status_text := "به سرزمین پارس خوش آمدید"
var elapsed := 0.0
var gold_fraction := 0.0
var water_fraction := 0.0
var grid: GridContainer
var gold_label: Label
var water_label: Label
var army_label: Label
var status_label: Label

func _ready() -> void:
	tree_exiting.connect(_save_game)
	_load_game()
	if buildings.is_empty():
		_add_building("citadel", Vector2i(5, 5), 1)
		_add_building("mine", Vector2i(2, 2), 1)
		_add_building("well", Vector2i(9, 2), 1)
		_add_building("barracks", Vector2i(2, 8), 1)
	_build_ui()
	_refresh_grid()
	_refresh_stats()
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.timeout.connect(_on_tick)
	add_child(timer)
	timer.start()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#252d26")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	var wide_layout := get_viewport_rect().size.x >= 900.0

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.text = "⚔  فرمانروایی پارس"
	title.add_theme_font_size_override("font_size", 26)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var stats := GridContainer.new()
	stats.columns = 3 if wide_layout else 2
	stats.add_theme_constant_override("h_separation", 8)
	stats.add_theme_constant_override("v_separation", 4)
	root.add_child(stats)
	gold_label = _stat_label()
	water_label = _stat_label()
	army_label = _stat_label()
	stats.add_child(gold_label)
	stats.add_child(water_label)
	stats.add_child(army_label)
	var separator := HSeparator.new()
	root.add_child(separator)
	var body: BoxContainer = HBoxContainer.new() if wide_layout else VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var board_panel := PanelContainer.new()
	board_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not wide_layout:
		board_panel.custom_minimum_size.y = 390
	body.add_child(board_panel)
	var board_scroll := ScrollContainer.new()
	board_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	board_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	board_panel.add_child(board_scroll)
	grid = GridContainer.new()
	grid.columns = GRID_SIZE
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	board_scroll.add_child(grid)

	var side := VBoxContainer.new()
	if wide_layout:
		side.custom_minimum_size.x = 280
	else:
		side.custom_minimum_size.y = 250
	body.add_child(side)
	var side_title := Label.new()
	side_title.text = "ساخت و مدیریت"
	side_title.add_theme_font_size_override("font_size", 22)
	side.add_child(side_title)
	var actions := GridContainer.new()
	actions.columns = 1 if wide_layout else 2
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 6)
	side.add_child(actions)
	_add_action(actions, "معدن سکه · 120", func(): _choose_build("mine"))
	_add_action(actions, "آب‌انبار · 100", func(): _choose_build("well"))
	_add_action(actions, "لشکرگاه · 160", func(): _choose_build("barracks"))
	_add_action(actions, "برج کمانداران · 210", func(): _choose_build("tower"))
	_add_action(actions, "دیوار خشتی · 25", func(): _choose_build("wall"))
	_add_action(actions, "ارتقای ساختمان", _upgrade_selected)
	_add_action(actions, "آموزش سرباز · 30 آب", _train_troop)
	_add_action(actions, "یورش آزمایشی", _raid)
	_add_action(actions, "لغو ساخت", _cancel_build)
	status_label = Label.new()
	status_label.text = status_text
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(status_label)
	var footer := Label.new()
	footer.text = "نسخه آزمایشی ۰٫۳  |  تولید آفلاین، صف آموزش و یورش آزمایشی؛ برای ساخت نوع ساختمان را انتخاب کنید."
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(footer)

func _stat_label() -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 19)
	return label

func _add_action(parent: Control, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 42)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(callback)
	parent.add_child(button)

func _refresh_grid() -> void:
	if not is_instance_valid(grid):
		return
	for child in grid.get_children():
		child.queue_free()
	for y in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var cell := Vector2i(x, y)
			var button := Button.new()
			var cell_size := 48.0 if get_viewport_rect().size.x < 700.0 else 58.0
			button.custom_minimum_size = Vector2(cell_size, cell_size)
			button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var item := _building_at(cell)
			if item.is_empty():
				button.text = "·"
				button.modulate = Color("#c7b98e")
			else:
				button.text = _short_name(str(item.type)) + "\n" + "سطح " + str(item.level)
				button.modulate = _building_color(str(item.type))
			button.pressed.connect(_on_cell_pressed.bind(cell))
			grid.add_child(button)

func _short_name(kind: String) -> String:
	match kind:
		"citadel": return "ارگ"
		"mine": return "معدن"
		"well": return "آب"
		"barracks": return "لشکرگاه"
		"tower": return "برج"
		"wall": return "دیوار"
	return "?"

func _building_color(kind: String) -> Color:
	if kind == "citadel":
		return Color("#d5a16d")
	return BUILDINGS.get(kind, {}).get("color", Color.WHITE)

func _building_at(cell: Vector2i) -> Dictionary:
	for item in buildings:
		if Vector2i(int(item.x), int(item.y)) == cell:
			return item
	return {}

func _on_cell_pressed(cell: Vector2i) -> void:
	if not build_mode.is_empty():
		if not _building_at(cell).is_empty():
			_set_status("این خانه اشغال است.")
			return
		var definition: Dictionary = BUILDINGS[build_mode]
		if gold < int(definition.cost):
			_set_status("سکه کافی نیست.")
			return
		gold -= int(definition.cost)
		_add_building(build_mode, cell, 1)
		build_mode = ""
		_set_status("ساختمان ساخته شد.")
	else:
		selected_cell = cell
		var item := _building_at(cell)
		_set_status("انتخاب: " + _short_name(str(item.type)) if not item.is_empty() else "خانه خالی انتخاب شد.")
	_refresh_grid()
	_refresh_stats()
	_save_game()

func _choose_build(kind: String) -> void:
	build_mode = kind
	_set_status("برای ساخت " + str(BUILDINGS[kind].title) + " یک خانه خالی را لمس کنید.")

func _cancel_build() -> void:
	build_mode = ""
	_set_status("حالت ساخت لغو شد.")

func _upgrade_selected() -> void:
	var item := _building_at(selected_cell)
	if item.is_empty():
		_set_status("ابتدا یک ساختمان را انتخاب کنید.")
		return
	var cost := 80 * int(item.level)
	if gold < cost:
		_set_status("برای ارتقا سکه کافی نیست.")
		return
	gold -= cost
	item.level = int(item.level) + 1
	_set_status("ساختمان به سطح " + str(item.level) + " ارتقا یافت.")
	_refresh_grid()
	_refresh_stats()
	_save_game()

func _train_troop() -> void:
	var has_barracks := false
	for item in buildings:
		if str(item.type) == "barracks":
			has_barracks = true
			break
	if not has_barracks:
		_set_status("برای آموزش سرباز ابتدا لشکرگاه بسازید.")
		return
	if life_water < 30:
		_set_status("آب حیات کافی نیست.")
		return
	life_water -= 30
	if training_left <= 0:
		training_left = 30
	else:
		training_queue += 1
	_set_status("سرباز به صف آموزش اضافه شد؛ زمان هر سرباز ۳۰ ثانیه است.")
	_refresh_stats()
	_save_game()

func _raid() -> void:
	if troops <= 0:
		_set_status("برای یورش دست‌کم یک سرباز آموزش دهید.")
		return
	var defense := 35
	for item in buildings:
		if str(item.type) == "tower":
			defense += 25 * int(item.level)
	var attack_power := troops * 18
	if attack_power >= defense:
		var reward_gold := 100 + troops * 12
		var reward_water := 35 + troops * 4
		gold += reward_gold
		life_water += reward_water
		var losses := mini(troops, maxi(1, int(ceil(float(defense) / 45.0))))
		troops -= losses
		_set_status("پیروزی در یورش! غنیمت: %d سکه و %d آب حیات." % [reward_gold, reward_water])
	else:
		var losses := mini(troops, maxi(1, int(ceil(float(defense - attack_power) / 25.0))))
		troops -= losses
		_set_status("یورش ناموفق بود؛ %d سرباز از دست رفت." % losses)
	_refresh_stats()
	_save_game()

func _add_building(kind: String, cell: Vector2i, level: int) -> void:
	buildings.append({"type": kind, "x": cell.x, "y": cell.y, "level": level})

func _on_tick() -> void:
	elapsed += 1.0
	if elapsed >= 5.0:
		elapsed = 0.0
		for item in buildings:
			var kind := str(item.type)
			if BUILDINGS.has(kind):
				var rate := int(BUILDINGS[kind].rate) * int(item.level)
				if kind == "mine":
					gold_fraction += float(rate) / 12.0
				elif kind == "well":
					water_fraction += float(rate) / 12.0
		var add_gold := int(gold_fraction)
		var add_water := int(water_fraction)
		gold += add_gold
		life_water += add_water
		gold_fraction -= add_gold
		water_fraction -= add_water
		_save_game()
	_advance_training(1)
	_refresh_stats()

func _refresh_stats() -> void:
	if is_instance_valid(gold_label):
		gold_label.text = "  سکه: " + str(gold) + "  "
		water_label.text = "  آب حیات: " + str(life_water) + "  "
		army_label.text = "سپاه: " + str(troops) + " | آموزش: " + str(training_left) + "ث | منتظر: " + str(training_queue)

func _set_status(value: String) -> void:
	status_text = value
	if is_instance_valid(status_label):
		status_label.text = value

func _save_game() -> void:
	last_save_unix = int(Time.get_unix_time_from_system())
	var data := {"gold": gold, "water": life_water, "troops": troops, "training": training_left, "training_queue": training_queue, "gold_fraction": gold_fraction, "water_fraction": water_fraction, "last_save_unix": last_save_unix, "buildings": buildings}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))

func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	gold = int(parsed.get("gold", gold))
	life_water = int(parsed.get("water", life_water))
	troops = int(parsed.get("troops", 0))
	training_left = int(parsed.get("training", 0))
	training_queue = int(parsed.get("training_queue", 0))
	gold_fraction = float(parsed.get("gold_fraction", 0.0))
	water_fraction = float(parsed.get("water_fraction", 0.0))
	last_save_unix = int(parsed.get("last_save_unix", 0))
	var loaded = parsed.get("buildings", [])
	if typeof(loaded) == TYPE_ARRAY:
		buildings.assign(loaded)
	_apply_offline_progress()


func _advance_training(seconds: int) -> void:
	var remaining := maxi(0, seconds)
	while remaining > 0 and (training_left > 0 or training_queue > 0):
		if training_left <= 0:
			training_left = 30
		var spent := mini(remaining, training_left)
		training_left -= spent
		remaining -= spent
		if training_left == 0:
			troops += 1
			if training_queue > 0:
				training_queue -= 1
				training_left = 30
			_set_status("آموزش یک سرباز کامل شد.")

func _apply_offline_progress() -> void:
	if last_save_unix <= 0:
		return
	var now := int(Time.get_unix_time_from_system())
	var offline_seconds := clampi(now - last_save_unix, 0, 28800)
	if offline_seconds <= 0:
		return
	for item in buildings:
		var kind := str(item.get("type", ""))
		if BUILDINGS.has(kind):
			var rate_per_minute := float(BUILDINGS[kind].get("rate", 0)) * float(item.get("level", 1))
			var produced := rate_per_minute * float(offline_seconds) / 60.0
			if kind == "mine":
				gold_fraction += produced
			elif kind == "well":
				water_fraction += produced
	var earned_gold := int(gold_fraction)
	var earned_water := int(water_fraction)
	gold += earned_gold
	life_water += earned_water
	gold_fraction -= earned_gold
	water_fraction -= earned_water
	_advance_training(offline_seconds)
	_set_status("تولید منابع و آموزش در زمان غیبت محاسبه شد (%d دقیقه)." % int(offline_seconds / 60))
