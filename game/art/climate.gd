extends RefCounted
## Hand-painted distant plates, separate parallax terrain, wind, atmospheric
## effects and a local environmental shelter keyed to the active campaign.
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
	if state and not state.settings.get("motion", true):
		t = 0.0
	var sheet: Texture2D = _sheets[id / 4]
	var origin := Vector2(2+836*(id%2),2+470*((id%4)/2))
	var ground: int = FLOOR[id]
	var base := Color.WHITE.lerp(NIGHT[id], clampf(dusk,0,1)*0.82)
	var shift := clampf(roundf(pan*0.024),-13,13)
	c.draw_texture_rect_region(sheet, Rect2(0,0,480,206),
		Rect2(origin+Vector2(14+shift,0),Vector2(804,ground)), base)
	_sky(c,t,id,pan,dusk,seed_id)
	if with_ground:
		_ground(c,sheet,origin,ground,pan,base,id)
	_coast(c,t,id,pan,seed_id,base)
	_motes(c,t,id,pan,seed_id)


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


static func _sky(c:CanvasItem,t:float,id:int,pan:float,dusk:float,seed_id:int) -> void:
	# The evening wash darkens the sky more than the horizon. A warm
	# operating restaurant remains the brightest point of the composition.
	if dusk>0.0:
		for j in range(14):
			var k:float=1.0-j/14.0
			c.draw_rect(Rect2(0,j*15,480,15),Color(.058,.048,.20,.34*k*k*dusk))
	if id in [0,3,5,7]:
		for i in range(63):
			var n:=i*137+posmod(seed_id,491)
			var x:=fposmod(n-pan*.021,480)
			var y:=posmod(n*47+i*3,109)
			var a:=.5+.46*sin(i*29.2+t*(1.1+i%5*.17))
			if id==0 or id==7:a*=.2+.8*dusk
			var p:=Vector2(x,y)
			c.draw_rect(Rect2(p,Vector2.ONE*.62),Color(1,.96,.86,a))
			if a>.86 and i%3==0:
				c.draw_rect(Rect2(p-Vector2(1,0),Vector2(2.6,.55)),Color(.77,1,1,a-.42))
				c.draw_rect(Rect2(p-Vector2(0,1),Vector2(.55,2.6)),Color(.77,1,1,a-.42))
	match id:
		0:
			_sheet(c,0,49,633,58,pan*.081+t*4.8,Color("ffd9de57"))
			_sheet(c,0,94,552,53,pan*.126+t*7.1+200,Color("ffe8c447"))
			_gliders(c,t,pan,Color("553056cd"))
			_streak(c,t,false)
		1:
			_sheet(c,0,30,644,93,pan*.08-t*17,Color("ffbf585c"))
			_sheet(c,1,72,570,111,pan*.2+t*34,Color("b2361a63"))
			_sheet(c,0,120,613,101,pan*.24+t*19,Color("ffd4958c"))
		2:
			_sheet(c,0,81,530,94,pan*.223+t*5,Color("a1fff042"))
			_sheet(c,1,67,593,118,pan*.13+t*14,Color("53e0df56"))
			_gliders(c,t*.67,pan,Color("0c424bae"))
			for shaft in range(5):
				var x:=220+shaft*11+roundi(8*sin(t*.26))
				c.draw_line(Vector2(x,31),Vector2(x-73,154),Color(1,.94,.6,.036),6+shaft%3*3)
		3:
			_sheet(c,2,1,543,89,pan*.05+t*5.8,Color("d7c2ff77"))
			_sheet(c,2,-15,677,114,pan*.092-t*9.1+230,Color("95ecffc3"))
			_sheet(c,0,108,501,62,pan*.26-t*6,Color("a9e4ff5a"))
			_streak(c,t*.63,false)
		4:
			_sheet(c,0,73,577,103,pan*.16+t*7.4,Color("8efff32e"))
			for j in range(3):
				_sheet(c,3,141+j*16,540+j*46,48-j*4,pan*.36-t*(18+j*14)+j*43,Color(.71,1,1,.58+j*.16))
			# A small shoal crosses through the distant wall of surf.
			for j in range(7):
				var x:=fposmod(102+j*37+t*14,554)-33
				var y:=145+4*sin(t+j*1.1)+j%3*5
				var p:=Vector2(x,y)
				var ink:=Color("06325377")
				c.draw_rect(Rect2(p,Vector2(5,1.3)),ink)
				c.draw_line(p,p+Vector2(-2,-1.3),ink,.79)
				c.draw_line(p,p+Vector2(-2,1.4),ink,.79)
		5:
			_sheet(c,0,57,639,90,pan*.22+t*14,Color("9662ec56"))
			_sheet(c,1,35,541,95,pan*.10-t*22,Color("6495ff88"))
			var pulse:=maxf(0,1-absf(fposmod(t,7.4)-1.5)/.28)
			if pulse>0:
				_halo(c,Vector2(238,42),184,Color(.79,.7,1,.28*pulse))
				c.draw_rect(Rect2(0,0,480,206),Color(.57,.58,1,.042*pulse))
		6:
			_sheet(c,0,86,738,109,pan*.11+t*8,Color("b9fa2261"))
			_sheet(c,1,124,564,79,pan*.19-t*7.6,Color("dffe4e94"))
			_sheet(c,0,148,589,83,pan*.37+t*17.9,Color("8ddc3cc6"))
			for j in range(4):
				var x:=fposmod(j*188+t*4.0,540)-30
				var y:=83+j%3*9+8*cos(t+j*.9)
				_halo(c,Vector2(x,y),11,Color("cd6aff73"))
				c.draw_rect(Rect2(x-1,y,3,1),Color("e7a5ffbc"))
		7:
			_sheet(c,0,63,641,116,pan*.14-t*6.1,Color("601a3182"))
			_sheet(c,1,42,493,106,pan*.22+t*15.3,Color("ff671f67"))
			_halo(c,Vector2(63,136),61,Color(1,.24,.03,.36+.11*sin(t*2.8)))
			_streak(c,t,true)


static func _gliders(c:CanvasItem,t:float,pan:float,color:Color) -> void:
	for j in range(7):
		var x:=fposmod(180+t*12.7+sin(j*4.1)*8-absf(j-3.0)*13-pan*.14,548)-21
		var y:=84.0+j*3.2+7.5*sin(t*.31+j*.49)
		var flap:=roundf(1.35*sin(5*t+j*.81))
		var p:=Vector2(x,y).round()
		c.draw_line(p,p+Vector2(-2.1,flap),color,.61)
		c.draw_line(p,p+Vector2(2.5,flap),color,.61)
		c.draw_rect(Rect2(p,Vector2(1.3,1)),color)


static func _streak(c:CanvasItem,t:float,hot:bool) -> void:
	for k in range(4 if hot else 2):
		var age:=fposmod(t+2.74*k,6.2 if hot else 10.4)
		if age>1.56:continue
		var at:=Vector2(168+posmod(117*k,261)-age*129,3+age*(88 if hot else 54))
		var tint:=Color("ff9766" if hot else "ffeacd")
		for j in range(9):
			var v:=Vector2(4,-2.7 if hot else -1.7)
			c.draw_line(at+v*j,at+v*(j+1),Color(tint,(1-j*.11)*minf(1,(1.6-age)*2)),1.1 if hot else .7)
		_halo(c,at,9 if hot else 5,Color(tint,.75))
		c.draw_rect(Rect2(at,Vector2(2,1)),Color("fffcd7"))


static func _coast(c:CanvasItem,t:float,id:int,pan:float,seed_id:int,tint:Color) -> void:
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
		_sheet(c,0,180,518,36,pan*.72+t*(26 if id==1 else 9),cloud)
	if id==4:
		_sheet(c,3,190,496,29,pan*.48-t*37,Color("9dfcffcc"))


static func _motes(c:CanvasItem,t:float,id:int,pan:float,seed_id:int) -> void:
	var limit:int=[34,191,176,192,112,185,88,107][id]
	for i in range(limit):
		var f:=float(posmod(37*i+seed_id,157))/157.0
		var speed:=.54+f*1.14
		var color_offset:=fmod(i*8.24,TAU)
		var x:=i*257.33+posmod(seed_id*3,551)-pan*(.17+.53*f)
		var y:=i*83.87+posmod(seed_id,133)
		var a:=.4+.33*sin(t*.96+color_offset*1.53)
		match id:
			0:
				x=fposmod(x+t*5*speed+4*sin(t+color_offset),480)
				y=106+fposmod(y-t*4*speed,99)
				c.draw_rect(Rect2(x,y,.8+f,.75),Color(1,.91,.57,a+.17))
			1:
				x=fposmod(x-t*72*speed,505)-16
				y=98+fposmod(y+t*3*speed+7*sin(color_offset+t*1.3),104)
				c.draw_line(Vector2(x,y),Vector2(x+2+4*f,y-.5),Color(1,.86,.48,.2+.33*f),.42+.48*f)
				if i%14==0:
					c.draw_line(Vector2(x,y),Vector2(x+21,y-1),Color(1,.88,.56,.11),.65)
			2,5:
				var length:=5+speed*5
				y=fposmod(y+t*129*speed,218)-12
				x=fposmod(x-t*36.6*speed,490)
				var tint:=Color(.73,.93,1,.18+.4*f) if id==2 else Color(.68,.77,1,.21+.31*f)
				c.draw_line(Vector2(x,y),Vector2(x-length*.28,y+length),tint,.43+.16*f)
				if y>195 and f>.54:
					c.draw_rect(Rect2(x-3,204,2.5,.71),Color(.8,1,1,a))
					c.draw_rect(Rect2(x-1,202,1,.66),Color(.8,1,1,a))
			3:
				x=fposmod(x+35*speed*t+8*sin(t+color_offset),480)
				y=fposmod(y+23*speed*t,206)
				c.draw_rect(Rect2(x,y,.47+f*1.22,.45+f*.98),Color(.95,1,1,.32+.6*f))
				if i%7==0:
					c.draw_line(Vector2(x-3,y-2),Vector2(x,y),Color(.91,.99,1,.41),.65)
			4:
				x=fposmod(x+6*speed*t+4*sin(t*1.79+color_offset),480)
				y=205-fposmod(y+13*speed*t,83)
				if i%3:
					c.draw_rect(Rect2(x,y,1.1,.74),Color(.85,1,1,a+.16))
				else:
					c.draw_arc(Vector2(x,y),.5+1.4*f,0,TAU,9,Color(.65,.99,1,.69),.48)
					c.draw_rect(Rect2(x-.5,y-1,1,.6),Color(.83,1,1,.95))
			6,7:
				var spores:=id==6
				x=fposmod(x-t*speed*9+sin(t*1.3+color_offset)*6,480)
				y=203-fposmod(y+t*speed*(8 if spores else 16),159)
				var tint:=Color("e6fb77" if spores else "ff9038")
				if i%4==0:_halo(c,Vector2(x,y),4.8,Color(tint,a*.69))
				if i%5==1 and not spores:tint=Color("b9a5c1")
				c.draw_rect(Rect2(x,y,.55+f*.54,.62+f*1.1),Color(tint,a+.21))
