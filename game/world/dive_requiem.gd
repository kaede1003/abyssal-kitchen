extends RefCounted
## Short-lived visual remnants. The reward and kill ledger are committed
## immediately. No corpse is serialized, targeted or allowed to drop twice.
const Sheet=preload("res://game/art/wyrm_sheet.gd")
const GateBody=preload("res://game/world/gate_remains.gd")
const Stage=preload("res://game/world/warden_stage.gd")
const PALETTE={"sun_tail":"f7b546","fruit_ape":"da67e9","skater":"69bde9","hound":"ec5466","crab":"ff7746","bat":"70eaff","slime":"b8f67b","golem":"ff9041","mole":"ffc448","boss":"ffb54a"}
const CREAM=Color("fff5ca")
var events:Array[Dictionary]=[]
var remains:=preload("res://game/world/dive_remains.gd").new()
var gates:=preload("res://game/world/gate_ceremony.gd").new()
var focus:=0.0


func begin(f,m:Dictionary,plate: int=-1) -> void:
	var boss:bool=m.kind=="boss"
	var shell:=plate>=0
	if not shell and (boss or m.get("elite",0)):gates.fallen(m)
	var p:Vector2=m.p
	var fragment:=[]
	var kind:=0
	var tint:=Color(PALETTE[m.kind])
	if boss and m.has("plates"):
		if shell:
			for j in f.wyrm.spine.size():
				if f.wyrm.owners[j]==plate:
					fragment.append(f.wyrm.spine[j])
			if fragment.size()>1: p=fragment[1].origin
		else:
			fragment.append(f.wyrm.head)
	elif boss:
		kind=int(f.wyrm.no)
		tint=Stage.tint(kind)
	var lifespan:=0.28 if not boss else (0.71 if shell else 1.62)
	events.append({"p":p,"age":0.0,"phase":0,"life":lifespan,"tint":tint,"kind":m.kind,"variant":kind,
		"shell":shell,"bits":fragment,"side":int(m.facing),"id":str(m.get("warden",""))})
	if boss and not shell:
		GateBody.snapshot(f,m,events[-1])
		focus=1.24
		# Leave a recognizable signature on the last beat even if the
		# killing blow interrupted the guardian before its first cast.
		preload("res://game/art/impact_art.gd").slam(f.dive.view,14 if kind==0 else kind,p-Vector2(38,0),p+Vector2(38,0),true,false)
		f.dive.view.quake(4.4)
	elif shell:
		preload("res://game/art/impact_art.gd").slam(f.dive.view,14,p-Vector2(13,0),p+Vector2(13,0),false,true)
		f.dive.view.quake(1.6)
		f.dive.view.ring(p,CREAM,24,0.28)
		Sound.fx("break")
	if events.size()>32:events.pop_front()


func advance(f,dt:float) -> void:
	gates.advance(dt)
	remains.advance(f.dive,dt)
	focus=maxf(0,focus-dt)
	for j in range(events.size()-1,-1,-1):
		var event:=events[j]
		event.age+=dt
		if event.age>=event.life:
			events.remove_at(j)
			continue
		if event.kind=="boss" and not event.shell and event.age>=0.14+event.phase*0.172 and event.phase<4:
			var n:int=event.phase
			var p:Vector2=event.p+Vector2.from_angle(2.3*n)*(12+5*n)
			f.dive.view.ring(p,event.tint,28+11*n,0.43)
			f.dive.view.burst(p,CREAM if n%2 else event.tint,13,91)
			if n==2:
				f.dive.view.quake(2.9)
				Sound.fx("blast")
			event.phase+=1


func _part(c:CanvasItem, name:String, tr:Transform2D, ink:Color) -> void:
	var region:Array=Sheet.PARTS[name]
	c.draw_set_transform_matrix(tr)
	c.draw_texture_rect_region(Sheet.TEXTURE,region[1],region[0],ink)


func _scatter(c:CanvasItem, e:Dictionary, cam:Vector2, u:float) -> void:
	var det:=smoothstep(0.05,0.69,u)
	var alpha:=1.0-smoothstep(0.26,0.80,u)
	if alpha<=0:return
	var ink:=Color(1.0+0.8*(1.0-det),1.0-0.43*det,1.0-0.48*det,alpha)
	if e.shell:
		for j in e.bits.size():
			var xf:Transform2D=e.bits[j]
			xf.origin-=cam
			xf.origin+=Vector2((j-1.5)*det*22,det*(19+j*7)-sin(PI*det)*22)
			xf=xf.rotated_local((j-1.43)*det*1.63)
			_part(c, "trunk", xf, ink)
			_part(c, "cap"+str(j%3), xf, ink)
			_part(c, "femur", xf, ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func paint(c:CanvasItem,cam:Vector2,_t:float) -> void:
	gates.paint(c,cam)
	for e in events:
		var p:Vector2=e.p-cam
		if not Rect2(-92,-92,664,454).has_point(p):continue
		var u:=clampf(e.age/e.life,0,1)
		var boss:bool=e.kind=="boss"
		if boss and not e.shell:
			GateBody.paint(c,e,cam,u)
			continue
		var tint:Color=e.tint
		var r:=36.0 if boss else 15.0
		if boss:
			_scatter(c,e,cam,u)
		elif not Game.settings.motion:continue
		var shock:=smoothstep(0.04,0.85,u)
		var fade:=1.0-smoothstep(0.12,1.0,u)
		Stage.halo(c,p,r*(0.9+shock),tint,0.58*fade)
		var flare:=maxf(0.0,1-u*2.34)
		if flare>0:
			var arm:=r*flare*0.92
			c.draw_line(p-Vector2(arm,0),p+Vector2(arm,0),Color(CREAM,flare),1.9)
			c.draw_line(p-Vector2(0,arm*0.37),p+Vector2(0,arm*0.37),Color(CREAM,flare),1.2)
			c.draw_circle(p,maxf(0.1,arm*0.15),Color(CREAM,flare))
		for k in 13:
			var angle:=k*2.39991+0.45
			var unit:=Vector2.from_angle(angle)
			var d:float=r*(0.46+fposmod(k*0.29,0.93))
			var here:=p+unit*d*shock+Vector2.DOWN*(r*0.48*u*u)
			if k%4==0:
				c.draw_line(here,here-unit*minf(d*0.34,d*shock),Color(CREAM,fade),1.15)
			else:
				var width:=maxf(0.4,1.46*fade)
				Stage.dot(c,here,width,Color(tint if k%3 else CREAM,fade))
