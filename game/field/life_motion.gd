extends RefCounted
## Every specimen is anchored to a real tile. An animation is a function of
## expedition time and the saved anchor. No fragment of a sprite is stored.
const Habitat=preload("res://game/field/life_habitat.gd")
const Shapes=preload("res://game/field/life_shapes.gd")
const STEP:=20.0
const DIRS:=[Vector2i.DOWN,Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP]


static func actor(slot:Dictionary,record:Dictionary) -> Dictionary:
	var n:=int(str(record.id).right(3))
	var kind:=Habitat.BODIES.find(record.body)
	var area:Rect2=Shapes.AREAS[n-1]
	var factor:=minf(18.75/area.size.x,18.0/area.size.y)
	if n in [1,31]:factor=minf(19.5/area.size.x,19.5/area.size.y)
	if kind==5:factor=minf(18.0/area.size.x,13.5/area.size.y)
	if kind==3:factor=minf(15.5/area.size.x,14.0/area.size.y)
	return {"slot":slot,"spec":record,"id":record.id,"no":n,"kind":kind,
		"home":Vector2i(int(slot.x),int(slot.y)),"side":int(slot.side),
		"phase":int(slot.phase)*.000628318531,"rate":.79+(int(slot.phase)%73)/151.0,
		"src":area,"size":area.size*factor,"root":Vector2.ZERO,"p":Vector2.ZERO,
		"angle":0.0,"face":1.0,"awake":false,"rise":1.0,"swim":false,
		"step":0.0,"light":Color(record.tag).lightened(.36),"near":false,
		"raw":record.rawId,"known":false,"clip":1.0,"noise":0.0,"retry":-1.0}


static func _wall(cave,p:Vector2i) -> int:
	if cave.solid(p.x-1,p.y):return -1
	if cave.solid(p.x+1,p.y):return 1
	if cave.solid(p.x,p.y-1):return 2
	return 0


static func _free(cave,p:Vector2i) -> bool:
	return not cave.solid(p.x,p.y) and cave.falling_at(p.x,p.y)=="air"


static func _legal(cave,p:Vector2i,kind:int,n:int) -> bool:
	if not _free(cave,p):return false
	var k:String=cave.tile(p.x,p.y)
	if kind==5:
		return cave.fluid_level(p.x,p.y)>.24 and ((n==145)==(k=="lava"))
	if k=="lava" and n<141:return false
	if k!="air" and cave.fluid_level(p.x,p.y)>.36 and n not in [11,48,53,84]:return false
	match kind:
		0,1,4:return cave.solid(p.x,p.y+1)
		3:return _wall(cave,p)!=0
	return true


static func _retreat(cave,m:Dictionary,sky:int) -> bool:
	# A creature follows the receding waterline, the next exposed wall, or
	# the floor below a broken support. Never jump across a solid partition.
	var home:Vector2i=m.home
	var queue:Array[Vector2i]=[home]
	var seen:Dictionary={home:true}
	var head:=0
	while head<queue.size():
		var here:=queue[head]
		head+=1
		if home.distance_squared_to(here)>=29:continue
		for dir in DIRS:
			var p:Vector2i=here+dir
			if seen.has(p) or p.y<1 or p.y>=cave.depth or not _free(cave,p):continue
			seen[p]=true
			if Habitat.Zones.zone_at(p.x,p.y,cave.seed_id,sky)!=int(m.spec.zone):continue
			if p.y>=cave.gate.y and p.y<=cave.gate.y+9 and abs(p.x-cave.gate.x)<=9:continue
			if cave.sites and cave.sites.pieces.has(p):continue
			if _legal(cave,p,m.kind,m.no):
				m.home=p
				m.slot.x=p.x
				m.slot.y=p.y
				return true
			if dir==Vector2i.DOWN or (m.kind==5 and cave.fluid_level(p.x,p.y)>0) or m.kind in [2,3,6]:
				queue.append(p)
	return false


static func _walkable(cave,cell:Vector2i,m:Dictionary,direction:Vector2i,sky:int) -> bool:
	var target:=cell+direction
	if not _legal(cave,target,m.kind,m.no):return false
	if Habitat.Zones.zone_at(target.x,target.y,cave.seed_id,sky)!=int(m.spec.zone):return false
	if cave.sites and cave.sites.pieces.has(target):return false
	if target.y<10 and target.x in Habitat.APPROACH:return false
	return true


static func pose(dive,m:Dictionary,t:float,sky:int,force:=false) -> void:
	var cave=dive.cave
	var cell:Vector2i=m.home
	var center:=Vector2(cell)*STEP+Vector2.ONE*10
	var distance:Vector2=dive.actor-center
	m.awake=false
	if not force and (absf(distance.x)>300 or absf(distance.y)>208):return
	var kind:int=m.kind
	var n:int=m.no
	if not _legal(cave,cell,kind,n):
		# Follow an actual moving parcel immediately. Back off only after
		# a failed search, not on the frame a newly visible pool drains.
		if not force and m.retry>t:return
		if not _retreat(cave,m,sky):
			m.retry=t+.1
			return
		cell=m.home
		center=Vector2(cell)*STEP+Vector2.ONE*10
	m.retry=-1.0
	var phase:float=t*m.rate+m.phase
	var pulse:=sin(phase*1.63)
	var width:float=m.size.x
	var height:float=m.size.y
	var top:float=cell.y*STEP
	var foot:=center+Vector2.DOWN*10
	var angle:=0.0
	var face:=1.0
	var shadow:=0.0
	m.clip=1.0
	m.step=phase
	m.swim=kind==5
	m.near=distance.length_squared()<39*39
	var drilling:bool=dive.drill_cell!=dive.NONE and Vector2(dive.drill_cell-cell).length_squared()<15.0
	m.noise=move_toward(float(m.noise),1.0 if drilling else 0.0,.16 if drilling else .023)
	match kind:
		0:
			# Root stays still. The flower folds toward its stalk in response
			# to nearby drilling, and unfolds gradually in the quiet.
			angle=.048*sin(phase*1.7)+.09*m.noise
			m.clip=1.0-.25*float(m.noise)
		1,2,4,5,6:
			var period:float=[0,1.12,1.55,.0,.86,.96,1.07][kind]
			var a:=phase*period
			var roll:=sin(a)
			var dir:=Vector2i.LEFT if roll<0 else Vector2i.RIGHT
			var room:=_walkable(cave,cell,m,dir,sky)
			var stride:=minf(absf(roll)*14.0,maxf(.0,(STEP-width)/2.0-.3))
			if room:
				stride=absf(roll)*(5.0 if kind==4 else 15.0)
			foot.x+=signf(roll)*stride
			if room or kind in [1,5]:
				face=-1.0 if cos(a)>0 else 1.0
			elif distance.x>0:face=-1.0
			match kind:
				1:
					var moving:float=absf(cos(a))
					shadow=absf(sin(a*6))*moving*(3.5 if n in [2,67,71] else 1.4)
					if cave.solid(cell.x,cell.y-1):shadow=minf(shadow,STEP-height)
					foot.y-=shadow
					angle=.04*sin(phase*6)
				2,6:
					var bob:=minf(4.3,(STEP-height)*.5)
					if cave.tile(cell.x,cell.y-1)=="air":bob=3.6
					foot.y=center.y+height*.5+sin(a*2.48)*bob
					foot.y=minf(foot.y,top+19)
					angle=.11*cos(a*2) if kind==2 else .025*cos(a)
				4:
					var rise:=clampf(.75+.4*sin(a*2.2)+.34*float(m.noise),.34,1.0)
					m.clip=rise
					angle=.026*cos(a*4)
				5:
					var tx:=floori(foot.x/STEP)
					var depth:float=cave.fluid_level(tx,cell.y)
					var flow_top:=top+STEP*(1.0-depth)
					var halfway:float=lerpf(flow_top,top+STEP,.48)
					var wave:=minf(2.1,maxf(0.0,(20*depth-height)*.41))
					foot.y=minf(top+19.65,halfway+wave*cos(a*2.4)+height*.5)
					angle=.11*sin(a*2.5)
		3:
			var side:=_wall(cave,cell)
			m.side=side
			var direction:=Vector2i.RIGHT if side==2 else Vector2i.DOWN
			var next:=cell+direction*signi(roundi(pulse*1000))
			var can:=_free(cave,next) and _wall(cave,next)==side
			var dist:=pulse*(10.5 if can else 1.6)
			if side==2:
				foot=Vector2(center.x+dist,top)
				angle=PI
			else:
				foot=Vector2(center.x+10*side,center.y+dist)
				angle=side*-PI*.5
			face=1.0 if cos(phase*1.63)<0 else -1.0
	m.root=foot
	m.angle=angle
	m.face=face
	m.p=foot+Vector2(0,-height*float(m.clip)*.50).rotated(angle)
	m.awake=true
