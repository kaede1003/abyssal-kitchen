extends RefCounted
## Hand-painted distant plates, separate parallax terrain, wind, atmospheric
## effects and a local environmental shelter keyed to the active campaign.
const Clock=preload("res://game/core/planet_sky.gd")
const Visitors=preload("res://game/art/sky_visitors.gd")
const CRISP=preload("res://game/art/pixel_crisp.gdshader")
const Guard = preload("res://game/art/climate_guard.gd")
const ART := "res://game/art/climate/"
const SHEETS := ["skies-west", "skies-east", "coasts", "currents"]
const FLOOR := [387, 388, 389, 389, 384, 387, 354, 367]
const NIGHT := [Color("8071a5"), Color("b37179"), Color("6385aa"), Color("9485cc"),
	Color("668ab8"), Color("b898ef"), Color("8e8dbc"), Color("c98291")]
const RIM := [Color("ffe3a6"), Color("ffd086"), Color("b9ffcf"), Color("adf6ff"),
	Color("98ffff"), Color("d8bcff"), Color("fad2fd"), Color("ff9158")]
static var _sheets: Array[Texture2D] = []


static func game(c: CanvasItem):
	return c.get_node_or_null("/root/Game") if c.is_inside_tree() else null


static func kind(c: CanvasItem) -> int:
	var state = game(c)
	# The title and standalone art viewers pass their own biome explicitly.
	# A dormant menu campaign must not replace their three preview skies.
	if state == null or state.s.is_empty() or (not state.playing and not state.test_mode):
		return -1
	return clampi(int(state.s.get("climate", 0)), 0, 7)


static func _load() -> void:
	if not _sheets.is_empty():
		return
	for file in SHEETS:
		var source: String = ART + file + ".png"
		if ResourceLoader.exists(source):
			_sheets.append(load(source))
		else:
			# A freshly copied development build may be waiting on first import.
			_sheets.append(ImageTexture.create_from_image(Image.load_from_file(source)))


static func shield(c: CanvasItem, p: Vector2, t: float, unit: float, deployment: float) -> void:
	var id := kind(c)
	if id <= 0 or unit <= 0 or deployment < 0.65:
		return
	_load()
	var campaign = game(c)
	var online := bool(campaign.s.get("protected_sky", true))
	if not campaign.settings.get("motion", true):
		t = 0.0
	Guard.new().paint(c, p, t, unit, deployment, id, online, _sheets[3])


static func landscape(c: CanvasItem, t: float, id: int, pan: float, dusk: float,
		seed_id: int, with_ground: bool) -> void:
	_load()
	var state = game(c)
	var moving:bool=not state or state.settings.get("motion",true)
	var live:bool=state and (state.playing or state.test_mode) and state.s.get("phase","") in Clock.SURFACES and state.s.get("climate",0)==id
	var sheet: Texture2D = _sheets[id / 4]
	var origin := Vector2(2+836*(id%2),2+470*((id%4)/2))
	var ground: int = FLOOR[id]
	var weather:Dictionary={}
	var wind:=0.
	var drift:=0.
	var force:=.7
	var flare:=0.
	var brush:=c.material as ShaderMaterial
	var graded:=brush!=null and brush.shader==CRISP
	if live:
		weather=Clock.sample(state.s)
		# A single clock drives the parallax sky in every camera. A cut,
		# shaft change or dinner arrival cannot reset passing weather.
		t=weather.clock
		dusk=weather.night
		force=weather.force
		wind=weather.wind
		var seed_value:int=state.s.seed_id
		var front:float=Clock.FRONT[id]
		var start:=posmod(hash(Vector2i(seed_value,9551)),701)*.1+seed_value%17
		# Integrate the wind's base sine; multiplying the current direction
		# by time would make clouds jump faster with every passing day.
		drift=-cos((t/front+start)*.77)*front*9./.77
		if moving and id==5:
			var age:=fposmod(t,6.47)
			var bolt:=maxf(0.,1.-absf(age-.54)/.19)
			var echo:=maxf(0.,1.-absf(age-.89)/.16)
			flare=(bolt+.65*echo)*smoothstep(.3,.86,force)
		if graded:
			brush.set_shader_parameter("sky_rect",Vector4(origin.x,origin.y,ground,id+1))
			brush.set_shader_parameter("sky_sun",Vector4(weather.phase,dusk,weather.dawn,weather.sunset))
			brush.set_shader_parameter("sky_air",Vector4(t if moving else 0.,force,drift if moving else 0.,flare))
	elif graded:
		brush.set_shader_parameter("sky_rect",Vector4.ZERO)
	if not moving:
		t=0.
		drift=0.
		wind=0.
	var base := Color.WHITE.lerp(NIGHT[id], clampf(dusk,0,1)*0.82)
	if live:
		base=base.lerp(Color("6980af"),.46*dusk)
		base=base.lerp(Color("ffb893"),.32*maxf(weather.dawn,weather.sunset))
		base=base.lerp(Color("7386b3"),.30*force)
	var shift := clampf(roundf(pan*0.024),-13,13)
	c.draw_texture_rect_region(sheet, Rect2(0,0,480,206),
		Rect2(origin+Vector2(14+shift,0),Vector2(804,ground)), Color.WHITE if live and graded else base)
	if live:
		_orbit(c,id,weather,pan)
	_sky(c,t,id,pan,dusk,seed_id,force,drift,flare)
	if live and moving:Visitors.draw(c,t,id,pan,seed_id,weather)
	if with_ground:
		_ground(c,sheet,origin,ground,pan,base,id)
	_coast(c,t,id,pan,seed_id,base,force,drift)
	_motes(c,t,id,pan,seed_id,force,drift,wind)


static func _orbit(c:CanvasItem,id:int,sky:Dictionary,pan:float)->void:
	var phase:float=sky.phase
	var altitude:float=-cos(TAU*phase)
	var day:=altitude>0.
	var sun:=maxf(sky.dawn,sky.sunset)
	var clear:=1.-.82*smoothstep(.33,.96,sky.force)
	if sun>.01:
		# Warm horizon afterglow; the cold fog of dawn breaks into amber.
		var tint:=Color("ffae77") if sky.sunset>sky.dawn else Color("ffb0b8")
		var x:=458. if sky.sunset>sky.dawn else 22.
		_halo(c,Vector2(x,99),165,Color(tint,.42*sun*clear))
		_sheet(c,0,80,642,46,pan*.06+phase*642.,Color(tint,.29*sun*clear))
	# Some plates already depict a sun, moon, eclipse or dense canopy.
	# Only paint a travelling disc through the unobscured window.
	if id==0 or (day and id==3) or (not day and id==1):
		var x:=240.-205.*sin(TAU*phase)*signf(altitude)-clampf(pan*.009,-13.,13.)
		var p:=Vector2(x,108.-77.*absf(altitude))
		var strength:=clear*smoothstep(.01,.32,absf(altitude))
		if id==0:strength*=1.-smoothstep(297.,358.,x)
		if id==3:strength*=smoothstep(.52,.78,altitude)
		if strength>.01:
			var glow:=Color("ffd48b") if day else Color("99d9ff")
			var tone:=Color("fff3cb") if day else Color("d4eaff")
			_halo(c,p,57,Color(glow,.38*strength))
			_halo(c,p,23,Color(glow,.55*strength))
			for j in range(-7,8):
				var w:=roundi(sqrt(53-j*j))
				var width:=2*w+1 if day else maxi(1,w+1-roundi(sqrt(maxf(0.,44.-pow(j+2.,2.))))+3)
				c.draw_rect(Rect2(p.x-w,p.y+j,width,1),Color(tone,strength))
			if day:
				c.draw_rect(Rect2(p.x-17,p.y+3,35,.65),Color(tone,strength*.5))
				c.draw_rect(Rect2(p.x-9,p.y+9,27,.76),Color(tone,strength*.32))


static func _ground(c: CanvasItem, sheet: Texture2D, origin: Vector2, edge: int, pan: float,
		tint: Color, id: int) -> void:
	var phase := posmod(roundi(pan),480)
	var source := origin + Vector2(0,edge)
	for x in [-phase,480-phase]:
		if x >= 480:
			continue
		# Dinner raises the horizon by sixteen pixels; continue the basalt
		# down to the bottom of both views without a repeated seam.
		c.draw_texture_rect_region(sheet,Rect2(x,206,480,83),Rect2(source,Vector2(832,467-edge)),tint)
	c.draw_rect(Rect2(0,206,480,0.5),Color(RIM[id],0.58))
	c.draw_rect(Rect2(0,207,480,0.5),Color("14102766"))
	for j in range(12):
		c.draw_rect(Rect2(0,207+j*7,480,7),Color(0.05,0.055,0.12,j*.055))


static func _halo(c:CanvasItem, at:Vector2, radius:float, tint:Color) -> void:
	var half:=Vector2.ONE*radius
	c.draw_texture_rect_region(_sheets[3],Rect2(at-half,half*2),Rect2(4,380,128,128),tint)


static func _sheet(c:CanvasItem, band:int, y:float, width:float, h:float, phase:float, color:Color) -> void:
	# Continuous bands move independently of the sky and the near shelf.
	var row:int=[0,96,192,296][band]
	var height:int=[92,92,96,84][band]
	var start:float=fposmod(phase,width)
	for x in [-start,width-start]:
		if x>=480:
			continue
		var left:=maxf(0,-x)
		var w:=minf(x+width,480)-maxf(0,x)
		if w<=0:continue
		c.draw_texture_rect_region(_sheets[3],Rect2(maxf(x,0),y,w,h),Rect2(768*left/width,row,768*w/width,height),color)


static func _sky(c:CanvasItem,t:float,id:int,pan:float,dusk:float,seed_id:int,
		force:float,drift:float,flare:float) -> void:
	var storm:=smoothstep(.28,.93,force)
	var clear:=1.-storm*.84
	if dusk>0.0 and id in [0,1,3,5,7]:
		var count:=92 if id==0 else 57
		for i in count:
			var n:=i*137+posmod(seed_id,491)
			var x:=fposmod(n-pan*.021+t*.13,480)
			var y:=posmod(n*47+i*3,92)
			if id==5 and y>55:continue
			if id==7 and (x<173 or x>352):continue
			var a:float=(.57+.4*sin(i*29.2+t*(1.1+i%5*.17)))*dusk*clear
			var p:=Vector2(x,y)
			c.draw_rect(Rect2(p,Vector2.ONE*.68),Color(1,.96,.86,a))
			if a>.54 and i%3==0:
				c.draw_rect(Rect2(p-Vector2(1,0),Vector2(2.6,.55)),Color(.77,1,1,a-.54))
				c.draw_rect(Rect2(p-Vector2(0,1),Vector2(.55,2.6)),Color(.77,1,1,a-.54))
	var blue:=Color("fff0d4").lerp(Color("78a8ec"),dusk)
	var gust:=.32+.68*storm
	var cloud:=pan*.081-drift*.54
	var bank:=pan*.163-drift*1.06
	match id:
		0:
			_sheet(c,0,49,633,58,cloud,Color(blue,.31))
			_sheet(c,0,94,552,53,bank+201,Color(blue,.25))
			_gliders(c,t,pan,Color("463154",.8*clear))
			_streak(c,t,false,clear)
		1:
			_sheet(c,0,30,644,93,cloud,Color("ffbf58",.31*gust))
			_sheet(c,1,72,570,111,bank,Color("b2361a",.4*gust))
			_sheet(c,0,120,613,101,bank*.79,Color("ffd495",.55*gust))
		2:
			_sheet(c,0,81,530,94,cloud,Color("a1fff0",.23*gust))
			_sheet(c,1,67,593,118,bank,Color("53e0df",.36*gust))
			_gliders(c,t*.67,pan,Color("0c424b",.68*clear))
			for shaft in range(5):
				var x:=220+shaft*11+8*sin(t*.26)
				c.draw_line(Vector2(x,31),Vector2(x-73,154),Color(1,.94,.6,.064*clear*(1.-dusk)),6+shaft%3*3)
			_halo(c,Vector2(237,39),79,Color(blue,.49*clear*(1.-dusk)))
		3:
			var arc:=clear*(.18+.82*dusk)
			_sheet(c,2,1,543,89,pan*.05+t*5.8,Color("d7c2ff",.55*arc))
			_sheet(c,2,-15,677,114,pan*.092-t*9.1+230,Color("95ecff",.77*arc))
			_sheet(c,0,108,501,62,bank,Color("a9e4ff",.55*gust))
		4:
			_sheet(c,0,73,577,103,cloud,Color("8efff3",.21*gust))
			for j in range(3):
				var lift:=sin(t*(1.+j*.28)+j*1.23)*gust
				var y:=152.+j*13.-11.*gust+lift*3.
				_sheet(c,3,y,540+j*46,39.+gust*12.-j*4.,pan*.36-t*(18+j*14),Color(.71,1,1,(.58+j*.16)*gust))
		5:
			_sheet(c,0,57,639,90,cloud,Color("9662ec",.39*gust))
			_sheet(c,1,35,541,95,bank,Color("6495ff",.55*gust))
			if flare>0:
				_halo(c,Vector2(238,42),184,Color(.79,.7,1,.39*flare))
				c.draw_rect(Rect2(0,0,480,206),Color(.57,.58,1,.095*flare))
		6:
			_sheet(c,0,86,738,109,cloud,Color("b9fa22",.48*gust))
			_sheet(c,1,124,564,79,bank,Color("dffe4e",.71*gust))
			_sheet(c,0,148,589,83,pan*.37-drift*1.67,Color("8ddc3c",.74*gust))
			for j in range(4):
				var x:=fposmod(j*188+t*4.0,540)-30
				var y:=83+j%3*9+8*cos(t+j*.9)
				_halo(c,Vector2(x,y),11,Color("cd6aff",.52))
				c.draw_rect(Rect2(x-1,y,3,1),Color("e7a5ff",.74))
		7:
			_sheet(c,0,63,641,116,cloud,Color("601a31",.54*gust))
			_sheet(c,1,42,493,106,bank,Color("ff671f",.46*gust))
			_halo(c,Vector2(123,99),63,Color(1,.24,.03,.36+.11*sin(t*2.8)))
			_streak(c,t,true,smoothstep(.28,.80,force))
	# Shared moving cloud-shadow layer; distinct high and near banks.
	if storm>.001:
		var haze:Color=[Color("435281"),Color("8a3524"),Color("14416f"),Color("d6edff"),
			Color("1d5873"),Color("401963"),Color("564173"),Color("511934")][id]
		_sheet(c,1,-20,679,108,cloud-86,Color(haze,.68*storm))
		_sheet(c,0,33,517,77,bank+133,Color(haze,.49*storm))
		if id==3:_sheet(c,0,68,540,180,bank*.6,Color("dfecff",storm*.66))
		elif id==1:_sheet(c,0,62,533,188,bank*.77,Color("f9964f",storm*.55))


static func _gliders(c:CanvasItem,t:float,pan:float,color:Color) -> void:
	for j in range(7):
		var x:=fposmod(180+t*12.7+sin(j*4.1)*8-absf(j-3.0)*13-pan*.14,548)-21
		var y:=84.0+j*3.2+7.5*sin(t*.31+j*.49)
		var flap:=roundf(1.35*sin(5*t+j*.81))
		var p:=Vector2(x,y).round()
		c.draw_line(p,p+Vector2(-2.1,flap),color,.61)
		c.draw_line(p,p+Vector2(2.5,flap),color,.61)
		c.draw_rect(Rect2(p,Vector2(1.3,1)),color)


static func _streak(c:CanvasItem,t:float,hot:bool,strength:float)->void:
	if t<=0. or strength<.01:return
	# Independent launch times give short bursts with occasional long gaps.
	for k in range(4 if hot else 3):
		var age:=fposmod(t+2.57*k,6.2 if hot else 9.11)
		if age>1.6:continue
		var start:=189+posmod(173*k,218)
		var at:=Vector2(start-age*129,2+age*(88 if hot else 54))
		var opacity:=strength*smoothstep(.0,.12,age)*(1.-smoothstep(.65,1.48,age))
		var tint:=Color("ff9766" if hot else "ffaf99")
		var v:=Vector2(6,-4.1 if hot else -2.5)
		for j in 11:
			c.draw_line(at+v*j,at+v*(j+1),Color(tint,(1.-j*.09)*opacity),1.1 if hot else .9)
		_halo(c,at,9 if hot else 7,Color(tint,.83*opacity))
		c.draw_rect(Rect2(at,Vector2(2,1)),Color("fffcd7",opacity))


static func _coast(c:CanvasItem,t:float,id:int,pan:float,seed_id:int,tint:Color,force:float,drift:float) -> void:
	# Every parking site is 200 art pixels apart. Leave the central launch
	# apron clear so no visible roots grow through engines or landing feet.
	var a:=floori(pan/200.0)
	for j in range(-2,4):
		var k:=j+a
		var phase:=posmod(seed_id+k*173,31)
		var x:=240.0+200*k-pan+phase*.44-6.5
		if x>536 or x< -56:continue
		var depth:=smoothstep(104,184,absf(x-240.0))
		if depth<=0.01:continue
		var variant:=posmod(seed_id+k+phase,4)
		var native:=.52 if id in [2,5,6] else .47
		var h:=roundf(96*native)
		var w:=roundf(168*native)
		c.draw_texture_rect_region(_sheets[2],Rect2(roundf(x-w*.5),208-h,w,h),Rect2(168*variant,96*id,168,96),Color(tint,depth))
		if id==5 or id==7:
			_halo(c,Vector2(x,192),29,Color(RIM[id],.24+.11*sin(t*3+j)))
	# Contact shadows and thin wind-driven currents reach the landing plane.
	if id in [1,2,3,6,7]:
		var cloud: Color = [Color.WHITE,Color("ffd77da4"),Color("9aeacf61"),Color("c8e4ff7e"),Color.WHITE,Color.WHITE,Color("d7fc5cbe"),Color("fa804952")][id]
		_sheet(c,0,180,518,36,pan*.72-drift*(2.6 if id==1 else 1.1), Color(cloud,cloud.a*force))
	if id==4:
		_sheet(c,3,190,496,29,pan*.48-t*37,Color("9dfcff",.21+.66*force))


static func _motes(c:CanvasItem,t:float,id:int,pan:float,seed_id:int,
		force:float,drift:float,wind:float) -> void:
	var gust:=smoothstep(.22,.94,force)
	var limit:int=[34,190,0,194,92,0,111,137][id]
	for i in range(limit):
		var f:=float(posmod(37*i+seed_id,157))/157.0
		var speed:=.54+f*1.14
		var color_offset:=fmod(i*8.24,TAU)
		var x:=i*257.33+posmod(seed_id*3,551)-pan*(.17+.53*f)
		var y:=i*83.87+posmod(seed_id,133)
		var a:=.4+.33*sin(t*.96+color_offset*1.53)
		var opacity:=smoothstep(f*.75,.25+f*.75,gust)
		if id!=0 and opacity<.01:continue
		match id:
			0:
				x=fposmod(x+drift*.74*speed+4*sin(t+color_offset),480)
				y=106+fposmod(y-t*4*speed,99)
				c.draw_rect(Rect2(x,y,.8+f,.75),Color(1,.91,.57,(a+.17)*(1.-gust)))
			1:
				x=fposmod(x+drift*8.5*speed,510)-14
				y=82+fposmod(y+t*3*speed+7*sin(color_offset+t*1.3),119)
				c.draw_line(Vector2(x,y),Vector2(x+(2+6*f)*wind,y-.5),Color(1,.86,.48,(.2+.33*f)*opacity),.42+.48*f)
				if i%14==0:
					c.draw_line(Vector2(x,y),Vector2(x+21*wind,y-1),Color(1,.88,.56,.19*opacity),.65)
			3:
				x=fposmod(x+drift*2.9*speed+8*sin(t+color_offset),480)
				y=fposmod(y+23*speed*t,206)
				c.draw_rect(Rect2(x,y,.47+f*1.22,.45+f*.98),Color(.95,1,1,(.32+.6*f)*opacity))
				if i%7==0:
					c.draw_line(Vector2(x-4*wind,y-2),Vector2(x,y),Color(.91,.99,1,.41*opacity),.65)
			4:
				x=fposmod(x+6*speed*t+4*sin(t*1.79+color_offset),480)
				y=205-fposmod(y+13*speed*t,83)
				if i%3:
					c.draw_rect(Rect2(x,y,1.1,.74),Color(.85,1,1,(a+.16)*opacity))
				else:
					c.draw_arc(Vector2(x,y),.5+1.4*f,0,TAU,9,Color(.65,.99,1,.69*opacity),.48)
			6,7:
				var spores:=id==6
				x=fposmod(x+drift*speed+sin(t*1.3+color_offset)*6,480)
				y=203-fposmod(y+t*speed*(8 if spores else 16),159)
				var tint:=Color("e6fb77" if spores else "ff9038")
				if i%4==0:_halo(c,Vector2(x,y),4.8,Color(tint,a*.69*opacity))
				if i%5==1 and not spores:tint=Color("b9a5c1")
				c.draw_rect(Rect2(x,y,.55+f*.54,.62+f*1.1),Color(tint,(a+.21)*opacity))
	# On the plateau a rain front replaces the golden pollen. A monsoon
	# planet begins to drizzle earlier; a plasma front has less rainfall.
	if id in [0,2,5]:
		var amount:=smoothstep(.6 if id==0 else .21,.98,force)
		var tint:Color=[Color("c6dafa"),Color.WHITE,Color("a7edff"),Color.WHITE,Color.WHITE,Color("a7b8ff")][id]
		for i in ceili(amount*[126,0,197,0,0,134][id]):
			var speed:=.72+float(posmod(13*i+seed_id,137))*.006
			# Gravity-dominant fall; wind only tilts the drop (<=10 deg) and the
			# streak always points along its own motion, never sideways.
			var slant:=clampf(wind*.16,-.17,.17)
			var travel:=i*83.87+t*205*speed
			var y:=fposmod(travel,221)-13
			var x:=fposmod(i*257.33+travel*slant-pan*.5,492)-6.
			var length:=speed*(5.+3.*amount)
			c.draw_line(Vector2(x,y), Vector2(x+length*slant,y+length),
				Color(tint,(.15+.22*speed)*sqrt(amount)),.37+.14*speed)
			if y>194 and speed>1.05:
				c.draw_rect(Rect2(x-3,204,2.5,.71),Color(.8,1,1,.70*amount))
				c.draw_rect(Rect2(x-1,202,1,.66),Color(.8,1,1,.62*amount))
