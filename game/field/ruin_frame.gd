extends RefCounted
## Dress surviving load-bearing cells as continuous beams and stiles. Geometry
## is sampled in world space so a missing section reveals chips and end grain
## without stretching its neighbours or leaving a painted-over doorway.
const Rock=preload("res://game/world/cavern_atlas.gd")
const INK:=Color("101226")
const SHADE:=Color("0b122782")
const LAMPS:=[Color("ffab52"),Color("75e8c9"),Color("ff9354"),Color("81bcfc")]
const SETS:=[
	["1d2336","323950","444e65","657687","94a3ad","76413a","c97643","ffd070"],
	["1b2b39","2a424d","3a5860","56797a","89aa93","736849","b69857","ebcf85"],
	["291d31","452637","62383e","895342","ac774f","84422f","ca8045","fac66b"],
	["201e36","36314b","494264","645982","9387aa","57475d","a78774","f6d8a2"]
]
const FRAME:=["wall","column","beam"]
static var _tones:Array=[]
static var _texture:Texture2D

static func _bake()->void:
	if _texture:return
	# The horizontal member and the strut share a longitudinal grain. Sample
	# consecutive sections of this long plate instead of restarting per tile.
	var img:=Image.create(40*4,800,false,Image.FORMAT_RGBA8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=52811
	for u in 4:
		var p:Array[Color]=[]
		for html in SETS[u]:p.append(Color(html))
		_tones.append(p)
		var ox:=40*u
		for x in 40:
			var stripe:=1
			if x in [0,1,38,39,9,29]:stripe=0
			elif x in [3,7,10,14,31,35]:stripe=3
			elif x in [4,5,6,8,11,12,13,15,16,17,18,19,20,30,32,33]:stripe=2
			var bend:=.50+.50*cos((x-13)*.115)
			var lit:=p[stripe].lerp(p[2] if x<26 else p[1],.32 if stripe>0 else .15)
			if stripe>0:lit=lit.lerp(p[4],.14*bend)
			img.fill_rect(Rect2i(ox+x,0,1,800),lit)
		# Narrow glints in different shades follow the longitudinal grain.
		for k in 490:
			var x:=rng.randi_range(3,36)
			var y:=rng.randi_range(0,778)
			var tone:=img.get_pixel(ox+x,y)
			var pick:=p[4] if k%5<2 else p[0]
			img.fill_rect(Rect2i(ox+x,y,1,rng.randi_range(2,18)),tone.lerp(pick,rng.randf_range(.04,.17)))
		for s in 210:
			var y:=rng.randi_range(2,770)
			var x:=rng.randi_range(2,36)
			var k:=rng.randi_range(2,18)
			var w:=1 if u==2 else rng.randi_range(1,2)
			var ink:=img.get_pixel(ox+x,y).lerp(p[0] if s%3!=0 else p[4],.16)
			img.fill_rect(Rect2i(ox+x,y,w,k),ink)
			if u==2 and s%4==0:
				img.fill_rect(Rect2i(ox+x+1,y+k,1,5),ink)
		for j in 17:
			var x:=rng.randi_range(9,18)
			var y:=rng.randi_range(8,754)
			if u==0:
				img.fill_rect(Rect2i(ox+13,y,13,8),p[1])
				for k in 3:
					img.fill_rect(Rect2i(ox+14,y+k*3,11,2),p[3])
					img.fill_rect(Rect2i(ox+14,y+k*3,11,1),INK)
			elif u==2:
				for k in 13:
					var off:=mini(k,12-k)/2
					img.set_pixel(ox+x-off,y+k,p[1])
					img.set_pixel(ox+x+off,y+k,p[3])
			else:
				for k in 13:
					x+=rng.randi_range(0,1)
					img.fill_rect(Rect2i(ox+x,y+k,2,1),p[1])
					if k%3:img.set_pixel(ox+x+2,y+k,p[3])
		for j in 88:
			var y:=rng.randi_range(0,797)
			var x:=rng.randi_range(2,35)
			img.fill_rect(Rect2i(ox+x,y,2,1),p[3 if j%3 else 1])
		for x in [0,39]:
			img.fill_rect(Rect2i(ox+x,0,1,800),INK)
	_texture=ImageTexture.create_from_image(img)

static func _recessed(c:CanvasItem,p:Vector2,pal:Array,u:int,h:int)->void:
	# Insets vary by construction technique. A single knot or chisel
	# scar ties the high and low tones together across the seam.
	if u==0:
		_box(c,p,5,4,10,9,INK)
		for j in 3:
			_box(c,p,6,5+j*2.5,8,1,pal[3])
			_box(c,p,6,6+j*2.5,5,.5,pal[2])
	elif u==1:
		for j in 9:
			var x:=7+floori(j*.7)
			_box(c,p,x,j+4,1,1,pal[0])
			_box(c,p,x-1,j+4,1,1,pal[3])
		_box(c,p,8,8,2,1,pal[0])
		_box(c,p,7,9,2,1,pal[0])
	elif u==2:
		for j in 13:
			var rise:=floori((j+posmod(h,2))*.32)
			_box(c,p,j+3,9-rise,1,3,INK)
			_box(c,p,j+3,9-rise,1,1,pal[6])
			_box(c,p,j+3,10-rise,1,1,pal[5])
			_box(c,p,j+3,12-rise,1,1,pal[5])
		_box(c,p,14,5,2,.5,pal[7])
	else:
		_box(c,p,7,6,6,5,pal[4])
		_box(c,p,8,5,4,7,pal[4])
		_box(c,p,8,7,2,2,INK)
		_box(c,p,11,7,1,2,INK)
		_box(c,p,10,10,1,2,pal[2])

static func has_frame(mine,cell:Vector2i)->bool:
	return mine.tile(cell.x,cell.y)=="site_wall" and mine.sites.pieces.get(cell,{}).get("kind","") in FRAME

static func _box(c:CanvasItem,p:Vector2,x:float,y:float,w:float,h:float,ink:Color)->void:
	c.draw_rect(Rect2(p+Vector2(x,y),Vector2(w,h)),ink)

static func _collar(c:CanvasItem,p:Vector2,y:int,pal:Array,u:int)->void:
	_box(c,p,-1,y,22,5,INK)
	_box(c,p,-.5,y+.5,21,3.5,pal[5])
	_box(c,p,0,y+.5,18,1,pal[6])
	_box(c,p,2,y+.5,6,.5,pal[7])
	_box(c,p,17,y+1,2,2,pal[6])
	for x in [2,16]:
		_box(c,p,x,y+1.5,2,2,INK)
		_box(c,p,x+.5,y+1.5,1,1,pal[7])
	if u==2:
		for x in range(5,16,3):
			_box(c,p,x,y+2,1,1.5,pal[6])
			_box(c,p,x+1,y+1,1,1.5,pal[7])

static func _brace(c:CanvasItem,p:Vector2,side:int,pal:Array)->void:
	# Corbels support the overhang and leave a splayed corner.
	for k in 8:
		var width:=float(9-k)
		var x:float=19 if side>0 else 1-width
		_box(c,p,x,k,width,1,INK)
		_box(c,p,x+1,k,width-1,1,pal[2 if k<4 else 1])
		_box(c,p,x+width-1 if side>0 else x,k,1,1,pal[5])
		if k<6:_box(c,p,x+width-2 if side>0 else x+1,k,1,1,pal[6])

static func _inlay(c:CanvasItem,p:Vector2,pal:Array,u:int)->void:
	var a:=p+Vector2(10,10)
	for k in range(-7,8):
		var w:=7-absi(k)
		_box(c,a,-w,k,2*w+1,1,INK)
		if w>0:_box(c,a,1-w,k,w*2-1,1,pal[6] if k<0 else pal[5])
		if w>1:_box(c,a,2-w,k,w*2-3,1,pal[1])
		if w>3:_box(c,a,4-w,k,w*2-7,1,LAMPS[u].darkened(.16 if k<0 else .47))
	_box(c,a,-1,-1.5,1.5,2,pal[7])
	_box(c,a,-.5,-1,1,1,Color.WHITE)

static func _worn(c:CanvasItem,p:Vector2,x:int,side:int,pal:Array,h:int)->void:
	for i in 7:
		var y:=((h>>(i*3))%18)
		var w:=1+(h>>(i+5))%3
		_box(c,p,x if side>0 else x-w,y,w,1.5,INK)
		_box(c,p,x if side>0 else x-w,y+1.5,w,.5,pal[3])

static func paint(c:CanvasItem,mine,cell:Vector2i,p:Vector2,kind:String,u:int)->void:
	_bake()
	var pal:Array=_tones[u]
	var n:=has_frame(mine,cell+Vector2i.UP)
	var e:=has_frame(mine,cell+Vector2i.RIGHT)
	var s:=has_frame(mine,cell+Vector2i.DOWN)
	var w:=has_frame(mine,cell+Vector2i.LEFT)
	var beam:=kind=="beam" or (not (n or s) and (e or w))
	var hanger:=suspended(mine,cell)
	if hanger:beam=false
	var h:=absi(hash(Vector3i(cell.x,cell.y,mine.seed_id)))
	var row:=posmod((cell.x if beam else cell.y),20)
	var src:=Rect2(Vector2(u*40,row*40)+Rock.BIAS,Vector2(40,40))
	var glow:=Rock.TERRAIN[1]
	if mine._art and mine._art.has_method("_vertex_tint"):
		glow=mine._art._vertex_tint(cell)
	var tint:=Color.WHITE.lerp(glow,.23)
	# A through beam has an uninterrupted underside. Vertical pieces share
	# their end colours and only receive collars at actual joints.
	c.draw_texture_rect_region(_texture,Rect2(p,Vector2(20,20)),src,tint,beam,true)
	if hanger:
		# A carved weight hangs from the back wall. The vertical grain and
		# channel are continuous along its body, even across two colliders.
		_box(c,p,0,0,1.5,20,pal[0])
		_box(c,p,18.5,0,1.5,20,pal[0])
		for j in [2,17]:
			_box(c,p,j,0,.5,20,pal[4])
			_box(c,p,j+.5,0,.5,20,pal[1])
		if not n:
			_box(c,p,1,-1,18,3,pal[0])
			_box(c,p,2,-.5,16,1,pal[5])
			_box(c,p,3,-.5,14,.5,pal[6])
			_inlay(c,p,pal,u)
		else:
			_box(c,p,8,-2,4,11,pal[0])
			_box(c,p,9,-2,2,10,pal[5])
			_box(c,p,9,-2,.5,9,pal[6])
			for j in 4:
				_box(c,p,4+j,3+j,1.5,2,pal[6])
				_box(c,p,14.5-j,3+j,1.5,2,pal[6])
		if not s:
			_box(c,p,1,17,18,3,pal[0])
			_box(c,p,2,17,16,1.5,pal[5])
			_box(c,p,3,17,14,.5,pal[6])
			for j in [4,9,14]:
				var drop:=3 if j!=9 else 6
				_box(c,p,j,19,2,drop,pal[0])
				_box(c,p,j,19,1,drop-1,pal[6])
				_box(c,p,j-.5,18,2,.5,pal[7])
		return
	if beam:
		_box(c,p,0,17,20,3,SHADE)
		_box(c,p,0,2,20,1,pal[3])
		if not n and mine.solid(cell.x,cell.y-1):_box(c,p,0,0,20,5,SHADE)
		if not w:
			_box(c,p,0,0,2,20,INK)
			_worn(c,p,0,1,pal,h)
		if not e:
			_box(c,p,18,0,2,20,INK)
			_worn(c,p,20,-1,pal,h)
		if not (s or e or w):
			_key(c,p,pal,u)
		if s:
			for x in [2,15]:
				var side:=-1 if x==2 else 1
				if not has_frame(mine,cell+Vector2i(side,0)) and mine.solid(cell.x+side,cell.y):continue
				_box(c,p,x,1,3,18,INK)
				_box(c,p,x+.5,1,2,17,pal[5])
				_box(c,p,x+.5,1,1,16,pal[6])
				for y in [3,14]:_box(c,p,x+1,y,1,1,pal[7])
		if s and not has_frame(mine,cell+Vector2i.DOWN*2):_inlay(c,p,pal,u)
		return
	if not n or mine.sites.pieces.get(cell+Vector2i.UP,{}).get("kind","")=="beam":
		_collar(c,p,0,pal,u)
		for side in [-1,1]:
			if has_frame(mine,cell+Vector2i(side,-1)) and not mine.solid(cell.x+side,cell.y):
				_brace(c,p,side,pal)
	if not s:
		_collar(c,p,15,pal,u)
		if mine.solid(cell.x,cell.y+1):
			_box(c,p,-2,18,24,2,INK)
			_box(c,p,-1,18,22,1,pal[3])
			_box(c,p,-1,20,22,1,SHADE)
		elif not n:_inlay(c,p,pal,u)
	elif h%5==1 and n and not (w or e):
		_box(c,p,1,10,18,1,pal[0])
		_box(c,p,3,11,13,1,pal[3])
	if not w and h%4==2:_worn(c,p,0,1,pal,h)
	if not e and h%3==2:_worn(c,p,20,-1,pal,h>>1)
	if n and s and kind=="column":
		if not has_frame(mine,cell+Vector2i.UP*2):_inlay(c,p,pal,u)
		elif h%4==0:_recessed(c,p,pal,u,h)
	if w or e:
		# A join between adjacent uprights has recessed mortar, not a
		# pair of independent heavy dark outlines.
		_box(c,p,0 if w else 18,0,2,20,Color(pal[1],.84))


## The two interactive blocks behind the lamp were previously drawn as a
## disconnected horizontal beam over a freestanding column. The original
## part metadata identifies the hanger even after half of it was dug out.
static func suspended(mine,cell:Vector2i)->bool:
	if not has_frame(mine,cell):return false
	var part:Dictionary=mine.sites.pieces[cell]
	var room:Dictionary=mine.sites.rooms[part.which]
	if room.micro or room.mode!="lamps":return false
	var local:=cell-Vector2i(room.origin)
	return local.x==2*room.dir and local.y in [2,3]


static func anchor(c:CanvasItem,mine,cell:Vector2i,p:Vector2,u:int)->void:
	if not suspended(mine,cell) or suspended(mine,cell+Vector2i.UP):return
	var pal:Array=_tones[u]
	var span:=6
	for i in [1,2,3]:
		if has_frame(mine,cell+Vector2i.UP*i):
			span=i*20-20
			break
	# A short bronze peg on the rear wall takes over when the lintel
	# has been dug away. The rope is scenery, never a phantom collider.
	if span==6:
		_box(c,p,2,-8,16,4,pal[0])
		_box(c,p,3,-7,14,2,pal[3])
	for x in [4,15]:
		_box(c,p,x-1,-span,2.5,span,INK)
		_box(c,p,x,-span,1,span,pal[5])
		for y in range(-span,0,3):
			_box(c,p,x-.5,y,1,1.5,pal[6])
			_box(c,p,x,y-1,.5,1,pal[4])
		for y in [-span,-1]:
			_box(c,p,x-2,y-1,4.5,3.5,pal[0])
			_box(c,p,x-1.5,y-.5,3.5,2,pal[5])
			_box(c,p,x-1.5,y-.5,3,.5,pal[7])
			_box(c,p,x,y,.5,1.5,pal[6])

## A short member between rock shoulders ends in a wedged cap. Its roots
## and ice overhangs are still applied later, just like a long beam.
static func _key(c:CanvasItem,p:Vector2,pal:Array,u:int)->void:
	for y in 18:
		var left:=roundf(3.0+absf(6.0-y)*.31)
		var span:=20.0-left*2
		_box(c,p,left-1,y,span+2,1,INK)
		_box(c,p,left,y,span,1,pal[1])
		_box(c,p,left,y,.5,1,pal[5])
		_box(c,p,left+.5,y,1,1,pal[3])
		_box(c,p,19-left,y,1,1,pal[5])
	for k in range(-4,5):
		var length:=4-absi(k)
		_box(c,p,10-length,9+k,2*length+1,1,pal[6 if k<0 else 5])
		if length>0:_box(c,p,11-length,9+k,2*length-1,1,pal[0])
	_box(c,p,10,8,1,2,LAMPS[u])
	_box(c,p,8,14,4,.5,pal[5])
