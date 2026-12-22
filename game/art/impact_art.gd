extends RefCounted
## Pure world-space collision accents. The caller has already paid the
## damage or resolved the boss lane. Playback never searches for targets.
const Stage = preload("res://game/world/warden_stage.gd")
const Arsenal = preload("res://game/world/arsenal.gd")
const IVORY := Color("fffee7")
const FORCE := {"blade":1.04, "pulse":.63, "scatter":1.13, "lance":1.24, "arc":.82}
const ELEMENT := ["", "pollen", "basalt", "dunes", "petals", "spray", "tide", "spores",
	"ice", "maelstrom", "prism", "eclipse", "miasma", "thunder", "fault", "vent", "clock"]
const RUMBLE := [0., 2., 4.2, 3.6, 1.9, 2.2, 3.2, 2., 2.8, 3.2, 2.5, 3.2, 2.45, 3.2, 4., 4., 3.1]

static func hit(view, at:Vector2, axis:Vector2, weapon:String, damage:int, armored:bool, fatal:bool, critical:=false)->void:
	if damage<=0 or not view.has_method("impact"):return
	var level:=clampf(float(damage)/52.0,.0,.62)
	var power:float=FORCE[weapon]+level+(.25 if armored else 0.0)
	var life:=.28 if fatal else .24 if critical else .18
	view.impact(at,axis,weapon,Arsenal.TINT[weapon],power,life,at,critical or fatal)
	if weapon=="blade" and (damage>=24 or fatal):
		Sound.fx("break",clampf((at.x-view.dive.actor.x)/200.0,-1,1))


static func slam(view,number:int,a:Vector2,b:Vector2,phase_two:bool,followup:bool)->void:
	if not view.has_method("impact"):return
	var power:float=RUMBLE[number]*(1.17 if phase_two else 1.0)*(.68 if followup else 1.0)
	var axis:=a.direction_to(b)
	if axis.is_zero_approx():axis=Vector2.DOWN
	view.impact(b,axis,ELEMENT[number],Stage.tint(number),power,.56,a)
	if not followup:
		view.quake(power*.72)
		if number in [2,3,14,15]:Sound.fx("break")
		elif number in [5,6,9]:Sound.fx("splash")
		elif number in [1,4,7,12]:Sound.fx("hiss")


static func _spike(c:CanvasItem,p:Vector2,d:Vector2,w:float,tint:Color)->void:
	if d.length_squared()<.8 or w<=.04:return
	var shoulder:=d.orthogonal().normalized()*w
	var peak:=p+d*.18
	c.draw_colored_polygon(PackedVector2Array([p,peak+shoulder,p+d,peak-shoulder]),tint)


static func _flare(c:CanvasItem,p:Vector2,axis:Vector2,tone:Color,r:float,u:float)->void:
	var pulse:=1.0-smoothstep(.09,.56,u)
	if pulse<=.01:return
	Stage.halo(c,p,2.15*r,tone,.48*pulse)
	var ring_r:=r*(.35+.85*smoothstep(.0,.56,u))
	c.draw_arc(p,ring_r,0.0,TAU,28,Color(tone,pulse*.58),1.4*pulse,true)
	c.draw_arc(p,ring_r*.78,0.0,TAU,24,Color(IVORY,pulse*.45),0.75*pulse,true)
	for k in 8:
		var dir:=axis.rotated(k*TAU/8)
		var len:=r*(1.28 if k==0 else .78 if k%2==0 else .46)
		_spike(c,p,dir*len*pulse,len*.148*pulse,Color(tone,pulse))
		_spike(c,p,dir*len*pulse*.82,len*.068*pulse,Color(IVORY,pulse))
	c.draw_circle(p,r*.16*pulse,Color(IVORY,pulse))


static func draw(c:CanvasItem,cam:Vector2,e:Dictionary)->void:
	var p:Vector2=(e.a-cam).round()
	var u:=clampf(e.age/e.ttl,0,1)
	var axis:Vector2=e.axis
	var power:float=e.force
	var tint:Color=e.color
	var fade:=1.0-smoothstep(.13,1,u)
	var travel:=1-pow(1-u,2.65)
	var light:=Color(IVORY,fade)
	var col:=Color(tint,fade)
	var weapon:bool=FORCE.has(e.style)
	var reduced:bool=not Game.settings.get("motion",true)
	if weapon:
		_contact(c,p,axis,e,u,fade,reduced)
		return
	var radius:float=15.0*power
	_signature(c,e.style,e.origin-cam,p,col,axis,u,radius,reduced)
	if reduced:
		Stage.halo(c,p,radius,tint,.35*fade)
		Stage.dot(c,p,2,light)
		return
	_flare(c,p,axis,tint,radius,u)
	var count:=roundi(16*e.sparks)
	for j in count:
		var f:=fposmod(.25+j*.618,1)
		var angle:=sin(j*107.4)*1.71
		var speed:=radius*(.52+f*1.36)
		var dir:=-axis.rotated(angle)
		if j%4==1:dir=-dir
		var tip:=p+dir*speed*travel+Vector2.DOWN*u*u*42
		var trail:=dir*speed*(.02+.46*(1.0-u)*(1.0-u))
		_spike(c,tip-trail,trail,(1.1+1.3*f)*fade,col)
		Stage.dot(c,tip,(.5+f*.79)*fade,light if j%2 else col)


## Contact marks point away from the surface. Leave the target's centre and
## the line above its head open for its pose, tell and health readout.
static func _contact(c:CanvasItem,p:Vector2,axis:Vector2,e:Dictionary,u:float,fade:float,quiet:bool)->void:
	var strong:bool=e.critical
	var radius:=clampf(float(e.force)*4.4,4.6,8.2)*(1.28 if strong else 1.0)
	var col:=Color(e.color,fade)
	var light:=Color(IVORY,fade)
	var gold:=Color("ffca56",fade)
	var normal:=axis.orthogonal()
	Stage.halo(c,p,radius*1.85,col,.33*fade)
	if quiet:
		Stage.dot(c,p,1.85,gold if strong else col)
		Stage.dot(c,p,.82,light)
		return
	var travel:=1.0-pow(1.0-u,3.0)
	var r:=radius*(.44+.78*travel)
	var core:=1-smoothstep(.0,.58,u)
	if core>.01:
		var cross_r:=r*(1.35 if strong else 1.0)
		var star_col:=gold if strong else col
		for k in 4:
			var sdir:=axis.rotated(k*PI*0.5+0.22)
			var slen:=cross_r*(1.15 if k%2==0 else 0.85)*core
			_spike(c,p,sdir*slen,slen*(0.18 if strong else 0.14),Color(star_col,core))
			_spike(c,p,sdir*slen*0.72,slen*0.08,Color(IVORY,core))
		Stage.dot(c,p,2.6*core,star_col)
		Stage.dot(c,p,1.5*core,light)
	if strong:
		# Four gold chips break away only on confirmed amplified damage,
		# a timed parry or the killing blow.
		for i in 4:
			var ray:=axis.rotated(.68+PI*.5*i)
			var edge:=p+ray*(r*1.48)
			_spike(c,edge-ray*5*fade,ray*7.2*fade,1.45*fade,gold)
			Stage.dot(c,edge,.92*fade,light)
	match e.style:
		"blade":
			var edge:=axis.rotated(1.07)*r
			for side in [-1,1]:
				var v:=edge*float(side)*1.9
				_spike(c,p,v,1.44*fade,col)
				_spike(c,p,v*.91,.64*fade,light)
			_spike(c,p+normal*2,-axis*r*.83,.93*fade,gold)
		"arc":
			for j in 3:
				var v:=axis.rotated(TAU*j/3+.7+u)*r
				var path:=PackedVector2Array([p+v*.14,p+v*.63-v.orthogonal()*.14,p+v*.59+v.orthogonal()*.13,p+v*1.39])
				c.draw_polyline(path,col,1.3*fade)
				c.draw_polyline(path,light,.53*fade)
		"pulse":
			for side in [-1,1]:
				var v:=(normal*float(side)-axis*.49)*r
				_spike(c,p,v,1.27*fade,col)
				_spike(c,p,v*.9,.52*fade,light)
				Stage.dot(c,p+v*1.27,.61*fade,col)
		"scatter":
			for j in 5:
				var v:=-axis.rotated((j-2)*.68)*r*(.63+.29*(j%3))
				_spike(c,p+v*.25,v,1.33*fade,col)
				Stage.dot(c,p+v*1.25,.72*fade,gold)
		"lance":
			var tilt:float=sin(e.a.x*.068+e.a.y*.142)*.45+.28
			for side in [-1,1]:
				var v:=normal.rotated(tilt)*r*float(side)
				_spike(c,p+v*.20,v,1.15*fade,col)
				_spike(c,p+v*.20,v*.77,.54*fade,light)
	for j in roundi((5 if strong else 3)*e.sparks):
		var dir:=-axis.rotated(1.43*sin(j*7.33+e.a.y))
		var tip:=p+dir*travel*radius*(1.35+.19*j)+Vector2.DOWN*u*u*6
		Stage.dot(c,tip,.69*fade,light if j%2 else col)


## Every family leaves a distinct residue at the actual stopped endpoint.
## Wide lanes also carry particles along their span. These remnants fade
## during recovery and never mark a new hurt box.
static func _signature(c:CanvasItem,style:String,a:Vector2,p:Vector2,col:Color,v:Vector2,u:float,r:float,quiet:bool)->void:
	var travel:=smoothstep(.0,.89,u)
	var alpha:=col.a
	var light:=Color(IVORY,alpha)
	var count:=5 if quiet else 13
	var origin:=p.lerp(a,.5) if a.is_finite() else p
	var normal:=v.orthogonal()
	Stage.halo(c,origin,r*1.5,col,.28*alpha)
	match style:
		"fault","basalt","dunes","vent":
			for j in count:
				var pos:=a.lerp(p,(j+.5)/count)
				var t:=clampf((u-j*.018)*1.3,0,1)
				var height:=sin(t*PI)*(.28+.42*absf(sin(j*3.71)))*r
				var shift:=0.0 if quiet else sin(j*1.8)*9*travel
				var d:=Vector2(shift,-height)
				var rock:=col.darkened(.52)
				if style=="vent":
					_spike(c,pos,d*1.4,4.8,col)
					_spike(c,pos,d,2.45,light)
				else:
					_spike(c,pos,d.rotated(.41 if style=="dunes" else -.15),5.4,rock)
					_spike(c,pos,d,2.8,col)
				Stage.dot(c,pos+d*1.5,1.46*alpha,light)
		"spray","tide","maelstrom":
			for j in count:
				var center:=a.lerp(p,float(j)/count)
				var dir:=v.rotated(sin(j*2.53+u*6)*1.7)
				var drop:=center+dir*r*(.16+.53*travel)-Vector2.UP*16*u*u
				if style=="tide":drop=center-Vector2(0,sin(PI*u)*r*(.29+.39*absf(sin(j*5.2))))
				if style=="maelstrom":drop=drop.lerp(p,travel)
				c.draw_circle(drop,3.4*alpha,Color(col,.55*alpha))
				Stage.dot(c,drop-Vector2.ONE,1.15*alpha,light)
		"ice","prism","thunder":
			for j in range(1,count):
				var point:=a.lerp(p,float(j)/count)
				var side:=1 if j%2 else -1
				var dir:=normal.rotated(.36*sin(j*4.89))*side
				var size:=r*(.17+.5*absf(cos(j*.77)))*travel
				if style=="thunder":Stage.spark(c,point,point+dir*size*1.5,u,col)
				else:
					var tone:=light if style=="ice" else Color.from_hsv(fposmod(j*.175+u*.15,1),.61,1,alpha)
					_spike(c,point,dir*size,3.1*alpha,tone)
					Stage.dot(c,point+dir*size,1.05*alpha,light)
		"clock","eclipse":
			var radius:=r*(.5+travel)
			if style=="eclipse":c.draw_circle(p,radius*.6,Color("211131",alpha*.61))
			for j in 12:
				var arm:=Vector2.from_angle(TAU*j/12+u*(1.3 if style=="clock" else -1.87))
				c.draw_line(p+arm*radius,p+arm*radius*(.73 if j%3==0 else .85),light,1.6)
				if j%3==0:c.draw_arc(p,radius*.82,arm.angle(),arm.angle()+1.22,12,col,1.8)
		_:
			for j in count:
				var pos:=a.lerp(p,float(j)/count)
				var wind:=Vector2(sin(j*1.43+u*6)*.44,-1)*r*travel
				if style=="miasma":wind.y*=.55
				var pt:=pos+wind*(.42+.56*absf(sin(j*1.79)))
				var size:=(1.3+1.7*absf(cos(j*5.1)))*alpha
				if style in ["petals","pollen"]:
					_spike(c,pt,Vector2.from_angle(j*5.3+u*7)*size*3,size,col)
				else:
					c.draw_circle(pt,size,Color(col,.6*alpha))
				Stage.dot(c,pt,size*.45,light)

## Fragments leave the struck face. The art sits in the terrain-masked
## combat pass so the far side of a one-tile wall stays perfectly dark.
static func ordnance(c:CanvasItem,cam:Vector2,e:Dictionary)->void:
	var p:Vector2=e.a-cam
	var u:=clampf(e.age/e.ttl,0.,1.)
	var fade:=1.-smoothstep(.14,1.,u)
	if fade<.04:return
	var hue:Color=e.color
	var n:Vector2=e.normal
	var side:=n.orthogonal()
	var quiet:bool=not Game.settings.get("motion",true)
	var air:bool=e.surface=="air"
	var scale:float=e.scale
	var spread:float=scale*(23. if air else 39.)
	var wave:=1.-pow(1.-u,3.25)
	var ink:=Color(hue,fade)
	var pale:=Color(IVORY,.9*fade)
	Stage.halo(c,p+n*2.,spread*(.76 if quiet else 1.42),hue,fade*(.38 if quiet else .7))
	if quiet:
		Stage.dot(c,p,2.8*scale,pale)
		for i in 4:
			var ray:=n.rotated((i-1.5)*.73)
			_spike(c,p+ray*2.,ray*spread*.45,1.23*scale,ink)
		return
	# A short white core, then a broken pressure crest narrowing to its
	# two tips. Atmospheric expiry has no stone or ricochet.
	var flare:=1.-smoothstep(.04,.42,u)
	if flare>0.:
		Stage.glint(c,p,8.*scale*flare,pale)
		for i in 7:
			var dir:=n.rotated((i-3)*.51)
			var len:=spread*flare*(.37 if i%2 else .62)
			_spike(c,p,dir*len,2.65*scale*flare,ink)
			_spike(c,p,dir*len*.75,1.18*scale*flare,pale)
	if not air and u<.64:
		var reach:=spread*(.18+wave)
		for s:float in [-1.,1.]:
			var last:=p+n*reach*.61
			for i in range(1,9):
				var v:=i*PI/17.
				var tip:=p+n*cos(v)*reach*.61+side*s*sin(v)*reach
				if i!=5:
					c.draw_line(last,tip,Color(hue,(.66-i*.038)*fade),2.4-.15*i)
					c.draw_line(last+n,tip+n,Color(IVORY,.64*fade),.85)
				last=tip
	var tone:Color=Color("a38889")
	match e.surface:
		"leaf":tone=Color("a7ea6b")
		"wood":tone=Color("df9348")
		"bronze":tone=Color("ffc260")
		"crystal":tone=Color("8defff")
	var count:=roundi((8. if air else 21.)*e.sparks*scale)
	var seed:=fposmod(e.a.x*.032+e.a.y*.057,1.)
	for j in count:
		var f:=fposmod(j*.618+seed,1.)
		var ray:=n.rotated(sin(j*39.2+seed)*(PI if air else 1.37))
		var tip:=p+ray*(spread*(.25+f)*wave)+Vector2.DOWN*(u*u*29.*scale)
		if not air and j%3==0:
			var turn:=ray.rotated(u*(5.+f*12.))
			var w:=turn.orthogonal()
			var r:=maxf(.55,(1.6+f*1.76)*scale*fade)
			var shape:=PackedVector2Array([tip-turn*r,tip-w*r*.88,tip+turn*r*1.64,tip+w*r*.62])
			c.draw_colored_polygon(shape,Color(tone.darkened(.36),fade))
			c.draw_colored_polygon(PackedVector2Array([shape[1],tip,shape[2]]),Color(tone,fade))
			c.draw_line(shape[1],shape[2],pale,.69)
		else:
			_spike(c,tip,-ray*(3.+8.*f)*fade,1.18*scale*fade,ink)
			Stage.dot(c,tip,(.54+f)*fade,pale)
