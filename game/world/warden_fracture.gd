extends RefCounted
## A strike locks a face of the rock. The original material at each contact
## must still exist when the blow arrives. A save stores the pending wave,
## including spent contacts, so there is no second strike on restore.
const Voice = preload("res://game/world/warden_sound.gd")
const STONE := ["sand","icicle","spire","obsidian","rock","dense","stone","ore",
	"spice","cap","eel","crystal","chip","relic"]
const STYLES := ["","sap","shoulder","crosscut","fist","ice","surf","arc","antler",
	"spout","prism","pack","oar","talon","drill","hammer","chime"]
const HIT := [0.,.30,.32,.32,.41,.34,.33,.39,.41,.46,.39,.25,.35,.28,.18,.47,.42]
const FOLLOW := {3:.215,11:.17,15:.20}
const FORCE := [0.,1.8,3.,2.8,4.1,2.3,2.6,2.,4.,3.4,2.1,2.8,2.7,2.9,2.4,4.8,3.]
const SIDES := [Vector2i.UP,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.LEFT]


static func _can_cut(d,x:int,y:int)->bool:
	if d.cave.tile(x,y) not in STONE or d.cave.hardness(x,y)<0.:return false
	return not d.field_kit or d.field_kit.allows(d,Vector2i(x,y),true)


static func cut(d,cell:Vector2i,away:=Vector2.ZERO)->bool:
	if not d.cave.has_method("dig") or not _can_cut(d,cell.x,cell.y):return false
	var kind:String=d.cave.tile(cell.x,cell.y)
	# Use the saved tunnel and strata solver, never the player's mine/loot path.
	d.cave.dig(cell.x,cell.y)
	if d.cave.solid(cell.x,cell.y):return false
	if Game.settings.get("motion",true):d.impact.shatter(d,cell,kind,true,away)
	return true


static func _plan(d,m:Dictionary,n:int,half:float,top:float,sole:float,bed:float)->Dictionary:
	var p:Vector2=m.p
	var foot:=minf(bed,p.y+sole)
	var crown:=foot-sole-top
	var face:=signf(m.get("facing",1.))
	var g:Dictionary=m.get("gait",{})
	if n not in [5,7,10,13,14,16] and not g.get("portal",false) and bed-p.y>sole+14.:return {}
	var travel:=signf(g.get("vx",0.))
	if travel==0.:travel=face
	var shoulder:=p+Vector2(travel*half*.71,-top*.26)
	if n in [3,8]:shoulder.y=p.y-top*.19
	var region:={}
	var nearest:=Vector2i.ZERO
	var best:=INF
	# Only load-bearing parts obstruct travel. No radial dig, no excavation
	# of the floor below the hooves, and no cuts from the wake or tail.
	var span:=half+(40. if n in [3,4,8,9,15] else 21.)
	var left:=floori((p.x-span)/20.)
	var right:=floori((p.x+span)/20.)
	for x in range(left,right+1):
		var side:=((x+.5)*20.-p.x)*travel
		if side < -half*.5-8.:continue
		var edge:=clampf((absf(side)-10.)/half,0.,1.)
		var shave:=edge*edge*top*.42
		if n in [4,8,15]:shave=0. if side> -half*.35 else top*.51
		if n==5 and absf(side)>37. and not m.get("field_chasing",false):continue
		var first:=maxi(0,floori((crown+shave+.01)/20.))
		var last:=floori((foot-.01-edge*edge*sole*.43)/20.)
		for y in range(first,last+1):
			if not d.cave.solid(x,y) or not _can_cut(d,x,y):continue
			var cell:=Vector2i(x,y)
			region[cell]=true
			if side>half+11. or side< -12.:continue
			var at:Vector2=d.center_of(cell)
			var score:=at.distance_squared_to(shoulder)*.43+at.distance_squared_to(p)*.57
			if x==floori(p.x/20.) and at.y<p.y:score*=.22
			if score>=best:continue
			var contact:=at+(p-at).clamp(Vector2(-10.,-10.),Vector2(10.,10.))
			# A solid permanent partition cannot relay a strike to its far side.
			if not d.rope.clear(p,contact.move_toward(p,1.),Vector2(.25,.25)):continue
			nearest=cell
			best=score
	if not is_finite(best):return {}
	var center:Vector2=d.center_of(nearest)
	var normal:=p.direction_to(center)
	if normal==Vector2.ZERO:normal=Vector2.UP
	var pivot:=center+(p-center).clamp(Vector2(-10.,-10.),Vector2(10.,10.))
	# Follow connected stone out from the actual impact. A heavy swing can
	# split a second and third column. Disconnected deposits remain intact.
	var queue:Array[Vector2i]=[nearest]
	var depth:={nearest:0}
	var source:={nearest:-1}
	var tiles:=[]
	var width:=4 if n in [2,3,4,8,9,15] else 3
	var high:=absf(normal.y)>.72
	var second:float=FOLLOW.get(n,0.)
	while not queue.is_empty():
		var cell:Vector2i=queue.pop_front()
		var delta:=cell-nearest
		var step:int=depth[cell]
		var along:=absi(delta.y if high else delta.x)
		if along>=width or step>7:continue
		var strike:=int(second>0. and (delta.y>0 or (delta.y==0 and step>0)))
		tiles.append([cell.x,cell.y,d.cave.tile(cell.x,cell.y),step*.018+strike*second,0,strike,source[cell]])
		for dir:Vector2i in SIDES:
			var next:=cell+dir
			if region.has(next) and not depth.has(next):
				queue.append(next)
				depth[next]=step+1
				source[next]=tiles.size()-1
	if second>0. and tiles.size()>1 and not tiles.any(func(row):return row[5]==1):
		for j in range(ceili(tiles.size()*.5),tiles.size()):
			tiles[j][5]=1
			tiles[j][3]+=second
	var heading:=signf(center.x-p.x) if absf(center.x-p.x)>12. else face
	if heading==0.:heading=1.
	return {"no":n,"style":STYLES[n],"clock":0.,"hit":HIT[n],"follow":second,"face":heading,
		"x":pivot.x,"y":pivot.y,"start_x":p.x,"start_y":p.y,"dx":normal.x,"dy":normal.y,"tiles":tiles,"broken":0,
		"swings":0,"spent":0,"lift":clampf((p.y-pivot.y)/top,-1.,1.),"initial":m.get("tilt",0.)}


static func _advance(d,m:Dictionary,r:Dictionary,dt:float)->bool:
	var n:int=r.no
	var target:=Vector2(r.x,r.y)
	var dir:=Vector2(r.dx,r.dy)
	r.clock+=dt
	var age:float=r.clock-r.hit
	for j in (2 if r.follow>0. else 1):
		var beat:float=age-r.follow*j
		if beat>=-.114 and not r.swings&(1<<j):
			r.swings|=1<<j
			Voice.play(n,"slash" if n in [3,13] else "attack",m.p,d.actor,-1.)
		if beat<-.00001:continue
		var count:=0
		for tile in r.tiles:
			if tile[5]!=j or tile[4]!=0 or age+.00001<tile[3]:continue
			# A vein transmits the impulse only from stone we actually
			# struck. The pilot can interrupt that path with the drill.
			var parent:int=tile[6]
			if parent>=0 and r.tiles[parent][4]==0:continue
			tile[4]=-1
			if parent>=0 and r.tiles[parent][4]!=1:continue
			if parent<0 and m.p.distance_squared_to(Vector2(r.start_x,r.start_y))>24.*24.:continue
			var cell:=Vector2i(tile[0],tile[1])
			# Do not smash a newly placed tile, or make dust on an empty swing.
			if d.cave.tile(cell.x,cell.y)!=tile[2]:continue
			var eject:=(-dir*1.2+Vector2.UP*.72+target.direction_to(d.center_of(cell))*.86).normalized()
			if cut(d,cell,eject):
				tile[4]=1
				r.broken+=1
				count+=1
		if count>0 and not r.spent&(1<<j):
			r.spent|=1<<j
			Voice.rock(n,target,d.actor,mini(5,r.tiles.size()))
			if Game.settings.get("motion",true) and d.actor.distance_squared_to(target)<260.*260.:
				d.view.quake(FORCE[n])
	if age<r.follow+(.175 if n==14 else .265):return true
	m.erase("crush")
	m.crush_rest=.15
	if m.has("field_boss"):m.field_replan=0.
	return false


static func tick(d,m:Dictionary,n:int,dt:float,half:float,top:float,sole:float,bed:float)->bool:
	if dt<=0. or not d.cave.has_method("dig"):return false
	if m.get("state","idle") not in ["idle","walk"]:
		m.erase("crush")
		return false
	if not m.has("crush"):
		if m.get("crush_rest",0.)>0.:
			m.crush_rest=maxf(0.,m.crush_rest-dt)
			return false
		var r:=_plan(d,m,n,half,top,sole,bed)
		if r.is_empty():return false
		m.crush=r
		Voice.play(n,"windup",m.p,d.actor,-3.)
	var action:Dictionary=m.crush
	if n==14:
		var angle:=Vector2(action.dx,action.dy).angle()
		m.tilt=lerp_angle(action.initial,angle,smoothstep(0.,action.hit*.87,action.clock))
	return _advance(d,m,action,dt)
