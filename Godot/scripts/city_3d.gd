extends Node3D
## Persia Strategy — first real-time 3D city foundation.
## Built from original procedural meshes; no third-party game assets are copied.

const SAVE_PATH := "user://persia_3d_city.json"
const FIELD_SIZE := 34.0
const BUILDING_COSTS := {
	"lumber": {"name":"چوب‌بری", "wood":0, "stone":0},
	"farm": {"name":"مزرعه غذا", "wood":80, "stone":25},
	"gold_mine": {"name":"معدن طلا (فقط یک عدد)", "wood":180, "stone":160},
	"silver_mine": {"name":"معدن نقره", "wood":145, "stone":120},
	"iron_mine": {"name":"معدن آهن", "wood":120, "stone":105},
	"well": {"name":"چشمه آب حیات", "wood":70, "stone":45},
	"barracks": {"name":"ساختمان پیاده‌نظام", "wood":120, "stone":80},
	"cavalry": {"name":"اصطبل سواره‌نظام", "wood":155, "stone":125},
	"archery": {"name":"ساختمان تیراندازان", "wood":135, "stone":100},
	"siege_workshop": {"name":"کارگاه ماشین جنگی", "wood":190, "stone":155},
	"market": {"name":"بازار", "wood":130, "stone":100},
	"academy": {"name":"دانشگاه تحقیقات نیروها", "wood":160, "stone":130},
	"commander_hall": {"name":"ساختمان فرماندهان", "wood":180, "stone":150},
	"spy_tower": {"name":"برج جاسوسی", "wood":150, "stone":165},
	"hospital": {"name":"بیمارستان", "wood":145, "stone":130},
	"military_camp": {"name":"چادر نظامی", "wood":125, "stone":75},
	"gate": {"name":"دروازه و دیوار قلعه", "wood":110, "stone":145},
	"clan_hall": {"name":"ساختمان اتحاد", "wood":170, "stone":140},
	"food_store": {"name":"انبار غذا", "wood":90, "stone":65},
	"wood_store": {"name":"انبار چوب", "wood":90, "stone":55},
	"iron_store": {"name":"انبار آهن", "wood":105, "stone":85},
	"silver_store": {"name":"انبار نقره", "wood":115, "stone":95},
	"gold_store": {"name":"خزانه طلا", "wood":135, "stone":120},
	"weapon_forge": {"name":"ساختمان ارتقای سلاح", "wood":165, "stone":145},
	"war_hall": {"name":"تالار جنگ", "wood":200, "stone":180},
	"tower": {"name":"برج دفاعی شهر", "wood":100, "stone":110},
	"storehouse": {"name":"انبار عمومی", "wood":85, "stone":55}
}
const WOOD := Color("#805638")
const WOOD_LIGHT := Color("#b58a59")
const ADOBE := Color("#b98259")
const STONE := Color("#999487")
const STONE_LIGHT := Color("#c7c0ad")
const TURQUOISE := Color("#287f83")
const GOLD := Color("#d5aa55")
const DARK := Color("#34342e")

var wood := 620
var stone := 420
var iron := 0
var silver := 0
var gold_mine_progress := 0.0
var food := 500
var water := 300
var coins := 450
var rare_gold := 3
var troops := 8
var troop_level := 1
var wall_level := 1
var march_capacity := 100
var training_capacity := 5
var city_defense_bonus := 0
var world_map_overlay: Node
var active_battle: Node3D
var training_queue := 0
var training_time := 0.0
var selected_building: Node3D
var selected_soldier: Node3D
var selected_kind := ""
var unit_move_target := Vector3.ZERO
var unit_is_moving := false
var touch_start := Vector2.ZERO
var touch_moved := false
var selection_ring: MeshInstance3D
var build_kind := ""
var buildings: Array[Node3D] = []
var soldiers: Array[Node3D] = []
var enemies: Array[Node3D] = []
var camera: Camera3D
var camera_pivot: Node3D
var drag_active := false
var drag_last := Vector2.ZERO
var elapsed := 0.0
var status_label: Label
var resource_label: Label
var selection_label: Label
var action_box: VBoxContainer
var context_panel: PanelContainer
var context_title: Label
var context_hint: Label
var selected_plot := Vector3.ZERO
var has_selected_plot := false
var build_slot_positions: Array[Vector3] = []
var slot_markers: Array[Node3D] = []

func _ready() -> void:
	_build_world()
	_build_camera()
	_build_hud()
	_spawn_initial_city()
	_load_game()
	_setup_build_slots()
	_refresh_hud()
	set_process(true)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= 5.0:
		elapsed = 0.0
		for building in buildings:
			if not is_instance_valid(building): continue
			match str(building.get_meta("kind", "")):
				"lumber": wood += int(building.get_meta("level", 1)) * 3
				"farm": food += int(building.get_meta("level", 1)) * 3
				"well": water += int(building.get_meta("level", 1)) * 2
				"mine": stone += int(building.get_meta("level", 1)) * 2
				"iron_mine": iron += int(building.get_meta("level", 1)) * 2
				"silver_mine": silver += int(building.get_meta("level", 1)) * 2
				"gold_mine": gold_mine_progress += float(building.get_meta("level", 1))
		if gold_mine_progress >= 12.0:
			rare_gold += 1
			gold_mine_progress -= 12.0
		_save_game()
		_refresh_hud()
	if training_time > 0.0:
		training_time -= delta
		if training_time <= 0.0:
			troops += 1
			var trained_unit := _make_soldier(_soldier_centroid() + Vector3(0.7,0,0.5))
			trained_unit.scale = Vector3.ONE * (1.0 + minf(0.18, float(troop_level - 1) * 0.025))
			soldiers.append(trained_unit)
			if training_queue > 0:
				training_queue -= 1
				training_time = 12.0
			_refresh_hud()
	if unit_is_moving:
		var center := _soldier_centroid()
		var remaining := Vector2(unit_move_target.x - center.x, unit_move_target.z - center.z)
		if remaining.length() < 0.25:
			unit_is_moving = false
		else:
			var step := remaining.normalized() * minf(3.2 * delta, remaining.length())
			for unit in soldiers:
				if is_instance_valid(unit):
					unit.position.x += step.x
					unit.position.z += step.y
	if is_instance_valid(selection_ring) and is_instance_valid(selected_soldier):
		selection_ring.position = selected_soldier.position + Vector3(0,0.06,0)

func _build_world() -> void:
	# Persian citadel quarter with separate exterior production districts. No trees.
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#40515a")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b8c0c2")
	environment.ambient_light_energy = 0.38
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 0.78
	env.environment = environment
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	sun.light_color = Color("#fff1dc")
	sun.light_energy = 0.92
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 65.0
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.4
	add_child(sun)

	# Large walkable ground extends beyond the initial camera frame.
	_box(self, Vector3(-3,-0.55,3), Vector3(110.0,1.0,110.0), Color("#59644f"), "Terrain")
	# Offset royal quarter leaves a dedicated production belt outside-left and in front.
	_box(self, Vector3(5,-0.015,-5), Vector3(30.0,0.12,30.0), Color("#827d70"), "CitadelCourtyard")
	_box(self, Vector3(5,0.055,-5), Vector3(25.0,0.08,25.0), Color("#a39b89"), "InnerPaving")
	_box(self, Vector3(-21,0.02,0), Vector3(16.0,0.14,31.0), Color("#75664f"), "WesternProductionDistrict")
	_box(self, Vector3(4,0.02,20), Vector3(37.0,0.14,15.0), Color("#786a55"), "FrontWorkshopDistrict")
	_box(self, Vector3(-21,0.12,0), Vector3(0.32,0.16,30.0), Color("#c4ad83"), "WesternDistrictBorder")
	_box(self, Vector3(4,0.12,27.5), Vector3(37.0,0.16,0.32), Color("#c4ad83"), "FrontDistrictBorder")
	_make_road(Vector3(5,0.18,10), Vector3(5,0.18,31), 3.2)
	_make_road(Vector3(-13,0.18,-5), Vector3(-29,0.18,-5), 2.6)
	_make_road(Vector3(-13,0.18,3), Vector3(-29,0.18,3), 2.6)
	for z in [-14.0,-9.0,-1.0,4.0]:
		for x in [-5.0,1.0,9.0,15.0]:
			_box(self, Vector3(x,0.13,z), Vector3(1.05,0.035,1.05), Color("#a48b68"), "StoneInlay")
			_box(self, Vector3(x,0.155,z), Vector3(0.55,0.025,0.55), Color("#477f7b"), "TurquoiseInlay")
	_make_wall_ring()
	_make_persian_outer_districts()

func _build_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3.ZERO
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 31, 34)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 36.5
	camera.far = 220.0
	# Camera3D.look_at uses the node's global transform. Add it to the active
	# scene tree first, then aim it; doing this before add_child can leave the
	# camera facing its default -Z direction and show only the grey sky.
	camera_pivot.add_child(camera)
	camera.look_at(Vector3(-3.0, 0.0, 3.0), Vector3.UP)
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
	top.anchor_bottom = 0.105
	top.add_theme_stylebox_override("panel", _panel_style(Color("#18251feF")))
	root.add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	top.add_child(top_row)
	var title := Label.new()
	title.text = "فرمانروایی پارس"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title)
	resource_label = Label.new()
	resource_label.add_theme_font_size_override("font_size", 15)
	top_row.add_child(resource_label)
	var map_button := Button.new()
	map_button.text = "نقشه جهان"
	map_button.custom_minimum_size = Vector2(120, 42)
	map_button.pressed.connect(_open_world_map)
	top_row.add_child(map_button)

	context_panel = PanelContainer.new()
	context_panel.anchor_left = 0.015
	context_panel.anchor_right = 0.985
	context_panel.anchor_top = 0.76
	context_panel.anchor_bottom = 0.985
	context_panel.add_theme_stylebox_override("panel", _panel_style(Color("#17251fee")))
	root.add_child(context_panel)
	var context_row := HBoxContainer.new()
	context_row.add_theme_constant_override("separation", 18)
	context_panel.add_child(context_row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	context_row.add_child(info)
	context_title = Label.new()
	context_title.text = "شهر پارس"
	context_title.add_theme_font_size_override("font_size", 20)
	selection_label = context_title
	info.add_child(context_title)
	context_hint = Label.new()
	context_hint.text = "برای حرکت در شهر، زمین را بکشید. جای خالی را لمس کنید تا ساخت‌وساز انجام دهید."
	context_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label = context_hint
	info.add_child(context_hint)
	var action_scroll := ScrollContainer.new()
	action_scroll.custom_minimum_size = Vector2(330, 0)
	action_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	context_row.add_child(action_scroll)
	action_box = VBoxContainer.new()
	action_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_scroll.add_child(action_box)
	context_panel.visible = false
func _panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("#a98a5b")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _add_button(parent: Control, caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 38)
	button.pressed.connect(action)
	parent.add_child(button)

func _setup_build_slots() -> void:
	build_slot_positions.clear()
	slot_markers.clear()
	var inner_slots := [
		Vector3(-5,0,-14), Vector3(1,0,-14), Vector3(9,0,-14), Vector3(15,0,-14),
		Vector3(-5,0,-8), Vector3(15,0,-8), Vector3(-5,0,-1), Vector3(15,0,-1),
		Vector3(1,0,3), Vector3(9,0,3), Vector3(15,0,3)
	]
	var resource_slots := [
		Vector3(-20,0,-12), Vector3(-26,0,-12), Vector3(-20,0,-5), Vector3(-26,0,-5),
		Vector3(-20,0,2), Vector3(-26,0,2), Vector3(-20,0,9), Vector3(-26,0,9)
	]
	var workshop_slots := [
		Vector3(-10,0,19), Vector3(-4,0,19), Vector3(2,0,19), Vector3(8,0,19), Vector3(14,0,19),
		Vector3(-10,0,25), Vector3(-4,0,25), Vector3(2,0,25), Vector3(8,0,25), Vector3(14,0,25)
	]
	for pos in inner_slots + resource_slots + workshop_slots:
		build_slot_positions.append(pos)
		# Subtle four-corner stone markers replace the large flat square pads.
		var marker := Node3D.new()
		marker.position = pos + Vector3(0, 0.10, 0)
		marker.name = "BuildPlotCorners"
		add_child(marker)
		var trim := Color("#817765") if pos.x > -12.0 and pos.z < 12.0 else Color("#77664f")
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var corner := _box(marker, Vector3(sx*1.62,0.0,sz*1.62), Vector3(0.42,0.12,0.42), trim, "PlotCorner")
				corner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var front_inlay := _box(marker, Vector3(0.0,-0.025,1.62), Vector3(2.55,0.035,0.055), trim.darkened(0.12), "PlotFrontInlay")
		front_inlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot_markers.append(marker)
	_refresh_build_slots()

func _building_near(pos: Vector3, radius: float) -> bool:
	for building in buildings:
		if is_instance_valid(building) and Vector2(building.position.x - pos.x, building.position.z - pos.z).length() < radius:
			return true
	return false

func _refresh_build_slots() -> void:
	for i in range(build_slot_positions.size()):
		if i < slot_markers.size() and is_instance_valid(slot_markers[i]):
			slot_markers[i].visible = not _building_near(build_slot_positions[i], 2.7)

func _spawn_initial_city() -> void:
	_create_building("citadel", Vector3(5,0,-5), 1)
	_create_building("lumber", Vector3(-20,0,-5), 1)
	_create_building("farm", Vector3(-20,0,2), 1)
	_create_building("well", Vector3(-26,0,2), 1)
	_create_building("barracks", Vector3(11,0,-5), 1)
	for i in range(8):
		var soldier := _make_soldier(Vector3(2.0 + float(i)*0.45,0,1.0))
		soldiers.append(soldier)

func _create_building(kind: String, pos: Vector3, level: int) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.set_meta("kind", kind)
	root.set_meta("level", level)
	root.set_meta("base_position", pos)
	add_child(root)
	buildings.append(root)
	_building_model(root, kind, level)
	_refresh_build_slots()
	return root

func _building_model(root: Node3D, kind: String, level: int) -> void:
	# Prefer original, optimized GLB art assets generated for this project.\n\t# Assets are generated before Godot import by the Android workflow.
	var model_path := "res://assets/models/" + kind + ".glb"
	if ResourceLoader.exists(model_path):
		var packed_model := load(model_path) as PackedScene
		if packed_model != null:
			var model_instance := packed_model.instantiate() as Node3D
			if model_instance != null:
				model_instance.scale = Vector3.ONE * (1.52 if kind == "citadel" else 0.82)
				root.add_child(model_instance)
				_add_model_level_details(root, kind, level)
				return
	var tier := _tier_material(level)
	var h := 1.0 + float(level) * 0.045
	var footprint := 2.2 + float(level) * 0.025
	_box(root, Vector3(0,0.12,0), Vector3(footprint,0.24,footprint), Color("#75664f"), "Foundation")
	match kind:
		"citadel":
			var wall_h := 1.35 * h
			_box(root, Vector3(0,wall_h*0.5,0), Vector3(3.2,wall_h,3.2), tier, "KeepBody")
			_box(root, Vector3(0,wall_h+0.12,0), Vector3(3.45,0.24,3.45), tier.darkened(0.18), "Parapet")
			for x in [-1.48,1.48]:
				for z in [-1.48,1.48]:
					_cylinder(root, Vector3(x,wall_h+0.5,z), 0.42, 1.0*h, tier.lightened(0.06), 8)
					_cone(root, Vector3(x,wall_h+1.12*h,z), 0.5, 0.75*h, _roof_color(level), 8)
			_box(root, Vector3(0,0.82*h,1.66), Vector3(1.25,1.64*h,0.5), tier.darkened(0.12), "Gatehouse")
			_box(root, Vector3(0,0.68*h,1.94), Vector3(0.72,1.0*h,0.08), Color("#49382a"), "GateDoor")
			_arch(root, Vector3(0,1.7*h,1.7), 1.55, _accent(level))
			if level >= 7:
				_box(root, Vector3(0,wall_h+0.6,0), Vector3(1.5,0.7,1.5), tier.lightened(0.08), "CentralHall")
			if level >= 14:
				_dome(root, Vector3(0,wall_h+1.25,0), 0.95, TURQUOISE)
				for x in [-1.1,1.1]:
					_cylinder(root, Vector3(x,wall_h+0.9,1.72), 0.12, 1.7, GOLD, 8)
		"lumber":
			_box(root, Vector3(0,0.65,0), Vector3(2.2,1.25,1.65), WOOD, "Shed")
			_roof(root, Vector3(0,1.45,0), 2.55, 1.95, WOOD_LIGHT)
			for i in range(3):
				_cylinder(root, Vector3(-0.65+float(i)*0.65,0.25,1.1), 0.16, 1.8, WOOD_LIGHT, 8)
			_box(root, Vector3(1.35,0.28,-0.2), Vector3(0.75,0.45,0.65), WOOD_LIGHT, "Logs")
		"farm":
			_box(root, Vector3(0,0.42,0), Vector3(1.6,0.85,1.4), ADOBE, "FarmHouse")
			_roof(root, Vector3(0,0.95,0), 2.0, 1.8, Color("#9b7049"))
			for row in range(3):
				for col in range(5):
					_box(root, Vector3(-1.3+col*0.62,0.06,-1.5+row*0.5), Vector3(0.22,0.12,0.08), Color("#9a9b50"), "Crop")
		"well":
			_cylinder(root, Vector3(0,0.28,0), 1.0, 0.55, STONE, 12)
			_cylinder(root, Vector3(0,0.58,0), 0.78, 0.08, Color("#4b9aab"), 16)
			for x in [-0.9,0.9]:
				_box(root, Vector3(x,1.1,0), Vector3(0.15,1.25,0.15), WOOD, "WellPost")
			_roof(root, Vector3(0,1.75,0), 2.2, 1.6, WOOD_LIGHT)
		"barracks":
			_box(root, Vector3(0,0.7,0), Vector3(2.6,1.4,2.0), tier, "BarracksBody")
			_roof(root, Vector3(0,1.55,0), 3.0, 2.35, _roof_color(level))
			_box(root, Vector3(0,0.75,1.03), Vector3(0.55,1.1,0.08), Color("#49382a"), "BarracksDoor")
			_box(root, Vector3(-1.65,0.65,0), Vector3(0.8,0.45,0.8), WOOD, "TrainingDummy")
		"academy":
			_box(root, Vector3(0,0.85,0), Vector3(2.5,1.7,2.2), tier, "AcademyBody")
			_arch(root, Vector3(0,1.65,1.12), 1.1, _accent(level))
			_dome(root, Vector3(0,2.0,0), 0.8, _roof_color(level))
		"mine":
			_box(root, Vector3(0,0.35,0), Vector3(2.0,0.7,1.8), STONE, "MineStore")
			_roof(root, Vector3(0,0.85,0), 2.3, 2.1, WOOD)
			_box(root, Vector3(0,0.8,1.0), Vector3(1.5,1.3,0.18), Color("#443a31"), "MineEntrance")
		"storehouse":
			_box(root, Vector3(0,0.75,0), Vector3(2.4,1.5,2.0), tier, "Storehouse")
			_roof(root, Vector3(0,1.6,0), 2.8, 2.35, _roof_color(level))
		"tower", "spy_tower":
			_box(root, Vector3(0,1.0,0), Vector3(1.1,2.0,1.1), tier, "WatchTower")
			_box(root, Vector3(0,2.08,0), Vector3(1.45,0.18,1.45), tier.darkened(0.2), "TowerCrown")
			_cone(root, Vector3(0,2.65,0), 0.8, 1.0, _roof_color(level), 8)
			if kind == "spy_tower":
				_cylinder(root, Vector3(0,2.9,0), 0.12, 0.8, GOLD, 8)
		"gold_mine", "silver_mine", "iron_mine":
			var ore_color := GOLD if kind == "gold_mine" else (Color("#b8c2c8") if kind == "silver_mine" else Color("#675e57"))
			_box(root, Vector3(0,0.45,0), Vector3(2.1,0.9,1.8), STONE, "MineWorks")
			_arch(root, Vector3(0,1.1,0.95), 1.2, ore_color)
			_box(root, Vector3(0,0.12,-1.05), Vector3(0.8,0.18,1.3), WOOD, "OreCart")
			_cylinder(root, Vector3(-0.75,0.32,-1.05), 0.22, 0.12, DARK, 10)
			_cylinder(root, Vector3(0.75,0.32,-1.05), 0.22, 0.12, DARK, 10)
		"cavalry":
			_box(root, Vector3(0,0.65,0), Vector3(2.8,1.3,2.2), tier, "StableBody")
			_roof(root, Vector3(0,1.45,0), 3.1, 2.5, _roof_color(level))
			for x in [-0.75,0.0,0.75]:
				_box(root, Vector3(x,0.55,1.14), Vector3(0.12,0.95,0.1), WOOD_LIGHT, "StableDivider")
		"archery":
			_box(root, Vector3(0,0.55,0), Vector3(2.5,1.1,1.7), tier, "ArcheryHall")
			_roof(root, Vector3(0,1.25,0), 2.9, 2.1, _roof_color(level))
			for x in [-1.0,0.0,1.0]:
				_cylinder(root, Vector3(x,0.7,1.35), 0.28, 0.12, Color("#a34d3e"), 12)
		"siege_workshop", "weapon_forge":
			_box(root, Vector3(0,0.65,0), Vector3(2.8,1.3,2.1), tier, "WorkshopBody")
			_roof(root, Vector3(0,1.45,0), 3.2, 2.45, WOOD)
			_cylinder(root, Vector3(0.9,1.25,-0.5), 0.28, 1.7, DARK, 10)
			_box(root, Vector3(-0.8,0.3,1.2), Vector3(0.7,0.4,0.6), GOLD, "ForgeAnvil")
		"market":
			_box(root, Vector3(0,0.5,0), Vector3(2.8,1.0,2.2), ADOBE, "MarketHall")
			_roof(root, Vector3(0,1.15,0), 3.2, 2.6, Color("#9b7049"))
			for x in [-0.9,0.0,0.9]:
				_box(root, Vector3(x,0.85,1.25), Vector3(0.55,0.8,0.12), GOLD, "MarketStall")
		"commander_hall", "war_hall", "clan_hall":
			_box(root, Vector3(0,0.8,0), Vector3(2.8,1.6,2.4), tier, "CouncilHall")
			_arch(root, Vector3(0,1.6,1.22), 1.35, GOLD if kind == "commander_hall" else TURQUOISE)
			_roof(root, Vector3(0,1.75,0), 3.1, 2.7, _roof_color(level))
			if kind == "war_hall":
				_box(root, Vector3(0,2.0,-0.3), Vector3(1.1,0.12,0.8), GOLD, "WarTable")
		"hospital":
			_box(root, Vector3(0,0.6,0), Vector3(2.7,1.2,2.2), STONE_LIGHT, "HospitalBody")
			_roof(root, Vector3(0,1.3,0), 3.0, 2.5, Color("#9d7658"))
			_box(root, Vector3(0,1.05,1.16), Vector3(0.7,0.55,0.08), Color("#a94f43"), "MedicalMark")
		"military_camp":
			_box(root, Vector3(0,0.12,0), Vector3(2.7,0.24,2.4), WOOD, "CampGround")
			for x in [-0.8,0.8]:
				_cone(root, Vector3(x,0.85,0), 0.9, 1.45, Color("#b99b6d"), 4)
		"gate":
			_box(root, Vector3(0,0.9,0), Vector3(2.9,1.8,0.6), tier, "GateWall")
			_arch(root, Vector3(0,1.2,0.34), 1.25, GOLD)
			_box(root, Vector3(0,0.65,0.68), Vector3(0.95,1.2,0.12), WOOD, "GateLeaves")
		"food_store", "wood_store", "iron_store", "silver_store", "gold_store":
			var store_color := Color("#b68a50") if kind == "gold_store" else (Color("#8d9ba4") if kind == "silver_store" else tier)
			_box(root, Vector3(0,0.7,0), Vector3(2.3,1.4,2.0), store_color, "ResourceStore")
			_roof(root, Vector3(0,1.5,0), 2.7, 2.35, _roof_color(level))
			for i in range(3):
				_box(root, Vector3(-0.7+float(i)*0.7,0.28,1.08), Vector3(0.42,0.45,0.3), WOOD_LIGHT, "StorageCrate")
	if level >= 4:
		_box(root, Vector3(0,0.22,-1.18), Vector3(2.0,0.16,0.12), _accent(level), "UpgradeTrim")
	if level >= 7:
		_cylinder(root, Vector3(0,1.95,0), 0.11, 0.6, _accent(level), 8)
	if level >= 9:
		for x in [-1.0,1.0]:
			_box(root, Vector3(x,0.85,1.05), Vector3(0.18,1.1,0.18), tier.lightened(0.2), "StonePilaster")
	if level >= 12:
		_box(root, Vector3(0,2.05,-0.8), Vector3(1.4,0.12,0.12), STONE_LIGHT, "CarvedBand")
	if level >= 14:
		for x in [-0.85,0.85]:
			_cylinder(root, Vector3(x,2.25,0), 0.09, 1.0, GOLD, 8)
	if level >= 18:
		_dome(root, Vector3(0,2.8,0), 0.55, TURQUOISE)
	# Architectural progression changes silhouette and structure at each milestone.
	if level >= 2:
		for side in [-1, 1]:
			_box(root, Vector3(side * footprint * 0.34, 0.48 + h * 0.25, -footprint * 0.46), Vector3(0.16, 0.95 * h, 0.16), tier.lightened(0.12), "TimberSupport")
	if level >= 3:
		_roof(root, Vector3(0, 1.92 * h, 0), footprint * 1.12, footprint * 1.08, _roof_color(level))
	if level >= 5:
		for side in [-1, 1]:
			_box(root, Vector3(side * footprint * 0.46, 0.92 * h, 0), Vector3(0.18, 1.65 * h, 0.18), tier, "CornerPost")
	if level >= 6:
		_box(root, Vector3(0, 1.12 * h, -footprint * 0.53), Vector3(footprint * 0.72, 0.2, 0.12), WOOD_LIGHT, "CarvedWoodBeam")
	if level >= 7:
		for side in [-1, 1]:
			_box(root, Vector3(side * footprint * 0.52, 0.68 * h, 0), Vector3(0.24, 1.3 * h, footprint * 0.92), ADOBE.lightened(0.08), "AdobeWing")
	if level >= 8:
		_roof(root, Vector3(0, 2.12 * h, 0), footprint * 1.22, footprint * 1.16, Color("#a66f4c"))
	if level >= 9:
		for side in [-1, 1]:
			for z in [-0.65, 0.0, 0.65]:
				_box(root, Vector3(side * footprint * 0.53, 0.88 * h, z), Vector3(0.13, 1.7 * h, 0.13), STONE_LIGHT, "StoneColumn")
	if level >= 10:
		_box(root, Vector3(0, 1.62 * h, -footprint * 0.54), Vector3(footprint * 1.08, 0.22, 0.16), STONE_LIGHT, "StoneCornice")
	if level >= 11:
		for side in [-1, 1]:
			_box(root, Vector3(side * footprint * 0.55, 1.05 * h, 0), Vector3(0.22, 2.05 * h, footprint * 1.05), STONE, "StoneButtress")
	if level >= 12:
		_box(root, Vector3(0, 1.85 * h, 0), Vector3(footprint * 1.2, 0.18, footprint * 1.2), STONE_LIGHT, "SmoothUpperPlinth")
	if level >= 13:
		for side in [-1, 1]:
			_arch(root, Vector3(side * footprint * 0.52, 1.35 * h, 0), 0.72, TURQUOISE)
	if level >= 14:
		for side in [-1, 1]:
			_cylinder(root, Vector3(side * footprint * 0.56, 2.15 * h, 0), 0.16, 2.2 * h, GOLD, 10)
	if level >= 15:
		_dome(root, Vector3(0, 2.7 * h, 0), 0.78, TURQUOISE)
	if level >= 16:
		for side in [-1, 1]:
			_cone(root, Vector3(side * footprint * 0.56, 3.1 * h, 0), 0.38, 0.9 * h, GOLD, 8)
	if level >= 17:
		for side in [-1, 1]:
			for z in [-0.7, 0.7]:
				_box(root, Vector3(side * footprint * 0.5, 1.7 * h, z), Vector3(0.3, 2.2 * h, 0.3), STONE_LIGHT, "RoyalPylon")
	# Each individual level receives a readable construction signature.
	# The number and spacing of parapet details changes from level to level.
	if level >= 2:
		var crenel_count := level
		for detail_index in range(crenel_count):
			var t := float(detail_index) / float(maxi(1, crenel_count - 1))
			var x_pos := lerpf(-footprint * 0.48, footprint * 0.48, t)
			var detail_height := 0.18 if level <= 6 else 0.26
			var detail_color := WOOD_LIGHT if level <= 6 else (ADOBE.lightened(0.18) if level <= 8 else STONE_LIGHT)
			_box(root, Vector3(x_pos, 1.9 * h + detail_height * 0.5, -footprint * 0.52), Vector3(0.12, detail_height, 0.12), detail_color, "LevelSignature")
	if level >= 4:
		var band_count := level - 3
		for band_index in range(band_count):
			var y := 0.35 + float(band_index) * 0.16
			_box(root, Vector3(0, y, footprint * 0.51), Vector3(footprint * 0.82, 0.035, 0.035), _accent(level), "FacadeBand")
	_add_architectural_finish(root, kind, level, footprint, h, tier)

func _add_model_level_details(root: Node3D, kind: String, level: int) -> void:
	# GLB base meshes are intentionally level-neutral. Add a clearly visible
	# architectural rebuild kit: each level changes silhouette, roofline,
	# facade depth and material era instead of adding tiny decorative specks.
	var footprint := 2.45
	var tier := _tier_material(level)
	var trim := STONE_LIGHT if level >= 9 else (ADOBE.lightened(0.16) if level >= 7 else WOOD_LIGHT)
	var h := 1.0 + float(level) * 0.045
	# Era-specific structural envelope: timber -> adobe -> masonry -> dressed stone.
	if level <= 3:
		for side in [-1, 1]:
			_box(root, Vector3(float(side)*1.18, 0.95, 0.0), Vector3(0.16, 1.75, 2.7), WOOD, "L%d_TimberPost" % level)
		_roof(root, Vector3(0, 2.05 + level*0.06, 0), 3.15 + level*0.08, 2.85, Color("#805238"))
	elif level <= 6:
		for side in [-1, 1]:
			_box(root, Vector3(float(side)*1.32, 1.25, 0.0), Vector3(0.28, 2.25, 3.0), WOOD_LIGHT, "L%d_HeavyTimberWing" % level)
		_box(root, Vector3(0, 2.28 + (level-4)*0.12, 0), Vector3(3.35, 0.22, 3.15), WOOD, "L%d_TimberCornice" % level)
		_roof(root, Vector3(0, 2.52 + (level-4)*0.12, 0), 3.55, 3.25, Color("#986744"))
	elif level <= 8:
		for side in [-1, 1]:
			_box(root, Vector3(float(side)*1.34, 1.42, 0), Vector3(0.42, 2.65, 3.1), ADOBE, "L%d_AdobeMass" % level)
		_box(root, Vector3(0, 2.55 + (level-7)*0.18, 0), Vector3(3.55, 0.38, 3.3), ADOBE.darkened(0.12), "L%d_AdobeParapet" % level)
		_arch(root, Vector3(0, 1.55, 1.58), 1.45 + (level-7)*0.12, Color("#b77854"))
	elif level <= 11:
		for side in [-1, 1]:
			_cylinder(root, Vector3(float(side)*1.42, 1.55, 0), 0.24, 2.9, STONE_LIGHT, 12)
		_box(root, Vector3(0, 2.85 + (level-9)*0.12, 0), Vector3(3.65, 0.34, 3.45), STONE, "L%d_StoneParapet" % level)
		for side in [-1, 1]:
			_box(root, Vector3(float(side)*1.55, 1.55, 0), Vector3(0.28, 2.8, 3.2), STONE, "L%d_StoneButtress" % level)
	elif level <= 13:
		_box(root, Vector3(0, 2.95 + (level-12)*0.15, 0), Vector3(3.9, 0.38, 3.7), STONE_LIGHT, "L%d_DressedStoneCrown" % level)
		for side in [-1, 1]:
			_box(root, Vector3(float(side)*1.55, 1.55, 0), Vector3(0.34, 3.0, 3.3), STONE_LIGHT, "L%d_SmoothFacade" % level)
		_box(root, Vector3(0, 2.22, 1.78), Vector3(3.45, 0.16, 0.12), TURQUOISE, "L%d_GlazedFrieze" % level)
		_arch(root, Vector3(0, 1.62, 1.82), 1.65, TURQUOISE)
	else:
		_box(root, Vector3(0, 3.12 + (level-14)*0.12, 0), Vector3(4.1, 0.48, 3.9), GOLD.darkened(0.18), "L%d_RoyalCrown" % level)
		for side in [-1, 1]:
			_cylinder(root, Vector3(float(side)*1.62, 1.85, 0), 0.19, 3.45, GOLD, 12)
			_dome(root, Vector3(float(side)*1.62, 3.45, 0), 0.48 + (level-14)*0.035, TURQUOISE)
		_dome(root, Vector3(0, 3.65 + (level-14)*0.14, 0), 0.88 + (level-14)*0.055, TURQUOISE)
		for side in [-1, 1]:
			_arch(root, Vector3(float(side)*1.62, 1.7, 1.8), 0.78, TURQUOISE)
	# Every individual level receives a different, countable facade course and crown.
	var course_count := level
	for i in range(course_count):
		var y := 0.42 + float(i)*0.075
		var col := trim if i % 2 == 0 else tier.lightened(0.12)
		_box(root, Vector3(0, y, 1.66), Vector3(2.75 + float(level)*0.025, 0.035, 0.08), col, "L%d_FacadeCourse_%02d" % [level, i])
	# Level number is also encoded in the roofline: more merlons and a taller crown.
	for i in range(level + 2):
		var x := lerpf(-1.55, 1.55, float(i)/float(maxi(1, level+1)))
		_box(root, Vector3(x, 2.75 + float(level)*0.055, -1.62), Vector3(0.16, 0.20 + float(level)*0.012, 0.18), trim, "L%d_Crenel_%02d" % [level, i])

func _add_architectural_finish(root: Node3D, kind: String, level: int, footprint: float, h: float, tier: Color) -> void:
	# Common architectural language: carved stone plinths, framed openings,
	# layered cornices and restrained turquoise tilework.
	var stone_trim := STONE_LIGHT.lightened(0.08) if level >= 12 else tier.lightened(0.16)
	var plinth_h := 0.16 if level < 7 else 0.24
	_box(root, Vector3(0,0.27,0), Vector3(footprint * 1.08,plinth_h,footprint * 1.08), tier.darkened(0.12), "RaisedPlinth")
	_box(root, Vector3(0,0.38,footprint * 0.53), Vector3(footprint * 0.88,0.07,0.09), stone_trim, "FrontSill")
	if kind != "citadel" and kind != "farm" and kind != "lumber":
		# Deep-set entrance with a contrasting lintel and two carved jambs.
		_box(root, Vector3(0,0.78,footprint * 0.52), Vector3(0.58,0.98,0.10), Color("#49382f"), "RecessedEntrance")
		for side in [-1,1]:
			_box(root, Vector3(float(side)*0.36,0.82,footprint*0.56), Vector3(0.12,1.12,0.14), stone_trim, "DoorJamb")
		_box(root, Vector3(0,1.39,footprint*0.56), Vector3(0.88,0.16,0.16), _accent(level), "DoorLintel")
	if level >= 4:
		for side in [-1,1]:
			_box(root, Vector3(float(side)*footprint*0.39,1.08,-footprint*0.51), Vector3(0.12,0.72,0.12), stone_trim, "RearFacadePilaster")
	if level >= 7:
		for side in [-1,1]:
			_box(root, Vector3(float(side)*footprint*0.51,1.16,footprint*0.18), Vector3(0.16,1.35,0.16), stone_trim, "FrontFacadePilaster")
		_box(root, Vector3(0,1.88,0), Vector3(footprint*1.12,0.16,footprint*1.12), tier.darkened(0.14), "UpperCornice")
	if level >= 9:
		for side in [-1,1]:
			var window := _box(root, Vector3(float(side)*0.72,1.05,footprint*0.525), Vector3(0.34,0.48,0.055), Color("#315e60"), "EnamelWindow")
			_box(root, Vector3(float(side)*0.72,1.05,footprint*0.56), Vector3(0.42,0.07,0.08), GOLD if level >= 14 else stone_trim, "WindowLintel")
	if level >= 12:
		_box(root, Vector3(0,2.08,footprint*0.48), Vector3(footprint*0.92,0.09,0.12), TURQUOISE, "TurquoiseTileBand")
		for side in [-1,1]:
			_box(root, Vector3(float(side)*footprint*0.52,0.56,0), Vector3(0.2,0.16,footprint*1.04), stone_trim, "CornerStone")
	if level >= 14:
		for side in [-1,1]:
			_cylinder(root, Vector3(float(side)*footprint*0.48,2.35,footprint*0.48), 0.11,0.42,GOLD,10)
		_box(root, Vector3(0,2.48,0), Vector3(footprint*0.82,0.12,footprint*0.82), GOLD.darkened(0.18), "RoyalCornice")
	if level >= 17:
		for side in [-1,1]:
			_arch(root, Vector3(float(side)*footprint*0.48,1.55,footprint*0.55), 0.62, TURQUOISE)

func _tier_material(level: int) -> Color:
	if level <= 3: return WOOD
	if level <= 6: return WOOD_LIGHT
	if level <= 8: return ADOBE
	if level <= 11: return STONE
	if level <= 13: return STONE_LIGHT
	return Color("#d4c6a5")

func _roof_color(level: int) -> Color:
	if level <= 6: return Color("#78543b")
	if level <= 8: return Color("#a66f4c")
	if level <= 13: return Color("#8c8a7d")
	return TURQUOISE

func _accent(level: int) -> Color:
	return GOLD if level >= 14 else (TURQUOISE if level >= 9 else WOOD_LIGHT)

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, label: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	node.name = label
	node.material_override = _material(color)
	parent.add_child(node)
	return node

func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, sides: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	node.mesh = mesh
	node.position = pos
	node.material_override = _material(color)
	parent.add_child(node)
	return node

func _cone(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, sides: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.02
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	node.mesh = mesh
	node.position = pos
	node.material_override = _material(color)
	parent.add_child(node)
	return node

func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.68
	mat.metallic = 0.035
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	return mat

func _roof(parent: Node3D, pos: Vector3, width: float, depth: float, color: Color) -> void:
	_box(parent, pos, Vector3(width,0.18,depth), color, "RoofBase")
	_cone(parent, pos+Vector3(0,0.45,0), width*0.55, 0.8, color.darkened(0.12), 4)

func _arch(parent: Node3D, pos: Vector3, width: float, color: Color) -> void:
	for x in [-width*0.42,width*0.42]:
		_box(parent, pos+Vector3(x,-0.3,0), Vector3(0.18,1.1,0.18), color, "IwanColumn")
	_cylinder(parent, pos+Vector3(0,0.24,0), width*0.55, 0.16, color, 12)

func _dome(parent: Node3D, pos: Vector3, radius: float, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius*1.35
	node.mesh = mesh
	node.position = pos
	node.scale = Vector3(1,0.78,1)
	node.material_override = _material(color)
	parent.add_child(node)

func _make_road(a: Vector3, b: Vector3, width: float) -> void:
	var mid := (a+b)*0.5
	var length := a.distance_to(b)
	var road := _box(self, mid, Vector3(width,0.09,length), Color("#c2ae88"), "StoneRoad")
	road.look_at(Vector3(b.x,mid.y,b.z), Vector3.UP)
	road.rotation.x = 0
	road.rotation.z = 0

func _apply_wall_upgrade() -> void:
	for node in get_children():
		if node is MeshInstance3D and (node.name == "OuterWall" or node.name == "WallTower"):
			node.scale.y = 1.0 + float(wall_level - 1) * 0.12
			if node.material_override is StandardMaterial3D:
				node.material_override = _material(STONE_LIGHT if wall_level >= 8 else STONE)

func _make_wall_ring() -> void:
	var cx := 5.0
	var cz := -5.0
	var half := 14.4
	# Thick defensive curtain walls with a visible stone plinth and parapet.
	for side in [-1,1]:
		var x := cx + float(side)*half
		_box(self, Vector3(x,0.95,cz), Vector3(1.15,1.9,29), STONE, "OuterWall")
		_box(self, Vector3(x,1.98,cz), Vector3(1.42,0.22,29), STONE_LIGHT, "WallWalk")
		_box(self, Vector3(x,0.18,cz), Vector3(1.38,0.22,29), STONE.darkened(0.16), "WallPlinth")
		for i in range(11):
			var z := cz - 12.0 + float(i)*2.4
			_box(self, Vector3(x,2.18,z), Vector3(1.12,0.48,0.72), STONE_LIGHT, "WallMerlon")
			_box(self, Vector3(x-float(side)*0.63,0.92,z), Vector3(0.22,1.9,0.62), STONE_LIGHT, "WallButtress")
	_box(self, Vector3(cx,0.95,cz-half), Vector3(29,1.9,1.15), STONE, "OuterWall")
	_box(self, Vector3(cx,1.98,cz-half), Vector3(29,0.22,1.42), STONE_LIGHT, "WallWalk")
	_box(self, Vector3(cx,0.18,cz-half), Vector3(29,0.22,1.38), STONE.darkened(0.16), "WallPlinth")
	for i in range(11):
		var x := cx - 12.0 + float(i)*2.4
		_box(self, Vector3(x,2.18,cz-half), Vector3(0.72,0.48,1.12), STONE_LIGHT, "WallMerlon")
	# Front wall is split around the monumental Iranian gate.
	_box(self, Vector3(cx-8.2,0.95,cz+half), Vector3(12.6,1.9,1.15), STONE, "OuterWall")
	_box(self, Vector3(cx+8.2,0.95,cz+half), Vector3(12.6,1.9,1.15), STONE, "OuterWall")
	_box(self, Vector3(cx,1.25,cz+half), Vector3(5.2,2.5,1.55), STONE, "PersianGatehouse")
	_box(self, Vector3(cx,2.55,cz+half), Vector3(6.0,0.3,1.9), STONE_LIGHT, "GateCornice")
	_arch(self, Vector3(cx,1.15,cz+half+0.82), 4.1, TURQUOISE)
	for i in range(4):
		_box(self, Vector3(cx,0.16+float(i)*0.08,cz+half+1.6+float(i)*0.38), Vector3(4.7-float(i)*0.32,0.16,0.55), STONE_LIGHT, "GateStair")
	for x in [cx-half,cx+half]:
		for z in [cz-half,cz+half]:
			_cylinder(self, Vector3(x,1.65,z), 1.28, 3.3, STONE_LIGHT, 16)
			_cylinder(self, Vector3(x,3.28,z), 1.42, 0.22, GOLD, 16)
			_dome(self, Vector3(x,4.0,z), 1.12, TURQUOISE)
			for n in range(8):
				var a := TAU*float(n)/8.0
				_box(self, Vector3(x+cos(a)*1.1,3.58,z+sin(a)*1.1), Vector3(0.34,0.42,0.34), STONE_LIGHT, "TowerCrenel")

func _make_persian_outer_districts() -> void:
	for x in [-28.0,-14.0]:
		_box(self, Vector3(x,0.5,0), Vector3(0.32,1.0,31.0), STONE, "OuterDistrictWall")
	_box(self, Vector3(-6.0,0.5,12.0), Vector3(17.0,1.0,0.32), STONE, "WorkshopDistrictWall")
	_box(self, Vector3(15.0,0.5,12.0), Vector3(15.0,1.0,0.32), STONE, "WorkshopDistrictWall")
	_box(self, Vector3(4,0.5,28.0), Vector3(37.0,1.0,0.32), STONE, "WorkshopDistrictWall")
	_box(self, Vector3(-28.2,0.22,3.0), Vector3(0.42,0.12,24.0), Color("#397d89"), "IrrigationCanal")
	for row in range(5):
		_box(self, Vector3(-22.8,0.20,-8.0+float(row)*4.0), Vector3(8.0,0.18,1.15), Color("#8c754c"), "FarmRidge")
	for x in [-12.0,-6.0,0.0,6.0,12.0,18.0]:
		_box(self, Vector3(x,0.16,20.0), Vector3(0.16,0.08,13.0), Color("#c1aa82"), "WorkshopPaving")

func _make_tree(pos: Vector3) -> void:
	var variation := int(absf(pos.x * 17.0 + pos.z * 31.0)) % 3
	var trunk_height := 1.35 + float(variation) * 0.18
	_cylinder(self, pos + Vector3(0, trunk_height * 0.5, 0), 0.19, trunk_height, Color("#60412b"), 9)
	for branch in [-1, 1]:
		var limb := _cylinder(self, pos + Vector3(float(branch) * 0.28, trunk_height * 0.82, 0), 0.075, 0.82, Color("#705037"), 7)
		limb.rotation.z = deg_to_rad(float(branch) * -34.0)
	var crown_colors := [Color("#496b3d"), Color("#5d7845"), Color("#6f854b")]
	for i in range(3):
		var crown := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.78 if i == 0 else 0.62
		mesh.height = 1.35 if i == 0 else 1.08
		crown.mesh = mesh
		crown.position = pos + Vector3((float(i) - 1.0) * 0.42, trunk_height + 0.55 + (0.18 if i == 1 else 0.0), 0.0 if i != 2 else 0.28)
		crown.material_override = _material(crown_colors[(variation + i) % crown_colors.size()])
		crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(crown)
func _make_rock(pos: Vector3) -> void:
	var rock := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.65
	mesh.height = 0.8
	rock.mesh = mesh
	rock.position = pos+Vector3(0,0.35,0)
	rock.scale = Vector3(1.4,0.8,0.9)
	rock.material_override = _material(Color("#777565"))
	add_child(rock)

func _open_world_map() -> void:
	if world_map_overlay == null:
		var overlay_script = load("res://scripts/world_map_overlay.gd")
		world_map_overlay = overlay_script.new()
		add_child(world_map_overlay)
		world_map_overlay.connect("action_requested", Callable(self, "_on_world_map_action"))
	world_map_overlay.call("show_map")

func _on_world_map_action(target_type: String, target_id: String, action: String) -> void:
	match action:
		"attack":
			_start_external_battle(target_type, target_id, false)
		"rally":
			if target_type == "castle":
				status_label.text = "رالی برای %s آماده ثبت است؛ دعوت و حضور متحدان تا اتصال سرور شبیه‌سازی می‌شود." % target_id
				_start_external_battle(target_type, target_id, true)
			else:
				status_label.text = "برای اردوگاه‌های دیو، فعلاً حمله مستقیم در دسترس است."
		"spy":
			status_label.text = "گزارش جاسوسی %s: اطلاعات فعلاً نمونه است و هنوز از سرور دریافت نمی‌شود." % target_id
	_refresh_hud()

func _start_external_battle(target_type: String, target_id: String, rally: bool) -> void:
	if is_instance_valid(active_battle):
		active_battle.queue_free()
	var packed := load("res://scenes/battle.tscn") as PackedScene
	if packed == null:
		status_label.text = "صحنه نبرد بارگذاری نشد."
		return
	active_battle = packed.instantiate()
	get_tree().root.add_child(active_battle)
	active_battle.call("configure_battle", target_id, target_type, troops, rally)
	active_battle.connect("return_to_city", Callable(self, "_return_from_external_battle"))
	visible = false
	if world_map_overlay:
		world_map_overlay.set("visible", false)

func _return_from_external_battle() -> void:
	if is_instance_valid(active_battle):
		active_battle.queue_free()
	active_battle = null
	visible = true
	_refresh_hud()

func _make_soldier(pos: Vector3) -> Node3D:
	var unit := Node3D.new()
	unit.position = pos
	add_child(unit)
	_cylinder(unit, Vector3(0,0.48,0), 0.2, 0.75, Color("#7d4631"), 8)
	_cylinder(unit, Vector3(0,0.98,0), 0.22, 0.16, Color("#b89b70"), 8)
	_cylinder(unit, Vector3(0,1.23,0), 0.14, 0.38, Color("#c9aa7a"), 8)
	_box(unit, Vector3(0.25,0.52,0), Vector3(0.12,0.72,0.12), Color("#a9a08a"), "Spear")
	_cylinder(unit, Vector3(-0.25,0.5,0.05), 0.3, 0.08, Color("#9c713e"), 8)
	return unit

func _clear_context_actions() -> void:
	for child in action_box.get_children():
		child.queue_free()

func _show_build_menu() -> void:
	if not has_selected_plot:
		return
	_clear_context_actions()
	context_panel.visible = true
	context_title.text = "ساخت‌وساز در زمین انتخاب‌شده"
	context_hint.text = "فقط ساختمان‌های قابل‌ساخت و دارای منابع کافی نمایش داده می‌شوند. پس از انتخاب، ساختمان در همین محل ساخته می‌شود."
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 150)
	action_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var available := 0
	for key in BUILDING_COSTS:
		var data: Dictionary = BUILDING_COSTS[key]
		if not _building_allowed_at_plot(str(key), selected_plot):
			continue
		if key == "gold_mine" and _has_building_kind("gold_mine"):
			continue
		if wood < int(data.wood) or stone < int(data.stone):
			continue
		var caption := "%s  |  چوب %d  سنگ %d" % [data.name, data.wood, data.stone]
		var button := Button.new()
		button.text = caption
		button.custom_minimum_size.y = 42
		button.pressed.connect(_begin_build.bind(str(key)))
		list.add_child(button)
		available += 1
	if available == 0:
		var empty := Label.new()
		empty.text = "ساختمان قابل‌ساختی با منابع فعلی آزاد نیست."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(empty)
	var cancel := Button.new()
	cancel.text = "انصراف"
	cancel.pressed.connect(_close_context)
	action_box.add_child(cancel)


func _building_allowed_at_plot(kind: String, plot: Vector3) -> bool:
	if plot.x < -12.0:
		return kind in ["lumber","farm","gold_mine","silver_mine","iron_mine","well"]
	if plot.z > 12.0:
		return kind in ["siege_workshop","weapon_forge","barracks","cavalry","archery","market"]
	return not (kind in ["lumber","farm","gold_mine","silver_mine","iron_mine","well","siege_workshop"])

func _has_building_kind(kind: String) -> bool:
	for building in buildings:
		if is_instance_valid(building) and str(building.get_meta("kind", "")) == kind:
			return true
	return false

func _close_context() -> void:
	context_panel.visible = false
	has_selected_plot = false
	selected_building = null
	selected_soldier = null
	selected_kind = ""
	build_kind = ""

func _restore_actions() -> void:
	_close_context()

func _begin_build(kind: String) -> void:
	if not has_selected_plot:
		return
	var cost: Dictionary = BUILDING_COSTS[kind]
	if wood < int(cost.wood) or stone < int(cost.stone):
		context_hint.text = "منابع کافی برای ساخت ندارید."
		return
	if kind == "gold_mine" and _has_building_kind("gold_mine"):
		context_hint.text = "در هر شهر فقط یک معدن طلا مجاز است."
		return
	if _building_near(selected_plot, 2.7):
		context_hint.text = "این محل دیگر خالی نیست."
		_refresh_build_slots()
		return
	wood -= int(cost.wood)
	stone -= int(cost.stone)
	var made := _create_building(kind, selected_plot, 1)
	_select_building(made)
	_refresh_build_slots()
	_refresh_hud()
	_save_game()
func _upgrade_troops() -> void:
	var has_academy := false
	for building in buildings:
		if building.get_meta("kind") == "academy":
			has_academy = true
			break
	if not has_academy:
		status_label.text = "برای ارتقای قدرت سربازان ابتدا دانشگاه فنون جنگ بسازید."
		return
	var cost_wood := 100 * troop_level
	var cost_stone := 90 * troop_level
	var cost_coins := 120 * troop_level
	if wood < cost_wood or stone < cost_stone or coins < cost_coins:
		status_label.text = "برای ارتقای نیروها چوب، سنگ یا سکه کافی نیست."
		return
	wood -= cost_wood
	stone -= cost_stone
	coins -= cost_coins
	troop_level += 1
	for unit in soldiers:
		if is_instance_valid(unit):
			unit.scale = Vector3.ONE * (1.0 + minf(0.18, float(troop_level - 1) * 0.025))
	status_label.text = "قدرت و تجهیزات نیروها به سطح %d ارتقا یافت." % troop_level
	_refresh_hud()
	_save_game()

func _train() -> void:
	var has_barracks := false
	for building in buildings:
		if building.get_meta("kind") == "barracks": has_barracks = true
	if not has_barracks:
		status_label.text = "برای آموزش نیرو ابتدا لشکرگاه بسازید."
		return
	if water < 20:
		status_label.text = "آب حیات کافی نیست."
		return
	var queued_total := training_queue + (1 if training_time > 0.0 else 0)
	if queued_total >= training_capacity:
		status_label.text = "ظرفیت چادر نظامی تکمیل است؛ آن را ارتقا دهید."
		return
	water -= 20
	if training_time <= 0.0: training_time = 12.0
	else: training_queue += 1
	status_label.text = "نیرو به صف آموزش اضافه شد."
	_refresh_hud()
	_save_game()

func _upgrade_selected() -> void:
	if not is_instance_valid(selected_building):
		status_label.text = "ابتدا یک ساختمان را انتخاب کنید."
		return
	var level := int(selected_building.get_meta("level",1))
	if level >= 18:
		status_label.text = "این ساختمان به بالاترین سطح رسیده است."
		return
	var cost_wood := 45 * level
	var cost_stone := 30 * level
	if wood < cost_wood or stone < cost_stone:
		status_label.text = "چوب یا سنگ کافی نیست."
		return
	wood -= cost_wood
	stone -= cost_stone
	var kind := str(selected_building.get_meta("kind"))
	var pos: Vector3 = selected_building.get_meta("base_position")
	if kind == "gate":
		wall_level = level + 1
		_apply_wall_upgrade()
	elif kind == "war_hall":
		march_capacity = 100 + (level * 25)
	elif kind == "military_camp":
		training_capacity = 5 + (level * 2)
	elif kind == "tower":
		city_defense_bonus += 10
	buildings.erase(selected_building)
	selected_building.queue_free()
	selected_building = _create_building(kind,pos,level+1)
	_select_building(selected_building)
	status_label.text = "ساختمان بازسازی شد و به سطح %d رسید." % (level+1)
	_refresh_build_slots()
	_refresh_hud()
	_save_game()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			camera.size = maxf(17.0,camera.size-1.6)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			camera.size = minf(48.0,camera.size+1.6)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_issue_move_order(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed:
			drag_active = false
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_pick_world(event.position)
	elif event is InputEventMouseMotion and drag_active:
		_pan_camera(event.position-drag_last)
		drag_last = event.position
	elif event is InputEventScreenTouch:
		if event.pressed:
			drag_active = true
			drag_last = event.position
			touch_start = event.position
			touch_moved = false
		else:
			drag_active = false
			if not touch_moved:
				_pick_world(event.position)
	elif event is InputEventScreenDrag:
		if event.position.distance_to(touch_start) > 14.0:
			touch_moved = true
			_pan_camera(event.relative)

func _pan_camera(delta: Vector2) -> void:
	var right := camera.global_basis.x
	var forward := camera.global_basis.z
	camera_pivot.position -= right * delta.x * camera.size / 700.0
	camera_pivot.position -= forward * delta.y * camera.size / 700.0
	camera_pivot.position.y = 0.0

func _pick_world(screen_pos: Vector2) -> void:
	var from := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(from, direction)
	if hit == null:
		return
	var point: Vector3 = hit
	var nearest_unit: Node3D
	var unit_distance := 0.9
	for unit in soldiers:
		if not is_instance_valid(unit):
			continue
		var d := Vector2(unit.position.x - point.x, unit.position.z - point.z).length()
		if d < unit_distance:
			unit_distance = d
			nearest_unit = unit
	if nearest_unit:
		_select_soldier(nearest_unit)
		return
	var nearest: Node3D
	var best := 2.5
	for building in buildings:
		if not is_instance_valid(building):
			continue
		var distance := Vector2(building.position.x - point.x, building.position.z - point.z).length()
		if distance < best:
			best = distance
			nearest = building
	if nearest:
		_select_building(nearest)
		return
	var slot_index := -1
	var slot_distance := 1.9
	for i in range(build_slot_positions.size()):
		var pos: Vector3 = build_slot_positions[i]
		var distance := Vector2(pos.x - point.x, pos.z - point.z).length()
		if distance < slot_distance and not _building_near(pos, 2.7):
			slot_distance = distance
			slot_index = i
	if slot_index >= 0:
		selected_plot = build_slot_positions[slot_index]
		has_selected_plot = true
		selected_building = null
		selected_soldier = null
		selection_label.text = "زمین خالی برای ساخت"
		_show_build_menu()
		return
	if is_instance_valid(selected_soldier):
		unit_move_target = Vector3(point.x, 0, point.z)
		unit_is_moving = true
		status_label.text = "فرمان حرکت صادر شد."
	else:
		_close_context()
		selection_label.text = "شهر پارس"
func _select_soldier(unit: Node3D) -> void:
	selected_soldier = unit
	selected_building = null
	selected_kind = ""
	if not is_instance_valid(selection_ring):
		selection_ring = MeshInstance3D.new()
		var ring := CylinderMesh.new()
		ring.top_radius = 0.48
		ring.bottom_radius = 0.48
		ring.height = 0.035
		ring.radial_segments = 24
		selection_ring.mesh = ring
		selection_ring.material_override = _material(Color("#e4c34d"))
		add_child(selection_ring)
	selection_ring.visible = true
	selection_ring.position = unit.position + Vector3(0,0.06,0)
	selection_label.text = "سرباز پارسی"
	context_panel.visible = true
	context_title.text = "گروه سربازان"
	context_hint.text = "برای صدور فرمان حرکت، نقطه مقصد را لمس کنید."
	_clear_context_actions()
	var close := Button.new()
	close.text = "بستن"
	close.pressed.connect(_close_context)
	action_box.add_child(close)

func _issue_move_order(screen_pos: Vector2) -> void:
	if not is_instance_valid(selected_soldier):
		status_label.text = "ابتدا یک سرباز را انتخاب کنید."
		return
	var from := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	var hit = Plane(Vector3.UP,0.0).intersects_ray(from,direction)
	if hit == null: return
	var point: Vector3 = hit
	unit_move_target = Vector3(point.x,0,point.z)
	unit_is_moving = true
	status_label.text = "فرمان حرکت صادر شد."

func _soldier_centroid() -> Vector3:
	var center := Vector3.ZERO
	var count := 0
	for unit in soldiers:
		if is_instance_valid(unit):
			center += unit.position
			count += 1
	if count > 0: center /= float(count)
	return center

func _select_building(building: Node3D) -> void:
	selected_building = building
	selected_soldier = null
	has_selected_plot = false
	if is_instance_valid(selection_ring):
		selection_ring.visible = false
	selected_kind = str(building.get_meta("kind"))
	var level := int(building.get_meta("level", 1))
	var name := str(BUILDING_COSTS.get(selected_kind, {"name":"ارگ اصلی"}).get("name", "ارگ اصلی"))
	selection_label.text = "%s — سطح %d" % [name, level]
	context_panel.visible = true
	context_title.text = "%s  |  سطح %d" % [name, level]
	context_hint.text = "برای ارتقا، منابع لازم را مصرف می‌کنید و ظاهر ساختمان با سطح جدید بازسازی می‌شود."
	_clear_context_actions()
	if level < 18:
		var upgrade := Button.new()
		upgrade.text = "ارتقای ساختمان  |  چوب %d  سنگ %d" % [45 * level, 30 * level]
		upgrade.custom_minimum_size.y = 44
		upgrade.pressed.connect(_upgrade_selected)
		action_box.add_child(upgrade)
	else:
		var max_label := Label.new()
		max_label.text = "حداکثر سطح"
		action_box.add_child(max_label)
	if selected_kind == "barracks" or selected_kind == "military_camp":
		var train_button := Button.new()
		train_button.text = "آموزش نیرو"
		train_button.pressed.connect(_train)
		action_box.add_child(train_button)
	if selected_kind == "academy":
		var troop_upgrade := Button.new()
		troop_upgrade.text = "ارتقای نیروها"
		troop_upgrade.pressed.connect(_upgrade_troops)
		action_box.add_child(troop_upgrade)
	var close := Button.new()
	close.text = "بستن"
	close.pressed.connect(_close_context)
	action_box.add_child(close)
func _refresh_hud() -> void:
	if is_instance_valid(resource_label):
		resource_label.text = "چوب %d | سنگ %d | آهن %d | نقره %d | غذا %d | آب %d | سکه %d | طلا %d | نیرو %d (سطح %d)" % [wood,stone,iron,silver,food,water,coins,rare_gold,troops,troop_level]

func _save_game() -> void:
	var data := {"city_layout_version":2,"wood":wood,"stone":stone,"iron":iron,"silver":silver,"gold_mine_progress":gold_mine_progress,"food":food,"water":water,"coins":coins,"rare_gold":rare_gold,"troops":troops,"troop_level":troop_level,"buildings":[]}
	for b in buildings:
		data.buildings.append({"kind":b.get_meta("kind"),"level":b.get_meta("level"),"x":b.position.x,"z":b.position.z})
	var file := FileAccess.open(SAVE_PATH,FileAccess.WRITE)
	if file: file.store_string(JSON.stringify(data))

func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH): return
	var file := FileAccess.open(SAVE_PATH,FileAccess.READ)
	if file == null: return
	var data = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY: return
	wood = int(data.get("wood",wood))
	stone = int(data.get("stone",stone))
	iron = int(data.get("iron",iron))
	silver = int(data.get("silver",silver))
	gold_mine_progress = float(data.get("gold_mine_progress",gold_mine_progress))
	food = int(data.get("food",food))
	water = int(data.get("water",water))
	coins = int(data.get("coins",coins))
	rare_gold = int(data.get("rare_gold",rare_gold))
	troops = int(data.get("troops",troops))
	troop_level = int(data.get("troop_level",troop_level))
	if int(data.get("city_layout_version", 0)) >= 2 and data.has("buildings") and data.buildings is Array:
		for b in buildings: b.queue_free()
		buildings.clear()
		for item in data.buildings:
			var kind := str(item.get("kind",""))
			if kind == "citadel" or BUILDING_COSTS.has(kind):
				_create_building(kind,Vector3(float(item.get("x",0)),0,float(item.get("z",0))),clampi(int(item.get("level",1)),1,18))
