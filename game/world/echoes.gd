extends RefCounted
## Weathered reliefs cut into the far cave wall. Draw once at pixel density.
## An older cable line and its maintenance lights move on a closer plane.
const Atlas=preload("res://game/world/cavern_atlas.gd")
const INK=Color("0a1022")
const EDGE=Color("afdce2")
const HEIGHT=112
const WIDTH=174
const LOCATION:=[Vector2.ZERO,Vector2(140,139),Vector2(157,93),Vector2(267,95),Vector2(249,111),
	Vector2(211,129),Vector2(213,89),Vector2(270,102),Vector2(171,111),Vector2(152,97),
	Vector2(240,93),Vector2(236,125),Vector2(281,119),Vector2(253,132),Vector2(181,110),
	Vector2(255,130),Vector2(271,121)]
static var _plates:Dictionary={}
var _img:Image

func _point(x:int,y:int,r:int,color:Color)->void:
	_img.fill_rect(Rect2i(x-r/2,y-r/2,r,r).intersection(Rect2i(0,0,WIDTH,HEIGHT)),color)

func _mark(path:Array,w:int=2,hue:=INK,mirror:=false)->void:
	for i in range(2,path.size(),2):
		var a:=Vector2(path[i-2],path[i-1])
		var b:=Vector2(path[i],path[i+1])
		var steps:=ceili(a.distance_to(b))
		for j in steps+1:
			var p:=a.lerp(b,float(j)/maxi(1,steps)).round()
			_point(p.x,p.y,w,hue)
			if mirror:_point(WIDTH-p.x,p.y,w,hue)

func _ring(x:int,y:int,r:int,w:int=2,hue:=INK)->void:
	for i in 8*r:
		var p:=Vector2(x,y)+Vector2.from_angle(i*PI/(4*r))*r
		_point(roundi(p.x),roundi(p.y),w,hue)

func _wings()->void:
	# An owl guarding a seed, carved as two folded branches.
	_mark([87,50,69,31,39,25,52,45,65,54,87,67],6,INK,true)
	_mark([87,49,74,23,66,16,67,27,46,17,33,7,34,19,42,27],3,INK,true)
	_mark([80,49,68,39,53,36,59,44,70,49,78,48],2,EDGE,true)
	_mark([71,45,67,40],5,INK,true)
	for i in 5:
		var x:=32+i*8
		_mark([x,40+i*5,x+5,60+i*5,x+18,78+i*4,x+12,61+i*4],3,INK,true)
	_mark([87,38,81,28,87,17],2,INK,true)
	_mark([87,55,84,58,87,65],2,EDGE,true)
	_ring(87,80,12,4)
	_mark([87,70,81,81,87,91],2,EDGE,true)
	_mark([66,93,87,101],2,INK,true)

func _tide()->void:
	# The sounder and the three wakes that point back to the coast.
	_mark([12,67,19,48,38,39,69,38,106,51,123,49,136,39,140,26,162,16,158,32,148,40,167,52,146,54,136,48,117,63,83,76,48,78,23,74,12,67],4)
	_mark([14,67,45,70,72,66,94,59,120,55],2)
	_mark([15,63,43,66,75,61,89,55],2,EDGE)
	_mark([51,70,71,78,98,89,84,74],3)
	_ring(38,55,6,3)
	_point(38,55,3,EDGE)
	for i in 5:
		_mark([52+i*9,44+i*2,57+i*9,51+i,54+i*9,59-i],2)
	for i in 3:
		_mark([28+i*6,85+i*4,55+i*6,88+i*4,68+i*6,85+i*4],1,EDGE)
	_mark([47,38,57,18,61,20,68,38,94,44,77,26,74,39],3)
	_ring(114,29,10)
	_ring(114,29,6,1,EDGE)

func _glider()->void:
	_mark([87,52,67,30,33,17,14,17,23,43,36,55,65,59,77,56],5,INK,true)
	_mark([83,57,48,62,35,76,42,86,68,79,81,65],4,INK,true)
	_mark([24,25,49,32,72,49,37,46,28,38],2,INK,true)
	_mark([48,87,34,99,52,94,70,82],2,INK,true)
	_mark([84,47,83,27,67,15],2,INK,true)
	for x in [45,129]:
		_ring(x,41,8,3)
		_point(x,41,5,EDGE)
	_mark([87,37,80,53,87,86],4,INK,true)
	_mark([87,43,87,68],2,EDGE)
	_mark([53,73,62,67,71,66],2,EDGE,true)
	_ring(87,17,7)

func _dial()->void:
	_ring(87,54,40,4)
	_ring(87,54,34,1,EDGE)
	_ring(87,54,27,2)
	for i in 12:
		var ray:=Vector2.from_angle(i*TAU/12)
		for k in range(38,48 if i%3==0 else 43):
			var p:=Vector2(87,54)+ray*k
			_point(p.x,p.y,4 if i%3==0 else 2,INK)
	_mark([87,17,79,52,87,84],5,INK,true)
	_mark([58,54,87,46],4,INK,true)
	_ring(87,54,8,2,EDGE)
	_mark([14,90,23,90,23,45,30,29,38,44,38,92,53,92],3,INK,true)
	_mark([27,71,27,47,30,43],2,EDGE,true)
	_mark([30,85,30,78],3,INK,true)

func _carve(zone:int)->void:
	match zone:
		1: # A sprouting seed on a farmer's palm
			_mark([38,64,61,82,87,94,87,57,57,47,46,24,69,31,87,52],4,INK,true)
			_mark([47,80,67,94,87,101],2,INK,true)
			_ring(87,24,10,2,EDGE)
		2:_glider()
		3:_dial()
		4: # The tree on two buried boats
			_mark([87,90,78,71,70,44,55,24,49,8],4,INK,true)
			_mark([87,86,87,19,63,36,30,34,26,14],3,INK,true)
			_mark([66,48,23,44,17,27],2,INK,true)
			_mark([14,60,42,83,71,84,50,75,14,60],4,INK,true)
			for x in [23,54,120,151]:_ring(x,55,5,2,EDGE)
		5: # A submerged bridge
			_ring(87,88,42,5)
			_ring(87,88,35,1,EDGE)
			_ring(87,18,10)
			_mark([13,50,59,50,69,40,87,40],4,INK,true)
			_mark([30,77,30,30,45,30,45,79],4,INK,true)
			_mark([21,84,35,80,55,84,74,81,87,84],5,INK,true)
			_mark([27,94,71,94],1,EDGE,true)
		6:_tide()
		7: # An umbrella shrine
			_mark([87,14,61,26,43,43,15,57,55,62,87,55],5,INK,true)
			_mark([87,14,74,31,48,53],2,INK,true)
			_mark([74,64,83,82,68,92,53,97,87,97],4,INK,true)
			for x in [35,50,63,111,124,139]:
				_mark([x,62,x,71+x%6],2)
				_ring(x,76+x%6,4,2,EDGE)
		8:_wings()
		9: # Diver's bell with weighted tethers
			_mark([87,22,65,30,50,53,46,76,36,84,87,84],4,INK,true)
			_mark([87,20,87,2],4)
			_ring(87,55,18,4)
			_ring(87,55,11,1,EDGE)
			for x in [56,71,103,118]:_mark([x,86,x,103],2)
		10:
			for x in [35,59,87,115,139]:
				var height:int=90-absi(x-87)
				_mark([x,94-height,x-12,115-height,x,96,x+12,115-height,x,94-height],3)
				_mark([x,103-height,x,84],1,EDGE)
		11: # A maze of thorns around the blighted eye
			_mark([87,33,57,40,29,60,57,77,87,82],5,INK,true)
			_ring(87,57,18,4)
			_mark([87,44,87,70],4,EDGE)
			for i in 4:
				var x:=28+i*15
				_mark([x-8,21-i*2,x+6,50-i*5],3,INK,true)
				_mark([x-8,91+i*2,x+6,66+i*5],2,INK,true)
		12:
			_mark([87,78,76,56,87,18],4,INK,true)
			_mark([87,86,61,76,34,35,61,45,87,86],3,INK,true)
			_mark([87,92,49,85,18,60,48,66],4,INK,true)
			_ring(87,56,6,2,EDGE)
		13: # Twins in magnetic opposition
			for x in [54,120]:
				_ring(x,55,28,4)
				_ring(x,55,21,1,EDGE)
				_mark([x+3,36,x-7,57,x+5,53,x-2,75],4)
			_mark([87,16,54,16,29,32],2,INK,true)
			_mark([87,94,54,94,29,78],2,INK,true)
		14:
			_ring(87,54,42,5)
			for x in [67,107]:
				_ring(x,54,19,4)
				_ring(x,54,6,2,EDGE)
				for k in 8:
					var ray:=Vector2.from_angle(k*PI/4)
					_mark([x+ray.x*10,54+ray.y*10,x+ray.x*18,54+ray.y*18],2)
		15: # Foundry vessel
			_mark([87,94,60,94,26,54,87,54],5,INK,true)
			_mark([87,85,57,63,87,70],2,EDGE,true)
			_mark([45,46,74,10,68,39,87,22],4,INK,true)
			_mark([15,42,12,53,32,75,46,78],3,INK,true)
		16:
			_ring(87,56,32,3)
			_ring(87,56,24,1,EDGE)
			_mark([87,12,78,50,24,70,82,61,87,98,94,60,146,41,93,50,87,12],3)
			for x in [23,146]:_ring(x,24,6)
			_mark([58,40,12,75,13,83,55,79,110,54,155,24],2)

func _plate(zone:int)->Texture2D:
	if _plates.has(zone):return _plates[zone]
	_img=Image.create(WIDTH,HEIGHT,false,Image.FORMAT_RGBA8)
	_carve(zone)
	# Each engraving has a separate, seeded erosion pattern and kiln marks.
	var rng:=RandomNumberGenerator.new()
	rng.seed=zone*56117
	for i in 6:
		var x:=rng.randi_range(10,165)
		var y:=rng.randi_range(23,88)
		_point(x,y,4,INK)
		_point(x,y+5,2,EDGE)
	for i in 140:
		var x:=rng.randi_range(1,172)
		var y:=rng.randi_range(3,106)
		_img.fill_rect(Rect2i(x,y,rng.randi_range(1,5),rng.randi_range(1,9)),Color.TRANSPARENT)
	var tex:=ImageTexture.create_from_image(_img)
	_plates[zone]=tex
	_img=null
	return tex

func _cable(c:CanvasItem,p:Vector2,h:int,fade:float,t:float,tone:Color)->void:
	# A sagging service wire with a broken banner, still carrying two lamps.
	var a:=Vector2.ZERO
	for i in 67:
		var x:=i*4-132
		var q:=(p+Vector2(x,-.0019*x*x)).round()
		var alpha:=fade*(1.-smoothstep(50.,132.,absf(x)))
		if i:c.draw_line(a,q,Color(INK,.53*alpha),1)
		a=q
		if i==24 or i==44:
			var len:=6+(h+i)%13
			var light:=tone if i==24 else Color("ffa055")
			c.draw_rect(Rect2(q,Vector2(1,len)),Color(INK,.59*fade))
			q.y+=len
			var glow:=fade*(.67+.14*sin(1.1*t+h%99+i))
			if Atlas.halo:c.draw_texture_rect(Atlas.halo,Rect2(q-Vector2(18,17),Vector2(36,36)),false,Color(light,.39*glow))
			c.draw_rect(Rect2(q-Vector2(2,0),Vector2(5,7)),Color(INK,.61*fade))
			c.draw_rect(Rect2(q+Vector2(-1,1),Vector2(3,4)),Color(light,glow))
			c.draw_rect(Rect2(q+Vector2(0,2),Vector2(1,3)),Color("fff0ac",glow))
		elif i in [31,32,33]:
			var extent:=9+(h*i)%8
			c.draw_rect(Rect2(q,Vector2(4,extent)),Color(INK,.5*fade))
			c.draw_rect(Rect2(q+Vector2(0,4),Vector2(4,1)),Color(tone,.21*fade))

func paint(c:CanvasItem,center:Vector2,anchors:PackedVector2Array,weights:Dictionary,seed_id:int,t:float,tints:Array)->void:
	for zone:int in weights:
		var strength:=smoothstep(.08,.98,float(weights[zone]))
		if strength<.01:continue
		var delta:=center-anchors[zone]
		var motif:Vector2=LOCATION[zone]-delta*Vector2(.19,.29)
		var gap:=roundi((240.-motif.x)/592.)
		motif.x+=gap*592
		var h:=absi(hash(Vector3i(roundi((delta.x*.41-LOCATION[zone].x+240-(136 if zone%2 else -132))/650.),zone,seed_id)))
		var tint:Color=tints[zone]
		var fade:=strength*(1.-smoothstep(66.,291.,absf(motif.x-240.)))
		if fade>.01:
			var size:=Vector2(WIDTH,HEIGHT)*(.83 if zone in [1,3,6] else 1.)
			var dst:=Rect2((motif-size*.5).round(),size.round())
			c.draw_texture_rect(_plate(zone),dst,false,Color(Color.WHITE.lerp(tint,.56),fade*.36))
		# Keep the wire off the centre of the relief and on a separate plane.
		var wire:Vector2=LOCATION[zone]+Vector2(136 if zone%2 else -132,21)-delta*Vector2(.41,.57)
		wire.x=240.+fposmod(wire.x-240.+325,650)-325
		if zone not in [1,4,7,9,11,12,16] and wire.y>-15 and wire.y<311:
			_cable(c,wire,h,strength*(1.-smoothstep(172.,325.,absf(wire.x-240.))),t,tint)
	# Dust drifts across the light shafts. World origin, never the camera,
	# fixes each grain's phase. Disabling motion freezes all these clocks.
	var pitch:=Vector2(68,52)
	var offset:=center*Vector2(.62,.71)-Vector2(0,10)
	var cell:=Vector2i((offset/pitch).floor())
	for i in 64:
		var xy:=cell+Vector2i(i%8,i/8)
		var n:=absi(hash(Vector3i(xy.x,xy.y,seed_id^3891)))
		if n%3==0:continue
		var a:=n%77+t*(.24+.048*(n%6))
		var q:=(Vector2(xy)*pitch-offset+Vector2(n%65+11*sin(a),n%51+8*cos(a*1.3))).floor()
		var bright:=.23+.18*cos(a*1.9)
		c.draw_rect(Rect2(q,Vector2(1 if n%4 else 2,1)),Color("e9ecbd",bright))
