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

static func hit(view, at:Vector2, axis:Vector2, weapon:String, damage:int, armored:bool, fatal:bool)->void:
	if damage<=0 or not view.has_method("impact"):return
	var level:=clampf(float(damage)/52.0,.0,.62)
	var power:float=FORCE[weapon]+level+(.25 if armored else 0.0)
	view.impact(at,axis,weapon,Arsenal.TINT[weapon],power,.24 if not fatal else .33)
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
	var radius:float=(12.0 if weapon else 15.0)*power
	if not weapon:
		_signature(c,e.style,e.origin-cam,p,col,axis,u,radius,reduced)
	if reduced:
		Stage.halo(c,p,radius,tint,.35*fade)
		Stage.dot(c,p,2,light)
		return
	_flare(c,p,axis,tint,radius,u)
	var count:=roundi((9 if weapon else 16)*e.sparks)
	for j in count:
		var f:=fposmod(.25+j*.618,1)
		var angle:=sin(j*107.4)*(.75 if weapon else 1.71)
		var speed:=radius*(.52+f*1.36)
		var dir:=axis.rotated(angle)*(1 if weapon else -1)
		if j%4==1:dir=-dir
		var tip:=p+dir*speed*travel+Vector2.DOWN*u*u*(15 if weapon else 42)
		var trail:=dir*speed*(.02+.46*(1.0-u)*(1.0-u))
		_spike(c,tip-trail,trail,(1.1+1.3*f)*fade,col)
		Stage.dot(c,tip,(.5+f*.79)*fade,light if j%2 else col)
	if not weapon:return
	var radius_now:float=radius*(.3+.84*travel)
	match e.style:
		"blade":
			var edge:=axis.rotated(-.93)
			for k in [-1,1]:
				_spike(c,p,edge*radius_now*1.85*k,1.65*fade,col)
				_spike(c,p,edge*radius_now*1.72*k,.79*fade,light)
		"arc":
			for j in 3:
				var tip:=p+axis.rotated(TAU*j/3+u)*radius_now
				Stage.spark(c,p,tip,u,col)
		"pulse":
			# Blue plasma splays backwards on the face that stopped it.
			for side in [-1,1]:
				var normal:=axis.orthogonal()*float(side)
				var tip:=p+normal*radius_now
				c.draw_line(tip-axis*radius_now*.58,tip,col,.9)
				_spike(c,p,(normal-axis*.38)*radius_now,1.6*fade,light)
		"scatter":
			for j in 6:
				var dir:=axis.rotated(1.1*sin(j*4.4))
				var tail:=p+dir*radius_now*.48
				_spike(c,tail,dir*radius_now*(1.0+j*.08),1.6*fade,Color("ff8f33",fade))
				Stage.dot(c,tail+dir*radius_now,.8*fade,light)
		"lance":
			# Different inclinations keep a row of pierced armour from
			# reading as three overlapping reticles on the same line.
			var tilt:float=sin(e.a.x*.068+e.a.y*.142)*.45+.28
			var normal:=axis.orthogonal().rotated(tilt)
			for side in [-1,1]:
				var shard:=normal*float(side)*radius_now
				_spike(c,p+shard*.12,shard,1.6*fade,col)
				_spike(c,p+shard*.12,shard*.75,.6*fade,light)
				var at:=p+shard*.72
				c.draw_line(at,at+axis*radius_now*.45,Color("7fffb6",fade),1.1)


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
