extends RefCounted
const ICE:=Color("70efe3")
const FOAM:=Color("eafff4")
const INK:=Color("102438")
static var _veil:Texture2D
static var _glow:Texture2D

static func _halo()->Texture2D:
	if _glow:return _glow
	var img:=Image.create(96,96,false,Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var d:=Vector2(x-47.5,y-47.5).length()/47.5
			img.set_pixel(x,y,Color(1,1,1,pow(maxf(0.0,1.0-d),2.4)))
	_glow=ImageTexture.create_from_image(img)
	return _glow

# Sample adjoining regions from the same scrolling 2D mist. The periodic
# terms agree exactly at the wrap, even at negative world coordinates.
static func _sheet()->Texture2D:
	if _veil:return _veil
	var img:=Image.create(276,148,false,Image.FORMAT_RGBA8)
	for y in 148:
		var v:=TAU*y/128
		for x in 276:
			var u:=TAU*x/256
			var p:=v+.31*sin(2*u+cos(2*v))+.13*cos(5*u+v)
			var a:=sin(3*p+2*u)*.26+sin(6*p-u)*.18+cos(u*5+p)*.14+cos(p*11+u*4)*.09
			var alpha:=clampf(.49+a,.07,1.0)
			img.set_pixel(x,y,Color(1,1,1,alpha))
	_veil=ImageTexture.create_from_image(img)
	return _veil

const CORNERS:=[Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.DOWN]
const UV_SCALE:=Vector2(1.0/276,1.0/148)

# Neighbouring tiles share all four corner samples. Fade out on the
# open fringe but keep mist pooled against a solid wall or the floor.
static func _weight(cave,field:Dictionary,node:Vector2i)->float:
	var sum:=0.0
	var n:=0
	for shift:Vector2i in CORNERS:
		var cell:=node-shift
		if cave.tile(cell.x,cell.y)!="air":continue
		if not field.has(cell):return 0.0
		sum+=field[cell]
		n+=1
	return sum/maxi(1,n)

static func mist(c:CanvasItem,cave,cam:Vector2,t:float,volume:Dictionary,toxic:bool)->void:
	if volume.is_empty():return
	var clock:=t if Game.settings.motion else 0.0
	var tint:=Color("b0dc5f") if toxic else Color("a9e0f0")
	var bright:=Color("ebff95") if toxic else Color("fff9dd")
	var clip:=Rect2(-22,-22,504,294)
	var texture:=_sheet()
	var weights:={}
	var vertices:=PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
	var uv:=vertices.duplicate()
	var tones:=PackedColorArray([tint,tint,tint,tint])
	for tile:Vector2i in volume:
		var p:=Vector2(tile*20)-cam
		if not clip.has_point(p) or cave.tile(tile.x,tile.y)!="air":continue
		var n:=absi(hash(tile))
		var level:float=volume[tile]
		var start:=Vector2(posmod(tile.x*20-floori(clock*5),256),posmod(tile.y*20+floori(clock*(1 if toxic else 11)),128))
		for j in 4:
			var node:Vector2i=tile+CORNERS[j]
			if not weights.has(node):weights[node]=_weight(cave,volume,node)
			var shift:=Vector2(CORNERS[j]*20)
			vertices[j]=p+shift
			uv[j]=(start+shift)*UV_SCALE
			tones[j]=Color(tint,weights[node]*.52)
		c.draw_polygon(vertices,tones,uv,texture)
		var age:=fposmod(n*.001+clock*.19,1.0)
		var offset:=Vector2(2+roundf(fposmod(n+clock*2.4,15)),floorf((1-age)*15+2))
		c.draw_rect(Rect2(p+offset,Vector2(2,1)),Color(bright,sin(age*PI)*level*.86))
		if n%3==0:
			c.draw_rect(Rect2(p+offset+Vector2(1,-1),Vector2.ONE),Color(tint,level*.7))

static func vent(c:CanvasItem,p:Vector2,t:float,charge:float)->void:
	var live:=charge>0
	var rim:=ICE if live else Color("718897")
	var clock:=t if Game.settings.motion else 0.0
	if live:
		c.draw_texture_rect(_halo(),Rect2(p-Vector2(24,24),Vector2(48,48)),false,Color(ICE,.28))
	for side:int in [-1,1]:
		for k in 4:
			var x:=side*(6+k)
			var h:=2+k%3
			c.draw_rect(Rect2(p+Vector2(x,9-h),Vector2(2,h+1)),INK)
			c.draw_rect(Rect2(p+Vector2(x,9-h),Vector2(1,1)),rim.darkened(.3))
	for i in 3:
		var pos:=p+Vector2((i-1)*5,8)
		var h:=14 if i==1 else 7+i
		c.draw_rect(Rect2(pos-Vector2(3,h),Vector2(6,h+2)),INK)
		c.draw_rect(Rect2(pos-Vector2(2,h-1),Vector2(4,h-1)),Color("286378"))
		c.draw_rect(Rect2(pos-Vector2(2,h-2),Vector2(1,h-2)),rim.darkened(.2))
		c.draw_rect(Rect2(pos-Vector2(3,h),Vector2(6,3)),rim)
		c.draw_rect(Rect2(pos-Vector2(2,h),Vector2(4,1)),FOAM)
		c.draw_rect(Rect2(pos-Vector2(1,h-1),Vector2(2,1)),INK)
		if not live:continue
		var u:=fposmod(clock*.51+i*.33,1)
		var q:=pos-Vector2(2.6*sin(clock*3+i+u*4),h+4+u*22)
		var alpha:=1-u*u
		var br:=2.0+float(i%2)
		c.draw_circle(q.round(),br,Color(ICE,alpha*.22))
		c.draw_circle(q.round(),br,Color(ICE,alpha),false,1.0)
		c.draw_rect(Rect2(q.round()-Vector2(1,1),Vector2(1,1)),Color(FOAM,alpha))
	if live and charge<.99:
		c.draw_rect(Rect2(p+Vector2(-9,7),Vector2(18,3)),INK)
		c.draw_rect(Rect2(p+Vector2(-8,8),Vector2(ceilf(16*charge),1)),ICE)

static func corpse(c:CanvasItem,at:Vector2,f:Dictionary)->void:
	if not Rect2(-16,-16,512,302).has_point(at):return
	var age:float=f.age
	var alpha:=minf(1,4-age)
	var angle:=PI*smoothstep(0,.64,age)+.14*sin(4*age+at.x*.1)
	c.draw_set_transform(at.round(),angle)
	var bounds:=Rect2(-Vector2(f.size)*.5,f.size)
	# Flip the exact specimen which was swimming at this location.
	c.draw_texture_rect_region(f.texture,bounds,f.src,Color(1.16,1.12,.84,alpha))
	if age<1.0:
		c.draw_circle(Vector2(2,-5-age*7),1.6,Color(FOAM,.85*(1-age)),false,1)
	c.draw_set_transform(Vector2.ZERO)
