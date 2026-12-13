extends Node2D
const SAVE_PATH := "user://persia_city_v1.json"
const INVENTORY_ITEMS := {
 "wood_crate":{"name":"بسته کنده چوب","kind":"bundle","resource":"wood","amount":500,"price":90},
 "stone_crate":{"name":"بسته سنگ","kind":"bundle","resource":"stone","amount":350,"price":110},
 "iron_crate":{"name":"بسته آهن","kind":"bundle","resource":"iron","amount":200,"price":150},
 "food_crate":{"name":"بسته آذوقه","kind":"bundle","resource":"food","amount":600,"price":85},
 "peace_8":{"name":"سپر صلح ۸ ساعته","kind":"shield","hours":8,"price":120},
 "peace_12":{"name":"سپر صلح ۱۲ ساعته","kind":"shield","hours":12,"price":165},
 "peace_24":{"name":"سپر صلح ۲۴ ساعته","kind":"shield","hours":24,"price":300},
 "peace_48":{"name":"سپر صلح ۴۸ ساعته","kind":"shield","hours":48,"price":560},
 "peace_72":{"name":"سپر صلح ۷۲ ساعته","kind":"shield","hours":72,"price":800}
}
const TILE_W := 112.0
const TILE_H := 58.0
const MATERIALS := {"wood_raw":Color("#805536"),"wood_finished":Color("#a87845"),"adobe":Color("#b98759"),"stone":Color("#9b9b8c"),"stone_smooth":Color("#c1bba8"),"royal":Color("#d0c4a4")}
const DATA := {
"citadel":{"name":"ارگ شاهنشاهی","cost":180,"income":0,"accent":Color("#b77c43")},
"gold_mine":{"name":"معدن طلا","cost":120,"income":8,"accent":Color("#d6a63c")},
"life_spring":{"name":"چشمه آب حیات","cost":110,"income":7,"accent":Color("#4e9eae")},
"lumber":{"name":"اردوگاه چوب‌بری","cost":100,"income":6,"accent":Color("#63834c")},
"farm":{"name":"مزرعه","cost":90,"income":5,"accent":Color("#9aab54")},
"granary":{"name":"انبار آذوقه","cost":100,"income":0,"accent":Color("#c79b57")},
"treasury":{"name":"خزانه","cost":140,"income":0,"accent":Color("#d6b45e")},
"barracks":{"name":"لشکرگاه","cost":150,"income":0,"accent":Color("#9c6245")},
"forge":{"name":"آهنگری","cost":130,"income":0,"accent":Color("#747b82")},
"training":{"name":"میدان تمرین","cost":120,"income":0,"accent":Color("#9d774e")},
"stable":{"name":"اصطبل","cost":130,"income":0,"accent":Color("#98704c")},
"workshop":{"name":"کارگاه مهندسی","cost":160,"income":0,"accent":Color("#777c78")},
"library":{"name":"کتابخانه","cost":190,"income":0,"accent":Color("#5d8790")},
"troop_academy":{"name":"دانشگاه فنون جنگ","cost":220,"income":0,"accent":Color("#b28a52")},
"watchtower":{"name":"برج دیدبانی","cost":170,"income":0,"accent":Color("#9a9585")}
}
var gold := 900
var coins := 500
var food := 500
var water := 400
var wood := 800
var stone := 500
var iron := 120
var inventory: Dictionary = {"wood_crate":2,"stone_crate":1,"iron_crate":1,"food_crate":1,"peace_8":1}
var active_shield_until := 0
var panel_mode := "build"
var market_page := 0
var inventory_page := 0
var buildings: Array[Dictionary] = []
var slots: Array[Vector2] = []
var selected := -1
var build_kind := ""
var build_page := 0
var camera_offset := Vector2.ZERO
var zoom := 1.0
var dragging := false
var drag_origin := Vector2.ZERO
var last_pointer := Vector2.ZERO
var status := "جایگاه خالی را انتخاب کنید؛ هر ساختمان را می‌توانید در هر جایگاه بسازید."
var tick := 0.0
var gold_tick := 0.0
var ui_buttons: Array[Dictionary] = []
var font: Font

func _ready() -> void:
	font = ThemeDB.fallback_font
	_make_slots()
	_load_game()
	if buildings.is_empty():
		_add_building("citadel",8,1)
		_add_building("gold_mine",2,1)
		_add_building("life_spring",14,1)
		_add_building("lumber",5,1)
		_add_building("farm",11,1)
	set_process(true)
	queue_redraw()

func _make_slots() -> void:
	var coords := [Vector2(-2,-1.7),Vector2(0,-2),Vector2(2,-1.7),Vector2(-3,-0.5),Vector2(-1,-0.5),Vector2(1,-0.5),Vector2(3,-0.5),Vector2(-3,1),Vector2(-1,1),Vector2(1,1),Vector2(3,1),Vector2(-2,2.4),Vector2(0,2.4),Vector2(2,2.4),Vector2(-4,2.2),Vector2(4,2.2),Vector2(0,4)]
	for c in coords:
		slots.append(Vector2((c.x-c.y)*TILE_W*0.5,(c.x+c.y)*TILE_H*0.5))

func _process(delta: float) -> void:
	tick += delta
	if tick >= 5.0:
		tick = 0.0
		for b in buildings:
			var income := int(DATA.get(str(b.kind),{}).get("income",0))*int(b.level)
			if b.kind == "life_spring": water += income
			elif b.kind == "lumber": wood += income
			elif b.kind == "farm": food += income
		gold_tick += 5.0
		if gold_tick >= 60.0:
			gold_tick = 0.0
			for b in buildings:
				if b.kind == "gold_mine": gold += maxi(1,int(float(b.level)/3.0))
		_save_game()
	if active_shield_until > 0 and Time.get_unix_time_from_system() >= active_shield_until:
		active_shield_until = 0
		_save_game()
	queue_redraw()

func _draw() -> void:
	var size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO,size),Color("#26382d"))
	for i in range(18):
		draw_circle(Vector2(float((i*173)%int(maxf(size.x,1))),float((i*97)%int(maxf(size.y,1)))),28,Color("#304735"))
	var center := _world_center()
	var ground := PackedVector2Array([center+Vector2(-510,-115)*zoom,center+Vector2(0,-360)*zoom,center+Vector2(510,-115)*zoom,center+Vector2(510,170)*zoom,center+Vector2(0,415)*zoom,center+Vector2(-510,170)*zoom])
	draw_colored_polygon(ground,Color("#71864d"))
	draw_polyline(PackedVector2Array([ground[0],ground[1],ground[2],ground[3],ground[4],ground[5],ground[0]]),Color("#a0a16a"),3)
	_draw_road(center+Vector2(-430,55)*zoom,center+Vector2(420,55)*zoom)
	_draw_road(center+Vector2(-30,-315)*zoom,center+Vector2(30,340)*zoom)
	for i in range(slots.size()):
		var p := center+slots[i]*zoom
		_draw_plot(p)
		var b := _building_at(i)
		if not b.is_empty():
			_draw_building(p,str(b.kind),int(b.level),i==selected)
		elif i==selected or not build_kind.is_empty():
			_draw_plot_highlight(p,i==selected)
	_draw_hud(size)
	_draw_build_panel(size)

func _world_center() -> Vector2:
	return get_viewport_rect().size*Vector2(0.50,0.55)+camera_offset

func _draw_road(a: Vector2,b: Vector2) -> void:
	draw_line(a+Vector2(0,8*zoom),b+Vector2(0,8*zoom),Color("#554b3c"),25*zoom,true)
	draw_line(a,b,Color("#b6a17b"),18*zoom,true)
	draw_line(a,b,Color("#d0bd94"),12*zoom,true)
	for i in range(1,15):
		var p := a.lerp(b,float(i)/15)
		draw_line(p+Vector2(-3,-4)*zoom,p+Vector2(3,4)*zoom,Color("#8f8065"),zoom)

func _draw_plot(p: Vector2) -> void:
	var w := 49.0*zoom
	var h := 25.0*zoom
	var d := PackedVector2Array([p+Vector2(0,-h),p+Vector2(w,0),p+Vector2(0,h),p+Vector2(-w,0)])
	draw_colored_polygon(d,Color("#9b936d"))
	draw_polyline(PackedVector2Array([d[0],d[1],d[2],d[3],d[0]]),Color("#d0bc8d"),2*zoom,true)
	draw_line(p+Vector2(-w*0.6,0),p+Vector2(w*0.6,0),Color(0.3,0.27,0.2,0.45),zoom)

func _draw_plot_highlight(p: Vector2,active: bool) -> void:
	var c := Color("#e8c66c") if active else Color("#d4d0a1")
	var d := PackedVector2Array([p+Vector2(0,-29)*zoom,p+Vector2(55,0)*zoom,p+Vector2(0,29)*zoom,p+Vector2(-55,0)*zoom,p+Vector2(0,-29)*zoom])
	draw_polyline(d,c,3*zoom,true)
	if not active: draw_string(font,p+Vector2(-5,5)*zoom,"+",HORIZONTAL_ALIGNMENT_LEFT,-1,18*zoom,c)

func _draw_building(p: Vector2,kind: String,level: int,is_selected: bool) -> void:
	var mat: Color = MATERIALS[_tier(level)]
	var accent: Color = DATA.get(kind,{}).get("accent",Color("#b78b55"))
	var h := (22.0+float(level)*1.25)*zoom
	var w := (27.0+float(level)*0.45)*zoom
	draw_ellipse(p+Vector2(0,12)*zoom,Vector2(40,14)*zoom,Color(0,0,0,0.28))
	var base := PackedVector2Array([p+Vector2(-w,-4*zoom),p+Vector2(0,9*zoom),p+Vector2(w,-4*zoom),p+Vector2(0,-17*zoom)])
	draw_colored_polygon(base,Color("#6d6756"))
	var top := p+Vector2(0,-h-12*zoom)
	var left := top+Vector2(-w,-8*zoom)
	var right := top+Vector2(w,-8*zoom)
	var front := p+Vector2(0,-8*zoom)
	var side := p+Vector2(w,8*zoom)
	draw_colored_polygon(PackedVector2Array([left,top,right,side,front,p+Vector2(-w,8*zoom)]),mat)
	draw_polygon(PackedVector2Array([top,right,side,front]),PackedColorArray([mat.lightened(0.17),mat.lightened(0.17),mat.darkened(0.25),mat.darkened(0.25)]))
	draw_polygon(PackedVector2Array([left,top,front,p+Vector2(-w,8*zoom)]),PackedColorArray([mat.lightened(0.08),mat.lightened(0.08),mat.darkened(0.1),mat.darkened(0.1)]))
	match kind:
		"citadel": _draw_citadel(p,top,w,level,mat,accent)
		"gold_mine": _draw_mine(top,p,accent)
		"life_spring": _draw_spring(top,p,accent)
		"lumber": _draw_lumber(top,p,accent)
		"farm": _draw_farm(p,accent)
		"barracks": _draw_barracks(top,accent)
		"watchtower": _draw_tower(top,accent)
		_: _draw_generic(top,accent,kind,level)
	if is_selected:
		var ring := PackedVector2Array([p+Vector2(0,-34)*zoom,p+Vector2(53,0)*zoom,p+Vector2(0,34)*zoom,p+Vector2(-53,0)*zoom,p+Vector2(0,-34)*zoom])
		draw_polyline(ring,Color("#f5d477"),3*zoom,true)
		draw_string(font,p+Vector2(-12,-h-25)*zoom,"Lv."+str(level),HORIZONTAL_ALIGNMENT_LEFT,-1,12*zoom,Color.WHITE)

func _draw_citadel(p: Vector2,top: Vector2,w: float,lv: int,mat: Color,accent: Color) -> void:
	var th := (8.0+float(lv)*0.8)*zoom
	for x in [-1.0,1.0]:
		for y in [-1.0,1.0]:
			var q := top+Vector2(x*w*0.76,y*8*zoom)
			draw_rect(Rect2(q+Vector2(-4*zoom,-th),Vector2(8*zoom,th)),mat.lightened(0.08))
			draw_rect(Rect2(q+Vector2(-5*zoom,-th-4*zoom),Vector2(10*zoom,5*zoom)),mat.darkened(0.12))
			if lv>=7: draw_line(q+Vector2(-5,-th-4)*zoom,q+Vector2(5,-th-4)*zoom,accent,2*zoom)
	draw_rect(Rect2(p+Vector2(-5,-12)*zoom,Vector2(10,19)*zoom),Color("#44372b"))
	draw_arc(p+Vector2(0,-12)*zoom,5*zoom,PI,TAU,16,accent,1.8*zoom,true)
	if lv>=5: draw_colored_polygon(PackedVector2Array([top+Vector2(-10,0)*zoom,top+Vector2(0,-12)*zoom,top+Vector2(10,0)*zoom]),accent)
	if lv>=14:
		draw_colored_polygon(PackedVector2Array([top+Vector2(-8,-2)*zoom,top+Vector2(0,-22)*zoom,top+Vector2(8,-2)*zoom]),Color("#3d8790"))
		draw_circle(top+Vector2(0,-21)*zoom,2*zoom,Color("#e4c477"))
	elif lv>=9:
		draw_colored_polygon(PackedVector2Array([top+Vector2(-7,-1)*zoom,top+Vector2(0,-14)*zoom,top+Vector2(7,-1)*zoom]),mat.lightened(0.2))

func _draw_mine(top: Vector2,p: Vector2,a: Color) -> void:
	draw_line(top+Vector2(-13,2)*zoom,top+Vector2(13,2)*zoom,Color("#493b2c"),3*zoom)
	draw_line(top+Vector2(-10,-2)*zoom,top+Vector2(-10,15)*zoom,Color("#493b2c"),2*zoom)
	draw_line(top+Vector2(10,-2)*zoom,top+Vector2(10,15)*zoom,Color("#493b2c"),2*zoom)
	draw_colored_polygon(PackedVector2Array([top+Vector2(-17,3)*zoom,top+Vector2(0,-8)*zoom,top+Vector2(17,3)*zoom]),a)
	for i in range(4): draw_circle(p+Vector2(-12+i*8,4)*zoom,2.2*zoom,Color("#d8c5a0"))

func _draw_spring(top: Vector2,p: Vector2,a: Color) -> void:
	draw_ellipse(p+Vector2(0,4)*zoom,Vector2(22,10)*zoom,Color("#397d89"))
	draw_ellipse(p+Vector2(0,2)*zoom,Vector2(16,7)*zoom,Color("#72c2c2"))
	draw_arc(p+Vector2(0,2)*zoom,18*zoom,PI,TAU,24,a,2*zoom,true)
	draw_rect(Rect2(top+Vector2(12,1)*zoom,Vector2(5,15)*zoom),Color("#806144"))

func _draw_lumber(top: Vector2,p: Vector2,a: Color) -> void:
	for i in range(3): draw_line(p+Vector2(-17+i*3,5)*zoom,p+Vector2(5+i*3,5)*zoom,Color("#805536"),4*zoom)
	draw_colored_polygon(PackedVector2Array([top+Vector2(-16,3)*zoom,top+Vector2(0,-8)*zoom,top+Vector2(16,3)*zoom]),a)
	draw_rect(Rect2(top+Vector2(-13,3)*zoom,Vector2(26,12)*zoom),Color("#9c7145"))

func _draw_farm(p: Vector2,a: Color) -> void:
	for row in range(3):
		draw_line(p+Vector2(-21,-2+row*5)*zoom,p+Vector2(21,-2+row*5)*zoom,Color("#665b37"),1.7*zoom)
		for col in range(5): draw_line(p+Vector2(-16+col*8,-4+row*5)*zoom,p+Vector2(-16+col*8,-1+row*5)*zoom,a,2*zoom)

func _draw_barracks(top: Vector2,a: Color) -> void:
	draw_colored_polygon(PackedVector2Array([top+Vector2(-18,3)*zoom,top+Vector2(0,-10)*zoom,top+Vector2(18,3)*zoom]),a)
	draw_rect(Rect2(top+Vector2(-15,3)*zoom,Vector2(30,13)*zoom),Color("#805a40"))
	draw_rect(Rect2(top+Vector2(-3,7)*zoom,Vector2(6,9)*zoom),Color("#342d27"))

func _draw_tower(top: Vector2,a: Color) -> void:
	draw_rect(Rect2(top+Vector2(-7,0)*zoom,Vector2(14,25)*zoom),Color("#a69d86"))
	draw_rect(Rect2(top+Vector2(-10,-5)*zoom,Vector2(20,7)*zoom),a)
	for i in range(3): draw_rect(Rect2(top+Vector2(-7+i*6,7)*zoom,Vector2(2,5)*zoom),Color("#4b4033"))

func _draw_generic(top: Vector2,a: Color,kind: String,level: int) -> void:
	var mat: Color = MATERIALS[_tier(level)]
	var wall_h := (12.0+float(level)/3.0)*zoom
	var wall_w := (13.0+float(level)*0.12)*zoom
	var wall := Rect2(top+Vector2(-wall_w,2*zoom),Vector2(wall_w*2,wall_h))
	draw_rect(wall,mat.darkened(0.08))
	# Functional silhouettes: each building has its own roof/profile and facade.
	match kind:
		"granary":
			draw_colored_polygon(PackedVector2Array([top+Vector2(-17,4)*zoom,top+Vector2(0,-12)*zoom,top+Vector2(17,4)*zoom]),a)
			draw_rect(Rect2(top+Vector2(-15,4)*zoom,Vector2(30,wall_h)),mat)
			draw_arc(top+Vector2(0,wall_h+3)*zoom,8*zoom,PI,TAU,16,Color("#d9bd82"),2*zoom)
		"treasury":
			draw_colored_polygon(PackedVector2Array([top+Vector2(-17,3)*zoom,top+Vector2(-11,-9)*zoom,top+Vector2(0,-14)*zoom,top+Vector2(11,-9)*zoom,top+Vector2(17,3)*zoom]),a)
			draw_rect(Rect2(top+Vector2(-4,8)*zoom,Vector2(8,wall_h-5*zoom)),Color("#44372b"))
			draw_circle(top+Vector2(0,2)*zoom,3*zoom,Color("#e4c477"))
		"forge":
			draw_colored_polygon(PackedVector2Array([top+Vector2(-17,4)*zoom,top+Vector2(-12,-7)*zoom,top+Vector2(12,-7)*zoom,top+Vector2(17,4)*zoom]),a)
			draw_rect(Rect2(top+Vector2(8,-13)*zoom,Vector2(6,15)*zoom),Color("#665b50"))
			draw_circle(top+Vector2(10,-16)*zoom,3*zoom,Color("#e88b42"))
			draw_rect(Rect2(top+Vector2(-4,8)*zoom,Vector2(9,wall_h-5*zoom)),Color("#493b32"))
		"stable":
			draw_colored_polygon(PackedVector2Array([top+Vector2(-19,3)*zoom,top+Vector2(0,-10)*zoom,top+Vector2(19,3)*zoom]),a)
			draw_rect(Rect2(top+Vector2(-17,3)*zoom,Vector2(34,wall_h)),mat)
			draw_rect(Rect2(top+Vector2(-5,7)*zoom,Vector2(10,wall_h-3*zoom)),Color("#49382c"))
			draw_line(top+Vector2(-14,8)*zoom,top+Vector2(14,8)*zoom,Color("#e0c18c"),2*zoom)
		"training":
			draw_colored_polygon(PackedVector2Array([top+Vector2(-18,3)*zoom,top+Vector2(0,-9)*zoom,top+Vector2(18,3)*zoom]),a)
			draw_rect(Rect2(top+Vector2(-16,3)*zoom,Vector2(32,wall_h)),mat)
			draw_line(top+Vector2(-10,6)*zoom,top+Vector2(10,6)*zoom,Color("#e3d1a5"),2*zoom)
			draw_line(top+Vector2(0,4)*zoom,top+Vector2(0,wall_h+3*zoom),Color("#72543a"),2*zoom)
		"workshop":
			draw_colored_polygon(PackedVector2Array([top+Vector2(-18,3)*zoom,top+Vector2(-12,-10)*zoom,top+Vector2(18,-10)*zoom,top+Vector2(18,3)*zoom]),a)
			draw_rect(Rect2(top+Vector2(-16,3)*zoom,Vector2(32,wall_h)),mat)
			draw_rect(Rect2(top+Vector2(7,-18)*zoom,Vector2(5,18)*zoom),Color("#77756d"))
			draw_circle(top+Vector2(9,-20)*zoom,3*zoom,Color("#a8a398"))
		"troop_academy":
			draw_colored_polygon(PackedVector2Array([top+Vector2(-19,4)*zoom,top+Vector2(-15,-12)*zoom,top+Vector2(0,-19)*zoom,top+Vector2(15,-12)*zoom,top+Vector2(19,4)*zoom]),a)
			draw_rect(Rect2(top+Vector2(-16,4)*zoom,Vector2(32,wall_h)),mat)
			draw_rect(Rect2(top+Vector2(-5,8)*zoom,Vector2(10,wall_h-5*zoom)),Color("#44372b"))
			draw_line(top+Vector2(-11,7)*zoom,top+Vector2(11,7)*zoom,Color("#e4d3a6"),2*zoom)
			for side in [-1.0,1.0]: draw_circle(top+Vector2(side*11,-3)*zoom,2.5*zoom,Color("#d8b66d"))
		"library":
			draw_colored_polygon(PackedVector2Array([top+Vector2(-17,3)*zoom,top+Vector2(-12,-10)*zoom,top+Vector2(12,-10)*zoom,top+Vector2(17,3)*zoom]),a)
			draw_rect(Rect2(top+Vector2(-15,3)*zoom,Vector2(30,wall_h)),mat)
			for row in range(2):
				draw_line(top+Vector2(-10,8+row*5)*zoom,top+Vector2(10,8+row*5)*zoom,Color("#e4d3a6"),2*zoom)
		_:
			draw_colored_polygon(PackedVector2Array([top+Vector2(-15,3)*zoom,top+Vector2(0,-8)*zoom,top+Vector2(15,3)*zoom]),a)
	# Visible construction progression: roof eaves, facade bands, and upper additions.
	if level>=4:
		draw_line(top+Vector2(-wall_w-3*zoom,4*zoom),top+Vector2(wall_w+3*zoom,4*zoom),a.lightened(0.2),2*zoom)
	if level>=7:
		draw_rect(Rect2(top+Vector2(-wall_w,wall_h*0.55),Vector2(wall_w*2,2*zoom)),mat.lightened(0.14))
	if level>=9:
		for side in [-1.0,1.0]:
			draw_rect(Rect2(top+Vector2(side*wall_w*0.62-1.5*zoom,wall_h*0.25),Vector2(3*zoom,5*zoom)),Color("#4b4033"))
	if level>=12:
		draw_line(top+Vector2(-wall_w,wall_h+2*zoom),top+Vector2(wall_w,wall_h+2*zoom),Color("#e1d6bd"),2*zoom)
	if level>=14:
		draw_colored_polygon(PackedVector2Array([top+Vector2(-8,-11)*zoom,top+Vector2(0,-20)*zoom,top+Vector2(8,-11)*zoom]),Color("#3d8790"))
		draw_circle(top+Vector2(0,-19)*zoom,1.8*zoom,Color("#e4c477"))
	if level>=16:
		for side in [-1.0,1.0]:
			draw_rect(Rect2(top+Vector2(side*wall_w-2*zoom,-2*zoom),Vector2(4*zoom,7*zoom)),mat.lightened(0.22))

func _tier(level: int) -> String:
	if level<=3: return "wood_raw"
	if level<=6: return "wood_finished"
	if level<=8: return "adobe"
	if level<=11: return "stone"
	if level<=13: return "stone_smooth"
	return "royal"

func draw_ellipse(center: Vector2,radii: Vector2,color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(25):
		var a := TAU*float(i)/24
		pts.append(center+Vector2(cos(a)*radii.x,sin(a)*radii.y))
	draw_colored_polygon(pts,color)

func _draw_hud(size: Vector2) -> void:
	draw_rect(Rect2(12,10,size.x-24,68),Color("#17251f",0.94),true)
	draw_string(font,Vector2(28,39),"PERSIA  •  فرمانروایی پارس",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("#f2dfb6"))
	draw_string(font,Vector2(size.x-430,38),"طلای کمیاب %d  |  سکه %d" % [gold,coins],HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#f3d48b"))
	draw_string(font,Vector2(28,65),"چوب %d  |  سنگ %d  |  آهن %d  |  آذوقه %d  |  آب %d" % [wood,stone,iron,food,water],HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#e6d5b5"))
	if active_shield_until>Time.get_unix_time_from_system():
		draw_string(font,Vector2(size.x-250,65),"سپر: "+_format_duration(int(active_shield_until-Time.get_unix_time_from_system())),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#9dd6e0"))
	draw_rect(Rect2(12,size.y-52,size.x-24,40),Color("#17251f",0.94),true)
	draw_string(font,Vector2(25,size.y-27),status,HORIZONTAL_ALIGNMENT_LEFT,size.x-50,15,Color("#f4e7c9"))

func _draw_build_panel(size: Vector2) -> void:
	var panel_h := minf(300.0,maxf(245.0,size.y-130.0))
	var panel := Rect2(size.x-214,78,202,panel_h)
	draw_rect(panel,Color("#17251f",0.97),true)
	draw_string(font,Vector2(panel.position.x+14,panel.position.y+23),"مدیریت فرمانروایی",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#f2dfb6"))
	ui_buttons.clear()
	var tabs := [{"id":"build","label":"ساخت"},{"id":"inventory","label":"کیف"},{"id":"market","label":"بازار"}]
	for i in range(tabs.size()):
		var tr := Rect2(panel.position.x+8+i*63,panel.position.y+30,59,23)
		draw_rect(tr,Color("#8d683a") if panel_mode==tabs[i].id else Color("#344638"),true)
		draw_string(font,tr.position+Vector2(8,16),tabs[i].label,HORIZONTAL_ALIGNMENT_LEFT,48,12,Color.WHITE)
		ui_buttons.append({"rect":tr,"action":"panel_"+str(tabs[i].id)})
	if panel_mode=="build":
		_draw_build_options(panel)
	elif panel_mode=="inventory":
		_draw_inventory_panel(panel)
	else:
		_draw_market_panel(panel)

func _draw_build_options(panel: Rect2) -> void:
	var kinds := ["gold_mine","life_spring","lumber","farm","granary","treasury","barracks","forge","training","stable","workshop","library","troop_academy","watchtower"]
	var page_count := int(ceil(float(kinds.size())/4.0))
	build_page = clampi(build_page,0,page_count-1)
	var first := build_page*4
	var last := mini(first+4,kinds.size())
	var y := panel.position.y+61
	for i in range(first,last):
		var kind: String = kinds[i]
		var r := Rect2(panel.position.x+9,y,184,24)
		draw_rect(r,Color("#566348") if build_kind==kind else Color("#344638"),true)
		draw_string(font,Vector2(r.position.x+7,r.position.y+16),str(DATA[kind].name),HORIZONTAL_ALIGNMENT_LEFT,170,12,Color("#f1e4c7"))
		ui_buttons.append({"rect":r,"action":"build","kind":kind})
		y += 26
	var nav_y := panel.position.y+169
	var prev := Rect2(panel.position.x+9,nav_y,48,23)
	var next := Rect2(panel.position.x+155,nav_y,38,23)
	draw_rect(prev,Color("#435546"),true)
	draw_rect(next,Color("#435546"),true)
	draw_string(font,prev.position+Vector2(17,16),"‹",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color.WHITE)
	draw_string(font,next.position+Vector2(13,16),"›",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color.WHITE)
	draw_string(font,Vector2(panel.position.x+67,nav_y+16),"%d / %d" % [build_page+1,page_count],HORIZONTAL_ALIGNMENT_CENTER,68,12,Color("#f2dfb6"))
	ui_buttons.append({"rect":prev,"action":"page_prev"})
	ui_buttons.append({"rect":next,"action":"page_next"})
	var up := Rect2(panel.position.x+9,panel.position.y+201,184,27)
	draw_rect(up,Color("#8d683a"),true)
	draw_string(font,Vector2(up.position.x+10,up.position.y+18),"ارتقای ساختمان انتخابی",HORIZONTAL_ALIGNMENT_LEFT,170,12,Color.WHITE)
	ui_buttons.append({"rect":up,"action":"upgrade"})
	var cancel := Rect2(panel.position.x+9,panel.end.y-31,184,23)
	draw_rect(cancel,Color("#60443b"),true)
	draw_string(font,Vector2(cancel.position.x+10,cancel.position.y+16),"لغو انتخاب ساخت",HORIZONTAL_ALIGNMENT_LEFT,170,12,Color.WHITE)
	ui_buttons.append({"rect":cancel,"action":"cancel"})

func _draw_inventory_panel(panel: Rect2) -> void:
	draw_string(font,Vector2(panel.position.x+10,panel.position.y+69),"منابع: چوب %d | سنگ %d" % [wood,stone],HORIZONTAL_ALIGNMENT_LEFT,180,11,Color("#f2dfb6"))
	draw_string(font,Vector2(panel.position.x+10,panel.position.y+85),"آهن %d | غذا %d" % [iron,food],HORIZONTAL_ALIGNMENT_LEFT,180,11,Color("#f2dfb6"))
	var ids: Array[String] = []
	for item_id in INVENTORY_ITEMS.keys():
		if int(inventory.get(item_id,0))>0: ids.append(str(item_id))
	var page_count := maxi(1,int(ceil(float(ids.size())/5.0)))
	inventory_page=clampi(inventory_page,0,page_count-1)
	var first := inventory_page*5
	var last := mini(first+5,ids.size())
	var y := panel.position.y+96
	for i in range(first,last):
		var item_id := ids[i]
		var r := Rect2(panel.position.x+8,y,186,27)
		draw_rect(r,Color("#344638"),true)
		draw_string(font,r.position+Vector2(5,12),str(INVENTORY_ITEMS[item_id].name),HORIZONTAL_ALIGNMENT_LEFT,176,10,Color("#f1e4c7"))
		draw_string(font,r.position+Vector2(5,24),"تعداد: %d" % int(inventory[item_id]),HORIZONTAL_ALIGNMENT_LEFT,80,10,Color("#e6cf9b"))
		ui_buttons.append({"rect":r,"action":"use_item","item_id":item_id})
		y += 29
	var prev := Rect2(panel.position.x+8,panel.end.y-55,42,21)
	var next := Rect2(panel.position.x+151,panel.end.y-55,42,21)
	draw_rect(prev,Color("#435546"),true)
	draw_rect(next,Color("#435546"),true)
	draw_string(font,prev.position+Vector2(14,15),"‹",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color.WHITE)
	draw_string(font,next.position+Vector2(14,15),"›",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color.WHITE)
	draw_string(font,Vector2(panel.position.x+57,panel.end.y-40),"%d / %d" % [inventory_page+1,page_count],HORIZONTAL_ALIGNMENT_CENTER,87,10,Color("#f2dfb6"))
	ui_buttons.append({"rect":prev,"action":"inventory_prev"})
	ui_buttons.append({"rect":next,"action":"inventory_next"})
	if active_shield_until>Time.get_unix_time_from_system():
		var remain := int(active_shield_until-Time.get_unix_time_from_system())
		draw_string(font,Vector2(panel.position.x+10,panel.end.y-13),"سپر فعال: "+_format_duration(remain),HORIZONTAL_ALIGNMENT_LEFT,180,11,Color("#9dd6e0"))
	else:
		draw_string(font,Vector2(panel.position.x+10,panel.end.y-13),"سپر صلح فعال نیست",HORIZONTAL_ALIGNMENT_LEFT,180,11,Color("#e5c28a"))

func _draw_market_panel(panel: Rect2) -> void:
	draw_string(font,Vector2(panel.position.x+10,panel.position.y+68),"سکه بازار: %d" % coins,HORIZONTAL_ALIGNMENT_LEFT,180,13,Color("#f2dfb6"))
	var ids: Array[String] = []
	for item_id in INVENTORY_ITEMS.keys(): ids.append(str(item_id))
	var page_count := int(ceil(float(ids.size())/6.0))
	market_page=clampi(market_page,0,page_count-1)
	var first := market_page*6
	var last := mini(first+6,ids.size())
	var y := panel.position.y+78
	for i in range(first,last):
		var item_id := ids[i]
		var item: Dictionary = INVENTORY_ITEMS[item_id]
		var r := Rect2(panel.position.x+8,y,186,27)
		draw_rect(r,Color("#344638"),true)
		draw_string(font,r.position+Vector2(5,12),str(item.name),HORIZONTAL_ALIGNMENT_LEFT,176,10,Color("#f1e4c7"))
		draw_string(font,r.position+Vector2(5,24),"خرید: %d سکه" % int(item.price),HORIZONTAL_ALIGNMENT_LEFT,100,10,Color("#e6cf9b"))
		ui_buttons.append({"rect":r,"action":"buy_item","item_id":item_id})
		y += 29
	var prev := Rect2(panel.position.x+8,panel.end.y-27,42,20)
	var next := Rect2(panel.position.x+151,panel.end.y-27,42,20)
	draw_rect(prev,Color("#435546"),true)
	draw_rect(next,Color("#435546"),true)
	draw_string(font,prev.position+Vector2(14,15),"‹",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color.WHITE)
	draw_string(font,next.position+Vector2(14,15),"›",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color.WHITE)
	draw_string(font,Vector2(panel.position.x+57,panel.end.y-13),"%d / %d" % [market_page+1,page_count],HORIZONTAL_ALIGNMENT_CENTER,87,10,Color("#f2dfb6"))
	ui_buttons.append({"rect":prev,"action":"market_prev"})
	ui_buttons.append({"rect":next,"action":"market_next"})

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP and event.pressed: zoom=clampf(zoom*1.08,0.65,1.45); queue_redraw()
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN and event.pressed: zoom=clampf(zoom/1.08,0.65,1.45); queue_redraw()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging=true
				drag_origin=event.position
				last_pointer=event.position
			else:
				dragging=false
				if drag_origin.distance_to(event.position)<8: _handle_tap(event.position)
	elif event is InputEventMouseMotion and dragging:
		var d: Vector2 = event.position-last_pointer
		if drag_origin.distance_to(event.position)>8: camera_offset+=d
		last_pointer=event.position
		queue_redraw()
	elif event is InputEventScreenTouch:
		if event.pressed: dragging=true; drag_origin=event.position; last_pointer=event.position
		else:
			dragging=false
			if drag_origin.distance_to(event.position)<14: _handle_tap(event.position)
	elif event is InputEventScreenDrag:
		camera_offset+=event.position-last_pointer
		last_pointer=event.position
		queue_redraw()

func _handle_tap(pos: Vector2) -> void:
	for item in ui_buttons:
		if item.rect.has_point(pos):
			if item.action=="build":
				build_kind=str(item.kind)
				status="نوع ساختمان انتخاب شد؛ هر جایگاه خالی را لمس کنید."
			elif str(item.action).begins_with("panel_"):
				panel_mode=str(item.action).trim_prefix("panel_")
				build_kind=""
			elif item.action=="use_item":
				_use_inventory_item(str(item.item_id))
			elif item.action=="buy_item":
				_buy_market_item(str(item.item_id))
			elif item.action=="inventory_prev": inventory_page=maxi(0,inventory_page-1)
			elif item.action=="inventory_next": inventory_page+=1
			elif item.action=="market_prev": market_page=maxi(0,market_page-1)
			elif item.action=="market_next": market_page+=1
			elif item.action=="page_prev":
				build_page=maxi(0,build_page-1)
			elif item.action=="page_next":
				build_page=mini(3,build_page+1)
			elif item.action=="upgrade": _upgrade_selected()
			else: build_kind=""; status="انتخاب ساخت لغو شد."
			queue_redraw()
			return
	var best := -1
	var dist_best := 999999.0
	for i in range(slots.size()):
		var d := (_world_center()+slots[i]*zoom).distance_to(pos)
		if d<dist_best: dist_best=d; best=i
	if best>=0 and dist_best<58*zoom:
		var existing := _building_at(best)
		if not build_kind.is_empty() and existing.is_empty():
			var cost := _building_cost(build_kind)
			if wood<cost.wood or stone<cost.stone or iron<cost.iron:
				status="منابع کافی نیست؛ چوب %d، سنگ %d و آهن %d لازم است." % [cost.wood,cost.stone,cost.iron]
			else:
				wood-=cost.wood
				stone-=cost.stone
				iron-=cost.iron
				_add_building(build_kind,best,1)
				status="ساختمان با مصرف منابع ساخته شد."
				build_kind=""
		elif not existing.is_empty():
			selected=best
			status="%s — سطح %d" % [DATA[str(existing.kind)].name,int(existing.level)]
		else:
			selected=best
			status="جایگاه خالی انتخاب شد؛ نوع ساختمان را از پنل انتخاب کنید."
		_save_game()
		queue_redraw()

func _building_at(slot: int) -> Dictionary:
	for b in buildings:
		if int(b.slot)==slot: return b
	return {}

func _add_building(kind: String,slot: int,level: int) -> void:
	buildings.append({"kind":kind,"slot":slot,"level":level})

func _building_cost(kind: String) -> Dictionary:
	var base := int(DATA.get(kind,{}).get("cost",100))
	return {"wood":int(ceil(base*0.45)),"stone":int(ceil(base*0.22)) if base>=120 else 0,"iron":int(ceil(base*0.06)) if base>=170 else 0}

func _upgrade_selected() -> void:
	var b := _building_at(selected)
	if b.is_empty(): status="ابتدا یک ساختمان را انتخاب کنید."
	elif int(b.level)>=18: status="این ساختمان به بالاترین سطح رسیده است."
	else:
		var lv := int(b.level)
		var cost_wood := 40*lv
		var cost_stone := 15*maxi(0,lv-2)
		var cost_iron := 5*maxi(0,lv-6)
		if wood<cost_wood or stone<cost_stone or iron<cost_iron:
			status="برای ارتقا منابع کافی نیست؛ چوب %d، سنگ %d و آهن %d لازم است." % [cost_wood,cost_stone,cost_iron]
		else:
			wood-=cost_wood
			stone-=cost_stone
			iron-=cost_iron
			b.level=lv+1
			status="%s به سطح %d ارتقا یافت." % [DATA[str(b.kind)].name,int(b.level)]
	_save_game()
	queue_redraw()

func _buy_market_item(item_id: String) -> void:
	if not INVENTORY_ITEMS.has(item_id): return
	var item: Dictionary = INVENTORY_ITEMS[item_id]
	var price := int(item.price)
	if coins<price:
		status="سکه بازار کافی نیست."
		return
	coins-=price
	inventory[item_id]=int(inventory.get(item_id,0))+1
	status=str(item.name)+" خریداری و به کیف اضافه شد."
	_save_game()

func _use_inventory_item(item_id: String) -> void:
	if not INVENTORY_ITEMS.has(item_id) or int(inventory.get(item_id,0))<=0: return
	var item: Dictionary = INVENTORY_ITEMS[item_id]
	if item.kind=="bundle":
		var resource_name := str(item.resource)
		var amount := int(item.amount)
		match resource_name:
			"wood": wood+=amount
			"stone": stone+=amount
			"iron": iron+=amount
			"food": food+=amount
		inventory[item_id]=int(inventory[item_id])-1
		status="%s باز شد؛ %d واحد به منابع اضافه شد." % [item.name,amount]
	elif item.kind=="shield":
		var now := int(Time.get_unix_time_from_system())
		if active_shield_until>now:
			status="ابتدا باید سپر فعال فعلی تمام شود؛ تمدید خودکار در این نسخه آزمایشی غیرفعال است."
			return
		active_shield_until=now+int(item.hours)*3600
		inventory[item_id]=int(inventory[item_id])-1
		status="سپر صلح %d ساعته فعال شد." % int(item.hours)
	_save_game()

func _format_duration(seconds: int) -> String:
	var hours := int(seconds/3600)
	var minutes := int((seconds%3600)/60)
	return "%02d:%02d" % [hours,minutes]

func _save_game() -> void:
	var f := FileAccess.open(SAVE_PATH,FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"gold":gold,"coins":coins,"food":food,"water":water,"wood":wood,"stone":stone,"iron":iron,"inventory":inventory,"active_shield_until":active_shield_until,"buildings":buildings}))

func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH): return
	var f := FileAccess.open(SAVE_PATH,FileAccess.READ)
	if f==null: return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data)!=TYPE_DICTIONARY: return
	gold=int(data.get("gold",gold)); coins=int(data.get("coins",coins)); food=int(data.get("food",food)); water=int(data.get("water",water))
	wood=int(data.get("wood",wood)); stone=int(data.get("stone",stone)); iron=int(data.get("iron",iron))
	active_shield_until=int(data.get("active_shield_until",0))
	var saved_inventory=data.get("inventory",{})
	if typeof(saved_inventory)==TYPE_DICTIONARY:
		for item_id in saved_inventory.keys():
			if INVENTORY_ITEMS.has(str(item_id)): inventory[str(item_id)]=maxi(0,int(saved_inventory[item_id]))
	var saved=data.get("buildings",[])
	if typeof(saved)==TYPE_ARRAY:
		for b in saved:
			if typeof(b)==TYPE_DICTIONARY and int(b.get("slot",-1))>=0 and int(b.get("slot",-1))<slots.size(): buildings.append(b)
