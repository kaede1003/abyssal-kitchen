extends RefCounted
## Half-unit pixels, matching the neighbouring grasses. Bake the articulated
## trunk and leaf silhouettes once per palette, with independent ripe fruit.
const WOOD:=28
const TREE:=29
const CURTAIN:=30
const SHADES:=[
	["102c34","195043","31834f","77b850","c1e67a","ff9852"],
	["2f2238","763544","a65839","de9446","ffdf74","ff593d"],
	["102539","135059","217475","46bb9c","94ebe2","ffab50"],
	["1a223c","483568","844e93","bd85c9","ffcee1","ffd958"],
	["1d2545","273f58","4e748d","7dbed9","d3f1ff","98ffda"],
	["2d1d30","6c2842","a3473e","f4743b","ffca67","ffec7b"]
]
static var _sprites:Dictionary={}
static var _colors:Array=[]


static func colors(band:int)->Array:
	if _colors.is_empty():
		for row in SHADES:
			var ramp:Array[Color]=[]
			for swatch in row:ramp.append(Color(swatch))
			_colors.append(ramp)
	return _colors[band]


static func _dab(img:Image,x:int,y:int,w:int,h:int,c:Color)->void:
	var area:=Rect2i(x,y,w,h).intersection(Rect2i(0,0,img.get_width(),img.get_height()))
	if area.has_area():img.fill_rect(area,c)


static func _arc(img:Image,a:Vector2,b:Vector2,width:int,c:Color)->void:
	var n:=ceili(a.distance_to(b))
	for i in n+1:
		var p:=a.lerp(b,i/float(maxi(1,n)))
		_dab(img,roundi(p.x)-width/2,roundi(p.y)-width/2,width,width,c)


static func _crown(img:Image,rng:RandomNumberGenerator,pal:Array,x:int,y:int,rx:int,ry:int)->void:
	# Build scalloped clusters rather than colouring every isolated pixel.
	for j in range(-ry,ry+1,2):
		var r:=roundi(rx*sqrt(maxf(0,1-pow(float(j)/ry,2))))
		var skew:=rng.randi_range(-2,2)
		_dab(img,x-r+skew-1,y+j-1,2*r+3,5,pal[0])
		_dab(img,x-r+skew,y+j-1,2*r+1,3,pal[1] if j>0 else pal[2])
	for i in range(rx*ry/5):
		var a:=rng.randf()*TAU
		var radius:=sqrt(rng.randf())
		var dx:=roundi(radius*cos(a)*rx)
		var dy:=roundi(radius*sin(a)*ry)
		var rank:=clampi(2+roundi(-1.4*dy/ry-.5*dx/rx)+rng.randi_range(-1,0),1,4)
		_dab(img,x+dx-1,y+dy+1,4,2,pal[maxi(0,rank-1)])
		_dab(img,x+dx,y+dy,4,2,pal[rank])
		if i%4==0:_dab(img,x+dx+1,y+dy-1,2,1,pal[mini(4,rank+1)])


static func _bake(form:int,band:int,variant:int)->Texture2D:
	var rng:=RandomNumberGenerator.new()
	rng.seed=2789*form+variant*7253+band
	var pal:=colors(band)
	var tree:=form==TREE
	var hanging:=form>=CURTAIN
	var w:=36 if hanging else (76 if tree else 46)
	var h:=76 if tree else (form-28)*40 if hanging else 36
	var img:=Image.create(w,h,false,Image.FORMAT_RGBA8)
	if hanging:
		for k in 3:
			var length:=h-rng.randi_range(1,8) if k==1 else rng.randi_range(h/2,h-5)
			var x:=w/2+(k-1)*10
			for j in range(0,length,2):
				var px:=x+roundi(sin(j*.12+k+variant)*2.25)
				_dab(img,px-1,j,3,2,pal[0])
				_dab(img,px,j,1,2,pal[2])
				if j%6==0 and rng.randi()%4!=0:
					var side:=1 if j%12==0 else -1
					var reach:=rng.randi_range(3,5)
					for n in reach:
						_dab(img,px+n*side,j+n,2,4,pal[0])
						_dab(img,px+n*side,j+n,1,2,pal[2 if k!=1 else 3])
					_dab(img,px+side,j,1,2,pal[4])
			_dab(img,x-1,length,2,3,pal[3])
		_crown(img,rng,pal,w/2,0,w/2-2,7)
	else:
		var root:=Vector2(w/2,h-3)
		var twist:float=4 if variant%2 else -4
		var joint:=Vector2(w/2+twist,h*.63)
		var wood:=[pal[0],Color("563549"),Color("925142"),Color("cc885a")]
		for j in 6:
			var end:=root+Vector2((j-2.5)*4,-rng.randi_range(0,3))
			_arc(img,root+Vector2(0,-8),end,4,wood[0])
			_arc(img,root+Vector2(0,-8),end,2,wood[2])
		for i in 4:
			var v:=Vector2(-i,0)
			_arc(img,root+v,joint+v,(10 if tree else 7)-2*i,wood[i])
		for k in 5:
			var f:float=(k-2)*.5
			var x:=roundi(w*.5+f*w*.31)
			var y:=roundi(h*(.22+absf(f)*.23))+rng.randi_range(-3,3)
			var pos:=Vector2(x,y)
			_arc(img,joint,pos,6,wood[0])
			_arc(img,joint,pos,3,wood[2])
			_arc(img,joint-Vector2.ONE,pos-Vector2.ONE,1,wood[3])
			_crown(img,rng,pal,x,y,14 if tree else 8,11 if tree else 7)
		_crown(img,rng,pal,w/2,roundi(h*.39),15 if tree else 11,12 if tree else 8)
		if tree:
			for k in 6:
				var y:=h-14-k*3
				_dab(img,w/2+roundi(twist*.45)-3,y,4,1,wood[0])
				_dab(img,w/2+roundi(twist*.45)+2,y-2,1,2,wood[3])
			_crown(img,rng,pal,roundi(w*.31),h-6,7,5)
	return ImageTexture.create_from_image(img)


static func _berry(c:CanvasItem,p:Vector2,pal:Array)->void:
	p=(p*2).round()*.5
	c.draw_rect(Rect2(p-Vector2(1.5,2),Vector2(3,4)),pal[0])
	c.draw_rect(Rect2(p-Vector2(2,1.5),Vector2(4,3)),pal[0])
	c.draw_rect(Rect2(p-Vector2(1.5,1.5),Vector2(3,3)),pal[5].darkened(.36))
	c.draw_rect(Rect2(p-Vector2(1.5,1.5),Vector2(2.5,2)),pal[5])
	c.draw_rect(Rect2(p-Vector2(1,1),Vector2(1,1)),Color("fffaca"))
	c.draw_rect(Rect2(p-Vector2(0,2.5),Vector2(1.5,1)),pal[4])


static func paint(c:CanvasItem,root:Vector2,stem,t:float)->void:
	var form:int=stem.form
	var band:int=stem.band
	var key:=Vector3i(form,band,stem.variation%4)
	if not _sprites.has(key):_sprites[key]=_bake(form,band,key.z)
	var tex:Texture2D=_sprites[key]
	var size:=tex.get_size()*.5
	var hanging:=form>=CURTAIN
	var p:=root-Vector2(size.x*.5,1 if hanging else size.y)
	var sway:float=stem.lean*5+(.55*sin(t*1.7+key.z) if hanging else 0.0)
	if absf(sway)<.3:
		c.draw_texture_rect(tex,Rect2(p,size),false)
	else:
		for y in range(0,tex.get_height(),4):
			var q:=float(y)/tex.get_height()
			var x:=roundf(2*sway*(q if hanging else 1-q))*.5
			c.draw_texture_rect_region(tex,Rect2(p+Vector2(x,y*.5),Vector2(size.x,2)),Rect2(0,y,tex.get_width(),4))
	if stem.meal.is_empty():return
	var pal:=colors(band)
	if hanging:
		_berry(c,root+Vector2(sway*.88,size.y*.88),pal)
		return
	for j in (3 if form==TREE else 2):
		var f:float=[-.28,.24,.035][j]
		var height:float=[.46,.49,.68][j]
		_berry(c,root+Vector2(size.x*f+sway*height,-size.y*height),pal)


static func windfall(c:CanvasItem,p:Vector2,t:float,entry:Dictionary,day:int)->void:
	# The saved pickup exists from the impact frame. Only its presentation
	# bounces; closing and opening a slot cannot mint a second fruit.
	var elapsed:=maxf(0.0,t-float(entry.get("released",0))) if entry.day==day else 2.0
	var u:=minf(1,elapsed/.38)
	var away:float=entry.get("direction",1)
	var height:=float(entry.get("drop",16))
	var dy:=height*(1-u*u)+7.0*4*u*(1-u)
	if elapsed>.38 and elapsed<.70:dy=4.0*sin((elapsed-.38)*PI/.32)
	var at:Vector2=(p+Vector2(away*6*u,6-dy)).snapped(Vector2.ONE*.5)
	var pal:=colors(clampi(entry.get("band",0),0,SHADES.size()-1))
	c.draw_rect(Rect2(p+Vector2(away*6*u-4,8),Vector2(8,1.5)),Color("10142897"))
	preload("res://game/world/warden_stage.gd").halo(c,at,10.5,pal[5],.36)
	c.draw_set_transform(at,0,Vector2(1.8,1.8))
	_berry(c,Vector2.ZERO,pal)
	c.draw_rect(Rect2(1,-3,2,1),pal[3])
	c.draw_rect(Rect2(2,-3.5,1,.5),pal[4])
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	var spark:=fposmod(t*1.7,1.0)
	var xy:Vector2=at+Vector2(-4,-3-5*spark)
	var sa:=1.0-spark
	c.draw_line(xy-Vector2(1.5,0),xy+Vector2(1.5,0),Color("ffedaa",sa*.8),0.8)
	c.draw_line(xy-Vector2(0,1.5),xy+Vector2(0,1.5),Color("ffedaa",sa*.8),0.8)
	c.draw_rect(Rect2(xy-Vector2(.5,.5),Vector2(1,1)),Color("fffdf0",sa))
