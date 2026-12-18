extends RefCounted
## Small scale surface geology. Every stamp is attached to one surviving
## substrate. The illuminated tips and wall stains are scenery only.
const Atlas=preload("res://game/world/cavern_atlas.gd")
const INK:=Color("0d172b")
const TONE:=[
	["000000","000000","000000","000000"],
	["18394c","286458","61a673","d2f6a8"], # velvet moss
	["37263b","834948","c98b66","ffdba7"], # sediment
	["513248","98504c","d99658","ffe096"], # sandstone
	["123c38","267355","4eae6a","c3efa0"], # rainforest
	["233654","4c748b","77bdb1","baf4e3"], # limestone
	["442a55","904a65","da7973","ffcd9b"], # coral
	["352854","7c4174","d889a8","ffdaad"], # shelf fungi
	["294365","577fa4","86cbe1","e6fcff"], # rime
	["14284e","305677","498ec5","7cebea"], # abyssal polyps
	["313860","5359aa","6caff7","c1f8ff"], # crystal
	["402038","812944","c24a6c","f8a47d"], # lesions
	["264844","538147","90ac51","d8f877"], # sulphur
	["27284b","544f80","8a83dc","96e7ff"], # magnetite
	["353447","6a4a4d","ae7152","f9af5c"], # machine channels
	["42213b","86243a","e45430","ffce6c"], # incandescent cracks
	["282457","513d90","aa7ee3","efeaff"] # stellar geodes
]
const RES:=56
const VARIANTS:=6
static var _atlas:Texture2D
static var _palettes:Array=[]

static func _stamp(img:Image,x:int,y:int,w:int,h:int,col:Color)->void:
	img.fill_rect(Rect2i(x,y,w,h).intersection(Rect2i(0,0,RES,RES)),col)

static func _trickle(img:Image,p:Array,rng:RandomNumberGenerator,x:int,y:int,length:int,dx:int,slope:int)->void:
	for j in length:
		if j%3==1:x+=rng.randi_range(-1,1)
		if j%4==0:x+=dx
		_stamp(img,x-1,y,3,2,p[0])
		_stamp(img,x,y,1,2,p[2] if j<length-4 else p[1])
		y+=slope

static func _bake(zone:int,v:int,face:bool)->Image:
	var img:=Image.create(RES,RES,false,Image.FORMAT_RGBA8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=zone*5197+v*1531+359
	var p:Array=_palettes[zone]
	var peak:=rng.randi_range(18,34)
	if face:
		# Disturbed mineral strata deep in the slab. Low contrast hairlines
		# and small inlays leave veins of harvestable ore distinguishable.
		var center:=rng.randi_range(22,34)
		for i in range(12,44):
			var y:=center+floori(3*sin((i+v*8)*.17)+.18*(i-28))
			var opacity:=clampf(1.0-absf(i-28)/16.0,.0,1.0)
			if zone==14:
				y=center+(4 if i>27 else 0)
			_stamp(img,i,y,1,2,Color(INK,.53*opacity))
			if zone in [10,13,15,16] or v%3!=0:
				_stamp(img,i,y-1,1,1,Color(p[1],.63*opacity))
			if (i==peak or i==peak+1 or i==peak-1) and v%2==0:
				_stamp(img,i,y-1,1,1,Color(p[2],.6))
		for j in 14:
			var x:=peak+rng.randi_range(-7,7)
			var y:=center+rng.randi_range(-5,7)
			_stamp(img,x,y,rng.randi_range(1,3),1,Color(p[rng.randi_range(0,2)],.46))
		if zone in [1,4,11,12,15]:
			_trickle(img,p,rng,peak,center,11,1,1)
			_trickle(img,p,rng,peak-2,center+2,7,-1,1)
		if zone in [6,9,16]:
			for j in 26:
				var q:=Vector2.from_angle(j*.39)*j*.24
				_stamp(img,peak+roundi(q.x),center+roundi(q.y),2,1,p[1])
		return img
	# The contact strip extends just past the cap to soften the join.
	for j in 32:
		var x:=rng.randi_range(7,43)
		var y:=rng.randi_range(16,23)
		var w:=rng.randi_range(2,6)
		_stamp(img,x,y,w,2,p[0])
		_stamp(img,x,y,w,1,p[1] if j%4 else p[2])
	match zone:
		1,4,11,12:
			for i in 6:
				var x:=rng.randi_range(10,44)
				var h:=rng.randi_range(7,29)
				_trickle(img,p,rng,x,17,h,i%3-1,1)
				for j in range(3,h-1,5):
					var side:=1 if rng.randi()%2 else -1
					var left:=x+side*2
					_stamp(img,left,18+j,4,3,p[0])
					_stamp(img,left+1,18+j,3,2,p[1] if j>10 else p[2])
					_stamp(img,left+1,18+j,1,1,p[3] if i==2 else p[2])
				if zone==11:
					_stamp(img,x,16+h/2,5,4,p[0])
					_stamp(img,x+1,17+h/2,3,2,p[2])
					_stamp(img,x+1,17+h/2,1,1,p[3])
		2,3:
			for j in 12:
				var w:=rng.randi_range(5,15)
				var x:=rng.randi_range(6,49-w)
				var y:=rng.randi_range(14,23)
				_stamp(img,x,y,w,4,p[0])
				_stamp(img,x+1,y,w-2,3,p[1])
				_stamp(img,x+1,y,w-3,1,p[2])
			for j in 18:
				_stamp(img,rng.randi_range(7,45),rng.randi_range(13,23),2,1,p[3] if j==3 else p[2])
		5,8,10,13,16:
			for j in 8:
				var x:=clampi(peak+rng.randi_range(-13,13),10,44)
				var h:=rng.randi_range(6,16)
				var w:=rng.randi_range(2,5)
				var lean:=rng.randi_range(-4,4)
				for k in h:
					var r:=mini(w,1+mini(k,h-k)/2)
					var a:=x+roundi(float(k*lean)/h)
					_stamp(img,a-r,18-k,r*2,1,p[0])
					_stamp(img,a-r+1,18-k,r,1,p[2] if k>h/2 else p[1])
					if r>2:_stamp(img,a+1,18-k,r-2,1,p[1])
					if k>=h-4:_stamp(img,a-1,18-k,1,1,p[3])
			_trickle(img,p,rng,peak,20,10,1,1)
		6,7,9:
			for j in 8:
				var x:=rng.randi_range(10,43)
				var h:=rng.randi_range(3,13)
				var y:=18-h
				_stamp(img,x-1,y,4,h+2,p[0])
				_stamp(img,x,y,1,h,p[2])
				var w:=rng.randi_range(3,6)
				if zone==7:w+=1
				if zone==6:w=3
				_stamp(img,x-w,y,2*w,4,p[0])
				_stamp(img,x-w,y-1,2*w,3,p[1])
				_stamp(img,x-w+1,y-2,2*w-2,3,p[2])
				_stamp(img,x-w+2,y-2,w-1,1,p[3])
				if zone==6:_trickle(img,p,rng,x+1,y+4,5,1,-1)
		14:
			for i in 3:
				var x:=9+i*13
				var y:=16+rng.randi_range(0,3)
				_stamp(img,x,y,12,9,INK)
				_stamp(img,x+1,y+1,10,7,p[1])
				_stamp(img,x+2,y+1,8,2,p[2])
				for k in 3:_stamp(img,x+2+k*3,y+4,2,3,p[0])
				if i==1:_stamp(img,x+2,y+4,2,2,p[3])
		15:
			for i in 5:
				var x:=rng.randi_range(10,42)
				var y:=18
				for k in rng.randi_range(7,24):
					if k%2:x+=rng.randi_range(-1,1)
					_stamp(img,x-2,y,5,1,p[0])
					_stamp(img,x-1,y,3,1,p[1])
					_stamp(img,x,y,1,1,p[3] if k<6 else p[2])
					y+=1
	return img

static func _init_sheet()->void:
	if _atlas:return
	var plate:=Image.create(VARIANTS*2*RES,16*RES,false,Image.FORMAT_RGBA8)
	_palettes.append([])
	for zone in range(1,17):
		var pal:Array[Color]=[]
		for h in TONE[zone]:pal.append(Color(h))
		_palettes.append(pal)
		for i in VARIANTS*2:
			plate.blit_rect(_bake(zone,i%VARIANTS,i>=VARIANTS),Rect2i(0,0,RES,RES),Vector2i(i,zone-1)*RES)
	_atlas=ImageTexture.create_from_image(plate)

static func fragment(c:CanvasItem,at:Vector2,zone:int,h:int,face:bool,flip_y:bool,tint:Color)->void:
	_init_sheet()
	var id:=posmod(h,VARIANTS)+(VARIANTS if face else 0)
	var pos:=at-Vector2(14,19 if flip_y else 9)
	var dst:=Rect2(pos,Vector2(28,-28 if flip_y else 28))
	var src:=Rect2(Vector2(id,zone-1)*RES+Atlas.BIAS,Vector2(RES,RES))
	c.draw_texture_rect_region(_atlas,dst,src,tint)

static func render(c:CanvasItem,b,p:Vector2,t:float)->void:
	if b.cell.y<2 or b.cracked or b.socket or b.kind!="rock":return
	var h:int=b.variation
	var z:int=b.habitat
	var stain:=h%11==0 or (h%4==1 and z in [2,3,10,13,15])
	if stain:
		fragment(c,p+Vector2(10,5),z,h/11,true,false,Color(1,1,1,.49))
	if not b.above and not b.below:return
	var upper:bool=b.above and (not b.below or h%2==0)
	if h%7>2 or (not upper and b.lower_growth==5):return
	var root:=p+Vector2(10,0 if upper else 20)
	var shade:=Color("d4dce3c5") if upper else Color("adb8c6a8")
	fragment(c,root,z,h/7,false,not upper,shade)
	if z in [1,5,7,8,9,10,11,12,13,14,15,16] and Atlas.halo and h%4==1:
		var pulse:=.5+.5*sin(1.7*t+float(h%37))
		var glow:=Color(TONE[z][2])
		c.draw_texture_rect(Atlas.halo,Rect2(root-Vector2(15,11),Vector2(30,22)),false,Color(glow,.11+.12*pulse))
		if pulse>.7:
			c.draw_rect(Rect2(root+Vector2(h%13-6,1 if upper else -1),Vector2(1,.5)),Color(TONE[z][3]))
