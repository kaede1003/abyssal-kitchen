extends RefCounted
## The initial cast commits a maximum footprint in plain saveable numbers.
## New cover can shorten it. Digging or swinging after the warning can never
## extend the attack beyond that footprint. Rendering and damage share lanes.
const Art = preload("res://game/world/warden_stage.gd")
const Outfit = preload("res://game/core/outfit.gd")
const SKILLS := ["cinder_surge","spore_bloom","rime_cross"]
const NAMES := ["烈岩潮","孢子丛","冰棱十字"]
const COLORS := [Color("ff7b35"),Color("bedf4a"),Color("6ee9ff")]
const HINTS := [
	"烈岩潮沿地表奔涌。跃起或收绳，引水也能截断。",
	"孢子丛锁定落脚点。攀高离开花圈，面具可减伤。",
	"冰棱十字锁住两条斜线。横移两格，避开交点。"
]
const GLOW := Color("fff8c8")
const INCANDESCENT := Color("ff4835")
const OUTLINE := Color("180f2e")


static func biome() -> int:
	if Game.s.get("mode","")!="endless":return -1
	var data:Dictionary=Game.s.world.get("continent",{})
	if data.get("routes",0)!=2 or data.get("story",false):return -1
	return int(Game.s.biome)


static func prepare(f,m:Dictionary) -> bool:
	if m.elite==0:return false
	var zone:=biome()
	if zone<0:return false
	# Normal leaping attacks can increment the native round counter again.
	# Use a separate count so close-range encounters keep the same rhythm.
	if m.get("salvo_rest",0)>0:
		m.salvo_rest-=1
		return false
	var origin:Vector2=m.p
	var lines:=_geometry(f,SKILLS[zone],origin,f.dive.actor)
	if lines.is_empty():return false
	m.salvo_rest=2
	m.target=f.dive.actor
	m.cast_x=origin.x
	m.cast_y=origin.y
	m.pattern=SKILLS[zone]
	m.duration=clampf(1.28/m.attack_speed,.93,1.45)
	m.timer=m.duration
	m.vel=Vector2.ZERO
	# Keep world positions independent of any new camera or monster pose.
	var saved:=[]
	for line in lines:
		var a:Vector2=line[0]
		var b:Vector2=line[1]
		saved.append([a.x,a.y,b.x,b.y,line[2]])
	m.fronts=saved
	Sound.fx("charge",clampf((origin.x-m.target.x)/199.0,-1,1))
	return true


static func _clear(f,p:Vector2) -> bool:
	var tile:Vector2i=f.dive.tile_at(p)
	return not f.dive.cave.solid(tile.x,tile.y)


static func _surge(f,start:Vector2,axis:Vector2,span:float) -> Vector2:
	var end:=start
	for j in range(0,ceili(span)+1,2):
		var q:=start+axis*minf(j,span)
		# A two-pixel sampling interval is narrower than any floor break.
		if not _clear(f,q) or _clear(f,q+Vector2(0,13)):break
		if f.dive.cave.fluid_at(q) in ["water","swamp"]:break
		end=q
	return end


static func _geometry(f,pattern:String,origin:Vector2,center:Vector2)->Array:
	var result:=[]
	match pattern:
		"cinder_surge":
			var axis:=Vector2.RIGHT if center.x>=origin.x else Vector2.LEFT
			var p:=origin+Vector2(0,-2)
			var end:=_surge(f,p,axis,125.0)
			if end!=p:result.append([p,end,13.0])
		"spore_bloom":
			for dx in [-34,0,34]:
				var p:=center+Vector2(dx,0)
				if _clear(f,p) and f._visible(origin,p):
					result.append([p,p,19.0])
		"rime_cross":
			if not _clear(f,center) or not f._visible(origin,center):return []
			for i in 4:
				var axis:=Vector2.from_angle(PI*.25+i*PI*.5)
				result.append([center,f._trace(center,axis,74.0),8.0])
	return result


static func lanes(f,m:Dictionary)->Array:
	var origin:=Vector2(m.cast_x,m.cast_y)
	var lines:=[]
	for segment in m.get("fronts",[]):
		var p:=Vector2(segment[0],segment[1])
		if not _clear(f,p) or not f._visible(origin,p):continue
		var tip:=Vector2(segment[2],segment[3])
		var delta:=tip-p
		if m.pattern=="cinder_surge":
			tip=_surge(f,p,delta.normalized(),delta.length())
			if tip==p:continue
		elif m.pattern=="rime_cross":
			tip=f._trace(p,delta,delta.length())
		lines.append([p,tip,float(segment[4])])
	return lines


static func strike(f,m:Dictionary)->void:
	if m.state!="charge":return
	var d=f.dive
	var origin:=Vector2(m.cast_x,m.cast_y)
	var index:=SKILLS.find(m.pattern)
	var hue:Color=COLORS[index]
	var struck:=false
	m.state="strike"
	m.duration=.43
	m.timer=m.duration
	for segment in lanes(f,m):
		var a:Vector2=segment[0]
		var b:Vector2=segment[1]
		var p:=a if a==b else Geometry2D.get_closest_point_to_segment(d.actor,a,b)
		var clipped:bool=m.pattern=="cinder_surge" and (d.actor-b).dot(b-a)>0
		if not clipped and p.distance_to(d.actor)<=segment[2] and f._visible(p,d.actor):
			struck=true
		d.view.burst(b,hue,8,56)
		if m.pattern=="spore_bloom":d.view.ring(a,hue,segment[2],.32)
		elif a!=b:d.view.beam(a,b,hue,2,.21)
	if struck and f._visible(origin,d.actor):
		var strength:float=f.STATS[m.kind][2]*m.damage_scale*f._difficulty
		if m.pattern=="spore_bloom" and Outfit.level(Game.s,"mask")>0:
			strength*=.35
			d.view.ring(d.actor,Color("85e8c9"),16,.24)
		d.hurt(roundf(strength),origin,NAMES[index])
	d.view.quake([2.65,.85,1.75][index])
	Sound.fx(["blast","hiss","break"][index])


static func _flame(c:CanvasItem,p:Vector2,axis:Vector2,j:int,t:float,u:float,burst:bool)->void:
	# A trailing tongue, gold core and loose embers run in the wave's direction.
	var rise:=4.0+u*2.5+3.0*sin(j*2.8-t*8.5)
	var alpha:=1.0-u if burst else .54+u*.44
	var body:=Color("ff6521",alpha)
	var core:=Color("ffdc51",alpha)
	for k in ceili(rise):
		var h:=float(k)/rise
		var q:=p+Vector2.UP*k-axis*(h*h*3+sin(t*6+j+h*5)*.95)
		var r:=maxf(.55,(1-h)*3.75)
		Art.dot(c,q,r,body)
		if h<.63:Art.dot(c,q+axis*.7,r*.55,core)
	Art.dot(c,p+Vector2.DOWN,1.15,Color(GLOW,alpha))
	var drift:=fposmod(t*1.9+j*.75,1.0)
	Art.dot(c,p+Vector2.UP*(6+drift*6)+axis*(drift*5-3),.8,Color(core,alpha*(1-drift)))


static func paint(f,c:CanvasItem,m:Dictionary,t:float)->void:
	var cam:Vector2=f.dive.view.cam
	var burst:bool=m.state=="strike"
	var u:=clampf(1.0-m.timer/maxf(.01,m.duration),0,1)
	var hue:Color=COLORS[SKILLS.find(m.pattern)]
	var ink:=Color(hue,1-u) if burst else hue.lerp(GLOW,u*.52)
	var hot:=Color(GLOW,1-u if burst else .8)
	for segment in lanes(f,m):
		var a:Vector2=segment[0]-cam
		var b:Vector2=segment[1]-cam
		var width:float=segment[2]
		if m.pattern=="spore_bloom":
			c.draw_circle(a,width,Color(hue,.12+.2*u if not burst else .46*(1-u)))
			c.draw_arc(a,width,0,TAU,28,Color(OUTLINE,ink.a),2.4)
			c.draw_arc(a,width,0,TAU,28,ink,1.2)
			if not burst:c.draw_arc(a,width-3,-PI*.5,-PI*.5+maxf(.005,u)*TAU,28,hot,1.5)
			for j in 6:
				var v:=Vector2.from_angle(TAU*j/6+t*.92)
				var p:=a+v*width*(u if burst else .69-.37*u)
				Art.dot(c,p,1.4,ink)
				Art.dot(c,p-Vector2(0,1),.55,hot)
				if not burst:
					var seed:=a+v*(width-1.5)
					c.draw_line(seed-v*2.8,seed,hue,2.8)
					Art.dot(c,seed,1.05,hot)
			Art.halo(c,a,width,hue,.42*ink.a)
			continue
		if a.distance_squared_to(b)<1:continue
		var axis:=a.direction_to(b)
		var side:=axis.orthogonal()*width
		c.draw_line(a,b,Color(hue,(.56 if burst else .22)*ink.a),width*2)
		for sign_y in [-1,1]:
			var offset:Vector2=side*sign_y
			c.draw_line(a+offset,b+offset,Color(ink,.63*ink.a),.82)
		if burst:
			c.draw_line(a,b,hot,2.1)
		else:
			c.draw_dashed_line(a,b,INCANDESCENT,1.15,5.0)
			c.draw_line(a,a.lerp(b,u),hot,1.35)
		var n:=maxi(1,ceili(a.distance_to(b)/13.0))
		for j in n:
			var p:=a.lerp(b,(j+.5)/n)
			if m.pattern=="cinder_surge":
				_flame(c,p,axis,j,t,u,burst)
			else:
				Art.gem(c,p,1.55+u*1.17,ink,axis.angle()+PI*.5)
		Art.glint(c,b,3.2*ink.a,ink)
