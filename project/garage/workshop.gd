extends Control

signal launch
signal sound_requested(kind: String)
signal preview(fit: Dictionary, stage: int)
signal frame_changed(view: Vector2, center: float, usable: float)
signal rotated(yaw: float, elevation: float)
signal zoom_changed(enabled: bool)

const Catalog = preload("catalog.gd")
const Profile = preload("../world/profile.gd")
const Ledger = preload("../economy/ledger.gd")
const Motion = preload("../driving/motion.gd")
const INK := Color("0b1117")
const PANEL := Color("131c22dc")
const HI := Color("e6b46d")
const TEXT := Color("f3f0e7")
const MUTED := Color("afbdc2")
const BORDER := Color("364752")
const RAISED := Color("232c30")
const MINT := Color("83deb6")
const ERROR := Color("ff8e68")
const STOCK := Color("627681")
const WIDTH := 350.0
var ledger: Ledger
var route := Profile.ALPINE
var section := 0
var slot := "repair"
var chosen := 0
var safe := Rect2()
var buttons := {}
var right := Vector2.ZERO
var available := 0.0
var page := "home"
var return_page := "home"
var stats := PackedFloat32Array()
var fitted_stats := PackedFloat32Array()
var center := 0.0
var active_finger := -10
var zoomed := false
var status := ""
var changed := false
var pressed := ""
var focus_key := ""
var hover_key := ""
var start_pos := Vector2.ZERO
var drag_origin := Vector2.ZERO
var enabled := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)


func open() -> void:
	enabled = true
	show()
	zoomed = false
	active_finger = -10
	pressed = ""
	focus_key = ""
	hover_key = ""
	_layout()
	page = "home"
	_select_group("repair")


func close() -> void:
	enabled = false
	hide()
	buttons.clear()
	active_finger = -10


func _layout() -> void:
	if not enabled:
		return
	safe = Rect2(Vector2.ZERO,size)
	if OS.get_name()=="Android":
		var area := DisplayServer.get_display_safe_area()
		if area.has_area():
			safe = safe.intersection(get_viewport().get_screen_transform().affine_inverse()*Rect2(area))
	right = Vector2(safe.position.x+24,safe.position.y+22)
	center = (right.x+WIDTH+safe.end.x)*0.5
	available = (safe.end.x-right.x-WIDTH)*0.5-18.0
	frame_changed.emit(size,center,available)
	queue_redraw()


func _select_section(n: int) -> void:
	section = n
	page = "groups"
	_select_group(Catalog.SECTIONS[n][1][0])


func _select_group(key: String) -> void:
	slot = key
	chosen = 0
	if slot=="restore":
		chosen = mini(2,ledger.restoration+1)
	elif Catalog.PARTS.has(slot):
		var parts: Array = Catalog.PARTS[slot]
		for i in parts.size():
			if parts[i][0]==ledger.installed[slot]:
				chosen = i
	status = ""
	_refresh()


func _refresh() -> void:
	var fit := ledger.installed.duplicate()
	var stage := ledger.restoration
	if Catalog.PARTS.has(slot):
		fit[slot] = Catalog.PARTS[slot][chosen][0]
	elif slot=="restore":
		stage = maxi(stage,chosen)
	changed = fit!=ledger.installed or stage!=ledger.restoration
	preview.emit(fit,stage)
	fitted_stats = _performance(ledger.installed,ledger.restoration)
	stats = _performance(fit,stage) if changed else fitted_stats
	queue_redraw()


func _part() -> Array:
	if slot=="restore":
		return Catalog.SERVICE[chosen]
	if slot=="repair":
		return ["repair","Ремонт",ledger.repair_price(),"",0]
	return Catalog.PARTS[slot][chosen]


func _action() -> String:
	if slot=="repair":
		return "repair" if ledger.condition<100 else ""
	if slot=="restore":
		return "restore" if chosen==ledger.restoration+1 else ""
	if not changed:
		return ""
	return "install" if Catalog.owns(ledger.owned,slot,_part()[0]) else "buy"


func _commit() -> void:
	var item := _part()
	var ok := false
	var action := _action()
	match action:
		"buy":
			ok = ledger.buy(slot,item[0])
			status = "Куплено. Теперь можно установить."
		"install":
			ok = ledger.install(slot,item[0])
			status = "Установлено на машину"
		"repair":
			ok = ledger.repair()
			status = "Кузов отремонтирован"
		"restore":
			ok = ledger.restore(chosen)
			status = "Работа выполнена"
	sound_requested.emit("confirm" if ok else "deny")
	if not ok:
		status = ""
	elif OS.is_debug_build():
		print("NAREK_SHOP ",action," ",slot," ",item[0]," ",ledger.balance)
	_refresh()


func _activate(key: String) -> void:
	var pieces := key.split("/")
	focus_key = ""
	hover_key = ""
	if not pieces[0] in ["commit", "launch"]:
		sound_requested.emit("click")
	match pieces[0]:
		"tab": _select_section(int(pieces[1]))
		"group":
			page = "item"
			_select_group(pieces[1])
		"item":
			chosen = int(pieces[1])
			status = ""
			_refresh()
		"commit": _commit()
		"route":
			route = int(pieces[1])
			queue_redraw()
		"drive","drive_row":
			if page!="routes":
				return_page = page
				page = "routes"
				queue_redraw()
		"launch":
			if page=="routes": launch.emit()
		"back": _back()
		"left": rotated.emit(-PI/4,0.0)
		"right": rotated.emit(PI/4,0.0)
		"zoom":
			zoomed = not zoomed
			zoom_changed.emit(zoomed)
			queue_redraw()
		"cancel":
			_select_group(slot)
			if slot=="restore":
				chosen = ledger.restoration
				_refresh()


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1,KEY_2,KEY_3: _activate("route/"+str(event.keycode-KEY_1))
			KEY_ENTER,KEY_SPACE:
				if focus_key!="" and buttons.has(focus_key): _activate(focus_key)
				else: _activate("launch" if page=="routes" else "drive")
			KEY_ESCAPE: _activate("back")
			KEY_LEFT: _activate("left")
			KEY_RIGHT: _activate("right")
			KEY_UP,KEY_DOWN: _keyboard_focus(-1 if event.keycode==KEY_UP else 1)
			KEY_Z: _activate("zoom")
	elif event is InputEventScreenTouch:
		_pointer(event.index,event.position,event.pressed,event.canceled)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		_pointer(-1,event.position,event.pressed,false)
	elif event is InputEventScreenDrag:
		_drag(event.index,event.position)
	elif event is InputEventMouseMotion:
		if event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			_drag(-1,event.position)
		else:
			var next := _hit(event.position)
			if hover_key!=next:
				hover_key = next
				queue_redraw()
	else:
		return
	get_viewport().set_input_as_handled()


func _pointer(index: int, p: Vector2, down: bool, canceled: bool) -> void:
	if down and active_finger == -10:
		active_finger = index
		start_pos = p
		drag_origin = p
		pressed = _hit(p)
		focus_key = ""
		queue_redraw()
	elif not down and active_finger==index:
		var action := pressed
		active_finger = -10
		pressed = ""
		queue_redraw()
		if not canceled and start_pos.distance_to(p)<26 and buttons.has(action) and buttons[action].has_point(p):
			_activate(action)


func _hit(p: Vector2) -> String:
	for key in buttons:
		if buttons[key].has_point(p): return key
	return ""


func _keyboard_focus(step: int) -> void:
	var keys: Array = []
	for key in buttons:
		if key=="back" or key=="commit" or key=="launch" or key=="drive" or key.begins_with("tab/") or key.begins_with("group/") or key.begins_with("item/") or key.begins_with("route/"):
			keys.append(key)
	if keys.is_empty(): return
	var previous := keys.find(focus_key)
	focus_key = keys[posmod(previous+step if previous>=0 else (0 if step>0 else keys.size()-1),keys.size())]
	queue_redraw()


func _drag(index: int, p: Vector2) -> void:
	if active_finger!=index or not pressed.is_empty() or start_pos.x<=right.x+WIDTH:
		return
	var delta := p-drag_origin
	drag_origin = p
	rotated.emit(delta.x*0.009,delta.y*0.006)


func _panel(r: Rect2, bg: Color, outline := Color.TRANSPARENT, radius := 12) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.border_color = outline
	draw_style_box(style,r)


func _text(p: Vector2, s: String, font_size: int, color := TEXT, align := 0, bold := false) -> void:
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var origin := p-Vector2(w*0.5*align,0)
	if bold:
		draw_string_outline(f,origin,s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,1,color)
	draw_string(f,origin,s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)


func _chamfer(r: Rect2, color: Color, cut := 9.0) -> void:
	var a := r.position
	var b := r.end
	draw_colored_polygon(PackedVector2Array([a,Vector2(b.x-cut,a.y),Vector2(b.x,a.y+cut),b,Vector2(a.x+cut,b.y),Vector2(a.x,b.y-cut)]),color)


func _button(key: String, rect: Rect2, caption: String, fill: Color, color: Color, font_size := 19, outline := Color.TRANSPARENT) -> void:
	if key!="": buttons[key] = rect
	var active := key!="" and key in [hover_key,focus_key,pressed]
	var accent := fill==HI
	var shade := fill.lightened(0.12) if active else fill
	_chamfer(rect,shade)
	if accent:
		draw_line(rect.position+Vector2(0,-2),Vector2(rect.end.x-12,rect.position.y-2),HI,2,true)
	else:
		draw_line(Vector2(rect.position.x+10,rect.end.y-1),rect.end-Vector2(0,1),outline if outline.a>0 else Color("73858a70"),1,true)
	_text(rect.get_center()+Vector2(0,font_size*0.34),caption,font_size,color,1,true)


func _coin(p: Vector2) -> void:
	draw_circle(p,14,Color("e6b46d"))
	draw_arc(p,10,0,TAU,24,Color("553b24"),1.5,true)
	_text(p+Vector2(0,5),"N",14,Color("34291c"),1,true)


# The catalogue and physics model (not UI-only values) supply every gauge.
# Flat, dry powertrain bench: neutral grade, no shoulder/weather, pristine body.
# A limited top speed is not a promise the engine can reach it on any road.
func _performance(fit: Dictionary, stage: int) -> PackedFloat32Array:
	var m := Motion.new(Profile.ALPINE)
	m.configure(fit,stage)
	var limit := m.speed_limit*3.6
	var t := 0.0
	while m.speed<100.0/3.6 and t<40.0:
		m._powertrain(1.0/60.0,true,false)
		t += 1.0/60.0
	m.speed = 100.0/3.6
	m.throttle = 0
	m.brake_pressure = 0
	var distance := 0.0
	for i in 1800:
		var previous := m.speed
		m._powertrain(1.0/60.0,false,true)
		distance += (previous+m.speed)/120.0
		if m.speed<=0: break
	return PackedFloat32Array([limit,t,distance,m.tire_gain*100.0])


func _back() -> void:
	match page:
		"routes":
			page = return_page
			queue_redraw()
		"item":
			_select_group(slot)
			if slot=="restore":
				chosen = ledger.restoration
				_refresh()
			page = "groups"
			queue_redraw()
		"groups":
			page = "home"
			_select_group("repair")
		_:
			if changed: _activate("cancel")


func _shade_left() -> void:
	# One graduated scrim instead of a stack of opaque dashboard cards.
	var a := safe.position.x
	var b := right.x+WIDTH+12.0
	var c := b+96.0
	var t := safe.position.y
	var d := safe.end.y
	draw_rect(Rect2(a,t,b-a,d-t),Color("0c141bdd"))
	draw_polygon(PackedVector2Array([Vector2(b,t),Vector2(c,t),Vector2(c,d),Vector2(b,d)]),PackedColorArray([Color("0c141bdd"),Color("0c141b00"),Color("0c141b00"),Color("0c141bdd")]))


func _draw() -> void:
	if not enabled or not ledger: return
	buttons.clear()
	_shade_left()
	var x := right.x
	var y := right.y
	var bottom := safe.end.y-24.0
	# The workshop has the visual language of a personalised racing logbook.
	draw_line(Vector2(x,y+4),Vector2(x+32,y+4),HI,3,true)
	_text(Vector2(x+42,y+9),"N A R E K   /   M O T O R W O R K S",12,HI,0,true)
	var heading := "Мастерская"
	var trail := "KX-81   /   ТЮНИНГ"
	if page=="groups":
		heading = Catalog.SECTIONS[section][0]
		trail = "МАСТЕРСКАЯ   /   КАТЕГОРИИ"
	elif page=="item":
		heading = Catalog.GROUPS[slot]
		trail = "МАСТЕРСКАЯ   /   "+String(Catalog.SECTIONS[section][0]).to_upper()
	elif page=="routes":
		heading = "Маршрут"
		trail = "KX-81   /   СВОБОДНЫЙ ЗАЕЗД"
	_text(Vector2(x,y+57),heading,36,TEXT,0,true)
	_text(Vector2(x,y+94),trail,12,MUTED,0,true)
	if page!="home":
		_button("back",Rect2(x+WIDTH-95,y+68,95,42),"‹ Назад",Color("1e2a30ce"),TEXT,15)
	draw_line(Vector2(x,y+120),Vector2(x+WIDTH,y+120),Color("83909460"),1,true)
	_wallet()
	var row_top := y+130
	match page:
		"home": _home(row_top)
		"groups": _groups(row_top)
		"item": _items(row_top)
		"routes": _route_menu(row_top)
	_stats_panel(bottom-232.0)
	_action_panel(bottom)
	_camera_controls(bottom)
	for key in [hover_key,focus_key,pressed]:
		if key!="" and buttons.has(key):
			var rect: Rect2 = buttons[key]
			if key==focus_key: draw_rect(rect.grow(-1),HI,false,2)
			if key==pressed: draw_rect(rect,Color("e6b46d20"))


func _wallet() -> void:
	var x := safe.end.x-205.0
	var y := safe.position.y+22.0
	_chamfer(Rect2(x,y,181,62),Color("10191cdd"),12)
	_coin(Vector2(x+25,y+31))
	_text(Vector2(x+48,y+21),"КРЕДИТЫ",11,MUTED,0,true)
	_text(Vector2(x+167,y+47),str(ledger.balance),30,TEXT,2,true)
	draw_line(Vector2(x+48,y+27),Vector2(x+167,y+27),Color("68727480"),1,true)


func _row(key: String, top: float, title: String, label := "", selected := false, muted := false, swatch = null) -> void:
	var x := right.x
	var r := Rect2(x,top,WIDTH,45)
	var active := key!="" and key in [hover_key,focus_key,pressed]
	if selected or active:
		_chamfer(r,Color("5a452d9f") if selected else Color("63757d37"),7)
		draw_line(Vector2(x,top+7),Vector2(x,top+36),HI if selected else MUTED,3,true)
	draw_line(Vector2(x+3,top+44),r.end-Vector2(0,1),Color("82929839"),1,true)
	if key!="": buttons[key] = r
	var tx := x+13.0
	if swatch is Color:
		draw_circle(Vector2(x+20,top+23),10,Color("d4cbbe"))
		draw_circle(Vector2(x+20,top+23),8,swatch)
		tx = x+38.0
	var limit := r.end.x-14-tx
	if label!="": limit -= ThemeDB.fallback_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+9
	_text(Vector2(tx,top+29),title,19 if limit>=ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x else 15,MUTED if muted else TEXT,0,selected)
	if label!="":
		_text(Vector2(r.end.x-13,top+29),label,15,MINT if label in ["На авто","Есть","Готово"] else (HI if selected else MUTED),2,true)


func _section_icon(p: Vector2, kind: int, c: Color) -> void:
	match kind:
		0:
			# Open-ended service spanner, with a round box end.
			draw_line(p+Vector2(-8,8),p+Vector2(7,-7),c,4,true)
			draw_arc(p+Vector2(9,-9),6,0.0,PI*1.52,16,c,2,true)
			draw_arc(p+Vector2(-9,9),5,0,TAU,20,c,2,true)
		1:
			# Machined rim.
			draw_arc(p,13,0,TAU,24,c,2,true)
			draw_arc(p,4,0,TAU,12,c,1.5,true)
			for i in 5:
				var a := TAU*i/5.0
				var v := Vector2(cos(a),sin(a))
				draw_line(p+v*5,p+v*11,c,2,true)
		2:
			# Inline powertrain silhouette.
			draw_polyline(PackedVector2Array([p+Vector2(-14,-6),p+Vector2(-8,-6),p+Vector2(-8,-11),p+Vector2(7,-11),p+Vector2(7,-6),p+Vector2(13,-6),p+Vector2(13,8),p+Vector2(-10,8),p+Vector2(-14,3),p+Vector2(-14,-6)]),c,2,true)
			draw_line(p+Vector2(-4,-16),p+Vector2(5,-16),c,2,true)
			draw_line(p+Vector2(0,-16),p+Vector2(0,-11),c,2,true)


func _home(top: float) -> void:
	var x := right.x
	var subtitles := ["Ремонт и реставрация","Кузов, цвет и характер","Мотор и ходовая часть"]
	for i in 3:
		var y := top+i*58.0
		var r := Rect2(x,y,WIDTH,54)
		var key := "tab/"+str(i)
		buttons[key] = r
		var active := key in [hover_key,focus_key,pressed]
		if active: _chamfer(r,Color("6b502f8c"))
		_section_icon(Vector2(x+23,y+25),i,HI if active else Color("b6c7c7"))
		_text(Vector2(x+51,y+23),Catalog.SECTIONS[i][0],23,TEXT,0,true)
		_text(Vector2(x+52,y+42),subtitles[i],13,MUTED)
		_text(Vector2(x+WIDTH-12,y+32),"›",27,HI if active else MUTED,2)
		draw_line(Vector2(x,y+53),Vector2(x+WIDTH,y+53),Color("82929840"),1,true)
	_row("drive_row",top+174,"Маршруты","›")
	var y := top+237
	_text(Vector2(x,y),"КУЗОВ  /  %s" % ["ПАТИНА","ЗАЩИТА","ГЛЯНЕЦ"][ledger.restoration],12,MUTED,0,true)
	_text(Vector2(x+WIDTH,y),"%d%%" % ledger.condition,15,MINT if ledger.condition>40 else ERROR,2,true)
	draw_rect(Rect2(x,y+10,WIDTH,3),Color("44555e"))
	draw_rect(Rect2(x,y+10,WIDTH*ledger.condition/100.0,3),MINT if ledger.condition>40 else ERROR)
	_text(Vector2(x,y+32),"ПОСЛЕДНИЙ  /  "+Profile.NAMES[route],13,MUTED)


func _groups(top: float) -> void:
	var groups: Array = Catalog.SECTIONS[section][1]
	for i in groups.size():
		var key: String = groups[i]
		var label := "›"
		if key=="repair": label = "%d%%" % ledger.condition
		elif key=="restore": label = ["Патина","Защита","Глянец"][ledger.restoration]
		_row("group/"+key,top+i*48,Catalog.GROUPS[key],label,false)


func _items(top: float) -> void:
	if slot=="repair":
		_row("",top,"Кузов","%d%%" % ledger.condition,true)
		_row("",top+48,"Левый борт","%d%%" % ledger.left)
		_row("",top+96,"Правый борт","%d%%" % ledger.right)
		_text(Vector2(right.x+12,top+169),"Ремонт возвращает полную тягу",15,MUTED)
		_text(Vector2(right.x+12,top+190),"и сцепление. Без ремонта: 30% при старте.",13,MUTED)
		return
	var parts: Array = Catalog.SERVICE if slot=="restore" else Catalog.PARTS[slot]
	for i in parts.size():
		var item: Array = parts[i]
		var locked := slot=="restore" and i>ledger.restoration+1
		var installed: bool = i==ledger.restoration if slot=="restore" else ledger.installed[slot]==item[0]
		var owned := i<=ledger.restoration if slot=="restore" else Catalog.owns(ledger.owned,slot,item[0])
		var label := ("Готово" if owned else "Позже" if locked else "%d N" % item[2]) if slot=="restore" else ("На авто" if installed else "Есть" if owned else "%d N" % item[2])
		_row("" if locked else "item/"+str(i),top+i*48,item[1],label,chosen==i,locked,item[4] if slot=="paint" else null)
	if slot=="paint":
		_text(Vector2(right.x+12,top+parts.size()*48+17),"Покраска не удаляет ржавчину.",14,MUTED)
	elif parts.size()<5:
		var detail := String(parts[chosen][3])
		_wrap_text(Vector2(right.x+12,top+parts.size()*48+20),detail,15,MUTED,WIDTH-24)


func _wrap_text(origin: Vector2, words: String, font_size: int, color: Color, width: float) -> void:
	var line := ""
	var y := origin.y
	for word in words.split(" "):
		var candidate := line+" "+word if not line.is_empty() else word
		if ThemeDB.fallback_font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width and not line.is_empty():
			_text(Vector2(origin.x,y),line,font_size,color)
			y += font_size+4
			line = word
		else:
			line = candidate
	if not line.is_empty(): _text(Vector2(origin.x,y),line,font_size,color)


func _route_menu(top: float) -> void:
	var labels := ["Хвойный лес","Снег и лёд","Узкая улица"]
	for i in Profile.NAMES.size():
		_row("route/"+str(i),top+i*48,Profile.NAMES[i],str(i+1)+"  /  "+labels[i],route==i)
	_text(Vector2(right.x+12,top+171),"Маршрут выбран. Подтвердите старт.",15,MUTED)
	_text(Vector2(right.x+12,top+194),"Примерка не изменяет установленные детали.",13,MUTED)


func _stats_panel(y: float) -> void:
	var x := right.x
	draw_line(Vector2(x,y+4),Vector2(x+WIDTH,y+4),Color("83909470"),1,true)
	_text(Vector2(x,y+24),"KX-81  /  ТЕЛЕМЕТРИЯ",12,HI,0,true)
	_text(Vector2(x+WIDTH,y+24),"СУХОЙ СТЕНД",11,MUTED,2)
	if stats.size()!=4: return
	var names := ["ЛИМИТ СКОРОСТИ","РАЗГОН 0–100","ТОРМОЖЕНИЕ 100–0","СЦЕПЛЕНИЕ ШИН"]
	var units := ["км/ч","с","м","%"]
	for i in 4:
		var col := i%2
		var row := int(i/2.0)
		var px := x+col*(WIDTH*0.5+8.0)
		var py := y+39.0+row*49.0
		var preview_diff := absf(stats[i]-fitted_stats[i])>0.02
		var number: String = ("%.1f" if i==1 or i==2 else "%.0f") % stats[i]
		_text(Vector2(px,py+4),names[i],11,MUTED)
		_text(Vector2(px,py+29),number,23,HI if preview_diff else TEXT,0,true)
		var w := ThemeDB.fallback_font.get_string_size(number,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x
		_text(Vector2(px+w+7,py+28),units[i],12,MUTED)
		if preview_diff:
			draw_circle(Vector2(px+w+42,py+19),3,MINT)
		draw_line(Vector2(px,py+36),Vector2(px+WIDTH*0.5-15,py+36),Color("82929830"),1,true)


func _action_panel(bottom: float) -> void:
	var x := right.x
	var y := bottom-72.0
	if page=="routes":
		_button("launch",Rect2(x,y,WIDTH,56),"Начать заезд  →",HI,INK,20)
		return
	if page!="item":
		_button("drive",Rect2(safe.end.x-203,bottom-55,179,55),"В заезд  →",HI,INK,19)
		if page=="home":
			_text(Vector2(x+12,y+18),"NAREK MOTORWORKS  /  ГАРАЖ",12,MUTED,0,true)
		return
	var action := _action()
	var cost := 0 if action=="install" else int(_part()[2])
	var caption := "Установлено"
	var msg := status
	var key := "commit" if action!="" and cost<=ledger.balance else ""
	match action:
		"repair": caption = "Ремонт   ·   %d N" % cost
		"restore": caption = "Выполнить   ·   %d N" % cost
		"buy":
			caption = "Купить   ·   %d N" % cost
			if msg=="": msg = "Покупка и установка — отдельно."
		"install":
			caption = "Установить"
			if msg=="": msg = "Установка бесплатна."
		_:
			if slot=="repair": caption = "Кузов исправен"
			elif slot=="restore": caption = "Этап пройден"
	if action!="" and cost>ledger.balance: caption = "Не хватает %d N" % (cost-ledger.balance)
	var need := ledger.required_runs(slot,_part()[0]) if action in ["buy","restore"] else 0
	if need>ledger.runs:
		key = ""
		caption = "Заезды от 500 м  ·  %d / %d" % [ledger.runs,need]
		msg = "Завершайте поездки флагом без аварии."
	if ledger.save_failed: msg = "Ошибка записи. Проверьте место на диске."
	if msg!="": _text(Vector2(x+WIDTH*0.5,y+14),msg,13,ERROR if ledger.save_failed else (MINT if status!="" else MUTED),1)
	_button(key,Rect2(x,y+20,WIDTH,52),caption,HI if key!="" else RAISED,INK if key!="" else MUTED,18)
	_button("drive",Rect2(safe.end.x-203,bottom-55,179,55),"В заезд  →",HI,INK,19)


func _camera_controls(bottom: float) -> void:
	var y := bottom-60.0
	var frame := Rect2(center-166,y,332,60)
	_chamfer(frame,Color("10191ddb"),12)
	_text(Vector2(center,y-12),"ОБЗОР  /  КАМЕРА",11,Color("d5d7c9"),1,true)
	var left := Rect2(center-166,y,74,60)
	var middle := Rect2(center-81,y+5,162,50)
	var right_button := Rect2(center+92,y,74,60)
	buttons["left"] = left
	buttons["zoom"] = middle
	buttons["right"] = right_button
	for key in ["left","zoom","right"]:
		if key in [hover_key,focus_key,pressed]:
			draw_rect(buttons[key],Color("e6b46d21"))
	draw_line(Vector2(center-88,y+12),Vector2(center-88,y+48),Color("83909470"),1,true)
	draw_line(Vector2(center+88,y+12),Vector2(center+88,y+48),Color("83909470"),1,true)
	_text(left.get_center()+Vector2(0,10),"‹",32,HI,1,true)
	_text(middle.get_center()+Vector2(0,6),"Отдалить" if zoomed else "Приблизить",17,TEXT,1,true)
	_text(right_button.get_center()+Vector2(0,10),"›",32,HI,1,true)
	if changed:
		_button("cancel",Rect2(center-92,y-67,184,44),"Примерка   ×",INK,HI,16,HI)
