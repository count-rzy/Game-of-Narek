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
const WIDTH := 424.0
var ledger: Ledger
var route := Profile.ALPINE
var section := 0
var slot := "repair"
var chosen := 0
var safe := Rect2()
var buttons := {}
var right := Vector2.ZERO
var center := 0.0
var active_finger := -10
var zoomed := false
var status := ""
var changed := false
var pressed := ""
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
	_layout()
	_select_section(0)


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
	right = Vector2(safe.end.x-WIDTH-22,safe.get_center().y-335)
	center = (safe.position.x+right.x)*0.5
	frame_changed.emit(size,center,center-safe.position.x)
	queue_redraw()


func _select_section(n: int) -> void:
	section = n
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
	if not pieces[0] in ["commit", "drive"]:
		sound_requested.emit("click")
	match pieces[0]:
		"tab": _select_section(int(pieces[1]))
		"group": _select_group(pieces[1])
		"item":
			chosen = int(pieces[1])
			status = ""
			_refresh()
		"commit": _commit()
		"route":
			route = int(pieces[1])
			queue_redraw()
		"drive": launch.emit()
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
			KEY_ENTER,KEY_SPACE: launch.emit()
			KEY_ESCAPE: _activate("cancel")
			KEY_LEFT: _activate("left")
			KEY_RIGHT: _activate("right")
			KEY_UP,KEY_DOWN: _activate("zoom")
	elif event is InputEventScreenTouch:
		_pointer(event.index,event.position,event.pressed,event.canceled)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		_pointer(-1,event.position,event.pressed,false)
	elif event is InputEventScreenDrag:
		_drag(event.index,event.position)
	elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		_drag(-1,event.position)
	else:
		return
	get_viewport().set_input_as_handled()


func _pointer(index: int, p: Vector2, down: bool, canceled: bool) -> void:
	if down and active_finger == -10:
		active_finger = index
		start_pos = p
		drag_origin = p
		pressed = ""
		for key in buttons:
			if buttons[key].has_point(p):
				pressed = key
				break
	elif not down and active_finger==index:
		var action := pressed
		active_finger = -10
		pressed = ""
		if not canceled and start_pos.distance_to(p)<26 and buttons.has(action) and buttons[action].has_point(p):
			_activate(action)


func _drag(index: int, p: Vector2) -> void:
	if active_finger!=index or not pressed.is_empty() or start_pos.x>=right.x:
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


func _draw() -> void:
	if not enabled or not ledger:
		return
	buttons.clear()
	_bay_ui()
	_panel(Rect2(right,Vector2(WIDTH,670)),PANEL,BORDER,22)
	_tabs()
	if slot=="repair":
		_repair()
	elif slot=="restore":
		_restore()
	else:
		_parts()
	_footer()



func _bay_ui() -> void:
	var x := safe.position.x+30
	var y := safe.position.y+26
	var bottom := safe.end.y-24
	var end := right.x-22
	var w := end-x
	_panel(Rect2(x,y,228,66),PANEL,BORDER,15)
	for j in 3:
		draw_line(Vector2(x+18+j*9,y+43),Vector2(x+26+j*9,y+20),HI,5,true)
	_text(Vector2(x+60,y+28),"N A R E K",15,HI,0,true)
	_text(Vector2(x+60,y+52),"Мой гараж",21,TEXT,0,true)
	_panel(Rect2(end-170,y,170,66),PANEL,BORDER,15)
	_coin(Vector2(end-141,y+33))
	_text(Vector2(end-19,y+42),str(ledger.balance),25,TEXT,2,true)
	_routes(Vector2(x,y+80),w)
	if changed:
		var middle := (x+228+end-170)*0.5
		_button("cancel",Rect2(middle-92,y+8,184,49),"Примерка    ×",INK,HI,18,HI)
	var row := bottom-146
	_button("left",Rect2(center-166,row-5,74,60),"‹",PANEL,TEXT,36,BORDER)
	_button("zoom",Rect2(center-81,row,162,50),"Отдалить" if zoomed else "Приблизить",PANEL,TEXT,17,BORDER)
	_button("right",Rect2(center+92,row-5,74,60),"›",PANEL,TEXT,36,BORDER)
	var health := ledger.condition
	var green := MINT if health>40 else ERROR
	var info := w-246
	_panel(Rect2(x,bottom-80,info,80),PANEL,BORDER,16)
	_text(Vector2(x+20,bottom-50),"КУЗОВ",13,MUTED,0,true)
	_text(Vector2(x+20,bottom-19),"%d%%" % health,23,green,0,true)
	draw_line(Vector2(x+114,bottom-61),Vector2(x+114,bottom-19),BORDER,1.5)
	_text(Vector2(x+136,bottom-50),"ПОКРЫТИЕ",13,MUTED,0,true)
	_text(Vector2(x+136,bottom-21),["Ржавчина","Защита","Глянец"][ledger.restoration],19,TEXT,0,true)
	if info>425:
		draw_line(Vector2(x+302,bottom-61),Vector2(x+302,bottom-19),BORDER,1.5)
		_text(Vector2(x+322,bottom-50),"ЗАЕЗДЫ",13,MUTED,0,true)
		_text(Vector2(x+322,bottom-21),str(ledger.runs),20,TEXT,0,true)
	_button("drive",Rect2(end-231,bottom-80,231,80),"В заезд   →",HI,INK,24)


func _routes(origin: Vector2, width: float) -> void:
	var captions := ["Хвойный лес", "Снег и лёд", "Узкая улица"]
	var accents := [Color("90d9a4"),Color("98d7ff"),Color("ff998c")]
	var step := (width+10.0)/3.0
	for i in Profile.NAMES.size():
		var pos := origin+Vector2(i*step,0)
		var rect := Rect2(pos,Vector2(step-10,66))
		var active := route==i
		var tint: Color = accents[i]
		buttons["route/"+str(i)] = rect
		_panel(rect,PANEL.lerp(tint,0.14) if active else PANEL,tint if active else BORDER,13)
		if active:
			draw_line(pos+Vector2(18,65),pos+Vector2(rect.size.x-18,65),tint,3.0,true)
		var compact := step<245
		var tx := 54 if compact else 70
		_route_icon(pos+Vector2(tx*0.5,33),i,tint)
		_text(pos+Vector2(tx,28),Profile.NAMES[i],16 if compact else 18,TEXT,0,true)
		_text(pos+Vector2(tx,51),captions[i],14,tint if active else MUTED)
		if step>=256:
			_text(pos+Vector2(rect.size.x-15,50),str(i+1),13,MUTED,2)


func _route_icon(p: Vector2, track: int, color: Color) -> void:
	if track==Profile.JAPAN:
		draw_circle(p+Vector2(6,-8),10,Color("c04a41"))
		for side in [-1,1]:
			draw_line(p+Vector2(10*side,-9),p+Vector2(12*side,17),color,3.5,true)
		draw_line(p+Vector2(-16,-2),p+Vector2(16,-2),color,3,true)
		draw_polyline([p+Vector2(-21,-13),p+Vector2(-14,-11),p+Vector2(14,-11),p+Vector2(21,-13)],color,4,true)
	elif track==Profile.WINTER:
		draw_colored_polygon([p+Vector2(-5,13),p+Vector2(9,-9),p+Vector2(22,13)],Color("5083ab"))
		draw_colored_polygon([p+Vector2(-22,13),p+Vector2(-4,-17),p+Vector2(14,13)],color)
		draw_colored_polygon([p+Vector2(-13,-2),p+Vector2(-4,-17),p+Vector2(5,-2),p+Vector2(-2,-6),p+Vector2(-5,-2),p+Vector2(-8,-5)],TEXT)
	else:
		draw_circle(p+Vector2(9,-9),8,HI)
		for j in 2:
			var base := p+Vector2(10-j*18,14)
			var h := 22+j*9
			for k in 2:
				var tip := base+Vector2(0,-h+k*9)
				draw_colored_polygon([tip,tip+Vector2(11,h-8),tip+Vector2(-11,h-8)],color if j==1 else Color("4e987c"))


func _tabs() -> void:
	for i in 3:
		var active := section==i
		var rect := Rect2(right+Vector2(13+133*i,14),Vector2(132,54))
		_button("tab/"+str(i),rect,Catalog.SECTIONS[i][0],RAISED if active else Color.TRANSPARENT,TEXT if active else MUTED,18)
		if active:
			draw_rect(Rect2(rect.position+Vector2(26,51),Vector2(80,3)),HI)
	var groups: Array = Catalog.SECTIONS[section][1]
	var cols := 3 if groups.size()>4 else 2
	var width := 390.0/cols
	for i in groups.size():
		var group: String = groups[i]
		var r := Rect2(right+Vector2(20+width*(i%cols),84+(i/cols)*49),Vector2(width-6,43))
		var on := slot==group
		_button("group/"+group,r,Catalog.GROUPS[group],Color("372d21") if on else INK,HI if on else MUTED,16,HI if on else BORDER)


func _repair() -> void:
	var x := right.x+23
	var y := right.y+166
	var hp := ledger.condition
	var tint := MINT if hp>40 else ERROR
	_text(Vector2(x,y),"СОСТОЯНИЕ КУЗОВА",15,MUTED,0,true)
	_text(Vector2(x,y+69),"%d%%" % hp,57,tint,0,true)
	for j in 20:
		var p := Vector2(x+j*19,y+88)
		draw_rect(Rect2(p,Vector2(16,10)),BORDER)
		draw_rect(Rect2(p,Vector2(16*clampf((hp-j*5)*0.2,0,1),10)),tint)
	_text(Vector2(x,y+154),"Повреждения",22,TEXT,0,true)
	for i in 2:
		var n := ledger.left if i==0 else ledger.right
		var rect := Rect2(x+i*194,y+173,184,82)
		_panel(rect,RAISED)
		_text(rect.position+Vector2(15,29),"Левая сторона" if i==0 else "Правая сторона",16,MUTED)
		_text(rect.position+Vector2(15,62),"%d%%" % n,23,TEXT if n==0 else ERROR,0,true)
	if hp==100:
		if ledger.restoration==0:
			_text(Vector2(x,y+304),"Вмятин нет. Уберите ржавчину",19)
			_text(Vector2(x,y+333),"в разделе «Реставрация».",19)
		else:
			_text(Vector2(x,y+304),"Машина готова. Подберите детали",19)
			_text(Vector2(x,y+333),"в разделах «Стиль» и «Техника».",19)
	else:
		_text(Vector2(x,y+304),"Ремонт выправит кузов и вернёт",19)
		_text(Vector2(x,y+333),"полную тягу и сцепление.",19)
		if hp==0:
			_text(Vector2(x,y+371),"Без ремонта старт с 30% прочности.",16,HI)


func _restore() -> void:
	var x := right.x+22
	var y := right.y+170
	_text(Vector2(x,y),"ВОССТАНОВЛЕНИЕ МЕТАЛЛА",15,MUTED,0,true)
	for i in 3:
		var item: Array = Catalog.SERVICE[i]
		var r := Rect2(x,y+24+i*81,380,71)
		var active := i==chosen
		var locked := i>ledger.restoration+1
		_panel(r,Color("372d21") if active else RAISED,HI if active else Color.TRANSPARENT)
		if not locked:
			buttons["item/"+str(i)] = r
		_text(r.position+Vector2(16,43),"0%d" % (i+1),18,HI if active else STOCK,0,true)
		_text(r.position+Vector2(61,43),item[1],20,MUTED if locked else TEXT,0,true)
		var amount := "%d мон." % item[2]
		if i<=ledger.restoration:
			amount = "Готово" if i==ledger.restoration else "Пройдено"
		elif locked:
			amount = "Позже"
		_text(r.position+Vector2(363,43),amount,16,MINT if i<=ledger.restoration else MUTED,2)
	_text(Vector2(x,y+301),Catalog.SERVICE[chosen][3],17,TEXT)
	_text(Vector2(x,y+335),"Результат сохраняется после покраски",16,MUTED)
	_text(Vector2(x,y+358),"и ремонта. Этапы необратимы.",16,MUTED)



func _parts() -> void:
	var parts: Array = Catalog.PARTS[slot]
	var y := right.y+194
	for i in parts.size():
		var rect := Rect2(right.x+20,y+i*60,384,53)
		var row: Array = parts[i]
		var on := i==chosen
		var installed: bool = ledger.installed[slot]==row[0]
		var owned := Catalog.owns(ledger.owned,slot,row[0])
		buttons["item/"+str(i)] = rect
		_panel(rect,Color("352d22") if on else RAISED,HI if on else Color.TRANSPARENT)
		var pos := rect.position
		if slot=="paint":
			draw_circle(pos+Vector2(26,26),13,Color("ffffff50"))
			draw_circle(pos+Vector2(26,26),11,row[4])
		else:
			_text(pos+Vector2(26,33),"%02d" % i,16,HI if on else MUTED,1,true)
		_text(pos+Vector2(50,33),row[1],18,TEXT,0,on)
		var label := "На авто" if installed else ("В наличии" if owned else "%d мон." % row[2])
		_text(pos+Vector2(368,33),label,16,MINT if owned else HI,2,true)
	if section==2:
		var base: float = Catalog.value(ledger.installed,slot)
		var value: float = parts[chosen][4]
		var unit := "мс" if slot=="clutch" else "%"
		var mult := 1000.0 if slot=="clutch" else 100.0
		var title: String = {"engine":"Тяга","brakes":"Усилие","suspension":"Крен","tires":"Сцепление",
			"clutch":"Смена передачи","gearbox":"Длина передач"}[slot]
		_text(Vector2(right.x+24,y+223),title,17,MUTED)
		var metric := "%d → %d %s" % [roundi(base*mult),roundi(value*mult),unit]
		_text(Vector2(right.x+400,y+224),metric,20,HI if changed else TEXT,2,true)
		for j in 2:
			var w := clampf((base if j==0 else value)/(0.18 if slot=="clutch" else 1.42),0,1)
			var p := Vector2(right.x+24,y+239+j*11)
			draw_rect(Rect2(p,Vector2(376,6)),BORDER)
			draw_rect(Rect2(p,Vector2(376*w,6)),MUTED if j==0 else HI)
	_text(right+Vector2(22,522),parts[chosen][3],17,TEXT)
	if slot=="paint" and ledger.restoration==0:
		_text(right+Vector2(22,546),"Покраска не удаляет ржавчину.",16,MUTED)


func _footer() -> void:
	var action := _action()
	var cost := 0 if action=="install" else int(_part()[2])
	var affordable := cost<=ledger.balance
	var caption := "Установлено"
	match action:
		"repair": caption = "Ремонт   ·   %d мон." % cost
		"restore": caption = "Выполнить   ·   %d мон." % cost
		"buy": caption = "Купить   ·   %d мон." % cost
		"install": caption = "Установить"
		_:
			if slot=="repair":
				caption = "К реставрации" if ledger.restoration<2 else "К деталям"
			elif slot=="restore":
				caption = "Этап пройден"
	var live := (action!="" and affordable) or slot=="repair" and ledger.condition==100
	if not affordable and action!="":
		caption = "Не хватает %d мон." % (cost-ledger.balance)
	var key := "commit" if live else ""
	if slot=="repair" and ledger.condition==100:
		key = "group/restore" if ledger.restoration<2 else "tab/1"
	var msg := status
	if ledger.save_failed:
		msg = "Ошибка записи. Проверьте место на диске."
	elif msg.is_empty() and action=="buy":
		msg = "Покупка в коллекцию. Установка отдельно."
	elif msg.is_empty() and action=="install":
		msg = "Деталь уже куплена. Установка бесплатна."
	elif msg.is_empty() and slot=="repair" and ledger.condition==100 and ledger.restoration==0:
		msg = "Для зачёта проедьте 500 м и нажмите флаг."
	var need := ledger.required_runs(slot,_part()[0]) if action in ["buy","restore"] else 0
	if need>ledger.runs:
		key = ""
		live = false
		caption = "Заезды от 500 м   ·   %d / %d" % [ledger.runs,need]
		msg = "Завершайте поездки флагом без аварии."
	_text(right+Vector2(212,579),msg,16,ERROR if ledger.save_failed else (MINT if not status.is_empty() else MUTED),1)
	_button(key,Rect2(right+Vector2(20,593),Vector2(384,59)),caption,HI if live else RAISED,INK if live else MUTED,20)
