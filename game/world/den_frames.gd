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

# Only one den can be active. Release the old 31 MiB page on changing dens.
static var _current:int=-1
static var _page:Texture2D


static func page(i:int)->Texture2D:
	if i!=_current:
		_page=load(PAGES[i]) as Texture2D
		_current=i
	return _page


static func progress(m:Dictionary)->float:
	return clampf(1.-float(m.timer)/maxf(.01,m.duration),0.,1.)


static func index(m:Dictionary,death:float=-1.)->int:
	var i:int=m.hunt_type
	var feral:bool=m.get("feral",false)
	var action:String="death" if death>=0. else m.phase
	var clip:Vector2i=CLIPS[i].get(action,CLIPS[i].notice)
	var u:=clampf(death,0.,1.) if death>=0. else progress(m)
	if action=="rush":
		# A hoof cycle covers 48 cave pixels. The fast variant and the
		# second phase cover more ground per tick than a regular charge.
		var speed:float=(236. if m.variant==0 else 194.)*(1.19 if feral else 1.)
		u=fposmod(maxf(0.,m.duration-m.timer)*speed/48.,1.)
	return (BANK if feral else 0)+clip.x+mini(clip.y-1,floori(u*clip.y))


static func region(frame:int)->Rect2i:
	return Rect2i(Vector2i(frame%COLUMNS,floori(frame/float(COLUMNS)))*CELL,CELL)


static func draw(c:CanvasItem,m:Dictionary,p:Vector2,ink:Color,death:float=-1.)->void:
	var i:int=m.hunt_type
	var face:float=-m.facing if i==0 else 1.
	var origin:Vector2=ORIGINS[i]
	var dest:=Rect2(-origin/PIXELS,Vector2(CELL)/PIXELS)
	c.draw_set_transform(p,0.,Vector2(face,1.))
	c.draw_texture_rect_region(page(i),dest,Rect2(region(index(m,death))),ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
