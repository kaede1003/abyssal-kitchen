extends RefCounted
## Rebuild the pose from the saved encounter state. No animation clock runs
## while the simulation is paused. The body is painted as a single atlas cel.
const PAGES:=[
	"res://game/art/side/dens/den_ram.png",
	"res://game/art/side/dens/den_bell.png",
	"res://game/art/side/dens/den_moth.png"]
const CELL:=Vector2i(224,192)
const ORIGINS:=[Vector2(112,140),Vector2(112,96),Vector2(112,87)]
const COLUMNS:=12
const BANK:=96
const PIXELS:=2.9
const CLIPS:=[
	{"notice":Vector2i(0,12),"wind":Vector2i(12,20),"rush":Vector2i(32,12),
	"retreat":Vector2i(44,12),"recoil":Vector2i(56,18),"dazed":Vector2i(74,14),"death":Vector2i(88,8)},
	{"notice":Vector2i(0,12),"ebb":Vector2i(12,24),"flow":Vector2i(36,40),
	"lull":Vector2i(76,12),"death":Vector2i(88,8)},
	{"notice":Vector2i(0,12),"cast":Vector2i(12,26),"flutter":Vector2i(38,24),
	"exposed":Vector2i(62,22),"death":Vector2i(84,12)}]

# Only one den can be active. Release the old page on changing dens.
static var _current:int=-1
static var _page:Texture2D


static func page(i:int)->Texture2D:
	if i!=_current:
		_page=load(PAGES[i]) as Texture2D
		_current=i
	return _page


static func progress(m:Dictionary)->float:
	return clampf(1.-float(m.timer)/maxf(.01,m.duration),0.,1.)


static func stride(m:Dictionary)->float:
	return 48. if m.phase=="rush" else 30.


static func travel(m:Dictionary)->float:
	if m.has("hoof_start"):
		# Use displacement, including when a ledge stops the retreat.
		var dx:float=(m.p.x-m.hoof_start)*m.facing
		return dx if m.phase=="rush" else -dx
	var speed:float=(236. if m.variant==0 else 194.)*(1.19 if m.get("feral",false) else 1.)
	return maxf(0.,m.duration-m.timer)*(speed if m.phase=="rush" else 105.)


static func index(m:Dictionary,death:float=-1.)->int:
	var i:int=m.hunt_type
	var feral:bool=m.get("feral",false)
	var action:String="death" if death>=0. else m.phase
	var clip:Vector2i=CLIPS[i].get(action,CLIPS[i].notice)
	var u:=clampf(death,0.,1.) if death>=0. else progress(m)
	if action=="rush" or (action=="retreat" and m.has("hoof_start")):
		u=fposmod(travel(m)/stride(m),1.)
	if i==2 and action=="flutter" and m.get("bank",1)<0:
		return (216 if feral else 192)+mini(23,floori(u*24.))
	return (BANK if feral else 0)+clip.x+mini(clip.y-1,floori(u*clip.y))


static func region(frame:int)->Rect2i:
	return Rect2i(Vector2i(frame%COLUMNS,floori(frame/float(COLUMNS)))*CELL,CELL)


static func draw(c:CanvasItem,m:Dictionary,p:Vector2,ink:Color,death:float=-1.)->void:
	var i:int=m.hunt_type
	var face:float=-m.facing if i==0 else 1.
	if death<0.:
		if i==0 and m.phase in ["rush","retreat"] and m.has("hoof_start"):
			# Centre the discrete sprite on its contact cell. The hoof
			# planted in that cell then stays on the exact same pixel.
			var step:=stride(m)/12.
			var residual:=step*.5-fposmod(travel(m),step)
			p.x+=residual*m.facing*(1. if m.phase=="rush" else -1.)
		elif i==1 and m.phase=="flow" and m.has("tide_end"):
			face=-1. if m.tide_end<m.tide_start else 1.
	var origin:Vector2=ORIGINS[i]
	var dest:=Rect2(-origin/PIXELS,Vector2(CELL)/PIXELS)
	c.draw_set_transform(p,0.,Vector2(face,1.))
	c.draw_texture_rect_region(page(i),dest,Rect2(region(index(m,death))),ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
