extends RefCounted
## 井下遗迹与岩层共用 20 像素网格。部件使用双密度像素，和地质图集一致。
## backdrop 与 draw_piece 的位置均已减去 cam。此类只绘图，不碰地形、存档或奖励。
const Arch=preload("res://game/field/ruin_arch.gd")
const Patina=preload("res://game/world/weathering.gd")
const Frame=preload("res://game/field/ruin_frame.gd")
const ATLAS = preload("res://game/field/pieces/tiles.png")
const Rock=preload("res://game/world/cavern_atlas.gd")
const SitesHabitat=preload("res://game/world/habitats.gd")
const PARTS = preload("res://game/field/pieces/relief.png")
const KINDS := ["wall","column","pot","crate","chest","lever","plate","door","pipe","rotor","wire","tablet","floor","beam"]
const TINT := [Color("ffc26a"),Color("76f9c2"),Color("ff9f54"),Color("67e9ff")]
const COOLED := [Color("172439"),Color("153638"),Color("362233"),Color("1d2138")]
const INK := Color("110f23")
const GOLD := Color("ffcf69")
const LIVE := Color("60ffbe")
static var _halo: GradientTexture2D


static func _glow(c: CanvasItem, at: Vector2, radius: float, col: Color, intensity: float) -> void:
	if _halo == null:
		_halo = GradientTexture2D.new()
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0,0.21,0.44,0.72,1.0])
		gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.70),Color(1,1,1,0.33),Color(1,1,1,0.09),Color(1,1,1,0)])
		_halo.gradient = gradient
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5,0.5)
		_halo.fill_to = Vector2(1.0,0.5)
		_halo.width = 128
		_halo.height = 128
	c.draw_texture_rect(_halo,Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2.0),false,Color(col,intensity))


static func _part(c: CanvasItem, style: int, dst: Rect2, src: Rect2, tint:=Color.WHITE) -> void:
	src.position.y += style * 128
	c.draw_texture_rect_region(PARTS,dst,src,tint)


static func _spot(c: CanvasItem, p: Vector2, color: Color, n:=1.0) -> void:
	c.draw_rect(Rect2((p*2).round()*0.5,Vector2.ONE*n),color)


static func backdrop(c: CanvasItem, rect: Rect2, culture: int, t: float, lit: bool, room: Dictionary={}) -> void:
	if not rect.intersects(Rect2(-48,-48,576,366)):
		return
	var u := clampi(culture,0,3)
	var p := rect.position.round()
	var s := rect.size.round()
	if not room.is_empty():
		s.y-=20.0
	var x := s.x / 2.0
	var y := minf(72.0,s.y*0.49)
	var fire:Color = TINT[u]
	var center := p+Vector2(x,y)
	# 一块块嵌在岩层中的后墙，留出两侧天然洞隙。
	_masonry(c,p,s,u)
	Arch.recess(c,p,s,center,u,t,lit)
	for side in [-1,1]:
		var base := p + Vector2(x+side*(x-32),0)
		# Rear ribs are recessed beams, free of repeated foreground carvings.
		var dark:Color=COOLED[u].darkened(.22)
		c.draw_rect(Rect2(base+Vector2(-10,0),Vector2(20,s.y)),Color(dark,.78))
		for rib in [-8,-5,6]:
			c.draw_rect(Rect2(base+Vector2(rib,0),Vector2(2,s.y)),Color(COOLED[u].lightened(.28),.46))
		for k in 3:
			var row:=roundf(s.y*(k+.28)/3.0)
			c.draw_rect(Rect2(base+Vector2(-11,row),Vector2(22,3)),INK)
			c.draw_rect(Rect2(base+Vector2(-11,row),Vector2(20,1)),COOLED[u].lightened(.19))
		_part(c,u,Rect2(base+Vector2(-24,s.y-16),Vector2(48,16)),Rect2(352,96,96,32),Color("656c89"))
		# One irregular wing of the portico remains behind the pillars.
		var face_x:=8 if side<0 else -28
		for j in 5:
			var point:=base+Vector2(face_x+j*(1 if side<0 else -1),s.y-8-j*7)
			var rib_tint:Color=COOLED[u].lightened(.27)
			c.draw_rect(Rect2(point,Vector2(17-j*2,3)),Color(rib_tint,.32))
			c.draw_rect(Rect2(point+Vector2(0,3),Vector2(17-j*2,1)),Color(INK,.46))
		var bx := base+Vector2(-9 if side<0 else -75,0)
		_part(c,u,Rect2(bx,Vector2(-side*84,72)),Rect2(240,0,112,96),Color("838ba0"))
		var hanging_at := p+Vector2(1 if side<0 else s.x-24,-3)
		_part(c,u,Rect2(hanging_at,Vector2(-side*22,60)),Rect2(496,0,48,128),Color("8497a4"))
		var hang := p+Vector2(x+side*(x-67),0)
		_part(c,u,Rect2(hang+Vector2(-16,0),Vector2(32,56)),Rect2(176,0,64,112),Color("adb2bc"))
		if room.is_empty():_lantern(c,base,u,t,side)
		if u==1:
			c.draw_texture_rect_region(CARVED,Rect2(base+Vector2(-23,-9),Vector2(-side*50,48)),Rect2(148 if side<0 else 244,304,96,88),Color("90aba6"))
		elif u==2:
			c.draw_texture_rect_region(CARVED,Rect2(base+Vector2(-12,-6),Vector2(-side*23,37)),Rect2(340 if side<0 else 384,304,44,72),Color("97846c"))

	# Chipped, uneven piers cast a small local shadow into the rear wall.
	if room.has("parts"):
		var mine=_map(c)
		if mine:
			for part in room.parts:
				if part.kind not in Frame.FRAME or not Frame.has_frame(mine,part.p):continue
				var q:Vector2=p+Vector2(part.p-room.area.position)*20
				_glow(c,q+Vector2(12,14),26,INK,.52)
	# 石台接在后墙上，主浮雕独立装配在台座之上。
	var size := floorf(minf(107.0,minf(s.x*.46,s.y*.64)))
	var base_y:=y+size*.40
	var pitch:=maxf(6,(s.y-base_y)*.25)
	for i in 4:
		var w := 62+i*12
		var foot := p+Vector2(x-w*.5,roundf(base_y+i*pitch))
		_part(c,u,Rect2(foot,Vector2(w,pitch+3)),Rect2(352,96,96,32),Color("59637d"))
	_glow(c,center,104,fire,0.13)
	if u==1:
		var cut:=center-Vector2.ONE*size*.5-Vector2(0,3)
		c.draw_texture_rect_region(CARVED,Rect2(cut-Vector2(12,3),Vector2(size+24,size+6)),Rect2(0,0,144,122),Color("91aab8"))
		for signum in [-1,1]:
			var origin:=center+Vector2(-70 if signum<0 else 18,3)
			c.draw_texture_rect_region(CARVED,Rect2(origin,Vector2(-signum*52,43)),Rect2(148 if signum<0 else 244,304,96,88),Color("9badad"))
		_part(c,u,Rect2(center+Vector2(-25,35),Vector2(50,10)),Rect2(352,96,96,32),Color("83929f"))
		c.draw_texture_rect_region(CARVED,Rect2(cut.round(),Vector2.ONE*size),Rect2(144,0,104,104),Color("d6e0d7") if lit else Color("9fb8b5"))
		for side in [-1,1]:
			var dst:=Rect2(center+Vector2(side*size*.4-13,-8),Vector2(-side*26,50))
			c.draw_texture_rect_region(CARVED,dst,Rect2(340 if side<0 else 384,304,44,72),Color("859ba9"))
			if lit:
				var eye:=center+Vector2(side*size*.166-1,-size*.05-3)
				_glow(c,eye,9,Color("62ffe0"),.69)
				c.draw_line(eye-Vector2(4,0),eye+Vector2(4,0),Color("c9fff2"),1.5)
	else:
		_part(c,u,Rect2((center-Vector2.ONE*size*.5).round(),Vector2.ONE*size),Rect2(0,0,128,128),Color("d5d4d0") if lit else Color("a0a4ae"))
	if lit:
		_glow(c,center,size*.32,fire,0.28+sin(t*2.5)*.08)
		# 轮心、瞳火在角色身后。角色经过时只接收照明。
		if u==0:
			_glow(c,center+Vector2(0,-2),22,Color("5affdb"),.39)
			_glow(c,center+Vector2(0,-2),8,Color("d8fffe"),.49+.10*sin(t*3.7))
		elif u==3:
			for side in [-1,1]:
				_glow(c,center+Vector2(side*size*.14,-6),13,Color("44b9ff"),.44)
	for i in 25:
		var pos := p+Vector2(fposmod(i*73.0+sin(t+i)*3,s.x),s.y-fposmod(i*31.0+t*(5+i%6),s.y))
		_spot(c,pos,Color(fire,0.3+0.28*sin(i+t*1.75)),0.5 if i%3 else 1.0)


## 端点为实际轨迹的中心坐标。激活时光点/水珠从 a 流向 b。
static func link(c: CanvasItem, a: Vector2, b: Vector2, culture: int, kind: String, state: int, t: float) -> void:
	var length := a.distance_to(b)
	if length<0.5:
		return
	if culture==1 and kind=="wire" and is_equal_approx(length,20.0) and is_equal_approx(a.y,b.y):
		var knee:=a+Vector2(-8,0)
		var arch:=b+Vector2(0,-7)
		link(c,a,knee,culture,kind,state,t)
		link(c,knee,arch,culture,kind,state,t)
		return
	var wet := kind=="pipe"
	var tint := Color("47e2ff") if wet else LIVE
	var w := 4.0 if wet else (1.0 if culture==1 else 1.6)
	var edge := [Color("9e522f"),Color("687974"),Color("926042"),Color("706581")][clampi(culture,0,3)] as Color
	var normal := a.direction_to(b).orthogonal()
	if normal.y>0: normal = -normal
	if state==2:
		link(c,a,a.lerp(b,.42),culture,kind,0,t)
		link(c,b,b.lerp(a,.42),culture,kind,0,t)
		return
	c.draw_line(a,b,INK,w+3)
	c.draw_line(a,b,edge,w+1)
	c.draw_line(a+normal*w*.5,b+normal*w*.5,edge.lightened(.4),.5)
	c.draw_line(a,b,Color("14394e") if wet else Color("362932"),w)
	if state!=1:
		return
	c.draw_line(a,b,tint.darkened(.48),maxf(1,w-1.0))
	c.draw_line(a,b,tint,w-2.5 if wet else 1.0)
	for j in range(ceili(length/18.0)):
		var iv:=a.lerp(b,clampf((j+.5)*18.0/length,0.0,1.0))
		_glow(c,iv,19 if wet else 13,tint,.14 if wet else .11)
		if wet:
			c.draw_line(iv-normal*3.5,iv+normal*3.5,INK,3)
			c.draw_line(iv-normal*3.0,iv+normal*3.0,edge,2)
			_spot(c,iv+normal*2.0,edge.lightened(.5))
	var trail := 15.0 if wet else 12.0
	var u := fposmod(t*(35.0 if wet else 46.0),trail)
	while u<length:
		var p := a.lerp(b,u/length)
		c.draw_line(p,a.lerp(b,minf(1.0,(u+3.0)/length)),Color("e4fff7"),2 if wet else 1)
		if wet:
			_spot(c,p+normal,Color("91fafa"))
		u+=trail



const CARVED=preload("res://game/field/pieces/inlays.png")


## A stage may be the expedition view or the independent cutaway fixture.
## Reading the live map keeps the rock sample fixed when the camera moves.
static func _map(c:CanvasItem):
	if "dive" in c and c.dive!=null:return c.dive.cave
	if "cave" in c:return c.cave
	if "mine" in c:return c.mine
	return null


static func _tile(c:CanvasItem,p:Vector2)->Vector2i:
	var camera:Vector2=c.cam if "cam" in c else Vector2.ZERO
	return Vector2i(((camera+p)/20.0).round())


static func _course(c:CanvasItem,loc:Vector2,u:int) -> void:
	var mine=_map(c)
	var tile:=_tile(c,loc)
	var seed_id:int=mine.seed_id if mine!=null else 0
	var profile:=0
	var micro:=false
	var k:=posmod(tile.x,3)
	if mine!=null and "sites" in mine and mine.sites!=null:
		var section:Dictionary=mine.sites.pieces.get(tile,{})
		if not section.is_empty():
			var room:Dictionary=mine.sites.rooms[section.which]
			k=posmod(tile.x-room.area.position.x,3)
			micro=room.micro
			profile=room.style
	var pts:=PackedVector2Array()
	var uv:=PackedVector2Array()
	var colors:=PackedColorArray()
	var source:=Vector2(posmod(tile.x+seed_id,32),posmod(tile.y+seed_id/37,24))*40+Rock.BIAS
	for d:Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.DOWN]:
		pts.append(loc+Vector2(d)*20)
		uv.append((source+Vector2(d)*40)/Rock.MATRIX.get_size())
		var tone:Color=Rock.TERRAIN[1]
		if mine!=null and "_art" in mine and mine._art!=null and mine._art.has_method("_vertex_tint"):
			tone=mine._art._vertex_tint(tile+d,seed_id)
		colors.append(tone)
	c.draw_polygon(pts,colors,uv,Rock.MATRIX)
	# A thin worn tread, not a second complete row of boxed brick tiles.
	var lip:=Rect2(120*u+40*k,256,40,40)
	var shade:=Color.WHITE if micro else Color("aebcc8")
	c.draw_texture_rect_region(CARVED,Rect2(loc-Vector2(0,7),Vector2(20,20)),lip,shade)
	if not micro:
		var broken:=posmod(tile.x+profile,5)
		if broken in [0,3]:
			var spr:=Rect2(12*40,(u*3+int(broken==3))*40,40,12)
			c.draw_texture_rect_region(ATLAS,Rect2(loc,Vector2(20,6)),spr,Color("8899ab"))
	# Deep shadow only below an actually exposed ledge.
	if mine!=null and not mine.solid(tile.x,tile.y+1):
		c.draw_texture_rect_region(CARVED,Rect2(loc+Vector2(0,8),Vector2(20,14)),lip,Color("546378"))
	elif micro:
		if k==0 or k==2:
			crag(c,Rect2(loc+Vector2(-4,1),Vector2(27 if k==0 else -27,17)),1 if k==0 else 3,Color("749590a6"))


static func _gate_leaf(c:CanvasItem,loc:Vector2,u:int,status:int) -> void:
	var mine=_map(c)
	var tile:=_tile(c,loc)
	var row:=0
	var count:=1
	if mine!=null and "sites" in mine and mine.sites!=null:
		var part:Dictionary=mine.sites.pieces.get(tile,{})
		if not part.is_empty():
			var room:Dictionary=mine.sites.rooms[part.which]
			count=room.doors.size()
			row=maxi(0,room.doors.find(tile))
	elif mine!=null:
		row=1 if mine.solid(tile.x,tile.y+1) else 0
		count=2
	var stride:=120.0/count
	var src:=Rect2(80*u+40*int(status==2),128+stride*row,40,stride)
	c.draw_texture_rect_region(CARVED,Rect2(loc,Vector2(20,20)),src)
	if row==0 and status!=2:
		_glow(c,loc+Vector2(10,count*10-1),12,TINT[u],.15)
	if status==2 and row==0:
		_glow(c,loc+Vector2(10,3),8,LIVE,.22)


static func _ground_shadow(c:CanvasItem,p:Vector2,half_width:float) -> void:
	if _halo==null:
		_glow(c,p,1,INK,0.0)
	c.draw_texture_rect(_halo,Rect2(p-Vector2(half_width,3),Vector2(half_width*2,6)),false,Color("061321c9"))
	c.draw_texture_rect(_halo,Rect2(p-Vector2(half_width*.75,1.15),Vector2(half_width*1.5,2.3)),false,Color("07121fe1"))

static func _masonry(c:CanvasItem,p:Vector2,size:Vector2,u:int) -> void:
	# Irregular courses make a crumbling reveal between the dressed
	# interior and the exposed cave. Keep exposed corners transparent.
	var columns:=maxi(1,floori((size.x-10.0)/48.0))
	var start:=p.x+size.x*.5-columns*24
	for j in ceili(size.y/16):
		var height:=minf(16,size.y-16*j)
		var left:float=[21,16,8,7,0,7,3,9,17,14][j%10]
		var right:float=[15,8,12,0,8,3,21,9,11,17][j%10]
		for i in columns:
			var dx:=left if i==0 else 0.0
			var width:=48.0-dx-(right if i==columns-1 else 0.0)
			if width<=0:continue
			var dst:=Rect2(start+i*48+dx,p.y+16*j,width,height)
			var uv:=Rect2(352+dx*2,32*(j%3),width*2,height*2)
			var outer:=i==0 or i==columns-1
			_part(c,u,dst,uv,Color(.33,.48,.58,.64 if outer else .84))
	for side in [-1,1]:
		var base:=p+Vector2(-12 if side<0 else size.x-44,0)
		crag(c,Rect2(base,Vector2(-side*56,58)),5 if side<0 else 6,Color("839199cb"))
		crag(c,Rect2(base+Vector2(0,size.y-50),Vector2(-side*56,52)),2 if side<0 else 0,Color("708799e8"))
		_glow(c,p+Vector2(28 if side<0 else size.x-28,size.y-10),51,Color("0a1928"),.30)

static func draw_piece(c: CanvasItem, p: Vector2, culture: int, kind: String, state: int, t: float) -> void:
	var index := KINDS.find(kind)
	if index<0 or not Rect2(-32,-32,544,334).has_point(p):
		return
	var u := clampi(culture,0,3)
	var status := clampi(state,0,2)
	var loc := (p*2.0).round()*0.5
	var mid := loc+Vector2(10,10)
	if kind=="floor":
		_course(c,loc,u)
		return
	if kind=="door":
		_gate_leaf(c,loc,u,status)
		return
	if kind in Frame.FRAME and status==0:
		var field=_map(c)
		if field!=null and "sites" in field and field.sites!=null:
			Frame.paint(c,field,_tile(c,loc),loc,kind,u)
			return
	if kind in ["chest","pot","crate","plate","lever","rotor","tablet"]:
		var mine=_map(c)
		var cell:=_tile(c,loc)
		var grounded:bool=mine==null or mine.solid(cell.x,cell.y+1)
		if status==2 and not grounded and kind in ["pot","crate","chest"]:return
		if grounded or kind=="lever":
			_ground_shadow(c,loc+Vector2(10,19.8),13.0)
	var active := status==1
	var live := LIVE if active else GOLD
	if status!=2 and kind in ["chest","lever","plate","tablet","rotor"]:
		_glow(c,mid+Vector2(0,4),15.0,live,.10+.04*sin(t*3))
	c.draw_texture_rect_region(ATLAS,Rect2(loc,Vector2(20,20)),Rect2(index*40,(u*3+status)*40,40,40),Color("8391a8") if kind in ["beam","wall"] else (Color("a3aaba") if kind=="column" else Color("d1ddd9")))
	if status==2:
		return
	if kind=="rotor":
		for i in 4:
			var a := PI*.5*i+(t*2.5 if active else .2)
			_spot(c,mid+Vector2.from_angle(a)*6.5-Vector2(.5,.5),live)
	elif kind=="wire" and active:
		_spot(c,loc+Vector2(fposmod(t*40,19.5),10),Color.WHITE)
	elif kind=="pipe" and active:
		for j in 2:
			_spot(c,loc+Vector2(fposmod(t*36+j*10,19.0),9.5),Color.WHITE)
	elif kind=="chest":
		var q := mid+Vector2(0,2)
		var pulse := (sin(t*4.0)+1.0)*.5
		_glow(c,q,6,live,.15+pulse*.14)
		_spot(c,q,Color("fff5be"))
		if pulse>.78:
			_spot(c,q-Vector2(1,0),Color("fff5be"))
			_spot(c,q+Vector2(1,0),Color("fff5be"))
			_spot(c,q-Vector2(0,1),Color("fff5be"))
			_spot(c,q+Vector2(0,1),Color("fff5be"))

## 将光源以独立矩形提交给世界层的子画布。像素着色时读取该处的实际底色，
## 只计算灯照到的像素；避开矿岩、雾与角色的逐个多光源绘制。
const SEAMS = preload("res://game/field/pieces/seams.png")

class Lamps extends Node2D:

	func _init() -> void:
		var illumination := Shader.new()
		illumination.code = """
shader_type canvas_item;
render_mode unshaded, blend_add;
uniform sampler2D surface : hint_screen_texture, filter_nearest, repeat_disable;
void fragment() {
	vec3 pixel = textureLod(surface,SCREEN_UV,0.0).rgb;
	vec2 radial = UV - vec2(0.5);
	vec2 shift = SCREEN_PIXEL_SIZE * 4.0 * radial;
	vec3 side = textureLod(surface,SCREEN_UV + shift,0.0).rgb;
	float ledge = max(0.0, dot(pixel-side,vec3(0.28,0.55,0.17)));
	vec3 light = (pixel * (1.11 - pixel * 0.82) + vec3(ledge * 0.27)) * COLOR.rgb;
	COLOR = vec4(light, COLOR.a);
}
"""
		var coat := ShaderMaterial.new()
		coat.shader = illumination
		material = coat

	func lamp(p:Vector2,radius:float,c:Color,energy:float,texture:Texture2D) -> void:
		var rect:=Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2.0)
		RenderingServer.canvas_item_add_texture_rect(get_canvas_item(),rect,texture.get_rid(),false,Color(c.r*energy,c.g*energy,c.b*energy,1))

	# CanvasItem.draw is emitted before its _draw() callback. Clear the last
	# visible lights once, including on frames when the player leaves a site.
	func begin() -> void:
		RenderingServer.canvas_item_clear(get_canvas_item())


static func _radiate(c:CanvasItem,p:Vector2,radius:float,tint:Color,power:float) -> void:
	if not Rect2(-radius,-radius,480.0+radius*2,270.0+radius*2).has_point(p):
		return
	if not c.is_inside_tree() or power<=0:
		return
	var bank := c.get_node_or_null("_RelicLamps") as Lamps
	if bank==null:
		bank=Lamps.new()
		bank.name="_RelicLamps"
		c.add_child(bank)
		c.draw.connect(bank.begin)
	if _halo==null:
		_glow(c,p,1,tint,0.0)
	bank.lamp(p,radius,tint,power,_halo)


## 叠在角色和机关上、环境雾之前。p 同 draw_piece，core 是浮雕中心所在格。
static func spill(c:CanvasItem, p:Vector2, culture:int, kind:String, state:int, t:float, room: Dictionary={}) -> void:
	var u:=clampi(culture,0,3)
	var pos:=p+Vector2(10,10)
	var glow:=0.5+0.5*sin(t*3.7+u)
	var active:=state==1
	var hue:=LIVE if active else GOLD
	if kind=="shrine":
		var source:Color = [Color("63eac5"),Color("7af8e0"),Color("ffba51"),Color("55b8ff")][u]
		var lintel:=pos+Vector2(0,24)
		_radiate(c,lintel,30,source,.40 if active else .24)
		_glow(c,lintel,9,source,.14+.03*glow)
		_radiate(c,pos-Vector2(0,19),34,source,.22+.04*glow)
		if active:
			_radiate(c,pos,58.0,source,.54+.08*glow)
			_glow(c,pos,23,source,.20+.04*glow)
		return
	if kind=="core":
		var span_x:=260.0
		var span_y:=124.0
		if not room.is_empty():
			var sz:Vector2=Vector2(room.area.size)*20.0
			pos=p+Vector2(sz.x*0.5,minf(72.0,sz.y*0.46))
			span_x=maxf(120.0,sz.x-40.0)
			span_y=sz.y
		var destiny:String=str(room.get("destiny","quiet")) if not room.is_empty() else "quiet"
		var lamp_color: Color = [Color("ffb468"),Color("68eddd"),Color("ffbc62"),Color("6dcffe")][u]
		var flame: Color = [Color("54f6de"),Color("b3ffcc"),Color("ffbb64"),Color("44b9ff")][u]
		if destiny=="boss":
			flame=Color("ff6a52").lerp(Color("ffd06e"),0.35+0.25*glow)
		elif destiny=="warp":
			flame=Color("8c7cff").lerp(Color("5cf0ff"),0.45+0.25*glow)
		_radiate(c,pos,115,flame,(.55+.15*glow) if active else (.28 if destiny!="quiet" else .12))
		if active:
			_glow(c,pos,73,flame,.10+.05*glow)
		for side in [-1,1]:
			var torch:=p+Vector2(span_x*0.5+side*(span_x*0.5-10.0),-9)
			_radiate(c,torch,81,lamp_color,.88+.06*sin(3.8*t+side))
			_glow(c,torch,41,lamp_color,.15+.06*glow)
		return
	if state==2 and kind!="pipe":
		return
	match kind:
		"chest":
			_radiate(c,pos,39,Color("ffbf65"),.49)
			_glow(c,pos,20,Color("ffad52"),.06+.04*glow)
			_glow(c,pos+Vector2(0,2),5,Color("ffdc75"),.20)
		"lever":
			var lever_color := Color("58ffb3") if active else Color("ff9559")
			var knob := pos+Vector2(5 if active else -5.5,-5.0)
			_radiate(c,knob,36,lever_color,.60)
			_glow(c,knob,17,lever_color,.12+.05*glow)
			_glow(c,knob,5,lever_color,.32)
		"tablet", "plate":
			pos.y+=5
			_radiate(c,pos,33,hue,.56)
			_glow(c,pos,12,hue,.13+.04*glow)
		"pipe", "rotor":
			if state>0:
				_radiate(c,pos,62,Color("49caff"),.66)
				_glow(c,pos,32,Color("3ac6fc"),.15+.06*glow)
				_glow(c,pos,9,Color("43faff"),.24)
		"wire":
			if active:
				_glow(c,pos,13,hue,.17)
		"crystal":
			_radiate(c,pos,61,Color("3bb3ff"),.85)
			_glow(c,pos,34,Color("28b8ff"),.19+.10*glow)
			_glow(c,pos,14,Color("4eefef"),.19)


## 护边组件独立绘制，碎口和压角在前景，地板碰撞面不变。
static func crag(c:CanvasItem,dst:Rect2,variant:int,color:=Color.WHITE) -> void:
	var v:=clampi(variant,0,11)
	c.draw_texture_rect_region(SEAMS,dst,Rect2(160*(v%4),128*(v/4),160,128),color)


## 叠石仅在实际楼板及其自然支脚上绘制。挖空、放水时不跨过裂口。
static func fringe(c:CanvasItem,rect:Rect2,culture:int,t:float,room:Dictionary={},cave=null) -> void:
	if not rect.intersects(Rect2(-70,-80,620,430)):
		return
	var a:=(rect.position*2.0).round()*.5
	var origin:=Vector2i.ZERO
	var live:=cave!=null and not room.is_empty()
	var style:=0
	var floor_y:=rect.end.y
	if live:
		origin=room.area.position
		floor_y-=20.0
		style=room.style
	var u:=clampi(culture,0,3)
	var ground:=Color("567b9c")
	var rock_ceiling:=ground
	var w: int = int(room.area.size.x) if live else 14
	var h: int = int(room.area.size.y) if live else 8
	if live:
		var mid_u := w / 2
		var bed := SitesHabitat.zone_at(origin.x + mid_u, origin.y + h, cave.seed_id, cave.biome)
		var rock := SitesHabitat.zone_at(origin.x + mid_u, origin.y, cave.seed_id, cave.biome)
		ground = Rock.TERRAIN[bed]
		rock_ceiling = Rock.TERRAIN[rock]
	if live and "_art" in cave and cave._art != null and cave._art.has_method("_vertex_tint"):
		ground = cave._art._vertex_tint(origin + Vector2i(w / 2, h - 1), cave.seed_id)
		rock_ceiling = cave._art._vertex_tint(origin + Vector2i(w / 2, 0), cave.seed_id)
	var cold := Color(ground, .77)
	var rise_table := [12, 10, 8, 3, 4, 1, 3, 1, 6, 4, 7, 10, 8, 7]
	for i in w:
		var x := a.x + 20 * i
		var var_id := posmod(i * 7 + style + u * 2, 4)
		var current := origin + Vector2i(i, h - 1)
		var roof := origin + Vector2i(i, 0)
		var ri := clampi(roundi(float(i) * 13.0 / float(maxi(1, w - 1))), 0, 13)
		var tile: String = "site_wall" if not live else cave.tile(current.x, current.y)
		if tile == "site_wall":
			var bottom: String = "rock" if not live else cave.tile(current.x, current.y + 1)
			var anchor := bottom == "rock"
			var rise: int = rise_table[ri]
			var left_ok: bool = i > 0 and (not live or (cave.tile(current.x - 1, current.y) == "site_wall" and cave.tile(current.x - 1, current.y + 1) == "rock"))
			var right_ok: bool = i < w - 1 and (not live or (cave.tile(current.x + 1, current.y) == "site_wall" and cave.tile(current.x + 1, current.y + 1) == "rock"))
			if anchor and (i == 1 or i == w - 2 or i % 3 == 0):
				var west := 14.0 if left_ok else 0.0
				var east := 17.0 if right_ok else 0.0
				crag(c, Rect2(x - west, floor_y + 6 - rise, 20 + west + east, 17 + rise), var_id, cold)
			if anchor and (i == 0 or i == w - 1 or i % 4 == 0):
				var flip := 1 if i < w / 2 else -1
				crag(c, Rect2(x - 2, floor_y + 3, 24 * flip, 20), 8 + var_id, cold)
			if anchor and (i == 0 or i == w - 1):
				var side := -1 if i == 0 else 1
				var outside: bool = live and cave.tile(current.x + side, current.y) == "rock"
				if outside:
					crag(c, Rect2(x + (-21 if i == 0 else -1), floor_y - 8, -side * 42, 35), 2, cold)
		if i in [0, 1, 2, 4, w - 3, w - 2, w - 1] or (w >= 18 and i == w / 2):
			var wall: bool = not live or cave.tile(roof.x, roof.y) == "site_wall"
			if not wall:
				continue
			var cover: bool = not live or cave.solid(roof.x, roof.y - 1)
			var z := 1 if i < w / 2 else -1
			var width := 54.0 if (i == 0 or i == w - 1) else (32.0 if (i == 1 or i == w - 2) else 23.0)
			var rh := 39.0 if (i == 0 or i == w - 1) else (28.0 if (i == 1 or i == w - 2) else 17.0)
			if not cover:
				rh *= .67
				width = minf(19, width)
			var left := x + 10 - width * .5
			if live:
				var east := left + width
				if not cave.solid(roof.x - 1, roof.y):
					left = maxf(x, left)
				if not cave.solid(roof.x + 1, roof.y):
					east = minf(x + 20, east)
				width = east - left
			crag(c, Rect2(left, a.y - rh * .24 if cover else a.y, width * z, rh), 4 + var_id, Color(rock_ceiling, .94))
	if live and "sites" in cave and cave.sites:
		_weather(c, a, cave, room, ground, rock_ceiling, t)
	if live:
		for side in [-1, 1]:
			var lamp_x: int = 1 if side < 0 else (w - 2)
			var lamp := origin + Vector2i(lamp_x, 2)
			var body: String = cave.tile(lamp.x, lamp.y)
			if body not in ["site_wall", "air"]:
				continue
			var lx := a.x + (30.0 if side < 0 else float(w - 2) * 20.0 + 10.0)
			_lantern(c, Vector2(lx, a.y), u, t, side)


static func draw_destiny(c: CanvasItem, rect: Rect2, room: Dictionary, t: float, cam: Vector2, front: bool) -> void:
	if room.get("micro", false):
		return
	var destiny: String = str(room.get("destiny", "quiet"))
	var center := rect.position + Vector2(rect.size.x * 0.5, minf(68.0, rect.size.y * 0.44))
	if not front:
		if destiny == "boss":
			var pulse := 0.5 + 0.5 * sin(t * 2.4)
			var red := Color("ff6548")
			var gold := Color("ffd16a")
			_glow(c, center, 44.0 + pulse * 6.0, red, 0.16 + pulse * 0.08)
			c.draw_arc(center, 27.0, 0.0, TAU, 36, Color(red, 0.42 + pulse * 0.2), 1.6, true)
			c.draw_arc(center, 22.0, -t * 0.5, -t * 0.5 + PI * 1.4, 24, Color(gold, 0.55), 1.0, true)
			for k in 4:
				var ang := t * 0.7 + k * PI * 0.5
				var p := center + Vector2.from_angle(ang) * 27.0
				_spot(c, p - Vector2.ONE, Color(gold, 0.85), 2.0)
		elif destiny == "quiet":
			var calm := Color("80c7ff")
			_glow(c, center, 26.0, calm, 0.09 + 0.03 * sin(t * 1.4))
			c.draw_arc(center, 15.0, 0.0, TAU, 24, Color(calm, 0.22), 0.9, true)
		return
	if destiny == "warp" and room.has("rift"):
		var rift_pos: Vector2 = Vector2(room.rift) * 20.0 + Vector2(10, 4) - cam
		draw_portal(c, rift_pos, t, Color("7b6cff"), Color("55f6ff"), not room.state.get("rift_cleared", false))


const TEX_PORTAL_ARCH: Texture2D = preload("res://game/art/v23/props/portal_arch.png")
const TEX_SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")


static func draw_portal(c: CanvasItem, at: Vector2, t: float, outer_col: Color, inner_col: Color, active: bool) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 3.8)
	var glow_r := 36.0 if active else 22.0
	c.draw_texture_rect(TEX_SOFT_GLOW, Rect2(at - Vector2(glow_r, glow_r + 6.0), Vector2(glow_r * 2.0, glow_r * 2.0)), false, Color(outer_col, (0.48 + pulse * 0.18) if active else 0.18))
	var ph := 42.0
	var pw := ph * (float(TEX_PORTAL_ARCH.get_width()) / maxf(1.0, float(TEX_PORTAL_ARCH.get_height())))
	var tint := Color.WHITE if active else Color(0.55, 0.62, 0.75, 0.85)
	c.draw_texture_rect(TEX_PORTAL_ARCH, Rect2(at.x - pw * 0.5, at.y - ph * 0.72, pw, ph), false, tint)
	if active:
		var vc := at + Vector2(0.0, -ph * 0.22)
		for k in 8:
			var ang := t * 2.1 + float(k) * TAU / 8.0
			var dist := 16.0 * (1.15 - fposmod(t * 0.75 + float(k) * 0.125, 1.0) * 0.85)
			var mp := vc + Vector2.from_angle(ang) * dist
			_spot(c, mp - Vector2(0.8, 0.8), inner_col if k % 2 == 0 else Color("f6eaff"), 1.6)



static func _lantern(c:CanvasItem,base:Vector2,u:int,t:float,side:int)->void:
	var col:Color=TINT[u]
	_glow(c,base+Vector2(0,53),25,INK,.64)
	c.draw_rect(Rect2(base+Vector2(-4,27),Vector2(8,6)),INK)
	c.draw_rect(Rect2(base+Vector2(-3,28),Vector2(6,4)),col.darkened(.58))
	c.draw_rect(Rect2(base+Vector2(-2,28),Vector2(3,.5)),col)
	_part(c,u,Rect2(base+Vector2(-9,31),Vector2(18,38)),Rect2(448,0,48,80))
	_glow(c,base+Vector2(0,53),29,col,.17+.04*sin(t*3.6+side))
	_glow(c,base+Vector2(0,53),13,col,.24+.05*sin(t*3.8))


## Sample the same continuous matrix as ordinary rock. The broken contour
## uses a world-space phase so a root does not restart every twenty pixels.
static func _shoulder(c:CanvasItem,cell:Vector2i,seam:Vector2,side:int,cave,tone:Color)->void:
	if cave.tile(cell.x+side,cell.y) not in ["rock","dense","stone"]:return
	var key:int=cave.seed_id
	var x:=posmod(cell.x+key,32)*40
	var y:=posmod(cell.y+key/37,24)*40
	if cave._art:tone=cave._art._vertex_tint(cell)
	var tint:=tone.lerp(Color("879baa"),.054)
	for k in 20:
		var j:=cell.y*20+k
		var dk:=sin(j*.19+cell.x)+.56*sin(j*.43+key)+.23*cos(j*2.7)
		var w:=clampf(roundf(8+dk*5.1)*.5,1.5,7.0)
		var left:=0.0 if side<0 else 20-w
		var tex:=Vector2(x+left*2,y+k*2)
		var q:=seam+Vector2(0 if side<0 else -w,k)
		var dst:=Rect2(q,Vector2(w,1))
		c.draw_texture_rect_region(Rock.MATRIX,dst,Rect2(tex+Rock.BIAS,dst.size*2),tint)
		var edge:=q+Vector2(w-.5 if side<0 else 0,0)
		c.draw_rect(Rect2(edge,Vector2(.5,1)),Color(INK,.76))
		c.draw_rect(Rect2(edge+Vector2(side,0),Vector2(.5,1)),Color(tint,.19+.16*sin(j*.47)))
		for r in [1,2,3]:
			c.draw_rect(Rect2(edge+Vector2(-side*r,0),Vector2(1,1)),Color(INK,.48-.13*r))


## Exposed courses carry earth and fine rootlets past the material seam.
## Both ends use the neighbour's material, never filling an open cell.
static func _crown(c:CanvasItem,q:Vector2,cell:Vector2i,cave,h:int,shade:Color)->void:
	for side in [-1,1]:
		var other:Vector2i=cell+Vector2i(side,0)
		if cave.tile(other.x,other.y) not in ["rock","dense","stone"]:continue
		var join:=q+Vector2(0 if side<0 else 20,0)
		_shoulder(c,cell,join,side,cave,shade)
		var inset:=Color("223643").lerp(shade,.33)
		var bed:Color=shade.lerp(Color("86aa6b"),.26)
		var span:=6+h%6
		for j in span:
			var y:=roundf(1.+sin(j*.42+other.x)+.5*sin(j*2.3))
			var foot:=join+Vector2(-side*j,y)
			var r:=1.+3.*(span-j)/span
			c.draw_rect(Rect2(foot,Vector2(1,r)),Color(INK,.56))
			c.draw_rect(Rect2(foot-Vector2(0,.5),Vector2(1,r*.65)),inset)
			c.draw_rect(Rect2(foot-Vector2(0,.5),Vector2(1,1)),Color(bed,.69))
			if j==2 or j==span-3:
				for i in range(4,9+(h+j)%6):
					var edge:=foot+Vector2(roundf(sin(i*.56)*side),i-2)
					c.draw_rect(Rect2(edge,Vector2(1,1)),Color(INK,.71))
					c.draw_rect(Rect2(edge,Vector2(.5,1)),Color(bed,.61-i*.031))
		_glow(c,join+Vector2(0,10),14,INK,.28)


## Border treatment is a separate pass so the root shadows, brick lips
## and broken arches overlap adjacent surviving pieces in either direction.
static func _weather(c:CanvasItem,origin:Vector2,cave,room:Dictionary,ground:Color,roof:Color,t:float)->void:
	var area:Rect2i=room.area
	var hue:=Color.WHITE.lerp(ground,.44)
	var u:int=room.culture
	var climate:=0
	if cave._art:climate=cave._art._sky_key
	for part in room.parts:
		var cell:Vector2i=part.p
		var tile:Vector2i=cell-area.position
		var q:=origin+Vector2(tile)*20
		if not Rect2(-37,-37,554,344).has_point(q):continue
		if cave.tile(cell.x,cell.y)!="site_wall":continue
		var h:=absi(hash(Vector3i(cell.x,cell.y,cave.seed_id+u)))
		var zone:=SitesHabitat.zone_at(cell.x,cell.y,cave.seed_id,climate)
		var top:=tile.y==0
		var foot:=tile.y==area.size.y-1
		var outer:=tile.x==0 or tile.x==area.size.x-1
		if room.mode=="lamps" and tile.y in [2,3]:Frame.anchor(c,cave,cell,q,u)
		if top:
			_crown(c,q,cell,cave,h,roof)
			var held:bool=cave.solid(cell.x,cell.y-1)
			var side:=1 if tile.x<7 else -1
			if held:
				# Broken shoulder slips across the junction, all inside
				# the head of the beam when its neighbours have been dug.
				crag(c,Rect2(q+Vector2(-2,-9),Vector2(side*24,20)),4+h%4,Color(roof.lightened(.25),.88))
			if (h%4==1 or outer) and not held:
				Patina.fragment(c,q+Vector2(8+(h>>4)%5,0),zone,h/11,false,false,Color(hue,.84))
			if h%4==1 and zone in [1,4,5,6,7,8,9,11,12]:
				Patina.fragment(c,q+Vector2(10,20),zone,h,false,true,Color(hue,.81))
		if foot:
			# A short apron of loose earth binds multiple floor pieces.
			# The tread stays flat at the player collision plane.
			if outer or h%5==0:
				Patina.fragment(c,q+Vector2(10,1),zone,h,false,false,Color(hue,.89))
			if not cave.solid(cell.x,cell.y+1):
				crag(c,Rect2(q+Vector2(-2,7),Vector2(23,16)),4+h%4,Color(ground.lightened(.32),.94))
				if h%2==1:Patina.fragment(c,q+Vector2(10,18),zone,h/7,false,true,Color(hue,.84))
		if not outer:continue
		if top or foot:Arch.shoulder(c,q,u,zone,h,-1 if tile.x==0 else 1,top)
		var side:=-1 if tile.x==0 else 1
		var x:=cell.x+side
		var against:bool=cave.solid(x,cell.y)
		var seam:=q+Vector2(0 if side<0 else 20,0)
		if against:
			_shoulder(c,cell,seam,side,cave,ground)
			if (tile.y==1 or tile.y==5) and cave.tile(x,cell.y) in ["rock","dense"]:
				var bend:=5+(h>>8)%8
				var edge:=seam+Vector2(side*2,bend)
				crag(c,Rect2(edge-Vector2(13,8),Vector2(-side*26,19)),8+h%4,Color(hue,.93))
				Patina.fragment(c,edge-Vector2(0,4),zone,h/7,false,false,Color(hue,.92))
		elif top or foot:
			crag(c,Rect2(seam+Vector2(-11-side*6,-2),Vector2(-side*24,21)),(4 if top else 0)+h%4,hue)
		if top and not against:
			# A frayed braid drapes from the corbel, not from empty air.
			var cord:=seam+Vector2(-side*4,8)
			for j in 22:
				var dx:=roundf(sin(t*1.3+j*.23)*j*.053)
				c.draw_rect(Rect2(cord+Vector2(dx,j),Vector2(1.5,1)),COOLED[u])
				if j%4==1:c.draw_rect(Rect2(cord+Vector2(dx-.5,j),Vector2(2.5,1)),TINT[u].darkened(.42))
			_spot(c,cord+Vector2(0,22),TINT[u],1.4)
			_glow(c,cord+Vector2(0,22),8,TINT[u],.36)

## The first marker is hewn in a single rock spur. Four separate pieces
## leave the real wall and its glow visible through the broken silhouette.
static func shrine(c:CanvasItem, rect:Rect2, culture:int, t:float, lit:bool) -> void:
	if not rect.intersects(Rect2(-20,-20,520,310)):return
	var u:=clampi(culture,0,3)
	var p:=rect.position.round()
	var mid:=p+Vector2(30,17)
	_glow(c,mid+Vector2(-2,18),65,Color("0b1e29"),.55)
	var stone_light:Color=TINT[u]
	_glow(c,mid+Vector2(0,-5),51,stone_light,.12)
	for flank in [-1,1]:
		var pos:=mid+Vector2(flank*24,-5)
		_glow(c,pos,19,stone_light,.16+.04*sin(t*1.3+flank))
	var mine=_map(c)
	var cell:=_tile(c,p)
	if mine!=null and (mine.solid(cell.x+1,cell.y-2) or mine.solid(cell.x+2,cell.y-1)):
		c.draw_texture_rect_region(CARVED,Rect2(p+Vector2(-5,-29),Vector2(74,40)),Rect2(0,304,148,78),Color("93a99c"))
	for side in [-1,1]:
		var high:bool=mine!=null and mine.solid(cell.x+1+side*2,cell.y+3)
		var lodged:bool=high or (mine!=null and mine.solid(cell.x+1+side*2,cell.y+4))
		var start:=Vector2(-26 if side<0 else 38,18 if high else 32)
		var size:=Vector2(-48*side,52 if high else 48)
		if lodged:
			c.draw_texture_rect_region(CARVED,Rect2(p+start,size),Rect2(148 if side<0 else 244,304,96,88),Color("acc3af"))
	c.draw_texture_rect_region(CARVED,Rect2(p+Vector2(-9,-11),Vector2(77,65)),Rect2(0,0,144,122),Color("98aeb2"))
	c.draw_texture_rect_region(CARVED,Rect2(p+Vector2(-6,14),Vector2(22,42)),Rect2(340,304,44,72),Color("adc3af"))
	c.draw_texture_rect_region(CARVED,Rect2(p+Vector2(44,11),Vector2(-22,42)),Rect2(384,304,44,72),Color("acc3b3"))
	c.draw_texture_rect_region(CARVED,Rect2(p+Vector2(-6,34),Vector2(72,46)),Rect2(248,0,144,92),Color("aec0b9"))
	# If the player cuts away the footing, expose broken stone and roots
	# attached to the back wall. Leave the route below the gate unobstructed.
	if mine!=null:
		for k in 3:
			if mine.solid(cell.x+k,cell.y+4):continue
			var edge:=p+Vector2(k*20,80)
			if k==1:
				for side in [-1,1]:
					var x:=1.0 if side<0 else 17.0
					c.draw_texture_rect_region(CARVED,Rect2(edge+Vector2(x-2,-2),Vector2(5,9)),Rect2(432,304,40,80),Color("789e9fc5"))
				continue
			var flip:=1 if k==0 else -1
			var offset:=-4.0 if k==0 else 1.0
			crag(c,Rect2(edge+Vector2(offset,-7),Vector2(flip*24,17)),4+k,Color("799796"))
			c.draw_texture_rect_region(CARVED,Rect2(edge+Vector2(offset+2,-4),Vector2(18*flip,21 if k==0 else 18)),Rect2(432+20*k,304,40,80),Color("90b39acc"))
	_glow(c,p+Vector2(32,34),23,Color("081a28"),.75)
	if u==1:
		c.draw_texture_rect_region(CARVED,Rect2(p+Vector2(5,-7),Vector2(52,52)),Rect2(144,0,104,104),Color("d2e4d9") if lit else Color("b5cdc4"))
		for side in [-1,1]:
			var eye:=p+Vector2(30+side*8.8,17)
			if lit:
				c.draw_line(eye-Vector2(2.5,0),eye+Vector2(2,.5),Color("99ffe7"),1.0)
				_glow(c,eye,6,Color("4effcf"),.27+.09*sin(t*3.1))
		_glow(c,p+Vector2(30,0),7,Color("57fac7"),.38 if lit else .14)
	else:
		_part(c,u,Rect2(p+Vector2(6,-3),Vector2(48,48)),Rect2(0,0,128,128),Color("dce9e2") if lit else Color("a0aebe"))
	_glow(c,p+Vector2(30,44),15,Color("69f9e9"),.17 if lit else .11)
	if lit:_glow(c,mid,19,TINT[u],.12)
