extends RefCounted
## Every phase samples the actual fight clock. The dock, lightning spines,
## shell weapons and weak points are drawn separately from these images.
const Sockets = preload("res://game/art/side/siege/siege_sockets.gd")
const BANK := ["res://game/art/side/siege/prawn.png", "res://game/art/side/siege/citadel.png"]
const CELL := [Vector2(88,84), Vector2(100,64)]
const ORIGIN := [Vector2(44,43), Vector2(56,44)]
const STRIDE := 24
const CONTACT := 15
const CRAB_ATTACKS := {"march":1, "stone":2, "pursuit":2, "surge":3, "ebb":3, "gate":4, "clasp":4,
	"lance":5, "storm":5, "crush":6, "fork":7, "coil":8}
static var _textures:Array[Texture2D]=[null,null]


static func texture(bank:int)->Texture2D:
	# Load only encountered skins. CanvasItem queues a texture RID until
	# the end of the draw, so each bank needs a live resource reference.
	if not _textures[bank]:_textures[bank]=load(BANK[bank]) as Texture2D
	return _textures[bank]


static func draw(c:CanvasItem,p:Vector2,bank:int,frame:int)->void:
	var cell:Vector2=CELL[bank]
	var from:=Vector2(frame%12,floori(frame/12.))*cell*3.
	c.draw_texture_rect_region(texture(bank),Rect2(p-ORIGIN[bank],cell),Rect2(from,cell*3.))


static func hand(index:int,side:int)->Vector2:
	var sockets:Array=Sockets.PRAWN[index]
	var off:=0 if side<0 else 2
	return Vector2(sockets[off],sockets[off+1])


static func prawn(m:Dictionary,angry:bool)->int:
	var start:=84 if angry else 0
	var k:=clampf(m.clock/m.duration,0.,1.)
	match m.phase:
		"watch":
			if m.has("surface_y"):
				if m.clock<.36:return (180 if angry else 168)+mini(11,floori(m.clock/.03))
				k=clampf((m.clock-.36)/(m.duration-.36),0.,1.)
		"dive":return start+24+roundi(k*27.)
		"roll":
			if m.clock<.30:return start+52+roundi(13.*m.clock/.30)
			return start+66+floori(fposmod((m.clock-.30)*17.,18.))
	return start+roundi(k*23.)


static func cast(m:Dictionary)->int:
	match m.phase:
		"charge":return 1
		"orb","escort","bell":return 2
		"ebb":return 3
		"siege":
			if not m.pattern.cut:return CRAB_ATTACKS[m.pattern.form]
	return 0


static func crab(h)->int:
	var m:Dictionary=h.task
	if m.phase=="split":return 9*STRIDE+roundi(23.*clampf(m.clock/.53,0.,1.))
	# After contact the next attack has already started its own clock.
	# The previous arm and tower settle first, including on linked shots.
	var after:float=m.age-h.release_age
	if h.release_pose and after>=0. and after<.38:
		return h.release_pose*STRIDE+CONTACT+roundi(8.*after/.38)
	var profile:=cast(m)
	var idle:=floori(fposmod(m.age*18.,23.))
	if m.get("marching",false):
		idle=240+floori(fposmod(m.x/19.,1.)*12.)
	if profile==0:return idle
	var remaining:float=m.duration-m.clock
	if m.phase in ["orb","escort","bell"]:
		# The boulder leaves the roof 1.24 seconds before it lands.
		var launch:float=1.24-remaining
		if launch<-.88 or launch>.39:return idle
		return 2*STRIDE+roundi(15.*(1.+launch/.88) if launch<0. else 15.+8.*launch/.39)
	var span:=minf(1.22,m.duration)
	if m.phase=="charge":span=m.duration
	if remaining>span:return idle
	var k:=1.-clampf(remaining/span,0.,1.)
	if m.phase=="charge":k=minf(1.,k*1.17)
	if m.phase=="siege" and m.pattern.form=="pursuit":k=k*k
	return profile*STRIDE+roundi(CONTACT*k)


static func foot(x:float,i:int,floor_y:float,weight:float)->Vector2:
	# Three pairs of staggered walking legs. The support interval subtracts
	# the exact travelled distance. Even in reverse, the toe plants on
	# one world pixel until the lifted leg reaches over the next plank.
	var u:=fposmod(x/19.+i*.47+floorf(i*.5)*.19,1.)
	var step:=smoothstep(.56,1.,u)
	var local:=19.*(.28-u+step)
	var lift:=5.6*sin(PI*step)*weight
	return Vector2(-17.+i*8.+local,floor_y-lift)
