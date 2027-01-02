extends Control

signal toggle_pause
signal finish
signal garage
signal fix_car
signal cycle_rain_quality

const Ledger = preload("../economy/ledger.gd")
const Profile = preload("../world/profile.gd")
const RED := Color("ff7355")
# Licensed Barlow Condensed is used exclusively for instrument numerals.
const DIGITS = preload("fonts/BarlowCondensed_700Bold.ttf")
const DASH := Color(0.024,0.038,0.050,0.87)
const EDGE := Color(0.81,0.88,0.90,0.25)
const MUTED := Color("aebdc5")
const MINT := Color("85d9b2")
const DIAL_ARC_START := PI-0.16
const DIAL_ARC_END := TAU+0.16
const DIAL_RADIUS := Vector2(118,72)
const TICKS := 36
const STEER_TARGET := Vector2(158,150)
const STEER_FACE := Vector2(122,112)
const STEER_GAP := 20.0
const TOUCH_PAD := 5.0
var ledger: Ledger

const AMBER := Color("ffbd52")
const WHITE := Color("fff7e7")
const SOFT := Color("cbd3d4")
const BORDER := Color(1,1,1,0.33)
var fingers := {}
var buttons := {}
var state
var paused := false
var rain_quality := 1
var crash_progress := -1.0
var safe := Rect2()
var summary_origin := Vector2.ZERO
var summary_scale := 1.0
var dial_scale := 1.0
var dial_center := Vector2.ZERO
# Independent animation values; never participate in vehicle inputs.
var press := {"left":0.0,"right":0.0,"brake":0.0,"gas":0.0}
var indicated_revs := 0.0
var indicated_gear := 1
var shift_glint := 0.0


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
	_configure_layout(safe)


func _configure_layout(area: Rect2) -> void:
	# A narrow safe inset moves the whole touch layout inward, never clips a button.
	safe = area
	var l := safe.position.x+34
	var r := safe.end.x-34
	var bottom := safe.end.y-30
	var top := safe.position.y+24
	summary_scale = minf(1.0,minf(safe.size.x/470.0,safe.size.y/590.0))
	summary_origin = Vector2(l,clampf(safe.get_center().y-278*summary_scale,safe.position.y+8,safe.end.y-562*summary_scale-8))
	dial_center = Vector2(safe.get_center().x,safe.end.y-79)
	dial_scale = minf(1.0,maxf(0.60,(safe.size.x-660.0)/280.0))
	buttons = {
		"left":Rect2(Vector2(l,bottom-STEER_TARGET.y),STEER_TARGET),
		"right":Rect2(Vector2(l+STEER_TARGET.x+STEER_GAP,bottom-STEER_TARGET.y),STEER_TARGET),
		"brake":Rect2(r-252,bottom-116,117,116),
		"gas":Rect2(r-121,bottom-154,121,154),
		"pause":Rect2(r-63,top,63,63),
		"end":Rect2(r-138,top,63,63),
		"rain_quality":Rect2(r-minf(228.0,area.size.x*0.40),top,minf(228.0,area.size.x*0.40),56),
		"continue":_summary_area(Vector2(24,430),Vector2(354,60)),
		"repair":_summary_area(Vector2(24,360),Vector2(354,54)),
		"finish":_summary_area(Vector2(24,500),Vector2(354,48))
	}
	clear_input()
	queue_redraw()


func _summary_area(p: Vector2, extent: Vector2) -> Rect2:
	return Rect2(summary_origin+p*summary_scale,extent*summary_scale)


func clear_input() -> void:
	fingers.clear()
	for key in press:
		press[key]=0.0
	queue_redraw()


func _process(dt: float) -> void:
	if not visible or paused or crash_progress>=0.0 or state==null:
		return
	_animate_instruments(dt)


func _animate_instruments(dt: float) -> void:
	var driver := controls()
	var active := {"left":driver.x<0,"right":driver.x>0,"gas":driver.y>0,"brake":driver.z>0}
	var change := false
	for key in press:
		var old: float = press[key]
		press[key]=move_toward(old,1.0 if active[key] else 0.0,dt*(9.0 if active[key] else 5.5))
		change = change or not is_equal_approx(old,press[key])
	var target: float = clampf(state.revs,0.0,1.0)
	var previous := indicated_revs
	indicated_revs=lerpf(indicated_revs,target,1.0-exp(-dt*16.0))
	if absf(indicated_revs-target)<0.001:
		indicated_revs=target
	if indicated_gear!=state.gear:
		indicated_gear=state.gear
		shift_glint=1.0
	var old_glint := shift_glint
	shift_glint=move_toward(shift_glint,0.0,dt*3.0)
	if change or previous!=indicated_revs or old_glint!=shift_glint:
		queue_redraw()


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
		if e.physical_keycode==KEY_V and paused:
			cycle_rain_quality.emit()
		elif e.physical_keycode==KEY_G and paused:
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
			if buttons.rain_quality.has_point(p):
				cycle_rain_quality.emit()
			elif buttons["continue"].has_point(p):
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
			if buttons[action].grow(TOUCH_PAD).has_point(p):
				fingers[index] = action
				return


func present(motion, stopped: bool) -> void:
	if state!=motion:
		# A new drive must not inherit revs or a shift flash from the previous run.
		indicated_revs=clampf(motion.revs,0.0,1.0)
		indicated_gear=motion.gear
		shift_glint=0.0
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


func _text(p: Vector2, s: String, pt: int, col := WHITE, centre := false, bold := false) -> void:
	var font := ThemeDB.fallback_font
	var x := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x*0.5 if centre else 0.0
	if bold:
		draw_string_outline(font,p-Vector2(x,0),s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,1,col)
	draw_string(font,p-Vector2(x,0),s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,col)


# Chamfered glass/graphite instrument faces rather than large app-style buttons.
func _plate(r: Rect2, bg: Color, edge := EDGE, cut := 10.0) -> void:
	var e := r.end
	var p := r.position
	var corners := PackedVector2Array([p+Vector2(cut,0),Vector2(e.x-cut,p.y),Vector2(e.x,p.y+cut),e-Vector2(0,cut),e-Vector2(cut,0),Vector2(p.x+cut,e.y),Vector2(p.x,e.y-cut),p+Vector2(0,cut)])
	draw_colored_polygon(corners,bg)
	corners.append(corners[0])
	draw_polyline(corners,edge,1.3,true)


func _number(p: Vector2, value: String, pt: int, col := WHITE, centre := false) -> void:
	var x := DIGITS.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x*0.5 if centre else 0.0
	var base := p-Vector2(x,0)
	draw_string(DIGITS,base+Vector2(0,1),value,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,Color(0,0,0,0.62))
	draw_string(DIGITS,base,value,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,col)


func _control_face(key: String) -> void:
	var hit: Rect2 = buttons[key]
	var amount: float = press[key]
	var accent := RED if key=="brake" else AMBER
	# Animate the artwork only. The full target stays active while held.
	var steering := key in ["left","right"]
	var p := hit.get_center()+Vector2(0,amount*2.5)
	var scale := 1.0-0.075*amount
	var face := STEER_FACE if steering else Vector2(90,120 if key=="gas" else 90)
	face*=scale
	var r := Rect2(p-face*0.5,face)
	var fg := WHITE.lerp(accent,amount*0.87)
	var base := Color(0.026,0.046,0.06,0.72).lerp(Color(accent.r*0.21,accent.g*0.21,accent.b*0.21,0.9),amount)
	var border := Color(0.84,0.90,0.94,0.50).lerp(accent,amount)
	_plate(r,base,border,(18.0 if steering else 14.0)*scale)
	# A small accent rail is visible without flooding the road with solid colour.
	draw_line(r.position+Vector2(19,1),Vector2(r.end.x-19,r.position.y+1),fg,1.6,true)
	if steering:
		var direction := -1.0 if key=="left" else 1.0
		var points := PackedVector2Array([Vector2(-1,-17),Vector2(16,0),Vector2(-1,17)])
		for i in points.size():
			points[i]=p+Vector2(direction*points[i].x,points[i].y)*scale
		draw_polyline(points,fg,6.5*scale,true)
		draw_line(p+Vector2(direction*16,0)*scale,p-Vector2(direction*16,0)*scale,fg,4.0*scale,true)
	else:
		# A machined pedal silhouette, inset textured ribs and a clear Russian label.
		var h := 49.0 if key=="gas" else 33.0
		var w := 30.0 if key=="gas" else 48.0
		var pedal := Rect2(p+Vector2(-w/2,-h/2-9.0)*scale,Vector2(w,h)*scale)
		_plate(pedal,Color(0.63,0.73,0.77,0.13).lerp(Color(accent,0.25),amount),fg,4.0)
		for j in (5 if key=="gas" else 3):
			var y: float = pedal.position.y+7*scale+j*8*scale
			draw_line(Vector2(pedal.position.x+5*scale,y),Vector2(pedal.end.x-5*scale,y),fg*Color(1,1,1,0.76),2.0*scale,true)
		_text(Vector2(p.x,r.end.y-12),"ГАЗ" if key=="gas" else "ТОРМОЗ",14,fg,true,true)
	if amount>0.01:
		draw_line(Vector2(r.position.x+16,r.end.y-2),Vector2(lerpf(r.position.x+16,r.end.x-16,amount),r.end.y-2),accent,3,true)


func _arc_point(t: float, radius := DIAL_RADIUS) -> Vector2:
	var angle := lerpf(DIAL_ARC_START,DIAL_ARC_END,t)
	return Vector2(cos(angle)*radius.x,sin(angle)*radius.y)


func _tachometer() -> void:
	draw_set_transform(dial_center,0.0,Vector2.ONE*dial_scale)
	var outline := PackedVector2Array()
	for i in 45:
		outline.append(_arc_point(float(i)/44.0,DIAL_RADIUS+Vector2(14,12)))
	outline.append_array(PackedVector2Array([Vector2(130,33),Vector2(114,50),Vector2(-114,50),Vector2(-130,33)]))
	draw_colored_polygon(outline,DASH)
	outline.append(outline[0])
	draw_polyline(outline,EDGE,1.4,true)
	# Discrete tachometer marks represent the real normalized engine revs (0..1).
	# No fabricated RPM mapping: the simulation has no crankshaft RPM variable.
	for i in TICKS:
		var t := float(i)/(TICKS-1)
		var hot := MINT if t<0.58 else (AMBER if t<0.88 else RED)
		var fill := clampf(indicated_revs*TICKS-i,0.0,1.0)
		var col := Color(0.57,0.66,0.70,0.31).lerp(hot,fill)
		var inner := Vector2(103,59) if i%6==0 or i==TICKS-1 else Vector2(108,63)
		draw_line(_arc_point(t,inner),_arc_point(t),col,3.1 if i%6==0 else 2.6,true)
	var sweep := _arc_point(indicated_revs,DIAL_RADIUS+Vector2(4,4))
	var current := MINT if indicated_revs<0.58 else (AMBER if indicated_revs<0.88 else RED)
	draw_circle(sweep,3.2,current)
	_text(Vector2(-88,-32),"ОБОРОТЫ",10,MUTED)
	_number(Vector2(-28,-31),"%d%%" % roundi(clampf(state.revs,0.0,1.0)*100.0),15,current)
	_number(Vector2(-31,17),"%03d" % roundi(state.speed*3.6),62,WHITE,true)
	_text(Vector2(-31,35),"км/ч",13,MUTED,true)
	draw_line(Vector2(32,-23),Vector2(32,35),EDGE,1.2,true)
	var gear_rect := Rect2(44,-19,49,53)
	_plate(gear_rect,Color(0.12,0.17,0.19,0.80).lerp(Color(0.24,0.19,0.09,0.96),shift_glint),EDGE.lerp(AMBER,shift_glint),6)
	_text(Vector2(68,-5),"ПЕР.",10,MUTED,true)
	_number(Vector2(68,26),"D%d" % state.gear,34,AMBER,true)
	draw_line(Vector2(-91,44),Vector2(91,44),Color(1,1,1,0.11),1,true)
	draw_set_transform(Vector2.ZERO)


func _trip(o: Vector2) -> void:
	var width := 252.0
	var pos := Vector2(safe.get_center().x-width/2,o.y)
	_plate(Rect2(pos,Vector2(width,51)),DASH,EDGE,10)
	_text(pos+Vector2(17,16),"ПРОБЕГ",11,MUTED,false,true)
	_text(pos+Vector2(143,16),"ВРЕМЯ",11,MUTED,false,true)
	_text(pos+Vector2(17,39),_distance(),20,WHITE,false,true)
	_number(pos+Vector2(143,39),_time(),25,WHITE)
	draw_line(pos+Vector2(125,10),pos+Vector2(125,42),EDGE,1,true)


func _weather_chip() -> void:
	if state.weather==null: return
	var right: float=buttons.end.position.x-12.0
	var available:=right-(safe.get_center().x+138.0)
	if available<104.0: return
	var width:=minf(164.0,available)
	var pos:=Vector2(right-width,safe.position.y+24)
	var tint:=Color("b4d5ed") if state.weather.rain>0.075 or state.path.route==Profile.WINTER else SOFT
	_plate(Rect2(pos,Vector2(width,42)),DASH,EDGE,8)
	_text(pos+Vector2(width*0.5,18),state.weather.label(),15,tint,true,true)
	var line:=Rect2(pos+Vector2(12,29),Vector2(width-24,3))
	draw_rect(line,Color(0.68,0.78,0.85,0.22))
	var fill:=line
	fill.size.x*=state.weather.snow if state.path.route==Profile.WINTER else state.weather.road_wetness
	draw_rect(fill,Color("82bde9"))

func _action_icon(key: String) -> void:
	var r: Rect2 = buttons[key]
	var cp := r.get_center()
	_plate(Rect2(cp-Vector2(23,23),Vector2(46,46)),DASH,EDGE,10)
	if key=="end":
		draw_line(cp+Vector2(-10,-10),cp+Vector2(-10,12),WHITE,2.4,true)
		for row in 3:
			for col in 4:
				draw_rect(Rect2(cp+Vector2(-9+col*5,-10+row*5),Vector2(5,5)),WHITE if (row+col)%2==0 else Color("52616a"))
	else:
		for sign_x in [-1,1]:
			draw_line(cp+Vector2(sign_x*5,-10),cp+Vector2(sign_x*5,10),WHITE,4,true)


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
		red.a = ledger.impact_time*0.18
		draw_rect(Rect2(Vector2.ZERO,size),red)
	_wallet(origin)
	_trip(origin)
	_weather_chip()
	for key in ["left","right","brake","gas"]:
		_control_face(key)
	_tachometer()
	if state.elapsed==0.0:
		var info := "Удерживайте ГАЗ для старта" if OS.get_name()=="Android" else "WASD / стрелки   ·   Пробел — тормоз"
		var width := ThemeDB.fallback_font.get_string_size(info,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+24
		# Contextual hint beside the controls, never over the car or centre view.
		var mobile := OS.get_name()=="Android"
		var p := Vector2(safe.end.x-34-width if mobile else safe.position.x+34,
			buttons.gas.position.y-36 if mobile else buttons.left.position.y-36)
		_plate(Rect2(p,Vector2(width,28)),Color(0.02,0.032,0.043,0.82),EDGE,6)
		_text(p+Vector2(width/2,19),info,14,WHITE,true)
	if ledger.notice_time>0:
		var tint := RED if ledger.impact_time>0.0 else AMBER
		var width := maxf(224.0,ThemeDB.fallback_font.get_string_size(ledger.notice,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+24)
		_plate(Rect2(origin+Vector2(0,77),Vector2(width,36)),DASH,EDGE,7)
		_text(origin+Vector2(width/2,101),ledger.notice,16,tint,true,true)
	if ledger.save_failed:
		_text(Vector2(safe.get_center().x,origin.y+83),"Не удалось сохранить прогресс",17,RED,true,true)
	for key in ["end","pause"]:
		_action_icon(key)


func _coin(p: Vector2) -> void:
	draw_circle(p,13,AMBER)
	draw_circle(p,9,Color("b66a21"))
	_text(p+Vector2(0,5),"N",13,AMBER,true,true)


func _wallet(o: Vector2) -> void:
	# One small status strip, leaving the horizon and both roadside views open.
	var width := 233.0
	_plate(Rect2(o,Vector2(width,65)),DASH,EDGE,10)
	_coin(o+Vector2(20,20))
	var risk := "Риск  %d" % ledger.earned
	var risk_pt := 13
	var risk_width := ThemeDB.fallback_font.get_string_size(risk,HORIZONTAL_ALIGNMENT_LEFT,-1,risk_pt).x
	while risk_width>width*0.49 and risk_pt>10:
		risk_pt-=1
		risk_width=ThemeDB.fallback_font.get_string_size(risk,HORIZONTAL_ALIGNMENT_LEFT,-1,risk_pt).x
	var balance_pt := 27
	var balance := str(ledger.balance)
	while DIGITS.get_string_size(balance,HORIZONTAL_ALIGNMENT_LEFT,-1,balance_pt).x>width-62-risk_width and balance_pt>12:
		balance_pt-=1
	_number(o+Vector2(39,29),balance,balance_pt,WHITE)
	_text(o+Vector2(width-13-risk_width,25),risk,risk_pt,AMBER,false,true)
	var colour := RED if ledger.condition<45 else (AMBER if ledger.condition<75 else MINT)
	_text(o+Vector2(13,45),"КУЗОВ",11,MUTED,false,true)
	_number(o+Vector2(width-31,47),"%d%%" % ledger.condition,16,colour,true)
	for i in 20:
		var p := o+Vector2(13+i*10.45,53)
		var fill := clampf(ledger.condition/5.0-i,0.0,1.0)
		draw_rect(Rect2(p,Vector2(8.5,4.0)),Color(0.62,0.70,0.74,0.19))
		if fill>0:
			draw_rect(Rect2(p,Vector2(8.5*fill,4.0)),colour)


func _summary() -> void:
	var results := not ledger.result.is_empty()
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.018,0.03,0.045,0.28))
	draw_set_transform(summary_origin,0.0,Vector2.ONE*summary_scale)
	var o := Vector2.ZERO
	_plate(Rect2(o,Vector2(402,562)),Color("101a23f7"),EDGE,18)
	draw_line(o+Vector2(25,2),o+Vector2(155,2),AMBER,2,true)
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
	_menu_button("finish","В гараж" if results else "Завершить заезд",Color("16242e"),WHITE)
	draw_set_transform(Vector2.ZERO)
	# The existing summary actions retain their original touch targets.
	var effects: Rect2=buttons.rain_quality
	_plate(effects,DASH,EDGE,9)
	_text(effects.get_center()+Vector2(0,-6),"ОСАДКИ И КАПЛИ",12,MUTED,true,true)
	_text(effects.get_center()+Vector2(0,14),["Выкл.","Низкие","Полные"][rain_quality],19,WHITE,true,true)


func _menu_button(action: String, caption: String, bg: Color, fg: Color) -> void:
	var hit: Rect2 = buttons[action]
	var area := Rect2((hit.position-summary_origin)/summary_scale,hit.size/summary_scale)
	_plate(area,bg,Color(1,1,1,0.13) if action!="continue" else Color(1,0.86,0.65,0.66),10)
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
