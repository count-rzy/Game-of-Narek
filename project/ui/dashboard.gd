extends Control

signal toggle_pause
signal reset

const AMBER := Color("ffbd52")
const WHITE := Color("fff7e7")
const SOFT := Color("cbd3d4")
const INK := Color(0.035,0.063,0.078,0.82)
const BORDER := Color(1,1,1,0.33)
var fingers := {}
var buttons := {}
var state
var paused := false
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
		"restart":Rect2(r-138,top,63,63),
		"continue":Rect2(size.x/2-154,size.y/2+25,308,72)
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
	if e is InputEventScreenTouch:
		_contact(e.index,e.position,e.pressed and not e.canceled,true)
	elif e is InputEventScreenDrag:
		_contact(e.index,e.position,true,false)
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		_contact(-1,e.position,e.pressed,true)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_contact(-1,e.position,true,false)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode==KEY_R:
			reset.emit()
		elif e.keycode in [KEY_ESCAPE,KEY_P,KEY_ENTER]:
			toggle_pause.emit()


func _contact(index: int, p: Vector2, down: bool, initial: bool) -> void:
	fingers.erase(index)
	if not down:
		return
	if initial:
		if buttons.restart.has_point(p):
			reset.emit()
			return
		if buttons.pause.has_point(p) or (paused and buttons["continue"].has_point(p)):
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
	if state==null:
		return
	var origin := safe.position+Vector2(34,24)
	_panel(Rect2(origin,Vector2(286,80)),INK,Color(1,1,1,0.12),14)
	draw_rect(Rect2(origin+Vector2(15,15),Vector2(5,49)),AMBER)
	_text(origin+Vector2(33,30),"N A R E K    /    0 2",17,AMBER,false,true)
	_text(origin+Vector2(32,61),"Горный перевал",23,WHITE,false,true)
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
		var hint := bar+Vector2(160,107)
		_panel(Rect2(hint-Vector2(210,23),Vector2(420,46)),INK,Color.TRANSPARENT,12)
		_text(hint+Vector2(0,6),info,18,WHITE,true)
	if paused:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.018,0.03,0.045,0.72))
		var mid := size*0.5
		_text(mid+Vector2(0,-59),"ПАУЗА",50,WHITE,true,true)
		_text(mid+Vector2(0,-16),_distance()+"     /     "+_time(),23,SOFT,true)
		_panel(buttons["continue"],AMBER,AMBER)
		_text(mid+Vector2(0,69),"Продолжить",24,INK,true,true)
	for key in ["restart","pause"]:
		var rect: Rect2 = buttons[key]
		_panel(rect,INK,BORDER)
		var cp := rect.get_center()
		if key=="restart":
			draw_arc(cp,14,-PI*0.53,PI,30,WHITE,3.5,true)
			draw_colored_polygon([cp+Vector2(-20,-2),cp+Vector2(-9,-3),cp+Vector2(-15,7)],WHITE)
		elif not paused:
			for sign_x in [-1,1]:
				draw_line(cp+Vector2(sign_x*6,-11),cp+Vector2(sign_x*6,11),WHITE,6,true)
		else:
			draw_colored_polygon([cp+Vector2(-7,-11),cp+Vector2(10,0),cp+Vector2(-7,11)],WHITE)
