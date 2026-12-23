extends RefCounted
## Coordinates are calculated once per local chart. Old charts have no
## revision and must keep every square of their already excavated geography.
const REVISION := 2
const TROPHIES := [26,58,92]
const BEDS := ["pearls","antitoxin","cinder"]
const FIXED_HUNTS: Array[Vector2i] = [Vector2i(-36,64),Vector2i(52,152),Vector2i(-72,248)]
const FIXED_BEDS: Array[Vector2i] = [Vector2i(-48,112),Vector2i(96,188),Vector2i(-108,296)]


static func valid_relief(chart_data:Dictionary)->bool:
	if not chart_data.has("relief"):return true
	return chart_data.relief is int and chart_data.relief>=1 and chart_data.relief<=99999999


static func chart(story: bool) -> Dictionary:
	if story:return {"version":1,"story":true}
	return {"version":1,"story":false,"routes":REVISION}


static func prepare(key: int, width: int, revision: int) -> Dictionary:
	var hunts := FIXED_HUNTS.duplicate()
	var beds := FIXED_BEDS.duplicate()
	if revision == REVISION:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector2i(key,51699))
		# Close strata use opposite banks. Every approach terminates
		# within four metres of a real winch, clear of the central vault.
		var bank := -1 if rng.randi_range(0,1)==0 else 1
		var last := (width/2 - 8) / 20
		var stops: Array[int] = []
		for i in 6:
			var dock := rng.randi_range(2,last)
			if i>1 and dock==stops[i-2]:
				dock=2+(dock-1)%(last-1)
			stops.append(dock)
			var offset := rng.randi_range(3,4)
			if i!=3 and rng.randi_range(0,1)==0 and dock*20+offset<=width/2-10:offset=-offset
			var x := bank*(dock*20-offset)
			if i%2==0:hunts[i/2].x=x
			else:beds[i/2].x=x
			if i!=0 and i!=4:bank *= -1
	var amber: Vector2i = beds[1]
	var bog := Rect2i(amber.x-(12 if amber.x>0 else 4),amber.y-4,17,10)
	return {"hunts":hunts,"beds":beds,"bog":bog,"revision":revision}


static func coordinate(p: Vector2i) -> String:
	return "%s %d"%["东" if p.x>0 else "西",absi(p.x)]
