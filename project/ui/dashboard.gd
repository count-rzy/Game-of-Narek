extends Control

signal toggle_pause
signal finish
signal garage
signal fix_car

const Ledger = preload("../economy/ledger.gd")
const Profile = preload("../world/profile.gd")
const RED := Color("ff7355")
var ledger: Ledger

const AMBER := Color("ffbd52")
const WHITE := Color("fff7e7")
const SOFT := Color("cbd3d4")
const INK := Color(0.035,0.063,0.078,0.82)
const BORDER := Color(1,1,1,0.33)
var fingers := {}
var buttons := {}
var state
var paused := false
var crash_progress := -1.0
var safe := Rect2()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	safe = Rect2(Vector2.ZERO,size)
	if OS.get_name()=="Android":
		var available := DisplayServer.get_display_safe_area()
		if available.has_area():
			safe = safe.intersection(get_viewport().get_screen_transform().affine_inverse()*Rect2(available))
	var l := safe.position.x+34
	var r := safe.end.x-34
	var bottom := safe.end.y-30
	var top := safe.position.y+24
	buttons = {
		"left":Rect2(l,bottom-116,122,116),
		"right":Rect2(l+136,bottom-116,122,116),
		"brake":Rect2(r-252,bottom-116,117,116),
		"gas":Rect2(r-121,bottom-154,121,154),
		"pause":Rect2(r-63,top,63,63),
		"end":Rect2(r-138,top,63,63),
		"continue":Rect2(l+24,size.y/2+152,354,60),
		"repair":Rect2(l+24,size.y/2+82,354,54),
		"finish":Rect2(l+24,size.y/2+222,354,48)
	}
	clear_input()
	queue_redraw()


func clear_input() -> void:
	fingers.clear()


func controls() -> Vector3:
	var left := fingers.values().has("left") or Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right := fingers.values().has("right") or Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var gas := fingers.values().has("gas") or Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var brake := fingers.values().has("brake") or Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_SPACE)
	return Vector3(int(right)-int(left),int(gas),int(brake))


func _input(e: InputEvent) -> void:
	if not visible or crash_progress>=0.0:
		return
	if e is InputEventScreenTouch:
		_contact(e.index,e.position,e.pressed and not e.canceled,true)
	elif e is InputEventScreenDrag:
		_contact(e.index,e.position,true,false)
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		_contact(-1,e.position,e.pressed,true)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_contact(-1,e.position,true,false)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode==KEY_G and paused:
			if ledger.result.is_empty():
				finish.emit()
			garage.emit()
		elif e.physical_keycode==KEY_R:
			if ledger.result.is_empty():
				finish.emit()
			else:
				toggle_pause.emit()
		elif e.physical_keycode==KEY_F and paused:
			fix_car.emit()
		elif e.keycode in [KEY_ESCAPE,KEY_P,KEY_ENTER]:
			toggle_pause.emit()


func _contact(index: int, p: Vector2, down: bool, initial: bool) -> void:
	fingers.erase(index)
	if not down:
		return
	if initial:
		if paused:
			if buttons["continue"].has_point(p):
				toggle_pause.emit()
			elif buttons.repair.has_point(p):
				fix_car.emit()
			elif buttons.finish.has_point(p):
				if ledger.result.is_empty():
					finish.emit()
				else:
					garage.emit()
			return
		if buttons.end.has_point(p):
			finish.emit()
			return
		if buttons.pause.has_point(p):
			toggle_pause.emit()
			return
	if not paused:
		for action in ["left","right","brake","gas"]:
			if buttons[action].grow(5).has_point(p):
				fingers[index] = action
				return


func present(motion, stopped: bool) -> void:
	state = motion
	paused = stopped
	queue_redraw()


func _distance() -> String:
	if state.distance < 1000:
		return "%03d м" % int(state.distance)
	return ("%.2f км" % (floorf(state.distance/10.0)/100.0)).replace(".",",")


func _time() -> String:
	var seconds := int(state.elapsed)
	if seconds<3600:
		return "%02d:%02d" % [seconds/60,seconds%60]
	return "%d:%02d:%02d" % [seconds/3600,seconds/60%60,seconds%60]


func _panel(r: Rect2, bg: Color, outline := BORDER, radius := 17) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	style.border_color = outline
	draw_style_box(style,r)


func _text(p: Vector2, s: String, pt: int, col := WHITE, centre := false, bold := false) -> void:
	var font := ThemeDB.fallback_font
	var x := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x*0.5 if centre else 0.0
	if bold:
		draw_string_outline(font,p-Vector2(x,0),s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,1,col)
	draw_string(font,p-Vector2(x,0),s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,col)


func _draw() -> void:
	if state==null or ledger==null:
		return
	if crash_progress>=0.0:
		_crash_overlay()
		return
	var origin := safe.position+Vector2(34,24)
	if paused:
		_summary()
		return
	if ledger.impact_time>0:
		var red := RED
		red.a = ledger.impact_time*0.23
		draw_rect(Rect2(Vector2.ZERO,size),red)
	_wallet(origin)
	var bar := Vector2(size.x*0.5-160,origin.y+7)
	_panel(Rect2(bar,Vector2(320,60)),INK,Color.TRANSPARENT,12)
	_text(bar+Vector2(18,20),"ПРОБЕГ",13,AMBER,false,true)
	_text(bar+Vector2(18,47),_distance(),22,WHITE,false,true)
	draw_line(bar+Vector2(171,12),bar+Vector2(171,48),BORDER,1.5)
	_text(bar+Vector2(193,20),"ВРЕМЯ",13,AMBER,false,true)
	_text(bar+Vector2(193,47),_time(),22,WHITE,false,true)
	var driver := controls()
	for key in ["left","right","brake","gas"]:
		var r: Rect2 = buttons[key]
		var p := r.get_center()
		var hot: bool = {"left":driver.x<0,"right":driver.x>0,"gas":driver.y>0,"brake":driver.z>0}[key]
		var tint := AMBER if key!="brake" else Color("ff7556")
		_panel(r,tint if hot else INK,tint if hot or key=="gas" else BORDER,26)
		var fg := Color("192024") if hot else WHITE
		if key=="left" or key=="right":
			var sign_x := 1 if key=="left" else -1
			draw_polyline([p+Vector2(12*sign_x,-23),p+Vector2(-12*sign_x,0),p+Vector2(12*sign_x,23)],fg,8,true)
		else:
			var h := 54 if key=="gas" else 30
			for k in [-1,0,1]:
				draw_line(p+Vector2(14*k,-h*0.5-13),p+Vector2(14*k,h*0.5-13),fg,5,true)
			_text(Vector2(p.x,r.end.y-18),"ГАЗ" if key=="gas" else "ТОРМОЗ",17,fg,true,true)
	var dial := Vector2(size.x/2,safe.end.y-83)
	_panel(Rect2(dial-Vector2(100,54),Vector2(200,106)),INK,Color.TRANSPARENT,20)
	_text(dial+Vector2(-23,13),"%03d" % roundi(state.speed*3.6),52,WHITE,true,true)
	_text(dial+Vector2(55,-9),"D%d" % state.gear,20,AMBER,true,true)
	_text(dial+Vector2(55,13),"км/ч",15,SOFT,true)
	for i in 20:
		var color := AMBER if i<17 else Color("ff7250")
		draw_rect(Rect2(dial+Vector2(-83+i*8.4,28),Vector2(6,7)),color if i<state.revs*20 else BORDER)
	if state.elapsed==0.0 and not paused:
		var info := "Удерживайте ГАЗ для старта" if OS.get_name()=="Android" else "W A S D   /   стрелки   •   Пробел — тормоз"
		var hint := dial-Vector2(0,80)
		_panel(Rect2(hint-Vector2(210,23),Vector2(420,46)),INK,Color.TRANSPARENT,12)
		_text(hint+Vector2(0,6),info,18,WHITE,true)
	if ledger.notice_time>0:
		var tint := RED if ledger.impact_time>0.0 else AMBER
		_panel(Rect2(origin+Vector2(0,108),Vector2(292,42)),INK,Color.TRANSPARENT,10)
		_text(origin+Vector2(146,136),ledger.notice,18,tint,true,true)
	if ledger.save_failed:
		_text(Vector2(size.x*0.5,origin.y+106),"Не удалось сохранить прогресс",20,RED,true,true)
	for key in ["end","pause"]:
		var rect: Rect2 = buttons[key]
		_panel(rect,INK,BORDER)
		var cp := rect.get_center()
		if key=="end":
			draw_line(cp+Vector2(-12,-14),cp+Vector2(-12,15),WHITE,3,true)
			for row in 3:
				for col in 4:
					draw_rect(Rect2(cp+Vector2(-11+col*6,-14+row*6),Vector2(6,6)),WHITE if (row+col)%2==0 else Color("485058"))
		else:
			for sign_x in [-1,1]:
				draw_line(cp+Vector2(sign_x*6,-11),cp+Vector2(sign_x*6,11),WHITE,6,true)


func _coin(p: Vector2) -> void:
	draw_circle(p,13,AMBER)
	draw_circle(p,9,Color("b66a21"))
	_text(p+Vector2(0,5),"N",13,AMBER,true,true)


func _wallet(o: Vector2) -> void:
	_panel(Rect2(o,Vector2(292,98)),INK,Color.TRANSPARENT,16)
	_coin(o+Vector2(30,28))
	_text(o+Vector2(55,37),str(ledger.balance),26,WHITE,false,true)
	_text(o+Vector2(216,34),"Риск  %d" % ledger.earned,17,AMBER,true,true)
	_text(o+Vector2(16,66),"СОСТОЯНИЕ",14,SOFT,false,true)
	var colour := RED if ledger.condition<45 else Color("79d8b0")
	_text(o+Vector2(246,68),"%d%%" % ledger.condition,18,colour,true,true)
	draw_rect(Rect2(o+Vector2(17,78),Vector2(257,6)),BORDER)
	draw_rect(Rect2(o+Vector2(17,78),Vector2(2.57*ledger.condition,6)),colour)


func _summary() -> void:
	var results := not ledger.result.is_empty()
	var o := Vector2(safe.position.x+34,size.y*0.5-278)
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.018,0.03,0.045,0.22))
	_panel(Rect2(o,Vector2(402,562)),Color("10191ff5"),Color("ffffff20"),22)
	_text(o+Vector2(25,36),"N A R E K    /    "+Profile.NAMES[state.path.route].to_upper(),14,AMBER,false,true)
	_text(o+Vector2(24,82),ledger.result if results else "Пауза",34,RED if ledger.result=="Авария" else WHITE,false,true)
	_text(o+Vector2(26,115),_distance()+"    /    "+_time(),19,SOFT)
	draw_line(o+Vector2(24,137),o+Vector2(376,137),BORDER,1)
	var labels := ["Движение","Скорость","Близкие обгоны","За заезд"]
	var amounts := [ledger.base,ledger.fast,ledger.passes,ledger.earned]
	if ledger.result=="Авария":
		labels[3]="Потеряно"
	elif not results:
		labels[3]="Под риском"
	for i in 4:
		var y := 168+i*32
		var col := AMBER if i==3 else WHITE
		_text(o+Vector2(26,y),labels[i],19,col,false,i==3)
		var loss := i==3 and ledger.result=="Авария"
		_text(o+Vector2(325,y),("−" if loss else "+")+str(amounts[i]),20,RED if loss else col,true,true)
	draw_line(o+Vector2(24,282),o+Vector2(376,282),BORDER,1)
	_coin(o+Vector2(38,308))
	_text(o+Vector2(60,316),str(ledger.balance),22,AMBER,false,true)
	_text(o+Vector2(271,315),"Кузов  %d%%" % ledger.condition,18,WHITE,true)
	var cost := ledger.repair_price()
	var bank := ledger.balance-(ledger.earned if ledger.active else 0)
	var affordable := cost<=bank and cost>0
	var hint := "Ремонт  •  %d мон." % cost if affordable else "Не хватает %d мон." % (cost-bank)
	if cost==0:
		hint = "Машина исправна"
	elif ledger.condition==0 and not affordable:
		hint = "На старте бесплатно до 30%"
	if ledger.save_failed:
		_text(o+Vector2(201,348),"Сохранение недоступно",16,RED,true,true)
	elif ledger.condition==0 and affordable:
		_text(o+Vector2(201,348),"Без ремонта старт с 30%",16,SOFT,true)
	elif ledger.result!="Авария":
		var info := "Авария сжигает доход заезда"
		if results:
			info = "Зачтено заездов: %d" % ledger.runs if state.distance>=500 else "Монеты сохранены • до зачёта нужно 500 м"
		_text(o+Vector2(201,348),info,15,AMBER,true)
	_menu_button("repair",hint,Color("1c2b34"),WHITE if affordable else SOFT)
	_menu_button("continue","Новый заезд" if results else "Продолжить",AMBER,Color("1b2024"))
	_menu_button("finish","В гараж" if results else "Завершить заезд",Color("253944"),WHITE)


func _menu_button(action: String, caption: String, bg: Color, fg: Color) -> void:
	var area: Rect2 = buttons[action]
	_panel(area,bg,Color.TRANSPARENT,13)
	_text(area.get_center()+Vector2(0,7),caption,20,fg,true,true)


func _crash_overlay() -> void:
	# A short cinematic frame, without a blocking results panel until the car settles.
	var edges := smoothstep(0.0,0.19,crash_progress)
	var letterbox := size.y*0.065*edges
	draw_rect(Rect2(0,0,size.x,letterbox),Color(0.025,0.038,0.045,0.88))
	draw_rect(Rect2(0,size.y-letterbox,size.x,letterbox),Color(0.025,0.038,0.045,0.88))
	var flash := exp(-crash_progress*15.0)*0.20
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.72,0.16,0.08,flash))
	var reveal := smoothstep(0.10,0.30,crash_progress)
	var tone := AMBER
	tone.a = reveal
	_text(Vector2(size.x/2,letterbox*0.65+5),"С Т О Л К Н О В Е Н И Е",18,tone,true,true)
