extends RefCounted
## World-locked geology. Chipped corners only touch the outer three pixels
## of an exposed rock. A run of facets spans 24 cells without a tile seam.
const ROCK=preload("res://game/world/cavern_atlas.gd")
const SIZE:=Vector2(960,144)
const TINT:=[
	Color("b3c7d4"),Color("70dfba"),Color("ffb682"),Color("ffbe61"),
	Color("86df8b"),Color("6de9dd"),Color("ff9182"),Color("ee8ee7"),
	Color("a9e9ff"),Color("54c6ff"),Color("938bff"),Color("ff6393"),
	Color("bcd858"),Color("809aff"),Color("efa566"),Color("ff6037"),Color("cf91ff")
]
const SHALE:=[
	Color("757b9c"),Color("568b83"),Color("bd7864"),Color("e4884e"),
	Color("4d876e"),Color("45799a"),Color("86627c"),Color("8b5196"),
	Color("79a5cf"),Color("3d69a5"),Color("674aa4"),Color("a0476f"),
	Color("687e52"),Color("575f96"),Color("805b59"),Color("b64f44"),Color("7150b0")
]
const UNIT:=Vector2.ONE*20
const QUAD:=[Vector2.ZERO,Vector2(20,0),UNIT,Vector2(0,20)]
static var _face:Texture2D
var _buffer:=PackedVector2Array()
var _sample:=PackedVector2Array()
var _color:=PackedColorArray()
var _ids:=PackedInt32Array()
var _mesh:ArrayMesh
var _open:Dictionary={}
var _vertices:Dictionary={}
var theme:=0
var district:=0


## Near the landing shelf the district takes precedence. Deeper layers
## regain their own geology before the first major cavern. The same smooth
## transition drives the distant plate, the wall, and the walkable rim.
static func local_weight(y:float,district_id:int)->float:
	return 1.0-smoothstep(8.0,29.0,y) if district_id>0 else 0.0


func configure(zone:int, number:int)->bool:
	var next:=clampi(zone,0,16)
	if theme==next and district==number:return false
	theme=next
	district=number
	return true


func _light(corner:Vector2i,weight:float)->void:
	_open[corner]=float(_open.get(corner,0.0))+weight


func rebuild(land:Array,seed_id:int)->void:
	if not _face:_bake()
	_buffer.clear()
	_sample.clear()
	_color.clear()
	_ids.clear()
	_open.clear()
	_vertices.clear()
	for b in land:
		if b.cell.y==0 or b.matrix.size.x<=0 or b.kind in ["icicle","spire"]:continue
		if not b.above and not b.below and not b.left and not b.right:continue
		var q:Vector2i=b.cell
		# Sky-facing rims carry the light. The shaded, downward-facing
		# lip receives only a narrow reflection from the cave behind it.
		if b.above:
			_light(q,.155)
			_light(q+Vector2i.RIGHT,.145)
		if b.below:
			_light(q+Vector2i.DOWN,-.062)
			_light(q+Vector2i.ONE,-.057)
		if b.left:
			_light(q,.127)
			_light(q+Vector2i.DOWN,.102)
		if b.right:
			_light(q+Vector2i.RIGHT,.044)
			_light(q+Vector2i.ONE,.033)
		if b.kind=="sand" or b.cracked or b.socket:continue
		var zone:int=b.habitat
		var tone:Color=TINT[zone]
		if theme:tone=tone.lerp(TINT[theme],.16+.55*local_weight(q.y,district) if district else .05)
		var h:=seed_id+district*401
		var p:Vector2=b.origin
		var ox:=posmod(q.x+hash(Vector2i(q.y,h)),24)*40
		var oy:=posmod(q.y+hash(Vector2i(h+231,q.x)),24)*40
		var west:=.17 if b.left else .0
		var east:=.17 if b.right else .0
		var top:=.18 if b.above else .0
		var base:=.18 if b.below else .0
		if b.below:
			_strip(p+Vector2(0,26),Vector2(20,0),Vector2(0,-12),ox,0,tone,.78,west,east)
		if b.left:
			_strip(p-Vector2(5,0),Vector2(0,20),Vector2(12,0),oy,1,tone,.76,top,base)
		if b.right:
			_strip(p+Vector2(25,0),Vector2(0,20),Vector2(-12,0),posmod(oy+360,960),1,tone*.76,.70,top,base)
		if b.above:
			_strip(p-Vector2(0,5),Vector2(20,0),Vector2(0,12),ox,2,tone,.94,west,east)
	_mesh=null
	if _ids.is_empty():return
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=_buffer
	data[Mesh.ARRAY_TEX_UV]=_sample
	data[Mesh.ARRAY_COLOR]=_color
	data[Mesh.ARRAY_INDEX]=_ids
	_mesh=ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)


func light(corner:Vector2i,original:Color)->Color:
	if _vertices.has(corner):return _vertices[corner]
	var x:=float(corner.x)
	var y:=float(corner.y)
	var depth:=smoothstep(1,7,y)
	var horizon:=sin(x*.28+y*.49+district*.94)
	var pressure:=cos(x*.63-y*.84+.38*horizon)
	var fill:=.82+.058*horizon+.048*pressure
	var open:=clampf(float(_open.get(corner,0.0)),-.19,.43)
	var tone:=original
	if theme:tone=original.lerp(SHALE[theme],.135+.61*local_weight(y,district) if district else .055)
	tone=Color(tone*(fill+open),1.0)
	if open>.0:
		var edge:Color=TINT[theme] if theme else Color("acc5c8")
		tone=tone.lerp(edge,open*.27)
	else:
		tone=tone.lerp(Color("384264"),.068)
	var final:=original.lerp(tone,depth)
	_vertices[corner]=final
	return final


static func polygon(b)->Array:
	if b.kind!="rock" or b.cracked or b.socket or b.cell.y<2:return QUAD
	if not (b.left or b.right) or not (b.above or b.below):return QUAD
	var shape:=[]
	var key:int=b.variation
	for i in 4:
		var pt:Vector2=QUAD[i]
		if (b.above if i<2 else b.below) and (b.left if i in [0,3] else b.right):
			var back:=pt.direction_to(QUAD[(i+3)%4])
			var ahead:=pt.direction_to(QUAD[(i+1)%4])
			var n:=key>>(i*4)
			shape.append(pt+back*(2.0+.5*(n%4)))
			shape.append(pt+ahead*(1.5+.5*((n>>2)%5)))
		else:shape.append(pt)
	return shape


func _strip(pos:Vector2,across:Vector2,into:Vector2,u:int,row:int,color:Color,
		opacity:float,first:float,last:float)->void:
	for plane in 2:
		var k:=_buffer.size()
		var pt:=pos+across*first
		var end:=pos+across*(1.0-last)
		_buffer.append_array(PackedVector2Array([pt,end,end+into,pt+into]))
		var a:=(Vector2(u+40*first,48*row+24*plane)+ROCK.BIAS)/SIZE
		var b:=(Vector2(u+40*(1-last),48*row+24*(plane+1))+ROCK.BIAS)/SIZE
		_sample.append_array(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]))
		var tint:=Color(color if plane else Color.WHITE.lerp(color,.40),opacity)
		_color.append_array(PackedColorArray([tint,tint,tint,tint]))
		_ids.append_array(PackedInt32Array([k,k+1,k+2,k,k+2,k+3]))


func paint(c:CanvasItem,cam:Vector2)->void:
	if _mesh:c.draw_mesh(_mesh,_face,Transform2D(0,-cam))


## A single strip for the dark core and a second transparent one for the
## mineral edge. Refracted highlights break up into short, ordered planes.
static func _bake()->void:
	var img:=Image.create(960,144,false,Image.FORMAT_RGBA8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=829170
	for row in 3:
		var ground:=row==2
		var offset:=48*row
		var start:=0
		while start<960:
			var span:=rng.randi_range(9,35)
			var depth:=rng.randi_range(2,8) if not ground else rng.randi_range(1,4)
			var angle:=rng.randf_range(-.22,.23)
			var side:=rng.randi_range(2,6)
			var face:=rng.randf_range(.61,1.0)
			for x in range(start,mini(960,start+span)):
				var wave:=TAU*x/960.0
				var within:=x-start
				var height:=sin(wave*13+row)*1.6+sin(wave*5)*1.7+sin(wave*34)*.66
				var crest:=roundi(height+within*angle)
				var cut:=mini(within,span-1-within)
				var chip:=maxi(0,side-cut)
				var lip:=clampi(10-crest/2-depth/2+chip,3,13)
				if ground:lip=clampi(11-roundi(height*.32)+chip/2,8,14)
				var foot:=clampi(lip+depth+1,lip+1,22)
				var n:=absi(hash(Vector2i(x,row)))
				if not ground:
					img.fill_rect(Rect2i(x,offset+lip,1,foot-lip),Color("161931"))
					var wall:=Color(Color("51688a")*face, .92) if row==1 else Color(Color("3d4665")*face,.90)
					img.fill_rect(Rect2i(x,offset+lip+1,1,foot-lip-1),wall)
					if chip==0 and depth>=4:
						img.fill_rect(Rect2i(x,offset+foot-2,1,2),Color("171c32a6"))
					if within>=2 and cut>1 and n%13!=0:
						img.set_pixel(x,offset+24+lip+1,Color("d8e9ff94") if row==1 else Color("aecbe770"))
					if depth>=6 and within>side and n%7==0:
						img.set_pixel(x,offset+lip+4,Color("99b1d888"))
				else:
					if chip==0:
						img.fill_rect(Rect2i(x,offset+lip,1,2),Color("21193086"))
						img.fill_rect(Rect2i(x,offset+24+lip,1,1),Color(1,1,.90,face*.83))
					elif chip==1:
						img.set_pixel(x,offset+24+lip,Color("fff2baac"))
					if depth>1 and within%9<5:
						img.set_pixel(x,offset+24+foot,Color("dad9ac65"))
			start+=span
	_face=ImageTexture.create_from_image(img)
