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
	if d.length_squared()<.8 or w<=.04 or tint.a<=.005:return
	Stage.draw_seg(c,p,p+d,Stage.MECH_DIR+"s3_beam_seg.png",maxf(2.5,w*2.2),tint)


static func _flare(c:CanvasItem,p:Vector2,axis:Vector2,tone:Color,r:float,u:float)->void:
	var pulse:=1.0-smoothstep(.09,.62,u)
	if pulse<=.01:return
	Stage.halo(c,p,2.1*r,tone,.52*pulse)
	var ring_s:=r*(0.85+1.85*smoothstep(.0,.62,u))
	Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_shockwave_ring.png",p,Vector2.ONE*ring_s,axis.angle()+u*0.8,Color(tone,pulse*0.78))
	Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",p,Vector2.ONE*(r*1.85*(0.7+0.4*pulse)),axis.angle()+u*1.2,Color(tone.lerp(IVORY,0.45),pulse*0.92))
	Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",p,Vector2.ONE*(r*1.05*pulse),axis.angle()-u*1.5,Color(IVORY,pulse*0.88))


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
		Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",p,Vector2.ONE*radius*0.65,0.0,light)
		return
	_flare(c,p,axis,tint,radius,u)
	var count:=mini(8,roundi(10*e.sparks))
	for j in count:
		var f:=fposmod(.25+j*.618,1)
		var angle:=sin(j*107.4)*1.71
		var speed:=radius*(.48+f*1.22)
		var dir:=-axis.rotated(angle)
		if j%4==1:dir=-dir
		var tip:=p+dir*speed*travel+Vector2.DOWN*u*u*38
		Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_rock_shard_%d.png"%(j%3),tip,Vector2.ONE*(6.0+8.0*f)*fade,angle+u*7.0,col.lerp(light,0.3 if j%2 else 0.0))


## Contact marks point away from the surface. Leave the target's centre and
## the line above its head open for its pose, tell and health readout.
static func _contact(c:CanvasItem,p:Vector2,axis:Vector2,e:Dictionary,u:float,fade:float,quiet:bool)->void:
	var strong:bool=e.critical
	var radius:=clampf(float(e.force)*4.8,6.0,11.0)*(1.3 if strong else 1.0)
	var col:=Color(e.color,fade)
	var light:=Color(IVORY,fade)
	var gold:=Color("ffca56",fade)
	Stage.halo(c,p,radius*1.9,col,.36*fade)
	if quiet:
		Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",p,Vector2.ONE*radius*1.6,0.0,gold if strong else col)
		return
	var travel:=1.0-pow(1.0-u,3.0)
	var r:=radius*(.55+1.15*travel)
	var core:=1-smoothstep(.0,.62,u)
	if core>.01:
		var star_col:=gold if strong else col
		Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",p,Vector2.ONE*(r*(2.4 if strong else 1.9)),axis.angle()+u*1.1,Color(star_col,core))
		Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",p,Vector2.ONE*(r*1.15),axis.angle()-u*0.8,Color(IVORY,core*0.9))
	if strong:
		Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_shockwave_ring.png",p,Vector2.ONE*(r*2.4),axis.angle(),Color(gold,fade*0.8))
		for i in 4:
			var ray:=axis.rotated(.68+PI*.5*i)
			var edge:=p+ray*(r*1.25)
			Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_rock_shard_%d.png"%(i%3),edge,Vector2.ONE*(7.5*fade+2.0),ray.angle()+u*5.0,gold)
	match e.style:
		"blade":
			Stage.draw_seg(c,p-axis.rotated(1.07)*r*1.2,p+axis.rotated(1.07)*r*1.2,Stage.MECH_DIR+"s3_beam_seg.png",maxf(4.0,5.5*fade),col)
		"arc":
			for j in 2:
				var v:=axis.rotated(TAU*j/2+.7+u)*r*1.45
				Stage.draw_bolt(c,p,p+v,posmod(floori(u*12.0)+j,3),10.0,col)
		"pulse":
			Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_shockwave_ring.png",p,Vector2.ONE*(r*1.9),axis.angle(),col)
		"scatter":
			for j in 4:
				var v:=-axis.rotated((j-1.5)*.62)*r*(.7+.25*(j%2))
				Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_rock_shard_%d.png"%(j%3),p+v,Vector2.ONE*(6.5*fade+2.0),v.angle()+u*4.0,col.lerp(gold,0.4))
		"lance":
			Stage.draw_seg(c,p-axis*r*0.8,p+axis*r*1.4,Stage.MECH_DIR+"s3_beam_seg.png",maxf(4.0,6.0*fade),col)
	for j in mini(4,roundi((4 if strong else 2)*e.sparks)):
		var dir:=-axis.rotated(1.43*sin(j*7.33+e.a.y))
		var tip:=p+dir*travel*radius*(1.2+.18*j)+Vector2.DOWN*u*u*6
		Stage.halo(c,tip,2.4*fade+1.0,light if j%2 else col,fade*0.8)


## Every family leaves a distinct residue at the actual stopped endpoint.
## Wide lanes also carry particles along their span. These remnants fade
## during recovery and never mark a new hurt box.
static func _signature(c:CanvasItem,style:String,a:Vector2,p:Vector2,col:Color,v:Vector2,u:float,r:float,quiet:bool)->void:
	var travel:=smoothstep(.0,.89,u)
	var alpha:=col.a
	var light:=Color(IVORY,alpha)
	var count:=4 if quiet else 7
	var origin:=p.lerp(a,.5) if a.is_finite() else p
	var normal:=v.orthogonal()
	Stage.halo(c,origin,r*1.5,col,.30*alpha)
	match style:
		"fault","basalt","dunes","vent":
			for j in count:
				var pos:=a.lerp(p,(j+.5)/count)
				var t:=clampf((u-j*.022)*1.3,0,1)
				var height:=sin(t*PI)*(.35+.42*absf(sin(j*3.71)))*r
				var col_idx:=posmod(j+floori(u*6.0),3)
				if style=="vent":
					Stage.draw_sprite(c,Stage.VFX_DIR+"boss_magma_eruption_%d.png"%col_idx,pos,Vector2(height*0.85,height*1.35),0.0,Color(1.0,0.95,0.85,alpha),Vector2(0.5,0.95))
				else:
					Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_smoke_cloud_%d.png"%col_idx,pos+Vector2(0,-height*0.6),Vector2.ONE*(14.0+height*0.65),j+u,Color(col.lerp(Color("45312d"),0.5),alpha*0.62))
					Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_rock_shard_%d.png"%col_idx,pos+Vector2(sin(j*2.4)*8.0,-height),Vector2.ONE*(10.0+4.0*alpha),j+u*5.0,col)
		"spray","tide","maelstrom":
			for j in count:
				var center:=a.lerp(p,float(j)/count)
				var dir:=v.rotated(sin(j*2.53+u*6)*1.7)
				var drop:=center+dir*r*(.16+.53*travel)-Vector2.UP*14*u*u
				if style=="tide":drop=center-Vector2(0,sin(PI*u)*r*(.29+.39*absf(sin(j*5.2))))
				if style=="maelstrom":drop=drop.lerp(p,travel)
				Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_smoke_cloud_%d.png"%(j%3),drop,Vector2.ONE*(12.0+6.0*alpha),j+u*2.0,Color(col,alpha*0.58))
		"ice","prism","thunder":
			for j in range(1,count):
				var point:=a.lerp(p,float(j)/count)
				var side:=1 if j%2 else -1
				var dir:=normal.rotated(.36*sin(j*4.89))*side
				var size:=r*(.22+.5*absf(cos(j*.77)))*travel
				if style=="thunder":
					Stage.draw_bolt(c,point,point+dir*size*1.6,posmod(j+floori(u*12.0),3),14.0,col)
				else:
					var tone:=light if style=="ice" else Color.from_hsv(fposmod(j*.175+u*.15,1),.61,1,alpha)
					Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_rock_shard_%d.png"%(j%3),point+dir*size*0.6,Vector2.ONE*(8.0+size*0.5),dir.angle()+u*3.0,tone)
		"clock","eclipse":
			var radius:=r*(.7+1.2*travel)
			Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_shockwave_ring.png",p,Vector2.ONE*radius*2.0,u*(1.3 if style=="clock" else -1.87),col)
			Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",p,Vector2.ONE*radius*1.15,-u*2.0,light)
		_:
			for j in count:
				var pos:=a.lerp(p,float(j)/count)
				var wind:=Vector2(sin(j*1.43+u*6)*.44,-1)*r*travel
				if style=="miasma":wind.y*=.55
				var pt:=pos+wind*(.42+.56*absf(sin(j*1.79)))
				Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_smoke_cloud_%d.png"%(j%3),pt,Vector2.ONE*(10.0+10.0*alpha),j+u*2.5,Color(col,alpha*0.62))


## Fragments leave the struck face. The art sits in the terrain-masked
## combat pass so the far side of a one-tile wall stays perfectly dark.
static func ordnance(c:CanvasItem,cam:Vector2,e:Dictionary)->void:
	var p:Vector2=e.a-cam
	var u:=clampf(e.age/e.ttl,0.,1.)
	var fade:=1.-smoothstep(.14,1.,u)
	if fade<.04:return
	var hue:Color=e.color
	var n:Vector2=e.normal
	var quiet:bool=not Game.settings.get("motion",true)
	var air:bool=e.surface=="air"
	var scale:float=e.scale
	var spread:float=scale*(23. if air else 39.)
	var wave:=1.-pow(1.-u,3.25)
	var ink:=Color(hue,fade)
	var pale:=Color(IVORY,.9*fade)
	Stage.halo(c,p+n*2.,spread*(.76 if quiet else 1.42),hue,fade*(.38 if quiet else .7))
	if quiet:
		Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",p,Vector2.ONE*(16.0*scale),n.angle(),pale)
		return
	var flare:=1.-smoothstep(.04,.46,u)
	if flare>0.:
		Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",p,Vector2.ONE*(spread*1.45*flare),n.angle(),pale)
		Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_shockwave_ring.png",p,Vector2.ONE*(spread*(0.55+1.3*wave)),n.angle(),ink)
	var tone:Color=Color("a38889")
	match e.surface:
		"leaf":tone=Color("a7ea6b")
		"wood":tone=Color("df9348")
		"bronze":tone=Color("ffc260")
		"crystal":tone=Color("8defff")
	var count:=mini(9,roundi((5. if air else 9.)*e.sparks*scale))
	var seed:=fposmod(e.a.x*.032+e.a.y*.057,1.)
	for j in count:
		var f:=fposmod(j*.618+seed,1.)
		var ray:=n.rotated(sin(j*39.2+seed)*(PI if air else 1.37))
		var tip:=p+ray*(spread*(.25+f)*wave)+Vector2.DOWN*(u*u*29.*scale)
		if not air and j%2==0:
			var s:=maxf(4.0,(6.5+f*7.0)*scale*fade)
			Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_rock_shard_%d.png"%(j%3),tip,Vector2.ONE*s,seed+u*(5.+f*12.),Color(tone.lerp(hue,0.22),fade))
		else:
			Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_smoke_cloud_%d.png"%(j%3),tip,Vector2.ONE*(8.0+f*8.0)*scale,seed+u*3.0,Color(tone.lerp(hue,0.3),fade*0.48))
