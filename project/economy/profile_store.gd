extends RefCounted
## Alternate between two snapshots. A truncated write never destroys the previous one.
var prefix: String
var revision := 0


func _init(path: String) -> void:
	prefix = path


func load_state() -> Dictionary:
	var best := {}
	for slot in 2:
		var file := ConfigFile.new()
		if file.load(prefix+str(slot)+".cfg")!=OK:
			continue
		var next = file.get_value("wallet","revision",0)
		var coins = file.get_value("wallet","coins",-1)
		var left = file.get_value("car","left",-1)
		var right = file.get_value("car","right",-1)
		if not (next is int and coins is int and left is int and right is int):
			continue
		if next>revision and coins>=0 and left>=0 and right>=0 and left+right<=100:
			revision = next
			best = {"balance":coins,"left":left,"right":right}
	return best


func write(balance: int, left: int, right: int) -> bool:
	var file := ConfigFile.new()
	var next := revision+1
	file.set_value("wallet","revision",next)
	file.set_value("wallet","coins",balance)
	file.set_value("car","left",left)
	file.set_value("car","right",right)
	if file.save(prefix+str(next%2)+".cfg")!=OK:
		return false
	revision = next
	return true
