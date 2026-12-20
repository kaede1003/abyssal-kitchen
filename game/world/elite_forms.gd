extends RefCounted
## Armoured landing-slope encounters. The charged attack, its warning and
## collision all use the same committed lines, including after a reload.
const Art=preload("res://game/world/warden_stage.gd")
const PATTERNS:=["pincer","fault","press"]
const TEAL:=Color("70ffe0")
const BRASS:=Color("ffd28a")
const EDGE:=Color("172031")
const FORMS:={
	# Diver-side shot damage, half arc, exposed seconds, recovery pattern
	26:[.62,.47,1.05,"pincer"],
	58:[.55,.55,.78,"fault"],
	92:[.51,.58,.61,"press"]
}
const NAMES:={"pincer":"合钳","fault":"断层","press":"锻压"}


static func applies(m:Dictionary)->bool:
	# Outer districts have their own shields and local hunts. Never stack
	# both mitigation systems or change the planet-specific opener.
	return m.elite>0 and Game.s.world.get("district",0)==0 and Game.s.mode=="story" and Game.s.world.get("journey",false)


static func guarded(m:Dictionary)->bool:
	return applies(m) and not m.get("cracked",false) and m.stun<=0. and m.exposed<=0. and m.ground


static func guard(f,m:Dictionary,value:int,at:Vector2,source:Vector2)->int:
	if not guarded(m):return value
	var form:Array=FORMS[m.elite]
	var center:Vector2=m.p-Vector2(0,4)
	var origin:Vector2=source if source.is_finite() else f.dive.actor
	var axis:=center.direction_to(origin)
	if axis.dot(Vector2(m.facing,0))<cos(form[1]):return value
	var point:Vector2=center+axis*17
	f.dive.view.burst(point,BRASS,4,36)
	if not m.get("plating_seen",false):
		m.plating_seen=true
		f.dive.hud.float_text(at+Vector2.UP*23,"正面护甲",BRASS)
	return maxi(1,roundi(value*form[0]))


static func counter(f,m:Dictionary,connected:bool)->void:
	if connected or not applies(m) or not f._visible(m.p,f.dive.actor):return
	# Environmental breaks can outlast this opening. Do not shorten them.
	m.exposed=maxf(m.exposed,FORMS[m.elite][2])
	f.dive.view.ring(m.p,TEAL,29,.39)
	f.dive.view.burst(m.p,TEAL,12,52)
	f.dive.hud.float_text(m.p-Vector2(0,25),"破绽",TEAL)
	Sound.fx("seal",clampf((m.p.x-f.dive.actor.x)/199.,-1,1))


static func _lock(f,lines:Array,a:Vector2,end:Vector2,width:float)->void:
	if a.distance_squared_to(end)<1.:return
	var b:Vector2=f._trace(a,a.direction_to(end),a.distance_to(end))
	if a.distance_squared_to(b)<1.:return
	lines.append([a.x,a.y,b.x,b.y,width])


static func prepare(f,m:Dictionary)->bool:
	if not applies(m) or m.round==0 or m.hp*10>m.total*7:return false
	if m.get("recover_form",false):
		m.recover_form=false
		return false
	var d=f.dive
	var point:Vector2=d.actor
	var origin:Vector2=m.p
	var lines:=[]
	var pattern:String=FORMS[m.elite][3]
	match pattern:
		"pincer":
			# Two snaps converge from above. Leave the crossing sideways.
			for side in [-1,1]:
				var corner:Vector2=f._trace(point,Vector2(side,-2),63)
				_lock(f,lines,corner,point,11.)
		"fault":
			# A low horizontal fracture. Leap instead of shifting into
			# the previous round's gap between the three gold spurs.
			for side in [-1,1]:
				_lock(f,lines,origin,origin+Vector2(133*side,0),15.)
		"press":
			# The centre column collapses while the hot rail punishes
			# a high jump. A horizontal escape under the rail stays safe.
			var top:Vector2=f._trace(point,Vector2.UP,75)
			_lock(f,lines,top,point,17.)
			if top.y<point.y-35:
				var bar:=point-Vector2(0,31)
				for side in [-1,1]:
					_lock(f,lines,bar,bar+Vector2(side*82,0),9.)
	if lines.is_empty():return false
	m.form_lines=lines
	m.pattern=pattern
	m.target=point
	m.cast_x=origin.x
	m.cast_y=origin.y
	m.round+=1
	m.recover_form=true
	m.duration=clampf(1.31/m.attack_speed,.86,1.28)
	m.timer=m.duration
	m.vel=Vector2.ZERO
	d.hud.float_text(m.p-Vector2(0,25),NAMES[pattern],BRASS)
	Sound.fx("charge",clampf((m.p.x-point.x)/199.,-1,1))
	return true


static func lanes(f,m:Dictionary)->Array:
	var result:=[]
	for line in m.get("form_lines",[]):
		var a:=Vector2(line[0],line[1])
		var end:=Vector2(line[2],line[3])
		var b:Vector2=f._trace(a,a.direction_to(end),a.distance_to(end))
		if a.distance_squared_to(b)>=1.:result.append([a,b,float(line[4])])
	return result


static func crest(c:CanvasItem,p:Vector2,t:float,m:Dictionary)->void:
	if not m.wake or not applies(m):return
	var center:=p+Vector2.UP*4
	if m.exposed>0:
		var fraction:=minf(1.,m.exposed/FORMS[m.elite][2])
		for i in 2:
			var a:=t*2.4+PI*i
			c.draw_arc(center,19,a,a+fraction*2.85,14,EDGE,3.)
			c.draw_arc(center,19,a,a+fraction*2.85,14,TEAL,1.5)
			Art.dot(c,center+Vector2.from_angle(a)*19,1.3,TEAL)
	elif guarded(m):
		var angle:=0. if m.facing>0 else PI
		var half_angle:float=FORMS[m.elite][1]
		var shade:=Color("fff6c1") if m.hurt>0. else BRASS
		c.draw_arc(center,17,angle-half_angle,angle+half_angle,11,EDGE,3.)
		c.draw_arc(center,17,angle-half_angle,angle+half_angle,11,shade,1.2)
		var at:=center+Vector2.from_angle(angle+sin(t*4.)*half_angle)*17
		Art.glint(c,at,2.+m.hurt*8.,shade)
