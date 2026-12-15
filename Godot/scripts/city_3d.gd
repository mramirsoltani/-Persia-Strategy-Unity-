extends Node3D
## Persia Strategy — 3D city (Persian courtyard layout + citadel). Clash-of-Empires quality track.

const SAVE_PATH := "user://persia_3d_city.json"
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
			if not is_instance_valid(building):
				continue
			match str(building.get_meta("kind", "")):
				"lumber":
					wood += int(building.get_meta("level", 1)) * 3
				"farm":
					food += int(building.get_meta("level", 1)) * 3
				"well":
					water += int(building.get_meta("level", 1)) * 2
				"mine":
					stone += int(building.get_meta("level", 1)) * 2
				"iron_mine":
					iron += int(building.get_meta("level", 1)) * 2
				"silver_mine":
					silver += int(building.get_meta("level", 1)) * 2
				"gold_mine":
					gold_mine_progress += float(building.get_meta("level", 1))
		if gold_mine_progress >= 12.0:
			rare_gold += 1
			gold_mine_progress -= 12.0
		_save_game()
		_refresh_hud()
	if training_time > 0.0:
		training_time -= delta
		if training_time <= 0.0:
			troops += 1
			var trained_unit := _make_soldier(_soldier_centroid() + Vector3(0.7, 0, 0.5))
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
		selection_ring.position = selected_soldier.position + Vector3(0, 0.06, 0)

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#40515a")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b8c0c2")
	environment.ambient_light_energy = 0.38
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 0.78
	env.environment = environment
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	sun.light_color = Color("#fff1dc")
	sun.light_energy = 0.92
	sun.shadow_enabled = true
	add_child(sun)
	_box(self, Vector3(-3, -0.55, 3), Vector3(110.0, 1.0, 110.0), Color("#59644f"), "Terrain")
	_box(self, Vector3(5, -0.015, -5), Vector3(30.0, 0.12, 30.0), Color("#827d70"), "CitadelCourtyard")
	_box(self, Vector3(5, 0.055, -5), Vector3(25.0, 0.08, 25.0), Color("#a39b89"), "InnerPaving")
	_make_road(Vector3(5, 0.14, -18), Vector3(5, 0.14, 8), 2.4)
	_make_road(Vector3(-8, 0.14, -5), Vector3(18, 0.14, -5), 2.2)
	_box(self, Vector3(5, 0.12, 2.5), Vector3(6.5, 0.08, 4.2), Color("#8f8878"), "PoolPlaza")
	_box(self, Vector3(5, 0.18, 2.5), Vector3(5.2, 0.06, 3.0), Color("#3a7d8a"), "HowzWater")
	_box(self, Vector3(5, 0.22, 2.5), Vector3(5.6, 0.04, 3.4), Color("#c4ad83"), "HowzRim")
	for side in [-1.0, 1.0]:
		_box(self, Vector3(5 + side * 2.8, 0.28, 2.5), Vector3(0.35, 0.35, 0.35), TURQUOISE, "PoolTileCorner")
	_box(self, Vector3(-21, 0.02, 0), Vector3(16.0, 0.14, 31.0), Color("#75664f"), "WesternProductionDistrict")
	_box(self, Vector3(4, 0.02, 20), Vector3(37.0, 0.14, 15.0), Color("#786a55"), "FrontWorkshopDistrict")
	_make_road(Vector3(5, 0.18, 10), Vector3(5, 0.18, 31), 3.2)
	_make_road(Vector3(-13, 0.18, -5), Vector3(-29, 0.18, -5), 2.6)
	_make_wall_ring()
	_make_persian_outer_districts()

func _build_camera() -> void:
	camera_pivot = Node3D.new()
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 31, 34)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 36.5
	camera.far = 220.0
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
	context_hint.text = "زمین را بکشید. جای خالی را لمس کنید تا بسازید."
	context_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label = context_hint
	info.add_child(context_hint)
	var action_scroll := ScrollContainer.new()
	action_scroll.custom_minimum_size = Vector2(330, 0)
	context_row.add_child(action_scroll)
	action_box = VBoxContainer.new()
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
		Vector3(-5, 0, -14), Vector3(1, 0, -14), Vector3(9, 0, -14), Vector3(15, 0, -14),
		Vector3(-5, 0, -8), Vector3(15, 0, -8), Vector3(-5, 0, -1), Vector3(15, 0, -1),
		Vector3(1, 0, 3), Vector3(9, 0, 3), Vector3(15, 0, 3)
	]
	var resource_slots := [
		Vector3(-20, 0, -12), Vector3(-26, 0, -12), Vector3(-20, 0, -5), Vector3(-26, 0, -5),
		Vector3(-20, 0, 2), Vector3(-26, 0, 2), Vector3(-20, 0, 9), Vector3(-26, 0, 9)
	]
	var workshop_slots := [
		Vector3(-10, 0, 19), Vector3(-4, 0, 19), Vector3(2, 0, 19), Vector3(8, 0, 19), Vector3(14, 0, 19),
		Vector3(-10, 0, 25), Vector3(-4, 0, 25), Vector3(2, 0, 25), Vector3(8, 0, 25), Vector3(14, 0, 25)
	]
	for pos in inner_slots + resource_slots + workshop_slots:
		build_slot_positions.append(pos)
		var marker := Node3D.new()
		marker.position = pos + Vector3(0, 0.10, 0)
		add_child(marker)
		var trim := Color("#817765") if pos.x > -12.0 and pos.z < 12.0 else Color("#77664f")
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_box(marker, Vector3(sx * 1.62, 0.0, sz * 1.62), Vector3(0.42, 0.12, 0.42), trim, "PlotCorner")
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
	_create_building("citadel", Vector3(5, 0, -8), 1)
	_create_building("barracks", Vector3(13, 0, -2), 1)
	_create_building("tower", Vector3(-3, 0, -2), 1)
	_create_building("storehouse", Vector3(13, 0, -12), 1)
	_create_building("lumber", Vector3(-20, 0, -5), 1)
	_create_building("farm", Vector3(-20, 0, 2), 1)
	_create_building("well", Vector3(-26, 0, 2), 1)
	for i in range(8):
		soldiers.append(_make_soldier(Vector3(2.0 + float(i) * 0.45, 0, 1.0)))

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
	_box(root, Vector3(0, 0.12, 0), Vector3(footprint, 0.24, footprint), Color("#75664f"), "Foundation")
	match kind:
		"citadel":
			var wall_h := 1.55 * h
			_box(root, Vector3(0, wall_h * 0.5, 0), Vector3(3.6, wall_h, 3.6), tier, "KeepBody")
			_box(root, Vector3(0, wall_h + 0.12, 0), Vector3(3.9, 0.24, 3.9), tier.darkened(0.18), "Parapet")
			for corner in [Vector3(-1.55, 0, -1.55), Vector3(1.55, 0, -1.55), Vector3(-1.55, 0, 1.55), Vector3(1.55, 0, 1.55)]:
				_cylinder(root, corner + Vector3(0, wall_h * 0.55, 0), 0.55, wall_h * 1.1, STONE_LIGHT, 12)
				_dome(root, corner + Vector3(0, wall_h * 1.15, 0), 0.48, TURQUOISE)
			_box(root, Vector3(0, 0.55, 2.05), Vector3(1.8, 1.1, 0.55), tier.lightened(0.08), "Iwan")
			_box(root, Vector3(0, 0.2, 2.45), Vector3(2.2, 0.18, 1.1), STONE_LIGHT, "IwanSteps")
			if level >= 5:
				_box(root, Vector3(-2.4, wall_h * 0.4, 0), Vector3(1.4, wall_h * 0.75, 2.4), tier, "LeftWing")
				_box(root, Vector3(2.4, wall_h * 0.4, 0), Vector3(1.4, wall_h * 0.75, 2.4), tier, "RightWing")
			if level >= 12:
				_box(root, Vector3(0, wall_h * 0.7, 0), Vector3(3.8, 0.12, 3.8), TURQUOISE, "KashiBand")
			if level >= 14:
				_dome(root, Vector3(0, wall_h + 1.1, 0), 1.15, TURQUOISE)
				_dome(root, Vector3(-2.2, wall_h + 0.55, 0), 0.55, TURQUOISE)
				_dome(root, Vector3(2.2, wall_h + 0.55, 0), 0.55, TURQUOISE)
			if level >= 17:
				_dome(root, Vector3(0, wall_h + 1.55, 0), 0.45, GOLD)
		"barracks", "tower", "storehouse", "market", "academy":
			_box(root, Vector3(0, 0.7 * h, 0), Vector3(footprint * 0.9, 1.2 * h, footprint * 0.9), tier, "Body")
			_roof(root, Vector3(0, 1.35 * h, 0), footprint * 0.95, footprint * 0.95, _roof_color(level))
		"lumber", "farm", "well", "gold_mine", "silver_mine", "iron_mine":
			_box(root, Vector3(0, 0.45 * h, 0), Vector3(footprint * 0.85, 0.8 * h, footprint * 0.85), tier, "Body")
			_box(root, Vector3(0, 0.95 * h, 0), Vector3(footprint * 0.5, 0.2, footprint * 0.5), WOOD_LIGHT, "Top")
		_:
			_box(root, Vector3(0, 0.6 * h, 0), Vector3(footprint * 0.88, 1.0 * h, footprint * 0.88), tier, "Body")
			_roof(root, Vector3(0, 1.2 * h, 0), footprint * 0.9, footprint * 0.9, _roof_color(level))
	_add_architectural_finish(root, kind, level, footprint, h, tier)

func _add_model_level_details(root: Node3D, kind: String, level: int) -> void:
	var tier := _tier_material(level)
	if level >= 14 and kind == "citadel":
		_dome(root, Vector3(0, 3.2, 0), 1.2, TURQUOISE)
		_dome(root, Vector3(-1.8, 2.4, 0), 0.5, TURQUOISE)
		_dome(root, Vector3(1.8, 2.4, 0), 0.5, TURQUOISE)
	elif level >= 7:
		_box(root, Vector3(0, 2.0, 0), Vector3(2.8, 0.1, 2.8), tier.darkened(0.1), "LevelBand")

func _add_architectural_finish(root: Node3D, kind: String, level: int, footprint: float, h: float, tier: Color) -> void:
	if level >= 9:
		_box(root, Vector3(0, 0.05, footprint * 0.48), Vector3(footprint * 0.6, 0.08, 0.2), STONE_LIGHT, "Threshold")
	if level >= 12:
		_box(root, Vector3(0, h * 0.9, 0), Vector3(footprint * 1.05, 0.08, footprint * 1.05), TURQUOISE, "TileEdge")

func _tier_material(level: int) -> Color:
	if level <= 3:
		return WOOD
	if level <= 6:
		return WOOD_LIGHT
	if level <= 8:
		return ADOBE
	if level <= 11:
		return STONE
	if level <= 13:
		return STONE_LIGHT
	return Color("#c9c2b0")

func _roof_color(level: int) -> Color:
	if level >= 14:
		return TURQUOISE
	if level >= 9:
		return Color("#8a6a4a")
	return Color("#6b4a32")

func _accent(level: int) -> Color:
	return GOLD if level >= 14 else TURQUOISE

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, label: String) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	mesh_instance.material_override = _material(color)
	mesh_instance.name = label
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mesh_instance)
	return mesh_instance

func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, sides: int) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	mesh_instance.material_override = _material(color)
	parent.add_child(mesh_instance)
	return mesh_instance

func _cone(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, sides: int) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.01
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	mesh_instance.material_override = _material(color)
	parent.add_child(mesh_instance)
	return mesh_instance

func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	return mat

func _roof(parent: Node3D, pos: Vector3, width: float, depth: float, color: Color) -> void:
	_box(parent, pos, Vector3(width, 0.18, depth), color, "Roof")

func _arch(parent: Node3D, pos: Vector3, width: float, color: Color) -> void:
	_box(parent, pos, Vector3(width, 0.35, 0.25), color, "Arch")

func _dome(parent: Node3D, pos: Vector3, radius: float, color: Color) -> void:
	var dome := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 1.35
	dome.mesh = mesh
	dome.position = pos
	dome.material_override = _material(color)
	parent.add_child(dome)

func _make_road(a: Vector3, b: Vector3, width: float) -> void:
	var mid := (a + b) * 0.5
	var length := a.distance_to(b)
	var road := _box(self, mid, Vector3(width, 0.09, length), Color("#c2ae88"), "StoneRoad")
	road.look_at(Vector3(b.x, mid.y, b.z), Vector3.UP)
	road.rotation.x = 0
	road.rotation.z = 0

func _apply_wall_upgrade() -> void:
	for node in get_children():
		if node is MeshInstance3D and (node.name == "OuterWall" or node.name == "WallTower"):
			node.scale.y = 1.0 + float(wall_level - 1) * 0.12

func _make_wall_ring() -> void:
	var cx := 5.0
	var cz := -5.0
	var half := 14.4
	for side in [-1, 1]:
		var x := cx + float(side) * half
		_box(self, Vector3(x, 1.05, cz), Vector3(1.35, 2.1, 29), STONE, "OuterWall")
		_box(self, Vector3(x, 2.18, cz), Vector3(1.65, 0.28, 29), STONE_LIGHT, "WallWalk")
		var z := cz + float(side) * half
		_box(self, Vector3(cx, 1.05, z), Vector3(29, 2.1, 1.35), STONE, "OuterWall")
		_box(self, Vector3(cx, 2.18, z), Vector3(29, 0.28, 1.65), STONE_LIGHT, "WallWalk")
	_box(self, Vector3(cx, 1.35, cz + half), Vector3(4.5, 2.7, 1.8), STONE_LIGHT, "GateHouse")
	_box(self, Vector3(cx, 2.9, cz + half), Vector3(5.0, 0.35, 2.2), TURQUOISE, "GateTile")
	_box(self, Vector3(cx, 0.35, cz + half + 1.2), Vector3(3.5, 0.25, 2.0), STONE, "GateStair")
	for x in [cx - half, cx + half]:
		for z in [cz - half, cz + half]:
			_cylinder(self, Vector3(x, 1.85, z), 1.45, 3.7, STONE_LIGHT, 16)
			_dome(self, Vector3(x, 4.45, z), 1.28, TURQUOISE)

func _make_persian_outer_districts() -> void:
	for x in [-28.0, -14.0]:
		_box(self, Vector3(x, 0.5, 0), Vector3(0.32, 1.0, 31.0), STONE, "OuterDistrictWall")
	_box(self, Vector3(-6.0, 0.5, 12.0), Vector3(17.0, 1.0, 0.32), STONE, "WorkshopDistrictWall")
	_box(self, Vector3(4, 0.5, 28.0), Vector3(37.0, 1.0, 0.32), STONE, "WorkshopDistrictWall")
	_box(self, Vector3(-28.2, 0.22, 3.0), Vector3(0.42, 0.12, 24.0), Color("#397d89"), "IrrigationCanal")
	for row in range(5):
		_box(self, Vector3(-22.8, 0.20, -8.0 + float(row) * 4.0), Vector3(8.0, 0.18, 1.15), Color("#8c754c"), "FarmRidge")

func _make_soldier(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	_cylinder(root, Vector3(0, 0.55, 0), 0.22, 1.0, Color("#4a5a48"), 8)
	_sphere_head(root, Vector3(0, 1.2, 0))
	add_child(root)
	return root

func _sphere_head(parent: Node3D, pos: Vector3) -> void:
	var head := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	head.mesh = mesh
	head.position = pos
	head.material_override = _material(Color("#c4a882"))
	parent.add_child(head)

func _soldier_centroid() -> Vector3:
	var acc := Vector3.ZERO
	var n := 0
	for unit in soldiers:
		if is_instance_valid(unit):
			acc += unit.position
			n += 1
	return acc / float(n) if n > 0 else Vector3(2, 0, 1)

func _open_world_map() -> void:
	if world_map_overlay == null:
		var script := load("res://scripts/world_map_overlay.gd")
		if script:
			world_map_overlay = script.new()
			add_child(world_map_overlay)
			if world_map_overlay.has_signal("action_requested"):
				world_map_overlay.action_requested.connect(_on_world_map_action)
	if world_map_overlay and world_map_overlay.has_method("show_map"):
		world_map_overlay.show_map()

func _on_world_map_action(target_type: String, target_id: String, action: String) -> void:
	context_hint.text = "%s روی %s" % [action, target_id]
	context_panel.visible = true

func _refresh_hud() -> void:
	if resource_label:
		resource_label.text = "چوب %d | سنگ %d | غذا %d | آب %d | نیرو %d" % [wood, stone, food, water, troops]

func _save_game() -> void:
	var data := {"wood": wood, "stone": stone, "food": food, "water": water, "troops": troops, "buildings": []}
	for b in buildings:
		if is_instance_valid(b):
			data["buildings"].append({"kind": b.get_meta("kind"), "x": b.position.x, "z": b.position.z, "level": b.get_meta("level")})
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	wood = int(data.get("wood", wood))
	stone = int(data.get("stone", stone))
	food = int(data.get("food", food))
	water = int(data.get("water", water))
	troops = int(data.get("troops", troops))
	for b in buildings:
		if is_instance_valid(b):
			b.queue_free()
	buildings.clear()
	for item in data.get("buildings", []):
		_create_building(str(item.get("kind", "storehouse")), Vector3(float(item.get("x", 0)), 0, float(item.get("z", 0))), clampi(int(item.get("level", 1)), 1, 18))

func _building_allowed_at_plot(kind: String, plot: Vector3) -> bool:
	if plot.x < -12.0:
		return kind in ["lumber", "farm", "gold_mine", "silver_mine", "iron_mine", "well"]
	if plot.z > 12.0:
		return kind in ["siege_workshop", "weapon_forge", "barracks", "cavalry", "archery", "market"]
	return not (kind in ["lumber", "farm", "gold_mine", "silver_mine", "iron_mine", "well", "siege_workshop"])

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touch_start = event.position
			touch_moved = false
		else:
			if not touch_moved:
				_handle_tap(event.position)
	elif event is InputEventScreenDrag:
		touch_moved = true
		if camera_pivot:
			camera_pivot.position.x -= event.relative.x * 0.04
			camera_pivot.position.z -= event.relative.y * 0.04
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_handle_tap(event.position)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if camera_pivot:
			camera_pivot.position.x -= event.relative.x * 0.04
			camera_pivot.position.z -= event.relative.y * 0.04

func _handle_tap(screen_pos: Vector2) -> void:
	if camera == null:
		return
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.001:
		return
	var t := -from.y / dir.y
	var hit := from + dir * t
	for b in buildings:
		if is_instance_valid(b) and Vector2(b.position.x - hit.x, b.position.z - hit.z).length() < 2.0:
			_select_building(b)
			return
	has_selected_plot = true
	selected_plot = hit
	selected_building = null
	context_panel.visible = true
	context_title.text = "ساخت‌وساز"
	context_hint.text = "نوع ساختمان را انتخاب کنید."
	_show_build_menu()

func _select_building(b: Node3D) -> void:
	selected_building = b
	selected_kind = str(b.get_meta("kind", ""))
	has_selected_plot = false
	context_panel.visible = true
	context_title.text = BUILDING_COSTS.get(selected_kind, {}).get("name", selected_kind) if selected_kind in BUILDING_COSTS else selected_kind
	context_hint.text = "سطح %d" % int(b.get_meta("level", 1))
	_clear_context_actions()
	_add_button(action_box, "ارتقاء", _upgrade_selected)
	_add_button(action_box, "بستن", _close_context)

func _clear_context_actions() -> void:
	for child in action_box.get_children():
		child.queue_free()

func _show_build_menu() -> void:
	_clear_context_actions()
	for key in BUILDING_COSTS.keys():
		if not _building_allowed_at_plot(str(key), selected_plot):
			continue
		var caption := str(BUILDING_COSTS[key]["name"])
		_add_button(action_box, caption, _begin_build.bind(str(key)))

func _begin_build(kind: String) -> void:
	if not has_selected_plot:
		return
	var cost: Dictionary = BUILDING_COSTS[kind]
	if wood < int(cost.wood) or stone < int(cost.stone):
		context_hint.text = "منابع کافی ندارید."
		return
	if _building_near(selected_plot, 2.7):
		context_hint.text = "این محل خالی نیست."
		return
	wood -= int(cost.wood)
	stone -= int(cost.stone)
	var made := _create_building(kind, selected_plot, 1)
	_select_building(made)
	_refresh_hud()
	_save_game()

func _upgrade_selected() -> void:
	if not is_instance_valid(selected_building):
		return
	var level := int(selected_building.get_meta("level", 1))
	if level >= 18:
		context_hint.text = "حداکثر سطح."
		return
	if wood < 40 or stone < 30:
		context_hint.text = "منابع کافی برای ارتقا نیست."
		return
	wood -= 40
	stone -= 30
	level += 1
	selected_building.set_meta("level", level)
	for child in selected_building.get_children():
		child.queue_free()
	_building_model(selected_building, str(selected_building.get_meta("kind")), level)
	context_hint.text = "سطح %d" % level
	_refresh_hud()
	_save_game()

func _close_context() -> void:
	context_panel.visible = false
	has_selected_plot = false
	selected_building = null
