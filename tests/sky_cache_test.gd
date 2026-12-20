extends Node
## Verify the HD star layout, camera and moving orbital tracks against the
## original direct trigonometry, and report geometry-only CPU timings.
const Sector=preload("res://game/space/sector.gd")
const Cosmos=preload("res://game/space/cosmos.gd")
const Nav=preload("res://game/core/navigation.gd")
var checks:=0
var errors:=0
var worst:=0.0
var samples:=0
var belt_sum:=Vector2.ZERO


func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<7:push_error(label)


func verify(t:float,travel:float,zoom:float,center:Vector2)->void:
	for j in Cosmos.DUST:
		var x:=floorf(fposmod(122.1683*j+sin(j*73.12)*120.0-travel*.1,1440.0))
		var y:=floorf(fposmod(92.171*j+cos(j*44.79)*156.0,810.0))
		var rect:=Cosmos._dust[j]
		if travel!=0.0:rect.position.x=floorf(fposmod(Cosmos._dust_x[j]-travel*.1,1440.0))
		check(rect==Rect2(x,y,1.35,1.35),"Dust layout")
	for i in Cosmos.NEAR:
		var size:=1.0+float(i%3)*.75
		var x:=floorf(fposmod(i*73.449-sin(i*18.81)*90.0-t*size*3.0-travel*size,1440.0))
		var y:=floorf(fposmod(i*153.112-sin(i*61.12)*124.0,810.0))
		var rect:=Cosmos._near[i]
		rect.position.x=floorf(fposmod(Cosmos._near_x[i]-t*size*3.0-travel*size,1440.0))
		check(rect==Rect2(x,y,size,size),"Parallax layout")
	var rocks:=Sector._orbit(t*.081,zoom,center)*Sector._belt
	for i in 840:
		var angle:=i*2.39996+t*.081
		var r:=323.0+sin(i*84.0)*9+cos(i*17.1)*4
		var original:=Vector2(cos(angle),sin(angle)*.448).rotated(-.095)*r*zoom+center
		worst=maxf(worst,original.distance_to(rocks[i]))
		check(Sector._dust_tint[i]==Color(.68,.80,.87,.32+sin(i*.669)*.16),"Belt colour")
	for i in Nav.ORBITS:
		var a:float=Nav.OFFSETS[i]+t*TAU/Nav.PERIODS[i]
		var track:=Sector._orbit(a,Nav.AXES[i]*zoom,center)*Sector._circle
		for k in 181:
			var q:=a-TAU*k/180.0
			var direct:Vector2=Vector2(cos(q),sin(q)*.448).rotated(-.095)*Nav.AXES[i]*zoom+center
			worst=maxf(worst,direct.distance_to(track[k]))
		check(track[0].distance_to(track[180])<.001,"Continuous track")
	check(worst<.002,"At most .002 px of projection error")


func _benchmark(cached:bool)->int:
	var start:=Time.get_ticks_usec()
	for frame in 40:
		# Compare five projected tracks and all 840 streamed belt positions.
		# Draw calls, the unchanged nebula and input are not being timed.
		var t:=frame/60.0
		var center:=Sector.CENTER
		if cached:
			var rocks:=Sector._orbit(t*.081,1.,center)*Sector._belt
			for point in rocks:belt_sum+=point
			samples+=rocks.size()
		else:
			for i in 840:
				var q:=i*2.39996+t*.081
				var r:=323.0+sin(i*84.0)*9+cos(i*17.1)*4
				belt_sum+=Vector2(cos(q),sin(q)*.448).rotated(-.095)*r+center
			samples+=840
		for i in Nav.ORBITS:
			var a:float=Nav.OFFSETS[i]+t*TAU/Nav.PERIODS[i]
			if cached:
				samples+=(Sector._orbit(a,Nav.AXES[i],center)*Sector._circle).size()
			else:
				var track:=PackedVector2Array()
				for k in 181:
					var q:=a-TAU*k/180.0
					track.append(Vector2(cos(q),sin(q)*.448).rotated(-.095)*Nav.AXES[i]+center)
				samples+=track.size()
	return Time.get_ticks_usec()-start


func _ready()->void:
	for i in 2:
		Cosmos._star_layout()
		Sector._layout()
	check(Cosmos._dust.size()==1650 and Cosmos._near.size()==420,"Reuse layouts")
	check(Sector._belt.size()==840 and Sector._circle.size()==181,"Reuse orbital meshes")
	verify(0.,0.,1.,Sector.CENTER)
	verify(180.,217.38,Sector.MIN_ZOOM,Vector2(594,410))
	verify(464.78,-49.2,Sector.MAX_ZOOM,Vector2(913,300))
	verify(8888.,0.,1.,Vector2(999,510))
	var direct:=_benchmark(false)
	var native:=_benchmark(true)
	check(samples==2*40*(840+181*5),"Both paths produce the same count")
	print("Orbit + belt geometry per frame direct ",direct/40.0," us, cached ",native/40.0," us, max deviation ",worst," px")
	print("SKY CACHE · ",checks," checks | ",errors," failed")
	get_tree().quit(int(errors>0))
