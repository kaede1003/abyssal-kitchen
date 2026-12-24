extends RefCounted
## A survey chooses a route through existing ground. Never excavate it or move
## a ruin for the player. The chosen dimensions stay with the active attempt.
const MAX_RUN:=32
const TILE:=20.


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
	# Cool enamel pointer = track or mast. Amber stud = active hand.
	# A white glint over the spindle is the operable state, not a proximity
	# marker through the cave. Keep this just clear of the hose and dials.
	if panel.is_empty() or panel.get("done",false):return
	var at:=(here+Vector2(19,-7)).round()
	var direction:=Vector2(panel.compass).normalized()
	var stud:=Vector2(panel.get("aim",Vector2i.ZERO))
	var dark:=Color("151726")
	var warm:=Color("fdb963")
	var live:bool=panel.get("use",false)
	c.draw_circle(at,6.6,dark)
	c.draw_arc(at,5.7,PI*.7,TAU+PI*.38,20,Color("ad7552"),.9)
	if not direction.is_zero_approx():
		var end:=at+direction*5.
		c.draw_line(at-direction*2.,end,tint,1.4)
		for sign_x:int in [-1,1]:
			c.draw_line(end,end-direction.rotated(.7*sign_x)*3.7,tint,1.4)
	elif panel.phase in ["dial","dispatch"]:
		for sign_x:int in [-1,1]:c.draw_circle(at+Vector2(4*sign_x,0),1.35,tint)
	if not stud.is_zero_approx():c.draw_circle(at+stud*6.,1.6,warm)
	if live:
		c.draw_circle(at,2.7+sin(t*5)*.6,warm)
		c.draw_rect(Rect2(at-Vector2(3,.5),Vector2(6,1)),Color.WHITE)
		c.draw_rect(Rect2(at-Vector2(.5,3),Vector2(1,6)),Color.WHITE)
	else:c.draw_circle(at,1.3,warm)
