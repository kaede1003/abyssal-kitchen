extends RefCounted
## A latched switch belongs to this planet. The moving carriage, travel,
## partial drill charge, loot and the player are never copied across dives.
const KEY:="rail_switch"
const CHAPTER:="6"


static func direction(w:Dictionary)->int:
	return w.get("atlas",{}).get(KEY,0)


static func valid(w:Dictionary)->bool:
	var book:Variant=w.get("atlas",{})
	if not book is Dictionary:return false
	if not book.has(KEY):return true
	if not book[KEY] is int or book[KEY] not in [-1,1]:return false
	var receipts:Variant=book.get("chapters",{})
	return w.get("journey") is bool and w.journey and receipts is Dictionary and not receipts.has(CHAPTER)


static func land(s:Dictionary,part,dead:bool)->void:
	if part.site.index!=int(CHAPTER) or s.world.district!=part.site.port or part.task.is_empty():return
	if part.task.stage<part.SIGNAL or not part.valid():return
	if s.world.atlas.get("chapters",{}).has(CHAPTER):return
	if part.task.returning and not dead:
		s.world.atlas.erase(KEY)
	else:
		s.world.atlas[KEY]=part.task.way
