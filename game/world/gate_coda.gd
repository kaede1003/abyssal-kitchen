extends "res://game/world/gate_finale_ink.gd"
## One immutable terrain sample on the last live pose. Nothing in this
## pass creates projectiles, contacts or collectible objects.
const Voice=preload("res://game/world/warden_sound.gd")
# [phase, legacy Foley key, shake, material sound, tail level in dB].
# The brief echo belongs to the remains, after the body has settled.
const BEATS:={
	8:[.73,"ion_snap",1.7,"break",-8.],9:[.80,"splash",2.7,"dash",-7.],
	11:[.71,"trinity",1.4,"dash",-7.5],14:[.81,"blast",3.3,"break",-6.],
	15:[.80,"bomb",3.8,"break",-5.],16:[.82,"bell",2.1,"summon",-7.]}
const Machine=preload("res://game/world/gate_coda_metal.gd")
const Aurora=preload("res://game/world/gate_coda_night.gd")
const FOAM=Color("b4ffff")
const ABYSS=Color("07529d")
const TURQUOISE=Color("22caff")


static func bind(d,b,e:Dictionary)->void:
	e.echo=false
	e.rock=PackedFloat32Array()
	var cell:Vector2i=d.tile_at(e.p)
	for i in range(-12,13):
		var y:=int(e.floor/d.TILE)
		for j in range(maxi(0,cell.y),mini(d.cave.depth+1,cell.y+8)):
			if not d.cave.solid(cell.x+i,j):continue
			y=j
			break
		e.rock.append(clampf(y*d.TILE-e.floor,-46.,53.))
	if e.code==14:
		e.trace=PackedVector2Array()
		for j in b.spine.size():
			if not b._disabled[j]:e.trace.append(b.spine[j].origin-e.p)


static func advance(d,e:Dictionary,u:float)->void:
	var beat:Array=BEATS[e.code]
	if e.echo or u<beat[0]:return
	e.echo=true
	if not Game.settings.motion or d.finished or d.recovering:return
	var offset:Vector2=e.p-d.view.cam
	if not Rect2(-80,-60,640,390).has_point(offset):return
	Voice.play(e.code,beat[3],e.p,d.actor,beat[4])
	d.view.quake(beat[2])


static func paint(c:CanvasItem,p:Vector2,u:float,e:Dictionary,front:bool)->void:
	var a:=smoothstep(.02,.14,u)*(1.-smoothstep(.86,1.,u))
	if a<.003:return
	var q:=Vector2(e.origin.x,e.ground)
	if not front:
		# A local exposure change rather than a full screen whiteout.
		var compression:=smoothstep(.23,e.burst-.04,u)*(1.-smoothstep(e.burst-.04,e.burst+.07,u))
		halo(c,p,256.,NAVY,compression*.71*a)
		var flash:=pulse(e.burst-.023,e.burst+.09,u)
		halo(c,p,174.,e.tint,flash*.53*a)
	if e.code in [8,11,16]:
		Aurora.draw(c,e,p,q,u,a,front)
	elif e.code in [14,15]:
		Machine.draw(c,e,p,q,u,a,front)
	else:
		_harbour(c,e,p,q,u,a,front)
	if front:
		var beat:float=BEATS[e.code][0]
		var impact:=pulse(beat-.016,beat+.113,u)
		if impact>.01:
			var hub:=p
			match e.code:
				9:hub=q+Vector2(48.,-78.)
				14:hub=q+Vector2(e.face*71.,-9.)
				15:hub.y-=105.
				16:hub.y-=22.
			halo(c,hub,53.,e.tint,a*impact*.67)
			flare(c,hub,19.*impact,IVORY,a)


static func pulse(start:float,finish:float,t:float)->float:
	return maxf(0.,sin(PI*clampf((t-start)/(finish-start),0.,1.)))


# The waterline rises through the actual skinned hull. The drowned city
# stays visible in the wake as an inverted, broken reflection.
static func _city(c:CanvasItem,base:Vector2,u:float,a:float)->void:
	var emerge:=smoothstep(.08,.50,u)
	var sink:=smoothstep(.50,.82,u)
	for j in range(-6,7):
		var side:=float(j)/6.
		var x:=j*15.
		var height:=(1.-side*side*.66)*(32.+noise(j)*37.)+float(j==0)*32.
		var h:=height*emerge*(1.-sink)
		if h<3.:continue
		var w:=5.+noise(j+7)*3.
		var root:=base+Vector2(x,0.)
		var roof:=root-Vector2(0,h)
		var cap:=roof+Vector2.UP*minf(h,17.)*(1.5 if j==0 else .77)
		var lit:=Color(FOAM,a*.73)
		c.draw_rect(Rect2(roof-Vector2(w,0),Vector2(w*2,h)),Color("122754",a))
		c.draw_rect(Rect2(roof-Vector2(w,0),Vector2(w*.65,h)),Color(ABYSS,a*.84))
		c.draw_colored_polygon(PackedVector2Array([roof-Vector2(w+1,0),cap,roof+Vector2(w+1,0)]),Color("174670",a))
		c.draw_line(roof-Vector2(w,0),cap,lit,1.)
		c.draw_line(roof-Vector2(w,0),root-Vector2(w,0),lit,.7)
		for k in int(h/8.):
			var window:=roof+Vector2(0,k*8.+3.)
			for dir in [-1.,1.]:
				var hot:=GOLD.lerp(IVORY,noise(j*3+k)) if noise(j*41+k)>.35 else SKY
				c.draw_rect(Rect2(window+Vector2(dir*2.5-1.,0),Vector2(1.8,3.1)),Color(hot,a))
			var reflection:=root+Vector2(sin(u*42+k*1.7)*2.4,k*2.2+1.)
			c.draw_line(reflection-Vector2(3,0),reflection+Vector2(3,0),Color(SKY,a*.5))
		flare(c,cap,2.2 if j else 7.,GOLD,a)


static func _harbour(c:CanvasItem,e:Dictionary,p:Vector2,g:Vector2,u:float,a:float,front:bool)->void:
	var rise:=smoothstep(.18,.61,u)
	var ebb:=smoothstep(.70,.99,u)
	var plunge:=smoothstep(.54,.89,u)
	var surface:=g-Vector2(0.,42.*rise*(1.-ebb))
	var width:=(40.+151.*rise)*(1.-.4*ebb)
	if not front:
		halo(c,surface+Vector2.UP*33.,159.,ABYSS,a*.88)
		for i in 9:
			var x:=(i-4)*39.
			var beam_base:=surface+Vector2(x,27.)
			var light:=pulse(.12+.06*noise(i),.81+.16*noise(i),u)
			blade(c,beam_base,Vector2(-x*.57,-238.),9.+7.*noise(i+2),TURQUOISE,a*light*.19)
		_city(c,surface,u,a)
		for i in 32:
			var t:=fposmod(noise(i)+u*.85,1.)
			var b:=g+Vector2(sin(i*3.49)*157.+sin(19*t+i)*5.,-t*171.)
			var r:=.75+noise(i+1)*2.
			c.draw_arc(b,r,.45,6.1,10,Color(FOAM,a*.58*sin(t*PI)),.63)
		return
	# Resolve a pair of travelling breaking waves with three layers of
	# water. Every crest, reflection and boat samples the same height.
	for j in 3:
		var crest:=PackedVector2Array()
		var hue:Color=[ABYSS,Color("088fd3"),TURQUOISE][j]
		for x in range(-100,101):
			var f:=x*.01
			var wavefront:=absf(f)-plunge*.90
			var height:=exp(-wavefront*wavefront*54.)*pulse(.53,.92,u)*(76.-j*23.)
			var h:=height+sin(f*20.+u*37.+j)*2.7+sin(f*31.+j)*1.4
			var edge:=1.-smoothstep(.76,1.,absf(f))
			var at:=surface+Vector2(width*f,j*7.-h*sqrt(1.-f*f))
			crest.append(at)
			var base:=g+Vector2(width*f,e.rock[clampi(roundi(at.x*.05-g.x*.05)+12,0,24)])
			at.y=lerpf(base.y,at.y,edge)
			crest[-1]=at
			if at.y<base.y:
				c.draw_line(at,Vector2(at.x,base.y),Color(hue,a*.47),width*.0105)
			if j==0 and height>4.:
				var ray:=Vector2(signf(f)*5.,-10.-noise(x)*32.)
				var spray:=at+ray*pulse(.55,.9,u)*noise(x+13)
				dot(c,spray,1.+noise(x),FOAM,a)
				if x%4==0:blade(c,at,spray-at,1.5,FOAM,a)
		wave(c,crest,1.55 if j else 3.5,FOAM,a*(.99-.23*j))
	for i in 13:
		var t:=clampf((u-.47-.15*noise(i))/.34,0.,1.)
		var dir:=1. if i%2 else -1.
		var here:=surface+Vector2(dir*(22.+t*133.),-sin(t*PI)*(55.+noise(i+13)*52.))
		var alpha:=sin(t*PI)*a
		stamp(c,FISH,here,.56+.48*noise(i),dir*(t-.5)*2.,alpha,dir<0.)
	var launch:=smoothstep(.56,.87,u)
	var boat:=surface+Vector2(61.*launch,-11.-sin(launch*PI)*33.-31.*ebb)
	halo(c,boat,19.,GOLD,a*launch*.8)
	stamp(c,BOAT,boat,1.36,-sin(launch*TAU)*.45,a*launch)
	for i in 12:
		var t:=smoothstep(.68+noise(i)*.13,.98,u)
		var lamp:=surface+Vector2((noise(i+5)-.5)*235.,-t*(50.+107.*noise(i+2)))
		halo(c,lamp,10.,GOLD,a*t)
		stamp(c,LAMP,lamp,.65,.15*sin(5*t+i),a*t)
