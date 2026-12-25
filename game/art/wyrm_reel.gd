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
const GLIDE:="B014_glide"
const STRIDE:=56.
const COOL_END:=.265


## A full reach travels 28 px backwards relative to a collar over the
## planted half-cycle. At cruising speed its paw stays on the same rock.
## Above sprint speed the chain slides like a drill instead of aliasing.
## These values are in the enemy save, never derived from render time.
static func advance(m:Dictionary,dt:float)->void:
	if not m.has("drive"):
		m.drive={"phase":0.,"x":m.p.x,"y":m.p.y,"impact":1.,"cut":0.}
	if dt<=0.:return
	var g:Dictionary=m.drive
	var distance:float=m.p.distance_to(Vector2(g.x,g.y))
	g.phase=fposmod(g.phase+clampf(distance/STRIDE,dt*.28,dt*2.68),1.)
	g.x=m.p.x
	g.y=m.p.y
	g.impact=minf(1.,g.impact+dt)
	var cut:float=m.get("bore_impact",0.)
	# Only the excavation solver can trigger contact recoil. A continuous
	# run through rubble can load the next stroke after the last releases.
	if cut>g.cut+.001 and g.impact>=.185:g.impact=0.
	g.cut=cut
	if m.has("crush") and m.crush.broken>0:g.impact=m.crush.clock-m.crush.hit


static func clock(m:Dictionary)->float:
	if m.has("crush"):
		var age:float=m.crush.clock-m.crush.hit
		return age if age>=0. else age*.61/maxf(.01,m.crush.hit)
	if m.state=="charge":return -float(m.timer)/maxf(.01,m.duration)
	if m.state=="strike":
		# The tunnel rush and the fault pulse can last far longer than
		# a regular .26 s blow. They start on impact, never on windup.
		var span:=.26
		if m.pattern in ["bore","fault"]:span=m.duration
		elif m.pattern=="laser" and m.has("field_boss"):span=.30
		return maxf(0.,span-float(m.timer))
	return 1.


static func take(m:Dictionary)->Dictionary:
	var glide:=Reels.reel(GLIDE)
	var strike:=Reels.reel(KEY)
	var moving:=glide and Reels.warm(GLIDE)
	var striking:=strike and Reels.warm(KEY)
	var g:Dictionary=m.get("drive",{})
	var phase:float=g.get("phase",0.)
	var age:=clock(m)
	var recoil:float=g.get("impact",1.)
	if not m.has("crush") and age>=COOL_END:age=minf(age,recoil)
	var attack:=age<COOL_END
	if (attack and not striking) or (not attack and not moving):return {}
	var factor:=0.
	if attack:
		var intro:float=m.crush.clock if m.has("crush") else (m.duration-m.timer if age<0. else 1.)
		factor=smoothstep(0.,.087,intro)*(1.-smoothstep(.165,COOL_END,age)) if moving else 1.
	return {"stride":roundi(phase*glide.count)%glide.count if moving else -1,
		"stroke":Reels.nearest(strike.ticks,age*60.) if attack else -1,
		"mix":factor,"recoil":recoil,"phase":phase}


static func _tile(c:CanvasItem,stage:Transform2D,key:String,frame:int,slot:int,tint:Color)->void:
	var film:=Reels.reel(key)
	var record:=7*(PARTS*frame+slot)
	var f:=film.locations
	var from:=Rect2(f[record+1],f[record+2],f[record+3],f[record+4])
	var off:=Vector2(f[record+5],f[record+6])
	var page:=Reels.texture(key,f[record])
	if page==null:return
	c.draw_set_transform_matrix(stage)
	c.draw_texture_rect_region(page,Rect2(-off/film.unit,from.size/film.unit),from,tint)


static func _pose(c:CanvasItem,xf:Transform2D,shot:Dictionary,slot:int,tint:Color)->void:
	# Keep one fully opaque layer under the short socket-aligned dissolve.
	# No interpolation across gameplay positions, flips, or missing armour.
	var mix:=smoothstep(.019*slot,.54+.019*slot,shot.mix)
	if mix<1.:_tile(c,xf,GLIDE,shot.stride,slot,tint)
	if mix>0.:_tile(c,xf,KEY,shot.stroke,slot,Color(tint,mix))


static func body(w,c:CanvasItem,camera:Transform2D,shot:Dictionary,t:float)->void:
	var m:Dictionary=w._current
	for j in range(1,w.spine.size()):
		if not Motion._viable(w,j) or not Motion._viable(w,j-1):continue
		var a:Vector2=camera*w.spine[j].origin
		var b:Vector2=camera*w.spine[j-1].origin
		if a.distance_squared_to(b)<784.:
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
		# The shock reaches each successive collar after the skull. Pin
		# the marked rivets; tuck only the unmarked links under them.
		var since:float=shot.recoil-.006*cell
		if since>0. and since<.15:
			var impulse:=sin(PI*since/.15)
			xf=xf.rotated_local(.158*impulse)
			if cell%4!=1:xf.origin-=xf.x*2.32*impulse+xf.y*1.33*impulse
			ink=ink.lerp(Color(1.45,1.1,.75),.54*impulse)
		if cell%4==1:
			# The rim was painted around this local socket in both reels.
			xf.origin+=camera*w.vents[j/4]-xf*(Vector2(-7,-13)*Chain.PLATE)
		_pose(c,xf,shot,cell+1,ink)
		# If the rear group was severed, move the barb to the new end.
		if j==w.spine.size()-1 and cell<PARTS-2:Motion._tail(c,xf,t,ink,shot.phase)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func head(w,c:CanvasItem,camera:Transform2D,shot:Dictionary,ink:Color)->void:
	var at:Transform2D=camera*w.head
	_pose(c,at.scaled_local(Vector2.ONE/Chain.HEAD),shot,0,ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
