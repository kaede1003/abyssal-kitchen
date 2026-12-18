extends RefCounted
## Short contact-only marks. The warning follows a live, exposed body;
## every burst after the strike stays anchored to the collision point.
const Stage = preload("res://game/world/warden_stage.gd")
const Light = preload("res://game/art/salvo_light.gd")
const Rhythm = preload("res://game/world/combat_rhythm.gd")
const IVORY := Color("fffce2")
const INK := Color("1e1330")


static func warning(c:CanvasItem,d,m:Dictionary,p:Vector2)->void:
	if Game.s.weapon!="blade" or d.strike_cooldown>m.timer or d.fauna.rhythm.held:return
	if not Rhythm.windup(m):return
	var at:Vector2=m.p-Vector2(0,4 if m.elite else 0)
	var reach:float=d.weapon_stats().reach+(12 if m.elite else 8)
	if d.actor.distance_squared_to(at)>reach*reach or not d.fauna._target_visible(m,at):return
	var open:bool=m.timer<=Rhythm.WINDOW
	var progress:=smoothstep(Rhythm.WINDOW,Rhythm.LEAD,m.timer)
	var tint:=Rhythm.COUNTER if open else Color("ff894c")
	var center:=(p-Vector2(0,6)).round()
	if open:
		Stage.halo(c,center,20,tint,.33)
		Stage.glint(c,center-Vector2(0,14 if not m.elite else 11),4.4,tint)
	for side in [-1,1]:
		var offset:=19+3*progress if m.elite else 12+3*progress
		var edge:=center+Vector2(offset*side,0)
		var fin:=PackedVector2Array([edge+Vector2(-3*side,-4),edge,edge+Vector2(-3*side,4)])
		c.draw_polyline(fin,INK,3.3)
		c.draw_polyline(fin,tint,1.7)
		if open:Stage.dot(c,edge,1.15,IVORY)


static func draw(c:CanvasItem,cam:Vector2,e:Dictionary)->void:
	var p:Vector2=(e.a-cam).round()
	var u:=clampf(e.age/e.ttl,0,1)
	var alpha:=1-smoothstep(.24,1,u)
	var tone:=Color(e.color,alpha)
	if not Game.settings.motion:
		Stage.halo(c,p,16,tone,.29*alpha)
		Stage.dot(c,p,1.05,tone)
		return
	var axis:Vector2=e.axis
	var hi:=Color(IVORY,alpha)
	var phase:=1-pow(1-u,3)
	if e.style=="counter":
		# Two cuts arrive at different moments. Leave the centre clear
		# so the enemy's recovery and the pilot's silhouette stay legible.
		for i in 2:
			var v:=axis.rotated(-.87+i*1.66)
			var t:=smoothstep(i*.12,.55+i*.12,u)
			var a:=p-v*(13+14*t)
			var b:=p+v*(8+29*t)
			Light.ribbon(c,a,b,8,Color("ff6434",alpha*.72))
			c.draw_line(a,b,tone,3.0*alpha+.35)
			c.draw_line(a.lerp(p,.09),b,hi,1)
			Stage.dot(c,b,1.8*alpha,tone)
		for i in 2:
			var a:=axis.angle()+i*PI+phase*1.8
			c.draw_arc(p,9+14*phase,a,a+1.36,16,Color(INK,alpha*.65),2.8)
			c.draw_arc(p,9+14*phase,a,a+1.36,16,tone,1.4)
			c.draw_arc(p,11+18*phase,a+.18,a+1.18,14,Color(IVORY,alpha*.58),0.85)
		Stage.halo(c,p,24*alpha,tone,.32*alpha)
	elif e.style=="finish":
		# Three rotating petals fan out, then collapse into the centre.
		var r:=11+25*sin(PI*pow(u,.62))
		c.draw_arc(p,r*1.12,0,TAU,28,Color(tone,alpha*.32),1.2)
		for i in 3:
			var phi:=axis.angle()+TAU*i/3+phase*2.8
			var path:=PackedVector2Array()
			for j in 13:
				var t:=j/12.0
				path.append(p+Vector2.from_angle(phi-t*1.9)*r*(1-.36*t))
			c.draw_polyline(path,Color("1cbaef",.55*alpha),4.2)
			c.draw_polyline(path,tone,1.7)
			c.draw_line(path[0],path[3],hi,1.2)
			Stage.glint(c,path[0],4.8*alpha,tone)
		Stage.halo(c,p,38,tone,.42*alpha)
		if u>.64:Stage.glint(c,p,14*sin(PI*(u-.64)/.36),hi)
