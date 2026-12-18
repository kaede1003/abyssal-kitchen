extends RefCounted
## Cosmetic remnant of a destroyed plant, independent from inventory and
## growth. Only visible kills emit particles. Terrain is drawn over them.
const Wildlife=preload("res://game/field/life_art.gd")
const FIRE:=Color("ff6625")
const ACID:=Color("abd54c")
const GLINT:=Color("fff4bf")
const LIFETIME:=1.18
var marks:Array[Dictionary]=[]
var _sound:=0.0


# Test the actual liquid shape, including the narrowest part of a cascade.
# In a hanging plant the fluid can touch the tip without submerging the root.
static func contact(mine,cell:Vector2i,root:Vector2,height:float,hanging:bool)->Vector2:
	var kind:String=mine.tile(cell.x,cell.y)
	if kind!="swamp" and kind!="lava":return Vector2.INF
	var lo:=maxf(cell.y*20+.25,root.y if hanging else root.y-height)
	var hi:=minf(cell.y*20+19.75,root.y+height if hanging else root.y)
	if lo>hi:return Vector2.INF
	var width:int=mine.width
	var jet=mine.physics.stream(cell.y*width+cell.x+mine.half_width)
	if not jet:
		# The first subpixel seep sits under the rock lip. It moistens
		# the roots, but only a visible advancing sheet reaches foliage.
		var fill:float=mine.fluid_level(cell.x,cell.y)
		if fill<.11:return Vector2.INF
		lo=maxf(lo,(cell.y+1-fill)*20)
		return Vector2(root.x,lo) if lo<=hi else Vector2.INF
	for y in range(ceili(hi-lo)+1):
		for dx in [0,-1,1,-3,3]:
			var probe:=Vector2(root.x+dx,maxf(lo,hi-y))
			if mine.fluid_at(probe)==kind:return probe
	return Vector2.INF


func start(d,hit:Vector2,root:Vector2,length:float,hanging:bool,molten:bool,seed_id:int,
		img:Texture2D=null,src:=Rect2(),size:=Vector2.ZERO)->void:
	if d.actor.distance_squared_to(hit)>320*320:return
	if marks.size()>=40:marks.pop_front()
	marks.append({"age":0.0,"hot":molten,"tip":hit,"root":root,"height":length,
		"hanging":hanging,"seed":posmod(seed_id,247),"tex":img,"src":src,"size":size})
	if _sound<=0 and absf(d.actor.x-hit.x)<180:
		Sound.fx("hiss" if molten else "bubble",clampf((hit.x-d.actor.x)/190,-1,1))
		_sound=.17


func tick(dt:float)->void:
	_sound=maxf(0,_sound-dt)
	for i in range(marks.size()-1,-1,-1):
		marks[i].age+=dt
		if marks[i].age>=LIFETIME:marks.remove_at(i)


static func _fire(c:CanvasItem,p:Vector2,clock:float,phase:float,energy:float)->void:
	Wildlife.glow(c,p,24,FIRE,.74*energy)
	for j in 5:
		var tip:=phase*4.24+j*26.3
		var center:=p+Vector2((j-2)*2.5+sin(tip),1)
		var h:float=(9+6*sin(tip+clock*17)+5*(j%2))*energy
		var turn:=clock*(14+5*cos(tip))+tip
		for y in range(ceili(h)):
			var t:=y/h
			var w:=maxf(.5,roundf((5+cos(tip))*(1-t)*sqrt(energy))*.5)
			var origin:=(center+Vector2(t*2.8*sin(turn+t*4.2)-w,-y)).snapped(Vector2(.5,.5))
			c.draw_rect(Rect2(origin,Vector2(2*w,1)),Color(FIRE,.86*energy))
			if t<.61:
				c.draw_rect(Rect2(origin+Vector2(w*.5,0),Vector2(w,1)),Color(GLINT.lerp(Color("ffa51f"),t*1.55),energy))


static func _bubbles(c:CanvasItem,p:Vector2,clock:float,phase:float,energy:float)->void:
	Wildlife.glow(c,p,21,ACID,.54*energy)
	for j in 7:
		var t:=fposmod(clock*1.74+j*.393,1)
		var u:=phase+j*3.72
		var pos:=(p+Vector2(sin(u)*5+cos(u+t*5)*2,-t*(11+cos(j*1.946)*6))).snapped(Vector2(.5,.5))
		var strength:=energy*(1-t*t)
		var r:=.75+1.35*absf(sin(u))*sin(t*PI)
		c.draw_circle(pos,r,Color("638239",.65*strength))
		c.draw_arc(pos,r,-.65,4.93,10,Color("ceff68",strength),.55)
		c.draw_rect(Rect2(pos-Vector2(r*.5,r*.7),Vector2(.8,.8)),Color(GLINT,strength))


func paint(c:CanvasItem,cam:Vector2,motion:bool)->void:
	for mark in marks:
		var age:float=mark.age
		var hot:bool=mark.hot
		var root:Vector2=mark.root-cam
		var p:Vector2=mark.tip-cam
		var u:=clampf(age/(.55 if hot else .78),0,1)
		var color:=FIRE if hot else ACID
		var energy:=1-smoothstep(.12,.83,age)
		var seed_id:float=mark.seed
		if mark.tex and u<1.0:
			# Reuse the real species/pose for a crumpling silhouette.
			var size:Vector2=mark.size
			size.y*=1-u*u*.82
			var origin:=root-Vector2(size.x*.5,size.y)
			var tint:=Color.WHITE.lerp(Color("863727") if hot else Color("81743b"),smoothstep(0,.61,u))
			c.draw_texture_rect_region(mark.tex,Rect2(origin,size),mark.src,Color(tint,1-u*u))
		var top:Vector2=root+Vector2(0,mark.height if mark.hanging else -mark.height)
		if mark.hanging:top=root
		var edge:=p.lerp(top,u*.34 if hot else u*.69)
		if not motion:
			Wildlife.glow(c,edge,13,color,energy*.47)
			continue
		if mark.hanging and u<1:
			for j in 3:
				var a:=root+Vector2(j*2-2,0)
				c.draw_line(a,edge+Vector2(j*2-2,0),Color("70542d",1-u),.85)
		if hot:_fire(c,edge,age,seed_id,energy)
		else:_bubbles(c,edge,age,seed_id,energy)
		for j in 8:
			var phase:=seed_id+j*7.4
			var f:=clampf((age-.049*j)/.82,0,1)
			if f<=0 or f>=1:continue
			var pos:=(p+Vector2(6*sin(phase)+4*f*cos(f*7+phase),-f*(24+9*cos(phase)))).snapped(Vector2(.5,.5))
			if j%3==0:
				var tint:=Color("281f32") if hot else Color("9cbd50")
				Wildlife.glow(c,pos,5+6*f,tint,.48*(1-f))
			elif hot:
				c.draw_rect(Rect2(pos,Vector2(.75,1.75)),Color(GLINT.lerp(FIRE,f),1-f*f))
			else:
				c.draw_line(pos,pos+Vector2(1-sin(phase),cos(phase+age*24)),Color("cbdf71",1-f),.85)
