extends RefCounted
## Short-lived visual remnants. The reward and kill ledger are committed
## immediately. No corpse is serialized, targeted or allowed to drop twice.
const Sheet=preload("res://game/art/wyrm_sheet.gd")
const Cast=preload("res://game/art/cast.gd")
const Rig=preload("res://game/world/warden_rig.gd")
const Stage=preload("res://game/world/warden_stage.gd")
const Mole=preload("res://game/world/dive_mole.png")
const Native=preload("res://game/world/planet_fauna.gd")
const PALETTE={"sun_tail":"f7b546","fruit_ape":"da67e9","skater":"69bde9","hound":"ec5466","crab":"ff7746","bat":"70eaff","slime":"b8f67b","golem":"ff9041","mole":"ffc448","boss":"ffb54a"}
const CREAM=Color("fff5ca")
var events:Array[Dictionary]=[]
var focus:=0.0


func begin(f,m:Dictionary,plate: int=-1) -> void:
	var boss:bool=m.kind=="boss"
	var shell:=plate>=0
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
	else:
		if boss:
			kind=int(f.wyrm.no)
			tint=Stage.tint(kind)
			# A regional creature breaks apart at its painted pivots.
			fragment.append(Transform2D(0,Vector2(-f.wyrm.face*1.12,1.12),0,p))
	var lifespan:=0.61 if not boss else (0.71 if shell else 1.62)
	events.append({"p":p,"age":0.0,"phase":0,"life":lifespan,"tint":tint,"kind":m.kind,"variant":kind,
		"shell":shell,"bits":fragment,"side":int(m.facing),"id":str(m.get("warden",""))})
	if boss and not shell:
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
	var tint:Color=e.tint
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
	elif e.variant==0:
		if e.bits.is_empty():return
		var key:=["skull","jaw","crags","cheek","cheekLow","barrel","bit8"]
		var off:=[Vector2.ZERO,Vector2(1,42),Vector2.ZERO,Vector2(-2,-2),Vector2.ZERO,Vector2(112,-18),Vector2(135,-18)]
		for j in key.size():
			var angle:=TAU*j/7.0+0.27
			var xf:Transform2D=e.bits[0]*Transform2D(0,off[j])
			xf.origin-=cam
			xf.origin+=Vector2.from_angle(angle)*det*(18+6*j)+Vector2.DOWN*(48*det*det-20*det)
			_part(c,key[j],xf.rotated_local(1.92*sin(angle)*det),ink)
	else:
		var parts:=Rig._bake(e.variant,e.id)
		for j in parts.size():
			var piece:Array=parts[j]
			var joint:Vector2=piece[1]
			var xf:Transform2D=e.bits[0]*Transform2D(0,joint)
			var axis:=Vector2.from_angle(j*2.4)
			xf.origin+=axis*(10+j*13)*det - cam + Vector2.DOWN*(54*det*det-29*det)
			c.draw_set_transform_matrix(xf.rotated_local((1 if j%2 else -1)*det*(0.6+j*0.6)))
			c.draw_texture(piece[0],-Rig.CENTER-joint,ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func paint(c:CanvasItem,cam:Vector2,t:float) -> void:
	for e in events:
		var p:Vector2=e.p-cam
		if not Rect2(-92,-92,664,454).has_point(p):continue
		var u:=clampf(e.age/e.life,0,1)
		var boss:bool=e.kind=="boss"
		var big:bool=boss and not e.shell
		var tint:Color=e.tint
		var r:=73.0 if big else (36.0 if boss else 15.0)
		if boss:
			_scatter(c,e,cam,u)
		elif u<0.51:
			var loc:=p+Vector2(-e.side*8*u,6-11*sin(u*PI*1.9)+3*u)
			var scale:=1.0-smoothstep(0.18,0.54,u)*0.88
			if e.kind in Native.KINDS:
				Native.body(c,loc,e.kind,e.side,-u*3*e.side,scale,Color.WHITE)
			elif e.kind=="hound":
				preload("res://game/world/shadow_hound.gd").sprite(c,loc,e.side,t,"jaw",1.0,Color.WHITE,scale)
			elif e.kind=="mole":
				c.draw_set_transform(loc,-u*e.side*4,Vector2(e.side*scale,scale))
				c.draw_texture_rect(Mole,Rect2(-13,-21,26,23),false)
				c.draw_set_transform_matrix(Transform2D.IDENTITY)
			else:
				Cast.beast(c,loc,t,e.kind,e.side,"hurt",scale)
		var shock:=smoothstep(0.04,0.85,u)
		var fade:=1.0-smoothstep(0.12,1.0,u)
		Stage.halo(c,p,r*(0.9+shock),tint,0.58*fade)
		var flare:=maxf(0.0,1-u*2.34)
		if flare>0:
			var arm:=r*flare*0.92
			c.draw_line(p-Vector2(arm,0),p+Vector2(arm,0),Color(CREAM,flare),1.9)
			c.draw_line(p-Vector2(0,arm*0.37),p+Vector2(0,arm*0.37),Color(CREAM,flare),1.2)
			c.draw_circle(p,maxf(0.1,arm*0.15),Color(CREAM,flare))
		for k in (34 if big else 13):
			var angle:=k*2.39991+0.45
			var unit:=Vector2.from_angle(angle)
			var d:float=r*(0.46+fposmod(k*0.29,0.93))
			var here:=p+unit*d*shock+Vector2.DOWN*(r*0.48*u*u)
			if k%4==0:
				c.draw_line(here,here-unit*minf(d*0.34,d*shock),Color(CREAM,fade),1.15)
			else:
				var width:=maxf(0.4,(2.8 if big else 1.46)*fade)
				Stage.dot(c,here,width,Color(tint if k%3 else CREAM,fade))
		if big:
			for j in 3:
				var angle:=j*TAU/3+t
				c.draw_arc(p,r*(0.17+shock),angle,angle+1.44,22,Color(CREAM,fade*0.7),1.2)
