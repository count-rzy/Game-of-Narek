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
const PANEL := Color("10191ffe")
const HI := Color("ffbb53")
const TEXT := Color("faf8ef")
const MUTED := Color("acc0cc")
const BORDER := Color("364752")
const RAISED := Color("1c2a33")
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


func _button(key: String, rect: Rect2, caption: String, fill: Color, color: Color, font_size := 19, outline := Color.TRANSPARENT) -> void:
	if key!="":
		buttons[key] = rect
	_panel(rect,fill,outline,11)
	_text(rect.get_center()+Vector2(0,font_size*0.35),caption,font_size,color,1,true)


func _coin(p: Vector2) -> void:
	draw_circle(p,14,HI)
	draw_circle(p,10,Color("ae6620"))
	_text(p+Vector2(0,5),"N",14,HI,1,true)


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


func _draw() -> void:
	if not enabled or not ledger: return
	buttons.clear()
	var x := right.x
	var y := right.y
	var bottom := safe.end.y-24.0
	var card := Rect2(x,y,WIDTH,84)
	_panel(card,Color("111617f7"),Color("4c4d43"),2)
	draw_rect(Rect2(x,y,4,84),HI)
	_text(Vector2(x+18,y+25),"N A R E K  /  MOTOR WORKS",15,HI,0,true)
	_text(Vector2(x+18,y+56),"ТЮНИНГ-ГАРАЖ",26,TEXT,0,true)
	_text(Vector2(x+18,y+76),"KX-81  •  МАСТЕРСКАЯ",12,MUTED,0,true)
	_wallet()
	var breadcrumb := "МАСТЕРСКАЯ"
	if page=="groups": breadcrumb = Catalog.SECTIONS[section][0].to_upper()
	elif page=="item": breadcrumb = Catalog.GROUPS[slot].to_upper()
	elif page=="routes": breadcrumb = "ВЫБОР МАРШРУТА"
	var nav := Rect2(x,y+94,WIDTH,44)
	_panel(nav,Color("212926f7"),BORDER,2)
	_text(Vector2(x+16,y+121),breadcrumb,16,TEXT,0,true)
	if page!="home":
		_button("back",Rect2(x+WIDTH-90,y+96,86,40),"‹ Назад",RAISED,TEXT,15)
	var row_top := y+142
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
			draw_rect(rect.grow(-1),Color("ffbb53") if key==focus_key else Color("ffbb5370"),false,2)
			if key==pressed: draw_rect(rect,Color("00000032"))


func _wallet() -> void:
	var x := safe.end.x-222
	var y := safe.position.y+22
	_panel(Rect2(x,y,198,58),Color("111617f7"),Color("4c4d43"),2)
	_coin(Vector2(x+24,y+29))
	_text(Vector2(x+47,y+22),"БАЛАНС",12,MUTED,0,true)
	_text(Vector2(x+179,y+42),str(ledger.balance),27,TEXT,2,true)


func _row(key: String, top: float, title: String, label := "", selected := false, muted := false, swatch = null) -> void:
	var x := right.x
	var r := Rect2(x,top,WIDTH,45)
	var fill := Color("382d20fa") if selected else Color("151c20ef")
	_panel(r,fill,Color("6d5636") if selected else Color("343e42"),2)
	if selected: draw_rect(Rect2(x,top,4,45),HI)
	if key!="": buttons[key] = r
	var tx := x+15.0
	if swatch is Color:
		draw_circle(Vector2(x+20,top+23),10,Color("d4cbbe"))
		draw_circle(Vector2(x+20,top+23),8,swatch)
		tx = x+37.0
	var limit := r.end.x-14-tx
	if label!="": limit -= ThemeDB.fallback_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+9
	_text(Vector2(tx,top+28),title,17 if limit>=ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x else 15,MUTED if muted else TEXT,0,selected)
	if label!="":
		_text(Vector2(r.end.x-14,top+28),label,15,MINT if label in ["На авто","Есть","Готово"] else (HI if selected else MUTED),2,true)


func _home(top: float) -> void:
	for i in 3:
		var caption: String = Catalog.SECTIONS[i][0]
		_row("tab/"+str(i),top+i*48,caption,["2 услуги","4 категории","6 категорий"][i],false)
	_row("drive_row",top+144,"В заезд","›",false)
	var y := top+199
	_text(Vector2(right.x+12,y+12),"СОСТОЯНИЕ  %d%%   /   %s" % [ledger.condition,["Патина","Защита","Глянец"][ledger.restoration]],14,MINT if ledger.condition>40 else ERROR,0,true)
	_text(Vector2(right.x+12,y+34),"Последний маршрут: "+Profile.NAMES[route],14,MUTED)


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
	_panel(Rect2(x,y,WIDTH,154),Color("12191def"),Color("48514f"),2)
	_text(Vector2(x+12,y+21),"ХАРАКТЕРИСТИКИ",14,TEXT,0,true)
	_text(Vector2(x+WIDTH-12,y+21),"оценка • сухо",12,MUTED,2)
	if stats.size()!=4: return
	var names := ["Лимит скорости","Разгон 0–100","Торможение 100–0","Сцепление шин"]
	var units := ["км/ч","с","м","%"]
	var current := [stats[0]/210.0,clampf(1.0-stats[1]/30.0,0,1),clampf(1.0-stats[2]/60.0,0,1),stats[3]/125.0]
	var old := [fitted_stats[0]/210.0,clampf(1.0-fitted_stats[1]/30.0,0,1),clampf(1.0-fitted_stats[2]/60.0,0,1),fitted_stats[3]/125.0]
	for i in 4:
		var row := y+40+i*27
		var preview_diff := absf(stats[i]-fitted_stats[i])>0.02
		var value: String = (("%.1f" if i==1 or i==2 else "%.0f") % stats[i])+" "+units[i]
		_text(Vector2(x+12,row),names[i],14,MUTED)
		_text(Vector2(x+WIDTH-12,row),value,14,HI if preview_diff else TEXT,2,true)
		for j in 12:
			var seg := Rect2(x+13+j*27,row+5,24,5)
			draw_rect(seg,BORDER)
			var filled := clampf(current[i]*12-j,0,1)
			if filled>0: draw_rect(Rect2(seg.position,Vector2(seg.size.x*filled,5)),HI if preview_diff else Color("c9c9bb"))
			if preview_diff and old[i]*12>j and old[i]*12<=j+1:
				var px := seg.position.x+seg.size.x*clampf(old[i]*12-j,0,1)
				draw_line(Vector2(px,row+3),Vector2(px,row+12),MINT,2)


func _action_panel(bottom: float) -> void:
	var x := right.x
	var y := bottom-72.0
	if page=="routes":
		_button("launch",Rect2(x,y,WIDTH,56),"Начать заезд  →",HI,INK,20)
		return
	if page!="item":
		_button("drive",Rect2(safe.end.x-203,bottom-55,179,55),"В заезд  →",HI,INK,19)
		if page=="home":
			_text(Vector2(x+12,y+18),"ВЫБЕРИТЕ РАЗДЕЛ",13,MUTED,0,true)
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
	_button("left",Rect2(center-166,y,74,60),"‹",PANEL,TEXT,34,BORDER)
	_button("zoom",Rect2(center-81,y+5,162,50),"Отдалить" if zoomed else "Приблизить",PANEL,TEXT,17,BORDER)
	_button("right",Rect2(center+92,y,74,60),"›",PANEL,TEXT,34,BORDER)
	if changed:
		_button("cancel",Rect2(center-92,y-50,184,44),"Примерка   ×",INK,HI,16,HI)
