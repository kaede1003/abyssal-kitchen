extends SceneTree
## Conservative reachability. Orthogonal paths from any of the five real
## landings; unopened seals, bedrock and locked ruin gates are excluded.
## No creature path depends on walking through an active boss or a ruin.
const C=preload("res://game/world/caverns.gd")
const H=preload("res://game/field/life_habitat.gd")
const Data=preload("res://game/field/records.gd")
var errors:=0
var checks:=0


func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		if errors<=14:push_error(label)


func paths(c) -> Dictionary:
	var queue:Array[Vector2i]=[]
	var limits:Dictionary={}
	for x in H.APPROACH:
		queue.append(Vector2i(x,-1))
		limits[Vector2i(x,-1)]=0
	var n:=0
	while n<queue.size():
		var p:=queue[n]
		n+=1
		var distance:=int(limits[p])+1
		if distance>84:continue
		for direction in [Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP]:
			var q:Vector2i=p+direction
			if q.y< -1 or q.y>=80 or abs(q.x)>=48 or limits.has(q):continue
			if c.tile(q.x,q.y) in ["bedrock","site_door","gate"]:continue
			limits[q]=distance
			queue.append(q)
	return limits


func _initialize() -> void:
	var all:Dictionary={}
	var total:=0
	var max_days:=0
	var runs:=32 if "--stress" in OS.get_cmdline_user_args() else 8
	for trial in range(runs):
		var area:=trial%8
		var seed_id:int=[42,43,44,550,9188,77129,1,113][area] if trial<8 else absi(hash(Vector2i(trial,4199)))
		var c:=C.new()
		c.setup(seed_id,seed_id%3,1,{})
		var costs:=paths(c)
		var known:Dictionary={}
		var species:Dictionary={}
		for day in range(1,17):
			c.day=day
			var roster:=H.new().reserve(c,[],area,known)
			var waterlings:=0
			var produce:=0
			var daily:Dictionary={}
			for bird in roster:
				var entry:=Data.row(bird.id)
				var q:=Vector2i(bird.x,bird.y)
				var route:=int(costs.get(q,999))
				check(route<=84,"No cable route to %s at %s on %d"%[bird.id,q,seed_id])
				check(not daily.has(q) and not c.solid(q.x,q.y),"Free spawn cell")
				check(int(entry.zone)==H.Zones.zone_at(q.x,q.y,seed_id,area),"Habitat")
				daily[q]=true
				species[bird.id]=day
				known[bird.id]=day
				all[bird.id]=area
				total+=1
				if route<=24 and entry.body=="水生":waterlings+=1
				if route<=24 and entry.body=="植物":produce+=1
				if bird.id=="C031":
					known.P031=day
					if day==1:check(abs(q.x-20)<=3 and q.y<8,"East honeyvine")
			if day==1:
				check(known.has("C031") and waterlings>=3 and produce>=4,"Early research routes @%d"%seed_id)
			if species.size()==160:
				max_days=maxi(max_days,day)
				break
		var missing:=[]
		for j in range(1,161):
			if not species.has("C%03d"%j):missing.append(j)
		check(missing.is_empty(),"Full rotation %d missing %s"%[seed_id,missing])
		print("Seed ",seed_id," climate ",area," species ",species.size())
	print("SURVEY · ",all.size()," species, ",total," placements, slowest cycle ",max_days," days | ",checks," checks | ",errors," failed")
	quit(1 if errors else 0)
