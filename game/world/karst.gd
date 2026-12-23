extends RefCounted
## The bed profile tells later passes where to look for an entrance, not
## which cells to empty. Actual paths connect irregular chambers, sometimes
## through the next stratum. Draw before liquids, ruins and mission platforms.
const Laws=preload("res://game/world/planet_laws.gd")

var rng:=RandomNumberGenerator.new()
var rows:Array[PackedVector2Array]=[]
var edge:int
var bottom:int
var stride:int
var rock:PackedStringArray


func carve(cave,plan)->void:
	edge=plan.half
	bottom=plan.depth
	stride=cave.width
	rock=cave._grid
	# One independent stream per horizon and job. A different lake width
	# must not reshuffle every entrance all the way down to the gate.
	for b in 16:
		rng.seed=hash(Vector3i(cave.relief_seed,b,8143))
		_survey(plan,b)
	for b in 16:
		rng.seed=hash(Vector3i(cave.relief_seed,b,7219))
		_network(plan,b)
	for b in 16:
		rng.seed=hash(Vector3i(cave.relief_seed,b,3917))
		_chambers(plan,b)
	for hall in plan.halls:
		var mouth:=Vector2(hall.x-3*hall.side,hall.y+6)
		_tunnel(mouth,_nearest(hall.band,mouth.x),1.,0.5)


func _survey(plan,b:int)->void:
	var lo:int=plan.starts[b]
	var hi:int=plan.starts[b+1]
	var zone:int=plan.zones[b]
	var points:=PackedVector2Array()
	var x:=-edge+rng.randi_range(4,10)
	while x<edge-2:
		# Each point is the approximate floor of a local chamber. The outer
		# banks need not share either a ceiling or a waterline.
		var y:=rng.randi_range(lo+3,hi-2)
		if b==0:y=rng.randi_range(5,7)
		if zone in [5,6,8,11,12,15]:y=mini(y,hi-5)
		points.append(Vector2(x,y))
		var spacing:=rng.randi_range(9,24)
		if zone in [5,6,9]:spacing+=rng.randi_range(2,6)
		elif zone in [3,7,13]:spacing-=2
		x+=spacing
	if points[-1].x<edge-13:points.append(Vector2(edge-6,(lo+hi)/2))
	rows.append(points)
	var beds:=PackedInt32Array()
	var i:=0
	for u in range(-edge,edge+1):
		while i+2<points.size() and points[i+1].x<u:i+=1
		var a:=points[i]
		var p:=points[i+1]
		beds.append(roundi(lerpf(a.y,p.y,smoothstep(a.x,p.x,u))))
	plan._floors.append(beds)


func _nearest(b:int,x:float)->Vector2:
	var best:=rows[b][0]
	for p in rows[b]:
		if absf(p.x-x)<absf(best.x-x):best=p
	return best


func _dig(x:int,y:int)->void:
	if x>-edge and x<edge and y>=3 and y<bottom:
		rock[y*stride+x+edge]="air"


func _tunnel(a:Vector2,z:Vector2,width:float,bend:float)->void:
	# Paired control points let an inclined joint reverse curvature. Sweep a
	# body-sized brush along the curve, never a chain of diagonal pinholes.
	var normal:=a.direction_to(z).orthogonal()*bend
	var p:=a.lerp(z,.32)+normal
	var q:=a.lerp(z,.75)-normal*rng.randf_range(.12,1.25)
	var steps:=ceili(a.distance_to(z)*1.5+absf(bend)*2)+1
	for j in range(steps+1):
		var t:=float(j)/steps
		var v:=a.bezier_interpolate(p,q,z,t).round()
		var radius:=maxi(1,roundi(width*(1.+sin(t*TAU)*.34)))
		for dx in range(1-radius,radius+1):
			for dy in range(-radius,1):
				_dig(int(v.x)+dx,int(v.y)+dy)


func _network(plan,b:int)->void:
	var points:=rows[b]
	var last_link:=-edge
	for i in points.size():
		var a:=points[i]
		var law:=Laws.terrain(plan.planet,b,int(a.x))
		var sign_x:=1 if rng.randf()<.5 else -1
		var last:=i+1==points.size()
		var adjacent:=b+1 if b<15 else b-1
		var skip:=not last and rng.randf()<.25
		if not last and not skip:
			var width:=1. if law==Laws.SAND else rng.randf_range(.85,1.62)
			_tunnel(a,points[i+1],width,sign_x*rng.randf_range(2.,7.))
		# A missing gallery sends the explorer around a spur shared with
		# the neighbouring band. Large gaps get an extra independent link.
		if skip or a.x-last_link>rng.randi_range(17,44):
			var drift:=rng.randi_range(1,4) if law==Laws.WIND else rng.randi_range(3,16)
			var landing:=_nearest(adjacent,a.x+sign_x*drift)
			_tunnel(a,landing,rng.randf_range(.96,1.84),-sign_x*rng.randf_range(1.,7.))
			if skip:
				_tunnel(points[i+1],landing,1.,sign_x*rng.randf_range(1.,5.))
			last_link=int(a.x)
		elif not last and rng.randf()<.45:
			# Pinched end above a lode or a returning loop. No new material
			# is spawned here; the later seam pass owns all resource cells.
			var turn:=a+Vector2(sign_x*rng.randi_range(6,13),-rng.randi_range(3,7))
			_tunnel(a,turn,1.,rng.randf_range(-3.,3.))
			if rng.randf()<.45:_tunnel(turn,points[i+1],1.,-3.)


func _chambers(plan,b:int)->void:
	var zone:int=plan.zones[b]
	var mode:int=plan.PROFILE[zone]
	var thick: int = maxi(10, int(plan.starts[b + 1]) - int(plan.starts[b]))
	var deep_scale := clampf(float(thick) / 14.0, 1.0, 1.85)
	for p in rows[b]:
		var x:=int(p.x)
		var y:=int(p.y)
		var radius:=roundi(rng.randi_range(4,10) * lerpf(1.0, deep_scale, 0.55))
		var rise:=roundi(rng.randi_range(4,8) * lerpf(1.0, deep_scale, 0.72))
		var tilt:=rng.randf_range(-.33,.33)
		var phase:=rng.randf()*TAU
		match mode:
			plan.ROOTS:rise+=rng.randi_range(1,4)
			plan.RIDGES:
				radius=mini(radius,9)
				rise+=3
			plan.RIVER:radius+=5
			plan.SHELVES:rise+=3
			plan.FORGE:radius+=3
			plan.CALDERA:rise+=rng.randi_range(2,5)
		for dx in range(-radius,radius+1):
			var u:=dx/float(radius)
			var envelope:=sqrt(maxf(0.,1.-u*u))
			if mode==plan.RIDGES:envelope=1.-absf(u)
			if mode==plan.FORGE:envelope=1.-u*u*u*u
			var floor_y:=y+roundi(dx*tilt+sin(dx*.62+phase)-sin(phase))
			var height:=roundi((rise+sin(dx*.85+phase))*envelope)
			if mode==plan.SHELVES:height=height/2*2
			if mode==plan.CALDERA:height+=rng.randi_range(-1,1)
			for dy in maxi(1,height):_dig(x+dx,floor_y-dy)
		if b==0:continue
		if mode in [plan.RIVER,plan.CALDERA] or zone in [4,8]:
			var liquid:="swamp" if zone in [11,12] else ("lava" if zone==15 else "water")
			var shore:=rng.randi_range(4,8)
			if zone==9:shore+=rng.randi_range(4,9)
			plan._pools.append([b,x,shore,liquid,zone==9])
		elif mode in [plan.ROOTS,plan.SHELVES] and rise>=6:
			# Leave a shelf rooted in the side of the chamber, with an open
			# air gap under it. The player can tunnel across or drop below.
			var flank:=1 if tilt>=0 else -1
			for d in range(2,radius+1):
				var xx:=x+d*flank
				if absi(xx)<edge and y>=7:rock[(y-3)*stride+edge+xx]="rock"
