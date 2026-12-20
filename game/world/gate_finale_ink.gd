extends RefCounted
## Draw in the same 480 x 270 world units as the caves. The small images
## are original pixel sprites baked once, shared by every view and replay.
const Stage=preload("res://game/world/warden_stage.gd")
const IVORY=Color("fff6cc")
const NAVY=Color("130f2d")
const GOLD=Color("ffb351")
const MINT=Color("89ffe0")
const SKY=Color("74dfff")
const ROSE=Color("ff6593")
const LAMP:=0
const FRUIT:=1
const SPORE:=2
const MOTH:=3
const FISH:=4
const BOAT:=5
const SPIRIT:=6
const BELL:=7
const TILES:=[
	["291732","86403a","ee793a","ffd658","fffbbc","fffef1","a66c35",
	["....1....","...172...","..17771..",".1222221.",".1345441.","124565431","134565431","134555431",".1234321.","..17771..","....3....","...474...","....2...."]],
	["2a1536","801d48","e73b59","ff7a57","ffe3a5","a7f280","4d9965",
	["...11..771.","..16717661.","...171771..","..1122111..",".134432321.","13455433321","13444333321","12343333221",".123333221.","..1222221..","...11111..."]],
	["36274a","714385","ae7adc","ecaeed","fffde4","9bffe8","5798cf",
	["....111....","..1144411..",".145543341.","14544443441","14434434441","13334433431",".122552221.","..7166617..","..7176677..",".7..7661.7.","....7667...","...7....7.."]],
	["3c245d","6f43ad","ac72ff","f596f4","fff1d3","86e8ff","469af2",
	["11...........11","1661.2...2.1771","1653612.2.17451",".1344611174431.",".1233455543321.","..12231513221..","..13431213441..",".1476312136741.",".17321.1.12371.","..121.....121..","..7.........7.."]],
	["1d2747","2b5791","60bbde","70edee","fff5b1","ffaa62","97587d",
	["11....11......","131..13411....","123113444411..",".132454444521.",".1234455441511","1321145555521.","131..1222111..","11.....11....."]],
	["241736","484068","98765b","fdc76c","fff7b9","ffe565","ed6d43",
	["......5......",".....55......",".....451.....","....14771....","....14671....","11..12221..11","1341155511431",".16442324461.","..177737771..","...1122211..."]],
	["113243","10736e","29be9d","6ef7bf","eaffca","f7ffec","2496ad",
	[".....4...","....43...","....543..","..4.553..","..345543.",".3456554.",".4566553.",".3455532.","..23322..","...273..."]],
	["351936","984340","df7026","ffb333","ffeda9","fff9de","8cd9ee",
	["....141....","...14541...","....343....","..1244421..",".145664431.",".146543331.",".145533331.",".144322231.","13444444431","14555333541",".122222221.","....464....","....171....",".....7....."]]]
static var _textures:={}


static func stamp(c:CanvasItem,id:int,p:Vector2,r:float,angle:float,a:float,mirror:=false,tone:=Color.WHITE)->void:
	if a<.018 or r<.12:return
	if not _textures.has(id):
		var tile:Array=TILES[id]
		var pattern:Array=tile[7]
		var w:=0
		for line:String in pattern:w=maxi(w,line.length())
		var bitmap:=Image.create_empty(w,pattern.size(),false,Image.FORMAT_RGBA8)
		for y in pattern.size():
			var row:String=pattern[y]
			for x in row.length():
				var ink:=row.unicode_at(x)-49
				if ink>=0:bitmap.set_pixel(x,y,Color(tile[ink]))
		_textures[id]=ImageTexture.create_from_image(bitmap)
	var tex:Texture2D=_textures[id]
	c.draw_set_transform((p*2).round()*.5,angle,Vector2(-r if mirror else r,r))
	c.draw_texture(tex,-tex.get_size()*.5,Color(tone,a))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func halo(c:CanvasItem,p:Vector2,r:float,k:Color,a:float)->void:
	if a>.004 and r>.5:Stage.halo(c,p,r,k,clampf(a,0.,1.))


static func dot(c:CanvasItem,p:Vector2,r:float,k:Color,a:float)->void:
	if r>.18 and a>.01:Stage.dot(c,p,r,Color(k,a))


static func noise(i:int)->float:
	return fposmod(sin(99.73+i*47.561)*11518.38,1.)


static func flare(c:CanvasItem,p:Vector2,r:float,k:Color,a:float)->void:
	if a<.01 or r<.35:return
	p=(p*2.).round()*.5
	halo(c,p,2.4*r,k,.4*a)
	c.draw_line(p+Vector2.UP*r,p+Vector2.DOWN*r,Color(k,a),1.)
	c.draw_line(p+Vector2.LEFT*r*.72,p+Vector2.RIGHT*r*.72,Color(k,a),1.)
	dot(c,p,minf(1.6,.32*r),IVORY,a)


static func shard(c:CanvasItem,p:Vector2,v:Vector2,r:float,k:Color,a:float)->void:
	# Four planes with one bright chipped edge. Keep the fast tumble legible.
	if a<.01 or v.length_squared()<.6 or r<.14:return
	var l:=p-v*.62
	var h:=p+v
	var w:=v.orthogonal().normalized()*r
	var b:=p+w-v*.16
	var z:=p-w
	c.draw_colored_polygon(PackedVector2Array([l,b,h,z]),Color(NAVY.lerp(k,.45),a))
	c.draw_colored_polygon(PackedVector2Array([b,h,p]),Color(k,a))
	c.draw_colored_polygon(PackedVector2Array([z,h,p]),Color(k.darkened(.26),a))
	c.draw_line(b,h,Color(k.lerp(IVORY,.73),a),minf(.86,r*.5))
	if r>2.:c.draw_line(l,b,Color(k,.83*a),.85)


static func blade(c:CanvasItem,p:Vector2,v:Vector2,r:float,k:Color,a:float)->void:
	if a<.02 or r<.1 or v.length_squared()<.5:return
	var w:=v.orthogonal().normalized()*r
	c.draw_colored_polygon(PackedVector2Array([p-w,p+v,p+w]),Color(k,a*.64))
	c.draw_line(p,p+v*.84,Color(IVORY,a*.88),minf(1.1,r))


static func beam(c:CanvasItem,p:Vector2,v:Vector2,r:float,k:Color,a:float)->void:
	if a<.01 or r<.2:return
	blade(c,p,v,r,k,a)
	blade(c,p,-v,r,k,a)
	halo(c,p,r*6.,k,a*.63)


static func bolt(c:CanvasItem,p:Vector2,q:Vector2,jitter:int,k:Color,a:float)->void:
	if a<.015 or p.distance_squared_to(q)<4:return
	var normal:=p.direction_to(q).orthogonal()
	var path:=PackedVector2Array([p.round()])
	for i in range(1,10):
		var off:=p.lerp(q,i*.1)+normal*((noise(i+jitter)-.5)*15.)
		path.append((off*2.).round()*.5)
	path.append(q.round())
	c.draw_polyline(path,Color(k,a*.17),6.)
	c.draw_polyline(path,Color(k,a),2.15)
	c.draw_polyline(path,Color(IVORY,a*.96),.83)
	flare(c,q,3.,k,a)


static func wave(c:CanvasItem,pts:PackedVector2Array,r:float,k:Color,a:float)->void:
	if pts.size()<2 or a<.01 or r<.1:return
	c.draw_polyline(pts,Color(k,a*.17),r*2.)
	c.draw_polyline(pts,Color(k,a*.64),r)
	c.draw_polyline(pts,Color(k.lerp(IVORY,.72),a),minf(1.1,r))


static func cloud(c:CanvasItem,p:Vector2,r:float,k:Color,a:float)->void:
	# A compact, stepped silhouette rather than a diffuse disc of smoke.
	if r<.6 or a<.02:return
	r=roundf(r)
	p=p.round()
	for i in 9:
		var y:=roundf((i/9.-.5)*1.65*r)
		var dy:=roundf(((i+1)/9.-.5)*1.65*r)-y
		if dy<=0.:continue
		var x:=roundf(sqrt(1.-pow((i-4.)/4.5,2.))*r)
		var dark:=k.lerp(NAVY,smoothstep(3.,8.,i)*.63)
		if i==0:dark=dark.lerp(IVORY,.28)
		c.draw_rect(Rect2(p+Vector2(-x,y),Vector2(x*2.,dy)),Color(dark,a))
