extends RefCounted
## The luminous parts of the harvest move with the live plant. The shallow
## reliefs in rock are a second layer, clipped to the surviving stone face.
const Atlas=preload("res://game/world/cavern_atlas.gd")
const GLOW:=[
	Color.WHITE,Color("8afbe1"),Color("ffbf70"),Color("ffd883"),Color("86ffd4"),
	Color("5cf6f1"),Color("ff967b"),Color("ff99de"),Color("bef3ff"),
	Color("68e8ff"),Color("c7a4ff"),Color("ff7897"),Color("c9ef6a"),
	Color("67deff"),Color("ffbf78"),Color("ff8c45"),Color("bb9bff"),
]
const LEAF:=[
	Color.WHITE,Color("4baf74"),Color("be7a56"),Color("df9047"),Color("55aa64"),
	Color("4b989f"),Color("d06779"),Color("ad62b0"),Color("72b3d2"),
	Color("3076ac"),Color("7c6bc5"),Color("ab3c68"),Color("719241"),
	Color("606bb0"),Color("b77046"),Color("c34334"),Color("8861cc")
]
static var _stamps:Dictionary={}
const DARK:=Color("10172c")


static func halo(c:CanvasItem,where:Vector2,span:Vector2,tint:Color,amount:float)->void:
	if Atlas.halo and amount>.001:
		c.draw_texture_rect(Atlas.halo,Rect2(where-span,span*2),false,Color(tint,amount))


## A bloom remains dim beside the ship and catches more light in the dark.
## Its shape, colour, fruit and removal are owned by the original plant.
static func plant(c:CanvasItem,root:Vector2,stem,t:float)->void:
	var id:int=stem.form
	var code:int=stem.variation
	var zone:int=stem.habitat
	if id<8 or not zone:return
	var wet:=id in [18,19]
	var flower:=id>=8 and id<12
	var cap:=id>=12 and id<16
	var pearl:=id in [20,22,26]
	var fruit:bool=not stem.meal.is_empty()
	if not flower and not cap and not wet and not pearl and not fruit and (id<30 or code%6!=0):return
	if wet and code%3!=1:return
	var light:Color=GLOW[zone]
	var offset:=Vector2.ZERO
	if flower:
		light=light.lerp(Color("ff9968"),.75)
		offset=Vector2(1.5,-13)
	elif cap:
		light=light.lerp(Color("ffc171"),.50)
		offset=Vector2(-3.0,-9.5)
	elif wet:
		offset=Vector2(0,-10)
	elif id>=30:
		offset=Vector2(0,stem.height*.88 if fruit else stem.height*.63)
	elif id>=28:
		offset=Vector2(-1,-stem.height*.56)
		light=light.lerp(Color("ffad54"),.36)
	else:
		offset=Vector2(0,stem.height*.78)
	offset.x+=roundf(stem.lean*8)*.5
	var pos:=root+offset
	var pulse:=.5+.5*sin(t*1.66+code%59)
	var strength:=.63 if not fruit and not pearl else .92
	halo(c,pos,Vector2(24,21),light,(.205+.09*pulse)*strength)
	halo(c,pos,Vector2(9,7),light,(.26+.13*pulse)*strength)
	if cap or flower:
		var edge:=-3.0 if flower else 1.0
		halo(c,root+Vector2(edge,1),Vector2(14,5),light,.29*strength)
	if code%3!=0 and not pearl:return
	# Two grains of slow, drifting pollen; the brighter migrates first.
	for i in 2:
		var phase:=fposmod(t*.23+code*.17+i*.53,1.0)
		var dust:=(pos+Vector2(6.5*sin(phase*3.9+i*3.4+code%47),-3-9.5*phase)).snapped(Vector2.ONE*.5)
		var a:=sin(phase*PI)*.72
		halo(c,dust,Vector2(4,4),light,.32*a)
		c.draw_rect(Rect2(dust,Vector2(1,.75)),Color(light.lerp(Color("ffffdf"),.65),a))


static func _paint(img:Image,x:int,y:int,w:int,h:int,col:Color)->void:
	var box:=Rect2i(x,y,w,h).intersection(Rect2i(0,0,40,40))
	if box.has_area():img.fill_rect(box,col)


static func _line(img:Image,a:Vector2,b:Vector2,r:int,col:Color)->void:
	var count:=maxi(1,ceili(a.distance_to(b)))
	for i in count+1:
		var p:=a.lerp(b,float(i)/count).round()
		_paint(img,p.x-r/2,p.y-r/2,r,r,col)


static func _rind(img:Image,x:int,y:int,w:int,h:int,pal:Array)->void:
	# Stepped shelf caps seen edge-on under the moss.
	for k in range(-h,3):
		var r:=maxi(1,w-roundi(absf(k)*absf(k)*w/(h*h+5)))
		_paint(img,x-r-1,y+k,2*r+2,2,pal[0])
		_paint(img,x-r,y+k,2*r,1,pal[1 if k>0 else (3 if k<=-h+2 else 2)])
	_paint(img,x-w+2,y-1,w,1,pal[4])
	_paint(img,x-w+3,y-2,3,1,pal[5])
	for dx in range(-w+2,w-1,3):
		_paint(img,x+dx,y+1,1,1,pal[3])


static func _frond(img:Image,rng:RandomNumberGenerator,pal:Array,x:int,start:int,length:int,drift:int)->void:
	for i in length:
		var step:=roundi(1.75*sin(i*.26+start)+float(i*drift)/length)
		var here:=x+step
		_paint(img,here-1,start+i,3,2,pal[0])
		_paint(img,here,start+i,1,1,pal[1] if i>length*.7 else pal[2])
		if i%6==2:
			var side:=-1 if i%12==2 else 1
			var span:=rng.randi_range(3,6)
			for k in span:
				var n:=k+start+i
				var w:=2 if k==span-1 else 4
				_paint(img,here+side*k-1,n,w,3,pal[0])
				_paint(img,here+side*k,n,w-1,2,pal[2] if side>0 else pal[1])
				_paint(img,here+side*k,n,1,1,pal[3])
			if i<9:_paint(img,here-side*2,start+i,2,2,pal[4])


static func _bake(zone:int,key:int)->Texture2D:
	var img:=Image.create(40,40,false,Image.FORMAT_RGBA8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=key*1009+zone*9181
	var tone:Color=LEAF[zone]
	var pearl:Color=GLOW[zone]
	var pal:=[DARK,DARK.lerp(tone,.29),DARK.lerp(tone,.62),tone,pearl,pearl.lerp(Color("fffbd8"),.71)]
	match zone:
		1,4,12:
			for i in 4:
				var x:=6+i*8+rng.randi_range(-2,1)
				_frond(img,rng,pal,x,4,rng.randi_range(9,28),rng.randi_range(-5,5))
			for i in 10:
				var x:=rng.randi_range(5,32)
				var y:=rng.randi_range(1,8)
				var w:=rng.randi_range(3,6)
				_paint(img,x-w,y,w*2,4,pal[0])
				_paint(img,x-w,y-1,w*2,3,pal[1])
				_paint(img,x-w+2,y-1,w,1,pal[3])
		2,3:
			# A spiral fossil with the ridges growing farther apart.
			var center:=Vector2(rng.randi_range(14,23),16)
			for i in 188:
				var a:float=i*.066
				var v:=Vector2(cos(a),sin(a)*.85)
				var p:Vector2=(center+v*(2.2+i*.054)).round()
				_paint(img,p.x-1,p.y,4,4,pal[0])
				_paint(img,p.x-1,p.y,3,2,pal[1])
				_paint(img,p.x-1,p.y-1,2,1,pal[3] if i%12<3 else pal[2])
			for i in 7:
				var x:=rng.randi_range(4,28)
				_paint(img,x,rng.randi_range(28,33),rng.randi_range(2,8),1,pal[1])
		5,6,7,9:
			for i in 3:
				_frond(img,rng,pal,11+i*8,2,13+i*5,rng.randi_range(-4,4))
			_rind(img,11,11+key*2,6+key,5,pal)
			if key!=2:_rind(img,22,19+key,7,4,pal)
			if key!=1:_rind(img,28,8+key*2,5,4,pal)
		8,10,13,16:
			for i in 6:
				var x:=6+i*5
				var held:=rng.randi_range(8,28)
				var lean:=rng.randi_range(-4,4)
				for j in held:
					var u:=roundi(x+float(lean*j)/held)
					var w:=maxi(1,mini(3,(held-j)/3))
					_paint(img,u-w-1,j,w*2+2,1,pal[0])
					_paint(img,u-w,j,w*2,1,pal[1])
					_paint(img,u-w,j,w,1,pal[2] if j<held*.68 else pal[3])
					if j>3 and j<held*.5:_paint(img,u-w,j,1,1,pal[4])
					if j==held-2:_paint(img,u,j,2,1,pal[5])
		11,15:
			for i in 3:
				var tip:=Vector2(12+7*i,3)
				for j in 6:
					var end:Vector2=tip+Vector2(rng.randi_range(-6,6),rng.randi_range(2,6))
					_line(img,tip,end,5,pal[0])
					_line(img,tip,end,3,pal[1])
					_line(img,tip,end,1,pal[2] if j>3 else pal[3])
					if j==1:_paint(img,end.x-1,end.y-1,2,2,pal[4])
					tip=end
		14:
			for i in 3:
				var x:=6+i*10
				var y:=rng.randi_range(8,25)
				_paint(img,x-1,0,5,y,pal[0])
				_paint(img,x,0,3,y,pal[1])
				_paint(img,x,0,1,y,pal[3])
				_paint(img,x-3,y,9,5,pal[0])
				_paint(img,x-2,y+1,7,1,pal[2])
				_paint(img,x-1,y+2,4,1,pal[4 if i==1 else 1])
	return ImageTexture.create_from_image(img)


static func motif(c:CanvasItem,b,at:Vector2,theme:int,district:int,t:float)->void:
	if b.kind!="rock" or b.cell.y<=1 or b.socket or b.cracked:return
	if not (b.above or b.left or b.right or b.below):return
	var n:int=b.variation
	var zone:int=b.habitat
	if district>0 and theme:
		var cover:=preload("res://game/world/cavern_sculpt.gd").local_weight(b.cell.y,district)
		if (n/17)%100<12+cover*72:zone=theme
	# A single piece of stone is distinct at the end of a terrace.
	# Keep fossil whorls rare, and never repeat the stamp on both
	# halves of a two-cell seam.
	var pick:=absi(hash(Vector3i(b.cell.x,b.cell.y,district+7499)))
	var limit:int=93 if zone in [2,3] else (73 if zone in [5,6,7,9,14] else 78)
	if pick%100<limit:return
	for other:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.UP]:
		var q:Vector2i=b.cell+other
		if absi(hash(Vector3i(q.x,q.y,district+7499)))%100>=pick%100:return
	var under:bool=b.below and not b.above
	if under and zone in [1,4,12] and b.lower_growth>=0:return
	var key:=Vector2i(zone,(n>>9)%4)
	if not _stamps.has(key):_stamps[key]=_bake(zone,key.y)
	var x:=1 if (n>>13)%2 else -1
	var y:=-1 if under else 1
	var flip:bool=not b.above and not b.below
	if flip:y=1 if b.left else -1
	var tint:=Color("dce7ffca") if b.above else Color("c5d7e4b0")
	if zone in [2,3]:tint.a*=.64
	c.draw_texture_rect(_stamps[key],Rect2(at,Vector2(x*20,y*20)),false,tint,flip)
	if zone in [5,6,7,9,10,11,14,15,16]:
		var phase:=.5+.5*cos(t*1.6+n%37)
		halo(c,at+Vector2(10,8),Vector2(19,15),GLOW[zone],.065+.056*phase)
