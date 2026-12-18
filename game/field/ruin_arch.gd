extends RefCounted
## A recessed niche behind each original relief. The carved crest is part
## of the distant stone and has no collision. Cables and plants on the
## exposed corners are rendered separately, only while a real rib remains.
const Bloom=preload("res://game/world/cavern_bloom.gd")
const COLORS:=[
	["11172b","243249","6d493b","bc773e","ffce6e","81efec"],
	["101e2b","183637","306661","589479","b8e19e","6afeda"],
	["22152b","3b2437","7f3133","c06943","f5bf60","ff7438"],
	["111328","28264d","4d5380","8589ba","c9dbff","61deff"]
]
const ORIGIN:=Vector2(168,118)
static var _plates:Dictionary={}
var _image:Image
var _pal:Array[Color]=[]


func _dot(pos:Vector2,w:int,h:int,grade:int)->void:
	var at:=Vector2i((ORIGIN+pos).round())-Vector2i(w/2,h/2)
	var r:=Rect2i(at,Vector2i(w,h)).intersection(Rect2i(0,0,336,236))
	if r.has_area():_image.fill_rect(r,_pal[grade])


func _line(a:Vector2,b:Vector2,size:int,grade:int)->void:
	var n:=maxi(1,roundi(maxf(absf(a.x-b.x),absf(a.y-b.y))))
	for i in n+1:_dot(a.lerp(b,float(i)/n),size,size,grade)


func _arch(r:float,w:int,tone:int,start:float,end:float,scale:float=1.0)->void:
	var count:=ceili(absf(end-start)*r*1.4)
	for i in count+1:
		var a:=lerpf(start,end,float(i)/count)
		_dot(Vector2(cos(a)*scale,sin(a))*r,w,w,tone)


func _facet(at:Vector2,dx:int,dy:int,tone:int)->void:
	for j in range(-dy,dy+1):
		var w:=maxi(1,roundi(dx*(1-absf(j)/dy)))
		_dot(at+Vector2(0,j),2*w+2,1,0)
		_dot(at+Vector2(0,j),w*2,1,tone)
		if w>1:_dot(at+Vector2(-w*.5,j),w-1,1,mini(4,tone+1))


func _crest(culture:int)->void:
	for plane in [[111,10,0],[111,6,1],[112,2,2],[105,3,0],[104,1,3]]:
		_arch(plane[0],plane[1],plane[2],-PI*1.11,PI*.11,1.11)
	for side in [-1,1]:
		var post:=Vector2(side*116,20)
		_line(post,post+Vector2(0,47),8,0)
		_line(post,post+Vector2(0,46),4,2)
		_line(post+Vector2(side,0),post+Vector2(side,45),1,3)
		_facet(post+Vector2(0,45),7,13,2)
		_dot(post+Vector2(0,45),3,5,5)
	match culture:
		0:
			# Orbit scales and split radial brass ribs.
			for i in range(-9,10):
				var angle:=i*PI/18
				var v:=Vector2(1.11*sin(angle),-cos(angle))
				var a:=v*91
				var b:=v*(111 if i%3 else 117)
				_line(a,b,8 if i%3==0 else 3,0)
				_line(a,b,4 if i%3==0 else 1,3)
				if i%3==0:
					_facet(v*103,6,9,2)
					_dot(v*103,3,4,5)
			for r in [87,92,97]:
				_arch(r,2,2 if r!=92 else 4,-PI,0,1.11)
		1:
			# Palmettes cut towards the centre like a pair of folded fronds.
			for side in [-1,1]:
				for k in 6:
					var angle:=k*.225+.45
					var v:=Vector2(sin(angle)*side,-cos(angle))
					var along:=Vector2(v.y*side,-v.x*side)
					var base:=v*82
					var tip:=v*109+along*9
					for i in 26:
						var w:=1+roundi(sin(i*PI/25)*8)
						var center:=base.lerp(tip,i/25.)+along*sin(i*PI/25)*4
						_dot(center,w+4,w+4,0)
						_dot(center,w,w,2)
						_dot(center+Vector2(-1,-1),1,1,3)
					_line(base+v*4,tip,1,3)
					_dot(tip,2,2,4)
				_line(Vector2(side*125,-24),Vector2(side*125,16),2,3)
				_facet(Vector2(side*125,18),4,8,3)
		2:
			# Rope and woven triangular offerings.
			for side in [-1,1]:
				var previous:=Vector2(0,-108)
				for i in range(1,136):
					var v:=Vector2(i*side,-108+38*sin(i*PI/146.)+i*.24)
					_line(previous,v,7,0)
					_line(previous,v,4,2)
					_line(previous-Vector2.UP,v-Vector2.UP,1,4 if i%7<4 else 3)
					previous=v
					if i in [71,94,117]:
						var d:=25+(i%3)*8
						_line(v,v+Vector2(0,d),3,2)
						_facet(v+Vector2(0,d),7,13,2)
						_dot(v+Vector2(0,d),4,4,4)
						_line(v+Vector2(0,d+12),v+Vector2(0,d+21),3,3)
		3:
			# Narrow lancet windows set into the sides of a cold shrine.
			for side in [-1,1]:
				for k in 2:
					var x:int=side*(94+k*20)
					var high:=-73+k*28
					var bottom:=47-k*10
					for y in range(high,bottom):
						var half:=mini(8,1+(y-high)/3)
						_dot(Vector2(x,y),half*2+4,1,0)
						_dot(Vector2(x,y),half*2,1,2)
						if half>3:_dot(Vector2(x,y),half*2-5,1,1)
					_line(Vector2(x,high+10),Vector2(x,bottom),1,3)
					_facet(Vector2(x,high+22),5,11,2)
					_dot(Vector2(x,high+22),2,6,5)
					_dot(Vector2(x,high+22),6,2,5)


func _bake(style:int)->Texture2D:
	_image=Image.create(336,236,false,Image.FORMAT_RGBA8)
	for hex in COLORS[style]:_pal.append(Color(hex))
	_crest(style)
	return ImageTexture.create_from_image(_image)


static func recess(c:CanvasItem,p:Vector2,size:Vector2,center:Vector2,u:int,t:float,lit:bool)->void:
	if not _plates.has(u):_plates[u]=new()._bake(u)
	var light:=Color(COLORS[u][5])
	var hue:=Color(COLORS[u][4])
	var amount:=.19 if lit else .107
	var scale:=minf(1.0,size.y/134.0)
	var half:=ORIGIN*.5*scale
	Bloom.halo(c,center+Vector2(1,8),Vector2(118,73)*scale,Color("03071b"),.77)
	c.draw_texture_rect(_plates[u],Rect2((center-half).round(),(half*2).round()),false,Color("abb4c3bc"))
	Bloom.halo(c,center+Vector2(0,-16),Vector2(87,60)*scale,light,amount)
	for side in [-1,1]:
		var lamp:=p+Vector2(30 if side<0 else size.x-30,50)
		var f:=.055+.024*cos(t*1.7+side)
		Bloom.halo(c,lamp+Vector2(-side*13,12),Vector2(52,71),hue,f)
		# Bounce beneath the lantern's pool, well behind the active floor.
		var spot:=Vector2(lamp.x-side*9,p.y+size.y-6)
		Bloom.halo(c,spot,Vector2(40,11),light,.135+f)


static func shoulder(c:CanvasItem,q:Vector2,u:int,zone:int,h:int,side:int,above:bool)->void:
	# Three overlapping stone lobes on the lamp-side cornice. Limit the
	# entire hanging detail to its single surviving roof tile.
	var stone:Color=Bloom.LEAF[zone]
	var light:=Color(COLORS[u][4])
	var ink:=Color(COLORS[u][0])
	var w:=10+h%8
	var base:=q+Vector2(1 if side<0 else 19,2 if above else 15)
	for j in w:
		var v:=base+Vector2(-side*j,roundf(sin(j*.5+h%15)))
		var rise:=roundf(.5+5.5*sin(j*PI/w)+.8*sin(j*1.32))
		var y:=roundf(5*sin(j*PI/w))
		if rise<=0:continue
		c.draw_rect(Rect2(v,Vector2(1,rise+1.5)),ink)
		c.draw_rect(Rect2(v,Vector2(1,rise)),stone.darkened(.59))
		c.draw_rect(Rect2(v,Vector2(1,1)),stone.darkened(.29))
		if j%5==3:
			c.draw_rect(Rect2(v+Vector2(0,y),Vector2(1,.5)),light.darkened(.15))
