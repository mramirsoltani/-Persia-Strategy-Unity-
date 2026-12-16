extends Node3D
## Persia Strategy 3D city — restored compact build (Clash-of-Empires track)

const SAVE_PATH := "user://persia_3d_city.json"
const AUTOSAVE_INTERVAL_SECONDS := 30.0
const MAX_SAVED_BUILDINGS := 128
const RULES = preload("res://scripts/game_rules.gd")
const BUILDING_COSTS := {
	"lumber": {"name":"چوب‌بری", "wood":0, "stone":0},
	"farm": {"name":"مزرعه غذا", "wood":80, "stone":25},
	"military_tent": {"name":"چادر نظامی", "wood":95, "stone":20},
	"gold_mine": {"name":"معدن طلا", "wood":180, "stone":160},
	"silver_mine": {"name":"معدن نقره", "wood":145, "stone":120},
	"iron_mine": {"name":"معدن آهن", "wood":120, "stone":105},
	"well": {"name":"چشمه", "wood":70, "stone":45},
	"barracks": {"name":"پیاده‌نظام", "wood":120, "stone":80},
	"market": {"name":"بازار", "wood":130, "stone":100},
	"gate": {"name":"دروازه", "wood":110, "stone":145},
	"tower": {"name":"برج دفاعی", "wood":100, "stone":110},
	"spy_tower": {"name":"برج جاسوسی", "wood":0, "stone":0},
	
	"storehouse": {"name":"انبار", "wood":85, "stone":55},
	"academy": {"name":"دانشگاه", "wood":160, "stone":130},
	"commanders_hall": {"name":"تالار فرماندهان", "wood":170, "stone":150},
	"hospital": {"name":"بیمارستان", "wood":150, "stone":135},
	"siege_workshop": {"name":"کارگاه ماشین جنگی", "wood":180, "stone":165},
	"alliance_hall": {"name":"تالار اتحاد", "wood":190, "stone":175},
}
const WOOD := Color("#805638")
const WOOD_LIGHT := Color("#b58a59")
const STONE := Color("#999487")
const STONE_LIGHT := Color("#c7c0ad")
const TURQUOISE := Color("#287f83")
const GOLD := Color("#d5aa55")
const DARK := Color("#34342e")

var wood := 620
var stone := 420
var food := 500
var water := 300
var coins := 450
var iron := 0
var silver := 0
var castle_level := 1
var rare_gold := 3
var troops := 8
var troops_by_level: Dictionary = {"1": 8}
var training_queue_units := 0
var training_queue_level := 1
var training_queue_remaining_seconds := 0.0
var buildings: Array[Node3D] = []
var soldiers: Array[Node3D] = []
var camera: Camera3D
var camera_pivot: Node3D
var drag_active := false
var drag_last := Vector2.ZERO
var elapsed := 0.0
var autosave_elapsed := 0.0
var resource_label: Label
var status_label: Label
var world_map_overlay: CanvasLayer
var build_slot_positions: Array[Vector3] = []
var build_slot_kinds: Array[String] = []
var slot_markers: Array[Node3D] = []
var selected_plot := Vector3.ZERO
var has_selected_plot := false
var selected_building: Node3D
var account_popup: PopupPanel
var account_server_input: LineEdit
var account_email_input: LineEdit
var account_password_input: LineEdit
var account_button: Button
var cards_button: Button
var auth_request_id := 0
var state_request_id := 0
var daily_login_request_id := 0
var cards_request_id := 0
var city_layout_request_id := 0
var city_layout_save_request_id := 0
var city_sync_ready := false
var online_player_state: Dictionary = {}
## GLB cache: kind -> PackedScene (loaded once)
var _model_cache: Dictionary = {}
const MODEL_DIR := "res://assets/models/"
## Per-kind scale for mobile readability (citadel landmark larger)
const MODEL_SCALE := {
	"citadel": 1.72,
	"tower": 0.95,
	"spy_tower": 0.9,
	"gate": 0.95,
	"barracks": 0.98,
	"market": 1.0,
	"storehouse": 0.94,
	"academy": 0.9,
	"lumber": 0.82,
	"farm": 0.82,
	"military_tent": 0.78,
	"well": 0.75,
	"gold_mine": 0.85,
	"silver_mine": 0.85,
	"iron_mine": 0.85,
}
## Fallback filename if kind name differs on disk
const MODEL_ALIAS := {
	"mine": "iron_mine",
}

func _ready() -> void:
	PersiaBackend.request_completed.connect(_on_backend_request_completed)
	PersiaBackend.request_failed.connect(_on_backend_request_failed)
	_preload_common_models()
	_build_world()
	_build_camera()
	_build_hud()
	_setup_build_slots()
	if not _load_city():
		_spawn_initial_city()
	_save_city()
	tree_exiting.connect(_save_city)
	_refresh_hud()
	set_process(true)

func _preload_common_models() -> void:
	# Warm cache for buildings used in the opening city (avoids hitch on first spawn)
	for k in ["citadel", "barracks", "tower", "storehouse", "market", "gate", "lumber", "farm", "well", "iron_mine", "silver_mine", "gold_mine"]:
		_get_cached_model(k)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= 5.0:
		elapsed = 0.0
		for b in buildings:
			if not is_instance_valid(b):
				continue
			match str(b.get_meta("kind", "")):
				"lumber": wood += int(b.get_meta("level", 1)) * 3
				"farm": food += int(b.get_meta("level", 1)) * 3
				"well": water += int(b.get_meta("level", 1)) * 2
				"iron_mine": iron += int(b.get_meta("level", 1)) * 2
				"gold_mine": rare_gold += int(b.get_meta("level", 1))
				"silver_mine": silver += int(b.get_meta("level", 1)) * 2
		_refresh_hud()
	if training_queue_units > 0 and training_queue_remaining_seconds > 0:
		training_queue_remaining_seconds = maxf(0.0, training_queue_remaining_seconds - delta)
		if training_queue_remaining_seconds <= 0.0:
			_complete_training_queue()
			status_label.text = "آموزش نیروهای صف کامل شد."
			_refresh_hud()
			_save_city()
	_refresh_hud()
	autosave_elapsed += delta
	if autosave_elapsed >= AUTOSAVE_INTERVAL_SECONDS:
		autosave_elapsed = 0.0
		_save_city()

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#40515a")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#b8c0c2")
	e.ambient_light_energy = 0.52
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.92
	# GL Compatibility is the Android renderer; SSAO is disabled for consistent mobile performance.
	e.ssao_enabled = false
	e.glow_enabled = false
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -34, 0)
	sun.light_color = Color("#fff1dc")
	sun.light_energy = 0.92
	sun.shadow_enabled = true
	add_child(sun)
	_box(self, Vector3(-3, -0.55, 3), Vector3(110, 1, 110), Color("#59644f"), "Terrain")
	_box(self, Vector3(5, -0.015, -5), Vector3(30, 0.12, 30), Color("#827d70"), "Courtyard")
	_box(self, Vector3(5, 0.055, -5), Vector3(25, 0.08, 25), Color("#a39b89"), "Paving")
	_box(self, Vector3(5, 0.18, 2.5), Vector3(5.2, 0.06, 3.0), Color("#3a7d8a"), "Howz")
	_box(self, Vector3(5, 0.22, 2.5), Vector3(5.6, 0.04, 3.4), Color("#c4ad83"), "HowzRim")
	_box(self, Vector3(-21, 0.02, 0), Vector3(16, 0.14, 31), Color("#75664f"), "WestDistrict")
	_box(self, Vector3(4, 0.02, 20), Vector3(37, 0.14, 15), Color("#786a55"), "FrontDistrict")
	_make_wall_ring()

func _make_wall_ring() -> void:
	var wall_root := Node3D.new()
	wall_root.name = "CastleWalls"
	add_child(wall_root)
	var c := Vector3(5, 0, -5)
	var half := 12.0
	var wall_color := Color("#a87955") if castle_level <= 5 else (Color("#8d8170") if castle_level <= 10 else (Color("#b0a58f") if castle_level <= 15 else (Color("#d0c5ae") if castle_level <= 20 else (Color("#b7b7a6") if castle_level <= 25 else Color("#d8c69e")))))
	var trim_color := Color("#70503b") if castle_level <= 5 else (Color("#77736a") if castle_level <= 15 else Color("#23858a"))
	var wall_height := 2.0 + float(castle_level) * 0.075
	var wall_width := 1.15 + float(castle_level) * 0.012
	_box(wall_root, c + Vector3(0, wall_height * 0.5, -half), Vector3(half * 2 + 2, wall_height, wall_width), wall_color, "WallN")
	_box(wall_root, c + Vector3(0, wall_height * 0.5, half), Vector3(half * 2 + 2, wall_height, wall_width), wall_color, "WallS")
	_box(wall_root, c + Vector3(-half, wall_height * 0.5, 0), Vector3(wall_width, wall_height, half * 2), wall_color, "WallW")
	_box(wall_root, c + Vector3(half, wall_height * 0.5, 0), Vector3(wall_width, wall_height, half * 2), wall_color, "WallE")
	# Repeating merlons and stone bands make the wall silhouette visibly evolve by castle tier.
	var merlon_count := 8 + int(castle_level / 3)
	for i in range(merlon_count):
		var t := -half + 1.4 + float(i) * ((half * 2 - 2.8) / maxf(1.0, float(merlon_count - 1)))
		for side in [-1.0, 1.0]:
			_box(wall_root, c + Vector3(t, wall_height + 0.22, side * half), Vector3(0.62, 0.48, wall_width + 0.12), trim_color, "WallMerlon")
			_box(wall_root, c + Vector3(side * half, wall_height + 0.22, t), Vector3(wall_width + 0.12, 0.48, 0.62), trim_color, "WallMerlon")
	for corner in [Vector3(-half, 0, -half), Vector3(half, 0, -half), Vector3(-half, 0, half), Vector3(half, 0, half)]:
		var tower_height := wall_height + 1.25 + float(castle_level) * 0.035
		_cylinder(wall_root, c + corner + Vector3(0, tower_height * 0.5, 0), 1.05 + float(castle_level) * 0.012, tower_height, wall_color, 16)
		_cylinder(wall_root, c + corner + Vector3(0, tower_height + 0.12, 0), 1.18, 0.24, trim_color, 16)
		_dome(wall_root, c + corner + Vector3(0, tower_height + 0.85, 0), 0.82, TURQUOISE if castle_level >= 16 else trim_color)
		if castle_level >= 21:
			_cylinder(wall_root, c + corner + Vector3(0, tower_height * 0.62, 0), 1.12, 0.18, GOLD, 16)
	_box(wall_root, c + Vector3(0, wall_height * 0.5, half), Vector3(4.6, wall_height + 0.2, 2.0), trim_color, "MainGate")
	_box(wall_root, c + Vector3(0, wall_height * 0.42, half + 0.72), Vector3(2.2, wall_height * 0.84, 0.18), DARK, "GateDoor")
	_box(wall_root, c + Vector3(0, wall_height + 0.32, half), Vector3(5.0, 0.24, 2.2), wall_color.lightened(0.12), "GateCrown")
	if castle_level >= 16:
		_box(wall_root, c + Vector3(0, wall_height * 0.72, half + 0.86), Vector3(2.5, 0.12, 0.08), GOLD, "GateRoyalBand")

func set_castle_level(value: int) -> void:
	castle_level = clampi(value, 1, RULES.MAX_CASTLE_LEVEL)
	for child in get_children():
		if child.name == "CastleWalls":
			child.queue_free()
	_make_wall_ring()
	_refresh_build_slots()
	_save_city()

func _build_camera() -> void:
	camera_pivot = Node3D.new()
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 24, 39)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 30.0
	camera.far = 220.0
	camera_pivot.add_child(camera)
	camera.look_at(Vector3(-3, 0, 3), Vector3.UP)
	camera.make_current()

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(root)
	var top := PanelContainer.new()
	top.anchor_left = 0.015
	top.anchor_right = 0.985
	top.anchor_top = 0.015
	top.anchor_bottom = 0.1
	root.add_child(top)
	var row := HBoxContainer.new()
	top.add_child(row)
	var title := Label.new()
	title.text = "فرمانروایی پارس"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	resource_label = Label.new()
	resource_label.add_theme_font_size_override("font_size", 15)
	row.add_child(resource_label)
	account_button = Button.new()
	account_button.text = "ورود / ثبت‌نام"
	account_button.pressed.connect(_open_account_popup)
	row.add_child(account_button)
	cards_button = Button.new()
	cards_button.text = "کارت رایگان"
	cards_button.pressed.connect(_claim_free_cards)
	cards_button.disabled = true
	row.add_child(cards_button)
	var map_button := Button.new()
	map_button.text = "نقشه جهان"
	map_button.pressed.connect(_open_world_map)
	row.add_child(map_button)
	status_label = Label.new()
	status_label.text = "زمین را بکشید. جای خالی را لمس کنید."
	status_label.anchor_top = 0.9
	status_label.anchor_bottom = 0.98
	status_label.anchor_left = 0.02
	status_label.anchor_right = 0.98
	root.add_child(status_label)
	world_map_overlay = preload("res://scripts/world_map_overlay.gd").new()
	world_map_overlay.action_requested.connect(_on_world_map_action)
	add_child(world_map_overlay)

func _open_account_popup() -> void:
	if account_popup == null:
		account_popup = PopupPanel.new()
		var panel := VBoxContainer.new()
		panel.custom_minimum_size = Vector2(340, 280)
		panel.add_theme_constant_override("separation", 10)
		account_popup.add_child(panel)
		var heading := Label.new()
		heading.text = "حساب کاربری Persia Strategy"
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(heading)
		account_server_input = LineEdit.new()
		account_server_input.placeholder_text = "نشانی سرور HTTPS"
		var settings := ConfigFile.new()
		if settings.load("user://persia_settings.cfg") == OK:
			account_server_input.text = str(settings.get_value("network", "api_base_url", ""))
		if PersiaBackend.is_configured():
			account_server_input.text = PersiaBackend.base_url
		panel.add_child(account_server_input)
		account_email_input = LineEdit.new()
		account_email_input.placeholder_text = "ایمیل"
		account_email_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
		panel.add_child(account_email_input)
		account_password_input = LineEdit.new()
		account_password_input.placeholder_text = "رمز عبور (حداقل ۱۰ نویسه)"
		account_password_input.secret = true
		panel.add_child(account_password_input)
		var actions := HBoxContainer.new()
		panel.add_child(actions)
		var login_button := Button.new()
		login_button.text = "ورود"
		login_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		login_button.pressed.connect(_submit_account_login)
		actions.add_child(login_button)
		var register_button := Button.new()
		register_button.text = "ثبت‌نام"
		register_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		register_button.pressed.connect(_submit_account_registration)
		actions.add_child(register_button)
		var hint := Label.new()
		hint.text = "ارتباط امن نیازمند نشانی HTTPS سرور است."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		panel.add_child(hint)
		add_child(account_popup)
	if not PersiaBackend.is_configured():
		status_label.text = "نشانی HTTPS سرور را وارد کنید."
	account_popup.popup_centered(Vector2i(380, 250))

func _configure_api_from_form() -> bool:
	var candidate := account_server_input.text.strip_edges() if account_server_input else ""
	if candidate.is_empty() and PersiaBackend.is_configured():
		candidate = PersiaBackend.base_url
	if not PersiaBackend.configure(candidate):
		status_label.text = "نشانی معتبر HTTPS سرور را وارد کنید."
		return false
	var settings := ConfigFile.new()
	settings.set_value("network", "api_base_url", candidate)
	var save_error := settings.save("user://persia_settings.cfg")
	if save_error != OK:
		status_label.text = "نشانی سرور تنظیم شد، اما ذخیره تنظیمات انجام نشد."
	return true

func _submit_account_login() -> void:
	if account_email_input == null or account_password_input == null:
		return
	if not _configure_api_from_form():
		return
	auth_request_id = PersiaBackend.login(account_email_input.text, account_password_input.text)
	if auth_request_id > 0:
		status_label.text = "در حال ورود به حساب..."

func _submit_account_registration() -> void:
	if account_email_input == null or account_password_input == null:
		return
	if not _configure_api_from_form():
		return
	auth_request_id = PersiaBackend.register_account(account_email_input.text, account_password_input.text)
	if auth_request_id > 0:
		status_label.text = "در حال ساخت حساب..."

func _on_backend_request_completed(request_id: int, http_status: int, payload: Variant) -> void:
	if request_id == auth_request_id:
		auth_request_id = 0
		if http_status < 200 or http_status >= 300:
			status_label.text = "ورود/ثبت‌نام ناموفق بود؛ کد پاسخ: %d" % http_status
			return
		if account_password_input:
			account_password_input.clear()
		if account_popup:
			account_popup.hide()
		if account_button:
			account_button.text = "حساب متصل"
		if cards_button:
			cards_button.disabled = false
		status_label.text = "حساب متصل شد؛ در حال دریافت وضعیت بازیکن..."
		state_request_id = PersiaBackend.refresh_player_state()
		return
	if request_id == state_request_id:
		state_request_id = 0
		if http_status < 200 or http_status >= 300 or not (payload is Dictionary):
			status_label.text = "دریافت وضعیت بازیکن ناموفق بود؛ کد پاسخ: %d" % http_status
			return
		online_player_state = payload
		var worker_state: Dictionary = payload.get("workers", {})
		set_castle_level(int(worker_state.get("castle_level", 1)))
		var free_card: Dictionary = payload.get("daily_free_gold_card", {})
		if cards_button:
			cards_button.disabled = not bool(free_card.get("available", false))
		var vip: Dictionary = payload.get("vip", {})
		var resources: Dictionary = payload.get("resources", {})
		status_label.text = "اطلاعات آنلاین دریافت شد | VIP %d | چوب %d | سنگ %d | سکه %d" % [
			int(vip.get("level", 0)), int(resources.get("wood", 0)),
			int(resources.get("stone", 0)), int(resources.get("coins", 0))
		]
		city_layout_request_id = PersiaBackend.get_city_layout()
		return
	if request_id == city_layout_request_id:
		city_layout_request_id = 0
		if http_status < 200 or http_status >= 300 or not (payload is Dictionary):
			status_label.text = "دریافت چیدمان آنلاین ناموفق بود؛ ذخیره محلی حفظ شد (%d)." % http_status
			return
		var server_buildings: Variant = payload.get("buildings", [])
		if not (server_buildings is Array):
			status_label.text = "ساختار چیدمان دریافتی از سرور معتبر نیست؛ ذخیره محلی حفظ شد."
			return
		if server_buildings.is_empty():
			city_layout_save_request_id = PersiaBackend.save_city_layout(_current_city_layout())
			if city_layout_save_request_id == 0:
				status_label.text = "ارسال چیدمان اولیه شهر به سرور آغاز نشد."
			return
		if not _apply_server_city_layout(server_buildings):
			status_label.text = "چیدمان سرور قابل بازیابی نبود؛ ذخیره محلی حفظ شد."
			return
		city_sync_ready = true
		_begin_daily_login_claim()
		return
	if request_id == city_layout_save_request_id:
		city_layout_save_request_id = 0
		if http_status >= 200 and http_status < 300:
			city_sync_ready = true
			status_label.text += " | چیدمان شهر در حساب ذخیره شد."
			_begin_daily_login_claim()
		else:
			status_label.text += " | ذخیره چیدمان آنلاین ناموفق بود (%d)." % http_status
		return
	if request_id == daily_login_request_id:
		daily_login_request_id = 0
		if http_status >= 200 and http_status < 300 and payload is Dictionary:
			var awarded := int(payload.get("vip_points_awarded", 0))
			status_label.text += " | پاداش ورود امروز: %d امتیاز VIP" % awarded
		else:
			status_label.text = "وضعیت آنلاین دریافت شد؛ ثبت پاداش ورود انجام نشد (%d)." % http_status
		return
	if request_id == cards_request_id:
		cards_request_id = 0
		if http_status >= 200 and http_status < 300 and payload is Dictionary:
			if cards_button:
				cards_button.disabled = true
			var rewards: Dictionary = payload.get("rewards", {})
			status_label.text = "کارت روزانه دریافت شد: %d طلایی و %d نقره‌ای." % [
				int(rewards.get("gold_commander_card", 0)),
				int(rewards.get("silver_commander_card", 0))
			]
		else:
			status_label.text = "کارت رایگان فعلاً قابل دریافت نیست؛ کد پاسخ: %d" % http_status

func _on_backend_request_failed(request_id: int, reason: String) -> void:
	if request_id == auth_request_id:
		auth_request_id = 0
	elif request_id == state_request_id:
		state_request_id = 0
	elif request_id == daily_login_request_id:
		daily_login_request_id = 0
	elif request_id == cards_request_id:
		cards_request_id = 0
	elif request_id == city_layout_request_id:
		city_layout_request_id = 0
	elif request_id == city_layout_save_request_id:
		city_layout_save_request_id = 0
	status_label.text = "ارتباط با سرور ناموفق بود: " + reason

func _begin_daily_login_claim() -> void:
	daily_login_request_id = PersiaBackend.claim_daily_login()

func _claim_free_cards() -> void:
	if not PersiaBackend.is_authenticated():
		status_label.text = "برای دریافت کارت رایگان ابتدا وارد حساب شوید."
		return
	var unique_key := "free-card-" + str(Time.get_unix_time_from_system()) + "-" + str(randi())
	cards_request_id = PersiaBackend.claim_free_commander_cards(unique_key)
	if cards_request_id > 0:
		status_label.text = "در حال بررسی زمان دریافت کارت از سرور..."

func _open_world_map() -> void:
	if world_map_overlay:
		world_map_overlay.show_map()

func _on_world_map_action(target_type: String, target_id: String, action: String) -> void:
	var action_name := "حمله" if action == "attack" else ("رالی" if action == "rally" else "جاسوسی")
	status_label.text = "%s برای %s انتخاب شد؛ اجرای مأموریت پس از اتصال سرور فعال می‌شود." % [action_name, target_id]

func _setup_build_slots() -> void:
	# 32 fixed plots: 5 farms, 5 lumberyards, 7 military tents, and 15 mines.
	var slots: Array[Vector3] = []
	var slot_kinds: Array[String] = []
	# Farms and lumberyards occupy the west district.
	for i in range(5):
		slots.append(Vector3(-22, 0, -14.0 + float(i) * 7.0))
		slot_kinds.append("farm")
	for i in range(5):
		slots.append(Vector3(-29, 0, -14.0 + float(i) * 7.0))
		slot_kinds.append("lumber")
	# Seven military tent plots unlock in order from castle level 6 through 12.
	for i in range(7):
		slots.append(Vector3(-16.0 + float(i) * 5.0, 0, 24))
		slot_kinds.append("military_tent")
	# Three mining rows, five plots per resource type.
	for mine_kind in ["gold_mine", "silver_mine", "iron_mine"]:
		var column := 22.0 if mine_kind == "gold_mine" else (27.0 if mine_kind == "silver_mine" else 32.0)
		for i in range(5):
			slots.append(Vector3(column, 0, -14.0 + float(i) * 7.0))
			slot_kinds.append(mine_kind)
	for i in range(slots.size()):
		var pos: Vector3 = slots[i]
		build_slot_positions.append(pos)
		build_slot_kinds.append(slot_kinds[i])
		var m := Node3D.new()
		m.position = pos + Vector3(0, 0.1, 0)
		add_child(m)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_box(m, Vector3(sx * 1.5, 0, sz * 1.5), Vector3(0.4, 0.1, 0.4), Color("#817765"), "Corner")
		slot_markers.append(m)
	_refresh_build_slots()

func _building_near(pos: Vector3, r: float) -> bool:
	for b in buildings:
		if is_instance_valid(b) and Vector2(b.position.x - pos.x, b.position.z - pos.z).length() < r:
			return true
	return false

func _refresh_build_slots() -> void:
	var tent_number := 0
	for i in range(build_slot_positions.size()):
		var slot_unlocked := true
		if build_slot_kinds[i] == "military_tent":
			tent_number += 1
			slot_unlocked = RULES.is_military_tent_unlocked(castle_level, tent_number)
		if i < slot_markers.size() and is_instance_valid(slot_markers[i]):
			slot_markers[i].visible = slot_unlocked and not _building_near(build_slot_positions[i], 2.7)

func _spawn_initial_city() -> void:
	# Fixed landmark buildings never move; only the outer castle wall changes with castle level.
	_create_building("citadel", Vector3(5, 0, -8), 1)
	_create_building("barracks", Vector3(13, 0, -2), 1)
	_create_building("tower", Vector3(-3, 0, -2), 1)
	_create_building("spy_tower", Vector3(-3, 0, -12), 1)
	_create_building("storehouse", Vector3(13, 0, -12), 1)
	_create_building("market", Vector3(1, 0, 3), 1)
	_create_building("gate", Vector3(5, 0, 8), 1)
	_create_building("academy", Vector3(9, 0, 3), 1)
	_create_building("well", Vector3(-3, 0, 3), 1)
	_create_building("commanders_hall", Vector3(-5, 0, -6), 1)
	_create_building("hospital", Vector3(-5, 0, 5), 1)
	_create_building("siege_workshop", Vector3(13, 0, 5), 1)
	_create_building("alliance_hall", Vector3(9, 0, -15), 1)
	# All 32 production plots start empty; existing saved mines are restored in place.
	for i in range(6):
		soldiers.append(_make_soldier(Vector3(2.0 + float(i) * 0.45, 0, 1.0)))
	for i in range(6):
		soldiers.append(_make_soldier(Vector3(2.0 + float(i) * 0.45, 0, 1.0)))

func _create_building(kind: String, pos: Vector3, level: int, gold_mine_slot: int = 0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.set_meta("kind", kind)
	root.set_meta("level", level)
	if kind in ["gold_mine", "silver_mine", "iron_mine"] and gold_mine_slot >= 1 and gold_mine_slot <= 5:
		root.set_meta("slot", gold_mine_slot)
		root.set_meta("mine_type", kind)
	add_child(root)
	buildings.append(root)
	_building_model(root, kind, level)
	_refresh_build_slots()
	return root

func _resolve_model_path(kind: String) -> String:
	var key := str(MODEL_ALIAS.get(kind, kind))
	return MODEL_DIR + key + ".glb"

func _get_cached_model(kind: String) -> PackedScene:
	var key := str(MODEL_ALIAS.get(kind, kind))
	if _model_cache.has(key):
		return _model_cache[key]
	var path := MODEL_DIR + key + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed != null:
		_model_cache[key] = packed
	return packed

func _model_scale_for(kind: String) -> float:
	return float(MODEL_SCALE.get(kind, 0.82))

func _building_model(root: Node3D, kind: String, level: int) -> void:
	# 1) Try cached GLB (one disk load per kind for the whole session)
	var packed := _get_cached_model(kind)
	if packed != null:
		var inst := packed.instantiate() as Node3D
		if inst != null:
			var s := _model_scale_for(kind)
			s *= 1.0 + minf(0.21, float(level - 1) * 0.012)
			inst.scale = Vector3.ONE * s
			inst.position = Vector3(0, 0.02, 0)
			root.add_child(inst)
			_add_level_details(root, kind, level, s)
			return
	# 2) Dedicated transparent isometric building sprite; keep the root selectable in 3D.
	var sprite_path := "res://assets/buildings/" + kind + ".svg"
	if ResourceLoader.exists(sprite_path):
		var texture := load(sprite_path) as Texture2D
		if texture != null:
			var sprite := Sprite3D.new()
			sprite.texture = texture
			sprite.pixel_size = 0.0045
			sprite.scale = Vector3.ONE * _model_scale_for(kind)
			# The artwork's visible ground contact is near y=968 in its 1024px canvas.
			# Lift each billboard by its own scaled half-height so its feet sit on the courtyard,
			# rather than clipping through the ground or floating at a shared fixed height.
			sprite.position = Vector3(0, 2.06 * sprite.scale.y, 0)
			sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
			sprite.shaded = false
			root.add_child(sprite)
			return
	# 3) Procedural fallback if neither GLB nor dedicated art is present.
	var h := 1.0 + float(level) * 0.045
	var fp := 2.2 + float(level) * 0.025
	var adobe_tier := Color("#ad7850")
	var royal_tier := Color("#d0c4a4")
	var tier := WOOD if level <= 3 else (WOOD_LIGHT if level <= 6 else (adobe_tier if level <= 8 else (STONE if level <= 11 else (STONE_LIGHT if level <= 13 else royal_tier))))
	_box(root, Vector3(0, 0.12, 0), Vector3(fp, 0.24, fp), Color("#75664f"), "Found")
	match kind:
		"citadel":
			var wh := 1.55 * h
			_box(root, Vector3(0, wh * 0.5, 0), Vector3(3.6, wh, 3.6), tier, "Keep")
			for corner in [Vector3(-1.55,0,-1.55), Vector3(1.55,0,-1.55), Vector3(-1.55,0,1.55), Vector3(1.55,0,1.55)]:
				_cylinder(root, corner + Vector3(0, wh * 0.55, 0), 0.55, wh * 1.1, STONE_LIGHT, 12)
				_dome(root, corner + Vector3(0, wh * 1.15, 0), 0.48, TURQUOISE)
			_box(root, Vector3(0, 0.55, 2.05), Vector3(1.8, 1.1, 0.55), tier.lightened(0.08), "Iwan")
			_box(root, Vector3(-2.4, wh * 0.4, 0), Vector3(1.4, wh * 0.75, 2.4), tier, "WingL")
			_box(root, Vector3(2.4, wh * 0.4, 0), Vector3(1.4, wh * 0.75, 2.4), tier, "WingR")
			_dome(root, Vector3(0, wh + 1.0, 0), 1.0, TURQUOISE)
		"barracks":
			_box(root, Vector3(0, 0.75 * h, 0), Vector3(fp * 1.15, 1.35 * h, fp * 0.85), tier, "Hall")
			_roof(root, Vector3(0, 1.55 * h, 0), fp * 1.25, fp * 0.95, TURQUOISE)
			_box(root, Vector3(-fp * 0.55, 0.7 * h, 0.2), Vector3(0.12, 1.1 * h, 0.12), WOOD, "Rack")
		"tower":
			_cylinder(root, Vector3(0, 1.4 * h, 0), 0.55, 2.6 * h, tier, 14)
			_dome(root, Vector3(0, 2.8 * h, 0), 0.55, TURQUOISE)
		"gate":
			_box(root, Vector3(-1.1, 1.1 * h, 0), Vector3(1.0, 2.0 * h, fp * 0.7), tier, "GL")
			_box(root, Vector3(1.1, 1.1 * h, 0), Vector3(1.0, 2.0 * h, fp * 0.7), tier, "GR")
			_box(root, Vector3(0, 0.85 * h, 0.2), Vector3(1.2, 1.5 * h, 0.15), DARK, "Door")
			_dome(root, Vector3(-1.1, 2.7 * h, 0), 0.32, TURQUOISE)
			_dome(root, Vector3(1.1, 2.7 * h, 0), 0.32, TURQUOISE)
		"market":
			_box(root, Vector3(0, 0.15, 0), Vector3(fp * 1.2, 0.25, fp), STONE_LIGHT, "Plat")
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_cylinder(root, Vector3(sx * 0.7, 0.85 * h, sz * 0.55), 0.12, 1.4 * h, STONE_LIGHT, 8)
			_roof(root, Vector3(0, 1.7 * h, 0), fp * 1.3, fp * 1.1, TURQUOISE)
		"storehouse":
			_box(root, Vector3(0, 0.75 * h, 0), Vector3(fp, 1.3 * h, fp * 0.95), tier, "Body")
			_box(root, Vector3(0, 1.5 * h, 0), Vector3(fp * 1.05, 0.2, fp), Color("#6b4a32"), "Roof")
		_:
			_box(root, Vector3(0, 0.55 * h, 0), Vector3(fp * 0.85, 0.9 * h, fp * 0.85), tier, "Body")
			_box(root, Vector3(0, 1.1 * h, 0), Vector3(fp * 0.5, 0.2, fp * 0.5), WOOD_LIGHT, "Top")


func _add_level_details(root: Node3D, kind: String, level: int, s: float) -> void:
	# Five distinct visual eras across the 18 upgrade levels.
	var timber := Color("#785039")
	var adobe := Color("#ad7850")
	var limestone := Color("#c4b99f")
	var turquoise := Color("#23858a")
	var gold := Color("#c79a4d")
	var footprint := 2.35 * s
	var finished_wood := Color("#b58a59")
	var era_color := timber if level <= 3 else (finished_wood if level <= 6 else (adobe if level <= 8 else (limestone if level <= 11 else (turquoise if level <= 13 else gold))))
	_box(root, Vector3(0, 0.22 * s, 0), Vector3(footprint * 2.15, 0.22 * s, footprint * 1.9), era_color, "UpgradePlinth")
	if level <= 3:
		for side in [-1.0, 1.0]:
			_box(root, Vector3(side * footprint * 0.82, 0.48 * s, 0), Vector3(0.12 * s, 0.16 * s, footprint * 1.55), timber, "TimberBrace")
	elif level <= 6:
		_box(root, Vector3(0, 0.72 * s, footprint * 0.82), Vector3(footprint * 1.7, 0.14 * s, 0.12 * s), gold.darkened(0.25), "CarvedWoodBeam")
		for side in [-1.0, 1.0]:
			_box(root, Vector3(side * footprint * 0.82, 0.48 * s, 0), Vector3(0.18 * s, 0.34 * s, footprint * 1.6), timber, "TimberColumn")
	elif level <= 8:
		_box(root, Vector3(0, 0.66 * s, footprint * 0.86), Vector3(footprint * 1.75, 0.2 * s, 0.14 * s), adobe.lightened(0.12), "AdobeCourse")
		for side in [-1.0, 1.0]:
			_box(root, Vector3(side * footprint * 0.9, 0.82 * s, 0), Vector3(0.2 * s, 1.1 * s, 0.2 * s), adobe, "AdobePier")
	elif level <= 11:
		_box(root, Vector3(0, 0.82 * s, footprint * 0.9), Vector3(footprint * 1.8, 0.16 * s, 0.16 * s), limestone, "StoneCornice")
		for side in [-1.0, 1.0]:
			_box(root, Vector3(side * footprint * 0.9, 1.0 * s, 0), Vector3(0.24 * s, 1.5 * s, 0.24 * s), limestone, "StonePilaster")
	elif level <= 13:
		_box(root, Vector3(0, 1.15 * s, footprint * 0.92), Vector3(footprint * 1.85, 0.24 * s, 0.12 * s), turquoise, "GlazedTileBand")
		_box(root, Vector3(0, 0.42 * s, 0), Vector3(footprint * 2.18, 0.1 * s, footprint * 1.95), gold, "GoldInlayBase")
	else:
		_box(root, Vector3(0, 1.35 * s, footprint * 0.94), Vector3(footprint * 1.9, 0.3 * s, 0.16 * s), turquoise, "RoyalTileFrieze")
		_box(root, Vector3(0, 0.42 * s, 0), Vector3(footprint * 2.22, 0.13 * s, footprint * 1.98), gold, "RoyalGoldFoundation")
		for side in [-1.0, 1.0]:
			_cylinder(root, Vector3(side * footprint * 0.88, 2.0 * s, 0), 0.16 * s, 2.8 * s, gold, 10)
			_dome(root, Vector3(side * footprint * 0.88, 3.45 * s, 0), 0.23 * s, turquoise)

func _make_soldier(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	_box(n, Vector3(0, 0.45, 0), Vector3(0.35, 0.9, 0.35), Color("#5a6a4a"), "Body")
	_box(n, Vector3(0, 0.95, 0), Vector3(0.28, 0.28, 0.28), Color("#c4a56a"), "Head")
	return n

func _refresh_hud() -> void:
	if resource_label:
		var queue_text := " | صف آموزش: %d/%d ثانیه" % [int(ceil(training_queue_remaining_seconds)), _training_queue_capacity()] if training_queue_units > 0 else ""
		resource_label.text = "چوب %d | سنگ %d | غذا %d | آب %d | آهن %d | سکه %d | نیرو %d%s" % [wood, stone, food, water, iron, coins, troops, queue_text]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			drag_active = true
			drag_last = st.position
		else:
			drag_active = false
			_try_select(st.position)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if camera_pivot:
			camera_pivot.position.x -= sd.relative.x * 0.04
			camera_pivot.position.z -= sd.relative.y * 0.04
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				drag_active = true
				drag_last = mb.position
			else:
				drag_active = false
				_try_select(mb.position)
	elif event is InputEventMouseMotion and drag_active:
		var mm := event as InputEventMouseMotion
		if camera_pivot:
			camera_pivot.position.x -= mm.relative.x * 0.04
			camera_pivot.position.z -= mm.relative.y * 0.04

func _try_select(screen_pos: Vector2) -> void:
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.001:
		return
	var t := -from.y / dir.y
	var hit := from + dir * t
	# Buildings take priority over empty construction plots.
	for building in buildings:
		if not is_instance_valid(building):
			continue
		var radius := 2.8 if str(building.get_meta("kind", "")) == "citadel" else 1.9
		if Vector2(hit.x - building.position.x, hit.z - building.position.z).length() < radius:
			selected_building = building
			if str(building.get_meta("kind", "")) == "military_tent":
				_show_tent_menu(building)
				return
			var selected_kind := str(building.get_meta("kind", ""))
			if selected_kind in ["farm", "lumber", "gold_mine", "silver_mine", "iron_mine"]:
				_show_upgrade_menu(building)
			else:
				var fixed_data: Dictionary = BUILDING_COSTS.get(selected_kind, {})
				var fixed_name := str(fixed_data.get("name", "ساختمان"))
				status_label.text = "%s داخل قلعه ثابت است؛ ظاهر آن با ارتقای قلعه تغییر نمی‌کند و فقط دیوارهای قلعه ارتقا می‌یابند." % fixed_name
			return
	for pos in build_slot_positions:
		if Vector2(hit.x - pos.x, hit.z - pos.z).length() < 2.0 and not _building_near(pos, 2.5):
			_show_build_menu(pos)
			return

func _gold_mine_count() -> int:
	var count := 0
	for building in buildings:
		if is_instance_valid(building) and str(building.get_meta("kind", "")) == "gold_mine":
			count += 1
	return count

func _is_player_placeable(kind: String) -> bool:
	return kind in ["farm", "lumber", "military_tent", "gold_mine", "silver_mine", "iron_mine"]

func _show_build_menu(pos: Vector3) -> void:
	if PersiaBackend.is_authenticated():
		status_label.text = "ساخت آنلاین تا ثبت هزینه‌ها و API رسمی ساخت در سرور فعال نمی‌شود؛ منابع حساب شما دست‌نخورده می‌مانند."
		return
	selected_plot = pos
	has_selected_plot = true
	var menu := PopupMenu.new()
	var kinds: Array[String] = []
	var plot_kind := ""
	var plot_index := -1
	for i in range(build_slot_positions.size()):
		if build_slot_positions[i].distance_to(pos) < 0.1:
			plot_kind = build_slot_kinds[i]
			plot_index = i
			break
	if plot_kind == "military_tent":
		var tent_number := 0
		for i in range(plot_index + 1):
			if build_slot_kinds[i] == "military_tent":
				tent_number += 1
		if not RULES.is_military_tent_unlocked(castle_level, tent_number):
			status_label.text = "این چادر در سطح %d قلعه آزاد می‌شود." % (RULES.MILITARY_TENT_FIRST_UNLOCK_CASTLE_LEVEL + tent_number - 1)
			return
	if plot_kind.is_empty():
		status_label.text = "نوع این زمین مشخص نیست؛ ساخت‌وساز انجام نشد."
		return
	for kind in BUILDING_COSTS.keys():
		if str(kind) != plot_kind or not _is_player_placeable(str(kind)):
			continue
		kinds.append(str(kind))
		var data: Dictionary = BUILDING_COSTS[kind]
		menu.add_item("%s  |  چوب %d، سنگ %d" % [data.name, data.wood, data.stone], kinds.size() - 1)
	menu.id_pressed.connect(func(id: int):
		if id < 0 or id >= kinds.size():
			return
		var kind := kinds[id]
		var cost: Dictionary = BUILDING_COSTS[kind]
		if wood < int(cost.wood) or stone < int(cost.stone):
			status_label.text = "منابع کافی برای ساخت این بنا ندارید."
			return
		wood -= int(cost.wood)
		stone -= int(cost.stone)
		var mine_slot := 0
		if kind in ["gold_mine", "silver_mine", "iron_mine"]:
			for i in range(plot_index + 1):
				if build_slot_kinds[i] == kind:
					mine_slot += 1
		_create_building(kind, selected_plot, 1, mine_slot)
		status_label.text = "%s ساخته شد." % str(cost.name)
		_refresh_hud()
		_save_city()
	)
	add_child(menu)
	menu.popup_centered(Vector2i(520, min(620, 54 * kinds.size())))

func _tent_levels() -> Array[int]:
	var levels: Array[int] = []
	for building in buildings:
		if is_instance_valid(building) and str(building.get_meta("kind", "")) == "military_tent":
			levels.append(int(building.get_meta("level", 1)))
	return levels

func _training_queue_capacity() -> int:
	return RULES.training_queue_capacity(castle_level, _tent_levels())

func _show_tent_menu(tent: Node3D) -> void:
	var level := int(tent.get_meta("level", 1))
	var capacity := _training_queue_capacity()
	status_label.text = "چادر نظامی سطح %d | ظرفیت صف آموزش: %d نفر | ارتقای هر چادر: ۵ نفر ظرفیت بیشتر و ۵ دقیقه کاهش از زمان کل صف" % [level, capacity]
	var menu := PopupMenu.new()
	for troop_level in range(1, 17):
		var unit_seconds := RULES.troop_training_seconds_per_unit(troop_level)
		menu.add_item("انتخاب نیروی سطح %d — %d ثانیه برای هر نفر" % [troop_level, unit_seconds], troop_level)
	menu.add_separator()
	menu.add_item("ارتقای چادر به سطح %d" % (level + 1), 100000)
	menu.id_pressed.connect(func(id: int):
		if id == 100000:
			_show_upgrade_menu(tent)
			return
		if id >= 1 and id <= 16:
			_show_training_amount_menu(id)
	)
	add_child(menu)
	menu.popup_centered(Vector2i(560, 420))

func _complete_training_queue() -> void:
	if training_queue_units <= 0:
		return
	var level_key := str(training_queue_level)
	troops_by_level[level_key] = int(troops_by_level.get(level_key, 0)) + training_queue_units
	troops += training_queue_units
	training_queue_units = 0
	training_queue_remaining_seconds = 0.0
	_save_city()

func _show_training_amount_menu(troop_level: int) -> void:
	if PersiaBackend.is_authenticated():
		status_label.text = "آموزش آنلاین تا اتصال صف آموزش به سرور غیرفعال است."
		return
	if training_queue_units > 0:
		status_label.text = "ابتدا صف آموزش فعلی را تکمیل کنید."
		return
	var capacity := _training_queue_capacity()
	var menu := PopupMenu.new()
	menu.add_item("آموزش ۱ نیرو", 1)
	menu.add_item("آموزش ۱۰ نیرو", 10)
	menu.add_item("آموزش حداکثر ظرفیت (%d نفر)" % capacity, capacity)
	menu.id_pressed.connect(func(amount_id: int):
		var amount := mini(amount_id, capacity)
		if amount <= 0:
			return
		training_queue_level = troop_level
		training_queue_units = amount
		training_queue_remaining_seconds = RULES.training_queue_duration_seconds(troop_level, amount, _tent_levels())
		if training_queue_remaining_seconds == 0:
			_complete_training_queue()
			status_label.text = "آموزش نیروهای سطح %d کامل شد." % troop_level
		else:
			status_label.text = "صف آموزش %d نیروی سطح %d آغاز شد؛ زمان کل پس از تخفیف چادرها: %d ثانیه." % [amount, troop_level, int(ceil(training_queue_remaining_seconds))]
		_refresh_hud()
		_save_city()
	)
	add_child(menu)
	menu.popup_centered(Vector2i(500, 180))

func _show_upgrade_menu(building: Node3D) -> void:
	var selected_kind := str(building.get_meta("kind", ""))
	if not _is_player_placeable(selected_kind) and selected_kind != "gold_mine":
		status_label.text = "این ساختمان از ابتدا در شهر قرار دارد؛ فقط دیوارهای قلعه با ارتقای قلعه تغییر ظاهر می‌دهند."
		return
	if PersiaBackend.is_authenticated() and str(building.get_meta("kind", "")) != "gold_mine":

		status_label.text = "ارتقای آنلاین این ساختمان تا تعریف هزینه و زمان رسمی در سرور غیرفعال است."
		return
	var kind := str(building.get_meta("kind", ""))
	var level := int(building.get_meta("level", 1))
	if kind == "military_tent":
		var capacity_gain := RULES.TENT_TRAINING_CAPACITY_PER_UPGRADE
		status_label.text = "چادر نظامی سطح %d؛ ارتقای بعدی ظرفیت صف را %d نفر بیشتر و زمان کل صف را ۵ دقیقه کمتر می‌کند." % [level, capacity_gain]
	if kind == "gold_mine":
		var daily_coins := RULES.gold_mine_daily_coins(level)
		if level >= 16:
			status_label.text = "معدن طلا — سطح ۱۶ — تولید روزانه %d سکه؛ به بالاترین سطح رسیده است." % daily_coins
		else:
			var crystal_cost := RULES.gold_mine_upgrade_crystal_cost(level)
			status_label.text = "معدن طلا — سطح %d — تولید روزانه %d سکه — هزینه ارتقا به سطح %d: %d کریستال. ارتقا پس از تأیید خرید درون‌برنامه‌ای فعال می‌شود." % [level, daily_coins, level + 1, crystal_cost]
		return
	if level >= 18:
		status_label.text = "این ساختمان به بالاترین سطح رسیده است."
		return
	var wood_cost := 70 + level * 35
	var stone_cost := 35 + level * 45
	var menu := PopupMenu.new()
	menu.add_item("ارتقای سطح %d به %d  |  چوب %d، سنگ %d" % [level, level + 1, wood_cost, stone_cost], 0)
	menu.id_pressed.connect(func(_id: int):
		if wood < wood_cost or stone < stone_cost:
			status_label.text = "منابع کافی برای ارتقا ندارید."
			return
		wood -= wood_cost
		stone -= stone_cost
		building.set_meta("level", level + 1)
		for child in building.get_children():
			child.queue_free()
		_building_model(building, kind, level + 1)
		status_label.text = "%s به سطح %d ارتقا یافت." % [str(BUILDING_COSTS.get(kind, {}).get("name", kind)), level + 1]
		_refresh_hud()
		_save_city()
	)
	add_child(menu)
	menu.popup_centered(Vector2i(500, 90))

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, _label: String) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	parent.add_child(mi)

func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, _segments: int = 12) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mi.mesh = mesh
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	parent.add_child(mi)

func _dome(parent: Node3D, pos: Vector3, radius: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 1.4
	mi.mesh = mesh
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	parent.add_child(mi)

func _roof(parent: Node3D, pos: Vector3, w: float, d: float, color: Color) -> void:
	_box(parent, pos, Vector3(w, 0.25, d), color, "Roof")


## Local prototype persistence only. Online accounts and authoritative state must use the backend.
func _save_city() -> void:
	var snapshot := {
		"version": 1,
		"castle_level": castle_level,
		"training": {
			"queue_units": training_queue_units,
			"queue_level": training_queue_level,
			"queue_remaining_seconds": training_queue_remaining_seconds
		},
		"resources": {
			"wood": wood, "stone": stone, "food": food, "water": water,
			"coins": coins, "iron": iron, "silver": silver, "rare_gold": rare_gold,
			"troops": troops,
			"troops_by_level": troops_by_level
		},
		"buildings": []
	}
	for building in buildings:
		if not is_instance_valid(building):
			continue
		var pos: Vector3 = building.position
		var saved_building := {
			"kind": str(building.get_meta("kind", "")),
			"level": int(building.get_meta("level", 1)),
			"position": [pos.x, pos.y, pos.z]
		}
		if saved_building["kind"] in ["gold_mine", "silver_mine", "iron_mine"]:
			saved_building["slot"] = int(building.get_meta("slot", 0))
		snapshot.buildings.append(saved_building)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Persia Strategy: could not open local save file.")
		return
	file.store_string(JSON.stringify(snapshot))
	file.close()
	_sync_city_layout_if_ready()

func _load_city() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("Persia Strategy: local save file could not be read.")
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary) or int(parsed.get("version", 0)) != 1:
		push_warning("Persia Strategy: invalid local save; starting a fresh prototype city.")
		return false
	castle_level = clampi(int(parsed.get("castle_level", castle_level)), 1, RULES.MAX_CASTLE_LEVEL)
	var resources: Variant = parsed.get("resources", {})
	var saved_buildings: Variant = parsed.get("buildings", [])
	if not (resources is Dictionary) or not (saved_buildings is Array) or saved_buildings.size() > MAX_SAVED_BUILDINGS:
		push_warning("Persia Strategy: local save structure is invalid.")
		return false
	for key in ["wood", "stone", "food", "water", "coins", "iron", "silver", "rare_gold", "troops"]:
		if resources.has(key):
			set(key, maxi(0, int(resources[key])))
	if resources.get("troops_by_level", null) is Dictionary:
		troops_by_level = resources["troops_by_level"].duplicate(true)
	else:
		troops_by_level = {"1": troops}
	var training_state: Variant = parsed.get("training", {})
	if training_state is Dictionary:
		training_queue_units = clampi(int(training_state.get("queue_units", 0)), 0, 10000)
		training_queue_level = clampi(int(training_state.get("queue_level", 1)), 1, 100)
		training_queue_remaining_seconds = maxf(0.0, float(training_state.get("queue_remaining_seconds", 0.0)))
		if training_queue_units == 0:
			training_queue_remaining_seconds = 0
	var restored := 0
	var restored_mines := {"gold_mine": 0, "silver_mine": 0, "iron_mine": 0}
	var restored_citadels := 0
	for entry in saved_buildings:
		if not (entry is Dictionary):
			continue
		var kind := str(entry.get("kind", ""))
		var raw_position: Variant = entry.get("position", [])
		if (kind != "citadel" and not BUILDING_COSTS.has(kind)) or not (raw_position is Array) or raw_position.size() != 3:
			continue
		if kind in ["gold_mine", "silver_mine", "iron_mine"] and int(restored_mines[kind]) >= 5:
			continue
		if kind == "citadel" and restored_citadels >= 1:
			continue
		var level := clampi(int(entry.get("level", 1)), 1, 16 if kind == "gold_mine" else 18)
		var pos := Vector3(
			clampf(float(raw_position[0]), -60.0, 60.0),
			clampf(float(raw_position[1]), -5.0, 5.0),
			clampf(float(raw_position[2]), -60.0, 60.0)
		)
		var mine_slot := 0
		if kind in ["gold_mine", "silver_mine", "iron_mine"]:
			mine_slot = int(entry.get("slot", int(restored_mines[kind]) + 1))
		_create_building(kind, pos, level, mine_slot)
		restored += 1
		if kind in ["gold_mine", "silver_mine", "iron_mine"]:
			restored_mines[kind] = int(restored_mines[kind]) + 1
		elif kind == "citadel":
			restored_citadels += 1
	if restored == 0:
		return false
	if restored_citadels == 0:
		_create_building("citadel", Vector3(5, 0, -8), 1)
	_ensure_fixed_landmarks()
	
	_refresh_build_slots()
	return true


## Online layout synchronization. Server layout wins after the first successful fetch;
## an empty new account receives the current local prototype layout once.
func _ensure_fixed_landmarks() -> void:
	# Migrate older local saves by adding newly introduced fixed landmarks once.
	var fixed_layout := {
		"citadel": Vector3(5, 0, -8),
		"barracks": Vector3(13, 0, -2),
		"tower": Vector3(-3, 0, -2),
		"spy_tower": Vector3(-3, 0, -12),
		"storehouse": Vector3(13, 0, -12),
		"market": Vector3(1, 0, 3),
		"gate": Vector3(5, 0, 8),
		"academy": Vector3(9, 0, 3),
		"well": Vector3(-3, 0, 3),
		"commanders_hall": Vector3(-5, 0, -6),
		"hospital": Vector3(-5, 0, 5),
		"siege_workshop": Vector3(13, 0, 5),
		"alliance_hall": Vector3(9, 0, -15),
	}
	for kind in fixed_layout.keys():
		var exists := false
		for building in buildings:
			if is_instance_valid(building) and str(building.get_meta("kind", "")) == str(kind):
				exists = true
				break
		if not exists:
			_create_building(str(kind), fixed_layout[kind], 1)

func _current_city_layout() -> Array:
	var snapshot: Array = []
	for building in buildings:
		if not is_instance_valid(building):
			continue
		var pos: Vector3 = building.position
		var entry := {
			"kind": str(building.get_meta("kind", "")),
			"level": int(building.get_meta("level", 1)),
			"position": [pos.x, pos.y, pos.z]
		}
		if entry["kind"] in ["gold_mine", "silver_mine", "iron_mine"]:
			entry["slot"] = int(building.get_meta("slot", 0))
		snapshot.append(entry)
	return snapshot

func _apply_server_city_layout(entries: Array) -> bool:
	if entries.is_empty() or entries.size() > MAX_SAVED_BUILDINGS:
		return false
	for building in buildings:
		if is_instance_valid(building):
			building.queue_free()
	buildings.clear()
	for entry in entries:
		if not (entry is Dictionary):
			return false
		var kind := str(entry.get("kind", ""))
		var level := int(entry.get("level", 0))
		var raw_position: Variant = entry.get("position", [])
		if (kind != "citadel" and not BUILDING_COSTS.has(kind)) or not (raw_position is Array) or raw_position.size() != 3:
			return false
		var pos := Vector3(float(raw_position[0]), float(raw_position[1]), float(raw_position[2]))
		var mine_slot := int(entry.get("slot", 0)) if kind in ["gold_mine", "silver_mine", "iron_mine"] else 0
		_create_building(kind, pos, level, mine_slot)
	# The 15 mine plots are already created by _setup_build_slots() in _ready().
	# Do not create duplicate mining plots while applying a server layout.
	_refresh_build_slots()
	_save_city()
	return true

func _sync_city_layout_if_ready() -> void:
	if not city_sync_ready or not PersiaBackend.is_authenticated():
		return
	if city_layout_save_request_id != 0 or PersiaBackend.is_request_in_progress():
		return
	city_layout_save_request_id = PersiaBackend.save_city_layout(_current_city_layout())
