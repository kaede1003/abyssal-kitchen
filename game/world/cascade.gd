extends RefCounted
## Cross sections of falling parcels, in native pixels. The simulation and
## both draw passes query the same silhouette. Standing fluid still uses
## the ordinary bottom-up fill, including the thin film under a jet.
const SIZE := 20
var falling := false
var landing := false
var start := 0
var end := SIZE
var upper := Vector2.ZERO
var lower := Vector2.ZERO
var left_lip := 0
var right_lip := 0
var lip_head := false
var free_head := false
var free_tip := false
var spray := false
var throat := false
var detached := false
var scatter := 0.0
var deflect:=0
var inlet:=0
var phase := 0
var strength := 0.0
var clock := 0.0


static func _radius(units:int) -> float:
	return clampf(units / 24.0, 0.8, 8.0)


static func _edge(x:int, y:int, speed:float, radius:float) -> Vector2:
	# Identical world samples on the exit and entry side of each seam.
	var pulse := speed - y * .089 + x * 3.61
	var center := SIZE*.5 + sin(pulse)*.74 + cos(pulse*.53)*.54
	var width := radius * (1.0 + .084*sin(pulse*1.9))
	return Vector2(center-width, center+width)


func fit(s, i:int, airborne:bool, tick:float) -> void:
	var stride:int=s._width
	var x:=i%stride - stride/2
	var y:=i/stride*SIZE
	var above:=i-stride
	var below:=i+stride
	var kind:String=s._grid[i]
	var units:int=s.liquid[i]
	var up:int=s.liquid.get(above,0) if above>=0 and s._grid[above]==kind else 0
	var down:int=s.liquid.get(below,0) if below<s._grid.size() and s._grid[below]==kind else 0
	phase=posmod(139*x,79)
	clock=tick/60.0
	var speed:=clock*(12.3 if kind=="water" else 7.7 if kind=="swamp" else 5.6)
	var travel:=clampf((fmod(tick,3.0)+1.0)/3.0,0,1)
	falling=airborne
	landing=not airborne
	if up and s._jet(above):
		var prior=s.stream(above)
		if prior and prior.lip_head and prior.deflect and not prior.free_tip:
			inlet=prior.deflect
			upper=prior.lower
	if landing:
		# Extend a stream up to the moving, physical pool surface.
		end=SIZE-roundi(units/12.0)
		if not inlet:upper=_edge(x,y,speed,_radius(up))
		strength=clampf(up/100.0,.12,1)
		lower=upper + Vector2(-3.0,3.0)*strength
		return
	strength=clampf(units/100.0,.12,1)
	var radius:=_radius(units)
	if not inlet:upper=_edge(x,y,speed,(_radius(up)+radius)*.5 if up else radius)
	lower=_edge(x,y+SIZE,speed,(_radius(down)+radius)*.5 if down and s._jet(below) else radius)
	# Include the spillway entrance as long as a standing bank feeds it.
	# The exit remains tapered, including when both ledges converge.
	if i%stride>0 and s._grid[i-1]==kind and s.liquid.has(i-1) and not s._jet(i-1):
		left_lip=ceili(int(s.liquid[i-1])/12.0)
	if i%stride<stride-1 and s._grid[i+1]==kind and s.liquid.has(i+1) and not s._jet(i+1):
		right_lip=ceili(int(s.liquid[i+1])/12.0)
	if not up:
		if left_lip or right_lip:
			lip_head=true
			start=SIZE-maxi(left_lip,right_lip)
			if (left_lip>0)!=(right_lip>0):
				deflect=1 if left_lip else -1
				var entry:=clampf((SIZE-start)*.22+radius*.64,1,4.5)
				lower=Vector2(0,entry*2) if deflect==1 else Vector2(SIZE-entry*2,SIZE)
		else:
			free_head=true
			start=roundi(lerpf(0,14,travel)*(1.0-units/240.0))
	if up and not s._jet(above):
		throat=true
		upper=Vector2(0,SIZE)
	# A disconnected slug is a falling droplet, not a hose hanging
	# from the ceiling. Break thin tails into beads in world-space.
	detached=free_head and not down
	var origin:=i
	while origin>=stride and s._grid[origin-stride]==kind and s._jet(origin-stride):
		origin-=stride
	spray=units<35 and not (left_lip or right_lip or throat) and (origin<stride or s._grid[origin-stride]!=kind) and (free_head or origin!=i)
	scatter=clock*360.0-phase-y
	if s.falling.has(below):
		end+=roundi(float(s.falling[below].offset)/s.SUB)
		free_tip=true
	elif not down and s._accepts(below,kind):
		free_tip=true
		end=mini(SIZE,maxi(start+2,roundi(SIZE*travel)))


func section(row:int) -> Vector2i:
	if row<start or row>=end:return Vector2i.ZERO
	var v:=float(row-start)/maxi(1,end-start-1)
	var edges:=upper.lerp(lower,1.0-pow(1-v,2.5) if throat else v)
	if landing:
		edges=upper.lerp(lower,v*v*v)
	elif inlet:
		edges=upper.lerp(lower,1.0-pow(1.0-v,2.0))
	if deflect!=0:
		var span:=lerpf(minf(3.0,lower.y-lower.x),lower.y-lower.x,sqrt(v))
		edges=Vector2(0,span) if deflect>0 else Vector2(SIZE-span,SIZE)
	if spray and row>0 and row<SIZE-1:
		var bead:=fposmod(scatter-row,10.0)
		if bead>4.3:return Vector2i.ZERO
		var axis:=roundi((edges.x+edges.y)*.5+sin((scatter-row)*.32)*.78)
		return Vector2i(axis-1,axis+int(bead>1.0 and bead<3.6))
	if (left_lip or right_lip) and not throat and not deflect and (v>0.0 or lip_head):
		# Ease towards vertical at the foot of the lip.
		if left_lip and row>=SIZE-left_lip:
			edges.x*=smoothstep(.50,1.0,v)
			if lip_head and not right_lip:edges.y=lerpf(1.0,edges.y,sqrt(v))
		if right_lip and row>=SIZE-right_lip:
			edges.y=lerpf(SIZE,edges.y,smoothstep(.50,1.0,v))
			if lip_head and not left_lip:edges.x=lerpf(SIZE-1,edges.x,sqrt(v))
	var rounding:=1.0
	if free_head:rounding*=lerpf(.25,1,smoothstep(0,.62,v))
	if detached:rounding*=lerpf(1,.5,smoothstep(.62,1,v))
	if free_tip:rounding*=lerpf(1,.22,smoothstep(.74,1,v))
	var center:=(edges.x+edges.y)*.5
	var r:=maxf(.52,(edges.y-edges.x)*.5*rounding)
	var a:=clampi(roundi(center-r),0,SIZE-1)
	return Vector2i(a,clampi(roundi(center+r),a+1,SIZE))


func touches(x:float,y:float) -> bool:
	var span:=section(floori(y))
	return x>=span.x and x<span.y


func draw(c:CanvasItem, p:Vector2, y_world:int, palette:Array, kind:String, front:bool) -> void:
	var speed:=305.0 if kind=="water" else 199.0 if kind=="swamp" else 139.0
	var light:Color=palette[0]
	var mid:Color=palette[1]
	var body:Color=palette[2]
	var shade:Color=palette[3]
	var flux:=roundi(clock*speed)+phase
	var shimmer:=.72+1.24*strength
	# Short runs of pixels carry streaks across cell boundaries. No line or
	# reflected surface is painted across a suspended packet.
	for row in range(start,end):
		var span:=section(row)
		var w:=span.y-span.x
		if w<=0:continue
		var h:=1
		var z:=y_world+row
		var a:=posmod(flux-z,23)
		var b:=posmod(flux*2-z,39)
		var base:=p+Vector2(span.x,row)
		if front:
			c.draw_rect(Rect2(base,Vector2(w,h)),Color(mid,.14))
			if a<7 and w>=3:
				c.draw_rect(Rect2(base+Vector2(w-2,0),Vector2(1,h)),Color(light,.68))
			continue
		var veil:=smoothstep(0,7,row) if throat else 1.0
		c.draw_rect(Rect2(base,Vector2(w,h)),Color(shade.lerp(body,.65),.80))
		if w>2:
			c.draw_rect(Rect2(base+Vector2(1,0),Vector2(w-2,h)),Color(body.lerp(mid,.32),.54+.36*veil))
		if w>5:
			c.draw_rect(Rect2(base+Vector2(w*.48,0).floor(),Vector2(maxi(2,w/4),h)),Color(mid,.48*veil))
		if w>2 or a<6:
			c.draw_rect(Rect2(base,Vector2(1,h)),Color(light,.85 if b<11 else .42))
		if a<10 and w>1:
			c.draw_rect(Rect2(base+Vector2(w/3,0),Vector2(mini(2,w),h)),Color(light,.39+.22*strength))
		if b<4 and w>3:
			var side:=span.y+1 if phase%2 else span.x-2
			c.draw_rect(Rect2(p+Vector2(clampi(side,0,SIZE-1),row),Vector2(1,h)),Color(mid,.84))
	if not front and free_tip:
		var edge:=section(end-1)
		var root:=p+Vector2((edge.x+edge.y)/2,end)
		for j in 3:
			var dx:=roundf((j-1)*strength*3.2)
			var dy:=float((j+phase)%3)*1.5
			if end+dy<SIZE-1:
				c.draw_rect(Rect2(root+Vector2(dx,dy),Vector2(1,1)),Color(light,.84))
	if front and landing and end>0:
		var point:=p+Vector2((lower.x+lower.y)*.5,end)
		# The splash originates at the actual waterline, including lava and
		# slime. Each bead has its own ballistic arc and lifetime.
		var clock_scale:=clock*(2.9 if kind=="water" else 2.2 if kind=="swamp" else 1.65)
		for j in 3+roundi(strength*6):
			var u:=fposmod(clock_scale+j*.381966+phase,1.0)
			var q:=Vector2((1 if j%2 else -1)*(1+u*(6+2*(j%4))),-u*(1-u)*(8+3*(j%5)))*shimmer*.52
			c.draw_rect(Rect2(point+q.round(),Vector2(2 if j%3==0 else 1,2 if u<.3 else 1)),Color(light,(1-u)*.97))
		for j in 3:
			var u:=fposmod(clock_scale*.66+j*.333,1.0)
			var w:=roundf((3+6*u)*shimmer*.49)
			c.draw_rect(Rect2(point+Vector2(-w,j-1),Vector2(w*2,1)),Color(light,.79*(1-u)))
