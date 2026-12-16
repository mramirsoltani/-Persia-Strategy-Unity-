extends Node3D
signal return_to_city

const MONSTER_TEXTURES: Array[Texture2D] = [
	preload("res://assets/monsters/stone_golem.svg"),
	preload("res://assets/monsters/armored_scorpion.svg"),
	preload("res://assets/monsters/royal_griffin.svg"),
	preload("res://assets/monsters/desert_ogre.svg"),
	preload("res://assets/monsters/turquoise_serpent.svg"),
	preload("res://assets/monsters/fire_dragon.svg"),
]
const CAMP_TEXTURES: Array[Texture2D] = [
	preload("res://assets/camps/raider_camp.svg"),
	preload("res://assets/camps/fortified_outpost.svg"),
	preload("res://assets/camps/cavern_lair.svg"),
	preload("res://assets/camps/nomad_encampment.svg"),
	preload("res://assets/camps/watchtower_camp.svg"),
	preload("res://assets/camps/volcanic_nest.svg"),
]

var target_name := "اردوگاه دشمن"
var target_type := "demon"
var player_count := 8
var enemy_count := 6
var enemy_level := 1
var camp_level := 1
var player_units: Array[Node3D] = []
var enemy_units: Array[Node3D] = []
var battle_running := true
var tick := 0.0
var battle_label: Label
var result_label: Label

func configure_battle(name: String, kind: String, troops: int, rally: bool = false, level: int = 1) -> void:
	target_name = name
	target_type = kind
	enemy_level = clampi(level, 1, PersiaGameRules.MONSTER_MAX_LEVEL)
	camp_level = enemy_level
	player_count = clampi(troops, 1, 100)
	enemy_count = 8 if kind == "castle" else 6
	if rally:
		player_count = mini(player_count + 10, 100)

func _ready() -> void:
	_build_arena()
	_build_hud()
	_spawn_armies()
	_update_status()

func _process(delta: float) -> void:
	if not battle_running:
		return
	tick += delta
	if tick < 0.8:
		return
	tick = 0.0
	_resolve_round()

func _build_arena() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(34, 24)
	ground.mesh = plane
	ground.position.y = -0.12
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#8d805e")
	ground.material_override = gm
	add_child(ground)

	var camera := Camera3D.new()
	camera.position = Vector3(0, 20, 25)
	camera.rotation_degrees = Vector3(-38, 0, 0)
	camera.current = true
	add_child(camera)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_energy = 1.25
	add_child(sun)

	_make_box(Vector3(0, 0.5, -8), Vector3(7, 1.0, 2.0), Color("#9c8060"))
	_add_enemy_camp_visual()
	for x in [-3.0, 3.0]:
		_make_box(Vector3(x, 1.15, -8), Vector3(0.7, 2.3, 0.7), Color("#a18b6b"))
	_make_box(Vector3(0, 0.18, 8), Vector3(12, 0.35, 0.6), Color("#78664c"))

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.03
	panel.anchor_right = 0.97
	panel.anchor_top = 0.02
	panel.anchor_bottom = 0.22
	layer.add_child(panel)
	var row := HBoxContainer.new()
	panel.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var title := Label.new()
	title.text = "لشکرکشی به " + target_name + "  •  سطح " + str(enemy_level) + "/۳۰"
	title.add_theme_font_size_override("font_size", 22)
	col.add_child(title)
	battle_label = Label.new()
	col.add_child(battle_label)
	result_label = Label.new()
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(result_label)
	var back := Button.new()
	back.text = "بازگشت به شهر"
	back.pressed.connect(func(): return_to_city.emit())
	row.add_child(back)

func _spawn_armies() -> void:
	for i in range(player_count):
		var unit := _make_unit(Vector3(-5.0 + float(i % 5) * 0.7, 0, 7.0 + float(i / 5) * 0.8), Color("#8c4c35"))
		player_units.append(unit)
	for i in range(enemy_count):
		var unit := _make_monster_unit(Vector3(-2.0 + float(i % 4) * 1.3, 0, -4.5 - float(i / 4) * 0.8), i)
		enemy_units.append(unit)

func _make_monster_unit(pos: Vector3, index: int) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var visual := Sprite3D.new()
	visual.texture = MONSTER_TEXTURES[index % MONSTER_TEXTURES.size()]
	visual.pixel_size = 0.00135
	var visual_stage := PersiaGameRules.monster_visual_stage(enemy_level)
	var stage_tints := [Color("#ffffff"), Color("#f0dfc0"), Color("#e8d19b"), Color("#d7c6a5"), Color("#f1d58a")]
	visual.modulate = stage_tints[visual_stage]
	# Keep creature dimensions natural across all levels; progression is shown through tier detail and combat stats.
	visual.position.y = 1.0
	visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	visual.shaded = false
	root.add_child(visual)
	return root

func _add_enemy_camp_visual() -> void:
	var camp := Sprite3D.new()
	var camp_index := absi(hash(target_name)) % CAMP_TEXTURES.size()
	camp.texture = CAMP_TEXTURES[camp_index]
	camp.pixel_size = 0.006
	var camp_stage := PersiaGameRules.monster_visual_stage(camp_level)
	var camp_tints := [Color("#ffffff"), Color("#e7dcc6"), Color("#d9c99e"), Color("#c8bda7"), Color("#e2c47f")]
	camp.modulate = camp_tints[camp_stage]
	camp.position = Vector3(0, 3.0, -10.5)
	camp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	camp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	camp.shaded = false
	add_child(camp)

func _make_unit(pos: Vector3, tint: Color) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var body := MeshInstance3D.new()
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.18
	body_mesh.bottom_radius = 0.25
	body_mesh.height = 0.72
	body.mesh = body_mesh
	body.position.y = 0.42
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	body.material_override = material
	root.add_child(body)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.17
	head_mesh.height = 0.34
	head.mesh = head_mesh
	head.position.y = 0.92
	var head_material := StandardMaterial3D.new()
	head_material.albedo_color = Color("#c5a27c")
	head.material_override = head_material
	root.add_child(head)
	return root

func _make_box(pos: Vector3, size: Vector3, tint: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	node.material_override = material
	add_child(node)

func _resolve_round() -> void:
	if player_units.is_empty() or enemy_units.is_empty():
		_finish_battle()
		return
	var monster_power_ratio := float(PersiaGameRules.monster_power(enemy_level)) / 100.0
	var camp_defense_ratio := float(PersiaGameRules.camp_defense(camp_level)) / 120.0
	var enemy_power_ratio := (monster_power_ratio + camp_defense_ratio) * 0.5
	var count := mini(player_units.size(), maxi(1, int(ceil(float(enemy_units.size()) / 2.0))))
	for i in range(count):
		if enemy_units.is_empty():
			break
		var victim: Node3D = enemy_units.pop_back()
		victim.queue_free()
	for i in range(mini(enemy_units.size(), maxi(1, int(ceil(float(player_units.size()) / 4.0 * enemy_power_ratio))))):
		if player_units.is_empty():
			break
		var victim: Node3D = player_units.pop_back()
		victim.queue_free()
	_update_status()
	if player_units.is_empty() or enemy_units.is_empty():
		_finish_battle()

func _update_status() -> void:
	if battle_label:
		battle_label.text = "نیروهای شما: %d  |  مدافعان: %d" % [player_units.size(), enemy_units.size()]

func _finish_battle() -> void:
	battle_running = false
	if enemy_units.is_empty():
		result_label.text = "پیروزی تاکتیکی! این نبرد نمایشی است؛ نتیجه هنوز به سرور و غنیمت واقعی متصل نیست."
	else:
		result_label.text = "سپاه شما شکست خورد. این نبرد نمایشی است و تلفات در حساب آنلاین ثبت نمی‌شود."
	_update_status()
