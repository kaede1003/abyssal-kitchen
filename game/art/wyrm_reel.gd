extends RefCounted
## The drill's attack is a single exposure of the skull and all twenty-four
## vertebrae. The joints can turn corners and individual armoured groups can
## be destroyed, so store the cells of each exposure in socket order instead
## of stretching a long, flat filmstrip through the tunnel.
const Reels=preload("res://game/world/warden_reel.gd")
const Motion=preload("res://game/art/wyrm_motion.gd")
const Chain=preload("res://game/art/wyrm_chain.gd")
const KEY:="B014_breach"
const PARTS:=1+Chain.COUNT*Chain.BONES


static func index(m:Dictionary)->int:
	var clock:float
	if m.has("crush"):clock=m.crush.clock-m.crush.hit
	elif m.state=="charge":clock=-float(m.timer)/maxf(.01,m.duration)
	elif m.state=="strike":clock=.26-float(m.timer)
	else:return -1
	var film:=Reels.reel(KEY)
	if not film or not Reels.warm(KEY):return -1
	return Reels.nearest(film.ticks,clock*60.)


static func _tile(c:CanvasItem,stage:Transform2D,frame:int,slot:int,tint:Color)->void:
	var film:=Reels.reel(KEY)
	var record:=7*(PARTS*frame+slot)
	var f:=film.locations
	var from:=Rect2(f[record+1],f[record+2],f[record+3],f[record+4])
	var off:=Vector2(f[record+5],f[record+6])
	var page:=Reels.texture(KEY,f[record])
	if page==null:return
	c.draw_set_transform_matrix(stage)
	c.draw_texture_rect_region(page,Rect2(-off/film.unit,from.size/film.unit),from,tint)


static func body(w,c:CanvasItem,camera:Transform2D,frame:int,t:float)->void:
	var m:Dictionary=w._current
	for j in range(1,w.spine.size()):
		if not Motion._viable(w,j) or not Motion._viable(w,j-1):continue
		var a:Vector2=camera*w.spine[j].origin
		var b:Vector2=camera*w.spine[j-1].origin
		if a.distance_squared_to(b)<324.:
			c.draw_line(a,b,Motion.INK,18.)
			c.draw_line(a,b,Motion.METAL,14.)
	for j in range(w.spine.size()-1,-1,-1):
		if not Motion._viable(w,j):continue
		var group:int=w.owners[j]
		var xf:=Motion._bone(w,j,camera)
		var cell:=group*Chain.BONES+j%Chain.BONES
		var health:=float(m.plates[group])/maxf(1.,m.plate_hp)
		var ink:Color=w._ink*Color.WHITE.lerp(Color("ff774a"),.63*(1.-health))
		if m.flares[group]>0.:ink=Color(1.65,1.42,1.34)
		_tile(c,xf,frame,cell+1,ink)
		# If the rear group was severed, move the barb to the new end.
		if j==w.spine.size()-1 and cell<PARTS-2:Motion._tail(c,xf,t,ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func head(w,c:CanvasItem,camera:Transform2D,frame:int,ink:Color)->void:
	var at:Transform2D=camera*w.head
	_tile(c,at.scaled_local(Vector2.ONE/Chain.HEAD),frame,0,ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
