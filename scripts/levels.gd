class_name Levels
## Campaign and endless level data. STUB - see docs/DESIGN.md.

const COUNT: int = 15


static func get_level(index: int) -> Dictionary:
	return {"name": "BOMB %d" % (index + 1)}


static func get_endless(bomb_number: int) -> Dictionary:
	return {"name": "NIGHT SHIFT %d" % bomb_number}
