extends RefCounted
## A brief fracture accumulates only on the actual face struck. Cut a hole
## after resolving the entire volley so later pellets cannot shoot through it.
## Only natural matrix is eligible. Deposits, chests, seals and the pressure
## plane retain their original tools, drops and progression.
const LEVEL:={"sand":1,"icicle":1,"rock":2,"spire":2,"dense":3,"obsidian":4}
const STRENGTH:={"sand":12,"icicle":17,"rock":40,"spire":36,"dense":73,"obsidian":112}
const MAX_MARKS:=16
const FADE:=3.5
var marks:={}


static func valid(rows:Variant)->bool:
	if not rows is Array or rows.size()>MAX_MARKS:return false
	for a in rows:
		if not a is Array or a.size()!=5:return false
		if not a[0] is int or a[0]<-512 or a[0]>512 or not a[1] is int or a[1]<0 or a[1]>512:return false
		if not a[2] is String or not LEVEL.has(a[2]) or not a[3] is int or a[3]<1 or a[3]>=STRENGTH[a[2]]:return false
		if not (a[4] is float or a[4] is int) or not is_finite(a[4]) or a[4]<=0. or a[4]>FADE:return false
	return true


func restore(d,rows:Array)->void:
	marks.clear()
	for a in rows:
		if d.cave.tile(a[0],a[1])==a[2]:
			marks[Vector2i(a[0],a[1])]=[a[2],a[3],d.elapsed+a[4]]


func packed(d)->Array:
	var rows:=[]
	for cell:Vector2i in marks:
		var a:Array=marks[cell]
		if a[2]>d.elapsed and a[0]==d.cave.tile(cell.x,cell.y):
			rows.append([cell.x,cell.y,a[0],a[1],minf(FADE,a[2]-d.elapsed)])
	return rows


# The swept projectile radius matters on glancing hits. Use the leading
# corners of the clipped hull, including when it only grazes a tile edge.
func contact(d,gun:Dictionary,a:Vector2,b:Vector2,radius:float,hit:Dictionary)->void:
	if a==b or not d.combat_tuning.is_empty():return
	var tip:Vector2=d.rope.clip(a,b,Vector2.ONE*radius)
	if tip.is_equal_approx(b):return
	var axis:=a.direction_to(b)
	for corner:Vector2 in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var at:=tip+corner*radius+axis*.03
		var cell:Vector2i=d.tile_at(at)
		if not d.cave.solid(cell.x,cell.y):continue
		if not hit.has(cell):hit[cell]={"at":at,"axis":axis,"power":0}
		hit[cell].power+=gun.power
		return


func apply(d,gun:Dictionary,hit:Dictionary)->void:
	for cell:Vector2i in hit:
		var face:Dictionary=hit[cell]
		var kind:String=d.cave.tile(cell.x,cell.y)
		if not LEVEL.has(kind) or d.impact.locked(d,cell) or d.cave.sites.pieces.has(cell):
			d.impact.strike(d,cell,face.at,face.axis,0.,-1)
			continue
		if gun.level<LEVEL[kind]:
			d.impact.strike(d,cell,face.at,face.axis,0.,LEVEL[kind])
			continue
		var amount:int=face.power
		var previous:Array=marks.get(cell,[])
		if previous and previous[0]==kind and previous[2]>d.elapsed:amount+=previous[1]
		marks.erase(cell)
		var ratio:float=minf(1.,float(amount)/STRENGTH[kind])
		d.impact.strike(d,cell,face.at,face.axis,ratio,0)
		if ratio<1.:
			if marks.size()>=MAX_MARKS:marks.erase(marks.keys().front())
			marks[cell]=[kind,amount,d.elapsed+FADE]
		else:
			d._excavate(cell,true,face.axis)
			d.rope.polish()
			Sound.fx("break")
			d.view.quake(.85)
