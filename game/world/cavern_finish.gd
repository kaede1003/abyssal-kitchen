extends RefCounted
## Fine geological banding is drawn in the shared coordinates of the rock
## mesh. The patina uses the same UV phase across every edge, including the
## wrap from the last column to the first. No screen filter touches sprites.
const ROCK=preload("res://game/world/cavern_atlas.gd")
const DUSK:=Color("141329")
const NIGHT:=Color("211c35")
const BRONZE:=Color("a76648")
const GILT:=Color("dda869")
const TILE:=20
static var _lamina:Texture2D
static var _frieze:Texture2D

static func strata()->Texture2D:
	if _lamina:return _lamina
	var rng:=RandomNumberGenerator.new()
	rng.seed=34857
	var img:=Image.create(320,240,false,Image.FORMAT_RGBA8)
	# Feather valleys with cool deposits. A warmer band of mica crosses
	# several of the large underlying facets before it folds back down.
	var warm:=Color("d5a185")
	var cool:=Color("6e83b2")
	for x in 320:
		var u:=TAU*x/320.0
		var displacement:=sin(2*u)*6.5+sin(5*u+1.4)*2.3+sin(15*u)*.53
		for y in 240:
			var v:=TAU*y/240.0
			var slope:=(y+displacement+2.7*cos(v*3-u*4))*TAU/240.0
			var fold:=cos(slope*6+u*2)+.31*sin(slope*19+u)
			var tone:=.5+.26*sin(v*3+2*u)+.18*fold
			var veil:=cool.lerp(warm,tone)
			var fine:=.5+.5*sin(slope*41-u*7)
			var light:=.52+.15*fold+.06*fine
			var speck:=rng.randf()
			var alpha:=.135+.03*fold+.042*(speck-.5)
			if fine>.92 and speck>.88:alpha+=.095
			img.set_pixel(x,y,Color(veil*light,alpha))
	_lamina=ImageTexture.create_from_image(img)
	return _lamina

## A connected astral lintel with alternating inset ornaments. A lone
## bedrock stop retains a carved climbing boss, not a repeating grid.
static func _forge()->void:
	if _frieze:return
	var rng:=RandomNumberGenerator.new()
	rng.seed=97240
	var plate:=Image.create(240,40,false,Image.FORMAT_RGBA8)
	var shadow:=Color("29243d")
	var edge:=Color("554966")
	for y in 40:
		var light:=.36+.34*cos((y-8)*.14)
		var tone:=shadow.lerp(edge,light)
		if y in [0,6,8,28,33,38,39]:tone=DUSK
		if y in [1,7,13,29,34]:tone=edge
		plate.fill_rect(Rect2i(0,y,240,1),tone)
	for j in 260:
		var x:=rng.randi_range(0,224)
		var y:=rng.randi_range(2,37)
		var tone:=plate.get_pixel(x,y).lerp(GILT if j%3==0 else DUSK,.055 if j%3==0 else .24)
		plate.fill_rect(Rect2i(x,y,rng.randi_range(2,15),1),tone)
	for y in [5,30]:
		plate.fill_rect(Rect2i(0,y,240,1),BRONZE.darkened(.23))
		for j in 16:
			var x:=rng.randi_range(0,225)
			plate.fill_rect(Rect2i(x,y,rng.randi_range(1,13),1),GILT.darkened(.24))
	plate.fill_rect(Rect2i(0,17,240,3),DUSK)
	plate.fill_rect(Rect2i(0,18,240,1),BRONZE.darkened(.22))
	for x in range(0,240):
		var centered:=posmod(x+40,120)-60
		var y:=roundi(8.4*sin(x*TAU/120))
		plate.set_pixel(x,18+y,BRONZE.darkened(.26))
		plate.set_pixel(x,19+y,DUSK)
		var r:=absi(centered)
		if r<13:
			var rise:=12-r
			for j in range(18-rise,19+rise):
				var distance:=absi(j-18)+r
				var tone:=NIGHT
				match distance:
					12,9,5:tone=DUSK
					11:tone=GILT if j<18 else BRONZE
					10:tone=BRONZE
					4,3:tone=BRONZE.darkened(.23)
					2,1,0:tone=GILT if centered<0 else BRONZE
				plate.set_pixel(x,j,tone)
	for x in [54,186]:
		for y in [3,33]:
			plate.fill_rect(Rect2i(x,y,4,3),DUSK)
			plate.fill_rect(Rect2i(x+1,y,2,2),BRONZE)
			plate.set_pixel(x+1,y,GILT)
	_frieze=ImageTexture.create_from_image(plate)

static func _dot(c:CanvasItem,at:Vector2,r:float,col:Color)->void:
	c.draw_rect(Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2),col)

static func border(c:CanvasItem,p:Vector2,b,mine,t:float)->void:
	_forge()
	var cell:Vector2i=b.cell
	var gate:bool=b.kind=="gate"
	var horiz:bool=gate or (mine.tile(cell.x-1,cell.y) in ["bedrock","gate"] or mine.tile(cell.x+1,cell.y) in ["bedrock","gate"])
	var block:=Vector2.ONE*TILE
	var index:=posmod((cell.x-mine.gate.x) if horiz else (cell.y-mine.gate.y),6)
	var src:=Rect2(Vector2(40*index,0)+ROCK.BIAS,Vector2(40,40))
	var tint:=Color("ffbf79") if gate else Color.WHITE
	c.draw_texture_rect_region(_frieze,Rect2(p,block),src,tint,not horiz,true)
	var at:=p+Vector2.ONE*10
	if gate:
		var x:int=cell.x-mine.gate.x
		var intensity:=.26+.12*cos(t*2.4-x*.74)
		c.draw_texture_rect(ROCK.halo,Rect2(at-Vector2(18,18),Vector2(36,36)),false,Color("ff8f27",intensity))
		c.draw_line(at-Vector2(10,.5),at+Vector2(10,-.5),Color("ff9956"),1)
		for k in range(-5,6):
			var span:=float(5-absi(k))
			var tile:=at+Vector2(-span,k)
			c.draw_rect(Rect2(tile,Vector2(2*span+1,1)),BRONZE)
			if span>0:c.draw_rect(Rect2(tile+Vector2.RIGHT,Vector2(2*span-1,1)),DUSK)
		_dot(c,at+Vector2(.5,.5),1.5,Color("ffe299"))
		return
	var tall:bool=(mine.tile(cell.x,cell.y-1)=="bedrock" or mine.tile(cell.x,cell.y+1)=="bedrock")
	if horiz==tall:
		_dot(c,at,8,DUSK)
		_dot(c,at,7,BRONZE.darkened(.32))
		_dot(c,at,6.5,NIGHT)
		_dot(c,at,5,Color("493d58"))
		_dot(c,at,3.5,DUSK)
		_dot(c,at,2,BRONZE)
		_dot(c,at-Vector2.ONE,1,GILT)

	# Bedrock at the gate crosses the cut face of the natural cave. Rim
	# rock only survives on the sides that are actually still connected.
	var offset:=cell-Vector2i(mine.gate)
	if absi(offset.x)>9 or offset.y<0 or offset.y>9:return
	if offset.y in [0,9]:
		var direction:=-1 if offset.y==0 else 1
		if mine.tile(cell.x,cell.y+direction) in ["rock","stone","dense","ore","crystal"]:
			_spur(c,p,cell,mine,direction,false)
	if absi(offset.x)==9:
		var direction:=signi(offset.x)
		if mine.tile(cell.x+direction,cell.y) in ["rock","stone","dense","ore","crystal"]:
			_spur(c,p,cell,mine,direction,true)


static func _spur(c:CanvasItem,p:Vector2,cell:Vector2i,mine,side:int,vertical:bool)->void:
	var phase:float=mine.seed_id%139+cell.x*20 if not vertical else mine.seed_id%83+cell.y*20
	var tint:=Color("535477")
	if mine._art:tint=mine._art._vertex_tint(cell)
	var uv:=Vector2(posmod(cell.x+mine.seed_id,32)*40,posmod(cell.y+mine.seed_id/37,24)*40)
	for j in 10:
		var a:=phase+2*j
		var len:=roundf(3.6+sin(.071*a)*2.8+sin(.31*a)*1.55+cos(1.37*a))
		if len<1.:continue
		var start:=0. if side<0 else 20.-len
		var offset:=Vector2(start,2*j) if vertical else Vector2(2*j,start)
		var size:=Vector2(len,2) if vertical else Vector2(2,len)
		var edge:=Vector2(-side,0) if vertical else Vector2(0,-side)
		c.draw_rect(Rect2(p+offset+edge,size),DUSK)
		c.draw_texture_rect_region(ROCK.MATRIX,Rect2(p+offset,size),Rect2(uv+offset*2+ROCK.BIAS,size*2),tint)
