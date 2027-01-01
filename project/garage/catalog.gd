extends RefCounted
## Stable identifiers are shared by the shop, saved inventory and equipment.
## Each entry is [id, display name, price, effect, parameter].
const SECTIONS := [
	["Сервис", ["repair","restore"]],
	["Стиль", ["paint","rims","aero","lights"]],
	["Техника", ["engine","brakes","suspension","tires","clutch","gearbox"]]
]
const GROUPS := {
	"repair":"Ремонт", "restore":"Реставрация",
	"paint":"Краска", "rims":"Диски", "aero":"Обвес", "lights":"Оптика",
	"engine":"Мотор", "brakes":"Тормоза", "suspension":"Подвеска",
	"tires":"Шины", "clutch":"Сцепление", "gearbox":"Коробка"
}
const SERVICE := [
	["rust","Патина",0,"Исходное состояние металла.",1.0],
	["clean","Зачистка",24,"Удаляет ржавчину и защищает металл.",0.0],
	["polish","Полировка",60,"Глубокий цвет и глянцевый лак.",0.0]
]
const PARTS := {
	"paint":[
		["orange","Жжёная медь",0,"Оригинальный цвет купе.",Color("bf5b2a")],
		["blue","Лагуна",3,"Глубокая синяя эмаль.",Color(0.1428,0.3959,0.5564,1.0)],
		["ivory","Слоновая кость",7,"Светлая эмаль тёплого оттенка.",Color("f3dfbb")],
		["red","Кармин",9,"Насыщенная красная эмаль.",Color("c51e34")],
		["green","Тёмный нефрит",12,"Зелёный металлик.",Color("168573")]
	],
	"rims":[
		["steel","Заводские",0,"Оригинальные многоспицевые диски KX-81.",0],
		["bronze","Бронза R21",11,"Шесть широких бронзовых спиц.",1],
		["silver","Турбина R21",20,"Десять тонких спиц, полированный обод.",2]
	],
	"aero":[
		["stock","Заводской",0,"Исходные линии кузова.",0],
		["street","Город",12,"Спойлер, накладки на пороги и губа.",1],
		["track","Трек",28,"Антикрыло, сплиттер и диффузор.",2]
	],
	"lights":[
		["classic","Классика",0,"Призматические красные фонари и тёплые передние фары.",0],
		["amber","Янтарь",6,"Янтарные секции и жёлтые фары.",1],
		["led","Лёд",15,"Холодные фары и яркие рубиновые секции.",2]
	],
	"engine":[
		["factory","Карбюратор",0,"Стандартная тяга.",1.0],
		["sport","Впрыск",54,"Тяга двигателя +15%.",1.15],
		["turbo","Турбокомплект",144,"Тяга двигателя +32%.",1.32]
	],
	"brakes":[
		["factory","Штатные",0,"Заводское тормозное усилие.",1.0],
		["vented","Вентилируемые",39,"Тормозное усилие +18%.",1.18],
		["ceramic","Керамические",102,"Тормозное усилие +36%.",1.36]
	],
	"suspension":[
		["factory","Комфорт",0,"Штатная высота и мягкие пружины.",1.0],
		["firm","Спорт",48,"Крен и клевок меньше на 25%.",0.75],
		["coil","Койловеры",105,"Крен и клевок меньше на 45%.",0.55]
	],
	"tires":[
		["factory","Дорожные",0,"Базовое сцепление в повороте.",1.0],
		["grip","Спортивные",42,"Боковое сцепление +13%.",1.13],
		["slick","Полуслики",90,"Боковое сцепление +25%.",1.25]
	],
	"clutch":[
		["factory","Однодисковое",0,"Переключение за 160 мс.",0.16],
		["fast","Усиленное",27,"Переключение за 100 мс.",0.10],
		["twin","Двухдисковое",69,"Переключение за 50 мс.",0.05]
	],
	"gearbox":[
		["factory","Стандарт",0,"Штатный ряд передач.",1.0],
		["short","Короткая пара",48,"Больше тяги, короче передачи.",0.91],
		["long","Скоростная",84,"Длинные передачи для мощного мотора.",1.12]
	]
}


static func item(slot: String, id: String) -> Array:
	for row in PARTS.get(slot,[]):
		if row[0]==id:
			return row
	return []


static func value(loadout: Dictionary, slot: String) -> Variant:
	var part := item(slot,loadout.get(slot,""))
	return PARTS[slot][0][4] if part.is_empty() else part[4]


static func owns(parts: Array, slot: String, id: String) -> bool:
	var part := item(slot,id)
	return not part.is_empty() and (part[2]==0 or parts.has(slot+"/"+id))


static func valid_fit(owned: Array, installed: Dictionary) -> Dictionary:
	var fit := {}
	for slot in PARTS:
		var id = installed.get(slot,"")
		fit[slot] = id if id is String and owns(owned,slot,id) else PARTS[slot][0][0]
	return fit
