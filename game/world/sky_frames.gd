extends RefCounted
## Cel order matches tools/side_frames/sky/sky_draw.py. All phase selection
## uses combat time, including after a save, pause or replay seek.
const DIR:="res://game/art/side/sky/"
const OWL_CELL:=Vector2(200,184)
const RAY_CELL:=Vector2(168,168)
static var _owl_sheets:Dictionary={}
static var _forge_sheet:Texture2D


static func _take(a:int,count:int,fraction:float)->int:
	return a+clampi(floori(count*fraction),0,count-1)


static func forge_frame(m:Dictionary,motion:bool)->int:
	var k:=clampf(1.-float(m.timer)/float(m.duration),0.,1.)
	if m.fins==[0,0]:
		match m.phase:
			"blast":return _take(108,12,k) if motion else (119 if k>.90 else 114)
			"echo":return _take(120,12,k) if motion else (131 if k>.90 else 126)
			"heart":
				if not motion:return 140
				var age:=float(m.duration)-float(m.timer)
				if age<.42:return _take(132,7,age/.42)
				return 138+roundi(2.5+2.5*cos((age-.42)*7.+PI))
			"recover":return _take(120,5,k) if motion else 123
	# The lower fin is socket 0. Damage changes anatomy without mirroring
	# either socket, even when the animal reverses on the guide rail.
	var start:=36 if m.fins[0]==0 else (72 if m.fins[1]==0 else 0)
	if motion and m.get("hard_stop",false) and m.phase in ["recover","stagger"]:
		var elapsed:float=m.duration-m.timer
		var recoil:=minf(.57,m.duration)
		if elapsed<recoil:
			return 144+int(start/3.)+_take(0,12,elapsed/recoil)
	match m.phase:
		"wind":return start+(_take(0,16,k) if motion else (15 if k>.91 else 9))
		"cross":return start+(_take(26,10,k) if motion else 31)
		"recover":return start+(_take(16,10,k) if motion else 25)
		"stagger":
			if not motion:return start+25
			var age:=float(m.duration)-float(m.timer)
			if age<.57:return start+_take(16,10,age/.57)
			return start+25-roundi(1.5-1.5*cos((age-.57)*8.))
	return start


static func owl_frame(m:Dictionary,motion:bool)->int:
	var k:=clampf(float(m.clock)/float(m.duration),0.,1.)
	if motion and m.get("flyback",0.)>0. and m.clock<m.flyback:
		return _take(58 if m.crown>0 else 100,12,m.clock/m.flyback)
	match m.phase:
		"pounce":
			# The hunter leaves its perch at .51, just after the high beat.
			if not motion:return 18 if k<.51 else 28
			if k<.51:return _take(10,10,k/.51)
			return _take(20,10,(k-.51)/.49)
		"return":
			if not motion:return 35 if k<.34 else 44
			if k<.34:return _take(30,6,k/.34)
			return _take(36,10,(k-.34)/.66)
		"break","sac":
			if not motion:return 55
			if m.phase=="sac" and not m.get("rescued",false) and m.clock<.30:
				return _take(94,6,m.clock/.30)
			if m.clock<.64:return _take(46,12,m.clock/.64)
			return 57-roundi(2.-2.*cos((m.clock-.64)*6.))
		"quill":return _take(58,16,k) if motion else (73 if k>.90 else 68)
		"feed":return _take(74,20,k) if motion else (93 if k>.80 else 84)
		"lure","moth":
			if not motion:return 0
			if m.crown==0 and m.clock<.30:return _take(94,6,m.clock/.30)
			# The timeout volley uses the same talon snap as a pounce.
			if m.duration-m.clock<.49:return _take(13,14,1.-(m.duration-m.clock)/.49)
	return floori(m.age*14.)%10 if motion else 0


static func owl_face(m:Dictionary,frame:int)->int:
	# A nearly frontal pair of cels straddles the turn. Do not reverse
	# the entire flying pose on the first tick of the return.
	if m.get("flyback",0.)>0. and m.clock<m.flyback*.75:return -m.side
	if m.phase in ["pounce","lure","moth"] or (m.phase=="return" and frame<33):
		return m.side
	return -m.side


static func _draw(c:CanvasItem,tex:Texture2D,cell:Vector2,columns:int,frame:int,
		p:Vector2,face:float,tint:Color)->void:
	var uv:=Vector2(frame%columns,floori(float(frame)/columns))*cell
	c.draw_set_transform(p.round(),0.,Vector2(face,1.))
	c.draw_texture_rect_region(tex,Rect2(-cell*.25,cell*.5),Rect2(uv,cell),tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func forge_portrait(c:CanvasItem,m:Dictionary)->void:
	if _forge_sheet==null:_forge_sheet=load(DIR+"sky_forge.png")
	var fins:Array=m.get("fins",[1,1])
	var frame:=36 if fins[0]==0 else (72 if fins[1]==0 else 0)
	if fins==[0,0]:frame=139 if m.get("phase","")=="heart" else 122
	var uv:=Vector2(frame%12,floori(float(frame)/12))*RAY_CELL
	c.draw_texture_rect_region(_forge_sheet,Rect2(-RAY_CELL*.215,RAY_CELL*.43),Rect2(uv,RAY_CELL))


static func paint_forge(c:CanvasItem,m:Dictionary,p:Vector2,face:float,tint:Color)->void:
	if _forge_sheet==null:_forge_sheet=load(DIR+"sky_forge.png")
	var frame:=forge_frame(m,Game.settings.get("motion",true))
	_draw(c,_forge_sheet,RAY_CELL,12,frame,p,face,tint)


static func _plumage(variant:int,crest:bool)->Texture2D:
	# Load each plumage on first use. The old draw list can still hold its
	# texture RID when the crest breaks or a portrait changes in this frame.
	var path:=DIR+"sky_owl_%d_%s.png"%[variant,"crest" if crest else "bloom"]
	if not _owl_sheets.has(path):_owl_sheets[path]=load(path)
	return _owl_sheets[path]


static func owl_portrait(c:CanvasItem,at:Vector2,variant:int=0,crest:bool=true)->void:
	# Fixed, forward-looking key pose. The image is cropped within the
	# existing meter, keeping even long tail feathers inside its bezel.
	var sheet:=_plumage(variant,crest)
	var uv:=Vector2(2,0)*OWL_CELL+Vector2(13.,19.)
	var size:=Vector2(152.,133.)
	c.draw_texture_rect_region(sheet,Rect2((at-size*.207).round(),size*.414),Rect2(uv,size))


static func paint_owl(c:CanvasItem,m:Dictionary,p:Vector2,variant:int,tint:Color)->void:
	var frame:=owl_frame(m,Game.settings.get("motion",true))
	_draw(c,_plumage(variant,m.crown>0),OWL_CELL,10,frame,p,owl_face(m,frame),tint)
