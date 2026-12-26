extends RefCounted
const ICE:=Color("70efe3")
const FOAM:=Color("eafff4")
const INK:=Color("102438")
const TEX_BUBBLES_PATH:="res://game/art/v38/props/air_bubble_cluster.png"
const TEX_VENT_PATH:="res://game/art/v38/props/air_vent_nozzle.png"
const TEX_GLOW_PATH:="res://game/art/v23/vfx/soft_glow.png"
static var _veil:Texture2D
static var _tex_cache:Dictionary={}


static func _tex(path:String)->Texture2D:
	if _tex_cache.has(path):return _tex_cache[path]
	var loaded:Texture2D=null
	if ResourceLoader.exists(path,"Texture2D") and (OS.has_feature("standalone") or FileAccess.file_exists(path+".import")):
		var res=load(path)
		if res is Texture2D:loaded=res
	if loaded==null:
		var abs_path:=ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img:=Image.load_from_file(abs_path)
			if img!=null and not img.is_empty():
				loaded=ImageTexture.create_from_image(img)
	_tex_cache[path]=loaded
	return loaded


static func texture()->Texture2D:
	return _tex(TEX_BUBBLES_PATH)


static func _halo()->Texture2D:
	return _tex(TEX_GLOW_PATH)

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
	var clock:=t if Game.settings.motion else 0.0
	if live:
		var htex:=_halo()
		if htex!=null:
			c.draw_texture_rect(htex,Rect2(p-Vector2(24,24),Vector2(48,48)),false,Color(ICE,.30))
	var vtex:=_tex(TEX_VENT_PATH)
	if vtex!=null:
		var vtint:=Color.WHITE if live else Color("7c8d9c")
		c.draw_texture_rect(vtex,Rect2(p.x-13.0,p.y-14.0,26.0,24.0),false,vtint)
	if live:
		var btex:=texture()
		if btex!=null:
			for i in 3:
				var pos:=p+Vector2((i-1)*5.0,0.0)
				var u:=fposmod(clock*.51+float(i)*.33,1.0)
				var q:=pos-Vector2(2.6*sin(clock*3.0+float(i)+u*4.0),8.0+u*22.0)
				var alpha:=(1.0-u*u)*0.94
				var sz:=7.5+float(i%2)*2.5+u*4.5
				c.draw_set_transform(q,sin(clock*2.2+float(i))*0.22,Vector2.ONE)
				c.draw_texture_rect(btex,Rect2(-sz*0.5,-sz*0.5,sz,sz),false,Color(ICE.lerp(FOAM,.55),alpha))
				c.draw_set_transform_matrix(Transform2D.IDENTITY)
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
		var btex:=texture()
		if btex!=null:
			var sz:=5.5+age*3.5
			c.draw_texture_rect(btex,Rect2(2.0-sz*0.5,-5.0-age*7.0-sz*0.5,sz,sz),false,Color(FOAM,.88*(1.0-age)))
	c.draw_set_transform(Vector2.ZERO)
