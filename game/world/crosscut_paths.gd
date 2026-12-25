extends RefCounted
## A survey chooses a route through existing ground. Never excavate it or move
## a ruin for the player. The chosen dimensions stay with the active attempt.
const MAX_RUN:=32
const TILE:=20.
const TEX_COMPASS_BADGE:="res://game/art/v23/mechanisms/event_compass_badge.png"
const TEX_COMPASS_ARROW:="res://game/art/v23/mechanisms/event_compass_arrow.png"
const TEX_GLOW_ORB:="res://game/art/v23/vfx/vfx_loot_orb_glow.png"
static var _tex_cache:Dictionary={}


static func _tex(path:String)->Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var loaded:Texture2D=null
	if ResourceLoader.exists(path,"Texture2D") and (OS.has_feature("standalone") or FileAccess.file_exists(path+".import")):
		var res=load(path)
		if res is Texture2D:
			loaded=res
	if loaded==null:
		var abs_path:=ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img:=Image.load_from_file(abs_path)
			if img!=null and not img.is_empty():
				loaded=ImageTexture.create_from_image(img)
	_tex_cache[path]=loaded
	return loaded


static func _draw_centered(c:CanvasItem,path:String,center:Vector2,height:float,tint:=Color.WHITE,rot:=0.0)->void:
	var tex:=_tex(path)
	if tex==null or height<=0.1 or tint.a<=0.005:return
	var w:=height*float(tex.get_width())/maxf(1.0,float(tex.get_height()))
	c.draw_set_transform(center,rot,Vector2.ONE)
	c.draw_texture_rect(tex,Rect2(-w*0.5,-height*0.5,w,height),false,tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func span(c,p:Vector2i,direction:int,limit:int)->int:
	for i in range(1,limit+1):
		var x:=p.x+i*direction
		if absi(x)>=c.half_width-1 or c.sites.pieces.has(Vector2i(x,p.y)):return i-1
		if c.tile(x,p.y)=="gate" or (c.solid(x,p.y) and c.hardness(x,p.y)<=0):return i-1
	return limit


static func _survey(c,p:Vector2i)->RandomNumberGenerator:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(c.relief_seed,p.x,p.y))
	return rng


static func _ground(c,p:Vector2i,side:int,width:int)->float:
	# An exposed shelf with seams to cut is preferable to a continuous wall
	# or deep brine. Reward changes of relief along the traversed contour.
	var score:=0.
	var previous:bool=c.solid(p.x,p.y)
	for i in range(1,width+1):
		var x:=p.x+side*i
		var rock:bool=c.solid(x,p.y)
		if previous!=rock:score+=1.5
		if c.solid(x,p.y+1):score+=.18
		if c.tile(x,p.y) in ["swamp","lava"]:score-=3.
		previous=rock
	return score


static func vault(c,p:Vector2i,moons:bool)->Dictionary:
	# Lift the starlight above the drowned observatory. The cart instead
	# needs a continuous lower AND upper track, whichever lamp is chosen.
	var rng:=_survey(c,p)
	var lengths:=[rng.randi_range(18,24),rng.randi_range(26,MAX_RUN)]
	if rng.randi()&1:lengths.reverse()
	var best:=-INF
	var plan:={}
	for height in range(3,7):
		var upper:=p+Vector2i.UP*height
		var arms:=[]
		var score:=rng.randf_range(0.,2.)
		for side:int in [-1,1]:
			var length:=span(c,upper,side,lengths[int(side>0)])
			if not moons:length=mini(length,span(c,p,side,length))
			score+=length*4.+_ground(c,upper,side,length)
			arms.append(length)
		if mini(arms[0],arms[1])>=2 and score>best:
			best=score
			plan={"arms":arms,"lift":height,"returning":false}
	return plan


static func branch(c,p:Vector2i,min_run:int=20,max_run:int=MAX_RUN)->int:
	var rng:=_survey(c,p)
	var best:=-INF
	var reach:=0
	for side:int in [-1,1]:
		var width:=span(c,p,side,rng.randi_range(min_run,max_run))
		var score:=width*2.+_ground(c,p,side,width)+rng.randf_range(0.,5.)
		if width>=4 and score>best:
			best=score
			reach=side*width
	return reach


static func rail(d,at:Vector2,drop:float)->float:
	var gap:float=at.y+TILE*.5-d.FOOT.y-d.actor.y
	return maxf(0.,gap) if gap>=-.012 and gap<drop else drop


static func bearing(actor:Vector2,at:Vector2,tolerance:=5.)->Vector2i:
	var delta:=at-actor
	return Vector2i(signf(delta.x) if absf(delta.x)>tolerance else 0,signf(delta.y) if absf(delta.y)>3. else 0)


static func display(c:CanvasItem,here:Vector2,panel:Dictionary,t:float,tint:Color)->void:
	# Formal brass compass badge + rotating crystal arrow + warm active glint (zero raw shapes).
	if panel.is_empty() or panel.get("done",false):return
	var at:=(here+Vector2(19,-7)).round()
	var direction:=Vector2(panel.compass).normalized()
	var stud:=Vector2(panel.get("aim",Vector2i.ZERO))
	var warm:=Color("fdb963")
	var live:bool=panel.get("use",false)
	var pulse:=0.5+0.5*sin(t*5.0)
	_draw_centered(c,TEX_COMPASS_BADGE,at,18.0,Color.WHITE,0.0)
	if not direction.is_zero_approx():
		_draw_centered(c,TEX_COMPASS_ARROW,at,9.2,tint.lerp(Color.WHITE,0.38),direction.angle())
	elif panel.phase in ["dial","dispatch"]:
		for sign_x:int in [-1,1]:
			_draw_centered(c,TEX_GLOW_ORB,at+Vector2(5.0*float(sign_x),0.0),5.5,tint.lerp(Color.WHITE,0.35),t*1.8)
	if not stud.is_zero_approx():
		_draw_centered(c,TEX_GLOW_ORB,at+stud*7.5,6.8,warm,t*2.4)
	if live:
		_draw_centered(c,TEX_GLOW_ORB,at,10.5+2.6*pulse,Color(1.0,0.94,0.72,0.92),t*3.2)
	else:
		_draw_centered(c,TEX_GLOW_ORB,at,4.6,Color(warm.r,warm.g,warm.b,0.72),0.0)

