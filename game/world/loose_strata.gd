extends RefCounted
## Natural hazards replace bare stone after the seeded route and vein pass.
## They never occupy playable gaps, planned landmarks or resource tiles.
const Sand:=Color("d99a53")
const Shadow:=Color("87433b")
const Cool:=Color("abebfa")
const Violet:=Color("a791fc")

static func seed_beds(c)->void:
	var plan=c.mainland
	for band in 16:
		var zone:int=plan.zones[band]
		if zone not in [3,8,10]:continue
		for x in range(-c.half_width+3,c.half_width-2):
			if x in c.stops or (zone==3 and absi(x)%20<2):continue
			var noise:=absi(hash(Vector2i(x,c.seed_id)))
			# Keep gaps between dripstone clusters, so there is a dry route
			# between their tips. Seed by column rather than generation order.
			if zone!=3 and noise%6==0:continue
			for y in range(plan.starts[band],plan.starts[band+1]):
				if c.tile(x,y)!="rock" or c.tile(x,y+1)!="air":continue
				if c.tile(x,y+2)!="air" or not c.solid(x,y-1):continue
				if not plan._free_box(Rect2i(x,y-1,1,3)):continue
				if plan._supports.has(Vector2i(x,y)) or c.sites.pieces.has(Vector2i(x,y)):continue
				if zone==3:
					# The ceiling remains a thin intact crust. Cut a hole
					# underneath and the complete column slides through it.
					for dy in range(1,4+noise%3):
						if c.tile(x,y-dy)!="rock" or plan._supports.has(Vector2i(x,y-dy)):break
						if not plan._free_box(Rect2i(x,y-dy,1,1)):break
						c._put(x,y-dy,"sand")
				else:
					c._put(x,y,"icicle" if zone==8 else "spire")
				break


static func shatter(c,cell:Vector2i,kind:String)->void:
	var store:Array=c._world.get("splinters",[])
	c._world.splinters=store
	var pos:=Vector2(cell*20)+Vector2(10,6)
	# Scalar world coordinates survive JSON exactly. The central shard drops
	# first. Narrower splinters are kicked out to both sides of the break.
	for j in [0,-1,1]:
		if store.size()>=96:break
		store.append({"x":pos.x+j*4,"y":pos.y-(5 if j==0 else 3),"vx":j*27.0,"vy":28.0 if j==0 else -19.0,
			"age":0.0,"ice":kind=="icicle","size":13 if j==0 else 8})



# Cut crystal profiles on a half-pixel grid. Each needle has one lit rim,
# a refracted band and an asymmetric keel. The broken root tapers at both
# ends. Tilt is measured from the tip so it stays on the collider.
static var _tips:Dictionary={}
static var _dust:Texture2D

static func _needle(w:int,length:int,q:int,ice:bool,broken:bool)->Texture2D:
	var span:=w*2
	var rows:=length*2
	var ox:=span+5
	var img:=Image.create(ox*2+1,rows,false,Image.FORMAT_RGBA8)
	var dark:=Color("264168eb") if ice else Color("44256deb")
	var tint:=Color("7ccff1") if ice else Color("bd84fe")
	var deep:=Color("3977ac") if ice else Color("6349b4")
	var rim:=Color("dbfffe") if ice else Color("f6d3ff")
	for y in rows:
		var t:=float(y)/rows
		var taper:=1-pow(t,1.16) if ice else 1-.44*t-.56*smoothstep(.66,1,t)
		if broken:taper*=.27+.73*smoothstep(0,.17,t)
		var lean:=roundi((q-3.0)*1.12*(1-t))
		var lo:=ox+lean-roundi(span*taper)
		var hi:=ox+lean+floori(span*taper*.82)
		if y==rows-1:
			img.set_pixel(ox,y,rim)
			continue
		var ridge:=lerpf(lo,hi,.35+.16*t)
		for x in range(lo-1,hi+2):
			if x<lo or x>hi:
				img.set_pixel(x,y,Color(dark, .73-.26*t))
				continue
			var f:float=float(x-lo)/maxi(1,hi-lo)
			var shade:=tint.lerp(rim, .24+.42*t) if x<ridge else deep.lerp(tint,.35+.32*t)
			var fracture:=posmod(y-x/2+q,11)
			if x==lo or x==roundi(ridge):shade=shade.lerp(rim,.56)
			elif x==hi:shade=deep
			if fracture==0 or fracture==1:shade=shade.lerp(rim,.38 if x<=ridge else .17)
			if fracture==10 and f>.44:shade=shade.lerp(dark,.32)
			if x==lo and y>rows/6 and y<rows/2:shade=Color("fdffff")
			if broken and y<=maxi(1,roundi(absf(f-.5)*span)):shade=rim
			img.set_pixel(x,y,Color(shade,.94))
	return ImageTexture.create_from_image(img)


static func crystal(c:CanvasItem,p:Vector2,w:int,length:int,ice:bool,phase:int,broken:=false,opacity:=1.0)->void:
	var q:=posmod(phase,7)
	var key:=Vector3i(w,length,q+7*int(ice)+14*int(broken))
	if not _tips.has(key):_tips[key]=_needle(w,length,q,ice,broken)
	var tex:Texture2D=_tips[key]
	var origin:=(p-Vector2(w+2.5,0)).snapped(Vector2(.5,.5))
	c.draw_texture_rect(tex,Rect2(origin,tex.get_size()*.5),false,Color(1,1,1,opacity))


# A repeatable ripple field. Shared pixel coordinates cross all cell edges,
# including the foreground edge that covers boots after a collapse.
static func _bake_sand()->Texture2D:
	var img:=Image.create(200,120,false,Image.FORMAT_RGBA8)
	for x in 200:
		var phase:=x*TAU/200
		var drift:=sin(phase*2)*3.5+sin(phase*3)*2.8+sin(phase*7)*.81
		for y in 120:
			var t:=y*TAU/120
			var strata:=t*5+phase+drift*.31+.47*sin(phase+t*2)
			var slope:=sin(strata)+.38*sin(strata*2)+.23*sin(t*9+phase+drift)
			var hue:float=.37+.063*floor(2.6*slope)+.12*sin(t+drift*.4)
			if slope>1.05:hue+=.19
			if slope<-.78:hue-=.12
			var h:=absi(hash(Vector2i(x,y)))
			if h%17==0:hue+=.19
			elif h%29==0:hue-=.23
			var shade:=Shadow.lerp(Sand,clampf(hue,0,1))
			if h%401==0:shade=Color("e7b775")
			img.set_pixel(x,y,shade)
	return ImageTexture.create_from_image(img)


static func sand(c:CanvasItem,p:Vector2,x:int,y:int,above:bool,below:bool,moving:bool,t:float,mine)->void:
	if not _dust:_dust=_bake_sand()
	var uv:=Vector2(posmod(x,5)*40,posmod(y,3)*40)
	var off:=Vector2(.015625,.015625)
	c.draw_texture_rect_region(_dust,Rect2(p,Vector2(20,20)),Rect2(uv+off,Vector2(40,40)),Color(1,1,1,.96 if moving else .9))
	for j in 20:
		var u:=x*20+j
		var h:=absi(hash(Vector2i(floori(u*.5),y)))
		if above:
			var crest:=roundf(1+sin(u*.23)+.57*cos(u*.49)+h%3*.28)*.5
			c.draw_rect(Rect2(p+Vector2(j,0),Vector2(1,1+crest)),Color("b77444"))
			c.draw_rect(Rect2(p+Vector2(j,crest),Vector2(1,1)),Color("efbf78"))
			if h%7==0:c.draw_rect(Rect2(p+Vector2(j,-1),Vector2(.5,1.5)),Color("ffd78c"))
		if below:
			c.draw_rect(Rect2(p+Vector2(j,19-h%3*.5),Vector2(1,1+h%3*.5)),Color("52293596"))
		if moving and h%5==0:
			var v:=posmod(h+int(t*121),28)-4
			c.draw_rect(Rect2(p+Vector2(j,v),Vector2(.5,1.5)),Color("ffd18fb6"))
	if moving:return
	# Silt follows the actual bank. A jagged, undercut contact runs in
	# world coordinates and disappears the instant the neighbour falls.
	for normal:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.UP]:
		var tile:String=mine.tile(x+normal.x,y+normal.y)
		if tile=="sand":continue
		var held:bool=mine.solid(x+normal.x,y+normal.y)
		if normal.y and not held:continue
		for k in 10:
			var at:=(y if normal.x else x)*10+k
			var code:=absi(hash(Vector2i(at/3,normal.x*x+normal.y*y)))
			var length:=roundf(2.5+1.25*sin(at*.74)+.62*cos(at*2.04)+code%3)
			var penetration:=.5*(code%4) if held else 0.0
			var along:=Vector2(0,k*2) if normal.x else Vector2(k*2,0)
			var step:=Vector2(0,2) if normal.x else Vector2(2,0)
			var axis:=Vector2(normal)
			var start:=p+Vector2(maxi(0,normal.x),maxi(0,normal.y))*20+along
			var width:=maxf(1.0,length*.68)
			var base:=start-axis*width
			c.draw_rect(Rect2(base,step+axis*(width+penetration)).abs(),Color("351a2aac"))
			if code%3==0:
				c.draw_rect(Rect2(base-axis,step+axis*1.0).abs(),Color("ffbe6573"))
			if held and code%4==0 and k%3==1:
				var chip:=(start+axis*(1+code%3)).snapped(Vector2.ONE*.5)
				c.draw_rect(Rect2(chip,Vector2(1.5,.5)),Color("d18951a0"))


static func draw(c:CanvasItem,p:Vector2,kind:String,h:int,x:int,y:int,above:bool,below:bool,moving:=false,t:=0.0,mine=null)->void:
	if kind=="sand":
		sand(c,p,x,y,above,below,moving,t,mine)
		return
	var ice:=kind=="icicle"
	var tint:=Cool if ice else Violet
	var main:=6+posmod(h,9)
	var length:=15+posmod(h>>3,6)
	for pair in 4:
		var n:=absi(hash(Vector2i(h,pair)))
		var x0:=2+pair*5+n%2
		var w:=1+posmod(n>>5,3)
		crystal(c,p+Vector2(x0,1),w,4+posmod(n>>7,10),ice,n,false,.68)
	crystal(c,p+Vector2(main,0),3+posmod(h>>4,3),length,ice,h)
	for j in 20:
		var u:=x*20+j
		var k:=absi(hash(Vector2i(floori(u*.4),y)))
		var a:=1+k%3
		var base:=p+Vector2(j,1-a)
		c.draw_rect(Rect2(base, Vector2(1,a+1)),tint.darkened(.54))
		c.draw_rect(Rect2(base+Vector2(0,a-1),Vector2(1,1)),tint.darkened(.26))
		c.draw_rect(Rect2(base+Vector2(0,a),Vector2(1,.5+posmod(k,3)*.5)),tint)
		if k%4!=1:c.draw_rect(Rect2(base+Vector2(0,a),Vector2(1,.5)),Color("fafaff"))
	if moving:
		for k in 3:
			var dy:=posmod(floori(t*90)+k*4,13)
			c.draw_rect(Rect2(p+Vector2(3+k*6,-dy),Vector2(.5,3)),Color(tint,.54))
