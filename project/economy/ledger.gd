extends RefCounted
## The balance is credited during driving. The result screen is read-only.
const Store = preload("profile_store.gd")
const Catalog = preload("../garage/catalog.gd")
const Profile = preload("../world/profile.gd")
const FAST_KMH := 110.0
const FAST_SECONDS := 3.0
const PASS_REWARD := 3
const EMERGENCY_CONDITION := 30

var store: Store
var balance := 0
var left := 0
var right := 0
var condition: int:
	get: return 100-left-right
var base := 0
var fast := 0
var passes := 0
var earned: int:
	get: return base+fast+passes
var moving_seconds := 0.0
var fast_seconds := 0.0
var hits := 0
var last_damage := 0
var impact_time := 0.0
var impact_side := 0
var notice := ""
var notice_time := 0.0
var result := ""
var save_failed := false
var owned := []
var installed := Catalog.valid_fit([], {})
var restoration := 0
var route := Profile.ALPINE
var runs := 0
var lost := 0
var active := false
const RUN_DISTANCE := 500.0


func required_runs(slot: String, id: String) -> int:
	if slot=="restore":
		return 2 if id=="clean" else 5
	if slot in Catalog.SECTIONS[2][1]:
		return 3 if id==Catalog.PARTS[slot][1][0] else 8
	if slot in ["aero","rims","lights"] and id==Catalog.PARTS[slot][2][0]:
		return 4
	return 0


func bank(distance: float) -> void:
	if not active:
		return
	active = false
	result = "Заезд завершён"
	if distance>=RUN_DISTANCE:
		runs += 1
	save()


func open(prefix: String) -> void:
	if not prefix.is_empty():
		store = Store.new(prefix)
		var data := store.load_state()
		balance = data.get("balance",0)
		left = data.get("left",0)
		right = data.get("right",0)
		owned = data.get("owned",[])
		installed = Catalog.valid_fit(owned,data.get("installed",{}))
		restoration = data.get("finish",0)
		runs = data.get("runs",0)
		var selected = data.get("route",Profile.ALPINE)
		if selected is int and selected>=0 and selected<Profile.NAMES.size():
			route = selected


func save() -> bool:
	if store:
		save_failed = not store.write(balance-(earned if active else 0),left,right,owned,installed,restoration,runs,route)
	return not save_failed


func buy(slot: String, id: String) -> bool:
	var part := Catalog.item(slot,id)
	if active or part.is_empty() or Catalog.owns(owned,slot,id) or balance<part[2] or runs<required_runs(slot,id):
		return false
	balance -= part[2]
	owned.append(slot+"/"+id)
	if not save():
		balance += part[2]
		owned.pop_back()
		return false
	return true


func install(slot: String, id: String) -> bool:
	if not Catalog.owns(owned,slot,id) or installed[slot]==id:
		return false
	var old: String = installed[slot]
	installed[slot] = id
	if not save():
		installed[slot] = old
		return false
	return true


func restore(level: int) -> bool:
	if active or level!=restoration+1 or level>=Catalog.SERVICE.size() or runs<required_runs("restore",Catalog.SERVICE[level][0]):
		return false
	var cost: int = Catalog.SERVICE[level][2]
	if balance<cost:
		return false
	balance -= cost
	restoration = level
	if not save():
		balance += cost
		restoration -= 1
		return false
	return true


func begin() -> void:
	if active:
		balance -= earned
	active = true
	lost = 0
	base = 0
	fast = 0
	passes = 0
	hits = 0
	moving_seconds = 0.0
	fast_seconds = 0.0
	notice_time = 0.0
	impact_time = 0.0
	result = ""
	if condition==0:
		# Keep a wrecked car drivable even with an empty wallet.
		left = roundi(left*(100-EMERGENCY_CONDITION)*0.01)
		right = 100-EMERGENCY_CONDITION-left
		_notify("Аварийный ремонт до 30%")
		notice_time = 4.0
		save()


func _notify(text: String) -> void:
	notice = text
	notice_time = 1.65


func advance(dt: float, metres: float, speed: float) -> void:
	if not result.is_empty():
		return
	notice_time = maxf(0.0,notice_time-dt)
	impact_time = maxf(0.0,impact_time-dt)
	if metres<=0:
		fast_seconds = 0.0
		return
	var previous := earned
	moving_seconds += dt
	base = floori(moving_seconds+0.000001)
	if speed*3.6>=FAST_KMH:
		fast_seconds += dt
		if fast_seconds+0.000001>=FAST_SECONDS:
			fast_seconds -= FAST_SECONDS
			fast += 1
			_notify("+1  •  Скорость")
	else:
		fast_seconds = 0.0
	if earned>previous:
		balance += earned-previous


func close_pass() -> void:
	if not result.is_empty():
		return
	passes += PASS_REWARD
	balance += PASS_REWARD
	_notify("+%d  •  Близкий обгон" % PASS_REWARD)


func impact(side: int, strength: float, critical: bool) -> void:
	if not result.is_empty():
		return
	last_damage = mini(condition,100 if critical else clampi(roundi(6+strength*2.2),7,35))
	if side<0:
		left += last_damage
	else:
		right += last_damage
	hits += 1
	impact_side = side
	impact_time = 0.58
	_notify("Удар  −%d%%" % last_damage)
	if condition==0:
		lost = mini(balance,earned)
		balance -= lost
		active = false
		result = "Авария"
	save()


func repair_price() -> int:
	return ceili((100-condition)*0.1)


func repair() -> bool:
	var price := repair_price()
	if price<=0 or price>balance-(earned if active else 0):
		return false
	var old_left := left
	var old_right := right
	balance -= price
	left = 0
	right = 0
	if not save():
		balance += price
		left = old_left
		right = old_right
		return false
	notice_time = 0
	impact_time = 0
	return true
